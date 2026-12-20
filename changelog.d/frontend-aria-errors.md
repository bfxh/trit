### Added（前端验证 3.1：字段级错误语义与无障碍描述）

- `playground/index.html`：出错时清除旧字段错误标记，并按操作与错误文案仅给对应输入框设置
  `aria-invalid="true"` 与 `aria-describedby="status"`（赋值类→`assign`、表达式/真值表解析→`exprA`、
  等价左/右式→`exprA`/`exprB`、ATPG 网表→`netlist`）；成功重跑或切换模式时清除全部标记，旧结果不覆盖。
- `playground/verify/suites.mjs`：新增 `accessible-error-fields` 场景，通过真实 DOM 与 CDP
  `Accessibility.getPartialAXTree` 校验 `invalid`/`description` 与错误状态文案逐字一致，覆盖赋值、表达式 A、
  等价左/右式、ATPG 未知门与 11 输入超限、修复重跑清除与切到 Belnap 清除，共 143 项检查；套件 25 → 26 个场景。
- 变异门 44 → 48：新增 `error-invalid-attr-missing`、`error-describedby-missing`、
  `error-field-misattributed`、`error-stale-invalid`；4 个变异隔离运行后各自只被
  `accessible-error-fields` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2473 项检查/轮；48/48 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2473 项检查全绿。
