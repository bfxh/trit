### Docs（翻译欠账第三批：`docs/engineering` 10 篇轻量文档英文镜像）

- 新增 `docs/engineering` 10 篇完整英文镜像：`GPU-TEST-VECTORS.md`、`LOGGING.md`、`HARDWARE-H1.md`、`HARDWARE-H2.md`、`TERNARY-BIAS-AUDIT.md`、`CMD-DRIVER.md`、`CREUSOT.md`、`AGENT-METRICS.md`、`PROOF-TOUCH-GUARD.md`、`WORKTREES.md`。
- 全部经 `scripts/docs_translation_gate.py --seal en` 封存：标题/段落/表格/代码块/引用块/列表结构一致，外部链接、相对链接与行内代码 token 逐项对齐，代码块内测试命令与输出保持原样。
- `i18n/baseline.json` 存量欠账从 235 条收紧到 225 条；全仓门禁通过（corpus=253，baseline=225，en=28），`docs_hygiene.py` 通过。
