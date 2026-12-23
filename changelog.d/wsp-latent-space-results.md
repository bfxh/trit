### Docs / Research（wspace：隐空间 E1–E4 首轮读数）

- 新增 `docs/research/WSP-LATENT-SPACE-RESULTS.md` 与 benchmark 入口 `benchmarks/wsp-internal-logic/src/latent.rs`（`--latent`），给出 E1 参数潜空间（4×16 QAT 层、残差侧车 rank 扫描与 margin/翻转相关性）、E2 激活 census（`at_least_two_ones`/XOR/加法器 `D_carry`）、E3 合成任务向量几何、E4 离散码本生成 toy（live-z/dead-z）的可复算读数与边界。
- 设计文档、研究索引与 benchmark README 同步链接结果文档。
