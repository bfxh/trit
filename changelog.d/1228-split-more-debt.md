### Changed（第二批模块预算债务拆分）

- `tools/affected.py` 869 → 547 行：Rust `mod` 目标可达性扫描器拆到 `tools/affected_rs_scan.py`，原脚本按路径加载并保留全部导出名；Python 语言计划输出拆分前后逐字一致。
- `tools/declutter.py` 992 → 596 行：三态字面量/注释扫描器拆到 `tools/declutter_scan.py`，文件遍历、预算、导出与清理入口留在原脚本。
- `tools/model_router.py` 891 → 785 行：配置模型与校验规则拆到 `tools/model_router_config.py`；自测 19/19，配置版本变异 1/1 caught。
- module budget 债务 36 → 33；非 Rust 职责面台账与 test surface 基线按新增模块更新。
