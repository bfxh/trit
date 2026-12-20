### Added（前端验证 3.2：页签重选幂等与切换清空过期输出）

- `playground/index.html`：修复两条真实页签状态缺陷：重选当前已选页签时 `setMode` 直接返回，
  不再重置用户编辑的表达式/赋值草稿、不清除错误态、不推进 `data-seq`；真实切换模式时在重置默认字段后
  清空旧 `meta`/结果并写入「已切换到三值模式」/「已切换到四值 Belnap 模式」状态，加载中切换仍保留加载状态。
- `playground/verify/suites.mjs`：新增 `tab-activation-semantics` 场景（26 → 27 个场景，+180 项检查），
  用真实鼠标点击、Enter/Space、ArrowLeft 验证重选当前页签幂等（含错误态保留 `aria-invalid`/`aria-describedby`
  与旧结果），以及真实切换后字段默认值、输出清空、状态文案、错误清除、页签 roving 属性与序号不变。
- `playground/verify/property.mjs`：随机交互的 `switch` 动作始终切到另一模式，避免与专用的当前页签重选幂等
  场景重叠；3 个固定种子仍各 9 步、动作分布不变。
- 变异门 48 → 52：新增 `tab-reselect-resets-fields`、`tab-reselect-clears-field-errors`、
  `mode-switch-stale-result`、`mode-switch-stale-meta`；4 个变异隔离运行后各自只被
  `tab-activation-semantics` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2653 项检查/轮；52/52 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2653 项检查全绿。
