### Changed（`yara_diff.py` / `yara_scale.py` 补上自测与变异：链上欠账 3 → 1）

- `docs/security/SECURITY-RE.md` 的 N4 表行同时点了 `scripts/yara_diff.py` 与 `scripts/yara_scale.py`，两条欠账一直挂在同一行上：前者是对拍 harness（官方 yara-python vs trit-re sigscan 的四态 diff），后者是规模曲线生成器（固定种子造规则 × 样本，再调 `yara_diff.py` 对拍）。都是读数/差分工具，此前没有自测面。
- `yara_diff.py`：把 stdout 解析抽成 `parse_trit_output(text)`，四态归类抽成 `classify(official, trit, unknown, unsupported)`（UNKNOWN/UNSUPPORTED 从官方集合摘掉、单列成 `gap`），`trit_hits` 与 main 循环改用它；新增 `--self-test`（**12 条**）钉住解析（HIT / UNKNOWN / UNSUPPORTED / 无 tab 行忽略）、四态归类（全等 MATCH、少一条 DIFF、UNKNOWN 与 UNSUPPORTED 摘掉后 MATCH + gap、摘完仍不等 DIFF、同一条两处记只摘一次）与 `iter_samples`（后缀不分大小写、无后缀、单文件直出）。变异新增 5 条，5/5 caught。
- `yara_scale.py`：新增 `--self-test`（**20 条**）钉住 `Xorshift64`（首值钉死 `0x1C38EE1C7`、同种子同序列、异种子异序列、种子 0 退到非零常数、`below` 边界）、`gen_samples`（12 个样本、同种子逐字节复现、异种子换内容、长度 64..511、只含填充与针、至少埋进一根针、至少一根针缺席、每个样本都带填充）与 `gen_rules`（条数、规则名递推、十种形态各归各位、同入参同结果）。变异新增 5 条，5/5 caught —— 头一条 `xorshift` 左移 13→12 首跑 **SURVIVED**（夹具只钉了确定性与范围，没钉序列本身），补一条首值钉值后抓住。
- 台账：`doc_chain_baseline.json` 重播后 **3 → 1**（`SECURITY-RE.md` 清掉 2 条）；义务仍是 **476 条**（72 份在管）。
- 只剩 1 条 / 1 份：`DATASETS.md` → `fetch_textures.py`。
