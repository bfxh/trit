# 真实 MiniLM STS 任务编辑闭环

状态：**已实现**（`crates/trit-wspace/examples/sts_task_loop.rs` +
`sts_beam_loop.rs` + `export_sts_embeddings.py`）；在 `all-MiniLM-L6-v2` 的真实 STS 句向量上，单层 `query`
三值学生把全量 1379 对判别错误从 242 降到 233（`train_ratio=4`、40/60 切分、32 步，
seed 7），保持集 1137 对零回归，`certificate.certified=true`。另新增共享 RL 策略预筛 +
束搜索与随机预筛对照（见 5 节），保持集硬约束 `--guard-keep off|train|all`
（train-safe 与 oracle 诊断，见 6 节），以及 train 内 K 折交叉验证
`--cv-folds K` 与 validation 保持集 `--guard-keep val`（见 7 节）。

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
- 没有与监督式/梯度式提议器对照，也没有证明比全量微调更强。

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
`search.rs`、`guard.rs`、`policy.rs`、`cli.rs`、`math.rs`、`run.rs`、`data.rs`、
`cv.rs`、`validate.rs`）把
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

## 8. 未证栏

- 只测了 `all-MiniLM-L6-v2` 的 384 维 `query` 单层；未测完整 6 层学生、未测
  BitNet b1.58 或更大模型，也未做层 0 输入导出（`export_bert6.py` 路线未用）。
- 已做全候选/策略预筛束搜索与多步对照（第 5 节），但仍未与全量微调、仅偏置编辑、
  两坐标联合编辑对照；束搜索也只测了 `horizon=1/2`、`beam_width=1/4/16` 与少量窗口，
  没扫联合网格或更长 horizon。
- 共享策略只在合成 4→8→1 两处破坏任务上训练，未在 STS 上微调；第 5/6/7 节的 16 维
  特征映射是单层近似（activation/column 统计用 train/fit 句向量，未测 test 统计泄漏边界）。
- 保持集硬约束与 CV 测了 `off|train|all|val`、5 折、seed 7/11/23 主配置和 seed 7
  大窗口/32 步；未测 2/10 折、重复 CV/嵌套超参选择、置信区间或显著性检验，也未测
  软惩罚、按回归数分级评分或与 beam 目标加权组合。`val` 是 train 内 validation
  保持集（用 val 标签过滤），不是独立测试集，不能当泛化结论。
- test/train 来自同一 STS split 随机切分，不是跨领域 held-out；`threshold=0.5` 未调。
- 没有把该闭环接入 CLI/MCP；目前只作为 release example 复算。