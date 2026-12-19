### Added（前端验证 2.1：固定种子差分模糊测试与模糊 oracle 反控）

- 新增 `fuzz.mjs`：2 个固定种子 `0x5eedf001` / `0x5eedf002` 生成 600 条模糊用例（默认 `--fuzz 600`，
  `--fuzz 0` 关闭），覆盖 `evalExpr` / `truthTable` / `equivalent` / `belnapEval` / `belnapTable` /
  `belnapEquiv` / `atpg` 七种操作，包含 523 条正常输入与 77 条故意畸形输入（坏语法、坏赋值、坏语义、
  越限变量数、坏网表）。
- `suites.mjs` 新增 `api-fuzz` 场景：浏览器 WASM 与原生 oracle 逐条比对成功输出与错误文案；
  并先用 35 条语料自检生成器确定性、种子敏感性、七操作/三语义覆盖与合法/畸形混合；报告写入
  `metrics.fuzz`（cases / malformed / success / errors / ops / generatorSelfTest）。
- `cli.mjs` 新增 `--fuzz <n>`，报告顶层新增 `fuzz.count` 与 `fuzz.seeds`；`mutants.mjs` 新增模糊
  oracle 篡改控制 `fuzz-oracle-tamper`，要求报错包含 `FUZZ 差分不一致`（与 `oracle-tamper` 并列 2 个控制）。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation`）：
  PASS；111 条预置差分 + 600 条模糊 × 2 轮，1713 项检查/轮；15/15 个变异被杀；两个 oracle 篡改控制均被抓；
  恢复原站后 1713 项检查全绿。
