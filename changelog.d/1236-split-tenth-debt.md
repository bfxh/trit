### Changed（第十批模块预算债务拆分）

- `playground/verify/suites.mjs` 2771 → 56 行，保留 `runCoreVerification` 入口、静态服务器编排与场景执行器，拆出：
  - `playground/verify/suite_checks.mjs`（77 行）：检查器与页面清洁断言；
  - `playground/verify/suite_page.mjs`（28 行）：浏览器页面就绪与求值等待辅助；
  - `playground/verify/suite_tables.mjs`（50 行）：期望表、无障碍树摘要与名称排序辅助；
  - `playground/verify/suites_core.mjs`（397 行）：API 差分/模糊、加载、求值代数、真值表、等价、快捷键、Belnap、非法输入、ATPG、重载与随机序列；
  - `playground/verify/suites_a11y.mjs`（509 行）：无障碍键盘、无障碍树、纯键盘工作流与响应式布局；
  - `playground/verify/suites_visual.mjs`（582 行）：视觉对比度、文本间距、未受信内容与输入法组合输入；
  - `playground/verify/suites_modes.mjs`（629 行）：打印媒体、强制颜色模式与字段级错误语义；
  - `playground/verify/suites_runtime.mjs`（498 行）：页签激活、结果活区、性能预算与 WASM/胶水加载故障。
- 29 个场景的名称与顺序保持不变；所有新模块均低于 800 行。
- module budget 债务 21 → 20，非 Rust 职责面上限债务保持 19；`suites.mjs` 公开职责面 9 → 1。
