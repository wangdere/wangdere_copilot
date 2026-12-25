---
name: security-debug
description: >
  Debug and summarize Intel platform security validation issues, especially TXT,
  CBnT, Boot Guard, TPM/PCR, TDX, attestation, DFX security policy, SAI/security
  policy, and HSDES security sightings. Use this skill whenever the user asks to
  analyze security sightings/pre-sightings from HSDES query IDs, merge cloned
  issues, classify impact/signature, copy the HSD component field, or write the resulting
  security issue table into a OneNote link. Also use this skill when the user
  asks to capture security issues raised during a RAS/debug process and split
  them into "newly raised" and "legacy" tables for a weekly OneNote sync page.
  Proactively invoke even if the user only says "security query", "CBnT/TXT
  sightings", "attestation issues", "RAS security capture", "newly raised vs
  legacy", or "write to OneNote".
  Also invoke for PSS/pre-silicon security reproduction using Ion, SimCloud and Simics,
  and for post-silicon security debug (live SUT, NGA/Axon failures, crashdump/MCA,
  BIOS/ACM/S3M/PCode logs). This is the primary entry for ALL security debug in
  ValAgent: "debug <HSD/Jira id>" when the issue is security-related, and
  "generate security debug table" / "security query rollup" requests.
---

# Security Debug -- Intel Platform Security Validation

This skill covers Intel platform security validation/debug workflows and compact HSDES rollups for review meetings. It is intentionally practical: extract live HSDES data, merge cloned pre-sightings/sightings, produce an actionable issue table, and write it into a OneNote page as a real table with clickable links.

## Routing in ValAgent (sibling of `security-assurance`)

This skill is the single owner of security debug in ValAgent, covering both pre-silicon (PSS: Ion/SimCloud/Simics) and post-silicon (live SUT, NGA/Axon, crashdump/MCA, BIOS/ACM/S3M/PCode logs).
- "Use ValAgent to generate the security debug table" / security query rollup / OneNote table -> follow `references/table-rollup.md` (Security HSDES Query Rollup -> OneNote workflow).
- "Use ValAgent to debug <id>" where the issue is security-related (TXT, CBnT/Boot Guard, TPM/PCR, TDX, attestation, DFX security policy, SAI, S3M security fabric, MCA during security flows) -> start here, run the autonomous loop below, and decide pre-silicon vs post-silicon from the sighting's environment and release.
- Use `security-assurance` sub-skills only as helpers when this skill needs them (NGA session scan, log source adapters, triage memory, `action-gate` for writes); do not hand the whole task over to it.
- If the ticket turns out not to be security-related, say so and route to the matching skill (`ras`, `s3m`, `pm`, `bios`, ...).
- Read every `config\*.yaml` in this skill folder before any debug task.

## Scope

Use this skill for:
- TXT / GETSEC / SENTER / SEXIT / tboot / ACM security validation issues.
- CBnT / Boot Guard / Secure Boot / TPM / PCR / PCR bank / attestation failures.
- TDX / SEAM / TDX Module / TD report / quote / CoRIM / CoMID evidence questions.
- DFX security policy / SPA / DAM / die-level unlock / debug isolation issues.
- SAI / access-control / security policy issues.
- HSDES security sightings or pre-sightings, especially when the user gives one or more saved query IDs and asks for a rollup table.

Do not use this skill for generic RAS-only MCA/RASIP/SMI/CMCI rollups unless the user frames the issue as security-related; use `ras-debug` for pure RAS.

## Stop gate (hard rule)
Stop only on a verified root cause or a real access blocker (see `config/debug_loop.yaml` `stop_gate`). Finished batches, confounded results, missing PAT, or a delivered report are NOT reasons to stop. Before ending a turn, state which allowed condition is hit; otherwise run the next step. Never call task_complete otherwise.

## Evidence integrity and deep-debug workflow

Apply the same evidence discipline as RAS Debug, adapted to the Security trust flow:
- Treat HSD comments as progress reports or hypotheses, not proof of root cause. Analyze logs, registers, source and specifications independently before cross-checking comments.
- Cite each technical conclusion with a clickable HSD/source/spec link and an exact log line, register value, code file:line/function, or full specification section title. Label inferences explicitly.
- Track prior conclusions and Q&A. When new primary evidence contradicts a prior conclusion, state the correction and its evidence, and update affected saved findings.
- Before a final per-ticket root-cause report, list and review all attachments. Explain failure and workaround logs consistently; stop and resolve contradictory captures instead of asserting a root cause. This full-investigation requirement does not turn a weekly status rollup into a full RCA.
- Never perform HSDES writes without explicit authorization. For comments, show the complete draft and obtain approval before posting. OneNote publication alone does not authorize HSDES writeback.

For a deep investigation, follow these four steps:
1. **Locate the failure**: identify the reporting IP/firmware/API, observable signature and failed trust boundary.
2. **Trace end-to-end handling**: map Reporter -> Propagator(s) -> Consumer, including input, message/data, transport, policy checks and final security action. Start from the final consumer's incorrect behavior and trace backward to the broken stage before assuming why it failed.
3. **Verify each suspect**: compare actual evidence with the expected mechanism; mark each suspect Confirmed / Ruled Out / Inconclusive. Use the relevant BIOS, ACM/MCHECK, TDX, S3M/oCode, OS or tool source, registers and HAS/FAS, not comment consensus.
4. **Report**: title, problem/impact, expected-versus-observed propagation flow, evidence-backed leading theory, and fix or next actions. For unresolved points, name the missing evidence/access and the action needed.

## Autonomous security debug loop (pre- and post-silicon) and HSDES REST writeback (verified 2026-12-22; shared with ras-debug)

**Debug loop (user-defined).** (1) Find a reproduction method on Simics/PSS; (2) analyze the phenomenon and ALL logs (simics, uart, BMC console, BIOS serial, guest); (3) name the suspect component; (4) run one experiment at a time (BIOS knob change, FW/IFWI/release before-vs-after, edit Simics config or register values, try a workaround); (5) repeat the same reproduction steps and re-analyze; iterate until root cause. Each session must also search DMR/COR-SP HSDES and Jira for similar bugs (similarity is the main shortcut; record the matched IDs and their root causes). Stop only at a point the user accepts, i.e. a real access/permission blocker. "Do not know how BIOS/firmware X implements this" is NOT acceptable: read the source in ~/OKS and the other available source trees.

**Config files (read first).** Before any debug task, read every `config\*.yaml` next to this file (`agent`, `debug_loop`, `report`, `access`, `preferences`) and follow them strictly; they take precedence over older prose here. Record new user inputs in the matching yaml by category. Default framework is ValAgent with this skill unless the user explicitly says otherwise. The GitHub repo is the source of truth; never put passwords or tokens in these files.

**Autonomy rule (user-defined, 2026-12-23).** Do not stop after a triage report or after naming a next step: execute every next step (reproduce, experiment, re-analyze) until one of the two user-set stop conditions: (a) root cause found and verified, or (b) a real access/permission blocker. A report is an intermediate checkpoint, not a stopping point.

**Analysis report must contain:** (1) the feature the sighting belongs to; (2) a flow chart naming every IP involved and the message flow between them (step | caller -> callee | input | output, observed vs inferred); (3) which segment of the flow is suspected; (4) the experiments run to verify it and the status/result of each (Confirmed / Ruled Out / Inconclusive / Not run).

**Post-silicon variant.** Same loop, but step 1 is "get the evidence": NGA session/Axon record, crashdump/crashlog JSON, SUT serial/BMC/BIOS logs, PythonSV register reads. Experiments are BIOS knob / microcode / IFWI before-vs-after, a different SUT or stepping, or re-running the failing test. Use the `crashdump-summary-evidence-analysis`, `mca-log-analyzer`, `bios`, `s3m` skills as helpers. Same stop gate and report format.

**Method that root-caused HSD 16032825479 (reuse it).** (1) Reproduce unchanged first. (2) Characterize the failing step with targeted logging, not full logging: verbose logging from boot is too costly, so start it late with `script-branch` and `punit.cpu.bp-wait-for-time seconds=N`. (3) Run a negative control (X: failing config; Y: same with the suspected feature disabled; the signature must disappear). (4) Run a causal experiment that removes only the suspected cause while keeping the feature on (Z: pause the contending agent so the slow party can finish; the signature must disappear and success counters must rise). Declare root cause only after X/Y/Z agree. (5) Separate what is observed from what is inferred and list what is still unconfirmed (for example whether Simics timing differs from silicon). (6) Check that the remote sim processes are gone when done; kill only by pattern on the remote and by PID locally.

**Simics/SimCloud mechanics.** Run remote steps as `ssh` heredoc scripts through a PowerShell wrapper (`powershell -NoProfile -ExecutionPolicy Bypass -File <wrapper>.ps1 <script.sh>`); create the `logs-expN` directory before launching; `run-seconds` counts the BMC clock, not punit time; use `grep -a` on huge logs; keep each experiment in its own versioned directory and never modify the baseline.

**Report cadence and format.** Deliver a report before each experiment or periodically on long runs. Final report sections: 1 issue signature, 2 feature, 3 flow chart (IPs, messages, the sub-flow where it fails), 4 root cause (only if verified, else "in debugging"), 5 debug theory and experiments with results, then notes/limitations and next steps. Default language English for anything uploaded to HSDES. Do not add a "retraction" section; correct earlier statements inline with the evidence. Store under `AI_Report\<topic>\latest|archive|work` and update `INDEX.md`.

**HSDES writeback (only on explicit user request, verified 2026-12-25).** Attachment: `curl.exe --negotiate -u : --noproxy hsdes-api.intel.com -X POST https://hsdes-api.intel.com/rest/binary/upload/<id> -F "title=<t>" -F "file_name=<f>" -F "<f>=@<path>;type=text/html"` returns `{"newID":...}`. Comment: `POST https://hsdes-api.intel.com/rest/article` with header `Content-type: application/json` and body `{"tenant":"sighting_central","subject":"comments","fieldValues":[{"parent_id":"<id>"},{"description":"<html>"}]}` (use `--data-binary @file`; returns `new_id`). Always read the result back. Set `NO_PROXY=hsdes-api.intel.com`. The `hsdes` CLI may be unavailable on a machine; REST is the fallback.

**GitHub access.** The token is never stored in files; it is the Windows user env var `GH_TOKEN`. Use `api.github.com` with `Authorization: Bearer $env:GH_TOKEN` through proxy `http://proxy-jf.intel.com:914`. A 404 from web_fetch on a github.com URL means "retry with GH_TOKEN", not "unreadable".

**Jira access.** Jira (https://jira.devtools.intel.com) is read with the user's explicit-account HTTPS Basic auth, supplied by the user at session time. Never store the password in any file, script, log or report; keep it in memory only.

**Lessons.** Check the home quota (write 64 KB) before every VNC launch: a full `~/.cache` makes `~/.Xauthority-n` 0 bytes and gives a blank grey VNC ("No protocol specified"). SVOS needs the target arg `os_type: "svos"` (default is uefi). Details in `references/pss-presilicon-reproduction.md`.

**HSDES access without the `hsdes` CLI.** Use REST with `curl.exe --negotiate -u :`. Read `GET https://hsdes.intel.com/rest/article/<id>`. EQL: `POST /rest/query/execution/eql?start_at=1&max_results=100` with `{"eql":"..."}` sent via `-d @file`. Write `forum_notes` only on explicit user request via `PUT /rest/article/bulk/sync/<tenant>/<subject>?send_mail=false&fetch=false`, body `[{"rowNum":1,"id":ID,"rev":REV,"fieldValues":[{"sighting.forum_notes":HTML}]}]`, headers `Content-Type: application/json` and `Expect:`, `--data-binary @file` (single-article PUT returns 400). Fetch the fresh `rev` immediately before writing, keep a backup of the old HTML, merge into the existing history in week order (never replace), use the block form `<div><strong>wwNN.2:</strong></div><div>text</div>`, link bare HSD IDs/URLs, skip AI-proposal-only blocks, then read back and confirm the old text is preserved. HSDES normalizes `&#39;` to `'`, so a byte-exact compare can differ only by that.

## PSS (pre-silicon) reproduction -- Ion / SimCloud / Simics

Use this sub-workflow before the four-step analysis when a sighting requires a simulated platform. The user's working disk is `/nfs/site/disks/simcloud_wangdere_002` on **zsc2**; verify visibility and write access on the selected server and container rather than assuming SC8 has the same mounts.

1. **Capture the baseline.** Fetch the current sighting and every attachment. Extract the exact reproduction command, platform/release/profile, BIOS, guest/SVOS image, Simics build and PythonSV/test-package versions. Distinguish attached historical failures from newly reproduced observations. Preserve the unmodified baseline before any workaround.
2. **Obtain an Ion server.** Probe SSH non-interactively first. Discover eligible Ion sites/groups/resources and use a verified launch command; do not guess a group or blindly repeat a pool rejection. Record the allocated host/session. A verified existing user-owned server is an alternative, not proof of a newly allocated Ion session. Keep SSH host-key verification enabled; a trusted existing SSH hop may be used without disabling verification.
3. **Prepare an isolated SimCloud environment.** Read `simlauncher run --help` and discover the exact platform, release and optional profile with `simlauncher list --format json`. A registered release with an empty profile list is not proof the release is missing; verify whether a profile is optional before launch. The supported form is `simlauncher run [options] platform release [profile] [key=value ...]`. Confirm the configured workspace root and use a new versioned task directory on the user's disk; `--path` is relative to the configured root. Prefer `--no-autostart` while inspecting collateral. Bound cores, memory, disk and timeout; do not update shared tools or reset another instance to make room.
4. **Enter the container and start Simics.** Record the instance ID, owner, host, SSH/VNC endpoints, workspace and launch configuration. Use SSH or VNC according to the verified exposed endpoint; the VNC display number is not an SSH port. Inventory the actual model/packages and guest image. Start the documented platform target and capture startup/serial logs through guest readiness. An unrelated running container is not automatically a usable reproduction environment.
5. **Reproduce unchanged, then isolate.** Run the sighting's exact command/configuration first. Save the command, working directory, input files, timestamps, stdout/stderr and exit code. Separate environment/pre-test failure from injection, propagation and final handling. If pre-test fails, label hardware Reporter/Propagator/Consumer stages **not reached** rather than inventing a hardware error chain. Only after capturing the original failure, test one isolated workaround/change at a time.
6. **Trace all relevant logs and code.** Review every supplied attachment and each new test, guest, Simics and launcher log. Read the actual executed test/tool source and packaging manifests before assigning missing collateral to a package owner. Compare expected and installed paths, versions and file hashes. Follow evidence into Simics model source, BIOS/firmware or OS code when applicable; inspect only the relevant stage rather than assume a model bug from a guest exception.
7. **Verify and report.** Re-run the same case after a candidate change and check whether the original signature disappears and the intended injection/handling stages are actually reached. Keep historical-log evidence, live reproduction and inferred explanations separately labeled. Record unresolved access/version/source gaps, exact evidence links and the next concrete action in versioned `C:\work` artifacts. Do not claim reproduction or root cause merely because a server/container started. HSDES writeback still requires explicit approval.

Shared-environment safeguards: read existing instances without changing their workloads; create only task-specific files/resources. Stop only an identified helper created for this task when it is no longer needed. Never kill jobs by process name, flash firmware, change global package versions or weaken SSH/TLS authentication to bypass access problems.

Windows transport: use Windows paths locally and Linux paths inside the remote Bash script. When sending scripts through Python/OpenSSH, transmit UTF-8 **bytes with LF** (`input=script.encode("utf-8")`), not Windows `text=True` stdin. Explicitly invoke Bash when the remote login shell is tcsh. For a nested SSH hop, forward the script deliberately or use `ssh -n` for commands that must not consume the remaining outer script.

In every flow explanation, include one consistent concrete example with `step | caller -> callee | actual input | actual output`, citing exact logs/code. Mark values as observed, source/spec-derived or illustrative; unknown addresses, widths, register values and bus requests remain unknown. Keep initialization/configuration distinct from per-access requests. For example, the attached HSD 14029087210 log records `vtdft2.py --section 7.14 --cfgfile lcd.cfg` -> `vtd_ras.test()` -> `enable_sw_registers()` -> `os.chmod(script_path, 0o755)` -> `FileNotFoundError`; it does not prove an IOMMU register write happened. Source: [HSD 14029087210, attachment 14029087240](https://hsdes.intel.com/appstore/article-one/#/14029087210), `Q3_RAS_7.14_poison/vtd_focus_test_run_ps90434.log` L2, L47-L62.

Tooling reference: [DevTools instructions](https://github.com/intel-innersource/applications.simulators.isim.vp.devtools/blob/main/INSTRUCTIONS.md). Validate commands against the installed tool's help; do not copy historical hostnames, instance IDs or releases as current defaults.

### Proven execution recipe

Before planning or launching a PSS reproduction, read [the proven PSS recipe](references/pss-presilicon-reproduction.md). Reuse its verified execution and evidence-capture mechanics for Security, but select the security sighting's own target, firmware, policies and stimulus rather than copying the RAS case's LCD/VT-d configuration.

Use PSS here as the user's **pre-silicon workflow label**, not as an inferred HSD forum classification. Keep the Security trust-flow analysis and weekly classification rules unchanged. A guest software failure or successful console command does not prove TXT/Boot Guard/TPM/TDX/attestation behavior; verify the actual relevant trust boundary and final security action.

## General security debug report shape

For deeper per-ticket investigations, use this structure:

1. **Security flow under test** -- TXT/CBnT/TPM/TDX/DFX/SAI path.
2. **Expected trust boundary / policy** -- what is supposed to be protected or attested.
3. **Observed failure signature** -- exact log/register/tool output.
4. **Impacted component** -- BIOS, ACM, TDX Module, S3M, TPM, tboot/Linux, validation tool, Simics/PythonSV, etc.
5. **Evidence and source links** -- HSDES, logs, code, spec/wiki links.
6. **Next debug action** -- owner, rerun, missing evidence, or fix candidate.

Never post to HSDES or edit OneNote/SharePoint without user intent. For OneNote writes, the user-provided link is sufficient intent for the write, but still preserve local HTML/Markdown backups under `C:\work`.


## Security HSDES Query Rollup -> OneNote (table generation)

For "generate security debug table", security HSDES query rollups, or writing security issues to OneNote, read and follow `references/table-rollup.md` in full (collection, merge, Newly raised vs Backlog classification, table schema, forum-note writeback, TR/TC enrichment, OneNote publication and verification).

