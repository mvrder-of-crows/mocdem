# Step 33 — Docs

## Status
DONE — 2026-07-02

Docs tree written. All commands, flags, config keys, and check codes documented.
Known limitations and bugs carried from step files as caveats. See Docs/ tree.

## Depends on
Steps 01-32 complete. Every command, subcommand, and flag combination has
been exercised in the test scaffold and confirmed working (or explicitly
documented as deferred/manual-only/limited). Renumbered from Step 14 to
Step 33 (2026-06-26) so it runs last, after all other roadmap steps —
docs should be written against the final, settled feature set rather than
an early snapshot.

## What this step covers
Writing the official MoC-DEM user documentation, grounded entirely in what
was actually verified in steps 01-13 — not in aspirational behavior from
the source code. Anything marked DEFERRED, MANUAL ONLY, or with caveats in
earlier steps must carry that caveat into the docs.

## Inputs
- step-01-install.md through step-13-claude-desktop-mcp.md (all checkboxes
  and notes)
- Logbook.md entries generated during testing (recap output is a good
  starting point for "what actually happened")
- config.json from the test scaffold (as a reference for real key names/values)
- Existing source comments / docstrings in CLI commands, where they clarify
  intent

## Proposed documentation structure
Docs\ (C:\MoC-DEM\Docs\)
- index.md / README.md — overview, philosophy, quick start
- installation.md — from step-01 (install.ps1 phases, startdev, verifier)
- getting-started.md — first session walkthrough (check, status, mcd, map)
- commands\
  - navigation.md       (step-02)
  - security.md         (step-03)
  - config-and-env.md   (step-04)
  - logbook-and-session.md (step-05)
  - llm.md              (step-06)
  - tools.md            (step-07)
  - projects.md         (step-08)
  - archive-and-git.md  (step-09)
  - export.md           (step-10)
  - vm.md               (step-11, with limitations noted if deferred)
  - kill-and-troubleshooting.md (step-12)
- claude-desktop-integration.md (step-13)
- reference\
  - command-index.md — every command/subcommand/flag in one table, with
    one-line description and link to its section
  - config-keys.md — every config.json key, what it does, valid values,
    whether it's protected
  - check-codes.md — every W0xx check code, what it means, how to resolve,
    how to ignore it

## Tasks
- [ ] Draft index.md / README.md — what MoC-DEM is, who it's for, core concepts
      (root, scaffold, projects, tools, manifests, jail, learn)
- [ ] Draft installation.md from step-01 results
- [ ] Draft getting-started.md — a short guided first session
- [ ] Draft each commands\*.md file from the corresponding step file,
      converting test checklists into command reference + examples
- [ ] Draft reference\command-index.md — full table, cross-link to sections
- [ ] Draft reference\config-keys.md from config.json + step-04 results
- [ ] Draft reference\check-codes.md from step-01/step-04 check output
- [ ] Draft claude-desktop-integration.md from step-13
- [ ] Cross-check every documented command against its step file — remove
      or caveat anything not actually confirmed working
- [ ] Add a "Known Limitations" section listing anything DEFERRED or
      MANUAL ONLY (e.g. vm if QEMU unavailable, llm run/chat interactivity,
      Claude Desktop if not installed)
- [ ] Review pass: read through as a brand-new user — confirm install →
      first project → first tool → first export reads as a coherent path
- [ ] Final pass: spelling, consistent terminology (root vs scaffold vs
      environment), consistent command formatting

## Done criteria
Full Docs\ tree exists, every command and flag from the roadmap is
documented with accurate, tested examples, limitations are clearly called
out, and a new user can follow getting-started.md end-to-end successfully
in a fresh scaffold.
