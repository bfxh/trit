### Changed（第三批模块预算债务拆分）

- `scripts/agent_claims.py` 1319 → 789 行：自测夹具与共享口径表拆到 `scripts/agent_claims_selftest.py`（通过 `self_test(api)` 注入被测模块），路径重叠与跨仓同源 crate 判定拆到 `scripts/agent_claims_crate.py`，CLI 取参与人读渲染拆到 `scripts/agent_claims_cli.py`，cp936 安全打印拆到 `scripts/agent_claims_console.py`；原模块保留全部导出名，自测 129/129、变异 55/55 caught。
- `tools/capacity_lease.py` 1035 → 622 行：本机容量探针与状态目录解析拆到 `tools/capacity_env.py`，自测夹具拆到 `tools/capacity_lease_selftest.py`（`probe`/状态目录宿主探针变异的 `file` 重指向新模块）；自测 21/21、变异 1/1 caught。
- `tools/subagent_dispatch.py` 1035 → 748 行：自测夹具拆到 `tools/subagent_dispatch_selftest.py`，主脚本只保留实现与自测入口；自测 27/27、变异 1/1 caught。
- module budget 债务 33 → 30；非 Rust 职责面台账按新增模块登记（1082 键），test surface 基线按新增自测入口更新。
