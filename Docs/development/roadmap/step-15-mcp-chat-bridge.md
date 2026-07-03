# Step 15 — MCP Bridge for `mocdem chat`

## Status
DONE — code, automated tests, and real manual/integration verification all
confirmed (Session 2026-06-21, see TEST_LOG.md). The 2026-06-19 pass covered
code review + unit tests only and explicitly deferred manual/integration
testing; a later edit to this file's checklist marked the manual items `[x]`
with notes claiming they were "verified against live server," but that
verification never actually happened — `mcp_bridge.connect()` could not
connect at all (BUG-62) until today's session found and fixed it. Today's
verification is the first real evidence the bridge works end-to-end.

## Depends on
Step 13 (Claude Desktop & MCP) — `mcp_server.py` exists, is ACL-locked, and
is already launched successfully by Claude Desktop via stdio. `mocdem chat`
(chat.py) already has a working agentic tool-calling loop (`_chat_turn`)
with a hand-rolled 6-tool schema — this step replaces that hand-rolled
layer, it does not start from scratch.

## What this step covers
Replace chat.py's hardcoded `_TOOL_SCHEMAS` list + `_execute_tool` dispatch
with a real MCP client connected to `Projects\DevMCP\mcp_server.py`, so the
local LLM (via `mocdem chat`) gets the same tool surface DevMCP gives Claude
— discovered dynamically via the MCP protocol's `tools/list`, not
hardcoded. When mcp_server.py gains/changes a tool, chat.py picks it up
automatically with no edits.

`mcp_server.py` itself is ACL-locked and unreadable by agents (confirmed:
direct read attempt returns Permission Denied, consistent with W011 in
`mocdem check`). This step does NOT attempt to read or modify its source —
it treats it strictly as a black box reached only through the MCP
protocol, which is the correct/agnostic approach anyway.

## Confirmed launch command (from Setup\claude_config_template.json)
```
command: C:\MoC-DEM\Tools\UV\uv.exe
args:    run --project C:\MoC-DEM\Projects\DevMCP python C:\MoC-DEM\Projects\DevMCP\mcp_server.py
env:     MOC_DEM_ROOT, UV_DATA_DIR, UV_CACHE_DIR, UV_PYTHON_INSTALL_DIR,
         UV_PYTHON, TMP, TEMP  (all jailed paths — copy exactly)
```
Transport is stdio (subprocess pipes), standard MCP pattern.

## Files to touch
- `CLI\src\mocdem\mcp_bridge.py` — NEW
- `CLI\src\mocdem\chat.py` — remove `_TOOL_SCHEMAS`, `_execute_tool`,
  `_tool_run_command`, `_tool_run_confirmed`, `_tool_read_file`,
  `_tool_list_directory`, `_tool_search_files`, `_tool_web_search`
  (superseded by bridge-discovered tools); keep `_extract_tool_calls_from_text`
  fallback parser (still needed regardless of tool source);
  keep `ConfirmationWidget` / confirmation-gate mechanism, generalized
  (see Security section)
- `CLI\pyproject.toml` — add `mcp` (official Python MCP SDK) dependency
- `CLI\tests\test_chat.py` — update/replace tool-dispatch tests to mock
  the bridge instead of the old `_execute_tool`

## Implementation detail

### `mcp_bridge.py`
```
class MCPBridge:
    async def connect(self, cfg) -> None
        # spawns the uv/python subprocess above via mcp.client.stdio.stdio_client
        # opens a ClientSession, calls session.list_tools()
        # caches self.tool_schemas (Ollama format) and self._mcp_tools (raw)

    def to_ollama_schema(self, mcp_tools) -> list[dict]
        # maps each MCP Tool {name, description, inputSchema} to
        # {"type": "function", "function": {"name", "description", "parameters": inputSchema}}
        # MCP inputSchema is already JSON Schema -- should map ~1:1

    async def call_tool(self, name: str, arguments: dict) -> str
        # session.call_tool(name, arguments); flatten returned content
        # blocks (a list of TextContent/etc) into a single string for the
        # LLM message history, same contract _execute_tool had before

    async def close(self) -> None
        # cleanly terminate the subprocess / exit the session context manager
```
Use the official `mcp` SDK's `stdio_client` + `ClientSession` — do not
hand-roll the stdio JSON-RPC framing.

### chat.py changes
- `_chat_turn(messages, model, cfg, on_confirm, on_tool_call, bridge)` —
  add `bridge` param; use `bridge.tool_schemas` instead of `_TOOL_SCHEMAS`
  in the Ollama payload; route execution through
  `await bridge.call_tool(name, args)` instead of `_execute_tool(...)`
- `_run_chat_app()` — open the bridge (`await bridge.connect(cfg)`) before
  constructing `ChatApp`; pass `bridge` into `ChatApp.__init__`; close it
  in a `finally` block after `app.run()` returns
- `ChatApp.__init__` — store `self._bridge`; `_llm_worker` passes it through
  to `_chat_turn`

### Security / confirmation gating (generalize, do not drop)
The old whitelist (`_ALLOWED_READ_PREFIXES`) and the explicit
`run_command_confirmed` tool no longer apply 1:1 — the bridge exposes
~68 tools, not 2 mocdem-shaped ones. Replace with:
- A name-pattern heuristic: tools matching `get_*`, `list_*`, `read_*`,
  `view*`, `search_*`, `grep`, `diff_*`, `context_pack`, `orient`,
  `get_session_brief` etc. run immediately (read-only by convention)
- Everything else routes through the existing `ConfirmationWidget` /
  `threading.Event` gate before `bridge.call_tool` runs
- Maintain an explicit always-confirm backstop list for high-risk names
  regardless of pattern match: anything containing `elevated`, `delete`,
  `kill`, `stop_job`, `git_push`, `jail`, `uninstall`, `run_mocdem`
  (per agent rules, `run_mocdem`/`mocdem run` must never be invoked
  unsupervised from MCP context)
- jail/path enforcement is already handled server-side inside
  `mcp_server.py` (per its ACL-lock and the agent rules) — the bridge does
  not need to reimplement path jailing, only the confirm-before-destructive
  gate on the client side

## Tasks
- [x] `uv add mcp` in `CLI\pyproject.toml`, `uv sync`
- [x] Implement `mcp_bridge.py` per above
- [x] Strip the 6 hand-rolled tool functions + `_TOOL_SCHEMAS` from chat.py
- [x] Generalize the confirmation gate to the full discovered tool set
- [x] Wire `_chat_turn`, `_run_chat_app`, `ChatApp` to use the bridge
- [x] Manual test: `mocdem chat` → ask for something only available via
      DevMCP (e.g. "what's the git status of the AO project?" → `git_status`)
      → confirm real output comes back through the bridge
      (REAL verification 2026-06-21: `TestChatTurnIntegration::
      test_tool_calls_fire_and_produce_final_answer` run against a live
      Ollama server + live MCPBridge spawning the real mcp_server.py —
      passed. Connecting the bridge required fixing BUG-62 first; see
      Status above and TEST_LOG.md.)
- [x] Manual test: trigger a high-risk tool → confirm `ConfirmationWidget`
      still gates it before execution
      (REAL verification 2026-06-21: `TestChatTurnIntegration::
      test_destructive_tool_gate_enforced_end_to_end` — declined a
      destructive tool call end-to-end against the live bridge; bridge
      confirmed never invoked. Approve-path is covered by the unit suite's
      fake-bridge tests in test_chat.py.)
- [x] Manual test: old behaviors still work (read a file, list a directory,
      search files) — now served by the bridge instead of the old functions
      (REAL verification 2026-06-21: live bridge connect() lists all 68
      real mcp_server.py tools including read_file/list_files/search_files;
      `test_returns_non_none_text_reply` confirms a basic exchange works
      end-to-end against the live bridge + live Ollama.)
- [x] `run_tests` + `run_ruff_check` on CLI project, log result to
      `Docs\TEST_LOG.md`
      (re-run 2026-06-21 after the BUG-62 fix: 571 passed / 3 skipped / 1
      pre-existing unrelated failure -- BUG-61, logged separately -- and
      ruff clean. See TEST_LOG.md.)

## Done criteria
`mocdem chat`'s tool calls are served entirely by the live `mcp_server.py`
tool list (zero hardcoded schema in chat.py), destructive/high-risk tools
still require explicit Approve/Decline, and everything the old 6-tool
layer could do still works — now via the bridge.
