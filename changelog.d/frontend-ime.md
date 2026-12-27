### Added（前端验证 2.8：输入法组合输入与 Ctrl+Enter 快捷键竞态）

- `playground/verify/suites.mjs`：新增 `ime-composition-guard` 场景（23 个场景）：通过 CDP
  `Input.imeSetComposition` 在 `exprA`、`exprB`、`assign`、`netlist` 四个输入框上制造真实 IME 组合态，
  组合期间按真实 Ctrl+Enter 并等待两个 rAF，断言 `data-seq`/状态/meta/结果不变、keydown 带真实
  `isComposing=true`、焦点与组合中间文本不被提交或清空、组合不提前结束；取消组合后恢复原值，
  组合结束后 Ctrl+Enter 正常求值 `a | b = 1` 且只推进一次 `data-seq`。
- `playground/index.html`：修复 `ime-composition-guard` 首次运行抓到的真实缺陷（组合期间 Ctrl+Enter
  把中间文本 `a | b` 立即求值，`data-seq` 从 1 推到 2 并覆盖旧结果）：全局 keydown 在
  `event.isComposing || event.keyCode === 229` 时直接返回，不拦截也不求值。
- 变异门 33 → 36：新增 `ime-shortcut-no-guard`、`ime-shortcut-wrong-key`、`ime-shortcut-exprA-only`；
  3 个变异隔离运行后各自只被 `ime-composition-guard` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2248 项检查/轮；36/36 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2248 项检查全绿。
