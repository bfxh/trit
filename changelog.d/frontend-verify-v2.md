### Added（前端验证 2.0：状态机/LTL 随机交互、多浏览器矩阵、无障碍与性能预算）

- 新增 `property.mjs` / `interaction.mjs` / `shrink.mjs`：3 个固定种子各生成 9 步真实 CDP 交互
  （求值/真值表/等价/ATPG/模式切换/Ctrl+Enter，覆盖合法与非法输入），每步检查模式与页签一致、
  Belnap 语义下拉禁用态、四按钮可用、状态/meta/result 形状、错误保留旧结果、切换恢复默认值等
  状态机/LTL 不变量；失败自动 ddmin 收缩最小反例。
- 页面可验证性增强：`body[data-seq]` 操作序号、`window.__tritReadyMs` 与 `trit:ready` 性能标记、
  页签 `aria-controls` 与 `tabpanel`/`aria-labelledby`、按钮 `type="button"`、`:focus-visible`
  统一轮廓。
- 新增 `accessibility-keyboard` 与 `performance-budget` 场景：审计语义/标签/重复 id、真实 Tab
  顺序与 12 项焦点可见轮廓、Enter/Shift+Tab 键盘切换页签；测量 ready 与 7 项 WASM 操作耗时并
  对照宽松回归预算，指标写入报告 `metrics`。
- 多浏览器矩阵：`discoverBrowsers` 枚举本机 Edge/Chrome（chromium 仅作兜底），`--browser` 可重复传入；
  报告新增 `browsers[]`（产品/UA/轮次/指标）与 `skippedBrowsers[]`（自动发现但无法启动的条目），
  变异门在主浏览器执行；Linux 无头验证统一加 `--no-sandbox`（临时 profile），避免 CI 镜像
  SUID sandbox helper 限制挡住 Edge/Chromium 启动。
- 变异门 13 → 15：新增 `exprb-mode-default`（只被随机交互捕获并收缩为 1 步反例）与
  `focus-outline-removed`（被键盘焦点检查捕获）；核心检查 370 → 504 项/轮，场景 11 → 14。
