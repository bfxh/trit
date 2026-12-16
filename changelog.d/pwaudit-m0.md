### Added（口令审计 M0 进 workspace：三值判定 + 可复算台账 + 三档排序）

- 新增 `crates/pwaudit/`：零依赖离线口令审计。`--targets` / `--dict` / `--out` / `--i-own-this` 必填；三值判定 `cracked` / `not_within_budget` / `unknown`，台账只落命中候选的 `sha256` 与长度，不落明文。
- 判据 J1–J7：预算口径、重跑一致、命中率、吞吐、隐私、护栏（URL/缺授权/掩码超界）、排序不增删候选；逐条证据写进 `docs/security/PWAUDIT-READINGS.md`。
- 排序三档：`--order class`（规则类别铺开）/ `rank`（尾巴常见度分块）/ `score`（`--score` 块权重 + 可选 `--freq` 词频，训练只用于排序）。三者候选多重集合与命中结果一致，只有 `tries` / `elapsed_ms` 变；`via` 允许在年份与四位数字重叠处改归因（可数、可解释）。
- 读数（合成语料，`n=300` 多 seed）：`rank` 对 `class` 2.44–3.66×（中位 2.89×）；`score` 用 seed 1–5 训练、6–10 留出，对 `class` 3.07–4.63×（中位 3.92×），对 `rank` 1.26–1.43×；词频消融无增益，默认不传。
- 源码按模块预算拆到 `rules/{mod,mask,score,tests}.rs`，单文件 ≤800 行；`scripts/pwaudit_seeds.py` 做多 seed 对照与 J7 逐条比对，`scripts/pwaudit_train.py` 只产出权重/词频两组数字。
- 文档：`docs/security/PWAUDIT.md`（设计与边界）、`docs/security/PWAUDIT-READINGS.md`（读数与复算命令）；索引与互链已接进 `docs/README.md`。
