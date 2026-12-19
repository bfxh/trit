# 浏览器前端验证（playground / trit-wasm）

> 结论先说：前端验证难，不是断言难写，而是**层多、等待飘、oracle 假、共享状态脏**。
> 本仓的解法是把前端验证拆成四层——纯 Rust API、真实浏览器 WASM 差分、真实 DOM 场景、
> 反向变异门——全部用一条 `node playground/verify/cli.mjs` 跑完，零 npm 依赖。

## 1. 为什么以前难用

`playground/` 是一个静态页 + `trit-wasm` 产物的浏览器面。之前只有宿主单测，
`wasm32` 只做 `cargo build`，没有在真实浏览器里跑过：

- 页面、JS 胶水、WASM 导出、DOM 文案、错误提示、异步加载状态都没有端到端覆盖；
- 用固定 `sleep` 等异步，在慢机器上抖、快机器上白等；
- 浏览器里重算一遍期望值等于「自己考自己」，核心语义错了也会一起错；
- 页面状态串台（模式切换默认值、上次结果残留）肉眼难发现；
- 没有反向验证：测试全绿不代表测试能发现坏前端。

## 2. 论文与技术怎么落到本仓

| 来源 | 关键结论 | 在 `playground/verify/` 的落地 |
|---|---|---|
| Watt, *Mechanising and Verifying the WebAssembly Specification*, CPP 2018. <https://doi.org/10.1145/3167082> | Wasm 核心有机械化语义、类型 soundness 证明和可执行解释器；但证明边界不等于浏览器宿主。 | 不在前端重复造语义证明；浏览器边界用「同一份纯 Rust API + 真实 WASM 产物」做差分，证明的是宿主/胶水/产物没有漂。 |
| Zhou et al., *WADIFF: A Differential Testing Framework for WebAssembly Runtimes*, ASE 2023. <https://doi.org/10.1109/ASE56229.2023.00188> | 给多个 Wasm 运行时喂同一批用例、比对结果，能在 7 个运行时发现 417 条不一致指令和 21 个 bug。 | `oracle.mjs` 在原生目标上跑 `trit_wasm::api` / `api_belnap`；`driver.apiBatch` 在浏览器里跑同一批 111 条语料，逐条比对 JSON 与错误文案。 |
| O'Connor & Wickström, *Quickstrom: property-based acceptance testing with LTL specifications*, PLDI 2022. <https://doi.org/10.1145/3519939.3523728>（预印本 <https://arxiv.org/abs/2203.11532>） | 从用户可见行为出发，用随机生成的交互和时序性质做验收测试；在几乎一半 TodoMVC 实现上发现 bug。 | 本仓先把「用户可见行为」固化成显式 DOM 场景；表达式语料用固定种子伪随机生成（可复现，不掷骰子），后续可把场景序列升级成状态机/LTL 属性。 |
| Ravi et al., *SPINACH: Inferring Properties of Web Applications for Property-Based Testing*, SpecOps 2026. <https://doi.org/10.1145/3842652.3843198> | 属性式测试的瓶颈常是「性质从哪来」；SPINACH 用规范推断 + Bombadil，并计划用变异测试评估属性质量。 | 单页应用交互面小，先把性质写在代码里（`suites.mjs`）并强制用变异门检查性质质量；不引入 LLM 推断依赖。 |
| Liu et al., *WEFix: Intelligent Automatic Generation of Explicit Waits for Efficient Web End-to-End Flaky Tests*, WWW 2024. <https://doi.org/10.1145/3589334.3645628> | UI 测试 flaky 的常见根因是测试代码与被测前端执行顺序不确定；固定等待可带来最高 36× 开销，显式等待可把开销从 3.7× 降到 1.25×、修好 98% 的 flaky 用例。 | `driver.mjs` 没有任何业务固定 sleep，所有同步都 `waitFor(条件)` 盯 DOM 状态；页面每次重新导航，`Network.setCacheDisabled` 禁缓存；每轮都记录失败请求与未捕获异常。 |
| wasm-bindgen-test 指南 <https://wasm-bindgen.github.io/wasm-bindgen/wasm-bindgen-test/index.html> | `#[wasm_bindgen_test]` 适合在浏览器/Node 里测 Rust 导出函数。 | 它测不到 DOM 事件、键盘快捷键、文案和加载失败状态；所以本仓用零依赖 Node 22 + Chrome DevTools Protocol（<https://chromedevtools.github.io/devtools-protocol/>）驱动真实 Edge/Chrome，同时保留宿主单测。 |

## 3. 四层结构

1. **纯 Rust API（L0）**：`crates/trit-wasm/src/api.rs` 收走三值求值/真值表/等价/ATPG，
   `api_belnap.rs` 收走四值求值/真值表/等价，二者共用 `js_args.rs` 的入参解析；
   `exports.rs` 的 `#[wasm_bindgen]` 只剩薄封装，`lib.rs` 仅做模块声明与重导出，
   `examples/frontend_oracle.rs` 直接复用同一份 API。
   原生 oracle 和浏览器 WASM 因此能连错误字符串都逐字对齐，不会出现第二套实现。
2. **浏览器 WASM 差分（L1）**：`corpus.mjs` 共 111 条（人工边界 67 + 固定种子生成 44），
   覆盖三语义求值/真值表/等价、Belnap 求值/真值表/等价（含反例与变量上限）、ATPG、JSON 形状、错误路径、变量数上限；
   浏览器一次批量调用真实 `playground/pkg/trit_wasm.js`，与原生 oracle 逐条全等。
3. **真实 DOM 场景（L2）**：`suites.mjs` 用 CDP 真实鼠标/键盘事件（不是直接改 DOM）驱动页面：
   加载就绪、三语义求值、真值表、等价/反例、Ctrl+Enter、三值↔Belnap 切换与状态恢复、
   Belnap 等价/反例、网表 ATPG（覆盖率/向量渲染、语义切换、非法网表与 11 输入上限）、
   非法输入错误提示且不污染旧结果、刷新重置、站外请求为零、未捕获异常为零。
   每个场景新导航一次，不复用脏页面。
4. **反向证明 / 变异门（L3）**：`mutants.mjs` 先跑原始站点作正控，再逐条注入 13 个单点缺陷
   （默认语义、表格值、等价分支、吞错误、Belnap 默认值、Belnap 等价误走三值/误标、快捷键、
   WASM 失败文案、按钮禁用、ATPG 语义/结果、模式标记），要求每个变异都被**指定检查**杀死；
   再篡改一条 oracle 结果，要求差分报错；最后恢复原站重跑，要求回到全绿。
   另外 `wasm-load-failure` 场景通过本地服务器注入 `.wasm` 404，验证页面进入
   `body[data-wasm="error"]`、状态显示 `WASM 加载失败：…`、四个运行按钮保持禁用且不泄漏未捕获异常。

## 4. 前端本身的可验证性改动

- `body` 显式状态：`data-wasm=loading|ready|error`、`data-mode=ternary|belnap`；
- 初始四个运行按钮 `disabled`，WASM 就绪后才启用；加载失败保持禁用；
- `init()` 包 `try/catch`：失败时写错误状态与 `WASM 加载失败：…`（之前是未处理 rejection + 假「就绪」）；
- `#status` 加 `role="status" aria-live="polite"`，测试直接盯这个状态节点；
- 内联空 favicon，避免无关 404 干扰「零失败请求」检查；
- 四值面板接入 Belnap 等价：`belnapEquiv` 与三值 `equivalent` 共用 `{ equivalent, variable_count, counterexample }`
  形状，反例给出 B4 赋值（如 `a=F，b=N`）；变量上限 8 与 `trit belnap equiv` 一致；
- 新增网表 ATPG 面板：默认 AND 网表，可选三语义，展示覆盖率、测试向量与故障编号；
  非法网表与 11 输入上限走统一错误状态，且不覆盖上一次结果；
- `trit-wasm` 拆出 `api_belnap.rs` 承载四值纯 Rust API、`exports.rs` 收拢 `#[wasm_bindgen]` 薄封装，
  `lib.rs` 只保留模块声明与重导出，避免单文件超过模块预算。

## 5. 怎么跑

前置：Node ≥ 22（自带 `WebSocket` / `fetch`）、`wasm-pack`、`wasm32-unknown-unknown` target、
本机有 Edge 或 Chrome（或用 `TRIT_BROWSER` / `--browser` 指定）。

```bash
# 一行：构建 WASM + 跑完整套件 + 反向变异门
node playground/verify/cli.mjs --build --repeat 2 --mutation

# 已经构建过 playground/pkg 时
node playground/verify/cli.mjs --repeat 2 --mutation --report frontend-report.json

# 验证别的站点目录（CI / 变异调试）
node playground/verify/cli.mjs --site playground

# 临时 profile / 变异目录默认在仓库内 .frontend-verify-tmp/，也可显式指定
node playground/verify/cli.mjs --work-dir ../frontend-tmp
```

退出码：`0` 通过，`1` 验证失败，`2` 用法/环境错误。CI 在 `.github/workflows/ci.yml`
的 wasm 作业里构建并跑 `--repeat 2 --mutation`。

Windows 上如果 rustup 工具链缺少 `rust-lld`，先补齐工具链；临时也可用环境变量
`CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_LINKER` 指向可用的 `rust-lld.exe` 再执行 `--build`。

## 6. 当前证据与边界

本地实测（2026-12-19，Edge headless + Windows）：

- 差分语料 111 条；核心套件 370 项检查 × 2 轮全绿；
- 13/13 个单点变异全部被预期检查杀死；篡改 oracle 被差分抓到；恢复原站后 370 项检查再次全绿；
- 站外请求 0、失败请求 0、未捕获异常 0、浏览器错误日志 0（正常路径）。

**不证明什么**：不证明浏览器引擎或 WASM 核心语义 sound（分别由浏览器/Wasm 规范与仓库 Lean/Verus
锚点负责）；不做像素级视觉回归、屏幕阅读器、性能或高并发竞态；只在本地 headless Edge/Chrome
跑，不做多浏览器矩阵；LTL/状态机式全局性质留作下一步。它证明的是：**同一批输入下，浏览器产物
和原生实现一致；页面交互路径、错误处理和失败状态按契约工作；测试本身对典型坏改动会变红。**