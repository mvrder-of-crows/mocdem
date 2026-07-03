# Step 07 — Tool Management

## Status
DONE (partial — node skipped, sources add not persisting BUG-17, install command wrong BUG-12; see TEST_LOG)

## Depends on
Step 06 complete — Ollama installed, python + node manifests exist.

## What this step covers
Installing tools into MoC-DEM, registering custom tools, managing manifests,
tool versions, and manifest sources. Tests the full tool lifecycle from
discovery to removal.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mocdem install (environment tool)
- [ ] mocdem install node              → Node.js installed to Tools\Node\
- [ ] mocdem learn node auto-runs after install
- [ ] Node manifest written to Tools\manifests\
- [ ] mocdem list-tools                → node shown with version + path
- [ ] startdev re-sourced → node in PATH

### mocdem tools list
- [ ] Lists all tools with version, status, size, path
- [ ] Shows UV, Python, Git (mandatory) + Node (just installed)

### mocdem tools update
- [ ] mocdem tools update uv           → re-downloads latest UV
- [ ] UV version confirmed after update
- [ ] mocdem tools update git          → re-downloads latest Git
- [ ] WARN: update is destructive — confirm old version replaced

### mocdem list-tools
- [ ] Lists all registered manifests (built-in + user)
- [ ] Shows check_code, name, exe status (installed / not installed)

### mocdem add-tool (--exe mode)
- [ ] Identify a portable exe already in Tools\ (e.g. 7za.exe if present, or use Git\usr\bin\curl.exe)
- [ ] mocdem add-tool curl --exe "...\curl.exe"
- [ ] Manifest written to Tools\manifests\curl.json
- [ ] mocdem list-tools → curl shown
- [ ] startdev re-sourced → curl in PATH (if path_entries set)
- [ ] mocdem add-tool curl --exe "..." --display "cURL" --env CURL_HOME=... --path ...
      → env vars and path entries confirmed

### mocdem add-tool (--from mode)
- [ ] Write a minimal manifest JSON to Temp\
- [ ] mocdem add-tool mytool --from C:\...\Temp\mytool-manifest.json
- [ ] Manifest appears in Tools\manifests\
- [ ] mocdem list-tools → mytool shown

### mocdem remove-tool
- [ ] mocdem remove-tool curl          → manifest removed
- [ ] mocdem remove-tool mytool        → manifest removed
- [ ] mocdem list-tools → neither shown
- [ ] mocdem remove-tool uv            → refused (built-in tool)
- [ ] mocdem remove-tool nonexistent   → clear error

### mocdem tool-versions
- [ ] mocdem tool-versions python      → lists managed cpython versions
- [ ] mocdem tool-versions node        → lists installed node versions
- [ ] mocdem tool-versions git         → shows current git version

### mocdem install-tool
- [ ] mocdem install-tool python@3.11.0  → alternate Python installed to Tools\Python\versions\
- [ ] mocdem tool-versions python        → both 3.12.13 and 3.11.0 shown

### mocdem use
- [ ] mocdem use python@3.11.0           → active version switched globally
- [ ] Confirm: uv run python --version shows 3.11.0
- [ ] mocdem use python@3.11.0 --in DevMCP → pinned for DevMCP only
- [ ] mocdem use python --default         → reverts to env default (3.12.13)
- [ ] mocdem use python --default --in DevMCP → clears project pin

### mocdem sources
- [ ] mocdem sources list              → shows scoop-main, scoop-extras, user
- [ ] mocdem sources add https://raw.githubusercontent.com/ScoopInstaller/Java/master/bucket
      → java source added
- [ ] mocdem sources list              → java shown
- [ ] mocdem sources remove java       → removed
- [ ] mocdem sources remove scoop-main → refused (built-in source)

### mocdem install (package into project — tested more in step 08)
- [ ] mocdem install requests --in DevMCP  → added via uv add
- [ ] mocdem install axios --in <node project> → added via npm install (after step 08 init)

## Done criteria
Node installed and manifests generated. Custom tools registered and removed.
Tool versions managed. Sources added and removed. Built-in tools and sources
correctly protected from removal.
