# Strongest-model task handoff standard (S / S+)

> In one sentence: what you give the strongest model is not a "requirements document" but **an executable acceptance program + boundaries + starting point + evidence chain**.
> This document is the main repo's hard standard for handing tasks to highly capable models; **it binds no vendor, model or version**.
> Non-compliant task packages are not dispatched. The standard only tightens, never loosens; upgrade rules in §8.

## 0. Who it applies to and starting level

- Highly capable agents that can read the whole repo, run commands and execute autonomously for long periods.
- **Not human outsourcing**: do not write "please understand the business background", only "read which sections of which files".
- By default the recipient has no context from this session, no local environment memory, and will not come to ask questions.
- **Main tasks for the strongest model start at S; the following start at S+**:
  - theoretical breakthroughs, new lower bounds, impossibility proofs, open problems;
  - Lean / Verus formalization as the main deliverable;
  - cross-language / cross-implementation reproduction where Rust cannot reproduce and Lean is the formal deliverable;
  - introducing a new abstraction / new data structure across ≥3 modules.
- **B / C are split-out probe subtasks**, not main tasks for the strongest model, and must be labeled "not the main deliverable".
- Level is **task complexity**, not model brand. Do not write "for GPT / Claude / some model" in task cards; only capability, role and acceptance.

## 1. Differences from "for a human"

| Dimension | For a human | For the strongest model |
|---|---|---|
| Context | completed verbally | **Self-contained**: repo, branch, starting SHA, must-read files and line numbers |
| Acceptance | "implemented roughly right" | **Machine-decidable**: command + exit code/count/diff (DIFF 0, test count, gate list) |
| Boundaries | tacit | **Explicit forbidden zones**: no pushing to main, no raising budget ledgers, no lowering ternary criteria, no touching designated surfaces |
| Failure | meeting discussion | **Pre-written fallback**: write probes first, do not guess; negative results recorded |
| Delivery | big PR | **Atomic**: one task package one PR, independently revertible |
| Cost | person-days | **Equivalent + wall clock + dependencies**: how many parallel lines allowed, what environment needed |
| Evidence | verbal confirmation | **Command output + artifacts + counts/hashes**, recomputable, not "passes locally" |

## 2. Difficulty levels (must be graded before dispatch)

| Level | Criterion | Equivalent |
|---|---|---|
| **S+** | Meets all of S and all three of: ① formal main theorem, or an independent oracle over a non-exhaustible domain; ② Rust/other implementation reproduction, or an exact gap statement for Lean-only; ③ adversarial review / counterexample search, self-consistency not accepted | 5–15 days |
| **S** | Spans ≥3 modules; introduces new abstraction/data structure; independent oracle diff or formal properties; negative results allowed and encouraged | 3–10 days |
| **A** | Spans 2–3 modules; existing comparison or constructible probes; clear criteria | 1–3 days |
| **B** | Single module; extends existing tests/tables; no new abstraction | 0.5–1 day |
| **C** | Docs, single-point fixes, config | <0.5 day |

**Four hard gates for S level** (all required):
1. **Independent oracle**: official implementation/second implementation/exhaustion; self-consistency not accepted.
2. **Ternary/invariant property tests**: abstention does not collapse, monotonicity, Kleene laws etc. asserted item by item.
3. **Performance/budget gate**: new capability must not degrade existing throughput/memory beyond threshold (gate: `scripts/task_card_lint.py`).
4. **Failure negative results**: boundaries that cannot be reached must state the reason and recomputation command, no silent deletion (gate: `scripts/task_card_lint.py`).

**Three additional hard gates for S+** (all required):
1. **Formal/decidable evidence**: Lean / Verus / SAT / bounded exhaustion, must state coverage domain; "general 32-bit conclusion" cannot be passed off with 4-bit exhaustion (gate: `scripts/task_card_lint.py`).
2. **Reproduction or gap**: Rust/WGSL/other implementation element-wise identical; if not, Lean-only and clearly state "theorem ≠ kernel correctness", write the refinement gap (gate: `scripts/task_card_lint.py`).
3. **Adversarial review**: independent counterexample search, red-team review or a second proof system; tasks that can only self-prove are not S+.

## 3. Task package template (copy directly)

```markdown
# 任务：<一句话，含验收对象>

## 级别与当量
S+ / S；预计墙钟；可并行度

## 起点
仓库 / 分支 / 起点 SHA / 必需环境（版本、依赖、样本）

## 必读（按顺序）
- 文件:行（只列真正需要的）

## 目标（G1..Gn）
每条写成「输入 → 输出/裁决」，可被命令判真假

## 非目标
明确不做什么，防止范围膨胀

## 形式化 / 独立 oracle（S+ 必填；S 涉及理论也填）
- 主定理 / 覆盖域：
- 第二 oracle：
- 反例搜索：
- 复现缺口（Rust/WGSL 不能复现时）：

## 验收（可复算）
```bash
<命令>
```
Expected: <exit code / count / DIFF 0 / minimum test count>

## Forbidden zones
- No pushing to main / no changing criteria meaning / no raising the module_budget ledger / do not touch <files>

## Failure modes and fallback
- Undecidable → write a probe first, do not guess
- Negative results → enter CHANGELOG + docs, no silent skipping

## Deliverables
Code / tests / docs (synced in three places) / PR description with readings

## Self-check list
See AGENT-TASK-STANDARD §6
```

## 4. How to write acceptance (the only allowed form)

- Write only **command + expected output/count**; do not write "looks correct" or "basically works" (gate: `scripts/task_card_lint.py`).
- Diffs give four-state caliber (MATCH / DIFF / SUBSET-GAP / OFFICIAL-ERR),
  and `SUBSET-GAP` **must register a reason per item**.
- Ternary systems explicitly declare: what counts as `True`, what counts as `False`, what counts as `Unknown`,
  and how `Unknown` propagates.
- Test count only grows; budget ledgers only tighten (gate: `scripts/test_surface.py`, `scripts/module_budget.py`).
- **Formal tasks**: `lake build` / `verify.py` must exit 0; main theorem must be named;
  must paste `#print axioms`; forbid `sorry` / `admit` / `axiom` / `unsafe` / `partial` /
  `native_decide`; using `Classical.choice` / `propext` / `Quot.sound` must be explained item by item (gate: `scripts/lean_axioms.py`, `scripts/lean_scope.py`).
- **Reproduction tasks**: element-wise / byte-wise DIFF 0; when not reproducible only Lean-only is allowed, and write
  "this is a theorem on the model, not a proof of implementation correctness" plus which refinement step is missing.
- **Performance tasks**: baseline is the strongest available implementation for the problem; same machine, same command, same input; at least 5 runs taking median;
  any dimension degrading >10% counts as not met; directions reporting only positive results are treated as "unverified".
- **Doc tasks**: capability sentences must carry readings or recomputable pointers; negative results must enter `LESSONS`-type docs (capability sentence gate: `scripts/claims_evidence.py`).

## 5. Anti-patterns (returned immediately upon appearance)

1. Giving only goals, no criteria ("complete YARA") (gate: `scripts/task_card_lint.py`).
2. Open-ended optimization ("make performance a bit faster") — give baseline and threshold.
3. Depending on chat context/tacit knowledge.
4. Using a "reference implementation" in place of an independent oracle.
5. Multiple tasks mixed in one PR.
6. Allowing "skip silently first, deal with it later" — abstentions are recorded by name.
7. **Binding the task card to a vendor/model** ("a prompt for GPT") — the standard writes only capability and acceptance (gate: `scripts/task_card_lint.py`).
8. **Prose proofs / verbal lower bounds** — without a named theorem and machine acceptance, not a conclusion.
9. **Passing Lean theorems off as kernel correctness** — model theorems and implementation correctness written separately.
10. **Weak baseline + only positive results** — treated as unverified, not entering conclusions.
11. **Downgrading S+ to S, S to A to bypass gates** — level is decided by criteria, not schedule (gate: `scripts/task_card_lint.py`).
12. **Passing gates with `sorry` / `axiom` / `native_decide`** — judged negative outright, no partial credit (gate: `scripts/lean_axioms.py`).

## 6. Pre-delivery self-check list

- [ ] All gate commands run, readings pasted in the PR (not "passes locally")
- [ ] Every newly added `Unknown` / `Unsupported` has a reason string
- [ ] `module_budget.py` not raised (split files instead of raising the ledger)
- [ ] CHANGELOG / roadmap / calibration docs synchronized in three places
- [ ] Negative results and uncovered boundaries registered (with recomputation commands)
- [ ] One task package = one PR, independently revertible
- [ ] Level correct: strongest-model main tasks start at S; theory/formal/cross-implementation tasks S+
- [ ] Evidence for each of the seven S+ gates: independent oracle / ternary properties / performance budget / negative results /
      formal coverage domain / reproduction or gap / adversarial review
- [ ] Formal main theorem `#print axioms` clean; no `sorry` / `axiom` / `native_decide`
- [ ] Clear distinction: formal theorems, Rust/WGSL implementation, real-machine measurements, none impersonating another

## 7. Examples

- **S level**: `docs/AGENT-TASKS/S-YARA-FULL.md`: full YARA semantics (expressions + module objects +
  official diff + property tests + performance budget). This is the reference for "what S level looks like".
- **S+ level**: the first S+ card must be newly created per §3's "formal / independent oracle" fields, cannot pass off an S card
  as one. Formal boundaries and proof anchors see `lean/README.md` §6 / §8; acceptance style see
  `S-YARA-FULL.md`, but must additionally have a main theorem, coverage domain and `#print axioms`.

## 8. Standard version and ratchet

- **Version**: v2 (2026-12-01). The previous version only went up to S/A/B/C; this version adds S+ and "strongest model starts at S".
- **Only tightens**: new gates must have command + expected output; deleting gates, relaxing thresholds or lowering levels
  requires a separate RFC with explicit user approval, must not change silently with a task card (ratchet: `scripts/ratchet_guard.py`).
- **Executable counts as a gate**: a clause that cannot run is not a gate; each new gate is trial-run on 1 S-level task first,
  leaving false-positive / false-negative records, before entering this document.
- **Three-place sync**: upgrading the standard changes this document, the task template/examples, and `CHANGELOG.md` together;
  run `python scripts/docs_hygiene.py` and `cargo test -p trit-policy --test frontier_design`.
- **No model binding**: models are routed only by role/capability; the task standard names no vendor, quality relies on receipts,
  evaluation and negative results, not the router's self-claim.
- **Standard upgrade is not task upgrade**: S+ is task complexity, not "switch to a more expensive model".
