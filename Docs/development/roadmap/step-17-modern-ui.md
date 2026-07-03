# Step 17 — Modern Terminal-Chic UI Redesign

## Status
DONE — verified live (screenshot reviewed, tests/lint clean)

## Depends on
Step 16 (model picker) complete — the picker and slash command need to
exist before their final styling is locked in. Build order confirmed with
user: bridge → picker → this.

## What this step covers
Redesign `chat.py`'s `_APP_CSS` and chat-log rendering for a "polished
terminal-chic" feel — dark background, monospace-native (Textual apps are
always monospace, nothing to choose there), sharp/square borders (Textual's
default — no border-radius support, which fits this aesthetic naturally),
a single deliberate accent color instead of the current mix of Textual's
default `$warning`/`$success`/`$accent`, tightened spacing, and a
redesigned status bar + `ConfirmationWidget` that match the new picker
from step 16.

## Files to touch
- `CLI\src\mocdem\chat.py` — `_APP_CSS`, `ChatApp.compose`,
  `post_assistant_message`, `_post_user_message`, `post_tool_line`,
  `post_error`, `_status_text`, `ConfirmationWidget.compose`

## Implementation detail

### Palette
- Background: near-black (e.g. `#0d0d0f` / `#0a0a0c`) instead of Textual's
  default theme background
- Single accent color carried throughout (status bar model name, picker
  selection highlight, assistant message marker) — proposed: a desaturated
  cyan or green (terminal-classic), final hex to be picked during
  implementation and shown to user for approval before locking in
- Reduce competing colors: current code uses `$accent` (you),
  `$success` (assistant), `$warning` (confirmation border), `$error`
  (errors), `$text-muted` (tool calls/reason) — keep semantic separation
  but pull all from one consistent custom palette rather than Textual's
  default theme colors, so the look is intentional rather than "default
  Textual app"

### Borders / structure
- Keep `solid` borders (already square — no rounding needed/available)
  but make them consistent: confirmation widget, input area, and the new
  model picker should all use the same border weight/color family
- Add a thin top divider above the input area using a border rather than
  a color block, reinforcing the "sharp lines, not filled blocks" feel

### Message log prefixes
Replace the current `[bold cyan]You[/bold cyan]` / `[bold green]Assistant[/bold green]`
header-style lines with compact terminal-prompt-style markers, e.g.:
```
❭ you
❭ assistant
```
or a plain `>`/`#` prompt-character style — exact glyph/wording is a
cosmetic decision to confirm with the user during implementation (show 2-3
options live in the running app rather than guessing once and redoing it)

### Status bar
- Extend `_status_text()` to show: model name (already there), a short
  hint that `/model` or the picker can be used, and the thinking indicator
  — keep it one line, don't crowd it
- Visually tie the status bar's color to the same accent used elsewhere

### ConfirmationWidget
- Restyle border color to match the new palette (currently hardcoded to
  `$warning`) while keeping it visually distinct enough to not be missed
- Keep Approve/Decline buttons functionally identical — styling only

## Tasks
- [x] Pick and confirm accent color + background with user (quick visual
      check, not a guess locked in blind) — amber `#e0a85f` on `#0a0a0c`
- [x] Redesign `_APP_CSS` palette, borders, spacing
- [x] Redesign chat-log line prefixes (confirm exact glyphs with user) —
      `❭ you` / `❭ assistant`, confirmed over `>`/`#`
- [x] Redesign `ConfirmationWidget` styling
- [x] Redesign status bar layout/copy
- [x] Take a screenshot of a running session (`DevMCP:screenshot`) for
      visual review before calling this done
- [x] `run_tests` + `run_ruff_check`, log result to `Docs\TEST_LOG.md`

## Done criteria
`mocdem chat` has a cohesive dark, sharp-bordered, single-accent visual
identity across the chat log, status bar, input area, model picker, and
confirmation widget; reviewed via screenshot and approved by the user.
