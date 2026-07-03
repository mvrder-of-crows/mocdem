# Tools

Commands for installing environment tools (Node, QEMU, etc.), managing manifests,
registering custom executables, and browsing available sources.

---

## mocdem install (environment tool)

Install a tool from a manifest source.

```
mocdem install node
mocdem install llm
mocdem install ffmpeg
```

MoC-DEM searches configured manifest sources (user directory, then Scoop
buckets) to find the tool. After download and extraction, `mocdem learn <tool>`
runs automatically to generate the project-type manifest.

### Preview before installing

```
mocdem install node --plan
```

Shows the install plan (download URLs, destination path, env vars, post-install
steps) without downloading anything.

### Skip confirmation prompt

```
mocdem install node --yes
mocdem install node -y
```

Skips the "Proceed? [Y/n]:" prompt. Use this for scripted or agent-driven
installs.

### Install multiple tools

```
mocdem install node ffmpeg
mocdem install node ffmpeg --yes
```

Each tool is installed sequentially.

### Install from a manifest file

```
mocdem install --in C:\path\to\manifest.json
```

Install directly from a specific manifest file rather than searching sources.

### Pin a version

```
mocdem install node@20.0.0
```

Installs a specific version if the manifest source supports version pinning.

### Mandatory tools

`python`, `uv`, and `git` are mandatory — they cannot be uninstalled via
`mocdem` because the CLI itself depends on them.

---

## mocdem tools list

List all installed tools with version, status, path, and size.

```
mocdem tools list
```

---

## mocdem tools update

Re-download and reinstall a tool to its latest version.

```
mocdem tools update uv
mocdem tools update git
```

**Warning:** This is destructive — the old version is replaced.

---

## mocdem list-tools

List all tool manifests (built-in and user-registered).

```
mocdem list-tools
```

Shows: check code, tool name, whether the exe is currently installed.

---

## mocdem add-tool

Register a tool that's already on disk (no download needed).

### From an exe path

```
mocdem add-tool curl --exe "C:\MoC-DEM\Tools\Git\usr\bin\curl.exe"
mocdem add-tool curl --exe "...\curl.exe" --display "cURL" --env CURL_HOME=C:\... --path C:\...\bin
```

`--env KEY=VALUE` adds an environment variable to the tool's manifest.
`--path <dir>` adds the directory to `PATH` when a startdev session loads.

### From a manifest file

```
mocdem add-tool mytool --from C:\MoC-DEM\Temp\mytool-manifest.json
```

The manifest JSON is copied into `Tools\manifests\`.

---

## mocdem remove-tool

Remove a tool's manifest. Does not delete the tool's files from `Tools\`.

```
mocdem remove-tool curl
mocdem remove-tool mytool
```

Mandatory tools (`python`, `uv`, `git`) are refused with a clear error.
Non-existent tool names exit with a clear error.

---

## mocdem tool-versions

List available versions of a managed tool.

```
mocdem tool-versions python
mocdem tool-versions node
mocdem tool-versions git
```

---

## mocdem install-tool

Install an alternate version of a managed tool alongside the current one.

```
mocdem install-tool python@3.11.0
```

Installs to `Tools\Python\versions\3.11.0\`.

---

## mocdem use

Switch the active version of a tool.

```
mocdem use python@3.11.0              # switch globally
mocdem use python@3.11.0 --in DevMCP  # pin for one project only
mocdem use python --default           # revert to environment default
mocdem use python --default --in DevMCP  # clear project pin
```

---

## mocdem sources

Manage manifest sources (where `mocdem install` looks for tools).

```
mocdem sources list
```

Shows all configured sources: user (local), scoop-main, scoop-extras, java.

```
mocdem sources add <url>
mocdem sources remove <name>
```

**Known limitation (BUG-17):** Added sources may not persist correctly across
sessions. Verify with `mocdem sources list` after adding.
