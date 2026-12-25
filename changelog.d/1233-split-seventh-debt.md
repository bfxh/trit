### Changed（第七批模块预算债务拆分）

- `scripts/mutation_check.py` 2571 → 537 行，按职责拆成：
  - `scripts/mutation_check_registry.py`（651 行）：目标解析、preflight、分片/对账、门禁面审计；
  - `scripts/mutation_check_runtime.py`（436 行）：命令执行、超时杀树、单实例锁、进度落盘、并行分片；
  - `scripts/mutation_check_cli.py`（82 行）：`--shard` / `--partition` / `--parallel` 等命令行参数解析；
  - `scripts/mutation_check_selftest.py`（742 行）+ `scripts/mutation_check_selftest_shards.py`（302 行）：227 条自测按主链与分片/门禁面拆分，通过 `run_selftest(api)` / `run_tail(api, check)` 注入被测模块。
- 变异条目按锚点重指向拆分后的模块；`python scripts/mutation_check.py --pkg scripts/mutation_check.py` 66/66 caught；module budget 债务 24 → 23。
