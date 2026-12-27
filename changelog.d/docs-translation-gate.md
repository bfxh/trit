### Added（文档翻译契约与完整性门禁）

- 新增 `i18n/` 多语言镜像布局与 `scripts/docs_translation_gate.py`：按语言清单锁定源/译文 sha256，逐块比对标题、段落、列表、代码块、表格、链接与行内代码 token，并检查英文正文残留中文与 TODO；新增文档缺完整译文直接判红，存量未译清单 `i18n/baseline.json` 只减不增。
- 首批提供 6 篇完整英文镜像：`CONTRIBUTING.md`、`GOVERNANCE.md`、`docs/specs/TERMINOLOGY.md`、`docs/specs/DOCUMENTATION.md`、`docs/specs/DOC-INDEX.md`、`docs/positioning/TERNARY-BOUNDARIES.md`；`scripts/docs_translation_gate.py` 已接入 CI docs-gates 并带 9 条变异条目。
- 在 `docs/specs/DOCUMENTATION.md` 增加文档翻译硬规则，README 增加翻译契约入口。
