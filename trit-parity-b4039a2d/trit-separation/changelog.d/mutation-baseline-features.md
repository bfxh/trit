### Fixed（工具）

- `scripts/mutation_check.py` 的基线自检现在会把条目的 `features` 透传给 `run_tests`，并将 `features` 纳入基线缓存键，修复同时声明 `target` 与 `features` 时误报 `BASELINE NO TESTS` 的问题。
- 自检新增 feature 透传断言，并登记对应变异检查。
