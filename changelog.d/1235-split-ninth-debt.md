### Changed（第九批模块预算债务拆分）

- `tools/agent_verify.py` 2266 → 459 行，按职责拆成：
  - `tools/agent_verify_spec.py`（188 行）：CLI 常量、工具路径、诚实范围说明与 `HELP` 文本；
  - `tools/agent_verify_io.py`（216 行）：门禁子进程执行、JSON 尾解析、alignment/stability/journal/resume 薄适配；
  - `tools/agent_verify_receipt.py`（368 行）：前缀稳定回执、compact/delta 重建与 policy 证据裁剪；
  - `tools/agent_verify_store.py`（119 行）：成本/attest 台账记账与 per-root chain lock；
  - `tools/agent_verify_context.py`（59 行）：单次链运行的共享回执上下文与收尾写入；
  - `tools/agent_verify_pre_gates.py`（353 行）：memory/timeline/preflight、security/handoff/claim/budget/task/checks 门；
  - `tools/agent_verify_classifiers.py`（178 行）：affected/policy/constraints 只读分类门与看门狗回退；
  - `tools/agent_verify_audits.py`（236 行）：alignment、stability 与 claims 审计（含 second-opinion）；
  - `tools/agent_verify_execution.py`（274 行）：dry-run、journaled run、失败检查点、post-run alignment 与记账；
  - `tools/agent_verify_selftest.py`（133 行）：纯辅助函数自测；`agent_verify.py` 保留 `--self-test` 公共包装。
- policy 正则变异锚点迁到 `tools/agent_verify_receipt.py`，驱动包仍为 `tools/agent_verify.py`；术语注册表锚点同步迁到对应职责模块。
- module budget 债务 22 → 21，非 Rust 职责面上限债务 20 → 19；`agent_verify.py` 公开职责面 35 → 3。
