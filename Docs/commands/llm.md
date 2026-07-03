# LLM

Commands for managing the local LLM (Ollama by default), generating project-type
manifests, and running interactive chat sessions.

---

## Installing Ollama

```
mocdem install llm
```

Downloads `ollama.exe` to `Tools\LLM\` and writes the exe path to `config.json`.
After this, W008 in `mocdem check` should show PASS.

---

## mocdem llm serve

Start the Ollama server in the background.

```
mocdem llm serve
```

The server runs on `127.0.0.1:11434` by default (configurable via
`tools.llm.ollama.host` and `tools.llm.ollama.port` in config.json).

---

## mocdem llm status

Show whether the server is running and which models are loaded.

```
mocdem llm status
```

---

## mocdem llm stop

Stop the Ollama server.

```
mocdem llm stop
```

---

## mocdem llm pull

Download a model.

```
mocdem llm pull qwen2.5:3b
mocdem llm pull qwen2.5-coder:7b
mocdem llm pull qwen2.5-coder:14b
```

Models are saved to `Tools\LLM\models\` (the `OLLAMA_MODELS` path). The
available models in config.json are:

| Model | Size | Min RAM | Label |
|-------|------|---------|-------|
| `qwen2.5:3b` | ~2 GB | 4 GB | Fast / any machine |
| `qwen2.5-coder:7b` | ~4.7 GB | 8 GB | Recommended / coding |
| `qwen2.5-coder:14b` | ~9 GB | 16 GB | High quality / powerful machine |

---

## mocdem llm list

List all downloaded models.

```
mocdem llm list
```

---

## mocdem llm remove

Delete a downloaded model.

```
mocdem llm remove qwen2.5-coder:7b
```

---

## mocdem llm run

Open an interactive Ollama session in the terminal.

```
mocdem llm run qwen2.5-coder:7b
```

Type `/bye` or press Ctrl+D to exit.

**Note:** This command is interactive and cannot be tested or automated via MCP.
It requires a real terminal window.

---

## mocdem ollama

Direct passthrough to the `ollama` CLI for commands not exposed by `mocdem llm`.

```
mocdem ollama ps
mocdem ollama show qwen2.5-coder:7b
mocdem ollama help
```

**Note:** This only works if Ollama was registered via `mocdem add-tool` or
installed via `mocdem install llm`. Use `mocdem llm *` commands for
day-to-day LLM management.

---

## mocdem learn

Generate a project-type manifest for a tool using the local LLM.

```
mocdem learn python
mocdem learn node
mocdem learn python node        # batch: generate both in one command
```

The LLM generates a JSON manifest describing how to scaffold, sync, run, and
clean projects of that type. After review, the manifest is saved to
`Tools\manifests\project-types\<tool>.json`.

If a manifest already exists, `mocdem learn` shows a diff and prompts whether
to update it.

`mocdem learn` runs automatically after `mocdem install <tool>`.

**Requirements:** Ollama must be running (`mocdem llm serve`) and a model must
be pulled before `mocdem learn` will work.

---

## mocdem chat

Open an interactive chat session with the local LLM. Context-aware: MoC-DEM
session state is included in the system prompt automatically.

```
mocdem chat
mocdem chat --model qwen2.5-coder:14b
```

Opens in a new terminal window. Switch models mid-session with `/model <name>`.
History is preserved across model switches within the same session.

**Note:** Interactive — cannot be tested or automated via MCP.

### Mid-chat model switching

```
/model qwen2.5:3b
/model qwen2.5-coder:14b
```

Shows available models and confirms the switch. The current conversation
history is preserved.

---

## Choosing a model

`config.tools.llm.chosen_model` sets the default model for all LLM commands.
Change it with:

```
mocdem config set tools.llm.chosen_model qwen2.5-coder:14b
```

Or switch temporarily with `mocdem chat --model <name>`.
