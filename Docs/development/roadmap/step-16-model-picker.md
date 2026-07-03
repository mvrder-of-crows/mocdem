# Step 16 — Model Picker (visible picker + slash command)

## Status
IMPLEMENTED + TESTED (automated UI coverage); live Ollama smoke pending when server is reachable.

## Depends on
Step 15 (MCP bridge) complete and verified — model switching should not be
layered on top of the soon-to-be-replaced tool dispatch. Build order
confirmed with user: bridge first, then this.

## What this step covers
Let the user change the active Ollama model mid-session in `mocdem chat`,
two ways at once (user's explicit choice — not either/or):
1. A visible picker widget in the chat UI
2. A `/model <name>` slash command typed directly into the input box

Conversation history is preserved across a model switch — switching models
does not reset `self._messages`.

## Files to touch
- `CLI\src\mocdem\chat.py` — `ChatApp` (new widget + handler),
  `_ChatInput`/`_submit` (slash command parsing), `_APP_CSS` (picker styling
  — coordinate with step 17's redesign, this step can use placeholder
  styling that step 17 will restyle)

## Implementation detail

### Picker widget
- Use Textual's built-in `Select` widget, mounted near the status bar
  (e.g. in a small `Horizontal` alongside or above `#status-bar`)
- Populate options at `on_mount` by calling the existing
  `_run_mocdem_captured("llm list", cfg)` helper and parsing model names
  out of its output (reuse, don't reimplement Ollama listing)
- `on_select_changed` handler → calls `self.switch_model(value)`

### Slash command
- In `_ChatInput.on_key` (or a new check inside `ChatApp._submit`):
  if the trimmed input starts with `/model `, do NOT append to
  `self._messages` / do NOT call the LLM — parse the model name after the
  space, call `self.switch_model(name)`, clear the input box, return early
- Bare `/model` with no argument → show current model in the chat log
  instead of erroring

### `ChatApp.switch_model(name: str)`
- If `name` not in the picker's known model list: print a
  `[yellow]Note:[/yellow]` line in the chat log (warn, don't block —
  consistent with `llm.use()`'s existing leniency) and proceed anyway
- Update `self._model`, call `self._update_status()` so the status bar
  reflects the change immediately
- Do NOT clear or alter `self._messages`
- Log the switch: one line via `observer.record` similar to the existing
  pattern, e.g. `command="mocdem chat /model"`,
  `action=f"Switched active model to '{name}' mid-session."`

### Persistence decision
User chose **session-only** switching. Mid-chat switches do not write
`tools.llm.chosen_model` to config.json. The active conversation history is
preserved and sent normally with the next request, just using the newly
selected model.

## Tasks
- [x] Add `Select` widget + mount point in `ChatApp.compose()`
- [x] Populate picker options from `llm list` at `on_mount`
- [x] Wire `on_select_changed` → `switch_model`
- [x] Add `/model <name>` parsing in input handling, with bare `/model`
      showing current model
- [x] Implement `switch_model()` per above (session-only persistence)
- [x] Automated mounted-UI test: switch via picker, confirm model updates and
      history is intact
- [x] Automated mounted-UI test: switch via `/model <name>`, same checks
- [x] Automated unit test: `/model nonexistent-model` warns, doesn't crash,
      and keeps history intact
- [x] `run_tests` + `run_ruff_check`, log result to `Docs\TEST_LOG.md`

## Done criteria
User can switch models via dropdown or `/model <name>` without restarting
`mocdem chat`; the switch is reflected in the status bar and used for the
next LLM call; conversation history survives the switch; an invalid model
name produces a clear warning instead of a crash.
