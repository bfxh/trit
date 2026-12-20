### Added（前端验证 2.2：真实无障碍树审计、控件命名去重与 AX 专杀变异）

- `driver.mjs` 新增 `accessibilityTree()`：调用 CDP `Accessibility.enable` / `Accessibility.getFullAXTree`
  读取浏览器真实无障碍树；`suites.mjs` 新增 `accessibility-tree` 场景，校验 RootWebArea、main/tablist/tabpanel、
  h1/h2 级别与名称、4 按钮/4 文本框/2 下拉框的无障碍名称且同角色不重名、页签 selected/controls、
  status（live=polite）文本，并验证语法错误后的活区文本更新与切到 Belnap 后的 tabpanel 名称、
  页签 selected 及下拉框 disabled 状态；指标写入 `metrics.accessibilityTree`。
- `index.html` 把两个语义下拉框的重名标签「语义」改为「三值语义」/「网表语义」，使无障碍树里两个
  combobox 的名称唯一可辨。
- 变异门 15 → 16：新增 `aria-hidden-main`（主内容区被 `aria-hidden="true"` 从无障碍树整体隐藏），
  该变异只被 `accessibility-tree` 抓到（DOM 焦点/标签审计仍全绿），证明 AX 层不是 DOM 检查的重复。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，1752 项检查/轮；16/16 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 1752 项检查全绿。
