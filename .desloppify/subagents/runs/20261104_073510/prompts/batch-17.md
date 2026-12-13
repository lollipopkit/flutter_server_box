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
Overview (162 signals):
  design_concern: 69 — .widget_preview/lib/src/dtd/dtd_services.dart, lib/core/chan.dart, ...
  duplication_design: 57 — lib/app.dart, lib/core/lkc_sync.dart, ...
  mixed_responsibilities: 36 — .widget_preview/lib/src/controls.dart, .widget_preview/lib/src/widget_preview_rendering.dart, ...

For each concern, read the source code and report your verdict in issues[]:
  - Confirm → full issue object with concern_verdict: "confirmed"
  - Dismiss → minimal object: {concern_verdict: "dismissed", concern_fingerprint: "<hash>"}
    (only these 2 fields required — add optional reasoning/concern_type/concern_file)
  - Unsure → skip it (will be re-evaluated next review)

  - [design_concern] .widget_preview/lib/src/dtd/dtd_services.dart
    summary: Design signals from orphaned, signature
    question: Is this file truly dead, or is it used via a non-import mechanism (dynamic import, CLI entry point, plugin)?
    evidence: Flagged by: orphaned, signature
    evidence: [orphaned] Orphaned file (130 LOC): zero importers, not an entry point
    fingerprint: 62c181687f1629bd
  - [design_concern] lib/core/chan.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 635 lines
    fingerprint: 6c7e8ddd62dda10b
  - [design_concern] lib/core/file_log_sync.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'read' has 8 different signatures across 10 files
    fingerprint: 8d100e2fd48d8c45
  - [design_concern] lib/core/lkc_log_sync.dart
    summary: Design signals from cycles, signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: cycles, signature
    evidence: [cycles] Import cycle (27 files): lib/core/lkc_log_sync.dart -> lib/core/lkc_sync.dart -> lib/core/llm/app_tools.dart -> lib/core/llm/scope.dart -> lib/core/llm/tools.dart -> +22
    fingerprint: 873de2d050caa3c3
  - [design_concern] lib/core/llm/app_tools.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 569 lines
    fingerprint: 2bcd38bc3425222e
  - [design_concern] lib/core/llm/scope.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'of' has 19 different signatures across 21 files
    fingerprint: bd6834884283e748
  - [design_concern] lib/core/llm/screen.dart
    summary: Design signals from cycles, signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: cycles, signature
    evidence: [cycles] Import cycle (39 files): lib/core/llm/screen.dart -> lib/view/page/agent/agent.dart -> lib/view/page/agent/history.dart -> lib/view/page/agent/view.dart -> lib/view/page/container/container.dart -> +34
    fingerprint: 9a05a57ca239d3ef
  - [design_concern] lib/core/service/diagnostics_upload.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'tag' has 3 different signatures across 3 files
    fingerprint: 0d197995b869f4e4
  - [design_concern] lib/core/service/geo_data.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 556 lines
    fingerprint: a702b62b19e644fd
  - [design_concern] lib/core/service/monitor_login_devices.dart
    summary: Design signals from cycles, signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: cycles, signature
    evidence: [cycles] Import cycle (3 files): lib/core/service/monitor_login_devices.dart -> lib/core/service/scoped_token.dart -> lib/data/provider/server/monitor_http.dart
    fingerprint: 387073b35374594a
  - [design_concern] lib/core/service/program_status_alerts.dart
    summary: Design signals from signature, single_use
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, single_use
    evidence: [single_use] Single-use (224 LOC): only imported by lib/view/page/ssh/page/page.dart
    fingerprint: 65ee7b43b95de377
  - [design_concern] lib/core/utils/monitor_backup_storage.dart
    summary: Design signals from signature
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature
    evidence: [signature] 'matches' has 6 different signatures across 7 files
    fingerprint: 0285c0cd62c4ed9a
  - [design_concern] lib/core/utils/scp_file_backend.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 540 lines
    fingerprint: d9063a279f32416d
  - [design_concern] lib/core/utils/scp_protocol.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 565 lines
    fingerprint: 0fc753a8c01c9a2a
  - [design_concern] lib/core/utils/server_share.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 507 lines
    fingerprint: 31feaede0f5dfa04
  - [design_concern] lib/core/utils/ssh_config.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 548 lines
    fingerprint: ad54ae1a1d001c6f
  - [design_concern] lib/core/utils/ssh_exec.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 641 lines
    fingerprint: 739663033ff06a5a
  - [design_concern] lib/data/model/app/bak/backup2.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 1219 lines
    fingerprint: 2512c7de2d94421a
  - [design_concern] lib/data/model/app/float_shell_config.dart
    summary: Design signals from orphaned, signature
    question: Is this file truly dead, or is it used via a non-import mechanism (dynamic import, CLI entry point, plugin)?
    evidence: Flagged by: orphaned, signature
    evidence: [orphaned] Orphaned file (160 LOC): zero importers, not an entry point
    fingerprint: 73cf30ba69d68f2f
  - [design_concern] lib/data/model/file/transfer_worker.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 872 lines
    fingerprint: f6e25590846c4a82
  - [design_concern] lib/data/model/server/monitor_metrics.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 504 lines
    fingerprint: 63943f72d4b175fc
  - [design_concern] lib/data/model/server/server_status_update_req.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 621 lines
    fingerprint: fdb734bb6884b851
  - [design_concern] lib/data/model/virt/virt_manage.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 658 lines
    fingerprint: 126f42b0714f912b
  - [design_concern] lib/data/model/virt/virt_resources.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 590 lines
    fingerprint: bc96e4a8db9ae584
  - [design_concern] lib/data/model/workspace/workspace.dart
    summary: Design signals from signature, structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: signature, structural
    evidence: File size: 576 lines
    fingerprint: 9a7092a085f2299f
  - [design_concern] lib/data/provider/ai/global_agent_tools.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 1704 lines
    fingerprint: 4609f4a76a1e7c28
  - [design_concern] lib/data/provider/container.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 896 lines
    fingerprint: 78560f023f94fac8
  - [design_concern] lib/data/provider/port_forward_provider.dart
    summary: Design signals from structural
    question: Review the flagged patterns — are they design problems that need addressing, or acceptable given the file's role?
    evidence: Flagged by: structural
    evidence: File size: 586 lines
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
  (+132 more — use `desloppify show <detector> --no-budget` to explore)

RELEVANT FINDINGS — explore with CLI:
These detectors found patterns related to this dimension. Explore the findings,
then read the actual source code.

  desloppify show boilerplate_duplication --no-budget      # 64 findings
  desloppify show cycles --no-budget      # 4 findings
  desloppify show dupes --no-budget      # 102 findings
  desloppify show orphaned --no-budget      # 40 findings
  desloppify show signature --no-budget      # 113 findings
  desloppify show single_use --no-budget      # 1 findings
  desloppify show structural --no-budget      # 110 findings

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
