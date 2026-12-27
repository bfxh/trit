### Fixed（wspace：第二十轮红队 R79–R83 tile 边界、激活有界读取、Evaluation 过滤、残差行号与 scale dims）

- `certify/facts.rs` 抽出 `checked_tile`：取层并 `checked_add` 行尾/列尾后核对层边界，`tile_is_noop` 与 `for_each_target` 共用；越界/溢出 tile 不再展开坐标，修复 `patch_facts` 的 debug 溢出 panic 与 `rows=cols=usize::MAX` 空转（R79）。
- 新增 `activations/bounded.rs`：`read_matrix_with_limit` / `read_mask` 改为先 `take(16)` 读头，再算 `expected`，普通文件用 metadata 长度早拒，之后只 `take(payload + 1)` 有界读取，避免大文件/大尾部先被整份 `fs::read` 分配（R80）。
- `Evaluation::mismatches_value` 改用 `oracle.inputs().get(index)?` / `outputs().get(index)?` / `self.outputs.get(index)?` 的 `filter_map`，手工公开字段里的越界/伪造下标不再 panic，合法见证与 `count`/`truncated` 语义保持不变（R81）。
- 新增 `residual/row.rs`：`LowRankResidual::correction` / `correction_direct` 的行偏移改 `checked_mul` + `checked_add` + `u.get(start..end)`，越界或溢出返回 0 修正（R82）。
- 新增 `scale/dims.rs`：`scale_task_units` 的行/块 `dims` 前缀、层面积与行块乘加全部 checked，溢出返回 `Error::Shape{what:"dims_index"}`；缺 lambda 错误改 `need_lambda` 用 `saturating_add(1)`，避免索引为 `usize::MAX` 时构造错误再溢出（R83）。
- 新增 `tests/redteam_round20.rs`（R79–R83）与 `activations/bounded.rs` 1 条 lib 单元回归，红队测试 81 → 86；`scripts/mutants/trit-wspace.json` 443 → 455 条（新增 12 条逐条 caught，原 3 条 `wspace-task-scale` 锚点随 `scale/dims.rs` 搬迁），`module_budget_baseline.json` 登记 3 个新源文件与 `tests/redteam_round20.rs` 并收紧旧文件，文档同步。
