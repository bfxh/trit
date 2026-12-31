# Context Compression, Search Scoring, and Automatic Reasoning Effort

> Status: **implemented and self-tested** (`context_window.py` 23/23, `search_policy.py` 22/22;
> `agent_settings.py` default profile adds `context/search/reasoning` three sections, 23/23. Commands in §5).
> These readings are local Python self-tests, not exact counts from a real model tokenizer.

## 1. Why Do "Budget Planning" First, Not Direct Summarization

A 1M window does not mean you can stuff it blindly. User's policy is **1M window, auto-trigger at 850K, compress to
around 700K**. If you only "delete middle messages when over", the evidence chain breaks and the model silently loses early constraints.
Therefore this implementation splits compression into three auditable steps:

1. Use a deterministic estimator for each message's tokens (ASCII ≈ 4 chars/token, non-ASCII ≈ 1.5
   chars/token; messages may explicitly give `tokens`).
2. Keep anchors: `system`, first user, last user, `pinned`,
   `priority >= 9`, and `evidence` / pinned tool results.
3. Only drop middle candidates by "low priority + older" first; each dropped segment writes its index, role, and
   key lines into a `compressed_summary` summary. If anchors + summary still cannot reach target, return
   `refused`, not a half transcript.

The summary is not a model-generated semantic summary but an extractive evidence index: original message index, role, lines containing numbers/
URL/path/citation. Thus the model can see "what was removed", and audit can recompute.

## 2. Default Envelope and Settings

```json
{
  "version": 1,
  "context": {
    "window_tokens": 1000000,
    "auto_compact_at": 850000,
    "target_tokens": 700000,
    "recent_keep": 6,
    "preserve_tool_evidence": true
  },
  "search": {
    "max_results": 10,
    "budget_tokens": 12000,
    "min_relevance": 0.15,
    "max_result_tokens": 2000,
    "dedupe": true,
    "freshness_half_life_days": 30,
    "trusted_domains": [],
    "safety_block": ["critical", "high"]
  },
  "reasoning": {
    "mode": "auto",
    "effort": "medium",
    "min_effort": "low",
    "max_effort": "high"
  }
}
```

Priority still: built-in < user level < project `.agent/settings.json` < `--settings` < CLI.
`receipt_echo` only echoes values/modes, without local absolute paths.

## 3. Search Scoring

Each result first passes the workbench's existing text guard (`context_guard.scan_text`), then:

| Dimension | Computation | Role |
|---|---|---|
| relevance | query term coverage 0.55 + BM25 0.30 + exact phrase 0.15 | ensure "can answer" first |
| safety | `clean/low/medium/high` → 1/0.7/0.4/0 | high/critical not selected at all |
| authority | trusted 0.5 + official/docs 0.2/0.1 + https 0.05 | do not treat anonymous reposts as authority |
| freshness | half-life 30 days, missing counted as 0.5 | old text does not hide new rules |
| cost | token estimate of title+summary+URL | hard budget, no overrun |

Final `score = 0.55*relevance + 0.15*authority + 0.10*freshness +
0.10*safety + 0.10*clean`. Selection uses MMR/title-summary Jaccard dedupe, dual hard caps by token
budget and `max_results`; every rejected result carries a reason: below relevance, blocked by safety gate,
too large, over budget, duplicate, hit limit.

## 4. Automatic Reasoning Effort

`search_policy.choose_effort` looks only at explainable signals, no model self-rating:

- Long/multi-hop query (simultaneously, respectively, and) adds points;
- Comparison, causality, high stakes (security/compliance/medical/legal/investment/cross-border/vulnerability), timeliness, ambiguity,
  result conflict add points;
- Very short definitional query subtracts points;
- Thresholds: `<0.36` → low, `<0.62` → medium, otherwise high.

`params` also gives `search_depth`, `max_results`, `verify`, `budget_tokens`.
User can force a tier with `reasoning.mode=fixed`; `min_effort/max_effort` clamp.
Thresholds are pinned by 22 self-tests; change thresholds only after changing tests and docs.

## 5. Commands

```bash
python tools/context_window.py plan --transcript transcript.json --out context-plan.json
python tools/context_window.py self-test

python tools/search_policy.py plan --query "2026 跨境数据合规政策变化" \
  --results results.json --budget-tokens 12000 --out search-plan.json
python tools/search_policy.py self-test
```

`context_window`'s `status` is `noop|compacted|refused`; `refused` exits with code 3,
caller changes strategy (raise target, split session, or manually trim), not treating empty transcript as success.
`search_policy`'s `status` is `ok|empty|no_safe_results|disabled`; the latter two
never fake "already retrieved".

## 6. Tests and CI

- `context_window.py`: default 1M/850K/700K, noop, after compression ≤ target, first/last user/
  system/pinned retained, summary present, anchor overflow refused, illegal config refused, CJK estimation,
  deterministic hash, retained messages not rewritten, 23 items total.
- `search_policy.py`: relevant result ordering, irrelevant/injection/duplicate/over-budget/over-limit rejection reasons,
  low/medium/high tiers, forced tier, empty query/empty result refusal, settings disable, relevance floor,
  freshness ordering, determinism, 22 items total.
- `context_window.py stress --cases 100` and `search_policy.py stress --cases 100`:
  random transcript / random search results, pinning "not over target, not over budget, anchors kept, refusal does not
  return half, exclusions have reasons, input not rewritten, output reproducible".
- `context_search_cross.py`: evidence selected by search enters transcript and can still be preserved through compression;
  same project `.agent/settings.json` drives both CLIs; anchor overflow CLI exits 3 without
  returning messages; 14/14.
- Registry: `C074` (context compression), `C075` (search scoring), `C076` (cross seam) enter
  fast tier; CI's `agent checks (registry)` runs every time. `selftest.ps1` adds
  AV9/AV10/AV11.

## 7. Honest Boundaries

- This is a **budget planner + extractive summary**, not a model semantic summary; summary quality is not promised.
- Token counts are estimates, not exact vendor tokenizer values; keep safety margin before real calls.
- Safety score reuses `context_guard`'s heuristic rules, cannot replace alignment, permissions, sandbox, and human
  review; it will miss semantic rewrites and multi-turn dilution attacks.
- relevance is a lexical score, not a semantic reranker; when synonym/cross-language recall is insufficient, expand
  retrieval or add a semantic model, rather than quietly lowering `min_relevance`.

## 8. Not Implemented

- Alignment with specific model vendor tokenizers; currently only recomputable estimates.
- Automatic call site in the real conversation runtime; this repo provides CLI/library and settings, host must call
  `context_window.plan` before sending to the model.
- Semantic summary and cross-session memory compression; currently only extractive evidence indexing.