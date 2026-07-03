# Step 31 — Tool Install Plan Preview

## Status
TODO

## Depends on
BUG-67 (multi-component install) — this step should be designed alongside
BUG-67 or immediately after it, so the plan output comes from the same
manifest structure that drives the install. Building the preview before
BUG-67 is resolved would require designing the manifest schema twice.

## What this step covers
Before installing a tool (especially a complex, multi-archive one), `mocdem install`
shows a plan: what it's about to download, where it will go, what env vars
will be registered, what manifests will be generated, and what the rollback
behaviour is if something fails. The user (or agent) can review and confirm
before anything is downloaded.

This transforms `mocdem install` from a "just run it and hope" operation into
an auditable, predictable action — consistent with the security and portability
contracts.

## New behaviour
```
> mocdem install postgresql

Tool Install Plan: postgresql
==============================
  Source (1 of 2)    https://get.enterprisedb.com/postgresql/...zip
                     → Tools\PostgreSQL\  (extract: postgresql-18/)
  Source (2 of 2)    https://github.com/pgvector/pgvector/...zip
                     → Tools\PostgreSQL\share\extension\  (overlay)

  Exe path           Tools\PostgreSQL\bin\psql.exe
  Env vars           PGDATA=Tools\PostgreSQL\data
                     PATH += Tools\PostgreSQL\bin

  Post-install       mocdem learn postgresql
  Manifest           Tools\manifests\user\postgresql.json  (will be generated)

  Rollback           If install fails: Tools\PostgreSQL\ will be removed.
                     Env vars will not be modified if registration fails.

Proceed? [Y/n]
```

## New flag
```
mocdem install <tool> --plan     -- show plan only, do not install
mocdem install <tool>            -- show plan, prompt to confirm, then install
mocdem install <tool> --yes      -- skip confirmation (non-interactive / agent use)
```

The existing `--yes` / non-interactive path is unchanged for agents — the
plan is shown but confirmation is auto-accepted. This preserves the current
MCP/agent workflow.

## Plan data source
The plan is derived entirely from the tool manifest's `source`, `exe_path`,
`env_vars`, and `post_install` fields — plus the multi-component `components`
list added by BUG-67. The `plan()` function reads the manifest and formats
a structured plan dict; the renderer formats it for display.

```python
# CLI/src/mocdem/install_tool.py (extend)

def plan(tool_name: str, cfg: dict) -> dict:
    """
    Return a structured plan dict for installing a tool.
    Does not download or modify anything.
    """
    manifest = project_types.load_tool_manifest(tool_name, cfg)
    return {
        "tool": tool_name,
        "sources": _resolve_sources(manifest, cfg),
        "exe_path": platform_resolver.resolve(manifest.get("exe_path", "")),
        "env_vars": manifest.get("env_vars", {}),
        "post_install": manifest.get("post_install", []),
        "manifest_path": str(Path(cfg["paths"]["tools"]) / "manifests" / "user" / f"{tool_name}.json"),
        "rollback": _describe_rollback(manifest, cfg),
    }
```

## Files to touch
- `CLI/src/mocdem/install_tool.py` — add `plan()` function, add confirmation
  prompt before install, add `--plan` and `--yes` flags
- `CLI/src/mocdem/cli.py` — wire `--plan` and `--yes` flags to `install` command
- `CLI/src/mocdem/observer.py` — log plan views and install confirmations
- `Projects/DevMCP/mcp_server.py` — update `install_tool` DevMCP tool to
  return plan data before executing, pass `auto_confirm=True` for agent use.
  Staged-file workflow.

## Implementation detail
The confirmation prompt must be skippable via `--yes` for all non-interactive
callers (agents, CI, scripted installs). Never block on stdin in an MCP context.

The rollback description is a prose string generated from the manifest — e.g.
"If install fails: Tools\\PostgreSQL\\ will be removed." The actual rollback
logic (Step 11 already handles some of this for QEMU) should be made consistent
across all tool types as part of BUG-67.

## Done criteria
- `mocdem install <tool> --plan` prints the plan without downloading anything.
- `mocdem install <tool>` prints the plan and prompts before proceeding.
- `mocdem install <tool> --yes` prints the plan and proceeds without prompting.
- Plan output includes: sources with target dirs, exe path, env vars,
  post-install steps, manifest path, rollback description.
- Unit tests cover `plan()` for both single-source and multi-component tools
  (using mock manifests).
- `run_tests` + `run_ruff_check` pass.
