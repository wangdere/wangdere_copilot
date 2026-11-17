---
name: ras-debug
description: >
  Debug Intel DMR/Oak Stream platform RAS (Reliability, Availability, Serviceability).
  Covers both narrow RAS (error injection then verify error handling flow is correct) and
  broad RAS (any IP error, real or injected then root cause the error origin AND verify
  post-error handling ensures system continues to run correctly).
  Invoke for ANY of: MCA (CE/UCNA/SRAO/SRAR/Fatal), system hang, unexpected reset,
  patrol scrub/ADDDC/SDDC/sparing/mirroring not working, CE flooding, WHEA/CMCI events,
  EWL/RC Fatal in BIOS log, PCI AER/DPC, CXL errors, D2D errors, PUNIT bank errors.
  Also covers RAS HSDES saved-query rollups: when asked to analyze sighting and/or
  pre-sighting query IDs and write a compact issue table into a OneNote link.
  Also invoke for PSS/pre-silicon RAS reproduction using Ion, SimCloud and Simics.
  Proactively invoke even if the user just says "memory errors", "system hang", or
  "reset issue" -- if an IP reported an error or the system stopped running correctly,
  this skill applies.
---

# RAS Debug -- Intel DMR / Oak Stream

---

## FRAMEWORK (LOCKED -- DO NOT MODIFY WITHOUT USER APPROVAL)

> This framework governs every RAS debug session. Structure and rules are fixed.
> Content under each step (reference tables, code examples, sub-workflows) may be added or updated freely.

---

### Analysis Integrity Rules (LOCKED)

These rules apply to ALL steps and ALL evidence sources:

**Rule 1 -- HSDES Comments Are Reference Only**
When analyzing an HSDES ticket, comments (scrub_notes, forum posts, owner updates) are
**for reference only**. They may contain hypotheses, incorrect assumptions, or incomplete
information written at a point when the root cause was not yet known.
- You MUST NOT use comments as the basis for conclusions.
- You MUST form your own independent analysis from: logs, registers, source code, and specs.
- Comments may be used to **generate initial hypotheses** or **point to evidence**, but every
  conclusion in your output must be backed by primary evidence (log line, register value,
  code snippet + file:line, spec section).

**Rule 2 -- No Assertion Without Evidence**
Every claim must be supported by at least one of:
- Hardware register value (from PythonSV or log)
- Source code snippet with file path and line number
- Log line (serial log, BIOS log, dmesg) with exact text
- HAS / PAS / spec section reference

"I believe...", "likely...", "probably..." are only acceptable in the **hypothesis** section
of Step 2. By Step 3, every suspect point must be Confirmed / Ruled Out / Inconclusive
with cited evidence.

**Rule 3 -- Independent Analysis First**
Before reading HSDES comments: gather and analyze primary evidence independently.
Then cross-check against comments. If your analysis contradicts a comment, your
evidence-backed analysis takes precedence.

**Rule 4 -- Analysis Consistency Tracking**
For every debug session on a specific problem, maintain a running record of all previous conclusions and user Q&A.

At the **start of every new turn** in the same debug session:
1. **Recall** all prior conclusions (Step 1 location, Step 2 chain, Step 3 evidence, Step 4 findings, any Q&A).
2. **Check for conflicts**: Does any new evidence or user question contradict a previous conclusion?
3. **If a conflict is found**:
   - Immediately report: "Warning: Previously I concluded [X] (based on [evidence]). New evidence [Y] contradicts this. Correcting to: [Z]."
   - Correct the affected step(s) in the analysis.
   - Update the KB entry if the correction changes a saved conclusion.
4. **If no conflict**: briefly confirm consistency before proceeding.

This rule ensures the analysis self-corrects and the user is never misled by stale conclusions.

**Rule 5 -- All Logs Must Be Reviewed Before Final Report**
For any HSDES sighting, you MUST review ALL attachments before issuing a Step 4 report.

1. List ALL attachments: `hsdes attachment list <article_id>`
2. Download and scan EVERY attachment before giving any conclusion.
3. Every attachment must be consistent with the leading theory:
   - Failure logs: must exhibit the same root cause evidence.
   - Workaround/mitigation logs: must be explainable by the theory.
   - If logs contradict each other: DO NOT issue final report. Ask:
     "Log [A] and Log [B] show different behavior: [describe].
      Can you tell me how each log was captured (test setup, BIOS config, what was changed)?"
4. Only when ALL logs support the same leading theory is the analysis complete.

**Rule 6 -- Every Conclusion Must Cite Exact Source (log file + line, spec §, code file:line)**
Every technical claim in ANY output — chat response, task_complete summary, KB entry, or bullet list — must include the exact source in the format below. No conclusion without a citation is acceptable.

Citation format by source type:
- BIOS serial log: `<filename> L<line>: <exact log snippet>`
- PythonSV output: `<filename> L<line>: <field_name> = <value>`
- BIOS source code: `<relative_path>:<line> <FunctionName>()`
- HAS/PAS spec: `<Doc Name> §<SectionNumber> <SectionTitle>` + URL
- HSDES ticket: `HSD-<ID>` + URL

If a conclusion is an **inference** (not directly stated in any source), it MUST be labeled:
`⚠️ Inferred from [source + logic]: not confirmed by direct spec/log statement`

Failure to cite = the conclusion must be retracted and rederived with citations before being used.

**Rule 7 -- HSDES Comment Requires User Approval Before Posting**
NEVER post a comment to HSDES (`hsdes comment add` or any HSDES write API) without explicit user approval.

Workflow:
1. Draft the comment text and show it to the user in full.
2. Wait for the user to say "ok", "approve", "post it", or equivalent.
3. Only after explicit approval: execute the HSDES comment post command.
4. If the user edits the draft, apply edits and confirm before posting.

This applies to ALL HSDES write operations: comments, label changes, field updates, attachment uploads.
Violations of this rule cannot be undone — HSDES comments are visible to all stakeholders immediately.

---

### Step 1 -- Identify the Error Location

Determine **where** the failure is:
- Which IP reported the error? (hardware block, firmware module, interface)
- Which code path / API / protocol interface shows the anomaly?
- What is the observable symptom? (MCA bank, hang postcode, EWL code, log message, register value)

**Output of Step 1**: A precise description of the error location.
Example: "MCi_STATUS on MCCHAN Bank 21 is valid with UC=1, MCACOD=0x0080 -- memory
uncorrected error on Socket0/IMH0/MC0/SubCh0"

---

### Step 2 -- Map the Error Propagation Chain

> For RAS debug, we do NOT immediately investigate WHY the error occurred.
> First, establish whether the error was **handled correctly end-to-end**.

Identify the three roles in the error propagation chain:

| Role | Definition | Question to Answer |
|------|------------|-------------------|
| **Reporter** | The IP that first detected and reported the error | What error did it report? What signals/registers/logs does it produce? |
| **Propagator(s)** | IPs that relay, transform, or act on the error between Reporter and Consumer | Did each Propagator pass the error correctly? Did any drop, misclassify, or modify the error incorrectly? |
| **Consumer** | The final handler that takes action on the error | Did it receive correct error info? Did it take the expected action? (logging, RAS response, OS notification) |

**Debug process**:
1. Start at the **Consumer** -- is its behavior what we expect?
2. If Consumer behavior is wrong, trace back: Consumer -> each Propagator -> Reporter
3. At each step, verify: did this stage receive the correct input and produce the correct output?
4. **Narrow down** to the specific stage where the chain breaks

**Output of Step 2**: Reporter -> Propagator(s) -> Consumer chain, with specific suspect point(s).
Example: "Reporter: HAMVF reports CE (MCI_STATUS uc=0). Propagator: RAS IP -> PUNIT.
Consumer: BIOS SMI handler. Suspect: BIOS SMI handler ran but did not trigger ADDDC --
suspect point is the ADDDC threshold check in MemRasSmiHandler."

---

### Step 3 -- Verify the Suspect Point(s)

Narrow down to the specific point(s) from Step 2. Verify each with **concrete primary evidence**.

For each suspect point, gather evidence from ALL applicable sources:

| Evidence Source | What to Look For |
|----------------|-----------------|
| **Hardware registers** (PythonSV) | Register values that confirm or deny the suspect behavior |
| **BIOS source code** | The specific code path; conditions, thresholds, policy flags (file:line required). Intel BIOS repo: `https://github.com/intel-restricted/firmware.boot.uefi.iafw.intel`; EDK2 repo: `https://github.com/intel-restricted/firmware.boot.uefi.iafw.externalmirror.edk2` |
| **pCode source** | Power management responses, mailbox handling, MCA trigger logic. Repo: `https://github.com/intel-restricted/firmware.power.soc.pcode-cbb-a0` |
| **PrimeCode source** | IMH-side error handling, FIRMWARE_MCA_COMMAND write path. Repo: `https://github.com/intel-restricted/firmware.management.primecode.firmware` |
| **S3M / oCode source** | Security / OOB management involvement if applicable. S3M repo: `https://github.com/intel-restricted/firmware.security.s3m.fw`; oCode repo: `https://github.com/intel-restricted/firmware.management.oobmsm.firmware/tree/oobmsm_3_0` |
| **Linux kernel source** | `drivers/acpi/apei/ghes.c`: GHES notify path (`ghes_proc`, `ghes_read_estatus`, `ghes_do_proc`, `ghes_clear_estatus`); `drivers/acpi/apei/bert.c`, `einj.c`; memory failure path (`mm/memory-failure.c`); MCE handler (`arch/x86/kernel/cpu/mce/`). Use when OS-side CPER delivery, APEI notification, or memory offline behavior is suspect. Repo: `https://github.com/intel-innersource/os.linux.kernel.bkc` |
| **OpenBMC / ras-manager source** | `raslib/bmc/HostComm/Mmbi.c`: `MmbiSendCmd`, `MmbiRead`, `SetSCIEvent`, `MMBI_MISSING_SCI_WA_ENABLED`; `raslib/bmc/ErrorListeners/WheaCompat.c`: CPER construction; `src/ras_manager.cpp`: `sendWhea`, `signalSCILine`, `SIOSetBMCSCIEvent`, `CperSignalListenerCallback`. Use when BMC RAS Offload path (CPER creation → MMBI write → SCI → OS GHES) is suspect. Repo: `intel-collab/firmware.bmc.openbmc.applications.ras-manager` (access via `gh` CLI). |
| **Serial log / BIOS log** | EWL codes, debug prints, postcode sequence, timing relative to error |
| **HAS / PAS spec** | Expected hardware behavior; register field definitions |

**Requirement**: Every suspect point must be Confirmed / Ruled Out / Inconclusive
with cited evidence. No conclusion from HSDES comments alone.

**Output of Step 3**: For each suspect point -- status + supporting evidence.

---

### Step 4 -- Analysis Report

**1. Title**
One-line description of the issue.

**2. Problem Statement**
- What feature / process failed?
- What is the impact? (system hang, data corruption risk, OS not notified, RAS action not taken)

**3. Error Propagation and Handling Flow**
Full Reporter -> Propagator(s) -> Consumer chain.
What each stage was supposed to do vs. what it actually did.

**4. Leading Theory**
- At which point did the chain break?
- Why did it break? (design bug, firmware bug, config error, race condition, etc.)
- Evidence: cite register values, code snippets (file:line), log lines, spec sections.

**5. Fix Proposal or Next Steps**
- If root cause **confirmed**: fix proposal (BIOS patch / pCode fix / config change / workaround)
- If root cause **NOT confirmed**: for each unresolved suspect point, state:
  - Why analysis could not continue (missing log / missing register dump / missing source access / missing spec knowledge)
  - What is needed to proceed
  - Proposed next action

---

## END OF FRAMEWORK

---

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

Before planning or launching a PSS reproduction, read [the proven PSS recipe](references/pss-presilicon-reproduction.md). It captures the successful simulated-guest reproduction, not just the earlier server bring-up plan: noninteractive submission and recovery, explicit read-only guest media, model/card identity, root-console input, raw-byte logs and independent testcase exit status.

Use PSS here as the user's **pre-silicon workflow label**, not as an inferred HSD forum classification. Keep the locked RAS framework and weekly OneNote workflow unchanged. For a pre-test failure, identify exactly which injection/handling stage was not reached; earlier setup may still have touched registers. A reproduced software signature is not proof of a completed RAS validation or a confirmed model root cause.

---

## RAS HSDES Query Rollup -> OneNote Workflow

Use this workflow when the user asks for wording like:
- "把 sighting 的 query X 和/或 pre-sighting 的 query Y 里面的 RAS 问题分析并写入 OneNote link Z"
- "analyze RAS issues from HSDES query X/Y and paste/write the summary table to OneNote"
- "presighting and sighting may be clones; merge them and write to OneNote"

This is a **query rollup / status table workflow**, not a full Step 1-4 root-cause investigation. Do not claim confirmed root cause unless the ticket has primary evidence. HSDES comments can be used for current debug progress and clone linkage, but conclusions must remain qualified.

### Table-generation scope

Align common table schemas, statistics, update-source collection and publication only. Keep the RAS Newly raised/Backlog rules below and the Security classification rules independent. Do not change either domain's debug methods, evidence framework or per-ticket report structure.

### Mandatory leading summary

Place the following four summaries at the beginning of every review, before the Newly raised / Backlog detail tables. State the query scope, capture time, count unit, active-status definition, and any unavailable sources. A list of detailed issues alone is not a complete review.

1. **Priority summary**: group all active displayed sightings/pre-sightings by their own raw `priority` field (P1, P2, P3, etc.; missing values in `priority unavailable`). Use `id | title | owner | component | component_owner | blocked_TR`. Apply the same raw-owner, raw-component and independently sourced component-owner rules as the Component summary; reuse the same owner/source values across summaries. Active means non-terminal, including `open` and `root_caused`; do not accidentally drop an unresolved awaiting-fix issue. Retain the established confirmed-clone display deduplication.
   - `blocked_TR` is the unique number of formally associated TRs currently failed or blocked, not the total number of associated TRs. Show the split, for example `5 (Fail 3 / Blocked 2)`, with clickable TR provenance.
   - Read the actual TR status/reason fields: a `complete` TR with `reason=fail` is a failure, while a passed TR is not. Preserve the query's verified status vocabulary; do not infer outcomes from titles or treat all `complete` TRs as passes. A TR matching both descriptions counts once.
   - Verify formal `sighting_info`; a confirmed clone-source match may contribute if explicitly labeled. Deduplicate TR IDs per issue and independently across overall totals. If lookup is incomplete, write `pending` or `unavailable`, not zero.
   - Apply one Fail/Blocked-only filter to both the summary and the Newly raised/Backlog TR-to-TC column. Display and count only failed or blocked TRs and their parent TCs; exclude `open / not_run`, `complete / pass`, and all other non-Fail/Blocked outcomes from both lists and totals. Do not add unfiltered association totals or excluded-outcome lists to these cells. Keep excluded raw records only in the evidence manifest. Annotate retained mapping entries with actual status/reason and verify each issue's detail TR count equals its summary `blocked_TR`.
2. **Component summary**: group the same active issues by the displayed article's own raw `component`, without merging aliases or inferring a component from the title. Use `id | title | owner | component_owner`.
   - `owner` is the displayed sighting/pre-sighting's raw `owner`, not its submitter. Resolve names when available; show `unassigned` if blank.
   - `component_owner` is the assigned owner of the corresponding component-team issue, with the source link. For Simics, read the linked Simics issue/Jira assignee. For PythonSV/tool issues, read the corresponding `sys_val_tool` ticket (or the verified actual tool-support tenant such as `services_sys_val`) and its raw owner. Validate the transfer/reference relationship; do not choose a similar unrelated issue or substitute a reporter, comment author, PR author, or sighting owner.
   - If several relevant component tickets exist, list each owner/source rather than guessing one. On missing linkage, unassigned tickets or access denial, state the exact limitation. Ownership lookups are separate from, and must not expand, the permitted `days_no_update` sources.
   - Verify Jira authentication against `https://jira.devtools.intel.com/rest/api/2/myself` using the authentication method actually used to read issues. A Windows SSO `curl --negotiate -u :` HTTP 401 does not invalidate a successful explicit-account HTTPS Basic check. Do not overwrite fresh authenticated Jira results with an unrelated failed SSO preflight or reuse a partial old owner cache as if it covered all current Jira keys.
   - When the user supplies current credentials, hold them only in memory and never save them in scripts, reports or skill files. Keep TLS certificate validation enabled; a Python certificate-chain failure is not a rejected password. Use the trusted corporate CA configuration or the Windows certificate-trust transport rather than disabling validation. Fetch all relevant issue assignees and authoritative `fields.updated` values with capture timestamps; distinguish account authentication failure, issue-level access failure and a readable but unassigned issue.
   - Do not reuse a historical `account SSO HTTP401` message as the current component owner. With user-supplied current credentials, check `/rest/api/2/myself` and then every relevant `/rest/api/2/issue/<key>?fields=assignee,updated` using the same authenticated transport. Record sanitized HTTP outcomes and capture times, never credentials or Authorization headers. A successful account check does not prove access to each issue; retain an exact issue-level limitation when a read fails.
3. **Age summary**: group the same active issues by `local today - displayed article.submitted_date` in whole calendar days, using `id | title | owner | component | component_owner | age`. Reuse the Priority/Component summaries' raw owner, raw component and independently sourced component_owner values and links, including explicit unavailable/unassigned limitations. This is issue lifetime, not `days_no_update`; do not use updated_date or an older clone's submitted date.
   - Use mutually exclusive ordered bands `> 2 months`, `> 1 month`, `> 2 weeks`, `> 1 week`, `in 1 week`; assign to the first matching band. Month cutoffs are calendar months, not assumed 30/60 days. Exactly seven days belongs in `in 1 week`; exactly fourteen days is not `> 2 weeks`. Missing/invalid dates belong in `age unavailable`, never silently omitted.
   - Show the age in days and the clickable source's submitted date, so bucket assignment can be checked.
   - In the `id` cell of every Priority, Component, and Age summary row, render the normal clickable HSD ID and directly below it a separate clickable label `Debug table`. The `Debug table` hyperlink must jump to that issue's exact row in the lower `Newly raised` or `Backlog`/`Legacy` detail table, not merely to the page or section. All three summary appearances of the same issue must target the same detail row.
   - For native OneNote output, use a two-phase publish. After OneNote assigns object IDs, use the issue's detail-table **title paragraph** as the exact destination. Locate the first `OE` in the third (`title`) cell and ask OneNote for its canonical link with `GetHyperlinkToObject(<target page ID>, <actual title OE object ID>, [ref]$link)`. Do not assume a hidden text object has ID `OE + 1`: on some native pages that ID does not exist (0x80042014). Do **not** manually place the XML `Row.objectID`, `Cell.objectID`, or raw `OE.objectID` into the URL: those IDs are not the canonical `object-id={GUID}&<anchor>` form used by OneNote navigation. Store the actual title object ID and exact returned hyperlink for every issue, then reuse that issue-specific link in its Priority, Component, and Age summary rows.
   - When a review is copied, moved or renamed, regenerate canonical destinations separately for the actual destination page. Replacing only the page name or `page-id` does not validate the row anchor. Compare the stored page GUID **and** canonical object GUID/anchor with the actual `GetHyperlinkToObject` result; do not compare URL object GUIDs directly with raw XML object IDs or infer a correction by adding/subtracting one. For a link-only repair, preserve all detail rows, manual notes, native object IDs and every non-target cell's text and hyperlink sequence under a fresh concurrency guard.
4. **All-status pivot -- RAS sightings only**: rows are the raw HSD `status`; columns are the raw HSD `component`; each cell is the count. Include both row Total and column Total and the grand total. Label the table **Overall pivot -- status x raw component; historical RAS sightings only**.
   - For RAS reviews, include only verified sightings: raw `sighting.forum_level=l2.sighting` (or an explicitly verified equivalent sighting classification). Exclude `l1.presighting` / pre-sighting records from every cell, total and pivot-source list, even when they are confirmed clone sources. Do not infer classification from titles; disclose missing/unreadable classification rather than silently counting it as a sighting.
   - Use the full explicitly stated in-scope historical **sighting-only** population, including `complete`, `closed`, and `rejected`, not only active sightings. Never include unrelated PSS query rows.
   - Unless the user requests logical clone-deduplicated issues, count distinct sighting article IDs once, including separately filed sighting clone-source records, and label this as **sighting HSD-record count, not clone-deduplicated problem count**. Keep this distinct from the active summaries' merged display count.
   - This sighting-only rule applies only to the RAS Overall pivot. Do not remove pre-sightings from Priority/Component/Age summaries, Newly raised/Backlog details, TR/TC mapping or clone-cleanup handling under their existing rules. Do not change the separate Security workflow's pivot policy.
   - State whether history is the saved-query population alone or also includes established previous-review IDs. Do not claim all-time completeness if queries omit historical closed records. Do not include support/BIOS tickets merely fetched as component-owner or age evidence.
   - Bucket missing raw components as `component unavailable`. Validate that cell, row, column and grand totals reconcile, every active issue appears exactly once in each active summary, and no summary silently drops missing fields.
   - **Compact pivot layout**: size each numeric column independently to its largest displayed count (including totals), plus minimal readable padding. Allow only the extra width needed for a preferably two-line component header; wrap at existing spaces, dots, underscores or hyphens without renaming the raw component. Size the status column to its actual labels. Do not reuse detail-table widths, divide a page-wide width equally, or stretch this pivot to fill the page; its overall width must be the sum of its compact content-sized columns. Center numeric values and lock native OneNote column widths. Render-check that counts remain on one line, headers preferably use two lines, and no text is clipped. Apply this on the next generation; do not republish an existing page merely to record this preference.

### Required output table schema

Default OneNote rollup table columns:

| id | forum | title | submitted_by | forum_notes | component | days_no_update |
|----|-------|-------|--------------|-------------|-----------|----------------|

Do not generate a separate dated meeting-action column or `next_debug_step`. Append the current meeting's dated action block inside each issue's existing `forum_notes` cell, after its selected two-week history. Use an explicitly requested label, for example `ww47.2:`, even if the page title is dated Monday. Otherwise derive the ISO week/year from the requested meeting/page context and use the established Tuesday (`.2`) cadence; disclose the resolved meeting date and any page-date mismatch. Do not use the report-generation weekday as the meeting weekday.

Column rules:
- `id`: clickable HSDES article link. If a pre-sighting has been cloned/promoted into a sighting, list **only the sighting ID**; never render `sighting / pre-sighting`.
  - Every Newly raised and Backlog/Legacy detail row must also contain a separate clickable `back` label in this cell, preserving its HSD and TR-to-TC links. It must return to the `2. Component summary` heading on the actual destination page. Obtain the heading paragraph's canonical native link with `GetHyperlinkToObject` after publication; never fabricate the object anchor or reuse a previous page's link. For local HTML, use an explicit heading anchor. This supplements, rather than replaces, the summaries' issue-specific `Debug table` links.
- `forum`: show `Sighting` or `Pre-sighting`, derived from the HSDES `sighting.forum` / `sighting.forum_level` fields. A merged clone row whose displayed ID is the sighting must show `Sighting`.
- `title`: concise HSDES title; remove redundant bracket noise only if it does not change meaning.
- `submitted_by`: use the HSDES article field `submitted_by`. Do not substitute transition `changed_by`. Fetch `submitted_by` from the raw HSDES REST article payload (`https://hsdes.intel.com/rest/article/<id>`); do not rely on `hsdes eql` / `hsdes article get` if those display layers omit the field. Resolve the returned IDSID to the Intel directory display name when possible (for example Graph `mailNickname`).
- `forum_notes`:
  - **Backlog**: reconcile previous-review/manual notes with fresh HSDES `sighting.forum_notes`, preserving wording and links, then apply the two-week display window below. Keep the complete merged history in the evidence backup, not in the displayed cell.
  - **Newly raised**: independently analyze the article's primary evidence first and ensure the cell contains both an `Impact:` statement and an observed `Signature:` statement. Use the HSD description, reproduction steps, expected/actual results, register/log output, and attachments; comments may guide the search but must not be treated as confirmed evidence. If raw `sighting.forum_notes` already contains accurate Impact and Signature sections, preserve them. If either section is absent or the field is empty, generate the missing content rather than leaving the cell blank.
  - The generated signature must describe the concrete observable failure (exact return code, postcode, register value, log text, hang point, or expected-vs-actual behavior), not a suspected root cause.
  - Every HSD article reference must be clickable in HSDES Rich Text and OneNote/report HTML. Convert bare IDs such as `16031995456` and full HSDES URLs to `<a href="https://hsdes.intel.com/appstore/article-one/#/<ID>"><ID></a>`. Do not double-link IDs already inside anchors. Preserve the existing block style where possible. Formatting does not control whether an L2 field is gray/read-only; that is controlled by HSDES UI/forum-lead rules.
  - After the preserved introductory context and selected two-week historical notes, append a dated paragraph such as `ww47.2:` and two or three very short actionable sentences with the AI's current recommendation. Label recommendations as AI proposals in the review legend, not approved MoM decisions. Do not repeat Impact/Signature or invent an owner commitment or ETA. Preserve distinct existing manual content under the same date and append only missing recommendations; never duplicate the date heading or identical action on regeneration.
  - When a displayed sighting has an open/non-terminal confirmed pre-sighting clone, include the clickable `Close pre-sighting <ID>.` reminder in this dated block within its two-to-three-sentence budget. Do not add it for a `complete`, `closed`, or `rejected` clone.
- `component`: use raw HSDES field `component` from the displayed article. Do not infer, normalize, or override it from title, comments, reproduction evidence, or analysis. If missing, write `component unavailable`.
- `days_no_update`: use the most recent update among the displayed HSD, its permitted parent/child HSD traversal, and links in **Additional URL Information**. This rule replaces the old one-hop/all-relationships rule for every row, not only rows whose own date is missing.
  - Traverse formal issue-bearing HSD relationships only when the verified relationship is `parent-child` or `child-parent` (or its verified parent/child equivalent). Follow these edges recursively in both directions, using a visited-ID set to stop cycles. Exclude `related-link`, duplicate/clone-only references, containers/folders, TR/TC structures and feature definitions from this hierarchy traversal.
  - At each visited issue HSD, read the actual **Additional URL Information** field; for `sighting_central.sighting` this is raw `sighting.url` (multi-hyperlink). Parse its actual hyperlinks and URL text, not descriptions, comments, forum notes or similar titles. Include explicitly supplied HSD URLs and external URLs. An HSD reached through this field may be followed through the same permitted hierarchy/Additional-URL rules; structural/test records are not expansion roots.
  - A related/clone HSD can contribute only if independently reached by an allowed parent/child path or an explicit Additional URL Information hyperlink. A `related-link` alone never qualifies, even for a hidden clone source. Do not expand dates using component-owner evidence.
  - Read HSD `updated_date`; for an external URL read its authoritative last-update field, such as Jira `fields.updated` or a verified document/repository update timestamp. External updates participate in the maximum too; do not substitute a last-comment date or assume an HTTP response Date header is a content-update time.
  - Deduplicate by HSD ID and canonical external URL. Compare verified timestamps, retaining their source timezone information; do not invent UTC for an offset-free HSD timestamp. If cross-system ordering cannot be established, disclose the limitation instead of claiming an exact latest source.
  - Compute `local calendar date today - latest permitted update date`. Show the exact winning source, and show **every permitted link's latest update timestamp** and clickable source in this column, for example:
    ```text
    1 d (latest: <clickable source> updated <timestamp>;
    HSD: <clickable displayed ID> updated <timestamp> [self];
    HSD: <clickable ID> updated <timestamp> [parent/child path];
    Additional URL: <clickable URL> updated <timestamp or unavailable>)
    ```
  - On unreadable links, missing/invalid dates, access denial or incomplete traversal, retain the source link with `updated unavailable` and the reason. Qualify any numeric age as based on accessible sources only, not a verified whole-issue latest update. If no valid permitted timestamp exists, show `unavailable` with the discovered links, never zero.

Legacy/transition note: older tables used `impact_and_signature`, `suspect component`, and `debug progress`. When the user explicitly asks for the new forum-note-driven workflow, prefer the schema above.

### HSDES collection steps

1. Extract every `queryId=` from the user-provided HSDES URLs.
2. For each query:
   ```powershell
   hsdes query scope <query_id>
   ```
3. Execute the verified saved-query filter with complete pagination. The example below is a page-size example, not a 100-row completeness limit:
   ```powershell
   hsdes eql "<example_eql without terminal pagination changes>" -n 100 -f json
   ```
   If scope discovery returns an empty/generic filter, read the exact saved query through `https://hsdes.intel.com/rest/query/<query_id>` instead of running an unbounded tenant scan. Follow the verified pagination mechanism, deduplicate IDs, and reconcile the collected population with the query's reported total before declaring collection complete. An interrupted or unreadable page means incomplete collection, not an empty result.
4. Fetch each unique article with details:
   ```powershell
   hsdes article get <id> --include summary,description,comments,links --format json --output detailed
   ```
   Retain the current status plus `sighting.forum` and `sighting.forum_level` for forum classification and clone cleanup actions.
5. Fetch submitter from the HSDES article field `submitted_by`.
   - The `sighting_central.sighting` schema defines `submitted_by` as the system/person field for who submitted the record.
   - Use the raw REST article endpoint when the CLI display layer hides the field:
     ```powershell
     curl.exe --location --negotiate -u : "https://hsdes.intel.com/rest/article/<id>"
     ```
     Parse `data[0].submitted_by` from the JSON response.
   - Resolve the returned IDSID to an Intel directory display name when possible, e.g. Graph `/users?$filter=mailNickname eq '<idsid>'&$select=displayName,mailNickname`.
   - Do **not** use the initial transition `changed_by` as submitter; that value can be an audit actor and is not the requested submitter field.
6. Merge duplicate issues across pre-sighting/sighting using:
   - `links` with `related-link` pointing to another queried article.
   - comments containing "cloned to sighting", "promoted to sighting", or "clone from presighting".
   - identical normalized title plus matching signature.
   - When a clone pair is confirmed, keep one row and display only the sighting ID. Retain the pre-sighting for status and TR/TC mapping; its date qualifies only through the permitted parent/child or Additional URL Information traversal, not clone bookkeeping.
   - If that hidden pre-sighting is still open/non-terminal, include `Close pre-sighting <ID>.` in the appended dated block of `forum_notes` within its two-to-three-sentence budget; if it is `complete`, `closed`, or `rejected`, do not add a closure action.
7. Build the `days_no_update` manifest using the column's parent/child and Additional URL Information traversal. Record each permitted edge/field origin, unique source URL, raw update timestamp, read error and selected newest source. Assert that related-only HSDs are excluded and every permitted source appears in the cell. Use a visited set, not a depth-one restriction; incomplete collection must remain explicitly qualified.


### Coral Rapids SP weekly review rules

For the recurring Cor SP RAS weekly rollup, use these fixed saved queries unless the user explicitly overrides them, selecting RAS rows rather than unrelated Security/PSS records:
- Sighting query: `14028393469` (`https://hsdes.intel.com/appstore/generalapps/#/pages/community/14026598729?queryId=14028393469`)
- Pre-sighting query: `14028393596` (`https://hsdes.intel.com/appstore/generalapps/#/pages/community/14026598729?queryId=14028393596`)
- Cor SP TR query: [16031701939](https://hsdes.intel.com/appstore/generalapps/#/pages/community/1202528675?queryId=16031701939). Start TR discovery from this saved query; its exact REST endpoint is `https://hsdes.intel.com/rest/query/16031701939`.
If query-scope discovery returns a generic or empty filter, execute the exact saved query with complete pagination. Include established prior-review records for explicitly labeled historical scope; do not broaden to all tenant records.

Weekly review handling:
0. Before generating the new review, read the exact prior MoM and fresh authoritative HSDES fields. Compare each prior `forum_notes` cell against its exact article's `sighting.forum_notes`, using the merge equivalence rules below; report matched, missing and unreadable content separately with source links. Do not claim prior notes were written back merely because they appear in OneNote. A request to verify synchronization does not authorize HSDES mutation; any missing writeback still requires explicit approval.
1. Split rows into `Newly raised` and `Backlog` sections.
2. Treat any issue whose HSD ID appeared in the previous review page/table as `Backlog`, even if it was `Newly raised` in that previous review. Keep the RAS classification policy; do not import Security capture-mode promotion/window rules.
3. For backlog rows, merge the previous review's `forum_notes` with distinct additions from freshly read HSDES notes using the preservation/deduplication rules below, then apply the two-week display window. Preserve selected entries' exact wording and hyperlinks; retain omitted older history in backups, never delete it from HSDES or the previous review.
4. Append the fresh dated meeting-action block at the end of each `forum_notes` cell, after its selected two-week history. Never generate a standalone week/date or `next_debug_step` column. On a schema-only regeneration, move the existing dated action into that cell verbatim and preserve all other manual content; do not recollect TR/TC data or refresh unrelated fields.
5. For every newly raised row:
   - Independently derive concise `Impact:` and `Signature:` sections from primary HSD evidence before generating the table.
   - Preserve valid raw `sighting.forum_notes`, but generate any missing Impact or Signature section; an empty `forum_notes` cell is not allowed.
   - Keep `component` strictly from the raw HSD field; do not infer or replace it.
   - Append the concise dated recommendation after the Impact/Signature and any selected history in the same `forum_notes` cell; do not substitute recommendations for Impact/Signature.
   - Before publication, validate that every newly raised row has non-empty `forum_notes` containing both `Impact:` and `Signature:`. Stop publication and fix the row if either is missing.
6. Remove standalone terminal tickets, including `complete`, `closed`, and `rejected`, from the active summaries and detail tables; retain terminal **sightings only** in the historical RAS pivot. Pre-sightings never contribute to that pivot, regardless of status or clone linkage. For a confirmed pre-sighting-to-sighting clone pair, display only the sighting ID regardless of the pre-sighting status. Retain the hidden pre-sighting for TR/TC mapping and closure reminders; its date contributes only through the permitted parent/child or Additional URL Information traversal. If it remains open/non-terminal, include `Close pre-sighting <ID>.` in the appended dated `forum_notes` block.
7. Use `submitted_by` for the `submitter` column. Do not use `changed_by` from transitions.
8. When writing the weekly text back to HSDES `sighting.forum_notes`, use HSDES UI-compatible Rich Text and preserve the existing style where possible. Avoid a bare fragment such as `Impact...<br />Signature...` because the HSDES UI may display it poorly. Do not assume changing between `<div>` and `<p>` will make an L2 field manually editable; gray/read-only L2 `forum_notes` is normally a forum-lead access rule, not an HTML-format problem.
9. When writing HSD references into `sighting.forum_notes`, convert every bare HSD ID and full HSDES URL to a clickable canonical `<a href="https://hsdes.intel.com/appstore/article-one/#/<ID>"><ID></a>` anchor. This applies to related issues, clone IDs, dependency IDs, closure reminders, and URLs inside the appended dated meeting-action block.
10. For HSDES automation updates, set notification mail off (`send_mail=false`) in the same update payload/parameter whenever possible so watchers are not spammed.
11. OneNote publication does not authorize HSDES writes. When the user explicitly requests HSDES writeback, merge only the requested content using the forum-note merge rules below. AI proposals appended to the displayed `forum_notes` cell are not automatically approved for HSDES writeback; include them only when the user explicitly requests that content.
12. For L2 sightings (`sighting.forum=pss`, `sighting.forum_level=l2.sighting`), HSDES Web UI manual editing of `sighting.forum_notes` is controlled by the `sighting_central.sighting` UI rules, not by HTML formatting or `co_owners`. The rule set disables `sighting.forum_notes` by default on record load and enables it only for forum leads (`IRulesLibService.checkUserInADGroup('${$LOGONID}','hsdes_sightings_forum_leads')`) or for presighting forums. If a user sees a gray `forum_notes` field on L2 tickets, adding them to `collaborators` or `co_owners` will not make the UI editable; they need forum-lead access, or the notes must be updated through approved automation/API with `send_mail=false`.

### Two-week forum-note display window

This is a new-review display filter only, not a destructive history merge or HSDES writeback rule.

1. For each issue, reconcile prior/manual notes and fresh HSD notes before filtering. Keep undated introductory context, Impact and Signature outside the weekly-history limit; do not invent dates for undated text.
2. Resolve the meeting ISO week/year. Start with the two consecutive weeks immediately before it. For a ww47 meeting, try ww46/ww45; if a week has no entries for this issue, move the entire window back one week to ww45/ww44, then ww44/ww43, until both weeks contain entries. Handle year boundaries with actual week dates, not week-number subtraction alone.
3. Copy only dated history in the selected two-week window, preserving all distinct entries, original date labels, wording and hyperlinks in chronological order. If no complete consecutive pair exists, show the latest two distinct available prior weeks (or the sole available week) and explicitly disclose the fallback; never fabricate missing notes. Keep current/future-week manual or approved notes separately labeled, not silently deleted or counted as prior-week history.
4. Keep a versioned evidence manifest recording the meeting date/label, selected weeks, fallback, full merged notes, displayed notes and source links. Previous OneNote pages and complete HSD history remain unchanged. Preserve manual content already on a populated destination; the filter is not authorization to remove it.

### Forum-note merge and writeback rules

Apply these rules to an explicitly authorized HSDES writeback and to reconciling existing review notes with freshly read HSD notes. Generating or publishing a OneNote table alone never authorizes HSDES mutation.

1. Match each row to its exact sighting/pre-sighting ID. Write only the authorized `forum_notes` content into `sighting.forum_notes`; do not include ID/TR/TC mappings, title, submitter, component or unapproved AI proposals appended under the meeting date. A shortened two-week display cell must never replace the full authoritative field: merge distinct authorized additions into the complete existing history.
2. Read and back up the authoritative current field before merging. Distinguish an explicitly empty field from an omitted/unreadable field. Preserve existing undated introduction, Impact, Signature, ETA, dated history, wording, uncertainty and hyperlink targets. Add only distinct supplied information; never replace the entire history with the latest cell or reinterpret a tentative ETA as confirmed.
3. Deduplicate equivalent statements despite harmless HTML/whitespace differences or week-label case (`ww`, `WW`, `Ww`). Preserve distinct information under the same date, and do not collapse different hyperlink targets or changed technical values merely because some visible text matches. Skip the update when the merged content is unchanged.
4. Sort dated entries chronologically by numeric week and numeric day, not lexicographically: `ww43`, `ww43.2`, `ww43.3`, `ww44`, `ww44.2`. A week-only entry precedes all day-specific entries in that week. Merge distinct content into its matching week/day block without duplicating headings. Preserve undated introductory sections before dated history; do not invent week-only headings or assign today's date to supplied undated/historical text. Resolve the year from explicit context before ordering entries across a year boundary.
5. Preserve the user's supplied date labels and text. A newly generated action may use the current local ISO week/day, but an approved `ww44.2` update must not be relabeled with the writeback date. This ordering rule takes precedence over an old append-at-end convention.
6. Preserve Rich Text blocks and existing anchors. Linkify new bare HSD IDs/full HSD URLs with canonical clickable HSDES anchors without nested links. Keep the approved content's meaning and punctuation; formatting is not permission to rewrite it.
7. Re-read immediately before writing; if notes/revision changed, rebuild against the fresh value rather than overwrite a concurrent edit. Use revision-based optimistic locking where supported. Submit only the requested notes field and the supported `send_mail=false` notification control; never include unrelated business or permission fields.
8. Re-read after saving and verify old information/links, distinct additions, date ordering, no duplicated date blocks, notifications disabled and unchanged unrelated business fields. Keep before/after evidence under a versioned `C:\work` path. Distinguish expected audit/calculated fields from unexpected changes. HSDES may recompute collaborators or access groups on save: record and disclose an access-group change, do not silently treat it as unchanged or automatically restore/modify permissions.
9. For regenerated review tables, merge the fresh HSD notes with preserved prior/manual notes using these same preservation/deduplication/ordering rules. This is a local report merge only; it must not trigger HSDES writes or alter either domain's classification/debug workflow.
10. For a request to merge the user's meeting edits, compare a fresh exact-page backup with the saved generated baseline by issue ID and dated block. Record the distinct manually added/revised paragraphs and links, excluding unchanged AI recommendations and generated source/history annotations. Preserve the user's spelling, questions, uncertainty and shorthand date notation; report removed baseline text but do not treat its absence as authorization to delete HSD history. Re-read the page before writeback if it may have changed. A note saying "Promote to sighting" or "Close pre-sighting" authorizes writing that note only, not performing the transition.

### Analysis guidance for rollup rows

- For backlog rows, reconcile the prior/raw `forum_notes` and apply the two-week display window without changing source history. For newly raised rows, preserve valid raw content and generate missing Impact/Signature content from primary evidence. Always preserve raw `component`; never replace it with a suspected component.
- Append the fresh dated meeting-action proposal inside `forum_notes`, after the selected two-week history, keeping it concise and actionable in two or three very short sentences.
- If analysis disagrees with the raw component, qualify the discrepancy in the appended dated block; never rewrite the component cell.

### OneNote write workflow

For a correction to `days_no_update` in an existing table, update in place rather than regenerating or repasting the review. Read a fresh full-page backup, locate rows by their displayed HSD IDs and columns by header, and change only the requested cells plus any obsolete scope legend. Preserve row order, classification, native table/object IDs, manual edits, all other cells and TR/TC mappings. Use the fresh page's parsed `lastModifiedTime` as the concurrency guard; if it changed, reread and rebuild. Verify every non-target cell's visible text and hyperlink sequence, preserve unrelated content, and confirm SharePoint synchronization.

### Fast-first review flow

1. Resolve the exact user-requested page and read fresh backups of it and the prior review. Reuse known native page IDs after verifying the requested GUID; avoid repeated whole-notebook discovery.
2. Read the exact saved-query population, select in-scope rows, and batch displayed articles and the permitted parent/child plus Additional URL Information update-source traversal. If `query scope` returns an empty filter or a generic fallback, execute the exact saved query rather than an unbounded EQL scan.
3. Publish the four leading summaries and useful detail tables first: preserve backlog notes, add current actions, and use raw component/submitter. Render collected update provenance; mark unfinished traversal or unreadable sources as pending/unavailable rather than a complete latest-update claim. Do not wait for directory display names, inaccessible URLs or TR/TC discovery.
4. Enrich the same existing table afterward. Reuse already verified same-review TR/TC results with an explicit capture time; refresh when the requested scope/freshness changes. Only the final completed review must satisfy the TR/TC enrichment rule; do not claim it complete while enrichment remains pending.
5. Reuse the established native inline-HTML publishing path when available, with fresh backups, concurrency guards and readback checks. For a user-specified new page, regenerate there and leave the previous page unchanged. Do not repeatedly rewrite working render/publish scripts or run full HSD RCA for a status rollup.

### Native publication and Word fallback

Use the RAS publishing sequence: reuse an established native OneNote XML/inline-HTML path with fresh backups, concurrency guards, non-target preservation and readback checks. Use Word-rendered tables as the fallback when that native path is unavailable. Use the exact current user-specified page GUID; historical/example page links are not default destinations. If no current destination is established, prepare local output only.

Use Word-rendered HTML only as a fallback for an empty page or a separately approved whole-page-body replacement. The bundled script clears the page body; it is not an incremental updater. Before using it, back up and verify the exact page, ensure all content to retain is included, and obtain explicit approval for that replacement. Pass `-AllowPageReplacement` only after that approval; without it the script stops before opening Office or sending keys. A request to regenerate a table alone does not authorize clearing a populated page.

1. Generate `C:\work\ras_hsdes_onenote_table_V1.html` with a real HTML `<table>` and HSDES IDs as `<a href="https://hsdes.intel.com/appstore/article-one/#/<id>">`. Use the next unused `V1`, `V2`, etc. for new artifacts.
2. Optionally keep `C:\work\ras_hsdes_onenote_table_V1.md` as a fallback, but do **not** paste Markdown into OneNote when the user asked for a table.
3. Only for the approved replacement, use the Word -> OneNote paste script:
   ```powershell
   & powershell.exe -NoProfile -STA -ExecutionPolicy Bypass `
     -File "C:\Users\wangdere\.agents\skills\ras-debug\scripts\paste_onenote_table_safe.ps1" `
     -HtmlPath "C:\work\ras_hsdes_onenote_table_V1.html" `
     -OneNoteUrl "<onenote:... user-provided link ...>" `
     -PageTitle "<page title, e.g. 2026.10.11>" `
     -AllowPageReplacement
   ```

Why Word is used for this fallback:
- Direct CF_HTML clipboard content may be pasted by OneNote as fallback Markdown/plain text.
- Word reliably renders HTML `<table>` and `<a href>` into an Office-native table, then copies that to OneNote with clickable links.

Safety requirements:
- The paste script must verify the foreground window is OneNote and the title contains the target page title before `Ctrl+A`, Delete, or `Ctrl+V`.
- If foreground is PowerShell/WindowsTerminal or any non-OneNote window, stop rather than paste.
- Do not edit the `.one` binary file directly.

Verification after paste:
```powershell
. "C:\Users\wangdere\.agents\skills\m365\scripts\m365-wrapper.ps1"
m365w spo file get --webUrl "<site webUrl>" --url "<server-relative .one path>" --output json
```
After the final content/link update, compare timezone-aware `TimeLastModified` values and confirm the modification is newer than that final publication start; a size change alone is not sufficient. If Graph OneNote APIs return 403 with missing `Notes.ReadWrite.All` / `Notes.Read.All`, this is an OAuth scope limitation, not proof the user lacks OneNote access.

For Priority/Component/Age summary-to-detail links, also verify:
- every active displayed issue has exactly one destination row in `Newly raised` or `Backlog`/`Legacy`;
- every summary occurrence contains exactly one `Debug table` hyperlink;
- the three summary links for one issue are byte-identical canonical links returned by `GetHyperlinkToObject` for that issue's actual detail title-paragraph object;
- different issues have different canonical `object-id`/anchor destinations; verify a full one-to-one mapping between active issue IDs and destination hyperlinks;
- no link points to the source/previous-review page, only the page top, the wrong issue, or a stale object ID.
- OneNote may serialize a returned canonical `onenote:https://.../Issues.one#...` link as the equivalent `onenote:#...&base-path=https://.../Issues.one`. Normalize only this observed path representation for request/readback comparison; verify the same page GUID, object GUID and anchor, and require the three stored summary links for each issue to be byte-identical to one another.
- Every detail row's `id` cell contains exactly one `back` link, alongside preserved HSD/TR/TC links. All `back` links resolve to the actual destination page's `2. Component summary` heading via its freshly obtained canonical paragraph link. Verify the destination page GUID and object anchor after readback.
- No detail header is `next_debug_step` or a standalone week/date label. Each issue's `forum_notes` cell ends with the resolved meeting-date block and its two-to-three-sentence recommendation, after the recorded two-week history/fallback. Repeated regeneration must not duplicate a date block or proposal.

### TR / TC correlation enrichment -- mandatory table-generation rule

This enrichment is required in the completed review whenever a `server.test_result` saved-query URL/ID is provided or already established, unless the user explicitly excludes it. It must not block a requested fast first table. Preserve already verified mappings and their capture-time provenance instead of rerunning the full query during a date-column correction or same-review regeneration.

Do not generate two independent TR and TC lists. The required output is an explicit mapping for every retained Fail/Blocked TR:

```text
TR <TR_ID> -> TC <TC_ID>
```

1. Resolve the saved query and verify that it targets `server.test_result`:
   ```powershell
   hsdes query scope <query_id> --format json
   ```
2. Read the actual sighting IDs from the current OneNote tables. Do not rely only on IDs pasted into chat because the page may contain newer edits.
3. For each displayed sighting, query the indexed TR relationship field:
   ```text
   tenant='server' AND subject='test_result'
   AND server.test_result.sighting_info CONTAINS '<sighting_id>'
   ```
   This formal `sighting_info` field is the relationship evidence. Do not infer a TR relationship from a similar title.
4. Fetch each matching TR from the raw HSDES REST article endpoint:
   - `server.test_result.sighting_info` confirms the sighting.
   - `parent_id` is the corresponding TC article.
   - `test_result.parent_subject` must be `test_case`.
   Fetch the TC article and verify that its type is `server.test_case`.
5. Apply the same outcome filter as the summary before listing or counting: retain Fail when the verified actual status or reason is `fail`/`failed`; otherwise retain Blocked when status or reason is `block`/`blocked`. Exclude `open / not_run`, `complete / pass`, and all other outcomes. A `complete / fail` TR remains included. Deduplicate retained TR IDs and their parent TC IDs independently per sighting. A TC counts only if at least one retained TR maps to it; a passed/not-run-only TC does not count. Multiple retained TRs can share one TC, so the TR and TC counts can differ. Missing/unreadable outcomes mean incomplete enrichment (`pending`/`unavailable`), not a verified zero.
6. Modify only the matching row's existing `id` cell:
   - preserve every existing sighting/pre-sighting link and visible ID;
   - add a filtered count header such as `TR -> TC (Fail/Blocked only; 6 TR / 6 unique TC):`;
   - render only retained Fail/Blocked relationships, each on its own native OneNote paragraph as clickable `TR <TR_ID> -> TC <TC_ID>`, with actual status/reason;
   - repeat a TC link when multiple TRs share that TC so each TR's parent remains unambiguous; do not replace the pair mapping with two independent deduplicated lists;
   - for a multi-ID cell, attach the correlation to the matching sighting while preserving all IDs.
7. Do not add speculative links when no formal TR match exists. If the complete verified match set contains no Fail/Blocked TR, show `0 TR / 0 unique TC (Fail/Blocked only)` and no mapping list. Do not list excluded passed/not-run TRs merely because they formally reference the issue.
8. When editing an existing native OneNote table:
   - read a fresh full-page backup;
   - preserve all rows, cells, and unrelated tables from that fresh version;
   - submit complete table/page XML, never a partial `Row` or `Cell` list;
   - use the page's parsed `lastModifiedTime` as the `UpdatePageContent` concurrency guard;
   - if the guard detects a page change, reread and rebuild instead of overwriting;
   - verify that all non-target cells retain identical visible text and hyperlink sequences.
9. Report per sighting:
   ```text
   sighting ID | unique TR count | unique TC count
   ```
   All reported per-issue and overall TR/TC counts use only retained Fail/Blocked TRs and their parent TCs. Reconcile per-issue TR totals with summary `blocked_TR`; deduplicate global TR and TC totals independently. When reusing an earlier unfiltered capture for a new report, reapply this filter before rendering. Keep raw association evidence separately; it is not the displayed impact count.

### OneNote link parsing hints

For links like:
```text
onenote:https://intel.sharepoint.com/sites/<site>/Shared%20Documents/.../Issues.one#2026.10.11&section-id={...}&page-id={...}&end
```
- `PageTitle` is the fragment after `#` before the first `&`, URL-decoded.
- The SharePoint site is `https://intel.sharepoint.com/sites/<site>`.
- The server-relative `.one` path is the URL path after the hostname, URL-decoded, including the `/sites/<site>/...` prefix.

---

## What Is RAS Debug?

### Narrow Definition (Error Handling Validation)
Verify the post-error handling pipeline is correct end-to-end:
- Error detected and classified correctly? (CE / UCNA / SRAO / SRAR / Fatal)
- BIOS SMI handler ran? Correct RAS action taken? (sparing / PPR / mirror failover)
- Error logged correctly? (EWL, WHEA CPER, Elog)
- OS notified correctly? (CMCI, MSMI, MCE, WHEA)

### Broad Definition (Full RAS Investigation)
Any IP error (injected or real). Investigate both:
1. **Why did the error happen?** (silicon bug, firmware bug, config issue, margin)
2. **Was the handling correct?**

### Scope

| Event Type | Examples | In Scope? |
|------------|----------|-----------|
| Memory MCA | CE/UCNA on MCCHAN bank, HAMVF UCE, IMH PUNIT Bank 11 | Yes |
| CPU MCA | CCF/IFU/DCU/MLC bank errors, IERR/MCERR | Yes |
| Platform hang | System stuck at postcode, softhang w/o MCA | Yes |
| Unexpected reset | Warm/cold reset during cycling, D2D timeout | Yes |
| Memory RAS features | Patrol scrub, ADDDC, SDDC, sparing, mirroring, ECS, PPR | Yes |
| PCIe / CXL errors | AER, DPC, CXL.mem CE/UE | Yes |
| Firmware errors | pCode/PrimeCode/aCode error via PUNIT MCA bank | Yes |
| D2D / UXI errors | Cross-die link errors, UCIE SB parity | Yes |
| Power / thermal errors | FIVR health, DVFS counter expired | Yes |
| Error injection tests | EINJ, ECC harasser, FIVR injection | Yes |

---

## Classify the Problem

| Symptom | RAS Feature | Reference |
|---------|-------------|-----------|
| "Patrol scrub not running", scrub interval not visible in PythonSV | Patrol Scrub | memory-ras.md S.Patrol-Scrub |
| "ADDDC not engaging", sparing did not kick in after CE threshold | ADDDC / Rank Sparing | memory-ras.md S.ADDDC |
| "SDDC not working", x4 ECC error not corrected | SDDC | memory-ras.md S.SDDC |
| "Memory mirroring failed", failover did not happen | Memory Mirroring | memory-ras.md S.Mirroring |
| "DDR5 ECS not enabled", ECS scrub counter stuck | DDR5 ECS | memory-ras.md S.ECS |
| "On-demand scrub triggered unexpectedly" | On-Demand Scrub | memory-ras.md S.ODS |
| "CE threshold exceeded", leaky bucket fired | CE Threshold / Leaky Bucket | memory-ras.md S.Leaky-Bucket |
| "Rank sparing completed but OS saw UE" | Rank Sparing | memory-ras.md S.Sparing |
| MCi_STATUS = MCCHAN bank, CE/UE memory error | Memory MCA | cpu-ras.md S.MCA-Memory |
| MCi_STATUS = CCF/MLC/IFU, core/uncore error | CPU/Uncore MCA | cpu-ras.md S.MCA-CPU |
| "IERR asserted", "MCERR", system hangs | IERR/MCERR Flow | cpu-ras.md S.IERR |
| System hang at postcode, softhang w/o MCA | Platform Hang | platform-ras.md S.Hang |
| Unexpected warm/cold reset during cycling | Reset Stability | platform-ras.md S.Reset |
| PCIe AER errors, DPC triggered | PCIe AER/DPC | pcie-cxl-ras.md S.AER |
| CXL error, CXL.mem corrected/uncorrected | CXL RAS | pcie-cxl-ras.md S.CXL |
| D2D link error, UCIE SB parity | D2D RAS | platform-ras.md S.D2D |
| PUNIT MCA Bank 11, PrimeCode/pCode error | Firmware MCA | platform-ras.md S.FirmwareMCA |
| FIVR health red/yellow, DVFS counter expired | Power/Thermal RAS | platform-ras.md S.PowerRAS |
| WHEA record logged but no action taken | WHEA/SMI Handler | platform-ras.md S.WHEA |
| SMI triggered but RAS action did not complete | SMI RAS Handler | platform-ras.md S.SMI |
| "PPR failed", post-package repair not writing | PPR | memory-ras.md S.PPR |
| NVDIMM error, ADR flow | NVDIMM/ADR | memory-ras.md S.NVDIMM |

---

## BIOS Setup Variable Reference

| Feature | Setup Variable | Default |
|---------|---------------|---------|
| Patrol Scrub | `PatrolScrub` | Enabled (1) |
| Patrol Scrub Interval | `PatrolScrubInterval` | 24h |
| ADDDC Sparing | `AdddcSupport` | Enabled |
| Rank Sparing | `RankSparing` | Disabled by default |
| Memory Mirroring | `MemoryMode` | 0 = Independent |
| DDR5 ECS | `Ddr5EcsMode` | Enabled |
| On-Demand Scrub | `OnDemandScrubControl` | Enabled |
| CE Threshold | `CeFloodThreshold` | platform-specific |
| SMI on corrected error | `SmiOnCorrectedMemError` | Enabled |

---

## DMR Error Propagation Architecture Reference

```
DRAM/DIMM --> HAMVF (Ha/SCF) --> D2D Link (ULA/UCIe) --> NCU --> CCF/CBO --> CPU Core
    --> PUNIT (CBB/IMH) --> RAS IP --> MCA Signal (MCE/MSMI/CMCI/SMI)
```

| Stage | CE Path | UCE Path |
|-------|---------|----------|
| DRAM ECC | 1-symbol corrected -> CE | 2-symbol / multi-device -> UCE |
| HAMVF full mirror | CE -> reads secondary -> CE (mirrorfailover=1 in MCI_MISC) | CE on both channels -> UCE |
| HAMVF degraded | CE stays CE if ECC corrects | Multi-bit -> UCE propagates |
| NCU | CE corrected -> forwarded clean | UCE -> poison tag set on cacheline |
| CCF/CBO | Poison forwarded | UCE -> Bank 19-26 MCA (MCCHAN) |
| Core consumes poison | Context-dependent | Core MCA (IFU/DCU) -> MCE |
| PUNIT IMH | UCNA via FIRMWARE_MCA_COMMAND | Fatal MCA Bank 11 via FIRMWARE_MCA_COMMAND |

### PUNIT IMH MCA Bank 11 (PrimeCode path)
PrimeCode writes `FIRMWARE_MCA_COMMAND` (not B2P mailbox) -> hardware formats Bank 11.
`McBankWarmBootClearEn=0` (default): Bank 11 persists across warm reboots -> BIOS PEI forces ColdBoot MRC. Correct behavior.

### Mirror Mode CE-to-UCE Escalation
- Normal CE: HAMVF reads secondary, reports CE, `mirrorfailover=1` in MCI_MISC
- Mirror Fail Counter threshold (default 32): triggers SMI -> `MirrorFailoverAction.c` -> hardware failover
- After failover: first UCECC on sole channel -> UCE (separate event from historical CE)
- ECC harasser warm reset: `rsp_func_addr_match_en` survives (`pwr_rst_n`); `dev_xor_msk` clears (`rst_n`)

---

## EWL Code -> RAS Feature Mapping

| EWL Major | Name | RAS Feature |
|-----------|------|-------------|
| 0x03 | WARN_MEMORY_SPARING | Rank / Bank Sparing |
| 0x07 | WARN_PATROL_SCRUB_FAILURE | Patrol Scrub |
| 0x08 | WARN_ADDDC_SPARING | ADDDC |
| 0x0A | WARN_USER_DIMM_DISABLE | CE threshold -> DIMM disable |
| 0x15 | WARN_MEMORY_PPR | Post Package Repair |
| 0x16 | WARN_SPARE_RANK_NOT_POPULATED | Rank Sparing config |
| 0x1C | WARN_PATROL_SCRUB_DISABLE | Patrol scrub disabled reason |
| 0x20 | WARN_MIRROR_SCRUB_FAILURE | Mirroring + Patrol Scrub |
| 0x27 | WARN_SDDC_PLUS_ONE | SDDC +1 engaged |

---

## Key BIOS Source Locations

```
ServerRasPkg/Library/MemRasLib/         <- Memory RAS policy + action handlers
ServerRasPkg/Universal/Ras/             <- SMI RAS handler
ServerSiliconPkg/Mem/MemRas/            <- MC register programming
ServerPlatformPkg/Ras/                  <- Platform-level RAS integration
```

```powershell
cd "$env:USERPROFILE\CodeBase\BIOSBuild\Intel"
git grep -rn "PatrolScrubInit\|InitPatrolScrub" -- "*.c" | Select-Object -First 10
git grep -rn "AdddcSparing\|HandleAdddc" -- "*.c" | Select-Object -First 10
git grep -rn "MemRasSmiHandler\|RasSmiHandler" -- "*.c" | Select-Object -First 10
```

---

## Quick Skill Routing

| Need | Invoke |
|------|--------|
| Decode EWL/RC Fatal/IPSD from serial log | `bios-log-analyzer` |
| Decode MCi_STATUS / PythonSV MCA output | `mca-log-analyzer` |
| Trace to BIOS source file | `bios-source-analysis` |
| Write PythonSV debug script | `pythonsv-scripting` |
| Look up RAS HAS register spec | `intel-specs` |
| Full HSDES ticket investigation | `hsdes-full-investigation` |
| Write BIOS fix patch | `bios-patch-author` |

---

## Reference Files

| File | Contents |
|------|----------|
| `references/memory-ras.md` | Patrol scrub, ADDDC, SDDC, sparing, mirroring, ECS, PPR, leaky bucket |
| `references/cpu-ras.md` | MCA hierarchy, IERR/MCERR, CMCI/CSMI, UC vs CE handling |
| `references/pcie-cxl-ras.md` | PCIe AER, DPC, CXL error handling |
| `references/platform-ras.md` | SMI RAS handler, WHEA, EINJ, ACPI GHES |
