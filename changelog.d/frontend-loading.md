### Added（前端验证 2.6：慢加载态、就绪前快捷键门控与早交互竞态）

- `playground/index.html`：初始状态改为「正在加载 WASM…」而非「就绪」；新增 `wasmReady` 标志并在
  `guard` 入口门控，WASM 未就绪时 Ctrl+Enter 等入口直接返回（不调用 WASM 导出、不推进 `data-seq`、
  不改写状态）；`wasmReady` 只在 `await init()` 成功后置位。
- `playground/verify/server.mjs`：`startStaticServer` 新增 `holdWasm` 选项、`wasmRequested` Promise 与
  `releaseWasm()` 显式闸门，用于确定性暂停 `.wasm` 响应；`close()` 会先放行再关闭连接。
- `playground/verify/suites.mjs`：新增 `slow-wasm-load` 场景（20 个场景）：暂停 `.wasm` 响应期间验证加载态、
  状态文案、四按钮禁用、结果为空；真实 Ctrl+Enter 后两次 rAF 仍不推进 `data-seq`/不改状态/不写结果/无未捕获异常；
  加载中真实鼠标切 Belnap 并编辑 `exprA=a | b`，放行后验证 ready、按钮启用、首次求值结果 `a | b = T`（meta=`belnap`）。
- 变异门 26 → 29：新增 `loading-status-premature-ready`、`shortcut-before-wasm-ready`、
  `ready-state-announced-early`；3 个变异隔离运行后各自只被 `slow-wasm-load` 场景抓到。
- 本地完整验证（Edge 159 headless + Windows，`--repeat 2 --mutation --fuzz 600`）：PASS；111 条预置差分 +
  600 条模糊 × 2 轮，2058 项检查/轮；29/29 个变异被杀；两个 oracle 篡改控制均被抓；恢复原站后 2058 项检查全绿。
