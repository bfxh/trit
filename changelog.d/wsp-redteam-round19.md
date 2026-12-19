### Fixed（wspace：第十九轮红队 R75–R78 ScriptReport 深树 trait、显式 oracle 上限、WSPM bias_ref 契约与 learned 输入校验）

- 新增 `program/report_traits.rs`：`ScriptReport` 改用手写迭代 `Clone` / `PartialEq` / `Drop` 与受 `MAX_SCRIPT_DEPTH` 截断的 `Debug`，阻断手工深 `When` 报告树在克隆、判等、格式化或释放时递归爆栈（R75）。
- `Oracle::new` 强制显式 `inputs` 样本数不超过 `MAX_SAMPLES`（65,536），与 `boolean` / `sampled_behavior` / `behavior_set` 的上限统一，关闭 `wire::oracle_from_value` 显式路径的上限旁路（R76）。
- 新增 `wspm/bias.rs`：`wspm::pack` / `unpack` 校验 `bias_ref` 目标必须是 `vector=true` 且 `cols == 源 rows` 的条目；旧 R52/R54 夹具同步为合法 vector bias 目标（R77）。
- 新增 `learned/samples.rs`：`samples_from_analysis` 构造样本前对每条候选编辑执行 `Patch::validate(net)`，并把 `before_loss + after_loss` 改为 `saturating_add(...).max(1)`，修复手工 `Analysis` 导致的越界 panic 与加法溢出（R78）。
- 新增 `tests/redteam_round19.rs`（R75–R78），红队测试 77 → 81；`scripts/mutants/trit-wspace.json` 443 条（新增 7 条逐条 caught），`module_budget_baseline.json` 登记 3 个新源文件与 `tests/redteam_round19.rs`，`lean-scope.txt` 登记 `program/report_traits.rs`，文档同步。
