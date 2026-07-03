# Archive & Git

Commands for archiving and restoring projects, and for running git operations
across projects using the portable Git.

---

## Archive

### mocdem archive list

Show all existing archives.

```
mocdem archive list
```

Archives live in `Archives\` and follow the naming pattern
`<project>_<date>.zip`.

---

### mocdem archive project

Archive a project: zip it, remove the live directory, and deregister it from
`config.json projects.active`.

```
mocdem archive project MyApp
mocdem archive project --in MyApp       # preferred targeting pattern
mocdem archive project MyApp --yes      # skip confirmation prompt
```

After archiving:
- `Projects\MyApp\` is removed
- `Archives\MyApp_<date>.zip` exists
- `mocdem status` no longer lists MyApp

---

### mocdem archive restore

Restore an archived project.

```
mocdem archive restore MyApp
mocdem archive restore MyApp_2026-07-01.zip   # also accepts full filename
```

After restoring:
- `Projects\MyApp\` is re-created from the zip
- MyApp is re-added to `config.json projects.active`
- `mocdem status` lists MyApp again

Non-existent archive names exit with a clear error.

---

## Git

These commands use the portable Git in `Tools\Git\` — not any system-installed
Git.

### mocdem git status

Show git status across all projects that have a git repo.

```
mocdem git status
```

Projects without a git repo are skipped gracefully.

---

### mocdem git run

Run any git command in the context of a specific project.

```
mocdem git run MyApp init
mocdem git run --in MyApp status
mocdem git run MyApp add .
mocdem git run --in MyApp commit -m "initial commit"
mocdem git run MyApp log --oneline
mocdem git run MyApp push origin main
```

The `--in <project>` form is preferred. Both positional (`git run MyApp <cmd>`)
and flag-based (`git run --in MyApp <cmd>`) forms work.

Non-existent project names exit with a clear error.

**Known limitation (BUG-26/27):** Git passthrough has known issues with
some argument combinations. If a command fails unexpectedly, run git directly
from a `mcd project <Name>` shell.

---

### mocdem git pull-all

Pull latest changes in all active projects that have a remote configured.

```
mocdem git pull-all
```

Projects with no remote are skipped gracefully (no crash).

---

## Notes on the portable Git

The portable Git is installed to `Tools\Git\` by the installer. It is added to
`PATH` automatically by `startdev.ps1`, so `git` commands also work directly in
the startdev shell without going through `mocdem git run`.

Git identity (username and email) is set during Phase 6 of `install.ps1`. To
change it later:

```
mocdem git run <project> config user.name "Your Name"
mocdem git run <project> config user.email "you@example.com"
```
