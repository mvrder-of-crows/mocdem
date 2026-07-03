# VM

Commands for managing QEMU virtual machines inside MoC-DEM.

**Prerequisites:**
- QEMU must be installed: `mocdem add-tool qemu --exe <path to qemu-system-x86_64.exe>`
- An elevated password must be set (`mocdem jail lock`)
- A VM definition JSON must exist in `Projects\VMs\`

---

## VM definition file

Place a JSON file in `Projects\VMs\<name>.json` to define a VM. Refer to
`CLI\src\mocdem\vm.py` for the full schema. A minimal example:

```json
{
  "name": "my-vm",
  "memory": "2G",
  "cpu": "host",
  "disk": "Projects\\VMs\\my-vm.qcow2",
  "boot": "c"
}
```

---

## mocdem vm list

List all defined VMs and their current status.

```
mocdem vm list
```

Shows each VM from `Projects\VMs\` with status `running` or `stopped`. An
empty `Projects\VMs\` directory shows an empty table with no crash.

---

## mocdem vm start

Start a VM. Requires elevated auth.

```
mocdem vm start my-vm
mocdem vm start my-vm --headless
```

Without `--headless`: a QEMU display window opens.
With `--headless`: VM starts without a display; VNC port is shown in the output.

Non-existent VM names exit with a clear error.

---

## mocdem vm stop

Send an ACPI shutdown signal to a running VM (graceful shutdown).

```
mocdem vm stop my-vm
```

Already-stopped VMs are handled gracefully (no crash).

---

## mocdem vm kill

Force-terminate a VM immediately.

```
mocdem vm kill my-vm
```

Use when `mocdem vm stop` doesn't respond. Non-existent VM names exit with
a clear error.

---

## mocdem vm status

Show detailed status for a specific VM.

```
mocdem vm status my-vm
```

Stopped: shows state only.
Running: shows PID and (if headless) VNC port.

---

## Known limitations

- VM support depends on QEMU being installed and registered via `mocdem add-tool`.
  QEMU is not included in the default export bundle (too large and
  machine-specific).
- `mocdem vm start` requires elevated auth — wrong password blocks the start
  and logs the failure.
- Headless VMs require a VNC client to interact with them once started.
- Cross-platform testing is deferred: VM commands are Windows-only in v1 since
  QEMU path management and the `qemu-system-x86_64.exe` name are Windows-specific.
