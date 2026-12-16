# 任务：搜索证据聚合底座（trit-evidence M0）

## 级别与当量

**S**（跨 `claim` / `provenance` / `consensus` / `coverage` / `junk` 五个模块；引入四值证据聚合与覆盖账本两个新抽象；有独立 oracle 穷举；允许并鼓励负结果）。M0 预计 2–3 天；M1–M3（查询规划、联邦检索、答案装配）另开任务包。

## 起点

- 仓库：`bfxh/trit`
- 分支：`feat/trit-evidence-m0`
- 起点 SHA：`origin/main` 的 `b3bc1dc8`（2026-11-30）
- 环境：Rust 1.89+；无网络依赖；`trit-belnap` 已在 main 提供 `B4::{consensus,gullibility}`

## 必读（按顺序）

- `docs/positioning/SCOPE.md`（产品接入层不进主库）
- `docs/positioning/LAYERS.md`（algo 层判据）
- `docs/specs/FRONTIER.md` §1.4（基线 / 读数 / 负结果）
- `docs/AGENT-TASK-STANDARD.md` §2（S 级四门槛）
- `docs/positioning/TERNARY-BOUNDARIES.md`（三值结论归 A/B/C/D）

## 目标（G1..G6）

| 编号 | 目标 | 判据（可复算） |
|---|---|---|
| G1 | 四值立场与独立组去重 | 同组多来源只贡献一个组权重；组内用 `gullibility` 保留冲突；`tests/oracle.rs` 对 4×4 双轨真值表穷举，DIFF 0 |
| G2 | 来路权重 | `Tier` 先验 1000/900/600/400/300/100/50；实测可靠度覆盖先验并按 1000 截断；`Provenance::weight` 不溢出 |
| G3 | PIC 裁决 | `T` 必须同时满足 `S≥θ`、`G_s≥k`、`S≥λR`；`F` 对称；`B` 要求两侧 `≥θ/2` 且互不压倒；其余 `N`。手算表 ≥8 例逐条断言 |
| G4 | 覆盖账本 | 无适配器 / 全空有盲区 → `N`；全空无盲区 → `F`；有命中但有盲区 → `B`；无盲区且 ≥2 个适配器命中 → `T`；单源命中 → `B` |
| G5 | 垃圾源评分卡 | 撤稿 / 论文工厂 / 掠夺性期刊硬否决；其余按 `<200` 丢、`<450` 降权、否则保留；六种画像各 ≥1 例 |
| G6 | 门禁与读数 | `cargo test -p trit-evidence` ≥30 条；`clippy -D warnings`；`layers.py` / `module_budget.py` / `frontier_design` / `god_object_surface` 全绿；性能读数入本文 |

## 验收（可复算）

```bash
cargo fmt --check
cargo test -p trit-evidence
cargo clippy -p trit-evidence --all-targets -- -D warnings
python scripts/layers.py
python scripts/module_budget.py
cargo test -p trit-policy --test frontier_design
cargo test -p trit-policy --test god_object_surface
```

期望：全退出码 0；`trit-evidence` 测试数 ≥30；layers 输出 `trit-evidence = algo` 且无回边；module budget 无 `UNCAPPED/GREW/OVER`；两个 policy 门无红。

## 独立 oracle

1. **Belnap 双轨穷举**：`B4` 的 16 个组合逐格用 `(t,f)` 布尔 rails 重算 `consensus` 与 `gullibility`，不调用被测实现当 oracle。
2. **PIC 手算表**：按 `S/R/G_s/G_a` 手算 8 类边界（恰好 θ、θ−1、2:1、3:1、1:3、单组满权重、单源、B 双侧）。
3. **组序穷举**：3 个立场 4³ 种组合 × 6 种排列，验证组内合并不依赖输入顺序。

## 不变量与三值性质

- `consensus` / `gullibility` 的交换律、结合律、幂等、单位元（`B` / `N`）；
- 知识序 De Morgan：`conflation(a ⊗ b) = conflation(a) ⊕ conflation(b)`（`not` 只对真序的 `and/or` 成立）；
- 知识序上下界：`a⊗b ≤ₖ a,b`，`a ≤ₖ a⊕b`；
- 聚合层：断言顺序无关、重复断言幂等、`groups_total` 只数独立组、`support ≤ 1000×G_s`、`refute ≤ 1000×G_a`；
- 弃权不折叠：`N` 不得被当成 `F`，也不得被单源抬成 `T`。

## 性能 / 预算

- 预算：10,000 条断言 × 20 轮聚合，debug 构建 < 2s；内存 O(独立组 + 来源数)，不随断言数线性分配。
- 本机 M0 读数：**约 0.10s**（10,000 条断言 ×20 轮，含 10k 来源/断言构造，debug 测试二进制；预算 2s）。
- 约束：新增 crate 不得让既有 workspace 吞吐/内存退化超过 10%；M0 只加 crate，不改既有路径。

## 负结果（必须留档）

### E1 多源共识（合成证据场，dev 8 种子 ×800，test 12 种子 ×1500）

| 策略 | 幻觉断言率 | 可表态率 | 备注 |
|---|---:|---:|---|
| 见支持即信 | 35.53% | 98.16% | 转载灌票 |
| 只信最权威一条 | 7.86% | — | 单源仍高 |
| 简单多数 | 11.36% | — | 比只信最权威更差 |
| 加权打分 | 4.83% | — | 仍不够 |
| 逐源 B4 共识 | 2.02% | 19.04% | 弃权 80.96% |
| B4 两轨 OR | 3.35% | — | 冲突被放大 |
| **PIC 完整** | **0.23%** | **34.38%** | 弃权 52.40%、争议 13.22%、表态精确 98.58% |

消融：去掉独立组去重 → 1.98%（×8.6）；去掉来路权重 → 0.71%（×3.1）；两者都去掉 → 2.97%。

**结论**：PIC 用 52.40% 的弃权换 0.23% 的幻觉；这是有意的保守。若产品要求更高覆盖率，必须由产品层补检索/澄清，不得把 `N` 硬折成 `T/F`。

### E2 垃圾源评分卡（6 画像 ×400 篇 +20% 信号扰动）

- 垃圾丢弃召回 **96.19%**；漏进正文 **0.88%**；
- 正常源保留 **95.00%**；正常源误丢 **3.25%**。

**边界**：评分卡只判来源级信号，判不了「论文结论本身错误」；`Keep` 不等于真，只等于「允许进入证据池」。

### E3 覆盖账本（3 query ×4 免密钥源，12/12 HTTP 200）

| query | arXiv | OpenAlex | Crossref | GitHub |
|---|---:|---:|---:|---:|
| ternary weight quantization | 5 | 8,661 | 414,834 | 60 |
| three-valued logic retrieval | **0** | 211,232 | 1,434,093 | **0** |
| deep research agent citation grounding | **0** | 20,361 | 15,471,762 | 8 |

**结论**：同一 query 在 arXiv 为 0、OpenAlex 为 21 万——单源会得出相反结论；Crossref 自报 1,500 万是关键词宽匹配，不能当覆盖；GitHub 首条命中可能完全不相关。覆盖账本必须按适配器分别记，不得合并成一个「全网命中数」。

## 非目标

- 不做查询规划、联邦检索、网页抓取、缓存、答案生成、UI、API key 管理；
- 不做训练、不做嵌入模型、不做 reranker；
- 不存正文，只存不透明 `ClaimId` 与来源/组/立场；
- 不在主库实现完整搜索引擎（SCOPE R1）；产品接入在 `bfxh/trit-search`，用 git pin 依赖本 crate。

## 禁区

- 不推 main；不在共享工作树提交；
- 不改判据含义把 `B` 折成 `T` 或把 `N` 折成 `F`；
- 不抬 `module_budget` / `god_object_surface` 台账；
- 不碰 `crates/trit-belnap` 已有语义（只调用，不改）；
- 不把 E1–E3 的合成/探测读数写成「真实全网召回率」。

## 失败模式与回退

- oracle 与实现不一致 → 改实现，不改 oracle 表；
- 组归属不可判定 → 每个来源单独成组（保守，宁可少判 `T`）；
- 覆盖不确定 → 输出 `N`，不输出 `F`；
- 性能超预算 → 先 profile 再决定是否换 `BTreeMap` 为排序 Vec，不得放宽预算；
- 任何做不到的边界 → 写入本文「负结果」与 `CHANGELOG.md`，不许静默删减。
