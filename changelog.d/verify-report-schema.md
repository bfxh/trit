### Added（M4.1：verify 报告 schema v1 与报告门禁）

`scripts/verify.py` 此前只有扁平 JSON（`engine` + `sync`/`verify`/`bridge` 三块），
没法再加引擎，也没法让门禁只读报告判红绿。这一件把「一个入口、一份报告、一道门禁」落地：

- `scripts/verify.py`：
  - 新增 `--engine verus|all`、`--report PATH`；保留 `--only sync|verify|bridge` 兼容旧用法；
  - 报告升到 `schema: 1`：`engines[]` 每项带 `name / kind / required / status / reason /
    metrics / seconds`，`status` 只有 `pass / skip / fail`；
  - `ok` 的口径：`required` 项必须 `pass`、且没有任何 `fail`；`skip` 不贡献绿；
  - 工具链缺失从「直接抛错」改成一条 `verus.toolchain` 的 `skip` 记录（带理由、`ok=false`），
    报告仍写得出来，门禁能点名为什么没跑。
- `scripts/verify_report_gate.py`：只读报告，不重跑引擎；`schema` 不认识、`engines` 为空、
  重名、`required` 非 `pass`、任何 `fail`、`skip` 没理由（含空字符串）或不在名单里，一律判红；
  `--strict` 连可选 `skip` 也判红。自测 11 条（含旧扁平报告、重名、无理由 / 空理由 skip）。
- `.github/verify-skip-allow.txt`：`name|理由前缀` 名单，只对 `required=false` 的引擎有意义；
  当前留空。
- `.github/workflows/verus.yml`：改成 `--engine verus --report verus-report.json` 写报告，
  再由 `verify_report_gate.py --strict` 判；artifact 照旧上传。

本机读数：`verify.py --only sync --report` 写出 1 项 pass、门禁绿；
`--engine verus` 在本机缺 `verus.exe` 时写出 `verus.toolchain` skip、`ok=false`（门禁会红），
不再只有一句报错；`verify_report_gate.py --self-test` 11/11 通过。
