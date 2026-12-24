### Added（非 Rust 职责面棘轮）

- 新增 `scripts/god_object_surface_nonrust.py` 与台账 `scripts/god_object_surface_nonrust.json`：把「上帝对象」职责面从 Rust 扩到 Python / Lean / PowerShell / JS / Shell / Go / WGSL / C，按语言可机判的最小职责面计数（模块公开声明/函数数，Python/JS class 公开方法数，Lean structure 字段与 inductive 构造子），注释/字符串先词法清洗，解析失败 fail-closed。
- 默认全量棘轮：每个扫描文件/类型一条上限，`--update` 只登记与收紧、永不抬高；新文件/新类型超上限拒登，存量按当前值冻结（24 个存量超限键）。自测 46 项，覆盖各语言正例与反证、注释/字符串/私有面排除、冻结债务不可变胖与解析失败拒绝更新。
- CI 的 `module budget (god objects)` job 增加自测与主扫描两步；`scripts/self_update.py` 的 `GATE_SCRIPTS` 同步纳管，保持落地前审面与 CI 门清单对齐；`docs/specs/FRONTIER.md`、`docs/positioning/DESIGN.md`、`docs/positioning/SCOPE.md` 更新口径与门禁映射，`docs/engineering/AUTO-UPDATE.md` 同步审面对齐读数。
