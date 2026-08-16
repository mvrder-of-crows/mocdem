# Step 38 — Subproject Registration

## Status: DONE (2026-08-16) — implemented, jail-wired, staged file swapped
in and server restarted, live smoke-tested against the real Blaqplate/
BlaqplateUI pair (see host SESSION_BRIEF.md for the smoke test record).

## Why

Step 37 gives nested projects a filesystem convention (`Projects/<n>/<n>/`)
but no relationship model — `mocdem` has no concept that one project is a
"child" of another. This step adds that relationship as an explicit,
registration-based link, decoupled from physical location.

Motivating case: `Blaqplate` (backend) and `BlaqplateUI` (Expo frontend),
both already scaffolded as independent top-level projects. This step lets
`BlaqplateUI` be registered as a subproject of `Blaqplate` without moving
either on disk, and lets their GitHub repos reflect the same relationship
if the dev chooses a monorepo-style push.

## What to build

### 1. Registration, not location

A project becomes a subproject by being **registered** in the parent's
`.mocdem`, not by being physically nested under it. `mocdem` resolves
"where is subproject X" via a lookup in the parent's `.mocdem`, never by
walking a fixed folder tree. Moving a subproject on disk means updating
one path entry, not restructuring anything.

`.mocdem` (parent) gains:

```json
"subprojects": {
  "BlaqplateUI": {
    "path": "C:\\MoC-DEM\\Projects\\BlaqplateUI",
    "permissions": {
      "child_can_access_parent": false,
      "child_allowed_paths": [],
      "child_denied_paths": []
    },
    "overrides_granted": []
  }
}
```

`.mocdem` (child) gains:

```json
"parent": "Blaqplate",
"inherits": ["root_of_trust_rules", "push_scope", "git_identity"],
"overrides": {}
```

### 2. New commands

- `mocdem project link <parent> <child>` — register an existing project
  as a subproject of another. Writes both `.mocdem` files. Fails if the
  child is already registered elsewhere (a child has exactly one parent).
- `mocdem project unlink <parent> <child>` — remove the registration.
  Does not delete either project; just drops the relationship.
- `mocdem project relink <parent> <child> --path <new_path>` — updates
  the registered path when a subproject moves. This is the "link rewrite"
  function discussed with Sensei — the only supported way to move a
  registered subproject.
- `mocdem init <child> --subproject-of <parent>` — scaffold a brand-new
  project already registered as a child, in one step.
- `mocdem project tree <parent>` — show the registration tree rooted at
  a project (immediate children only, per the single-level accountability
  rule below — does not recurse into grandchildren from the root's own
  command, each parent renders its own children only).

### 3. Access rules (enforced at the jail/write layer, not just documentation)

- **Parent → child:** read + write by default. Writes still go through
  the child's own root-of-trust protections unchanged — a parent writing
  to a child's `mcp_server.py`-equivalent (if the child has one) still
  requires the same staged-file workflow the child would require of
  itself. Parent access never bypasses root-of-trust.
- **Child → parent:** denied by default. Enabled only via the child's
  `.mocdem` (`child_can_access_parent: true`, optionally scoped by
  `child_allowed_paths` / `child_denied_paths`) — dev can grant full
  access, an allowlist, or a denylist.
- **Single-level accountability:** a parent's registration and
  permissions apply only to its immediate child. A grandchild is just
  another project registered as a child of a child — the top-level
  parent has no direct relationship with it and no `mocdem` command
  should imply otherwise.

### 4. Config inheritance with mutual consent on overrides

- On registration, a child inherits `root_of_trust_rules`, `push_scope`
  allowlist, and `git_identity` from the parent's `.mocdem`.
- A child MAY override an inherited value in its own `.mocdem`
  (`overrides` key) — but the override only takes effect if the same key
  also appears in the parent's `overrides_granted` list for that child.
  Absent that grant, `mocdem` ignores the child's override and logs why
  (visible via `mocdem project link --status` or similar, TBD at
  implementation time).
- This is the mutual-consent property: a child cannot unilaterally
  escalate its own permissions or rules by editing only its own config.

### 5. Config drift precedence

- The parent's `.mocdem` is first source of truth. On drift (parent
  config changes after a child's override was already granted), the
  parent's current state wins.
- Re-validation point: `mocdem init --fix` / `mocdem project upgrade`
  (the existing migration engine from Step 37 Phase 2) is the natural
  place to re-check that every child's active override still has a
  matching grant in the parent, and to flag/revoke ones that don't.
  Do not silently let a revoked grant sit unenforced — surface it.

### 6. Push/repo structure

Two supported shapes, dev picks per-subproject via `push_scope`:

- **Monorepo-style:** child pushes as a subtree within the parent's repo
  (reuses Step 37's `git subtree` / `git-filter-repo` push mechanism,
  same direction, applied to a registered child instead of a physically
  nested folder).
- **Independent remotes, linked locally:** child pushes to its own
  remote; the parent-child relationship exists only in `.mocdem`, not on
  GitHub. `mocdem project tree` is then the only place the relationship
  is visible.

## Files to touch

- `project_manifest.py` — extend `.mocdem` schema (`subprojects`,
  `parent`, `inherits`, `overrides`, `overrides_granted`); version bump,
  migration path via the existing `Migration` base class pattern from
  Step 37 Phase 2.
- New `subproject.py` — registration logic, path resolution/lookup,
  permission checks, override-grant validation.
- `cli.py` — new subcommands under the existing `project_app`
  (`link`/`unlink`/`relink`/`tree`), extend `init`'s options for
  `--subproject-of`.
- `jail.py` / wherever write access is currently gated — wire in the
  parent/child access rules from section 3. This is the part that makes
  the model real rather than just a config convention.
- `project_migrations.py` — drift re-validation logic for section 5.
- Root-of-trust files are NOT touched by this step — access rules must
  route through the existing protections, not add a parallel system.

## Implementation decisions (resolved)

- **Path syntax:** `child_allowed_paths` / `child_denied_paths` reuse
  `push_scope`'s existing allowlist syntax rather than a new format.
  Two path-matching DSLs in one config file is unnecessary maintenance
  and cognitive overhead. If `push_scope` syntax proves too narrow for
  jail-level enforcement, extend it in place rather than fork a second
  format.
- **`mocdem project link` with uncommitted child work:** registers only
  metadata, never touches files — but if the child has staged or
  uncommitted work, the command aborts with a clear message unless
  `--force` is passed. Linking changes what rules/config the child
  inherits; silently proceeding over dirty state risks a dev losing
  track of what state they were in when that happened. `--force` is
  for scripted/automated use where this is already accounted for.
- **`mocdem contract` violation class:** yes, add one. An active
  override in a child's config with no matching `overrides_granted`
  entry in the parent is exactly the class of config-vs-reality
  mismatch `contract.py` already exists to catch (see BUG-136). Reuse
  that mechanism instead of building a second surfacing path — new
  violation class, e.g. `UngrantedOverride(child, key)`.

## Done criteria

- `mocdem project link Blaqplate BlaqplateUI` registers the relationship
  without moving either project.
- Parent can read/write into the child; child writes into its own
  root-of-trust files still require the staged-file workflow regardless
  of who initiates the write.
- Child cannot read/write into the parent until explicitly granted in
  the child's `.mocdem`.
- A child override with no matching `overrides_granted` entry in the
  parent is inert and this is surfaced, not silent.
- `mocdem project relink` updates a subproject's registered path with no
  data loss and no change to the child's own git history.
- Regression tests cover: registration, access denial by default,
  access grant (full/allowlist/denylist), override without grant
  (inert), override with grant (active), drift re-validation, relink.
- `mocdem contract`: 0 violations after implementation.
