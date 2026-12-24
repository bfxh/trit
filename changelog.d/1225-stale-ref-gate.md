### Fixed（陈旧引用门：活跃文档与源码注释的旧路径/漂移行号）

- 新增 `scripts/stale_refs.py`：扫描 96 个活跃文档与 3756 个源码文件的注释/docstring，反引号里以 `crates/`、`scripts/`、`docs/`、`lean/` 等仓库顶层目录开头的路径必须存在；源码注释里的 `:行号` 必须在范围内，且紧邻的符号在目标行上下 3 行内出现；Lean 注释里的裸文件名行号一律判红；不设存量基线，历史/反例/外部仓逐行写 `stale-ref-ok`。自测覆盖旧路径、行号漂移、行号越界、Lean 裸指针、Python docstring 与普通字符串区分等 12 条反证。
- 修正仓库中 72 处真实陈旧引用：文档搬进 `docs/positioning`、`reference`、`security`、`results` 等子目录后未跟上的代码注释/任务卡路径（如 `crates/trit-capacity`、`crates/trit-wspace`、`benchmarks/dot_variants` 等 38 个文件），以及 Lean 证明注释里漂移的 Rust 行号（`Patch::diff` 220→201、`Layer::with_bias_f32` 148→127、`Layer::resid` 30→29、`Layer::set_bias` 270→252、`Layer::negate_row` 294→274）并统一改成仓库根相对路径。
- `docs/specs/DOCUMENTATION.md`、`docs/specs/DOC-INDEX.md` 与 `docs/positioning/SCOPE.md` 补上该门禁与判红口径；同步修掉 `SCOPE.md` 里「layers/docs_hygiene/claims_evidence/tech_collide 还没挂进 CI」的过期状态；CI 的 `docs-gates` job 增加 `stale_refs.py --self-test` 与主扫描两步。
- 本次触碰的 Lean 文件仅修正证明注释里漂移的 Rust 行号与 `lakefile.lean` 的脚本路径，不改任何证明陈述、策略或公理；按证明面触碰流程由白名单开发者添加 `proof-touch-approved` 标签授权。
- `scripts/self_update.py` 的 `GATE_SCRIPTS` 收编 `stale_refs.py`（保持落地前审面与 CI 门清单对齐），并同步 `docs/engineering/AUTO-UPDATE.md` 的真仓审面对齐读数。
