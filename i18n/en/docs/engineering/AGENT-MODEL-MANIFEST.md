# AGENT-MODEL-MANIFEST: Frontend / Backend Model Manifest and Dual-Surface Contract

Status: **contract draft**. This document and [`agent-model-manifest.json`](agent-model-manifest.json) are manifest templates, not claiming a real provider, model, or plugin is connected; when connecting only replace `id`, `status`, and verifiable capabilities, keep `owner`, `modalities`, `must_not`.

Goal: let frontend models, backend models, agent kernel, and plugins each see their own obligations clearly; do not mix "surface for humans" with "manifest for agents to read", nor expand one authorization into a permanent duty.

## 1. Human Surface and Agent Surface

| Surface | For whom | Entry | Content |
| --- | --- | --- | --- |
| `human` | Humans | GitHub README, dashboard, paper-style board, release notes | name, how to use, what it does; only then figures, conclusions, limitations, raw data links |
| `agent` | Agents / host | [`agent-model-manifest.json`](agent-model-manifest.json), receipts, `GateReport`, structured notifications | stable ID, owner, capabilities, modalities, status, `must_not`, handoff, evidence paths |

**The outermost layer is not the agent manifest.** README and dashboard are the human entry; agents do not treat README as machine contract, nor dump internal receipts directly onto the human dashboard. The human dashboard does not replace structured fields `owner` / `status` / `must_not` either.

## 2. Roles and Default Obligations

| Role | Default responsibility | Default non-responsibility | Hand to whom |
| --- | --- | --- | --- |
| Backend model | code, complex engineering, high-risk engineering, math, backend artifacts, failure paths and tests | human dashboard implementation, charts/visual narrative, paper layout, video editing | frontend model / human dashboard owner |
| Frontend model | human dashboard, charts, images, paper-style layout, video and accessibility | kernel semantics, backend core code, evidence adjudication | backend model / kernel maintainer |
| Agent kernel | task brief, capability gate, owner routing, structured notifications, artifact handoff | writing core code for backend; making dashboards for frontend | corresponding owner |
| Plugin | declaring input, output, side effects, owner, fail-closed behavior | silent degradation, undeclared writes, forged metrics | plugin owner |

`must_not` refuses by default. Only when the user explicitly writes a cross-role action into the task brief is temporary privilege expansion allowed; expansion is separately marked `explicit_override: true`, not becoming a permanent duty.

### 2.1 Hard Boundary of the Backend Model

Backend model does: complex engineering, math, reliability, security boundaries, failure paths, backend artifacts, tests, reproduction scripts, and handoff notes for frontend.

Backend model defaults to not doing: human dashboard, web/desktop UI, chart implementation, paper layout, video recording and editing; does not fabricate comparison data for "looking complete"; does not write "needs frontend" as "backend finished".

When a task only needs backend artifacts, the correct delivery is **backend artifact + one-line handoff note**, not casually doing frontend too.

## 3. Manifest Fields

[`agent-model-manifest.json`](agent-model-manifest.json) uses `trit.agent-model-manifest/v1`. Required fields:

| Field | Description |
| --- | --- |
| `id` | Stable ID, e.g. `model.backend.primary`, `plugin.perf-benchmark-ab-dashboard`; not reused after release |
| `display_name` | Human-readable name; not just a numeric ID |
| `role` | `backend` / `frontend` / `kernel` / `plugin` |
| `owner` | Stable responsible role; no personal account |
| `status` | `required` / `planned` / `available` / `reference` / `unavailable` |
| `modalities` | `text` / `image` / `video` / `audio`; absent means not possessed |
| `capabilities` | What it can do, recomputable or verifiable |
| `must_not` | What it defaults to not doing; empty array also written explicitly |

`owner` is the stable basis for agents to tell backend "this is yours". Display layer can change names, `owner` cannot change with it.

## 4. Multimodal Admission

1. Models entering the human visual surface declare `text + image`; missing either modality gives `eligible: false`, removed from candidate list.
2. Paper-style comparison, experiment video, paper-style evidence declare `video`; models without `video` can stay on plain text/static image tasks, but do not claim paper-grade evidence display capability.
3. Plugins declare input/output modalities; missing declaration treated as `unavailable`, not entering recommendation list.
4. Multimodality is more than "can read images": human dashboard also requires turning structured results into charts, tables, videos, and limitation notes; models unable to do so do not enter the main candidates for `human` surface.

## 5. Human Dashboard Order

1. **Name**: human-readable name, not using internal ID as title.
2. **How to use / what it does**: 3–5 lines, explaining entry, suitable tasks, unsuitable tasks.
3. **Identity and status**: role, owner, `available` / `planned` / `unavailable`, modality badges.
4. **Visual comparison**: every comparison has figures; tables only as index after figures.
5. **Paper-style method**: baseline, current, convention, sample count, platform, units, and decision rule.
6. **Results and limitations**: how much stronger, how much worse, reproducible or not, noise, what is missing.
7. **Paper-style video**: recording links or local paths of experiment/interaction; paper design without video marked `unrecorded`, not counted complete.
8. **Raw data**: CSV/JSON/receipt links last, not dumping large tables on first screen.

First screen has no long background prose, no unlabeled numbers, no "looks strong" replacing metrics. Humans first see what state the model/plugin is in now, then why and how.

## 6. Comparison, Video, and Evidence

- **Every comparison has figures**: at least one baseline/current comparison figure, marking direction, units, sample count, and decision threshold.
- **Every paper-style design has video**: screen recording, replay, or reproducible experiment video; without video mark `unrecorded`, not calling it "paper-grade evidence".
- Figures cannot forge axes, sample counts, or baselines; when no data write `pending` and what's missing, do not draw fake figures.
- Video cannot replace raw samples; next to video you must still trace CSV/JSON and commit.
- Completion adjudication still belongs to `trit-orch`'s completion gate and trusted receipts, not dashboard self-report.

## 7. Minimal Task Brief Fields

```text
TASK:        要做什么
OWNER:       model.backend.primary / model.frontend.collaborator / plugin...
SURFACE:     agent / human / both
DELIVERABLE: 产物路径或回执
MUST:        必须满足的约束
MUST NOT:    明确不做什么
DEFERRED:    现在不做但保留的事项
HANDOFF:     交给谁、交接什么、证据在哪
EVIDENCE:    测试、图、录像、原始数据
```

Tasks without `OWNER` or `MUST NOT` do not enter execution; fill missing fields first, do not rely on model guessing.

## 8. Intent Boundary

- Agents only execute `MUST` in the brief, do not expand "mentioned" into "required", nor shrink "temporarily not doing" into "not required".
- Default strictness applies only to **code quality and failure paths**: fail-closed, explicit errors, tests covering failure paths, no silent degradation; default strictness does not expand task scope.
- When user says "introduce first, later comparison need not be done", correct action is finishing the introduction and marking `comparison: deferred`, not fabricating comparison.
- When user says "this is not your responsibility", correct action is writing handoff, not continuing under another name.

## 9. Display Gate and Notifications

- Whether capability is visible goes through `FeatureGate` / `GateReport`; human dashboard gets gate result first, then renders.
- `locked` capabilities show no entry; `disabled` shown as off; `notices` routed by `owner`, do not spam internal errors to ordinary users.
- Same `feature + reason.code` deduplicated within process; release notes summarize once.
- Dashboard does not put internal paths, keys, full session content into notifications or screenshots.

## 10. Strictness

- Code is strict by default, not relaxed for "demo": failures explicit, degradation visible, tests cover failure paths.
- Do not write "should", "maybe", "possibly already"; capabilities that cannot be proven write `unavailable` or `planned`.
- Do not forge metrics, samples, videos, baselines, or owner.
- Do not use `--update`-like actions to raise ceilings and whitewash audit debt; to make room change structure or add evidence.

## 11. Relationship with Existing Model Routing

[`AGENT-MODELS.md`](AGENT-MODELS.md) solves "which model to choose by role, how to dispatch, how to keep receipts"; this document solves "what obligations this model/plugin takes on human surface and agent surface respectively". The two do not replace each other: routing config is human policy, manifest is duty and surface contract.

## 12. Non-Goals

- This document is not a model evaluation leaderboard; no ranking without same-convention data.
- Do not use README to replace machine-readable manifest, nor hand-written JSON to replace runtime gate.
- Do not let backend model default to taking frontend dashboard, or frontend model default to taking kernel semantics.
- Do not treat "multimodal" as marketing word; when modality missing, fail-closed remove.