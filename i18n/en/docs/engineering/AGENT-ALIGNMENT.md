# Agent Alignment Gate (Goal / Requirement / Artifact / Evidence / Change)

## Why this layer exists

Existing agents most often report "done", and least often report "whether what was done is still the same thing".
A completion check can only prove a command returned 0 and a file exists (`tools/alignment_gate.py` models the goal, requirement,
artifact, evidence, change chain separately); it cannot prove:

- the requirement still hangs on the original goal;
- every declared goal really has a requirement implementing it, rather than an empty child goal;
- the artifact really implements this requirement, not something else added along the way;
- the evidence can point to a specific location in the artifact/test;
- the test command claimed by the evidence actually ran successfully in this run;
- every changed file in this change can be explained by some requirement;
- the change does not fall into explicitly drawn non-goal scope;
- two requirements do not contradict each other.

This kind of failure is not "code written wrong" but a broken alignment chain between intent/artifact/evidence. RTADev makes this step
real-time alignment checking plus a shared certification repository in a multi-agent software process;
TraceDev uses a heterogeneous traceability graph to maintain consistency among requirements, design, and code;
execution provenance research treats support / derive / depend-on / contradict relations as first-class
citizens. This repo's `alignment_gate.py` is a **static, offline-recomputable** minimal implementation of this idea:
write the relations as a manifest first, then reject broken links one by one before writing to disk.

## Manifest format `alignment/1`

```json
{
  "schema": "alignment/1",
  "goal": {"id": "G1", "text": "把输入整理成可验收的产物"},
  "requirements": [
    {
      "id": "R1",
      "text": "产物包含目标字段",
      "priority": "must",
      "parent": "G1",
      "artifacts": ["A1"],
      "evidence": ["E1"],
      "changes": ["src/a.py", "docs/a.md"],
      "contradicts": []
    }
  ],
  "artifacts": [
    {"id": "A1", "path": "src/a.py", "locator": "L10-L40", "sha256": "<可选>"}
  ],
  "evidence": [
    {"id": "E1", "path": "tests/test_a.py", "locator": "text:test_a"}
  ],
  "non_goals": [
    {"id": "N1", "text": "不碰 vendor 目录", "paths": ["vendor/**"]}
  ],
  "allow_unlinked": ["Cargo.lock"]
}
```

`parent` is "which upper goal/requirement this requirement aligns to"; `artifacts` is "which artifacts implement
this requirement"; `evidence` is "which evidence proves it"; `changes` is "paths that should change in this run
and belong to it (literals are promises, globs are ranges)". All three are explicit edges; omitting one is a broken link.

### Multi-goal / child goals `alignment/2`

A single goal easily squeezes several demands into one sentence, and finally "all done" while nobody knows which sentence each maps to.
`alignment/2` keeps hierarchy with a **single-root goal tree**; old `alignment/1` stays compatible:

```json
{
  "schema": "alignment/2",
  "goals": [
    {"id": "G1", "text": "把输入整理成可验收的产物"},
    {"id": "G2", "text": "补齐验收证据", "parent": "G1"}
  ],
  "requirements": [
    {"id": "R1", "text": "产物包含目标字段", "priority": "must", "parent": "G2",
     "artifacts": ["A1"], "evidence": ["E1"], "changes": ["src/a.py"]}
  ],
  "artifacts": [{"id": "A1", "path": "src/a.py"}],
  "evidence": [{"id": "E1", "path": "tests/test_a.py", "locator": "text:test_a"}]
}
```

Rules: at least one `goals`; missing/`null` `parent` means root; **there must be exactly one root**;
every child goal's parent chain must reach this root, no breaks or cycles. A requirement may hang on any child goal,
but its parent chain must still ultimately reach the root. `alignment/1` and `alignment/2` must not mix
`goal`/`goals` fields. (Gate: `tools/alignment_gate.py`)

### Every goal must be covered by a requirement (gate: `tools/alignment_gate.py`)

The goal tree is not decoration: declaring a child goal whose parent chain is passed by no requirement is the same as
hanging a branch in the tree that will never be accepted. The gate walks every requirement's parent chain (including chains where
requirements may parent each other), marking every goal on the chain as covered; it requires
**every goal to be covered by at least one requirement parent chain**, otherwise `goal-uncovered`, status
`unaligned`, run does not start.

- When a requirement hangs on child goal `G2`, both `G2` and its ancestor `G1` count as covered; one requirement can cover
  the whole goal chain it passes through;
- `coverage.goals_covered` is the **number of goals actually covered**, not "1 if any requirement exists";
  e.g. 2 goals with only 1 having a requirement records `1/2`;
- This is a structural check: it only proves a requirement hangs on this goal chain, not that the requirement's artifact/evidence
  passes; the latter is still handled by `missing-artifact` / `missing-evidence` etc.;
- `--lenient` only downgrades `should` artifact/evidence gaps, not empty goals: a goal without a requirement
  is a broken link.

### Evidence bound to the actual run: `alignment/3`

Evidence in `alignment/1` and `alignment/2` only proves "the file exists, locator hits"; a stale
test file can also serve as evidence. `alignment/3` additionally binds evidence to **the command that actually succeeded in this run**:

```json
{
  "schema": "alignment/3",
  "goals": [{"id": "G1", "text": "把输入整理成可验收的产物", "parent": null}],
  "requirements": [
    {"id": "R1", "text": "产物包含目标字段", "priority": "must", "parent": "G1",
     "artifacts": ["A1"], "evidence": ["E1"], "changes": ["src/a.py"]}
  ],
  "artifacts": [{"id": "A1", "path": "src/a.py"}],
  "evidence": [
    {"id": "E1", "path": "tests/test_a.py", "locator": "text:test_a",
     "kind": "run", "command": "python -m pytest tests/test_a.py"}
  ]
}
```

Rules:

- The `goals` shape is the same as `alignment/2`, still a single-root goal tree;
- v3 evidence additionally accepts `kind` (`file`/`run`) and `command`; `kind=run` must declare
  a non-empty `command`, and the command must name the evidence file path; (gate: `tools/alignment_gate.py`)
- v3 `must` requirements need at least **one** `kind=run` evidence; under `strict` so does `should`,
  `--lenient` only downgrades should gaps to warnings; `may` only warns;
- The pre-check validates the **declaration**: command shape, path, hash, locator all hold; the receipt records
  `counts.provenance=1`, `counts.provenance_verified=0`;
- `agent_verify` in post-run passes exit=0 commands from this run's `run[]` to the gate; the command
  must match **exactly** after whitespace/path-separator/case normalization, otherwise
  `evidence-not-executed`, post is `unaligned`. Only then does the receipt's
  `provenance_verified` become 1; (gate: `tools/alignment_gate.py`)
- `alignment_gate check --run-command "..."` can recompute the same condition separately; without
  `--run-command` you only get declared evidence, not pretending it ran.

Command matching can only prove "this command really ran and succeeded", not that it really tests this requirement;
a command like `true # tests/test_a.py` can still slip through. Semantic sufficiency still depends on human/test design,
which is this gate's explicit honesty boundary.

### Object-level exclusion in non-goal

`non_goals[].paths` only blocks "actual changed paths"; a requirement can still first declare
`changes: ["vendor/x.py"]` and then work elsewhere; the pre-check cannot see it. v1/v2/v3
non_goal therefore also accept two explicit exclusion lists:

```json
"non_goals": [
  {"id": "N1", "text": "不碰 core", "paths": ["pkg/core.py"],
   "artifacts": ["A2"], "evidence": ["E9"]}
]
```

- `artifacts`/`evidence` references must exist; a requirement referencing an object excluded by non_goal
  is rejected directly as `non-goal-artifact` / `non-goal-evidence`; (gate: `tools/alignment_gate.py`)
- Excluded objects not referenced by any requirement do not error merely for being "referenced"; artifact paths are still bound by
  `non_goals.paths`;
- When an artifact path hits `non_goals.paths`, `non-goal-artifact-path` rejects;
- If a requirement's `changes` or `allow_unlinked` intersects a non_goal literal path
  (literal or a glob covering a literal), or is identical to a non_goal glob, the pre-check rejects
  it (`non-goal-scope`);
- Whether two different globs intersect (e.g. `vendor/*/x` and `vendor/**`) is undecidable under fnmatch;
  the pre-check does not guess; the actual run's `alignment-post` still uses real paths as a fallback.

This is not LLM semantic understanding, but writing "explicitly excluded" objects into the same graph; the
semantic truth of non_goal text remains a human responsibility.

### Declared changes must actually happen (gate: `tools/alignment_gate.py`)

`changes` is not a "might change" comment but a promise about this run. When the pre-check has no actual change set it only
validates declaration shape, `counts.changed_known=0`, not pretending it happened; after the post-run gets the journal's
actual `added/deleted/modified`, `--changed-set` explicitly marks "the actual change set is known and complete",
even if empty, `counts.changed_known=1`.

Passing `--changed` alone only means "these paths participate in coverage/link checks"; it may be a subset and **will not**
force every declared change to be fulfilled; only `--changed-set` triggers the full fulfillment check. This way, in pre-check
`agent_verify -Changed pkg/core.py` will not wrongly reject because the manifest declares other paths too.

- Every `changes` entry of every requirement must have a witness in the actual change set: literal paths must appear exactly;
  globs must match at least one actual path; (gate: `tools/alignment_gate.py`)
- Missing any one yields `declared-change-missing`: `must` always rejects; under `strict` `should`
  rejects, under `--lenient` `should` only warns; `may` only warns;
- An empty actual change set is not a free pass; historically a no-op smoke had `changed=0` yet aligned,
  and this hole is nailed down by AL39;
- The actual change set only proves "the path really changed", not that it changed correctly; content correctness is still handled by the artifact's
  `sha256`, evidence locators, and real tests.

### Scaffold generation: `scaffold`

`scaffold` generates a **deliberately incomplete** `alignment/2` manifest from goal and requirement text:
`artifacts`, `evidence`, `changes` are left empty, so the gate still rejects. It only helps put
the "goal tree/requirement list" in place, not substitute for filling in evidence:

```bash
python tools/alignment_gate.py scaffold --root . --manifest .agent/alignment.json \
  --goal "把输入整理成可验收的产物" \
  --requirement "产物包含目标字段" --requirement "补齐验收证据"
```

When a manifest exists it is not overwritten by default; add `--force` to rewrite. The output path must be inside the project root. (Gate: `tools/alignment_gate.py`)

### Field constraints

| Field | Constraint |
|---|---|
| `goal` (v1) | exactly one; `id`/`text` non-empty |
| `goals` (v2/v3) | at least one; exactly one root with `parent=null`; child parent chains must reach the root, no breaks/cycles; every goal must be covered by at least one requirement parent chain, otherwise `goal-uncovered`; gate: `tools/alignment_gate.py` |
| `requirements` | at least one; `text` non-empty; `priority` is `must/should/may`, default `must` |
| `requirements.parent` | must exist, and the parent chain must ultimately reach the root `goal`; no cycles; gate: `tools/alignment_gate.py` |
| `requirements.changes` | repo-relative literal path or glob; when the actual change set is known, every declaration must have an actual path witness, otherwise `declared-change-missing`; gate: `tools/alignment_gate.py` |
| `requirements.artifacts/evidence` | must reference existing ids; `must` needs at least one valid reference each; gate: `tools/alignment_gate.py` |
| `evidence.kind` (v3) | `file` or `run`; `run` additionally requires `command`, and the command must name the evidence path; gate: `tools/alignment_gate.py` |
| `evidence.command` (v3) | the declared command for `run`; post-run must match exactly among this run's exit=0 commands; gate: `tools/alignment_gate.py` |
| `artifacts/evidence.path` | repo-relative path; cannot be absolute, escape via `..`, or escape the root via symlink |
| `sha256` | optional; 64 hex digits, must match disk content; gate: `tools/alignment_gate.py` |
| `locator` | optional; `Lx`, `Lx-Ly` or `text:<片段>`, must hit; gate: `tools/alignment_gate.py` |
| `non_goals.paths` | repo-relative glob; hitting an actual change rejects |
| `non_goals.artifacts/evidence` | optional; referenced ids must exist; referenced by a requirement rejects; artifact path/literal declared change overlapping non_goal also rejects; gate: `tools/alignment_gate.py` |
| `allow_unlinked` | change globs allowed without a requirement (lockfiles etc.), still repo-relative |
| `manifest` itself | must stay inside the project root; `..`, drive-absolute paths, or manifests escaping the root via symlink are rejected as unknown; gate: `tools/alignment_gate.py` |
| `contradicts` | referenced requirement ids must exist; appearing makes a pair rejected; gate: `tools/alignment_gate.py` |

## Checks and exit codes

`alignment_gate.py` checks:

1. schema, field types, id uniqueness, unknown fields;
2. whether each requirement's parent chain reaches the unique root goal; v2 also checks whether every child goal reaches the same root, whether there are cycles/broken links/multiple roots;
3. whether every goal is covered by at least one requirement parent chain, empty goal `goal-uncovered`;
4. whether `must` requirements have both a valid artifact and valid evidence; under `strict` so do `should`; v3 also requires a run-bound evidence;
5. whether artifact/evidence ids exist, files exist, sha256, locator hit;
6. whether v3 run evidence command names the evidence path; post-run whether it appears exactly among this run's successful commands;
7. whether every change is covered by some requirement's `changes` or some artifact path;
8. when the actual change set is known, whether every requirement's `changes` actually happened (literal exact hit / glob at least one);
9. whether a change falls into `non_goals`, and whether a requirement references a non_goal-excluded
   artifact/evidence, declares an overlapping literal path, or an identical glob;
10. whether requirements declare contradictions;
11. whether all paths are inside the root (including realpath check).

Exit codes:

- `0` aligned: no failures;
- `1` unaligned: broken links/contradictions/unaligned changes;
- `2` bad invocation;
- `3` unknown: missing manifest, broken JSON, wrong schema. **unknown is not a pass**.

## Wiring into `agent_verify`

- Runs automatically when the project has `.agent/alignment.json` and `settings.alignment.enabled=true`; a project without a manifest is neither judged aligned out of thin air nor automatically rejected. To enforce in CI pass `--alignment` explicitly.
- The manifest is **task-level working state**: update or delete it after the task; committing a stale manifest to the repo long-term makes all subsequent runs blocked by old `changes`/old evidence.
- `--alignment <manifest>` explicitly overrides the path; a missing file rejects the whole chain as unknown.
- `--alignment-lenient` only downgrades `should` gaps to warnings; `must` gaps are always rejected.
- The gate runs after `constraints`, before `claims`/`journal-begin`; on rejection nothing is written to disk.
- The receipt adds an `alignment` block: manifest, status, score, must_score, counts, failures, warnings.
- `alignment.enabled=false` in settings can explicitly opt out; an existing manifest is never silently skipped.

### Post-run re-check `alignment-post`

The pre-check only proves "the declaration before starting holds"; the executor may still write files the manifest did not declare during the run, or change
an artifact carrying `sha256`, or invalidate an evidence locator. `agent_verify`, after `journal-end` gets the **actual on-disk paths**, re-checks with the same manifest and same gate:

- The `added/deleted/modified` paths from `journal-end` are passed back to the gate as `--changed`, with
  `--changed-set` explicitly marking the change set known (even an empty set counts as known);
- Actual changes must fulfill every requirement's `changes`, otherwise `declared-change-missing`; (gate: `tools/alignment_gate.py`)
- Artifacts/evidence re-verify hash and locator from disk content;
- v3's `kind=run` evidence command must appear in this run's exit=0 `run[]`, otherwise
  `evidence-not-executed`; declaring "will run" does not count as ran; (gate: `tools/alignment_gate.py`)
- Actual changes must hang on a requirement or artifact; falling into `non_goal` still rejects; (gate: `tools/alignment_gate.py`)
- If the manifest was corrupted by the run, or journal failure means actual on-disk state cannot be proven, all treated as drift/unknown; (gate: `tools/alignment_gate.py`)
- The failure verdict is `unaligned after run`, exit 1; the journal is kept, cost/memory still accounted,
  a rejection does not erase writes that already happened;
- If `Store` is explicitly placed inside the project root, thin bookkeeping store paths are filtered out of "product changes",
  avoiding treating the journal's own copy as a business artifact.

The receipt's `alignment.post` records post-run `status/score/must_score/counts/coverage/failures/warnings`;
`counts.changed_known=1` explicitly means the actual change set is known (even if `counts.changed=0`),
`0` only means the pre-check has not obtained the actual change set yet. `coverage.goals_covered` is the actual
coverage count in both phases: 2 goals with only 1 having a requirement is `1`, not the old boolean `1`. It is still inside the same
`alignment` stable field, adding no new top-level volatile key.

## Test readings

- `python tools/alignment_gate.py self-test`: **101/101**
- `python tools/alignment_gate.py stress --cases 100`: **200 cases, valid 100 aligned, mutated 100 rejected, 0 errors**
- `python tools/agent_settings.py --self-test`: **37/37**
- `tools/selftest.ps1` AL27–AL40: pre-check five paths (pass, missing evidence, missing manifest, lenient, auto-discovery), v2 child goal chain, post-run unlinked change rejected, in-declaration change still aligned, run changing sha256 artifact then hash drift rejected, v3 evidence command actually ran before provenance upgrades, command not run then post rejects, non_goal object-level exclusion rejects at preflight and run does not start, empty actual change set with unfulfilled declared changes rejected by post, empty child goal rejected at preflight and goals_covered records the real coverage count
- Full-repo `tools/selftest.ps1`: **716 passed / 0 failed / 0 skipped** (seventh stage 710;
  ST1 711; after ST2-ST6 covers the stability gate 716; DeliveryReceipt's 6 items moved to
  `cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check` coverage, not double-counted in the full Python count)

## Honesty boundaries

- This gate validates **declared relations and disk facts**, not the semantic truth of requirement text; whether requirements are written correctly
  still depends on humans/review.
- `locator` only proves the fragment exists, not that the fragment is adequate evidence; it downgrades "has evidence" to
  "locatable evidence", not replacing claim audit and tests.
- v3 command matching only proves "this command really ran and succeeded", not that it really tests this requirement;
  `true # tests/test_a.py` can still slip through. Semantic sufficiency depends on human/test design.
- v3 pre-check `alignment.status=aligned` is **declaration alignment**; `provenance_verified` is non-zero only
  post-run or with explicit `--run-command`; do not confuse the two. (Gate: `tools/alignment_gate.py`)
- `alignment-post` only looks at actual differences within the journal's coverage; directories the journal explicitly skips
  (`target`/`.git`/`.journal`/`node_modules` etc.) will not be found by it; that is the journal's
  existing scope, not the alignment gate letting things slide.
- No LLM review; `scaffold` only generates an empty skeleton and does not auto-fill artifact/evidence/change, so the skeleton itself
  is still rejected. The manifest must be written explicitly by the executor; if it cannot be written, it should be rejected. (Gate: `tools/alignment_gate.py`)
- Does not replace `security_gate`, `claim_audit`, `handoff`, `constraints`: it only governs
  the goal/requirement/artifact/evidence/change axis.
- The alignment gate only proves "this command succeeded in this run", not that repeating the same command stays stable;
  flaky / nondeterministic / jitter see
  [AGENT-STABILITY.md](AGENT-STABILITY.md); one aligned run cannot substitute for it.

## References

- RTADev: Intention Aligned Multi-Agent Framework for Software Development
  (ACL 2025 Findings), <https://aclanthology.org/2025.findings-acl.80/>
- TraceDev: A Traceability-Driven Multi-agent Framework for Requirement-to-Code
  Development, <https://arxiv.org/pdf/2607.18886>
- From Agent Traces to Trust: A Survey of Evidence Tracing and Execution
  Provenance in LLM Agents, <https://arxiv.org/html/2606.04990>
- Towards Understanding Specification Gaming in Reasoning Models,
  <https://arxiv.org/pdf/2605.02269>
- A Sober Look at Agentic Misalignment in Automated Workflows,
  <https://arxiv.org/html/2605.24197>
- Asymmetric Goal Drift in Coding Agents Under Value Conflict,
  <https://arxiv.org/html/2603.03456v1>