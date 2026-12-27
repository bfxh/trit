### Added（前端验证 3.0：强制颜色模式可读性与非颜色状态线索）

- `playground/index.html`：修复强制颜色（Windows 高对比度）模式下选中页签只靠极弱边框色差、禁用控件以
  低透明度弱化的真实无障碍缺陷：新增 `@media (forced-colors: active)` 主题，使用 Canvas/CanvasText/
  Highlight/ButtonFace/ButtonText/Field/FieldText/LinkText/GrayText 系统色；选中页签 Canvas 底 +
  CanvasText 字 + 粗体 700 + 2px 实线边框 + 下划线（不依赖可能低于 4.5:1 的系统高亮配色）；焦点轮廓 2px
  实线 Highlight；禁用控件 GrayText + 虚线边框 + `opacity: 1`；成功状态字重 600、错误状态 CanvasText +
  粗体 700 + 下划线。
- `playground/verify/suites.mjs`：新增 `forced-colors-readability` 场景（25 个场景）：通过 CDP
  `Emulation.setEmulatedMedia({features:[{name:"forced-colors",value:"active"}]})` 进入真实强制颜色媒体；
  在加载闸门暂停 `.wasm` 时验证四个禁用按钮 `opacity=1` + 虚线边框；就绪后断言 body 21:1、选中/未选中页签
  21:1、输入框/按钮 ≥4.5:1，选中页签粗体 700 + ≥2px 实线边框 + 下划线；`pageVisualAudit` 就绪/错误态全部
  可见文本最低 13.99:1；真实 Tab 聚焦选中页签后焦点轮廓 2px 实线 Highlight、对背景 15.13:1、页签区域截图
  像素差分 447（4.95%）；切换页签页签区域截图差分 1497 像素（16.58%，最大通道差 255）；错误状态粗体 700 +
  下划线；最后清空媒体模拟（`{media:"", features:[]}`）并断言恢复屏幕深色主题。
- 变异门 40 → 44：新增 `forced-tab-selected-style-missing`、`forced-tab-color-only`、
  `forced-focus-outline-none`、`forced-disabled-opacity`；4 个变异隔离运行后各自只被
  `forced-colors-readability` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2330 项检查/轮；44/44 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2330 项检查全绿。
