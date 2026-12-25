### Changed（第五批模块预算债务拆分）

- `tools/simchain.py` 931 → 739 行：corrupt / concurrent 两个故障族的注入、损坏场景与并发场景实现拆到 `tools/simchain_faults.py`（250 行），通过 `build_faults(api)` 注入主模块依赖并保留旧导出；corrupt + concurrent 冒烟 2/2 场景不变量通过、0 违规。
- `tools/sandbox_run.py` 1464 → 675 行：宿主指纹、清单哈希与路径包含判定拆到 `tools/sandbox_run_manifest.py`（256 行），WSL/bwrap 辅助与隔离探针拆到 `tools/sandbox_run_wsl.py`（100 行），自测与 WSL 活体回归拆到 `tools/sandbox_run_selftest.py`（533 行）；自测 47/47、变异 1/1 caught，下游 `subagent_dispatch` 自测 27/27。
- module budget 债务 27 → 25；非 Rust 职责面台账按新增模块登记（1094 键、债务 22），test surface 基线保持 226 个单位 / 5774 条测试。
