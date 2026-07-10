# Check Codes

`mocdem check` runs a set of W-code checks and prints a summary table.
Each check is either PASS, WARN, or FAIL.

- **PASS** — check passed, no action needed
- **WARN** — something worth noting; environment still usable
- **FAIL** (hard fail) — environment cannot be used until this is resolved
- **SKIP** — check is suppressed (`mocdem ignore add <code>`)

Run `mocdem check` to see current status.
Run `mocdem check --all` to include suppressed codes.
Suppress a code: `mocdem ignore add W0xx`

---

## W000 — winget

| | |
|-|-|
| **Checks** | winget (Windows Package Manager) is available |
| **Status on fresh install** | PASS |
| **If WARN/FAIL** | Install winget from the Microsoft Store or the winget GitHub releases |
| **On Linux/macOS** | Row is omitted entirely — not checked, not shown, `winget` never invoked |

---

## W001 — Python mandatory manifest

| | |
|-|-|
| **Checks** | `Tools\manifests\python.json` exists |
| **Status on fresh install** | May not appear if manifest is missing (see note) |
| **If WARN** | Run `mocdem learn python` to generate the manifest |

**Note:** W001/W002/W003 do not appear on a fresh scaffold if the manifest
files don't exist yet. Run `mocdem learn python uv git` after installing the
LLM to generate them.

---

## W002 — UV mandatory manifest

| | |
|-|-|
| **Checks** | `Tools\manifests\uv.json` exists |
| **If WARN** | Run `mocdem learn uv` |

---

## W003 — Git mandatory manifest

| | |
|-|-|
| **Checks** | `Tools\manifests\git.json` exists |
| **If WARN** | Run `mocdem learn git` |

---

## W004 — secrets/.gitignore

| | |
|-|-|
| **Checks** | `secrets\.gitignore` exists (protecting secrets from git) |
| **Status on fresh install** | PASS (created by Phase 2 of install.ps1) |
| **If WARN** | Create `secrets\.gitignore` containing `*` to exclude all secrets from git |

---

## W005 — Logbook.md

| | |
|-|-|
| **Checks** | `Logbook.md` exists at `paths.logbook` |
| **Status on fresh install** | PASS |
| **If WARN** | Create an empty `Logbook.md` at the root |

---

## W006 — Environment variables

| | |
|-|-|
| **Checks** | All required `MOC_DEM_*` environment variables are set |
| **Status on fresh install** | PASS (set by startdev.ps1) |
| **If WARN** | Re-source `startdev.ps1` or run `mocdem restart` |

---

## W007 — DevMCP project health

| | |
|-|-|
| **Checks** | `Projects\DevMCP` exists and is healthy (has a Python manifest) |
| **Status on fresh install** | WARN until `mocdem learn python` has run |
| **If WARN** | Run `mocdem learn python` to generate `Tools\manifests\project-types\python.json` |

---

## W008 — LLM framework

| | |
|-|-|
| **Checks** | The configured LLM framework is installed (`tools.llm.framework` exe exists) |
| **Status on fresh install** | WARN (Ollama not installed) |
| **If WARN** | Run `mocdem install llm` |
| **Safe to suppress?** | Yes, if you don't plan to use LLM features: `mocdem ignore add W008` |

---

## W009 — jail.json valid

| | |
|-|-|
| **Checks** | `jail.json` exists and is valid JSON |
| **Status on fresh install** | PASS |
| **If FAIL** | jail.json is missing or corrupt. Restore from a snapshot or re-run Phase 13 of install.ps1 |

---

## W010 — elevated.py lock state

| | |
|-|-|
| **Checks** | `elevated.py` is ACL-locked |
| **Status on fresh install** | WARN until `mocdem jail lock` is run |
| **If WARN** | Run `mocdem jail lock -f elevated` |
| **Safe to suppress?** | If you are actively developing and need to modify elevated.py: `mocdem ignore add W010` |

---

## W011 — mcp_server.py lock state

| | |
|-|-|
| **Checks** | `mcp_server.py` is ACL-locked |
| **Status on fresh install** | WARN |
| **Known limitation** | Locking mcp_server.py causes it to disconnect (it can't read its own file when ACL-locked). Left unlocked by default. |
| **Safe to suppress?** | Yes: `mocdem ignore add W011` |

---

## W012 — jail.json lock state

| | |
|-|-|
| **Checks** | `jail.json` is ACL-locked |
| **Status on fresh install** | WARN |
| **Known limitation** | Locking jail.json directly (BUG-01) may cause a deadlock. |
| **If WARN** | Run `mocdem jail lock` to lock all three files (the `jail.json` file itself may be skipped due to BUG-01) |

---

## Suppressing a warning

If you've consciously accepted a condition and don't want it to appear in
normal `mocdem check` output:

```
mocdem ignore add W008
```

The code will still appear as `SKIP` in `mocdem check --all`. Remove the
suppression at any time:

```
mocdem ignore remove W008
```

---

## Check fails at startup

If `mocdem check` hard-fails (non-WARN status), the preflight blocks further
work until the issue is resolved. Common resolutions:

- W009 FAIL → restore `jail.json` from a snapshot
- Path resolution failures → run `mocdem config validate` to identify bad paths
- Missing mandatory tools → re-run `install.ps1` for the affected phase
