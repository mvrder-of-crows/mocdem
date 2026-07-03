# Step 06 — LLM Install & Learn

## Status
DONE (partial — learn quality unreliable until BUG-12 fixed; see TEST_LOG and SESSION_BRIEF)

## What this step covers
Installing Ollama, pulling a model, all llm subcommands, and running
mocdem learn to generate project-type manifests. This step is the gate
that unlocks steps 07-09 — nothing that needs manifests can be tested
until mocdem learn has run successfully.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)
Ollama not yet installed in this environment.

## Dependency
Must complete before: step-07 (tool management), step-08 (project lifecycle),
step-09 (archive & git — needs an init'd project)

## Commands / actions tested

### mocdem install llm
- [ ] mocdem install llm        → downloads ollama.exe to Tools\LLM\
- [ ] Ollama responds to --version
- [ ] config.json tools.llm.framework = "ollama", exe path written
- [ ] mocdem check → W008 LLM framework PASS
- [ ] startdev.ps1 re-sourced → LLM line now shows "ollama / qwen2.5-coder:7b"
      (only after a model is configured — may show nothing until learn runs)

### mocdem llm serve
- [ ] mocdem llm serve          → Ollama server starts in background
- [ ] mocdem llm status         → server shown as running, port 11434

### mocdem llm pull
- [ ] mocdem llm pull qwen2.5-coder:7b  → model downloaded to Tools\LLM\models\
- [ ] mocdem llm list                    → model shown in list

### mocdem learn
- [ ] mocdem learn python        → LLM generates python manifest
      → draft shown → user reviews → saved to Tools\manifests\project-types\python.json
- [ ] mocdem check → W007 DevMCP PASS (python manifest now exists)
- [ ] mocdem learn node          → node manifest generated and saved
- [ ] mocdem learn python node   → both in one command (batch)
- [ ] Re-run mocdem learn python → detects existing manifest, shows diff, prompts update

### mocdem llm list
- [ ] Lists installed models with size

### mocdem llm status
- [ ] Shows server running, loaded models

### mocdem llm stop
- [ ] mocdem llm stop   → server stopped
- [ ] mocdem llm status → server shown as not running

### mocdem llm serve (restart)
- [ ] mocdem llm serve  → server restarts cleanly

### mocdem llm remove
- [ ] mocdem llm remove qwen2.5-coder:7b  → model deleted
- [ ] mocdem llm list                      → model no longer shown
- [ ] Re-pull: mocdem llm pull qwen2.5-coder:7b (needed for subsequent steps)

### mocdem llm run
- [ ] mocdem llm run qwen2.5-coder:7b  → interactive session opens
- [ ] Type a message, get a response
- [ ] /bye or Ctrl+D exits cleanly
- [ ] MANUAL ONLY — cannot be tested via MCP

### mocdem ollama (passthrough)
- [ ] mocdem ollama ps          → lists running models
- [ ] mocdem ollama show qwen2.5-coder:7b → model info shown

### mocdem chat
- [ ] mocdem chat               → new terminal window opens with context-aware session
- [ ] mocdem chat --model qwen2.5-coder:7b → specific model used
- [ ] MANUAL ONLY — interactive, cannot be MCP-tested

### startdev LLM line (after model configured)
- [ ] Re-source startdev.ps1 → "LLM: ollama / qwen2.5-coder:7b" shown in banner
- [ ] Stop Ollama, move ollama.exe away temporarily →
      LLM line NOT shown in banner (Test-Path guard working)
- [ ] Restore ollama.exe

## Done criteria
Ollama installed and responding. At least qwen2.5-coder:7b pulled.
python and node manifests generated and saved. W007 and W008 both PASS.
All non-interactive llm subcommands work. startdev LLM line shows only
when exe exists.
