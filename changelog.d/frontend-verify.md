### Added（浏览器前端验证：真实浏览器 + WASM 差分 + 反向变异门）

- 新增零 npm 依赖的 `playground/verify/` 验证器：Node 22 自带 WebSocket + Chrome DevTools Protocol
  驱动真实 headless Edge/Chrome，内置 127.0.0.1 静态服务（禁缓存、记录请求），全部用显式
  `waitFor` 条件同步，不含业务固定 sleep。
- 差分语料 98 条（58 条人工边界 + 40 条固定种子生成），在浏览器里调用真实
  `playground/pkg/trit_wasm.js`，与宿主目标上的原生 oracle 逐条比对 JSON 结果**和错误文案**。
- 真实 DOM 场景覆盖加载就绪、三语义求值（K3/Ł3/B3）、三值真值表、等价/反例、Ctrl+Enter、
  Belnap 模式切换与状态恢复、非法输入不污染旧结果、刷新重置、零站外请求/未捕获异常；
  另有 `.wasm` 404 故障注入验证加载失败状态。
- `trit-wasm` 抽出纯 Rust 层 `api.rs`（`lib.rs` 只留 wasm-bindgen 薄封装），新增
  `examples/frontend_oracle.rs` 复用同一 API；`playground` 补显式
  `data-wasm`/`data-mode` 状态、初始禁用按钮、`init()` 失败兜底、`role="status"` 状态节点。
- 变异门：正控基线全绿 → 10 个单点前端缺陷全部被**指定检查**杀死 → 篡改 oracle 被差分抓到
  → 恢复原站再次全绿；本地 98 条用例、每轮 326 项检查、2 轮全绿，10/10 变异被杀。
- CI 的 wasm 作业接入 `wasm-pack` + Node 22 + `--build --repeat 2 --mutation`；
  论文/技术依据与边界见 `docs/engineering/FRONTEND-VERIFICATION.md`，并在 README、ATLAS、
  VERIFICATION 登记。
