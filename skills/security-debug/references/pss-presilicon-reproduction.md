# PSS (pre-silicon): proven reproduction recipe

Use this reference with the parent skill's seven-step Ion/SimCloud workflow. It
generalizes the successful COR simulated-guest reproduction without shipping raw
ticket logs, package source, credentials or another user's environment.

## Execution mechanics

Check installed help before using these verified command shapes:

```bash
simlauncher list --format json
simlauncher run --help
simcloud submit --help

# Create/inspect an isolated project with the exact discovered release.
simlauncher run [options] platform release [profile] [key=value ...]

# For unattended, bounded execution, pass --command explicitly.
simcloud submit --image sles15 --cores 4 --memory 64 --disk 20 \
  --format json --command "$bounded_command"
simcloud instance describe "$instance_id" --format json
simcloud instance log "$instance_id"
```

The resource values above are verified example allocations, not required defaults.
Discover the release and confirm mounts inside the selected container. An Ion
host and a zsc2 container need not expose the same NFS mounts. Record the actual
project, owner, instance, release, model and image; do not reuse an old ID.

For JSON transport, keep stdout separate from informational stderr:

```python
result = subprocess.run(
    ssh_command,
    input=remote_bash_script.encode("utf-8"),
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
    timeout=120,
)
```

Transmit LF bytes and invoke remote Bash explicitly when the login shell is
tcsh. Quote the entire remote command as one argument. Persist the returned
instance ID immediately, before monitoring. Verify that the submitted task is
noninteractive and has the expected owner. Retry bounded transient status reads;
after a disconnected monitor, resume the **same** ID rather than submit again.
Connection-bound interactive execution previously ended without guest completion;
do not reinterpret that as a testcase result or a proven Simics API defect.

## Guest and model readiness

1. Attach the required guest image explicitly using the target's supported
   `os_type` or `disk_image` selection. `svos_version` alone did not select SVOS
   in the validated generic target. Inspect the instantiated image's actual
   backing file and require read-only base media; preserve any task-local
   changes separately.
2. Validate the actual model object class, connectors and configured card.
   LCD/Leucadia and LVF2 are different classes. A different card that boots is
   not an equivalent testcase configuration. Use the generic VTC adapter when
   the exact target supports it; do not run a different platform's card target.
3. For the validated LCD configuration, the adapter accepted
   `vtc_params:vtc_card_type=[["lcd"]]` and
   `vtc_params:vtc_card_configuration=[[["lcd","strap_lcd_port_type_select",0]]]`.
   These are **case-specific** configuration inputs, not defaults for every
   RAS/Security ticket. Confirm the instantiated `lcd` object's connection and
   guest card discovery before expecting `lcd.cfg`.
4. Break on the actual guest root prompt and run for a bounded boot interval.
   After the breakpoint, queue the command directly through the serial
   console's `.input` command, including its final LF. Then run until the
   separate guest completion marker or the testcase deadline. A boot deadline
   by itself is not proof the guest was ready.
5. Use a unique marker emitted by the executed guest script, for example
   `PSS_GUEST_DONE rc=1 END` (**illustrative marker**). Do not match only the
   echoed command text. Preserve the testcase return code before logging or
   cleanup changes `$?`. Accept the final prompt/marker without requiring a
   subsequent line feed.

The verified console primitives were `bp.console_string.break ... -once`,
`run-seconds`, and the console object's `.input`. Inspect supported commands
and the current object path/prompt; do not hard-code the old guest's hostname.
The earlier wait-then-input recipe did not demonstrate completion, whereas
direct input after the root breakpoint did. Its earlier failure mechanism
remains unconfirmed.

## Reproduce and preserve evidence

Run the sighting's original command/config first. If an earlier setup blocker
prevents it, capture that boundary, correct only the independently verified
setup requirement, and rerun the unchanged original command. Record deviations
from historical firmware, topology, uarch data and package versions.

Preserve three independent outcomes: guest testcase return code, Simics exit,
and SimCloud/wrapper exit. A completed evidence-collection wrapper can exit zero
while the guest testcase failed. Missing completion marker means **execution
not verified**, even when a container started or the wrapper returned zero.

In the validated run, the unchanged
`vtdft2.py --section 7.14 --cfgfile lcd.cfg` reached the original missing-helper
`FileNotFoundError`: guest testcase `rc=1`, Simics `0`, task wrapper `0`.
This is a fresh signature reproduction, not a passed injection/handling test.
The actual capture remains in the corporate-local evidence listed below.

Archive the full guest UART, Simics/model, launcher and independent testcase
files as raw bytes, with lengths and SHA256, before another run overwrites them.
UART can contain ANSI, `0xff` and prompts without LF: strict UTF-8 decoding is
not a safe readiness check. Decode only display copies with explicit replacement;
retain the original bytes. Review complete logs, not just their final tail.

Inventory actual environment variables, installed test/PythonSV versions,
configuration hashes and executed module paths/hashes. Trace missing files into
package manifests and source before assigning an owner. A filename absent from
selected packages is not an exhaustive provider search.

Do not substitute another platform's register/helper collateral, suppress a
capability check or claim a corrected test from a mock/source-only replay.
After a candidate fix, rerun the same stimulus and verify injection, propagation
and the final RAS/security action actually occurred. Pre-test failure does not
mean earlier initialization made no register accesses.

## Evidence and report boundary

Keep historical ticket evidence, fresh simulated-guest observations,
source/spec-derived values and illustrative values separately labeled. Explain
one consistent flow as `step | caller -> callee | input | output | evidence`.
Mark unknown bus requests, addresses, widths and return values as unknown.
Distinguish model initialization from per-access requests.

Deliver a versioned, source-linked report under `C:\work`, render-check its
diagram/tables, and list unresolved compatibility and fix-validation gaps.
Keep raw restricted evidence in corporate-local/NFS storage; GitHub skill
publication includes only authorized reusable methodology. HSDES writes require
a full draft and explicit user approval.

Source references:
- [DevTools instructions](https://github.com/intel-innersource/applications.simulators.isim.vp.devtools/blob/main/INSTRUCTIONS.md).
- [Generic server VTC creation and connection](https://github.com/intel-restricted/applications.simulators.isim.vp/blob/574ebaa508a4234e36ef1a14fc3670456c9fc20f/common/modules/server/pylib/system_init/pre_init.py#L1996-L2057).
- Local validated execution/capture source: `C:\work\HSD_14029087210_V1\guest_lcd_and_case_V7.sh`,
  `run_simcloud_submit_V1.py`, and `investigation_checkpoint_V1.html`.
  These corporate-local artifacts are evidence pointers, not portable dependencies.

## VNC shows a blank grey screen (no xterm/desktop) — home quota (verified 2026-12-22)

Symptom: TigerVNC connects but only the grey stipple shows. Cause: the home dir quota is exceeded (`~/.cache` grew to ~120 MB). `touch` still works but writes fail ("Disk quota exceeded"), so `cfeature` cannot update `~/.Xauthority` (leaves a 0-byte `~/.Xauthority-n`) and every X client gets "No protocol specified".
Diagnose: ssh into the container (`simcloud instance describe <id>` shows `SSH Port=`; use `ssh -p <port> user@<host> bash -s < script`) and run `dd if=/dev/zero of=~/.t bs=1k count=64`.
Fix: `rm -rf ~/.cache/* ~/.Xauthority-n`, kill the container and relaunch with `simlauncher run ... --mode vnc`. Check the home before every launch; keep it small (do not let tools write to `~`).

## Launching Cor-SP Simics from a recent release (verified 2026-12-21, ww51.4)

Proven path from Windows to a booting `oakstream-sp` target. Never store credentials in skills, command lines (simcloud logs them) or scripts; use `~/.netrc` temporarily and delete it afterwards.

1. **Jump host.** Use an Ion VNC host (SC8, e.g. `sccc11025517`). Ion's click-to-VNC looks only for legacy `vncviewer.exe`; with RealVNC Connect installed, connect directly with TigerVNC (`vncviewer64.exe host:N`, display N = TCP port 5900+N). For scripting, put a key pair's public key in `~/.ssh/authorized_keys` (mode 600) and `ssh -i key -o IdentitiesOnly=yes -o BatchMode=yes`. The login shell is tcsh: pipe LF-only UTF-8 bytes to `bash -s`. Never simulate keystrokes into user windows.
2. **Tools.** `export PATH=/nfs/site/disks/central_tools_tree/sles12/devtools/stable/bin:$PATH`. The jump host does not mount the user's sim disk (`/nfs/site/disks/simcloud_wangdere_002`); zsc2 batch/interactive containers do. The jump-host home has a tiny quota: do not copy tools there.
3. **Devtools too old.** Central devtools (2026.8.x) fails project setup with `ValidationError ... Room resources.artifactory.N.url` because the Mongo Room DB is newer. Install a newer devtools without gssapi inside a batch container: `C=/nfs/site/disks/central_tools_tree/sles15/methodology/2026.8.5/venv; $C/bin/python -m pip install --no-deps --target <simdisk>/tools/dt_<ver> devtools==<ver> --index-url https://af01p-sc.devtools.intel.com/artifactory/api/pypi/vp-python-public-repos/simple` (needs `~/.netrc` `machine af01p-sc.devtools.intel.com login <user> password <token>`). Use it with `PYTHONPATH=<simdisk>/tools/dt_<ver>`.
4. **Batch container pattern** (all simcloud calls need `</dev/null` inside piped scripts): `simcloud submit --image sles15 --cores N --memory GB --disk GB --timeout S --description X --format json --command "<bash>"`, then poll `simcloud instance log <id>` (empty/`still in the queue` right after submit; wait 60-150 s). `$HOME` there is the same quota-limited NFS home.
5. **Release.** `simlauncher list cor-sp-7` (needs new devtools) lists per-week releases (e.g. `2026ww51.4.00_22`). Pick one per project directory.
6. **Project.** An interactive `simlauncher run cor-sp-7 <release> --image sles15 --path projects/<dir> --mode vnc --no-autostart --cores 4 --memory 64 --disk 20` runs `sim-helper setup` inside the container xterm with the container's old devtools and fails. Run it from a batch container with the new `PYTHONPATH` instead (`simlauncher run ...` or directly `sim-helper setup cor-sp-7 <release> projects/<dir>`); the project lands in `<simdisk>/projects/<dir>`. Ask the user to attach with TigerVNC to the reported `host:display` (Intel login credentials).
7. **Start Simics.** `cd <simdisk>/projects/<dir>; ./simics -e 'load-target "oakstream-sp/1_socket_lcc-generic" preset_yml="%YAML 1.2\n---\nargs:\n  svos_version: \"<ts>\"\n  disk_image: \"/nfs/site/disks/simics_artifactory_cache/artifactory/simics-repos/ts/images/cor/svos/<ts>/sut-coralrapids-efi.amd64.craff\"\n...\n"'` then `run`. Simics 7 has no log window: serial/log output is on the terminal plus `oakstream_sp.simics.log` / `oakstream_sp.uart.log`. Headless smoke: pipe `run 20 s\nquit` into the script inside a batch container.
8. **Pitfalls found.** Pick an `svos_version` whose `.craff` exists in the cache (many older directories are empty; `ls -l */sut-coralrapids-efi.amd64.craff`). A stale `ifwi_version` (`0040.D.30`) makes a new model halt at `Create Scf instance failed ... System Halted`; omit it to use the target default (BIOS then reaches the boot menu).
