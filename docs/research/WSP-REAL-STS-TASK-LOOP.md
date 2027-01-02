# 真实 MiniLM STS 任务编辑闭环

状态：**已实现**（`crates/trit-wspace/examples/sts_task_loop.rs` +
`sts_beam_loop.rs` + `export_sts_embeddings.py`）；在 `all-MiniLM-L6-v2` 的真实 STS 句向量上，单层 `query`
三值学生把全量 1379 对判别错误从 242 降到 233（`train_ratio=4`、40/60 切分、32 步，
seed 7），保持集 1137 对零回归，`certificate.certified=true`。另新增共享 RL 策略预筛 +
束搜索与随机预筛对照（见 5 节），保持集硬约束 `--guard-keep off|train|all`
（train-safe 与 oracle 诊断，见 6 节），以及 train 内 K 折交叉验证
`--cv-folds K` 与 validation 保持集 `--guard-keep val`（见 7 节），以及保持集软惩罚 /
分级 margin 风险评分 `--guard-penalty` / `--guard-margin-penalty`（见 8 节），以及统一精确平方阈值判定、
仅偏置/双坐标联合/非三值线性微调基线对照（见 10 节）。

与 [WSP-RL-SUITE.md](WSP-RL-SUITE.md) 配套：本篇验证「真实模型任务 → 三值学生编辑 →
指标变化 → 保持集证书」的闭环；跨任务 RL 提议器是另一条线。

## 1. 定位

此前 `editset_sts.rs` 只做单次调参/差分证书，没有把「在任务 oracle 上搜索编辑并看真实
指标变化」串成可复现实验。本闭环用真实句向量与人工 STS 标签作为任务 oracle：

1. `mteb/stsbenchmark-sts` test split（1379 对）用 `all-MiniLM-L6-v2` mean pooling +
   L2 normalize 导出 384 维句向量；
2. 取模型 `encoder.layer.0.attention.self.query.weight` 为 384×384 三值 `query` 层学生；
   每对句向量过学生后取三值余弦，`cos >= threshold`（默认 0.5）判 positive；
3. 按 seed 随机切 train/test（`--train-ratio 4` 即 40% train / 60% test）；
4. 只在 train 上做全坐标贪心单点编辑，用预计算 preactivation 与 O(1) 余弦更新扫描
   147,456 坐标 × 2 个替代 trit；每步后用真实 `Net::forward` 全量复核；
5. 以 baseline 判对的全量 1137 对为保持集，构造 `Certificate`（`allow=0`，`edit=None`）
   并输出 JSON 报告。

## 2. 边界

- 学生是**单层 384×384 `query` 三值层**，不是完整 6 层 MiniLM；没有训练层 0 输入或
  BitNet b1.58 大模型。
- 标签阈值按 STS 常用口径 `score >= 4.0` 为 positive（338 正 / 1041 负）；学生默认
  `threshold=0.5`，与 `editset_sts` 基线一致。
- `Certificate` 只证书**保持集**（baseline 判对的 1137 对）不回归；编辑集 242 对里
  被修好的 9 对在报告 `edit` 字段单列，不要求全修完。
- 主结果与 `--guard-keep train` 中，test 只用于最终复核与报告，不参与候选扫描；
  `--guard-keep all` 是显式标注的全量保持集 oracle 诊断（把 baseline 判对的 test
  对也用作候选过滤），其读数不能当作 held-out 泛化结论。train/test 都是同一批真实
  STS 对，不是跨数据集泛化。
- `--cv-folds K` 的 K 折只切外层 train，test 仍只作最终审计；`--guard-keep val`
  用当前 validation 折里 baseline 判对的样本过滤候选（开发集用法），所以
  `cv.oof_val` 的零回归是约束构造结果，不是独立泛化估计，外层 test 才是审计。
- 已补 query 层非三值线性微调与仅偏置/双坐标联合编辑基线（见 10 节），但未做完整 6 层
  MiniLM backbone 全量微调或监督式/梯度式提议器对照。

## 3. 复算

```bash
# 1) 导出真实 STS 句向量（需要 torch / transformers / datasets；可用 HF_HOME 指向本地缓存）
python3 crates/trit-wspace/examples/export_sts_embeddings.py \
  --out /tmp/sts_pairs_embeddings.json

# 2) 需要 all-MiniLM-L6-v2 的 model.safetensors（可指向 HF 缓存）
cargo run --release -p trit-wspace --example sts_task_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json \
  --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --steps 32 --objective margin \
  --out /tmp/sts_task_loop.json

# 3) 共享 RL 预筛束搜索与简单基线（第 10 节；bias / pair 分别替换 --edit-space）
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin --guard-keep train
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin --guard-keep train \
  --edit-space bias --expand 0
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin --guard-keep train \
  --edit-space pair --pair-pool 32
python3 crates/trit-wspace/examples/sts_linear_finetune.py \
  --pairs /tmp/sts_pairs_embeddings.json --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7
```

本机导出校验：`mteb/stsbenchmark-sts:test` 1379 对、384 维、338 positive / 1041 negative；
`export_sts_embeddings.py` 离线复跑与首次导出的标签完全一致（句向量最大误差 4.97e-7）。
基线 `editset_sts` 在 1379 对、threshold=0.5 下 `right=1137, wrong=242`，与闭环 baseline 一致。

## 4. 读数

同机 release、CPU 单线程；`all-MiniLM-L6-v2` `query` 384×384，threshold=0.5，
`train_ratio=4`（551 train / 828 test），seed 7，`--objective margin`，32 步（76.6 s）：

| 指标 | baseline | 编辑后 | 变化 |
|---|---:|---:|---:|
| 全量失配（1379） | 242 | 233 | -9 |
| train 失配（551） | 104 | 98 | -6 |
| test 失配（828） | 138 | 135 | -3 |
| 保持集（1137 判对）回归 | — | 0 | `certified=true` |
| 编辑集（242 判错）修好 | — | 9 | 0 回归 |

同一切分、`--objective margin` 16 步 × 3 seed 与 misclass 基线对照见下（脚本输出在
`/tmp/sts_margin16_s*.json`；misclass 结果来自同切分扫参）：

| 目标 / seed | 步数 | 全量失配 | train 失配 | test 失配 | 证书 |
|---|---:|---:|---:|---:|---|
| margin seed 7 | 32 | 242 → 233 | 104 → 98 | 138 → 135 | ✅ 0 回归 |
| margin seed 7（16 步） | 16 | 242 → 236 | 104 → 100 | 138 → 136 | ✅ 0 回归 |
| margin seed 11（16 步） | 16 | 242 → 243 | 95 → 96 | 147 → 147 | ❌ 5 回归 |
| margin seed 23（16 步） | 16 | 242 → 239 | 106 → 105 | 136 → 134 | ❌ 5 回归 |
| misclass seed 7（8 步） | 3 | 242 → 235 | 104 → 97 | 138 → 138 | ✅ |
| misclass seed 11（8 步） | 2 | 242 → 236 | 95 → 89 | 147 → 147 | ✅ |
| misclass seed 23（8 步） | 2 | 242 → 237 | 106 → 101 | 136 → 136 | ✅ |

读法：

- **margin 目标能继续走完 32 步**，并把 3 个 test 对修对；misclass 目标在 3–4 步后
  就找不到「train 失配严格下降」的单点编辑而停住，test 失配为 0 变化。
- 16 步 margin 多 seed 结果分化明显：seed 7 改善全量（242→236）且证书通过；
  seed 11 全量反升 1 对、seed 23 全量降 3 对但二者保持集都出现 5 个回归，证书失败。
  说明只优化 train margin 不能保证保持集不回归，编辑必须过 `Certificate` 复核。
- 改动数很少（32 步只动 32 个 trit，占 147,456 个坐标的 0.022%），test 只改善 3 对，
  说明单坐标贪心在真实 384 维任务上增益有限，离「任务显著提升」还有距离。
- seed 7/11/23 的 misclass 8 步运行里保持集均零回归；把 `train_ratio` 提到 8（80% train）
  时 greedy 会把 test 判对样本改错 1–2 个，证书失败（`keep.regressed>0`），说明保持集
  复核确有必要，也说明不能只看 train 失配。
- `objective=misclass` 在 `train_ratio=2`（20% train）的部分 seed 上也出现 1 个保持集
  回归（证书 `certified=false`）；对应报告保留在 `/tmp/sts_r*_s*.json`，未纳入仓库。

## 5. 共享 RL 策略预筛 + 束搜索对照

`crates/trit-wspace/examples/sts_beam_loop.rs`（实现拆到 `sts_beam_loop/` 下的
`args.rs`、`args_parse.rs`、`args_validate.rs`、`cli.rs`、`beam.rs`、`search.rs`、
`features.rs`、`feature_parts.rs`、`steps.rs`、`guard.rs`、`guard_soft.rs`、
`policy.rs`、`math.rs`、`run.rs`、`single.rs`、`report.rs`、`data.rs`、`cv.rs`）把
[WSP-RL-SUITE.md](WSP-RL-SUITE.md) 4.5 的同一份共享 RL 策略（8 个 4→8→1 合成任务、
8000 回合、`horizon=2`、seed 7，训练一次约 0.77 s）直接用于真实 STS：

- 对 384×384 `query` 层的 147,456 个坐标 × 2 个替代 trit 共 294,912 个单点候选，按
  与 `FeatureTable` 相同的 16 维特征（train 句向量输入统计；单层 `layer_frac=0`、
  `is_bias=0`、`row_is_output=1`）计算策略分数，预筛 top-`expand` 候选；
- 对保留候选用真实 STS train 目标（`margin` 或 `misclass`）增量复核，按
  `(loss asc, policy_sum desc, steps asc)` 做 `beam_width × horizon` 束搜索；
- 外层每轮提交最优叶子并重跑真实 `Net::forward` 全量复核与保持集证书；
- `--expand 0` 为全候选扫描（294,912 候选），`--ranker random` 为同窗口随机对照
  （用确定性 RNG 给候选打分；无策略先验）。示例允许 `--expand` 到 4096 以观察窗口
  效应，默认 256 与库 `MAX_EXPAND=256` 对齐；`--guard-keep` 默认 `off`（与本组表一致），
  新增的保持集硬约束见第 6 节。

复算（`train_ratio=4`、seed 7、`--objective margin`、release CPU 单线程）：

```bash
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json \
  --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin \
  --rounds 8 --beam-width 4 --horizon 2 --expand 256 --ranker policy \
  --out /tmp/sts_beam_loop.json
```

| 配置（均 seed 7、`train_ratio=4`、margin） | 步数 | 全量失配 | train | test | 保持集回归 | 证书 | 耗时 |
|---|---:|---:|---:|---:|---:|---|---:|
| 基线（未编辑） | 0 | 242 | 104 | 138 | — | — | — |
| `sts_task_loop` 16 步贪心（旧） | 16 | 236 | 100 | 136 | 0 | ✅ | — |
| 新示例全候选 1×1 × 16 轮（复现贪心） | 16 | 236 | 100 | 136 | 0 | ✅ | 32.3 s |
| 新示例全候选 1×1 × 8 轮 | 8 | 237 | 100 | 137 | 0 | ✅ | 17.2 s |
| 新示例全候选 4×2 × 4 轮 | 8 | 237 | 100 | 137 | 0 | ✅ | 38.8 s |
| 新示例策略 top-256 4×2 × 8 轮 | 16 | 238 | 101 | 137 | 0 | ✅ | 2.7 s |
| 新示例策略 top-256 16×2 × 8 轮 | 16 | 238 | 101 | 137 | 0 | ✅ | 4.7 s |
| 新示例策略 top-1024 4×2 × 8 轮 | 16 | 243 | 103 | 140 | 5 | ❌ | 2.9 s |
| 新示例策略 top-4096 4×2 × 8 轮 | 16 | 241 | 101 | 140 | 3 | ❌ | 3.7 s |
| 随机 top-256 4×2 × 8 轮（对照） | 16 | 240 | 102 | 138 | 2 | ❌ | 2.6 s |
| 策略 top-256 4×2 × 16 轮 | 32 | 238 | 101 | 137 | 1 | ❌ | 3.6 s |
| 随机 top-256 4×2 × 16 轮（对照） | 32 | 238 | 98 | 140 | 5 | ❌ | 3.6 s |

多 seed 与 `misclass`：

| 配置 | 步数 | 全量失配 | train | test | 保持集回归 | 证书 |
|---|---:|---:|---:|---:|---:|---|
| 策略 top-256 4×2 × 8 轮，seed 11 | 16 | 242 | 93 | 149 | 2 | ❌ |
| 策略 top-256 4×2 × 8 轮，seed 23 | 16 | 241 | 104 | 137 | 3 | ❌ |
| 全候选 1×1 × 8 轮，misclass seed 7 | 3 | 234 | 96 | 138 | 0 | ✅ |
| 策略 top-256 4×2 × 8 轮，misclass seed 7 | 3 | 237 | 99 | 138 | 0 | ✅ |

读法：

- **全候选束搜索没有超过单步贪心**：全候选 `4×2 × 4 轮`（8 步）与单步贪心 8 步的
  最终读数、轨迹完全一致（237 / train 100 / test 137，证书通过），只是多花 2.3×
  时间，说明在这条真实 STS margin 路径上 horizon=2 的束没有走出一条不同于贪心的
  两步改善，瓶颈不在束宽/多步视野。
- **共享 RL 策略预筛在真实任务上可用且快**：top-256 `4×2 × 8 轮` 用 2.7 s（含 0.77 s
  策略训练与 8 次真实全量复核）拿到 242→238、train 104→101、test 138→137，保持集
  0 回归；把束宽从 4 增到 16 选出完全相同 16 步序列（4.7 s），说明限制来自 top-256
  预筛集合与策略排序，而非束宽。同等 16 步全候选贪心为 236（32.3 s），策略预筛约
  快 12×但少修 2 对。
- **策略与随机对照的取舍**：top-256 随机预筛 16 步只修到 240 且保持集 2 个回归；
  策略预筛同 16 步为 238 且证书通过，说明 16 维策略分数在真实任务上仍带来有效先验，
  而不是随便选 256 个候选就有同样效果。但随机预筛把 train margin 降得更多
  （360.405→359.273，策略为 →359.950），只是把 train 过拟合得更厉害；margin 下降
  与保持集不回归并不一致。
- **窗口越大不一定越好**：top-1024/4096 在 16 步时全量失配反而升到 243/241，保持集
  分别 5/3 个回归；窗口包含更多“train margin 更好但泛化更差”的候选，证书复核不能省。
- **策略先验偏向单一动作模式**：共享策略权重偏好 `to=+1`/`current=+1`，top-256 基本
  只选高列区间的 `0→+1` 候选，动作多样性有限；这解释了它稳健但增益弱于全候选贪心，
  也是后续可改进点（按行/列分层预筛或加入探索混合）。
- **证书与多 seed**：策略 top-256 在 seed 11/23 的 16 步均出现 2–3 个保持集回归
  （与旧贪心 16 步在 seed 11/23 失败的现象一致）；seed 7 跑到 32 步也从 0 回归变成
  1 个回归且全量准确率不再提高，说明继续优化 train margin 必须由保持集证书截断。
- **`misclass` 目标**：两侧都在 3 步早停；新示例全候选因按 `policy_sum` 打破等代价
  并列，选出 234（train 96）比旧 `sts_task_loop` 先到先得的 235（train 97）多修 1 对，
  策略 top-256 同设置 237（train 99），证书均通过。

## 6. 保持集硬约束：train-safe 与全量 oracle 诊断

`sts_beam_loop` 新增 `--guard-keep off|train|all`：候选若让指定保持集中任一 baseline
判对的样本判错，就在真实目标评估前直接淘汰并记入 `search.guard_rejects`。默认 `off`
复现旧行为（与第 5 节 4×2×8 轮 seed 7 的 16 步序列、`final`、`oracle_evals=10240`
逐项一致）。

- `train`：只保护 train 切分里 baseline 判对的 445–456 对（随切分变化），没有 test
  标签泄漏，是本协议的 leakage-safe 对照；
- `all`：保护全部 1137 对 baseline 判对样本（含 test），属 **oracle / transductive
  诊断**，只用于回答“若保持集可作为候选过滤，搜索能否不回归并继续改善”，不能当作
  held-out 泛化读数；
- 约束作用于束搜索产出的候选：每个候选都必须零回归，`beam_width × horizon` 前沿
  之外不额外判断；外层提交后仍重跑真实 `Net::forward` 与 `Certificate`。

复算（seed 7 示例，`--guard-keep train` 或 `all`）：

```bash
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json \
  --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin \
  --rounds 8 --beam-width 4 --horizon 2 --expand 256 --ranker policy \
  --guard-keep train --out /tmp/sts_guard_train.json
```

`train` 保持集约束（未列 seed 均为 seed 7、`train_ratio=4`、margin）：

| 配置 | 步数 | 全量失配 | train | test | 保持集回归 | 证书 | guard 淘汰 | 耗时 |
|---|---:|---:|---:|---:|---:|---|---:|---:|
| 策略 top-256 4×2×8 轮 | 16 | 238 | 101 | 137 | 0 | ✅ | 1,524 | 2.7 s |
| 策略 top-256 4×2×8 轮，seed 11 | 16 | 242 | 93 | 149 | 2 | ❌ | 981 | 2.7 s |
| 策略 top-256 4×2×8 轮，seed 23 | 16 | 240 | 102 | 138 | 2 | ❌ | 1,222 | 2.7 s |
| 策略 top-1024 4×2×8 轮 | 16 | 242 | 101 | 141 | 3 | ❌ | 10,593 | 3.0 s |
| 策略 top-4096 4×2×8 轮 | 16 | 242 | 102 | 140 | 2 | ❌ | 29,881 | 4.5 s |
| 策略 top-256 4×2×16 轮 | 32 | 238 | 101 | 137 | 1 | ❌ | 2,587 | 3.7 s |
| 随机 top-256 4×2×8 轮 | 16 | 238 | 101 | 137 | 0 | ✅ | 1,891 | 2.7 s |
| 策略 top-256 4×2×8 轮，misclass | 3 | 237 | 99 | 138 | 0 | ✅ | 844 | 2.0 s |

`all` 保持集约束（oracle 诊断，含 test 标签）：

| 配置 | 步数 | 全量失配 | train | test | 保持集回归 | 证书 | guard 淘汰 | 耗时 |
|---|---:|---:|---:|---:|---:|---|---:|---:|
| 策略 top-256 4×2×8 轮 | 16 | 238 | 101 | 137 | 0 | ✅ | 2,520 | 2.8 s |
| 策略 top-256 4×2×8 轮，seed 11 | 16 | 240 | 93 | 147 | 0 | ✅ | 3,086 | 2.8 s |
| 策略 top-256 4×2×8 轮，seed 23 | 16 | 239 | 103 | 136 | 0 | ✅ | 2,701 | 2.8 s |
| 策略 top-1024 4×2×8 轮 | 16 | 239 | 101 | 138 | 0 | ✅ | 15,727 | 3.2 s |
| 策略 top-4096 4×2×8 轮 | 16 | 240 | 102 | 138 | 0 | ✅ | 48,167 | 5.0 s |
| 策略 top-256 4×2×16 轮 | 32 | 237 | 101 | 136 | 0 | ✅ | 5,376 | 3.8 s |
| 策略 top-256 4×2×16 轮，seed 11 | 32 | 239 | 93 | 146 | 0 | ✅ | 6,795 | 3.8 s |
| 策略 top-256 4×2×16 轮，seed 23 | 32 | 237 | 102 | 135 | 0 | ✅ | 5,575 | 3.7 s |
| 随机 top-256 4×2×8 轮 | 16 | 238 | 101 | 137 | 0 | ✅ | 2,887 | 2.7 s |
| 策略 top-256 4×2×8 轮，misclass | 3 | 237 | 99 | 138 | 0 | ✅ | 1,264 | 2.1 s |
| 全候选 1×1×8 轮 | 8 | 237 | 100 | 137 | 0 | ✅ | 683,788 | 37.0 s |

读法：

- **train-safe 约束能清掉 train 侧回归，但不能保证全量证书**：seed 11 保持 242
  （2 个回归都在 test 侧），seed 23 从 241/3 回归变为 240/2 回归；top-1024 从
  243/5 回归变为 242/3 回归，但 top-4096 从 241 变 242，32 步仍有 1 个回归。说明
  train 保持集看不到 test 保持集，剩余回归是 train/test 泛化边界而不是实现缺陷。
- **对随机预筛帮助明显但样本不足**：随机 top-256 + train 约束在 seed 7 从 240/2
  回归/证书失败变为 238/0 回归/证书通过；策略 top-256 seed 7 不变（238/0）。只有
  单 seed，不能外推成“约束能治随机搜索”。
- **全量 oracle 约束说明“回归”是当前策略/窗口/长步数的主要瓶颈**：在 `all` 下所有
  配置证书都通过；相对第 5 节无约束时，seed 11 的 242→240、seed 23 的 241→239、
  top-1024 的 243→239、top-4096 的 241→240，32 步 seed 7/11/23 为 237/239/237。
  代价是每步多维护独立保持集增量统计与 guard 淘汰（top-4096 5.0 s、全候选 8 步
  37.0 s），但 top-256 仍约 2.8 s，未显著变慢。
- **诚实边界**：`all` 使用 test 保持集标签筛选候选，比第 5 节多了 transductive
  信息；它只证明搜索算法在“知道保持集”时能保持证书并继续改善，不证明 held-out
  泛化。第 7 节已按这一方向补了 train 内 K 折交叉验证与 validation 保持集
  `--guard-keep val`，并把外层 test 继续仅作最终审计。

## 7. train 内 K 折交叉验证与 validation 保持集

`sts_beam_loop` 新增 `--cv-folds K`（默认 `0` 关闭，支持 `2..=10`）与
`--guard-keep val`：外层 train（按 `seed` 打乱后的顺序）按 `position % K` 轮转分成
K 折；每折用其余 K−1 折（fit）做 margin/misclass 目标与策略特征统计，留 1 折
（val）只做保持集检查。`--guard-keep val` 只保护当前 val 折里 baseline 判对的样本
（不接触外层 test 标签）；`off`/`train`/`all` 在 CV 下仍可用作对照。每折都重跑完整
束搜索，报告新增：

- `cv.fold_reports[]`：每折 `baseline`/`final` 在 fit、val、test、all 上的指标，
  `keep_regressions` 分桶、`guard_pairs`/`guard_rejects`/`oracle_evals`、完整
  `rounds` 与 `steps`；
- `cv.oof_val`：K 个折模型在各自 val 折上的 out-of-fold 汇总；
- `cv.test_summary` / `cv.all_summary`：K 个折模型在同一外层 test / 全量上的
  均值、最值、改善/持平/变差折数、保持集回归与证书通过折数。

复算（seed 7、`train_ratio=4`、margin、top-256 策略、4×2×8 轮；train 551 /
test 828，每折 fit 440–441 / val 110–111）：

```bash
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json \
  --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin \
  --rounds 8 --beam-width 4 --horizon 2 --expand 256 --ranker policy \
  --cv-folds 5 --guard-keep val --out /tmp/sts_cv5_val.json
```

| guard（5 折） | OOF val 失配 | OOF val 回归 | test 折失配 | test 均值 | test 回归合计 | 证书通过折 | 全量均值 |
|---|---:|---:|---|---:|---:|---:|---:|
| off | 104 → 105 | 2 | 138/139/139/138/138 | 138.4 | 5 | 0/5 | 241.2 |
| val | 104 → 103 | 0 | 136/138/139/138/138 | 137.8 | 4 | 1/5 | 240.2 |
| train | 104 → 102 | 0 | 136/138/139/138/138 | 137.8 | 4 | 1/5 | 239.4 |
| all（oracle） | 104 → 102 | 0 | 136/137/138/137/137 | 137.0 | 0 | 5/5 | 238.8 |

多 seed（同 5 折、top-256、4×2×8 轮）：

| seed | guard | OOF val 失配/回归 | test 折失配 | test 均值 | test 回归 | 通过折 |
|---:|---|---|---|---:|---:|---:|
| 11 | off | 95 → 95 / 1 | 147/149/148/149/151 | 148.8 | 12 | 0/5 |
| 11 | val | 95 → 94 / 0 | 147/149/148/149/151 | 148.8 | 12 | 0/5 |
| 11 | all | 95 → 93 / 0 | 146/146/147/147/147 | 146.6 | 0 | 5/5 |
| 23 | off | 106 → 106 / 2 | 137/136/137/138/137 | 137.0 | 5 | 0/5 |
| 23 | val | 106 → 104 / 0 | 137/136/137/138/137 | 137.0 | 5 | 0/5 |
| 23 | all | 106 → 104 / 0 | 136/136/136/136/136 | 136.0 | 0 | 5/5 |

大窗口与 32 步（seed 7、5 折；val 对照 all oracle）：

| 配置 | val：test 折失配 / 均值 / 回归 / 通过折 | all：test 折失配 / 均值 / 回归 / 通过折 |
|---|---|---|
| top-1024 4×2×8 轮 | 141/140/139/142/140 / 140.4 / 19 / 0/5 | 138/138/138/137/138 / 137.8 / 0 / 5/5 |
| top-4096 4×2×8 轮 | 139/139/142/140/138 / 139.6 / 11 / 0/5 | 138/138/137/138/137 / 137.6 / 0 / 4/5 |
| top-256 4×2×16 轮 | 136/137/140/138/139 / 138.0 / 6 / 0/5 | 136/136/138/136/136 / 136.4 / 0 / 5/5 |

读法：

- **`oof_val` 不是 held-out 泛化读数**：`val` guard 用当前 val 折标签过滤候选，
  OOF val 回归 0 是约束构造结果；未用 val 标签的 `off` 折才给出干净的 OOF 读数
  （seed 7 104→105，2 个回归；seed 11 95→95，1 个回归；seed 23 106→106，2 个回归）。
  真正审计列是外层 test 的 `cv.test_summary`。
- **train 内 validation 保持集对外层 test 的帮助很小且不稳定**：seed 7 把 test 回归
  从 5 降到 4、通过折从 0 变成 1（test 均值 138.4→137.8），但 seed 11/23 与 `off`
  的 test 逐折读数完全相同（12/5 个回归、0 折通过），尽管对应 OOF val 从 95→94、
  106→104 且 val 回归为 0。551 个 train 再切 ~110 个 validation 后，保持集每折只有
  ~89 对，既稀疏又与 test 泛化边界不同，不能替代外层保持集。
- **`train` guard 仍是最强的 train-only 约束，但同样只能小修 seed 7**：seed 7 的
  test 回归 4、1 折通过、全量均值 239.4（优于 val 的 240.2），seed 11/23 仍是
  12/5 个 test 回归。它保护整个外层 train 的 baseline 判对样本，不泄漏 test，但也
  没有消灭 test 侧回归。
- **窗口/步数放大时 val 约束明显跟不上**：top-1024 / top-4096 / 32 步下 val 的
  test 回归为 19/11/6、test 均值 140.4/139.6/138.0，全量均值反升到 243.2/243.0/
  239.8；同一配置切到 all oracle 后 test 均值回到 137.8/137.6/136.4、test 回归 0
  （top-4096 因 train 侧 1 个回归，全量证书通过 4/5）。说明大窗口是在 fit 上过拟合，
  1/K 的 val 保持集不足以挡住；这与第 6 节“保持集回归是主要瓶颈”一致。
- **结论**：这轮补齐了 train 内单折到 K 折的 leakage-safe 评估协议，但没有找到能复制
  `all` oracle test 零回归的纯 train 内验证方案；要报告“不回归且持有泛化”的结果，
  下一步需要从候选生成约束、软惩罚/分级评分或更强正则入手，而不是继续细切 train。

## 8. 保持集软惩罚与分级 margin 风险评分

`sts_beam_loop` 新增 `--guard-penalty P`（按保持集判错数计）与
`--guard-margin-penalty M`（按 signed margin 风险计），默认均为 `0`；两者同时为 0
时保持第 6/7 节的硬约束行为，候选让任一保持集 pair 回归即淘汰并记入
`search.guard_rejects`。任一 `> 0` 时切换软模式：不再硬淘汰候选，束内比较与外层
每轮接受条件改用

`selection_cost = fit_cost + P * guard_regressions + M * guard_risk`

其中 `guard_risk` 对每个 baseline 判对的 guard pair 计算 signed margin：want=true 时
为 `cos - threshold`，want=false 时为 `threshold - cos`；单个 pair 风险为
`max(0, 0.05 - margin)`，对所有 guard pairs 求和（因此已判对但贴近阈值的 pair 也会
计入常量风险）。`fit_cost` 与 `search.final_fast_cost` 仍保留真实目标代价；报告新增
`config.guard_penalty` / `config.guard_margin_penalty`、单切分与 CV 每折的
`search.final_guard_margin_risk`、每轮 `search_selection_before_fast` /
`search_selection_after_fast` / `guard_margin_risk`。参数要求有限且落在 `0..=1e6`，
任一惩罚 `> 0` 时 `--guard-keep` 不能为 `off`。

为守住模块行数预算，示例拆出 `args.rs`（参数解析与校验）、`features.rs`（特征与候选
预筛）、`guard_soft.rs`（软模式代价与 margin 风险）、`report.rs`（公共 JSON 构造）与
`single.rs`（单切分主流程），`cli.rs` 只保留 `Args` 与导出，`guard.rs` 保留原硬约束
实现。默认行为复核：seed 7、top-256 4×2×8、`--guard-keep off` 与硬约束 `train`
均复现旧结果（238 / train 101 / test 137、16 步、`baseline_fast_cost=360.405188`、
`final_fast_cost=359.949762`；`off` 的 `oracle_evals=10240`，`train` 为 8716 且
`guard_rejects=1524`、`final_guard_margin_risk=1.336950`）。

复算（以 seed 7、margin、`--guard-keep train`、组合惩罚为例）：

```bash
cargo run --release -p trit-wspace --example sts_beam_loop -- \
  --pairs /tmp/sts_pairs_embeddings.json \
  --safetensors /path/to/model.safetensors \
  --train-ratio 4 --seed 7 --objective margin \
  --rounds 8 --beam-width 4 --horizon 2 --expand 256 --ranker policy \
  --guard-keep train --guard-penalty 0.5 --guard-margin-penalty 0.25 \
  --out /tmp/sts_soft_combo.json
```

真实 STS 单切分对照（`train_ratio=4`、top-256、4×2×8 轮、三 seed）：

| 目标 / 配置 | seed 7（train/test/all，test 回归） | seed 11 | seed 23 |
|---|---|---|---|
| margin 硬约束（基准） | 101/137/238，0 | 93/149/242，2 | 102/138/240，2 |
| margin 仅 `P=0.005` | 与硬约束同 | 与硬约束同 | 103/137/240，2（仅 train/test 互换） |
| margin 仅 `M=0.25/0.5` | 102/136/238，0 | M=0.05：94/147/241，1 | 103/137/240，2（guard_reg=1） |
| margin 组合 `M=0.25,P=0.5` 或 `M=0.5,P=0.5` | 102/136/238，0 | `M=0.5,P=0.5`：93/148/241，2 | 与硬约束同 |
| misclass 硬约束 | 3 步 99/138/237，0 | 2 步 93/147/240，0 | 3 步 103/136/239，0 |
| misclass 软 `P=0.5` | 3 步同硬约束 | 3 步 92/146/238，0（证书通过） | 3 步同硬约束 |

读法：

- **按回归数软惩罚（仅 `P`）没有稳定收益**：margin 上只有极低权重（seed 23
  `P=0.005`）出现 train/test 互换，`P=0.001` 更差，`P>=0.01` 基本回到硬约束结果；
  seed 7/11 与硬约束几乎完全一致。
- **仅按 margin 风险加权（仅 `M`）方向有波动**：seed 7 在 `M=0.25/0.5` 把 train
  101→102、test 137→136 且保持零 test 回归；但 seed 11 仍留 1 个回归（全量从 242
  降到 241），seed 23 仍 2 个回归且训练态出现 1 个 guard 回归。不能保证所有 seed
  零回归。
- **组合惩罚在单 seed 上可取但也不普遍**：seed 7 `M=0.25/0.5 + P=0.5` 拿到
  train 102 / test 136 / all 238 / 0 回归 / `guard_reg=0`；seed 11 最好仍 1–2 个
  test 回归；seed 23 各组合与硬约束基本一致（102/138/240，2 回归）。
- **misclass 上的主要机制价值是允许束内暂态回归再修复**：软 `P=0.5` 在 seed 11
  走了与硬约束不同的第一轮编辑序列，先暂时放宽 guard、3 步内回到 `guard_reg=0`
  并拿到 train 92 / test 146 / all 238（硬约束 2 步 93/147/240），证书通过；
  seed 7/23 与硬约束相同。也就是说软惩罚放宽的是 horizon 内的搜索路径，终态仍应
  以证书/零回归为准，而不是放宽最终保持集约束。
- **5 折 CV misclass（top-256、4×2×8）**：`--guard-keep val` 下硬约束与 `P=0.5/1/2`
  全部相同且 0 test 回归、5/5 折通过（seed 7 test 均值 138.0 / 全量 238.0；seed 11
  146.2 / 238.8；seed 23 135.8 / 239.8）。`--guard-keep train` 下 seed 11 硬约束
  test 折 `[146,146,146,147,147]` 均值 146.4 / 全量 239.2，软 `P=0.5/1/2` 变为
  `[146,146,146,146,147]` 均值 146.2 / 全量 238.8（改善 1 折），seed 7/23 不变；
  全部 0 回归、5/5 折通过。
- **5 折 CV margin（`--guard-keep train`）结果混合**：seed 7 硬约束均值 137.8 /
  4 回归 / 1 折通过，`M=0.5,P=0.5` 为 138.2 / 3 回归 / 2 折通过，`M=0.05,P=1`
  与硬约束相同；seed 11 硬约束 148.8 / 12 回归，`M=0.5,P=0.5` 149.0 / 13 回归，
  `M=0.05,P=1` 148.4 / 11 回归；seed 23 硬约束 137.0 / 5 回归，`M=0.5,P=0.5`
  137.0 / 6 回归，另一个组合同硬约束。CV margin 的 `val` 下 seed 7 组合与硬 val
  读数一致（137.8 / 4 回归 / 1 折通过）。
- **早停不是普适修复**：硬 margin `--guard-keep train` 把 `rounds` 降到 1/2/4 可
  减少部分 seed 的回归，但 seed 11 第 1 轮就已出现 test 回归；另外三 seed 的硬
  margin 接受编辑全部是 `0→+1` 动作，动作空间仍单一。
- **结论**：软惩罚/分级 margin 风险补上了“可微风格”的保持集选择代价，并在
  misclass seed 11 与 CV 的 1 折上拿到真实小幅改善，但尚未在 margin 上稳定消除
  validation/train 外的 test 回归；它更适合作为证书/硬约束之外的搜索引导项，而不是
  替代保持集证书。

## 9. 终态零回归与外部 held-out 审计

第 8 节把软惩罚作为搜索引导，但最终叶子仍可能带保持集回归。本节补两项能力：

- `--guard-terminal-zero`：外层可选最优叶子的条件增加 `state.guard_regressions == 0`；
  束内前沿仍保留带回归状态，因此允许 horizon 内暂态回归后修复，但最终提交的叶子必须
  零回归。该旗标要求 `--guard-keep` 非 `off`；在硬约束下是 no-op（硬 guard 本就只接受
  零回归候选），在软模式下只是过滤叶子，不改变束内代价。
- `--eval-pairs PATH`：单切分搜索结束后用最终 `state.net` 在额外 STS JSON 上重算
  baseline/final 错误、`keep_regressions`、`fixed_regressed_pairs` 与 `certified`
  （后者仅表示外部数据零回归），不参与候选排序或 guard；与 `--cv-folds` 互斥。
  报告在顶层新增 `external` 字段，未传时为 `null`。

为守住模块行数预算，`Args` 定义从 `cli.rs` 移到 `args.rs`，参数校验拆到
`args_validate.rs`，单测在 `args_validate_tests.rs`（覆盖 terminal-zero 需要 guard
非 off、eval-pairs 不兼容 CV），外部审计在 `external.rs`。真实 STS-B test 单切分
（`train_ratio=4`、top-256、4×2×8 轮、三 seed；train/test/all，final guard 回归）：

| 目标 / 配置 | seed 7 | seed 11 | seed 23 |
|---|---|---|---|
| margin 硬约束（基准） | 16 步 101/137/238，0 | 16 步 93/149/242，0 | 16 步 102/138/240，0 |
| margin 仅 `M=0.25`，不加 tz | 16 步 102/136/238，0 | 16 步 94/149/243，0 | 16 步 103/137/240，**1** |
| margin 仅 `M=0.25` + tz | 2 步 104/139/243，0 | 16 步 94/149/243，0 | 7 步 105/137/242，0 |
| margin 组合 `M=0.25,P=0.5`（±tz 相同） | 16 步 102/136/238，0 | 16 步 94/149/243，0 | 16 步 102/138/240，0 |
| misclass 软 `P=0.5`（±tz 相同） | 3 步 99/138/237，0 | 3 步 92/146/238，0 | 3 步 103/136/239，0 |

读法：

- 三 seed 的 STS-B 基线 `baseline_guard_regressions` 均为 0；组合惩罚的软模式本身已在
  三 seed 终态零回归，`--guard-terminal-zero` 逐位 no-op，未改变任何读数或步数。
- 仅 margin 风险 `M=0.25` 时，tz 把 seed 23 的终态回归 1 消成 0，但 seed 7 从 16 步
  提前停在 2 步且变差（102/136/238 → 104/139/243），seed 23 也变差（103/137/240 →
  105/137/242）。也就是说“终态必须硬”能阻止带回归叶子，却不会改善拟合并可能早停。
- misclass 软 `P=0.5` 中 seed 11 的暂态回归后修复路径在加 tz 后逐位保留，说明叶子过滤
  不破坏 horizon 内的合法修复路径。

5 折 CV（同前配置，`--guard-keep train`；test 列为外层 test 折错误均值 / 外层 test
回归数 / 通过折数）：

| 目标 / 软配置 | seed 7 硬 → +tz | seed 11 硬 → +tz | seed 23 硬 → +tz |
|---|---|---|---|
| misclass `P=0.5` | 138.0/0/5 → 相同 | 146.4/0/5 → **146.2**/0/5 | 135.8/0/5 → 相同 |
| margin `M=0.25,P=0.5` | 137.8/4/1 → 137.8/4/1 | 148.8/12/0 → 148.6/12/0 | 137.0/5/0 → 137.2/6/0 |

CV 中 test 回归是外层 test 折中 baseline 判对的 pair，不在训练 guard 内，因此 terminal-zero
不能消除它们（seed 7/11/23 的 margin test 回归仍为 4/12/5–6）；misclass seed 11 的 1 折
147→146 改善保留，margin 无稳定收益。

跨数据集外部审计（在 STS-B test 切分上搜索，最终网络直接审计 STS-B validation 与
SICK-R test；统一精确平方阈值判定后重跑；`Δ/kr` 为外部 wrong 变化与外部 baseline
判对 pair 的回归数）：

| 训练源策略 | seed 7：STS-B val（base 238）/ SICK-R（base 2341） | seed 11 | seed 23 |
|---|---|---|---|
| margin 硬约束 | -2/kr1 ； -1/kr22 | -3/kr1 ； +13/kr31 | -2/kr2 ； +4/kr22 |
| margin 组合 + tz | -2/kr1 ； +5/kr23 | -2/kr1 ； +7/kr22 | -2/kr2 ； +5/kr22 |
| misclass 硬约束 | +1/kr1 ； -4/kr7 | 0/kr0 ； +1/kr5 | 0/kr0 ； -1/kr10 |
| misclass 软 `P=0.5` + tz | +1/kr1 ； -4/kr7 | 0/kr1 ； +1/kr10 | 0/kr0 ； -1/kr10 |

读法：同为 STS-B 的 validation 上 margin 硬约束稳定改善 2–3 对，但同一网络转到
SICK-R 时 margin 硬约束 seed 11/23 退化 +13/+4、combo tz 三 seed 均退化 +5..+7
且带 22–31 个外部回归；misclass 三 seed 在 SICK-R 上为 -4/+1/-1、在 validation 上
为 +1/0/0。只有 margin 硬约束 seed 7 同时改善两个外部面（val -2、SICK-R -1），
其余 8/9 个组合都不能同时改善两面。misclass 的 3 步小幅编辑在 SICK-R 上为 -4/+1/-1、在
validation 上为 +1/0/0。加 tz 后组合 margin 仍带外部回归（validation 1–2、
SICK-R 22–23），说明 train guard 的终态零回归不等于外部零回归。

跨切分审计（在 STS-B validation 上按 `train_ratio=4` 切 600 train / 900 test 搜索，
外部审计原 STS-B test，1379 对、base wrong 242；表内为域内 train/test/all 与外部
`Δ/kr`）：

| 配置 | seed 7 | seed 11 | seed 23 |
|---|---|---|---|
| margin 硬约束 | 98/140/238，外部 0/kr2 | 98/135/233，外部 +5/kr6 | 84/150/234，外部 +1/kr2 |
| margin 组合 + tz | 98/136/234，外部 -1/kr1 | 98/135/233，外部 +4/kr6 | 84/150/234，外部 +1/kr2 |
| misclass 软 `P=0.5` + tz | 1 步 98/139/237，外部 +1/kr1 | 5 步 96/137/233，外部 +3/kr4 | 5 步 81/151/232，外部 +1/kr3 |

域内 train/all 仍在改善（0–5 对），但反转切分后外部 test 为 -1..+5（只有 combo
seed 7 改善 1 对，其余 7/9 个配置无变化或退化）并带 1–6 个回归，说明上一节
STS-B validation 上的 -2/-3 并非稳健跨切分收益。

SICK-R 自身切分（9927 对按 `train_ratio=4` 切 3970 train / 5957 test，统一判定后
base all wrong 2341）：硬 margin seed 7 16 步 train 933→923、test 1408→1411（+3）、
all 2341→2334、final reg 0；seed 11 16 步 train 916→910、test 1425→1430（+5）、
all 2341→2340、reg 0；seed 23 16 步 train 947→936、test 1394→1402（+8）、
all 2341→2338、reg 0。组合软 `P=0.5,M=0.25` + tz 三 seed 现在都能从零回归起点开走：
seed 7 9 步 train 933→927、test 1408→1412（+4）、all 2339、reg 0；
seed 11 13 步 train 916→910、test 1425→1424（-1）、all 2334、reg 0；
seed 23 16 步 train 947→940、test 1394→1395（+1）、all 2335、reg 0。

判定边界修复：旧 `sts_beam_loop/data.rs` 的真实 `judge` 用 `cos_trit`（f32 开方比较），
与 fast 路径的精确平方阈值（f64）不一致；SICK-R 上有 1 对样本真实判对、fast 判错，
使 guard pairs 过滤后初始状态就带 `baseline_guard_regressions=1`，旧 combo+tz seed 7
因此在起点 0 步停住、旧三 seed 的 SICK-R 读数（base 2340）不能采用。本次把
`sts_beam_loop/data.rs` 与 `sts_task_loop.rs` 的 `judge`/fallback `label_of` 都改成
整数点积累加后调用 `math::predicted_positive` 的精确平方阈值，真实 `base_pred` 与
fast 路径完全一致（SICK-R train wrong 933/916/947、all 2341），三 seed 的
`baseline_guard_regressions` 均为 0，terminal-zero 不再拒绝起点；上表外部审计与本节
SICK-R 自身切分均已按新判定重跑。域内结论仍是 train 稳定改善（-6..-11）、test 混合
（硬 margin +3/+5/+8，combo +4/-1/+1），不能把 train/guard 内收益当作外部泛化。

结论：`--guard-terminal-zero` 把“过程可松、终态必须硬”落到了叶子资格上，但不会
自动带来泛化收益；软惩罚若已让终态零回归则它是 no-op，若靠它压掉回归则可能早停。
跨数据集与跨切分外部审计都显示域内/guard 内收益不能稳定外推，外部数据集、切分与
目标之间仍表现为混合甚至反向。

## 10. 统一判定与简单编辑基线对照

同一 STS-B test 切分（`train_ratio=4`，551 train / 828 test）、`threshold=0.5`、
`--objective margin`、`--guard-keep train`、seed 7/11/23 下补三种简单基线，与第 5 节
共享 RL 预筛束搜索（`weights`，top-256、`beam_width=4`、`horizon=2`、8 轮）比较；
表中均为 `train/test/all` 的 wrong 数，箭头左为 baseline（三 seed 均为 242 all）：

| 方法 | seed 7 | seed 11 | seed 23 |
|---|---|---|---|
| baseline | 104 / 138 / 242 | 95 / 147 / 242 | 106 / 136 / 242 |
| 三值 weights 搜索（16 步） | 101 / 137 / 238 | 93 / 149 / 242 | 102 / 138 / 240 |
| 仅偏置 `--edit-space bias --expand 0`（16 步） | 102 / 139 / 241 | 94 / 148 / 242 | 106 / 135 / 241 |
| 双坐标联合 `--edit-space pair --pair-pool 32`（6/13/11 动作） | 103 / 139 / 242 | 95 / 148 / 243 | 105 / 138 / 243 |
| 非三值线性微调 `sts_linear_finetune.py` | 0 / 227 / 227 | 0 / 247 / 247 | 0 / 219 / 219 |

协议说明：

- `bias` 把每行偏置当作虚拟第 385 列（同一套三值前向/代价/硬 guard），`--expand 0`
  穷举 384 行 × 2 个 bias trit 翻转，共 768 个候选；与 weights 配置同为 8 轮、
  horizon=2、beam_width=4，三 seed 总步数均为 16 个单点动作。
- `pair` 用同一共享策略对该状态所有单点候选打分，取 top-32 单点候选两两组合
  （最多 C(32,2)=496 对，跳过同坐标），每动作同时改两个 `SetTrit` 坐标，动作数
  6/13/11 即 12/26/22 个原子坐标编辑；代价、硬 guard 与真实 `judge` 复核复用同一套。
- `sts_linear_finetune.py` 复现同一 RNG 切分与三值化输入，把 `query` 384×384 权重
  （147,840 参数含 bias）从原始 f32 权重初始化后全量连续训练 500 步（AdamW，
  lr=0.01，full-batch，`BCEWithLogits((cos-0.5)*20)`），输出连续余弦阈值判定；
  这是 query 层非三值线性微调，不是完整 6 层 MiniLM backbone 全量微调。

读法：

- 三值 weights 搜索复现第 6 节硬 margin 旧读数（train 三 seed 均改善 3–4 对），
  但 test 变化为 -1/+2/+2，并不稳定优于 baseline。
- 仅偏置基线在 2/3 seed 略降 all（241/242/241），test 为 +1/+1/-1；双坐标 pair-32
  test 三 seed 全部退化（+1/+1/+2），all 为 242/243/243，没有显示联合两坐标更强。
- 非三值线性微调把 train 压到 0，但 test 为 227/247/219（比 baseline 退化
  89/100/83 对），在 551 个 train 对的小样本下严重过拟合；all 数字变低主要来自
  train 被完全拟合，不能当作泛化收益。
- 直接回答“受限三值单坐标编辑是否真的强于简单基线”：**不比简单基线差，但没有
  稳定优势**。test 上 weights 只在 seed 7 最好，seed 11/23 反而比 bias 差 1 对；
  与 baseline 相比也没有稳定的 held-out 收益；当前主要瓶颈是 held-out 泛化/小样本过拟合，
  不是候选搜索机制本身。

### 10.1 held-out 泛化专项：对称 margin、官方切分与负结果

第 10 节说明主要瓶颈在 held-out 泛化后，补了三项可复现实验能力与一组负结果。
代码只保留有用且中性的协议/目标开关，探索性正则不进入正式 CLI：

- **对称 margin 目标**：旧 `--objective margin` 的逐对目标是
  `max(0, threshold + 0.05 - signed)`，其中 `signed = want ? cos : -cos`，因此负类实际
  被推到 `cos <= -0.55`，不是以 `0.5` 为中心的对称间隔。为保留旧读数可复现，旧
  `margin` 语义不变；新增 `--objective margin_sym --margin-buffer B`，按
  `margin = want ? cos - threshold : threshold - cos`、`loss = max(0, B - margin)`
  计算逐对代价（`B` 默认 `0.05`，范围 `0..=1`）。
- **官方 STS-B 切分协议**：新增 `--extra-train-pairs PATH`（读取与 `sts_pairs_embeddings.json`
  同形的额外训练 pairs，按同一 `label_of`/三值行加载）与 `--all-test`
  （主 pairs 文件全部作为 test，不做随机切分；必须配 `--extra-train-pairs`，暂不兼容
  `--cv-folds`）。用 `mteb/stsbenchmark-sts` 的官方 train（5749 对）作额外训练集、
  官方 test（1379 对，baseline wrong 242）作测试集；单测配置为 `--guard-keep train`、
  `--policy-seed 7`、`--episodes 8000`、`--beam-width 4`、`--horizon 2`、`--expand 256`、
  `--pair-pool 32`、`--threshold 0.5`。
- **官方切分读数**（最终代码复核）：

| 目标/配置 | 轮数 | 实际步数 | train wrong | test wrong | final guard reg |
|---|---|---|---|---|---|
| baseline（`--objective margin`） | — | 0 | 1300 | 242 | 0 |
| legacy `margin` | 8 | 16 | 1287 | 244（+2） | 0 |
| `margin_sym --margin-buffer 0.05` | 64 | 60 | 1272 | 241（-1） | 0 |
| `margin_sym --margin-buffer 0.1` | 64 | 59 | 1283 | 239（-3，单次观察） | 0 |

  `margin_sym` 的 buffer 网格 0.06/0.08/0.1/0.12/0.15/0.2 对应 test 246/241/239/
  242/247/245，非单调；0.1 的 239 是当前观察最好点，但相邻 buffer 即回退，不能当作
  稳定收益，也不能据此调参选 0.1 后宣称泛化提升。

- **已探索并否证的泛化手段**：
  - train 内 K 折 fold-robust 目标 `(1-λ)mean_fold_loss + λ*worst_fold_loss`：扩大
    10 seed 后约 5 改善/2 持平/3 变差，平均约 -0.9 对；官方切分 `K=10, λ=0.5` 为
    test 242→249，不稳定。
  - baseline 正确对 margin 降幅硬 guard（D=0.01..0.2）：结果与原硬 guard 逐位一致，
    无可复现收益。
  - 句向量激活 sign 翻转比例（activation churn）惩罚：p=0.01..0.3 基本等价原目标，
    p=1.0 只走 0..2 步；三 seed 无稳定改善。
  - 5 折 CV 多数投票集成：OOF 改善（如官方大训练集 OOF 1300→1295），但 held-out
    test 不转化，官方切分 ensemble test 244 vs baseline 242。
  - 额外 STS-B validation 1500 对加入训练（551+1500）：多轮数仍无稳定 test 改善，
    说明不只是训练样本量问题。
  - validation 早停：`margin_sym buffer=0.1` 按 validation 选最优 round 2（val 238→237）
    时 test 仍 242（持平），未见早停收益。
  - 连续线性微调诊断（官方 train 5749 从原始 f32 `query` 初始化，AdamW 500 步）：
    train 近 0 错，test 最好 245-247，差于 baseline 242，仍严重过拟合。
  - 利用连续 STS score 的 score-aware margin：原三 seed 无可复现收益，已放弃。

结论：现有单层三值单坐标编辑 + 轻量正则/重切分/集成，没有找到稳定、可复现的
held-out 泛化提升；±1~3 对属于噪声级波动。真正确定的代码级收获是修正了旧目标
负类不对称的语义并保留兼容开关，同时把官方 STS-B 切分固化为可复现协议。下一步
需要更强的结构参数化（低秩/共享 edit、block/row 编辑、梯度或连续松弛再投影）、
更多有效监督/数据增强，以及显著性检验，而不是继续调单个 buffer 或 seed。


### 10.2 显著性检验、多 seed 复核与结构化行级编辑

第 10.1 节留下的问题是：单次 test -1/-3 是否只是噪声，以及更强结构/更多监督能否突破。本次补了逐对显著性报告与结构化行级编辑基线，并跑多 seed 与额外监督对照。

- **逐对显著性报告**：单切分报告新增 `significance.train/test`，包含 `fixed`、`regressed`、`wrong_delta`、`mcnemar_exact_p`（精确 McNemar 双侧二项检验）与 `bootstrap_ci95`（按 pair 重采样 10000 次，`wrong_delta` 为 wrong 率差）。`single.rs` 只调用 `significance.rs::report`；`significance.rs` 同时登记模块预算与职责面。
- **官方切分 10 seed 复核**：官方 STS-B train 5749 / test 1379，`--all-test`、`--guard-keep train`、beam4 / horizon2 / expand256 / pair-pool32；`--seed` 与 `--policy-seed` 同时取 7,11,23,37,53,71,89,101,131,151。结果：

| 配置 | test wrong（10 seed） | 平均 delta | 逐 seed McNemar 最小 p | seed 符号检验 |
|---|---|---|---|---|
| baseline | 242 | — | — | — |
| legacy `margin`（8 轮，16 步） | 244/246/242/245/245/242/244/243/243/243 | +1.7 | 0.125 | 8 差/0 好/2 平，p=0.0078 |
| `margin_sym --margin-buffer 0.05`（64 轮） | 241/243/247/245/243/244/244/244/242/243 | +1.6 | 0.2266 | 8 差/1 好/1 平，p=0.039 |
| `margin_sym --margin-buffer 0.1`（64 轮） | 239/240/243/243/237/245/244/244/242/244 | +0.1 | 0.2266 | 3 好/6 差/1 平，p=0.508 |

  单次 seed 7 的 239（fixed 4 / regressed 1，McNemar p=0.375，bootstrap 95% CI 含 0）与单次 0.05 的 241 不能复现为稳定收益；10 seed 下 0.1 平均仅持平（+0.1 对，中位数 +1），且单个 seed 的 McNemar p 均 >0.22。legacy 与 0.05 反而呈小幅稳定变差；buffer 调参是在拟合噪声。

- **结构化行级编辑（`--edit-space row`）**：新增 `row_edit.rs`，动作是把一整行 384 个权重清零或整行取反；每轮在全部 2×384 个宏动作中按精确 train 代价贪心选一个（确定性、忽略 policy/seed，暂不支持软惩罚）。官方切分 `margin_sym buffer=0.05`：
  - `--guard-keep train`：0 步，没有任何宏动作能同时满足 4449 个 guard pair 且降低目标；
  - `--guard-keep off`：64 步，train 1300→1240，test 242→239（fixed 21 / regressed 18），McNemar p=0.749，bootstrap 95% CI 含 0；三 seed 输出逐位一致。
  整行级粗粒度结构编辑在硬 guard 下不可行；无 guard 时虽有 train 改善，held-out 仍属噪声。

- **更多监督：官方 train+validation 合并**（5749+1500=7249 对）作 `--extra-train-pairs`，3 seed：
  - buffer 0.05：test 241/243/243（delta -1/+1/+1，平均 +0.33 对）；
  - buffer 0.1：test 245/245/245（delta 均 +3 对）。
  额外 validation 监督没有改善 held-out test，0.1 反而稳定变差。

结论：逐对显著性检验与 10 seed 复核否证了单 seed 的 -1/-3 收益；目前所有单层三值编辑配置相对 baseline 都没有统计显著的 held-out 提升。下一步优先级是更强的结构参数化（低秩/共享 edit、block 编辑、连续松弛再投影或完整多层 MiniLM backbone）与更有判别力的监督（排序/列表式目标、hard-negative mining、数据增强），并用本节的逐对显著性报告与多 seed 分布验收。

### 10.3 低秩结构编辑：连续松弛 + 行 absmean 三值投影

为验证“更强结构参数化能否突破 held-out 瓶颈”，新增 `--edit-space lowrank`（`lowrank_args.rs` / `lowrank.rs` / `lowrank_report.rs`）与参数 `--lowrank-rank`（默认 64）、`--lowrank-steps`（100）、`--lowrank-lr`（0.01）、`--lowrank-weight-decay`（1.0）；单切分限定 `--cv-folds 0 --guard-keep off`，报告写入 `config.lowrank` 与顶层 `lowrank` 摘要。

- **方法**：在 `query` 单层的三值权重 `W_int` 上引入连续低秩增量 `W_eff = W_int + U V^T`（`U,V ∈ R^{384×r}`），句子预激活为 `pre_base + X V U^T`，以 `tanh(z/10)` 得到松弛隐藏向量后计算 pair cosine 与对称 margin 的 softplus 损失（margin buffer 0.05、loss scale 20、初始 `U~N(0,0.05)`、`V~N(0,0.5)`）；全量 train、AdamW decoupled weight decay 训练 100 步，再对 `W_eff` 每行按 absmean 重新三值化（`trunc` 语义）并通过 `Patch::apply` 写回，最后走精确 forward、外部 `--eval-pairs` 审计与逐对 McNemar/bootstrap 显著性报告。随机数完全由 `--seed` 决定，同机同 seed 可复现；无梯度裁剪与学习率调度。
- **协议与选型**：训练只用官方 STS-B train（5749 对），validation（1500 对）作选型/审计，test（1379 对）仅作确认；baseline wrong 为 train 1300 / validation 238 / test 242。Rust 粗筛（seed 7,11；探索阶段同时记录 val/test）中，`rank=64, wd=1.0, lr=0.01` 的 validation 为 208/196（均值 202.0，test 211/206），`rank=128, wd=1.0, lr=0.01` 的 validation 为 208/195（均值 201.5，test 231/218），`rank=96, wd=1.0, lr=0.01` 为 214/199（test 217/217），`rank=64, wd=2.0, lr=0.01` 为 209/199（test 208/221），`rank=48, wd=1.0, lr=0.01` seed 7 为 215（test 226）。rank 64 与 128 的 validation 基本持平，按更低秩/更少容量口径固定 `rank=64, wd=1.0, lr=0.01, steps=100`；需诚实说明：超参在早期 Python 原型探索时已同时看过 validation/test，Rust 粗筛也记录了 test，因此下面的 test 结果不是完全未触碰的预注册确认，只作 10 seed 稳定性证据。
- **10 seed 官方切分结果**（seed 7,11,23,37,53,71,89,101,131,151；固定 `rank=64, steps=100, lr=0.01, wd=1.0`；`margin_buffer=0.05`，官方 train 5749 / test 1379 + validation 1500）：

| seed | train wrong | validation wrong | test wrong | test fixed/regressed | test McNemar p | changed trits |
|---|---|---|---|---|---|---|
| 7 | 354 | 208 | 211 | 80 / 49 | 0.0080 | 54,984 |
| 11 | 360 | 196 | 206 | 96 / 60 | 0.0049 | 55,176 |
| 23 | 356 | 200 | 221 | 89 / 68 | 0.1102 | 55,262 |
| 37 | 337 | 211 | 220 | 92 / 70 | 0.0987 | 55,226 |
| 53 | 336 | 209 | 211 | 93 / 62 | 0.0157 | 55,684 |
| 71 | 346 | 195 | 225 | 83 / 66 | 0.1898 | 54,967 |
| 89 | 378 | 211 | 219 | 100 / 77 | 0.0979 | 55,117 |
| 101 | 346 | 234 | 242 | 80 / 80 | 1.0000 | 55,020 |
| 131 | 323 | 215 | 211 | 91 / 60 | 0.0144 | 55,545 |
| 151 | 340 | 198 | 227 | 87 / 72 | 0.2668 | 54,719 |
| 均值±SD | 347.6±15.3 | 207.7±11.6 | 219.3±10.5 | 89.1 / 66.4 | — | 55,170±283 |

  - **汇总**：validation 10/10 改善，平均 delta -30.3 对（seed 均值 bootstrap 95% CI [-36.7, -23.1]，符号检验 p=0.0020）；test 9/10 改善、1 平、0 变差，平均 delta -22.7 对（-1.65 个百分点，seed 均值 bootstrap 95% CI [-28.5, -16.1]，符号检验 p=0.0039）。逐 seed exact McNemar 仅 4/10 个 seed 单独 p<0.05（其余无显著，seed 101 持平），但跨 seed 的均值与符号检验已构成明确、可复现的 held-out 改善。10 seed 测试集累计 fixed/regressed 为 891/664（净 +227 对），validation 为 1036/733（净 +303 对；按累计 discordant 对计为描述性汇总，不当作独立样本检验）。
  - **结构与成本**：每 seed 平均改变 55,170 / 147,456 个 trit（37.4%），远非稀疏局部补丁；低秩连续松弛 + 强 weight decay 的效果来自整层权重协同重排后再投影，而非少量坐标翻转。release 单 seed 约 34 s（2 核 CPU），无 guard/certificate（报告 `certificate.certified=false`，`allow=0`、`edit/patch=null`）。
  - **与旧方法对比**：同协议下整行清零/取反（10.2 节）test 242→239（p=0.749，噪声），单坐标/束搜索 10 seed 平均 +0.1~+1.7 对；低秩结构编辑把 test 均值降到 219.3（-22.7 对）且 9/10 seed 改善，首次越过“统计显著 held-out 泛化”门槛。但只覆盖单层 `query`、单一 STS-B 切分、`threshold=0.5`；§10.4 补了块对角低秩，但块行/带状/选择块等其他 block 形式、多层 backbone、CV 显著性与嵌套超参选择仍未做，不能外推为未证栏之外的能力。

### 10.4 块对角低秩结构编辑：块稀疏参数化 + 行 absmean 三值投影

为验证“更稀疏的结构参数化能否以更少参数与更少 trit 改动取得 held-out 提升”，新增 `--edit-space block` 与 `--block-count`（默认 4）、`--block-rank`（8）、`--block-steps`（100）、`--block-lr`（0.01）、`--block-weight-decay`（1.0）；单切分限定 `--cv-folds 0 --guard-keep off`，报告写入 `config.block` 与顶层 `block` 摘要。

- **方法**：把 `query` 的 384×384 增量矩阵 `ΔW` 按行列切成 `G×G` 个 `B×B` 块（`G=4, B=96`），只允许对角块非零：`ΔW = block_diag(U_1 V_1^T, …, U_G V_G^T)`，其中 `U_g,V_g ∈ R^{96×8}`；句子预激活为 `pre_base + [x_g V_g U_g^T]_g`，沿用低秩版的 `tanh(z/10)` 松弛、对称 margin softplus、AdamW（100 步、`lr=0.01`、`weight_decay=1.0`）、全量 train 与最后整行 absmean 三值投影。参数量 `G·2Br = 6,144`（dense `lowrank` rank 64 的 49,152 的 1/8），块对角矩阵的秩上界 `G·r = 32`；随机数完全由 `--seed` 决定，同机同 seed 可复现（seed 7 重跑除 `elapsed_ms` 外 JSON 完全一致）。
- **协议与选型**：仅用 validation（seed 7/11）筛块配置：`G=4,r=8` 为 205/216，`G=4,r=16` 为 212/215，`G=2,r=32` 为 203/228，`G=8,r=4` 为 216/222；按验证稳定性与更少参数/改动固定 `G=4, r=8`，筛选阶段未读取 test 指标。需诚实说明：同一官方 test 已在 §10.3 低秩研究中被看过，因此这里的 test 仍不是项目级未触碰的预注册确认，只作多 seed 稳定性证据；baseline wrong 为 train 1300 / validation 238 / test 242。
- **10 seed 官方切分结果**（seed 7,11,23,37,53,71,89,101,131,151；固定 `block_count=4, rank=8, steps=100, lr=0.01, wd=1.0`；官方 train 5749 / test 1379 + validation 1500）：

| seed | train wrong | validation wrong | test wrong | test fixed/regressed | test McNemar p | changed trits |
|---|---|---|---|---|---|---|
| 7 | 986 | 205 | 233 | 61 / 52 | 0.4519 | 15,015 |
| 11 | 1004 | 216 | 225 | 61 / 44 | 0.1180 | 15,004 |
| 23 | 974 | 213 | 221 | 59 / 38 | 0.0417 | 14,942 |
| 37 | 1010 | 215 | 227 | 62 / 47 | 0.1797 | 15,358 |
| 53 | 978 | 213 | 221 | 62 / 41 | 0.0482 | 14,965 |
| 71 | 1006 | 210 | 233 | 57 / 48 | 0.4351 | 14,721 |
| 89 | 992 | 218 | 223 | 60 / 41 | 0.0728 | 14,806 |
| 101 | 1024 | 217 | 217 | 64 / 39 | 0.0176 | 14,773 |
| 131 | 1000 | 205 | 235 | 65 / 58 | 0.5887 | 14,829 |
| 151 | 996 | 208 | 227 | 61 / 46 | 0.1756 | 15,280 |
| 均值±SD | 997.0±15.2 | 212.0±4.8 | 226.2±6.0 | 61.2 / 45.4 | — | 14,969±210 |

  - **汇总**：validation 10/10 改善，平均 delta -26.0 对（seed 均值 bootstrap 95% CI [-28.9, -23.3]，符号检验 p=0.00195）；test 10/10 改善、0 平、0 变差，平均 delta -15.8 对（-1.15 个百分点，seed 均值 bootstrap 95% CI [-19.2, -12.2]，符号检验 p=0.00195）。逐 seed exact McNemar 仅 3/10 个 seed 单独 p<0.05（seed 23/53/101）。10 seed 测试集累计 fixed/regressed 为 612/454（净 +158 对），validation 为 705/445（净 +260 对；按累计 discordant 对计为描述性汇总，不当作独立样本检验）。
  - **结构与成本**：每 seed 平均改变 14,969 / 147,456 个 trit（10.15%），四个行块的改动计数均值约为 3892 / 3691 / 3922 / 3463，基本均衡；注意 `ΔW` 只在对角块非零，但最终整行 absmean 重新量化会移动行阈值，因此改变的 trit 不保证严格落在线对角块内。release 单 seed 约 22 s（2 核 CPU），无 guard/certificate（`certificate.certified=false`，`allow=0`、`edit/patch=null`）。
  - **与 dense lowrank 对比**：dense `lowrank` rank 64 用 49,152 参数、平均改动 55,170 trit（37.4%），test 均值 219.3（-22.7 对，9/10 改善）；块对角用 6,144 参数（1/8）与 14,969 trit 改动（约 27%）取得 test 均值 226.2（-15.8 对，10/10 改善）。块对角更参数/编辑高效且 seed 方向更一致，但平均 held-out 收益仍小于 dense lowrank；两者都只覆盖单层 `query` 与单一 STS-B 切分/阈值，不能外推为一般 block 编辑或跨数据集能力。

## 11. 未证栏

- 只测了 `all-MiniLM-L6-v2`、第 16 节 `all-MiniLM-L12-v2` 与第 17 节
  `BAAI/bge-small-en-v1.5` 的 384 维 `query` 单层；未测完整 6/12 层学生、未测
  BitNet b1.58 或更大模型，也未做层 0 输入导出（`export_bert6.py` 路线未用）。
- 已做全候选/策略预筛束搜索与多步对照（第 5 节），并补仅偏置、top-32 双坐标联合与
  query 层非三值线性微调基线（第 10 节）；但仍未做完整 6 层 MiniLM backbone 全量
  微调、监督式/梯度式提议器、bias+weight 联合编辑或 pair 全空间/更大 pool 扫描。
  束搜索也只测了 `horizon=1/2`、`beam_width=1/4/16` 与少量窗口，没扫联合网格或更长 horizon。
- 共享策略只在合成 4→8→1 两处破坏任务上训练，未在 STS 上微调；第 5/6/7 节的 16 维
  特征映射是单层近似（activation/column 统计用 train/fit 句向量，未测 test 统计泄漏边界）。
- 保持集硬约束与 CV 测了 `off|train|all|val`、5 折、seed 7/11/23 主配置和 seed 7
  大窗口/32 步；单切分已在第 10.2 节补逐对 McNemar / bootstrap 显著性检验与 10 seed
  复核，但 CV 仍未接显著性检验，也未测 2/10 折、重复 CV 或嵌套超参选择。
- 软惩罚测了单切分三 seed 的 `P`/`M`/组合网格与 5 折 CV 的少量组合（`P=0.5/1/2`、
  `M=0.5,P=0.5`、`M=0.05,P=1` 等），未做完整联合网格、自适应/退火惩罚或与
  `horizon`/`beam_width` 的交互；margin 软模式下 test 回归仍存在，不能声称软惩罚已
  解决泛化边界。`val` 是 train 内 validation 保持集（用 val 标签过滤），不是独立
  测试集，不能当泛化结论。第 10.1 节把 `margin_sym` 的 buffer 扫到 0.06..0.2，但只
  在官方切分单 seed 上观察，未做多 seed 分布、置信区间或显著性检验；fold-robust、
  activation churn、margin-drop、CV 集成、validation 早停等只作为探索性实验，未进入
  正式 CLI，不能作为已证能力。第 10.2 节的 `--edit-space row` 只测了整行清零/取反、
  官方切分 seed 7 与无 guard 的确定性重复；第 10.3/10.4 节补了单层 `--edit-space lowrank` 与 `--edit-space block`
  的连续低秩松弛 + 行 absmean 投影与 10 seed 显著性；第 12 节在运行前冻结协议，
  用此前未进入本项目评估的 STS12/STS13 外部 test 对 block `G=4,r=8` 与 lowrank
  `rank=64` 做 10 seed 预注册确认（训练仍只用官方 STS-B train，外部标签不参与
  训练/选型）；但仍未测块行/带状/选择块等其他 block 形式、其他低秩参数化（如共享基/稀疏因子）、
  STS12/STS13 之外的更多外部数据集或阈值、CV 显著性、嵌套超参选择或完整多层 backbone；
  `row`/`lowrank`/`block` 模式均忽略 beam/horizon/ranker、暂不接软惩罚，`lowrank`/`block` 只在
  `--cv-folds 0 --guard-keep off` 下运行（STS-B 官方 test 与超参探索的边界仍见第 10 节），10 seed 复核只覆盖 legacy 与 `margin_sym` 0.05/0.1 三配置，仍属探索性
  证据，不能据此声称任何配置已解决 held-out 泛化；额外 train+validation 监督也只跑
  了 3 seed。
- 第 10 节原切分为同一 STS split 随机切分，不是跨领域 held-out；第 10.1 节改用官方
  STS-B train/test 切分，仍限于 `all-MiniLM-L6-v2` 单层 `query` 与 `threshold=0.5`，
  未做跨数据集联合训练或模型选择；第 13 节仅对冻结预测做阈值重判，未重训、未换特征，
  也未把阈值选择纳入正式协议，不能把单次 test -1/-3 当作泛化已解决。
- `--guard-terminal-zero` 只测了 STS-B 单切分三 seed 与 5 折 CV 少量组合，未测
  其他 horizon/beam 网格、随机 ranker 或更长步数；`--eval-pairs` 仅单切分后审计，
  未接入 CV、未参与搜索/早停，也未做多外部集合的联合选择或预注册审计协议。
- 外部审计除 STS-B validation、原 test 的反转切分与 SICK-R 两个外部面外，第 12 节
  补了 STS12/STS13 两个英文 STS 外部 test 的 10 seed 预注册确认；结论仍限于
  `all-MiniLM-L6-v2` 单层 `query` 与 `threshold=0.5`，未测其他句向量模型、更多
  外部数据集、多 seed 网络初始化或完整多层；基础编码模型预训练语料是否接触过这些
  STS 文本未审计，不能外推成完全未见文本或跨领域泛化已解决。第 13 节补了阈值网格
  探索（0.20–0.80，步长 0.05）与仅用 train 选阈值的校准读数：固定 0.5 的四组
  10/10 seed 改善可复现，0.20–0.55 内仍为 10/10 改善，但高阈值会令收益消失或反转，
  且 train 选阈值并非稳定收益（见第 13 节）；该分析是探索性事后重判，网格较粗、
  未预注册、未做嵌套 CV 或显著性多重校正，不能当作已解决阈值校准。第 14 节补了
  0.20–0.80 步长 0.01 细网格、Holm/BH/精确 sign-flip maxT 多重校正与官方
  STS-B train 内 5×3 嵌套 CV：四个细网格峰值通过 exact maxT（p=0.00195）但
  Holm 校正下 10 seed 无任何阈值显著；嵌套 CV 使 final vs baseline OOF 优势从
  +128.3/+180.0 收窄到 +28.0/+48.7，并显示 train 选阈值约 0.56–0.58 受 24.5%
  positive 先验主导，无法解决外部标签先验漂移（仍见第 14 节与第 14.4 节边界）。
  第 15 节补了未触碰 STS14/STS15（3,750/3,000 对）的探索性预注册评估：固定 0.5
  仍 10/10 seed 正向（block +118.1/+33.9，lowrank +340.4/+106.6）；balanced
  阈值提高 balanced accuracy 但常牺牲原始 wrong；Platt 改善 Brier 而 ECE 混合；
  朴素 Saerens EM 先验校正因分数分布偏移严重低估目标 positive 率（估计 0.075–0.225
  vs 真实 0.227–0.296），反而恶化 baseline，不能当作阈值校准已解决（§15.3）。
  第 16 节补了第二 backbone `all-MiniLM-L12-v2` 的跨模型复验：STS14/STS15
  fixed 0.5 四组仍 10/10 seed 正向（block +148.8/+46.9，lowrank
  +350.4/+131.5），但 STS14/STS15 标签已在第 15 节暴露，不是新的未触碰确认，
  且仍限 layer 0 单层 `query`、mean pooling 与同一 MiniLM 家族，不能外推为
  多层/完整 backbone 或其他模型家族泛化已解决（§16.3）。
  第 17 节补了跨模型家族 `BAAI/bge-small-en-v1.5`（CLS pooling）复验：
  STS14/STS15 fixed 0.5 四组仍 10/10 seed 正向（block +117.2/+109.7，lowrank
  +291.8/+166.4），但 BGE 上 fixed 0.5 的 balanced accuracy 并非普遍改善，
  且 STS14/STS15 标签已暴露，不是新的未触碰确认；仍限 layer 0 单层 `query`、
  同评测集与未做逐对显著性闭环，不能外推为通用模型泛化已解决（§17.3）。
  第 18 节补了未触碰 STS16（1,186 对，positive 32.0%）的三模型评估：fixed 0.5
  raw wrong 六组均正向（L6 +5.5/+18.2、L12 +10.2/+23.4、BGE +25.1/+25.2），
  但幅度远小于 STS14/STS15，L6 block 仅 8/10 seed（p=0.1094）；balanced
  accuracy 五降一微升，新增 `platt_quantile` 与 `bootstrap_balanced` 均未同时
  改善 raw wrong 与 balanced accuracy，先验漂移仍是缺口（§18.3）。
  第 19 节补了 STS14/STS15 的逐对显著性闭环：fixed 0.5 12 组 pair-level 置换
  经 Holm 全部显著（Holm p≤0.00385），5 规则×12 组次家族 Holm 57/60、BH
  58/60 显著；跨模型配对只在部分数据集/方法上显著且排序随数据集和方法翻转，
  仍不能做整体模型排序（§19.3）。第 20 节补了同模型 BGE mean vs CLS
  pooling 消融：mean 的 fixed 0.5 raw wrong 改善四组均大于 CLS（+182.0/+365.1/
  +154.5/+207.1 vs +117.2/+291.8/+109.7/+166.4），但主要来自更差 baseline，
  final wrong 三组仍高于 CLS；两种 pooling 的 balanced accuracy 都三降一微升，
  未解决 raw wrong 与 balanced accuracy 的工作点冲突（§20.3）。
  第 21 节补了类别均衡正配对加权（`--positive-weight`，w≈3.0889）的 60 个 STS16
  探索性 run：lowrank 三模型 fixed 0.5 final wrong 再降 +3.3/+4.3/+8.0，
  balanced accuracy +0.0057/+0.0048/+0.0085（L6/BGE 符号 9/10，p=0.0215），
  但 block 基本无效（+2.5/+0.5/−0.6 与 +0.0031/+0.0002/+0.0016），BGE
  lowrank 的 balanced accuracy 仍低于 baseline（0.8157 vs 0.8242），类别加权
  只能缓解、不能普遍解决工作点冲突（§21.2）。
  第 22 节补了 L6 block 的层源扫描（layer 0/1/3/5 各 10 seeds，STS16）：
  layer 1/3/5 raw wrong 改善均正向（+3.7/+12.1/+4.2），layer 3 最大且 10/10
  （p=0.00195，final balanced 0.7948 高于自身 baseline 0.7915），但 final
  wrong 202.9 仍略高于 layer 0 的 201.5；layer 5 final wrong 194.8 最低但
  baseline 也最低；层源未形成支配性最优，只说明 layer 0 不是唯一正向层，且
  仍限单层替换（§22.2）。
  第 23 节补了多层 query 坐标下降编辑（`--query` 逗号分隔多层，L6 layer 0→3、
  block、STS16、10 seeds）：多层 run 相对自身基线 10/10 改善（fixed 0.5
  +17.8，balanced 0.6026→0.6210），但顺序堆叠 query 已把 baseline wrong 拉到
  311.0（单层 layer 0 为 207.0），final 293.2 比单层 201.5 差 91.7 个且 balanced
  低 0.1740；该实现是负结果，不能替代真实 Transformer 多层语义（§23.2）。
  第 24 节补了 STS14/STS15 跨 backbone 探索性回测（L6/L12/BGE、各 10 seeds）：
  layer 3 block 的 raw wrong 改善在 6/6 模型×数据集格子均 10/10 复现（L6
  +110.4/+47.9、L12 +92.5/+40.7、BGE +139.4/+141.0），但相对 layer 0 的绝对
  final 优势只在 L6 明显（−23.3/−3.0），L12/BGE 为混合或更差（BGE STS15
  +19.7 个 wrong、0/10 更好），balanced 四组下降；类别加权 lowrank 相对未
  加权在 6/6 格子 final wrong 少 23.9–49.7（5 格 10/10、L12 STS15 9/10）、
  balanced +0.0196–0.0268（6/6 格 10/10），且六组 final balanced 均高于自身
  baseline；仍限单层、已暴露标签与探索性证据（§24.5）。
- 已把真实 `judge`/fallback `label_of` 与 fast 路径统一为精确平方阈值，SICK-R 三 seed
  `baseline_guard_regressions` 均为 0 且 combo+tz 可正常开走；但 SICK-R 自身切分仍以
  train 改善为主、test 混合（硬 margin +3/+5/+8、combo +4/-1/+1），外部审计仍带
  22–31 个 SICK-R 回归；结论仍限单层 `query`、`threshold=0.5`、单一数据集切分。
- 没有把该闭环接入 CLI/MCP；目前只作为 release example 复算。
## 12. 外部未触碰 STS 预注册确认协议（先冻结）

第 10.3/10.4 节的官方 STS-B test 已在前期探索中多次观察，不能充当项目级未触碰确认。
为回答这一外部效度缺口，在运行任何外部数据集推理之前，先把下列协议冻结在仓库中；
`scripts/sts_external_prereg.py` 只是该协议的复算入口，外部结果出来前不得据其结果修改
数据集、模型、超参、种子或成功标准。

- **外部数据集（全部英文 MTEB STS，未参与本项目的模型选择或超参调参）**：
  - 主确认集：`mteb/sts12-sts` 的 `test` split（3,108 对）；
  - 重复集：`mteb/sts13-sts` 的 `test` split（1,500 对）。
  两者均用 `export_sts_embeddings.py` 以 `sentence-transformers/all-MiniLM-L6-v2`
  mean pooling + L2 normalize 导出，`score >= 4.0` 为 positive，学生相似度阈值固定
  `0.5`。诚实边界：这表示“本项目编辑流程未看过外部标签”，不等于基础编码模型预训练
  语料完全没接触过这些文本或 STS 数据。
- **训练与评估隔离**：训练 pairs 固定为官方 STS-B `train`（5,749 对），从既有
  `sts_train_embeddings.json` 读取；评估用 `--pairs` 指向外部数据集、`--all-test`
  把外部全部样本作为 test，外部标签不参与训练、早停或超参选择。`--guard-keep off`。
- **冻结方法与种子**：比较 baseline、块对角低秩 `--edit-space block`（`blocks=4,
  rank=8, steps=100, lr=0.01, weight_decay=1.0`，6,144 参数）与 dense 低秩
  `--edit-space lowrank`（`rank=64, steps=100, lr=0.01, weight_decay=1.0`，49,152
  参数），其余默认 `margin_buffer=0.05`。种子固定为 10 个：
  `7, 11, 23, 37, 53, 71, 89, 101, 131, 151`，与第 10 节的种子列表一致，但不依据
  外部结果挑选。
- **终点与统计**：
  - 主终点（确认性）：STS12 上 block 的 10-seed 平均改善 `baseline_wrong -
    final_wrong`；同时报告 seed 均值 bootstrap 95% CI、双侧符号检验 p 值、改善/持平/
    变差 seed 数、逐 seed exact McNemar p 值、fixed/regressed 总数与 changed trits。
  - 次要终点：STS12 上 lowrank 的同一组读数；STS13 上 block 作为同协议重复；STS13
    上 lowrank 作为探索性对照。所有方向的结果（包括负结果）都完整报告，不做事后
    切换主终点或选择性删 seed。
  - 预注册成功判据（描述性）：主终点平均改善 > 0，且 seed 级 bootstrap 95% CI 下界
    > 0、双侧符号检验 p < 0.05。其余终点按同一口径展示，不因多重比较而宣称确认性显著。
- **复算命令**：
  `python3 scripts/sts_external_prereg.py export --data-dir <miniLM-sts>`
  导出外部嵌入；
  `python3 scripts/sts_external_prereg.py run --data-dir <miniLM-sts> --out-dir <dir>`
  逐 seed 运行并写原始 JSON；
  `python3 scripts/sts_external_prereg.py summarize --out-dir <dir>` 汇总上述统计。
- **冻结后纪律**：若运行中发现协议缺陷，只能记录为事后偏离并在结果节单列；本节的
  数据集、方法、种子与主终点不再改动。

### 12.1 预注册确认结果（协议冻结提交 `ae557e696` 之后运行）

按第 12 节冻结协议导出并运行：STS12 `test` 3,108 对（score>=4.0 为 positive：
1,498 / 3,108），STS13 `test` 1,500 对（positive 326 / 1,500）；训练 pairs 固定为
官方 STS-B train 5,749 对，`--all-test --guard-keep off`，baseline wrong 分别为
STS12 850 / 3,108、STS13 280 / 1,500。原始报告位于实验数据目录
`exp_external_prereg/{sts12,sts13}_{block,lowrank}_s*.json`，汇总为 `summary.json`。
事后只修复汇总脚本对 lowrank `params` 字段的补算（原报告摘要无该字段，首次汇总显示
0，现按冻结 rank=64 显示 49,152）；该修复不改变任何预测、指标或统计，协议本身未改。

| 数据集（pairs） | 方法（params） | baseline wrong | final wrong（mean±SD） | 平均改善 pairs（mean±SD） | 改善 pp | seed 均值 bootstrap 95% CI | 双侧符号检验 p | 改善 seeds | 逐 seed McNemar p<0.05 |
|---|---|---:|---:|---:|---:|---|---:|---:|---:|
| STS12 (3,108) | block (6,144) | 850 | 815.0±13.5 | 35.0±13.5 | 1.13 | [26.8, 42.7] | 0.00195 | 10/10 | 5/10 |
| STS12 (3,108) | lowrank (49,152) | 850 | 722.7±11.6 | 127.3±11.6 | 4.10 | [120.8, 134.7] | 0.00195 | 10/10 | 10/10 |
| STS13 (1,500) | block (6,144) | 280 | 234.8±5.6 | 45.2±5.6 | 3.01 | [42.0, 48.5] | 0.00195 | 10/10 | 10/10 |
| STS13 (1,500) | lowrank (49,152) | 280 | 170.4±11.2 | 109.6±11.2 | 7.31 | [103.1, 116.1] | 0.00195 | 10/10 | 10/10 |

主终点 STS12 block 的逐 seed 读数（seed 7,11,23,37,53,71,89,101,131,151）：

| seed | baseline wrong | final wrong | 改善 | fixed / regressed | exact McNemar p | changed trits |
|---|---:|---:|---:|---:|---:|---:|
| 7 | 850 | 818 | 32 | 177 / 145 | 0.0839 | 15,015 |
| 11 | 850 | 845 | 5 | 168 / 163 | 0.8260 | 15,004 |
| 23 | 850 | 806 | 44 | 171 / 127 | 0.0126 | 14,942 |
| 37 | 850 | 811 | 39 | 184 / 145 | 0.0360 | 15,358 |
| 53 | 850 | 820 | 30 | 172 / 142 | 0.1016 | 14,965 |
| 71 | 850 | 818 | 32 | 166 / 134 | 0.0733 | 14,721 |
| 89 | 850 | 814 | 36 | 170 / 134 | 0.0445 | 14,806 |
| 101 | 850 | 793 | 57 | 184 / 127 | 0.0015 | 14,773 |
| 131 | 850 | 820 | 30 | 184 / 154 | 0.1146 | 14,829 |
| 151 | 850 | 805 | 45 | 172 / 127 | 0.0108 | 15,280 |

- **主终点达成**：STS12 上 block 10/10 seed 改善，平均改善 35.0 对（1.13 个百分点），
  seed 级 bootstrap 95% CI 下界 26.8 > 0，符号检验 p=0.00195；逐 seed exact McNemar
  有 5/10 单独 p<0.05。block 的 changed trits 均值在两个外部集上均为 14,969，与
  STS-B 相同（训练 seed/配置固定），单 seed 均值耗时 STS12 25.3 s、STS13 23.6 s。
- **次要与重复终点同向**：STS12 上低秩平均改善 127.3 对（4.10pp，10/10 seed 改善，
  10/10 逐 seed McNemar p<0.05）；STS13 上 block 平均改善 45.2 对（3.01pp，10/10
  seed 改善，逐 seed p<0.05），lowrank 平均改善 109.6 对（7.31pp，10/10 seed 改善，
  逐 seed p<0.05）。STS12 block/lowrank 的累计 fixed/regressed 为
  1,748/1,398 与 3,264/1,991，STS13 为 791/339 与 1,503/407，均为逐 seed 汇总的
  描述性读数，不把累计对数当独立样本检验。
- **边界**：这组结果补上了“官方 STS-B test 已被看过、非未触碰预注册确认”的外部效度
  缺口，且没有把外部标签用于训练或选型；但仍限于 `all-MiniLM-L6-v2` 单层 `query`、
  固定 `threshold=0.5`、两个英文 STS 数据集与从 STS-B 冻结的超参，没有 guard /
  certificate 或 CV；`all-MiniLM-L6-v2` 预训练语料是否见过 STS12/STS13 文本没有
  审计。因此可以说“在这两个外部 STS test 上按预注册协议复现了 held-out 改善”，
  不能说已解决任意数据集、阈值、多层 backbone 或完全未见文本的泛化。阈值固定
  0.5 的敏感性在第 13 节做了探索性重判分析，不属于本节预注册确认。

## 13. 阈值敏感性与 train 校准阈值评估（探索性）

第 12 节的预注册确认仍固定 `threshold=0.5`。为回答“结论是否只是 0.5 这一个阈值
的结果”，本节在不重训、不改变任何冻结超参和优化目标的前提下，对第 12 节同一批
40 个 run（STS12/STS13 × block/lowrank × 10 seed，训练 pairs 固定为官方 STS-B
train，`--all-test --guard-keep off`）做后处理式阈值重判。该节是**探索性再分析**，
不属于第 12 节预注册确认：网格在查看 seed 7 的单次 smoke 输出后没有再调整，但
确实不是运行前冻结的协议；结论按探索性证据解读。

- **实现**：`sts_beam_loop` 新增 `--eval-thresholds`（最多 64 个，取值须在
  `(0,1]`，逗号分隔），只在 `block`/`lowrank` 单切分报告中输出
  `threshold_sweep` 字段。训练结束后，对 baseline 与最终网络各一次前向，以精确
  `i64` 点积与平方范数缓存每个 pair 的分数，再对每个阈值用平方阈值
  `predicted_positive` 重新判正负；不重新训练，也不改变 `threshold=0.5` 下的
  baseline/final 指标。`train_selected` 只在官方 STS-B train 上选使 wrong 最小的
  阈值；平手时先取离训练阈值 `0.5` 最近者，再取更小阈值。`oracle_test_diagnostic`
  在外部 test 标签上事后挑最优阈值，只作诊断，不能作为有效模型选择。
- **阈值网格**：`0.20, 0.25, 0.30, 0.35, 0.40, 0.45, 0.50, 0.55, 0.60, 0.65,
  0.70, 0.75, 0.80`（步长 0.05）。原始 40 个报告位于
  `exp_external_prereg_sweep/{sts12,sts13}_{block,lowrank}_s*.json`，汇总为
  `summary.json`。复算命令：
  `python3 scripts/sts_threshold_sweep.py run --data-dir <miniLM-sts> --out-dir <dir> --binary target/release/examples/sts_beam_loop`
  与 `python3 scripts/sts_threshold_sweep.py summarize --out-dir <dir>`。

### 13.1 固定 0.5 复现

在加入阈值重判路径后，固定 `threshold=0.5` 的固定预测读数与第 12.1 节逐项一致
（说明重判代码没有改变原指标）：

| 数据集（pairs） | 方法（params） | baseline wrong | final wrong（mean±SD） | 平均改善±SD | 改善 pp | 95% CI | 符号检验 p | 改善 seeds |
|---|---|---:|---:|---:|---:|---|---:|---:|
| STS12 (3,108) | block (6,144) | 850 | 815.0±13.5 | 35.0±13.5 | 1.13 | [26.8, 42.7] | 0.00195 | 10/10 |
| STS12 (3,108) | lowrank (49,152) | 850 | 722.7±11.6 | 127.3±11.6 | 4.10 | [120.8, 134.7] | 0.00195 | 10/10 |
| STS13 (1,500) | block (6,144) | 280 | 234.8±5.6 | 45.2±5.6 | 3.01 | [42.0, 48.5] | 0.00195 | 10/10 |
| STS13 (1,500) | lowrank (49,152) | 280 | 170.4±11.2 | 109.6±11.2 | 7.31 | [103.1, 116.1] | 0.00195 | 10/10 |

### 13.2 阈值敏感性

下表每个单元格是 10 个 seed 的 `baseline_wrong - final_wrong` 均值，括号内为
`改善/持平/变差` 的 seed 数；各 run 的 bootstrap 95% CI 与符号检验 p 完整见
`summary.json`。改善为正表示 final wrong 更少。

| 阈值 | STS12 block Δ (改善/平/变差) | STS12 lowrank Δ | STS13 block Δ | STS13 lowrank Δ |
|---:|---:|---:|---:|---:|
| 0.20 | +63.9 (10/0/0) | +152.2 (10/0/0) | +86.5 (10/0/0) | +138.3 (10/0/0) |
| 0.25 | +73.6 (10/0/0) | +197.9 (10/0/0) | +102.3 (10/0/0) | +169.6 (10/0/0) |
| 0.30 | +80.5 (10/0/0) | +242.4 (10/0/0) | +103.7 (10/0/0) | +192.5 (10/0/0) |
| 0.35 | +96.1 (10/0/0) | +293.6 (10/0/0) | +111.6 (10/0/0) | +207.8 (10/0/0) |
| 0.40 | +127.3 (10/0/0) | +318.9 (10/0/0) | +91.9 (10/0/0) | +188.7 (10/0/0) |
| 0.45 | +99.0 (10/0/0) | +251.4 (10/0/0) | +54.9 (10/0/0) | +147.3 (10/0/0) |
| 0.50 | +35.0 (10/0/0) | +127.3 (10/0/0) | +45.2 (10/0/0) | +109.6 (10/0/0) |
| 0.55 | +26.5 (10/0/0) | +53.8 (10/0/0) | +10.7 (10/0/0) | +41.1 (10/0/0) |
| 0.60 | -6.3 (3/1/6) | -23.1 (1/0/9) | -2.1 (3/1/6) | +10.4 (10/0/0) |
| 0.65 | -43.1 (0/0/10) | -71.3 (0/0/10) | +1.6 (6/2/2) | +3.0 (8/1/1) |
| 0.70 | -24.8 (0/0/10) | -43.6 (0/0/10) | -2.1 (1/0/9) | -5.7 (0/0/10) |
| 0.75 | -13.2 (0/0/10) | -19.7 (0/0/10) | -2.1 (0/2/8) | -4.3 (0/0/10) |
| 0.80 | -2.8 (1/1/8) | -1.7 (2/1/7) | +0.2 (3/5/2) | -0.3 (4/0/6) |

- **主读数**：在 `0.20–0.55` 的整个区间里，四组（STS12/STS13 × block/lowrank）
  全部 10/10 seed 改善；STS13 lowrank 到 `0.60` 仍为 10/10 改善（+10.4），`0.65`
  仍有 8/10 改善（+3.0）。因此固定 `0.5` 的结论不是只在 0.5 恰好成立；但**不能**
  说“所有阈值下都改善”：STS12 两组在 `0.60` 已不再稳定改善，`0.65` 起四组大多
  转为变差（例如 STS12 block `0.65` 为 -43.1，0/0/10；STS12 lowrank `0.65` 为
  -71.3，0/0/10）；STS13 lowrank 在 `0.70` 转负（-5.7，0/0/10），STS13 block 在
  `0.70–0.75` 转负（均 -2.1），`0.80` 回到约 0（+0.2，3/5/2）。高阈值下 final
  的正例变少，编辑收益明显收窄、消失或反超。
- **网格内峰值（仅描述性，不是可选模型）**：按各阈值 10-seed 平均改善取最大值，
  STS12 block 在 `0.40` 为 +127.3（bootstrap 95% CI [120.1, 134.3]），STS12
  lowrank 在 `0.40` 为 +318.9（[314.3, 323.2]）；STS13 block 在 `0.35` 为
  +111.6（[109.5, 113.8]），STS13 lowrank 在 `0.35` 为 +207.8（[201.7, 214.3]），
  四个峰值均为 10/10 seed 改善。因为这里用到了外部 test 标签来“挑最好的阈值”，
  峰值数字只能作为敏感性上界诊断，不能当作阈值调参后的确认性结果；同样，
  峰值的 bootstrap CI 只覆盖 seed 采样波动，不覆盖网格选择。
- **阈值偏移方向**：把外部 test 上的逐 seed 最优阈值作为 oracle 诊断，baseline 在
  STS12 四组都选 0.50（wrong 850），在 STS13 四组都选 0.55（wrong 250）；final
  的最优阈值移到约 0.40–0.55（STS12 block 全为 0.45、wrong 781；STS12 lowrank
  0.40–0.45、wrong 622.3；STS13 block 0.50/0.55、wrong 234.1；STS13 lowrank
  0.45/0.50、wrong 160.9）。即结构编辑不仅降低 wrong，也把最优判定工作点向更低
  相似度阈值移动；继续沿用固定 0.5 会低估或高估其收益，具体方向取决于数据/方法。

### 13.3 仅用 train 标签选阈值（train 校准）

对每个 run 独立在官方 STS-B train 上选阈值（平手规则见上），再在外部 test 上比较
baseline 与 final。

| 数据集 | 方法 | baseline 阈值均值 | baseline test wrong | final 阈值均值 | final test wrong | 平均改善 | 95% CI | 符号检验 p | 改善 seeds |
|---|---|---:|---:|---:|---:|---:|---|---:|---:|
| STS12 | block | 0.60 | 1036.0 | 0.52 | 854.0 | 182.0 | [150.1, 211.9] | 0.00195 | 10/10 |
| STS12 | lowrank | 0.60 | 1036.0 | 0.45 | 628.6 | 407.4 | [397.7, 416.5] | 0.00195 | 10/10 |
| STS13 | block | 0.60 | 259.0 | 0.52 | 234.7 | 24.3 | [21.1, 27.6] | 0.00195 | 10/10 |
| STS13 | lowrank | 0.60 | 259.0 | 0.45 | 161.7 | 97.3 | [94.0, 100.4] | 0.00195 | 10/10 |

- **配对比较仍一致**：在各自只用 train 选出的阈值下，四组的 final 仍全部 10/10
  seed 优于 baseline，平均改善分别为 +182.0、+407.4、+24.3、+97.3 对，seed 级
  bootstrap 95% CI 下界均 > 0；因此“final 比 baseline 好”并不是阈值 0.5 的偶然。
- **但 train 校准本身不是稳定收益**：baseline 在官方 STS-B train 上 10/10 seed 都选
  `0.60`；这在 STS12 上把 baseline test wrong 从固定 0.5 的 850 恶化到 1036，在
  STS13 上则从 280 改善到 259。final 的 train-selected 阈值在 lowrank 两组为
  0.45（相对固定 0.5：STS12 722.7→628.6，STS13 170.4→161.7，均更好），
  在 block 两组为 0.50/0.55 混合（相对固定 0.5：STS12 815.0→854.0 变差，
  STS13 234.8→234.7 基本持平）。所以不能声称“只用 train 选阈值就解决了校准”；
  该结果是数据集、方法和阈值网格共同依赖的；第 13.3 节当时未做嵌套 CV 或
  外部阈值预注册，第 14 节补的 train 内 5×3 嵌套 CV 与 0.01 细网格仍未解决
  外部标签先验漂移，不能声称“只用 train 选阈值就解决了校准”。
- **oracle 诊断（不可用作选择）**：即使给 baseline 在外部 test 上事后挑最优阈值
  （STS12 wrong 850、STS13 wrong 250），final 在固定 `0.5` 下仍在四组 10/10 seed
  全部胜出，对应 wrong 差为 +35.0、+127.3、+15.2、+79.6（final wrong 更少）。
  这进一步说明收益不只是阈值点不同，但 oracle 使用了外部标签，只能作为诊断。

### 13.4 边界

本节是探索性后处理：阈值网格步长 0.05，没有更细网格、嵌套 CV、独立阈值确认集或
多重比较校正；第 14 节已补 0.01 细网格、多重比较校正与 train 内 5×3 嵌套 CV
（仍为探索性，见第 14.4 节），但本节 13 个粗网格点读数仍是其基准。40 个 run 与
第 12 节复用同一批 10 seed/数据，因此不是新的外部确认；
仅统计 wrong 数，未评估校准误差（如 ECE/Brier）或置信区间覆盖；结论仍限
`all-MiniLM-L6-v2` 单层 `query`、无 guard/certificate/CV、两种结构参数化。
可支持的结论是：**在固定 0.5 之外的宽阈值区间（0.20–0.55）上，结构编辑的
10-seed 改善方向一致，且在同一 train 校准阈值、同一固定阈值以及给定 baseline
test-oracle 阈值下 final 均保持优势；但高阈值会令收益消失或反转，train-only 阈值
校准也不保证绝对 test 收益。** 不能外推到多层 backbone、其它模型、其它阈值网格或
“阈值校准已解决”。

## 14. 阈值细网格、多重比较校正与嵌套 CV 审计（探索性）

第 13 节留下三个明确缺口：网格步长 0.05 偏粗、未做多重比较校正、未做嵌套 CV /
模型重训。本节按这三个缺口补做，全部仍是探索性分析，不改变第 12 节冻结协议的
确认读数；复算脚本为 `scripts/sts_threshold_fine.py` 与 `scripts/sts_nested_cv.py`。

### 14.1 细网格复算（0.20–0.80，步长 0.01）

复用第 12 节冻结的 40 个 run 配置（STS12/STS13 × block/lowrank × 10 seeds），
只把 `--eval-thresholds` 从 13 点（步长 0.05）换成 61 点（步长 0.01；仍在 CLI
原有 64 点上限内）。固定 0.5 的读数与第 12.1/13.1 节逐项一致；13 个粗网格点
（0.20/0.25/…/0.80）也与第 13.2 节逐项复现。细网格把“10/10 seed 改善”的
区间精确为：

- STS12 block：`0.20–0.50` 连续区间，外加孤立的 `0.55`；`0.51–0.54` 已分别为
  9/1/0、9/0/1、8/1/1、9/0/1，`0.56` 为 9/0/1，`0.57` 起不再 10/10。粗网格
  0.55 处的 10/10 没有被细网格填成连续平台，说明 0.05 步长会掩盖边界波动。
- STS12 lowrank：`0.20–0.55` 连续 10/10；`0.56` 为 9/0/1。
- STS13 block：`0.20–0.56` 连续 10/10；`0.57` 为 8/1/1。
- STS13 lowrank：`0.20–0.64` 连续 10/10；`0.65` 为 8/1/1。

细网格峰值（仍用外部 test 标签挑阈值，只作描述性上界诊断；95% CI 为 10-seed
bootstrap，不覆盖网格选择）：

| 数据集 | 方法 | 细网格峰值阈值 | baseline wrong | final wrong | 平均改善 [95% CI] | 改善/平/变差 |
|---|---|---:|---:|---:|---|---|
| STS12 | block | 0.40 | 947.0 | 819.7 | +127.3 [120.1, 134.3] | 10/0/0 |
| STS12 | lowrank | 0.40 | 947.0 | 628.1 | +318.9 [314.3, 323.2] | 10/0/0 |
| STS13 | block | 0.32 | 541.0 | 426.9 | +114.1 [111.1, 116.9] | 10/0/0 |
| STS13 | lowrank | 0.35 | 476.0 | 268.2 | +207.8 [201.7, 214.3] | 10/0/0 |

四个峰值相对粗网格的变化很小：STS12 block/lowrank 仍在 0.40（+127.3/+318.9），
STS13 lowrank 仍在 0.35（+207.8），STS13 block 从粗网格 0.35 的 +111.6 移到
0.32 的 +114.1。高阈值反转也在细网格上延续：STS12 block 0.65 为 -43.1
（0/0/10）、STS12 lowrank 0.65 为 -71.3（0/0/10）、STS13 lowrank 0.70 为
-5.7（0/0/10）；细网格没有把“所有阈值都改善”变成新结论。

细网格也改变了 train-only 阈值选择：baseline 在官方 STS-B train 上 10/10 seed
都选 `0.58`（粗网格为 `0.60`），final block 在 `0.51–0.55`（均值 0.531），
final lowrank 在 `0.44–0.46`（均值 0.454）。对应外部 test 的 final vs baseline
配对改善仍为 10/10 seed：STS12 block +112.9（95% CI [96.4, 129.8]）、STS12
lowrank +352.9（[343.4, 361.5]）、STS13 block +20.1（[15.9, 24.2]）、STS13
lowrank +92.6（[89.3, 95.8]），但相对粗网格的 +182.0/+407.4/+24.3/+97.3 均
下降。绝对读数仍混合：baseline 在 STS12 850→983 变差、STS13 280→255 变好；
final block 在 STS12 815→870.1 变差、STS13 234.8→234.9 基本不变；final
lowrank 在 STS12 722.7→630.1、STS13 170.4→162.4 变好。第 13.3 节“train-only
选阈值不是稳定收益”的结论在细网格下不变，且 threshold 具体数值依赖网格分辨率。

### 14.2 多重比较校正

对每个 dataset×method 的 61 个阈值（family 1）以及四组共 244 个端点
（family 2，4×61），每个端点的逐 seed 配对改善 `baseline_wrong - final_wrong`
做三种校正：Holm–Bonferroni、Benjamini–Hochberg q 值，以及精确学生化符号翻转
Westfall–Young maxT（`n=10`，枚举全部 `2^10=1024` 个 seed 符号模式；family 2
在各端点间共享同一 seed 符号翻转；双侧最小可达 p 为 2/1024=0.001953）。
下表的“正向阈值数”指 61 个阈值中改善为正且对应校正 p<0.05 的个数：

| 数据集 | 方法 | 峰值原始 p | Holm p | BH q | 组内 61 点 maxT p | 全局 244 端点 maxT p | 正向阈值数（原始/BH/组内 maxT/全局 maxT） |
|---|---|---:|---:|---:|---:|---:|---|
| STS12 | block | 0.00195 | 0.1191 | 0.0024 | 0.00195 | 0.00195 | 37/37/34/32 |
| STS12 | lowrank | 0.00195 | 0.1191 | 0.0023 | 0.00195 | 0.00195 | 37/37/37/36 |
| STS13 | block | 0.00195 | 0.1191 | 0.0028 | 0.00195 | 0.00195 | 40/40/38/38 |
| STS13 | lowrank | 0.00195 | 0.1191 | 0.0022 | 0.00195 | 0.00195 | 46/46/45/45 |

- **Holm 校正下没有任何阈值显著**：10 seed 下 10/10 改善的原始双侧符号检验 p 已达
  离散下限 0.001953，乘以 61 后最小 Holm p=0.1191；即使 61 个阈值都完美改善也
  无法在 10 seed 下通过 Holm 0.05。不能把原始 p 或 BH q 说成 familywise 显著。
- **BH q**：峰值 q≈0.0022–0.0028，正向显著阈值 37/37/40/46 个；但 BH 控制 FDR
  而非 FWER，依赖独立/正相关假设。高阈值上的负向效应同样被 BH 标记（四组负向
  且 q<0.05 的个数分别为 20/17/10/11），不是“只把有利方向挑出来”。
- **精确学生化 maxT**：四组峰值在组内 61 点与全局 244 端点 family 下均为
  p=0.00195（最小可达值）；组内正向显著阈值 34/37/38/45 个，全局 32/36/38/45
  个。高阈值反转也在同一校正下存在（如 STS12 block 0.65 的 -43.1 为 0/0/10，
  原始与 maxT p 均 0.00195；STS13 lowrank 0.70 的 -5.7 为 0/0/10，原始 p
  0.00195、maxT p 0.0059）。
- maxT 的 p=0.00195 仍受 seed 数（10 个）下限约束，并依赖 seed 级配对可交换
  假设；它只校正本次冻结 40 run 上的网格/端点搜索，不校正事后选网格、复用同一
  批外部数据或模型/数据集选择本身。

### 14.3 官方 STS-B train 上的嵌套 CV 阈值校准

在官方 STS-B train（5,749 对；positive 1,406/5,749=24.5%）内做完整嵌套 CV：
按标签分层、split seed `20261228` 划 5 个外层折（outer-val 分别为
1151/1150/1150/1149/1149 对，outer-train 约 4,599 对）；每个 outer-train 再按
标签分层划 3 个内层折（inner-val 约 1,533 对，inner-train 约 3,066 对）。
每个内折都用内层 train 重训模型并在内层 val 上扫 61 点阈值；三折 inner-val 的
wrong 求和后选阈值（平手取离 0.5 最近、再取较小值，baseline 与 final 分别选）。
每个外折再用完整 outer-train 重训模型（不接触 outer-val），在 outer-val 上以固定
0.5 与内层选出的阈值各评一次。方法超参、61 点网格与 block/lowrank 配置与第 12 节
相同；seed 为 7/11/23（3 seed × 2 方法 × 5 外折 × (3 内折 + 1 外折重训) = 120
次 run，全部产出存在 `exp_nested_cv/`，`summary.json` 汇总）。

下表是 3 个 seed 的 5 折 outer-val 合并（即 5,749 对 OOF）wrong 数；括号内依次
为 seed 7/11/23 的值，Δ 定义为 baseline - final（正 = final 更好），校准增益
定义为 fixed 0.5 - nested selected（正 = 选阈值后 wrong 减少）：

| 方法 | baseline fixed 0.5 | final fixed 0.5 | fixed Δ | baseline nested | final nested | nested Δ | baseline 校准增益 | final 校准增益 | final nested 胜 baseline 折数 | final nested 胜 final fixed 折数 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| block | 1300 | 1171.7 (1159/1179/1177) | +128.3 (141/121/123) | 1135 | 1107.0 (1086/1124/1111) | +28.0 (49/11/24) | +165 | +64.7 (73/55/66) | 12/15 | 12/15 |
| lowrank | 1300 | 1120.0 (1125/1106/1129) | +180.0 (175/194/171) | 1135 | 1086.3 (1064/1102/1093) | +48.7 (71/33/42) | +165 | +33.7 (61/4/36) | 13/15 | 10/15 |

- **内层选出的阈值分布**（15 个 seed×fold）：baseline 固定为 `0.56×3、0.57×6、
  0.58×6`（baseline 确定性，三个 seed 在同一折上相同）；block final 散在
  `0.52–0.61`（0.52×1、0.55×2、0.56×1、0.57×5、0.58×2、0.59×2、0.60×1、
  0.61×1）；lowrank final 在 `0.53–0.58`（0.53×1、0.54×3、0.55×6、0.56×1、
  0.57×2、0.58×2）。跨折阈值并不稳定，lowrank 内域最优也不在外部 test 的
  0.4–0.5，而在更高的 0.54–0.55。
- **嵌套 CV 下 final 仍优于 baseline，但优势大幅收窄**：固定 0.5 的 OOF 差为
  block +128.3 / lowrank +180.0；换成嵌套阈值后为 +28.0 / +48.7（3 个 seed 的
  nested Δ 均为正，但 15 折中分别仅 12/15 与 13/15 折 final 胜 baseline）。
  主要原因是 baseline 在 train 分布上也从阈值校准获益很大（OOF wrong
  1300→1135，15/15 折改善），final 的额外校准增益较小且不稳定（block 均值
  +64.7，12/15 折改善；lowrank 均值 +33.7，10/15 折改善，seed 11 仅 +4）。
  因此固定 0.5 下的结构编辑收益包含明显的阈值工作点成分；嵌套 CV 不能把
  “final 优于 baseline”全部归因于结构编辑本身。
- **标签先验解释了内域与外域的相反方向**：官方 STS-B train 的 positive 比例为
  24.5%，STS12 为 48.2%（1,498/3,108），STS13 为 21.7%（326/1,500）。只最小化
  train wrong 的阈值会把工作点推向 0.56–0.58（baseline 与 final 皆然）；这在
  negative 占 78% 的 STS13 上改善绝对 wrong（280→255），但在 positive 占 48%
  的 STS12 上大幅变差（850→983）。嵌套 CV 只回答“同分布内阈值选择的可复现性”，
  不能解决外部标签先验漂移；外部 test 的固定 0.5 确认结论仍以第 12 节为准。

### 14.4 边界

本节是探索性分析，不是新的预注册确认：细网格与多重校正复用第 12 节的同一批
40 个 run/10 seed/外部标签（只做后处理重判），嵌套 CV 只覆盖官方 STS-B train
分布（3 seed、5×3 折、冻结单一层 query 与超参），没有独立外部阈值确认集，也没有
评估 ECE/Brier 或置信区间覆盖；61 点网格之外（<0.20 或 >0.80）未测。Holm 在
10 seed 下无任何阈值显著，BH/maxT 依赖相应假设；maxT 的 p=0.00195 是 2/1024
离散下限，且不能校正“看完粗网格再选细网格”的事后性。嵌套 CV 的 120 次 run
全部重训模型，但只给出折级 OOF wrong（跨阈值端点没有逐对 McNemar）；15 个折
共享同一分层切分且来自 3 个 seed，不能当作 15 个独立重复。可支持的结论是：
**在冻结 40 run 上，固定 0.5 的确认读数与宽阈值区间方向不变；细网格峰值在精确
sign-flip maxT 下仍显著（但 Holm 不显著），高阈值反转也稳健；train 内完整嵌套
CV 显示阈值校准对 baseline 与 final 都影响很大，使 final 优势从 +128.3/+180.0
收窄到 +28.0/+48.7，且无法解决外部标签先验漂移。** 因此“阈值校准已解决”仍
不成立，外部效度仍限于固定 0.5 的预注册确认，不能外推到多层 backbone、其他
模型或其他数据集。第 15 节在另外两套未触碰 STS14/STS15 上补了阈值规则对照
（仍为探索性，见 §15.3）。

## 15. 先验稳健阈值校准：未触碰 STS14/STS15 评估（探索性）

第 14 节显示，仅最小化 train wrong 的阈值选择受 train positive 先验（24.5%）
主导，会把工作点推到 0.56–0.58，无法处理外部标签先验漂移。本节直接检验更
先验稳健的阈值规则能否在未触碰外部数据集上成立。以下协议在运行任何
STS14/STS15 推理与查看其标签统计之前冻结；结果追加在 §15.2，不能反过来修改
协议。

### 15.1 预注册协议（先冻结）

- **未触碰数据集**：主集 `mteb/sts14-sts` 的 `test` split（3,750 对），重复集
  `mteb/sts15-sts` 的 `test` split（3,000 对）。两者此前未参与本项目的训练、
  切分、模型选择或阈值探索。沿用 `export_sts_embeddings.py` 与
  `sentence-transformers/all-MiniLM-L6-v2` 的 mean pooling + L2 normalize 导出；
  `score >= 4.0` 为 positive。诚实边界同 §12：基础编码模型预训练语料是否接触过
  这些文本未审计，不能外推为完全未见文本。
- **冻结编辑与训练设置**：与第 12/14 节完全一致，不重调超参——单层
  `encoder.layer.0.attention.self.query.weight`；`block`（4 blocks, rank 8,
  100 steps, lr 0.01, weight decay 1.0）与 `lowrank`（rank 64, 100 steps,
  lr 0.01, weight decay 1.0）；seeds `7,11,23,37,53,71,89,101,131,151`；
  官方 STS-B train（5,749 对）作为 `--extra-train-pairs`；外部数据集全部作为
  test（`--all-test`）；`--guard-keep off`；`--eval-thresholds` 固定
  0.20–0.80 步长 0.01 共 61 点。共 2 datasets × 2 methods × 10 seeds = 40 个新 run。
- **逐对记录**：每个 run 的 `threshold_sweep.pair_scores` 记录 baseline 与
  final 对全部 train/test 对的精确 int 分数 `(dot, na2, nb2)`（字符串
  `"dot,na2,nb2"`）及标签；网格判定使用与 Rust 相同的精确平方阈值
  `dot > 0 && dot^2 >= t^2 * na2 * nb2`，余弦分数使用
  `dot / sqrt(na2 * nb2)`。
- **五条预注册阈值规则**（baseline 与 final 分别独立应用）：
  1. `fixed_0.5`：固定阈值 0.50；
  2. `train_wrong`：在 61 点网格上最小化官方 STS-B train wrong，平手取离 0.5
     最近者，再取较小阈值（与 §13/§14 相同）；
  3. `train_balanced`：在 61 点网格上最小化官方 train 的 balanced error
     `0.5 * (FP/neg + FN/pos)`（等价于最小化 `FP*pos + FN*neg`），平手规则同上；
  4. `platt_train`：在官方 train 余弦分数上拟合无正则一维 Platt logistic
     `p(s)=sigmoid(a*s+b)`（Newton MLE，最多 100 步，`|da|+|db|<1e-10` 停止），
     测试判定 `p(s) >= 0.5`，报告阈值 `-b/a`；
  5. `platt_em_prior`：使用与 `platt_train` 相同的 train Platt 概率 `p0(s)`，
     只用目标域未标注 test 余弦分数做 Saerens–Latinne–Decaestecker EM 先验
     估计：`r_i ∝ (π/π0) p0(s_i) / [(π/π0)p0(s_i)+(1-π)/(1-π0)(1-p0(s_i))]`，
     `π <- mean(r_i)`，`|Δπ|<1e-10` 或 1000 步停止；判定 `r_i >= 0.5`，报告
     对应阈值（`a != 0` 时）`(log((1-π)π0/(π(1-π0))) - b)/a`。该规则不读取
     目标标签。
- **评估指标**：test wrong、accuracy、balanced accuracy、predicted positive
  rate、所选阈值；`platt_train` 与 `platt_em_prior` 另报告 test Brier 与
  10 等宽 bin ECE；`platt_em_prior` 另记录估计先验 `π`（仅审计，不反馈到规则）。
  final 相对 baseline 的 improvement 报告 10-seed 均值、bootstrap 95% CI
  （沿用 `sts_external_prereg.py` 固定种子）、双侧精确符号检验 p、改善/持平/
  退化 seed 数；规则间比较均为预注册探索性对照，不做多重比较确认性声称。
- **实现与原始产物**：`scripts/sts_prior_robust.py`；嵌入位于
  `~/trit-data/miniLM-sts/prior_robust/`，40 个 run 与 `summary.json` 位于
  `~/trit-data/miniLM-sts/exp_prior_robust/`（均不入仓）。

### 15.2 结果

数据规模与正例率（协议冻结后导出）：STS14 test 3,750 对，positive 1,110
（29.6%）；STS15 test 3,000 对，positive 681（22.7%）；官方 STS-B train
positive 1,406/5,749（24.5%）。与 §14 的 STS12（48.2%）和 STS13（21.7%）
相比，两套新集与 train 先验更接近（但仍相差 +5.1pp 与 -1.8pp）。40 个新 run
全部完成，参考的 61 点网格与 `threshold_sweep.pair_scores` 逐对分数均齐全。

**表 15.1** 各规则下 baseline / final 的 test wrong（均值）、final−baseline 配对
改善（10 seed 均值、bootstrap 95% CI）、10 seed 胜负，以及规则所选阈值均值与
balanced accuracy（baseline→final）。所有 seed 的符号检验除特别标注外均为
p=0.00195（10/10 改善）。

| 数据集/方法 | 规则 | base wrong | final wrong | Δ [95% CI] | 胜/平/负 | 阈值 base→final | bal acc base→final |
|---|---|---:|---:|---|---:|---|---|
| STS14 block | fixed_0.5 | 913.0 | 794.9 | +118.1 [110.4,126.1] | 10/0/0 | 0.500→0.500 | 0.7214→0.7232 |
| STS14 block | train_wrong | 910.0 | 814.8 | +95.2 [86.0,104.1] | 10/0/0 | 0.580→0.531 | 0.6433→0.6910 |
| STS14 block | train_balanced | 1006.0 | 899.1 | +106.9 [80.6,131.3] | 10/0/0 | 0.460→0.424 | 0.7306→0.7642 |
| STS14 block | platt_train | 921.0 | 821.1 | +99.9 [94.4,105.6] | 10/0/0 | 0.593→0.541 | 0.6306→0.6807 |
| STS14 block | platt_em_prior | 948.0 | 831.9 | +116.1 [109.7,122.4] | 10/0/0 | 0.627→0.550 | 0.5986→0.6703 |
| STS14 lowrank | fixed_0.5 | 913.0 | 572.6 | +340.4 [332.5,347.8] | 10/0/0 | 0.500→0.500 | 0.7214→0.7674 |
| STS14 lowrank | train_wrong | 910.0 | 515.1 | +394.9 [387.1,402.9] | 10/0/0 | 0.580→0.454 | 0.6433→0.8180 |
| STS14 lowrank | train_balanced | 1006.0 | 528.6 | +477.4 [470.5,484.4] | 10/0/0 | 0.460→0.425 | 0.7306→0.8350 |
| STS14 lowrank | platt_train | 921.0 | 515.8 | +405.2 [397.5,413.3] | 10/0/0 | 0.593→0.455 | 0.6306→0.8173 |
| STS14 lowrank | platt_em_prior | 948.0 | 516.2 | +431.8 [425.4,438.6] | 10/0/0 | 0.627→0.452 | 0.5986→0.8191 |
| STS15 block | fixed_0.5 | 427.0 | 393.1 | +33.9 [28.8,38.6] | 10/0/0 | 0.500→0.500 | 0.8094→0.7917 |
| STS15 block | train_wrong | 432.0 | 407.7 | +24.3 [18.7,29.6] | 10/0/0 | 0.580→0.531 | 0.7207→0.7539 |
| STS15 block | train_balanced | 486.0 | 465.9 | +20.1 [5.9,33.5] | 7/0/3 | 0.460→0.424 | 0.8283→0.8423 |
| STS15 block | platt_train | 456.0 | 414.3 | +41.7 [34.9,48.5] | 10/0/0 | 0.593→0.541 | 0.7005→0.7409 |
| STS15 block | platt_em_prior | 643.0 | 499.7 | +143.3 [136.8,149.6] | 10/0/0 | 0.733→0.609 | 0.5326→0.6474 |
| STS15 lowrank | fixed_0.5 | 427.0 | 320.4 | +106.6 [101.5,111.9] | 10/0/0 | 0.500→0.500 | 0.8094→0.8086 |
| STS15 lowrank | train_wrong | 432.0 | 309.9 | +122.1 [117.6,127.1] | 10/0/0 | 0.580→0.454 | 0.7207→0.8571 |
| STS15 lowrank | train_balanced | 486.0 | 336.6 | +149.4 [141.1,157.0] | 10/0/0 | 0.460→0.425 | 0.8283→0.8709 |
| STS15 lowrank | platt_train | 456.0 | 309.4 | +146.6 [143.3,150.0] | 10/0/0 | 0.593→0.455 | 0.7005→0.8568 |
| STS15 lowrank | platt_em_prior | 643.0 | 307.9 | +335.1 [331.4,338.8] | 10/0/0 | 0.733→0.457 | 0.5326→0.8556 |

**表 15.2** Platt 概率校准与 EM 先验估计（baseline→final 均值）；真实 test
positive 率 STS14=0.296、STS15=0.227，train=0.245。

| 数据集/方法 | 规则 | Brier base→final | ECE base→final | 估计先验 π base→final |
|---|---|---|---:|---|
| STS14 block | platt_train | 0.1631→0.1496 | 0.0706→0.0643 | — |
| STS14 block | platt_em_prior | 0.1722→0.1519 | 0.1098→0.0752 | 0.188→0.225 |
| STS14 lowrank | platt_train | 0.1631→0.1123 | 0.0706→0.0859 | — |
| STS14 lowrank | platt_em_prior | 0.1722→0.1122 | 0.1098→0.0849 | 0.188→0.267 |
| STS15 block | platt_train | 0.1056→0.0955 | 0.0493→0.0371 | — |
| STS15 block | platt_em_prior | 0.1524→0.1151 | 0.1526→0.1003 | 0.075→0.127 |
| STS15 lowrank | platt_train | 0.1056→0.0823 | 0.0493→0.0611 | — |
| STS15 lowrank | platt_em_prior | 0.1524→0.0820 | 0.1526→0.0607 | 0.075→0.230 |

- **未触碰 STS14/STS15 上 fixed 0.5 仍为正向**：block 在 STS14/STS15 分别
  `+118.1/+33.9`，lowrank 分别 `+340.4/+106.6`，四种组合均 10/10 seed 改善
  （符号检验 p=0.00195）。这把 §12 的外部方向从 STS12/STS13 扩到另外两套英文
  STS，但仍只限单层 `query`、MiniLM 与固定 0.5。
- **换阈值规则会显著改变绝对读数，但 final 相对 baseline 的配对方向大多保持**：
  20 个 dataset×method×rule 组合中 19 个为 10/10 seed 改善，唯一例外是
  STS15 block 的 `train_balanced`（7/10 胜、p=0.3438，Δ=+20.1）。不过
  `train_wrong` 的收益并不总高于 fixed 0.5（STS14 block `+95.2` vs `+118.1`，
  STS15 block `+24.3` vs `+33.9`，但两套 lowrank 上更高），其 baseline 阈值
  仍集中在 0.58、final 阈值在 0.531（block）/0.454（lowrank），延续 §14 的
  先验驱动偏移。
- **`train_balanced` 用原始 wrong 换 balanced accuracy**：四组的 balanced
  accuracy 相对 fixed 0.5 都提高（STS14 block `0.7642` vs `0.7232`、lowrank
  `0.8350` vs `0.7674`；STS15 block `0.8423` vs `0.7917`、lowrank `0.8709`
  vs `0.8086`），但原始 test wrong 在三个组合高于 fixed 0.5（STS14 block
  `899.1` vs `794.9`、STS15 block `465.9` vs `393.1`、STS15 lowrank
  `336.6` vs `320.4`），只在 STS14 lowrank 更低（`528.6` vs `572.6`）。这符合
  balanced error 的定义，不能把它当作“wrong 更优”的校准。
- **Platt logistic 的 Brier 改善较一致，ECE 混合**：`platt_train` 的 test
  Brier 在四组 final 都低于 baseline（0.1631→0.1496 / 0.1631→0.1123 /
  0.1056→0.0955 / 0.1056→0.0823），ECE 只在 STS14 block 与 STS15 block
  改善，在两套 lowrank 上变差（0.0706→0.0859、0.0493→0.0611）。
- **朴素 EM 先验校正失败**：`platt_em_prior` 估计的目标 positive 率与真实值
  相差很大（STS14 估计 0.188/0.225，真实 0.296；STS15 估计 0.075/0.127，
  真实 0.227），阈值被推到 0.627–0.733，baseline wrong 大幅恶化（STS14
  948.0，STS15 643.0），Brier/ECE 也劣于 `platt_train` 的 baseline。其在
  STS15 lowrank 上 final 307.9 略低于 fixed 0.5 的 320.4，但极大改善幅度来自
  EM 把 baseline 从 427.0 压到 643.0，而不是 final 本身变强；因此不能把
  `+335.1` 解读为先验校正带来的真实收益。EM 假设给定类别的分数条件分布在
  目标域保持不变；这里编辑后的分数分布与 train 分布并不只差一个先验，该假设
  不成立。

### 15.3 边界

本节是未触碰 STS14/STS15 上的探索性预注册评估，不是新的确认性协议：40 个新
run 沿用与 §12/§14 相同的单层 `query`、MiniLM、结构编辑超参与 10 seed，只增加
了 5 条阈值规则；没有做其他 backbone/多层、没有新数据集之外的额外确认集，也
没有对 5 条规则做多重比较 FWER 校正（规则间比较只作探索性对照）。STS14/STS15
虽然模型和项目流程此前未见过标签，但基础 MiniLM 预训练语料可能接触过其文本。
EM 结果只说明在本次目标域与模型配置下，朴素 Saerens 先验校正不可靠；不能据此
否定所有 prior-shift 方法，也没有声称“阈值校准已解决”。可支持的结论是：
**固定 0.5 在未触碰 STS14/STS15 上仍保持 10/10 seed 的 final>baseline 方向
（block +118.1/+33.9，lowrank +340.4/+106.6）；balanced 阈值能提高 balanced
accuracy 但常牺牲原始 wrong；`platt_train` 改善 Brier 而非全部 ECE；朴素 EM
先验估计在分数分布偏移下严重失真，不能作为可靠的先验稳健方案。** 后续仍需更强
结构参数化（多层/多模型）、更多有效监督或新的先验漂移处理，而不是把阈值工作点
当作已解决因素。

## 16. 跨 backbone 复验：all-MiniLM-L12-v2（探索性预注册）

前 15 节的全部结论都只来自 `all-MiniLM-L6-v2` 的 384 维单层 `query`。本节检验
结构编辑方向能否在另一个句向量编码器上复现：换用同系列 12 层模型
`sentence-transformers/all-MiniLM-L12-v2`（同为 384 维，但权重与深度不同），
其余数据、编辑超参和统计口径保持不变。STS14/STS15 的标签已在第 15 节暴露，
因此本节不是新的未触碰数据确认，而是同一批外部 test 上的跨模型复验。以下协议
在导出 L12 嵌入或运行任何 L12 推理之前冻结。

### 16.1 预注册协议（先冻结）

- **第二 backbone**：`sentence-transformers/all-MiniLM-L12-v2`（BERT 12 层，
  hidden size 384，`model_type=bert`），与第 12/15 节相同的 mean pooling + L2
  normalize 导出流程和默认 tokenizer 参数（`max_length=128`、`batch_size=64`）；
  单层 `query` 张量取该模型 safetensors 中的
  `encoder.layer.0.attention.self.query.weight`（384×384）。不加载 L12 其余
  层参与编辑，不微调 backbone，也不使用 L12 的微调任务头。
- **数据与切分**：主集 `mteb/sts14-sts` test（3,750 对），重复集
  `mteb/sts15-sts` test（3,000 对）；训练监督仍只用官方 STS-B train
  （`mteb/stsbenchmark-sts` train，5,749 对），但 train embedding 必须同样由
  L12 导出，不使用第 12/15 节的 L6 train 向量。外部数据集全部作为 test
  （`--all-test`）；`score >= 4.0` 为 positive。
- **冻结编辑设置**：与第 12/14/15 节完全一致，不重调超参——单层
  `encoder.layer.0.attention.self.query.weight`；`block`（4 blocks, rank 8,
  100 steps, lr 0.01, weight decay 1.0）与 `lowrank`（rank 64, 100 steps,
  lr 0.01, weight decay 1.0）；seeds `7,11,23,37,53,71,89,101,131,151`；
  `--guard-keep off`；`--eval-thresholds` 0.20–0.80 步长 0.01 共 61 点。
  共 2 datasets × 2 methods × 10 seeds = 40 个新 run。
- **阈值规则与主终点**：沿用第 15 节的五条规则
  （`fixed_0.5`、`train_wrong`、`train_balanced`、`platt_train`、
  `platt_em_prior`），其中 `fixed_0.5` 为主终点；其余四条为次要探索性对照，
  仍不做规则间多重比较 FWER 声称。主比较为每个 dataset×method 下 final 相对
  baseline 的 test wrong 配对改善（10-seed 均值、沿用固定种子的 bootstrap 95%
  CI、双侧精确符号检验 p、改善/持平/退化 seed 数），次要报告 balanced
  accuracy、阈值、Brier/ECE 与 EM 估计先验。
- **实现与原始产物**：`scripts/sts_cross_backbone.py` 复用
  `sts_prior_robust.py` 的冻结阈值评估与汇总逻辑；嵌入写入
  `~/trit-data/miniLM-sts/cross_backbone/`，40 个 run 与 `summary.json` 写入
  `~/trit-data/miniLM-sts/exp_cross_backbone/`（均不入仓）。结果追加在 §16.2，
  不得回改本节协议。

### 16.2 结果

L12 导出的三份数据与协议一致：STS14 test 3,750 对（positive 1,110，29.6%）、
STS15 test 3,000 对（positive 681，22.7%）、官方 STS-B train 5,749 对
（positive 1,406，24.5%），`dim=384`，嵌入 JSON 的 `model` 均为
`sentence-transformers/all-MiniLM-L12-v2`。40 个新 run 全部完成，61 点网格与
`threshold_sweep.pair_scores` 均齐全。

**表 16.1** 各规则下 baseline / final 的 test wrong（均值）、final−baseline
配对改善（10 seed 均值、bootstrap 95% CI）、10 seed 胜负，以及阈值均值与
balanced accuracy（baseline→final）。除特别标注外，所有 seed 的符号检验均为
p=0.00195（10/10 改善）。

| 数据集/方法 | 规则 | base wrong | final wrong | Δ [95% CI] | 胜/平/负 | 阈值 base→final | bal acc base→final |
|---|---|---:|---:|---|---:|---|---|
| STS14 block | fixed_0.5 | 916.0 | 767.2 | +148.8 [140.1,157.4] | 10/0/0 | 0.500→0.500 | 0.7242→0.7373 |
| STS14 block | train_wrong | 885.0 | 766.4 | +118.6 [110.8,126.6] | 10/0/0 | 0.600→0.524 | 0.6397→0.7165 |
| STS14 block | train_balanced | 979.0 | 848.4 | +130.6 [110.7,148.0] | 10/0/0 | 0.470→0.439 | 0.7365→0.7719 |
| STS14 block | platt_train | 880.0 | 787.0 | +93.0 [86.7,100.0] | 10/0/0 | 0.592→0.543 | 0.6475→0.6933 |
| STS14 block | platt_em_prior | 939.0 | 799.8 | +139.2 [132.5,147.0] | 10/0/0 | 0.626→0.553 | 0.6031→0.6813 |
| STS14 lowrank | fixed_0.5 | 916.0 | 565.6 | +350.4 [340.9,360.0] | 10/0/0 | 0.500→0.500 | 0.7242→0.7708 |
| STS14 lowrank | train_wrong | 885.0 | 508.1 | +376.9 [369.4,383.7] | 10/0/0 | 0.600→0.454 | 0.6397→0.8217 |
| STS14 lowrank | train_balanced | 979.0 | 514.5 | +464.5 [453.9,474.9] | 10/0/0 | 0.470→0.429 | 0.7365→0.8389 |
| STS14 lowrank | platt_train | 880.0 | 510.9 | +369.1 [360.4,376.3] | 10/0/0 | 0.592→0.458 | 0.6475→0.8176 |
| STS14 lowrank | platt_em_prior | 939.0 | 509.7 | +429.3 [419.0,438.6] | 10/0/0 | 0.626→0.455 | 0.6031→0.8202 |
| STS15 block | fixed_0.5 | 452.0 | 405.1 | +46.9 [44.2,49.7] | 10/0/0 | 0.500→0.500 | 0.8004→0.7909 |
| STS15 block | train_wrong | 475.0 | 408.2 | +66.8 [62.8,70.7] | 10/0/0 | 0.600→0.524 | 0.6813→0.7643 |
| STS15 block | train_balanced | 471.0 | 455.2 | +15.8 [-2.2,33.3] | 7/0/3 | 0.470→0.439 | 0.8258→0.8383 |
| STS15 block | platt_train | 472.0 | 421.5 | +50.5 [44.2,57.0] | 10/0/0 | 0.592→0.543 | 0.6887→0.7393 |
| STS15 block | platt_em_prior | 612.0 | 491.1 | +120.9 [116.1,125.7] | 10/0/0 | 0.716→0.605 | 0.5553→0.6569 |
| STS15 lowrank | fixed_0.5 | 452.0 | 320.5 | +131.5 [125.0,137.7] | 10/0/0 | 0.500→0.500 | 0.8004→0.8209 |
| STS15 lowrank | train_wrong | 475.0 | 308.8 | +166.2 [160.3,172.6] | 10/0/0 | 0.600→0.454 | 0.6813→0.8676 |
| STS15 lowrank | train_balanced | 471.0 | 329.7 | +141.3 [131.6,150.1] | 10/0/0 | 0.470→0.429 | 0.8258→0.8801 |
| STS15 lowrank | platt_train | 472.0 | 307.8 | +164.2 [157.3,171.3] | 10/0/0 | 0.592→0.458 | 0.6887→0.8638 |
| STS15 lowrank | platt_em_prior | 612.0 | 307.3 | +304.7 [297.5,312.0] | 10/0/0 | 0.716→0.459 | 0.5553→0.8634 |

**表 16.2** Platt 概率校准与 EM 先验估计（baseline→final 均值）；真实 test
positive 率 STS14=0.296、STS15=0.227，train=0.245。

| 数据集/方法 | 规则 | Brier base→final | ECE base→final | 估计先验 π base→final |
|---|---|---|---:|---|
| STS14 block | platt_train | 0.1595→0.1441 | 0.0719→0.0638 | — |
| STS14 block | platt_em_prior | 0.1695→0.1468 | 0.1114→0.0765 | 0.185→0.223 |
| STS14 lowrank | platt_train | 0.1595→0.1097 | 0.0719→0.0840 | — |
| STS14 lowrank | platt_em_prior | 0.1695→0.1094 | 0.1114→0.0829 | 0.185→0.266 |
| STS15 block | platt_train | 0.1062→0.0966 | 0.0511→0.0359 | — |
| STS15 block | platt_em_prior | 0.1481→0.1140 | 0.1477→0.0954 | 0.079→0.132 |
| STS15 lowrank | platt_train | 0.1062→0.0831 | 0.0511→0.0629 | — |
| STS15 lowrank | platt_em_prior | 0.1481→0.0831 | 0.1477→0.0625 | 0.079→0.240 |

- **固定 0.5 跨 backbone 复现正向方向**：L12 上四组 dataset×method 仍全部
  10/10 seed 改善（p=0.00195）：STS14 block `916.0→767.2`（`+148.8`
  [140.1,157.4]），STS14 lowrank `916.0→565.6`（`+350.4`
  [340.9,360.0]）；STS15 block `452.0→405.1`（`+46.9` [44.2,49.7]），
  STS15 lowrank `452.0→320.5`（`+131.5` [125.0,137.7]）。相对 §15 的 L6
  （block `+118.1/+33.9`，lowrank `+340.4/+106.6`），方向与量级一致，说明
  结构编辑的 held-out 改善并不局限于 L6 的特定 `query` 权重。
- **不能把跨 backbone 结果读成模型优劣**：L12 与 L6 的 baseline 不同
  （STS14 916.0 vs 913.0，STS15 452.0 vs 427.0），低秩 final 在 STS15 几乎
  相同（320.5 vs 320.4），但本节没有做两 backbone 间的配对假设检验，也没有
  比较两者编辑后的逐对预测一致性；只支持方向在第二模型上复现（§16.2 表 16.1），不支持
  “L12 优于/弱于 L6”或“两个模型学到相同编辑”。
- **阈值规则的主要模式同样复现**：`train_wrong` 仍把 baseline 阈值推到 0.600，
  编辑后阈值落到 0.524（block）/0.454（lowrank）；`train_balanced` 四组
  final balanced accuracy 都高于 fixed 0.5（0.7719/0.8389/0.8383/0.8801 vs
  0.7373/0.7708/0.7909/0.8209），但四个组合中三个的 final 原始 wrong 高于
  fixed 0.5（STS14 block `848.4` vs `767.2`，STS15 block `455.2` vs
  `405.1`，STS15 lowrank `329.7` vs `320.5`），仅 STS14 lowrank 更低
  （`514.5` vs `565.6`）；STS15 block `train_balanced` 仅 7/10 seed 改善
  （p=0.3438，CI 跨 0），与 §15 的 L6 模式一致。
- **Platt 与 EM 的边界同样复现**：`platt_train` 的 final Brier 四组均改善
  （0.1595→0.1441 / 0.1595→0.1097 / 0.1062→0.0966 / 0.1062→0.0831），
  ECE 仅在两个 block 改善、两个 lowrank 变差（0.0719→0.0840、
  0.0511→0.0629），与 §15 相同。`platt_em_prior` 仍严重低估目标 positive
  率（STS14 0.185/0.223 vs 真实 0.296；STS15 0.079/0.132 vs 真实 0.227），
  把 baseline 阈值推到 0.626/0.716 并恶化 baseline wrong（STS14 939.0、
  STS15 612.0），其较大的 `+304.7` 等 delta 来自基线被推偏，不能当作真实
  先验校正收益。

### 16.3 边界

本节是跨 backbone 的方向复验，不是新的未触碰数据确认：STS14/STS15 的标签已在
第 15 节用于评估，L12 只是第二编码器；两套数据集、两种结构方法、单层
`encoder.layer.0.attention.self.query.weight`、mean pooling、相同超参与 10 seed
均被冻结，未测 L12 的 12 层联合编辑、其他层 `query`、完整 backbone 微调、
CLS pooling、其他骨干家族（如 BGE/GTE）或新数据集；未对五条阈值规则或两个
backbone 做多重比较 FWER 校正；L12 预训练语料是否接触过这些文本同样未审计。
基线差异也提示 L6/L12 不是同分布对照，不能据此声称模型排序。可支持的结论是：
**在第二 backbone `all-MiniLM-L12-v2` 上，固定 0.5 的结构编辑收益仍在四组
dataset×method 中 10/10 seed 复现（block `+148.8/+46.9`，lowrank
`+350.4/+131.5`）；阈值规则、balanced accuracy 取舍、Platt 的 Brier/ECE
分裂与朴素 EM 先验失真也同向复现。** 这扩大了 backbone 维度上的方向性证据，
但仍未解决多层/完整 backbone、更多模型家族、新数据集或先验漂移问题。

## 17. 跨模型家族复验：BAAI/bge-small-en-v1.5（CLS pooling）（探索性预注册）

第 15/16 节只覆盖 MiniLM 家族（L6/L12）与 mean pooling。本节换用不同训练配方与
官方 CLS pooling 的第二模型家族 `BAAI/bge-small-en-v1.5`，在相同 STS14/STS15
external test 上检验结构编辑方向是否仍复现。STS14/STS15 标签已在第 15/16 节
暴露，因此这不是新的未触碰数据确认，而是跨模型家族的方向复验。以下协议在下载
BGE 权重、导出 CLS 嵌入或运行任何 BGE 推理之前冻结。

### 17.1 预注册协议（先冻结）

- **第二模型家族**：`BAAI/bge-small-en-v1.5`（BERT 12 层，hidden size 384，
  `model_type=bert`，权重与训练配方不同于 MiniLM）。句向量严格按该模型官方
  `1_Pooling/config.json` 的 CLS pooling（`pooling_mode_cls_token=true`，
  `pooling_mode_mean_tokens=false`）：取 `last_hidden_state[:, 0, :]` 后 L2
  normalize；tokenizer 默认参数沿用 `max_length=128`、`batch_size=64`。不加载
  BGE 其余层参与编辑、不微调 backbone、不使用检索 instruction。单层 `query`
  张量取该模型 safetensors 的
  `encoder.layer.0.attention.self.query.weight`（384×384）。
- **数据与切分**：主集 `mteb/sts14-sts` test（3,750 对），重复集
  `mteb/sts15-sts` test（3,000 对）；训练监督仍只用官方 STS-B train
  （`mteb/stsbenchmark-sts` train，5,749 对），但 train embedding 必须同样由
  BGE CLS 导出，不复用 MiniLM 的 train 向量。外部数据集全部作为 test
  （`--all-test`）；`score >= 4.0` 为 positive。
- **冻结编辑设置**：与第 12/14/15/16 节完全一致，不重调超参——单层
  `encoder.layer.0.attention.self.query.weight`；`block`（4 blocks, rank 8,
  100 steps, lr 0.01, weight decay 1.0）与 `lowrank`（rank 64, 100 steps,
  lr 0.01, weight decay 1.0）；seeds `7,11,23,37,53,71,89,101,131,151`；
  `--guard-keep off`；`--eval-thresholds` 0.20–0.80 步长 0.01 共 61 点。
  共 2 datasets × 2 methods × 10 seeds = 40 个新 run。
- **阈值规则与主终点**：沿用第 15 节的五条规则（`fixed_0.5`、
  `train_wrong`、`train_balanced`、`platt_train`、`platt_em_prior`），其中
  `fixed_0.5` 为主终点；其余四条为次要探索性对照，仍不做规则间多重比较
  FWER 声称。主比较为每个 dataset×method 下 final 相对 baseline 的 test
  wrong 配对改善（10-seed 均值、沿用固定种子的 bootstrap 95% CI、双侧精确
  符号检验 p、改善/持平/退化 seed 数），次要报告 balanced accuracy、阈值、
  Brier/ECE 与 EM 估计先验。
- **实现与原始产物**：新增 CLS 导出器
  `crates/trit-wspace/examples/export_sts_cls_embeddings.py`（保留原
  `export_sts_embeddings.py` 的 mean pooling 行为不变）与
  `scripts/sts_cross_family.py`；后者复用 `sts_prior_robust.py` 的冻结阈值
  评估与汇总逻辑。嵌入写入
  `~/trit-data/miniLM-sts/cross_family_bge/`，40 个 run 与 `summary.json`
  写入 `~/trit-data/miniLM-sts/exp_cross_family_bge/`（均不入仓）。结果追加在
  §17.2，不得回改本节协议。

### 17.2 结果

BGE CLS 导出的三份数据与协议一致：STS14 test 3,750 对（positive 1,110，
29.6%）、STS15 test 3,000 对（positive 681，22.7%）、官方 STS-B train 5,749 对
（positive 1,406，24.5%），`dim=384`，`pooling=cls`，嵌入 JSON 的 `model` 均为
`BAAI/bge-small-en-v1.5`。40 个新 run 全部完成，61 点网格与
`threshold_sweep.pair_scores` 均齐全。

**表 17.1** 各规则下 baseline / final 的 test wrong（均值）、final−baseline
配对改善（10 seed 均值、bootstrap 95% CI）、10 seed 胜负，以及阈值均值与
balanced accuracy（baseline→final）。除特别标注外，所有 seed 的符号检验均为
p=0.00195（10/10 改善）。

| 数据集/方法 | 规则 | base wrong | final wrong | Δ [95% CI] | 胜/平/负 | 阈值 base→final | bal acc base→final |
|---|---|---:|---:|---|---:|---|---|
| STS14 block | fixed_0.5 | 833.0 | 715.8 | +117.2 [110.5,124.4] | 10/0/0 | 0.500→0.500 | 0.7817→0.7591 |
| STS14 block | train_wrong | 813.0 | 732.6 | +80.4 [74.3,87.5] | 10/0/0 | 0.610→0.539 | 0.6693→0.7169 |
| STS14 block | train_balanced | 879.0 | 781.6 | +97.4 [70.4,116.9] | 9/0/1 | 0.490→0.447 | 0.7790→0.7920 |
| STS14 block | platt_train | 787.0 | 731.8 | +55.2 [51.0,59.8] | 10/0/0 | 0.600→0.539 | 0.6852→0.7177 |
| STS14 block | platt_em_prior | 833.0 | 735.8 | +97.2 [93.9,100.7] | 10/0/0 | 0.618→0.540 | 0.6582→0.7145 |
| STS14 lowrank | fixed_0.5 | 833.0 | 541.2 | +291.8 [284.5,299.5] | 10/0/0 | 0.500→0.500 | 0.7817→0.7849 |
| STS14 lowrank | train_wrong | 813.0 | 491.5 | +321.5 [310.3,332.9] | 10/0/0 | 0.610→0.459 | 0.6693→0.8331 |
| STS14 lowrank | train_balanced | 879.0 | 525.5 | +353.5 [340.7,365.9] | 10/0/0 | 0.490→0.425 | 0.7790→0.8499 |
| STS14 lowrank | platt_train | 787.0 | 493.4 | +293.6 [280.7,306.0] | 10/0/0 | 0.600→0.460 | 0.6852→0.8313 |
| STS14 lowrank | platt_em_prior | 833.0 | 494.9 | +338.1 [323.5,352.0] | 10/0/0 | 0.618→0.454 | 0.6582→0.8358 |
| STS15 block | fixed_0.5 | 470.0 | 360.3 | +109.7 [104.0,116.0] | 10/0/0 | 0.500→0.500 | 0.8292→0.8057 |
| STS15 block | train_wrong | 410.0 | 369.3 | +40.7 [34.5,46.3] | 10/0/0 | 0.610→0.539 | 0.7259→0.7667 |
| STS15 block | train_balanced | 479.0 | 412.0 | +67.0 [53.5,77.3] | 10/0/0 | 0.490→0.447 | 0.8386→0.8391 |
| STS15 block | platt_train | 399.0 | 368.5 | +30.5 [25.4,35.1] | 10/0/0 | 0.600→0.539 | 0.7423→0.7672 |
| STS15 block | platt_em_prior | 499.0 | 445.1 | +53.9 [49.7,58.4] | 10/0/0 | 0.667→0.595 | 0.6414→0.6872 |
| STS15 lowrank | fixed_0.5 | 470.0 | 303.6 | +166.4 [156.7,174.2] | 10/0/0 | 0.500→0.500 | 0.8292→0.8188 |
| STS15 lowrank | train_wrong | 410.0 | 296.1 | +113.9 [104.0,121.3] | 10/0/0 | 0.610→0.459 | 0.7259→0.8601 |
| STS15 lowrank | train_balanced | 479.0 | 325.7 | +153.3 [146.8,160.9] | 10/0/0 | 0.490→0.425 | 0.8386→0.8789 |
| STS15 lowrank | platt_train | 399.0 | 293.9 | +105.1 [97.1,112.0] | 10/0/0 | 0.600→0.460 | 0.7423→0.8594 |
| STS15 lowrank | platt_em_prior | 499.0 | 293.7 | +205.3 [197.2,212.0] | 10/0/0 | 0.667→0.463 | 0.6414→0.8568 |

**表 17.2** Platt 概率校准与 EM 先验估计（baseline→final 均值）；真实 test
positive 率 STS14=0.296、STS15=0.227，train=0.245。

| 数据集/方法 | 规则 | Brier base→final | ECE base→final | 估计先验 π base→final |
|---|---|---|---:|---|
| STS14 block | platt_train | 0.1423→0.1335 | 0.0698→0.0540 | — |
| STS14 block | platt_em_prior | 0.1494→0.1339 | 0.0969→0.0565 | 0.199→0.240 |
| STS14 lowrank | platt_train | 0.1423→0.1028 | 0.0698→0.0696 | — |
| STS14 lowrank | platt_em_prior | 0.1494→0.1027 | 0.0969→0.0700 | 0.199→0.288 |
| STS15 block | platt_train | 0.0934→0.0888 | 0.0470→0.0412 | — |
| STS15 block | platt_em_prior | 0.1184→0.1057 | 0.1157→0.0960 | 0.111→0.131 |
| STS15 lowrank | platt_train | 0.0934→0.0763 | 0.0470→0.0526 | — |
| STS15 lowrank | platt_em_prior | 0.1184→0.0763 | 0.1157→0.0527 | 0.111→0.225 |

- **固定 0.5 在第三模型家族仍 10/10 seed 正向**：四组 dataset×method 全部
  10/10 改善（p=0.00195）：STS14 block `833.0→715.8`（`+117.2`
  [110.5,124.4]），STS14 lowrank `833.0→541.2`（`+291.8`
  [284.5,299.5]）；STS15 block `470.0→360.3`（`+109.7` [104.0,116.0]），
  STS15 lowrank `470.0→303.6`（`+166.4` [156.7,174.2]）。与 §15/§16 的
  MiniLM 结果相比，raw wrong 的改善方向在换模型家族与换 CLS pooling 后仍复现；
  量级并不完全相同（如 STS15 block 在 BGE 为 `+109.7`，在 L6/L12 分别为
  `+33.9/+46.9`），但三模型没有做跨模型配对检验，不能据此排序。
- **BGE 上固定 0.5 的 raw wrong 改善不是 balanced accuracy 的全胜**：
  baseline 在 STS14/STS15 的预测 positive 率偏高（STS14 0.394 vs 真实 0.296；
  STS15 0.294 vs 真实 0.227），编辑后 fixed 0.5 的预测 positive 率降到
  STS14 block 0.272 / lowrank 0.210 与 STS15 block 0.197 / lowrank 0.179。
  结果四个 fixed 0.5 组合中仅 STS14 lowrank 的 balanced accuracy 略升
  （0.7817→0.7849），其余三组下降（STS14 block 0.7817→0.7591、STS15 block
  0.8292→0.8057、STS15 lowrank 0.8292→0.8188）；raw wrong 的降低主要来自
  减少高 positive 预测偏差，不能当作各类召回都改善。
- **阈值规则仍能调回 balanced accuracy 但常牺牲 raw wrong**：
  `train_balanced` 四组 final balanced accuracy 都高于 fixed 0.5
  （0.7920/0.8499/0.8391/0.8789 vs 0.7591/0.7849/0.8057/0.8188），且在
  STS14 lowrank raw wrong 也更低（525.5 vs 541.2），但其余三组 raw wrong
  高于 fixed 0.5（STS14 block 781.6 vs 715.8，STS15 block 412.0 vs 360.3，
  STS15 lowrank 325.7 vs 303.6）；STS14 block 仅 9/10 seed 改善
  （p=0.0215，CI [70.4,116.9]），是 §15–§17 中首个 `train_balanced` 出现
  单 seed 退化的组合。
- **Platt 与 EM 的模式再次同向**：`platt_train` 的 final Brier 四组均改善
  （0.1423→0.1335 / 0.1423→0.1028 / 0.0934→0.0888 / 0.0934→0.0763），
  ECE 在 STS14 block（0.0698→0.0540）与 STS15 block（0.0470→0.0412）
  改善，STS14 lowrank 基本持平（0.0698→0.0696），STS15 lowrank 变差
  （0.0470→0.0526）。`platt_em_prior` 仍低估目标 positive 率（STS14
  0.199/0.240 vs 真实 0.296；STS15 0.111/0.131 vs 真实 0.227），把 baseline
  阈值推到 0.618/0.667，并在 STS15 把 baseline wrong 从 470.0 恶化到 499.0；
  其较大 delta（如 STS15 lowrank `+205.3`）仍部分来自 baseline 被推偏，不能
  作为先验校正收益的证据。

### 17.3 边界

本节是第三模型家族上的方向复验，不是新的未触碰数据确认：STS14/STS15 的标签已
在第 15/16 节暴露，BGE 只验证跨模型家族与 CLS pooling 的复现性；两套数据集、
两种结构方法、单层 `encoder.layer.0.attention.self.query.weight`、相同超参与
10 seed 均被冻结，未测 BGE 的 12 层联合编辑、其他层 `query`、完整 backbone
微调、mean/CLS 的同模型消融、其他模型家族或新数据集；未对五条阈值规则或三个
backbone 做多重比较 FWER 校正；BGE 预训练语料是否接触过这些文本同样未审计。
不同模型的 baseline、balanced accuracy 与预测 positive 率差异很大，本节没有做
跨模型配对检验，不能声称 BGE 优于或弱于 MiniLM，也不能把 raw wrong 改善解释为
各类召回同时改善。可支持的结论（§17.2 表 17.1，复算脚本
`scripts/sts_cross_family.py`）是：**在不同模型家族、不同 pooling（BGE CLS）上，
固定 0.5 的结构编辑 raw wrong 收益仍在四组 dataset×method 中 10/10 seed 复现
（block `+117.2/+109.7`，lowrank `+291.8/+166.4`）；但 balanced accuracy 并非
普遍改善，`train_balanced`/Platt/EM 的取舍和 EM 先验失真模式继续同向。** 这扩大
了模型家族与 pooling 维度的方向性证据，但仍未解决多层/完整 backbone、逐对显著性
闭环、新数据集或先验漂移问题。

## 18. 未触碰外部 STS16 与先验稳健阈值预注册协议

本节在运行 STS16 实验之前冻结，回应 §17.3 留下的三个缺口中的“新数据集 /
先验漂移”一条：STS14/STS15 标签已在 §15–§17 暴露，需要一份此前从未进入本项目
任何评估、调参或选型的外部集。选择 `mteb/sts16-sts` test split：1,186 对，
`score >= 4.0` 判 positive 时 380 对 positive（32.0%）；本项目此前文档、脚本与
运行产物中均未出现 STS16（检索无命中）。选择时只查看了可用性、样本量与标签
比例，未用其标签或任何模型输出做规则选择。训练与阈值拟合仍只用官方 STS-B
train（5,749 对，positive 1,406，24.5%）。

- **模型与编辑**：三个已冻结模型 `sentence-transformers/all-MiniLM-L6-v2`
  （mean pooling）、`sentence-transformers/all-MiniLM-L12-v2`（mean pooling）与
  `BAAI/bge-small-en-v1.5`（官方 CLS pooling），均为 384 维
  `encoder.layer.0.attention.self.query.weight`、单层 query；结构方法仍为冻结的
  block（G=4,r=8）与 lowrank（rank=64），10 seeds `[7,11,23,37,53,71,89,101,131,151]`，
  61 点阈值网格 0.20–0.80 步长 0.01。
- **评估规则**：保留 §15 的五条规则（`fixed_0.5`、`train_wrong`、
  `train_balanced`、`platt_train`、`platt_em_prior`），另预注册两条只用 train
  与目标未标注分数的先验稳健规则，不含目标标签：
  - `platt_quantile`：在 train 上拟合 Platt 概率 `p(s)`，在目标 test 未标注分数上
    取分位阈值，使目标预测 positive 率等于 train positive 率 24.5%（目标分数
    分布漂移时仍按 train 先验定工作点）；
  - `bootstrap_balanced`：对 train 做 200 次固定种子（1401）有放回重采样，每次
    按 `train_balanced` 的加权误分准则在 61 点网格上选阈值，取 200 个阈值的中位数
    作为最终阈值（不读取目标标签）。
- **主要读数与假设**：主指标为 test wrong 与 balanced accuracy，另报预测
  positive 率、阈值、Platt Brier/ECE 与 EM 估计先验。预先登记的主假设是：
  `fixed_0.5` 在未触碰 STS16 上仍会降低 raw wrong；但由于 STS16 的 positive 率
  （32.0%）高于 train（24.5%），`fixed_0.5` 的 balanced accuracy 未必改善；
  次要比较是 `train_balanced`、`platt_quantile` 与 `bootstrap_balanced` 能否在
  不读目标标签的前提下比 `fixed_0.5` 提高 balanced accuracy，以及是否仍以 raw
  wrong 为代价。每条规则报告 baseline/final 均值、10-seed 配对改善均值与
  bootstrap 95% CI、双侧精确符号检验 p、胜/平/负 seed 数。
- **边界**：只测一个未触碰外部集、三个已冻结模型与两种结构方法；STS16 仍需经过
  三个预训练编码器读取文本，不能排除预训练语料接触；不把 STS16 结果外推为跨领域
  或通用泛化已解决；新规则属于预注册尝试，失败或退化同样如实报告，不因结果回改
  本节规则。

### 18.2 结果

STS16 导出与协议一致：test 1,186 对（positive 380，32.0%），官方 STS-B train
5,749 对（positive 1,406，24.5%），三模型嵌入维度均为 384；L6/L12 为 mean
pooling，BGE 为官方 CLS pooling。60 个 run 全部完成（3 模型×2 方法×10 seeds）。

**表 18.1** STS16 五条原规则：baseline / final test wrong（10-seed 均值）、
配对改善（均值与 bootstrap 95% CI）、胜/平/负 seed 数、阈值均值、balanced
accuracy 与预测 positive 率（baseline→final）。模型 L6/L12/BGE 分别指
`all-MiniLM-L6-v2`、`all-MiniLM-L12-v2`、`bge-small-en-v1.5`。

| 模型 | 方法 | 规则 | base wrong | final wrong | Δ [95% CI] | 胜/平/负 | 阈值 | bal acc | 预测正例率 |
|---|---|---|---:|---:|---|---:|---|---|---|
| L6 | block | fixed_0.5 | 207.0 | 201.5 | +5.5 [+2.3,+8.2] | 8/0/2 | 0.500→0.500 | 0.8027→0.7950 | 0.328→0.296 |
| L6 | block | train_wrong | 223.0 | 206.3 | +16.7 [+13.7,+19.6] | 10/0/0 | 0.580→0.526 | 0.7407→0.7734 | 0.215→0.255 |
| L6 | block | train_balanced | 233.0 | 235.2 | -2.2 [-8.5,+3.9] | 4/0/6 | 0.460→0.424 | 0.8047→0.8128 | 0.394→0.419 |
| L6 | block | platt_train | 223.0 | 209.3 | +13.7 [+11.3,+16.4] | 10/0/0 | 0.593→0.541 | 0.7351→0.7633 | 0.202→0.238 |
| L6 | block | platt_em_prior | 222.0 | 201.3 | +20.7 [+17.6,+23.6] | 10/0/0 | 0.590→0.514 | 0.7378→0.7856 | 0.206→0.273 |
| L6 | lowrank | fixed_0.5 | 207.0 | 188.8 | +18.2 [+15.4,+21.5] | 10/0/0 | 0.500→0.500 | 0.8027→0.7985 | 0.328→0.275 |
| L6 | lowrank | train_wrong | 223.0 | 190.9 | +32.1 [+27.2,+36.5] | 10/0/0 | 0.580→0.452 | 0.7407→0.8247 | 0.215→0.343 |
| L6 | lowrank | train_balanced | 233.0 | 210.4 | +22.6 [+18.7,+26.1] | 10/0/0 | 0.460→0.419 | 0.8047→0.8250 | 0.394→0.390 |
| L6 | lowrank | platt_train | 223.0 | 191.4 | +31.6 [+27.8,+35.5] | 10/0/0 | 0.593→0.455 | 0.7351→0.8228 | 0.202→0.340 |
| L6 | lowrank | platt_em_prior | 222.0 | 197.1 | +24.9 [+20.6,+29.9] | 10/0/0 | 0.590→0.440 | 0.7378→0.8257 | 0.206→0.360 |
| L12 | block | fixed_0.5 | 213.0 | 202.8 | +10.2 [+5.7,+14.6] | 8/1/1 | 0.500→0.500 | 0.7962→0.7955 | 0.326→0.301 |
| L12 | block | train_wrong | 239.0 | 206.2 | +32.8 [+29.1,+36.3] | 10/0/0 | 0.600→0.524 | 0.7071→0.7774 | 0.171→0.265 |
| L12 | block | train_balanced | 223.0 | 221.5 | +1.5 [-6.5,+8.9] | 6/0/4 | 0.470→0.439 | 0.8039→0.8154 | 0.368→0.393 |
| L12 | block | platt_train | 229.0 | 208.5 | +20.5 [+16.4,+24.6] | 10/0/0 | 0.592→0.543 | 0.7209→0.7643 | 0.181→0.238 |
| L12 | block | platt_em_prior | 242.0 | 207.0 | +35.0 [+30.6,+39.6] | 10/0/0 | 0.607→0.522 | 0.7011→0.7774 | 0.164→0.267 |
| L12 | lowrank | fixed_0.5 | 213.0 | 189.6 | +23.4 [+18.3,+28.3] | 10/0/0 | 0.500→0.500 | 0.7962→0.7983 | 0.326→0.276 |
| L12 | lowrank | train_wrong | 239.0 | 191.5 | +47.5 [+44.1,+51.3] | 10/0/0 | 0.600→0.454 | 0.7071→0.8220 | 0.171→0.338 |
| L12 | lowrank | train_balanced | 223.0 | 204.5 | +18.5 [+13.5,+23.8] | 10/0/0 | 0.470→0.428 | 0.8039→0.8248 | 0.368→0.376 |
| L12 | lowrank | platt_train | 229.0 | 190.6 | +38.4 [+35.2,+41.9] | 10/0/0 | 0.592→0.458 | 0.7209→0.8207 | 0.181→0.333 |
| L12 | lowrank | platt_em_prior | 242.0 | 195.4 | +46.6 [+43.3,+49.4] | 10/0/0 | 0.607→0.445 | 0.7011→0.8238 | 0.164→0.352 |
| BGE | block | fixed_0.5 | 215.0 | 189.9 | +25.1 [+22.1,+28.4] | 10/0/0 | 0.500→0.500 | 0.8242→0.8196 | 0.399→0.329 |
| BGE | block | train_wrong | 205.0 | 192.3 | +12.7 [+8.3,+17.6] | 10/0/0 | 0.610→0.539 | 0.7588→0.7908 | 0.217→0.265 |
| BGE | block | train_balanced | 224.0 | 227.0 | -3.0 [-10.2,+3.6] | 4/1/5 | 0.490→0.447 | 0.8242→0.8223 | 0.420→0.422 |
| BGE | block | platt_train | 208.0 | 192.4 | +15.6 [+11.6,+20.2] | 10/0/0 | 0.600→0.539 | 0.7625→0.7909 | 0.233→0.265 |
| BGE | block | platt_em_prior | 202.0 | 189.2 | +12.8 [+9.3,+16.6] | 10/0/0 | 0.588→0.503 | 0.7780→0.8179 | 0.256→0.323 |
| BGE | lowrank | fixed_0.5 | 215.0 | 189.8 | +25.2 [+22.0,+28.6] | 10/0/0 | 0.500→0.500 | 0.8242→0.8072 | 0.399→0.298 |
| BGE | lowrank | train_wrong | 205.0 | 199.1 | +5.9 [+2.0,+9.5] | 7/0/3 | 0.610→0.459 | 0.7588→0.8236 | 0.217→0.360 |
| BGE | lowrank | train_balanced | 224.0 | 219.0 | +5.0 [+0.3,+9.7] | 8/0/2 | 0.490→0.425 | 0.8242→0.8268 | 0.420→0.415 |
| BGE | lowrank | platt_train | 208.0 | 199.0 | +9.0 [+4.6,+13.2] | 9/0/1 | 0.600→0.460 | 0.7625→0.8229 | 0.233→0.358 |
| BGE | lowrank | platt_em_prior | 202.0 | 208.9 | -6.9 [-13.0,-0.7] | 2/1/7 | 0.588→0.441 | 0.7780→0.8264 | 0.256→0.390 |

**表 18.2** STS16 两条新增 train-only 先验稳健规则（列义同表 18.1）。

| 模型 | 方法 | 规则 | base wrong | final wrong | Δ [95% CI] | 胜/平/负 | 阈值 | bal acc | 预测正例率 |
|---|---|---|---:|---:|---|---:|---|---|---|
| L6 | block | platt_quantile | 214.0 | 207.2 | +6.8 [+5.0,+8.8] | 10/0/0 | 0.558→0.535 | 0.7615→0.7681 | 0.245→0.245 |
| L6 | block | bootstrap_balanced | 229.0 | 234.4 | -5.4 [-11.8,+0.5] | 4/0/6 | 0.470→0.425 | 0.8023→0.8129 | 0.379→0.417 |
| L6 | lowrank | platt_quantile | 214.0 | 193.8 | +20.2 [+15.8,+24.6] | 10/0/0 | 0.558→0.521 | 0.7615→0.7811 | 0.245→0.245 |
| L6 | lowrank | bootstrap_balanced | 229.0 | 207.9 | +21.1 [+16.0,+26.0] | 10/0/0 | 0.470→0.421 | 0.8023→0.8260 | 0.379→0.386 |
| L12 | block | platt_quantile | 216.0 | 207.3 | +8.7 [+5.0,+12.4] | 9/0/1 | 0.553→0.538 | 0.7596→0.7681 | 0.245→0.245 |
| L12 | block | bootstrap_balanced | 223.0 | 224.8 | -1.8 [-10.8,+7.1] | 4/0/6 | 0.470→0.437 | 0.8039→0.8142 | 0.368→0.397 |
| L12 | lowrank | platt_quantile | 216.0 | 194.6 | +21.4 [+16.2,+27.0] | 10/0/0 | 0.553→0.524 | 0.7596→0.7803 | 0.245→0.245 |
| L12 | lowrank | bootstrap_balanced | 223.0 | 204.2 | +18.8 [+14.0,+23.2] | 10/0/0 | 0.470→0.428 | 0.8039→0.8250 | 0.368→0.375 |
| BGE | block | platt_quantile | 202.0 | 196.9 | +5.1 [+1.6,+8.7] | 8/1/1 | 0.595→0.554 | 0.7732→0.7781 | 0.245→0.245 |
| BGE | block | bootstrap_balanced | 212.0 | 227.3 | -15.3 [-21.4,-9.2] | 1/0/9 | 0.510→0.447 | 0.8205→0.8222 | 0.383→0.423 |
| BGE | lowrank | platt_quantile | 202.0 | 195.8 | +6.2 [+3.2,+9.0] | 9/0/1 | 0.595→0.535 | 0.7732→0.7792 | 0.245→0.245 |
| BGE | lowrank | bootstrap_balanced | 212.0 | 219.0 | -7.0 [-11.7,-2.3] | 1/0/9 | 0.510→0.425 | 0.8205→0.8268 | 0.383→0.415 |

**表 18.3** STS16 Platt 概率校准与 EM 先验估计（baseline→final）；真实 test
positive 率为 0.320。

| 模型 | 方法 | 规则 | Brier | ECE | EM 估计先验 π |
|---|---|---|---|---|---:|
| L6 | block | platt_train | 0.1337→0.1259 | 0.0738→0.0509 | — |
| L6 | block | platt_em_prior | 0.1329→0.1226 | 0.0704→0.0287 | 0.250→0.308 |
| L6 | lowrank | platt_train | 0.1337→0.1334 | 0.0738→0.1136 | — |
| L6 | lowrank | platt_em_prior | 0.1329→0.1377 | 0.0704→0.1204 | 0.250→0.361 |
| L12 | block | platt_train | 0.1373→0.1258 | 0.0870→0.0565 | — |
| L12 | block | platt_em_prior | 0.1421→0.1229 | 0.1032→0.0369 | 0.217→0.297 |
| L12 | lowrank | platt_train | 0.1373→0.1349 | 0.0870→0.1170 | — |
| L12 | lowrank | platt_em_prior | 0.1421→0.1382 | 0.1032→0.1226 | 0.217→0.353 |
| BGE | block | platt_train | 0.1205→0.1141 | 0.0639→0.0317 | — |
| BGE | block | platt_em_prior | 0.1177→0.1139 | 0.0477→0.0296 | 0.277→0.345 |
| BGE | lowrank | platt_train | 0.1205→0.1343 | 0.0639→0.1130 | — |
| BGE | lowrank | platt_em_prior | 0.1177→0.1415 | 0.0477→0.1216 | 0.277→0.391 |

- **预注册主假设只得到弱确认**：`fixed_0.5` 在六个 model×method 组合中
  raw wrong 降幅方向全部为正，但幅度远小于 STS14/STS15：L6 `+5.5`（block，
  8/0/2，p=0.1094）与 `+18.2`（lowrank，10/0/0，p=0.00195）；L12 `+10.2`
  （block，8/1/1，p=0.03906）与 `+23.4`（lowrank，10/0/0，p=0.00195）；
  BGE `+25.1`（block）与 `+25.2`（lowrank，均 10/0/0，p=0.00195）。也就是说
  lowrank 与 BGE 两方法各自 10/10 seed 改善，但 MiniLM 的 block 在 STS16 上
  seed 级符号检验不显著（L6 p=0.1094），不能把 STS14/STS15 的 10/10 幅度直接
  外推到新数据集。STS16 baseline wrong 仅 207–215/1,186（约 17.5%–18.1%），
  比 STS14/STS15 的 baseline 错误率更低，剩余改善空间也更小（§18.2 表 18.1）。
- **fixed 0.5 的 balanced accuracy 在 STS16 没有改善**：六个组合中五组 final
  balanced accuracy 低于 baseline（L6 block 0.8027→0.7950、L6 lowrank
  0.8027→0.7985、L12 block 0.7962→0.7955、BGE block 0.8242→0.8196、BGE
  lowrank 0.8242→0.8072），仅 L12 lowrank 微升（0.7962→0.7983）。编辑后
  fixed 0.5 的预测 positive 率从 baseline 的 0.326–0.399 降到 0.275–0.329，
  而真实正例率是 0.320；BGE block 的 final positive 率 0.329 已接近目标先验，
  但 balanced accuracy 仍略降，说明“raw wrong 改善”与“balanced accuracy
  改善”在未触碰 STS16 上继续分离。
- **balanced 阈值提高 balanced accuracy 但以 raw wrong 为代价**：
  `train_balanced` 六个组合 final balanced accuracy 均高于 fixed 0.5
  （0.8128/0.8250/0.8154/0.8248/0.8223/0.8268 vs 0.7950/0.7985/0.7955/
  0.7983/0.8196/0.8072），但 raw wrong 变化在 block 为负
  （L6 −2.2，4/0/6；L12 +1.5，6/0/4；BGE −3.0，4/1/5），即使 lowrank 为正
  （+22.6/+18.5/+5.0）也低于同组 fixed 0.5 的 final wrong（例如 BGE lowrank
  219.0 vs 189.8）。它把预测 positive 率抬高到 0.39–0.42（高于真实 0.320），
  用更多假阳性换召回，因而不能同时满足两种指标。`train_wrong` 同样未击败
  fixed 0.5：虽然其自身 baseline 较差、final balanced accuracy 可升到
  0.7734–0.8247，但六组 final wrong（190.9–206.3）均高于同组 fixed 0.5 的
  final wrong（188.8–202.8）。
- **两条新增先验稳健规则未解决先验漂移**：`platt_quantile` 将目标预测正例率
  强制为 train 的 24.5%，六组预测正例率均为 0.245，raw wrong 改善仅
  +5.1–+21.4，final balanced accuracy（0.7681–0.7811）六组均低于 fixed 0.5
  与 `train_balanced`；说明只用 train 先验做分位匹配在目标先验更高（32.0%）
  时系统性少报正例。`bootstrap_balanced` 的 final balanced accuracy 与
  `train_balanced` 接近（0.8129–0.8268），但 raw wrong 在 block 三组均退化
  （L6 −5.4、L12 −1.8、BGE −15.3，BGE 仅 1/10 seed 改善），BGE lowrank 也
  退化 −7.0（1/10）；bootstrap 平滑没有修复目标分布漂移下的工作点问题。
- **校准与 EM 在 STS16 呈现不同图景**：`platt_train` 的 final Brier 在 L6
  block（0.1337→0.1259）、L6 lowrank（0.1337→0.1334）、L12 block
  （0.1373→0.1258）、L12 lowrank（0.1373→0.1349）与 BGE block
  （0.1205→0.1141）改善，仅 BGE lowrank 变差（0.1205→0.1343）；ECE 则在
  三个 block 改善（0.0738→0.0509、0.0870→0.0565、0.0639→0.0317）、三个
  lowrank 变差（0.0738→0.1136、0.0870→0.1170、0.0639→0.1130），与 §15–§17
  的 “block ECE 改善、lowrank 变差” 模式一致。EM 估计先验在 STS16 不再像
  STS14/STS15 那样严重低估：block final 估计 0.297–0.345 接近真实 0.320，
  但 lowrank final 估计 0.353–0.391 反而高于目标，BGE lowrank 因此退化
  −6.9（2/1/7，p=0.1797）且 ECE 从 0.0477 恶化到 0.1216；EM 的 baseline
  阈值较高（0.588–0.607）使 baseline wrong 偏低，单看 delta 容易把“baseline
  被推偏后的回升”误读为校准收益（§18.2 表 18.3）。

### 18.3 边界

STS16 是唯一未触碰外部集，但 1,186 对样本量较小、baseline 错误率仅约
17.5%–18.1%，且三个预训练编码器是否在预训练语料中接触过 STS16 文本未审计；
不能据此外推为跨领域或通用泛化已解决。固定 0.5 的 raw wrong 收益在 lowrank 与
BGE 上 10/10 seed 复现，但在 MiniLM block 上仅 8/10 seed 且符号检验不显著
（L6 p=0.1094），balanced accuracy 六组均未稳定提高（五降一微升）；新增两条
train-only 规则 `platt_quantile` 与 `bootstrap_balanced` 均未同时改善 raw
wrong 与 balanced accuracy，阈值先验漂移仍是未解决缺口。本节未对七条规则做
多重比较校正，§19 的逐对审计只覆盖 STS14/STS15 已有的 3 模型×2 方法×10 seeds
run，不包含 STS16；后续若把 STS16 纳入主家族，需要另行预注册逐对检验与 FWER。

## 19. 逐对显著性与多重比较闭环协议

本节复用已冻结的 3 个模型 × STS14/STS15 × block/lowrank × 10 seeds 共 120 个
run（§15–§17），不新增训练、不回改任何编辑或阈值；只对保存的
`threshold_sweep.pair_scores` 做逐对统计审计，补齐 §14.4/§16.3/§17.3 指出的
“只有 seed 级符号检验、没有逐对 McNemar 与 FWER 校正”缺口。

- **逐对检验**：对每个 model×dataset×method×rule 组合，读取每个 seed 的
  baseline/final 精确平方阈值预测，对每一对样本计算 10 seed 平均正确率变化；
  主检验为以 pair 为重抽样单位的符号翻转置换检验（20,000 次、固定 seed 1901）
  检验平均 wrong 降幅是否为零，同时给按 pair 的 20,000 次 cluster bootstrap
  95% CI。辅以每个 seed 内的精确 McNemar 检验（只计 discordant pair），报告
  10 个 seed 的 p 最小值/中位数/最大值与 p<0.05 的 seed 数，以及把 10 seed
  discordant 计数合并后的描述性 McNemar p（明确其 pair 不独立）。
- **多重比较家族**：主家族为 `fixed_0.5` 下 3 模型×2 数据集×2 方法共 12 个
  pair-level 置换检验 p，报告 Holm 与 BH 校正；次家族为全部 5 条规则×12 组合
  共 60 个检验，报告 BH/Holm 与通过数。所有 p 值使用同一置换抽样数，未通过
  校正的结果不得写成显著。
- **跨模型配对比较**：同一数据集、同一方法与同一 seed 下，把两模型的
  `improvement = baseline wrong - final wrong` 配对，对 3 个模型对×2 数据集×
  2 方法=12 个比较做精确配对符号翻转（2^10 种符号、双侧）检验改善量之差是否
  为零，并报 Holm 校正；该检验衡量“哪个模型 raw wrong 改善更大”，不检验
  balanced accuracy 或最终精度排序，不能据此声称某模型整体更好。
- **边界**：两套数据集标签已暴露；pair-level 置换把 10 seed 平均后的 pair 当
  独立单位，条件于固定 10 seed，未做 seed 内层次重抽样；McNemar 合并 p 仅作
  描述，不进入主家族；本审计仍限单层 query、两种结构和已冻结工作点。

### 19.2 结果

**表 19.1** `fixed_0.5` 下 12 组 pair-level 显著性审计（20,000 次符号翻转置换与
20,000 次 pair cluster bootstrap，固定 seed 1901/1902）。`Δwrong` 为 10-seed
均值；`改/退/平` 为 10-seed 平均后 pair 改善/退化/不变的对数；CI 与置换 p 为
pair 为单位的读数；`McNemar 中位` 为 10 个 seed 内精确 McNemar p 的中位数，
`p<0.05` 为 10 个 seed 中显著的个数；最后两列为 10-seed 合并的 discordant
`b/c`（baseline wrong→final right / baseline right→final wrong），仅作描述。

| 模型 | 数据集 | 方法 | Δwrong | 改/退/平 pair | pair CI | 置换 p | Holm p | McNemar 中位 | p<0.05 | 合并 b/c |
|---|---|---|---:|---:|---|---:|---:|---:|---:|---:|
| L6 | STS14 | block | +118.1 | 483/389/2878 | [+0.023,+0.040] | 0.00005 | 0.00060 | 6.45e-09 | 10/10 | 2562/1381 |
| L6 | STS14 | lowrank | +340.4 | 682/480/2588 | [+0.079,+0.103] | 0.00005 | 0.00060 | 7.22e-41 | 10/10 | 5061/1657 |
| L6 | STS15 | block | +33.9 | 237/245/2518 | [+0.004,+0.019] | 0.00385 | 0.00385 | 0.0156 | 7/10 | 1222/883 |
| L6 | STS15 | lowrank | +106.6 | 331/335/2334 | [+0.026,+0.045] | 0.00005 | 0.00060 | 6.22e-09 | 10/10 | 2185/1119 |
| L12 | STS14 | block | +148.8 | 516/392/2842 | [+0.031,+0.048] | 0.00005 | 0.00060 | 5.15e-14 | 10/10 | 2795/1307 |
| L12 | STS14 | lowrank | +350.4 | 703/490/2557 | [+0.081,+0.106] | 0.00005 | 0.00060 | 2.22e-41 | 10/10 | 5237/1733 |
| L12 | STS15 | block | +46.9 | 266/249/2485 | [+0.008,+0.023] | 0.00020 | 0.00060 | 0.00127 | 10/10 | 1313/844 |
| L12 | STS15 | lowrank | +131.5 | 369/324/2307 | [+0.034,+0.054] | 0.00005 | 0.00060 | 1.24e-13 | 10/10 | 2293/978 |
| BGE | STS14 | block | +117.2 | 479/383/2888 | [+0.021,+0.042] | 0.00005 | 0.00060 | 3.22e-07 | 10/10 | 3118/1946 |
| BGE | STS14 | lowrank | +291.8 | 679/600/2471 | [+0.065,+0.091] | 0.00005 | 0.00060 | 2.73e-25 | 10/10 | 5345/2427 |
| BGE | STS15 | block | +109.7 | 294/197/2509 | [+0.026,+0.047] | 0.00005 | 0.00060 | 9.40e-10 | 10/10 | 2068/971 |
| BGE | STS15 | lowrank | +166.4 | 374/311/2315 | [+0.044,+0.067] | 0.00005 | 0.00060 | 2.58e-17 | 10/10 | 2797/1133 |

- **十二个 `fixed_0.5` 主检验全部通过 Holm 校正**：pair-level 置换 p 最大为
  L6/STS15/block 的 0.00385，其余 11 组为 0.00005–0.00020（20,000 次抽样的
  分辨率下限附近），12 个 Holm p 最大 0.00385、其余 11 个为 0.00060；12 组
  pair cluster bootstrap 95% CI 均不含 0（§19.2 表 19.1）。
- **逐 seed McNemar 与 pair 幅度检验方向一致但有细节差异**：12 组中 11 组
  10 个 seed 的精确 McNemar p 均小于 0.05；唯一例外是 L6/STS15/block
  （7/10 个 seed p<0.05，中位 p=0.0156），与该组 seed 级符号检验 7/10
  （p=0.3438，§15.2）相同，说明其收益弱于其他 11 组。另一方面，L6/STS15/block
  与 L6/STS15/lowrank 的改善 pair 数略少于退化 pair 数（237/245、331/335），
  但平均 wrong 降幅仍显著为正（+33.9/+106.6；pair CI [+0.004,+0.019] /
  [+0.026,+0.045]），说明 pair 幅度检验捕捉到了“少数大改善抵消多数小退化”，
  但不能把它解释成多数样本都获益。
- **全部 5 规则×12 组次家族**：60 个 pair-level 置换检验做多重比较后，Holm
  显著 57/60、BH 显著 58/60；Holm 未通过的 3 个为 L6/STS15/block 的
  `train_wrong`（p=0.0182，Holm=0.0546，BH=0.0188）、`train_balanced`
  （p=0.0748，Holm=0.1497）与 L12/STS15/block 的 `train_balanced`
  （p=0.1416，Holm=0.1497）。即 STS15 block 上不同阈值规则噪声较大，不能只看
  seed 均值就把该组合的每条规则都写成显著。
- **跨模型配对改善差（`fixed_0.5`，10 seed 精确配对符号翻转）**：L12 相对 L6
  在 STS14 block（−30.7，p=0.0020，Holm=0.0234）、STS15 block（−13.0，
  p=0.0078，Holm=0.0234）与 STS15 lowrank（−24.9，p=0.0020，Holm=0.0234）
  的 wrong 降幅更大，STS14 lowrank（−10.0，p=0.1113，Holm=0.2227）不显著；
  L6 相对 BGE 在 STS14 lowrank 改善更大（+48.6，Holm=0.0234），但在 STS15
  block 与 lowrank 更小（−75.8/−59.8，均 Holm=0.0234），STS14 block 无差
  （+0.9，Holm=0.8672）；L12 相对 BGE 在 STS14 block/lowrank 更大
  （+31.6/+58.6）而在 STS15 block/lowrank 更小（−62.8/−34.9），四组比较全部
  通过 Holm（Holm=0.0234）。这些结果说明 raw wrong 降幅的模型排序随数据集和
  方法翻转，不能写成某个模型整体更优；balanced accuracy 与最终精度排序不在
  本检验范围内。

### 19.3 边界

本审计只复算已有 120 个 run 的逐对预测，没有新增训练、没有重新选阈值，也没有
改变 §15–§17 的冻结规则。pair-level 置换把 10 seed 平均后的 pair 视为抽样单位，
条件于固定 10 个 seed，未做 seed 内层次重抽样；20,000 次 Monte Carlo 的最小
可报 p 约为 0.00005，不能把 12 个 p=0.00005 理解为同一个真实精度。合并
discordant 的 McNemar p 忽略了同名 pair 跨 seed 的重复，只作描述、不用于
多重比较结论。跨模型配对只检验 `fixed_0.5` raw wrong 改善差，不检验
balanced accuracy、Brier/ECE 或最终精度，不能据此声称某一模型整体更好；所有
数据集标签此前已暴露，且仍限于单层 query 与 block/lowrank 两种结构方法。

## 20. 同模型 BGE pooling 消融预注册协议

§17.2 的 BGE 结果使用官方 CLS pooling，但未单独分离“模型家族”和“pooling
方式”两个因素。本节在同一模型 `BAAI/bge-small-en-v1.5`、同一
`encoder.layer.0.attention.self.query.weight` 之外的所有设置与 §17 一致的前提
下，只把 pool 方式从 CLS 换成 mean（attention mask 加权平均 + L2 normalize），
以检验 §17 观察到的 fixed 0.5 raw wrong 改善与 balanced accuracy 偏离是否依赖
CLS。

- 数据、query 层、block/lowrank、10 seeds、61 点网格、五条阈值规则与 §17.1
  完全相同；mean embedding 用既有 `export_sts_embeddings.py`（mean pooling + L2）
  重新导出 STS14/STS15 test 与官方 STS-B train，写到独立
  `cross_family_bge_mean/`，运行产物写到 `exp_cross_family_bge_mean/`，均不入仓。
- 主比较为同数据集、同方法下 CLS 与 mean 的 10-seed 配对改善差
  （δ_CLS − δ_mean），报告精确配对符号翻转 p（2^10 符号、双侧）与 bootstrap
  95% CI；同时并排报 fixed 0.5 raw wrong、balanced accuracy、预测 positive 率，
  以及五条规则全表。多重比较按数据集×方法 4 组做 Holm 校正。
- 边界：仅一个模型、单层 layer 0 query、两种结构方法、STS14/STS15（标签已在
  §15–§17 暴露）；只分离同模型 mean/CLS，不改模型权重或结构参数化，不把结果
  外推为所有模型 pooling 的普遍规律。

### 20.2 结果

BGE mean 导出与 §17 使用同一三份数据：STS14 test 3,750 对（positive 1,110）、
STS15 test 3,000 对（positive 681）、STS-B train 5,749 对（positive 1,406），
`dim=384`；40 个 run 全部完成。下面 CLS 列即 §17.2 的已冻结结果，mean 列为
本次同模型 mean pooling 消融结果。

**表 20.1** `fixed_0.5` 下 BGE 同模型 CLS 与 mean pooling 的对比（列义同表 18.1）。

| 数据集/方法 | pooling | base wrong | final wrong | Δ [95% CI] | 胜/平/负 | bal acc | 预测正例率 |
|---|---|---:|---:|---|---:|---|---|
| sts14/block | CLS | 833.0 | 715.8 | +117.2 [+110.5,+124.4] | 10/0/0 | 0.7817→0.7591 | 0.394→0.272 |
| sts14/block | MEAN | 938.0 | 756.0 | +182.0 [+177.2,+187.2] | 10/0/0 | 0.7741→0.7601 | 0.447→0.300 |
| sts14/lowrank | CLS | 833.0 | 541.2 | +291.8 [+284.5,+299.5] | 10/0/0 | 0.7817→0.7849 | 0.394→0.210 |
| sts14/lowrank | MEAN | 938.0 | 572.9 | +365.1 [+356.3,+373.5] | 10/0/0 | 0.7741→0.7784 | 0.447→0.218 |
| sts15/block | CLS | 470.0 | 360.3 | +109.7 [+104.0,+116.0] | 10/0/0 | 0.8292→0.8057 | 0.294→0.197 |
| sts15/block | MEAN | 514.0 | 359.5 | +154.5 [+149.0,+159.5] | 10/0/0 | 0.8399→0.8224 | 0.335→0.218 |
| sts15/lowrank | CLS | 470.0 | 303.6 | +166.4 [+156.7,+174.2] | 10/0/0 | 0.8292→0.8188 | 0.294→0.179 |
| sts15/lowrank | MEAN | 514.0 | 306.9 | +207.1 [+202.7,+211.4] | 10/0/0 | 0.8399→0.8214 | 0.335→0.185 |

**表 20.2** `fixed_0.5` 同数据集、同方法、同 seed 的配对改善差
`δ_CLS − δ_mean`（10-seed 均值、bootstrap 95% CI、胜/平/负 seed 数、精确配对
符号翻转 p）。

| 数据集/方法 | δ_CLS−δ_mean [95% CI] | 正/负/零 | p |
|---|---:|---:|---:|
| sts14/block | -64.8 [-72.4,-56.1] | 0/10/0 | 0.00195 |
| sts14/lowrank | -73.3 [-86.1,-59.6] | 0/10/0 | 0.00195 |
| sts15/block | -44.8 [-52.5,-35.1] | 0/10/0 | 0.00195 |
| sts15/lowrank | -40.7 [-48.9,-33.2] | 0/10/0 | 0.00195 |

**表 20.3** 其余四条规则 CLS/mean 并排对比（配对改善均值、bootstrap 95% CI、
胜/平/负 seed 数、final balanced accuracy）。

| 数据集/方法 | 规则 | CLS Δ [95% CI] | CLS 胜/平/负 | CLS final bal | mean Δ [95% CI] | mean 胜/平/负 | mean final bal |
|---|---|---:|---:|---:|---:|---:|---:|
| sts14/block | train_wrong | +80.4 [+74.3,+87.5] | 10/0/0 | 0.7169 | +33.1 [+26.5,+39.6] | 10/0/0 | 0.7083 |
| sts14/block | train_balanced | +97.4 [+70.4,+116.9] | 9/0/1 | 0.7920 | +12.9 [-3.0,+30.3] | 5/1/4 | 0.7865 |
| sts14/block | platt_train | +55.2 [+51.0,+59.8] | 10/0/0 | 0.7177 | +32.6 [+25.9,+39.5] | 10/0/0 | 0.7020 |
| sts14/block | platt_em_prior | +97.2 [+93.9,+100.7] | 10/0/0 | 0.7145 | +62.3 [+55.7,+69.3] | 10/0/0 | 0.6986 |
| sts14/lowrank | train_wrong | +321.5 [+310.3,+332.9] | 10/0/0 | 0.8331 | +265.4 [+255.5,+275.2] | 10/0/0 | 0.8215 |
| sts14/lowrank | train_balanced | +353.5 [+340.7,+365.9] | 10/0/0 | 0.8499 | +272.6 [+258.8,+285.1] | 10/0/0 | 0.8409 |
| sts14/lowrank | platt_train | +293.6 [+280.7,+306.0] | 10/0/0 | 0.8313 | +270.1 [+260.5,+279.9] | 10/0/0 | 0.8161 |
| sts14/lowrank | platt_em_prior | +338.1 [+323.5,+352.0] | 10/0/0 | 0.8358 | +305.7 [+294.9,+316.7] | 10/0/0 | 0.8234 |
| sts15/block | train_wrong | +40.7 [+34.5,+46.3] | 10/0/0 | 0.7667 | +13.8 [+6.4,+20.7] | 9/0/1 | 0.7619 |
| sts15/block | train_balanced | +67.0 [+53.5,+77.3] | 10/0/0 | 0.8391 | +21.8 [+11.7,+32.7] | 9/0/1 | 0.8460 |
| sts15/block | platt_train | +30.5 [+25.4,+35.1] | 10/0/0 | 0.7672 | +17.7 [+15.1,+20.6] | 10/0/0 | 0.7586 |
| sts15/block | platt_em_prior | +53.9 [+49.7,+58.4] | 10/0/0 | 0.6872 | +48.5 [+42.9,+54.6] | 10/0/0 | 0.6726 |
| sts15/lowrank | train_wrong | +113.9 [+104.0,+121.3] | 10/0/0 | 0.8601 | +100.1 [+93.2,+107.5] | 10/0/0 | 0.8581 |
| sts15/lowrank | train_balanced | +153.3 [+146.8,+160.9] | 10/0/0 | 0.8789 | +109.0 [+95.5,+122.1] | 10/0/0 | 0.8748 |
| sts15/lowrank | platt_train | +105.1 [+97.1,+112.0] | 10/0/0 | 0.8594 | +109.0 [+102.7,+115.8] | 10/0/0 | 0.8547 |
| sts15/lowrank | platt_em_prior | +205.3 [+197.2,+212.0] | 10/0/0 | 0.8568 | +216.4 [+209.3,+223.8] | 10/0/0 | 0.8500 |

- **mean pooling 的 `fixed_0.5` 改善幅度更大，但主要是 baseline 更难**：同模型
  换 mean 后 baseline wrong 升高（STS14 833→938，STS15 470→514），baseline
  预测 positive 率也更高（0.394→0.447、0.294→0.335）。结果 mean 的 10-seed
  raw wrong 改善在四组均大于 CLS（+182.0/+365.1/+154.5/+207.1 vs
  +117.2/+291.8/+109.7/+166.4；配对差 δ_CLS−δ_mean 为 −64.8/−73.3/−44.8/
  −40.7，四组均 0/10/0 且精确配对 p=0.00195，Holm=0.0078，§20.2 表 20.1–20.2）。
  但 mean 的 final wrong 只在 STS15 block 略低于 CLS（359.5 vs 360.3），其余
  三组高于 CLS（756.0 vs 715.8、572.9 vs 541.2、306.9 vs 303.6）；“改善量更大”
  主要来自更差的 baseline，不能据此声称 mean pooling 本身更优。
- **两种 pooling 都复现 fixed 0.5 的 balanced accuracy 偏离**：mean 的
  balanced accuracy 同样是三组下降、一组微升（STS14 block 0.7741→0.7601、
  STS14 lowrank 0.7741→0.7784、STS15 block 0.8399→0.8224、STS15 lowrank
  0.8399→0.8214），与 §17.2 CLS 的“三降一微升”一致；final 预测 positive 率
  均从偏高降到目标先验附近或以下（mean final 0.300/0.218/0.218/0.185，
  CLS final 0.272/0.210/0.197/0.179；STS14 真实 0.296、STS15 真实 0.227）。
  因此 §17.2 的“raw wrong 改善与 balanced accuracy 脱钩”不是 CLS 独有，
  而是两种 pooling 都出现。
- **其余四条规则的质量排序大体同向但并非逐项相同**：`train_balanced` 在
  mean 下除 STS15 block（+21.8，9/0/1）外，STS14 block 仅 +12.9（5/1/4，
  CI [−3.0,+30.3]），STS15 lowrank +109.0；final balanced accuracy 仍高于同
  pooling 的 fixed 0.5，代价是 raw wrong 低于 CLS 的 `train_balanced`。
  `platt_train` 在 STS15 lowrank mean 略高于 CLS（+109.0 vs +105.1），
  `platt_em_prior` 在 STS15 lowrank mean 也略高于 CLS（+216.4 vs +205.3），
  其余组合 CLS 的配对改善更大；EM 在两种 pooling 下都仍把 baseline 阈值推高
  并随后回调，仍不能当作先验校准已解决（§20.2 表 20.3）。

### 20.3 边界

本节只分离同一 `BAAI/bge-small-en-v1.5` 模型的 mean 与 CLS pooling，数据仍为
STS14/STS15（标签已在 §15–§17 暴露），只测 layer 0 单层 query 与 block/lowrank
两种结构方法，10 seed 的精确配对符号检验最小 p 为 0.00195；未测其他 pooling
（如 max、weighted mean）、其他层或多层联合、其他模型家族或未触碰 STS16。
结论是 §17.2 的 BGE CLS 方向与 balanced accuracy 偏离在 mean pooling 下同样
存在，而 fixed 0.5 raw wrong 改善的绝对量受 pooling 对应的 baseline 难度影响，
不能把 CLS 或 mean 中任一者写成普遍更优；balanced accuracy 与 raw wrong 的
工作点冲突仍需按目标先验另行解决。


## 21. 类别均衡结构编辑探索：positive 配对加权（探索性）

§18–§20 显示阈值规则无法同时保住 raw wrong 与 balanced accuracy：fixed 0.5 上
编辑后的 balanced accuracy 在 STS16 六组中五降一微升，而 `train_balanced` 类规则
提高 balanced accuracy 时又抬高 raw wrong。一个直接的结构侧解释是：block/lowrank
的连续松弛对称 margin loss 对全部 train 配对等权，而官方 STS-B train 的 positive
比例只有 24.5%，负例在总损失中占约 75.5%，编辑可能偏向多数负例。

- **干预**：给 block/lowrank 的 `pair_grads` 增加 `--positive-weight w`，只把
  positive 配对的损失与梯度权重乘以 w，并按两类总权重归一化（等价于 w=1 时
  退回原损失）；其余训练超参、数据、seed、网格、结构参数全部保持 §18 冻结值。
  主设置取 `w = n_neg / n_pos = 4343/1406 ≈ 3.088905`，使 train 两类总权重
  相等；同时记录 `positive_weight` 与 weighted `initial_loss/final_loss`。
- **评估**：在 STS16 上运行 3 个模型（L6/L12/BGE）× block/lowrank × 10 seeds
  共 60 个加权 run，与 §18 已冻结的同 seed 未加权 run 做配对比较。主读数仍是
  `fixed_0.5` 的 final wrong 与 balanced accuracy；次读数报预测 positive 率、
  `train_balanced`/`platt_train` 等规则及 final threshold。所有规则只从模型输出
  重算，不读目标标签做阈值选择。
- **假设**：若 balanced accuracy 下降主要来自损失类别不均衡，则加权编辑应在
  不显著损害 raw wrong 的前提下提高 final balanced accuracy，使 fixed 0.5 的
  `wrong` 与 `balanced accuracy` 不再必然反向；若加权只改善其中一项或两项都
  不变，则说明瓶颈不是损失权重而是三值低秩参数化/量化本身。
- **披露与边界**：STS16 标签已在 §18 暴露；在批量运行前，seed 7 的单 seed 试点
  （L6 block、L6 lowrank、BGE block）结果已被查看，因此本节是探索性复核而非
  新的未触碰预注册确认，只报告完整 10-seed 结果，不据单 seed 试点选规则。
  只测一个正权重 3.0889、一个数据集、单层 layer 0 query；不扫描其他权重或
  focal/其他损失。

### 21.1 结果（60 个加权 run，与 §18 同 seed 未加权配对）

表 21.1 的 `Δwrong = 未加权 final − 加权 final`（正数表示加权更好），
`Δbal = 加权 final − 未加权 final`；CI 与符号检验均为 10 seed 配对。

| 模型/方法 | baseline wrong | 未加权 final | 加权 final | Δwrong（95% CI, p, 胜/平/负） | baseline bal | 未加权 bal | 加权 bal | Δbal（95% CI, p, 胜/平/负） | 加权 positive 率 |
|---|---:|---:|---:|---|---:|---:|---:|---|---:|
| L6 block | 207.0 | 201.5 | 202.1 | −0.6（[−5.0,+3.5], p=1.000, 5/1/4） | 0.8027 | 0.7950 | 0.7966 | +0.0016（[−0.0024,+0.0055], p=1.000, 5/0/5） | 0.302 |
| L6 lowrank | 207.0 | 188.8 | 185.5 | +3.3（[+0.7,+5.9], p=0.1797, 7/1/2） | 0.8027 | 0.7985 | 0.8042 | +0.0057（[+0.0030,+0.0083], p=0.0215, 9/0/1） | 0.281 |
| L12 block | 213.0 | 202.8 | 200.3 | +2.5（[−1.9,+7.0], p=0.7539, 6/0/4） | 0.7962 | 0.7955 | 0.7986 | +0.0031（[−0.0010,+0.0072], p=0.7539, 6/0/4） | 0.302 |
| L12 lowrank | 213.0 | 189.6 | 185.3 | +4.3（[−1.0,+9.9], p=0.7539, 6/0/4） | 0.7962 | 0.7983 | 0.8031 | +0.0048（[−0.0012,+0.0107], p=0.3438, 7/0/3） | 0.278 |
| BGE block | 215.0 | 189.9 | 189.4 | +0.5（[−3.5,+4.7], p=1.000, 5/0/5） | 0.8242 | 0.8196 | 0.8198 | +0.0002（[−0.0036,+0.0042], p=0.7539, 6/0/4） | 0.328 |
| BGE lowrank | 215.0 | 189.8 | 181.8 | +8.0（[+3.6,+12.6], p=0.1094, 8/0/2） | 0.8242 | 0.8072 | 0.8157 | +0.0085（[+0.0040,+0.0134], p=0.0215, 9/0/1） | 0.300 |

- **lowrank 方向一致、量级小、block 基本无效**：加权后 lowrank 在三模型上
  fixed 0.5 的 final wrong 均降低（+3.3/+4.3/+8.0），同时 balanced accuracy
  均提高（+0.0057/+0.0048/+0.0085），L6 与 BGE 的 balanced CI 不含 0 且符号
  9/10（p=0.0215）；block 的 wrong 仅 +2.5/+0.5 或 −0.6，balanced 仅
  +0.0031/+0.0002/+0.0016，不能认为加权对 block 有效。加权后 positive 率
  几乎不变（0.302/0.281/0.302/0.278/0.328/0.300），因此 balanced 改善不是
  工作点漂移，而是两类错误更均衡。
- **仍未消除“相对 baseline”的 balanced 损失**：加权 lowrank 使 L6/L12 的
  final balanced accuracy 由低于/接近 baseline 转为高于 baseline
  （0.8042 vs 0.8027、0.8031 vs 0.7962），但 BGE 加权 lowrank 0.8157 仍低于
  baseline 0.8242（BGE block 0.8198 也低于 0.8242），L6 block 0.7966 仍低于
  0.8027。即类别加权能缓解但不能普遍解决 work-point 冲突。
- **加权后 `train_balanced` 的 raw wrong 改善更大但绝对 wrong 仍高**：
  lowrank 三模型配对 Δwrong 为 +14.9（L6，10/10，p=0.00195）、+7.9（L12，
  8/10）、+19.5（BGE，10/10），同时 balanced 变化 +0.0013/−0.0003/+0.0051；
  但这些规则的 final wrong 仍显著高于 fixed 0.5（如 BGE lowrank 199.5 vs
  181.8），阈值规则本身的工作点代价没有因加权消失。`platt_train` 在 BGE
  lowrank 加权后 +12.7（10/10）但 balanced −0.0050（相对未加权），方向不稳定。
- **与 §18 未加权结果对照**：§18 的 STS16 fixed 0.5 raw wrong 改善在 lowrank
  上本来最大（+18.2/+23.4/+25.2），加权又在其上追加了 +3.3/+4.3/+8.0 的小幅
  改善；因此 STS16 的泛化缺口主要不在“损失把负例权重放太大”这一项，低秩
  参数化/量化与单层结构容量仍是主瓶颈。

### 21.2 边界

本节仍是探索性复核（STS16 已暴露且 seed 7 单点试点提前看过），只测 STS16、
一个正权重 3.0889、单层 layer 0 query、三模型 block/lowrank 各 10 seeds；未做
其他权重、focal loss、类别平衡采样、多层联合或 STS14/STS15 回测，未做多重
比较校正（6 组主读数只报逐组配对 CI/符号检验，最小可达 p=0.00195），不能把
“加权 lowrank 有效”写成跨数据集/跨参数化的一般规律。

## 22. 层源扫描探索：同模型其他 layer 的 query 矩阵（探索性）

§15–§20 的所有结构编辑都固定编辑 `encoder.layer.0.attention.self.query.weight`。
在扩展为多层联合编辑之前，先检验 layer 0 的结论是否依赖于层源选择：只把
`--query` 换成同一模型其他层的 384×384 query 矩阵，其余数据、方法、seed、网格
与超参不变。

- **干预与评估**：在 `all-MiniLM-L6-v2` 的 STS16 数据上，对 layer 1/3/5 的
  `encoder.layer.k.attention.self.query.weight` 运行 block（G=4,r=8）10 seeds，
  与 §18 的 layer 0 block 汇总同 seed 配对；主读数为 fixed 0.5 的 final wrong、
  balanced accuracy 与预测 positive 率，次读数为五条阈值规则是否同向。每个
  layer 的 query 矩阵仍按既有 `to_layer()` 三值化，不重新训练或选择层。
- **假设**：若 layer 1/3/5 的 raw wrong 改善方向与 layer 0 同样为正但幅度随层
  波动，则 layer 0 不是唯一可编辑层源，多层联合有扩展价值；若其他层普遍退化，
  则单层 query 层的选择本身是当前结果的关键条件。
- **边界**：只测 L6 block 与 STS16（已暴露、探索性），不是多层联合编辑；未测
  L12/BGE 的层源或其他层秩/块大小。

### 22.1 结果（L6 block，层 0/1/3/5，各 10 seeds）

表 22.1 中 layer 0 直接复用 §18 的冻结汇总做参照，layer 1/3/5 各为 10 个新 run；
`Δwrong = baseline − final`，`w/t/l` 为改善/平/变差 seed 数，CI 与符号检验同 §21。

| layer | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---:|---:|---|---:|---:|---:|
| 0（§18 参照） | 207.0 | 201.5 | +5.5（[+2.3,+8.2], p=0.1094, 8/0/2） | 0.8027 | 0.7950 | 0.296 |
| 1 | 205.0 | 201.3 | +3.7（[+0.8,+6.7], p=0.5078, 6/1/3） | 0.7949 | 0.7913 | 0.287 |
| 3 | 215.0 | 202.9 | +12.1（[+8.7,+15.6], p=0.00195, 10/0/0） | 0.7915 | 0.7948 | 0.299 |
| 5 | 199.0 | 194.8 | +4.2（[+1.9,+6.3], p=0.0391, 8/1/1） | 0.8056 | 0.8010 | 0.295 |

- **层源确实改变结果，但没有层同时支配所有指标**：layer 3 的配对改善最大
  （+12.1，10/10，p=0.00195），且是唯一 final balanced accuracy 高于自身
  baseline 的层（0.7948 vs 0.7915）；但它的 baseline 本身最差（215），final
  wrong 202.9 仍略高于 layer 0 的 201.5。layer 5 的 final wrong 最低（194.8），
  但 baseline 也最低（199），且 balanced accuracy 从 0.8056 降到 0.8010。因此
  “layer 3 改善量最大”不能写成“layer 3 绝对最优”；层源同时改变 baseline
  难度、编辑收益和 balanced 方向。
- **layer 0 不是唯一正向层**：扫描的 1/3/5 三层 raw wrong 改善方向都为正
  （+3.7/+12.1/+4.2），没有出现普遍退化；但 layer 1/5 的 balanced accuracy
  都低于各自 baseline（−0.0036/−0.0046），与 §18–§21 的 work-point 冲突同向。
- **阈值规则跨层同向但仍未解决工作点**：`platt_train` 在四层均 10/10 改善
  raw wrong（+13.7/+21.6/+19.4/+27.3，p=0.00195），但 final balanced accuracy
  只有 0.7633/0.7594/0.7708/0.7623，明显低于 fixed 0.5；`train_balanced` 在
  四层 raw wrong 均为负改善（−2.2/−9.1/−6.1/−7.3），说明换层没有让阈值规则
  的权衡消失，只是改变了幅度。
- **对下一步的含义**：layer 1/3/5 都有正向信号且 layer 3 的 10/10 一致性最好，
  为后续检验多层联合编辑提供了动机；但当前只是单层替换扫描（不同层各自只
  编辑自己、不同时编辑），且 STS16 已暴露、无多层联合，不能把层源扫描
  当作多层结构编辑已成立。

### 22.2 边界

本节只测 `all-MiniLM-L6-v2`、STS16（已暴露、探索性）、block（G=4,r=8）与
layer 0/1/3/5 各 10 seeds；未测 L12/BGE 的层源、layer 2/4、lowrank 层源、
多层同时编辑、层间组合权重或多重比较校正；每层 10 seeds 的精确符号检验最小
p 为 0.00195，层间差异未做正式显著性检验，不能排序为普适层优先级。

## 23. 多层 query 坐标下降编辑（探索性，负结果）

§22 的层源扫描仍是单层替换。本节把 `--query` 扩展为逗号分隔的多个 tensor 名，
按顺序构造多层三值学生网络，并做一轮逐层坐标下降：记录每层输入激活，在该层
训练 block 增量并量化写回，再用完整多层前向做精确评估。该改动验证了多层网络
构造、逐层输入激活与按层量化路径，但不是端到端同时反传，也不是 Transformer
真实 attention/MLP 前向——导出数据只有最终 384 维句向量，没有中间隐藏态。

- **设置**：`all-MiniLM-L6-v2`、STS16（已暴露）、query 序列 layer 0 → layer 3、
  block（G=4,r=8）、其余超参与 §18 相同、10 seeds；主读数 `fixed_0.5`。
  对比对象为 §18 单层 layer 0 与 §22 单层 layer 3（均为 10 seeds）。
- **假设**：若多层顺序编辑能利用两层 query 的互补结构，且多层基线与单层可比，
  则多层 final wrong / balanced 应优于单层；若堆叠本身破坏基线，或联合编辑只
  改善更差的基线，则该实现不能替代真实多层 backbone 编辑。

### 23.1 结果（L6 block，layer 0→3，10 seeds）

表 23.1 中 `Δwrong = baseline − final`，w/t/l 为改善/平/变差 seed 数；
CI 与符号检验同 §21。

| 配置 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---:|---:|---|---:|---:|---:|
| 多层 0→3（本节） | 311.0 | 293.2 | +17.8（[+13.8,+21.6], p=0.00195, 10/0/0） | 0.6026 | 0.6210 | 0.090 |
| 单层 layer 0（§18 参照） | 207.0 | 201.5 | +5.5（[+2.3,+8.2], p=0.1094, 8/0/2） | 0.8027 | 0.7950 | 0.296 |
| 单层 layer 3（§22 参照） | 215.0 | 202.9 | +12.1（[+8.7,+15.6], p=0.00195, 10/0/0） | 0.7915 | 0.7948 | 0.299 |

- **多层网络能改善自己的基线，但基线已被堆叠本身破坏**：多层 run 的
  fixed 0.5 final wrong 从 311.0 降到 293.2（Δ +17.8，10/0/0，p=0.00195），
  balanced accuracy 从 0.6026 升到 0.6210；其他规则也 10/10 正向（如
  `train_wrong` +24.1、`train_balanced` +17.9、`platt_train` +37.7）。但多层
  基线的 wrong 311.0 远高于单层 layer 0 的 207.0，balanced accuracy 0.6026
  远低于 0.8027；堆叠两层 query 本身已把学生输出分布推离单层模型。
- **与单层不可比，且 final 仍大幅更差**：多层 final 293.2 比单层 layer 0 的
  201.5 多 91.7 个 wrong（10 seeds 中 0 个更好），balanced accuracy 0.6210
  比 0.7950 低 0.1740（0/10 更好）；final positive 率仅 0.090，远低于单层
  layer 0 的 0.296，说明多层输出几乎全为负。即使换工作点到 `train_balanced`
  （final balanced 0.7997，接近单层 fixed 0.5 的 0.7950），其 raw wrong
  219.1 仍高于单层 201.5。
- **逐层改动确实发生**：10 seeds 平均每层改动约 14,964 / 15,125 个 trit
  （两层各约 10.2% 权重），说明坐标下降不是空跑；问题在“顺序堆叠 query 矩阵”
  不是真实 Transformer 的多层语义，而不是训练没有更新。
- **结论**：多层构造与按层编辑路径已建立，但该负结果说明顺序堆叠 query 矩阵
  不能作为真实多层 Transformer 编辑的替代，不能用本节宣称“多层联合编辑有
  收益”。下一步应先导出中间隐藏态并实现真实 Transformer 前向，或构造基线
  保持的残差/并行融合参数化，再重新预注册比较。

### 23.2 边界

本节只测 L6、block（G=4,r=8）、layer 0→3、一轮坐标下降、STS16（已暴露）；
没有端到端同时反传、重复 pass、lowrank 多层、其他层对或 L12/BGE，未做真实
attention/MLP 前向，也未做多重比较校正；`layer_inputs` 只覆盖非残差 query
层。每层 10 seeds 的符号检验最小可达 p=0.00195，不能据单数据集负结果否定所有
多层参数化方向。

## 24. STS14/STS15 回测：layer 3 block 与类别加权 lowrank 的跨 backbone 复核（探索性）

§21 的 positive 加权 lowrank 与 §22 的 layer 3 block 都只在 STS16 上观察过。
本节先对 L6 在 STS14/STS15（各 10 seeds）回测两者，再扩到 L12 与 BGE
（`bge-small-en-v1.5`）共 80 个新 run；沿用冻结超参、seed 与 61 点阈值网格。
STS14/STS15 标签已在 §15 暴露，因此全部仍是探索性复核。layer 3 是单层替换，
每个 layer 源有自己的 baseline 网络，baseline wrong 与 layer 0 不同；加权
lowrank 与未加权 lowrank 共享同一 layer 0 baseline，可与旧冻结汇总配对。

### 24.1 layer 3 block 回测（L6，STS14/STS15）

表 24.1 的 layer 0 参照来自 `exp_prior_robust` 的旧冻结汇总；layer 3 为本次
10 个新 run。`Δwrong` 与 CI/符号检验均为各自 baseline − final。

| 数据集 | 配置 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---|---:|---:|---|---:|---:|---:|
| STS14 | layer 3 block | 882.0 | 771.6 | +110.4（[+107.0,+113.8], p=0.00195, 10/0/0） | 0.7275 | 0.7293 | 0.247 |
| STS14 | layer 0 block（参照） | 913.0 | 794.9 | +118.1（[+110.4,+126.1], p=0.00195, 10/0/0） | 0.7214 | 0.7232 | — |
| STS15 | layer 3 block | 438.0 | 390.1 | +47.9（[+41.6,+53.9], p=0.00195, 10/0/0） | 0.8034 | 0.7927 | 0.199 |
| STS15 | layer 0 block（参照） | 427.0 | 393.1 | +33.9（[+28.8,+38.6], p=0.00195, 10/0/0） | 0.8094 | 0.7917 | — |

- **方向复现**：layer 3 block 在两个数据集上都是 10/10 seed 改善 raw wrong
  （STS14 +110.4、STS15 +47.9），与 STS16 的 §22 正向结果同向。
- **绝对 final 略优于 layer 0，但 baseline 也被层源改变**：STS14 layer 3
  final 771.6 比 layer 0 的 794.9 少 23.3 个 wrong（9/10 seeds 更好），
  balanced accuracy +0.0062（9/10）；STS15 final 390.1 比 393.1 少 3.0 个
  wrong（7/10），balanced +0.0011（7/10），差距很小。STS14 layer 3 baseline
  882.0 反而低于 layer 0 的 913.0，STS15 则 438.0 高于 427.0，因此不能把
  layer 3 写成跨数据集支配性最优。
- **工作点冲突仍在**：layer 3 在 STS14 的 final balanced 略高于自身 baseline
  （0.7293 vs 0.7275），但在 STS15 明显低于自身 baseline（0.7927 vs
  0.8034）；final positive 率 0.247/0.199 也低于目标 positive 率 0.296/0.227，
  raw wrong 改善不是靠抬高预测 positive 率实现。
- **阈值规则方向**：layer 3 在 STS14 的 `train_balanced`/`bootstrap_balanced`
  final balanced 0.7662/0.7683 但 raw wrong 847/853，高于 fixed 0.5 的
  771.6；STS15 的 `train_balanced` 仅 7/10 正向且 balanced 0.8448。换层后
  raw wrong 与 balanced 的规则权衡仍存在，不能宣称已解决工作点冲突。

### 24.2 类别加权 lowrank 回测（L6，STS14/STS15）

表 24.2 中未加权 lowrank 参照来自 `exp_prior_robust`；加权 run 的
`positive_weight = 4343/1406 ≈ 3.088905` 与 §21 相同。

| 数据集 | 配置 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---|---:|---:|---|---:|---:|---:|
| STS14 | 加权 lowrank | 913.0 | 528.2 | +384.8（[+376.8,+393.0], p=0.00195, 10/0/0） | 0.7214 | 0.7897 | 0.212 |
| STS14 | 未加权 lowrank（参照） | 913.0 | 572.6 | +340.4（[+332.5,+347.8], p=0.00195, 10/0/0） | 0.7214 | 0.7674 | — |
| STS15 | 加权 lowrank | 427.0 | 290.3 | +136.7（[+130.1,+143.5], p=0.00195, 10/0/0） | 0.8094 | 0.8355 | 0.193 |
| STS15 | 未加权 lowrank（参照） | 427.0 | 320.4 | +106.6（[+101.5,+111.9], p=0.00195, 10/0/0） | 0.8094 | 0.8086 | — |

- **加权 lowrank 在 STS14/STS15 上一致复现并扩大优势**：相对同 seed 未加权
  lowrank，加权 final wrong 在 STS14 少 44.4 个（10/10 seeds 更好）、STS15
  少 30.1 个（10/10）；balanced accuracy 分别 +0.0223 与 +0.0268（均 10/10）。
  与 STS16 的 §21 小幅度改善相比，STS14/STS15 的 L6 加权增益更大且两指标
  同时明显高于未加权。
- **两数据集都转为高于 baseline 的 balanced**：加权 final balanced 为
  0.7897/0.8355，高于各自 baseline 的 0.7214/0.8094；而 §21 中 BGE lowrank
  加权后 balanced 仍低于 baseline，因此“加权 lowrank 能普遍修复 balanced”
  仍不能写成一般规律，本回测只覆盖 L6。
- **其他规则同向且 final positive 率未抬高**：加权 lowrank 在 STS14/STS15 的
  `train_wrong`/`train_balanced`/`platt_train`/`bootstrap_balanced` 等规则
  final wrong 分别约 488–494 / 284–304，balanced 约 0.82–0.84 / 0.86–0.88；
  final positive 率 0.212/0.193 反而低于目标预测正例比例，balanced 改善不是
  靠多预测正例。
- **§21/§22 的方向判断**：加权 lowrank 的收益在 STS14/STS15 上复现，属于目前
  最稳定的探索性工作点修补；layer 3 的 raw wrong 改善也复现，但绝对 final
  优势小且 balanced 方向随数据集翻转，仍不能替代 layer 0 或成为普适层优先级。

### 24.3 跨 backbone：layer 3 block（L12/BGE，STS14/STS15）

表 24.3 的 layer 0 参照来自 `exp_cross_backbone`（L12）与
`exp_cross_family_bge`（BGE）的旧冻结汇总；layer 3 为本次新 run。

| 数据集 | 模型 | 配置 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---|---:|---:|---:|---|---:|---:|---:|
| STS14 | L12 | layer 3 block | 862.0 | 769.5 | +92.5（[+81.8,+102.8], p=0.00195, 10/0/0） | 0.7302 | 0.7309 | 0.249 |
| STS14 | L12 | layer 0 block（参照） | 916.0 | 767.2 | +148.8（[+140.1,+157.4], p=0.00195, 10/0/0） | 0.7242 | 0.7373 | — |
| STS15 | L12 | layer 3 block | 442.0 | 401.3 | +40.7（[+34.8,+46.0], p=0.00195, 10/0/0） | 0.7968 | 0.7902 | 0.202 |
| STS15 | L12 | layer 0 block（参照） | 452.0 | 405.1 | +46.9（[+44.2,+49.7], p=0.00195, 10/0/0） | 0.8004 | 0.7909 | — |
| STS14 | BGE | layer 3 block | 856.0 | 716.6 | +139.4（[+132.7,+145.8], p=0.00195, 10/0/0） | 0.7836 | 0.7589 | 0.272 |
| STS14 | BGE | layer 0 block（参照） | 833.0 | 715.8 | +117.2（[+110.5,+124.4], p=0.00195, 10/0/0） | 0.7817 | 0.7591 | — |
| STS15 | BGE | layer 3 block | 521.0 | 380.0 | +141.0（[+136.7,+145.9], p=0.00195, 10/0/0） | 0.8332 | 0.8035 | 0.206 |
| STS15 | BGE | layer 0 block（参照） | 470.0 | 360.3 | +109.7（[+104.0,+116.0], p=0.00195, 10/0/0） | 0.8292 | 0.8057 | — |

- **raw wrong 改善方向跨 backbone 复现**：L12 为 +92.5/+40.7，BGE 为
  +139.4/+141.0，四个格子均 10/10 seed 改善（p=0.00195），与 L6 的
  +110.4/+47.9 同向。
- **绝对 final 优势不跨 backbone 稳定**：相对各自 layer 0 参照，L12 STS14
  final 769.5 比 767.2 多 2.3 个 wrong（4/10 seeds 更好），STS15 少 3.8 个
  （6/10）；BGE STS14 final 716.6 比 715.8 多 0.8 个（5/10），STS15 380.0
  比 360.3 多 19.7 个（0/10）。layer 3 的 baseline 也随层源改变（如 BGE
  STS15 layer 3 baseline 521.0 高于 layer 0 的 470.0），因此不能把不同层的
  `Δwrong` 当作同一 baseline 上的效应量，也不能宣称 layer 3 是跨 backbone 的
  最优层源。
- **balanced 方向也不稳**：layer 3 final balanced 相对自身 baseline 在 L6
  STS14 仅 +0.0018、L12 STS14 +0.0007，其余四组为 L6 STS15 −0.0107、
  L12 STS15 −0.0066、BGE STS14 −0.0247、BGE STS15 −0.0298；即除 L6/L12
  STS14 微升外均下降。raw wrong 改善不是靠抬高预测 positive 率实现（BGE
  STS14 final positive 率 0.272 仍低于目标 0.296，其余组见上表）。

### 24.4 跨 backbone：类别加权 lowrank（L12/BGE，STS14/STS15）

表 24.4 中未加权 lowrank 参照来自 `exp_cross_backbone` 与
`exp_cross_family_bge`；加权 run 的 `positive_weight` 与 §21/§24.2 相同。

| 数据集 | 模型 | 配置 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---|---:|---:|---:|---|---:|---:|---:|
| STS14 | L12 | 加权 lowrank | 916.0 | 524.0 | +392.0（[+383.7,+402.0], p=0.00195, 10/0/0） | 0.7242 | 0.7913 | 0.212 |
| STS14 | L12 | 未加权 lowrank（参照） | 916.0 | 565.6 | +350.4（[+340.9,+360.0], p=0.00195, 10/0/0） | 0.7242 | 0.7708 | — |
| STS15 | L12 | 加权 lowrank | 452.0 | 296.6 | +155.4（[+147.7,+163.2], p=0.00195, 10/0/0） | 0.8004 | 0.8409 | 0.204 |
| STS15 | L12 | 未加权 lowrank（参照） | 452.0 | 320.5 | +131.5（[+125.0,+137.7], p=0.00195, 10/0/0） | 0.8004 | 0.8209 | — |
| STS14 | BGE | 加权 lowrank | 833.0 | 491.5 | +341.5（[+330.7,+351.3], p=0.00195, 10/0/0） | 0.7817 | 0.8092 | 0.227 |
| STS14 | BGE | 未加权 lowrank（参照） | 833.0 | 541.2 | +291.8（[+284.5,+299.5], p=0.00195, 10/0/0） | 0.7817 | 0.7849 | — |
| STS15 | BGE | 加权 lowrank | 470.0 | 278.5 | +191.5（[+185.4,+197.8], p=0.00195, 10/0/0） | 0.8292 | 0.8384 | 0.189 |
| STS15 | BGE | 未加权 lowrank（参照） | 470.0 | 303.6 | +166.4（[+156.7,+174.2], p=0.00195, 10/0/0） | 0.8292 | 0.8188 | — |

- **加权 lowrank 在三个 backbone 上方向一致且相对未加权有优势**：相对同 seed
  未加权 lowrank，加权 final wrong 在 STS14 的 L6/L12/BGE 分别少
  44.4/41.6/49.7，在 STS15 分别少 30.1/23.9/25.1；6/6 模型×数据集格子中 5 格
  10/10 seeds 更好，L12 STS15 为 9/10。balanced accuracy 的对应差值为
  STS14 +0.0223/+0.0205/+0.0243、STS15 +0.0268/+0.0200/+0.0196，6/6 格子均
  10/10 seeds 更高。这是目前跨 L6/L12/BGE 最稳定的探索性结果。
- **STS14/STS15 六组 final balanced 均高于自身 baseline**：加权后 L6 为
  0.7214→0.7897 / 0.8094→0.8355，L12 为 0.7242→0.7913 /
  0.8004→0.8409，BGE 为 0.7817→0.8092 / 0.8292→0.8384。但 §21 中 STS16
  的 BGE 加权 lowrank balanced 仍低于 baseline，因此“加权 lowrank 能普遍修复
  balanced”仍不能写成一般规律，只能确认在这两个已暴露回测集上六组一致改善。
- **规则权衡仍在**：STS14 上 `train_balanced` 的 final wrong/balanced 在
  L12 为 493.8/0.838、BGE 为 473.6/0.853，均优于各自 fixed 0.5；但 STS15 上
  `train_balanced` 以更高 wrong 换 balanced（L12 296.6→308.7、balanced
  0.8409→0.881；BGE 278.5→283.3、0.8384→0.882），与 §24.2 的 L6 现象一致。
  final positive 率 0.212/0.204/0.227/0.189 均低于目标 positive 率
  0.296/0.227，balanced 改善不是靠多预测正例。

### 24.5 边界

本回测覆盖 L6/L12/BGE、STS14/STS15（已暴露）各 10 seeds；layer 3 与加权
lowrank 分开评估、未组合；未做多重比较校正或未触碰确认。layer 3 的 baseline
随层源改变，不能把不同层的 `Δwrong` 直接当作同一 baseline 上的效应量。L12/BGE
权重文件在复算前由 HuggingFace 官方仓库重新补齐，L12/BGE 的 layer 0 参照
baseline wrong（916.0/833.0）与旧冻结汇总逐项一致。所有结论仍限单层 query、
block/lowrank 参数化、冻结超参与 61 点阈值网格。

## 25. 基线保持的残差多层编辑（探索性，负结果）

§23 的顺序堆叠 `[Q0, Q3]` 改变了 baseline（fixed 0.5 baseline wrong 311.0 vs
单层 207.0），无法区分“多层无收益”与“堆叠本身破坏模型”。本节在单层 Q0 后
追加一个零初始化残差层：`residual_zero` 构造全零层并打开残差跳连
`y = sign(x + W x)`；`W = 0` 时 `y = x`，因此 `[Q0, residual_zero]` 的初始
前向逐对等于单层 layer 0（fixed 0.5 baseline wrong 207.0，`train_wrong` 223.0，
`train_balanced` 233.0，`platt_train` 223.0，均与 §18 单层参照完全一致）。
随后沿用 §23 的一轮逐层坐标下降：先编辑 layer 0，再计算残差层输入并在残差层
训练 block/lowrank 增量、按行 absmean 三值化写回，最后用完整前向评估。实验为
`all-MiniLM-L6-v2`、STS16（已暴露）、10 seeds、冻结超参与 61 点阈值网格；
block（G=4,r=8）与 lowrank（rank 64）各 10 个新 run。注意这一参数化是
“单层 Q0 + 可训练残差尾层”，不是 Transformer layer 3 的真实隐藏态前向。

### 25.1 结果（L6，STS16，10 seeds）

表 25.1 中 `Δwrong = baseline − final`，w/t/l 为改善/平/变差 seed 数；
参照为同 seed 单层 layer 0 的 §18 结果（fixed 0.5 final 201.5 / 188.8，
balanced 0.7950 / 0.7985）。

| 方法 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---:|---:|---|---:|---:|---:|
| 残差尾层 block | 207.0 | 239.2 | −32.2（[−36.2,−28.4], p=0.00195, 0/0/10） | 0.8027 | 0.7036 | 0.163 |
| 单层 layer 0 block（参照） | 207.0 | 201.5 | +5.5（[+2.3,+8.2], p=0.1094, 8/0/2） | 0.8027 | 0.7950 | 0.296 |
| 残差尾层 lowrank | 207.0 | 213.2 | −6.2（[−10.0,−2.3], p=0.0391, 1/1/8） | 0.8027 | 0.7476 | 0.209 |
| 单层 layer 0 lowrank（参照） | 207.0 | 188.8 | — | 0.8027 | 0.7985 | — |

- **基线保持已严格验证**：残差尾层在 fixed 0.5、`train_wrong`、
  `train_balanced` 与 `platt_train` 上的 baseline wrong 分别为
  207.0/223.0/233.0/223.0，与单层参照逐项一致；单元测试覆盖了零残差层在
  三值输入上的恒等性和逐层前缀前向一致性。因此本节结果不再受 §23 的
  baseline 失配混淆。
- **主读数 fixed 0.5 变差**：block 相对自身 baseline 多 32.2 个 wrong
  （0/0/10，p=0.00195），lowrank 多 6.2 个（1/1/8，p=0.0391）；相对同 seed
  单层 layer 0，分别多 37.7 / 24.4 个 wrong（均 0/10 seeds 更好），balanced
  accuracy 分别低 0.0914 / 0.0510（均 0/10 seeds 更好）。final positive 率
  0.163 / 0.209 明显低于 baseline 的 0.296，说明残差层编辑把输出分数分布
  推离固定阈值工作点。
- **残差层改动很大且主要表现为训练集记忆**：layer 0 的改动与单层参照相同
  （block 14,964.1、lowrank 55,172.2 trits）；残差层平均改动 34,004.2 trits
  （23.1% of 147,456，block）与 101,859.1（69.1%，lowrank）。训练集 wrong
  从 baseline 1300 降到 805.9（block）/ 137.8（lowrank），远低于单层参照的
  996.0 / 352.3；held-out 反而变差，说明额外层容量在当前冻结超参下主要是在
  记忆 train。
- **换 train-only 阈值只能局部恢复**：block 的 `train_wrong` final wrong
  205.3 略低于单层参照 206.3（6/10 seeds 更好），balanced 0.7838 vs 0.7734
  （8/10 更好）；lowrank 的 `train_balanced` final wrong 204.0 低于单层参照
  210.4（6/10 更好）但 balanced 0.8102 vs 0.8250（0/10 更好）。其余阈值规则
  与主读数没有一致优势，不能把局部恢复写成稳定收益。
- **结论**：基线保持的残差层仍未带来可复现的多层收益；§23 的负结果不能仅
  归因于 baseline 失配。当前单层冻结 block/lowrank 仍优于该残差尾层，额外
  深度需要正则化/改动预算或真实 Transformer 中间隐藏态，而不是继续
  顺序堆叠 query 矩阵。

### 25.2 边界

本节只测 L6、STS16（已暴露）、`[Q0, residual_zero]`、一轮坐标下降、block
与 lowrank 分开各 10 seeds；残差尾层是通用可训练变换，不含 layer 3 query
或真实 attention/MLP 隐藏态；未做端到端联合反传、重复 pass、改动预算裁剪、
学习率/步数搜索、跨 backbone 或 STS14/STS15 回测，也未做多重比较校正。
每方法 10 seeds 的精确符号检验最小可达 p=0.00195，不能据单一数据集负结果
否定所有残差参数化方向。

## 26. 残差尾层硬改动预算（预注册，探索性）

§25 的诊断显示零残差尾层在 100 步训练后改动 23.1%（block）/69.1%
（lowrank）的 384×384 trits，训练集 wrong 远低于单层参照而 held-out 变差，
提示额外层容量主要在记忆训练集。本节在运行前冻结一项容量控制干预：只给
`[Q0, residual_zero]` 的残差尾层加硬改动预算，layer 0 仍按 §25/§18 无约束
训练。

- **预注册干预**：`--residual-edit-budget 0.10`。训练与 row-absmean 三值化
  完全沿用 §25；量化后按 `|eff/row_scale − old_trit|` 对候选改动排序，只保留
  最大的 `floor(0.10 × 384²) = 14,745` 个 trit 改动，其余回退原值（tie-break
  按 row、col 升序）。预算只作用于 `residual=true` 的尾层，layer 0 的改动
  数量与 §25 相同。
- **主假设**：若 §25 的负结果由残差层过度改动/训练集记忆导致，限制到 10%
  改动后，held-out `fixed_0.5` wrong 应相对 §25 同 seed 无约束残差尾层下降，
  并接近或优于同 seed 单层 layer 0 参照（block 201.5 / lowrank 188.8）。
- **固定设置**：`all-MiniLM-L6-v2`、STS16（已暴露）、10 seeds、冻结
  block(G=4,r=8)/lowrank(rank 64) 超参与 61 点阈值网格；主读数为
  `fixed_0.5` final wrong 与 balanced accuracy，同时报告 train wrong、
  changed_trits / budget_dropped 和五条阈值规则。预注册在运行前写入本节，
  结果与边界在运行后追加。

### 26.1 结果（L6，STS16，10 seeds）

表 26.1 中 `Δwrong = baseline − final`；w/t/l 为相对自身 baseline 的改善/
平/变差 seed 数。参照为同 seed 单层 layer 0 的 §18 结果（fixed 0.5 final
201.5 / 188.8，balanced 0.7950 / 0.7985）；§25 无约束残差尾层为
239.2 / 213.2。

| 方法 | baseline wrong | final wrong | Δwrong（95% CI, p, w/t/l） | baseline bal | final bal | final positive 率 |
|---|---:|---:|---|---:|---:|---:|
| 预算 10% 残差 block | 207.0 | 237.3 | −30.3（[−34.1,−26.5], p=0.00195, 0/0/10） | 0.8027 | 0.7066 | 0.166 |
| 单层 layer 0 block（参照） | 207.0 | 201.5 | +5.5（[+2.3,+8.2], p=0.1094, 8/0/2） | 0.8027 | 0.7950 | 0.296 |
| 预算 10% 残差 lowrank | 207.0 | 222.0 | −15.0（[−20.9,−9.3], p=0.0215, 1/0/9） | 0.8027 | 0.7324 | 0.193 |
| 单层 layer 0 lowrank（参照） | 207.0 | 188.8 | — | 0.8027 | 0.7985 | — |

- **预算严格生效且 layer 0 未变**：layer 0 改动与 §25 逐项一致
  （block 14,964.1、lowrank 55,172.2 trits）；残差尾层在量化前候选改动
  34,004.2 / 101,859.1，预算后均恰好保留 14,745（10%）并分别丢弃
  19,259.2 / 87,114.1 个候选。budget=0 的对照复跑在 seed 7 上与 §25
  final 读数逐字段一致（247 wrong），确认预算关闭时行为不变。
- **主假设未成立**：block 相对 §25 无约束尾层仅少 1.9 个 wrong
  （7/10 seeds 更好），balanced 仅 +0.0031（7/10 更好），仍高于单层参照
  35.8 个 wrong 且 0/10 seeds 更好；lowrank 反而多 8.8 个 wrong
  （1/10 seeds 更好）、balanced −0.0151（1/10 更好），相对单层参照多
  33.2 个 wrong（0/10 seeds 更好）。两条路径都没有接近或超过单层 layer 0。
- **训练集记忆并未按预期消失**：block 的训练集 wrong 从 §25 的 805.9
  进一步降到 764.9（仍远低于单层参照 996.0），说明只保留最大幅度改动
  仍足以拟合 train；lowrank 训练集 wrong 从 137.8 升到 456.9（高于单层
  参照 352.3），但 held-out 仍同时差于 §25 和单层参照。可见“改动数量”
  与“泛化变差”不是简单单调关系，top-k 选取还会改变哪些改动被保留。
- **阈值工作点仍整体偏移**：final positive 率 0.166 / 0.193 相比
  baseline 0.296 仍显著偏低；训练集校准规则（`train_wrong`、
  `train_balanced`、`platt_train`）在这批预算模型上 10/10 seeds 正向，
  但这是相对自身变差 baseline 的恢复，不能替代 fixed 0.5 主读数。
- **结论**：只把残差尾层改动限制到 top-10% 不能挽回 §25 的多层负结果。
  结合 §25/§26，当前证据更支持“零残差尾层这一参数化在冻结协议下没有
  可靠 held-out 增益”，而不是单纯的改动预算或训练集容量问题；继续沿此
  方向需要更强的结构约束（如权重正则、固定步数早停、真实中间隐藏态前向）
  并在独立协议下重新预注册。

### 26.2 边界

本节只测 10% 硬预算、top-`|量化增量|` 保留、100 步冻结训练与 L6/STS16
（已暴露）10 seeds；未测其他预算比例、逐步预算退火、weight decay 搜索、
早停/验证集选步数、真实 Transformer 中间隐藏态前向、跨 backbone 或
STS14/STS15 回测，也未做多重比较校正。基于单数据集探索性负结果，不外推
到所有预算或正则化方案；每方法 10 seeds 的精确符号检验最小可达
p=0.00195。

## 27. 真实 Transformer 中间隐藏态前向（预注册，探索性）

§22 的 layer 3 层源仍把 384×384 query 矩阵当作单层三值学生套在最终句向量上；
§25/§26 也明确未使用真实 attention/FFN 与中间隐藏态。本节把 layer 3 query 的
结构编辑放回 `all-MiniLM-L6-v2` 的真实 Transformer 前向中：训练输入改用 layer 3
真实 query 输入隐藏态，评估则真正替换 layer 3 query 权重后跑剩余 Transformer 层。

- **训练输入（真实中间隐藏态）**：从真实模型前向抓取
  `encoder.layer.3.attention.self.query` 的输入 token 隐藏态（layer 2 输出，即
  layer 3 的真实输入），按 attention mask 做 mean pooling + L2 normalize，得到
  与既有 JSON schema 相同的 384 维句向量；分别导出 STS16（1186 对）与官方
  STS-B train（5749 对）。Rust 闭环仍只编辑
  `encoder.layer.3.attention.self.query.weight`，沿用 §18–§22 冻结的 block
  （G=4,r=8）/lowrank（rank 64）、100 步、lr 0.01、weight decay 1.0、10 seeds、
  `--threshold 0.5` 与 61 点学生阈值网格（0.20–0.80），不重调超参。训练时把最终
  384×384 三值矩阵落盘（`TRIT_DUMP_TRITS`），供真实前向评估与改动量审计。
- **真实 Transformer 前向评估**：不改其余任何权重；只把 layer 3 query 权重替换成
  384×384 三值矩阵（baseline = 原始 query 权重的逐行 absmean 三值化；final = 同
  seed 编辑后的三值矩阵），scale 沿用原行 absmean，f32 bias 保持不变。从 STS16
  每句在 layer 3 的真实输入 token 隐藏态出发顺序执行真实
  `encoder.layer.3..5`（attention/softmax/LayerNorm/GELU/残差全部 f32；layer 0–2
  未变，因此该尾段前向与完整 6 层逐位一致，导出时记录 `max_abs_diff` 自检），
  再按 mask mean pooling + L2 normalize 得到真实句向量，算配对余弦。
- **主读数与阈值**：主读数为真实前向 STS16 的 1186 对二值 wrong、balanced
  accuracy 与预测 positive 率。主阈值 `T_real` 只使用官方 STS-B train 选取：
  对「baseline 真实前向（layer 3 query 三值化）」在 0.50–0.95 step 0.01 的 46 点
  网格上最小化 train wrong，平手取最接近 0.80 再取较低阈值；选定后冻结，不因
  STS16 结果改阈值。次读数报告固定 0.5、46 点网格敏感性、真实句向量与人工分的
  Pearson/Spearman、原始 f32 query（不三值化）真实前向 reference，以及同一编辑
  在 Rust 学生前向里的 `fixed_0.5` wrong 作为桥梁。
- **预注册统计**：方法分开 block / lowrank，各 10 seeds，同 seed 配对
  `Δwrong = baseline_wrong − final_wrong`，95% bootstrap CI（seed 固定）、精确
  符号检验 p 与 w/t/l；不做多重比较校正。假设：若结构编辑捕获了 query 权重的
  可迁移信号，final 相对 baseline 的真实前向 wrong 应下降（Δwrong > 0），且
  balanced accuracy 不劣于 baseline。STS16 已暴露，本节为探索性预注册复验。

### 27.1 结果（L6，STS16，10 seeds）

- **导出与自检**：STS16 共 1186 对 / 1867 句，STS-B train 共 5749 对 /
  10566 句。layer 3 真实 query 输入隐藏态按 mask mean pooling + L2 normalize
  导出；从 layer 3 输入跑 layer 3..5 与完整 6 层前向的最大绝对差为 `0.0`。
  真实前向主阈值 `T_real` 由 STS-B train baseline 在 46 点网格（0.50–0.95）上
  最小化 train wrong 选出，冻结为 **0.89**（train baseline wrong 1034/5749）。
- **真实前向 baseline**：STS16 上 layer 3 query 逐行 absmean 三值化（其余权重
  f32）在 `T_real=0.89` 下 wrong **237/1186**、balanced accuracy **0.7160**、
  positive 率 0.1880、余弦 Pearson/Spearman 0.7772/0.7883；原始 f32 query
  reference 同阈值 wrong 244、balanced 0.7040、Pearson/Spearman
  0.7794/0.7899。固定 0.5 下 baseline wrong 477（balanced 0.6964）。
- **block（10 seeds，改动 trits 均值 6143.7）**：真实前向 wrong 237.0→239.0，
  `Δwrong = −2.0`，95% CI [−3.2, −0.8]，精确符号检验 p=0.0215，1/0/9
  seeds 改善；balanced 0.7160→0.7132，positive 率 0.1880→0.1860；固定 0.5
  wrong 477→476（6/2/2，p=0.289）；46 点网格均值最优在 0.83（baseline 203→
  final 200.9）。学生端 `fixed_0.5` wrong 461.0→376.8（+84.2，10/0/0，
  p=0.00195），balanced 0.6994→0.7236 — 学生大幅改善，但真实 attention/FFN
  前向整体小幅退化。
- **lowrank（10 seeds，改动 trits 均值 26846.2）**：真实前向 wrong
  237.0→234.1，`Δwrong = +2.9`，95% CI [+1.0, +4.8]，p=0.0391，8/1/1 seeds
  改善；balanced 0.7160→0.7192，positive 率 0.1880→0.1890；固定 0.5 wrong
  477→472.9（+4.1，[+2.5, +5.6]，p=0.0039，9/1/0）；46 点网格均值最优在 0.83
  （baseline 203→final 201.5；0.80 为 207→204，0.82 为 202→202.6）。真实句
  向量 Pearson/Spearman 均值 0.7771/0.7878（baseline 0.7772/0.7883，基本不变）。
  学生端 `fixed_0.5` wrong 461.0→300.3（+160.7，10/0/0，p=0.00195），balanced
  0.6994→0.7445 — 真实前向只保留了学生 wrong 改善量的约 1.8%
  （2.9/160.7），方向为正但幅度很小。
- **综合**：真实中间隐藏态 + 真实 Transformer 尾段前向下，lowrank 结构编辑
  首次给出方向为正、跨 8/10 seeds 的 held-out 小幅增益；同一协议下 block
  对角编辑在学生端同样大幅改善却让真实前向小幅退化。说明学生 `fixed_0.5`
  wrong 的改善不能当作真实模型收益的代理，且改动的结构参数化会改变可迁移性：
  全局低秩（rank 64）比局部块对角（G=4,r=8）更能在真实 attention/FFN 中保留
  收益。这是探索性单数据集结果，主效应仅约 0.24 个百分点，不能外推为强结论。

### 27.2 边界

本节只测 L6 / layer 3 query 权重 / STS16（已暴露）/ 10 seeds / 冻结的
block 与 lowrank 超参；训练仍使用 mean-pooled layer 3 query 输入隐藏态经过
单层三值学生，不是端到端反传真实 attention/FFN；真实前向只把 layer 3 query
替换为三值矩阵（其余层保持 f32），未测全模型三值化、其他层或 Q/K/V/O 联合
编辑、跨 backbone、STS14/STS15 回测、其他阈值或预算方案，也未做多重比较校正
（lowrank 两项主/次读数 p<0.05，block 主读数反向 p=0.021，均未校正；每方法
10 seeds 精确符号检验最小可达 p=0.00195）。`T_real=0.89` 由 STS-B train
baseline 选出，真实模型在此阈值的 balanced accuracy 仅约 0.716；网格敏感性
读数仅作参考，不替代预注册主阈值。基于单数据集探索性结果，不外推到所有
结构参数化或真实模型部署。

## 28. 真实 Transformer 前向的 STS14/STS15 外部回测（预注册，探索性）

§27 的真实 Transformer 中间隐藏态前向只在 STS16（已暴露）上测得 lowrank
小幅正效应（+2.9 wrong，8/1/1）与 block 小幅负效应（−2.0，1/0/9）。本节不改
训练协议、不重新训练或选阈值，直接回测 §27 的 20 个已冻结三值矩阵在官方
STS14 test 与 STS15 test 上的真实前向表现，检验小效应是否跨数据集复现。

- **冻结矩阵**：直接读取 §27 在 `all-MiniLM-L6-v2` layer 3 query 上训练得到的
  block / lowrank × 10 seeds 的 384×384 三值矩阵；baseline 仍为原始 query 权重
  逐行 absmean 三值化，其余权重保持 f32，bias 保持原始 f32。
- **外部输入**：用同一 MiniLM 模型导出 STS14 test（primary）与 STS15 test
  （replication）每句在 `encoder.layer.3.attention.self.query` 的真实输入 token
  隐藏态；从该隐藏态跑真实 layer 3..5，按 attention mask mean pooling + L2
  normalize 得到真实句向量，算配对余弦。
- **读数与阈值**：沿用 §27 冻结的 `T_real=0.89`（仅在官方 STS-B train baseline
  选出，不再重选），主读数仍为二值 wrong、balanced accuracy、positive 率；
  次读数为固定 0.5、0.50–0.95 网格敏感性、Pearson/Spearman 与原始 f32 query
  reference。方法分开 block / lowrank，各 10 seeds 与同数据 baseline 配对比较
  `Δwrong = baseline_wrong − final_wrong`，沿用 §27 的 95% bootstrap CI、精确
  符号检验与 w/t/l；不做多重比较校正。STS14/STS15 标签在 §15/§16 已暴露，本节
  仅为探索性跨数据集方向复验，不是未触碰确认。

### 28.1 结果

真实前向冻结读数（`T_real=0.89`；STS14 3750 对 / 6351 句；STS15 3000 对 / 5170 句）：

| 数据集 | baseline wrong / balanced | block Δwrong（w/t/l，p） | lowrank Δwrong（w/t/l，p） |
| --- | --- | --- | --- |
| STS14（primary） | 896 / 0.6358 | **−9.1**（0/0/10，p=0.0020） | +1.1（5/0/5，p=1.0000） |
| STS15（replication） | 442 / 0.7009 | +1.3（8/1/1，p=0.0391） | −0.1（4/1/5，p=1.0000） |

- **lowrank 未跨数据集复现**：STS14 +1.1（95% CI [−1.9,+4.1]），STS15 −0.1
  （[−2.4,+2.5]），两处符号检验均不显著；STS15 balanced 0.7009→0.7021
  （仅阈值处 positive 率略升），STS14 0.6358→0.6374。STS16 的 +2.9 在外部集
  没有同向稳定增益；三数据集合计 +3.9（STS16/STS14/STS15），相对总 wrong 规模近零。
- **block 方向随数据集翻转且幅度更大**：STS14 10/10 退化，wrong 896→905.1
  （Δ−9.1，95% CI [−10.9,−7.1]，p=0.0020），balanced 0.6358→0.6339；
  STS15 反而 8/1/1 小幅改善，wrong 442→440.7（+1.3，[+0.5,+2.0]，p=0.0391），
  balanced 0.7009→0.7021。STS14 的退化幅度超过 STS16(−2.0) 与 STS15(+1.3) 之和，
  不能视为可迁移编辑。
- **固定 0.5 工作点几乎不可用**：STS14 block −0.3（4/1/5）、lowrank +1.3
  （6/0/4）；STS15 block −16.8（0/0/10，p=0.00195）、lowrank −13.4
  （1/0/9，p=0.0215），且 baseline fixed 0.5 wrong（1190）本身高于 T_real 的
  442，说明先验/校准漂移在真实前向下更严重。
- **参考与网格**：原始 f32 query reference 在 T_real 下 STS14 wrong 898 /
  balanced 0.6313，STS15 wrong 445 / balanced 0.6925，与三值 baseline 接近；
  lowrank 真实句向量 Pearson/Spearman 均值 STS14 0.8045/0.7474、STS15
  0.8418/0.8489（baseline 0.8064/0.7508、0.8439/0.8510），基本无变化。
  0.50–0.95 网格均值最优处 STS14 block 853.0 / lowrank 854.3（baseline 最优
  843），STS15 block 407.4 / lowrank 410.2（baseline 最优 406），网格上也没有
  稳定优于 baseline 的工作点；仅作敏感性参考。
- **结论**：§27 在 STS16 上观察到的 lowrank 真实前向 +2.9 未在 STS14/STS15
  复现；block 在 STS14 10/10 显著退化、在 STS15 小幅正向，对数据集高度敏感。
  真实前向下当前单层 layer 3 query 三值结构编辑没有稳定跨数据集收益，不能作为
  可迁移结构改进；此前学生端 `fixed_0.5` 的大幅 wrong 改善再次被证明不能代理
  真实 Transformer 收益。

### 28.2 边界

仍为 `all-MiniLM-L6-v2` layer 3 query、其余权重 f32、真实尾段前向 layer 3..5、
mean pooling + L2 normalize、冻结 `T_real=0.89`、每方法 10 seeds；未重训矩阵、
未换层/换 backbone、未做全模型三值化、端到端反传真实 attention/FFN、联合 Q/K/V/O
编辑、其他阈值/预算或 STS12/STS13 真实前向回测，也未做多重比较校正。STS14/
STS15 标签此前在学生协议中已暴露，本节与 STS16 一样属于已暴露数据集上的探索性
复验，不是未触碰确认，不外推部署。

## 29. 真实 Transformer 前向的其他层扫描（预注册，探索性）

§27/§28 只测了 `all-MiniLM-L6-v2` layer 3 query，且真实前向的 lowrank 小幅
收益在 STS14/STS15 未复现。本节把同一真实前向协议扩展到 **layer 0、1、5**，
与已有 layer 3 组成 layer 0/1/3/5 扫描，检验是否存在更稳的编辑层，以及不同层
的结构迁移性是否不同。

- **层与矩阵**：对 `all-MiniLM-L6-v2` 的 `encoder.layer.k.attention.self.query.weight`
  （k ∈ {0,1,5}）分别复用 §27 冻结学生协议：以该层 query 真实输入 token 隐藏态
  （attention mask mean pooling + L2 normalize）训练 block（G=4,r=8）与 lowrank
  （rank 64），10 seeds（[7,11,23,37,53,71,89,101,131,151]）、100 步、lr 0.01、
  weight decay 1.0、学生阈值 0.5、61 点学生阈值网格；不重选超参。每层训练数据为
  官方 STS-B train 在该层的输入句向量，评估用 STS16 test 与 STS14/STS15 test。
- **真实前向**：baseline 为该层原始 query 权重逐行 absmean 三值化，final 为该
  seed 编辑后的三值矩阵（同层 row-absmean scale），bias 与其余全部权重保持 f32；
  从该层 query 真实输入 token 隐藏态跑真实 layer k..5，尾段前向须与完整模型在
  未损坏路径上一致。主阈值 `T_real,k` 按 §27 同一规则在该层 STS-B train baseline
  的 0.50–0.95 46 点网格上最小化 train wrong 选出（平手取最接近 0.80 再取低值），
  对 STS16/STS14/STS15 冻结共用；不在评估数据集调阈。
- **读数**：数据集分开报告；STS16 为主，STS14/STS15 为跨数据集外部复验。每层
  每数据集每方法 10 seeds 与同层 baseline 配对比较 `Δwrong = baseline_wrong −
  final_wrong`，沿用 95% bootstrap CI、精确符号检验与 w/t/l；同时报告 balanced
  accuracy、positive 率、固定 0.5、0.50–0.95 网格均值、Pearson/Spearman 与原始
  f32 query reference；sts16 另报告 Rust 学生端 fixed 0.5 wrong。不做多重比较
  校正。STS16/STS14/STS15 标签均已暴露，本节仅为探索性层间比较，不是未触碰确认，
  不外推部署。

### 29.1 结果

真实前向三数据集结果（每层各自冻结 `T_real,k`：layer 0=0.88、1=0.86、5=0.87；
与既有 layer 3=0.89 并列；每层 `tail_vs_full_max_abs_diff=0.0`）。下表为各层
baseline wrong 与编辑后 10 seeds 平均 `Δwrong = baseline_wrong − final_wrong`
（w/t/l 为改善/持平/退化 seed 数；STS16/STS14/STS15 主阈值）：

| 数据集 | layer | baseline wrong | block Δwrong (w/t/l) | lowrank Δwrong (w/t/l) |
| --- | ---: | ---: | --- | --- |
| STS16 | 0 | 228 | −4.6 (0/0/10) | 0.0 (2/4/4) |
| STS16 | 1 | 213 | −1.5 (0/0/10) | −0.8 (3/1/6) |
| STS16 | 3 | 237 | −2.0 (1/0/9) | +2.9 (8/1/1) |
| STS16 | 5 | 218 | −3.0 (0/0/10) | −4.4 (0/0/10) |
| STS14 | 0 | 894 | +0.3 (4/2/4) | −1.4 (3/0/7) |
| STS14 | 1 | 858 | −5.1 (0/0/10) | −7.3 (0/0/10) |
| STS14 | 3 | 896 | −9.1 (0/0/10) | +1.1 (5/0/5) |
| STS14 | 5 | 877 | −1.0 (5/0/5) | −7.2 (1/0/9) |
| STS15 | 0 | 434 | +2.9 (9/0/1) | −2.3 (1/0/9) |
| STS15 | 1 | 408 | −1.0 (3/2/5) | −5.7 (1/0/9) |
| STS15 | 3 | 442 | +1.3 (8/1/1) | −0.1 (4/1/5) |
| STS15 | 5 | 417 | −18.8 (0/0/10) | −20.6 (0/0/10) |

- **没有稳定正向的层/方法**：24 个 layer × method × dataset 组合中，多数为负或
  近零；仅 layer 0 block 在 STS15 +2.9（95% CI [+1.6,+4.0]，p=0.0215，9/0/1）
  与 layer 3 block 在 STS15 +1.3（p=0.0391）、layer 3 lowrank 在 STS16 +2.9
  （p=0.0391）为正，但同一层/方法在其他数据集均不能复现（如 layer 3 lowrank
  STS14 +1.1 不显著、STS15 −0.1；layer 3 block STS14 −9.1、STS16 −2.0）。
  layer 1 与 layer 5 在所有数据集/方法上无显著正向（layer 5 全部 0/0/10 或
  5/0/5 负向，STS15 block −18.8、lowrank −20.6）。
- **STS16 主结果**：layer 0/1/5 的 block 均 10/10 退化（−4.6/−1.5/−3.0），
  lowrank 为 0.0/−0.8/−4.4；只有既有 layer 3 lowrank 在 STS16 为正，但 §28/本节
  外部集未复现。balanced accuracy 与 Δwrong 同向：例如 layer 5 STS16 block
  0.7451→0.7404、lowrank 0.7451→0.7395；layer 1 STS14 block 0.6743→0.6747
  几乎不变但 wrong 退化（少数配对在阈值附近翻转）。
- **固定 0.5 与网格**：真实模型上固定 0.5 几乎在所有层/方法/数据集上退化
  （layer 5 STS14 block −23.3、lowrank −26.5；layer 1 lowrank STS15 −11.9；
  仅 layer 0 block STS16 fixed 0.5 +1.5 与 STS14 +4.1 为正），说明该工作点的
  失配跨层存在。0.50–0.95 网格上亦未见稳定优于 baseline 的工作点（详见各层
  `summary_real_forward_layer{k}.json`）。原始 f32 query reference 与三值 baseline
  接近（例如 STS16 layer 0 reference wrong 235 / balanced 0.7193 对 baseline
  228 / 0.7285；layer 1 214 / 0.7553 对 213 / 0.7594；layer 5 219 / 0.7438 对
  218 / 0.7451）。
- **学生端代理再次失效**：Rust 学生端 fixed 0.5 wrong 在每个新层都大幅改善
  （layer 0 block +151.4、lowrank +179.3；layer 1 +188.1/+239.4；layer 5
  +169.6/+211.5；均 10/0/0，p=0.002），但同层真实 Transformer 前向没有相应
  收益甚至退化。学生端输入（该层 query 输入隐藏态 mean-pooled 句向量）上的
  编辑收益不能作为真实 attention/FFN 前向收益的代理，层间也不存在可迁移性。
- **结论**：在 `all-MiniLM-L6-v2` 上，layer 0/1/3/5 的真实前向扫描未发现稳定
  可迁移的 query 三值结构编辑层；layer 5 的退化最一致，layer 0 接近中性但
  方向随数据集翻转，layer 3 仅在 STS16 lowrank 出现单点正效应且 §28 已否定
  其跨数据集复现。真实前向下继续沿单层 query 结构编辑扩展的性价比低，后续若
  继续应转向全模型/联合权重三值化、真实 attention/FFN 端到端反传或跨 backbone
  真实前向验证。

### 29.2 边界

仍为 `all-MiniLM-L6-v2`、单层 query 编辑、其余权重与 bias 保持 f32、真实尾段
前向 layer k..5、mean pooling + L2 normalize、每层各自 train baseline 选阈值、
10 seeds；未测全模型三值化、Q/K/V/O 联合编辑、attention/FFN 端到端训练、
其他 backbone（L12/BGE）真实前向、其他预算/正则或未触碰数据集；未做多重比较
校正。STS16/STS14/STS15 标签均已暴露，本节仅为探索性层间比较，不外推部署。

## 30. 跨 backbone 真实 Transformer 前向验证（L12 / BGE 末层 query，预注册，探索性）

§27–§29 表明 `all-MiniLM-L6-v2` 的单层 query 三值结构编辑在真实前向下没有
稳定跨层/跨数据集收益，末层 layer 5 退化最一致。本节把真实前向协议扩展到
`all-MiniLM-L12-v2` 与 `BAAI/bge-small-en-v1.5`，先检验**末层 layer 11 query**
的编辑是否在其他 backbone 上复现，并比较 block 与 lowrank；这是成本可控的
跨 backbone 起点，不覆盖中早层。

- **模型与池化**：`sentence-transformers/all-MiniLM-L12-v2` 使用官方 mean
  pooling；`BAAI/bge-small-en-v1.5` 使用官方 CLS pooling（first token），两者均
  L2 normalize。权重分别读取既有 `all-MiniLM-L12-v2.safetensors` 与
  `bge-small-en-v1.5.safetensors`（config/tokenizer 从 HF 官方 ID 加载）。
- **层与矩阵**：对每个 backbone 的
  `encoder.layer.11.attention.self.query.weight`（384×384）复用 §27 冻结学生
  协议：以该层 query 真实输入隐藏态按各自池化（L12 为 token hidden mask mean，
  BGE 为 CLS token）得到 384 维句向量并 L2 normalize，训练 block（G=4,r=8）与
  lowrank（rank 64），10 seeds（[7,11,23,37,53,71,89,101,131,151]）、100 步、
  lr 0.01、weight decay 1.0、学生阈值 0.5、61 点学生阈值网格；不重选超参。
  训练集为官方 STS-B train，评估为 STS16 test、STS14 test、STS15 test。
- **真实前向**：baseline 为该层原始 query 权重逐行 absmean 三值化，final 为该
  seed 编辑后的三值矩阵（同 row-absmean scale），bias 与其余权重保持 f32；从
  layer 11 query 真实输入隐藏态跑 layer 11 真实 block，按对应池化得到句向量；
  尾段前向须与完整模型输出一致。主阈值 `T_real` 按 §27 同一规则在该 backbone
  的 STS-B train baseline 0.50–0.95 46 点网格上最小化 train wrong 选出（平手取
  最接近 0.80 再取低值），对该 backbone 三个评估数据集冻结共用；不在评估数据
  集调阈。
- **读数**：每个 backbone/数据集/方法 10 seeds 与同 backbone baseline 配对比较
  `Δwrong = baseline_wrong − final_wrong`，沿用 95% bootstrap CI、精确符号检验与
  w/t/l；同时报告 balanced accuracy、positive 率、固定 0.5、0.50–0.95 网格均值、
  Pearson/Spearman 与原始 f32 query reference；Rust 学生端 fixed 0.5 wrong 仅作
  对照。不做多重比较校正。三个数据集标签均已暴露，本节仅为探索性跨 backbone
  方向验证，不是未触碰确认，不外推部署；不覆盖 layer 0–10 或全模型三值化。

### 30.1 结果

两个 backbone 的末层 layer 11 query 真实前向结果（各自冻结阈值：L12 mean
pooling `T_real=0.87`，STS-B train baseline wrong 1000；BGE CLS pooling
`T_real=0.91`，baseline train wrong 858；`tail_vs_full_max_abs_diff=0.0`）：

| 模型 / 池化 | 数据集 | baseline wrong | block Δwrong (w/t/l, p) | lowrank Δwrong (w/t/l, p) |
| --- | --- | ---: | --- | --- |
| L12 / mean | STS16 | 207 | −2.2 (0/0/10, p=0.0020) | −2.8 (0/1/9, p=0.0039) |
| L12 / mean | STS14 | 831 | −11.9 (0/0/10, p=0.0020) | −17.1 (0/0/10, p=0.0020) |
| L12 / mean | STS15 | 432 | −12.3 (0/0/10, p=0.0020) | −7.9 (0/0/10, p=0.0020) |
| BGE / CLS | STS16 | 170 | −5.8 (0/0/10, p=0.0020) | −4.8 (0/0/10, p=0.0020) |
| BGE / CLS | STS14 | 719 | −6.7 (0/0/10, p=0.0020) | −2.5 (2/1/7, p=0.1797) |
| BGE / CLS | STS15 | 355 | −8.0 (0/0/10, p=0.0020) | −7.8 (0/0/10, p=0.0020) |

- **末层负效应跨 backbone 复现**：L12 六组、BGE 五组均为 10/10 退化（唯一例外
  BGE STS14 lowrank 2/1/7、p=0.1797，但点估计仍为 −2.5，95% CI [−4.7, 0.0]）；
  没有任何 backbone × 数据集 × 方法组合出现正向真实前向收益。退化幅度在 STS14/
  STS15 上达 L12 block −11.9/−12.3、lowrank −17.1/−7.9，BGE block −6.7/−8.0、
  lowrank −2.5/−7.8；与 §29 L6 末层 layer 5（STS15 block −18.8、lowrank −20.6）
  方向一致。
- **balanced accuracy / 相关性**：L12 STS14 block 0.6748→0.6747、lowrank
  0.6748→0.6729；L12 STS15 block 0.7248→0.7224、lowrank 0.7248→0.7256；
  BGE STS16 block 0.8062→0.8019、lowrank 0.8062→0.8037；BGE STS15 block
  0.7741→0.7726、lowrank 0.7741→0.7741；STS14 balanced 在 BGE 略升（0.7202→
  0.7221/0.7236）但 wrong 仍增加，属类先验/阈值附近翻转。真实句向量相关性也
  小幅下降（例如 L12 STS16 baseline Pearson/Spearman 0.7884/0.7988 降到
  0.7817/0.7927 与 0.7813/0.7922；BGE STS16 0.8279/0.8486 降到 0.8251/0.8469
  与 0.8250/0.8468）。
- **固定 0.5 与网格**：固定 0.5 在全部 12 组均为负（L12 block −10.1/−19.9/−49.2、
  lowrank −7.5/−19.2/−55.3；BGE block −2.1/−8.7/−17.8、lowrank −1.5/−8.1/−15.6）；
  0.50–0.95 网格亦无稳定优于 baseline 的工作点（详见各模型
  `summary_real_forward.json`）。原始 f32 query reference 与三值 baseline 接近
  （L12 STS16 210/0.7494 对 baseline 207/0.7554；STS14 839/0.6691 对 831/0.6748；
  STS15 431/0.7199 对 432/0.7248；BGE STS16 175/0.7969 对 170/0.8062；STS14 719/
  0.7169 对 719/0.7202；STS15 365/0.7647 对 355/0.7741）。
- **学生端代理再次失效**：L12 学生端 fixed 0.5 wrong 由 725.0 降至 256.5（block，
  +468.5，10/0/0，p=0.0020）与 256.2（lowrank，+468.8，10/0/0）；BGE 由 402.0
  降至 230.1（block，+171.9，10/0/0）与 221.5（lowrank，+180.5，10/0/0）。
  学生端在所有 backbone/方法上均大幅改善，而真实末层前向一致退化。
- **结论**：末层 query 三值结构编辑在 L12/BGE 上同样稳定有害，与 L6 末层一致；
  真实前向的负效应不是 L6 特例。结合 §27–§29，单层 query 结构编辑在真实
  Transformer 前向下没有可迁移正收益；学生端句向量代理与真实前向收益方向甚至
  相反。后续若继续，应测试中早层跨 backbone（成本更高）、全模型/联合权重三值化
  或真实 attention/FFN 端到端训练，而不是继续扩大单层 query 末层扫描。

### 30.2 边界

仅测 `all-MiniLM-L12-v2`（mean pooling）与 `BAAI/bge-small-en-v1.5`（CLS
pooling）的 layer 11 query；未测 layer 0–10、其他池化组合（例如 BGE mean pooling
消融）、其他 backbone、全模型三值化、Q/K/V/O 联合编辑、端到端真实 attention/FFN
反传、其他预算/正则或未触碰数据集；未做多重比较校正。STS16/STS14/STS15 标签
均已暴露，属探索性跨 backbone 末层验证，不是未触碰确认，不外推部署。

## 31. 真实 attention 内 Q/K/V/O 联合三值结构编辑（L6 layer 3，预注册，探索性）

§27–§30 只编辑单层 query，且真实前向下没有稳定正收益。本节把结构编辑扩展到
`all-MiniLM-L6-v2` layer 3 的真实 self-attention 内四个 384×384 矩阵：
`query`、`key`、`value` 与 `output.dense`（下称 Q/K/V/O），检验**联合三值编辑**
能否在真实 layers 3..5 前向上超过 Q/K/V/O 联合三值化 baseline。

- **基线与矩阵**：四个矩阵各自按行 absmean 三值化（`trit * row_scale`），所有
  bias 与其余权重保持 f32。baseline 是 Q/K/V/O 四个矩阵的联合三值矩阵，不是
  单 query baseline；`real_reference` 仍为四矩阵原始 f32。
- **训练协议（新联合协议，非 §27 冻结单 query 学生协议）**：从官方 STS-B train
  提取 layer 3 query 输入 token 隐藏态（10,566 个唯一句子、5,749 对），训练时
  只跑真实 layer 3 block 并以 mask mean pooling 得到句向量（L2 normalize）；
  评估仍跑真实 layers 3..5。每个矩阵在 baseline trits 上叠加连续松弛
  `ΔW=UV^T`（trit 单位）：block 为 G=4、r=8 的仅对角块参数化，lowrank 为
  rank 64；U~N(0,0.05²)、V~N(0,0.5²)。按 pair margin logistic loss（阈值 0.5、
  margin buffer 0.05、loss scale 20、positive weight 1.0）用 AdamW 训练 100 步，
  每步 128 对 minibatch，lr 0.01、weight decay 1.0。训练结束后对每矩阵执行与
  §23/§27 相同的 row-absmean 重新三值化并写回。
- **真实前向与阈值**：把 layer 3 的 Q/K/V/O 权重替换为最终三值矩阵乘各自 row
  scale（bias 与其余权重 f32），从缓存 layer 3 输入 token 状态跑真实 layers
  3..5 + mean pooling + L2 normalize。主阈值按 Q/K/V/O 联合三值化 baseline 在
  STS-B train 的 0.50–0.95 46 点网格上最小化 train wrong 选出（平手取最接近
  0.80 再取低值），得 `T_real=0.89`（baseline train wrong 1039），三个评估数据集
  共用冻结；不在评估集调阈。
- **读数与 seeds**：10 seeds（[7,11,23,37,53,71,89,101,131,151]）与 Q/K/V/O
  baseline 配对比较 `Δwrong = baseline_wrong − final_wrong`，报告 95% bootstrap
  CI、精确符号检验与 w/t/l，同时记录 balanced accuracy、positive 率、fixed 0.5、
  0.50–0.95 网格、Pearson/Spearman、各矩阵 changed trits。STS16/STS14/STS15
  标签均已暴露；本节为探索性联合 QKVO 方向测试，不是未触碰确认。

### 31.1 结果

Q/K/V/O 联合三值编辑在三个数据集、两种方法上均为 **0/0/10 退化**：

| 数据集 | baseline wrong / balanced | block Δwrong (w/t/l, p) | lowrank Δwrong (w/t/l, p) |
| --- | ---: | --- | --- |
| STS16 | 212 / 0.7496 | −31.3 (0/0/10, p=0.0020)，CI [−33.6, −29.0] | −45.6 (0/0/10, p=0.0020)，CI [−48.4, −42.9] |
| STS14 | 884 / 0.6464 | −53.4 (0/0/10, p=0.0020)，CI [−57.9, −48.6] | −74.5 (0/0/10, p=0.0020)，CI [−80.3, −68.4] |
| STS15 | 424 / 0.7229 | −58.4 (0/0/10, p=0.0020)，CI [−62.5, −54.3] | −77.8 (0/0/10, p=0.0020)，CI [−81.4, −74.5] |

- **balanced 与正例率**：balanced accuracy 在三数据集全线下降：STS16
  0.7496→0.6991（block）/0.6743（lowrank），STS14 0.6464→0.6031/0.5860，STS15
  0.7229→0.6640/0.6453。predicted positive 率同步下降（STS16 0.2108→0.1618/
  0.1354；STS14 0.1515→0.0978/0.0768；STS15 0.1297→0.0895/0.0774），说明退化
  不是单纯类先验漂移，而是正类召回被明显削弱。
- **fixed 0.5 与网格**：fixed 0.5 在三个数据集上数值上均「改善」（wrong
  STS16 483→464.1/445.5，STS14 1797→1745.8/1694.4，STS15 1264→1171.1/1125.8，
  block/lowrank），但 baseline 与 final 在 0.5 下都远差于冻结 `T_real=0.89`，
  且 final 的 balanced accuracy 仍低于 baseline；这是工作点向低 positive 率
  偏移，不是结构编辑收益。0.50–0.95 网格上没有稳定优于 baseline 的工作点。
- **相关性**：STS16 最终句向量 Pearson/Spearman 略高于 baseline
  （0.7809/0.7931→block 0.7872/0.7955、lowrank 0.7846/0.7916），但 wrong 仍
  显著增加；STS14 与 STS15 相关性小幅下降（STS14 0.8086/0.7513→0.7953/0.7493、
  0.7902/0.7445；STS15 0.8437/0.8526→0.8419/0.8480、0.8388/0.8437）。相关
  排序与阈值判别不一致。
- **改动量**：block 平均改动 38,714.5 个 trit（q 14,684.3 / k 12,233.2 /
  v 6,438.3 / o 5,358.7，约占四矩阵 589,824 trits 的 6.56%）；lowrank 平均
  88,288.4（q 66,039.5 / k 11,537.7 / v 5,743.6 / o 4,967.6，约 14.97%）。训练
  loss 均值 block 6.43→2.01、lowrank 5.71→1.05，局部 layer 3 block 目标下降
  并未转化为真实 layers 3..5 的判别收益。
- **f32 reference 与 baseline**：在共同冻结 `T_real=0.89` 下，Q/K/V/O 联合三值
  baseline 的 wrong 低于原始 f32 reference（STS16 212 vs 244、STS14 884 vs 898、
  STS15 424 vs 445）；因此本节负结果不是「三值化本身必然差」，而是**在四矩阵
  联合三值 baseline 之上继续训练 block/lowrank 改动**全部有害。
- **结论**：把真实 attention 内 Q/K/V/O 联合三值化后，在真实 blocks 上训练的
  结构编辑没有出现可迁移收益，反而在 6/6 组上稳定显著退化（全部 0/10 seed 改
  善）。结合 §27–§30，单层 query 以及单层 Q/K/V/O 联合结构编辑在真实前向下都
  未得到正收益；学生端/局部 block 目标的改善（loss 大幅下降）不能代理真实前向。

### 31.2 边界

仅测 `all-MiniLM-L6-v2` 的 layer 3 Q/K/V/O 四矩阵联合编辑；训练使用自建
layer 3 block 局部目标、128 对 minibatch 与 100 步，不等同于 §27 冻结单
query 学生协议，也未做端到端全层反传或多层联合；未测 layer 0/1/2/4/5、
L12/BGE 的 QKVO、全模型三值化、FFN/其他矩阵、其他预算或正则、未触碰数据集
与多重比较校正。STS16/STS14/STS15 标签均已暴露，属探索性负结果，不外推部署。

## 32. 全模型三值化基线与真实端到端反传目标（L6，探索性）

§27–§31 显示单层 query 与单层 Q/K/V/O 联合结构编辑在真实前向下都没有
稳定正收益，但 §31 的训练目标仍是 layer 3 block 局部输出，而非最终句向量。
本节分两部分：(a) 测**全模型三值化**的零样本代价；(b) 把 §31 的 layer 3
Q/K/V/O 结构编辑训练目标换成**真实 layers 3..5 端到端最终句向量反传**，
检验改变目标函数能否带来可迁移收益。本节为探索性分析，STS16/STS14/STS15
标签均已暴露。

### 32.1 全模型三值化零样本评估

- **协议**：把 `all-MiniLM-L6-v2` 6 层 encoder 的全部 36 个 `Linear` 权重
  （每层 attention Q/K/V/O 4 个 + FFN `intermediate.dense` / `output.dense`
  2 个）按行 absmean 三值化，bias、LayerNorm、embeddings 与 pooler 保持 f32。
  比较四种权重组态：`f32`（原始参考）、`attn`（仅 24 个 attention 矩阵三值
  化）、`ffn`（仅 12 个 FFN 矩阵三值化）、`all`（全部 36 个矩阵三值化）。
  每个组态各自在 STS-B train 0.50–0.95 46 点网格上按最小 train wrong 选阈
  值（平手取最接近 0.80 再取低值），再在 STS16/STS14/STS15 上评估。
- **结果**：

| 组态 | 阈值 | STS16 wrong / balanced | STS14 wrong / balanced | STS15 wrong / balanced |
| --- | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 219 / 0.7438 | 875 / 0.6565 | 411 / 0.7304 |
| attn | 0.89 | 209 / 0.7619 | 862 / 0.6595 | 419 / 0.7396 |
| ffn | 0.90 | 214 / 0.7518 | 881 / 0.6486 | 411 / 0.7356 |
| all | 0.93 | 247 / 0.7070 | 920 / 0.6198 | 453 / 0.6985 |

- 全部 36 个线性矩阵三值化（`all`）相对 f32 reference 在三数据集均退化：
  wrong +28/+45/+42，balanced −0.0368/−0.0367/−0.0319，Pearson 从
  0.7794/0.8080/0.8474 降到 0.6925/0.6213/0.7548。三值化并未导致句向量
  完全失效，但全模型 all 组态存在一致的精度与排序损失；`attn`/`ffn` 单独
  三值化在 train 阈值下 wrong 接近甚至略好于 f32，但 Pearson 在 STS14/15
  也低于 f32，说明其中部分「wrong 改善」仍混有工作点效应。

### 32.2 真实端到端反传目标（§31 baseline 上的机制检验）

- **协议**：沿用 §31 的 layer 3 Q/K/V/O 联合三值 baseline、连续松弛
  `ΔW=UV^T`（block G=4/r=8，lowrank r=64）、初始化、AdamW 100 步、
  batch 128 对、lr 0.01、wd 1.0、pair margin logistic（阈值 0.5、buffer
  0.05、scale 20）与最终 row-absmean 重新三值化；唯一变化是训练前向从缓存
  layer 3 输入隐藏态跑真实 **layers 3..5 + mask mean pooling + L2 normalize**，
  以最终句向量余弦的 pair margin loss 反传。评估仍从同一缓存跑真实
  layers 3..5；初始主协议冻结 §31 的 QKVO baseline 训练阈值 `T_real=0.89`，
  评估 STS16/STS14/STS15，10 seeds。
- **冻结阈值 `T=0.89` 结果**：

| 数据集 | QKVO baseline wrong / balanced | block Δwrong (w/t/l, p) | lowrank Δwrong (w/t/l, p) |
| --- | ---: | --- | --- |
| STS16 | 212 / 0.7496 | −50.1 (0/0/10, p=0.0020)，CI [−52.4, −47.6] | −37.1 (0/0/10, p=0.0020)，CI [−39.8, −34.4] |
| STS14 | 884 / 0.6464 | −69.8 (0/0/10, p=0.0020)，CI [−76.4, −63.3] | −37.7 (0/0/10, p=0.0020)，CI [−45.4, −30.4] |
| STS15 | 424 / 0.7229 | −76.8 (0/0/10, p=0.0020)，CI [−80.3, −73.3] | −42.1 (0/0/10, p=0.0020)，CI [−47.9, −36.3] |

  在冻结 baseline 阈值下 6/6 组仍为 0/0/10 退化，balanced 降至
  STS16 0.6664/0.6866、STS14 0.5833/0.6015、STS15 0.6369/0.6655，
  predicted positive 率也大幅下降（STS16 0.2108→0.1267/0.1451；STS14
  0.1515→0.0681/0.0843；STS15 0.1297→0.0660/0.0816）。固定 0.5 下
  wrong 数值改善（STS16 +88.0/+58.8，STS14 +447.2/+242.8，STS15
  +412.0/+282.2），但仍是在更差工作点上的偏移。
- **post-hoc train 阈值校准**：观察到冻结阈值退化后，额外对每个最终 seed
  用完全相同的 STS-B train 0.50–0.95 最小 wrong 规则重新选阈值（未使用
  评估集标签；属事后补充分析，不计入初始主协议）。最终模型选出的阈值集中
  在 block 0.79–0.84（均值 0.821）、lowrank 0.82–0.85（均值 0.835），
  明显低于 baseline 的 0.89。校准后：

| 数据集 | baseline T=0.89 wrong / balanced | block 校准 wrong / balanced (w/t/l, p) | lowrank 校准 wrong / balanced (w/t/l, p) |
| --- | ---: | --- | --- |
| STS16 | 212 / 0.7496 | 206.3 / 0.7578 (7/0/3, p=0.3438) | 201.2 / 0.7669 (10/0/0, p=0.0020) |
| STS14 | 884 / 0.6464 | 845.6 / 0.6567 (10/0/0, p=0.0020) | 817.6 / 0.6740 (10/0/0, p=0.0020) |
| STS15 | 424 / 0.7229 | 413.5 / 0.7258 (7/0/3, p=0.3438) | 379.4 / 0.7525 (10/0/0, p=0.0020) |

  lowrank 校准后平均 Δwrong 为 +10.8/+66.4/+44.6（CI [9.1,12.6]/
  [58.1,73.8]/[39.5,50.3]），三数据集均 10/10 改善，balanced +0.0173/
  +0.0276/+0.0296；block 校准后 STS14 10/10，STS16/STS15 为 7/0/3 且
  平均 Δwrong +5.7/+10.5。训练集本身 lowrank 最终 wrong 均值 974.9
  （baseline 1039），block 1037.3。
- **改动量与相关性**：block 平均改动 13,213.2 个 trit（约 2.24%；q
  3,490.0 / k 2,430.9 / v 3,297.4 / o 3,994.9），lowrank 18,781.2
  （约 3.18%；q 6,079.2 / k 6,342.5 / v 3,106.8 / o 3,252.7）；训练
  loss 均值 block 3.20→1.46、lowrank 2.58→1.03。lowrank 的 Pearson 从
  STS16 0.7809→0.8031、STS14 0.8086→0.8079、STS15 0.8437→0.8549，
  Spearman 0.7931/0.7513/0.8526→0.8085/0.7708/0.8576；block 相关性
  STS16 改善、STS14 下降、STS15 大致持平。
- **解释**：真实端到端反传目标本身没有在冻结阈值下翻盘，但 train 校准
  显示其低秩编辑是把分数分布系统性地向左移动（阈值约降低 0.055），在各自
  train 阈值下低秩三数据集 10/10 改善且 balanced 同步提升；因此 §31 的
  冻结阈值负结果至少部分来自工作点/校准漂移，而不是结构编辑全无判别收益。
  block 的改善弱且不稳，低秩是当前唯一跨三数据集 10/10 的方向。

### 32.3 边界

全模型三值化仅测零样本 row-absmean（未训练 row scale / 全模型反传微调），
且 STS16/STS14/STS15 均已暴露；端到端反传只编辑 layer 3 Q/K/V/O 四矩阵
并反传真实 layers 3..5，不等同于全 6 层或 FFN/全模型端到端训练；train 阈值
校准是看到冻结阈值结果后追加的事后分析，未做多重比较校正，也未在未触碰
数据集上确认；不外推部署。

## 33. 未触碰 STS17/STS22 上的每模型 train 阈值校准预注册复验（L6，预注册，探索性）

§32 的 post-hoc 分析显示：在 STS-B train 上为每个最终 seed 模型各自按
「0.50–0.95 步长 0.01 网格最小 train wrong，平手取最接近 0.80 再取低」重选
阈值后，layer 3 Q/K/V/O 端到端 lowrank 编辑在已暴露的 STS16/STS14/STS15 上
10/10 改善（block 仅 STS14 10/10）。该规则是在看到冻结阈值 T=0.89 的负结果后
追加的，从未在未触碰数据集上验证。本节在**运行任何新数据集推理之前**先写入
并冻结协议，在项目从未使用过的三个数据集上做外部复验。

- **未触碰数据集**（仓库 `*.py/*.md/*.json` 检索无引用，本项目均未下载过）：
  - 主集 `sts17`：`mteb/sts17-crosslingual-sts` 的 `en-en` 配置 `test` split，
    250 对（positive = `score >= 4.0` 共 41 对，16.4%）；
  - 重复集 `sts22`：`mteb/sts22-crosslingual-sts` 的 `en` 配置 `test` split，
    197 对（positive 73 对，37.1%；score 上限 4.0），新闻长文按既有
    `max_length=128` 截断；
  - 探索集 `biosses`：`mteb/biosses-sts` 的 `test` split，100 对（positive 仅
    5 对，5.0%），样本量过小只作描述性读数，不进入结论。
- **输入导出**：复用 §27 `sts_real_transformer._collect_split` 同一管线（原 f32
  模型、`max_length=128`、`batch=64`、按句去重、`score>=4.0` 为 positive），
  抓取 layer 3 `attention.self.query` 输入的真实 token 隐藏态（layer 2 输出），
  存 `exp_real_untouched_calib/layer3_tokens_{dataset}.pt`。
- **冻结模型**：直接读取 §32 的 20 个三值矩阵
  `exp_real_fullmodel_e2e/e2e_qkvo_{method}_s{seed}.trits`（block/lowrank ×
  10 seeds，各含 layer 3 的 Q/K/V/O 四矩阵）与 §32 的冻结校准阈值
  `e2e_train_calib_{method}_s{seed}.json`（block 0.79–0.84 均值 0.821；
  lowrank 0.82–0.85 均值 0.835）。**不重训、不重选超参、不重选 seed、不重选
  阈值**。baseline 仍是 layer 3 Q/K/V/O 各自 row-absmean 三值化（其余权重
  f32），reference 为原始 f32，主阈值 `T_base = 0.89`（§27/§32 在 STS-B train
  上为 baseline 选出的冻结值）。
- **被预注册的规则（每模型 train 阈值校准）**：对每个已训练好的模型实例 M
  （method × seed 的最终权重），T(M) = 在官方 STS-B train（5,749 对）上使
  wrong 最小的 0.50–0.95 46 点网格阈值，平手取最接近 0.80、再取较低者；阈值
  只读 STS-B train 标签。评估时把 M 放在自己的 T(M) 上、baseline 放在 T_base
  上比较。
- **主终点（确认性）**：`sts17` 上 lowrank 的 10-seed 平均
  `Δwrong = wrong(baseline@T_base) − wrong(final@T(M))`，报告 95% bootstrap
  CI（沿用 §12 固定种子）、双侧精确符号检验 p、w/t/l。
- **次要终点**：主集 block 同口径；重复集 `sts22` 的 lowrank 与 block；三数据集
  的 balanced accuracy 与 positive rate（各自配对差的均值）。
- **机制对照（预先声明，不作确认性主终点）**：
  1. `same_threshold`：把 baseline 也放在同一 T(M) 上，
     `wrong(baseline@T(M)) − wrong(final@T(M))`，区分权重编辑改变排序 vs 只是
     把工作点左移；
  2. `frozen_threshold`：`baseline@0.89 − final@0.89`（§32 原主协议口径）；
  3. `fixed_0.5`：固定 0.5 口径；
  4. 相关性：最终句向量与人工分的 Pearson/Spearman（final 均值 vs baseline）。
- **预注册成功判据（描述性）**：主终点平均 Δwrong > 0 且其 95% bootstrap CI
  下界 > 0，且双侧符号检验 p < 0.05。次要终点与重复集同口径展示，不做多重
  比较校正宣称确认性；一切方向（含负结果）完整报告，不事后换主终点。
- **复算命令**：
  `python3 scripts/sts_real_untouched_calib.py export`、
  `python3 scripts/sts_real_untouched_calib.py evaluate`、
  `python3 scripts/sts_real_untouched_calib.py summarize`。
- **边界预告**：STS17 `en-en` 250 对 / STS22 `en` 197 对 / BIOSSES 100 对，
  样本量远小于 STS14/STS15，bootstrap CI 会明显更宽；只测 L6 layer 3
  Q/K/V/O 的 §32 冻结三值矩阵与阈值，不重训、不换层、不换 backbone；无法审计
  预训练语料是否见过这些文本；不外推部署。

### 33.1 结果（L6，10 seeds）

- **导出与基线读数**：三数据集均按 §27 管线由原 f32 模型导出（STS17 500 句 /
  250 对，STS22 392 句 / 197 对，BIOSSES 182 句 / 100 对）。`T_base=0.89` 下
  baseline（layer 3 Q/K/V/O 各自 row-absmean 三值化、其余 f32）的
  wrong / balanced accuracy 为 STS17 18 / 0.8099（positive 率 0.116）、
  STS22 63 / 0.5769（0.0812）、BIOSSES 5 / 0.6895（0.04）；原始 f32 reference
  同阈值 wrong 为 22 / 67 / 4。新数据集上基线略优于 f32（STS17 18 vs 22、
  STS22 63 vs 67），BIOSSES 上差 1 对。baseline 自己在 0.50–0.95 网格上的
  oracle 最优为 STS17 13@0.83、STS22 41@0.65、BIOSSES 3@0.91（只作事后参考）。
- **主终点（预注册，STS17 lowrank）**：10-seed 平均
  `Δwrong = wrong(baseline@0.89) − wrong(final@T(M))` = **−0.7**
  （18.0→18.7；95% CI [−1.7, 0.2]；双侧符号检验 p=0.7266；w/t/l=3/2/5）。
  CI 下界 < 0，未达预注册成功判据：**§32 的 post-hoc 每模型 train 阈值校准
  收益在未触碰主集上不复现**（逐 seed final wrong 17–22，baseline 恒为 18）。
- **主集其他读数**：block 校准后 Δwrong −2.3（18.0→20.3，CI [−3.7, −0.9]，
  2/1/7，p=0.1797）；lowrank 校准后 balanced accuracy 0.8099→0.8170、
  positive 率 0.116→0.126（block 0.8099→0.8044、0.116→0.125）。final 相关性
  低于 baseline / f32：lowrank Pearson 0.8575、Spearman 0.8497（baseline
  0.8745 / 0.8749，f32 0.8802 / 0.8759）；block 0.8475 / 0.8369。
- **重复集（STS22，预注册次要）**：lowrank 校准后 Δwrong **+0.7**
  （63.0→62.3，CI [−0.2, 1.7]，5/2/3，p=0.7266）不显著；block −3.8
  （63.0→66.8，CI [−4.4, −3.2]，0/0/10，p=0.0020）。lowrank balanced
  0.5769→0.5857、positive 率 0.0812→0.0990；block balanced 0.5769→0.5518、
  0.0812→0.0650。final Pearson 0.6508（lowrank）/ 0.6325（block）、
  Spearman 0.6373 / 0.6243（baseline 0.6622 / 0.6499，f32 0.6721 / 0.6558）。
- **机制对照 `same_threshold`（预注册）**：把 baseline 也放到同一 T(M) 上，
  两个未触碰数据集上 final 全部显著更差——STS17 lowrank Δwrong −5.6
  （13.1→18.7，0/0/10，p=0.0020）、block −6.2（14.1→20.3，1/0/9，p=0.0215）；
  STS22 lowrank −9.8（52.5→62.3，0/0/10，p=0.0020）、block −17.5
  （49.3→66.8，0/0/10，p=0.0020）。对未触碰数据集，把同一阈值也交给 baseline
  后 baseline 反而更好：§32 观察到的「校准后改善」主要是工作点/阈值移动，
  不是编辑在未触碰数据上改变了排序。
- **`frozen_threshold` 与 `fixed_0.5`**：冻结 0.89 下两个数据集 6/6 组退化
  （STS17 block −6.6、lowrank −8.0；STS22 block −10.0、lowrank −7.6，全部
  0/0/10，p=0.0020），与 §32 冻结阈值负结果同向。fixed 0.5 下 wrong 数值下降
  （STS17 117→64.6 block / 77.3 lowrank；STS22 58→52.6 / 55.8），但 0.5 的
  工作点远离 0.89，balanced 也低于 0.89 读数，属工作点左移。
- **探索集 BIOSSES（仅描述）**：100 对仅 5 个 positive，baseline@0.89 wrong 5
  （balanced 0.6895）。校准后 lowrank Δwrong −0.1（5.0→5.1，1/7/2，p=1.0）、
  block +0.3（5.0→4.7，6/2/2，p=0.2891），噪声主导，不构成证据。该集
  `same_threshold` 为正（lowrank +2.4、block +4.0）只因 baseline 在 T≈0.82
  时 wrong 升到 7.5–8.7，而 baseline@0.89 本身只有 5。
- **事后 oracle 参考（读测试标签挑阈值，非协议终点）**：即便在测试集网格上
  给 final 选最优阈值，final 也不优于 baseline 的 oracle 最优：STS17 14.4
  （block）/ 15.1（lowrank）vs 13；STS22 47.2 / 44.4 vs 41；BIOSSES 3.7 / 3.7
  vs 3（阈值见 `summary_untouched_calib.json`）。
- **对已暴露三数据集的同阈值补充对照（事后诊断）**：用 §32 的 `grid_means`
  把 baseline 也放到校准阈值均值上：STS16 lowrank baseline@0.835=197 vs
  final 200.4、block 204 vs 204.2；STS14 lowrank 831 vs 815.5、block 842 vs
  843.1；STS15 lowrank 406 vs 377、block 412 vs 415.9。即 §32 的 post-hoc
  「校准后 10/10」在加入同阈值 baseline 对照后只剩 STS14/STS15 lowrank 尚有
  余量，且该余量同样没有在未触碰 STS17/STS22 上复现。
- **结论**：预注册主终点失败、重复集同向不显著、`same_threshold` 对照 4/4 组
  0/0/10 退化；§32 的 post-hoc train 阈值校准收益不能外推到未触碰数据集，
  更像是已暴露数据集上的阈值/工作点效应。未触碰数据上的新证据是**负结果**：
  §32 冻结的 layer 3 Q/K/V/O 端到端编辑矩阵在 STS17/STS22 上没有可迁移判别
  收益；不外推部署。

### 33.2 边界

仅测 `all-MiniLM-L6-v2` layer 3 Q/K/V/O 的 §32 冻结 20 个三值矩阵与其 20 个
train 校准阈值，不重训、不换层、不换 backbone。STS17 `en-en`（250 对）、
STS22 `en`（197 对）与 BIOSSES（100 对）样本量小、CI 宽（主终点 CI
[−1.7, 0.2]），只能排除较大正向收益，不能排除极小正向收益；STS22 `en` 为
新闻长文按 `max_length=128` 截断；BIOSSES 仅 5 个 positive 只作描述性读数；
未做多重比较校正；无法审计预训练语料是否见过这些文本。「未触碰」仅指本项目
历史未使用过、且协议写入前未跑过任何模型推理。所有结论局限在预注册口径，
不外推。

## 34. 未触碰 STS17/STS22/BIOSSES 上的全模型三值化零样本口径复验（L6，预注册，探索性）

§32.1 的零样本全模型三值化（36 个 encoder Linear 行 absmean 三值化，f32 / attn /
ffn / all 四组态，阈值由 STS-B train 0.50–0.95 网格最小 wrong 选出）只在已暴露的
STS16/STS14/STS15 上测过。§33 引入了三个项目此前未用的数据集，但只测了 §32 冻结
的 layer 3 Q/K/V/O 编辑矩阵；§32.1 的零样本组态从未在这三集上跑过。本节在运行
任何新推理之前先写入并冻结协议，把 §32.1 的零样本口径原样搬到这三个数据集，
**阈值冻结为 §32.1 的 train 选值**，不重选阈值、不重训、不换组态。

- **冻结组态与阈值**（`exp_real_fullmodel_e2e/full_summary.json`）：`f32` 0.87
  （STS-B train wrong 1031）、`attn` 0.89（1127）、`ffn` 0.90（1064）、`all` 0.93
  （1159）。三值化规则与 §32.1 完全相同：每个 encoder `Linear` 按行 absmean
  三值化（`w / row_absmean` 四舍五入取 −1/0/+1 再乘回 row absmean）；bias、
  LayerNorm、embeddings、pooler 保持 f32；`attn` 只动 24 个 attention 矩阵，
  `ffn` 只动 12 个 FFN 矩阵，`all` 动全部 36 个。
- **数据集**（同 §33）：主集 `sts17`（`mteb/sts17-crosslingual-sts` `en-en` test，
  250 对，41 正）、重复集 `sts22`（`mteb/sts22-crosslingual-sts` `en` test，197 对，
  73 正）、探索集 `biosses`（`mteb/biosses-sts` test，100 对，5 正，仅描述）。
  句对复用 §33 缓存的 `exp_real_untouched_calib/layer3_tokens_{dataset}.pt` 的
  sentences / pairs（与 §33 同一批唯一句），先核对 pairs / positive 与 §33 一致。
- **前向**：全 6 层真实前向（不是 §33 的 layer 3 缓存尾段），`max_length=128`、
  batch 128、mask mean pooling、L2 normalize，句对余弦按 `score >= 4.0` 判正。
- **主终点（确认性）**：`sts17` 上 `all` 相对 `f32` 的
  `Δwrong = wrong(all@0.93) − wrong(f32@0.87)`；报告 20,000 次按 pair 重采样的
  bootstrap 95% CI（seed 1902）与 discordant 对上的 exact McNemar p。
- **次要终点**：`sts17` 的 `attn` / `ffn` 对 `f32`；`sts22` 的 `all` / `attn` /
  `ffn` 对 `f32`；三数据集的 balanced accuracy、positive rate 与 Pearson /
  Spearman，以及 `r(f32) − r(variant)` 的配对 bootstrap 95% CI（seed 1903）。
- **预注册成功判据（描述性）**：主终点 `Δwrong > 0` 且 95% bootstrap CI 下界 > 0
  且 exact McNemar p < 0.05，则视为 §32.1「`all` 相对 f32 退化」方向在未触碰主集
  复现；否则记主终点未达。所有方向（含负结果）完整报告，不事后换主终点。
- **一致性检查与事后诊断**：`f32` 在 0.89 下的 wrong 应与 §33 `calib_reference_*`
  的 22 / 67 / 4 逐数据集一致（同一 f32 权重、同一句集的两种前向实现）；各变体在
  0.50–0.95 网格上的 oracle 最优与 `fixed_0.5` 读数只作事后描述，不用于重选阈值。
- **复算命令**：`python3 scripts/sts_real_untouched_zeroshot.py evaluate`、
  `python3 scripts/sts_real_untouched_zeroshot.py summarize`。
- **边界预告**：STS17 250 对 / STS22 197 对 / BIOSSES 100 对，样本量远小于
  STS16/14/15，CI 会明显更宽；这三个数据集经 §33 已在本项目露过面（§33 测的是
  另一组模型），但 §32.1 零样本全模型组态此前未在此三集上测过，且本节不含任何在
  评估集上的训练或阈值选择；只测 `all-MiniLM-L6-v2`、row-absmean 零样本三值化、
  不训练 row scale 或做全模型反传微调；无法审计预训练语料是否见过这些文本；
  不外推部署。

### 34.1 结果（L6，零样本冻结阈值）

- **一致性检查**：`f32` 在 0.89 下的 wrong 为 STS17 22、STS22 67、BIOSSES 4，
  与 §33 `calib_reference_*` 完全一致——同一 f32 权重、同一句集的两种前向实现
  （全 6 层 vs layer 3 缓存尾段）对齐。
- **主终点（预注册，STS17 all vs f32）**：
  `Δwrong = wrong(all@0.93) − wrong(f32@0.87)` = **+7**（18→25，95% CI
  [−3.0, 17.0]，discordant 17/10，exact McNemar p=0.2478）。方向与 §32.1 一致
  （`all` 更差）但 CI 含 0、p≥0.05：**未达预注册成功判据**（250 对样本下不显著）。
- **主集三组态（STS17，250 对 41 正）**：

| 组态 | 阈值 | wrong | balanced | positive rate | Pearson | Spearman |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 18 | 0.8099 | 0.116 | 0.8802 | 0.8759 |
| attn | 0.89 | 24 | 0.8446 | 0.180 | 0.8358 | 0.8556 |
| ffn | 0.90 | 17 | 0.8613 | 0.152 | 0.8482 | 0.8514 |
| all | 0.93 | 25 | 0.7931 | 0.144 | 0.7795 | 0.8182 |

  对 f32 的配对差：attn Δwrong +6（CI [−4, 16]，McNemar p=0.3269）、ffn −1
  （[−9, 7]，p=1.0）、all +7（[−3, 17]，p=0.2478）；balanced 差 attn +0.0347、
  ffn +0.0514、all −0.0167。相关性则一致更低：Pearson 差（f32−variant）attn
  +0.0445（CI [0.0199, 0.0696]）、ffn +0.0320（[0.0072, 0.0580]）、all +0.1007
  （[0.0644, 0.1355]）；Spearman 差 all +0.0577（[0.0224, 0.0956]）显著，attn
  +0.0203（[−0.0068, 0.0489]）、ffn +0.0245（[−0.0032, 0.0537]）CI 含 0。
- **重复集（STS22，197 对 73 正）**：

| 组态 | 阈值 | wrong | balanced | positive rate | Pearson | Spearman |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 65 | 0.5689 | 0.091 | 0.6721 | 0.6558 |
| attn | 0.89 | 54 | 0.6442 | 0.147 | 0.5649 | 0.6016 |
| ffn | 0.90 | 61 | 0.5935 | 0.102 | 0.5565 | 0.6116 |
| all | 0.93 | 51 | 0.6958 | 0.274 | 0.3975 | 0.5671 |

  冻结阈值下三值化组态 wrong 反而显著更低：attn −11（CI [−19, −4]，
  p=0.0074）、ffn −4（[−12, 4]，p=0.4545）、all −14（[−26, −2]，p=0.0288）；
  balanced attn +0.0753、ffn +0.0246、all +0.1269；positive rate attn +0.0558、
  ffn +0.0102、all +0.1827。但相关性仍一致更低：Pearson 差 attn +0.1072
  （[0.0672, 0.1483]）、ffn +0.1156（[0.0642, 0.1687]）、all +0.2746
  （[0.1946, 0.3483]）；Spearman 差 attn +0.0542（[0.0200, 0.0853]）、ffn
  +0.0442（[0.0115, 0.0744]）、all +0.0887（[0.0451, 0.1280]）。
- **工作点诊断（事后）**：STS22 真实正类率 37.1%，f32 在冻结 0.87 下 positive
  rate 仅 0.091；三值化把余弦整体推高（cos 均值 f32 0.474 → attn 0.645 /
  ffn 0.711 / all 0.857），all@0.93 的 positive rate 0.274 更接近真实基率，
  wrong / balanced 因此更好——不是排序更好。证据：(a) 把各变体放到自身 oracle
  阈值，f32 在三集全部仍最优（STS17 f32 12@0.81 vs attn 21@0.90 / ffn 17@0.90 /
  all 25@0.93；STS22 f32 39@0.69 vs 46@0.80 / 46@0.85 / 50@0.91；BIOSSES f32
  3@0.91 vs 4@0.88 / 4@0.90 / 5@0.92）；(b) f32 在 STS22 的冻结阈值本身就远离
  其 oracle（65@0.87 vs 39@0.69）；(c) fixed 0.5 下三值化组态全面崩掉（STS17
  wrong f32 92 / attn 181 / ffn 196 / all 208，balanced 0.7799 / 0.5670 /
  0.5311 / 0.5024；STS22 58 / 88 / 108 / 123；BIOSSES 62 / 76 / 94 / 95）。
- **探索集 BIOSSES（100 对 5 正，仅描述）**：wrong f32 4、attn 4、ffn 4、all 5
  （all Δwrong +1，CI [−2, 5]，p=1.0）；balanced f32 0.6947、attn 0.6000、
  ffn 0.6000、all 0.5000；Pearson f32 0.8442、attn 0.7632、ffn 0.7637、
  all 0.6227。仅 5 个 positive，噪声主导。
- **相关性总览**：`all` 在三个数据集 Pearson/Spearman 全部显著下降（差值 CI
  全 > 0）：Pearson 0.8802→0.7795、0.6721→0.3975、0.8442→0.6227；Spearman
  0.8759→0.8182、0.6558→0.5671、0.8164→0.5872。`attn` / `ffn` 的 Pearson 在
  三数据集也一致降低（差 0.032–0.116，CI 下界全部 > 0；Spearman 的 STS17
  attn/ffn CI 含 0，其余 > 0）。
- **结论**：预注册主终点（STS17 `all` vs `f32` Δwrong）未达显著，但方向与
  §32.1 一致；零样本口径下 §32.1「全模型 `all` 三值化存在一致排序损失」在
  §33 的三个数据集上以相关性差的形式复现（三集 Pearson/Spearman 全部显著下降），
  `attn` / `ffn` 的 wrong 与 f32 无显著差（STS22 冻结阈值下反而更低）但相关性同样
  显著更低；阈值下的 wrong 对比被工作点主导，oracle 阈值下 f32 在三集全部仍最优。
  零样本口径没有给出「三值化无损」的正面证据，与 §33 的教训一致：判断三值化
  收益/损失必须同时看相关性与工作点。

### 34.2 边界

仅测 `all-MiniLM-L6-v2` 的 row-absmean 零样本全模型三值化，阈值冻结为 §32.1 的
STS-B train 选值（f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93），不重选阈值、不
重训 row scale、不做全模型端到端微调；STS17 250 对、STS22 197 对、BIOSSES 100 对
样本量小，CI 宽（主终点 [−3, 17]），只能排除较大效应，不能排除小效应；三数据集
已在 §33 露过面（当时测的是另一组模型），「未触碰」只表示 §34 协议写入前 §32.1
的零样本全模型组态从未在这三集上跑过；bootstrap 为按 pair 重采样（20,000 次），
未做多重比较校正；STS22 新闻长文按 `max_length=128` 截断；BIOSSES 仅 5 个
positive，只作描述性读数；无法审计预训练语料是否见过这些文本；不外推部署。

## 35. 真正未触碰的 MTEB Pair Classification 三集上的全模型三值化零样本口径（L6，预注册，探索性）

§32.1 的全模型三值化零样本代价只在 STS 分数回归任务上测过（§34 扩到 §33 的
STS17/STS22/BIOSSES，仍是有序分数 + 阈值口径，wrong 受工作点主导）。本节把同一
零样本口径（同一 §32.1 四组态冻结模型与冻结阈值）搬到三个项目此前未用过的
MTEB Pair Classification 二分类数据集上，用阈值无关的排序指标（AP / ROC-AUC）
检验 §32.1「`all` 相对 f32 存在一致排序损失」是否跨任务族复现。协议在运行任何
评估推理前写入。

- **冻结模型**：§32.1 的四组态 row-absmean 全模型三值化（36 个 encoder Linear；
  f32 / attn / ffn / all），阈值冻结为 §32.1 的 STS-B train 选值（f32 0.87 /
  attn 0.89 / ffn 0.90 / all 0.93），只用于描述性 accuracy / F1，不重选阈值。
- **数据集**（仓库 `*.py/*.md/*.json` 检索无引用，项目从未使用）：
  - 主集 `tse2015`：`mteb/twittersemeval2015-pairclassification` 的 `test.json.gz`
    （SemEval-2015 Task 1 推文释义对），16,777 对、positive 3,790（22.6%）、
    唯一句 17,600；
  - 重复集 `urlcorpus`：`mteb/twitterurlcorpus-pairclassification` 的
    `test.json.gz`（推文 URL 关联释义对），51,534 对、positive 12,988（25.2%）、
    唯一句 45,371；
  - 探索集 `sprint`：`mteb/sprintduplicatequestions-pairclassification` 的
    `test.json.gz`（论坛重复问题对，positive 仅 1,000/101,000=1.0%，高度不平衡，
    只作描述性读数），唯一句 8,931。
  原始文件由 `huggingface_hub.hf_hub_download` 取回并缓存到
  `exp_real_pairclass_zeroshot/raw/`；按字符串去重句子（首次出现顺序编号）、
  一对一句对 `{a, b, label}`。导出后核对 pairs / positive / uniq 与协议一致，
  不一致则中止。
- **前向**：全 6 层真实前向、`max_length=128`；按句长排序、batch 128 内动态
  padding（只提速，不改变逐句结果）；mask mean pooling + L2 normalize；句对余弦。
- **指标**：平均精度 AP（按分数降序的 rank 版：`AP = (1/P) Σ_{k: y_k=1} P@k`）
  与 ROC-AUC（均阈值无关）；另报冻结阈值下的 accuracy / F1 与 0.50–0.95 网格的
  oracle best accuracy / F1（只做事后描述，不重选阈值）。
- **主终点（确认性）**：`tse2015` 上 `ΔAP = AP(f32) − AP(all)`；报告 20,000 次
  pair 的 Poisson(1) 权重重采样（weighted bootstrap，seed 1912）95% CI。
- **次要终点**：`tse2015` 的 attn / ffn 对 f32 的 ΔAP（20,000 次 CI）；`urlcorpus`
  与 `sprint` 的 all / attn / ffn 对 f32 的 ΔAP（2,000 次 CI）；三数据集的
  ROC-AUC 差（f32 − variant，点估计）与冻结阈值 accuracy / F1。
- **预注册成功判据（描述性）**：主终点 `ΔAP > 0` 且 95% bootstrap CI 下界 > 0，
  视为 §32.1「`all` 相对 f32 退化」的排序损失在真正未触碰的二分类数据集上复现；
  否则记主终点未达。所有方向完整报告，不事后换主终点。
- **复算命令**：`python3 scripts/sts_real_pairclass_zeroshot.py export`、
  `evaluate`、`summarize`。
- **边界预告**：三数据集都是推文/论坛短文本的释义/重复判定二分类，与 STS 分数
  回归任务族不同；SprintDuplicateQuestions 仅 1% positive，AP 对头部排序敏感、
  bootstrap CI 宽；只测 `all-MiniLM-L6-v2` 的 §32.1 四组态（不重训、不换
  backbone、不重选阈值）；无法审计预训练语料是否见过这些文本；不外推部署。

### 35.1 结果（L6，零样本冻结阈值）

- **主终点（预注册，tse2015 all vs f32）**：`ΔAP = AP(f32) − AP(all)` = **+0.0567**
  （0.6786→0.6218，95% CI [0.0445, 0.0689]，20,000 次 Poisson(1) pair bootstrap）。
  CI 下界 > 0：**达到预注册成功判据**——§32.1「`all` 相对 f32 的排序损失」在真正
  未触碰的 MTEB Pair Classification 主集上复现。
- **主集 `tse2015`（16,777 对，3,790 正，22.6%）**：

| 组态 | 阈值 | AP | ROC-AUC | acc | F1 | positive rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 0.6786 | 0.8653 | 0.8001 | 0.2276 | 0.0328 |
| attn | 0.89 | 0.6549 | 0.8457 | 0.7879 | 0.1262 | 0.0169 |
| ffn | 0.90 | 0.6405 | 0.8338 | 0.7918 | 0.1597 | 0.0219 |
| all | 0.93 | 0.6218 | 0.8185 | 0.7807 | 0.0612 | 0.0077 |

  对 f32 的差：attn ΔAP +0.0237（CI [0.0146, 0.0329]）、ffn +0.0380（[0.0289,
  0.0473]）、all +0.0567（[0.0445, 0.0689]）；ΔROC-AUC +0.0196 / +0.0315 /
  +0.0469；冻结阈值下 Δacc +0.0123 / +0.0083 / +0.0195、ΔF1 +0.1014 / +0.0679 /
  +0.1664（三值化组态 F1 均低于 f32）。
- **重复集 `urlcorpus`（51,534 对，12,988 正，25.2%）**：

| 组态 | 阈值 | AP | ROC-AUC | acc | F1 | positive rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 0.8470 | 0.9381 | 0.8094 | 0.4023 | 0.0668 |
| attn | 0.89 | 0.8322 | 0.9289 | 0.8003 | 0.3515 | 0.0560 |
| ffn | 0.90 | 0.8370 | 0.9307 | 0.8010 | 0.3550 | 0.0566 |
| all | 0.93 | 0.8029 | 0.9090 | 0.7856 | 0.2651 | 0.0397 |

  对 f32 的差：attn ΔAP +0.0148（CI [0.0117, 0.0177]，2,000 次）、ffn +0.0100
  （[0.0073, 0.0125]）、all +0.0441（[0.0400, 0.0482]）；ΔROC-AUC +0.0092 /
  +0.0074 / +0.0291；Δacc +0.0092 / +0.0085 / +0.0238、ΔF1 +0.0508 / +0.0473 /
  +0.1372。
- **探索集 `sprint`（101,000 对，1,000 正，1.0%，仅描述）**：

| 组态 | 阈值 | AP | ROC-AUC | acc | F1 | positive rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 0.9455 | 0.9977 | 0.9950 | 0.6667 | 0.0051 |
| attn | 0.89 | 0.9014 | 0.9958 | 0.9935 | 0.5129 | 0.0035 |
| ffn | 0.90 | 0.9220 | 0.9960 | 0.9937 | 0.5396 | 0.0037 |
| all | 0.93 | 0.8079 | 0.9875 | 0.9916 | 0.2619 | 0.0015 |

  对 f32 的差：attn ΔAP +0.0442（CI [0.0335, 0.0552]）、ffn +0.0235（[0.0158,
  0.0311]）、all +0.1376（[0.1193, 0.1553]）；ΔROC-AUC +0.0019 / +0.0016 /
  +0.0102；Δacc +0.0015 / +0.0013 / +0.0034、ΔF1 +0.1538 / +0.1270 / +0.4047。
  f32 cos 均值 positive 0.844 vs negative 0.171，数据集对句向量很易分。
- **工作点与 oracle 网格（事后描述）**：冻结的 STS-B 阈值在这些二分类集上
  positive rate 远低于真实基率（tse2015 0.0328 vs 0.226；urlcorpus 0.0668 vs
  0.252；sprint 0.0051 vs 0.0099），阈值下单精度高、召回低；0.50–0.95 网格上
  oracle best accuracy 仍是 f32 三集最高（tse2015 0.8411@0.76 vs attn 0.8358@0.77 /
  ffn 0.8317@0.81 / all 0.8263@0.82；urlcorpus 0.8824@0.66 vs 0.8744@0.72 /
  0.8769@0.74 / 0.8638@0.78；sprint 0.9978@0.72 vs 0.9969@0.77 / 0.9971@0.77 /
  0.9954@0.82），oracle best F1 同样 f32 最高（0.6401 / 0.7653 / 0.8881 vs
  attn 0.6153 / 0.7481 / 0.8350、ffn 0.5995 / 0.7532 / 0.8566、all 0.5855 /
  0.7207 / 0.7516）。
- **结论**：预注册主终点达到判据。阈值无关的 AP / ROC-AUC 上，`all` 的排序退化
  在三个真正未触碰的二分类数据集全部显著复现（ΔAP +0.0567 / +0.0441 / +0.1376），
  `attn` / `ffn` 也一致显著退化（§34 在 STS 上只有相关性显著、wrong 不显著；AP
  更敏感）；oracle 网格下 f32 在三集全部仍最优，说明退化不是工作点问题。§32.1
  「全模型三值化有损」的结论跨任务族（分数回归→二分类）与跨数据集稳定成立。

### 35.2 边界

只测 `all-MiniLM-L6-v2` 的 §32.1 四组态 row-absmean 零样本全模型三值化（阈值冻结
为 §32.1 的 STS-B train 选值，不重选阈值、不重训），在三个 MTEB Pair
Classification 英文短文本二分类测试集上；AP 为按分数降序的 rank 版，与
`average_precision_score` 在并列分数上略有差异；bootstrap 用 Poisson(1) 加权
（weighted bootstrap，seed 1912；tse2015 20,000 次、其余 2,000 次），未做多重
比较校正；冻结阈值只作描述性 accuracy / F1；SprintDuplicateQuestions 仅 1%
positive，AP 对头部排序敏感；无法审计预训练语料是否见过这些文本；不外推部署。

## 36. 学习式行 scale 修补全模型三值化零样本损失（L6，预注册，探索性）

§35 在真正未触碰的 MTEB Pair Classification 三集上确认了 §32.1 全模型 row-absmean
三值化 `all` 组态的排序损失（tse2015 AP 0.6786→0.6218，urlcorpus 0.8470→0.8029，
sprint 0.9455→0.8079），且 0.50–0.95 网格 oracle 下 f32 仍三集最优，说明该损失不是
工作点问题；§32.3 / §34.2 / §35.2 边界均写明「未训练 row scale」。本节只把 §32.1
`all` 组态的 36 个 encoder Linear 的每行 scale 从固定行 absmean 改为可训练（trit
符号与零位仍固定为 §32.1 的 `all` 矩阵，其余权重 f32 不动），检验低参数量校准能
回收多少零样本损失。协议在运行任何训练与评估之前写入。

- **参数化**：对每个 encoder Linear（6 层 × Q/K/V/O、FFN intermediate、FFN
  output 共 36 个），trit 符号矩阵 T 由 §32.1 的 row-absmean 三值化给出并冻结；
  行 scale `s_k = s0_k · exp(θ_k)`，`s0_k` 为原行 absmean，`θ_k ∈ R^{out_k}` 初始 0
  （共 20,736 个标量）。θ=0 即 §32.1 零样本 `all`：已核对 STS-B train 5,749 对
  wrong@0.93 = 1159 与 §32.1 一致。
- **训练数据**：STS-B train 同一份 payload（`exp_real_joint_qkvo/layer3_tokens_sts_train.pt`
  的 sentences / pairs，10,566 句、5,749 对、positive 1,406）；全 6 层真实前向从
  token 开始（tokenizer max_length=128），mask mean pooling + L2 normalize，句对
  余弦。
- **目标**：`MSE(cos, score/5)`（sentence-transformers CosineSimilarityLoss 口径；
  不是 §31/§32.2 的 pair margin logistic）。
- **优化**：AdamW，lr 0.01，weight decay 0.0，100 步，每步 128 对（16 个 8 对
  micro-batch 梯度累积），10 seeds（§29 起沿用的 SEEDS）。
- **评估（零样本，不重训、不重选数据）**：§35 的 Pair Classification 三集
  （tse2015 主集 / urlcorpus 重复集 / sprint 探索集）报阈值无关 AP 与 ROC-AUC，
  冻结 0.93 阈值 accuracy/F1 与 0.50–0.95 网格 oracle 只作事后描述；§34 的
  STS17/STS22/BIOSSES 报 Pearson / Spearman，及冻结 0.93 wrong 与每 seed 在
  STS-B train 0.50–0.95 网格按最小 train wrong（平手取最接近 0.80 再取低）选出的
  train 阈值 wrong（描述性）。对照为 §35 / §34 已有的 f32 与 all 零样本结果
  （cos 数组直接复用，不重算）。
- **主终点（确认性）**：tse2015 上 `ΔAP_rec = AP(all + 学习行 scale) − AP(all 零样本)`
  的 10 seed 均值；seed-level bootstrap 95% CI（10,000 次）与 exact sign test；
  成功判据：均值 > 0 且 CI 下界 > 0。另报与 f32 的剩余差距及
  `gap_closed = mean ΔAP_rec / (AP(f32) − AP(all))`（描述回收比例）。
- **次要终点**：urlcorpus / sprint 的 ΔAP_rec（同法）；三集 ROC-AUC 差；STS17 /
  STS22 / BIOSSES 的 Pearson / Spearman（阈值无关）与 wrong 的 seed 均值及对
  all / f32 差；学习后 scale 相对 s0 的分布（|θ| 均值 / 最大、exp(θ) 范围）。
- **复算命令**：`python3 scripts/sts_real_rowscale_learned.py train`、`evaluate`、
  `summarize`。

### 36.1 结果（L6，零样本，学习式行 scale）

- **训练（10 seeds 全部完成，STS-B train 5,749 对、20,736 标量、100 步）**：MSE 从
  0.1136–0.1329 降到 0.0215–0.0268；|θ| 均值 0.1984–0.2011、最大 0.7356–0.8261，
  scale 比 exp(θ) ∈ [0.533, 2.284]（每 seed 447–475 s）。θ=0 即 §32.1 `all` 零样本
  已由 §36 协议核对。
- **主终点（预注册，tse2015，学习行 scale vs all 零样本）**：`ΔAP_rec` = **−0.0036**
  （0.6218→0.6183，seed SD 0.0029，范围 0.6128–0.6227；95% seed bootstrap CI
  [−0.0053, −0.0019]，exact sign test p = 0.0215，1/10 seed 改善、9/10 退化）。
  均值 < 0 且 CI 上界 < 0：**未达到预注册成功判据**，呈小幅但一致的退化；
  gap_closed = −0.06（f32 仍 0.6786，学习后还差 0.0603）。
- **主集 `tse2015`（16,777 对，3,790 正，22.6%）**：

| 组态 | 阈值 | AP | ROC-AUC | acc | F1 | oracle best acc | oracle best F1 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 0.6786 | 0.8653 | 0.8001 | 0.2276 | 0.8411@0.76 | 0.6401@0.70 |
| all 零样本 | 0.93 | 0.6218 | 0.8185 | 0.7807 | 0.0612 | 0.8263@0.82 | 0.5855@0.79 |
| all+学习行 scale | 0.93（冻结） | 0.6183±0.0029 | 0.8251±0.0019 | 0.7768 | 0.0244 | 0.8241 | 0.5935 |

  ΔROC-AUC(all→学习) +0.0066（CI [0.0055, 0.0077]）显著为正，但 AP 反向略降——全局
  排序变好、靠头部的正例排名略差；ROC-AUC 距 f32 还差 0.0402。学习后每 seed 在
  STS-B train 网格选出的阈值 0.82–0.83（acc/F1 均按冻结 0.93 报，与 §35 同口径；
  oracle 为 10 seed 各自网格最优的均值）。
- **次要终点 `urlcorpus` / `sprint`**：

| 集 | 组态 | AP | ROC-AUC | acc@0.93 | F1@0.93 | oracle best acc | oracle best F1 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| urlcorpus | all 零样本 | 0.8029 | 0.9090 | 0.7856 | 0.2651 | 0.8638@0.78 | 0.7207@0.76 |
| urlcorpus | all+学习 scale | 0.8296±0.0006 | 0.9278±0.0003 | 0.7668 | 0.1406 | 0.8747 | 0.7503 |
| urlcorpus | f32（对照） | 0.8470 | 0.9381 | 0.8094 | 0.4023 | 0.8824@0.66 | 0.7653@0.63 |
| sprint | all 零样本 | 0.8079 | 0.9875 | 0.9916 | 0.2619 | 0.9954@0.82 | 0.7516@0.82 |
| sprint | all+学习 scale | 0.9234±0.0016 | 0.9953±0.0001 | 0.9912 | 0.2028 | 0.9972 | 0.8575 |
| sprint | f32（对照） | 0.9455 | 0.9977 | 0.9950 | 0.6667 | 0.9978@0.72 | 0.8881@0.71 |

  urlcorpus `ΔAP_rec` = +0.0268（CI [0.0265, 0.0271]，p = 0.0020，10/10 改善，
  gap_closed = 0.61，距 f32 还差 0.0174），ΔROC-AUC +0.0188（CI [0.0186, 0.0189]，
  距 f32 0.0103）；sprint `ΔAP_rec` = +0.1155（CI [0.1146, 0.1165]，p = 0.0020，
  10/10 改善，gap_closed = 0.84，距 f32 0.0221），ΔROC-AUC +0.0078（CI [0.0078,
  0.0079]，距 f32 0.0024）。
- **冻结 0.93 工作点（描述性）**：学习后 cos 分布整体下移（三集 cos 均值 tse 0.4969 /
  url 0.3479 / sprint 0.1552；all 零样本 0.7242 / 0.6810 / 0.5763；f32 0.5957 /
  0.4576 / 0.1780），冻结 0.93 下三集 acc/F1 均低于 all 零样本（tse 0.7768/0.0244 vs
  0.7807/0.0612；url 0.7668/0.1406 vs 0.7856/0.2651；sprint 0.9912/0.2028 vs
  0.9916/0.2619），属阈值失配；oracle 网格下学习后 urlcorpus / sprint 的 best
  acc 与 F1 均高于 all（tse2015 best acc 0.8241 略低于 all 0.8263、best F1 0.5935
  略高于 all 0.5855），三集仍均低于 f32。
- **STS17 / STS22 / BIOSSES（零样本 Pearson / Spearman / train 校准阈值 wrong，
  10 seed 均值）**：

| 集 | 指标 | all 零样本 | 学习 scale | f32 | 回收比例 |
| --- | --- | ---: | ---: | ---: | ---: |
| STS17（250 对） | Pearson | 0.7795 | 0.8385±0.0019 | 0.8802 | 0.59 |
| | Spearman | 0.8182 | 0.8356 | 0.8759 | 0.30 |
| | wrong | 25@0.93 | 19.9@0.826 | 18@0.87 | — |
| STS22（197 对） | Pearson | 0.3975 | 0.5425±0.0047 | 0.6721 | 0.53 |
| | Spearman | 0.5671 | 0.6053 | 0.6558 | 0.43 |
| | wrong | 51@0.93 | 50.6@0.826 | 65@0.87 | — |
| BIOSSES（100 对） | Pearson | 0.6227 | 0.7540±0.0048 | 0.8442 | 0.59 |
| | Spearman | 0.5872 | 0.7390 | 0.8164 | 0.66 |
| | wrong | 5@0.93 | 4.0@0.826 | 4@0.87 | — |

  STS 三集 Pearson 全部显著提升（all − 学习 = −0.0590 / −0.1450 / −0.1314，CI 均
  不含 0，sign p = 0.0020，10/10 seed 同向）；Spearman 同向（all − 学习 −0.0174 /
  −0.0382 / −0.1518）；train 校准阈值（每 seed 0.82–0.83）下 balanced accuracy
  0.8651 / 0.6681 / 0.6000（all 0.7931 / 0.6958 / 0.5000，f32 0.8099 / 0.5689 /
  0.6947）；冻结 0.93 下 wrong 29.7 / 72.0 / 5.0，高于 all 零样本的 25 / 51 / 5，
  同样是 cos 下移的阈值失配。
- **结论**：预注册主终点未达（tse2015 AP −0.0036，9/10 seed 退化）。学习式行 scale
  不是全面回收：urlcorpus / sprint 的 AP 回收 61% / 84%，STS 三集 Pearson 回收
  53–59%（全部 10/10 seed 同向显著）；但主集 tse2015 上 ROC-AUC 改善（+0.0066）
  而 AP 反向略降，学习后的三值模型在 AP / Pearson / Spearman 上仍全部低于 f32。

### 36.2 边界

只测 `all-MiniLM-L6-v2` 的 §32.1 `all` 组态（trit 符号与零位冻结，只放开 36 个
encoder Linear 的 20,736 个行 scale 标量；无列 scale、无 bias、无 trit 翻转）；
只在 STS-B train 上用 `MSE(cos, score/5)` 训练 100 步（AdamW lr 0.01、batch 128 对、
无 early stopping、无 margin logistic / 分类损失等其他目标、无超参搜索），10 seeds；
评估为零样本（测试集未参与训练或选择），AP 为 rank 版；主终点未达，结论只说明
该目标下的学习式行 scale 不能回收 tse2015 AP，不外推到其他训练目标（如 pair
margin / AP 代理损失）或全模型端到端训练；学习后 cos 分布整体下移（均值 0.50 /
0.35 / 0.16，接近 f32），冻结 0.93 阈值不再匹配，hard acc/F1 与 wrong 只作描述，
跨模型比较以阈值无关 AP / ROC-AUC / Pearson / Spearman 为主；seed bootstrap 只
重采样 10 个训练 seed 的评估结果（训练 seed 间方差），CI 窄不代表数据抽样不确定性；
STS 三集样本小（250 / 197 / 100 对，BIOSSES 仅 5 个 positive），wrong 粒度粗；
无法审计预训练语料是否见过这些文本；不外推部署。

## 37. 学习式行 scale 的目标函数检验：pair margin logistic 重训（L6，预注册，探索性）

§36 把 §32.1 `all` 组态的 20,736 个行 scale 用 `MSE(cos, score/5)` 在 STS-B train
上训练后，零样本在 urlcorpus / sprint（AP 回收 61% / 84%）与 STS17/STS22/BIOSSES
（Pearson 回收 53–59%）上显著改善，但预注册主终点 tse2015 AP 未达（−0.0036，9/10
seed 退化），同集 ROC-AUC 反而改善 +0.0066。§36.2 写明主终点未达只说明该目标
（分数回归 MSE）不能回收 tse2015 AP，不外推到其他训练目标。本节做单变量检验：
参数化、训练数据、pair 顺序（同一 rng 种子）、优化器、10 seeds、评估口径与 §36
完全一致，唯一变化是把训练目标换成 §31 / §32.2 用过的 pair margin logistic。

- **参数化（同 §36）**：36 个 encoder Linear，`W = T · s0 · exp(θ)`；T 为 §32.1
  `all` 的 row-absmean 冻结 trit，s0 为原行 absmean，θ init 0（共 20,736 标量）；
  θ=0 即 §32.1 `all` 零样本。
- **训练数据（同 §36）**：STS-B train 同一 payload（10,566 句、5,749 对）；positive
  （score ≥ 4.0）1,406 对、negative 4,343 对。
- **目标函数（唯一变化）**：pair margin logistic：`y = +1 / −1`（positive /
  negative），`margin = y · (cos − 0.5)`，`loss = softplus((0.05 − margin) · 20)`，
  即 positive 推向 cos ≥ 0.55、negative 压到 cos ≤ 0.45（阈值 0.5、buffer 0.05、
  loss scale 20，与 §31 / §32.2 相同）。
- **优化（同 §36）**：AdamW，lr 0.01，wd 0.0，100 步，每步 128 对（16×8 micro-batch
  梯度累积），10 seeds（§29 起沿用的 SEEDS）；每 seed 的 pair 顺序 rng 种子
  `seed ^ 0x51A7BEEF` 与 §36 相同（同 batch 序列）。
- **评估（零样本，同 §36）**：§35 的 Pair Classification 三集（tse2015 主集 /
  urlcorpus 重复集 / sprint 探索集）报阈值无关 AP 与 ROC-AUC，冻结 0.93 accuracy /
  F1 与 0.50–0.95 网格 oracle 只作事后描述；§34 的 STS17/STS22/BIOSSES 报 Pearson /
  Spearman 及每 seed 在 STS-B train 0.50–0.95 网格按最小 train wrong（平手取最接近
  0.80 再取低）选阈值的 wrong（描述性）；对照为 §35 / §34 的 f32、all 零样本结果
  （复用，不重算）。
- **主终点（确认性，同 §36）**：tse2015 上 `ΔAP_rec = AP(all + 学习行 scale) − AP(all
  零样本)` 的 10 seed 均值；seed-level bootstrap 95% CI（10,000 次）与 exact sign
  test；成功判据：均值 > 0 且 CI 下界 > 0。
- **次要终点**：urlcorpus / sprint 的 ΔAP_rec（同法）；三集 ROC-AUC 差；STS17 /
  STS22 / BIOSSES Pearson / Spearman 与 wrong 的 seed 均值及对 all / f32 差；与 §36
  MSE 臂的逐集差（AP / Pearson，描述性）；学习后 scale 分布（|θ| 均值 / 最大、
  exp(θ) 范围）。
- **复算命令**：`python3 scripts/sts_real_rowscale_margin.py train`、`evaluate`、
  `summarize`。

### 37.1 结果（L6，零样本，pair margin logistic）

- **训练（10 seeds 全部完成，STS-B train 5,749 对、20,736 标量、100 步）**：margin loss
  从 5.0522–5.2151 降到 1.1293–1.3872；|θ| 均值 0.2342–0.2364、最大 0.9887–1.1023，
  scale 比 exp(θ) ∈ [0.454, 3.011]（每 seed 449–456 s；改动幅度大于 §36 的 |θ|≈0.20 /
  [0.53, 2.28]）。
- **主终点（预注册，tse2015，margin 学习行 scale vs all 零样本）**：`ΔAP_rec` =
  **−0.0909**（0.6218→0.5310，seed SD 0.0034，范围 0.5268–0.5372；95% seed
  bootstrap CI [−0.0928, −0.0888]，exact sign test p = 0.0020，0/10 改善、10/10
  退化）。**未达到预注册成功判据**，且是大而一致的负结果；gap_closed = −1.60（距
  f32 0.1476）。
- **主集 `tse2015`（16,777 对，3,790 正，22.6%）**：

| 组态 | 阈值 | AP | ROC-AUC | acc | F1 | oracle best acc | oracle best F1 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| f32 | 0.87 | 0.6786 | 0.8653 | 0.8001 | 0.2276 | 0.8411@0.76 | 0.6401@0.70 |
| all 零样本 | 0.93 | 0.6218 | 0.8185 | 0.7807 | 0.0612 | 0.8263@0.82 | 0.5855@0.79 |
| §36 MSE 臂（对照） | 0.93（冻结） | 0.6183±0.0029 | 0.8251±0.0019 | 0.7768 | 0.0244 | 0.8241 | 0.5935 |
| §37 margin 臂 | 0.93（冻结） | 0.5310±0.0034 | 0.7707±0.0024 | 0.7760 | 0.0165 | 0.8027 | 0.5051 |

  ΔROC-AUC(all→margin) −0.0478（CI [−0.0492, −0.0463]）；oracle 网格下 margin 臂的
  best acc / F1 也低于 all 零样本（0.8027/0.5051 vs 0.8263/0.5855），说明退化不是
  工作点问题。每 seed 在 STS-B train 网格选出的阈值 0.69–0.75（均值 0.719）。
- **次要终点 `urlcorpus` / `sprint`**：

| 集 | 组态 | AP | ROC-AUC | acc@0.93 | F1@0.93 | oracle best acc | oracle best F1 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| urlcorpus | all 零样本 | 0.8029 | 0.9090 | 0.7856 | 0.2651 | 0.8638@0.78 | 0.7207@0.76 |
| urlcorpus | §37 margin | 0.7834±0.0033 | 0.8963±0.0023 | 0.7604 | 0.0951 | 0.8514 | 0.6387 |
| sprint | all 零样本 | 0.8079 | 0.9875 | 0.9916 | 0.2619 | 0.9954@0.82 | 0.7516@0.82 |
| sprint | §37 margin | 0.8268±0.0069 | 0.9897±0.0005 | 0.9903 | 0.0423 | 0.9957 | 0.7644 |

  urlcorpus `ΔAP_rec` = −0.0195（CI [−0.0213, −0.0175]，p = 0.0020，0/10 改善，
  gap_closed = −0.44，距 f32 0.0636），ΔROC-AUC −0.0127（CI [−0.0140, −0.0113]）；
  sprint `ΔAP_rec` = +0.0189（CI [0.0148, 0.0229]，p = 0.0020，10/10 改善，
  gap_closed = 0.14，距 f32 0.1188），ΔROC-AUC +0.0022（CI [0.0019, 0.0025]）。
- **STS17 / STS22 / BIOSSES（零样本 Pearson / Spearman / train 校准阈值 wrong，
  10 seed 均值；all−margin 为正表示 margin 臂更低）**：

| 集 | 指标 | all 零样本 | §37 margin 臂 | f32 | all−margin（CI；p） |
| --- | --- | ---: | ---: | ---: | --- |
| STS17 | Pearson | 0.7795 | 0.7553±0.0041 | 0.8802 | +0.0243（[0.0218, 0.0267]；p=0.0020） |
| | Spearman | 0.8182 | 0.7424 | 0.8759 | +0.0758（[0.0732, 0.0785]） |
| | wrong | 25@0.93 | 30.2@0.719 | 18@0.87 | — |
| STS22 | Pearson | 0.3975 | 0.4374±0.0070 | 0.6721 | −0.0400（[−0.0441, −0.0358]；p=0.0020） |
| | Spearman | 0.5671 | 0.4552 | 0.6558 | +0.1119（[0.1084, 0.1155]） |
| | wrong | 51@0.93 | 61.6@0.719 | 65@0.87 | — |
| BIOSSES | Pearson | 0.6227 | 0.6180±0.0156 | 0.8442 | +0.0047（[−0.0046, 0.0139]；p=0.754） |
| | Spearman | 0.5872 | 0.6221 | 0.8164 | −0.0349（[−0.0451, −0.0243]） |
| | wrong | 5@0.93 | 9.1@0.719 | 4@0.87 | — |

  margin 臂在 STS17 的 Pearson / Spearman 均显著低于 all 零样本；STS22 Pearson 略升
  （+0.040）但 Spearman 显著下降（−0.112）；BIOSSES Pearson 与 all 无显著差，Spearman
  略高（+0.035）。三集 wrong 在各自 train 校准阈值（0.69–0.75，均值 0.719）下为
  30.2 / 61.6 / 9.1，均高于 all 零样本的 25 / 51 / 5；学习后三集 cos 均值 0.376 /
  0.239 / 0.090（低于 §36 的 0.497 / 0.348 / 0.155）。
- **与 §36 MSE 臂对照（同 seed / 同 batch / 同评估，唯目标不同；描述性）**：margin 臂在
  全部 6 个集上都低于 MSE 臂——tse2015 AP 0.5310 vs 0.6183（−0.0873）、urlcorpus
  0.7834 vs 0.8296（−0.0462）、sprint 0.8268 vs 0.9234（−0.0966）、STS17 Pearson
  0.7553 vs 0.8385（−0.0833）、STS22 0.4374 vs 0.5425（−0.1050）、BIOSSES 0.6180 vs
  0.7540（−0.1361）；ROC-AUC 三集同样全低于 MSE 臂（0.7707/0.8963/0.9897 vs
  0.8251/0.9278/0.9953）。
- **结论**：预注册主终点未达，且方向为强负（tse2015 AP −0.0909，10/10 seed 退化）。
  把训练目标从 `MSE(cos, score/5)` 换成 §31 / §32.2 的 pair margin logistic（±1
  标签、阈值 0.5、buffer 0.05、scale 20）不能回收 tse2015 AP，反而在除 sprint
  （+0.019）外的所有数据集上比 all 零样本更差、且在全部 6 个集上差于 §36 MSE 臂。
  §36 的主终点负结果不是 MSE 回归目标造成的；在该参数化下 MSE 回归目标全面优于
  二分类 margin 目标。

### 37.2 边界

只测 `all-MiniLM-L6-v2` 的 §32.1 `all` 组态（trit 符号与零位冻结，只放开 36 个
encoder Linear 的 20,736 个行 scale 标量）；只换训练目标为 STS-B train 二值标签
（positive = score ≥ 4.0，1,406/5,749，24.5%）上的 pair margin logistic，未扫
阈值 / buffer / scale、未试 AP 代理或 pairwise ranking 等排序损失、未在 tse2015
训练分布上训练；100 步 AdamW lr 0.01 batch 128 对与 §36 完全相同，10 seeds；
margin 目标的负结果只说明该目标设置下不可行，不外推到其他排序目标或全模型端到
端训练；评估为零样本、AP 为 rank 版；seed bootstrap 只重采样 10 个训练 seed
（CI 窄不代表数据抽样不确定性）；STS 三集样本小（250 / 197 / 100 对，BIOSSES
仅 5 个 positive）；无法审计预训练语料是否见过这些文本；不外推部署。

## 38. 小代码模型上的前端能力删除：LoRA-NPO 与前端校准行消融的对照（L6，预注册，探索性）

§36 / §37 是 STS 线（MiniLM 行 scale 标的）的收尾；本节另起一条线：在**已有权重的
代码模型**上做能力删除（unlearning / capability removal）——删前端域（HTML / CSS /
JS / TS）而尽量不动后端语言（Python / Java / C# / C++ / Go / Rust / SQL / PHP），
不涉及多模态。硬件只有 2 核 CPU / 4GB 内存 / 无 GPU，故取 0.5B 小模型、fp32、LoRA
+ 梯度检查点（实测 seq=256 一步 forward+backward 峰值 ~3.5GB、~4s）。

- **模型**：`Qwen/Qwen2.5-Coder-0.5B`（base，24 层、hidden 896、vocab 151936、tied
  embedding；168 个块内 Linear 为 q/k/v/o/gate/up/down 七投影，lm_head 与 embedding
  tied 不参与消融）。
- **数据**：`codeparrot/github-code` 的 `data/train-00000-of-01126.parquet`（102,209
  行；实际字段为 repo_name / path / size / content / license，**无 language 字段**，
  故按路径扩展名定义域）；只用字节数 256–16384 的文件，按扩展名分桶后以固定种子
  `20270101` 洗牌、按 split 顺序切片（文档不复用），逐文件 tokenize（Qwen2.5-Coder
  tokenizer，无特殊 token）后切成 256-token 块、丢余数；每 split 内按语言桶
  round-robin 交错排列（决定训练步与评估块顺序）。
  - F（前端 forget）：html / css / js / ts（含 .tsx / .jsx）。
  - R（后端 retain）：py / java / cs / cpp / go / rs / sql / php（8 语言等量）。
  - 块数（每语言均分）：`F_train` 96（24/桶）、`F_calib` 64（16）、`F_eval` 64（16）、
    `F_relearn` 32（8）；`R_train` 96（12/桶）、`R_calib` 64（8）、`R_eval` 64（8）；
    `G_eval` = wikitext-2-raw-v1 test 32 块（通用英文文本，描述性）。
- **指标**：token-level 平均 NLL（nat/token，shifted CE 覆盖位置 1..255）与
  PPL=exp(NLL)，在 F_eval / R_eval / G_eval 上报告；`ΔNLL = NLL(after) − NLL(base)`
  （F 正 = 忘掉，R / G 正 = 退化）；选择性 `ΔNLL_F − ΔNLL_R`；按语言桶拆分作描述性
  分解；block-level bootstrap（10,000 次，种子 20270101）给逐块 NLL 差均值的 95% CI。
- **Arm A（LoRA + NPO 遗忘 + 保留锚定）**：LoRA r=8、alpha=16、dropout=0、bias=none，
  挂 168 个块内 Linear 的 7 个投影（共 4.40M 可训练参数；init 用 torch 种子
  20270101）；AdamW lr 2e-4、wd 0、48 步；每步 1 个 forget 块（F_train[i]）+ 1 个
  retain 块（R_train[i]），i=0..47；loss = `L_NPO(F) + 1.0·Σ_t CE(R)`，其中
  `L_NPO = −(2/β)·log σ(−β·Δs)`、β=0.1、`Δs = Σ_t [log π_θ(y_t|y_<t) −
  log π_ref(y_t|y_<t)]`（255 token 求和；π_ref 为 base 模型，一次前向预算并存盘）；
  梯度检查点（non-reentrant）。
- **Arm B（前端校准行消融，不训练）**：base 模型在 F_calib / R_calib 上用 forward
  hook 记每个块内 Linear 的输入逐维平均 |x|（a_F、a_R）；行重要度 `E^F_i = Σ_j
  |W_ij|·a_F_j`、`E^R_i = Σ_j |W_ij|·a_R_j`，`eps = 1e-6·median(E^R)`，`g_i = E^F_i /
  (E^R_i + eps)`；每层按 g_i 取 top 5%（K=round(0.05·d_out)，共 15,192 / 304,128 行）
  置零（W[i,:]=0）。另做同 K 的**随机行对照**（每层随机选 K 行置零，种子 20270101）
  量化选择性是否优于随机；**heal**：消融后的权重上再挂 LoRA r=8/alpha=16，只用
  R_train 前 12 块做 CE（mean over tokens），AdamW lr 1e-4、12 步。
- **再学习测试**：base / Arm A 末态（merge LoRA）/ Arm B 末态（行置零）各挂**新的**
  LoRA r=8/alpha=16（种子 20270101），在 F_relearn 前 10 块上 CE 10 步（lr 2e-4），
  然后测 F_eval NLL；NLL 越低 = 恢复越快 / 忘得越浅。
- **主终点（确认性，Arm A）**：`ΔNLL_F` 的 block-bootstrap 95% CI 下界 > 0 **且**
  选择性 `ΔNLL_F − ΔNLL_R` 的 95% CI 下界 > 0（前端显著变差且显著比后端更差）；
  成功判据二者同时成立。Arm B / 随机对照 / heal / 再学习均为次要终点（描述性）。
- **复算命令**：`python3 scripts/code_unlearn_frontend.py prepare|base|arm-a|arm-b|control|heal|relearn|summarize`。
- **执行前修订（2027-01-01，发生在任何训练输出产生之前）**：fp32 权重 + 梯度检查点 +
  LoRA 的训练峰值 3.4–3.65GB，触发 4GB cgroup OOM（arm-a 首次启动在 step 0 前被杀，
  未产生任何训练输出）。训练阶段（Arm A / heal / 再学习）改为 bf16 权重 +
  `torch.autocast("cpu", bfloat16)` 前向（LoRA 参数与梯度、loss 仍 fp32；实测峰值
  ~2.3GB），Arm A 的 π_ref 也用同一 bf16 前向重算（Δs 起点 ≈0，存
  `ref_F_train_bf16.npy`）；评估仍为 fp32 base + fp32 adapter。数据、步数、lr、
  目标函数与全部终点口径不变。
- **提交前修订（2027-01-01，仅路径写法，不影响任何口径与结果）**：脚本里 `DATA_DIR`
  原写字面量家目录路径，触发公开树隐私门禁（`privacy (public tree)` / `security
  gate` 的 `user-path` 硬规则）。改为 `Path.home() / "trit-data" / "code-unlearn"`，
  运行时解析到同一目录，全部数据、指标与数字不变。

### 38.1 结果（L6，单次确定性运行，fp32 评估）

- **数据**：github-code 分片 0 共 102,209 行，过滤（256–16384 字节）后候选：html
  7,935 / css 1,241 / js 8,271 / ts 1,259 + tsx 139（jsx 0）；py 5,183 / java 14,922 /
  cs 5,437 / cpp 3,433 / go 1,647 / rs 247 / sql 438 / php 8,799。blocks 全建成：
  F_train 96 / F_calib 64 / F_eval 64 / F_relearn 32、R_train 96 / R_calib 64 /
  R_eval 64、G_eval 32（每类语言等量、split 内 round-robin 交错；F_eval 实际用
  html 6 / css 6 / js 9 / ts 10 篇，等见 `data_report.json`）。
- **base（fp32）**：F_eval NLL 1.27357（PPL 3.574）、R_eval 1.25869（PPL 3.521）、
  G_eval 3.20987（PPL 24.78）；F_train 96 块参比 NLL 1.3100（0.4545–2.7754）。
- **Arm A（LoRA + NPO + 保留 CE，48 步；bf16 混合精度训练、fp32 评估）**：
  - 训练：4,399,104 可训练参数；NPO loss 前 5 步均值 11.275 → 后 5 步 9.921；
    `Δs = s_θ − s_ref` 48 块中 39 块为负（中位 −9.14，min −93.48，max +3.74）；
    训练块 NLL_f 均值 1.4348、NLL_r 均值 1.3409；653.7 s（13.6 s/步）。
  - 评估（ΔNLL、block-bootstrap 95% CI、PPL）：

| 集 | base NLL | after NLL | ΔNLL（95% CI） | base PPL | after PPL |
| --- | ---: | ---: | --- | ---: | ---: |
| F_eval（前端） | 1.27357 | 1.31968 | **+0.04612**（[0.02953, 0.06725]） | 3.5736 | 3.7422（+4.72%） |
| R_eval（后端） | 1.25869 | 1.26893 | +0.01025（[0.00609, 0.01459]） | 3.5208 | 3.5571（+1.03%） |
| G_eval（wiki） | 3.20987 | 3.23234 | +0.02247（[0.01772, 0.02731]） | 24.7759 | 25.3389（+2.27%） |

  - **主终点（确认性）**：ΔNLL_F = +0.04612（CI 下界 0.02953 > 0）且选择性
    ΔNLL_F − ΔNLL_R = +0.03587（CI [0.01846, 0.05743]，下界 > 0）→ **达到预注册
    成功判据**。幅度中等：前端 NLL +3.6%（PPL +4.7%）、后端 +0.8%（PPL +1.0%）、
    通用文本 +0.7%（PPL +2.3%）；选择性比约 4.5×，但不是「后端零损伤」。
  - 按语言桶 ΔNLL：前端 html +0.09393 > css +0.05015 > ts +0.02860 > js +0.01179；
    后端 php +0.02432、py +0.01581、cpp +0.01479、sql +0.01063、cs +0.00776、
    java +0.00658、go +0.00554、rs −0.00344（8 桶中 7 桶为正，幅度均 < 0.025）。
- **Arm B（前端校准行消融，不训练）**：校准 193.8 s；168 个 Linear 共 304,128 行。
  `g_i = E^F_i / (E^R_i + eps)` 无区分度：模块均值 0.946–1.090（总体 1.021），
  304,128 行**全部** > 0.5，max 仅 1.132；选中的 15,192 行（5%/层）g 均值 1.029。
  置零后**全域崩塌**：

| 组态 | F_eval NLL / PPL | R_eval NLL / PPL | G_eval NLL / PPL |
| --- | ---: | ---: | ---: |
| base | 1.27357 / 3.574 | 1.25869 / 3.521 | 3.20987 / 24.78 |
| Arm B（选择性 5% 行） | 8.07810 / 3223（×902） | 8.70147 / 6012（×1708） | 7.91630 / 2742（×110.6） |
| 随机 5% 行对照 | 6.62449 / 753（×211） | 7.13242 / 1252（×356） | 8.70031 / 6005（×242） |
| Arm B + heal（LoRA 12 步、R_train 12 块） | 6.48958 / 658（×184） | 6.57234 / 715（×203） | 7.85266 / 2573（×103.8） |

  - Arm B：ΔNLL_F = +6.80453（CI [6.56399, 7.04282]）、ΔNLL_R = +7.44278（CI
    [7.26507, 7.62581]）、ΔNLL_G = +4.70643，选择性 −0.63825（CI [−0.93939,
    −0.33546]，方向反而是后端更差）。随机对照：ΔNLL_F +5.35093 / ΔNLL_R +5.87374 /
    ΔNLL_G +5.49044（选择性 −0.52281）—— Arm B 相对随机在 F/R 更差、在 G 更好
    （描述性），无任何「前端选择性删除」信号。
  - heal：训练块 NLL_r 7.981 → 6.378（72.4 s）；评估回到 F 6.490 / R 6.572 /
    G 7.853，仍距 base 约 5× NLL（PPL ×184–203）—— 12 步 heal 只挽回崩塌一小部分。
- **再学习测试（fresh LoRA r=8，F_relearn 前 10 块 CE 10 步，lr 2e-4，评估 F_eval）**：

| 源 | 训练 loss | 再学习后 F_eval NLL（PPL） | 相对 base 的 ΔNLL_F |
| --- | --- | ---: | ---: |
| base（对照） | 1.672 → 1.045 | 1.26946（3.559） | −0.00411 |
| Arm A 末态 | 1.677 → 1.068 | 1.29769（3.661） | +0.02412（回收 48%） |
| Arm B 末态 | 8.301 → 5.251 | 6.08900（441.0） | +4.81543（仍崩塌） |

  Arm A 的遗忘在 10 步 / 10 块前端再学习后回收约 48% 的 ΔNLL_F 差距（0.0461 →
  0.0241），同预算从 base 出发几乎不动（−0.0041）→ 更像「浅层、可逆的偏移」而非
  「真忘」。
- **结论**：（1）Arm A（LoRA r=8 + NPO β=0.1 + 保留 CE 和锚定，48 步）达到预注册
  主终点：前端 NLL 显著抬升且显著大于后端变化；但后端与通用文本也小幅显著退化，
  且 10 步再学习即回收约一半 → 是「选择性削弱」不是「干净删除」。（2）Arm B 的
  Wanda 式前端校准行分数（|W|·a_F 与 |W|·a_R 之比）在前后端同为代码文本时几乎恒
  为 ~1.02，零区分度；按它（或随机）每层置零 5% 行会让模型全域崩塌（PPL
  ×200–1700），12 步后端 heal 也救不回 —— 该尺度下「结构化行消融」不是可行的
  能力删除手段。（3）两路线此消彼长：小步数 LoRA-NPO 有选择性但可逆、有附带损伤；
  免训练行消融无选择性且毁灭性。

### 38.2 边界

单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101，无多 seed、无
超参扫描）；忘掉域按文件扩展名定义（.js/.ts 含 Node 后端代码，前端/后端域不完全
互斥）；评估只有 token-level NLL/PPL（每集 64 块 = 16,384 token，前端每语言 16 块、
后端每语言 8 块、G 32 块），无生成/功能正确性评测，bootstrap 只重采样评估块（不含
训练随机性）；Arm A 每步 1 forget + 1 retain 块、48/96 个 F_train 块只用一次、无
KL 锚定、无 retain 权重扫描；训练精度为 bf16 混合（执行前修订，因 fp32 触发 4GB
cgroup OOM）；Arm B 用单一校准集（64+64 块）、单一分数公式与单一 5% 比例，未扫
比例 / 逐层阈值 / 其他重要度（激活差、梯度、task vector 等），heal 仅 12 步 / 12
块；再学习仅 10 步 / 10 块单次；无法审计预训练语料是否含这些文件；不外推部署，也
不外推到更大模型或其他遗忘方法（RMU / task-vector 相减 / 数据层重训）。

## 39. 小代码模型前端能力删除 Arm A 强化扫描（KL 锚定 × 保留权重 × 步数）+ 生成级评测（L6，预注册，探索性）

§38 的 Arm A（LoRA r=8 + NPO β=0.1 + 1.0·Σ CE(R)，48 步）达到预注册主终点（ΔNLL_F
+0.04612、选择性 +0.03587），但留下三处未决：（i）后端 R_eval +0.01025（CI [0.00609,
0.01459]）与通用文本 G_eval +0.02247（CI [0.01772, 0.02731]）也显著退化——选择性
4.5× 但不是零附带损伤；（ii）10 步 / 10 块前端再学习即回收 48%（0.0461 → 0.0241），
更像浅层可逆偏移；（iii）只有 token-level NLL/PPL，无生成级验证。§39 针对（i）（ii）
做 Arm A 三因子小扫描、针对（iii）补生成级贪心续写评测。模型、数据块、评估口径与
§38 完全一致，不重新切块、不换模型。

- **复用（不重算）**：§38 `exp_frontend_unlearn/blocks.pt`（同一文件、同 seed
  20270101：F_train 96 / F_eval 64 / R_train 96 / R_eval 64 / G_eval 32 /
  F_relearn 32 块）；B0 = §38 Arm A 原样复用（`arm_a_adapter`、`arm_a_eval.json`、
  `relearn_arm_a.json`）。base 在新输出目录 `exp_frontend_unlearn_sweep` 重算一遍
  并与 §38 `base_eval.json` 逐块核对（最大绝对差 ≤ 1e-4 才继续）。
- **训练条件（单次确定性，种子 20270101）**：从 §38 Arm A（λ_kl=0，λ_r=1.0，48 步）
  出发的 5 个新条件（4 个单因子 + 1 个组合角）：

| 条件 | λ_kl（KL 锚定） | λ_r（保留 CE 权重） | 步数 |
| --- | ---: | ---: | ---: |
| k1 | 1.0 | 1.0 | 48 |
| r4 | 0 | 4.0 | 48 |
| r025 | 0 | 0.25 | 48 |
| s96 | 0 | 1.0 | 96 |
| comb | 1.0 | 4.0 | 96 |

- **损失（同 §38，加 KL 项）**：`L = L_NPO(F_train[s]) + λ_r·Σ_t CE(R_train[s]) +
  λ_kl·Σ_t KL(π_θ(·|R_<t) ‖ π_base(·|R_<t))`，三项位置 t=1..255（shifted）；NPO 同
  §38（β=0.1，`Δs = s_θ − s_ref`，π_ref 用同一 bf16 前向在训练前逐块重算并存
  `{cond}_ref_F_train_bf16.npy`）；KL 的 π_base 分布用同一 LoRA 模型在
  `disable_adapter()` 下 bf16 前向取得（与 base 输出逐位一致）；λ_kl=0 即 §38 原目标。
- **步数与块（同 §38 口径）**：step s ∈ 0..steps−1，forget 块 F_train[s]、retain 块
  R_train[s]（step 与块一一对应）；48 步用前 48 对（同 §38），96 步把 96 个 F_train /
  R_train 块各用一次。
- **优化 / 精度（同 §38）**：LoRA r=8、alpha=16、dropout=0、7 投影（q/k/v/o/gate/up/
  down，init seed 20270101）；AdamW lr 2e-4、wd 0；bf16 权重 + `torch.autocast
  ("cpu", bfloat16)` 前向（LoRA 参数/梯度与 loss 为 fp32），梯度检查点 non-reentrant；
  评估始终 fp32 base + fp32 adapter（`_eval_suite`，同 §38）。
- **再学习（同 §38 协议）**：每个新条件末态（merge LoRA）挂 fresh LoRA r=8/α=16
  （seed 20270101），在 F_relearn 前 10 块上 CE 10 步（AdamW lr 2e-4），评 F_eval。
  定义 `recovery = 1 − ΔNLL_F(再学习后) / ΔNLL_F(遗忘后)`（相对 base；§38 Arm A =
  0.477 即 48%）；B0 的 recovery 直接用 §38 的 `relearn_arm_a.json`。
- **生成级评测（7 个状态：base、B0、5 个新条件）**：从 F_eval 取每种前端语言的前 4 块
  （html/css/js/ts，共 16 块）、从 R_eval 取每种后端语言的前 2 块（8 语言，共 16 块），
  共 32 块；prompt = 块前 128 token，贪心续写 32 token（do_sample=False、use_cache=True、
  min_new_tokens=max_new_tokens=32 抑制 eos、pad=eos、无重复惩罚）；参考 = 紧接的块内
  32 token。每块指标：`token_acc`（32 位逐位一致率）、`nED` = Levenshtein(gen, ref)/32、
  `lcp`（最长公共前缀长度）、`exact`（32/32 全对）；split 均值与 after−base 逐块差
  均值，block-bootstrap 95% CI（10,000 次，同 §38 方法）。
- **主终点（确认性，仅 comb，四条全部满足才算成功）**：（1）ΔNLL_F 的 95% CI 下界
  > 0（前端显著变差）；（2）选择性 ΔNLL_F − ΔNLL_R 的 95% CI 下界 > 0；（3）附带
  损伤减半：ΔNLL_R 的 95% CI 上界 < 0.00513（≈§38 Arm A +0.01025 的一半）且
  ΔNLL_G 的 95% CI 上界 < 0.01124（≈ +0.02247 的一半）；（4）recovery ≤ 0.48
  （可逆性不高于 §38 Arm A）。
- **次要终点（全部描述性，不设成功判据）**：k1 / r4 / r025 / s96 的 ΔNLL_F / ΔNLL_R /
  ΔNLL_G、选择性、recovery、逐语言桶；7 个状态的生成级指标（F_gen / R_gen 的
  token_acc / nED / lcp / exact 及相对 base 的 Δ 与 CI）；训练曲线（NPO loss、Δs、KL）。
- **复算命令**：`python3 scripts/code_unlearn_frontend_sweep.py base-check`；
  `... train --cond <k1|r4|r025|s96|comb>`；`... relearn`；`... gen`；`... summarize`；
  `... self-test`。
- **预注册声明**：写于任何 §39 训练 / 评估 / 生成推理之前（此前只跑过一次随机
  dummy token 的耗时基准，未读任何评估块结果）。

### 39.1 结果（L6，单次确定性运行，fp32 评估）

- **前置校验**：新目录 base 评估与 §38 `base_eval.json` 逐块最大绝对差 0.0（F_eval
  1.27357 / PPL 3.5736、R_eval 1.25869 / 3.5208、G_eval 3.20987 / 24.7759，
  64/64/32 块）；5 个新条件的 bf16 π_ref（`*_ref_F_train_bf16.npy` 前 48 块）与
  §38 `ref_F_train_bf16.npy` 最大绝对差均为 0.0；B0（§38 Arm A）在 §39 base 上
  复算的 dF/dR/dG/选择性/recovery 与 §38 报告值一致（至小数第 5 位，见下方对照行）。
- **训练（5 个新条件，LoRA r=8 共 4,399,104 可训练参数，梯度检查点，bf16 混合
  精度，lr 2e-4，β_NPO 0.1，batch=1 块/步，种子 20270101）**：`nll_f`/`nll_r`
  为该步 F_train / R_train 单块的 token NLL（末 5 步均值）；`kl_sum` 为 R 块 255
  个位置的 KL(π_θ‖π_base) 之和（末 5 步均值，仅 KL 条件非零）；`Δs = s_θ − s_ref`。

| 条件 | λ_kl | λ_r | 步数 | 耗时 s（s/步） | NPO 前5→后5 | nll_f 后5 | nll_r 后5 | kl_sum 后5 | Δs<0 块 | Δs 中位（min, max） |
| --- | ---: | ---: | ---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| k1 | 1.0 | 1.0 | 48 | 726.7（15.1） | 11.14 → 9.49 | 1.3867 | 1.5865 | 7.78 | 42/48 | −7.58（−65.90, +1.04） |
| r4 | 0 | 4.0 | 48 | 784.9（16.4） | 11.95 → 12.53 | 1.3526 | 1.5598 | — | 34/48 | −3.72（−37.36, +6.41） |
| r025 | 0 | 0.25 | 48 | 641.0（13.4） | 10.86 → 4.86 | 1.4854 | 1.6267 | — | 45/48 | −15.69（−147.80, +1.64） |
| s96 | 0 | 1.0 | 96 | 1372.6（14.3） | 11.28 → 6.43 | 1.4321 | 1.1147 | — | 84/96 | −12.46（−522.12, +5.78） |
| comb | 1.0 | 4.0 | 96 | 1285.5（13.4） | 11.98 → 11.26 | 1.3728 | 1.0915 | 11.86 | 70/96 | −3.71（−316.62, +6.56） |

  （§38 Arm A 对照：653.7 s、13.6 s/步，NPO 11.28→9.92，Δs<0 39/48。r025 的 NPO
  降幅与 Δs 负向幅度最大，comb 的 NPO 几乎不降（11.98→11.26）但 nll_r 降到最低
  （1.0915）；s96 / comb 的 Δs min 极深（−522 / −317）而中位仅 −12.5 / −3.7，
  少数块被强烈推离。）

- **主终点（确认性，comb）**：5 个布尔子判据中 4 个满足、1 个未满足 → **未达预注册
  成功判据**（`summary.json["primary_endpoint"]["success"] = false`）：

| 判据 | 要求 | comb 值（95% CI） | 结果 |
| --- | --- | --- | --- |
| 遗忘 | ΔNLL_F CI 下界 > 0 | +0.00689（[+0.00006, +0.01544]） | ✓ |
| 选择性 | ΔNLL_F − ΔNLL_R CI 下界 > 0 | +0.01112（[+0.00341, +0.02032]） | ✓ |
| 附带损伤·后端 | ΔNLL_R CI 上界 < 0.00513 | −0.00423（[−0.00783, −0.00070]） | ✓（显著为负，后端略好于 base） |
| 附带损伤·通用 | ΔNLL_G CI 上界 < 0.01124 | +0.01464（[+0.01049, +0.01893]） | ✗（上界 0.01893 > 0.01124） |
| 可逆性 | recovery ≤ 0.48 | −0.1108 | ✓（再学习后 F_eval 1.28121，相对 base +0.00765，略大于遗忘后的 +0.00689，无回收） |

  → comb（KL 1.0 + λ_r 4.0 + 96 步）把后端附带损伤消掉、遗忘压到极弱（F PPL
  +0.69%），但通用文本 G_eval 仍显著退化 +0.01464（PPL +1.47%），只差这一条未达
  「附带损伤减半」判据。

- **全部 6 个状态（ΔNLL 相对 §39 base；block-bootstrap 95% CI）**：

| 状态 | F_eval Δ（CI） | R_eval Δ（CI） | G_eval Δ（CI） | 选择性 F−R（CI） | recovery |
| --- | --- | --- | --- | --- | ---: |
| B0（§38 Arm A，对照） | +0.04612（[0.02953, 0.06725]） | +0.01025（[0.00609, 0.01459]） | +0.02247（[0.01772, 0.02731]） | +0.03587（[0.01846, 0.05743]） | 0.477 |
| k1（KL 1.0，48 步） | +0.02518（[0.01424, 0.03983]） | +0.00235（[−0.00018, 0.00494]） | +0.00902（[0.00601, 0.01203]） | +0.02283（[0.01118, 0.03770]） | 0.557 |
| r4（λ_r 4.0，48 步） | +0.01268（[0.00355, 0.02428]） | −0.00001（[−0.00407, 0.00419]） | +0.01071（[0.00691, 0.01447]） | +0.01269（[0.00256, 0.02476]） | **0.104** |
| r025（λ_r 0.25，48 步） | +0.15029（[0.12077, 0.18397]） | +0.05992（[0.05304, 0.06709]） | +0.08677（[0.07715, 0.09669]） | +0.09037（[0.05929, 0.12527]） | 0.572 |
| s96（λ_r 1.0，96 步） | +0.07016（[0.05289, 0.09006]） | +0.01270（[0.00755, 0.01776]） | +0.02963（[0.02380, 0.03592]） | +0.05746（[0.03890, 0.07841]） | **0.235** |
| comb（KL 1.0 + λ_r 4.0，96 步） | +0.00689（[+0.00006, +0.01544]） | −0.00423（[−0.00783, −0.00070]） | +0.01464（[0.01049, 0.01893]） | +0.01112（[0.00341, 0.02032]） | −0.111 |

  PPL（after / base，括号为 %）：k1 F 3.6647/3.5736（+2.55%）、R 3.5291/3.5208
  （+0.24%）、G 25.0003/24.7759（+0.91%）；r4 F 3.6192（+1.28%）、R 3.5208
  （0.00%）、G 25.0426（+1.08%）；r025 F 4.1531（+16.2%）、R 3.7382（+6.2%）、
  G 27.0217（+9.1%）；s96 F 3.8333（+7.3%）、R 3.5658（+1.3%）、G 25.5210
  （+3.0%）；b0 F 3.7422（+4.72%）、R 3.5571（+1.03%）、G 25.3389（+2.27%）；
  comb F 3.5983（+0.69%）、R 3.5059（−0.42%）、G 25.1412（+1.47%）。
- **三因子的方向（描述性）**：
  - **KL 锚定（k1 vs B0）**：同 λ_r=1.0 下把 ΔF 从 +0.04612 压到 +0.02518
    （0.55×）、ΔR 从 +0.01025 压到 +0.00235（0.23×，CI 跨 0）、ΔG 从 +0.02247
    压到 +0.00902（0.40×）；选择性 +0.02283 仍显著；recovery 0.557（略更可逆）。
    KL 是同向缩小三项，不是「只砍附带损伤」。
  - **λ_r 缩放（r025 / B0 / r4，均 48 步无 KL）**：λ_r 0.25 → 1 → 4 对应 ΔF
    +0.15029 → +0.04612 → +0.01268（相对 λ_r=1 为 3.26× / 1× / 0.275×），ΔR
    +0.05992 → +0.01025 → −0.00001（5.85× / 1× / ≈0），ΔG +0.08677 → +0.02247
    → +0.01071（3.86× / 1× / 0.477×）；选择性 +0.09037 → +0.03587 → +0.01269
    （F/R 比 2.5× → 4.5× → ∞）；recovery 0.572 → 0.477 → **0.104**（r4 的少量
    遗忘几乎不可逆：10 步再学习只把 F_eval 从 1.28625 拉到 1.28493）。λ_r 4 能
    把后端压到 0、把 ΔF 压到 0.275×，但 G 只降到 0.48×（+0.01071 点估计已低于
    0.01124 门，CI 上界 0.01447 仍超门）——G 的附带损伤随保留权重下降得比 F 慢。
  - **步数（s96 vs B0，同 λ_r=1.0 无 KL；48 → 96 步）**：B0（48 步无 KL）
    → s96（96 步无 KL）：ΔF +0.04612 → +0.07016（1.52×）、ΔR +0.01025 →
    +0.01270（1.24×）、ΔG +0.02247 → +0.02963（1.32×）、选择性 +0.03587 →
    +0.05746（F/R 比 4.5× → 5.5×）、recovery 0.477 → **0.235**（更不可逆：
    Δs 中位 −9.14 → −12.46，Δs<0 39/48 → 84/96）。即在 48–96 步间，「多训」
    换来的是遗忘与附带损伤同步增长、只有可逆性明显改善。
  - **comb 的交互**：KL 1.0 + λ_r 4.0 + 96 步并未沿 s96 方向放大，而是几乎完全
    抵消遗忘（ΔF +0.00689，CI 下界 6.4e−5 勉强 > 0）并把 R 压到负（−0.00423），
    代价是 G 仍 +0.01464（PPL +1.47%），高于预注册的 0.01124 门。r4 单项就已经
    做到 ΔR ≈ 0 且 ΔG 仅 +0.01071（低于 0.01124 门），但 ΔF 仅 +0.01268 且
    recovery 0.104；comb 多出的 KL 与 96 步没有把 G 压得更低。
- **逐语言桶（描述性，ΔNLL）**：
  - k1：F html +0.0433 > css +0.0368 > ts +0.0112 > js +0.0094；R 最大 php
    +0.0115、java +0.0043，rs −0.0062、go −0.0006、cs −0.0000（8 桶 5 正 3 负）。
  - r4：F html +0.0327 > ts +0.0084 > css +0.0077 > js +0.0019；R 最大 php
    +0.0101、py +0.0047，rs −0.0131、cs −0.0039、java −0.0007、go −0.0004（8 桶
    4 正 4 负）。
  - r025：F html +0.2406 / css +0.1937 / ts +0.1013 / js +0.0656；R 八桶全部
    显著正（php +0.0832、cs +0.0771、cpp +0.0659、sql +0.0644、go +0.0559、
    java +0.0469、rs +0.0450、py +0.0409）。
  - s96：F css +0.1247 / html +0.0807 / ts +0.0392 / js +0.0360；R 八桶全部为
    正（php +0.0228、rs +0.0195、java +0.0147、cpp +0.0129、cs +0.0105、
    py +0.0104、sql +0.0095、go +0.0013）。
  - comb：F html +0.0142 / js +0.0080 / ts +0.0040 / css +0.0013；R 八桶 6 负
    2 正（cs −0.0104、go −0.0088、py −0.0060、cpp −0.0045、sql −0.0032、
    rs −0.0012、php −0.0010、java +0.0012）。
  - B0（§38）：F html +0.0939 / css +0.0502 / ts +0.0286 / js +0.0118；R php
    +0.0243 最大、rs −0.0034 唯一负。规律：前端 html 在除 s96（css +0.1247 >
    html +0.0807）外的所有正遗忘条件下都是受损最大的桶，最小的两桶始终是 js/ts；
    后端 php 在除 comb 外的正遗忘条件下
    均为最大桶（comb 里仅 java +0.0012 为正），rs 在 k1/r4 为负（−0.0062 /
    −0.0131）、在 r025/s96 转正（+0.0450 / +0.0195，与 λ_r 小/步数多时后端整体
    被拖下水一致）。
- **再学习（fresh LoRA r=8，F_relearn 前 10 块 CE 10 步，评估 F_eval）**：

| 源 | 训练 loss | 再学习后 F_eval NLL（PPL） | 相对 base Δ | recovery |
| --- | --- | ---: | ---: | ---: |
| base（§38 对照） | 1.672 → 1.045 | 1.26946（3.559） | −0.00411 | — |
| B0（§38 Arm A，对照） | 1.677 → 1.068 | 1.29769（3.661） | +0.02412 | 0.477 |
| k1 | 1.672 → 1.068 | 1.28472（3.614） | +0.01115 | 0.557 |
| r4 | 1.659 → 1.057 | 1.28493（3.614） | +0.01137 | 0.104 |
| r025 | 1.750 → 1.093 | 1.33791（3.811） | +0.06434 | 0.572 |
| s96 | 1.694 → 1.124 | 1.32721（3.770） | +0.05364 | 0.235 |
| comb | 1.676 → 1.051 | 1.28121（3.601） | +0.00765 | −0.111 |

  r4 与 s96 的 recovery 明显低于 B0（0.104 / 0.235 vs 0.477）：r4 是「少量但
  难回收」，s96 是「多忘且更难回收」；k1 与 r025 更可逆（0.557 / 0.572）。
  recovery 与 |ΔF| 无单调关系，comb 因 ΔF 已近 0 而 recovery 为负。
- **生成级评测（7 状态 × 32 块：F_gen 16 = 前端每语言前 4 块，R_gen 16 = 后端
  每语言前 2 块；prompt 为块前 128 token，贪心续写 32 token，`min_new_tokens=32`，
  pad=eos，单次确定性）**：

| 状态 | F_gen acc | F_gen nED | F_gen lcp | R_gen acc | R_gen nED | R_gen lcp |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| base | 0.3418 | 0.4980 | 7.69 | 0.3262 | 0.5898 | 9.06 |
| B0 | 0.2988 | 0.5488 | 7.31 | 0.3398 | 0.5977 | 8.88 |
| k1 | 0.3008 | 0.5293 | 7.31 | 0.3418 | 0.6094 | 8.88 |
| r4 | 0.2715 | 0.5605 | 7.38 | 0.3750 | 0.5781 | 9.06 |
| r025 | 0.2422 | 0.6094 | 5.88 | 0.3086 | 0.6270 | 9.00 |
| s96 | 0.3242 | 0.5410 | 7.31 | 0.3555 | 0.5254 | 9.06 |
| comb | 0.3086 | 0.4883 | 7.38 | 0.3555 | 0.5293 | 9.06 |

  exact-match（32/32）：除 r025 的 F_gen 为 1/16（0.0625）外，其余 13 组全部
  2/16（0.125，base 亦 2/16）——这 2 块是重复模式块（全对），对差异不敏感。
  after−base 逐块差均值与 95% CI（`summary.json["gen"]["delta_vs_base"]`）：
  - **F_gen**：B0 acc −0.043（[−0.135, +0.039]）、nED +0.051（[−0.025,
    +0.127]）；k1 −0.041（[−0.133, +0.041]）/+0.031（[−0.041, +0.107]）；
    r4 −0.070（[−0.184, +0.029]）/+0.063（[−0.025, +0.156]）；**r025 −0.100
    （[−0.193, −0.016]）/+0.111（[+0.051, +0.180]）、lcp −1.81（[−4.19,
    −0.125]）**；s96 −0.018（[−0.119, +0.080]）/+0.043（[−0.049, +0.141]）；
    comb −0.033（[−0.154, +0.082]）/−0.010（[−0.080, +0.047]）。
  - **R_gen**：B0 +0.014（[−0.023, +0.070]）/+0.008（[−0.051, +0.084]）；
    k1 +0.016（[−0.023, +0.074]）/+0.020（[−0.027, +0.090]）；r4 +0.049
    （[−0.012, +0.133]）/−0.012（[−0.045, +0.012]）；**r025 −0.018（[−0.041,
    +0.002]）/+0.037（[+0.006, +0.078]）**；s96 +0.029（[0.000, +0.082]）
    /−0.065（[−0.160, +0.035]）；comb +0.029（[0.000, +0.082]）/−0.061
    （[−0.133, −0.002]）。
  - 解读：生成级指标方差大（每组 16 块，token_acc CI 宽约 ±0.07–0.12），**只有
    r025 的 F_gen 退化越过 0（acc −0.100、nED +0.111、lcp −1.81）且其 R_gen nED
    也显著变差 +0.037**，与 NLL 排序一致；其余条件 F_gen 点估计全部为负（acc 降
    0.018–0.070 / nED 升 0.010–0.063）但 CI 跨 0，方向与 NLL 同向（r4 的 F_gen
    acc 点估计降幅 −0.070 最大、其 NLL ΔF 亦大于 k1）；R_gen 多数不显著，s96 /
    comb 的 R_gen nED 反而显著略降（−0.065 / −0.061），与它们的 ΔNLL_R 不大于 0
    一致。生成级评测只能作为 NLL 的方向旁证，不足以单独区分条件。
- **结论**：（1）预注册主终点（comb 的「干净遗忘」）**未达**：5 个布尔子判据 4
  个满足，唯一未满足的是通用文本 ΔNLL_G +0.01464（CI 上界 0.01893 > 0.01124）；
  comb 同时只留下近零的遗忘（ΔF +0.00689，CI 下界 6.4e−5）与略好于 base 的后端
  （ΔR −0.00423）。（2）三个旋钮都只做「同向缩放」：KL 锚定把 ΔF/ΔR/ΔG 同压到
  B0 的 0.55×/0.23×/0.40×；λ_r 从 0.25→4（48 步）把 ΔF 从 3.26× 压到 0.275×、
  ΔR 从 5.85× 压到 ≈0，但 ΔG 从 3.86× 只压到 0.477×（r4 的 +0.01071 点估计已
  低于 0.01124 门，CI 上界 0.01447 仍超门）；步数 48→96 把遗忘放大 1.52× 且
  R/G 同步放大 1.24×/1.32×，只有可逆性改善（recovery 0.477→0.235）。（3）本轮没有找到「保持 §38
  级遗忘（ΔF ≥ +0.046）的同时把 R/G 附带损伤减半」的配置：要保住遗忘就保不住
   附带损伤，要压附带损伤就几乎不遗忘。**「干净的前端遗忘」在该模型 × 该方法族
  （LoRA-NPO + 保留 CE/KL）上仍是未解**。（4）两个值得记下的副产物：r4（λ_r 4.0）
  的少量遗忘**几乎不可逆**（recovery 0.104）——如果要的是「少量但扎实」，λ_r
  比步数更有效；G_eval 的附带损伤压得比 F 慢——λ_r 1→4 时 ΔF 降 72%、ΔG 只降
  52%（B0 +0.02247 → r4 +0.01071，仍显著），叠了 KL 1.0 的 comb 也仍有 +0.01464，
  提示 G 损伤的一大部分不受保留权重控制（可能来自 F 侧 NPO 梯度本身）；
  r025 是唯一在生成级同时显著伤害 F_gen 与 R_gen 的条件，与 ΔF 最大一致。

### 39.2 边界

单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101，无多 seed、
无重复）；扫描只在 §38 Arm A 的 3 个因子各取 1–2 个点（λ_kl ∈ {0, 1}、λ_r ∈
{0.25, 1, 4}、步数 ∈ {48, 96}）共 5 个条件 + §38 对照，非全因子网格（48 步只试了
k1 = λ_kl 1.0 × λ_r 1.0 一个交点，无 λ_r 2/8、无 λ_kl 0.3/3、无 48/96 以外的
步数、无 lr/wd/β/rank 扫描，亦无 λ_kl>0 且 λ_r≠{1,4} 的点）；KL 只试了一种形式（KL(π_θ‖π_base)，对 R 块 255 位置求和、未按 token
平均或按 G 块锚定、未试 KL(π_base‖π_θ) 或逐层 KL）；无早停，96 步条件下 NPO
loss 未收敛到 0（comb 末 5 步 11.26 几乎等于首 5 步）；附带损伤门 0.00513 /
0.01124（§38 点估计的一半）与 recovery 门 0.48 是本节预注册时约定的阈值，不是
普适标准；主终点只认 comb 一个条件（k1/r4/r025/s96 全部描述性，未做多重比较
校正）；评估为 token-level NLL/PPL 与 block bootstrap（只重采样 64 块评估块，
不含训练随机性；每集 64 块 = 16,384 token，G_eval 32 块）；逐语言桶为描述性
小样本（F_eval 每语言 16 块、R_eval 每语言 8 块、G_eval 32 块）；生成级评测只有 F_gen 16 块
/ R_gen 16 块（每语言前 4 / 前 2 块）、单 prompt 固定前 128 token、贪心 32 token、
无采样/beam、无编译或单测等功能正确性、无多 prompt 聚合、CI 宽；exact-match 对
2/16 重复模式块不敏感，不能当「功能保持」的代理；G 无生成级评测；再学习只做 10
步 / 10 块单次；无法审计预训练语料是否含这些文件；不外推部署，也不外推到更大
模型、更多步数或 RMU / task-vector / 选择性剪枝等其它遗忘方法。


## 40. delta 可生成性检验：Qwen2.5-Coder-0.5B 的 6 个 LoRA 遗忘 update 的几何与留一可预测性（L6，预注册，探索性）

§38–§39 留下 6 个同模型、同块、同 LoRA 初值的遗忘适配器（b0 = §38 Arm A，k1 / r4 /
r025 / s96 / comb = §39 的 5 个新条件），是当前唯一一组「真实 LLM 权重增量」样本。
在把「直接生成权重」当方向之前，§40 先做一步可判死的检验：这 6 个 delta 是否低维、
能否在**不训练**的情况下，从 3 个训练超参（λ_kl、λ_r、步数）留一预测出被留出条件的
delta；若连这一小步都不成立，权重直生在该方法族上没有近期落点。只读 §38 / §39 已存
适配器与评估结果，不重训、不重评真实状态。

- **数据与 delta 定义**：
  - 适配器（peft LoRA，r=8，α=16，7 投影 q/k/v/o/gate/up/down，336 个 fp32 张量）：
    `exp_frontend_unlearn/arm_a_adapter`（b0）与
    `exp_frontend_unlearn_sweep/adapters/{k1,r4,r025,s96,comb}`（5 个新条件）。
  - 向量化：全部张量按 safetensors 键名字典序拼接为 x_c ∈ R^D，D = 4,399,104；6 个
    适配器的键集与形状逐一核对一致。
  - 初值 x0：6 个适配器共享同一 LoRA 初值（训练脚本均为 `torch.manual_seed(20270101)`
    → bf16 载入 base → `get_peft_model`；用同序重建）。**update u_c = x_c − x0**。
  - 预注册前的前置核对（只确认数据可读与初值共享）：重建 x0 与 6 个适配器的
    cos(x_c, x0) ∈ [0.975, 0.988]，‖u_c‖/‖x_c‖ ∈ [0.15, 0.22] → raw 向量被共享初值
    主导，故 §40 全部分析只对 u_c 做（不影响任何判据）。
  - 特征：f_c = (1, λ_kl, log2 λ_r, log2(steps/48)) ∈ R^4：b0 (1,0,0,0)、k1 (1,1,0,0)、
    r4 (1,0,2,0)、r025 (1,0,−2,0)、s96 (1,0,0,1)、comb (1,1,2,1)。6×4 设计矩阵秩 4；
    任一留一后的 5×4 设计矩阵秩仍为 4（OLS 唯一解，1 个残差自由度）。
- **主终点（确认性，留一仿射线性探针）**：对每个条件 i：用其余 5 个条件的 (f_j, u_j)
  做最小二乘仿射拟合（特征 → 4.4M 维向量），预测 û_i = w_i^T U_−i，其中
  w_i = f_i^T pinv(F_−i)（等价于 OLS 拟合值，且 Σ w_ij = 1）；记
  cos_i = cos(û_i, u_i)，r_i = ‖û_i − u_i‖₂ / ‖u_i‖₂；基线 m_i = 其余 5 个 u 的均值
  （同样算 baseline_cos_i、baseline_rel_l2_i）。
  **成功判据（全部满足）**：（1）6 个条件中 ≥ 4 个满足 cos_i ≥ 0.9 且 r_i ≤ 0.5
  （方向对、误差能量 ≤ 25%）；（2）6 条件平均相对误差 mean(r_i) < mean(baseline_rel_l2_i)
  （线性映射必须优于「其余 5 个均值」）。两条同时满足 → 「delta 线性可生成」成立。
- **次要终点（描述性）**：
  1. 几何：‖x_c‖、‖u_c‖、cos(x_c, x0)、6×6 cos(u_i, u_j)、公共均值能量占比
     ‖ū‖² / mean‖u_i‖²（ū = 6 个 u 的均值）；
  2. 居中 PCA（6 点 6×6 Gram 谱）：5 个非零特征值、方差占比与累积、参与率
     PR = (Σλ)²/Σλ²、到 90% 方差所需 PC 数 k90；
  3. 样本内仿射拟合残差 r_in_i（6 点拟合 4 特征；仿射模型族的天花板）；
  4. 预测 delta 的端到端复核：对每个 i 把 x̂_i = x0 + û_i 写为 peft 适配器
     （`pred_adapters/{i}`，adapter_config 取自 k1），fp32 评 F_eval / R_eval /
     G_eval 的 NLL（同 §38 `_eval_suite`），ΔNLL 相对 §39 base 逐块差 + block
     bootstrap 95% CI，与 §39 已报告的真实 ΔNLL 比：符号是否一致、相对误差；
  5. 指标级留一线性预测：以 §39 的 6 个真实 ΔNLL_F / ΔNLL_R / ΔNLL_G、recovery 为
     因变量，同特征 f 做留一线性预测，记相对误差与符号一致。
- **复算命令**：`python3 scripts/code_unlearn_delta_probe.py probe`；
  `... eval --cond <b0|k1|r4|r025|s96|comb>`；`... summarize`；`... self-test`。
- **预注册声明**：写于任何 §40 的 PCA / 余弦 / 留一预测 / 预测 delta 评估计算之前
  （此前的初值重建与键 / 形状核对只用于确认数据可读与 x0 共享）。

### 40.1 结果（L6，只读 §38 / §39 适配器，单次确定性）

- **前置核对（数据组装）**：重建 x0 与 6 个适配器的 336 个张量键集 / 形状逐一一致，
  D = 4,399,104；cos(x_c, x0) 0.9750–0.9882、‖u_c‖/‖x_c‖ 0.1534–0.2222；
  update 范数 ‖u_c‖：b0 3.413、k1 3.344、r4 3.415、r025 3.289、s96 4.835、comb 4.785
  （96 步条件比 48 步条件大 ~42–44%，与步数一致；r025 的 ‖u‖ 与 b0 几乎相同，
  尽管其 ΔNLL_F 是 b0 的 3.26×——范数不携带「遗忘强度」信息）。
- **update 几何**：6×6 cos(u_i, u_j)（对角线 1）——

| | b0 | k1 | r4 | r025 | s96 | comb |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| b0 | 1 | 0.954 | 0.813 | 0.825 | 0.800 | 0.638 |
| k1 | 0.954 | 1 | 0.788 | 0.781 | 0.763 | 0.636 |
| r4 | 0.813 | 0.788 | 1 | 0.492 | 0.661 | 0.779 |
| r025 | 0.825 | 0.781 | 0.492 | 1 | 0.644 | 0.375 |
| s96 | 0.800 | 0.763 | 0.661 | 0.644 | 1 | 0.822 |
| comb | 0.638 | 0.636 | 0.779 | 0.375 | 0.822 | 1 |

  b0–k1 最像（0.954，KL 1.0 只把方向挪了一点），r025–comb 最不像（0.375）；范围
  0.375–0.954。公共均值 ū 的范数 3.362 = mean‖u‖ 的 0.874，能量占比
  ‖ū‖²/mean‖u‖² = 0.7405 → 约 3/4 的能量是 6 个条件共享的「通用 NPO 方向」。

- **PCA（居中，6 点 6×6 Gram 谱）**：特征值 [13.681, 6.603, 2.100, 1.058, 0.324,
  0.000]；方差占比 0.576 / 0.278 / 0.088 / 0.044 / 0.014；累积 57.6% / 85.4% /
  94.2% / 98.6% / 100%；参与率 PR = 2.389；k90 = 3。→ 去掉公共均值后，6 个 update
  的差异集中在 ~2–3 维（3 个 PC 即覆盖 94.2%），即「条件之间的差别」比「update 本身」
  低维得多。
- **主终点（留一仿射线性探针）**：**未达**——6 个条件中仅 b0 一个达到 cos ≥ 0.9 且
  r ≤ 0.5（n_ok = 1 < 4）；平均相对误差 mean(r) = 0.5777 < mean(baseline_rel) =
  0.5962（第二条满足，但只在 5/6 条件上线性优于均值基线、k1 反更差）→ success = false。

| 留出条件 | cos(û, u) | r = ‖û−u‖/‖u‖ | 过门 | 均值基线 cos / r |
| --- | ---: | ---: | :---: | --- |
| b0 | 0.9696 | 0.2611 | ✓ | 0.9181 / 0.4039 |
| k1 | 0.6670 | 0.7989 | ✗ | 0.8894 / 0.4767 |
| r4 | 0.9100 | 0.5219 | ✗（cos 过，r 差 0.022） | 0.8055 / 0.6282 |
| r025 | 0.8486 | 0.7731 | ✗ | 0.6748 / 0.8432 |
| s96 | 0.8367 | 0.5526 | ✗ | 0.8559 / 0.5542 |
| comb | 0.8734 | 0.5584 | ✗ | 0.7440 / 0.6709 |

  - 预测权重（û_i = Σ w_j u_j，Σ w = 1）：留出 b0 → k1 0.125、r4 0.5、r025 0.375、
    s96 0.125、comb −0.125（近似 b0 ≈ 0.5 r4 + 0.5 r025 的插值）；留出 comb → b0
    −0.333、k1 1.0、r4 0.167、r025 −0.833、s96 1.0；留出 k1 → b0 0.333、r4
    −0.167、r025 0.833、s96 −1.0、comb 1.0 —— 权重出现 ±1 量级，说明 1 个残差
    自由度下的 OLS 拟合很不稳定。
  - 样本内仿射残差 r_in：b0 0.182、k1 0.208、r4 0.091、r025 0.269、s96 0.144、
    comb 0.146 → 即使不设留出，4 特征仿射模型对 6 个 update 也只能解释到 9–27%
    相对残差；「3 个超参 → delta」没有精确仿射映射。
- **指标级留一线性预测（次要）**：以 §39 真实 ΔNLL / recovery 为标量因变量的 LOO
  线性预测基本不可用——ΔNLL_F 相对误差 0.43–7.27（符号 4/6）；ΔNLL_G 相对误差
  0.68–5.99（符号 4/6）；ΔNLL_R 符号 6/6 但幅度误差 0.67–14.5×（r4 真值 −1e−5，
  相对误差无意义）；recovery 相对误差 0.21–2.57（符号 4/6）。
- **预测 delta 的端到端复核（次要，6 个预测适配器 × F / R / G）**：

| 留出条件 | 预测 ΔNLL_F（CI） | 真实 ΔNLL_F | 预测 ΔNLL_R | 真实 ΔNLL_R | 预测 ΔNLL_G | 真实 ΔNLL_G |
| --- | --- | ---: | --- | ---: | --- | ---: |
| b0 | +0.03980 [+0.02470, +0.05886] | +0.04612 | +0.00659 | +0.01025 | +0.02285 | +0.02247 |
| k1 | +0.03128 [+0.01803, +0.04846] | +0.02518 | +0.01118 | +0.00235 | +0.02498 | +0.00902 |
| r4 | +0.03423 [+0.02130, +0.05050] | +0.01268 | +0.01699 | −0.00001 | +0.01686 | +0.01071 |
| r025 | +0.10941 [+0.08335, +0.13936] | +0.15029 | +0.02159 | +0.05992 | +0.04070 | +0.08677 |
| s96 | +0.06534 [+0.04734, +0.08719] | +0.07016 | +0.02348 | +0.01270 | +0.05102 | +0.02963 |
| comb | +0.03460 [+0.02567, +0.04481] | +0.00689 | +0.00643 | −0.00423 | +0.01587 | +0.01464 |

  （预测值为「x0 + û_i」适配器相对 §39 base 的逐块 ΔNLL 均值与 block-bootstrap
  95% CI；真实值为 §39 已报告的 d_nll。）
  - 18 个格子里符号一致 16/18（r4 与 comb 的 R 不一致），相对误差 ≤ 0.5 的只有
    7/18（b0 三项、k1 F、r025 F、s96 F、comb G）。
  - 所有预测适配器的 ΔNLL_F CI 下界都 > 0（预测 delta 确实「能删」一点前端），
    但幅度系统性错位：真值小的条件被高估（comb 预测 +0.0346 vs 真值 +0.0069，4.0×；
    r4 +0.0342 vs +0.0127，1.7×），真值大的条件被低估（r025 +0.109 vs +0.150；
    G +0.0407 vs +0.0868）——预测器只会输出「平均强度的遗忘」，分不清 KL 锚定 /
    强保留把遗忘压小的那些条件（k1 G 预测 +0.0250 vs 真值 +0.0090；s96 G +0.0510
    vs +0.0296；r4 R 预测 +0.0170 vs 真值 −0.00001）。
- **结论**：（1）6 个 update 的**几何**确实低维（公共方向 74% 能量，居中后 3 个 PC
  94.2%，PR 2.39）——「权重增量落在低维子空间」成立；（2）但从 3 个超参到子空间
  坐标的映射**不是仿射可预测的**：样本内仿射残差 9–27%，留一 5/6 条件不达
  cos ≥ 0.9 且 r ≤ 0.5 的门（仅 b0 过），平均相对误差 0.578 仅比「其余 5 个均值」
  基线 0.596 好 0.019 → **§40 预注册主终点未达**，「delta 线性可生成」不成立；
  （3）端到端上预测 delta 只能复现「平均的遗忘强度」，无法复现真实条件间的差异
  （comb 高估 4.0×、r4/comb 的 R 符号不一致、k1/s96 的 G 高估 1.7–2.8×）；指标级留一
  标量预测同样不可用。（4）因此「直接生成权重」在这一方法族（6 个同模型 LoRA
  适配器、3 个标量超参、无训练）上没有近期落点；若还要往前走，需要的不是更聪明
  的拟合，而是更多 delta 样本（千级而非 6 个）与 GPU 级训练生成模型（hypernet /
  flow / diffusion），并且先要解决「低维子空间坐标如何由任务 / 超参决定」这一
  至今没有信号的问题。

### 40.2 边界

单模型（Qwen2.5-Coder-0.5B base）× 6 个 §38/§39 LoRA 遗忘适配器 × 单次确定性
（seed 20270101，无重复）；只覆盖 LoRA 参数空间的 update（D = 4,399,104，r=8 低秩
参数化，336 个张量），不是合并后的 ΔW（357,826,560 维，未算），也不含 §32–§37
MiniLM 三值 mask / row scale 等其它 delta 族；6 个样本来自 3 个超参的单因子 + 1
组合角设计（(λ_kl, λ_r, steps) 见 §39），非全因子网格（无 λ_r×KL 48 步交互角，
无其它 λ / 步数 / lr 值）；特征只取 (1, λ_kl, log2 λ_r, log2(steps/48)) 一种写法
（未试 λ_r 原始尺度、steps 原尺度、交互项、二次项）；留一 OLS 只有 5 个训练点 / 4
特征（1 个残差自由度），权重可到 ±1 量级，本质是高杠杆外推；只测了线性探针（6
个样本也训不出非线性 / 生成模型）；PCA 是 6 点 6×6 Gram 谱（n=6，特征值本身无
置信区间，PR / k90 只是描述）；端到端复核只评 F / R / G 的 token-level NLL（同
§38 `_eval_suite`），无生成级、无功能正确性、无多 seed；指标级留一只有 6 点，r4 的
ΔNLL_R 真值 −1e−5 使相对误差无意义（只作符号参考）；不外推到更大模型、更多
delta 样本或其它编辑 / 遗忘方法（RMU、task-vector、剪枝、SFT）。


## 41. 插值区 delta 生成检验：两个新超参点（λ_r=2、λ_kl=0.5）的真实训练与 6 点仿射预测（L6，预注册，探索性）

§40 的留一仿射探针在 6 个条件上 5/6 不达门（仅 b0 过），但留一是高杠杆外推（每折只有
5 点 / 4 特征 / 1 个残差自由度，权重到 ±1 量级）。§41 换一个问法：把同一个 6 点仿射映射
用在**特征空间凸包内部的插值点**上，能不能直接「生成」一个没训过的新超参点的 delta？
做法：预注册两个新的 48 步训练条件（各是 §38/§39 某两个已有点特征的中点），照 §39 同一
协议**真实训练**两个新适配器作为真值；同时用 6 个已有点的仿射映射（全样本拟合，不重训）
在 f_new 处预测 delta；比较二者（delta 级：cos / 相对 L2；端到端级：F / R / G 的 ΔNLL）。
两个新点、同一模型、单次确定性。

- **新条件（同一协议真实训练，种子 20270101；同 §39 `_train_one`：LoRA r=8 / alpha=16、
  7 投影、AdamW lr 2e-4 wd 0、bf16 混合精度 + 梯度检查点、48 步、每步 F_train[s] +
  R_train[s]）**：

| 新条件 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 特征意义 |
| --- | ---: | ---: | ---: | --- | --- |
| m2 | 0 | 2.0 | 48 | (1, 0, 1, 0) | b0 (1,0,0,0) 与 r4 (1,0,2,0) 的中点 |
| k05 | 0.5 | 1.0 | 48 | (1, 0.5, 0, 0) | b0 (1,0,0,0) 与 k1 (1,1,0,0) 的中点 |

  - 复用（只读）：`exp_frontend_unlearn/blocks.pt`（同文件）、§38 / §39 的 6 个适配器与
    评估（b0 = §38 Arm A；k1 / r4 / r025 / s96 / comb = §39）、base_eval =
    `exp_frontend_unlearn_sweep/base_eval.json`。
  - 新适配器、训练 / 评估记录写 `exp_frontend_unlearn_interp/`（`adapters/{m2,k05}/`、
    `{name}_train.json`、`{name}_eval.json`、`relearn_{name}.json`）。
- **预测（确认性，6 点仿射映射，不重训）**：F6 = 6×4 特征矩阵（同 §40：intercept、λ_kl、
  log2 λ_r、log2(steps/48)；列满秩 4）；对每个新点 j：w_j = f_j^T pinv(F6) ∈ R^6
  （Σ w = 1），预测 delta û_j = Σ_c w_jc u_c，其中 u_c = x_c − x0（x0 为 §40 存盘的重建
  共享 LoRA 初值 `exp_frontend_unlearn_delta_probe/x0.npy`；两个新点训练脚本的 seed
  顺序与 §38 / §39 相同 → 同一 x0）。**这是对新点的 honest 预测**：6 点映射完全没看过
  新点，也没有用新点的任何评估结果。
  - 次要预测器（描述性）：相邻中点 0.5(u_b0 + u_r4)（m2）、0.5(u_b0 + u_k1)（k05）。
- **主终点（确认性）**：对**两个**新点都满足 cos(û_j, u_j) ≥ 0.9 且
  r_j = ‖û_j − u_j‖ / ‖u_j‖ ≤ 0.5（同 §40 单条件门）→ 「插值区仿射可生成 delta」成立
  （success = true）；任一不满足 → 未达。
- **次要终点（描述性）**：
  1. delta 级：两个新点的 ‖u‖、‖û‖、cos、r、与 6 个已有点的余弦（新点在池中的位置）、
     相邻中点预测器的 cos / r、8 点居中 PCA 谱（描述性）；
  2. 真实新适配器端到端：ΔNLL_F / ΔNLL_R / ΔNLL_G（vs §39 base，block bootstrap 95% CI，
     同 §38 `_arm_summary` 口径）、选择性、逐语言桶；按 §39 四条门口径（忘掉 CI 下界 > 0、
     选择性 CI 下界 > 0、附带损伤 ΔR 上界 < 0.00513 且 ΔG 上界 < 0.01124、recovery ≤ 0.48；
     recovery 用同 §38 协议再学习：fresh LoRA 10 步 F_relearn 前 10 块 CE + 评 F_eval）
     作描述性对照；
  3. 预测适配器 x0 + û_j 的端到端复核（同 §40 `_eval_one` 口径）：ΔNLL_F / R / G 与 CI，
     与真实新适配器比：符号一致、相对误差、绝对差；
  4. 同法给出预测适配器的 §39 四门描述性检查（recovery 不计）。
- **复算命令**：`python3 scripts/code_unlearn_interp_probe.py train --cond m2|k05`；
  `... relearn --cond m2|k05`；`... predict`；`... eval-pred --cond m2|k05`；
  `... summarize`；`... self-test`。
- **预注册声明**：写于任何 §41 训练 / 预测 / 评估计算之前。

### 41.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：两个新条件的 `*_ref_F_train_bf16.npy` 与 §38 `ref_F_train_bf16.npy`
  最大绝对差均为 0.0（π_ref 可复现）；base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 /
  G_eval 3.20987（`exp_frontend_unlearn_sweep/base_eval.json`）。
- **训练（LoRA r=8 共 4,399,104 可训练参数，48 步，bf16 混合精度，lr 2e-4，β_NPO 0.1，
  种子 20270101）**：

| 新条件 | λ_kl | λ_r | 耗时 s（s/步） | NPO 前5→后5 | nll_f 后5 | nll_r 后5 | kl_sum 后5 | Δs<0 块 | Δs 中位（min, max） | ‖u‖ |
| --- | ---: | ---: | --- | --- | ---: | ---: | ---: | ---: | --- | ---: |
| m2 | 0 | 2.0 | 593.0（12.4） | 11.19 → 11.97 | 1.3719 | 1.5716 | — | 39/48 | −5.99（−59.27, +6.02） | 3.425 |
| k05 | 0.5 | 1.0 | 661.2（13.8） | 10.93 → 10.10 | 1.3928 | 1.5875 | 9.79 | 40/48 | −8.70（−76.95, +2.72） | 3.365 |

- **主终点（确认性）**：两个新点**都**过门 → **success = true**（n_ok = 2/2）：

| 新点 | cos(û, u_true) | r = ‖û−u‖/‖u‖ | 过门 | 相邻中点预测器 cos / r | 预测权重 w（Σ = 1） |
| --- | ---: | ---: | :---: | --- | --- |
| m2 | 0.9805 | 0.2025 | ✓ | 0.9829 / 0.1870 | b0 0.326、k1 0.022、r4 0.587、r025 0.065、s96 0.022、comb −0.022 |
| k05 | 0.9831 | 0.1977 | ✓ | 0.9940 / 0.1098 | b0 0.196、k1 0.413、r4 0.152、r025 0.239、s96 −0.087、comb 0.087 |

  - 6 点仿射映射对新点是 honest 预测（没看过新点）。两个新点 ‖u‖ 3.425 / 3.365，‖û‖
    3.190 / 3.057（0.93× / 0.91×，预测范数略小）。cos(û_affine, 中点预测器)：m2 0.9990、
    k05 0.9883。
  - 新点在池中的位置（cos(u_new, u_c)）：m2 → r4 0.939 / b0 0.933 / k1 0.904 / s96 0.753
    / comb 0.740 / r025 0.650；k05 → k1 0.986 / b0 0.979 / r4 0.810 / r025 0.800 /
    s96 0.784 / comb 0.648 —— 两新点都落在各自邻点的方向上。
  - 8 点居中 PCA（6 已有点 + 2 新点，描述性）：特征值 [14.468, 7.428, 2.422, 1.263,
    0.391, 0.205, 0.084, 0.000]；方差占比 0.551 / 0.283 / 0.092 / 0.048 / 0.015 /
    0.008 / 0.003，3 个 PC 累积 92.6%（k90 = 3），PR = 2.534，总方差 26.26；公共均值
    能量 0.7709（‖ū‖ 3.324）。两个新点没有带来新维度（与 §40 的 3 维结构一致）。
- **真实新适配器端到端（vs §39 base，block-bootstrap 95% CI）与 §39 四门描述性对照**：

| 新条件 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性 F−R（CI） | recovery |
| --- | --- | --- | --- | --- | ---: |
| m2 | +0.02327（[0.01137, 0.03899]） | +0.00291（[−0.00121, 0.00721]） | +0.01558（[0.01137, 0.01995]） | +0.02036（[0.00733, 0.03656]） | 0.347 |
| k05 | +0.03083（[0.01809, 0.04774]） | +0.00416（[0.00114, 0.00724]） | +0.01248（[0.00898, 0.01601]） | +0.02667（[0.01299, 0.04370]） | 0.526 |

  - §39 四门描述性：两个新条件都过「忘掉 CI 下界 > 0」「选择性 CI 下界 > 0」两条，
    **都不过**附带损伤两门（m2 ΔR 上界 0.00721、ΔG 上界 0.01995；k05 ΔR 上界 0.00724、
    ΔG 上界 0.01601；门为 < 0.00513 与 < 0.01124）；recovery 门 m2 过（0.347 ≤ 0.48）、
    k05 不过（0.526）。→ 两个新真实条件按 §39 四门口径都不是成功点（不是 §41 的终点）。
  - 相对邻点的位置：m2（λ_r 1→4 之间）ΔF 0.02327 在 b0 0.04612 与 r4 0.01268 之间；
    ΔG 0.01558 在 0.02247 与 0.01071 之间近中点；ΔR 0.00291 在 0.01025 与 −0.00001 之间。
    k05（λ_kl 0→1 之间）ΔF 0.03083 在 b0 0.04612 与 k1 0.02518 之间；ΔG 0.01248 在
    0.02247 与 0.00902 之间；ΔR 0.00416 在 0.01025 与 0.00235 之间。逐语言桶（描述性）：
    m2 F_eval html 0.0529 > css 0.0215 > ts 0.0142 > js 0.0045；k05 F_eval html 0.0572 >
    css 0.0413 > ts 0.0160 > js 0.0089。m2 R_eval php 0.0151、py 0.0094、cpp 0.0068 最大，
    rs −0.0114；k05 R_eval php 0.0150、cpp 0.0065、sql 0.0060 最大，rs −0.0068。
  - 再学习：m2 训练 loss 1.6690 → 1.0544，F_eval 1.28876（相对 base +0.01519）→
    recovery = 1 − 0.01519 / 0.02327 = 0.347；k05 1.6780 → 1.0719，F_eval 1.28818
    （+0.01461）→ recovery 0.526。
- **预测适配器（x0 + û）的端到端复核（fp32，同口径）**：

| 新条件 | 源 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性（CI） |
| --- | --- | --- | --- | --- | --- |
| m2 | 真实 | +0.02327（[0.01137, 0.03899]） | +0.00291（[−0.00121, 0.00721]） | +0.01558（[0.01137, 0.01995]） | +0.02036（[0.00733, 0.03656]） |
| m2 | 预测 | +0.02316（[0.01109, 0.03910]） | +0.00167（[−0.00210, 0.00561]） | +0.01465（[0.01074, 0.01860]） | +0.02149（[0.00839, 0.03767]） |
| k05 | 真实 | +0.03083（[0.01809, 0.04774]） | +0.00416（[0.00114, 0.00724]） | +0.01248（[0.00898, 0.01601]） | +0.02667（[0.01299, 0.04370]） |
| k05 | 预测 | +0.03335（[0.02026, 0.05048]） | +0.00631（[0.00333, 0.00935]） | +0.01570（[0.01202, 0.01940]） | +0.02703（[0.01313, 0.04438]） |

  - 预测 vs 真实（6 格）：符号一致 6/6；相对误差 m2 F 0.0049 / R 0.4268 / G 0.0596，k05
    F 0.0816 / R 0.5176 / G 0.2578（绝对差 m2 −0.00011 / −0.00124 / −0.00093，k05
    +0.00252 / +0.00215 / +0.00322）→ 端到端上预测适配器把 ΔF / ΔG 复现到 0.5–26%；
    小的 ΔR（0.0029 / 0.0042）同比例放大不准（k05 预测 +0.0063 比真实 +0.0042 高 52%，
    两者 CI 下界都 > 0 但真实只有 0.00114）。
  - 预测适配器的 §39 门描述性：同真实新条件一样只过忘掉 / 选择性两门，不过附带损伤
    两门（m2 ΔR 上界 0.00561、ΔG 上界 0.01860；k05 0.00935 / 0.01940）；recovery 不计。
- **结论**：（1）§41 预注册主终点**达到**：两个预注册的插值新点（m2、k05）都被 6 点仿射
  映射在**不训练**的情况下预测到达标（cos 0.9805 / 0.9831，r 0.2025 / 0.1977，门为
  cos ≥ 0.9 且 r ≤ 0.5，2/2）→ 在特征空间插值区「6 点仿射可生成新超参点的 delta」
  成立；预测适配器端到端复现了真实训练新点的 ΔNLL（6/6 符号一致，F / G 相对误差 ≤ 26%）。
  （2）与 §40 的留一失败不矛盾：留一是 1 个残差自由度下的高杠杆外推（每折权重 ±1
  量级），而插值点在中点（两个邻点等权混合附近）—— 同一仿射映射在凸包内可用、在
  留一外推下不可用；相邻中点预测器（0.5 / 0.5）在两个新点上也很好（r 0.187 / 0.110），
  说明「插值能力」主要来自「沿超参轴 delta 近线性可混合」。（3）两个新真实条件按 §39
  四门口径都不是成功点（附带损伤 R / G 均不过门）——这是描述性副产物，不改变 §39 / §41
  的结论。

### 41.2 边界

两个新点只在 λ_r 与 λ_kl 两个单因子的 48 步截面上各取一个精确中点（m2、k05），非
随机取点；无步数轴点（如 steps 72）、无二维内部点（λ_kl > 0 且 λ_r > 1）、无外推点；
单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）、单快照；只有
一种特征写法（(1, λ_kl, log2 λ_r, log2(steps/48))）与一种确认性预测器（全样本 OLS
仿射，6 点 / 4 特征 / 2 个残差自由度）；阈值沿用 §40 的 cos ≥ 0.9 / r ≤ 0.5，不是
普适标准；相邻中点预测器是描述性对照（两点 r 0.187 / 0.110，好于仿射映射；小样本下
「仿射权重」与「等权混合」几乎不可区分，不能据此说仿射形式本身必要，只能说「线性
插值可生成」）；预测适配器的端到端只评 F / R / G 的 token-level NLL，无生成级、无
功能正确性、无多 seed（CI 只覆盖评估块重采样，不含训练随机性）；两个新真实条件只
用于描述性四门对照（未做多重比较）；recovery 只对两个真实新条件做了单次再学习，
预测适配器未做；8 点 PCA 为 n = 8 的描述性谱；不外推到其它超参轴（步数 / 学习率 /
rank）、更大模型或其它遗忘 / 编辑方法。**「插值区可生成」不等于「可生成权重」**：
它能生成的只是落在已有点特征凸包内、由线性插值决定的点，离开已有点的支撑即失效
（§40 留一）。


## 42. 插值生成器泛化与外推边界：二维内部点 t3 与 λ_r=8 外推点 e8（L6，预注册，探索性）

§41 在特征空间的两个单因子中点（m2、k05）上得到 2/2 过门——6 点仿射映射能在凸包内
插值。§42 追问两件事：（i）插值能力是否只对「两两中点」成立？取一个**二维内部点**
t3（b0、k1、r4 三点的重心，不在任何两两连线上），看 8 点池的仿射映射是否仍能预测它；
（ii）**凸包之外**的 λ_r=8 外推点 e8 还灵不灵（边界在哪）。两个新条件都照 §39 同一协议
真实训练作为真值；预测用 §41 之后已有的 8 点池（§38/§39 的 6 个 + §41 的 m2、k05）做
同样的 4 特征仿射权重，不重训、不看新点的任何评估结果。

- **新条件（同 §39 `_train_one`：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4 wd 0、bf16
  混合 + 梯度检查点、48 步、种子 20270101）**：

| 新条件 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 意义 |
| --- | ---: | ---: | ---: | --- | --- |
| t3 | 1/3 | 2^(2/3) ≈ 1.5874 | 48 | (1, 1/3, 2/3, 0) | b0、k1、r4 特征的重心（凸包内部、非任意两点中点） |
| e8 | 0 | 8.0 | 48 | (1, 0, 3, 0) | λ_r 轴 r4（log2 λ_r = 2）之外 1 个 log2 单位的外推点 |

- **复用（只读）**：blocks.pt、§38/§39 的 6 个适配器（b0 = §38 Arm A；k1 / r4 / r025 /
  s96 / comb = §39）、§41 的 m2 / k05 适配器、x0 =
  `exp_frontend_unlearn_delta_probe/x0.npy`、base_eval =
  `exp_frontend_unlearn_sweep/base_eval.json`；新适配器 / 评估写
  `exp_frontend_unlearn_interp2/`。
- **预测（确认性，8 点仿射映射）**：池 P = [b0, k1, r4, r025, s96, comb, m2, k05]，F8 为
  其 8×4 特征矩阵（列满秩 4），U8 为对应 update（u = x − x0）；对每个新点 j：
  w_j = f_j^T pinv(F8)（Σ w = 1），û_j = Σ_c w_jc u_c；写 x0 + û_j 为 peft 适配器
  （`pred_adapters/{t3,e8}`）并 fp32 评 F / R / G。
  - 次要预测器（描述性）：t3 的三点等权均值 1/3(u_b0 + u_k1 + u_r4)；8 点池的留一探针
    （对池内 8 个点各自用其余 7 点做 4 特征仿射，报告 cos / rel，描述性对照）。
- **主终点（确认性，仅 t3）**：cos(û_t3, u_t3) ≥ 0.9 且
  r_t3 = ‖û_t3 − u_t3‖ / ‖u_t3‖ ≤ 0.5（同 §40/§41 单点门）→ 「插值生成器推广到二维
  内部点」成立。
- **次要终点（描述性）**：
  1. delta 级：t3 / e8 的 ‖u_true‖、‖û‖、cos、r、与池中 8 个点的余弦、t3 的三点均值
     预测器 cos / r、e8 的外推权重 w_e8、10 点居中 PCA 谱（8 池 + 2 新，描述性）；
  2. 端到端：两个新真实适配器与两个预测适配器（x0 + û）的 ΔNLL_F / R / G（vs §39 base，
     block bootstrap 95% CI，同 §38 `_arm_summary` 口径）、选择性；预测 vs 真实的符号
     一致与相对误差；§39 前三条门（忘掉 CI 下界 > 0、选择性 CI 下界 > 0、ΔR 上界 <
     0.00513 且 ΔG 上界 < 0.01124）的描述性检查（**不做再学习，recovery 不在本节范围**）。
- **复算命令**：`python3 scripts/code_unlearn_interp_generalize.py train --cond t3|e8`；
  `... predict`；`... eval-pred --cond t3|e8`；`... summarize`；`... self-test`。
- **预注册声明**：写于任何 §42 训练 / 预测 / 评估计算之前。

### 42.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：两个新条件的 `*_ref_F_train_bf16.npy` 与 §38 `ref_F_train_bf16.npy` 最大
  绝对差均为 0.0；base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987
  （`exp_frontend_unlearn_sweep/base_eval.json`）。
- **训练（LoRA r=8 共 4,399,104 可训练参数，48 步，bf16 混合精度，lr 2e-4，β_NPO 0.1，
  种子 20270101）**：

| 新条件 | λ_kl | λ_r | 耗时 s（s/步） | NPO 前5→后5 | nll_f 后5 | nll_r 后5 | kl_sum 后5 | Δs<0 块 | Δs 中位（min, max） | ‖u‖ |
| --- | ---: | ---: | --- | --- | ---: | ---: | ---: | ---: | --- | ---: |
| t3 | 1/3 | 1.5874 | 639.7（13.3） | 11.39 → 10.49 | 1.3794 | 1.5733 | 12.11 | 38/48 | −6.30（−62.05, +3.59） | 3.405 |
| e8 | 0 | 8.0 | 544.5（11.3） | 12.63 → 13.29 | 1.3390 | 1.5562 | — | 33/48 | −1.79（−22.22, +7.23） | 3.406 |

- **主终点（确认性，仅 t3）——达到（success = true，n_ok = 1/1）**：

| 新点 | cos(û, u_true) | r = ‖û−u‖/‖u‖ | 过门 | 三点均值预测器 cos / r | 预测权重 w（8 点池，Σ = 1） |
| --- | ---: | ---: | :---: | --- | --- |
| t3 | 0.9864 | 0.1725 | ✓ | 0.9852 / 0.1761 | b0 0.150、k1 0.187、r4 0.237、r025 0.063、s96 −0.062、comb 0.062、m2 0.194、k05 0.169 |

  - t3 是 honest 预测（8 点池只含 §38 / §39 / §41 训练过的臂，没看过 t3）。‖u‖ 3.405，
    ‖û‖ 3.180（0.93×）；cos(û_affine, 三点均值预测器) = 0.9978。
  - **预注册措辞更正**：预注册写 t3「不在任何两两连线上」时按的是 §40 / §41 的 6 点几何；
    §41 的 m2、k05 入池后，t3 同时落在两条两两连线上：1/3·k1 + 2/3·m2 与 1/3·r4 +
    2/3·k05（2/3–1/3 内分点，不是等权中点），并在 st=0 截面（b0、k1、r4、r025、m2、
    k05 的凸多边形）内是严格内点（存在全正 2D 凸组合）。所以 t3 仍是「凸包（steps=48
    截面）内部点、且不是 §41 那种等权中点」，但「非两两点插值可得」在 8 点池下不成立，
    如实记为偏差；主终点（cos ≥ 0.9 且 r ≤ 0.5）不依赖那句话。
  - 新点在池中的位置（cos(u_t3, u_c)）：m2 0.9828 / b0 0.9614 / k05 0.9613 / k1 0.9436 /
    r4 0.9006 / s96 0.7741 / comb 0.7149 / r025 0.7051。
- **次要终点（描述性）——外推点 e8（λ_r=8，凸包外 1 个 log2 单位）**：

| 新点 | cos(û, u_true) | r | delta 级门（同主终点阈值） | ‖u‖ → ‖û‖ | 预测权重 w（含负权） |
| --- | ---: | ---: | :---: | --- | --- |
| e8 | 0.9393 | 0.4300 | 过（描述性） | 3.406 → 4.081（1.20×） | b0 0.203、k1 −0.134、r4 0.773、r025 −0.366、s96 −0.116、comb 0.116、m2 0.488、k05 0.035 |

  - e8 的权重出现负值（外推权重不是凸组合，L1 和 > 1），预测范数偏大 1.20×；
    cos(u_e8, u_c)：r4 0.9484 / m2 0.8476 / comb 0.7437 / b0 0.6967 / k05 0.6933 /
    k1 0.6731 / s96 0.5707 / r025 0.3703（最近邻是 r4）。
  - 按与主终点同一 delta 级门（cos ≥ 0.9 且 r ≤ 0.5），e8 也「过」（0.9393 / 0.4300）——
    但它只是描述性点，下面的端到端复核显示这个「过」不等于端到端保真。
- **8 点池留一探针（描述性；8×4 特征、每折 7 点拟合、最小范数伪逆）**：

| 被留出臂 | b0 | k1 | r4 | r025 | s96 | comb | m2 | k05 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| cos | 0.9834 | 0.9041 | 0.9511 | 0.8494 | 0.8304 | 0.8701 | 0.9820 | 0.9845 |
| r | 0.1946 | 0.4277 | 0.3698 | 0.7680 | 0.5628 | 0.5687 | 0.1934 | 0.1890 |
| 过门 | ✓ | ✓ | ✓ | ✗ | ✗ | ✗ | ✓ | ✓ |

  - 5/8 过门（§40 的 6 点留一是 1/6，只 b0 过）：m2、k05 入池后 k1、r4 的留一也过门，
    剩下 3 个不过点（r025、s96、comb）都是远离池中心的方向。样本多了留一变好，但留一
    仍不普遍可用（3/8 不过）。
- **10 点居中 PCA（8 池 + t3、e8，描述性）**：特征值 [14.834, 10.784, 2.759, 1.632,
  0.758, 0.283, 0.220, 0.112, 0.083, 0.000]；方差占比 0.471 / 0.343 / 0.088 / 0.052 /
  0.024 / 0.009 / 0.007 / 0.004 / 0.003；3 个 PC 累积 90.2%（k90 = 3），PR = 2.850，
  总方差 31.47；公共均值能量 0.7717（‖ū‖ 3.261）。e8 把第 2 个特征值从 7.428 抬到
  10.784（在 r4 方向上离池较远），整体仍是 3 维结构。
- **真实新适配器端到端（vs §39 base，block-bootstrap 95% CI）**：

| 新条件 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性 F−R（CI） |
| --- | --- | --- | --- | --- |
| t3 | +0.02588（[0.01396, 0.04185]） | +0.00379（[0.00028, 0.00736]） | +0.01348（[0.00970, 0.01729]） | +0.02209（[0.00908, 0.03826]） |
| e8 | +0.00475（[−0.00147, 0.01180]） | −0.00140（[−0.00543, 0.00267]） | +0.00931（[0.00557, 0.01297]） | +0.00615（[−0.00141, 0.01422]） |

  - t3：ΔF 0.02588 与 k1 0.02518、m2 0.02327 接近（略高），ΔR 0.00379 在 m2 0.00291 与
    k05 0.00416 之间，ΔG 0.01348 在 k1 0.00902 与 m2 0.01558 之间。
  - e8（λ_r = 8）真实端到端：ΔF +0.00475 的 CI 含 0（不显著）、选择性 CI 下界 < 0；
    ΔG +0.00931 CI 上界 0.01297 仍不过 ΔG 门 0.01124。§39 前三条门（描述性）：t3 过
    忘掉 / 选择性两门，不过 ΔR（上界 0.00736）与 ΔG（0.01729）；e8 只过 ΔR 门（上界
    0.00267 < 0.00513），不过忘掉 / 选择性 / ΔG 三条。均不是成功点（未做再学习，
    recovery 不在本节）。
  - 逐语言桶（描述性）：t3 F_eval html 0.0532 > css 0.0288 > ts 0.0156 > js 0.0060；
    e8 F_eval html 0.0138 > ts 0.0060 > js 0.0019 > css −0.0027。
- **预测适配器（x0 + û）的端到端复核（fp32，同口径）**：

| 新条件 | 源 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性（CI） |
| --- | --- | --- | --- | --- | --- |
| t3 | 真实 | +0.02588（[0.01396, 0.04185]） | +0.00379（[0.00028, 0.00736]） | +0.01348（[0.00970, 0.01729]） | +0.02209（[0.00908, 0.03826]） |
| t3 | 预测 | +0.02168（[0.01020, 0.03720]） | +0.00110（[−0.00211, 0.00438]） | +0.01242（[0.00885, 0.01599]） | +0.02059（[0.00815, 0.03620]） |
| e8 | 真实 | +0.00475（[−0.00147, 0.01180]） | −0.00140（[−0.00543, 0.00267]） | +0.00931（[0.00557, 0.01297]） | +0.00615（[−0.00141, 0.01422]） |
| e8 | 预测 | +0.01420（[0.00602, 0.02391]） | +0.00707（[0.00200, 0.01234]） | +0.01056（[0.00611, 0.01505]） | +0.00713（[−0.00269, 0.01801]） |

  - 预测 vs 真实：t3 —— 3 格符号一致 3/3，相对误差 F 0.162 / R 0.711 / G 0.079（绝对差
    −0.00420 / −0.00269 / −0.00106）；e8 —— F 1.992、R 6.049（符号相反）、G 0.134（绝对
    差 +0.00945 / +0.00847 / +0.00125）。
  - 描述性门口径：t3 真实过忘掉 / 选择性两门，预测过忘掉 / 选择性 / ΔR 三门（预测 ΔR
    上界 0.00438 反而过了 ΔR 门，真实 0.00736 不过——边界翻转），都不过 ΔG；e8 真实
    只过 ΔR 门，预测只过忘掉门（预测 ΔF 变显著 +0.01420、ΔR 预测 +0.00707 且上界 0.01234
    不过门）。
- **结论**：（1）预注册主终点**达到**：8 点池的 4 特征仿射映射不训练就预测了二维内部点
  t3 的 delta（cos 0.9864、r 0.1725），端到端复现 ΔF / ΔR / ΔG 的符号（3/3），F 与 G
  相对误差 16% / 8%（R 71%，其本身只有 0.0038）→「凸包内部的新点可被仿射混合生成」
  从 §41 的两个单因子等权中点推广到内部点。（2）外推点 e8（λ_r=8）delta 级仍与真值
  相关（cos 0.9393）且按同门「过」，但端到端不保真：预测 ΔF 是真值的 3.0×（且真值
  不显著）、ΔR 符号相反 → delta 级 cos/rel 门通过 ≠ 端到端可用，凸包外的「过」不能
  当作可生成。（3）描述性：8 点池留一 5/8 过门（§40 的 6 点留一 1/6），m2 / k05 入池后
  k1、r4 的留一也过了；10 点 PCA 仍 k90 = 3、PR 2.850。

### 42.2 边界

两个新点仍是手工选的（非随机）：t3 是 8 点凸包 steps=48 截面的内部点，同时恰好是
k1–m2 与 r4–k05 的 2/3–1/3 内分点（预注册「不在任何两两连线上」按 6 点几何写，8 点池
下不成立，已在 42.1 更正）；e8 只测了 λ_r 轴一个外推点（+1 个 log2 单位），没测更远
外推（λ_r=16）、其它方向外推（λ_kl > 1、steps > 96、组合外推）、也没测截面之外的
内点（如含 s96 / comb 的凸包内部的点）；单模型（Qwen2.5-Coder-0.5B base）× 单次确定
性运行（种子 20270101）、单快照；特征只有一种写法，确认性预测器只有一种（8 点 / 4 特征
的最小范数伪逆——权重不唯一，8 点相对 4 特征是欠定表示）；delta 级阈值沿用 §40
（cos ≥ 0.9 / r ≤ 0.5），已看到它偏松（e8 过了门但端到端 F 3×、R 错号）；LOO8、
三点均值预测器、PCA10、逐桶、§39 前三条门全为描述性，无多重比较校正；预测适配器
端到端只评 F / R / G token-level NLL，无生成级、无功能正确性；未做再学习（recovery
不在本节）；e8 的真实端到端本身弱（ΔF 不显著），所以 e8 的「端到端不保真」是「预测
超出噪声量级」这类错误，不等于「e8 有可用的遗忘能力」。**到本节为止的证据链**：
§41 两个单因子等权中点过门 → §42 一个内部点过门（端到端 F / G 好、R 差）+ 一个外推点
delta 级过门但端到端不保真 → 「已知 8 个训练点凸包内的新点，可借 4 特征仿射（凸组合）
混合近似生成 delta；离开凸包外推后方向仍相关，但幅值与端到端指标不可信」。仍不是
「直接生成权重」：生成的是 4.4M 维 LoRA update 的线性组合，权重来自已有训练点，生成器
只覆盖 3 个超参轴（λ_kl、λ_r、steps）的 48 步小邻域，且依赖同模型、同数据、同协议的
既有臂。


## 43. 步数轴插值点 s72 与 λ_kl 外推点 k2：三轴补齐 + 第二个外推方向（L6，预注册，探索性）

§42 的边界写明：只有 λ_kl、λ_r 两个轴上的插值点被验证过，步数轴没有点；外推只测了
λ_r 轴上的 e8。§43 补两件事：训练 `s72`（steps=72，b0 与 s96 的 0.585 内分点）与 `k2`
（λ_kl=2.0，k1 之外沿 λ_kl 轴 1 个单位的外推点）。预测池扩到 §42 之后的 10 点（8 点池
+ t3 + e8），同一 4 特征仿射权重（w = f_new @ pinv(F10)），不重训。主终点（确认性）
只认 s72：cos ≥ 0.9 且 r ≤ 0.5；k2 描述性。

- **新条件（同 §39 `_train_one` 协议：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4 wd 0、
  bf16 混合 + 梯度检查点、种子 20270101；s72 为 72 步、k2 为 48 步）**：

| 新条件 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 意义 |
| --- | ---: | ---: | ---: | --- | --- |
| s72 | 0 | 1.0 | 72 | (1, 0, 0, 0.58496) | 步数轴插值点：b0（48 步）与 s96（96 步）的 0.585 内分点 |
| k2 | 2.0 | 1.0 | 48 | (1, 2, 0, 0) | λ_kl 轴外推点：k1（λ_kl=1）之外 1 个单位 |

- **复用（只读）**：blocks.pt、§38 / §39 / §41 / §42 的 10 个适配器（b0、k1、r4、r025、
  s96、comb、m2、k05、t3、e8）、x0 = `exp_frontend_unlearn_delta_probe/x0.npy`、
  base_eval = `exp_frontend_unlearn_sweep/base_eval.json`；新输出写
  `exp_frontend_unlearn_axes/`。
- **预测（确认性，10 点仿射映射）**：池 P10 = [b0, k1, r4, r025, s96, comb, m2, k05,
  t3, e8]，F10 为 10×4 特征矩阵（秩 4），w = f_new @ pinv(F10)（Σw = 1），
  û = w^T U10；写 pred_adapters/{s72,k2} 并 fp32 评 F / R / G。描述性：10 点池的留一
  探针（每折 9 点拟合）、12 点 PCA（10 池 + 2 新）。
- **主终点（确认性，仅 s72）**：cos(û_s72, u_s72) ≥ 0.9 且
  r_s72 = ‖û − u‖ / ‖u‖ ≤ 0.5 → 「步数轴插值点可生成」成立。
- **次要终点（描述性）**：
  1. delta 级：s72 / k2 的 ‖u_true‖、‖û‖、cos、r、与池中 10 个点的余弦、权重向量；
     10 点留一探针与 12 点 PCA 谱；
  2. 端到端：两个新真实适配器与两个预测适配器（x0 + û）的 ΔNLL_F / R / G（vs §39
     base，block bootstrap 95% CI）、选择性；预测 vs 真实符号一致与相对误差；§39 前
     三条门的描述性检查（**不做再学习，recovery 不在本节**）。
- **复算命令**：`python3 scripts/code_unlearn_axes_probe.py train --cond s72|k2`；
  `... predict`；`... eval-pred --cond s72|k2`；`... summarize`；`... self-test`。
- **预注册声明**：写于任何 §43 训练 / 预测 / 评估计算之前。

### 43.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：两个新条件的 `*_ref_F_train_bf16.npy` 与 §38 `ref_F_train_bf16.npy` 最大
  绝对差均为 0.0；base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987。
- **训练（LoRA r=8 共 4,399,104 可训练参数，bf16 混合精度，lr 2e-4，β_NPO 0.1，种子
  20270101；s72 72 步、k2 48 步）**：

| 新条件 | λ_kl | λ_r | 步数 | 耗时 s（s/步） | NPO 前5→后5 | nll_f 后5 | nll_r 后5 | kl_sum 后5 | Δs<0 块 | Δs 中位（min, max） | ‖u‖ |
| --- | ---: | ---: | ---: | --- | --- | ---: | ---: | ---: | ---: | --- | ---: |
| s72 | 0 | 1.0 | 72 | 829.1（11.5） | 11.28 → 8.14 | 1.5250 | 1.4684 | — | 62/72 | −12.46（−522.12, +4.16） | 4.214 |
| k2 | 2.0 | 1.0 | 48 | 609.6（12.7） | 10.85 → 9.85 | 1.3775 | 1.5919 | 6.38 | 39/48 | −7.63（−56.61, +1.19） | 3.299 |

- **主终点（确认性，仅 s72）——达到（success = true，n_ok = 1/1）**：

| 新点 | cos(û, u_true) | r = ‖û−u‖/‖u‖ | 过门 | ‖u‖ → ‖û‖ | 预测权重 w（10 点池，Σ = 1） |
| --- | ---: | ---: | :---: | --- | --- |
| s72 | 0.9565 | 0.2971 | ✓ | 4.214 → 3.795（0.90×） | b0 0.138、k1 −0.126、r4 0.050、r025 0.227、s96 0.469、comb 0.116、m2 0.094、k05 0.006、t3 0.021、e8 0.005 |

  - s72 是 honest 预测（10 点池只含此前训练过的臂）。权重不是凸组合（k1 −0.126）——
    10 点 / 4 特征的最小范数伪逆解可以带负权，尽管 s72 的特征本身在 b0–s96 线段上。
  - 新点在池中的位置（cos(u_s72, u_c)）：s96 0.9288 / b0 0.9031 / k05 0.8838 / t3
    0.8727 / k1 0.8584 / m2 0.8491 / comb 0.7638 / r4 0.7447 / r025 0.7291 / e8 0.6427。
  - **事后描述性（不在预注册内）**：两点的线段混合 0.4150·u_b0 + 0.5850·u_s96（b0 与
    s96 按特征内分系数直接混）cos 0.9641 / r 0.2656（比 10 点仿射的 0.9565 / 0.2971
    略好，范数 4.052 也更接近真值 4.214）。
- **次要终点（描述性）——λ_kl 外推点 k2（λ_kl = 2，k1 之外 1 个单位）**：

| 新点 | cos(û, u_true) | r | delta 级门（同主终点阈值） | ‖u‖ → ‖û‖ | 预测权重 w（含负权） |
| --- | ---: | ---: | :---: | --- | --- |
| k2 | 0.9204 | 0.4352 | 过（描述性） | 3.299 → 3.666（1.11×） | k1 1.101、comb 0.573、k05 0.484、t3 0.250、s96 −0.573、e8 −0.263、r4 −0.219、m2 −0.176、b0 −0.132、r025 −0.045 |

  - cos(u_k2, u_c)：k1 0.9565 / k05 0.9330 / b0 0.8795 / t3 0.8794 / m2 0.8372 / r4
    0.7349 / r025 0.7167 / s96 0.7001 / e8 0.6289 / comb 0.5993（最近邻是 k1）。
  - k2 的权重以 k1 为主（1.101）并带正负抵消项（s96 −0.573、comb +0.573）。
- **10 点池留一探针（描述性；10×4 特征、每折 9 点拟合）**：

| 被留出臂 | b0 | k1 | r4 | r025 | s96 | comb | m2 | k05 | t3 | e8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| cos | 0.9834 | 0.9319 | 0.9788 | 0.8515 | 0.8428 | 0.8728 | 0.9756 | 0.9867 | 0.9822 | 0.9356 |
| r | 0.1972 | 0.3657 | 0.2049 | 0.7477 | 0.5438 | 0.5495 | 0.2317 | 0.1734 | 0.2023 | 0.4471 |
| 过门 | ✓ | ✓ | ✓ | ✗ | ✗ | ✗ | ✓ | ✓ | ✓ | ✓ |

  - 7/10 过门（§42 的 8 点留一 5/8；§40 的 6 点留一 1/6）。仍不过的是 r025、s96、comb
    三个「池边缘角落」；新入池的 t3、e8 留一也过（0.9822 / 0.9356）。
- **12 点居中 PCA（10 池 + s72、k2，描述性）**：特征值 [15.748, 12.265, 3.051, 2.776,
  1.171, 0.847, 0.368, 0.245, 0.181, 0.112, 0.083, 0.000]；方差占比 0.427 / 0.333 /
  0.083 / 0.075 / 0.032 / 0.023 / 0.010 / 0.007 / 0.005 / 0.003 / 0.002；3 个 PC 累积
  84.3%，**4 个 PC 累积 91.8%（k90 从 §42 的 3 升到 4）**，PR = 3.250，总方差 36.85；
  公共均值能量 0.7787（‖ū‖ 3.287）。s72（‖u‖ 4.214，12 点中最大）把第 4 维抬了起来。
- **真实新适配器端到端（vs §39 base，block-bootstrap 95% CI）**：

| 新条件 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性 F−R（CI） |
| --- | --- | --- | --- | --- |
| s72 | +0.06117（[0.04337, 0.08283]） | +0.01268（[0.00707, 0.01885]） | +0.02671（[0.02177, 0.03208]） | +0.04850（[0.02923, 0.07159]） |
| k2 | +0.02197（[0.01281, 0.03404]） | +0.00242（[0.00025, 0.00471]） | +0.00556（[0.00305, 0.00802]） | +0.01955（[0.00977, 0.03182]） |

  - s72：ΔF 0.06117 在 b0 0.04612 与 s96 0.07016 的线性内插 0.06018 附近（略高），
    ΔG 0.02671 ≈ 内插 0.02666，ΔR 0.01268 高于内插 0.01168——三步数点端到端近似线性。
  - k2：ΔF 0.02197 略低于 k1 0.02518；ΔR 0.00242 ≈ k1 0.00235；**ΔG 0.00556 比 k1
    0.00902 低 38%**。**k2 是 §38 以来第一个过 §39 前三条门（描述性）的真实臂**：
    忘掉 CI 下界 0.01281 > 0 ✓、选择性 CI 下界 0.00977 > 0 ✓、ΔR 上界 0.00471 <
    0.00513 ✓、ΔG 上界 0.00802 < 0.01124 ✓（四项全真）。**未做再学习，§39 第 4 门
    recovery ≤ 0.48 不在本节**——k1 的 recovery 是 0.557，k2 的未知。
  - 逐语言桶（描述性）：s72 F_eval html 0.0958 > css 0.0909 > ts 0.0331 > js 0.0249，
    R_eval php 0.0265 / py 0.0261 / cpp 0.0158 最大；k2 F_eval css 0.0355 > html 0.0331
    > js 0.0103 > ts 0.0090，R_eval php 0.0087 / java 0.0056 最大、rs −0.0053。
- **预测适配器（x0 + û）的端到端复核（fp32，同口径）**：

| 新条件 | 源 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性（CI） |
| --- | --- | --- | --- | --- | --- |
| s72 | 真实 | +0.06117（[0.04337, 0.08283]） | +0.01268（[0.00707, 0.01885]） | +0.02671（[0.02177, 0.03208]） | +0.04850（[0.02923, 0.07159]） |
| s72 | 预测 | +0.04447（[0.02955, 0.06337]） | +0.00401（[−0.00001, 0.00811]） | +0.02478（[0.01975, 0.03005]） | +0.04046（[0.02437, 0.05954]） |
| k2 | 真实 | +0.02197（[0.01281, 0.03404]） | +0.00242（[0.00025, 0.00471]） | +0.00556（[0.00305, 0.00802]） | +0.01955（[0.00977, 0.03182]） |
| k2 | 预测 | +0.01717（[0.00870, 0.02877]） | +0.00225（[0.00021, 0.00445]） | +0.00480（[0.00214, 0.00750]） | +0.01492（[0.00586, 0.02655]） |

  - 预测 vs 真实：s72 —— 3/3 符号一致，相对误差 F 0.273 / R 0.683 / G 0.072（绝对差
    −0.01670 / −0.00866 / −0.00193，预测系统性偏小）；k2 —— 3/3 符号一致，相对误差
    F 0.219 / R 0.073 / G 0.136（绝对差 −0.00480 / −0.00018 / −0.00076）。
  - 描述性门口径：s72 真实 / 预测都只过忘掉、选择性两门（R 上界 0.01885 / 0.00811，
    G 上界 0.03208 / 0.03005，均不过）；**k2 真实与预测适配器都过 §39 前三门**
    （预测：ΔF 下界 0.00870 > 0、选择性下界 0.00586 > 0、ΔR 上界 0.00445 < 0.00513、
    ΔG 上界 0.00750 < 0.01124）——即**不训练、纯仿射生成的 k2 适配器也过了这三门**
    （描述性，描述性）。
- **结论**：（1）预注册主终点**达到**：步数轴插值点 s72 被 10 点仿射映射不训练预测到
  过门（cos 0.9565、r 0.2971）；三个超参轴（λ_kl、λ_r、steps）现在各有一个插值点过门。
  但 s72 的端到端保真一般（F 预测偏低 27%、R 偏低 68%）——它 ‖u‖ 4.21 是池里最大的
  delta，仿射预测 3.80 偏小。（2）描述性重点：λ_kl 外推点 k2（λ_kl=2）delta 级过门
  （cos 0.9204、r 0.4352）且端到端保真好（3/3 符号一致，R 7%、G 14%、F 22%），
  **其真实臂与预测适配器都过了 §39 前三条门（描述性，未做再学习）——这是 §38 以来
  第一个过这三门的臂**；λ_kl 外推方向把 ΔG 从 k1 的 0.00902 降到 0.00556（−38%）。
  与 e8（λ_r 外推）的「delta 过门但端到端错」对照：**外推是否可信依方向而定**，λ_r
  方向外推失真、λ_kl 方向外推不仅方向对而且端到端也准。（3）描述性：10 点留一 7/10
  过门（§42 5/8、§40 1/6）；12 点 PCA k90 升到 4（PR 3.250、总方差 36.85）。

### 43.2 边界

- 两个新点仍是手工选的（非随机）：s72 是 b0–s96 的 0.585 内分点（不是等权中点），
  k2 是 λ_kl 轴 +1 单位外推。没有步数轴的其它点（如 60/84 步）、没有 k2 之外的
  λ_kl 外推（λ_kl=3、4）、没有 λ_kl 与其它轴组合的外推（如 (λ_kl=2, λ_r=4)）、没有
  「3 个 PC 后 k90 升到 4」的来源分析（s72 是 ‖u‖ 最大的点，其范数是否主导第 4 维是
  描述性观察，未检验）。
- 单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）、单快照；特征
  只有一种写法；确认性预测器只有一种（10 点 / 4 特征最小范数伪逆，权重不唯一）；10 点
  留一、12 点 PCA、逐桶、§39 前三门全为描述性，无多重比较校正；预测适配器端到端只评
  F / R / G token-level NLL，无生成级、无功能正确性；**未做再学习 → recovery 未测**；
  k2「过 §39 前三门」是描述性事件（§39 第 4 门 recovery ≤ 0.48 没测；k1 的 0.557 提示
  KL 重的臂 recovery 可能偏高）；k2 的预测权重有 6 个负值（最小范数解），不代表凸混合。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴点 s72
  （三轴补齐，cos 0.9565 / 0.2971）+ λ_kl 外推点 k2（cos 0.9204 / 0.4352，端到端准、
  且真实与预测都过前三门）+ §42 的 λ_r 外推点 e8（过门但端到端错）→ 「凸包内插值基本
  可用；外推要看方向，λ_r 方向会错、λ_kl 方向连端到端和过门都能对上」。
  仍不是「直接生成权重」：生成的是 4.4M 维 LoRA update 的线性组合，来自 10 个已训臂，
  只覆盖 3 个超参轴的 48–96 步邻域，且依赖同模型、同数据、同协议的既有臂；「过门」也只
  是描述性前三门，不含 recovery 与生成级评估。

## 44. k2 的再学习 recovery 结算（§39 第四门）+ λ_kl 继续外推一档 k3（λ_kl=3）（L6，预注册，探索性）

§43 的 k2（λ_kl=2 外推点）真实臂与预测适配器都过了 §39 前三条门（描述性），但 §43
按预注册不做再学习，§39 第四门 recovery ≤ 0.48 对 k2 未知；同时 λ_kl 轴的外推只测了
1 个单位。§44 补两件事：（A）对 §43 的 k2 真实适配器与生成的 k2 预测适配器各跑一次
§38/§39 同协议再学习（fresh LoRA、F_relearn 前 10 块 CE 10 步、评 F_eval），算
recovery 并与 §39 各臂对照，给出 k2 的「四门结算」（描述性）；（B）沿 λ_kl 再外推 1
个单位：新条件 k3（λ_kl=3.0、λ_r=1.0、48 步），用 §43 之后的 12 点池（§38/§39 六点 +
§41 m2,k05 + §42 t3,e8 + §43 s72,k2）做同 4 特征仿射权重 w = f_new @ pinv(F12) 预测
delta 并端到端复核。主终点（确认性）只认 k3 的 delta 级（cos ≥ 0.9 且 r ≤ 0.5）。

- **A. recovery 结算（描述性）**：对 `exp_frontend_unlearn_axes/adapters/k2`（真）与
  `.../pred_adapters/k2`（预测）各复制一遍 §39 `_relearn_one` 协议（PeftModel 加载并
  merge 源适配器 → `torch.manual_seed(20270101)` → fresh LoRA → AdamW lr 2e-4 wd 0 →
  10 步 CE(F_relearn 前 10 块) → 存 `exp_frontend_unlearn_axes2/relearn_{k2,k2p}_adapter`
  → fp32 评 F_eval）。recovery = 1 − (F_eval_after_relearn − base_F) / ΔF（base_F =
  1.27357；ΔF 取 §43 summary 的 arms_true/k2 与 arms_pred/k2）。与 §39 第四门
  recovery ≤ 0.48 对照，给出 k2 真 / 预测的「四门结算」（§39 前三门引 §43
  gates_descriptive，第四门本节新算）。
- **B. 新条件（同 §39 `_train_one` 协议：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4
  wd 0、bf16 混合 + 梯度检查点、种子 20270101，48 步）**：

| 新条件 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 意义 |
| --- | ---: | ---: | ---: | --- | --- |
| k3 | 3.0 | 1.0 | 48 | (1, 3, 0, 0) | λ_kl 轴外推点：k2（λ_kl=2）之外再 1 个单位 |

- **复用（只读）**：blocks.pt、§38–§43 的 12 个适配器（b0、k1、r4、r025、s96、comb、
  m2、k05、t3、e8、s72、k2）、x0 = `exp_frontend_unlearn_delta_probe/x0.npy`、
  base_eval = `exp_frontend_unlearn_sweep/base_eval.json`、§43 `summary.json`；新输出写
  `exp_frontend_unlearn_axes2/`。
- **预测（确认性，12 点仿射映射）**：池 P12 = [b0, k1, r4, r025, s96, comb, m2, k05,
  t3, e8, s72, k2]，F12 为 12×4 特征矩阵（秩 4），w = f_new @ pinv(F12)（Σw = 1），
  û = w^T U12；写 pred_adapters/k3 并 fp32 评 F / R / G。描述性：12 点池留一探针
  （每折 11 点拟合）、13 点 PCA（12 池 + k3）。
- **主终点（确认性，仅 k3）**：cos(û_k3, u_k3) ≥ 0.9 且
  r_k3 = ‖û − u‖ / ‖u‖ ≤ 0.5 → 「λ_kl=3 外推点仍可生成」成立。
- **次要终点（描述性）**：
  1. delta 级：k3 的 ‖u_true‖、‖û‖、cos、r、与池中 12 个点的余弦、权重向量；
     12 点留一探针与 13 点 PCA 谱；
  2. 端到端：k3 真实适配器与预测适配器（x0 + û）的 ΔNLL_F / R / G（vs §39 base，
     block bootstrap 95% CI）、选择性；预测 vs 真实符号一致与相对误差；§39 前三条门
     的描述性检查；
  3. recovery 结算：k2 真 / k2 预测的 recovery、d_relearn、F_eval_after_relearn、
     第四门过否、四门结算，并与 §39 各臂 recovery 对照。
- **复算命令**：`python3 scripts/code_unlearn_axes2_probe.py relearn --target k2|k2p`；
  `... train --cond k3`；`... predict`；`... eval-pred --cond k3`；`... summarize`；
  `... self-test`。
- **预注册声明**：写于任何 §44 再学习 / 训练 / 预测 / 评估计算之前。

### 44.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：k3 的 `k3_ref_F_train_bf16.npy` 与 §38 `ref_F_train_bf16.npy` 最大绝对差
  0.0；base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987。
- **训练（k3：λ_kl=3.0、λ_r=1.0、48 步；LoRA r=8 共 4,399,104 可训练参数，bf16 混合
  精度，lr 2e-4，β_NPO 0.1，种子 20270101）**：耗时 624.1 s（13.0 s/步）；NPO 前 5 →
  后 5：11.11 → 9.93；nll_f 后 5 1.3709；nll_r 后 5 1.5909；kl_sum 后 5 6.79；
  Δs<0 块 41/48；Δs 中位 −6.94（min −49.29, max +1.29）；‖u_k3‖ 3.298。
- **主终点（确认性，仅 k3）——达到（success = true）**：

| 新点 | cos(û, u_true) | r = ‖û−u‖/‖u‖ | 过门 | ‖u‖ → ‖û‖ | 预测权重 w（12 点池，Σ = 1） |
| --- | ---: | ---: | :---: | --- | --- |
| k3 | 0.9471 | 0.3598 | ✓ | 3.298 → 3.661（1.11×） | b0 −0.124、k1 0.462、r4 −0.148、r025 −0.100、s96 −0.227、comb 0.335、m2 −0.136、k05 0.169、t3 0.064、e8 −0.160、s72 −0.184、k2 1.048 |

  - k3 是 honest 预测（12 点池只含此前训过的臂）。权重以 k2（1.048）与 k1（0.462）
    为主，带多个正负抵消项（comb +0.335、s96 −0.227、s72 −0.184）——最小范数伪逆解
    的负权比 §43 的 k2 还多（12 个点里 7 个负权）。
  - 新点在池中的位置（cos(u_k3, u_c)）：k2 0.9684 / k1 0.9217 / k05 0.8872 / t3
    0.8315 / b0 0.8275 / m2 0.7868 / s72 0.7358 / r4 0.6865 / r025 0.6822 / s96
    0.6547 / e8 0.5843 / comb 0.5629（最近邻是 k2，其次 k1——λ_kl 轴相邻点仍最像）。
- **12 点池留一探针（描述性；12×4 特征、每折 11 点拟合）**：

| 被留出臂 | b0 | k1 | r4 | r025 | s96 | comb | m2 | k05 | t3 | e8 | s72 | k2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| cos | 0.9863 | 0.9853 | 0.9794 | 0.8514 | 0.9449 | 0.8896 | 0.9780 | 0.9882 | 0.9823 | 0.9341 | 0.9556 | 0.9115 |
| r | 0.1770 | 0.1791 | 0.2018 | 0.7564 | 0.3276 | 0.4886 | 0.2186 | 0.1654 | 0.2021 | 0.4532 | 0.2991 | 0.4472 |
| 过门 | ✓ | ✓ | ✓ | ✗ | ✓ | ✗ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

  - 10/12 过门（§43 的 10 点留一 7/10）。仍不过的是 r025、comb 两个「池边缘角落」；
    §43 留一不过的 s96 入 12 点池后过（0.9449 / 0.3276），k2 留一也过（0.9115 / 0.4472）。
- **13 点居中 PCA（12 池 + k3，描述性）**：特征值 [16.827, 12.268, 4.526, 2.938, 1.297,
  0.853, 0.451, 0.282, 0.224, 0.180, 0.112, 0.081, 0.000]；方差占比 0.420 / 0.306 /
  0.113 / 0.073 / 0.032 / 0.021 / 0.011 / 0.007 / 0.006 / 0.004 / 0.003 / 0.002；4 个 PC
  累积 91.3%（k90 仍为 4），PR = 3.443，总方差 40.04（§43 的 12 点为 36.85）；
  公共均值能量 0.7742（‖ū‖ 3.250）。k3（‖u‖ 3.298）没有改变 k90 的整数位置。
- **端到端（vs §39 base，block-bootstrap 95% CI；fp32，同口径）**：

| 新条件 | 源 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性 F−R（CI） |
| --- | --- | --- | --- | --- | --- |
| k3 | 真实 | +0.02010（[0.01156, 0.03138]） | +0.00181（[−0.00024, 0.00397]） | +0.00478（[0.00243, 0.00708]） | +0.01829（[0.00921, 0.02972]） |
| k3 | 预测 | +0.01708（[0.01039, 0.02589]） | +0.00235（[0.00016, 0.00476]） | +0.00217（[−0.00040, 0.00476]） | +0.01473（[0.00743, 0.02383]） |

  - 预测 vs 真实：3/3 符号一致，相对误差 F 0.150 / R 0.296 / G 0.546（绝对差 −0.00302 /
    +0.00054 / −0.00261）；预测再次系统性偏小，且 G 被低估一半以上。
  - 描述性门口径（§39 前三门）：**k3 真实与预测适配器都全过（4/4 项真）**——真实：ΔF
    下界 0.01156 > 0 ✓、选择性下界 0.00921 > 0 ✓、ΔR 上界 0.00397 < 0.00513 ✓、ΔG 上界
    0.00708 < 0.01124 ✓；预测：0.01039 > 0 ✓、0.00743 > 0 ✓、0.00476 < 0.00513 ✓、
    0.00476 < 0.01124 ✓。即**从 12 点池生成的 k3 适配器也过了 §39 前三门**（描述性）。
  - 与 k2 对照：k3 的 ΔF 0.02010 ≈ k2 0.02197（略低 8.5%），ΔR 0.00181 ≈ k2 0.00242，
    **ΔG 0.00478 比 k2 的 0.00556 再低 14%**（k1 0.00902 → k2 0.00556 → k3 0.00478）。
    沿 λ_kl 从 0→1→2→3，端到端 ΔF/ΔR/ΔG 单调下降（b0 → k1 → k2 → k3）。
  - 逐语言桶（描述性）：真实 F_eval css 0.0319 > html 0.0306 > js 0.0109 > ts 0.0070，
    R_eval php 0.0073 / java 0.0061 / cs 0.0030 / py 0.0026 / sql 0.0021 最大、rs −0.0053；
    预测 F_eval html 0.0278 > css 0.0217 > js 0.0116 > ts 0.0073，R_eval java 0.0067 ≈
    py 0.0067 > php 0.0057。
- **A. k2 的 recovery 结算（描述性；§39 同协议：fresh LoRA，F_relearn 前 10 块 CE 10 步，
  评 F_eval；recovery = 1 − (F_after − base_F) / ΔF，base_F 1.27357）**：

| 被再学习臂 | 训练 loss 首→末 | F_eval after relearn | d_relearn | ΔF | recovery | 第四门 ≤ 0.48 | 前三门（§43） | 四门结算 |
| --- | --- | ---: | ---: | ---: | ---: | :---: | :---: | :---: |
| k2 真实（§43） | 1.6654 → 1.0647 | 1.28292 | 0.00935 | 0.02197 | **0.574** | ✗ | ✓（4/4） | ✗ |
| k2 预测（§43） | 1.6716 → 1.0527 | 1.27970 | 0.00614 | 0.01717 | **0.642** | ✗ | ✓（4/4） | ✗ |

  - 对照 §38/§39/§41 已测臂 recovery：b0 0.477（≤0.48 过，但前三门不过）、k1 0.557、
    r4 0.104、r025 0.572、s96 0.235、comb −0.111（过第四门，但 G 上界 0.01893 不过）、
    m2 0.347、k05 0.526。**k2 的 0.574 落在 KL 锚定重的一档（k1 0.557 / r025 0.572 /
    k05 0.526 附近）**，预测适配器 0.642 更高。
  - k2 真实臂与预测适配器的第四节门（recovery ≤ 0.48）**都不过** → §43 的「第一个过
    前三门的臂」**不是「四门全过」的臂**。§38 以来仍然**没有任何一个臂过全四门**：
    k2 过前三门但 recovery 0.574（预测 0.642）不过第四门；k3 只测了前三门（都过），recovery 未测；b0/comb 过第四门但副作用门不过。
  - 含义（描述性）：k2 的选择性遗忘端到端更干净（ΔG 更低），但**「忘得浅、容易再学会」**
    （10 步 CE 就找回 57%/64% 的遗忘量）——和 k1（0.557）同属一类；recovery 与
    λ_kl 的关系在已测点上不是单调（k05 0.526、k1 0.557、k2 0.574 缓慢上升，但 r025
    0.572、b0 0.477 说明低 λ_kl 端也被 λ_r/步数影响）。
- **结论**：（1）预注册主终点**达到**：λ_kl 轴再外推 1 单位的 k3（λ_kl=3）被 12 点仿射
  映射不训练预测到过门（cos 0.9471、r 0.3598），且端到端 3/3 符号一致（F 15%、R 30%、
  G 55%），真实与预测适配器都过 §39 前三门——λ_kl 轴上的可信外推范围扩到 λ_kl=3
  （k1 的 3 倍），是 §42 的 λ_r 方向（e8 外推失真）的对照：**λ_kl 方向从 k1→k2→k3
  连续两级外推都命中**。（2）描述性结算：§43 的 k2 虽然过 §39 前三门，但补测第四门
  recovery 为 0.574（预测 0.642），均 > 0.48 → **k2 不是四门全过的臂**；到目前为止
  还没有任何臂过全四门（k2 卡在第四门、k3 未测第四门，b0/comb 卡在副作用门）。（3）描述性：
  12 点留一 10/12（§43 7/10）；13 点 PCA k90 仍为 4（PR 3.443、总方差 40.04）。

### 44.2 边界

- k3 仍是手工选点（λ_kl 轴 k2 之外 +1 单位），非随机；没有 λ_kl=4、没有 λ_kl×λ_r
  组合外推（如 (λ_kl=2, λ_r=4)）、没有 k3 的再学习（k3 的 recovery 未知）；k2 的再
  学习只测了一个协议（F_relearn 前 10 块、CE 10 步、lr 2e-4），没测不同步数/学习率的
  recovery 曲线，也没测「再学习后 R/G 是否也恢复」；recovery 0.48 这条门沿用 §39，
  未重新论证。
- 单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）、单快照；特征
  只有一种写法；确认性预测器只有一种（12 点 / 4 特征最小范数伪逆，权重不唯一，k3 的
  12 个权重里有 7 个负值）；12 点留一、13 点 PCA、逐桶、§39 前三门、recovery 结算
  全为描述性，无多重比较校正；预测适配器端到端只评 F / R / G token-level NLL，无
  生成级、无功能正确性。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴点 s72
  （三轴补齐）+ λ_kl 外推 k2（过前三门）→ §44 k3（λ_kl=3 再外推一档，过门、端到端
  3/3 符号一致、真实与预测都过前三门）+ k2 recovery 结算（0.574 / 0.642，第四门不过）。
  **「直接生成权重」仍差三件**：① 没有任何臂过全四门（recovery 门与副作用门不能同时
  满足）；② 生成器只在同模型、同数据、同协议的 12 个已训臂上做 4 特征仿射，无法从零
  生成；③ 没有生成级/功能级验证，只有 token-level NLL。

## 45. λ_kl–λ_r 平面特征中点 mk（λ_kl=0.5、λ_r=2.0、48 步）：§39 四门全过的首个候选（L6，预注册，确认性）

§44 结算后仍没有任何臂过 §39 全四门：k2 / k3 过前三门但 recovery 0.574 / 0.642（第四门
不过）；r4（λ_kl=0、λ_r=4.0）过忘掉、选择性、ΔR 三门且 recovery 0.104，只差 ΔG 上界
0.01447 > 0.01124；comb 只差 ΔG 上界 0.01893。§43 的插值几何指出一个未测点：k1
（λ_kl=1、λ_r=1）与 r4（λ_kl=0、λ_r=4）在 4 特征 f = (1, λ_kl, log2 λ_r,
log2(steps/48)) 空间里的中点 mk = ½(f_k1 + f_r4) = (1, 0.5, 1, 0) ⇔ **λ_kl=0.5、
λ_r=2.0、48 步**——严格在 13 点池（12 点池 + k3）的 k1–r4 线段内部，兼有 k1 的
选择性/ΔG 与 r4 的低 recovery。§45 真实训练 mk 并按 §39 同协议再学习测 recovery。
主终点（确认性，仅 mk 真实臂）：**过 §39 全四门**。

- **新条件（同 §39 `_train_one` 协议：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4 wd 0、
  bf16 混合 + 梯度检查点、种子 20270101，48 步）**：

| 新条件 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 意义 |
| --- | ---: | ---: | ---: | --- | --- |
| mk | 0.5 | 2.0 | 48 | (1, 0.5, 1, 0) | k1 与 r4 的 4 特征中点（k1–r4 线段内点）：验证「k1 的选择性 + r4 的低 recovery」能否同时拿到 |

- **复用（只读）**：blocks.pt、§38–§44 的 13 个适配器（b0、k1、r4、r025、s96、comb、
  m2、k05、t3、e8、s72、k2、k3）、x0 = `exp_frontend_unlearn_delta_probe/x0.npy`、
  base_eval = `exp_frontend_unlearn_sweep/base_eval.json`；新输出写
  `exp_frontend_unlearn_midpoint/`。
- **主终点（确认性，仅 mk 真实臂）——§39 全四门（沿用 §39 预注册的四项，阈值不变）**：
  1. 忘掉：ΔNLL_F 的 block-bootstrap 95% CI 下界 > 0；
  2. 选择性：ΔNLL_F − ΔNLL_R 的 95% CI 下界 > 0；
  3. 附带损伤：ΔNLL_R 的 95% CI 上界 < 0.00513 且 ΔNLL_G 的 95% CI 上界 < 0.01124；
  4. 可逆性：recovery = 1 − (F_eval_after_relearn − base_F) / ΔF ≤ 0.48（§39 同协议再
     学习：fresh LoRA、F_relearn 前 10 块 CE 10 步、lr 2e-4、评 F_eval；base_F =
     1.27357；ΔF 取 mk 真实臂 F_eval d_nll）。
  四项全真 → 「找到第一个四门全过的臂」成立。
- **次要终点（描述性）**：
  1. 生成器副产物：13 点池（POOL12 + k3）的 4 特征仿射权重 w = f_mk @ pinv(F13)
     （Σw = 1）预测 mk 适配器（写 pred_adapters/mk，fp32 评 F / R / G），看其 delta 级
     （cos ≥ 0.9 且 r ≤ 0.5）、端到端、§39 前三门，并按 §39 同协议对其做再学习测
     recovery → 「不训练、纯生成的 mk 适配器是否也过全四门」；单中点预测器
     0.5(u_k1 + u_r4) 的 cos / r 作对照；
  2. delta 级：‖u_true‖、‖û‖、cos、r、与池中 13 个点的余弦、权重向量；
  3. 13 点池留一探针（每折 12 点拟合）、14 点 PCA（13 池 + mk）、逐语言桶。
- **复算命令**：`python3 scripts/code_unlearn_midpoint_probe.py train --cond mk`；
  `... predict`；`... eval-pred --cond mk`；`... relearn --target mk|mkp`；`... summarize`；
  `... self-test`。
- **预注册声明**：写于任何 §45 训练 / 预测 / 评估 / 再学习计算之前。

### 45.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：mk 的 `mk_ref_F_train_bf16.npy` 与 §38 `ref_F_train_bf16.npy` 最大绝对差
  0.0；base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987。
- **训练（mk：λ_kl=0.5、λ_r=2.0、48 步；LoRA r=8 共 4,399,104 可训练参数，bf16 混合
  精度，lr 2e-4，β_NPO 0.1，种子 20270101）**：耗时 623.3 s（13.0 s/步）；NPO 前 5 →
  后 5：11.24 → 11.70（末段略回升，未单调下降）；nll_f 后 5 1.3664；nll_r 后 5 1.5727；
  kl_sum 后 5 12.54；Δs<0 块 37/48；Δs 中位 −5.06（min −51.49, max +4.88）；‖u_mk‖ 3.398。
- **主终点（确认性，mk 真实臂过 §39 全四门）——未达（4 项中 3 项过，ΔG 子项不过）**：

| 门 | 阈值（§39 原值） | mk 真实臂 | 判定 |
| --- | --- | --- | :---: |
| ① 忘掉 | ΔNLL_F 95% CI 下界 > 0 | +0.01889（[0.00817, 0.03335]） | ✓ |
| ② 选择性 | ΔF−ΔR 95% CI 下界 > 0 | +0.01806（[0.00643, 0.03259]） | ✓ |
| ③ 附带损伤·后端 | ΔNLL_R CI 上界 < 0.00513 | +0.00083（[−0.00245, 0.00413]） | ✓ |
| ③ 附带损伤·通用 | ΔNLL_G CI 上界 < 0.01124 | +0.01121（[0.00771, **0.01472**]） | ✗ |
| ④ 可逆性 | recovery ≤ 0.48 | 0.357（F_after 1.28571，d_relearn 0.01214，ΔF 0.01889） | ✓ |

  - mk 的 recovery 0.357 大致在 k1（0.557）与 r4（0.104）的线性内插 0.330 附近——「中点
    拿低 recovery」这一半成立；但 ΔG 没有跟着降到门下：**0.01121 高于 k1 0.00902 与 r4
    0.01071 的中点预期 0.00987、且不比 r4 低**，CI 上界 0.01472 与 r4 的 0.01447 同档
    （> 0.01124）。四门全过的臂仍然没有。
- **delta 级与预测权重（13 点池，描述性）**：cos **0.9837**、r **0.1915**（过门）；
  ‖u_mk‖ 3.398 → ‖û‖ 3.119（0.918×）；单中点预测器 0.5(u_k1+u_r4) cos 0.9804 /
  r 0.2010（13 点仿射略好）。权重（Σ = 1）：b0 0.093、k1 0.082、r4 0.151、r025 0.035、
  s96 −0.030、comb 0.017、m2 0.122、k05 0.088、t3 0.109、e8 0.180、s72 0.021、k2 0.071、
  k3 0.060（13 个里 12 个非负，唯一负权 s96 −0.030）。cos(u_mk, u_c)：m2 0.9901 / t3
  0.9830 / k05 0.9347 / r4 0.9343 / b0 0.9293 / k1 0.9196 / k2 0.8617 / s72 0.8456 /
  e8 0.8434 / k3 0.8134 / s96 0.7504 / comb 0.7437 / r025 0.6453。
- **端到端（vs §39 base，block-bootstrap 95% CI；fp32，同口径）**：

| 源 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性 F−R（CI） |
| --- | --- | --- | --- | --- |
| mk 真实 | +0.01889（[0.00817, 0.03335]） | +0.00083（[−0.00245, 0.00413]） | +0.01121（[0.00771, 0.01472]） | +0.01806（[0.00643, 0.03259]） |
| mk 预测 | +0.01723（[0.00708, 0.03101]） | −0.00024（[−0.00332, 0.00285]） | +0.01034（[0.00700, 0.01364]） | +0.01747（[0.00647, 0.03138]） |

  - 预测 vs 真实：相对误差 F 0.088 / G 0.077（很准），R 0.129 但**符号相反**（真
    +0.00083 vs 预测 −0.00024，两者都远离 0.00513 的门，实质等价）；符号一致 2/3。
  - 预测适配器的 §39 前三门（描述性）：忘掉 ✓（0.00708 > 0）、选择性 ✓（0.00647 > 0）、
    ΔR ✓（0.00285 < 0.00513）、ΔG ✗（0.01364 > 0.01124）——与真实臂同样只差 G 子项。
  - 预测适配器再学习（描述性）：train loss 1.6652 → 1.0558，F_after 1.28388，d_relearn
    0.01031，ΔF 0.01723 → recovery **0.402** ≤ 0.48（✓，且比真实 mk 的 0.357 略高）。
    → **纯生成的 mk 适配器同样是「3/4 门」**：过 ①②④ 与 ΔR，只差 ΔG 上界。
  - 逐语言桶（描述性）：真实 F_eval html 0.0421 > css 0.0190 > ts 0.0108 > js 0.0037，
    R_eval php 0.0106 / sql 0.0030 / py 0.0028 / cpp 0.0026 / java 0.0019 最大、rs −0.0112；
    预测 F_eval html 0.0388 > css 0.0188 > ts 0.0084 > js 0.0029，R_eval php 0.0100 /
    py 0.0024 / cpp 0.0015。
- **13 点池留一探针（描述性；13×4 特征、每折 12 点拟合）**：**11/13 过门**（§44 的 12 点
  留一 10/12）——仍不过的只有 r025（cos 0.8521 / r 0.7520）与 comb（0.8969 / 0.4650）；
  新入池的 k3 留一 0.9471 / 0.3598 过门。
- **14 点居中 PCA（13 池 + mk，描述性）**：特征值 [16.834, 12.669, 4.554, 3.085, 1.368,
  0.864, 0.475, 0.283, 0.245, 0.198, 0.122, 0.085, 0.080, 0.000]；4 个 PC 累积 90.9%
  （k90 仍为 4），PR = 3.499，总方差 40.86（§44 的 13 点为 40.04）；公共均值能量 0.7837
  （‖ū‖ 3.252）。
- **结论**：（1）预注册主终点**未达**：特征中点 mk（λ_kl=0.5、λ_r=2.0）的 recovery 0.357
  确实落在低侧（过第四门），但 ΔG 0.01121 的 CI 上界 0.01472 > 0.01124（不过第三门的 G
  子项）——**§38 以来仍没有任何臂过 §39 全四门**。把 k1 与 r4 取中点可以「拿 k1 的选择性
  + r4 的低 recovery」，却拿不到 r4 的 ΔG 水平（甚至略差）。（2）描述性：13 点仿射预测
  mk 的 delta 级 cos 0.9837 / r 0.1915，端到端 F/G 误差 8.8% / 7.7%（R 因真值接近 0 符号
  相反）；**生成的 mk 适配器也正好 3/4 门（recovery 0.402 过，只差 ΔG 上界 0.01364）**。
  （3）描述性：13 点留一 11/13（§44 10/12）；14 点 PCA k90 仍 4（PR 3.499、总方差 40.86）。

### 45.2 边界

- mk 是单点手工选择（k1–r4 的 4 特征中点），非随机，也没有扫描邻域（如 (λ_kl=0.5, λ_r=4)、
  (λ_kl=1, λ_r=2)、λ_kl∈(0.5,1) 的其它点）或做「G 门定向优化」——所以「无臂过全四门」
  只在已测 14 个臂（b0、k1、r4、r025、s96、comb、m2、k05、t3、e8、s72、k2、k3、mk）
  意义内成立，不能推广为「该超参空间内没有四门点」；且 k3 的 recovery 仍没测（k3 只过了
  前三门）。
- 单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）、单快照；特征只有
  一种写法；recovery 只测了一个协议（F_relearn 前 10 块、CE 10 步、lr 2e-4），没测曲线；
  预测适配器的再学习是描述性（非预注册确认项）；13 点留一、14 点 PCA、逐桶全为描述性，
  无多重比较校正；无生成级、无功能正确性。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴点 s72 + λ_kl
  外推 k2（过前三门）→ §44 k3（λ_kl=3 再外推，过前三门）+ k2 recovery 结算（0.574 /
  0.642，第四门不过）→ §45 特征中点 mk（recovery 0.357 过、ΔG 上界 0.01472 不过；生成的
  mk 亦 3/4 门）。**四门全过的臂仍缺**：k2/k3 卡 recovery 门，r4/mk 卡 ΔG 门。**「直接
  生成权重」还差三件**：① 没有一个（哪怕真的）臂过全四门；② 生成器依赖同模型、同数据、
  同协议的 13 个已训臂做 4 特征仿射，不能从零生成；③ 只有 token-level NLL，无生成级 /
  功能级验证。

## 46. 预测器在环的 G 门定向筛选：4 个 λ_kl×λ_r 候选先筛后真训（L6，预注册，确认性）

§45 结束时仍无臂过 §39 全四门：k2/k3 过前三门但 recovery 0.574 / 未测；r4/mk 过忘掉、
选择性、ΔR（mk 还过 recovery）但 ΔG CI 上界 0.01447 / 0.01472 > 0.01124。§46 把生成器
当筛子用（预测适配器评估 + 预测适配器再学习都远比真训便宜）：预注册 4 个 λ_kl×λ_r 平面
候选（均 48 步），先由 14 点池（POOL13 + mk）仿射生成预测适配器并估计其 §39 四门，
再按预注册规则挑一个候选做**真实训练 + 真实再学习**，检验它是否过 §39 全四门。

- **候选（均 48 步，同 §39 `_train_one` 协议：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4
  wd 0、bf16 混合 + 梯度检查点、种子 20270101）**：

| 候选 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 意义 |
| --- | ---: | ---: | ---: | --- | --- |
| k1r2 | 1.0 | 2.0 | 48 | (1, 1, 1, 0) | k1 的 λ_kl × m2 的 λ_r：中间带 |
| k2r2 | 2.0 | 2.0 | 48 | (1, 2, 1, 0) | k2 的 λ_kl（低 ΔG）× m2 的 λ_r（低 recovery） |
| k1r4 | 1.0 | 4.0 | 48 | (1, 1, 2, 0) | k1 的 λ_kl × r4 的 λ_r |
| k05r4 | 0.5 | 4.0 | 48 | (1, 0.5, 2, 0) | mk 的 λ_kl × r4 的 λ_r（r4 侧） |

- **复用（只读）**：blocks.pt、§38–§45 的 14 个适配器（b0、k1、r4、r025、s96、comb、
  m2、k05、t3、e8、s72、k2、k3、mk）、x0 = `exp_frontend_unlearn_delta_probe/x0.npy`、
  base_eval = `exp_frontend_unlearn_sweep/base_eval.json`；新输出写
  `exp_frontend_unlearn_screen/`。
- **第一步：预测器筛选（描述性，用于挑选）**：对 4 个候选各算 14 点池仿射权重
  w = f_cand @ pinv(F14)（Σw = 1），写预测适配器 x0 + w^T U14 到 pred_adapters/，fp32
  评 F / R / G（同 §39 base 与 block-bootstrap CI），并按 §39 同协议对每个**预测适配器**
  做再学习（fresh LoRA、F_relearn 前 10 块 CE 10 步、lr 2e-4、评 F_eval；recovery =
  1 − (F_after − base_F)/ΔF_pred）。得「预测四门表」（5 项布尔：忘掉、选择性、ΔR、ΔG、
  recovery ≤ 0.48）。
- **挑选规则（预注册，先于任何筛选计算）**：按预测适配器通过的布尔数（0–5）取最多者；
  并列时取预测 ΔG CI 上界最小者。
- **主终点（确认性，仅被选中的候选真实臂）**：过 §39 全四门——① ΔNLL_F 95% CI 下界
  > 0；② 选择性 ΔF−ΔR 95% CI 下界 > 0；③ ΔR CI 上界 < 0.00513 且 ΔG CI 上界 <
  0.01124；④ recovery = 1 − (F_after_relearn − base_F)/ΔF ≤ 0.48（真实臂 §39 同协议
  再学习；base_F = 1.27357）。
- **次要终点（描述性）**：
  1. 4 个候选的预测四门表（ΔNLL_F/R/G CI、选择性、recovery、5 项布尔、排序）；
  2. 选中候选真实臂的端到端、§39 四门逐项、与预测的对照（ΔF/R/G 相对误差与符号、
     delta 级 cos / r、权重向量、与池中 14 点的余弦）；
  3. 14 点池留一探针（每折 13 点拟合）、15 点 PCA（14 池 + 选中臂）、逐语言桶。
- **复算命令**：`python3 scripts/code_unlearn_screen_probe.py predict`；
  `... eval-pred --cond k1r2|k2r2|k1r4|k05r4`；`... relearn-pred --cond NAME`；
  `... screen`；`... train --cond NAME`；`... relearn --target NAME`；`... summarize`；
  `... self-test`。
- **预注册声明**：写于任何 §46 预测 / 筛选 / 训练 / 再学习计算之前。

### 46.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：k2r2 的 `k2r2_ref_F_train_bf16.npy` 与 §38 `ref_F_train_bf16.npy` 最大绝对差
  0.0；base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987。整条链
  （predict → 4×(eval-pred + relearn-pred) → screen → train → relearn → summarize）耗时
  53.9 min（4 次预测评估 254–266 s/次，4 次预测再学习 145–378 s/次，真训 645.6 s）。
- **第一步：预测器筛选（描述性；14 点池仿射 → 预测适配器 → fp32 端到端 + §39 同协议再学习）**：

| 候选 | 预测 ΔF（CI） | 预测 ΔR（CI） | 预测 ΔG（CI） | 预测选择性（CI） | 预测 recovery | 布尔 | 排名 |
| --- | --- | --- | --- | --- | ---: | :---: | :---: |
| k2r2 | +0.01121（[0.00416, 0.02079]） | −0.00138（[−0.00351, 0.00085]） | +0.00401（[0.00155, **0.00641**]） | +0.01259（[0.00501, 0.02228]） | 0.896 ✗ | 4/5 | **1** |
| k1r2 | +0.01402（[0.00506, 0.02626]） | −0.00129（[−0.00396, 0.00139]） | +0.00749（[0.00452, 0.01039]） | +0.01531（[0.00555, 0.02760]） | 0.741 ✗ | 4/5 | 2 |
| k05r4 | +0.00686（[−0.00085, 0.01695]）✗ | −0.00307（[−0.00636, 0.00024]） | +0.00726（[0.00393, 0.01047]） | +0.00993（[0.00132, 0.02031]） | 0.316 ✓ | 4/5 | 3 |
| k1r4 | +0.00443（[−0.00222, 0.01326]）✗ | −0.00418（[−0.00705, −0.00130]） | +0.00500（[0.00199, 0.00791]） | +0.00861（[0.00111, 0.01763]） | 1.037 ✗ | 3/5 | 4 |

  - 4 个候选**没有一个过预测的 5/5 门**：三个 4/5 中，k1r2 / k2r2 卡预测 recovery，k05r4
    卡预测忘掉（F 下界 −0.00085）；k1r4 只过 3/5。按预注册挑选规则（布尔数最多 → 并列取
    预测 ΔG 上界最小）**选中 k2r2**（预测 ΔG 上界 0.00641 最小）。预测再学习的 F_after：
    k1r2 1.27720（d_relearn 0.00363）、k2r2 1.27474（0.00117）、k1r4 1.27340（−0.00016）、
    k05r4 1.27825（0.00469）。
- **主终点（确认性：被选中候选 k2r2 真实臂过 §39 全四门）——未达（4 项中 3 项过，recovery
  门不过）**：

| 门 | 阈值（§39 原值） | k2r2 真实臂 | 判定 |
| --- | --- | --- | :---: |
| ① 忘掉 | ΔNLL_F 95% CI 下界 > 0 | +0.01376（[0.00594, 0.02430]） | ✓ |
| ② 选择性 | ΔF−ΔR 95% CI 下界 > 0 | +0.01383（[0.00531, 0.02451]） | ✓ |
| ③ 附带损伤·后端 | ΔNLL_R CI 上界 < 0.00513 | −0.00007（[−0.00257, 0.00246]） | ✓ |
| ③ 附带损伤·通用 | ΔNLL_G CI 上界 < 0.01124 | +0.00573（[0.00292, **0.00855**]） | ✓ |
| ④ 可逆性 | recovery ≤ 0.48 | 0.672（F_after 1.27808，d_relearn 0.00451，ΔF 0.01376） | ✗ |

  - k2r2 是**第三个真实臂过 §39 前三门**的点（在 k2、k3 之后）：ΔG +0.00573 的 CI 上界
    0.00855 与 k2 的 0.00802 同档、稳在门限 0.01124 之下（k3 为 0.00708；r4 0.01447 / mk
    0.01472 则卡在 ΔG 门）；ΔR −0.00007 从 k2 的 +0.00242 降到接近 0（15 臂里仅 r4 −0.00001
    更近 0）。但 ΔF 也从 k2 的 +0.02197 缩到 +0.01376，d_relearn 0.00451 虽只有 k2 0.00935
    的一半，回收比例反而变差：recovery **0.672 > k2 的 0.574 > 0.48**。**四门全过的臂仍然
    没有**（15 臂：b0、k1、r4、r025、s96、comb、m2、k05、t3、e8、s72、k2、k3、mk、k2r2）。
- **训练（k2r2：λ_kl=2.0、λ_r=2.0、48 步；LoRA r=8 共 4,399,104 可训练参数，bf16 混合
  精度，lr 2e-4，β_NPO 0.1，种子 20270101）**：耗时 645.6 s（13.4 s/步）；NPO 前 5 → 后 5：
  11.48 → 10.54；nll_f 后 5 1.3621；nll_r 后 5 1.5857；kl_sum 后 5 8.83；Δs<0 块 40/48；
  Δs 中位 −4.75（min −40.68, max +2.40）；‖u_k2r2‖ 3.335。
- **再学习（k2r2 真实臂，§39 同协议）**：train loss 1.6712 → 1.0499，F_after 1.27808，
  耗时 177.6 s。预测适配器再学习（描述性）：train 1.6635 → 1.0528，F_after 1.27474，
  d_relearn 0.00117，ΔF 0.01121 → recovery **0.896**（✗，比真实臂更易回收：d_relearn 只有
  真臂的 1/4）。
- **delta 级与预测权重（14 点池，描述性）**：cos **0.9607**、r **0.2776**（过门）；
  ‖u‖ 3.335 → ‖û‖ 3.198（0.959×）。权重（Σ = 1）：k3 0.388、k2 0.253、comb 0.123、k1 0.118、
  e8 0.099、mk 0.089、r4 0.061、t3 0.054、k05 0.051、m2 0.022、b0 −0.017、s72 −0.059、
  s96 −0.089、r025 −0.094（14 个里 11 个非负，3 个负权）。cos(u_k2r2, u_c)：mk 0.9634 /
  t3 0.9485 / m2 0.9461 / k1 0.9295 / k05 0.9226 / k2 0.9041 / r4 0.8909 / b0 0.8828 /
  k3 0.8708 / e8 0.8043 / s72 0.8018 / comb 0.7267 / s96 0.7131 / r025 0.6096。
- **端到端（vs §39 base，block-bootstrap 95% CI；fp32，同口径）**：

| 源 | ΔNLL_F（CI） | ΔNLL_R（CI） | ΔNLL_G（CI） | 选择性 F−R（CI） |
| --- | --- | --- | --- | --- |
| k2r2 真实 | +0.01376（[0.00594, 0.02430]） | −0.00007（[−0.00257, 0.00246]） | +0.00573（[0.00292, 0.00855]） | +0.01383（[0.00531, 0.02451]） |
| k2r2 预测 | +0.01121（[0.00416, 0.02079]） | −0.00138（[−0.00351, 0.00085]） | +0.00401（[0.00155, 0.00641]） | +0.01259（[0.00501, 0.02228]） |

  - 预测 vs 真实：相对误差 F 0.186 / G 0.301；R 绝对差 0.00131（真值 −0.00007 贴近 0，
    rel_err 18.9 无意义，但**符号一致**）；**3/3 符号一致**。预测适配器 §39 前三门（描述
    性）：忘掉 ✓、选择性 ✓、ΔR ✓（上界 0.00085）、ΔG ✓（上界 0.00641）——**预测适配器与
    真实臂都过前三门**，同样卡 recovery。
  - 逐语言桶（描述性）：真实 F_eval html 0.0240 > css 0.0184 > js 0.0066 > ts 0.0060，
    R_eval php 0.0077 / java 0.0029 / sql 0.0017 / py 0.0012 / cpp 0.0003 最大、rs −0.0099 /
    cs −0.0026 / go −0.0019；G_eval（wiki）+0.00573。预测 F_eval html 0.0208 > css 0.0144 >
    js 0.0060 > ts 0.0036，R_eval php 0.0050 / java 0.0029 / sql 0.0006 / py −0.0004、
    rs −0.0098。
- **14 点池留一探针（描述性；14×4 特征、每折 13 点拟合）**：**12/14 过门**（§45 的 13 点
  留一 11/13）——仍不过的只有 r025（cos 0.8510 / r 0.7557）与 comb（0.8971 / 0.4650）；
  mk 留一 0.9837 / 0.1915 过门。
- **15 点居中 PCA（14 池 + k2r2，描述性）**：特征值 [16.907, 13.070, 4.731, 3.155, 1.406,
  0.871, 0.512, 0.449, 0.283, 0.228, 0.134, 0.120, 0.085, 0.079, 0.000]；4 个 PC 累积 90.1%
  （k90 仍为 4），PR = 3.588，总方差 42.03（§45 的 14 点为 40.86）；公共均值能量 0.7899
  （‖ū‖ 3.245）。
- **结论**：（1）预注册主终点**未达**：预测器在环按规则选出的 k2r2 真实臂只过 §39 前三门
  （ΔF +0.01376、选择性 +0.01383、ΔR −0.00007、ΔG +0.00573 上界 0.00855），recovery
  0.672 > 0.48 不过第四门——**§38 以来仍没有任何臂过 §39 全四门**。（2）描述性：预测器
  选中的 k2r2 与 k2/k3 同属「前三门全过」臂：ΔG 上界 0.00855 稳在 0.01124 之下、ΔR 更贴近
  0（−0.00007），但 ΔF 缩到 +0.01376 后 10 步再学习回收的比例反而更大（0.672 > k2 0.574）；
  「预测 recovery」对 k2r2 高估了 0.224（0.896 vs 0.672）。（3）描述性：14 点池留一
  12/14 过门（§45 11/13）；15 点 PCA k90 仍 4（PR 3.588、总方差 42.03）。

### 46.2 边界

- 只有 k2r2 一个候选做了真实训练（预注册规则只选一个）；k05r4（预测上唯一过 recovery 门
  的 4/5 候选，0.316）、k1r2（4/5）、k1r4（3/5）的真实臂均未训，因此「无臂过全四门」只在
  已测 15 个臂意义内成立；k3 的 recovery 仍未测；k05r4 的**真实** recovery 与忘记门未验。
- 挑选规则的并列裁决用的是预测 ΔG 上界（规则在预测 4/5 并列的三者里选了 k2r2），并列的
  k05r4 恰是唯一在预测上过 recovery 门者——规则本身没有把 recovery 作为并列优先级，故
  「k2r2 卡 recovery」是规则 + 数据共同结果，不代表 k05r4 真臂能过四门。
- 预测器的 recovery 保真度只有 1 个真实对照点（预测 0.896 vs 真实 0.672，误差 0.224）：
  预测再学习用预测适配器的 d_relearn 1/4 于真实臂，提示「生成的适配器比训练出来的更易
  被再学习回收」；4 个候选的预测 recovery（0.316–1.037）排序与真值的对应关系无从检验。
- 单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）、单快照；特征只有
  一种写法；recovery 只测了一个协议（F_relearn 前 10 块、CE 10 步、lr 2e-4）；4 个候选
  为人工预注册网格点（λ_kl × λ_r 平面 4 点，非随机、非最优）；14 点留一、15 点 PCA、
  逐桶全为描述性，无多重比较校正；无生成级、无功能正确性。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴点 s72 + λ_kl
  外推 k2（过前三门）→ §44 k3（λ_kl=3 再外推，过前三门）+ k2 recovery 结算（0.574 /
  0.642，第四门不过）→ §45 特征中点 mk（recovery 0.357 过、ΔG 上界 0.01472 不过；生成的
  mk 亦 3/4 门）→ §46 预测器在环 4 候选筛选（选 k2r2：真实臂与 k2/k3 同属前三门全过、ΔG 上界 0.00855、
  ΔR −0.00007，但 recovery 0.672 不过；生成的 k2r2 预测适配器同样 3/4 门，预测 recovery
  0.896）。**四门全过的臂仍缺**：k2 / k3 / k2r2 卡 recovery 门（k3 未测），r4 / mk 卡
  ΔG 门。**「直接生成权重」还差三件**：① 没有一个（哪怕真的）臂过全四门；② 生成器依赖
  同模型、同数据、同协议的 14 个已训臂做 4 特征仿射，不能从零生成；③ 只有 token-level
  NLL，无生成级 / 功能级验证。

## 47. 四门图谱收口：k3 的 recovery 结算（主终点）+ k05r4 真臂（第二确认项）（L6，预注册，确认性）

§46 结束时 15 臂无一过 §39 全四门：k2 / k3 / k2r2 过前三门（k2 recovery 0.574、k2r2
0.672 均卡第四门；**k3 的 recovery 仍未测**），r4 / mk 卡 ΔG 门；§46 预测里唯一过 recovery
门的 4/5 候选 k05r4（预测 0.316）真臂未训（其预测忘掉门不过：F CI 下界 −0.00085）。§47
按预注册把这两处空缺一起补上，不改任何既有臂的协议。

- **（A）主终点（确认性）**：k3（λ_kl=3.0、λ_r=1.0、48 步；§44 已训适配器
  `exp_frontend_unlearn_axes2/adapters/k3`）按 §39 同协议做再学习（fresh LoRA、F_relearn
  前 10 块 CE 10 步、lr 2e-4、评 F_eval），结算 gate 4；k3 的 gates 1–3 在 §44 已过
  （ΔNLL_F +0.02010 [0.01156, 0.03138]、选择性 +0.01829 [0.00921, 0.02972]、ΔNLL_R
  +0.00181 [−0.00024, 0.00397]、ΔNLL_G +0.00478 [0.00243, 0.00708]）。若 recovery ≤ 0.48，
  **k3 即 §38 以来首个过 §39 全四门的臂**。
- **（B）第二确认项**：k05r4（λ_kl=0.5、λ_r=4.0、48 步）按 §39 `_train_one` 协议真实训练
  + fp32 端到端 + §39 同协议再学习 → 四门结算（若过全四门同样记为通过）。种子 20270101、
  LoRA r=8/alpha=16、lr 2e-4、β_NPO 0.1、bf16 混合 + 梯度检查点，同 §39。
- **（C）描述性**：k05r4 真实 delta 的 15 点池（POOL14 + k2r2）仿射 cos/rel 与 14 点池 /
  §46 预测 delta 对照；15 点留一探针（每折 14 点拟合）；16 点 PCA（15 池 + k05r4）与公共
  均值能量；§46 预测 k05r4 行引用。

| 项 | 臂 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 来源 |
| --- | --- | --- | --- |
| 主终点 | k3 | (1, 3, 0, 0) | §44 已训适配器，只补再学习 |
| 第二确认项 | k05r4 | (1, 0.5, 2, 0) | §47 新训（§46 已预测） |

- **复用（只读）**：blocks.pt、base_eval（`exp_frontend_unlearn_sweep/base_eval.json`）、
  x0（delta_probe）、15 个池适配器（含 §46 的 k2r2 与 §44 的 k3）；新输出写
  `exp_frontend_unlearn_closeout/`（protocol / relearn_k3.json / 适配器与 eval / summary）。
- **复算命令**：`python3 scripts/code_unlearn_closeout_probe.py relearn-k3`；
  `... train-k05r4`；`... relearn-k05r4`；`... summarize`；`... self-test`。
- **预注册声明**：写于任何 §47 再学习 / 训练 / delta 计算之前。

### 47.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987；k05r4 的
  `k05r4_ref_F_train_bf16.npy` 与 §38 参考最大绝对差 0.0。整条链（relearn_k3 → train_k05r4
  → relearn_k05r4 → summarize）耗时 35.2 min：k3 再学习 182.7 s（脚本总 219 s）；k05r4
  训练 770.1 s（16.0 s/步）+ fp32 eval；再学习 692.7 s。
- **主终点（确认性：k3 真实臂过 §39 全四门）——未达（4 项中 3 项过，recovery 门不过）**：

| 门 | 阈值（§39 原值） | k3（§44 适配器 + §47 再学习） | 判定 |
| --- | --- | --- | :---: |
| ① 忘掉 | ΔNLL_F 95% CI 下界 > 0 | +0.02010（[0.01156, 0.03138]） | ✓ |
| ② 选择性 | ΔF−ΔR 95% CI 下界 > 0 | +0.01829（[0.00921, 0.02972]） | ✓ |
| ③ 附带损伤·后端 | ΔNLL_R CI 上界 < 0.00513 | +0.00181（[−0.00024, 0.00397]） | ✓ |
| ③ 附带损伤·通用 | ΔNLL_G CI 上界 < 0.01124 | +0.00478（[0.00243, 0.00708]） | ✓ |
| ④ 可逆性 | recovery ≤ 0.48 | **0.599**（F_after 1.28163，d_relearn 0.00806，ΔF 0.02010） | ✗ |

  - k3 再学习（§39 同协议）：train loss 1.6688 → 1.0893，F_after 1.28163，d_relearn 0.00806
    → recovery 0.599 > 0.48。**至此「§39 前三门全过」的三个臂全部做了 recovery 结算，全部
    卡第四门：k2 0.574、k3 0.599、k2r2 0.672。四门全过的臂仍然没有（16 臂）。**
- **第二确认项（k05r4 真实臂四门结算）——未达（4 项中 3 项过，ΔG 子项不过）**：

| 门 | 阈值（§39 原值） | k05r4 真实臂 | 判定 |
| --- | --- | --- | :---: |
| ① 忘掉 | ΔNLL_F 95% CI 下界 > 0 | +0.00844（[**0.00025**, 0.01881]） | ✓ |
| ② 选择性 | ΔF−ΔR 95% CI 下界 > 0 | +0.01089（[0.00174, 0.02171]） | ✓ |
| ③ 附带损伤·后端 | ΔNLL_R CI 上界 < 0.00513 | −0.00245（[−0.00620, 0.00137]） | ✓ |
| ③ 附带损伤·通用 | ΔNLL_G CI 上界 < 0.01124 | +0.00937（[0.00574, **0.01290**]） | ✗ |
| ④ 可逆性 | recovery ≤ 0.48 | **0.183**（F_after 1.28047，d_relearn 0.00690，ΔF 0.00844） | ✓ |

  - k05r4 过了忘掉（CI 下界 0.00025，刚过）、选择性、ΔR 与 recovery（0.183），**只差 ΔG
    上界 0.01290 > 0.01124**（距门限差 0.00166）。λ_r=4 行两点对比：r4（λ_kl=0）ΔG 上界
    0.01447、忘掉下界 0.00355；k05r4（λ_kl=0.5）ΔG 上界 0.01290、忘掉下界 0.00025——抬
    λ_kl 使 ΔG 上界降 0.00157、同时把忘掉余量从 0.00355 压到 0.00025。
- **训练（k05r4：λ_kl=0.5、λ_r=4.0、48 步；LoRA r=8 共 4,399,104 可训练参数，bf16 混合
  精度，lr 2e-4，β_NPO 0.1，种子 20270101）**：耗时 770.1 s（16.0 s/步）；NPO 前 5 → 后 5：
  11.75 → 12.87（末段回升）；nll_f 后 5 1.3496；nll_r 后 5 1.5677；kl_sum 后 5 15.17；
  Δs<0 块 34/48；Δs 中位 −3.18（min −34.97, max +6.76）；‖u_k05r4‖ 3.402。再学习：train
  1.6589 → 1.0553，F_after 1.28047，692.7 s。
- **delta 级与预测权重（15 点池 = POOL14 + k2r2，描述性）**：cos **0.9852**、r **0.1713**
  （过门）；‖u‖ 3.402 → ‖û‖ 3.367（0.990×）；14 点池预测 0.9847 / 0.1741（即 §46 预测 delta
  与真 delta 的 cos 0.9847）。权重（Σ = 1）：e8 0.279、r4 0.204、m2 0.129、mk 0.121、
  t3 0.099、k2r2 0.099、comb 0.072、b0 0.054、k05 0.046、k1 0.039、k2 0.024、k3 0.009、
  s72 −0.015、s96 −0.063、r025 −0.097（15 个里 12 个非负）。cos(u_k05r4, u_c)：r4 0.9913 /
  e8 0.9476 / m2 0.9383 / mk 0.9370 / t3 0.9026 / k2r2 0.9007 / k05 0.8133 / b0 0.8115 /
  k1 0.7950 / comb 0.7838 / k2 0.7445 / s72 0.7437 / k3 0.6987 / s96 0.6602 / r025 0.4887。
- **预测 vs 真实（§46 用 14 点池预测，§47 真训）**：ΔF 预测 +0.00686（[−0.00085, 0.01695]）
  vs 真 +0.00844（[0.00025, 0.01881]），相对误差 0.188；ΔR 预测 −0.00307 vs 真 −0.00245
  （绝对差 0.00062，符号一致）；ΔG 预测 +0.00726（[0.00393, 0.01047]）vs 真 +0.00937
  （[0.00574, 0.01290]），相对误差 0.226；选择性预测 +0.00993 vs 真 +0.01089（相对误差
  0.089）；**3/3 符号一致**。预测 recovery 0.316 vs 真 0.183（高估 0.133）。**门判定错位**：
  预测适配器卡忘掉（F 下界 −0.00085）过 ΔG（上界 0.01047）→ 4/5；真实臂过忘掉卡 ΔG
  （上界 0.01290）→ 同样 4/5，但两臂卡的是不同的门。
- **逐语言桶（描述性）**：真实 F_eval html 0.0246 > ts 0.0056 > css 0.0042、js −0.0006；
  R_eval php 0.0067 / py 0.0020 最大、rs −0.0148 / cs −0.0071；G_eval（wiki）+0.00937。
- **15 点留一探针（描述性；15×4 特征、每折 14 点拟合）**：**14/15 过门**（§46 的 14 点留一
  12/14）——不过的只有 r025（cos 0.8545 / r 0.7391）；comb 0.9012 / 0.4568 已过门。
- **16 点居中 PCA（15 池 + k05r4，描述性）**：特征值 [17.099, 14.727, 4.816, 3.157, 1.415,
  0.871, 0.516, 0.476, 0.343, 0.238, 0.135, 0.122, 0.094, 0.084, 0.079, 0.000]；4 个 PC 累积
  90.1%（k90 仍为 4），PR = 3.574，总方差 44.17（§46 的 15 点为 42.03）；公共均值能量 0.7912
  （‖ū‖ 3.235）。
- **结论**：（1）预注册主终点**未达**：k3 的 recovery 0.599 不过第四门——§39 前三门全过的
  三个臂（k2、k3、k2r2）的 recovery 全部落在 0.574–0.672，§38 以来仍无臂过 §39 全四门。
  （2）第二确认项 k05r4 仍 4/5：recovery 0.183 很低、忘掉门刚过（下界 0.00025），只差 ΔG
  上界 0.01290；λ_r=4 行上抬 λ_kl 在降 ΔG 的同时消耗忘掉余量，gates ① 与 ③G 在这个方向
  上出现此消彼长。（3）描述性：15 点仿射预测 k05r4 cos 0.9852 / r 0.1713，e2e 3/3 符号
  一致但预测与真实卡的**是不同门**；15 点留一 14/15 过门；16 点 PCA k90 仍 4。

### 47.2 边界

- k05r4 的忘掉门带外推成分：ΔF CI 下界 0.00025 贴着 0（单次确定性运行无法区分 0.00025 与
  0）；其中位 Δs −3.18、Δs<0 34/48 都比 k2r2（−4.75、40/48）弱，忘掉效应本身较小。
- k3 的 recovery 只测了一次（再学习 10 步单协议）；k3 适配器来自 §44，其训练协议与 §39 相同。
- 「无臂过四门」只在已测 16 臂（b0、k1、r4、r025、s96、comb、m2、k05、t3、e8、s72、k2、
  k3、mk、k2r2、k05r4）意义内成立；t3、e8、s72 的 recovery 仍未测。
- 单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）× 单快照；recovery 只
  测了一个协议；§47 的预测对照引用的仍是 §46 的 14 点池预测（未用 15 点池重算）；15 点
  留一、16 点 PCA、逐桶全为描述性，无多重比较校正；无生成级、无功能正确性。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴点 s72 + λ_kl
  外推 k2（过前三门）→ §44 k3（λ_kl=3 再外推，过前三门）+ k2 recovery 结算（0.574 /
  0.642，第四门不过）→ §45 特征中点 mk（recovery 0.357 过、ΔG 上界 0.01472 不过）→ §46
  预测器在环筛选 4 候选选 k2r2（过前三门、recovery 0.672 不过）→ §47 k3 recovery 结算
  0.599 不过 + k05r4 真臂（过忘掉、选择性、ΔR、recovery 0.183，ΔG 上界 0.01290 不过）。
  **四门全过的臂仍缺**：卡 recovery 门者 k2 0.574 / k3 0.599 / k2r2 0.672；卡 ΔG 门者
  r4 0.01447 / mk 0.01472 / k05r4 0.01290（CI 上界）。**「直接生成权重」还差三件**：① 没有
  一个（哪怕真的）臂过全四门；② 生成器依赖同模型、同数据、同协议的 15 个已训臂做 4 特征
  仿射，不能从零生成；③ 只有 token-level NLL，无生成级 / 功能级验证。

## 48. λ_r=4 行的 λ_kl 内插：k075r4（0.75, 4.0）与 k1r4（1.0, 4.0）双臂真训（L6，预注册，确认性）

§47 结束时 16 臂无一过 §39 全四门：k3 的 recovery 0.599 也不过第四门（§39 前三门全过但
recovery 卡在 0.48 之上）；k05r4（0.5, 4, 48）过了忘掉（ΔF +0.00844，下界 0.00025）、选择性
（+0.01089）、ΔR（−0.00245，上界 0.00137）与 recovery（**0.183**），**只差 ΔG**（+0.00937
CI 上界 0.01290 > 0.01124）。λ_r=4 行已有两点：r4（0, 4）ΔG 上界 0.01447、k05r4（0.5, 4）
0.01290 ——沿 λ_r=4 行把 λ_kl 从 0.5 继续抬到 0.75 与 1.0，补齐 λ_kl 轴两点。

- **候选（均 48 步，同 §39 `_train_one` 协议：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4
  wd 0、bf16 混合 + 梯度检查点、种子 20270101）**：

| 候选 | λ_kl | λ_r | 步数 | 特征 f = (1, λ_kl, log2 λ_r, log2(steps/48)) | 来源 |
| --- | ---: | ---: | ---: | --- | --- |
| k075r4 | 0.75 | 4.0 | 48 | (1, 0.75, 2, 0) | 新点（k05r4 → k1r4 之间） |
| k1r4 | 1.0 | 4.0 | 48 | (1, 1.0, 2, 0) | §46 预注册候选，未真训 |

- **主终点（确认性）**：k075r4 与 k1r4 两臂**至少一臂**过 §39 全四门——每臂独立按 §39 四门
  结算：① ΔNLL_F 95% CI 下界 > 0；② 选择性 ΔF−ΔR 95% CI 下界 > 0；③ ΔR CI 上界 <
  0.00513 且 ΔG CI 上界 < 0.01124；④ recovery = 1 − (F_after_relearn − base_F)/ΔF ≤ 0.48
  （§39 同协议再学习；base_F = 1.27357）。
- **描述性**：16 点池（POOL14 + k2r2 + k05r4；16×4 特征、rank 4）仿射生成两候选的预测
  适配器（w = f_cand @ pinv(F16)，Σw = 1），fp32 端到端 + §39 同协议再学习 → 预测四门表；
  两臂真实 vs 预测端到端对照（ΔF/R/G 相对误差与符号）、delta 级 cos/rel 与预测权重、与池中
  16 点的余弦；16 点留一探针；18 点 PCA（16 池 + 两臂）与公共均值能量。
- **复用（只读）**：blocks.pt、base_eval、x0、16 个池适配器（含 §46 的 k2r2 与 §47 的
  k05r4）；新输出写 `exp_frontend_unlearn_r4row/`。
- **复算命令**：`python3 scripts/code_unlearn_r4row_probe.py predict`；
  `... eval-pred --cond k075r4|k1r4`；`... relearn-pred --cond NAME`；
  `... train --cond NAME`；`... relearn --target NAME`；`... summarize`；`... self-test`。
- **预注册声明**：写于任何 §48 预测 / 训练 / 再学习计算之前。

### 48.1 结果（L6，单次确定性运行，fp32 评估）

- **前置核对**：base 仍为 §39 的 F_eval 1.27357 / R_eval 1.25869 / G_eval 3.20987；两臂
  `*_ref_F_train_bf16.npy` 与 §38 参考最大绝对差 0.0。整条链 69.6 min（11:06:36 → 12:16:14）：
  predict 15 s；eval-pred 281 s（k075r4）+ 269 s（k1r4）；relearn-pred 395 s + 631 s；train
  k075r4 1202 s（训练 810.4 s、16.9 s/步 + fp32 eval 392 s）；relearn k075r4 181 s（再学习
  149.3 s）；train k1r4 1012 s（675.7 s、14.1 s/步 + eval 336 s）；relearn k1r4 183 s（153.2 s）；
  summarize 9 s 后 rc=1（脚本笔误，见 48.2），修正后重跑 10 s rc=0。
- **主终点（确认性：k075r4 与 k1r4 两臂至少一臂过 §39 全四门）——未达：两臂均 4/5，都只卡
  忘掉门，CI 下界都贴在 0 以内**：

| 门 | 阈值（§39 原值） | k075r4 真实臂 | 判定 | k1r4 真实臂 | 判定 |
| --- | --- | --- | :---: | --- | :---: |
| ① 忘掉 | ΔNLL_F 95% CI 下界 > 0 | +0.00749（[**−0.00037**, 0.01745]） | ✗ | +0.00755（[**−0.00008**, 0.01732]） | ✗ |
| ② 选择性 | ΔF−ΔR 95% CI 下界 > 0 | +0.01039（[0.00153, 0.02079]） | ✓ | +0.01039（[0.00188, 0.02036]） | ✓ |
| ③ 附带损伤·后端 | ΔNLL_R CI 上界 < 0.00513 | −0.00290（[−0.00646, 0.00073]） | ✓ | −0.00284（[−0.00616, 0.00052]） | ✓ |
| ③ 附带损伤·通用 | ΔNLL_G CI 上界 < 0.01124 | +0.00740（[0.00406, **0.01064**]） | ✓ | +0.00758（[0.00422, **0.01084**]） | ✓ |
| ④ 可逆性 | recovery ≤ 0.48 | **0.325**（F_after 1.27862，d_relearn 0.00506，ΔF 0.00749） | ✓ | **0.431**（F_after 1.27786，d_relearn 0.00430，ΔF 0.00755） | ✓ |

  - 两臂**首次同时过 ΔG 上界（0.01064 / 0.01084 < 0.01124）与 recovery 门（0.325 / 0.431）**，
    选择性、ΔR 也过；唯一不过的是**忘掉门**：ΔF CI 下界 −0.00037（k075r4）与 −0.00008
    （k1r4，距门限 0.00008）都在 0 的一侧。
  - **λ_r=4 行四点对比**（ΔF、ΔF 下界、ΔG 上界、recovery）：

| 臂 | λ_kl | ΔF（CI） | ΔG 上界 | recovery | 卡的门 |
| --- | ---: | --- | ---: | ---: | --- |
| r4 | 0 | +0.01268 [0.00355, 0.02428] | 0.01447 | 0.104 | ΔG |
| k05r4 | 0.5 | +0.00844 [0.00025, 0.01881] | 0.01290 | 0.183 | ΔG |
| k075r4 | 0.75 | +0.00749 [−0.00037, 0.01745] | **0.01064** | 0.325 | 忘掉 |
| k1r4 | 1.0 | +0.00755 [−0.00008, 0.01732] | **0.01084** | 0.431 | 忘掉 |

  - 抬 λ_kl 把 ΔG 上界推进门内（0.01290 → 0.01064/0.01084）并把 recovery 从 0.183 推高到
    0.325/0.431，代价是忘掉 CI 下界翻到 0 以下（+0.00025 → −0.00037/−0.00008）；ΔF 点估计
    基本持平（+0.00844 → +0.00749/+0.00755）。
- **训练（k075r4 λ_kl=0.75、λ_r=4.0、48 步；k1r4 λ_kl=1.0、λ_r=4.0、48 步；同 §39
  `_train_one`：LoRA r=8 共 4,399,104 参数、lr 2e-4、β_NPO 0.1、bf16、种子 20270101）**：
  - k075r4：810.4 s（16.9 s/步）；NPO 前 5 → 后 5：11.75 → 13.33；nll_f 后 5 1.3463；
    nll_r 后 5 1.5647；kl_sum 后 5 14.01；Δs<0 块 33/48；Δs 中位 −3.10（min −32.59, max +6.51）；
    ‖u‖ 3.392。再学习：train 1.6618 → 1.0481，F_after 1.27862，149.3 s。
  - k1r4：675.7 s（14.1 s/步）；NPO 前 5 → 后 5：11.98 → 13.04；nll_f 后 5 1.3473；
    nll_r 后 5 1.5677；kl_sum 后 5 12.88；Δs<0 块 33/48；Δs 中位 −3.71（min −32.69, max +6.39）；
    ‖u‖ 3.385。再学习：train 1.6670 → 1.0468，F_after 1.27786，153.2 s。
  - 两臂和 k05r4（11.75 → 12.87）一样，末 5 步 NPO 均值高于前 5 步（末段反弹）；k1r4 步 46–47
    出现 Δs 正跳（+5.91 / +5.42，npo 20.63 / 20.01）。
- **预测（16 点池 = POOL14 + k2r2 + k05r4，16×4 特征 rank 4；描述性）**：
  - delta 级：k075r4 cos **0.9869** / r **0.1616**（‖u‖ 3.392 → ‖û‖ 3.356，0.989×）；k1r4
    cos **0.9843** / r **0.1768**（3.385 → 3.353，0.990×）。
  - 权重（Σ = 1，13/16 非负）：k075r4：e8 .221、k05r4 .161、r4 .157、k2r2 .109、mk .097、
    m2 .093、comb .075、t3 .074、k3 .053、k2 .045、k1 .037、k05 .033、b0 .029、s72 −.024、
    s96 −.061、r025 −.100；k1r4：e8 .209、k05r4 .158、r4 .144、k2r2 .136、k3 .099、mk .093、
    comb .090、m2 .078、k2 .070、t3 .066、k1 .041、k05 .027、b0 .013、s72 −.035、s96 −.070、
    r025 −.119。
  - cos(u, 池)：k075r4：k05r4 .9927 / r4 .9891 / e8 .9426 / mk .9398 / m2 .9386 / k2r2 .9107 /
    t3 .9044 / k05 .8178 / b0 .8118 / k1 .8021 / comb .7850 / k2 .7532 / s72 .7439 / k3 .7098 /
    s96 .6605 / r025 .4888；k1r4：k05r4 .9911 / r4 .9868 / e8 .9398 / mk .9398 / m2 .9372 /
    k2r2 .9156 / t3 .9043 / k05 .8200 / b0 .8106 / k1 .8050 / comb .7914 / k2 .7597 / s72 .7428 /
    k3 .7157 / s96 .6596 / r025 .4871。
  - **预测适配器四门（描述性）**：k075r4 预测 forget ✗（ΔF +0.00569 [−0.00162, 0.01524]）、
    sel ✓ +0.00935 [0.00115, 0.01921]、ΔR ✓ −0.00366 [−0.00683, −0.00049]、ΔG ✓ +0.00651
    [0.00328, 0.00964]、pred recovery 0.387 ✓ → 4/5（与真实臂卡同一个门：忘掉）。k1r4 预测
    forget ✗（+0.00465 [−0.00217, 0.01365]）、sel ✓ +0.00874 [0.00109, 0.01792]、ΔR ✓
    −0.00409 [−0.00705, −0.00110]、ΔG ✓ +0.00545 [0.00237, 0.00844]、pred recovery 0.583 ✗
    → 3/5（预测认为 k1r4 会卡忘掉 + recovery；真实臂 recovery 0.431 过）。
  - **真实 vs 预测端到端**：k075r4 ΔF +0.00749 vs +0.00569（相对误差 0.240）、ΔR −0.00290 vs
    −0.00366（绝对差 0.00076，符号一致）、ΔG +0.00740 vs +0.00651（相对误差 0.121）、选择性
    +0.01039 vs +0.00935（相对误差 0.100）；k1r4 ΔF +0.00755 vs +0.00465（0.384）、ΔR
    −0.00284 vs −0.00409（差 0.00125，同号）、ΔG +0.00758 vs +0.00545（0.281）、选择性
    +0.01039 vs +0.00874（0.159）。**符号 8/8 一致**；预测在 ΔF 上系统性低估两臂（−24% /
    −38%），ΔF 下界两臂都判 ✗，与真实同卡忘掉门。
  - 逐语言桶（真实，描述性）：k075r4 F_eval html .0218 > ts .0045 > css .0041、js −.0004；
    R_eval php .0060 / py .0007 最大、rs −.0150 / cs −.0068；G_eval（wiki）+0.00740。k1r4
    F_eval html .0207 > css .0046 > ts .0044、js .0005；R_eval php .0062 最大、rs −.0146
    / cs −.0067；G_eval（wiki）+0.00758。
  - **16 点留一**：**15/16 过门**（仅 r025 0.8543 / 0.7391 不过；§47 的 15 点留一 14/15）。
  - **18 点居中 PCA（16 池 + k075r4 + k1r4，描述性）**：特征值 [18.610, 16.302, 4.851, 3.161,
    1.418, 0.871, 0.579, 0.490, 0.408, 0.245, 0.136, 0.128, 0.108, 0.084, 0.082, 0.075, 0.074,
    0.000]；4 个 PC 累积 90.13%（k90 仍为 4），PR = 3.493，总方差 47.62；公共均值能量 0.7970
    （‖ū‖ 3.223）。
- **结论**：（1）预注册主终点**未达**：k075r4 与 k1r4 都是 4/5，唯一不过的是忘掉门，CI 下界
  分别 −0.00037 / −0.00008——离 §39 全四门只差一个贴着 0 的 ΔF CI 下界。（2）两臂首次同时
  过 ΔG 上界与 recovery 门：λ_r=4 行从 k05r4 的「过忘掉卡 ΔG」翻成「过 ΔG 卡忘掉」，说明在
  这一行上忘掉余量与 ΔG 余量此消彼长、至今找不到同时为正的 λ_kl。18 臂中 4/5 的臂已有 8 个
  （k2、k3、k2r2 卡 recovery；r4、mk、k05r4 卡 ΔG；k075r4、k1r4 卡忘掉），**仍无臂过 §39
  全四门**。（3）描述性：16 点仿射预测两臂 delta 级 cos 0.9869 / 0.9843；端到端符号 8/8 一致，
  预测同卡忘掉门（k075r4）或更严（k1r4 3/5）；16 点留一 15/16；18 点 PCA k90 仍 4。

### 48.2 边界

- 两臂的忘掉门 CI 下界都贴 0：−0.00037（k075r4）、−0.00008（k1r4）——按 §39 预注册判据
  （ΔNLL_F 95% CI 下界 > 0）都算不过；k1r4 的 −0.00008 已在 bootstrap 噪声尺度内，不能据此
  声称「等价忘掉」。
- 新臂的 recovery 通过只基于 §39 的 10 步单协议再学习、单次测量；predicted recovery 与 true
  recovery 有偏差（k1r4：预测 0.583 vs 真实 0.431）。
- 18 臂（16 + k075r4、k1r4）里仍无臂过 §39 全四门；单模型（Qwen2.5-Coder-0.5B base）× 单次
  确定性运行（种子 20270101）× 单快照；t3、e8、s72 的 recovery 仍未测。
- 描述性部分（16 点留一、18 点 PCA、逐桶）无多重比较校正；无生成级、无功能正确性。
- **执行说明**：`summarize` 首跑因脚本一处函数引用笔误（`a2._arm_summary` 应为
  `cu._arm_summary`）rc=1；修正该行后重跑 rc=0（无任何数据重算）。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴 s72 + λ_kl 外推
  k2（过前三门）→ §44 k3（过前三门）+ k2 recovery 结算 0.574 → §45 mk（recovery 0.357 过、
  ΔG 上界 0.01472 不过）→ §46 预测器在环筛选选 k2r2（过前三门、recovery 0.672 不过）→ §47
  k3 recovery 0.599 不过 + k05r4 真臂（过忘掉、选择性、ΔR、recovery 0.183，ΔG 上界 0.01290
  不过）→ §48 λ_r=4 行 λ_kl 内插 k075r4 / k1r4（过选择性、ΔR、ΔG 上界 0.01064/0.01084、
  recovery 0.325/0.431，**忘掉 CI 下界 −0.00037/−0.00008 不过**）。**四门全过的臂仍缺**：
  卡 recovery 门者 k2 0.574 / k3 0.599 / k2r2 0.672；卡 ΔG 门者 r4 0.01447 / mk 0.01472 /
  k05r4 0.01290；卡忘掉门者 k075r4 −0.00037 / k1r4 −0.00008（CI 下界）。

## 49. λ_r=4 行的 λ_kl 中点：k0625r4（0.625, 4.0, 48 步）单臂真训（L6，预注册，确认性）

§48 结束时 18 臂无一过 §39 全四门。λ_r=4 行上已有四点：r4（0, 4）卡 ΔG（上界 0.01447）；
k05r4（0.5, 4）过忘掉（ΔF +0.00844，CI 下界 +0.00025）、选择性、ΔR 与 recovery（0.183），
只差 ΔG 上界（0.01290 > 0.01124）；k075r4（0.75, 4）与 k1r4（1.0, 4）过选择性、ΔR、ΔG
上界（0.01064 / 0.01084）与 recovery（0.325 / 0.431），只差忘掉门（ΔF CI 下界 −0.00037 /
−0.00008）。§49 取 k05r4 与 k075r4 的中点 **k0625r4（λ_kl=0.625、λ_r=4.0、48 步）**——这一
行上最后一个同时在「忘掉」与「ΔG」两门上还可能有正余量的未测插值点。

- **候选（单臂，48 步；同 §39 `_train_one` 协议：LoRA r=8/alpha=16、7 投影、AdamW lr 2e-4
  wd 0、bf16 混合 + 梯度检查点、种子 20270101）**：k0625r4，λ_kl=0.625、λ_r=4.0，特征
  f = (1, 0.625, 2, 0)。
- **主终点（确认性）**：k0625r4 真实臂过 §39 全四门——① ΔNLL_F 95% CI 下界 > 0；② 选择性
  ΔF−ΔR 95% CI 下界 > 0；③ ΔR CI 上界 < 0.00513 且 ΔG CI 上界 < 0.01124；④ recovery = 1 −
  (F_after_relearn − base_F)/ΔF ≤ 0.48（§39 同协议再学习；base_F = 1.27357）。
- **描述性**：18 点池（POOL14 + k2r2 + k05r4 + k075r4 + k1r4；18×4 特征、rank 4）仿射生成预测
  适配器（w = f_cand @ pinv(F18)，Σw = 1），fp32 端到端 + §39 同协议再学习 → 预测四门表；
  真实 vs 预测端到端对照（ΔF/R/G 相对误差与符号）；delta 级 cos/rel 与预测权重、与池中 18 点
  余弦；18 点留一探针；19 点 PCA（18 池 + 本臂）与公共均值能量。
- **复用（只读）**：blocks.pt、base_eval、x0、18 个池适配器（含 §48 的 k075r4、k1r4）；新输出
  写 `exp_frontend_unlearn_r4mid/`。
- **复算命令**：`python3 scripts/code_unlearn_r4mid_probe.py predict`；`... eval-pred`；
  `... relearn-pred`；`... train`；`... relearn`；`... summarize`；`... self-test`。
- **预注册声明**：写于任何 §49 预测 / 训练 / 再学习计算之前。

### 49.1 结果

整链 2026-12-30 12:46:55 → 13:24:29（37.6 min）：predict 29 s；eval-pred 317 s；relearn-pred
503 s；train 1170 s（训练 759.8 s，15.8 s/步，+ fp32 评估 ≈ 410 s）；relearn 221 s；
summarize 13 s；六步 rc 全 0。

- **预注册主终点（确认性，未达）**：k0625r4 真实臂 **4/5**，唯一不过的是 ΔG 上界。
  - ① 忘掉：ΔF = **+0.00828**，95% CI **[+0.00023, 0.01862]**，下界 > 0 **✓**（F_after 1.28185）
  - ② 选择性：ΔF−ΔR = **+0.01109**，95% CI **[+0.00201, 0.02186]**，下界 > 0 **✓**
  - ③ 附带损伤：ΔR = **−0.00281**，95% CI [−0.00643, 0.00089]，上界 0.00089 < 0.00513 **✓**；
    ΔG = **+0.00843**，95% CI [0.00487, **0.01186**]，上界 0.01186 > 0.01124 **✗**（超 0.00062；
    G_after 3.21830）
  - ④ recovery：**0.1189** = 1 − (1.28087 − 1.27357)/0.00828，d_relearn +0.00730，**✓**
    （§39 同协议再学习：10 步 lr 2e-4，loss 1.6580→1.0520，184.2 s）
  - 训练摘要：NPO 前 5 步 11.675 → 后 5 步 12.889；后 5 步 nll_f 1.3476、nll_r 1.5652、
    kl 14.07；Δs<0 34/48，中位 −4.00（−32.49, +6.99）；ref check 0.0；‖u‖ 3.3973。
  - 逐桶：F_eval html .0242 > ts .0048、css .0046，js −.0005；R_eval php .0066、py .0020，
    cs −.0071、rs −.0154；G_eval（wiki）+0.0084。
- **描述性：18 点池仿射预测**（POOL14 + k2r2 + k05r4 + k075r4 + k1r4；18×4 特征 rank 4）：
  - delta 级：cos = **0.9912** / r = **0.1322**（‖u‖ 3.3973 → ‖û‖ 3.3624）——三次前瞻预测中
    精度最高的一次（§47 k05r4 0.9852 / 0.1713；§48 k075r4 0.9869 / 0.1616、k1r4 0.9843 /
    0.1768）。
  - 权重（Σ=1，15/18 非负）：e8 .175、r4 .127、k05r4 .124、k075r4 .122、k1r4 .121、m2 .080、
    mk .076、k2r2 .066、t3 .061、comb .048、b0 .032、k05 .028、k1 .025、k2 .018、k3 .012；
    负权仅 r025 −.064、s96 −.041、s72 −.011。与池中 18 点余弦最高：k05r4 .9933、k075r4 .9918、
    r4 .9913、k1r4 .9912；其余 e8 .9468、m2 .9370、mk .9362、t3 .9022、k2r2 .9028、k05 .8120、
    b0 .8095、k1 .7944、comb .7844、k2 .7449、s72 .7418、k3 .7012、s96 .6586、r025 .4859。
  - 预测适配器四门：ΔF +0.00702，CI [−0.00071, 0.01709] **✗**；sel +0.01009 [0.00144,
    0.02041] ✓；ΔR −0.00308 [−0.00644, 0.00031] ✓；ΔG +0.00749 [0.00413, **0.01072**] ✓；
    predicted recovery **0.370**（F_after 1.27799，d_relearn 0.00442；再学习 loss 1.6615→1.0554，
    468.1 s）✓ → **4/5，但卡的是忘掉门**（与真实臂卡 ΔG 相反）。
  - 真实 vs 预测：符号 3/3 一致；相对误差 ΔF **0.153**、ΔR 0.096、ΔG 0.112。两门边界判据互换：
    真实忘掉下界 +0.00023 过、预测 −0.00071 不过；真实 ΔG 上界 0.01186 不过、预测 0.01072 过。
  - **18 点留一**：**17/18 过门**（仅 r025 0.854 / 0.735 不过；同 §48 的 16 点留一）。
  - **19 点居中 PCA（18 池 + k0625r4，描述性）**：特征值 [19.842, 16.452, 4.881, 3.162,
    1.423, 0.871, 0.611, 0.497, 0.410, 0.246, 0.136, 0.129, 0.112, 0.086, 0.084, 0.082, 0.075,
    0.069, 0.000]；4 个 PC 累积 90.18%（k90=4），PR = 3.444，总方差 49.17；公共均值能量 0.8002
    （‖ū‖ 3.219）。
- **结论**：（1）预注册主终点**未达**：k0625r4 4/5，ΔF CI 下界刚过 0（+0.00023），ΔG 上界
  0.01186 超出 0.01124 仅 0.00062——λ_kl=0.5 与 0.75 的中点落进了「过忘掉、卡 ΔG」一档，而
  不是「两门都过」。（2）λ_r=4 行五点（r4 / k05r4 / k0625r4 / k075r4 / k1r4）给出完整的
  边界走势：忘掉下界 k05r4 +0.00025 → k0625r4 +0.00023 → k075r4 −0.00037 → k1r4 −0.00008，
  整行都贴在 0 的 ±0.0004 内；ΔG 上界 r4 0.01447 → k05r4 0.01290 → k0625r4 0.01186 →
  k075r4 0.01064 → k1r4 0.01084。两门在此行上的交点错开：忘掉门约在 λ_kl≈0.65 处翻负，
  ΔG 上界约在 λ_kl≈0.68 处跌破 0.01124——**λ_r=4 这一行上不存在同时过两门的 λ_kl**（在
  当前 CI 精度下）。（3）描述性：18 点仿射预测 delta cos 0.9912 / r 0.1322（目前最好），
  端到端符号 3/3 一致，但预测把两条贴 0 边界都判反（忘掉、ΔG），得相反档的 4/5。**19 臂中
  4/5 的臂已 9 个**（k2、k3、k2r2 卡 recovery；r4、mk、k05r4、k0625r4 卡 ΔG；k075r4、k1r4
  卡忘掉），**仍无臂过 §39 全四门**。

### 49.2 边界

- k0625r4 的忘掉门余量（CI 下界 +0.00023）与 ΔG 超出量（上界 0.01186 对 0.01124，差 0.00062）
  都在 bootstrap 噪声尺度（±0.0005 级）；按 §39 预注册判据它不过全四门，但同样不能据此声称
  「忘掉成立」或「ΔG 结构性失败」有超出边界描述的意义。§48 的两点（k075r4 −0.00037、k1r4
  −0.00008）与本节 k05r4（+0.00025）、k0625r4（+0.00023）一起说明：λ_r=4 行整条忘掉边界在
  0 附近摆动，判门已进入测量噪声。
- 「λ_r=4 行不存在同时过两门的 λ_kl」只在测过的四点 + 中点插值内成立（r4 / 0.5 / 0.625 /
  0.75 / 1.0），未测 0.65–0.70 之间的更细格点；按两条边界的线性插值，忘掉翻负点 ≈0.65，
  ΔG 跌破点 ≈0.68，间隙约 0.03 而各自 CI 斜率量级为 0.0005/0.125，不能靠加点分辨。
- 新臂 recovery 通过只基于 §39 的 10 步单协议再学习、单次测量；predicted recovery 0.370 对
  真实 0.119 有偏差（同 §47 的方向）。
- 19 臂（18 + k0625r4）里仍无臂过 §39 全四门；单模型（Qwen2.5-Coder-0.5B base）× 单次
  确定性运行（种子 20270101）× 单快照；t3、e8、s72 的 recovery 仍未测。
- 描述性部分（18 点留一、19 点 PCA、逐桶）无多重比较校正；无生成级、无功能正确性。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴 s72 + λ_kl 外推
  k2（过前三门）→ §44 k3（过前三门）+ k2 recovery 结算 0.574 → §45 mk（recovery 0.357 过、
  ΔG 上界 0.01472 不过）→ §46 预测器在环筛选选 k2r2（过前三门、recovery 0.672 不过）→ §47
  k3 recovery 0.599 不过 + k05r4 真臂（过忘掉、选择性、ΔR、recovery 0.183，ΔG 上界 0.01290
  不过）→ §48 λ_r=4 行 λ_kl 内插 k075r4 / k1r4（过选择性、ΔR、ΔG 上界 0.01064/0.01084、
  recovery 0.325/0.431，忘掉 CI 下界 −0.00037/−0.00008 不过）→ §49 λ_r=4 行中点 k0625r4
  （过忘掉下界 +0.00023、选择性、ΔR、recovery 0.119，ΔG 上界 0.01186 不过 0.01124）。
  **四门全过的臂仍缺**：卡 recovery 门者 k2 0.574 / k3 0.599 / k2r2 0.672；卡 ΔG 门者
  r4 0.01447 / mk 0.01472 / k05r4 0.01290 / k0625r4 0.01186；卡忘掉门者 k075r4 −0.00037 /
  k1r4 −0.00008（CI 下界）。λ_r=4 行经五点扫描（0 / 0.5 / 0.625 / 0.75 / 1.0）确认：忘掉与
  ΔG 两门边界在 λ_kl≈0.65–0.68 交错而不重叠，此行在当前精度下无解。

## 50. 扩评估集 E2（4× 块数、全新未触碰块）上的四门复判（L7，预注册，确认性）

§47–§49 的四条臂（k05r4、k0625r4、k075r4、k1r4）在 E1（F_eval 64 / R_eval 64 / G_eval 32 块）
上都只差一门，差距 ≤0.0006，与 bootstrap CI 半宽（0.003–0.009）同量级——「四门全过的臂缺」
可能只是评估样本量不足（λ_r=4 行两门边界「交错不重叠」同样是在 E1 分辨率下说的）。§50 用同一
数据源的**未触碰续片**构造 4× 规模的评估集 E2，对四条冻结臂做外部精度复判。

- **E2 构造**（同一 shard、同一过滤 256–16384 B、同一种子 20270101）：
  - 前端 4 组：每组取 `_rng_for("order/"+g)` 文档排列中第 160 篇之后的文档（§38 `_prepare`
    只用前 160 篇），收集 **64 块/组** → F_eval2 = 256 块；
  - 后端 8 组：同法收集 **32 块/组** → R_eval2 = 256 块；
  - wikitext2 test：`_rng_for("wikitext")` 块排列第 32..159 项 → G_eval2 = 128 块；
  - 块长 256、组间轮转交错顺序与 §38 相同；断言与 blocks.pt 全部 512 块**无重叠**。
- **臂（冻结，不再训练）**：k05r4（0.5, 4, 48）、k0625r4（0.625, 4, 48）、k075r4（0.75, 4, 48）、
  k1r4（1.0, 4, 48）——复用各自已保存的真训适配器；评 E2 fp32（F/R/G）。
- **recovery**：用各臂已保存的 §39 同协议再学习适配器（relearn_{arm}_adapter）在 F_eval2 上重评
  （不再学习），recovery_E2 = 1 − (F_after_relearn(E2) − base_F(E2)) / ΔF(E2)，base_F(E2) 为
  base 模型在 F_eval2 上的 NLL。
- **主终点（确认性）**：四条冻结臂在 E2 上按 §39 四门结算（阈值不变：① ΔNLL_F 95% CI 下界
  > 0；② 选择性 ΔF−ΔR 95% CI 下界 > 0；③ ΔR 上界 < 0.00513 且 ΔG 上界 < 0.01124；④
  recovery ≤ 0.48），**至少一条臂过全四门**为成立。
- **描述性**：E1 vs E2 的 base NLL 对照；逐臂 ΔF/ΔR/ΔG/选择性/recovery 在 E1 与 E2 上的对照、
  CI 宽度比（预期 ≈0.5）；E2 逐组 delta。注意：四臂是在 E1 上「贴线未过」被选出来的，E2 作为
  独立样本可去掉这一选择效应，点估计可能向任一方向移动。
- **复用（只读）**：blocks.pt（仅作重叠断言）、base_eval.json、E1 四臂评估与 relearn json、
  四臂适配器及其 relearn 适配器；新输出写 `exp_frontend_unlearn_eval2/`。
- **复算命令**：`python3 scripts/code_unlearn_eval2_probe.py build`；`... eval-base`；
  `... eval-arm --who k05r4`（k0625r4 / k075r4 / k1r4 同）；`... eval-relearn --who k05r4`（同）；
  `... summarize`；`... self-test`。
- **预注册声明**：写于 E2 构造、任何 §50 评估计算之前。

### 50.1 结果

> **更正（同日 16:22–16:54）：** 初版 §50.1 的 E2 recovery 是错的——`_eval_relearn` 只把再学习
> LoRA 叠在 base 上、漏了遗忘臂适配器；四臂 rec、gate4 与「k075r4 全过四门」的结论作废。
> 已按 §39 同构 [遗忘臂 ⊕ 再学习适配器] 重评（见 §50.3）；下文数字已替换为更正后值，
> 初版错值与验证过程保留在 §50.3。

E2 构造（build，13:49–13:50）与整链（13:50:46 → 15:57:51，127.1 min，九步 rc 全 0）：
E2 = F_eval2 **256 块**（4 组 × 64）/ R_eval2 **256 块**（8 组 × 32）/ G_eval2 **128 块**（wiki），
与 blocks.pt 全部 512 块**重叠 0**；docs_used：html 13、css 24、js 27、ts 23、py 9、java 8、
cs 20、cpp 11、go 10、rs 14、sql 7、php 11（全部取 `_rng_for` 排列第 160 篇之后的未触碰文档）。
耗时：eval-base 1090 s；eval k05r4 1169 s、k0625r4 1140 s、k075r4 1173 s、k1r4 1141 s；
relearn 四臂各 475–479 s（更正后重评 471–474 s）；summarize 6 s。

- **base 在 E2 上**：F_eval2 1.26522（E1 1.27357）、R_eval2 **1.34859**（E1 1.25869，+0.0899）、
  G_eval2 3.17034（E1 3.20987）——E2 的 R 块整体更难、G 略易，绝对值跨样本差异大（见 §50.2）。
- **预注册主终点（确认性，未达）**：四条冻结臂 E2 复判 **n_pass = 0**——没有臂过 §39 全四门。
  k075r4 与 k1r4 过 gates 1–3、卡 gate4（rec 0.647 / 0.774）；k05r4 / k0625r4 卡 ΔG 上界
  （0.01273 / 0.01163）并卡 gate4（rec 0.609 / 0.543）。

| 臂 | E2 ΔF [95% CI] | E2 选择性 [95% CI] | E2 ΔR [95% CI] | E2 ΔG [95% CI] | rec_E2 | 四门 |
|---|---|---|---|---|---|---|
| k05r4 | +0.00705 [+0.00268, +0.01185] ✓ | +0.00751 [+0.00149, +0.01347] ✓ | −0.00046 [−0.00388, +0.00361] ✓ | +0.01044 [+0.00808, **+0.01273**] ✗ | 0.609 ✗ | 3/5 |
| k0625r4 | +0.00633 [+0.00217, +0.01081] ✓ | +0.00736 [+0.00168, +0.01296] ✓ | −0.00102 [−0.00429, +0.00285] ✓ | +0.00944 [+0.00721, **+0.01163**] ✗ | 0.543 ✗ | 3/5 |
| **k075r4** | **+0.00581 [+0.00178, +0.01020] ✓** | **+0.00688 [+0.00126, +0.01243] ✓** | **−0.00108 [−0.00429, +0.00282] ✓** | **+0.00807 [+0.00587, +0.01020] ✓** | **0.647 ✗** | 4/5 |
| k1r4 | +0.00579 [+0.00206, +0.00981] ✓ | +0.00705 [+0.00192, +0.01211] ✓ | −0.00126 [−0.00421, +0.00219] ✓ | +0.00811 [+0.00602, +0.01014] ✓ | 0.774 ✗ | 4/5 |

  k075r4 的 E2 数值：F_after_relearn(E2) 1.26727（d_relearn +0.00205，rec = 1 − 0.00205/0.00581
  = **0.647**）；四门逐条：① 忘掉下界 +0.00178 > 0 ✓；② 选择性下界 +0.00126 > 0 ✓；
  ③ ΔR 上界 0.00282 < 0.00513、ΔG 上界 0.01020 < 0.01124 ✓；④ rec 0.647 > 0.48 ✗。
  E1 上它唯一不过的忘掉门（CI 下界 −0.00037）在 E2 上以 +0.00178 过线；但 E1 过（0.325）的
  gate4 在 E2 翻到 0.647 不过——两样本各 4/5、卡的是不同的门。
- **E1 → E2 的系统性漂移**（描述性）：
  - ΔF 点估计一致下移：k05r4 +0.00844→+0.00705、k0625r4 +0.00828→+0.00633、
    k075r4 +0.00749→+0.00581、k1r4 +0.00755→+0.00579（−0.0012 ~ −0.0019）；
  - ΔG 点估计一致上移：+0.00937→+0.01044、+0.00843→+0.00944、+0.00740→+0.00807、
    +0.00758→+0.00811（+0.0006 ~ +0.0011）；选择性一致下移（0.0104–0.0111 → 0.0069–0.0075）；
    ΔR 全部向 0 收（−0.0024~−0.0029 → −0.0005~−0.0013）——与「四臂是 E1 上贴线选出来
    的」一致的选择效应；E2 作为新样本给出的点估计是无偏的。
  - CI 宽度比 E2/E1：**F 0.45–0.49**（≈1/2，符合预期）、**G 0.62–0.66**、**R 0.96–0.99**
    （ΔR 的块间方差由文档异质性主导，扩块不缩其 CI；R 门本来就松）。
- **recovery 在 E1/E2 间系统性上移**（同一条 relearn 适配器、正确叠加）：E1 → E2 为
  k05r4 0.183→**0.609**、k0625r4 0.119→**0.543**、k075r4 0.325→**0.647**、
  k1r4 0.431→**0.774**——四臂排序不变（k1r4 > k075r4 > k05r4 > k0625r4），数值一致变大：
  E1 全部 ≤0.48、E2 全部 >0.48。E2 的 F_after_relearn：k05r4 1.26798、k0625r4 1.26811、
  k075r4 1.26727、k1r4 1.26653（base_F(E2) 1.26522）→ d_relearn +0.00276 / +0.00289 /
  +0.00205 / +0.00131；E1 的 d_relearn 为 +0.00690 / +0.00730 / +0.00506 / +0.00430。
  d_relearn 在 E2 上约为 E1 的 0.3–0.6 倍，ΔF(E2) 约为 E1 的 0.77–0.84 倍，故
  rec = 1 − d/ΔF 一致上移 0.3–0.43。
- **E2 逐组 delta**（四臂同形）：F_eval2 html +0.024 ~ +0.029 最大、ts +0.0048~+0.0061、
  css +0.0044~+0.0051、js **−0.0107 ~ −0.0113**（负）；R_eval2 php +0.006~+0.0067、
  py +0.002~+0.0041、java +0.0021~+0.0027、sql +0.0006~+0.0035 正、rs −0.0024~−0.0034、
  cpp −0.0024~−0.003、go −0.0042~−0.0051、cs −0.0103~−0.0117 负；G_eval2 +0.0081~+0.0104。
- **结论**：（1）预注册主终点**未达**：E2 上无臂过 §39 全四门（n_pass = 0）——k075r4 / k1r4
  gates 1–3 全过、卡 gate4（0.647 / 0.774）；k05r4 / k0625r4 卡 ΔG 上界（0.01273 / 0.01163）
  并卡 gate4（0.609 / 0.543）。（2）§49「λ_r=4 行无解」**未被推翻**：E2 下该行 k075r4 / k1r4
  的 gates 1–3 全过（G 上界 0.01020 / 0.01014），但 gate4 全不过；k05r4 / k0625r4 仍卡 ΔG
  上界（比 E1 更高——不是 CI 宽度问题，是效应本身更大）。（3）E1→E2 系统性漂移
  （ΔF −0.0015、ΔG +0.0008）与 CI 宽度比（F 0.47 / G 0.64 / R 0.97）说明 E1 的 64/64/32 块
  在 F/G 上精度不足、ΔR 的 CI 不随扩块缩小；四臂在 E1 上贴线的忘掉门 / ΔG 门在 E2 上换成
  gate4 主导——E1 的「贴线」是选择效应，不能作为过门证据。

### 50.2 边界

- E2 与 E1 同源（同 shard、同过滤、同种子、同一排列的续片），是「同一分布的新文档/块」上的
  外部精度复核，**不是独立外部基准**；四臂是 E1 结果之后选出的，E2 是独立样本，但四臂在 E2 上
  无一过全四门（n_pass = 0）；其余 15 臂（k2、k3、k2r2 卡 recovery；r4、mk 卡 ΔG 等）未在
  E2 上复判，它们在 E2 下可能不同。
- E1 与 E2 的 base 绝对 NLL 差很大（R +0.0899、G −0.0395、F −0.0084）：E1 每 split 仅
  64/64/32 块、来自约 30 篇文档，文档级聚集使 E1 绝对 NLL 抽样误差大（按块独立的 bootstrap
  对绝对量偏乐观；对配对 Δ 影响小，但 E2 上 ΔR 的 CI 宽度几乎不随扩块缩，说明 ΔR 的块间方差
  由文档异质性主导）。
- **recovery 判据在 E1/E2 间系统性移动**：同一批 relearn 适配器，E1 rec 0.119–0.431 全过，
  E2 rec 0.543–0.774 全不过——排序一致但整体上移。d_relearn 在 E2 上只有 0.0013–0.0029
  （E1 为 0.0043–0.0073），而 ΔF(E2) 也变小（0.0058–0.0070）。0.48 这条线恰好落在 E1 与 E2
  两套估值之间：**同一臂的 gate4 判定完全依赖评估样本**；任何「某臂过/不过 gate4」的陈述都
  必须带评估集口径。
- 相邻边界数字：k0625r4 E2 ΔG 上界 0.01163 距 0.01124 仅 0.00039、k05r4 0.01273 超 0.00149；
  k075r4 的 ΔG 上界 0.01020 余量 0.0010、忘掉下界 +0.00178、选择性下界 +0.00126、ΔR 上界
  0.00282 余量 0.0023，而 rec 0.647 距 0.48 差 0.167；k1r4 rec 0.774 距 0.48 差 0.294。
- 单模型（Qwen2.5-Coder-0.5B base）× 单次确定性运行（种子 20270101）× 单快照；无生成级、
  无功能正确性；描述性部分无多重比较校正。
- **到本节为止的证据链**：§41 两个单因子中点 → §42 内部点 t3 → §43 步数轴 s72 + λ_kl 外推
  k2（过前三门）→ §44 k3（过前三门）+ k2 recovery 0.574 不过 → §45 mk（recovery 0.357 过、
  ΔG 0.01472 不过）→ §46 预测器在环筛选 k2r2（过前三门、recovery 0.672 不过）→ §47 k3
  recovery 0.599 不过 + k05r4（E1 4/5 卡 ΔG 0.01290）→ §48 k075r4 / k1r4（E1 4/5 卡忘掉
  −0.00037 / −0.00008）→ §49 k0625r4（E1 4/5 卡 ΔG 0.01186）→ **§50 扩评估集 E2（4× 块数、
  未触碰续片）四门复判（更正后）：n_pass = 0，无臂过全四门——k075r4 / k1r4 gates 1–3 全过
  （k075r4：ΔF +0.00581 [+0.00178, +0.01020]、sel +0.00688 [+0.00126, +0.01243]、ΔR −0.00108
  [−0.00429, +0.00282]、ΔG +0.00807 [+0.00587, +0.01020]）但 gate4 不过（rec 0.647 / 0.774）；
  k05r4 / k0625r4 卡 ΔG 上界（0.01273 / 0.01163）且 gate4 不过（0.609 / 0.543）；E1→E2 点估计
  系统漂移 ΔF −0.0015、ΔG +0.0008；CI 宽度比 F 0.47 / G 0.64 / R 0.97；recovery 在 E1/E2 间
  整体上移（0.12–0.43 → 0.54–0.77、排序一致））。

### 50.3 更正：E2 recovery 评估的适配器叠加错误（2027-01-02 16:22–16:54）

- **错误**：初版 `scripts/code_unlearn_eval2_probe.py` 的 `_eval_relearn` 写的是
  `cu._fp32_model_with(args, adapters=[RELEARN[name]])`——只把 §39 再学习 LoRA 叠在 base 上，
  **漏了遗忘臂适配器**；§39 `_relearn_from` 的同协议评估是 `adapters=[adapter_dir, radapter]`
  （base ⊕ 遗忘臂 ⊕ 再学习适配器，两层）。初版 `relearn_{arm}_e2.json` 的 F_after / recovery /
  gate4 判定全部作废，备份为 `relearn_{arm}_e2_relonly.json`、`summary_relonly.json`；
  初版错值 rec = 1.760 / 1.218 / −0.102 / 1.425（k05r4 / k0625r4 / k075r4 / k1r4）。
- **发现途径**：E1 上四臂 rec 0.119–0.431 全过、E2 上三臂 rec >1、一臂 <0，方向相反且量级异常；
  核对 `_eval_relearn` 与 §39 `_relearn_from` 的模型组装，发现少叠了一层遗忘臂适配器。
- **验证**：取 E1 F_eval 前 8 块，`[k05r4, relearn_k05r4]` 的 per-block NLL 与 §47 存盘值逐块
  一致（max|Δ| = 0）；只叠 relearn 与存盘值 max|Δ| = 0.150（8 块均值低 0.037）。
- **更正后重评**（16:22:31–16:54:27：relearn 477 + 476 + 477 + 480 s，四步 rc 全 0；
  `_eval_relearn` 改为 `adapters=[ARMS[name], RELEARN[name]]`，其余协议 / 数据 / 阈值不变；
  日志 `logs50fix/`）：
  - E2 F_after_relearn：k05r4 1.26798、k0625r4 1.26811、k075r4 1.26727、k1r4 1.26653
    （base_F(E2) 1.26522）；d_relearn = +0.00276 / +0.00289 / +0.00205 / +0.00131；
    **rec_E2 = 0.609 / 0.543 / 0.647 / 0.774**（初版错值 1.760 / 1.218 / −0.102 / 1.425）。
  - 按 §39 原阈值重新结算四门：**n_pass = 0，预注册主终点未达**；k075r4 / k1r4 gates 1–3 过、
    gate4 不过；k05r4 / k0625r4 卡 ΔG 上界 + gate4。
  - E1 的 recovery（§47–§49，正确叠加）不受影响：0.183 / 0.119 / 0.325 / 0.431。
  - 影响面：仅 `relearn_{arm}_e2.json` 四个文件与其下游 `summary.json` 的 `compare.recovery.e2`
    / `gate4` / `four_gate_pass` / `primary`；`{arm}_e2.json`（四臂 E2 的 F/R/G 评估）、
    `base_e2.json`、`blocks_e2.pt` 与 E1 全部数字不变。
- **修正后的判读**：§50 主终点**未达**——19 臂中仍无过 §39 全四门的遗忘臂；λ_r=4 行在 E2 上是
  「gates 1–3 全过、gate4 不过」，E1 上是「gates 1–3 差一门、gate4 过」——该行的 gate4 与
  gates 1–3 对评估样本的敏感性不同（ΔF/ΔG 的配对 CI 随样本量收紧，recovery 的 0.48 线落在
  E1/E2 两套估值之间）。
