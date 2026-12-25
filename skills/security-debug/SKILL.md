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
- "Use ValAgent to generate the security debug table" / security query rollup / OneNote table -> run the **Security HSDES Query Rollup -> OneNote Workflow** below.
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

## Security HSDES Query Rollup -> OneNote Workflow

Trigger when the user says something like:
- "把 security sighting query X 和 pre-sighting query Y 的问题分析并写入 OneNote link Z"
- "analyze TXT/CBnT/attestation sightings from query X and write a table to OneNote"
- "sighting and pre-sighting may be clones; merge them"
- "把昨天 RAS 过程中 raised 的 security issue 分 newly raised 和 legacy 两个表写入 OneNote"
- "capture security data from the RAS debug session and fill the weekly sync page"
- "generate the weekly security table and write it to a specific OneNote page"

This is a status rollup workflow, not a full root-cause investigation. Use descriptions and comments to summarize debug progress, but do not present unverified hypotheses as confirmed root cause.

### Table-generation scope

Align common table schemas, statistics, update-source collection and publication only. Keep the Security Newly raised/Backlog rules below and the RAS classification rules independent. Do not change either domain's debug methods, evidence framework or per-ticket report structure.

#### Raw status in every issue-summary list

Include `status` immediately after `id` in every issue-by-issue summary list, including Priority, Component, Age, By status and any supplemental issue list. Read the displayed sighting/pre-sighting's own raw REST article `status`; preserve spelling and use the same captured value in its detail row and every summary occurrence. Never substitute clone, TR, Jira or inferred status. Missing/unreadable status is `status unavailable` with source/error and capture time. The schemas below therefore become `id | status | title | owner | component | component_owner | blocked_TR`, `id | status | title | owner | component_owner`, and `id | status | title | owner | component | component_owner | age`; By status uses the Priority schema. Aggregate pivots and metric tables are not issue lists; retain their own schemas. Resolve title and all dependent column indexes by header, resize native widths without dropping columns, and verify statuses plus canonical forward/back destinations after publication.

### Detail eligibility: forum and status together

For **pre-sightings**, exclude `root_caused` (root caused), `closed`, `complete` and `rejected` from Newly raised/Backlog detail tables and their issue-by-issue Priority/Component/Age/By status lists. These records are statistics-only, not active debug rows. Keep their source records and notes in the evidence backup. Aggregated statistics may include them only within an explicitly labeled population; this does not add pre-sightings to the sighting-only Overall pivot.

Determine pre-sighting from the displayed article's raw `sighting.forum_level=l1.presighting` or a verified equivalent `sighting.forum`; never infer it from the title or a clone. Apply the filter during every generation and schema/status-only regeneration. A `root_caused` **sighting** is not excluded by this pre-sighting-specific rule; keep the existing sighting policy. Missing forum/status is an explicit validation gap, not permission to assume eligibility. Reconcile active counts and navigation links after filtering; statistical-only rows must not have `Debug table` links to nonexistent detail rows. Test at least open pre-sighting (included), root-caused pre-sighting (excluded), complete/closed/rejected pre-sighting (excluded), and root-caused sighting (retained).

### Mandatory leading summary

Place **MTTS / MTTR lifecycle statistics first**, immediately after the page title and before the five summaries below or any debug detail table. Apply this to every generation and regeneration, including schema/status-only refreshes. Use this exact section order: `1. Priority summary`, `2. Component summary`, `3. Age summary`, `4. By status`, `5. Overall pivot -- sightings only; status x raw component`, then Newly raised and Backlog. The By status issue list is required in addition to the pivot: counts alone cannot identify which issues need follow-up. State query scope, capture time, count unit, active-status definition and unavailable sources; details alone are not a complete review.

#### MTTS / MTTR -- mandatory first block

- **MTTS** is the arithmetic mean of `date converted to sighting - pre-sighting submitted_date`. Confirm the pre-sighting-to-sighting relationship and actual conversion event. For verified promotion by cloning, use the new sighting's creation/submitted timestamp only when creation-as-sighting and the clone source are evidenced. For in-place promotion, use the audited forum-level transition, not the original article submission date. Related links or similar titles alone do not prove promotion. Count each source pre-sighting once, using its first verified conversion; disclose ambiguous/multiple destinations.
- **MTTR** is the arithmetic mean of `date entered root_caused or rejected - sighting submitted_date`. Read HSD history (`hsdes article get <id> --include summary,history,links --format json`) and use the first qualifying status transition after sighting submission by default; label this first-event policy and report reopened cases separately. For in-place promotions, use the verified sighting-stage submission/conversion start, not the pre-sighting start. `complete`/`closed` alone is not the requested endpoint, but a closed record with an earlier qualifying event remains a sample. Do not mix pre-sighting root-cause/rejection dates into MTTR.
- Calculate from the explicitly declared historical Security query population, including statistics-only terminal records and hidden confirmed clone sources, **not just the active detail rows**. Keep the existing Security membership boundaries: query-external prior-review or support/BIOS/owner records are not additional samples. A verified external pre-sighting may supply origin evidence for an in-scope promoted sighting, explicitly labeled as enrichment rather than additional query membership. Do not change the separate sighting-only pivot or detail-eligibility policies, and never imply all-time coverage from bounded queries.
- For **each of MTTS and MTTR show mean days AND median days**, valid sample count, total eligible population and exclusion counts: not converted/not yet resolved, unverified pairing, missing dates/history and invalid chronology. Calculate both from the same unrounded completed-duration samples; for an even sample count, median is the mean of the two middle sorted durations. Default days = elapsed seconds / 86400, not business days. Display `N/A (n=0)` for both when no valid samples exist. Never include still-open ages in either statistic. Preserve timestamp precision/timezone evidence; do not invent UTC for offset-free HSD values.
- Also show **`P75 days`**, the 75th-percentile completed duration (the user's "75% median"), alongside mean, median/P50 and valid `n`; it is not 75% of the median or a replacement for sample counts. Use the same unrounded samples and linear interpolation / inclusive percentile: sort `x`, set `h=(n-1)*0.75`, and interpolate between `x[floor(h)]` and `x[ceil(h)]`. For n=1 use that duration; n=0 shows `N/A (n=0)` for all three duration statistics. Record the method and unrounded P75 in the evidence ledger; round only for display. Illustrative durations `[1,2,3,4]` days give median=2.5 days and P75=3.25 days. Recompute all three from identical sample IDs and test empty, singleton, even/odd and repeated-duration samples. Do not change eligibility, event selection, denominators or either domain's classification rules to add P75.
- Prefer audited event times over `updated_date`, comments, last-update age or an unverified calculated date. A dedicated conversion/root-caused field may be used only with verified semantics and disclosed provenance; record discrepancies with history. Retain a versioned per-sample evidence ledger with IDs, clickable HSD links, start/end timestamps, event type, duration and exclusions. Keep statistics-only records out of issue-by-issue debug tables; a compact metric-audit ledger is not an active debug list.
- Before publication, reconcile populations and sample denominators, recompute means from unrounded durations, and check clone promotion, in-place promotion, rejection, closed-after-root-cause, still-open, missing dates, duplicate IDs and negative durations. A fast first publication still starts with this block: mark unavailable metrics `pending/unavailable`, explain missing evidence and update them before claiming completion. Preserve existing manual content and native navigation when adding or refreshing the block.

1. **Priority summary**: group all active displayed sightings/pre-sightings by their own raw `priority` field (P1, P2, P3, etc.; missing values in `priority unavailable`). Use `id | status | title | owner | component | component_owner | blocked_TR`. Apply the same raw-owner, raw-component and independently sourced component-owner rules as the Component summary; reuse the same owner/source values across summaries. Active displayed rows must pass the forum-and-status detail eligibility rule above: retain non-terminal sightings, including `root_caused`, but exclude `root_caused` pre-sightings. Retain the established confirmed-clone display deduplication.
   - `blocked_TR` is the unique number of formally associated TRs currently failed or blocked, not the total number of associated TRs. Show the split, for example `5 (Fail 3 / Blocked 2)`, with clickable TR provenance.
   - Read the actual TR status/reason fields: a `complete` TR with `reason=fail` is a failure, while a passed TR is not. Preserve the query's verified status vocabulary; do not infer outcomes from titles or treat all `complete` TRs as passes. A TR matching both descriptions counts once.
   - Verify formal `sighting_info`; a confirmed clone-source match may contribute if explicitly labeled. Deduplicate TR IDs per issue and independently across overall totals. If lookup is incomplete, write `pending` or `unavailable`, not zero.
   - Apply one Fail/Blocked-only filter to both the summary and the Newly raised/Backlog TR-to-TC column. Display and count only failed or blocked TRs and their parent TCs; exclude `open / not_run`, `complete / pass`, and all other non-Fail/Blocked outcomes from both lists and totals. Do not add unfiltered association totals or excluded-outcome lists to these cells. Keep excluded raw records only in the evidence manifest. Annotate retained mapping entries with actual status/reason and verify each issue's detail TR count equals its summary `blocked_TR`.
2. **Component summary**: group the same active issues by the displayed article's own raw `component`, without merging aliases or inferring a component from the title. Use `id | status | title | owner | component_owner`.
   - `owner` is the displayed sighting/pre-sighting's raw `owner`, not its submitter. Resolve names when available; show `unassigned` if blank.
   - `component_owner` is the assigned owner of the corresponding component-team issue, with the source link. For Simics, read the linked Simics issue/Jira assignee. For PythonSV/tool issues, read the corresponding `sys_val_tool` ticket (or the verified actual tool-support tenant such as `services_sys_val`) and its raw owner. Validate the transfer/reference relationship; do not choose a similar unrelated issue or substitute a reporter, comment author, PR author, or sighting owner.
   - If several relevant component tickets exist, list each owner/source rather than guessing one. On missing linkage, unassigned tickets or access denial, state the exact limitation. Ownership lookups are separate from, and must not expand, the permitted `days_no_update` sources.
   - Verify Jira authentication against `https://jira.devtools.intel.com/rest/api/2/myself` using the authentication method actually used to read issues. A failed Windows Negotiate/SSO check does not invalidate a successful explicit-account HTTPS Basic check. Do not overwrite fresh authenticated results with an unrelated failed SSO preflight or reuse partial old owner caches as current coverage.
   - Use only explicitly authorized current credentials over verified HTTPS; keep them in memory, never in scripts, command arguments, logs, reports or skill files. A Python certificate-chain failure is not a rejected password; use the trusted corporate CA or Windows certificate-trust transport, never disable TLS validation. Clarify ambiguous password punctuation rather than guessing or repeatedly retrying.
   - After verifying the account, fetch every relevant `/rest/api/2/issue/<key>?fields=assignee,updated` using the same authenticated transport. Record sanitized HTTP outcomes and capture times. Distinguish account failure, issue-level denial and readable but unassigned issues. Never display an old `account SSO HTTP401` error as the current component owner.
3. **Age summary**: group the same active issues by `local today - displayed article.submitted_date` in whole calendar days, using `id | status | title | owner | component | component_owner | age`. Reuse the Priority/Component summaries' raw owner, raw component and independently sourced component_owner values and links, including explicit unavailable/unassigned limitations. This is issue lifetime, not `days_no_update`; do not use updated_date or an older clone's submitted date.
   - Use mutually exclusive ordered bands `> 2 months`, `> 1 month`, `> 2 weeks`, `> 1 week`, `in 1 week`; assign to the first matching band. Month cutoffs are calendar months, not assumed 30/60 days. Exactly seven days belongs in `in 1 week`; exactly fourteen days is not `> 2 weeks`. Missing/invalid dates belong in `age unavailable`, never silently omitted.
   - Show the age in days and the clickable source's submitted date, so bucket assignment can be checked.
   - In the `id` cell of every Priority, Component, Age and By status summary row, render the normal clickable HSD ID and directly below it a separate clickable label `Debug table`. The `Debug table` hyperlink must jump to that issue's exact row in the lower `Newly raised` or `Backlog`/`Legacy` detail table, not merely to the page or section. All four summary appearances of the same issue must target the same detail row.
   - For native OneNote output, use a two-phase publish. After OneNote assigns object IDs, use the issue's detail-table **title paragraph** as the exact destination. Resolve the `title` cell by its column header (fourth in the current detail schema, after `status`), locate its first `OE`, and ask OneNote for its canonical link with `GetHyperlinkToObject(<target page ID>, <actual title OE object ID>, [ref]$link)`. Do not assume a hidden text object has ID `OE + 1`: on some native pages that ID does not exist (0x80042014). Do **not** manually place the XML `Row.objectID`, `Cell.objectID`, or raw `OE.objectID` into the URL: those IDs are not the canonical `object-id={GUID}&<anchor>` form used by OneNote navigation. Store the actual title object ID and exact returned hyperlink for every issue, then reuse that issue-specific link in its Priority, Component, Age and By status summary rows.
   - When a review is copied, moved or renamed, regenerate canonical destinations separately for the actual destination page. Replacing only the page name or `page-id` does not validate the row anchor. Compare the stored page GUID **and** canonical object GUID/anchor with the actual `GetHyperlinkToObject` result; do not compare URL object GUIDs directly with raw XML object IDs or infer a correction by adding/subtracting one. For a link-only repair, preserve all detail rows, manual notes, native object IDs and every non-target cell's text and hyperlink sequence under a fresh concurrency guard.
4. **By status -- active issue list**: group the same clone-deduplicated, detail-eligible issues as Priority/Component/Age by each displayed article's own raw `status`. Use `id | status | title | owner | component | component_owner | blocked_TR`, reusing the captured fields, source links and Fail/Blocked counts from Priority. Put a separate heading with its issue count above each nonempty status group.
   - Do not produce `complete` or `rejected` issue lists, including empty headings. The existing active-detail exclusions also remove `closed`/`resolved` and `root_caused` pre-sightings; retain eligible `root_caused` sightings. These exclusions affect issue lists, not the all-status pivot or lifecycle sample rules.
   - List every active displayed issue exactly once, in its exact raw-status group. Show the clickable HSD ID and the same issue-specific canonical `Debug table` link used in the other summaries. Keep detail `back` destinations at the exact Component summary row.
   - Reconcile group counts and their sum with the active detail population. Test open pre-sightings and root-caused sightings as included; complete/rejected/closed issues and root-caused pre-sightings as excluded. Verify the By status section precedes the fifth-section pivot on every generation, including schema-only regeneration.
   - When adding this section to an existing review, insert it in place and renumber only the pivot heading. Preserve manual notes, native destination objects, existing navigation and capture-time provenance; this layout-only correction is not a new HSDES/TR/Jira capture or an HSDES writeback.
5. **All-status pivot -- sightings only for Cor SP Security**: rows are the raw HSD `status`; columns are the raw HSD `component`; each cell is the count. Include both row Total and column Total and the grand total.
   - Use all records returned by the authoritative **sighting query 15019787116**, including `complete`, `closed`, and `rejected` when returned, not only active sightings. Verify the raw `sighting.forum` / `sighting.forum_level` identifies a sighting; the shared `sighting_central.sighting` tenant/subject alone does not distinguish it from a pre-sighting.
   - Count each distinct sighting ID once. Exclude every pre-sighting, including hidden clone sources, plus query-external previous-review records and linked owner/BIOS/update-source evidence. Label this as **sighting-record count, not active merged issue count**. The first four active summaries still include eligible sightings and pre-sightings from both queries, so their totals may legitimately differ from the pivot. Retain the pivot's complete/rejected counts without generating corresponding issue lists.
   - State the exact sighting-query scope and capture time. Do not claim all-time completeness beyond the query's returned population. Reconcile the pivot grand total with the complete, deduplicated sighting-query result count; the pre-sighting query is not an input to this pivot.
   - Bucket missing raw components as `component unavailable`. Validate that cell, row, column and grand totals reconcile, every active issue appears exactly once in each active summary, and no summary silently drops missing fields.
   - **Compact pivot layout**: size numeric columns to their largest displayed count, including totals, plus minimal readable padding; allow only extra width required for preferably two-line raw component headers. Wrap at existing spaces, dots, underscores or hyphens without renaming components. Size the status column to its labels, center counts, and lock native widths. Do not stretch the pivot to page width or reuse detail-table widths. Remain within the Security page-width budget below; render-check unclipped headers and one-line counts. Apply on the next generation, not by rewriting an existing page solely to store this rule.
6. **TC -> sighting mapping table** (placed immediately after the Overall pivot, before the detail tables): one row per test case (TC), indexed by TC. Columns: `tc_id | tc_title | tc_status | sighting_id | sighting_title | owner | priority | sighting_status`.
   - Source: the retained Fail/Blocked TR -> parent TC mappings already collected for the displayed issues (formal `server.test_result.sighting_info` relationship; `parent_id` = TC of type `server.test_case`). Do not infer from titles. Include only TCs with at least one retained Fail/Blocked TR; deduplicate TC IDs.
   - `tc_title` / `tc_status` are the TC article's own raw `title` / `status`; `sighting_id` / `sighting_title` / `owner` / `priority` / `sighting_status` are the displayed sighting/pre-sighting's own raw HSD fields (same captured values and clickable links as the summaries). `owner` is the raw owner, not the submitter.
   - A TC mapped to several displayed issues is listed once per issue (one row each, TC cells repeated or merged); sort by `tc_id`, then `sighting_id`. Every ID is a clickable HSD link; `sighting_id` also carries the issue's `Debug table` link. Missing fields show `unavailable` with reason; never zero/blank. If TR/TC enrichment is pending, state `pending`.
   - Default native widths (pt): tc_id 70, tc_title 190, tc_status 55, sighting_id 70, sighting_title 190, owner 55, priority 40, sighting_status 55 (do not exceed the page-width budget; title columns absorb remainder). Reconcile row count with the sum of per-issue retained TC counts.

### Security review classification: Newly raised vs Backlog

Use this classification for Security debug tables, including weekly sync reviews and security issues captured from a RAS/debug process.

Create **two separate tables** under clear headings:

1. `Newly raised`
2. `Backlog`

Use the same row schema as the normal security HSDES rollup table for both tables. Do not merge the two categories into one table with a category column; the weekly sync page is easier to scan when the two tables are physically separated.

Classification rules (Security-specific; do not change RAS):
- Calculate `age_days = local generation date - displayed article.submitted_date`, using whole calendar days and the same submitted-date interpretation as the Age summary. Record the generation/as-of date and inclusive seven-day window in the report.
- `Newly raised`: `0 <= age_days <= 7`, including exactly seven days. This must match the active issues in the Age summary's `in 1 week` band. For example, a review generated on 2026-10-28 includes submissions dated 2026-10-21 through 2026-10-28.
- `Backlog`: `age_days > 7`. Appearance in a previous review, first discovery, recent comments, last-update time and first inclusion in a table do not determine the category. A recent issue stays Newly raised across regenerated reviews until its submitted-date age exceeds seven days.
- Apply the rule after confirmed-clone display deduplication. Use the displayed sighting's own submitted date, never an older hidden pre-sighting's date or an inferred promotion date.
- On a missing/invalid submitted date or a future submitted date, flag `classification uncertain`, retain the issue/evidence, and resolve the date or obtain an explicit exception before final publication. Do not silently drop the row or force it into Backlog.
- Preserve existing notes/actions when an issue moves between the two tables, including a previously displayed issue now classified as Newly raised. Validate its required Impact/Signature content without replacing valid existing notes.

Recommended section layout for OneNote:

```html
<h2>Newly raised</h2>
<table>...</table>
<h2>Backlog</h2>
<table>...</table>
```

Use the exact OneNote target supplied for the current review, not a dated page from an earlier run. Browser/SharePoint `Doc.aspx?...target(...)` and `onenote:` links must resolve to that same current page GUID. Prefer the `onenote:` URL when the approved Word fallback is needed.

### Required output table schema

Use the same schema as RAS Debug for every rollup:

| id | forum | status | title | submitted_by | forum_notes | component | days_no_update |
|----|-------|--------|-------|--------------|-------------|-----------|----------------|

Do not generate a separate `next_debug_step` or dated meeting-action column. Append the current dated recommendation **inside `forum_notes`**, after the selected two-week history. Use the explicitly requested label, for example `ww47.2:`. Otherwise resolve the meeting ISO week/year from the requested page/meeting context and use the established Tuesday (`.2`) cadence, not the generation weekday; disclose the meeting date and any mismatch with the page title.

### Current-review AI proposal -- publication gate

Every displayed issue must end its `forum_notes` with the current review's explicit label **`wwNN.2 (AI proposal):`** and two or three short, issue-specific next actions. For the 2026-12-08 review, use **`ww50.2 (AI proposal):`**. On a rolling `Updating` page, resolve the current review week rather than inheriting an old page/action label; an explicitly requested historical meeting date still takes precedence.

This applies to full generation and schema/status-only regeneration: preserving an old proposal is not a substitute for the current week's proposal. Read fresh relevant evidence, preserve manual notes and historical wording, and append/update only the current AI proposal without duplicating its label or identical actions. Label AI authorship inside every cell, not merely in a legend. Do not relabel old actions as current without reconsidering the current issue status. Never invent owner commitments, ETAs or confirmed root causes. Stop publication if any eligible detail row lacks its current label or nonempty actionable proposal. OneNote proposals do not authorize HSDES writeback. Keep Security's own query scope and eligibility/classification policies; the RAS-specific scope/status correction does not change them.

Column rules:
- `id`: clickable HSDES article link. If a pre-sighting has been cloned/promoted into a sighting, list **only the sighting ID**; never render `sighting / pre-sighting`.
  - Add a separate clickable `back` label in every Newly raised/Backlog detail ID cell, retaining its HSD and TR-to-TC links. It returns to this same displayed sighting/pre-sighting's exact row in its Component summary table on the actual destination page, not to the Component summary heading or merely the component-group heading. After native publication, locate that issue's Component summary row by its HSD ID and obtain its title paragraph's canonical link with `GetHyperlinkToObject`. Store an issue-ID-to-return-link map; never fabricate anchors or reuse another issue/page's link. For local HTML, use an issue-specific Component summary row anchor.
- `forum`: show `Sighting` or `Pre-sighting`, derived from the HSDES `sighting.forum` / `sighting.forum_level` fields. A merged clone row whose displayed ID is the sighting must show `Sighting`.
- `status`: place this column immediately between `forum` and `title` in every detail table. Read the displayed article's own raw HSD `status` field (`https://hsdes.intel.com/rest/article/<id>`), preserving its exact value, for example `open` or `root_caused`. Do not substitute a clone's status, TR status/reason, inferred progress or a comment. If missing or unreadable, show `status unavailable` with the source/error and capture time; never assume `open`. On a status-column-only regeneration, fetch fresh status values but preserve other fields, manual notes, classification and TR/TC mappings with their original capture provenance. Resolve dependent column indexes by header, preserve or regenerate canonical row links for the actual destination, and verify each status cell against the captured HSD field.
- `title`: concise issue title; remove redundant bracket noise only when meaning is unchanged.
- `submitted_by`: use raw HSDES `submitted_by`, never transition `changed_by`. Fetch it from `https://hsdes.intel.com/rest/article/<id>` when the CLI display layer omits it, and resolve the IDSID to a directory display name when possible.
- `forum_notes`:
  - **Backlog**: reconcile previous-review/manual notes with freshly read HSDES notes, preserving wording and hyperlinks, then apply the two-week display window below. Retain the full merged history in the evidence backup.
  - **Newly raised**: independently analyze the article's primary evidence and ensure the cell contains both `Impact:` and `Signature:`. Use the HSD description, reproduction steps, expected/actual behavior, exact security-tool/firmware output, registers, logs, and attachments. Comments may identify evidence or hypotheses but are not sufficient by themselves for a confirmed statement.
  - Preserve valid raw Impact/Signature content. If raw `sighting.forum_notes` is empty or missing either section, generate the missing section; never publish a newly raised row with a blank `forum_notes` cell.
  - `Signature:` must state the concrete observable failure (for example ACM/SEAMCALL/TPM return code, postcode, register value, policy bit, log text, or expected-vs-actual trust-flow behavior), not an unverified root-cause guess.
  - Every HSD article reference must be clickable both in HSDES Rich Text and in OneNote/report HTML:
  - Bare ID `16031995456` -> `<a href="https://hsdes.intel.com/appstore/article-one/#/16031995456">16031995456</a>`
  - Full HSDES URL -> an `<a href>` using the canonical `https://hsdes.intel.com/appstore/article-one/#/<ID>` target.
  - Do not double-link an ID already inside an anchor.
  - After introductory context and selected history, append the current `wwNN.2 (AI proposal):` block required by the publication gate above. Keep two or three short actionable sentences, distinguish them from approved MoM decisions, preserve manual content under the same date, and do not duplicate labels/actions.
  - For an open/non-terminal confirmed pre-sighting clone, include clickable `Close pre-sighting <ID>.` in this dated block within its two-to-three-sentence budget. Do not add it for a `complete`, `closed` or `rejected` clone.
- `component`: use raw HSDES `component` from the displayed article. Do not infer, normalize, or override it from title, comments, reproduction evidence, or analysis. If missing, write `component unavailable`.
- `days_no_update`: use the most recent update among the displayed HSD and its bounded, explicitly linked sources below. This supersedes the former unrestricted bidirectional recursion rule for every sighting/pre-sighting row.
  - **Direct links first:** read the displayed sighting/pre-sighting's own formal issue-bearing `parent-child` / `child-parent` links and its own **Additional URL Information** (`sighting.url`, multi-hyperlink). Read the directly linked records' updates, not their entire relationship trees. Parse actual Additional URL hyperlinks and URL text, not descriptions, comments, forum notes or similar titles. Do not recursively follow Additional URL fields on linked records.
  - **Parent limit = two levels:** allow only upward parent lookup, at most `HSD -> parent (level 1) -> grandparent (level 2)`; never level 3. A directly linked Additional-URL issue may likewise have at most two upward parent hops, counted from that linked issue. An already reached parent does not become a fresh depth-zero seed. Keep a visited-ID set and record the full path and parent depth.
  - **No sibling/branch expansion:** never descend from an ancestor into its children, siblings, cousins or other branches. A child explicitly linked on the displayed HSD may supply its own timestamp, but is a leaf for collection. This avoids an unrelated sibling's update making the sighting appear recently debugged. A linked sighting/pre-sighting is not permission to recursively walk another hierarchy.
  - Exclude `related-link`, duplicate/clone-only references, containers/folders, TR/TC structures and feature definitions from date expansion. A related/clone HSD can contribute only when independently included by the bounded direct-link/parent rules above. Component-owner enrichment does not expand date sources. This is a weekly update-age rule, not a restriction on evidence gathering for an explicitly requested deep RCA.
  - Before reusing a collector or cached manifest, verify it enforces these bounds. Discard out-of-scope sources and recompute the winning timestamp; merely hiding excess links while retaining their influence on `days_no_update` is not a correction.
  - Read HSD `updated_date`; for an external URL read its authoritative last-update field, such as Jira `fields.updated` or a verified document/repository update timestamp. External updates participate in the maximum too; do not substitute a last-comment date or assume an HTTP response Date header is a content-update time.
  - Deduplicate by HSD ID and canonical external URL. Compare verified timestamps, retaining their source timezone information; do not invent UTC for an offset-free HSD timestamp. If cross-system ordering cannot be established, disclose the limitation instead of claiming an exact latest source.
  - Compute `local calendar date today - latest permitted update date`. Show the exact winning source, and show **every permitted link's latest update timestamp** and clickable source in this column, for example:
    ```text
    1 d (latest: <clickable source> updated <timestamp>;
    HSD: <clickable displayed ID> updated <timestamp> [self];
    HSD: <clickable ID> updated <timestamp> [direct link or full parent path; level 1/2];
    Additional URL: <clickable URL> updated <timestamp or unavailable>)
    ```
  - On unreadable links, missing/invalid dates, access denial or incomplete traversal, retain the source link with `updated unavailable` and the reason. Qualify any numeric age as based on accessible sources only, not a verified whole-issue latest update. If no valid permitted timestamp exists, show `unavailable` with the discovered links, never zero.

### HSDES collection steps

1. Extract every `queryId=` from HSDES URLs or use user-provided query IDs.
2. For each query, read its scope:
   ```powershell
   hsdes query scope <query_id>
   ```
3. Execute the verified saved-query filter with complete pagination. The example below is a page-size example, not a 100-row completeness limit:
   ```powershell
   hsdes eql "<example_eql>" -n 100 -f json
   ```
   If scope discovery returns an empty/generic filter, read the exact saved query through `https://hsdes.intel.com/rest/query/<query_id>` instead of running an unbounded tenant scan. Follow the verified pagination mechanism, deduplicate IDs, and reconcile the collected population with the query's reported total before declaring collection complete. An interrupted or unreadable page means incomplete collection, not an empty result.
4. Fetch every unique article:
   ```powershell
   hsdes article get <id> --include summary,description,comments,links --format json --output detailed
   ```
   Retain raw `submitted_by`, `sighting.forum_notes`, `component`, status, `sighting.forum`, `sighting.forum_level`, and `updated_date`.
5. If `submitted_by` is absent from CLI output, fetch the raw REST article and resolve the returned IDSID to a display name when possible.
6. Merge duplicates across pre-sighting/sighting using:
   - `related-link` pointing to another queried article.
   - comments such as "cloned to sighting", "promoted to sighting", "clone from presighting".
   - normalized title plus matching signature.
   - When a clone pair is confirmed, keep one row and display only the sighting ID. Retain the pre-sighting for status and TR/TC mapping; its date qualifies only through the bounded direct-link/maximum-two-parent-level rules above, not clone bookkeeping.
   - If that hidden pre-sighting is still open/non-terminal, include clickable `Close pre-sighting <ID>.` in the dated `forum_notes` action block within its two-to-three-sentence budget; if it is `complete`, `closed`, or `rejected`, do not add a closure action.
7. After choosing the displayed article, collect its bounded update sources, not a connected relationship tree. Policy pseudocode (not an existing CLI/API):
   ```text
   sources = collect_direct_sources_and_parents(
       displayed_hsd, own_additional_urls_only=True,
       max_parent_levels=2, descend_from_ancestors=False,
       expand_direct_children=False)
   days_no_update = local today - latest_valid_update_date(sources)
   ```
   Boundary check (illustrative IDs): `S -> Additional URL D -> parent P -> parent G` is allowed; `G -> parent H`, `P -> another child X`, and `D -> Additional URL E` are excluded. Ignore related-only and clone-bookkeeping edges; do not search prose or similar tickets. An unreadable permitted source makes the result explicitly incomplete, not zero; intentionally excluded branches do not.
8. Build a per-row provenance manifest containing each permitted edge/field origin, complete path, parent level, unique source URL, raw update timestamp, read error and selected newest source. Assert that no parent chain exceeds two levels, no ancestor-to-child branch or chained Additional URL is included, related-only HSDs are excluded, and every permitted source appears in the cell. Render clickable provenance; a bare `N d` cell is invalid.

### Weekly review and writeback rules

For the recurring Coral Rapids SP Security review, use these authoritative saved queries unless the user explicitly overrides them:
- [Sighting query 15019787116](https://hsdes.intel.com/appstore/generalapps/#/pages/community/14026598729?queryId=15019787116)
- [Pre-sighting query 15019787149](https://hsdes.intel.com/appstore/generalapps/#/pages/community/14026598729?queryId=15019787149)
- [TR query 16031701939](https://hsdes.intel.com/rest/query/16031701939)
If query-scope discovery returns a generic or empty filter, execute the exact saved query with complete pagination. These two query populations define review membership: do not seed records from the old generic PSS queries, old HTML/OneNote pages, title-keyword searches or historical caches. Use previous reviews only to preserve notes/actions for already in-scope issues; submitted-date age alone determines Newly raised versus Backlog. Exclude query-external Seamless/RAS items even when an older review contained them. Fetch linked/clone records for verified enrichment only; fetching a record never makes it eligible for the active tables or sighting-only pivot.

0. Read the exact prior MoM and fresh HSDES `sighting.forum_notes` before generating the review. Audit matched, missing and unreadable prior notes with source links; notes appearing in OneNote do not prove HSDES writeback. Missing content still requires explicit authorization before any HSDES mutation.
1. Split rows into `Newly raised` and `Backlog`.
2. Classify by the displayed article's submitted-date age: 0 through 7 calendar days inclusive is `Newly raised`; more than 7 is `Backlog`. Prior-review membership does not override this rule. Reconcile Newly raised IDs with the Age summary's `in 1 week` IDs.
3. For every previously displayed in-scope row, reconcile prior/manual notes with fresh HSD notes, even when the date-based category is Newly raised. Apply the two-week window and append the current `wwNN.2 (AI proposal):` block in `forum_notes`. Even on schema/status-only regeneration, preserve historical actions but supply the current review's evidence-based proposal; retain unrelated fields and their capture provenance.
4. Remove standalone terminal tickets, including `complete`, `closed`, and `rejected`, from the active summaries and detail tables. Also remove `root_caused` **pre-sightings** under the forum-and-status eligibility rule; they are statistics-only. Retain terminal **sightings returned by the sighting query** in the sighting-only pivot; never add terminal pre-sightings to it. For a confirmed clone pair, show only the sighting and retain the hidden pre-sighting for closure reminders and TR/TC mapping; its date qualifies only through the bounded direct-link/maximum-two-parent-level rules above. Disclose an open pre-sighting hidden behind a terminal sighting as a closure follow-up rather than silently counting it in the pivot.
5. For every newly raised row, independently derive concise `Impact:` and `Signature:` sections from primary HSD evidence. Preserve valid raw content, generate either missing section and keep raw `component` unchanged. Append the short dated follow-up after this context and selected history inside `forum_notes`; recommendations do not replace Impact/Signature.
6. Before publication, validate that every newly raised row has non-empty `forum_notes` containing both `Impact:` and `Signature:`. Stop publication and correct the row if either is missing.
7. Generating Impact/Signature for the table does not by itself authorize an HSDES writeback. Only update HSDES when the user explicitly requests it.
8. OneNote publication does not authorize HSDES writes. When explicitly requested, merge only the authorized notes/content into the complete authoritative history. AI proposals displayed inside `forum_notes` are not approved writeback content unless the user explicitly requests them. Never replace the complete field with a shortened two-week display cell.
9. Treat a gray/read-only L2 `sighting.forum_notes` field as an HSDES forum-lead/UI permission issue, not an HTML-format issue. Changing `co_owners` or collaborators is not an edit-access workaround; use the proper forum-lead access or explicitly authorized automation.
10. If analysis disagrees with raw `component`, qualify the discrepancy in the dated `forum_notes` block; never rewrite the component field. Preserve historical wording and distinguish reported progress from primary-evidence conclusions.

### Two-week forum-note display window

This is a new-review display filter, not destructive history merging or HSDES writeback.

1. Reconcile prior/manual notes and fresh HSD notes before filtering. Keep undated introductory context, Impact and Signature outside the weekly-history limit; never invent their dates.
2. Resolve the meeting ISO week/year and start with its preceding two consecutive weeks: ww47 -> ww46/ww45. If either has no entries for this issue, move the whole window backward: ww45/ww44, then ww44/ww43, until both have entries. Handle year boundaries with actual dates rather than raw week-number subtraction.
3. Copy only dated history from that window, preserving distinct wording, labels, links and chronological order. If no complete consecutive pair exists, display the latest two distinct available prior weeks (or the sole week) and disclose the fallback. Keep current/future manual or approved notes separately; do not silently remove them or count them as historical weeks.
4. Save the meeting label/date, selected weeks, fallback, full merged history, displayed notes and source links in a versioned evidence manifest. Do not delete older HSD history, alter the previous page or remove existing manual destination content under this display-filter rule.

### Forum-note merge and writeback rules

Apply these rules to an explicitly authorized HSDES writeback and to reconciling existing review notes with freshly read HSD notes. Generating or publishing a OneNote table alone never authorizes HSDES mutation.

1. Match each row to its exact sighting/pre-sighting ID. Merge only authorized `forum_notes` content into the complete existing `sighting.forum_notes` history. Do not include ID/TR/TC mappings, title, submitter, component or unapproved AI proposals. A shortened two-week display cell must never replace the full field.
2. Read and back up the authoritative current field before merging. Distinguish an explicitly empty field from an omitted/unreadable field. Preserve existing undated introduction, Impact, Signature, ETA, dated history, wording, uncertainty and hyperlink targets. Add only distinct supplied information; never replace the entire history with the latest cell or reinterpret a tentative ETA as confirmed.
3. Deduplicate equivalent statements despite harmless HTML/whitespace differences or week-label case (`ww`, `WW`, `Ww`). Preserve distinct information under the same date, and do not collapse different hyperlink targets or changed technical values merely because some visible text matches. Skip the update when the merged content is unchanged.
4. Sort dated entries chronologically by numeric week and numeric day, not lexicographically: `ww43`, `ww43.2`, `ww43.3`, `ww44`, `ww44.2`. A week-only entry precedes all day-specific entries in that week. Merge distinct content into its matching week/day block without duplicating headings. Preserve undated introductory sections before dated history; do not invent week-only headings or assign today's date to supplied undated/historical text. Resolve the year from explicit context before ordering entries across a year boundary.
5. Preserve the user's supplied date labels and text. A newly generated action may use the current local ISO week/day, but an approved `ww44.2` update must not be relabeled with the writeback date. This ordering rule takes precedence over an old append-at-end convention.
6. Preserve Rich Text blocks and existing anchors. Linkify new bare HSD IDs/full HSD URLs with canonical clickable HSDES anchors without nested links. Keep the approved content's meaning and punctuation; formatting is not permission to rewrite it.
7. Re-read immediately before writing; if notes/revision changed, rebuild against the fresh value rather than overwrite a concurrent edit. Use revision-based optimistic locking where supported. Submit only the requested notes field and the supported `send_mail=false` notification control; never include unrelated business or permission fields.
8. Re-read after saving and verify old information/links, distinct additions, date ordering, no duplicated date blocks, notifications disabled and unchanged unrelated business fields. Keep before/after evidence under a versioned `C:\work` path. Distinguish expected audit/calculated fields from unexpected changes. HSDES may recompute collaborators or access groups on save: record and disclose an access-group change, do not silently treat it as unchanged or automatically restore/modify permissions.
9. For regenerated review tables, merge the fresh HSD notes with preserved prior/manual notes using these same preservation/deduplication/ordering rules. This is a local report merge only; it must not trigger HSDES writes or alter either domain's classification/debug workflow.
10. For a request to merge the user's meeting edits, compare a fresh exact-page backup with the saved generated baseline by issue ID and dated block. Record the distinct manually added/revised paragraphs and links, excluding unchanged AI recommendations and generated source/history annotations. Preserve the user's spelling, questions, uncertainty and shorthand date notation; report removed baseline text but do not treat its absence as authorization to delete HSD history. Re-read the page before writeback if it may have changed. A note saying "Promote to sighting" or "Close pre-sighting" authorizes writing that note only, not performing the transition.

### TR / TC correlation enrichment -- mandatory table-generation rule

This enrichment is required in the completed review whenever a `server.test_result` saved-query URL/ID is provided or already established, unless the user explicitly excludes it. It must not block a requested fast first table. Preserve already verified mappings and their capture-time provenance instead of rerunning the full query during a date-column correction or same-review regeneration.

The required ID-cell representation is an explicit mapping for every retained Fail/Blocked TR:

```text
TR <TR_ID> -> TC <TC_ID>
```

Do not generate two independent TR and TC lists because that loses the parent relationship when multiple TRs share one TC.

1. Resolve the saved query and verify that it targets `server.test_result`:
   ```powershell
   hsdes query scope <query_id> --format json
   ```
2. Read the actual Security sighting IDs from the current generated table or fresh OneNote page. Do not rely only on an older pasted list.
3. For every displayed sighting, query the formal indexed relationship:
   ```text
   tenant='server' AND subject='test_result'
   AND server.test_result.sighting_info CONTAINS '<sighting_id>'
   ```
   Do not infer a relationship from similar titles or comments.
4. Fetch every matching TR through the raw HSDES REST article endpoint and verify:
   - `server.test_result.sighting_info` identifies the displayed sighting;
   - `parent_id` identifies the corresponding TC;
   - `test_result.parent_subject` is `test_case`;
   - the parent article type is `server.test_case`.
   Apply the same outcome filter as the summary before listing or counting: retain Fail when the verified actual status or reason is `fail`/`failed`; otherwise retain Blocked when status or reason is `block`/`blocked`. Exclude `open / not_run`, `complete / pass`, and all other outcomes. A `complete / fail` TR remains included. Missing/unreadable outcomes mean incomplete enrichment (`pending`/`unavailable`), not a verified zero.
5. In the row's existing `id` cell:
   - preserve the sighting/pre-sighting links and visible IDs;
   - add a filtered header such as `TR -> TC (Fail/Blocked only; N TR / M unique TC):`;
   - add one native paragraph per retained Fail/Blocked relationship with clickable `TR <TR_ID> -> TC <TC_ID>` and actual status/reason;
   - repeat the TC when several TRs share it, so every TR has an unambiguous parent;
   - add no speculative relationship when no formal TR match exists. If the complete verified match set contains no Fail/Blocked TR, show `0 TR / 0 unique TC (Fail/Blocked only)` and no mapping list. Do not list excluded passed/not-run TRs merely because they formally reference the issue.
6. Deduplicate the final count independently:
   - affected TR count = unique retained Fail/Blocked TR IDs;
   - affected TC count = unique parent TC IDs of retained TRs only; passed/not-run-only TCs do not count.
7. For native OneNote updates, read a fresh full-page backup, preserve complete tables and unrelated content, and submit complete table/page XML, never a partial `Row` or `Cell` list. Use parsed `lastModifiedTime` as the concurrency guard; if it changed, reread and rebuild instead of overwriting. Verify every non-target cell's visible text and hyperlink sequence remains unchanged.
8. Report per sighting and total counts:
   ```text
   sighting ID | unique TR count | unique TC count
   ```
   All reported per-issue and overall TR/TC counts use only retained Fail/Blocked TRs and their parent TCs. Reconcile per-issue TR totals with summary `blocked_TR`; deduplicate global TR and TC totals independently. When reusing an earlier unfiltered capture for a new report, reapply this filter before rendering. Keep raw association evidence separately; it is not the displayed impact count.

### OneNote write workflow

For a correction to `days_no_update` in an existing table, update in place rather than regenerating or repasting the review. Read a fresh full-page backup, locate rows by their displayed HSD IDs and columns by header, and change only the requested cells plus any obsolete scope legend. Preserve row order, classification, native table/object IDs, manual edits, all other cells and TR/TC mappings. Use the fresh page's parsed `lastModifiedTime` as the concurrency guard; if it changed, reread and rebuild. Verify every non-target cell's visible text and hyperlink sequence, preserve unrelated content, and confirm SharePoint synchronization.

### Fast-first review flow

1. Resolve the exact user-requested page and read fresh backups of it and the prior review. Reuse known native page IDs after verifying the requested GUID; avoid repeated whole-notebook discovery.
2. Read the exact saved-query population, select in-scope rows, and batch displayed articles and their bounded direct-link update sources, with at most two upward parent levels and no ancestor-to-child or chained-URL expansion. If `query scope` returns an empty filter or a generic fallback, execute the exact saved query rather than an unbounded EQL scan.
3. Publish the MTTS/MTTR block first, followed by the five leading summaries (Priority, Component, Age, By status, Overall pivot) and useful detail tables: preserve backlog notes, add current actions, and use raw component/submitter. Render collected update provenance; mark unfinished metrics/traversal or unreadable sources as pending/unavailable rather than complete. Do not wait for directory display names, inaccessible URLs or TR/TC discovery.
4. Enrich the same existing table afterward. Reuse already verified same-review TR/TC results with an explicit capture time; refresh when the requested scope/freshness changes. Only the final completed review must satisfy the TR/TC enrichment rule; do not claim it complete while enrichment remains pending.
5. Reuse the established native inline-HTML publishing path when available, with fresh backups, concurrency guards and readback checks. For a user-specified new page, regenerate there and leave the previous page unchanged. Do not repeatedly rewrite working render/publish scripts or run full HSD RCA for a status rollup.

Performance discipline: do not put a complete TR scan or inaccessible owner lookup ahead of the first useful publication; mark unfinished enrichment as pending, never zero. Batch independent clone/TR/TC reads with bounded concurrency and deduplicate IDs before fetching. Cache both canonical detail and Component-summary return links by actual destination page ID, issue ID and actual title-paragraph object ID; reuse only when all three still match, and regenerate for new/copied objects or pages. Link-only repair must preserve native objects and be idempotent: skip already-correct links instead of republishing the body. Render once after the final content/link change, then run dependent local-link checks sequentially. Record phase timings; a cached-link dry run is not a full-generation speed benchmark.

### Native publication and Word fallback

#### Compact page-width layout -- mandatory for Security tables

Fit the complete review within the visible OneNote page content area at the user's normal zoom. Apply the same width limit to **every** Priority, Component, Age, By status, pivot and detail table, and to its enclosing native outline; HTML-only resizing is not a fix.

- Use a conservative default total width of **660 native points** (880 CSS pixels), reducing it further when the measured content viewport requires it. Measure the actual OneNote content area and account for Windows DPI scaling, page margins and navigation panes; do not assume the full desktop width is available.
- Set explicit locked native column widths and a bounded outline width. Account for OneNote's added cell spacing: the observed native layout adds about **6 points per column** beyond the column-width sum. A 660-point seven-column table therefore has an illustrative 618-point content-width budget; allocate the removed action column's space mainly to `forum_notes`. Measure actual readback rather than assuming this overhead is universal. Apply the same width limit to summaries and pivots, but do not stretch compact numeric pivots to fill it. Never reuse the old 1,450-point detail table or 1,600-point outline.
- Keep all required columns, full notes, actions, timestamps and hyperlink targets. Let rows grow vertically and wrap long text; use concise clickable labels such as the HSD ID or Jira key rather than displaying a full long URL. Do not truncate evidence, remove columns, shrink the normal body font below 9 pt, or zoom OneNote out to disguise overflow.
- Before publishing, verify whole-document and whole-table width at a realistic viewport; a 2,200-pixel screenshot or a cell-only overflow check is insufficient. After publishing, read back native outline/column widths and check their sums again, render the actual readback, and inspect the OneNote page at normal zoom. If OneNote expands a column, adjust and verify the native layout instead of asking the user to drag each column manually.
- These page-width rules are shared with RAS; the fixed per-table default column widths below apply to both domains.

#### Default native column widths (user-tuned reference, fixed -- do not re-read the source page)

Captured 2026-12-21 from the user-adjusted RAS `2026.12.21` page; apply as the default for **every** generated table (RAS and Security). Widths are native points; resolve columns by header, lock them, and let rows wrap vertically. Values are the default, not a limit that justifies dropping columns. Where a table has a flexible text column (`title` / `forum_notes` / `Exclusions`), it absorbs the remainder; keep the other columns at the fixed value.

| Table (by header) | Column widths (pt) |
|---|---|
| MTTS/MTTR: `Metric, Mean, Median/P50, P75 days, Valid / eligible, Exclusions` | 45, 60, 60, 60, 70, 365 (sum 660) |
| Priority: `id, status, title, owner, component, component_owner, blocked_TR` | 70, 50, ~340 (flex), 55, 60, 150, 125 |
| Component: `id, status, title, owner, component_owner` | 70, 55, ~452 (flex), 65, 220 |
| Age: `id, status, title, owner, component, component_owner, age` | 65, 50, ~335 (flex), 55, 60, 160, 130 |
| By status: same schema and widths as Priority | 70, 50, ~340 (flex), 55, 60, ~190 (component_owner may widen), 125 |
| Overall pivot: `status, <components...>, Total` | status 60; each numeric/component column 46; Total 40 (compact, content-sized; never stretched) |
| Pre-sighting status totals: `Raw status, Pre-sighting count` | 105, 110 |
| Detail (Newly raised / Backlog): `id, forum, status, title, submitted_by, forum_notes, component, days_no_update` | 100-139 (id; wide enough for `back_to_component`/`back_to_status`/TR->TC lines), 42, 42, 95, 48, ~330-366 (forum_notes, flex), 50-60, 125-140 |

Rules: keep `forum`/`status` at 42, `submitted_by` at 48, `title` (detail) at 95 so `forum_notes` gets the width; for the Security domain use the same table-specific values. Do not shrink these below the defaults. Apply on every generation; do not republish an existing page solely to store this rule.

Every Newly raised/Backlog detail `id` cell carries two separate clickable labels under the HSD/TR links: `back_to_component` (exact row in the Component summary) and `back_to_status` (exact row in the By status summary), both canonical `GetHyperlinkToObject` links of that issue's title paragraph. This supersedes the single `back` label elsewhere in this skill.

Use the RAS publishing sequence: reuse an established native OneNote XML/inline-HTML path with fresh backups, concurrency guards, non-target preservation and readback checks. Use Word-rendered tables as the fallback when that native path is unavailable. Use the exact current user-specified page GUID; historical/example page links are not default destinations. If no current destination is established, prepare local output only.

Use Word-rendered HTML only as a fallback for an empty page or a separately approved whole-page-body replacement. The bundled script clears the page body; it is not an incremental updater. Before using it, back up and verify the exact page, ensure all content to retain is included, and obtain explicit approval for that replacement. Pass `-AllowPageReplacement` only after that approval; without it the script stops before opening Office or sending keys. A request to regenerate a table alone does not authorize clearing a populated page.

1. Generate `C:\work\security_hsdes_onenote_table_V1.html` containing a real HTML `<table>` and IDs as `<a href="https://hsdes.intel.com/appstore/article-one/#/<id>">`. Use the next unused `V1`, `V2`, etc. for new artifacts.
2. Optionally generate `C:\work\security_hsdes_onenote_table_V1.md` as fallback, but do not paste Markdown when the user asked for a table.
3. Only for the approved replacement, use the Word -> OneNote paste script:
   ```powershell
   & powershell.exe -NoProfile -STA -ExecutionPolicy Bypass `
     -File "C:\Users\wangdere\.agents\skills\security-debug\scripts\paste_onenote_table_safe.ps1" `
     -HtmlPath "C:\work\security_hsdes_onenote_table_V1.html" `
     -OneNoteUrl "<onenote:... user-provided link ...>" `
     -PageTitle "<page title, e.g. 2026.10.11>" `
     -AllowPageReplacement
   ```

Why Word is used for this fallback:
- Direct CF_HTML clipboard content may be pasted by OneNote as fallback Markdown/plain text.
- Word reliably renders HTML table and hyperlinks into an Office-native table, then copies that to OneNote.

Safety requirements:
- Before sending `Ctrl+A`, Delete, or `Ctrl+V`, the script verifies the foreground window process is `ONENOTE` and the title contains the target page title.
- If PowerShell/WindowsTerminal or any non-OneNote window has focus, the script stops rather than paste.
- Never edit the `.one` binary directly.

### OneNote verification

After paste, verify SharePoint sync by checking the section file:

```powershell
. "C:\Users\wangdere\.agents\skills\m365\scripts\m365-wrapper.ps1"
m365w spo file get --webUrl "<site webUrl>" --url "<server-relative .one path>" --output json
```

After the final content/link update, compare timezone-aware `TimeLastModified` values and confirm the modification is newer than that final publication start; a size change alone is not sufficient. If Graph OneNote APIs return 403 due to missing `Notes.ReadWrite.All` / `Notes.Read.All`, treat it as OAuth app-scope limitation, not user access failure.

For Priority/Component/Age/By status summary-to-detail links, use the same RAS native verification:
- every active displayed issue has exactly one destination row in `Newly raised` or `Backlog`/`Legacy`;
- every summary occurrence contains exactly one `Debug table` hyperlink;
- the four summary links for one issue are byte-identical canonical links returned by `GetHyperlinkToObject` for that issue's actual detail title-paragraph object;
- different issues have different canonical `object-id`/anchor destinations; verify a full one-to-one mapping between active issue IDs and destination hyperlinks;
- no link points to the source/previous-review page, only the page top, the wrong issue, or a stale object ID;
- OneNote may serialize a returned canonical `onenote:https://.../Issues.one#...` link as the equivalent `onenote:#...&base-path=https://.../Issues.one`. Normalize only this observed path representation for request/readback comparison; verify the same page GUID, object GUID and anchor, and require the four stored summary links for each issue to be byte-identical to one another.
- Every detail ID cell has exactly one `back` link equal to the freshly obtained canonical title-paragraph link of that same issue's Component summary row. Verify the canonical page GUID, object anchor and issue ID after readback; return destinations must be unique per displayed issue and must not target a summary/group heading. Regenerate canonical forward/back destinations if native objects or the target page change.
- The detail schema has seven columns, with no standalone date/action column. Each `forum_notes` cell has the recorded historical window/fallback followed by its concise dated proposal, with no duplicated date heading or recommendation.

### OneNote link parsing hints

For links like:

```text
onenote:https://intel.sharepoint.com/sites/<site>/Shared%20Documents/.../Issues.one#2026.10.11&section-id={...}&page-id={...}&end
```

- `PageTitle` is the URL-decoded fragment after `#` and before the first `&`.
- `webUrl` is `https://intel.sharepoint.com/sites/<site>`.
- The server-relative `.one` path is the URL path after the hostname, URL-decoded, including the `/sites/<site>/...` prefix.

## General security debug report shape

For deeper per-ticket investigations, use this structure:

1. **Security flow under test** -- TXT/CBnT/TPM/TDX/DFX/SAI path.
2. **Expected trust boundary / policy** -- what is supposed to be protected or attested.
3. **Observed failure signature** -- exact log/register/tool output.
4. **Impacted component** -- BIOS, ACM, TDX Module, S3M, TPM, tboot/Linux, validation tool, Simics/PythonSV, etc.
5. **Evidence and source links** -- HSDES, logs, code, spec/wiki links.
6. **Next debug action** -- owner, rerun, missing evidence, or fix candidate.

Never post to HSDES or edit OneNote/SharePoint without user intent. For OneNote writes, the user-provided link is sufficient intent for the write, but still preserve local HTML/Markdown backups under `C:\work`.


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
