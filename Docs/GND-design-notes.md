# GND — Core Design Notes

> GND (A Goat and a Donut) is a portable, platform-agnostic application
> runtime. Not an OS — it sits on top of an OS and treats it as the
> universal floor, not a peer it negotiates with constantly.
>
> Status: exploratory, core-first design. This document is about the
> execution model — what the system fundamentally is, made of, and how
> it behaves. Any syntax shown anywhere is illustrative only, a rough
> sketch of the intended conversational *feel*, never a settled grammar.
> The working assumption is that syntax design should follow once the
> core abstraction below is proven sufficient to support it — not
> precede it.
>
> Each section carries an IMPLEMENTATION STATUS line indicating whether
> it is proven by running prototype code, partially implemented, or
> still theoretical. The canonical prototype is
> `C:\MoC-DEM\Projects\GND-prototype\v1.rkt`.

---

## 1. Purpose

GND is a portable, platform-agnostic application runtime sitting
between applications and the underlying operating system:

```
OS → GND → application
```

Its job is to absorb platform-specific concerns — the OS, hardware,
permission models, syscalls — so that anything built on top of it can
stay agnostic: not caring which OS, which runtime, which specific tool,
or which agent is driving it. The goal is a system where a developer
reasons only about *their own program's logic*, while GND itself
absorbs the realistic space of platform/OS irregularity by design, not
as an afterthought (§9).

Core properties GND aims to provide:

- **Platform agnosticism** — programs call what they need, not OS
  primitives. GND maps requirements to concrete implementations.
- **One binary, runs everywhere** — no recompiling or rehashing per
  target. One `.gnd` executable runs on any supported platform.
- **Self-managing memory** — GND calculates a memory floor at compile
  time and manages its own allocation space. The OS sees one process
  with one predictable reservation, not a program grabbing pages
  opportunistically.
- **Smooth runtime** — programs do not degrade under OS traffic, memory
  pressure from other processes, or process contention. GND's
  predictable memory envelope is the mechanism.
- **Efficiency** — the compile-time reduction process resolves
  everything resolvable before execution begins. Nothing that can be
  settled at compile time is left to runtime.

This document is the **core execution model** — what must be correct
and coherent before any surface syntax is worth designing.

---

## 2. The starting claim: everything reduces to one substance

> IMPLEMENTATION STATUS: theoretical. The prototype exercises this
> claim but does not structurally enforce it — a self and an environment
> remain different struct types in code.

Everything in the system — a number, a memory pool, a car, a driver,
an entire program — is the same kind of thing, just at a different
scale or viewed from a different angle. There is no special category
for "primitive values" versus "real objects," no special category for
"tiny instructions" versus "the whole program." One substance, one set
of rules, applied recursively, at every scale, with no exceptions.

The name for this one substance is **the self**.

---

## 3. The self

> IMPLEMENTATION STATUS: partially implemented. The triad is modeled
> as three composed functions. Directive's scope-declaration role is
> implemented as a real first step in v1. Protocol removal is
> implemented (BOUNDED-PLUS). The identity-vs-value gap (§3.7) is
> surfaced and tracked but not resolved — requires §12 (memory model)
> first.

A self is an identity — not a container, not a namespace, not a box
that holds things. It is the thing that makes a statement meaningful
by giving it an owner.

A self is fully defined by exactly three layered procedures, composed
in one direction:

```
self = directive(protocol(procedure))
```

- **procedure** — innermost; defines the raw space of what is
  mechanically conceivable.
- **protocol** — wraps procedure; filters or removes parts of that
  space.
- **directive** — wraps protocol; sets outer scope and verifies the
  named outcome.

This is not three peer fields. It is one identity expressed in three
nested layers. Because protocol and directive are themselves procedures,
and procedures are objects, the recursion is uniform all the way down.

### 3.1 Procedure — what makes something conceivable

> IMPLEMENTATION STATUS: implemented.

Without a procedure, a capability is not *false* — it is **undefined**.
Procedure draws the boundary of what is conceivable at all. Directive
and protocol are statements *about* an action; procedure is what makes
there *be* an action to have a statement about.

### 3.2 Protocol — the wrapper that can remove possibility

> IMPLEMENTATION STATUS: implemented (v1). BOUNDED-PLUS demonstrates
> genuine removal: its protocol erases the capability for sums over a
> declared bound before procedure is ever reached. Prior versions had
> protocol as a pass-through; v1 closes this gap.

Protocol is a **procedure that wraps the base procedure**, with the
power to remove parts of the possibility space entirely. It does not
merely check bounds after the fact — it can erase a capability so
completely that it never becomes reachable.

### 3.3 Directive — scope at the start, verification at the end

> IMPLEMENTATION STATUS: implemented (v1). Both roles are now distinct
> steps. Directive scope-declaration is `directive-scope-check` — the
> explicit first step in alignment. Directive verification is `verify`
> — the explicit last step.

Directive plays two roles:

- **Scope declaration**, fixed first: directive's wording sets the
  outer boundary of what capability space is in play before anything
  runs.
- **Verification**, checked last: directive only checks whether the
  named outcome occurred.

The four alignment steps as implemented in v1:

```
1. directive-scope-check    (directive declares scope)
2. protocol-capability-check (protocol gates within scope; may remove)
3. procedure execution      (grounded at environment)
4. directive-verify         (directive checks outcome)
```

### 3.4 Capability is what directive declares, never what procedure can actually do

> IMPLEMENTATION STATUS: implemented.

Alignment checking never inspects procedure's real capability — it only
reads what directive declares. Any mismatch between declared and real
capability is an **execution-time discrepancy**, never an
**alignment-time concern**.

### 3.5 Protocol checks capability-to-capability, within directive's scope

> IMPLEMENTATION STATUS: implemented.

Protocol's compatibility check is not directive-to-directive — it is
capability-to-capability, within the scope directive already declared.
Secondary capability (ONE-MULTI) correctly changes which operand a
failure is attributed to.

### 3.6 Layered non-redundancy

> IMPLEMENTATION STATUS: implemented.

Each layer checks exactly one concern and trusts every layer beneath
it completely. No layer re-litigates a question already settled below.

### 3.7 Identity vs. value — open gap

> IMPLEMENTATION STATUS: surfaced and tracked, not resolved. v1 assigns
> every self a unique id. Produced selfs receive a fresh id each time —
> even when the value matches a prior self. ONE is self#3, TWO is
> self#4, but 1+2 produces self#13. The gap is visible; closing it
> requires the memory model (§12) first.

The design calls a self "an identity." Every implementation treats
produced selfs as copyable values — freshly allocated on each
production. This is an open contradiction between theory and code,
not resolvable at the self-model level alone.

---

## 4. Object

> IMPLEMENTATION STATUS: implemented. Kind is an explicit declared
> field (`'leaf`) in v1 — not inferred from procedure arity.

An object is a self in its **anchoring** form: static, the thing being
referenced. Objects never act directly — only instructions act, with
reference to a self.

---

## 5. Instruction

> IMPLEMENTATION STATUS: implemented. The `instruction` struct carries
> op, a, b — where a or b may themselves be instructions (nesting).
> The operand sum type (self OR instruction) is explicit.

An instruction is a self in its **acting** form: the self in motion,
composing other selfs together into intent, condition, and action. It
is the only thing in the entire model that does anything.

**Instructions are made of selfs.** An instruction's actual substance,
at every layer, is selfs composed together.

---

## 6. Object and instruction are one substance, two abstractions

> IMPLEMENTATION STATUS: theoretical. The prototype has `self` and
> `instruction` as separate struct types — the "one substance" claim
> is enforced only by discipline, not the type system.

Object and instruction are **one substance — the self — viewed through
two necessarily different abstractions**:

- **Object** — the self at rest: anchored, an identity statements
  attach to.
- **Instruction** — the self in motion: composing other selfs together.

This distinction is load-bearing: alignment requires something *acting*
checked against something *anchored*. Both abstractions are
scale-independent — an instruction has the same shape whether it is a
single `if/then` or an entire program; an object has the same shape
whether it is a resource or a city.

---

## 7. Register

> IMPLEMENTATION STATUS: implemented — and structurally enforced.
> There is no `register` value anywhere. The Rust port makes this a
> compile-time guarantee via move semantics. This is the one section
> where the code is more faithful than the design's prose.

The register is **the process by which selfs in their acting form
(instructions) get checked against selfs in their anchored form
(objects)**, repeatedly, until nothing further can be resolved. It is
not a data structure. It has no existence independent of the
instructions currently undergoing reduction.

### 7.1 The reduction loop

> IMPLEMENTATION STATUS: implemented. Multi-pass, structural collapse,
> drop propagation through nesting all work. Real convergence machinery
> (§10) not implemented — only flat tripwires.

```
1. Load raw instructions
2. Syntax check (once only)
3. Alignment check — four steps per instruction (§3.3)
4. Sort + map concurrency
5. Alignment check again
6. Repeat 4→5 to fixed point
```

Collapsing is structural, not semantic. A fully-resolved cluster
collapses into a single node for the next pass. Collapse does not
destroy structure — the underlying graph remains, read directly at
execution.

### 7.2 Terminal instruction — still undergoing validation

> IMPLEMENTATION STATUS: partially implemented. Terminal self produced
> correctly. Two-stage environment check (§8) not implemented.

The register terminates in exactly one instruction — the program in its
fully reduced form. Still validation, not execution. A single alignment
failure anywhere drops the entire activity. The environment check, once
passed, is final and binding.

---

## 8. The full pipeline, and the environment as a two-stage check

> IMPLEMENTATION STATUS: partially implemented. Stages 1–3 and stage 5
> are implemented. Stage 4 (environment alignment against a
> platform-agnostic capability surface) is not — execution grounds
> directly at ADD-ENV with no intermediate capability layer.

```
instruction-level alignment
        ↓
register reduction
        ↓
terminal instruction
        ↓
environment alignment      ← NOT YET IMPLEMENTED
        ↓
execution                  ← implemented
```

### 8.1 Environment alignment is not OS-specific

Environment alignment must be checked against a platform-agnostic
capability surface, not any concrete OS directly. The pipeline at this
stage has two sub-steps:

```
program ↔ platform-agnostic capability surface
                    ↓
        capability surface ↔ concrete OS
```

Platform-specific representation differences (ext4/NTFS/APFS for
"persistent storage") are absorbed at the capability layer. Logical
impossibilities (2TB RAM on an 8GB machine) are never absorbed.

The check must pass against all targeted platforms by default. A
developer may explicitly narrow scope to a single target platform,
in which case only that simulated environment needs to pass.

### 8.2 The environment as universal floor

> IMPLEMENTATION STATUS: implemented structurally, not as a triad.
> ADD-ENV and VALUE-ENV are the grounding primitives, given a distinct
> struct type from `self` — the open question of whether the
> environment genuinely fits the triad shape is unresolved and
> explicitly flagged in v1.

The environment is the base case every recursive alignment chain
bottoms out at. At sufficient depth, a primitive object's procedure
is not another instruction to resolve — it is something the
environment (ultimately, the hardware) simply does. The environment
check at the top of a program and the grounding of a primitive
comparison are the same concept at different scales.

---

## 9. Design obligation: absorb irregularity, don't expose it

> IMPLEMENTATION STATUS: theoretical.

GND must handle OS-level irregularities — signals, preemption, resource
exhaustion, permission quirks — as part of its own built-in behavior.
The developer reasons only about their own program's logic. The
capability-layer mapping (§8.1) lives here: GND's job to maintain the
mapping from capability surface to concrete implementation per platform,
not the program's.

---

## 10. Convergence

> IMPLEMENTATION STATUS: tripwires only. `MAX-DEPTH 50` and
> `MAX-PASSES 100` are flat constants. The convergence argument below
> is theoretical — none of it is implemented.

### 10.1 The cap is a self, measured by two quantities

- **A** — total unresolved alignment obligations, recursive to the
  environment floor.
- **B** — current depth of in-flight recursive expansion.

A strictly decreases across any pass that collapses something. B is
always bounded (the environment is the floor).

### 10.2 Three cases — two derived, one reduced to cycle-detection

1. **Pass collapses something** → well-founded descent. Derived.
2. **Fixed point** → convergence. Derived.
3. **Topology changes, nothing collapses** → splits into:
   - Strictly increasing A → provably never converges. Derived.
   - Constant A, oscillating → finite topology guarantees a detectable
     cycle. Derived via cycle-detection.

### 10.3 The foundational prerequisite — unproven

Everything depends on every recursive alignment chain reaching the
environment floor in **finite depth**. Plausible but not proven.

---

## 11. Two questions that resolved

### 11.1 No structural ceiling above "the program"

GND only ever knows one ceiling: whatever register it is currently
reducing. Multiple programs coordinate through the OS floor (the only
structurally singular and shared thing), not through any GND-tracked
concept above the program.

### 11.2 Time exists only at execution

The directive/protocol/procedure nesting is a structural, logical
relationship — not a chronological sequence. The entire register,
alignment, and environment-alignment process is timeless by design.
Time enters only at execution, where real change occurs.

---

## 12. The memory model — the real foundation

> IMPLEMENTATION STATUS: not implemented. The prototype runs on the
> host language's memory manager. This is the most important design
> gap: the memory model must precede the self model in the design
> order.

### 12.1 Why the self concept is kept, and why it doesn't come first

GND needs selfs to calculate the memory floor. But selfs cannot be
designed properly until it is known what they live inside. Design
order: **memory model first.**

### 12.2 The program memory model

At compile time, GND walks the full instruction graph and derives a
**floor** — the minimum memory the program could possibly need. That
floor is handed to the OS upfront as a single reservation. At runtime,
GND owns that space and manages it internally. The OS never sees a
self — only one process with one memory reservation and one predictable
growth curve.

Three runtime conditions:

- **OS has space** → GND grows the reservation transparently.
- **OS is tight** → developer-declared policy (compress, defer, cap).
- **OS has nothing** → developer-declared policy (block, shed, exit
  cleanly). The program does not crawl to a halt.

**Startup guarantee:** if the OS cannot satisfy the floor, the program
does not start. Same fail-loud posture as alignment failure.

**Consequence for other programs:** GND programs do not compete for
pages opportunistically. Memory behavior is predictable from the
outside — other programs on the same machine do not slow GND programs
down, because GND claimed what it needed before execution began.

### 12.3 Four questions the memory model must answer

1. **Unit of allocation** — page-based, self-based, or something else?
2. **Self cost** — what does each kind of self (leaf, operator,
   promise-self) cost to allocate?
3. **Collapse policy** — when a cluster collapses, where do the
   intermediate selfs go? Stack, heap, or novel?
4. **Promise-self** — a self guaranteed to be produced by a known
   instruction. Has a size before a value. Size must come from the
   triad (directive declares what gets produced). Currently undefined.

### 12.4 Connection to identity-vs-value (§3.7)

Whether a produced self is a fresh allocation (value semantics) or a
stable uniquely-addressable identity (identity semantics) depends
entirely on what the internal allocator provides. The memory model is
not downstream of the self model — it is underneath it.

### 12.5 Design order going forward

1. **Memory model** — unit, cost, collapse policy, promise-self, floor.
2. **Capability layer** — platform-agnostic surface (§8), of which
   memory is one capability.
3. **Self model** — constrained by what selfs cost and where they live.
4. **Everything else** — alignment, register, convergence — already
   substantially derived but resting on a memory model that doesn't
   exist yet.

---

## 13. Remaining open threads

- **Concurrency keywords (`then`, `when`, `after`)** — belong entirely
  to the execution stage per §11.2. Not yet formalized.
- **Finite-depth-to-environment (§10.3)** — foundational prerequisite
  for convergence. Unproven.
- **Environment triad** — does the environment genuinely fit the same
  `directive(protocol(procedure))` shape as every other self? Flagged
  in v1 (separate struct type) but not settled.
- **Capability layer shape (§8.1)** — what capability categories exist,
  how a program declares requirements in capability terms, how the
  mapping to concrete OS implementations is maintained per platform.
  The next concrete design surface after the memory model.
- **Identity-vs-value (§3.7)** — surfaced and tracked in v1. Requires
  memory model first.

---

## 14. Theory vs. implementation — reconciliation

| Design claim | v1 status |
|---|---|
| Self = directive(protocol(procedure)) | Implemented as three composed functions |
| Kind is explicit, not inferred | Implemented (kind field, 'leaf/'operator) |
| Directive scope-declaration (first role) | Implemented (directive-scope-check, step 1) |
| Protocol as removal from possibility space | Implemented (BOUNDED-PLUS) |
| Directive verification (second role) | Implemented (verify, step 4) |
| Capability = declared only, never real | Implemented (admits? reads declared list) |
| Operand is a sum type (self OR instruction) | Implemented (resolved? + instruction?) |
| Register is a process, not a place | Implemented — structurally enforced in Rust |
| Structural collapse | Implemented |
| Drop propagates through nesting | Implemented |
| Execution at environment only | Implemented |
| Environment re-derives to catch lies | Implemented |
| Self is an identity | Surfaced only — id field tracks it; gap not closed |
| Environment fits same triad as selfs | Unresolved — separate struct type in code |
| Two-stage environment alignment (§8) | Not implemented — no capability surface layer |
| Multi-platform must-pass-all check | Not implemented |
| Convergence machinery (§10) | Tripwires only — theory not implemented |
| Memory model (§12) | Not implemented — host language allocator used |
| Capability layer (§8.1) | Not implemented — undefined |
| Time only at execution (§11.2) | Correct by construction in the prototype |

The design is ahead of the code in: environment alignment, convergence,
memory model, and capability layer. The code is ahead of the design in:
register-as-process (Rust enforces it; design only describes it) and
identity tracking (code makes the gap visible; design only names it).
The most important next design work — the memory model (§12) — has no
prototype counterpart yet at all.

---

*This document captures core execution-model thinking only. It is not a
syntax specification, not an implementation plan, and not a commitment
to build anything on this timeline. Any syntax shown is illustrative
only — syntax design follows once the core abstraction is proven.*
