### Changed（第八批模块预算债务拆分）

- `scripts/self_update.py` 3380 → 235 行，按职责拆成：
  - `scripts/self_update_common.py`（29 行）：输出编码、git 包装与整数判定；
  - `scripts/self_update_policy.py`（547 行）：审面门清单、载荷 cargo 配置判据、只读门与 fmt 计划；
  - `scripts/self_update_ledgers.py`（297 行）：三本棘轮台账倒退判定与追加型清单覆盖面检查；
  - `scripts/self_update_build.py`（257 行）：隔离目标目录、载荷编译门、Lean 对齐门；
  - `scripts/self_update_refresh.py`（80 行）：落地后台账刷新、自写基线回滚与依赖报告；
  - `scripts/self_update_runtime.py`（555 行）：检查/预览、隔离副本、锁与更新台账、落地回滚；
  - `scripts/self_update_selftest.py`（553 行）+ `scripts/self_update_selftest_gates.py`（662 行）+ `scripts/self_update_selftest_runtime.py`（347 行）：自测按基础链路、门与刷新、锁与历史分片，通过 `run_selftest(api)` 注入主模块接口。
- 变异条目按锚点重指向拆分后的模块，驱动包仍为 `scripts/self_update.py`；module budget 债务 23 → 22，非 Rust 职责面上限债务 21 → 20。
