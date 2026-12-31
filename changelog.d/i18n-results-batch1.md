### Docs（翻译欠账第一批：`docs/results` 9 篇英文镜像 + formatter fixtures 排除）

- 为 `docs/results/` 新增 9 篇完整英文镜像：`TEXTURE-RESULTS.md`、`RESULTS.md`、`PARTS-RESULTS.md`、`DEPTH-RESULTS.md`、`WSP3-RESULTS.md`、`WSP-STS-BENCH.md`、`WSP-STS.md`、`WSP-E2E-RESULTS.md`、`WSP-STS-TUNED.md`，经 `scripts/docs_translation_gate.py --seal en` 封存源/译文摘要并逐块保持标题、表格、代码块、链接与行内代码 token 一致。
- `i18n/excluded.json` 新增 `crates/trit-fmt/tests/fixtures/**`：formatter 测试夹具的 Markdown 字节是断言输入/期望，不应当作用户文档翻译；同步从 `i18n/baseline.json` 移除被排除的 94 条记录，存量欠账由 340 条收紧到 237 条。
- 全仓 `python3 scripts/docs_translation_gate.py` 通过（corpus=253，baseline=237，en=16），门禁 `--self-test` 32/32 通过；其余存量文档后续按 `docs/engineering`、`docs/research`、根目录 README 等分批补齐。
