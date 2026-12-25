# 真实 MiniLM STS 任务编辑闭环

状态：**已实现**（`crates/trit-wspace/examples/sts_task_loop.rs` +
`export_sts_embeddings.py`）；在 `all-MiniLM-L6-v2` 的真实 STS 句向量上，单层 `query`
三值学生把全量 1379 对判别错误从 242 降到 233（`train_ratio=4`、40/60 切分、32 步，
seed 7），保持集 1137 对零回归，`certificate.certified=true`。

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
- test 只用于最终复核与报告，不参与候选扫描；train/test 都是同一批真实 STS 对，
  不是跨数据集泛化。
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

## 5. 未证栏

- 只测了 `all-MiniLM-L6-v2` 的 384 维 `query` 单层；未测完整 6 层学生、未测
  BitNet b1.58 或更大模型，也未做层 0 输入导出（`export_bert6.py` 路线未用）。
- 未与全量微调、仅偏置编辑、两坐标联合编辑、beam/多步代理搜索对照。
- 未做 32 步的多 seed 统计与置信区间（只测了 seed 7）；16 步 3 seed 已显示证书有失败案例。
- test/train 来自同一 STS split 随机切分，不是跨领域 held-out；`threshold=0.5` 未调。
- 没有把该闭环接入 CLI/MCP；目前只作为 release example 复算。