# Step 13 — Claude Desktop & MCP

## Status
TODO

## Depends on
Step 01 complete — test scaffold installed and bootable via startdev.ps1.
Ideally run after steps 02-12 so there's real project/tool/manifest state
for the MCP tools to operate on during the smoke test.

## What this step covers
Connecting Claude Desktop to the TEST SCAFFOLD's MCP server (not the source
C:\MoC-DEM environment), confirming the config sync mechanism works, and
exercising a handful of DevMCP tools end-to-end through Claude Desktop
against the test environment.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Background
startdev.ps1 syncs a claude_desktop_config.json template into
%APPDATA%\Claude, pointing the MCP server entry at the *current* root.
When booted from the test scaffold, this should point at
C:\MoC-DEM\Archives\MoC-DEM-Test, not C:\MoC-DEM.

## Commands / actions tested

### Pre-check
- [ ] Note current %APPDATA%\Claude\claude_desktop_config.json contents
      (back up if it currently points at the source C:\MoC-DEM env)
- [ ] Confirm Claude Desktop is installed (step 01 noted it was not found —
      install it now if testing this step, or document as deferred)

### startdev config sync (test scaffold)
- [ ] Boot/re-source startdev.ps1 from C:\MoC-DEM\Archives\MoC-DEM-Test
- [ ] Phase output confirms "Claude Desktop config synced" (or equivalent)
- [ ] Open %APPDATA%\Claude\claude_desktop_config.json
- [ ] Confirm the DevMCP server entry's command/args/cwd point at
      C:\MoC-DEM\Archives\MoC-DEM-Test\... (NOT C:\MoC-DEM\...)
- [ ] Confirm any env vars in the MCP entry (e.g. MOC_DEM_ROOT) also point
      at the test scaffold

### Restart Claude Desktop
- [ ] Fully quit Claude Desktop (including background process / tray icon)
- [ ] Relaunch Claude Desktop
- [ ] Open a new chat, confirm DevMCP tools are listed/available
      (look for the same tool names used throughout this roadmap:
      run_command, read_file, write_file, list_files, etc.)

### Smoke test DevMCP tools against the test scaffold
- [ ] read_file on a known test-scaffold path (e.g. config.json) → returns
      content reflecting the TEST scaffold's config (paths.root = ...Test)
- [ ] list_files on Projects\ → shows test scaffold's projects
      (TestPy/TestNode if not yet archived from earlier steps)
- [ ] run_mocdem (or run_command) "mocdem status" → output reflects test
      scaffold state, not source environment state
- [ ] get_session_brief / read_logbook → reflects Logbook.md from the
      TEST scaffold (C:\MoC-DEM\Archives\MoC-DEM-Test\Logs\Logbook.md or
      wherever Logbook.md lives in that scaffold)
- [ ] write_file a small test file into the test scaffold's Temp\ via
      Claude Desktop → confirm it lands in the TEST scaffold, not source
- [ ] Clean up the test file

### Cross-check isolation
- [ ] Confirm no DevMCP tool call accidentally touched C:\MoC-DEM (source)
      paths — spot check a couple of source files for unexpected
      modification timestamps
- [ ] mocdem check (run from test scaffold shell) still shows expected
      results consistent with prior steps — confirms MCP activity didn't
      desync config.json

### Restore original config (if needed)
- [ ] If the source C:\MoC-DEM environment is actively used for development
      with its own Claude Desktop connection, restore the original
      claude_desktop_config.json (or re-run startdev.ps1 from C:\MoC-DEM)
      so the dev environment's MCP connection is restored afterward

## Notes
- If Claude Desktop is not installed and installing it is out of scope for
  this test pass, mark this step DEFERRED and document the config-sync
  mechanism in Docs based on code inspection of startdev.ps1 + the template,
  noting that live verification is pending.
- This step is inherently a bit invasive (touches global Claude Desktop
  config) — take the pre-check backup step seriously.

## Done criteria
startdev.ps1 correctly points claude_desktop_config.json at the booted
scaffold's root. Claude Desktop, once restarted, lists DevMCP tools and
all smoke-tested tools operate against the TEST scaffold's files/state,
with no cross-contamination of the source C:\MoC-DEM environment. Original
config restored afterward if applicable.
