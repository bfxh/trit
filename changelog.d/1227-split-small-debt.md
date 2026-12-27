### Changed（小体量模块预算债务拆分）

- 从 `scripts/ci_integrity.py` 拆出发布门/供应链核对实现到 `scripts/ci_integrity_release.py`（`trigger_events` 由原模块注入，口径不变），原文件 890 → 723 行，自测 68/68 通过。
- 从 `scripts/prove_align.py` 拆出证书规范形/系数解码/行差异纯函数到 `scripts/prove_align_canon.py`，原文件 858 → 786 行，自测 31/31 通过。
- 从 `scripts/lean_engine_matrix.py` 拆出 JSON 读取与 Lean 注释剥离到 `scripts/lean_engine_scan.py`，原文件 869 → 800 行，矩阵 verifier 18/18 通过。
- 三份脚本的变异清单同步指向拆分后的实际文件；相关变异分别 12/12、21/21、6/6 全部 caught；module budget 债务 39 → 36，非 Rust 职责面台账按新增模块登记。
