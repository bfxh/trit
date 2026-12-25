### Changed（第四批模块预算债务拆分）

- `tools/context_guard.py` 1490 → 789 行：控制字符/零宽/双向文本扫描规则、`sanitize`、`scan_text`、`scan_bytes`、`scan_binary` 等扫描核心拆到 `tools/context_guard_scan.py`（737 行），原模块保留全部旧导出名；自测 59/59、变异 1/1 caught。
- `tools/alignment_gate.py` 1417 → 339 行：清单校验核心拆到 `tools/alignment_gate_validate.py`（798 行），schema 常量与 `AlignmentFailure` 拆到 `tools/alignment_gate_schema.py`，自测与随机压力套件拆到 `tools/alignment_gate_selftest.py`（384 行）；自测 101/101、随机压力 errors=0、变异 1/1 caught。
- `scripts/depth_sweep.py` 1108 → 797 行：GPU 租约拆到 `scripts/depth_sweep_lease.py`，多种子聚合/模板渲染/聚合打印拆到 `scripts/depth_sweep_report.py`，自测套件拆到 `scripts/depth_sweep_selftest.py`；自测 43/43、变异 17/17 caught。
- module budget 债务 30 → 27；非 Rust 职责面台账按新增模块登记（1090 键、债务 22），test surface 基线更新为 226 个单位 / 5774 条测试。
