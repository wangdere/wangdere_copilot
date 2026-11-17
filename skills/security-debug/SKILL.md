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
  Also invoke for PSS/pre-silicon security reproduction using Ion, SimCloud and Simics.
---

# Security Debug -- Intel Platform Security Validation

This skill covers Intel platform security validation/debug workflows and compact HSDES rollups for review meetings. It is intentionally practical: extract live HSDES data, merge cloned pre-sightings/sightings, produce an actionable issue table, and write it into a OneNote page as a real table with clickable links.

## Scope

Use this skill for:
- TXT / GETSEC / SENTER / SEXIT / tboot / ACM security validation issues.
- CBnT / Boot Guard / Secure Boot / TPM / PCR / PCR bank / attestation failures.
- TDX / SEAM / TDX Module / TD report / quote / CoRIM / CoMID evidence questions.
- DFX security policy / SPA / DAM / die-level unlock / debug isolation issues.
- SAI / access-control / security policy issues.
- HSDES security sightings or pre-sightings, especially when the user gives one or more saved query IDs and asks for a rollup table.

Do not use this skill for generic RAS-only MCA/RASIP/SMI/CMCI rollups unless the user frames the issue as security-related; use `ras-debug` for pure RAS.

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
   - Verify Jira authentication against `https://jira.devtools.intel.com/rest/api/2/myself` using the authentication method actually used to read issues. A failed Windows Negotiate/SSO check does not invalidate a successful explicit-account HTTPS Basic check. Do not overwrite fresh authenticated results with an unrelated failed SSO preflight or reuse partial old owner caches as current coverage.
   - Use only explicitly authorized current credentials over verified HTTPS; keep them in memory, never in scripts, command arguments, logs, reports or skill files. A Python certificate-chain failure is not a rejected password; use the trusted corporate CA or Windows certificate-trust transport, never disable TLS validation. Clarify ambiguous password punctuation rather than guessing or repeatedly retrying.
   - After verifying the account, fetch every relevant `/rest/api/2/issue/<key>?fields=assignee,updated` using the same authenticated transport. Record sanitized HTTP outcomes and capture times. Distinguish account failure, issue-level denial and readable but unassigned issues. Never display an old `account SSO HTTP401` error as the current component owner.
3. **Age summary**: group the same active issues by `local today - displayed article.submitted_date` in whole calendar days, using `id | title | owner | component | component_owner | age`. Reuse the Priority/Component summaries' raw owner, raw component and independently sourced component_owner values and links, including explicit unavailable/unassigned limitations. This is issue lifetime, not `days_no_update`; do not use updated_date or an older clone's submitted date.
   - Use mutually exclusive ordered bands `> 2 months`, `> 1 month`, `> 2 weeks`, `> 1 week`, `in 1 week`; assign to the first matching band. Month cutoffs are calendar months, not assumed 30/60 days. Exactly seven days belongs in `in 1 week`; exactly fourteen days is not `> 2 weeks`. Missing/invalid dates belong in `age unavailable`, never silently omitted.
   - Show the age in days and the clickable source's submitted date, so bucket assignment can be checked.
   - In the `id` cell of every Priority, Component, and Age summary row, render the normal clickable HSD ID and directly below it a separate clickable label `Debug table`. The `Debug table` hyperlink must jump to that issue's exact row in the lower `Newly raised` or `Backlog`/`Legacy` detail table, not merely to the page or section. All three summary appearances of the same issue must target the same detail row.
   - For native OneNote output, use a two-phase publish. After OneNote assigns object IDs, use the issue's detail-table **title paragraph** as the exact destination. Locate the first `OE` in the third (`title`) cell and ask OneNote for its canonical link with `GetHyperlinkToObject(<target page ID>, <actual title OE object ID>, [ref]$link)`. Do not assume a hidden text object has ID `OE + 1`: on some native pages that ID does not exist (0x80042014). Do **not** manually place the XML `Row.objectID`, `Cell.objectID`, or raw `OE.objectID` into the URL: those IDs are not the canonical `object-id={GUID}&<anchor>` form used by OneNote navigation. Store the actual title object ID and exact returned hyperlink for every issue, then reuse that issue-specific link in its Priority, Component, and Age summary rows.
   - When a review is copied, moved or renamed, regenerate canonical destinations separately for the actual destination page. Replacing only the page name or `page-id` does not validate the row anchor. Compare the stored page GUID **and** canonical object GUID/anchor with the actual `GetHyperlinkToObject` result; do not compare URL object GUIDs directly with raw XML object IDs or infer a correction by adding/subtracting one. For a link-only repair, preserve all detail rows, manual notes, native object IDs and every non-target cell's text and hyperlink sequence under a fresh concurrency guard.
4. **All-status pivot -- sightings only for Cor SP Security**: rows are the raw HSD `status`; columns are the raw HSD `component`; each cell is the count. Include both row Total and column Total and the grand total.
   - Use all records returned by the authoritative **sighting query 15019787116**, including `complete`, `closed`, and `rejected` when returned, not only active sightings. Verify the raw `sighting.forum` / `sighting.forum_level` identifies a sighting; the shared `sighting_central.sighting` tenant/subject alone does not distinguish it from a pre-sighting.
   - Count each distinct sighting ID once. Exclude every pre-sighting, including hidden clone sources, plus query-external previous-review records and linked owner/BIOS/update-source evidence. Label this as **sighting-record count, not active merged issue count**. The first three active summaries still include eligible sightings and pre-sightings from both queries, so their totals may legitimately differ from the pivot.
   - State the exact sighting-query scope and capture time. Do not claim all-time completeness beyond the query's returned population. Reconcile the pivot grand total with the complete, deduplicated sighting-query result count; the pre-sighting query is not an input to this pivot.
   - Bucket missing raw components as `component unavailable`. Validate that cell, row, column and grand totals reconcile, every active issue appears exactly once in each active summary, and no summary silently drops missing fields.
   - **Compact pivot layout**: size numeric columns to their largest displayed count, including totals, plus minimal readable padding; allow only extra width required for preferably two-line raw component headers. Wrap at existing spaces, dots, underscores or hyphens without renaming components. Size the status column to its labels, center counts, and lock native widths. Do not stretch the pivot to page width or reuse detail-table widths. Remain within the Security page-width budget below; render-check unclipped headers and one-line counts. Apply on the next generation, not by rewriting an existing page solely to store this rule.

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

| id | forum | title | submitted_by | forum_notes | component | days_no_update |
|----|-------|-------|--------------|-------------|-----------|----------------|

Do not generate a separate `next_debug_step` or dated meeting-action column. Append the current dated recommendation **inside `forum_notes`**, after the selected two-week history. Use the explicitly requested label, for example `ww47.2:`. Otherwise resolve the meeting ISO week/year from the requested page/meeting context and use the established Tuesday (`.2`) cadence, not the generation weekday; disclose the meeting date and any mismatch with the page title.

Column rules:
- `id`: clickable HSDES article link. If a pre-sighting has been cloned/promoted into a sighting, list **only the sighting ID**; never render `sighting / pre-sighting`.
  - Add a separate clickable `back` label in every Newly raised/Backlog detail ID cell, retaining its HSD and TR-to-TC links. It returns to the actual destination page's `2. Component summary` heading. Obtain its canonical paragraph link with `GetHyperlinkToObject` after native publication, never fabricate or reuse another page's anchor. For local HTML, use an explicit heading anchor.
- `forum`: show `Sighting` or `Pre-sighting`, derived from the HSDES `sighting.forum` / `sighting.forum_level` fields. A merged clone row whose displayed ID is the sighting must show `Sighting`.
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
  - After introductory context and selected history, append `ww47.2:` (or the resolved meeting label) and two or three very short actionable sentences. Label these as AI proposals in the legend, not approved MoM decisions. Do not repeat Impact/Signature, invent owner commitments/ETAs, duplicate date headings, or overwrite distinct manual content under the same date.
  - For an open/non-terminal confirmed pre-sighting clone, include clickable `Close pre-sighting <ID>.` in this dated block within its two-to-three-sentence budget. Do not add it for a `complete`, `closed` or `rejected` clone.
- `component`: use raw HSDES `component` from the displayed article. Do not infer, normalize, or override it from title, comments, reproduction evidence, or analysis. If missing, write `component unavailable`.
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
   - When a clone pair is confirmed, keep one row and display only the sighting ID. Retain the pre-sighting for status and TR/TC mapping; its date qualifies only through the permitted parent/child or Additional URL Information traversal, not clone bookkeeping.
   - If that hidden pre-sighting is still open/non-terminal, include clickable `Close pre-sighting <ID>.` in the dated `forum_notes` action block within its two-to-three-sentence budget; if it is `complete`, `closed`, or `rejected`, do not add a closure action.
7. After choosing the displayed article, traverse its permitted parent/child issue HSDs and Additional URL Information sources, using a visited set:
   ```text
   sources = traverse(displayed_hsd, parent_child_only=True, additional_url_information=True)
   days_no_update = local today - latest_valid_update_date(sources)
   ```
   Ignore related-only and clone-bookkeeping edges; do not search prose or similar tickets. An unreadable source makes the result explicitly incomplete, not zero.
8. Build a per-row provenance manifest containing each permitted edge/field origin, unique source URL, raw update timestamp, read error and selected newest source. Assert that related-only HSDs are excluded and every permitted source appears in the cell. Render clickable provenance; a bare `N d` cell is invalid.

### Weekly review and writeback rules

For the recurring Coral Rapids SP Security review, use these authoritative saved queries unless the user explicitly overrides them:
- [Sighting query 15019787116](https://hsdes.intel.com/appstore/generalapps/#/pages/community/14026598729?queryId=15019787116)
- [Pre-sighting query 15019787149](https://hsdes.intel.com/appstore/generalapps/#/pages/community/14026598729?queryId=15019787149)
- [TR query 16031701939](https://hsdes.intel.com/rest/query/16031701939)
If query-scope discovery returns a generic or empty filter, execute the exact saved query with complete pagination. These two query populations define review membership: do not seed records from the old generic PSS queries, old HTML/OneNote pages, title-keyword searches or historical caches. Use previous reviews only to preserve notes/actions for already in-scope issues; submitted-date age alone determines Newly raised versus Backlog. Exclude query-external Seamless/RAS items even when an older review contained them. Fetch linked/clone records for verified enrichment only; fetching a record never makes it eligible for the active tables or sighting-only pivot.

0. Read the exact prior MoM and fresh HSDES `sighting.forum_notes` before generating the review. Audit matched, missing and unreadable prior notes with source links; notes appearing in OneNote do not prove HSDES writeback. Missing content still requires explicit authorization before any HSDES mutation.
1. Split rows into `Newly raised` and `Backlog`.
2. Classify by the displayed article's submitted-date age: 0 through 7 calendar days inclusive is `Newly raised`; more than 7 is `Backlog`. Prior-review membership does not override this rule. Reconcile Newly raised IDs with the Age summary's `in 1 week` IDs.
3. For every previously displayed in-scope row, reconcile prior/manual notes with distinct fresh HSD notes using the merge rules below, even when the date-based category is Newly raised. Apply the two-week display window and append the concise dated recommendation in the same `forum_notes` cell. For a schema-only correction, move the existing standalone dated action into that cell verbatim, preserving other manual content and verified TR/TC mappings; do not refresh unrelated fields.
4. Remove standalone terminal tickets, including `complete`, `closed`, and `rejected`, from the active summaries and detail tables. Retain terminal **sightings returned by the sighting query** in the sighting-only pivot; never add terminal pre-sightings to it. For a confirmed clone pair, show only the sighting and retain the hidden pre-sighting for closure reminders and TR/TC mapping; its date qualifies only through the permitted parent/child or Additional URL Information traversal. Disclose an open pre-sighting hidden behind a terminal sighting as a closure follow-up rather than silently counting it in the pivot.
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
2. Read the exact saved-query population, select in-scope rows, and batch displayed articles and the permitted parent/child plus Additional URL Information update-source traversal. If `query scope` returns an empty filter or a generic fallback, execute the exact saved query rather than an unbounded EQL scan.
3. Publish the four leading summaries and useful detail tables first: preserve backlog notes, add current actions, and use raw component/submitter. Render collected update provenance; mark unfinished traversal or unreadable sources as pending/unavailable rather than a complete latest-update claim. Do not wait for directory display names, inaccessible URLs or TR/TC discovery.
4. Enrich the same existing table afterward. Reuse already verified same-review TR/TC results with an explicit capture time; refresh when the requested scope/freshness changes. Only the final completed review must satisfy the TR/TC enrichment rule; do not claim it complete while enrichment remains pending.
5. Reuse the established native inline-HTML publishing path when available, with fresh backups, concurrency guards and readback checks. For a user-specified new page, regenerate there and leave the previous page unchanged. Do not repeatedly rewrite working render/publish scripts or run full HSD RCA for a status rollup.

### Native publication and Word fallback

#### Compact page-width layout -- mandatory for Security tables

Fit the complete review within the visible OneNote page content area at the user's normal zoom. Apply the same width limit to **every** Priority, Component, Age, pivot and detail table, and to its enclosing native outline; HTML-only resizing is not a fix.

- Use a conservative default total width of **660 native points** (880 CSS pixels), reducing it further when the measured content viewport requires it. Measure the actual OneNote content area and account for Windows DPI scaling, page margins and navigation panes; do not assume the full desktop width is available.
- Set explicit locked native column widths and a bounded outline width. Account for OneNote's added cell spacing: the observed native layout adds about **6 points per column** beyond the column-width sum. A 660-point seven-column table therefore has an illustrative 618-point content-width budget; allocate the removed action column's space mainly to `forum_notes`. Measure actual readback rather than assuming this overhead is universal. Apply the same width limit to summaries and pivots, but do not stretch compact numeric pivots to fill it. Never reuse the old 1,450-point detail table or 1,600-point outline.
- Keep all required columns, full notes, actions, timestamps and hyperlink targets. Let rows grow vertically and wrap long text; use concise clickable labels such as the HSD ID or Jira key rather than displaying a full long URL. Do not truncate evidence, remove columns, shrink the normal body font below 9 pt, or zoom OneNote out to disguise overflow.
- Before publishing, verify whole-document and whole-table width at a realistic viewport; a 2,200-pixel screenshot or a cell-only overflow check is insufficient. After publishing, read back native outline/column widths and check their sums again, render the actual readback, and inspect the OneNote page at normal zoom. If OneNote expands a column, adjust and verify the native layout instead of asking the user to drag each column manually.
- Keep these compact-layout defaults Security-specific unless the user separately requests the same change for RAS.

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

For Priority/Component/Age summary-to-detail links, use the same RAS native verification:
- every active displayed issue has exactly one destination row in `Newly raised` or `Backlog`/`Legacy`;
- every summary occurrence contains exactly one `Debug table` hyperlink;
- the three summary links for one issue are byte-identical canonical links returned by `GetHyperlinkToObject` for that issue's actual detail title-paragraph object;
- different issues have different canonical `object-id`/anchor destinations; verify a full one-to-one mapping between active issue IDs and destination hyperlinks;
- no link points to the source/previous-review page, only the page top, the wrong issue, or a stale object ID;
- OneNote may serialize a returned canonical `onenote:https://.../Issues.one#...` link as the equivalent `onenote:#...&base-path=https://.../Issues.one`. Normalize only this observed path representation for request/readback comparison; verify the same page GUID, object GUID and anchor, and require the three stored summary links for each issue to be byte-identical to one another.
- Every detail ID cell has exactly one `back` link targeting the actual destination's Component summary heading; verify its canonical page GUID and object anchor. Regenerate canonical forward/back destinations if native objects or the target page change.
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
