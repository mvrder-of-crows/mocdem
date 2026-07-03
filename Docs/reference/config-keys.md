# Config Keys

Every key in `config.json`, with its type, description, and whether it is
protected (cannot be changed via `mocdem config set`).

Read any value: `mocdem config get <key>` (dot-notation)
Write a value: `mocdem config set <key> <value>` (non-protected keys only)
See full config: `mocdem config show`

---

## meta

| Key | Type | Description |
|-----|------|-------------|
| `meta.name` | string | Always `"MoC-DEM"` |
| `meta.version` | string | Config schema version (e.g. `"1.0.0"`) |
| `meta.description` | string | Human-readable description |
| `meta.created` | string | Date the environment was created |
| `meta.last_updated` | string | Date config was last changed |

---

## paths ⚠️ Protected

All `paths.*` keys are protected except `paths.logbook_archive_dir`, `paths.elevated_log`,
`paths.session_brief`, `paths.tree`, `paths.bugs`, and `paths.config_dir`.

| Key | Description |
|-----|-------------|
| `paths.root` ⚠️ | Environment root (e.g. `C:\MoC-DEM`) |
| `paths.tools` ⚠️ | `<root>\Tools` |
| `paths.projects` ⚠️ | `<root>\Projects` |
| `paths.archives` | `<root>\Archives` |
| `paths.secrets` | `<root>\secrets` |
| `paths.logs` ⚠️ | `<root>\Logs` |
| `paths.sessions` | `<root>\Logs\sessions` |
| `paths.temp` ⚠️ | `<root>\Temp` |
| `paths.tool_cache` | `<root>\Tools\.cache` |
| `paths.cli` ⚠️ | `<root>\CLI` |
| `paths.setup` | `<root>\Setup` |
| `paths.logbook` | Full path to `Logbook.md` |
| `paths.logbook_archive_dir` | Where rotated logbooks go |
| `paths.elevated_log` | Full path to `Logs\elevated.log` |
| `paths.session_brief` | Full path to `SESSION_BRIEF.md` |
| `paths.tree` | Full path to `TREE.md` |
| `paths.bugs` | Full path to `Bugs.json` |
| `paths.config_dir` | `<root>\Config` |
| `paths.tool_overrides` | `<root>\Config\tool_overrides.json` |
| `paths.installed_tools` | `<root>\Config\installed_tools.json` |

---

## tools

| Key | Type | Description |
|-----|------|-------------|
| `tools.python.exe` | string | Path to `python.exe` |
| `tools.python.version` | string | Installed Python version |
| `tools.uv.exe` | string | Path to `uv.exe` |
| `tools.uv.data_dir` | string | UV data directory |
| `tools.uv.cache_dir` | string | UV cache directory |
| `tools.git.exe` | string | Path to `git.exe` |
| `tools.git.cmd_dir` | string | Git `cmd\` directory (added to PATH) |
| `tools.vscode.exe` | string | Path to `code.cmd` |
| `tools.vscode.data_dir` | string | VSCode portable data directory |
| `tools.vm.enabled` | bool | Whether VM support is enabled |
| `tools.vm.engine` | string | VM engine name (default: `"qemu"`) |
| `tools.vm.exe` | string | Path to `qemu-system-x86_64.exe` |
| `tools.vm.vms_dir` | string | Path to `Projects\VMs` |
| `tools.llm.framework` | string | LLM framework name (default: `"ollama"`) |
| `tools.llm.chosen_model` | string | Model to use by default |
| `tools.llm.default_model` | string | Fallback model if chosen is unavailable |
| `tools.llm.available_models` | array | List of known models with size/RAM info |
| `tools.llm.ollama.exe` | string | Path to `ollama.exe` |
| `tools.llm.ollama.home` | string | Ollama home directory |
| `tools.llm.ollama.models_dir` | string | Where models are stored |
| `tools.llm.ollama.host` | string | Server bind address (default: `"127.0.0.1"`) |
| `tools.llm.ollama.port` | int | Server port (default: `11434`) |
| `tools.node.exe` | string | Path to `node.exe` |
| `tools.node.npm` | string | Path to `npm.cmd` |
| `tools.node.npx` | string | Path to `npx.cmd` |

---

## learning

| Key | Type | Description |
|-----|------|-------------|
| `learning.enabled` | bool | Whether learning/teach features are on |
| `learning.depth` | string | `BEGINNER`, `INTERMEDIATE`, or `ADVANCED` |
| `learning.teach_command_enabled` | bool | Whether `mocdem teach` is enabled |
| `learning.recap_on_session_end` | bool | Auto-recap when session ends |
| `learning.logbook_sections.action` | bool | Log `[ACTION]` entries |
| `learning.logbook_sections.learn` | bool | Log `[LEARN]` entries |
| `learning.logbook_sections.concept` | bool | Log `[CONCEPT]` entries |
| `learning.logbook_sections.elevated` | bool | Log `[ELEVATED]` entries |
| `learning.logbook_sections.warn` | bool | Log `[WARN]` entries |

---

## logbook

| Key | Type | Description |
|-----|------|-------------|
| `logbook.path` | string | Full path to `Logbook.md` |
| `logbook.format` | string | Format (always `"markdown"`) |
| `logbook.append_only` | bool | Whether the logbook is append-only |
| `logbook.auto_log_actions` | bool | Auto-append on every `mocdem` command |
| `logbook.entry_format` | string | Template for log entries |

---

## check

| Key | Type | Description |
|-----|------|-------------|
| `check.ignored_warnings` | array | List of W-codes to suppress (managed by `mocdem ignore`) |
| `check.scaffold_projects` | array | Projects that must be healthy for W007 to pass |

---

## security

| Key | Type | Description |
|-----|------|-------------|
| `security.secrets_dir` | string | Path to `secrets\` |
| `security.secrets_gitignored` | bool | Whether `secrets\.gitignore` exists |

---

## fs (filesystem)

| Key | Type | Description |
|-----|------|-------------|
| `fs.collapse_threshold` | int | Max entries before TREE.md collapses a dir |
| `fs.skip_dirs` | array | Directories excluded from watcher and map |
| `fs.skip_contents` | array | Directories shown in tree but without contents |
| `fs.archive_exclude` | array | Patterns excluded from `mocdem archive` |
| `fs.export_exclude` | array | Patterns excluded from `mocdem export` |

---

## projects

| Key | Type | Description |
|-----|------|-------------|
| `projects.active` | array | Names of active projects |
| `projects.user` | array | Projects created by the user (subset of active) |
| `projects.archived` | array | Filenames of archived project zips |

---

## manifest_sources

An array of manifest source definitions:

```json
{
  "name": "user",
  "type": "local",
  "path": "C:\\MoC-DEM\\Tools\\manifests\\user"
}
```

```json
{
  "name": "scoop-main",
  "type": "scoop-bucket",
  "raw_base": "https://raw.githubusercontent.com/ScoopInstaller/Main/master/bucket"
}
```

Managed by `mocdem sources add/remove/list`.

---

## validate

| Key | Type | Description |
|-----|------|-------------|
| `validate.soft_tools` | object | Tools that emit warnings (not errors) if missing |
| `validate.warn_paths` | array | Config path keys that only warn if missing |
| `validate.protected_keys` | array | Keys that `mocdem config set` refuses to write |

---

## state (auto-managed — do not edit)

| Key | Description |
|-----|-------------|
| `state.initialized` | Whether the environment has been initialized |
| `state.last_check` | Timestamp of last `mocdem check` |
| `state.last_session` | Timestamp of last session end |
| `state.active_secrets` | Secrets currently loaded in session |
| `state.learning_mode` | Whether learning mode is active |
| `state.session_start_time` | When the current session started |
