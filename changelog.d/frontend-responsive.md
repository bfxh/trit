### Added（前端验证 2.3：响应式布局不变量、窄屏修复与布局专杀变异）

- `driver.mjs` 新增 `setViewport(width, height)` / `resetViewport()`（CDP `Emulation.setDeviceMetricsOverride`
  与 `clearDeviceMetricsOverride`）；`suites.mjs` 新增 `responsive-layout` 场景，在 1280×900、768×900、
  561×900、560×900、375×812、320×640 六个视口（含 560px 断点两侧）审计：无横向滚动、12 个可见交互
  控件都在视口内、控件内容不被裁剪、任意两控件矩形不重叠、`.row` 在 >560px 保持 2 列且 ≤560px 收成 1 列、
  手机单列下 6 个表单控件占满内容宽度；指标写入 `metrics.responsiveLayout`。
- `index.html` 增加 ≤560px 媒体查询：缩小页面左右留白、header/tabs 允许换行、`.row` 双列改单列、
  `.actions` 按钮可弹性占位；修复 320px 窄屏下赋值输入框被挤到 70px 产生内容裁剪的问题（修复前
  `scrollWidth > clientWidth`，修复后 375/320 视口均无裁剪且表单控件占满单列）。
- 变异门 16 → 17：新增 `mobile-row-no-stack`（把 560px 断点改成 1px 使窄屏媒体查询失效），
  该变异只被 `responsive-layout` 场景抓到（桌面 DOM/AX/性能场景仍全绿），证明布局层不是重复检查。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，1836 项检查/轮；17/17 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 1836 项检查全绿。
