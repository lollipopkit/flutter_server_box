You are a focused subagent reviewer for a single holistic investigation batch.

Repository root: /Users/lk/proj/flutter_server_box
Blind packet: /Users/lk/proj/flutter_server_box/.desloppify/review_packet_blind.json
Batch index: 17
Batch name: design_coherence
Batch rationale: design_coherence review

REVIEWER PERSONA: Pragmatist
Attention bias: Simplicity over cleverness and unnecessary ceremony
Key question: Would a new team member understand this in 30 seconds?

The persona biases where you spend attention, not the scoring rules. Apply the same evidence and confidence thresholds as every other batch.
DIMENSION TO EVALUATE:

## design_coherence
Are structural design decisions sound — functions focused, abstractions earned, patterns consistent?
Look for:
- Functions doing too many things — multiple distinct responsibilities in one body
- Parameter lists that should be config/context objects — many related params passed together
- Files accumulating issues across many dimensions — likely mixing unrelated concerns
- Deep nesting that could be flattened with early returns or extraction
- Repeated structural patterns that should be data-driven
Skip:
- Functions that are long but have a single coherent responsibility
- Parameter lists where grouping would obscure meaning — do NOT recommend config/context objects or dependency injection wrappers just to reduce parameter count; only group when the grouping has independent semantic meaning
- Files that are large because their domain is genuinely complex, not because they mix concerns
- Nesting that is inherent to the problem (e.g., recursive tree processing)
- Do NOT recommend extracting callable parameters or injecting dependencies for 'testability' — direct function calls are simpler and preferred unless there is a concrete decoupling need

YOUR TASK: Read the code for this batch's dimension. Judge how well the codebase serves a developer from that perspective. The dimension rubric above defines what good looks like. Cite specific observations that explain your judgment.

Mechanical scan evidence — navigation aid, not scoring evidence:
The blind packet contains `holistic_context.scan_evidence` with aggregated signals from all mechanical detectors — including complexity hotspots, error hotspots, signal density index, boundary violations, and systemic patterns. Use these as starting points for where to look beyond the seed files.

Mechanical concern signals — investigate and adjudicate:
Overview (155 signals):
  design_concern: 65 — lib/core/pve/console.dart, lib/core/pve/termproxy.dart, ...
  duplication_design: 61 — lib/app.dart, lib/core/service/theme_host.dart, ...
  mixed_responsibilities: 27 — lib/data/provider/virt/libvirt/hardware.dart, lib/intro.dart, ...
  systemic_pattern: 2 — lib/core/chan.dart, lib/data/model/app/float_shell_config.dart

For each concern, read the source code and report your verdict in issues[]:
  - Confirm → full issue object with concern_verdict: "confirmed"
  - Dismiss → minimal object: {concern_verdict: "dismissed", concern_fingerprint: "<hash>"}
    (only these 2 fields required — add optional reasoning/concern_type/concern_file)
  - Unsure → skip it (will be re-evaluated next review)

  - [design_concern] lib/core/pve/console.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'close' has 6 different signatures across 74 files
    fingerprint: 42eca0ac52964d94
  - [design_concern] lib/core/pve/termproxy.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'execute' has 5 different signatures across 7 files
    fingerprint: 0839f68cd98fd8a6
  - [design_concern] lib/core/service/diagnostics_upload.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'sub' has 3 different signatures across 3 files
    fingerprint: 0d197995b869f4e4
  - [design_concern] lib/core/service/geo_data.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 556 lines
    fingerprint: a702b62b19e644fd
  - [design_concern] lib/core/service/program_status_alerts.dart
    summary: Design signals from signature, single_use
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, single_use
    evidence: [single_use] Single-use (224 LOC): only imported by lib/view/page/ssh/page/page.dart
    fingerprint: 65ee7b43b95de377
  - [design_concern] lib/core/service/watch_sync.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'push' has 2 different signatures across 3 files
    fingerprint: 39e3f751418c7937
  - [design_concern] lib/core/ssh/config.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 581 lines
    fingerprint: 6be921668361f75c
  - [design_concern] lib/core/ssh/exec.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 583 lines
    fingerprint: 3615caaa856e964a
  - [design_concern] lib/core/utils/server_share.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 504 lines
    fingerprint: 31feaede0f5dfa04
  - [design_concern] lib/data/model/app/bak/backup2.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 511 lines
    fingerprint: 2512c7de2d94421a
  - [design_concern] lib/data/model/app/bak/backup_restore.dart
    summary: Design signals from orphaned, structural
    question: Is this file truly dead, or is it used via a non-import mechanism (dynamic import, CLI entry point, plugin)?
    evidence: Flagged by: orphaned, structural
    evidence: File size: 726 lines
    fingerprint: e5825a5d1a9ef565
  - [design_concern] lib/data/model/file/backend/scp.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 525 lines
    fingerprint: 3b0734cc7fa970cf
  - [design_concern] lib/data/model/file/backend/scp_protocol.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 565 lines
    fingerprint: 257188a598fda1e7
  - [design_concern] lib/data/model/file/transfer_worker.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 873 lines
    fingerprint: f6e25590846c4a82
  - [design_concern] lib/data/model/server/status/server_status_update_req.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 564 lines
    fingerprint: 3bbdf9a6b73aca51
  - [design_concern] lib/data/model/virt/virt.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 559 lines
    fingerprint: c42f7639ea6902dc
  - [design_concern] lib/data/model/virt/virt_create.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 764 lines
    fingerprint: b7b44bfb09875df6
  - [design_concern] lib/data/model/virt/virt_resources.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 796 lines
    fingerprint: bc96e4a8db9ae584
  - [design_concern] lib/data/model/workspace/workspace.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 576 lines
    fingerprint: 9a7092a085f2299f
  - [design_concern] lib/data/provider/ai/agent_scope.dart
    summary: Design signals from cycles, signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: cycles, signature
    evidence: [signature] 'select' has 5 different signatures across 6 files
    fingerprint: 4d014a73fd4e9ac9
  - [design_concern] lib/data/provider/container.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 900 lines
    fingerprint: 78560f023f94fac8
  - [design_concern] lib/data/provider/port_forward_provider.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 589 lines
    fingerprint: e4ccf599a9434c00
  - [design_concern] lib/data/provider/remote_desktop.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 1047 lines
    fingerprint: 24c11fcd7c2c06eb
  - [design_concern] lib/data/provider/server/all.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 580 lines
    fingerprint: 0d7ed4390687f7e8
  - [design_concern] lib/data/provider/server/single.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 1870 lines
    fingerprint: 098394102d90d6c9
  - [design_concern] lib/data/provider/virt/libvirt/clone.dart
    summary: Design signals from orphaned, signature
    question: Is this file truly dead, or is it used via a non-import mechanism (dynamic import, CLI entry point, plugin)?
    evidence: Flagged by: orphaned, signature
    evidence: [orphaned] Orphaned file (111 LOC): zero importers, not an entry point
    fingerprint: a7b01a97fd3aaddb
  - [design_concern] lib/data/provider/virt/libvirt/create.dart
    summary: Design signals from orphaned, signature
    question: Is this file truly dead, or is it used via a non-import mechanism (dynamic import, CLI entry point, plugin)?
    evidence: Flagged by: orphaned, signature
    evidence: [orphaned] Orphaned file (147 LOC): zero importers, not an entry point
    fingerprint: e05ded2ed8931e6f
  - [design_concern] lib/data/provider/virt/libvirt/snapshots.dart
    summary: Design signals from orphaned, signature
    question: Is this file truly dead, or is it used via a non-import mechanism (dynamic import, CLI entry point, plugin)?
    evidence: Flagged by: orphaned, signature
    evidence: [orphaned] Orphaned file (216 LOC): zero importers, not an entry point
    fingerprint: f53bb0b060939e03
  - [design_concern] lib/data/provider/virt/pve_backend.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 1002 lines
    fingerprint: 125fb2a24879afa3
  - [design_concern] lib/data/provider/virt/virt.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 1490 lines
    fingerprint: 4bedca0ce2a2fe7a
  (+125 more — use `desloppify show <detector> --no-budget` to explore)

RELEVANT FINDINGS — explore with CLI:
These detectors found patterns related to this dimension. Explore the findings,
then read the actual source code.

  desloppify show boilerplate_duplication --no-budget      # 51 findings
  desloppify show cycles --no-budget      # 2 findings
  desloppify show dupes --no-budget      # 92 findings
  desloppify show orphaned --no-budget      # 40 findings
  desloppify show signature --no-budget      # 86 findings
  desloppify show single_use --no-budget      # 2 findings
  desloppify show structural --no-budget      # 105 findings

Report actionable issues in issues[]. Use concern_verdict and concern_fingerprint
for findings you want to confirm or dismiss.

Phase 1 — Observe:
1. Read the blind packet's `system_prompt` — scoring rules and calibration.
2. Study the dimension rubric (description, look_for, skip).
3. Review the existing characteristics list — which are settled? Which are positive? What needs updating?
4. Explore the codebase freely. Use scan evidence, historical issues, and mechanical findings as navigation aids.
5. Adjudicate mechanical concern signals (confirm/dismiss with fingerprint).
6. Augment the characteristics list via context_updates: positive patterns (positive: true), neutral characteristics, design insights.
7. Collect defects for issues[].
8. Respect scope controls: exclude files/directories marked by `exclude`, `suppress`, or non-production zone overrides.
9. Output a Phase 1 summary: list ALL characteristics for this dimension (existing + new, mark [+] for positive) and all defects collected. This is your consolidated reference for Phase 2.

Phase 2 — Judge (after Phase 1 is complete):
10. Keep issues and scoring scoped to this batch's dimension.
11. Return 0-10 issues for this batch (empty array allowed).
12. For design_coherence, use evidence from `holistic_context.scan_evidence.signal_density` — files where multiple mechanical detectors fired. Investigate what design change would address multiple signals simultaneously. Check `scan_evidence.complexity_hotspots` for files with high responsibility cluster counts.
13. Workflow integrity checks: when reviewing orchestration/queue/review flows,
14. xplicitly look for loop-prone patterns and blind spots:
15. - repeated stale/reopen churn without clear exit criteria or gating,
16. - packet/batch data being generated but dropped before prompt execution,
17. - ranking/triage logic that can starve target-improving work,
18. - reruns happening before existing open review work is drained.
19. If found, propose concrete guardrails and where to implement them.
20. Complete `dimension_judgment`: write dimension_character (synthesizing characteristics and defects) then score_rationale. Set the score LAST.
21. Output context_updates with your Phase 1 observations. Use `add` with a clear header (5-10 words) and description (1-3 sentences focused on WHY, not WHAT). Positive patterns get `positive: true`. New insights can be `settled: true` when confident. Use `settle` to promote existing unsettled insights. Use `remove` for insights no longer true. Omit context_updates if no changes.
22. Do not edit repository files.
23. Return ONLY valid JSON, no markdown fences.

Scope enums:
- impact_scope: "local" | "module" | "subsystem" | "codebase"
- fix_scope: "single_edit" | "multi_file_refactor" | "architectural_change"

Output schema:
{
  "batch": "design_coherence",
  "batch_index": 17,
  "assessments": {"<dimension>": <0-100 with one decimal place>},
  "dimension_notes": {
    "<dimension>": {
      "evidence": ["specific code observations"],
      "impact_scope": "local|module|subsystem|codebase",
      "fix_scope": "single_edit|multi_file_refactor|architectural_change",
      "confidence": "high|medium|low",
      "issues_preventing_higher_score": "required when score >85.0",
      "sub_axes": {"abstraction_leverage": 0-100, "indirection_cost": 0-100, "interface_honesty": 0-100, "delegation_density": 0-100, "definition_directness": 0-100, "type_discipline": 0-100}  // required for abstraction_fitness when evidence supports it; all one decimal place
    }
  },
  "dimension_judgment": {
    "<dimension>": {
      "dimension_character": "2-3 sentences characterizing the overall nature of this dimension, synthesizing both positive characteristics and defects",
      "score_rationale": "2-3 sentences explaining the score, referencing global anchors"
    }  // required for every assessed dimension; do not omit
  },
  "issues": [{
    "dimension": "<dimension>",
    "identifier": "short_id",
    "summary": "one-line defect summary",
    "related_files": ["relative/path.py"],
    "evidence": ["specific code observation"],
    "suggestion": "concrete fix recommendation",
    "confidence": "high|medium|low",
    "impact_scope": "local|module|subsystem|codebase",
    "fix_scope": "single_edit|multi_file_refactor|architectural_change",
    "root_cause_cluster": "optional_cluster_name_when_supported_by_history",
    "concern_verdict": "confirmed|dismissed  // for concern signals only",
    "concern_fingerprint": "abc123  // required when dismissed; copy from signal fingerprint",
    "reasoning": "why dismissed  // optional, for dismissed only"
  }],
  "retrospective": {
    "root_causes": ["optional: concise root-cause hypotheses"],
    "likely_symptoms": ["optional: identifiers that look symptom-level"],
    "possible_false_positives": ["optional: prior concept keys likely mis-scoped"]
  },
  "context_updates": {
    "<dimension>": {
      "add": [{"header": "short label", "description": "why this is the way it is", "settled": true|false, "positive": true|false}],
      "remove": ["header of insight to remove"],
      "settle": ["header of insight to mark as settled"],
      "unsettle": ["header of insight to unsettle"]
    }  // omit context_updates entirely if no changes
  }
}

// context_updates example:
{
  "naming_quality": {
    "add": [
      {
        "header": "Short utility names in base/file_paths.py",
        "description": "rel(), loc() are deliberately terse \u2014 high-frequency helpers where brevity aids readability at call sites. Full names would add noise without improving clarity.",
        "settled": true,
        "positive": true
      }
    ],
    "settle": [
      "Snake case convention"
    ]
  }
}
