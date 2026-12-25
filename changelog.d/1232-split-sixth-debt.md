### Changed（第六批模块预算债务拆分）

- `scripts/proof_touch_guard.py` 899 → 734 行：自测套件（正向/反向/域隔离/日志篡改与截断）拆到 `scripts/proof_touch_guard_selftest.py`（203 行），通过 `run_selftest(api)` 注入被测主模块；主脚本保留 `GuardError`、日志校验、触碰检查与 CLI 入口；自测 24/24、变异 10/10 caught。
- module budget 债务 25 → 24；非 Rust 职责面与 test surface 台账按新增自测模块登记。
