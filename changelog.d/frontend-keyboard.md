### Added（前端验证 2.5：页签键盘交互与纯键盘端到端工作流）

- `playground/index.html`：页签实现 WAI-ARIA tabs 的 roving tabindex（选中页签 `tabindex=0`、未选中
  `tabindex=-1`），并在 `.tabs` 上处理 ArrowLeft/ArrowRight/Home/End，自动激活、迁移焦点且首尾循环；
  `setMode` 同步 roving tabindex，保留原有鼠标点击与 `aria-selected`/`aria-labelledby` 行为。
- `playground/verify/driver.mjs` 新增 `typeText(text)`（CDP `Input.insertText`），用于真实键盘输入替换。
- `playground/verify/suites.mjs` 新增 `keyboard-workflow` 场景（19 个场景）：只用真实 CDP 键盘事件验证页签
  ArrowLeft/ArrowRight/Home/End 自动激活、焦点跟随、首尾循环、roving tabindex、`aria-selected` 与面板
  `aria-labelledby` 同步，以及纯键盘端到端流程（Tab 跳过未选中页签、Ctrl+A 替换表达式/赋值、ArrowDown
  切换 Łukasiewicz、Space 求值、Enter 真值表、Space 等价、Ctrl+Enter 解析失败后焦点留在输入框并恢复求值）。
  `accessibility-keyboard` 与 `visual-and-contrast` 的 Tab 顺序改为 11 项可交互控件（未选中页签不在 Tab 序列）。
- 变异门 22 → 26：新增 `tablist-arrow-right-off`、`tablist-home-off`、`tablist-roving-tabindex-off`、
  `error-blur-focus`；4 个变异隔离运行后各自只被 `keyboard-workflow` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2031 项检查/轮；26/26 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2031 项检查全绿。
