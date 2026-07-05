# GND — Memory Model and Causal Engine (Design Addendum)

**Status:** Derived through discussion, now partially validated against a running Rust prototype (`Projects/GND-prototype/gnd_rust/src/bin/beat_engine.rs`). Treat any claim below not marked as tested with the same suspicion the original design notes apply to themselves.

**Relationship to existing docs:** Addendum to `GND-design-notes.md` — resolves §3.7 (identity vs. value), fills §12 (memory model, previously empty), amends §7 (register) and §10 (convergence), corrects §11.2 (timelessness).

---

## 1. Why memory had to come before self semantics

§12.1 already admits the design's own ordering is backwards — selfs were specified before anything existed to determine what a self lives inside. This document follows the corrected order: memory and identity first, self semantics as a consequence.

Nearly every open question in the original design — identity vs. value (§3.7), register concurrency (§7.1's unexplained "sort + map" step), convergence with unresolved obligations (§10), promise-self sizing (§12.3.4), collapse policy (§12.3.3) — turned out to be the same underlying structure viewed from different angles.

---

## 2. The three-layer memory model

### 2.1 Physical layer (OS-facing)
The memory GND requested from the OS as a single reservation (§12.2, unchanged). Holds **values**. May deduplicate — two identical values can share one physical backing.

### 2.2 Virtual layer (program-facing)
Every self, without exception, is given a permanent virtual address the moment it is created. This is where **identity** lives. A self's address translates to whatever physical memory currently backs its value; when the value changes, the address is either re-pointed at existing matching physical memory or triggers a fresh allocation. The address itself never changes and is never reused while reachable (§2.4).

This resolves **§3.7**. "A self is an identity" and "the prototype produces a fresh id every time" are both true, at different layers: the virtual address is the identity (genuinely fresh per self, exactly as v1 observed); the value is whatever physical memory the address currently points at (which can be shared).

### 2.3 Promise layer (the root set)
Not a storage region — the live set of currently-unresolved promise-selfs. This is simultaneously:
- the **concurrency frontier** (§7.1's unspecified concurrency step, now specified), and
- the **garbage collection root set** (§2.4).

### 2.4 The single reachability law

> **A virtual address — whether holding a current value, an old superseded state, or the address itself — is alive if and only if it is reachable, by walking the causal graph, from at least one promise currently in the promise layer's root set, or from a caller-held pin (§2.4.1).**

This replaces reference counting and a separate cycle detector with one rule that:
1. Explains old-state retention (a superseded value stays alive only while some unresolved promise could still reach it as a future input — not because anything is "waiting" on it, but because it's transitively reachable).
2. Explains address reclamation (the same rule, one level up — an address is reclaimable the instant nothing reachable points to it).
3. Collects reference cycles for free — an unreachable cycle is simply never walked to, regardless of what its members hold onto each other. **Tested**, see §6 below: this holds in both directions — an unreachable cycle is collected immediately, and a cycle that IS reachable from a permanently-unresolved root is correctly kept alive forever, not a bug.

**Implementation consequence:** reachability is computed incrementally, exactly at the two events that can change it (a promise resolving; a self's state being superseded), not on any periodic sweep — introducing a sweep interval would reintroduce a clock into a model that deliberately has none (§5).

### 2.4.1 Pinning (surfaced by testing, not by design discussion)

Prototyping this exposed a real gap: an unpinned, resolved result is reclaimed the instant nothing else references it — including a value the caller computed specifically to observe. **A caller-held pin is a distinct root category from the promise layer** — it represents "the program still wants to read this," independent of whether anything in the causal graph still needs it as an input. Without an explicit pin set, correct final outputs vanish before they can be returned. This needs to be a first-class part of §12, not an afterthought: any GND program's return value(s) are implicitly pinned for the duration the caller holds them.

### 2.5 Resolved nodes stop propagating reachability (surfaced by testing, not by design discussion)

A second rule the design conversation did not anticipate, found only by making garbage collection actually correct in the prototype: **a node that has resolved no longer propagates reachability into its own structural inputs (operands / satisfier).** An unresolved operator still needs its operands to stay alive — it hasn't computed its result yet. A resolved operator is a done value; its old inputs are only kept alive if some *other* still-unresolved edge independently reaches them. Without this rule, a resolved promise's dependents list would keep its entire input history alive forever simply by having once been notified — which defeats the purpose of the reachability law. **Tested**, see §6.

---

## 3. Self kinds

Two new kinds beyond v1's `'leaf` and `'operator`, both still `directive(protocol(procedure))` — no privileged subsystem, consistent with "one substance" (§2 of the original notes).

### 3.1 Promise-self
A self whose directive verification is grounded in a **satisfier's causal reaction**, not a locally-computed procedure result.
- **procedure** — route the satisfier's eventual value to the dependent(s).
- **protocol** — filters whether a given satisfier is valid for a given dependent, before procedure runs.
- **directive** — scope-declares the expected satisfier shape at creation; verifies actual receipt on satisfaction.

Granted a virtual address at creation, before it has a value — literal answer to §12.3.4's "size before value": the size is the cost of the promise's two links (dependent, satisfier), not a future value. **Resolution and root-set removal are the same event.** After resolution, the promise's edge-nature ends (§2.5) — it becomes a plain self. Fan-out (one satisfier, many dependents) is real and supported — **tested at 5-way fan-out, §6**.

### 3.2 Transmitter-self
Compiler-synthesized, still an ordinary self. Relays a single satisfier reaction outward to potentially many dependent edges, each with its own protocol check.
- Synthesized only at genuine structural boundaries (fan-out, cross-register handoff) — simple one-to-one promises need no transmitter.
- Scoped to exactly one beat (§4.2). Nothing in the graph depends on the transmitter itself, so its address is unreachable the instant its beat completes — caught by ordinary reachability with no special-casing. **Tested: confirmed no transmitter node ever persists in the graph, §6.**
- Per-edge failure is isolated — one dependent's failed protocol check drops only that edge's activity, not the promise's or the other dependents'.

---

## 4. Beat semantics (the causal engine)

### 4.1 Redefinition
> **The register is the active causal graph currently undergoing reduction** — not a sequence of passes over a static list. Supersedes §7's "process, not a place," which undersold what the register has become once promises and fan-out exist.

### 4.2 The beat
The atomic unit of execution: one reaction plus every direct consequence of that reaction, including a transmitter's full fan-out to all dependents. No other beat may observe the graph mid-beat. **Tested: in the 5-way fan-out case, all five dependents became ready within the same beat the promise resolved — no dependent was ever notified ahead of its siblings.**

### 4.3 Ordering between independent beats
Two beats with no causal edge between them have no meaningful order under the model, but the engine must still pick a deterministic order — e.g. ascending virtual address — never a scheduling accident. This protects §12.2's "predictable floor" promise: nondeterministic ordering could make physical-layer dedup outcomes differ between runs of the identical program. **Tested: two simultaneously-ready, causally-unrelated promises fired in address order, confirmed via the engine's own trace, §6.**

### 4.4 Reachability checking
Incremental, event-triggered (§2.4's implementation consequence) — computed exactly when a promise resolves or a state is superseded, not on any periodic sweep.

### 4.5 Terminal states — two, not one
- **`stable_pending`** — no beat ready, but the promise layer's root set is non-empty. Legitimately waiting, not stuck.
- **`terminal`** — no beat ready, root set empty. The original §7.2/§10 fixed point.

**Amendment to §10:** the convergence case analysis (descent / fixed-point / oscillating-cycle) needs a fourth leaf: **stalled-on-root** — expected and resolvable the instant its outstanding satisfier fires elsewhere, not a convergence failure. **Tested: a deliberately-never-resolving promise correctly left the engine in `stable_pending`, not `terminal`, at the end of a full stress run, §6.**

### 4.6 Implementation shape
A worklist algorithm: a queue of ready beats, processed one at a time under a deterministic tie-break, each beat's completion triggering an incremental reachability delta. This converges on the same shape as dataflow architectures and actor-model schedulers — not a coincidence; anything with genuine fan-out and asynchronous resolution tends to end up here.

---

## 5. Amendment to §11.2 — timelessness, corrected

"Time exists only at execution" is too strong once causal reactions and beats exist. Causal ordering (before/after, dependency sequence) is real throughout alignment and reduction; what's absent is *duration*, not ordering.

**Corrected statement:** *Metric time exists only at execution. Alignment and reduction possess causal ordering (via beats and the causal graph) but not duration.*

---

## 6. Validation status (Rust prototype, `beat_engine.rs`)

A stress-test engine (`Projects/GND-prototype/gnd_rust/src/bin/beat_engine.rs`) implements the worklist/beat/reachability model above and self-emits its own JSON trace after every beat (no hand-transcription). Five scenario groups run in a single graph:

1. **Depth-4 promise chain** gating an old superseded state — the old state survived exactly through the beats where an unresolved node in the chain could still reach it, and was reclaimed the same beat that node resolved. **PASS.**
2. **5-way fan-out** from one promise — all five dependents independently resolved to the correct satisfier value via real operand reads, within the promise's own beat. **PASS.**
3. **Two simultaneously-ready, causally-independent promises** — fired in deterministic (address) order, as the trace confirms. **PASS.**
4. **Reference cycle, unreachable from any root** — two mutually-referencing nodes, never reachable, collected on the very first garbage-collection pass. **PASS.**
5. **Reference cycle, reachable from a permanently-unresolved root** — same mutual-reference shape as (4), but kept alive for the entire run because a never-resolving promise still reaches it. Engine correctly ends in `stable_pending`. **PASS.**

Two real corrections were found only by making this run correctly, not anticipated in design discussion, and are now folded into §2.4.1 and §2.5 above: the need for an explicit pin set separate from the promise layer, and the rule that resolved nodes stop propagating reachability into their own inputs.

**Not yet tested:** unit of allocation / self cost (§12.3.1–2, still open); provenance after promise resolution; whether the deterministic tie-break rule holds under real (not simulated) concurrency; the finite-depth-to-environment claim (§10.3).

### 6.1 Scale finding: periodic full-graph GC is not the incremental reachability §4.4 promised

A separate stress harness (`stress_v4.rs`) ran the same reachability law at 1,000,000 and 5,000,000 nodes (single promise, wide fan-out) to check whether correctness and performance both hold at real scale, not just at the ~20-node scale of §6's tests.

**Correctness held cleanly at both scales**, in both directions: pinned outputs survived with correct values; unpinned outputs were fully reclaimed (graph shrank to exactly the un-pinned baseline). The reachability law itself is not in question.

**Performance did not scale linearly, and the cause is a real gap, not a tuning problem.** 5x the nodes (1M → 5M) produced 15-20x the runtime, not 5x (measured twice, sandbox and real machine, same shape both times). Root cause, confirmed empirically: §4.4 asserts reachability checking is "incremental, event-triggered... touching only the affected neighborhood." **No version of the prototype has actually implemented this.** Every version (`beat_engine.rs`'s per-beat call, and `stress_v4.rs`'s periodic call) runs a full graph walk from every root and pin, every time it's invoked. At small scale this is invisible. At real scale, `stress_v4.rs`'s own trace shows every periodic GC call in the pinned run freed **zero** nodes — nothing becomes unreachable until the very end, so every one of those full walks was pure overhead, and the total wasted work scales as `(n / gc_interval) × n`.

This means §4.4 currently describes an aspiration, not an implementation. Building genuine incremental reachability — dirty-set propagation from the specific node that changed, rather than a walk from scratch — is real engineering, not attempted in this pass. Until it exists, any claim about GND's memory model scaling should be treated as unproven at real program sizes, even though it's proven correct at small ones.

**Secondary, smaller finding:** even ignoring GC cost, per-beat throughput capped around 90-100k beats/sec on both machines tested, well below what a loop this simple should achieve in Rust. Cause: `run_beat` clones the firing node's `Kind` — which owns a `Vec<Address>` — on every beat, forcing an avoidable heap allocation per beat. Flagged for whoever next does a performance pass; not the bottleneck the GC finding is, but free performance left on the table.

---

## 7. What stays unchanged

- The triad and all four alignment steps (§3.4–§3.6) apply identically to `'leaf`, `'operator`, `'promise`, and transmitter selfs.
- Ordinary direct self-to-self triggering within a beat is untouched; this model only adds structure at genuine relay/fan-out/cross-register boundaries.
- The compile-time floor-and-reservation model (§12.2) is unchanged; this document specifies what happens inside that reservation.
- §11.1 (no structural ceiling above the program) is unaffected.
