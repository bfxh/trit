### Docs（翻译欠账第七批：`docs/engineering` 4 篇文档英文镜像）

- 新增 `docs/engineering` 4 篇完整英文镜像：`AGENT-MODELS.md`、`AGENT-REDTEAM.md`、`AGENT-SANDBOX.md`、`AGENT-STABILITY.md`。
- 全部经 `scripts/docs_translation_gate.py --seal en` 封存：标题/段落/表格/代码块/引用块/列表结构一致，外部链接、相对链接与行内代码 token 逐项对齐，代码块内命令与模板保持一致。
- `i18n/baseline.json` 存量欠账从 202 条收紧到 198 条；全仓门禁通过（corpus=256，baseline=198，en=58），`docs_hygiene.py` 通过。
