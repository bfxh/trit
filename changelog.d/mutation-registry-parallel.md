### Fixed（门禁间接调用面补齐 + 纯脚本变异并行跑）

- `mutation_check.py` 的 `cited_gates()` 现在读取 `.agent/checks/registry.json` 中 CI（`tools/checks.sh run -Ci`）会执行的 fast 非 `local_only` `cmd` 门的 `run` 字段，堵住 workflow 只点名 `tools/checks.sh` 时看不见间接门（`scripts/fetch_guard.py`）的漏检；`--gate-scope` 覆盖门数 59 → 62。
- `scripts/fetch_guard.py` 兼容 `--self-test`（保留 registry 用的 `--selftest`），补 `scripts/mutants/scripts__fetch_guard.py.json` 6 条语义变异，本地 6/6 caught。
- `.github/workflows/mutation.yml` changed job 对纯脚本/bash 目标追加 `--parallel 4`（临时检出分片、主进程按全表对账，判定力不变）；Rust 文件改动仍串行以避免重复编译 target。
