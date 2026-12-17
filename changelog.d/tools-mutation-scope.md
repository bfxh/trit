### Added（`tools/*.py` 门禁纳入变异覆盖）

- `mutation_check.py --gate-scope` 现在同时审计 workflow / registry fast cmd 点名的 `tools/*.py`
  门禁（28 道），缺变异条目直接判红；`scripts/mutant_scope_baseline.txt` 不新增冻结项。
- 28 个 tools 门各补一条由真实断言杀死的变异（`scripts/mutants/tools__*.py.json`）；变异条目支持
  可选的 `test_args`（子命令 / `-SelfTest` / 无参运行），自测 225/225。
- `cmd_driver`、`task_evidence`、`guard_redteam`、`work_bench` 自测失败行统一打 `FAIL ...`，变异门能点名；
  其余 `FAIL:` 输出也被归类为断言失败。
- `python scripts/mutation_check.py --pkg tools/<name>.py` 共 28/28 条断言抓住，0 存活 0 崩溃。
- `mutation.yml` 自测依赖补 `openpyxl`（`work_bench` 的 XLSX 夹具在无该依赖的 Linux runner 上会让基线自检判红）。
