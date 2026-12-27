### Added（前端验证 2.9：打印媒体可读性与 PDF 输出）

- `playground/index.html`：修复深色主题在白底打印下变成浅字白底不可读的真实缺陷：新增 `@media print`
  白底深字主题（body/输出区/输入框/按钮/主按钮/选中页签/状态颜色/空结果占位符），`pre` 使用
  `white-space: pre-wrap; overflow-wrap: anywhere` 在 A4 宽度内换行。
- `playground/verify/suites.mjs`：新增 `print-media-readability` 场景（24 个场景）：通过 CDP
  `Emulation.setEmulatedMedia({media:"print"})` 切换真实打印媒体并以 794×1123（A4 96dpi）视口检查 print/screen
  媒体命中、白底深字计算样式、选中与未选中页签可区分、`pageVisualAudit` 就绪/错误两态全部可见文本对比度 ≥ 4.5、
  打印截图平均亮度 0.9771/亮像素占比 0.9797/颜色 423 种、`Page.printToPDF({printBackground:false})` 生成
  91328 字节有效 PDF、错误长文案在 A4 宽度无横向溢出、247 字符长结果 `#result` 换行
  （scrollWidth=clientWidth=792），最后重置媒体与视口并验证恢复屏幕深色主题。
- 变异门 36 → 40：新增 `print-theme-disabled`、`print-pre-no-wrap`、`print-button-dark-background`、
  `print-selected-tab-theme-missing`；4 个变异隔离运行后各自只被 `print-media-readability` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2285 项检查/轮；40/40 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2285 项检查全绿。
