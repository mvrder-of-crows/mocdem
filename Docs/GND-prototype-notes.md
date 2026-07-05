# GND — Prototype Notes

> Companion to `GND-design-notes.md`. That document is the theory with
> implementation-status markers; this one records what was actually
> built, run, and learned. Section references point into
> `GND-design-notes.md`.
>
> GND (A Goat and a Donut) — `goatndonut` on GitHub.
> File extension: `.gnd`

---

## 1. Prototype history

### v0 (Racket, single-instruction)
First proof that the spine is real. Implemented: self as struct with
triad fields, alignment as two checks (capability, verification),
environment as grounding base case, the §3.4 trust gap (alignment
passes on shape, execution catches lies via environment re-derivation).

### v0.2 (Racket, reduction as process)
Extended v0 with: reduction as a genuine process (no register value,
just a step and a driver), structural collapse (resolved instruction →
produced self), multi-pass to a fixed point on nested computations,
correct drop propagation through nesting (inner failure drops whole
activity, not trapped in sub-branch).

### v0.2 ports (Python, C, Rust)
Same model, same five test cases, three languages. All produced
identical behavior. Each language surfaced different blind spots (§4).
The Rust port validated "register is a process, not a place" via move
semantics — the compiler enforced what was previously only a convention.

### v1 (Racket, gaps closed) — current canonical version
Closes three gaps identified by comparing v0.2 against the design
notes:

- **GAP 1 CLOSED:** Directive scope-declaration is now a real, explicit
  first step (`directive-scope-check`), separate from protocol's check.
  Prior versions had only directive's verification role.
- **GAP 2 CLOSED:** Protocol now genuinely removes from the possibility
  space. `BOUNDED-PLUS` refuses operands whose sum exceeds a declared
  bound — capability erased before procedure ever runs.
- **GAP 3 SURFACED:** Identity tracking added (id field on every self).
  ONE is self#3, TWO is self#4, and `1+2` produces self#13 — a fresh
  identity every time. Visible contradiction of "a self is an identity."
  Not closed — requires the memory model (§12) first.

---

## 2. File locations

All under `C:\MoC-DEM\Projects\GND-prototype\`:

- `v0.rkt` — original single-instruction Racket prototype.
- `v0_2.rkt` — reduction-as-process, multi-pass, collapse.
- `gnd.py` — Python port of v0.2.
- `gnd.c` / `gnd_c.exe` — C port of v0.2.
- `gnd_rust/` — Rust/cargo port of v0.2.
- `v1.rkt` — **canonical current version.**

Toolchains (all portable via MoC-DEM `Tools\`): Racket v9.2, Python
3.12.9, GCC (MinGW-W64) 16.1.0, Cargo 1.96.0.

---

## 3. v1 test cases and expected behavior

```
case 1: 1 + 2 (plain PLUS)
  → aligns, executes, produces self#N (3), fixed point

case 2: (1 + 2) + 3 (nested, plain PLUS)
  → two-pass: 1+2→3, 3+3→6, fixed point

case 3: 1 + a (directive-scope fails)
  → [directive-scope] a cannot act as 'math_value' -- drop

case 4: (1 + a) + 3 (inner drop propagates)
  → inner drop propagates through nesting, whole activity drops

case 5: 1(multi) + a (secondary capability, §3.5)
  → fails on 'a', not on '1' -- correct attribution

case 6: 1 +[<=10] 2 (BOUNDED-PLUS, within bound)
  → protocol permits, executes, fixed point

case 7: 3 +[<=10] 8 (BOUNDED-PLUS, exceeds bound)
  → [protocol-removal] 3+8=11 exceeds bound 10 -- drop
  → GAP 2 CLOSED: protocol erased the capability; procedure never ran

case 8: identity tracking
  → ONE=self#3, TWO=self#4, produced 3=self#13 every run
  → GAP 3 SURFACED: value semantics, not identity semantics
```

---

## 4. What each language taught (ports of v0.2)

### Racket
Best for inspecting the model. The triad really is three composed
functions. Weakness: frictionless enough to hide assumptions (arity
introspection for leaf detection, dynamic dispatch hiding sum-type
decisions).

### Python
Ported almost without friction. Useful as a fast logic sanity check;
useless for finding hidden assumptions. The `inspect.signature` hack
for leaf detection is its one tell.

### C
Forced three things explicit that dynamic languages blurred: kind must
be declared (no arity introspection), operand is a sum type (explicit
tagged union), captured state is a field (no closures). Best for seeing
the skeleton. Memory leaks freely.

### Rust — best overall fit
"Register is a process, not a place" maps exactly onto move semantics.
`reduction_step` consumes the current state — the compiler enforces
what all other languages only described.

Ownership forced the identity-vs-value question: clone or borrow when
substituting a produced self? The answer was clone — exposing that the
implementation treats selfs as values while the design calls them
identities. No other language made this visible.

**Recommendation:** build GND in Rust. Ownership-as-identity is the
central hard problem ahead (§3.7), and Rust is the only language that
won't let the implementer lie to themselves about it.

---

## 5. Blind spots surfaced across all versions

### 5.1 Kind must be declared, not inferred
v1 closes this: `kind` is an explicit field (`'leaf` or `'operator`),
no arity introspection.

### 5.2 An operand is a sum type
v1 closes this: `resolved?` checks the explicit kind field;
`instruction?` checks the struct type.

### 5.3 Selfs are treated as values, not identities
v1 surfaces this explicitly: every self has a unique id, logged on
production. The gap is now visible. Not closed — requires §12 first.

### 5.4 Two overlapping notions of kind
Rust flagged the self's `kind` field as never read by the reduction
logic, which dispatched on the Node enum variant instead. v1 partially
addresses this by making `resolved?` use the kind field explicitly —
but the deeper question (does kind live on the self, on the operand
wrapper, or both for different reasons?) is not yet resolved.

---

## 6. What the prototype has proven vs. what remains aspirational

**Proven (running code, identical across languages):**
- Self as triad of composed functions
- Explicit kind declaration (v1)
- Directive scope-declaration as real first step (v1)
- Protocol as genuine removal from possibility space (v1)
- Capability = declared only, never real procedure behavior
- Operand as explicit sum type
- Reduction as a process — structurally enforced in Rust
- Structural collapse
- Drop propagation through nesting
- Execution at environment only, with environment re-derivation
- Identity tracking that makes the value/identity gap visible (v1)

**Not yet implemented (aspirational):**
- Two-stage environment alignment (§8)
- Multi-platform must-pass-all check (§8)
- Real convergence machinery (§10)
- Memory model / internal allocator (§12)
- Capability layer shape (§8.1)
- Identity semantics for selfs (§3.7) — requires memory model first
- Environment as a full self with triad (open question, §2)

**Most important next design work:** the memory model (§12). It is the
foundation under everything else and has no prototype counterpart yet.
Until it exists, "a self is an identity" remains a claim the code
contradicts, and every self cost and floor calculation is an IOU.

---

## 7. v2 — beat semantics stress test (Rust, `beat_engine.rs`)

Companion prototype, not a replacement for v1. Where v1 tests the
triad/alignment pipeline on `'leaf`/`'operator`, `beat_engine.rs`
(`gnd_rust/src/bin/beat_engine.rs`, run via `cargo run --bin
beat_engine`) tests the memory-model addendum in
`GND-memory-and-causal-model.md`: promise-selfs, transmitter fan-out,
beat semantics, and reachability-based reclamation. It self-emits its
own JSON trace after every beat rather than relying on hand-transcribed
output — a deliberate fix after a first attempt at this manually
produced a visualizer whose data didn't match what the engine actually
did.

### Stress scenarios and results

1. **Depth-4 promise chain** gating an old superseded state (`A0`,
   value 10, superseded by `A1`=999). PASS — `A0` survived exactly
   through the beats where `P3` (unresolved, reachable from the chain)
   could still reach it, freed the same beat `P_final` resolved.
2. **5-way fan-out** from one promise. PASS — all five dependents
   independently resolved to the satisfier's real value via genuine
   operand reads, within the promise's own beat.
3. **Two simultaneously-ready, causally-independent promises**
   (`promise_a`, `promise_b`). PASS — fired in deterministic (address)
   order per the engine's own trace, confirming the tie-break rule
   holds in code, not just on paper.
4. **Reference cycle, unreachable from any root** (`nodeX`/`nodeY`).
   PASS — collected on the very first garbage-collection pass, despite
   mutual reference. Reachability, not refcounting, correctly has no
   cycle-leak failure mode.
5. **Reference cycle, reachable from a permanently-unresolved root**
   (`nodeP`/`nodeQ`, via `promise_stalled`). PASS — same mutual-reference
   shape as (4), but correctly kept alive for the entire run, since
   `promise_stalled` never resolves. Engine correctly ends in
   `stable_pending`, not `terminal`.

All 9 assertions pass on the current version. Full addresses and beat
log in the binary's own stdout output; the self-emitted `trace.json`
carries the same data machine-readably for the future graph-trace
visualizer.

### GAPS SURFACED, not anticipated by the design discussion that preceded this prototype

- **Pinning.** First run of the fan-out test failed silently — both
  dependents resolved to the correct value, then were garbage-collected
  in the very next pass, because nothing referenced them. The
  reachability law was working exactly as specified; what was missing
  was an explicit statement that a caller's desired *output* is a
  distinct root category from the promise layer. Without a `pinned`
  set, a correct answer vanishes before anything can read it. Folded
  into the design doc as §2.4.1.
- **Resolved nodes must stop propagating reachability into their own
  inputs.** Needed to make GC terminate correctly rather than have a
  resolved promise's dependents list keep its entire input history
  alive forever just by once having mattered. Folded into the design
  doc as §2.5.

Both are the same category of finding as v1's GAP 3 (identity
tracking) — theory didn't predict them; making the thing actually run
correctly did.

### Next steps
- Wire the self-emitted `trace.json` into an actual step-through debug
  visualizer (prototype HTML shell exists outside the repo; needs
  porting in and pointed at real trace files instead of a hardcoded
  array).
- Test the deterministic tie-break rule under real (not simulated)
  concurrency — this run has no true parallelism, so the claim is only
  validated for the single-threaded worklist case so far.
- Unit of allocation / self cost (§12.3.1–2) remain untested and open.

---

## 8. v4 — scale stress test (Rust, `stress_v4.rs`), and what it broke

Direct follow-up to §7, at 50,000x the node count. GPT was asked
independently to stress-test the beat engine at 10,000,000 nodes
(`Temp/gnd.rs`) before this section was written. Running that file first —
deliberately, before touching anything — is what surfaced the first real
finding below.

### What running `Temp/gnd.rs` found

It hung. `run_beat()` called a full-graph JSON snapshot
(`snapshot_json`) on every single beat — O(n) work per beat, n beats,
so O(n²) overall. Clearing the trace string immediately after didn't
help; the O(n) snapshot cost had already been paid. At 10,000,000
nodes this is roughly 10¹⁴ operations and would not finish in any
reasonable time. GPT's version did fix one real thing worth keeping —
a `queued: HashSet<Address>` to make worklist membership O(1), replacing
the O(n) `.contains()` check `beat_engine.rs` was still using — but the
tracing mechanism itself, built specifically for debugging, is what was
fatal at scale.

### `stress_v4.rs`: what was fixed to make a real run possible

- Adopted the `queued` HashSet fix.
- Removed per-beat full-graph tracing entirely; this harness measures
  throughput and correctness only, not a debuggable per-beat log
  (`beat_engine.rs` remains the tool for that, at the scale it's
  actually usable at).
- Made `collect_garbage()` periodic (every `gc_interval` beats) instead
  of per-beat.

### Results, run twice — sandbox and the real machine, same shape both times

| n | gc_interval | pin_outputs | time | beats/sec |
|---|---|---|---|---|
| 1,000,000 | 50,000 | true | ~11-12s | ~84-94k |
| 1,000,000 | 50,000 | false | ~9-10s | ~97-107k |
| 5,000,000 | 100,000 | true | ~181-260s | ~19-28k |

**Correctness held cleanly in both directions at both scales**: pinned
outputs survived with the correct value; unpinned outputs were fully
reclaimed (graph shrank to exactly the un-pinned baseline, zero
leftover). The reachability law itself is not in question.

**Performance did not scale linearly — 5x the nodes cost 15-20x the
runtime.** Root cause, confirmed by the harness's own counters: every
periodic GC call in the pinned run freed exactly 0 nodes. Nothing
becomes unreachable until the very end, so every one of those full
walks — and there are `n / gc_interval` of them — was pure overhead
over an ever-larger live graph. Total wasted work scales as
`(n / gc_interval) × n`. This means the "incremental, event-triggered"
reachability claimed in `GND-memory-and-causal-model.md` §4.4 has never
actually been implemented in any version of the prototype — every
version does a full walk, just at different frequencies. Logged as
**BUG-109**.

**Secondary finding:** baseline throughput, even ignoring GC cost, caps
around 90-100k beats/sec on both machines tested — well below what a
loop doing trivial integer addition should hit in Rust. Cause:
`run_beat()` clones the firing node's `Kind` (which owns a
`Vec<Address>`) every beat, an avoidable heap allocation. Not the
bottleneck BUG-109 is; free performance left for a later pass.

### Why this matters beyond this one file

This is the same category of result as v1's GAP 3 (identity tracking)
and §7's pinning/resolved-propagation findings: a claim written in
prose survived unchallenged until something was actually run at the
scale where it mattered. §4.4's incremental-reachability claim was
written before any prototype existed to test it, sounded right, and
was simply never true of the code that got built under it. Design
documents should probably stop asserting scalability properties that
haven't been measured — this section exists so the next person doesn't
trust that line without re-checking it against BUG-109's status.
