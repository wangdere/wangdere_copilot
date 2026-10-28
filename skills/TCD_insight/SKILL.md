---
name: TCD_insight
description: >
  Produce deep, learning-oriented insight reports for Intel HSDES/Phoenix TPF,
  TCD, and TC content. Use this skill whenever the user asks to understand,
  study, explain, review, improve, or generate a report for a TPF/TCD/TC,
  especially Security/TXT/Boot Guard/TPM/TDX/attestation validation content.
  Trigger even if the user only provides an HSDES article ID, an existing HTML
  report path, or says a report is confusing and should teach what the TCD
  really validates.
---

# TCD Insight

This skill turns Intel validation planning content into a learning report. The
goal is not only to say whether a test is feasible, but to teach what feature
flow is under test, who initiates it, which components participate, what scripts
or code are used, what evidence proves pass/fail, and where adjacent features
stop.

Use the approved golden report
`C:\Users\wangdere\OneDrive - Intel Corporation\Spec_TechDoc\AI_Writing\TCD_Insight\TCD_insight_txt_lt_reg_cache_15019620754_v1.html`
as the primary style and completeness reference. It is the template to emulate:
compact but complete sectioned HTML, source-linked technical claims, teacher-mode
terminology, an architecture/validation diagram, a validator-executable
step-by-step plan, code snippets tied to call relationships, explicit mismatch
risks, and an appended Q&A section. Do not use a shorter report as the pattern
when generating new TCD insight deliverables.

## What this skill must produce

For each TPF/TCD/TC or existing report, produce a report or analysis that lets
the user answer:

- what feature and exact sub-flow are tested;
- who initiates the flow and who consumes the result;
- which IP, firmware, BIOS/ACM, CPU/microcode, TPM, OS/VMM, tool, script, and
  validation component participates;
- what the end-to-end control/data/message flow is, with a component-to-component
  sequence-style diagram;
- what uncommon terminology means, in teacher mode;
- what system, DIMM, CXL device, IO card, TPM, BIOS knob, IFWI/FIT, OS, tool,
  reset, and logging configuration is required;
- whether the TCD needs special hardware configuration beyond a normal platform,
  such as DIMM population/topology, CXL cards/devices, PCIe cards, multi-socket
  topology, TPM/provisioning state, debug card/probe, straps/jumpers, PFR state,
  IFWI image variant, or power/reset wiring;
- which step uses which script/command/code snippet and what evidence it
  produces;
- how code snippets relate to the flow, including caller/callee/context;
- which nearby features are tightly coupled and where their boundaries are;
- what gaps, risks, assumptions, or missing scripts still need owner follow-up.

## Evidence order

Follow this order so the report stays grounded and avoids plausible but wrong
security-flow diagrams:

1. **HSDES graph first.** Fetch/read TP/TPF/TCD/TC, parent-child links, related
   links, comments, and authored URLs. Preserve article status/reason but still
   analyze rejected content when the user wants to learn from it.
2. **Exact TCD/TC wording controls the flow.** Use the title, objective, flow,
   command line, and pass/fail text to decide the tested sub-flow. Do not infer
   a different flow from the folder name. Example: a TCD under TXT that says
   `GETSEC[ENTERACCS] by launching BIOS ACM` is an ENTERACCS/BIOS ACM test, not
   a SENTER/SINIT/MLE test.
3. **Scripts and code next.** Locate validation scripts and source snippets
   mentioned by HSDES or nearby tests. For PythonSV, BIOS, and firmware code,
   search GitHub source first and cite GitHub line links. Use local paths only
   when GitHub cannot be reached, the repository/path is unavailable, or the
   user is asking about local-only/uncommitted behavior; state that fallback
   reason explicitly. Explain caller, callee, arguments, side effects, and
   evidence produced.
4. **Flow diagram after evidence.** Draw the diagram only after identifying the
   tested leaf/sub-flow. The diagram must be a message-flow diagram that shows
   messages/transactions moving between concrete components over time, not a
   vague architecture block diagram. Show adjacent flows as dashed "not this
   TCD" branches when they are easy to confuse.
5. **HAS/wiki/public docs.** Use HAS/PAS/wiki/public Intel docs for architecture
   meaning, requirements, and terminology. Every source must be linked.
6. **Local docs.** Search `C:\Users\wangdere\OneDrive - Intel Corporation\Spec_TechDoc\Sec`
   for security/TXT/BTG/TPM/TDX/attestation topics.

## Output location

For generated TCD insight deliverables, choose the output directory in this
order:

1. `C:\Users\wangdere\OneDrive - Intel Corporation\Spec_TechDoc\AI_Writing\TCD_Insight`
2. `C:\work`
3. If neither directory exists or is writable, choose a suitable working
   directory and state why the preferred locations were unavailable.

Create the preferred `TCD_Insight` directory if its parent exists and creation
is allowed. Version filenames with `_v1`, `_v2`, etc. Do not overwrite unless
explicitly asked.

## Report structure

If the user gives an explicit output path, use that path instead of the default
location order.

Use this structure for every generated TCD insight report. All 14 sections are
expected unless the user explicitly asks for a narrow review instead of a report.
If evidence is missing for a section, keep the section and write the missing
evidence / searches attempted / owner follow-up in the section; do not omit or
compress it away.

1. **Executive learning summary** — one-paragraph answer to "what is this
   testing and why does it matter?"
2. **HSDES graph and scope** — TP/TPF/TCD/TC tree, related links, status, and
   authored source URLs.
3. **Feature / flow under test** — name the feature and exact sub-flow.
4. **End-to-end flow diagram** — component-to-component message-flow diagram
   first, then explanation and boundary warnings.
5. **Components involved** — IP/FW/BIOS/ACM/OS/tool/component table.
6. **Terminology teacher mode** — teach uncommon terms with intuitive
   definition, background, 内涵/intrinsic mechanism, 外延/scope, SoC/platform
   placement, in-this-TCD usage, boundaries, pitfalls, and source links.
7. **Configuration prerequisites** — platform, DIMM, CXL device, IO card, TPM,
   BIOS knob, IFWI/FIT, OS, tool, reset, and logging requirements.
8. **Step-by-step validation plan** — each step, script/tool, command/code
   snippet, expected result, observation/log, and source link.
9. **Code context and call relationship** — relevant code snippets with line
   numbers, caller/callee/context, and what each line contributes to validation.
10. **Closely-related features and flows** — explain dependencies and boundaries
    such as TXT vs BtG vs TPM vs SINIT vs BIOS ACM.
11. **Gaps / risk / questions** — state missing source, unavailable scripts, or
    assumptions plainly.
12. **Sources** — clickable links only; include HSDES, docs, wiki, local path
    references, and code paths.
13. **Special hardware configuration needed** — place this section immediately
    before Q&A. Summarize what unusual lab hardware or setup is required for
    this TCD, and what is explicitly not required. Include a compact table with:
    item, required/not required/unknown, exact configuration, why it matters,
    evidence source, and owner follow-up. Cover at least these categories when
    relevant: DIMM population/topology, CXL cards/devices, PCIe/IO cards, socket
    count and legacy-socket role, TPM/discrete TPM/provisioning state, debug
    probe/TAP/ITP, BMC/PFR state, IFWI/FIT image variant, BIOS straps/jumpers,
    power/reset/pwrgood wiring, OS media, and external fixtures. Do not bury this
    inside Section 7: Section 7 is the full prerequisite list; Section 13 is the
    lab-planning answer to "do I need any special HW, like DIMM or CXL?" If the
    TCD does not need special hardware, state "No special hardware beyond the
    baseline platform was found" and cite the searches/HSDES fields checked.
14. **Q&A after reading** — append reader questions without rewriting stable
    earlier sections unless a correction is required.

### Golden report completeness standard

The golden example `TCD_insight_txt_lt_reg_cache_15019620754_v1.html` is the
quality bar. A new report should feel like the same artifact family, not a
summary. In particular:

- Begin with a one-line learning summary card before section 1.
- Section 2 must show the HSDES graph as a table with Level, ID/link, title,
  status/owner, and role.
- Section 3 must answer feature area, exact sub-flow, initiator, pass
  condition, and "not this TCD" boundaries as a source-linked table.
- Section 4 must include a real component-to-component message-flow diagram
  (prefer SVG) plus a nearby boundary-correction callout when adjacent flows are
  easy to confuse.
- Section 5 must enumerate participating components and explain each
  component's validation role and evidence source.
- Section 6 must use teacher-mode term blocks; definitions alone are not
  enough. Include intuitive definition, background, 内涵/intrinsic mechanism,
  外延/scope, SoC/platform placement, in-this-TCD example, adjacent-boundary
  warning, pitfall, and source. Never write filler such as "`X` is a security
  term needed to understand this TCD."
- Section 7 must list configuration prerequisites in a table with source links.
- Section 8 is core deliverable, not filler. It must be an executable
  validation plan: each row needs step objective, actor/tool, expected result,
  evidence to save, and source. Add commands/scripts/registers/log names when
  available. The user relies on this section to run or review validation.
- Section 9 is even more important. It must connect code to validation, not
  merely cite files. Include subsections like the golden example:
  - `9.1 Test intent embedded in code`
  - `9.2 Stimulus / setup code`
  - `9.3 Evidence collector / checker`
  - `9.4 Important script-version or implementation mismatch`
  Use real snippets or line-linked summaries, caller/callee relationships,
  inputs, side effects, and pass/fail contribution. If code cannot be found,
  state the exact searches attempted and the missing owner/action.
- Section 10 must explain closely related features/flows and boundaries.
- Section 11 must include a gaps/risk/questions table with recommended action.
- Section 12 must include every source used as clickable links.
- Section 13 must be a dedicated special-hardware section, before Q&A, that
  quickly tells a validator whether this TCD needs special lab hardware such as
  DIMMs, CXL devices, PCIe/IO cards, TPM, multi-socket topology, debug probes,
  PFR state, or power/reset/pwrgood fixtures. Use source-linked required /
  not-required / unknown rows, not prose only.
- Section 14 must answer reader Q&A, including any user-specified question, in
  teacher mode with links.

For code-heavy validation reports, prioritize Section 8 and Section 9 quality
over extra prose elsewhere. A report that lacks a real validation plan or code
context/call relationship is incomplete even if the Q&A is good.

## End-to-end flow diagram style requirement

The required diagram style is a **sequence-style message-flow diagram**, like a
swimlane interaction diagram. It must explain how a message, command, policy,
register transaction, interrupt, reset signal, measurement, quote, TPM extend,
DMA request, mailbox command, or validation observation moves between concrete
components.

Do **not** satisfy Section 4 with only a static architecture diagram, component
inventory, tree, mind map, or project dependency graph. Those can be useful
elsewhere, but the main Section 4 diagram must show runtime or validation-time
message movement.

Minimum requirements for the Section 4 diagram:

- Use horizontal or vertical **component lanes** such as `BIOS / MCHECK`,
  `CPU / microcode`, `ACM`, `TPM`, `TDX Module`, `Ubox / NCU`, `IOMMU`,
  `OS / VMM / service VM`, `BMC`, `PythonSV / validation tool`, or the exact
  components evidenced by the TCD.
- Draw numbered arrows between lanes for each important message or transaction.
  Each arrow label must include the action and object, for example
  `1. Boot: program policy`, `2. Update per-die VCR`, `3. Read/write MMIO`,
  `4. Deny access`, `5. Extend PCR`, `6. Save pass/fail log`.
- Show direction. If the response/error travels back to the requester, draw a
  return arrow instead of hiding it in prose.
- Include evidence/output contract near the diagram: what log, register dump,
  trace, measurement, PCR/event log, postcode, reset observation, or script
  output proves the flow happened.
- If the diagram is a required/proposed flow rather than an observed execution
  trace, state that explicitly in the title or subtitle.
- Add dashed or visually distinct arrows/boxes for adjacent but out-of-scope
  branches, labeled `not this TCD`, when those flows are easy to confuse.
- Keep text legible in local HTML: prefer inline SVG with readable lane headers,
  dashed lifelines, solid blue message arrows, and a light evidence/output box
  at the bottom. Use ASCII only as a fallback when SVG is impossible.

The visual target is the user's preferred format: component boxes across the
top, dashed lifelines, numbered message arrows moving left-to-right or
right-to-left between components, and an `Evidence / output contract` box at the
bottom. The important point is not the exact colors; it is the message-level
flow across components.

## Flow-boundary rules

This is the most important lesson from the approved GETSEC[ENTERACCS] report.

- Do not let folder names override command-level evidence. "TXT" is a feature
  area; `GETSEC[SENTER]`, `GETSEC[ENTERACCS]`, `SEXIT`, TPM provisioning, and
  Boot Guard are different sub-flows.
- Identify the actor/initiator. Examples: UEFI shell command, PythonSV script,
  OS/VMM/MLE launch environment, BIOS, CPU microcode, ACM, or TPM.
- Distinguish **tested flow** from **adjacent flow** in diagrams:
  - `GETSEC[ENTERACCS] -fn SCH` → CPU/microcode authenticates and runs a BIOS /
    Startup ACM function such as SCHECK. It does not prove MLE launch.
  - `GETSEC[SENTER]` → launch environment loads SINIT ACM + MLE, then SINIT ACM
    authenticates/launches MLE and extends measurements.
  - Boot Guard / BtG → reset-time Startup ACM verifies/measures BIOS IBB
    according to KM/BPM/profile policy.
- If a diagram might be misunderstood, add an explicit correction box:
  "This branch is adjacent but NOT this TCD."
- If the user's review finds a conceptual boundary issue, update the diagram and
  add the correction close to the diagram, not only in a later appendix.

## Terminology teacher mode

For every uncommon term that affects understanding, use a compact teacher block
that actually teaches the concept. Do **not** generate placeholder sentences
such as "`TPM2_PCR_Read` is a security term needed to understand this TCD" or
"the exact mechanism is exercised by the commands in this report." Those
sentences are not useful because they do not explain the concept.

Each concept block must include:

- **Intuitive definition:** one concrete sentence explaining what the concept is
  in plain language.
- **Background / why it exists:** the platform or security problem it solves.
- **内涵 (intrinsic meaning):** the core mechanism, state, data structure,
  command, register, firmware action, or trust rule that makes the concept what
  it is. Be specific. For example, `TPM2_PCR_Read` means a TPM 2.0 command that
  returns selected PCR digest values from selected active PCR banks; it is not a
  generic "security term."
- **外延 (scope / extension):** what cases, variants, banks, components, modes,
  or neighboring flows are included under this concept, and what is outside it.
- **SoC / platform placement:** where this concept lives in the real platform
  flow: CPU/microcode, BIOS/UEFI, ACM/SINIT, TPM, SPI/IFWI/FIT, Ubox/NCU, IOMMU,
  OS/VMM, BMC, PythonSV/DTAF, or validation tooling. Name the producer,
  consumer, and observable evidence when possible.
- **How it works in this TCD:** the exact command, script step, register, log,
  PCR/event, reset, policy update, or message-flow edge where it appears.
- **Boundary and adjacent concepts:** what it is not, and which nearby terms are
  easily confused with it.
- **Pitfall:** the most likely misunderstanding a validator would make.
- **Source:** nearby clickable HSDES, code, doc, or local-path evidence.

When explaining terms, prefer examples that tie the term to the Section 4
message-flow diagram and Section 8 validation steps. If a concept cannot be
explained with real platform placement and evidence, mark the gap explicitly
instead of filling it with generic prose.

Choose terms based on the audience. For security validation, usually consider:
GETSEC, ENTERACCS, SENTER, SEXIT, BIOS ACM, Startup ACM, SINIT ACM, MLE, DRTM,
S-CRTM, CBnT, BtG, TPM PCR, LCP, LT reset, TXT heap, DPR, KM, BPM, Boot Guard
profile, IFWI, FIT/FITm, PMON.

## Validation-step standard

Each validation step must answer:

| Field | Meaning |
|---|---|
| Step objective | What the step proves |
| Actor / initiator | Human, script, BIOS, CPU instruction, ACM, OS/VMM, etc. |
| Tool/script/code | Exact script, command, path, and snippet when available |
| Inputs/config | BIOS knob, FIT setting, TPM state, IFWI image, platform config |
| Expected behavior | Observable pass behavior |
| Failure signal | Error, reset, log, postcode, MSR/register, PCR/log change |
| Evidence to save | Serial log, PythonSV log, BIOS setup image, OS log, TPM event log |
| Source | HSDES/doc/wiki/code link |

If exact code is unavailable, do not fake it. Mark the script/code as missing,
show the searches attempted, propose the likely tool category, and explain what
evidence is needed.

## Existing-report analysis mode

When the input is an existing HTML report, analyze it instead of regenerating it.
Use this checklist:

1. **Coverage:** Does it contain the required 14 sections, or explain why not?
2. **Evidence grounding:** Are HSDES/code/doc claims clickable and close to the
   claim?
3. **Flow correctness:** Does the diagram match exact TCD/TC commands and avoid
   adjacent-flow substitution?
4. **Initiator clarity:** Does each flow say who starts it and who consumes the
   result?
5. **Teacher-mode quality:** Are terms explained with real learning value:
   intuitive definition, background, 内涵, 外延, SoC/platform placement,
   in-this-TCD usage, boundary, example, and pitfall? Flag generic filler such
   as "`X` is a security term needed to understand this TCD" as a defect.
6. **Validation usability:** Can a validator execute steps, know scripts/tools,
   collect logs, and recognize failure?
7. **Code-context quality:** Are snippets connected to call relationships and
   validation evidence, not pasted in isolation?
8. **Related-feature boundaries:** Are close features such as BtG/TXT/TPM/SINIT
   connected without being conflated?
9. **Gaps:** Are missing scripts/specs called out honestly with next evidence?
10. **Special hardware clarity:** Is there a dedicated pre-Q&A section that says
    whether special hardware is required, including DIMM/CXL/IO/socket/TPM/debug
    equipment when relevant, with source links and owner follow-up for unknowns?
11. **HTML health:** Validate links count, section count, tag balance, and no
    TODO/TBD/placeholder.

## Source rules

Every technical claim needs a source next to it or in the Sources section:

- HSDES: `https://hsdes.intel.com/appstore/article-one/#/<id>`
- Intel docs/HAS/wiki/public docs: full clickable URL
- Local files: `file:///C:/...` plus line range if text/code
- Code: exact path and line range

Do not say "not found" unless at least one search/read attempt was made. For
internal/public links that cannot be fetched live, record the access attempt and
use local copies only when they are present.
