### Docs（翻译欠账第四批：`docs/specs` 7 篇 + `crates/trit-immune` 7 篇轻量文档英文镜像）

- 新增 `docs/specs` 7 篇完整英文镜像：`README-SPEC.md`、`FRONTIER.md`、`S-PLUS-TASK-TEMPLATE.md`、`S-PLUS-TRIVEC-BRIDGE.md`、`FRONTIER-FORMATTER-TASK.md`、`SEARCH-EVIDENCE-TASK.md`、`TRIVEC-REFINEMENT.md`，`docs/specs` 存量欠账清零。
- 新增 `crates/trit-immune` 7 篇完整英文镜像：`docs/ADV-BRIDGE.md`、`docs/DESIGN-PIPELINE.md`、`docs/GOAL.md`、`docs/REPO-TEMPLATE.md`、`docs/UPSTREAM.md`、`docs/RESEARCH.md`、`fuzz/README.md`。
- 全部经 `scripts/docs_translation_gate.py --seal en` 封存：标题/段落/表格/代码块/引用块/列表结构一致，外部链接、相对链接与行内代码 token 逐项对齐，代码块内测试命令保持原样。
- `i18n/baseline.json` 存量欠账从 225 条收紧到 211 条；全仓门禁通过（corpus=256，baseline=211，en=45），`docs_hygiene.py` 通过。
