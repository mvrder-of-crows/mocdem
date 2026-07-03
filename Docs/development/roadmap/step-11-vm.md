# Step 11 — VM

## Status
TODO

## Depends on
Step 03 complete — elevated password set (vm start requires elevated auth).

## What this step covers
All VM subcommands using QEMU. Requires QEMU to be installed via
mocdem add-tool and a VM definition file to be created manually.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)
QEMU not pre-installed — install via mocdem add-tool in this step.

## Setup required before testing
1. Download QEMU portable for Windows
2. mocdem add-tool qemu --exe ...\qemu-system-x86_64.exe
3. Create a minimal VM definition JSON in Projects\VMs\test-vm.json
4. Obtain or create a minimal bootable disk image (e.g. tiny core linux iso)

## VM definition file format (test-vm.json)
Place in: C:\MoC-DEM\Archives\MoC-DEM-Test\Projects\VMs\test-vm.json
Refer to vm.py for the expected JSON schema fields.

## Commands / actions tested

### mocdem vm list
- [ ] mocdem vm list              → shows test-vm with status "stopped"
- [ ] No VMs defined              → empty table, no crash

### mocdem vm start
- [ ] mocdem vm start test-vm     → prompts elevated auth → VM window opens
- [ ] mocdem vm list              → test-vm shown as running
- [ ] mocdem vm status test-vm    → shows PID, running state
- [ ] mocdem vm start test-vm --headless → starts without display window, VNC port shown
- [ ] mocdem vm start nonexistent  → clear error: definition file not found

### mocdem vm stop
- [ ] mocdem vm stop test-vm      → ACPI shutdown sent, VM stops cleanly
- [ ] mocdem vm list              → test-vm shown as stopped
- [ ] mocdem vm stop test-vm      → graceful: already stopped, no crash

### mocdem vm kill
- [ ] Start test-vm again
- [ ] mocdem vm kill test-vm      → force-terminated immediately
- [ ] mocdem vm list              → stopped
- [ ] mocdem vm kill nonexistent  → clear error

### mocdem vm status
- [ ] mocdem vm status test-vm    → stopped: shows state, no PID
- [ ] Start VM → mocdem vm status test-vm → running: PID shown
- [ ] Headless mode → VNC port shown in status

### Elevated auth for vm start
- [ ] Wrong password → VM not started, auth failure logged
- [ ] Correct password → VM starts

## Notes
- vm stop and vm kill cannot be fully scripted if the VM hangs on boot
- If QEMU is unavailable, mark this step as DEFERRED and document in Docs
  that VM support requires manual QEMU installation via mocdem add-tool

## Done criteria
QEMU registered as a tool. VM definition created. list/start/stop/kill/status
all function correctly. Elevated auth enforced on start. Headless mode works.
