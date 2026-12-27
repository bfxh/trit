### Fixed（wspace：第五十八轮红队 R241–R247 DARE / 任务合并 / 任务缩放 / CLI 参数与 oracle 前置）

- 新增 `dare/check.rs` 统一 DARE 丢弃率与块大小校验；新增 `mcp/mcp_dare/options.rs`（及 `options_tests.rs` 单测）在装载 base / tuned 前解析并校验 `wsp_dare_drop` 的 rate、block、选择器互斥与 seed，`rate = 0.999999999` 转 f32 成为 `1.0` 时不再先装载大工件（R241）。
- CLI `task-scale` 先加载 oracle，加载 base 后立即执行 `oracle.check_arch`，并在加载 tuned 前通过新增 `cli_task_scale_dims.rs` 校对层 / 行 / 块 λ 数组长度（R242）。
- MCP `wsp_task_scale` 新增 `scale/shape.rs` 与 `scale/block_size.rs`：在解析 tuned 前按 base 形状校验 λ 数组长度，`precheck.rs` 复用块大小 helper，`scale.rs` 移除重复检查（R243）。
- 新增 `mcp/mcp_task/dare_options.rs`：`wsp_task_merge` 在装载 base 前校验 `dare_rate` / `dare_per_task` 有限且位于 `[0, 1)`、互斥与 seed（R244）。
- 新增 `cli/cli_dare.rs`：CLI `dare-drop` 的 rate / block / 选择器互斥 / oracle / require 门禁全部前移到 base / tuned 加载之前，并改用 `ops::apply_patch_ref` 去掉整份 `Patch` 克隆（R245）。
- 新增 `cli/cli_task/cli_task_options.rs`：CLI `task-merge` 的 DARE、trim、weight、tune 选项全部在加载前解析校验，oracle 先于 base 加载并在 base 后立即 `check_arch`，verify 计算移到 `write_out` 之前；`tune::validate_grid` 提升为 `pub(crate)` 供共用（R246）。
- CLI `script` / `patch` / `apply-candidate` / `rebase` / `transplant` / `explain` / `probe` / `localize` 先解析 payload / 选项 / oracle / require 门禁再装载工件；`cmd_script` 直接移动整网，`perform_patch` / `cmd_rebase` / `cmd_transplant` 改用 `ops::apply_patch_ref` 去克隆（新增 `require_oracle` helper）（R247）。
- 新增 `tests/redteam_round58.rs`（7 条集成回归，红队 `--list` 234 → 241 条，lib 123 → 125 条）；`scripts/mutants/trit-wspace.json` 695 → 707 条，新增 12 条变异逐条 caught，既有 28 条相关变异锚点迁移并复核 caught。`scripts/module_budget_baseline.json` 登记 10 个新文件（2945 → 2955 文件全部有上限，debt=0）并收紧 `dare.rs`、`mcp_dare.rs`、`mcp_task.rs`、`mcp_task/scale.rs`、`scale/precheck.rs`、`cli.rs`、`cli_task.rs`、`cli_task_scale.rs`；`scripts/god_object_surface.json` 登记新类型 `MergeOptions`、`TuningOptions` 与两个 `Options`（均为 0）。本轮无 Lean `.lean` 改动，改动路径不在 `.github/lean-scope.txt` 证明域，Lean 门禁复核既有模型与向量。
