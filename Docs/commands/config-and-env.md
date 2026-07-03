# Config & Environment

Commands for reading, changing, and validating configuration. Also covers
environment variables, secret loading, and the warning-suppression system.

---

## mocdem config show

Print the full `config.json` as formatted JSON.

```
mocdem config show
```

All paths shown will reflect the actual root of your installation — not any
hardcoded value.

---

## mocdem config get

Read a single value using dot-notation.

```
mocdem config get paths.root
mocdem config get tools.uv.exe
mocdem config get tools.llm.framework
mocdem config get tools.llm.chosen_model
mocdem config get meta.version
mocdem config get learning.depth
```

Unknown keys exit with code 1 and a clear error message.

---

## mocdem config set

Write a single value using dot-notation.

```
mocdem config set learning.depth ADVANCED
mocdem config set learning.enabled true
mocdem config set tools.llm.chosen_model qwen2.5-coder:14b
```

Boolean strings (`true`/`false`) are coerced to JSON booleans automatically.

**Protected keys** cannot be changed via `config set` — they require manual
editing with `mocdem config edit`:

- `paths.root`, `paths.cli`, `paths.tools`, `paths.projects`, `paths.logs`,
  `paths.temp`
- `jail.path`
- `mcp_servers`

Attempting to set a protected key prints a clear rejection and exits 1.

---

## mocdem config validate

Check that all paths in `config.json` resolve to existing locations.

```
mocdem config validate
```

Prints a pass/fail table. Any path that doesn't exist is flagged. Run this
after manually editing `config.json`.

---

## mocdem config edit

Open `config.json` in an editor.

```
mocdem config edit
```

Uses your configured editor, falling back to Notepad. After the editor closes,
a reminder to run `mocdem config validate` is shown.

---

## mocdem env show

List all `MOC_DEM_*` environment variables and their current values, plus
`UV_DATA_DIR`, `UV_CACHE_DIR`, `UV_PYTHON_INSTALL_DIR`, `TMP`, `TEMP`.

```
mocdem env show
```

---

## mocdem env check

Confirm that all required environment variables are set for this session.

```
mocdem env check
```

Reports any missing variables clearly. All variables should be set
automatically by `startdev.ps1` — if any are missing, re-sourcing
`startdev.ps1` (or running `mocdem restart`) fixes it.

---

## mocdem load-env

Load secrets from `secrets/.env` into the current shell session.

```
mocdem load-env
```

Variables are injected into the current process only — they are not persisted
after the session ends. The `secrets/` directory is git-ignored automatically.

Format of `secrets/.env`:

```
API_KEY=abc123
DATABASE_URL=postgresql://...
```

---

## mocdem ignore

Suppress specific check warnings from `mocdem check` output.

### List suppressed codes

```
mocdem ignore list
```

### Suppress a warning

```
mocdem ignore add W008
mocdem ignore add W007 W010        # add multiple at once
```

### Remove a suppression

```
mocdem ignore remove W008
```

### Clear all suppressions

```
mocdem ignore clear
```

### See suppressed codes in check output

```
mocdem check --all
```

Shows suppressed codes with status `SKIP` rather than hiding them entirely.

---

## Config key reference

See [reference/config-keys.md](../reference/config-keys.md) for a full table
of every config.json key, its type, default value, and whether it is protected.
