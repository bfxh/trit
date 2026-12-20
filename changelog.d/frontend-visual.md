### Added（前端验证 2.4：WCAG 对比度、状态视觉样式与渲染像素不变量）

- 新增 `playground/verify/visual.mjs`：浏览器内自包含视觉审计（解析 rgb/rgba、compositing 背景与祖先
  opacity，按 WCAG 相对亮度公式计算对比度）、焦点轮廓审计，以及 Node 侧零依赖 PNG 解码（8-bit RGB/RGBA、
  非隔行，支持 0–4 号行过滤与 Paeth 预测）、像素统计和截图差分；附 6 条纯数学/颜色解析自检。
- `driver.mjs` 新增 `captureScreenshot({ clip })`（CDP `Page.captureScreenshot`，PNG、fromSurface）；
  `suites.mjs` 新增 `visual-and-contrast` 场景：审计就绪态、错误态、Belnap 态各 24 条可见文本与
  空结果生成内容 `#result::before` 的对比度（普通文本门槛 4.5:1），按真实 Tab 顺序检查 12 个焦点轮廓
  （2px 实线、对相邻背景 10:1 ≥ 3:1）；检查选中页签背景/文字色可区分、成功与错误状态颜色不同、
  Belnap 禁用下拉框 `opacity=0.7` + `cursor=not-allowed`；截取 1280×900 与 375×812 整页验证非空白
  （桌面 489 种量化颜色、亮像素占比 0.009；手机 413 种、0.0287），并对比成功→错误状态区裁剪的
  1473 个像素变化（4.66%）；指标写入 `metrics.visual`。
- `index.html` 修复空结果占位符文字对比度：`#result:empty::before` 颜色由 `#5d6673`（3.13:1）改为
  `#7b8796`（4.97:1）；禁用下拉框显式设置 `opacity: .7` 与 `cursor: not-allowed`。
- 变异门 17 → 22：新增 `placeholder-low-contrast`、`error-status-low-contrast`、`focus-ring-low-contrast`、
  `disabled-select-looks-enabled`、`paint-overlay-erases-page`；5 个变异隔离运行后各自只被
  `visual-and-contrast` 场景抓到（覆盖层变异只改变渲染像素，计算样式与 DOM/AX 检查仍全绿）。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，1989 项检查/轮；22/22 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 1989 项检查全绿。
