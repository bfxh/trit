### Fixed（wspace：第二十九轮红队 R123–R126 学习式特征 / 复核 / 探针定位 / gauge 行排序的计算量护栏）

- `learned::FeatureTable::new` 统一经 `analyze::work::prepare_learning` 估算“特征表前向 + 候选行提取 / 反向”工作量（`4·样本数·参数量 + 2·候选数·样本数`），超限返回带入口名、参数量、样本数与候选数的 `Error::Wire`；`learned::propose`、`learned::gradient_scores` 与 `learned::samples_from_analysis` 三个公开入口均无法再以合法较大网络 × 验证集放大 CPU（R123）。
- `explain::explain_sample` 在首段单样本筛选后、整验证集复核循环前按 `top 候选数 × 样本数 × 参数量` 预检，堵住 R118 只按 `samples=1` 估算首段而放行默认 top-16 / 大验证集复核的放大（R124）。
- `probe::probe_rows` / `probe_rows_adaptive` 按基线 + 每行清零 / 取反两次前向估算（自适应分支计入最多 8 行 pilot，且不越过 `budget` 选择上界），`localize::localize_row` 按基线 + 每个探测位置两次整验证集前向估算；`budget=0` / `max_trits=0` 全量语义仍保留，但总工作量超过上限时在基线前返回含探针行 / 位置数的 `Error::Wire`（R125）。
- `gauge::normalize_rules` 在克隆与冒泡排序前按隐藏层 `rows² × (cols + 1)` 估值，超过 `MAX_WORK = 100_000_000` 返回含参数量与行数的 `Error::Wire`；单层网络的输出层不参与排序，保持既有小网行为（R126）。
- `analyze/work.rs` 拆为薄入口 + `analyze/work/guard.rs` 统一护栏实现；新增 `tests/redteam_round29.rs`（R123–R126），红队测试 125 → 129（实际 target 130 → 134）；`scripts/mutants/trit-wspace.json` 522 → 528 条（新增 6 条逐条 caught，并更新 `wspace-analyze: 全候选筛选计算量护栏比较方向反转` 的新锚点）。`module_budget_baseline.json` 登记 `analyze/work/guard.rs` / `tests/redteam_round29.rs` 并收紧 `analyze/work.rs`。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有证明。
