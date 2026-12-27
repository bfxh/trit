### Fixed（前端验证 3.4：JS 胶水加载失败错误态与反向证明）

- `playground/index.html` 把静态 `import init, {...} from "./pkg/trit_wasm.js"` 改为动态 `import()` 并单独
  `try/catch`：JS 胶水 404 或缺少 `init` 导出时进入 `body[data-wasm="error"]`、显示
  `JS 胶水加载失败：…` 并禁用运行按钮；`init()` 失败仍显示 `WASM 加载失败：…`。修复前静态 import
  失败会让页面永久停在「正在加载 WASM…」且无法交互。
- `playground/verify/server.mjs` 新增 `failGlue` 404 故障注入；`suites.mjs` 新增 `glue-load-failure`
  场景（+9 项检查）：断言 `body[data-wasm=error]`、`JS 胶水加载失败：…` 状态与 `bad` 样式、四按钮禁用、
  无未捕获异常、胶水 404 真的发生且没有继续请求 `.wasm`；套件 29 个场景、2767 项检查/轮。
- `mutants.mjs` 新增 `glue-failure-status-ready` 变异（总 59 个）：胶水加载失败却显示就绪，
  只被 `glue-load-failure` 场景抓到；修复前静态 import 页面在新场景会 10s 等待超时（反向证明被抓）。
- 同步更新 `docs/engineering/FRONTEND-VERIFICATION.md`、`docs/engineering/VERIFICATION.md` 与
  `docs/reference/ATLAS.md` 的场景、指标与边界说明。
