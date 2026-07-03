# Navigation

Commands for moving around inside the MoC-DEM environment and managing the
directory tree.

---

## mcd

Shell function (defined by `startdev.ps1`) for fast navigation to named targets.
Must be used in the startdev shell — it does not work in an ordinary PowerShell
window.

### Static targets

```
mcd root        # C:\MoC-DEM (or wherever your root is)
mcd cli         # CLI\
mcd tools       # Tools\
mcd logs        # Logs\
mcd secrets     # secrets\
mcd archives    # Archives\
mcd projects    # Projects\
mcd temp        # Temp\
```

### Dynamic targets

```
mcd project DevMCP      # Projects\DevMCP\
mcd tool Git            # Tools\Git\
mcd tool UV             # Tools\UV\
mcd tool Python         # Tools\Python\
```

### List all targets

```
mcd --list
```

Prints all valid static and dynamic targets. Note: there is a known cosmetic
issue where `mcd --list` falls through into a null `Set-Location` call after
printing — the list itself is correct.

### Error behavior

Unrecognised targets print a clear error and do not navigate.

---

## mocdem map

Builds or refreshes `TREE.md` at the root — the live directory structure of the
entire MoC-DEM environment.

```
mocdem map
```

### Patch a specific entry

```
mocdem map update <path> add              # add an entry for <path>
mocdem map update <path> delete           # remove the entry for <path>
mocdem map update <path> rename --new-path <new>   # rename/move the entry
```

These patch commands are mainly used by internal tooling and the filesystem
watcher. For most users, running `mocdem map` without arguments is sufficient.

### Notes

- `TREE.md` is owned by `mocdem map` — never edit it directly
- The filesystem watcher (`startdev.ps1` background process) updates `TREE.md`
  automatically as files change during a session
- Certain directories are excluded from the tree (see `fs.skip_contents` in
  config.json): Archives, Exports, Temp, Logs, dist, build, tool caches

---

## mocdem restart

Closes the current shell and opens a new fully-loaded startdev session.

```
mocdem restart
```

By default, the current window closes after the new one opens.

```
mocdem restart --no-close
```

Keeps the current window open (useful for comparing environments).

---

## mocdem new-shell

Opens a new startdev shell without closing the current one.

```
mocdem new-shell
```

Both windows share the same MoC-DEM root but have independent session state
(env vars, PATH, watcher instances).
