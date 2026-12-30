### Added（`dev.py fast`：文档/脚本改动也跑轻量 Python 门）

- `scripts/dev.py fast` 在 Rust 门之前按改动面补跑轻量 Python 门：文档/`*.md`/`changelog.d` 改动跑 `docs_hygiene.py`、`doc_gate.py`、`doc_pointers.py`；`scripts/**` 改动跑 `test_surface.py`；两者都改则两组都跑。只改文档/脚本时不再什么都不查。
- 自测从 15 项增到 18 项，新增脚本变异 1 条；`docs/engineering/BUILD-PERF.md` §13 同步说明，`ci` 模式仍只跑 Rust 四门。
