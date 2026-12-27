### 通用证明面触碰守卫（Lean / Verus / Kani）

- 将 `scripts/lean_touch_guard.py` 泛化为 `scripts/proof_touch_guard.py`（支持 `--domain lean|verus|kani|all`，默认 `all`），保护清单改为分段格式 `.github/proof-touch-protected.txt`，开发者白名单迁移为 `.github/proof-developers.txt`。
- 一次覆盖三类证明面：Lean（`lean/**` + 证明门禁）、Verus（`verus/**` + 同步检查/门禁）、Kani（`crates/trit-core/kani/**` + 门禁）；守卫自身、清单、白名单、共用报告门禁与三个证明 workflow 放入 `[common]`，任一域核验都会看见公共段改动。
- 沿用同一套哈希链审计日志（`proof-touch-audit.jsonl`，`kind=proof-touch-receipt`）、告警 JSON（`kind=proof-touch-alert`）、未授权拦截、开发者白名单 + 显式授权理由例外，以及旧 `LEAN_TOUCH_*` 环境变量 / 旧 `lean-touch-approved` 标签兼容。
- `lean.yml`、`verus.yml`、`kani.yml` 均接入 `--self-test` / `--verify` / 本域主检查与审计 artifact 上传；本地 pre-commit 默认跑 `all`。
- 自测 24 项（含 Verus/Kani 触碰、域隔离、公共段守卫自身、缺锚点失明、日志篡改/截断、staged 等）；变异登记迁移并新增域过滤/缺锚点 2 条（共 10 条）；文档迁移为 `docs/engineering/PROOF-TOUCH-GUARD.md`。
