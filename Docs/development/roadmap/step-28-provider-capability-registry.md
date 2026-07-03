# Step 28 — Provider Capability Registry

## Status
TODO

## Depends on
Steps 19–24 (platform agnosticism) — required. A capability registry only makes
sense once at least two providers exist for one provider type, so the interface
is shaped by real requirements rather than guesswork.

**Do not build this step until there are two real backends for at least one
provider type** (e.g. a second LLM provider beyond Ollama, or a Linux GUI
backend alongside the Windows one). Building the registry against a single
backend will produce the wrong interface.

## What this step covers
A capability declaration mechanism for providers (LLM, VM, GUI) so the CLI
can ask "what can this provider do?" at runtime instead of guessing or
hard-failing on unsupported operations.

Each provider declares a set of capability flags. The CLI reads them before
attempting an operation and either proceeds, degrades gracefully, or presents
a clear error.

## Capability flags (initial set)

### LLM provider
- `supports_streaming` — can stream tokens as they arrive
- `supports_tool_calls` — understands the tool_calls response format
- `supports_system_prompt` — respects the system role in messages
- `supports_vision` — can accept image inputs
- `max_context_tokens` — integer, or None if unknown

### VM provider
- `supports_snapshot` — can pause and resume a VM state
- `supports_headless` — can run without a display
- `supports_networking` — can configure guest networking
- `supports_shared_folder` — can mount a host directory in the guest

### GUI provider
- `supports_element_tree` — can navigate UIA/accessibility element tree
- `supports_physical_click` — can move the physical cursor and click
- `supports_screenshot` — can capture a window to a file
- `supports_tiling` — can tile windows on screen

## Implementation

### Base class extension (all providers)
```python
# Add to each provider ABC
@property
@abstractmethod
def capabilities(self) -> dict[str, bool | int | None]:
    """Return a dict of capability name -> value for this provider."""
```

Each concrete provider implements `capabilities` as a `@property` returning
its actual capability dict.

### Capability helper
```python
# CLI/src/mocdem/provider_caps.py

def requires(provider, *caps: str) -> None:
    """
    Assert that a provider has all listed capabilities.
    Raises ProviderCapabilityError with a clear message if any are missing.
    """
    missing = [c for c in caps if not provider.capabilities.get(c)]
    if missing:
        raise ProviderCapabilityError(
            f"{provider.__class__.__name__} does not support: {', '.join(missing)}"
        )

class ProviderCapabilityError(Exception):
    pass
```

### Usage pattern
```python
# Before attempting a streaming LLM call:
from . import provider_caps
llm = llm_provider.get_provider(cfg)
provider_caps.requires(llm, "supports_streaming")
# ... proceed with streaming
```

### CLI command
```
mocdem provider caps llm     -- show LLM provider capabilities
mocdem provider caps vm      -- show VM provider capabilities
mocdem provider caps gui     -- show GUI provider capabilities
```

## Files to touch
- `CLI/src/mocdem/provider_caps.py` — new module (`requires`, `ProviderCapabilityError`)
- `CLI/src/mocdem/llm_provider.py` — add `capabilities` property to base class
  and `OllamaProvider`
- `CLI/src/mocdem/vm_provider.py` — same for `QemuProvider`
- `CLI/src/mocdem/gui_provider.py` — same for `WindowsGUIProvider`
- `CLI/src/mocdem/cli.py` — register `mocdem provider caps` command group

## Done criteria
- All three provider types declare capabilities.
- `provider_caps.requires()` raises `ProviderCapabilityError` with a clear
  message when a capability is missing.
- `mocdem provider caps <type>` prints the current provider's capability table.
- At least one CLI command uses `provider_caps.requires()` before attempting an
  operation that not all providers will support.
- Unit tests cover `requires()` for both the pass and fail paths.
- `run_tests` + `run_ruff_check` pass.
