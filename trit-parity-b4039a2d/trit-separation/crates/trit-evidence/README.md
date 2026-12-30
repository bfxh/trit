# trit-evidence：搜索证据聚合底座（M0）

给搜索/研究型智能体用的**纯证据代数**：不联网、不抓取、不存正文，只把「谁、在哪个独立组、什么来路、支持还是反对」折算成可复算的 `T/F/B/N` 裁决，并判断一次检索的覆盖账本够不够格说「没搜到」。

产品接入（查询规划、联邦检索、抓取、答案装配、评测）在 `bfxh/trit-search`，不进入主库。设计与验收见 `docs/specs/SEARCH-EVIDENCE-TASK.md`。

## 为什么不是多数票

同一篇通稿被 20 家媒体转载，多数票会把它当 20 票。`trit-evidence` 先按**独立组**去重：组内用 Belnap 轻信合并（两轨 OR，保留冲突），组权重取组内最大值；组间才计质量。这样转载只能贡献一个组，不能灌票。

## 数据结构

```text
Provenance { source, group, tier, reliability }
Assertion  { claim, source, stance: B4 }
```

- `B4` 直接用 `trit-belnap` 的 `T / F / B / N`：`B` 表示来源同时给出支持与反对证据。
- `Tier` 先验：一手 1000 / 同行评议 900 / 预印本 600 / 媒体 400 / 博客 300 / 内容农场 100 / 匿名 50（千分位）。
- `reliability` 可用实测覆盖先验；超过 1000 截断。
- 来源未登记时按匿名处理，单独成组（组 id = `u32::MAX - source`），不会和显式组合票。

## PIC 裁决

```text
T  ⇔ S ≥ θ  ∧  G_s ≥ k  ∧  S ≥ λ·R
F  ⇔ R ≥ θ  ∧  G_a ≥ k  ∧  R ≥ λ·S
B  ⇔ S,R ≥ θ/2  ∧  S < λ·R  ∧  R < λ·S
N  其余
```

默认 `θ=1500`（1.5 条满权重来源）、`k=2`（两个独立组）、`λ=3000`（3 倍压倒）。`k≥2` 是硬门槛：一条权威来源只能贡献质量，不能单独定真。

`B` 组的质量同时计入 `S` 和 `R`，所以「一个来源内部冲突」不会被当成单边支持。

## 覆盖账本

`judge_coverage(&[AdapterReport])` 按适配器分别记录可达 / 盲区 / 失败 / 命中：

| 情形 | 裁决 |
|---|---|
| 没有适配器 | `N` |
| 全空且有盲区/失败 | `N` |
| 全空且全部可达 | `F` |
| 有命中但有盲区/失败 | `B` |
| 有命中、无盲区、≥2 个适配器命中 | `T` |
| 有命中、无盲区、单适配器命中 | `B` |

失败按盲区处理。`N` 不等于 `F`：`F` 是「看过了，没有」，`N` 是「没看全，不知道」。

## 垃圾源评分卡

`QualityCard` 把来源信号折成整数分与三档处置：

- **硬否决**：撤稿 / 论文工厂 / 掠夺性期刊 → `Drop`；
- `< 200` → `Drop`；`< 450` → `Downrank`（权重 ×0.5）；其余 → `Keep`。

它只判来源级信号，判不了「论文结论本身错误」。`Keep` 只代表允许进入证据池，不代表真。

## API

| API | 作用 |
|---|---|
| `Assertion::new(claim, source, stance)` | 构造一条来源表态 |
| `Provenance::new(source, group, tier)` | 按层级先验构造来路 |
| `Provenance::with_reliability(w)` | 覆盖实测可靠度（截断到 1000） |
| `aggregate(claim, assertions, sources, config)` | 聚合一条断言，返回 `Consensus` |
| `judge_coverage(&reports)` | 覆盖账本裁决 |
| `QualityCard::verdict()` | 垃圾源三档处置 |
| `QualityCard::weight_permille()` | 处置对应的权重乘数 |

`Consensus` 同时给出 `verdict`、`support`、`refute`、`groups_for`、`groups_against`、`groups_total`，便于账本落盘与对拍。

## 示例

```rust
use trit_belnap::B4;
use trit_evidence::{
    aggregate, Assertion, ClaimId, ConsensusConfig, GroupId, Provenance, SourceId, Tier,
};

fn main() {
    let sources = [
        Provenance::new(SourceId::new(1), GroupId::new(1), Tier::PeerReviewed),
        Provenance::new(SourceId::new(2), GroupId::new(2), Tier::Preprint)
            .with_reliability(700),
    ];
    let assertions = [
        Assertion::new(ClaimId::new(7), SourceId::new(1), B4::T),
        Assertion::new(ClaimId::new(7), SourceId::new(2), B4::T),
    ];
    let consensus = aggregate(
        ClaimId::new(7),
        &assertions,
        &sources,
        ConsensusConfig::default(),
    );
    assert_eq!(consensus.verdict, B4::T);
    assert_eq!(consensus.support, 1_600);
}
```

## 读数（本机 M0）

- `cargo test -p trit-evidence`：**36 条**，全绿；
- 性能预算：10,000 条断言 × 20 轮聚合，debug 测试二进制 **约 0.10s**（含构造 10k 来源/断言），预算 2s；
- `cargo clippy -p trit-evidence --all-targets -- -D warnings`：干净。

## 负结果（摘要）

E1 合成证据场（test 12 种子 ×1500）：简单多数幻觉 **11.36%**、只信最权威 **7.86%**、逐源 B4 共识 **2.02% 但弃权 80.96%**、PIC **0.23% 幻觉 / 34.38% 可表态 / 52.40% 弃权**。PIC 的保守是故意的：宁可弃权，不把单源转载写成真。

E2：垃圾丢弃召回 **96.19%**、漏进正文 **0.88%**、正常源保留 **95.00%**、误丢 **3.25%**。

E3：同一 query 在 arXiv 为 **0**、OpenAlex 为 **211,232**；Crossref 自报 1,500 万是宽匹配，不能当覆盖。单源会得出相反结论，所以覆盖必须按适配器记账。

完整读数与复算说明见 `docs/specs/SEARCH-EVIDENCE-TASK.md`。

## 不做什么

- 不做查询规划、联邦检索、抓取、缓存、答案生成、UI；
- 不做训练 / 嵌入 / reranker；
- 不存正文，只存不透明 `ClaimId` 与来源/组/立场；
- 不在主库塞完整搜索引擎。
