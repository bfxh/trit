### Added（前端验证 2.7：WCAG 文本间距放大与未受信内容纯文本渲染）

- `playground/verify/suites.mjs`：新增 `text-spacing-reflow` 场景（22 个场景）：按 WCAG 1.4.12 注入
  `line-height: 1.5`、`letter-spacing: 0.12em`、`word-spacing: 0.16em` 与段落 `margin-bottom: 2em` 覆盖，
  先校验 computed 样式生效，再在 320×640 就绪、320 ATPG 长状态栏、320 错误长文案、1280 错误长文案、
  375 Belnap 五个状态检查无横向滚动、12 个可见控件都在视口内且不重叠、文本不被自身或祖先裁剪、
  `#status`/`#meta` 不重叠且都在 `.out-head` 内；新增 `untrusted-content` 场景：用 img 标签、script 标签、
  HTML 实体双转义三类载荷写入 `assign`/网表输入，验证错误文案只作为纯文本渲染，`textContent` 保留原文、
  `innerHTML` 含转义实体、status/result 无子元素、旧结果保留、main 无注入元素、`window.__xss` 未设置、
  无未捕获异常，随后合法求值恢复。
- `playground/index.html`：修复 `text-spacing-reflow` 首次运行抓到的真实缺陷（320px 错误长文案横向溢出
  341px）：`.out-head` 增加 `gap: 4px 12px`，`#status, #meta` 增加 `min-width: 0; overflow-wrap: anywhere`。
- 变异门 29 → 33：新增 `out-head-fixed-height`、`status-nowrap-clipped`（隔离运行后各自只被
  `text-spacing-reflow` 场景抓到）与 `status-inner-html`、`guard-error-inner-html`（隔离运行后各自只被
  `untrusted-content` 场景抓到）。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2149 项检查/轮；33/33 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2149 项检查全绿。
