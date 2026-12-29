### Docs（翻译欠账第二批：`docs/results` 收尾，`EXTRACT-RESULTS.md` / `LESSONS.md` 全量英文镜像）

- 新增 `i18n/en/docs/results/EXTRACT-RESULTS.md`：自动生成目录的标题、表头、配置描述与复核说明完整译为英文，70 余行数据、模型名、指纹与代码块保持逐项一致。
- 新增 `i18n/en/docs/results/LESSONS.md`：全文镜像 668 行、64 条编号测量经验与工程经验列表，保留全部链接、行内代码 token、数值、公式与对照结论，经 `scripts/docs_translation_gate.py --seal en` 封存。
- `i18n/baseline.json` 存量欠账由 237 条收紧到 235 条，`docs/results/` 已无未翻译文档；全仓门禁通过（corpus=253，baseline=235，en=18）。
