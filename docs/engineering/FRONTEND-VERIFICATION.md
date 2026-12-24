# 浏览器前端验证（playground / trit-wasm）

> 结论先说：前端验证难，不是断言难写，而是**层多、等待飘、oracle 假、共享状态脏**。
> 本仓的解法是把前端验证拆成四层——纯 Rust API、真实浏览器 WASM 差分（含 600 条固定种子模糊）、
> 真实 DOM 场景、反向变异门——再加多浏览器矩阵，全部用一条 `node playground/verify/cli.mjs` 跑完，零 npm 依赖。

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
| Zhou et al., *WADIFF: A Differential Testing Framework for WebAssembly Runtimes*, ASE 2023. <https://doi.org/10.1109/ASE56229.2023.00188> | 给多个 Wasm 运行时喂同一批用例、比对结果，能在 7 个运行时发现 417 条不一致指令和 21 个 bug。 | `oracle.mjs` 在原生目标上跑 `trit_wasm::api` / `api_belnap`；`driver.apiBatch` 在浏览器里跑同一批 111 条语料与 600 条固定种子模糊用例，逐条比对 JSON 与错误文案。 |
| O'Connor & Wickström, *Quickstrom: property-based acceptance testing with LTL specifications*, PLDI 2022. <https://doi.org/10.1145/3519939.3523728>（预印本 <https://arxiv.org/abs/2203.11532>） | 从用户可见行为出发，用随机生成的交互和时序性质做验收测试；在几乎一半 TodoMVC 实现上发现 bug。 | `property.mjs` 用 3 个固定种子各生成 9 步随机交互（求值/真值表/等价/ATPG/模式切换/Ctrl+Enter，含合法与非法输入），`checkInvariants` 检查模式/页签/禁用态/状态与 meta/result 形状、错误保留旧结果等 LTL 式不变量；失败时 `shrink.mjs` 用 ddmin 收缩出最小动作反例。 |
| Ravi et al., *SPINACH: Inferring Properties of Web Applications for Property-Based Testing*, SpecOps 2026. <https://doi.org/10.1145/3842652.3843198> | 属性式测试的瓶颈常是「性质从哪来」；SPINACH 用规范推断 + Bombadil，并计划用变异测试评估属性质量。 | 单页应用交互面小，先用代码里的性质断言并用 59 个单点变异与 2 个 oracle 篡改控制（预置语料/模糊语料各一）检查性质质量；不引入 LLM 推断依赖。 |
| Liu et al., *WEFix: Intelligent Automatic Generation of Explicit Waits for Efficient Web End-to-End Flaky Tests*, WWW 2024. <https://doi.org/10.1145/3589334.3645628> | UI 测试 flaky 的常见根因是测试代码与被测前端执行顺序不确定；固定等待可带来最高 36× 开销，显式等待可把开销从 3.7× 降到 1.25×、修好 98% 的 flaky 用例。 | `driver.mjs` 没有任何业务固定 sleep，所有同步都 `waitFor(条件)` 盯 DOM 状态（页面用 `body[data-seq]` 标记操作完成序号）；页面每次重新导航，`Network.setCacheDisabled` 禁缓存；每轮都记录失败请求与未捕获异常。 |
| wasm-bindgen-test 指南 <https://wasm-bindgen.github.io/wasm-bindgen/wasm-bindgen-test/index.html> | `#[wasm_bindgen_test]` 适合在浏览器/Node 里测 Rust 导出函数。 | 它测不到 DOM 事件、键盘快捷键、文案和加载失败状态；所以本仓用零依赖 Node 22 + Chrome DevTools Protocol（<https://chromedevtools.github.io/devtools-protocol/>）驱动真实 Edge/Chrome，同时保留宿主单测。 |
| W3C, *Web Content Accessibility Guidelines (WCAG) 2.2*, 1.4.3 Contrast (Minimum) / 1.4.11 Non-text Contrast. <https://www.w3.org/TR/WCAG22/> | 普通文本对比度至少 4.5:1（大字 3:1），焦点指示等非文本视觉信息至少 3:1；对比度依赖最终渲染颜色与透明度合成，不能只看 DOM 属性。 | `visual.mjs` 在浏览器内合成有效前景色（含 alpha 与祖先 opacity）和有效背景色，审计就绪/错误/Belnap 三个状态的全部可见文本与 `#result::before` 生成内容，并按真实 Tab 顺序检查 11 个焦点轮廓色对比度；用 CDP 截图 + 零依赖 PNG 解码验证桌面/手机像素非空与成功→错误状态区像素差。 |

## 3. 四层结构 + 浏览器矩阵

1. **纯 Rust API（L0）**：`crates/trit-wasm/src/api.rs` 收走三值求值/真值表/等价/ATPG，
   `api_belnap.rs` 收走四值求值/真值表/等价，二者共用 `js_args.rs` 的入参解析；
   `exports.rs` 的 `#[wasm_bindgen]` 只剩薄封装，`lib.rs` 仅做模块声明与重导出，
   `examples/frontend_oracle.rs` 直接复用同一份 API。
   原生 oracle 和浏览器 WASM 因此能连错误字符串都逐字对齐，不会出现第二套实现。
2. **浏览器 WASM 差分（L1）**：`corpus.mjs` 共 111 条（人工边界 67 + 固定种子生成 44），
   覆盖三语义求值/真值表/等价、Belnap 求值/真值表/等价（含反例与变量上限）、ATPG、JSON 形状、错误路径、变量数上限；
   浏览器一次批量调用真实 WASM 胶水（`playground/pkg/` 产物 `trit_wasm.js`），与原生 oracle 逐条全等。
   `fuzz.mjs` 另用固定种子 `0x5eedf001` / `0x5eedf002` 生成 600 条模糊用例（默认 `--fuzz 600`，
   `--fuzz 0` 关闭），覆盖 `evalExpr` / `truthTable` / `equivalent` / `belnapEval` / `belnapTable` /
   `belnapEquiv` / `atpg` 七种操作，其中 77 条故意注入坏语法、坏赋值、坏语义、越限变量数或坏网表；
   `api-fuzz` 场景与原生 oracle 逐条比对成功输出或错误文案，并先用 35 条语料自检生成器的确定性、
   种子敏感性、操作/三语义覆盖与合法/畸形混合。
3. **真实 DOM 场景（L2）**：`suites.mjs` 用 CDP 真实鼠标/键盘事件（不是直接改 DOM）驱动页面：
   加载就绪、三语义求值、真值表、等价/反例、Ctrl+Enter、三值↔Belnap 切换与状态恢复、
   Belnap 等价/反例、网表 ATPG（覆盖率/向量渲染、语义切换、非法网表与 11 输入上限）、
   非法输入错误提示且不污染旧结果、刷新重置、站外请求为零、未捕获异常为零。
   另有十六类专项场景：
   - `random-sequence`：3 个固定种子（`0x5eed0010` / `0x5eed0021` / `0x5eed002d`）各生成 9 步
     真实交互，每步检查页签/模式一致、Belnap 禁用语义下拉、四按钮可用、状态样式与
     meta/result 形状、错误保留旧结果、切换后字段恢复模式默认值（随机切换始终切到另一模式；
     当前页签重选幂等性由 `tab-activation-semantics` 覆盖）；失败自动 ddmin 收缩最小反例；
   - `accessibility-keyboard`：审计 `lang`/`main`/`h1`/`h2`/label/按钮名称与 `type=button`/页签
     `aria-controls`/`role=tabpanel`/`status` live region，按 11 项可交互控件的真实 Tab 顺序检查
     `:focus-visible` 可见轮廓（roving tabindex 下未选中的页签不在 Tab 序列），并用 Enter 激活
     当前页签，检查焦点保留、选中页签 `tabindex=0`、未选中页签 `tabindex=-1` 与面板 `aria-labelledby`；
   - `accessibility-tree`：通过 CDP `Accessibility.getFullAXTree` 读取真实浏览器无障碍树（不是 DOM
     属性自查），校验 RootWebArea、main/tablist/tabpanel、h1/h2 级别与名称、4 按钮/4 文本框/2 下拉框
     的无障碍名称且同角色不重名、页签 selected/controls、status（live=polite）文本，并验证语法错误后
     活区文本更新与切到 Belnap 后的 tabpanel 名称、页签 selected 及下拉框 disabled 状态；
   - `keyboard-workflow`：只用真实 CDP 键盘事件（Tab/Shift、方向键、Home/End、Space、Enter、Ctrl+A、
     `Input.insertText`、Ctrl+Enter），不调用鼠标点击或直接填值。验证页签 WAI-ARIA tabs 键盘模式：
     ArrowRight/ArrowLeft/Home/End 自动激活并迁移焦点、首尾环绕、roving tabindex（选中 0/未选中 -1）、
     `aria-selected`/`aria-labelledby`/禁用下拉框同步；验证纯键盘端到端流程：Tab 跳过未选中页签进入表单、
     Ctrl+A 替换表达式与赋值、ArrowDown 切换 Łukasiewicz、Space 激活求值得到 `a => b = 1`、Enter
     激活真值表 9 行、Space 激活等价判定、Ctrl+Enter 触发解析错误后焦点仍留在表达式输入框，修正后恢复求值；
   - `responsive-layout`：用 CDP `Emulation.setDeviceMetricsOverride` 在 6 个视口
     （1280×900、768×900、561×900、560×900、375×812、320×640，含 560px 断点两侧）检查无横向滚动、
     12 个可见交互控件都在视口内、控件内容不被裁剪、任意两控件矩形不重叠，以及 `.row` 在 >560px 保持
     2 列、≤560px 收成 1 列且 6 个表单控件占满单列内容宽度；
   - `visual-and-contrast`：按 WCAG 相对亮度公式审计有效前景/背景对比度，覆盖就绪态、错误态、Belnap 态
     各 24 条可见文本与 1 条空结果生成内容 `#result::before`（修复前 `#5d6673` 仅 3.13:1，修复后 `#7b8796`
     为 4.97:1，达到普通文本 4.5:1）；按真实 Tab 顺序检查 11 个焦点轮廓（2px 实线、强调色对页面背景 10:1 ≥ 3:1）；
     检查选中页签背景/文字色与未选中可区分、成功与错误状态颜色不同、Belnap 下禁用的三值语义下拉框
     为 0.7 不透明度 + `not-allowed` 光标而网表语义下拉框保持可用样式；用 `Page.captureScreenshot` 抓取
     1280×900 与 375×812 整页及 `.out-head` 状态区，经零依赖 PNG 解码验证非空白（桌面 489 种量化颜色、
     亮像素占比 0.009；手机 413 种、0.0287）且成功→错误状态区裁剪有 1473 个像素变化（最大通道差 221）；
   - `slow-wasm-load`：本地服务器用显式闸门暂停 `.wasm` 响应（`holdWasm` + `wasmRequested` / `releaseWasm`，
     不用固定 sleep），在加载窗口内检查 `body[data-wasm="loading"]`、状态显示「正在加载 WASM…」且不带
     ok/bad 样式、四个运行按钮禁用、结果区为空；按真实 Ctrl+Enter 后等待两个 rAF 确认不推进 `data-seq`、
     不改写状态、不写结果、不泄漏未捕获异常；加载中通过真实鼠标切到 Belnap 页签并编辑 `exprA` 为 `a | b`，
     仍保持加载态与按钮禁用；放开响应后导航完成、进入 ready、按钮全部启用，首次自动求值保留加载中切到的
     Belnap 模式与编辑后的表达式（结果 `a | b = T`、meta=`belnap`）；
   - `wasm-load-failure`：通过本地服务器注入 `.wasm` 404，验证页面进入 `body[data-wasm="error"]`、
     状态显示 `WASM 加载失败：…`、四个运行按钮保持禁用且不泄漏未捕获异常；
   - `glue-load-failure`：通过本地服务器注入 `pkg/trit_wasm.js` 404，验证页面进入 `body[data-wasm="error"]`、
     状态显示 `JS 胶水加载失败：…`、四个运行按钮保持禁用且不泄漏未捕获异常，并确认失败后不再请求 `.wasm` 二进制；
   - `text-spacing-reflow`：按 WCAG 1.4.12 注入 `* { line-height: 1.5 !important; letter-spacing: 0.12em !important;
     word-spacing: 0.16em !important; } p { margin-bottom: 2em !important; }`，先断言 computed 字距/行高/词距/
     段后距生效，再在 320×640 就绪、320 ATPG 长状态栏、320 错误长文案、1280 错误长文案、375 Belnap
     五个状态审计：页面与 body 无横向滚动、12 个可见控件都在视口内且不重叠、文本不被自身或祖先
     `overflow:hidden/clip` 裁剪、`#status`/`#meta` 不重叠且都在 `.out-head` 内；该场景首次运行即抓到
     320px 错误长文案横向溢出到 341px 的真实缺陷，页面修复为 `.out-head` 增加 `gap: 4px 12px` 并给
     `#status, #meta` 加 `min-width: 0; overflow-wrap: anywhere`；
   - `untrusted-content`：把 HTML/脚本载荷写入 `assign` 或网表输入，验证错误文案只作为纯文本呈现：
     原文出现在 `textContent`、`innerHTML` 含转义实体、status/result 无子元素、旧结果保留、main 内无
     `img/svg/script/iframe/object/embed`、`window.__xss` 未被设置且无未捕获异常；覆盖 img 标签、script 标签、
     HTML 实体双转义三类载荷，随后填入合法赋值确认求值恢复；
   - `ime-composition-guard`：通过 CDP `Input.imeSetComposition` 在 `exprA`、`exprB`、`assign`、`netlist`
     四个输入框上制造真实 IME 组合态（监听 `compositionstart`/`compositionupdate`/`compositionend` 与
     capture 阶段 keydown），组合期间按真实 Ctrl+Enter 并等待两个 rAF，断言 `data-seq`/状态/meta/结果均不变、
     keydown 带真实 `isComposing=true`、焦点与组合中间文本不被提交或清空、组合不提前结束；取消组合后恢复原值，
     再验证组合结束后 Ctrl+Enter 正常求值 `a | b = 1` 且只推进一次 `data-seq`。该场景首次运行即抓到真实缺陷：
     修复前组合期间 Ctrl+Enter 把中间文本 `a | b` 立即求值，`data-seq` 从 1 推到 2 并覆盖旧结果；
     页面修复为全局 keydown 在 `event.isComposing || event.keyCode === 229` 时直接返回；
   - `print-media-readability`：用 CDP `Emulation.setEmulatedMedia({media:"print"})` 切换真实打印媒体并以
     794×1123（A4 96dpi）视口检查：print 媒体命中而 screen 不命中；body/输出区/输入框/按钮为白底深色文字，
     选中与未选中页签可区分；用 `pageVisualAudit` 审计就绪态与错误态全部可见文本对比度均 ≥ 4.5；
     `Page.captureScreenshot` 打印截图平均亮度 0.9771、亮像素占比 0.9797、亮度标准差 0.1364、423 种颜色；
     `Page.printToPDF({printBackground:false})` 生成 91328 字节有效 PDF；错误长文案在 A4 宽度无横向滚动，
     247 字符长结果在 `#result` 内换行（scrollWidth=clientWidth=792）；场景最后重置媒体与视口并断言恢复屏幕深色主题。
     修复前深色主题在打印时仍是浅字深底，白底打印会变成浅字白底不可读，已新增 `@media print` 白底深字主题、
     选中页签/输入框/按钮覆盖与 `pre` 换行规则；
   - `forced-colors-readability`：用 CDP `Emulation.setEmulatedMedia({features:[{name:"forced-colors",value:"active"}]})`
     切入真实强制颜色（Windows 高对比度）媒体；先在加载闸门暂停 `.wasm` 时检查四个禁用运行按钮
     `opacity=1` 且 `border-style=dashed`（取消透明度弱化，增加非颜色禁用线索），放开后进入就绪：
     断言 body 对比度 21:1、选中/未选中页签均为 CanvasText/Canvas 21:1、输入框/按钮 ≥4.5:1，
     选中页签同时有粗体 `700`、≥2px 实线边框与下划线非颜色线索；`pageVisualAudit` 审计就绪/错误两态全部可见文本
     最低 13.99:1；真实 Tab 聚焦选中页签后焦点轮廓为 2px 实线 Highlight、对页面背景 15.13:1，渲染像素差分
     447 像素（页签区域 4.95%）；切换页签后页签区域截图差分 1497 像素（16.58%，最大通道差 255），选中态明显迁移；错误状态为
     粗体 700 + 下划线非颜色线索；最后清空媒体模拟并断言恢复屏幕深色主题。修复前强制颜色模式下选中页签
     只靠边框颜色差（tab 条差分仅 280 像素、0.86%），现新增 `@media (forced-colors: active)` 系统色主题与
     非颜色状态线索；
   - `accessible-error-fields`：在真实 DOM 与 CDP 无障碍树上验证字段级错误语义（`aria-invalid`/`aria-describedby`）。
     初始四个字段无错误属性，AX `textbox` 均 `invalid=false`、无 description；赋值语法/取值错误只标记
     `#assign` 且 `description` 等于错误状态文案，旧结果保持；表达式 A 解析错误只标记 `#exprA`；
     等价左右式解析错误分别只标记 `#exprA`/`#exprB`；ATPG 未知门与 11 输入超限只标记 `#netlist`；
     每次成功修复重跑或切换到 Belnap 后四个字段属性与 AX `invalid=false`/空 description 均恢复；
   - `tab-activation-semantics`：验证页签激活的两条语义。重选当前已选页签（真实鼠标点击、Enter、Space）
     保持幂等：保留表达式/赋值/语义/网表草稿、状态、meta、结果、`data-seq` 与页签属性不变；错误态重选仍保留
     解析错误文案、`#exprA` 的 `aria-invalid`/`aria-describedby` 与旧结果；真实切换模式（点击 Belnap、
     ArrowLeft 切回三值）重置该模式默认字段、清空旧 meta 与结果、写入「已切换到四值 Belnap 模式」/
     「已切换到三值模式」状态、清除字段错误标记且不推进 `data-seq`；切回后重选仍保留新草稿；
   - `result-live-region`：在真实 DOM 与 CDP 无障碍树上验证结果区作为命名活区与语义上下文关联。
     初始就绪即断言 `#result` 的 `role=region`、`aria-label=求值结果`、`aria-live=polite`、
     `aria-atomic=true`、`aria-describedby=meta`，AX `region` 的 `live=polite`/`atomic=true` 且
     `description` 等于 `#meta`（`kleene`）；求值 `a & b = 1`、真值表（9 行）后 AX region 文本包含完整结果、
     `description` 跟随 `#meta`（`kleene`/`9 行`）；解析错误后旧结果/旧 meta 保留，AX region 仍为原子 polite
     活区且 `description=9 行`，同时 `status` 活区保持 `live=polite` 并更新为解析失败文案；切到 Belnap
     清空结果后 region 文本为空、`description` 为空，Belnap 求值 `a & b = F` 后 `description=belnap`；
   - `performance-budget`：`window.__tritReadyMs` 与 7 项 WASM 操作耗时（求值、6 变量三值/四值
     真值表、等价、Belnap 等价、ATPG）对宽松回归预算做上界检查，同时写入报告 `metrics`。
   每个场景新导航一次，不复用脏页面。
4. **反向证明 / 变异门（L3）**：`mutants.mjs` 先跑原始站点作正控，再逐条注入 59 个单点缺陷
   （默认语义、表格值、等价分支、吞错误、Belnap 默认值、Belnap 等价误走三值/误标、快捷键、
   WASM 失败文案、胶水失败文案、按钮禁用、ATPG 语义/结果、模式标记、exprB 模式默认值、键盘焦点轮廓、
   主内容区 `aria-hidden`、窄屏媒体查询失效、空结果占位符低对比度、错误状态文字低对比度、
   焦点环低对比度、禁用下拉框伪装可用、同背景全屏覆盖层擦除渲染像素、页签 ArrowRight 失效、
   页签 Home 失效、页签不更新 roving tabindex、报错时移走键盘焦点、加载中初始状态误报就绪、
   就绪前 Ctrl+Enter 无门控、WASM 未返回就提前宣布 ready、状态栏固定高度裁剪换行文本、
   状态文案强制不换行截断、状态文案改用 `innerHTML` 注入、异常提示改用 `innerHTML` 直出、
   输入法组合期间 Ctrl+Enter 无守卫、组合守卫只在 `Process` 键拦截、组合守卫只对 `exprA` 生效、
   打印主题规则失效、打印结果不换行、打印按钮深色背景、打印选中页签对比度不足、
   强制颜色模式选中页签退化为与未选中相同系统色、强制颜色模式选中页签只靠颜色区分、强制颜色模式焦点轮廓消失、
   强制颜色模式禁用按钮仍以透明度弱化、出错字段不设置 `aria-invalid`、出错字段不关联 `aria-describedby`、
   赋值错误被标记到表达式 A、成功重跑前不清除旧 `aria-invalid`、重选当前页签重置用户草稿、
   重选当前页签仍清除字段错误标记、切换模式后残留旧结果、切换模式后残留旧 meta、
   结果区缺少 `aria-live`、结果区活区被关闭（`aria-live=off`）、结果区缺少 `aria-atomic`、
   结果区不再关联 meta、结果区失去可访问名称、结果区不再是 region 角色），
   要求每个变异都被**指定检查**杀死；
   其中 exprB 默认值变异由随机交互收缩到 1 步反例才被捕获，`aria-hidden-main` 只被无障碍树检查抓到
   （DOM 焦点/标签审计仍全绿），`mobile-row-no-stack` 只被响应式布局场景抓到；5 个视觉变异隔离运行后
   各自也只被 `visual-and-contrast` 场景抓到（前四者不改变 DOM/AX/几何，覆盖层变异只改变渲染像素、
   计算样式审计仍全绿）；4 个键盘变异隔离运行后各自也只能被 `keyboard-workflow` 场景抓到；3 个慢加载变异
   隔离运行后各自只被 `slow-wasm-load` 场景抓到；胶水失败文案变异 `glue-failure-status-ready`
   隔离运行后只被 `glue-load-failure` 场景抓到；2 个状态栏裁剪变异隔离运行后各自只被
   `text-spacing-reflow` 场景抓到；2 个 `innerHTML` 注入变异隔离运行后各自只被 `untrusted-content` 场景抓到；
   3 个输入法变异隔离运行后各自只被 `ime-composition-guard` 场景抓到；4 个打印变异隔离运行后各自只被
   `print-media-readability` 场景抓到；4 个强制颜色变异隔离运行后各自只被 `forced-colors-readability` 场景抓到；
   4 个字段错误语义变异隔离运行后各自只被 `accessible-error-fields` 场景抓到；
   4 个页签激活变异隔离运行后各自只被 `tab-activation-semantics` 场景抓到；
   6 个结果活区变异隔离运行后各自只被 `result-live-region` 场景抓到；
   再分别篡改一条原语料 oracle 结果与一条模糊语料 oracle 结果，要求 API 差分与 FUZZ 差分各自报错；
   最后恢复原站重跑，要求回到全绿。
   `glue-load-failure`、`wasm-load-failure` 与 `slow-wasm-load` 覆盖加载路径三段：胶水 404 验证
   `JS 胶水加载失败：…` 错误态且不再请求 `.wasm`，`.wasm` 404 验证 `WASM 加载失败：…` 错误态，
   两者均要求进入 `body[data-wasm="error"]`、按钮禁用且无未捕获异常；慢加载暂停响应验证加载态与就绪前交互门控。
5. **多浏览器矩阵**：`discoverBrowsers` 枚举本机全部 Edge/Chrome（按家族去重，chromium 仅在没有
   Edge/Chrome 时兜底；`--browser` 可重复传入指定多个可执行文件），每个浏览器跑完整核心套件；
   自动发现但无法启动的浏览器记入 `skippedBrowsers` 并跳过，显式指定的浏览器启动失败则直接报错；
   Linux 无头验证统一带 `--no-sandbox`（配合临时 profile），避免 CI 镜像的 SUID sandbox helper
   权限限制挡住 Edge/Chromium 启动；
   变异门跑在主浏览器（首个成功启动的浏览器）上，报告分别记录 `browsers[]` 的产品/UA/轮次/指标，
   并把各轮汇总到 `runs[]`。

## 4. 前端本身的可验证性改动

- `body` 显式状态：`data-wasm=loading|ready|error`、`data-mode=ternary|belnap`、`data-seq`（操作完成序号，供显式等待）；
- 初始四个运行按钮 `disabled`，WASM 就绪后才启用；加载失败保持禁用；按钮统一 `type="button"`；
- 初始 `#status` 显示「正在加载 WASM…」而不是「就绪」；`guard` 用 `wasmReady` 门控，WASM 未就绪时
  Ctrl+Enter 等入口直接返回（不调用导出、不推进 `data-seq`、不改写状态），就绪标志只在 `await init()` 成功后置位；
- 全局 Ctrl+Enter 快捷键在 `event.isComposing || event.keyCode === 229` 时直接返回，不拦截也不求值，
  避免输入法组合期间用中间文本误触发求值（同时覆盖现代 `isComposing` 与旧 `keyCode=229` 路径）；
- 新增 `@media print` 主题：打印媒体下切换为白底深色文字（覆盖 body/输出区/输入框/按钮/主按钮/选中页签/
  状态颜色/空结果占位符），`pre` 使用 `white-space: pre-wrap; overflow-wrap: anywhere` 在纸张宽度内换行；
- 新增 `@media (forced-colors: active)` 高对比度主题：全部改用 Canvas/CanvasText/Highlight/HighlightText/
  ButtonFace/ButtonText/Field/FieldText/LinkText/GrayText 系统色；选中页签 Canvas 底 + CanvasText 字 +
  粗体 700 + 2px 实线边框 + 下划线；焦点轮廓 2px 实线 Highlight；禁用按钮/输入框用 GrayText + 虚线边框 + `opacity: 1`；
  成功状态字重 600，错误状态 CanvasText + 粗体 700 + 下划线，避免只靠颜色传递状态；
- 字段级错误语义：每次操作前清除旧字段错误标记，出错时按操作与错误文案仅给对应输入框设置
  `aria-invalid="true"` 与 `aria-describedby="status"`（赋值错误→`#assign`，表达式/真值表解析错误→`#exprA`，
  等价左右式分别→`#exprA`/`#exprB`，ATPG 网表错误→`#netlist`）；成功重跑或切换模式时清除全部标记；
- 页签激活语义：`setMode` 对当前已选页签的重复激活直接返回（鼠标重选或 Enter/Space 均不重置草稿、
  不清错误态、不推进序号）；真实切换模式时重置该模式默认字段、清空旧 meta/结果并写入模式切换状态；
  加载中切换只更新模式与字段，保留加载状态直到 WASM 就绪；
- 页签补齐 `aria-controls="mainGrid"`、主面板 `role="tabpanel"` 与随模式更新的 `aria-labelledby`；
- 页签采用 WAI-ARIA tabs 的 roving tabindex：`setMode` 同步选中页签 `tabindex=0`、未选中页签
  `tabindex=-1`，`.tabs` 上处理 ArrowLeft/ArrowRight/Home/End 并自动激活、迁移焦点，首尾循环；
- 两个语义下拉框标签从重名的「语义」改为「三值语义」/「网表语义」，使无障碍树中两个 combobox 名称唯一；
- 窄屏媒体查询（≤560px）：缩小页面左右留白、header/tabs 允许换行、`.row` 从双列收成单列、
  `.actions` 按钮可弹性占位，避免 320px 窄屏下赋值输入框被挤到 70px 产生内容裁剪；
- 空结果占位符文字颜色从 `#5d6673` 改为 `#7b8796`，在面板背景 `#12161b` 上对比度从 3.13:1 提升到 4.97:1；
- 禁用的下拉框显式设置 `opacity: .7` 与 `cursor: not-allowed`，保证不可用状态在不同 Chromium 版本中有一致的视觉与光标反馈；
- `:focus-visible` 统一 2px 强调色轮廓，移除此前输入控件的 `outline: none`；
- 初始自动求值完成后记录 `window.__tritReadyMs` 与 `performance.mark("trit:ready")` 供性能预算读取；
- 胶水模块 `./pkg/trit_wasm.js` 改为动态 `import()` 并单独 `try/catch`：加载 404 或缺少 `init` 导出时写
  `JS 胶水加载失败：…`；`init()` 失败时写 `WASM 加载失败：…`（此前静态 import 失败会一直停在
  「正在加载 WASM…」，`init()` 失败则只有未处理 rejection + 假「就绪」）；
- `#status` 加 `role="status" aria-live="polite"`，测试直接盯这个状态节点；`#result` 升级为命名活区地标
  （`role="region" aria-label="求值结果" aria-live="polite" aria-atomic="true" aria-describedby="meta"`），
  整块结果更新进入无障碍树且 description 关联当前语义/行数上下文；所有状态、meta 与结果文本
  都通过 `textContent` 写入，输入/错误文案里的 HTML 只会以纯文本呈现，不注入 DOM；
- `.out-head` 允许换行并保留 `gap: 4px 12px`，`#status`/`#meta` 使用 `min-width: 0; overflow-wrap: anywhere`
  并在窄屏折行，保证 WCAG 文本间距放大后在 320px 下不产生横向滚动或裁剪；
- 内联空 favicon，避免无关 404 干扰「零失败请求」检查；
- 四值面板接入 Belnap 等价：`belnapEquiv` 与三值 `equivalent` 共用 `{ equivalent, variable_count, counterexample }`
  形状，反例给出 B4 赋值（如 `a=F，b=N`）；变量上限 8 与 `trit belnap equiv` 一致；
- 新增网表 ATPG 面板：默认 AND 网表，可选三语义，展示覆盖率、测试向量与故障编号；
  非法网表与 11 输入上限走统一错误状态，且不覆盖上一次结果；
- `trit-wasm` 拆出 `api_belnap.rs` 承载四值纯 Rust API、`exports.rs` 收拢 `#[wasm_bindgen]` 薄封装，
  `lib.rs` 只保留模块声明与重导出，避免单文件超过模块预算。

## 5. 怎么跑

前置：Node ≥ 22（自带 `WebSocket` / `fetch`）、`wasm-pack`、`wasm32-unknown-unknown` target、
本机有 Edge 或 Chrome（默认自动发现全部可执行文件；也支持 `TRIT_BROWSER` / 可重复 `--browser`）。

```bash
# 一行：构建 WASM + 跑完整套件 + 反向变异门（自动浏览器矩阵）
node playground/verify/cli.mjs --build --repeat 2 --mutation

# 已经构建过 playground/pkg 时
node playground/verify/cli.mjs --repeat 2 --mutation --report frontend-report.json

# 指定模糊规模（默认 600；0 关闭）
node playground/verify/cli.mjs --repeat 2 --fuzz 600 --mutation

# 指定单个浏览器或显式传入多个组成矩阵
node playground/verify/cli.mjs --browser /path/to/chrome --repeat 2
node playground/verify/cli.mjs --browser /path/to/edge --browser /path/to/chrome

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

本地实测（2026-12-21，Edge 159 headless + Windows；本机自动发现 1 个浏览器）：

- 差分语料 111 条 + 固定种子模糊 600 条（2 个种子；523 条成功、77 条故意畸形输入，全部与原生 oracle 对齐；
  操作分布：`evalExpr` 133、`truthTable` 85、`equivalent` 135、`belnapEval` 102、`belnapTable` 34、
  `belnapEquiv` 69、`atpg` 42）；核心套件 2767 项检查 × 2 轮全绿（29 个场景，含 27 步随机交互、
  11 项 Tab 顺序、111 个可见 AX 节点审计、页签方向键/Home/End 与纯键盘端到端工作流、慢加载闸门与
  就绪前交互竞态、6 个响应式视口、5 个 WCAG 文本间距状态、3 类未受信内容载荷、4 个输入框的 IME 组合态、
  1 个 A4 打印媒体状态与 PDF 输出、1 个强制颜色高对比度状态、1 个字段级错误语义与 AX 描述状态、
  1 个页签激活幂等与切换清空输出状态、1 个结果命名活区与 AX 上下文关联状态、1 个 JS 胶水 404 与
  1 个 WASM 404 错误态、3 个视觉审计状态与 8 项性能预算）；
- 59/59 个单点变异全部被预期检查杀死；其中 `exprb-mode-default` 由随机交互捕获并自动收缩到
  1 步最小反例，`aria-hidden-main` 由无障碍树检查捕获，`mobile-row-no-stack` 由响应式布局检查捕获；
  5 个视觉变异（占位符低对比度、错误状态低对比度、焦点环低对比度、禁用下拉框伪装可用、全屏覆盖层擦除）
  隔离运行后各自只被 `visual-and-contrast` 场景抓到；4 个键盘变异（ArrowRight 失效、Home 失效、
  roving tabindex 不更新、报错时移走焦点）隔离运行后各自只被 `keyboard-workflow` 场景抓到；3 个慢加载变异
  （初始状态误报就绪、就绪前快捷键无门控、提前宣布 ready）隔离运行后各自只被 `slow-wasm-load` 场景抓到；
  `glue-failure-status-ready` 隔离运行后只被 `glue-load-failure` 场景抓到；
  2 个状态栏裁剪变异（固定高度裁剪、强制不换行截断）隔离运行后各自只被 `text-spacing-reflow` 场景抓到；
  2 个 `innerHTML` 注入变异（状态文案直出、异常提示直出）隔离运行后各自只被 `untrusted-content` 场景抓到；
  3 个输入法变异（无组合守卫、只拦 `Process` 键、只拦 `exprA`）隔离运行后各自只被 `ime-composition-guard` 场景抓到；
  4 个打印变异（主题规则失效、结果不换行、按钮深色背景、选中页签保留深色背景）隔离运行后各自只被
  `print-media-readability` 场景抓到；4 个强制颜色变异（选中页签退化为未选中、选中页签只靠颜色区分、
  焦点轮廓消失、禁用按钮以透明度弱化）隔离运行后各自只被 `forced-colors-readability` 场景抓到；
  4 个字段错误语义变异（不设 `aria-invalid`、不设 `aria-describedby`、赋值错误标错字段、成功重跑前不清旧标记）
  隔离运行后各自只被 `accessible-error-fields` 场景抓到；4 个页签激活变异（重选当前页签重置草稿、
  重选当前页签清除字段错误标记、切换模式残留旧结果、切换模式残留旧 meta）隔离运行后各自只被
  `tab-activation-semantics` 场景抓到；6 个结果活区变异（缺 `aria-live`、`aria-live=off`、
  缺 `aria-atomic`、不关联 meta、缺可访问名称、角色改为 group）隔离运行后各自只被
  `result-live-region` 场景抓到；
  原语料 oracle 篡改与模糊语料 oracle 篡改两个控制均被抓；恢复原站后 2767 项检查再次全绿；
- 强制颜色实测（Edge 159 模拟 Windows 高对比度默认系统色）：Canvas `#ffffff`/CanvasText `#000000`、
  LinkText `#00009f`、Highlight `#37006e`；body 对比度 21:1，选中/未选中页签 21:1，
  输入框/按钮 21:1、主按钮 13.99:1；就绪态 25 条可见文本最低 13.99:1，错误态最低 13.99:1；
  选中页签粗体 700 + 2px 实线边框 + 下划线；加载中四个禁用按钮 `opacity=1` + 虚线边框；Tab 聚焦选中页签时
  焦点轮廓 2px 实线 Highlight、对页面背景 15.13:1，页签区域聚焦/失焦截图差分 447 像素（4.95%）；
  tab3→tab4 选中切换页签区域截图差分 1497 像素（16.58%，最大通道差 255）；错误状态粗体 700 + 下划线；
  按钮/输入框/选中页签/焦点轮廓所有系统色对比度均 ≥ 4.5（焦点轮廓按非文本 ≥ 3）；
- 字段错误语义实测：四个输入框初始无 `aria-invalid`/`aria-describedby`，AX `textbox` 均 `invalid=false`、
  description 为空；赋值错误仅 `#assign` 标记 `aria-invalid=true` 与 `aria-describedby=status`，AX `invalid=true`
  且 description 逐字等于错误状态文案，旧结果不被覆盖；表达式 A 解析错误仅 `#exprA`、等价左/右式解析错误分别仅
  `#exprA`/`#exprB`、ATPG 未知门与 11 输入超限仅 `#netlist`；成功修复重跑后四字段属性全部清除且 AX 恢复
  `invalid=false`/空 description，切换到 Belnap 后旧错误标记也已清除；
- 页签激活实测：鼠标重选、Enter、Space 重选当前三值页签后草稿（表达式 A/B、赋值、三值语义、网表、网表语义）、
  状态、meta、结果、`data-seq` 与页签属性全部不变；错误态鼠标重选仍保留解析错误文案、`#exprA` 的
  `aria-invalid`/`aria-describedby` 与旧结果；点击切到 Belnap 与键盘 ArrowLeft 切回三值后字段恢复模式默认值、
  旧 meta/结果清空、状态分别为「已切换到四值 Belnap 模式」/「已切换到三值模式」、错误属性全部清除、
  `data-seq` 不变；切回三值后重选仍保留新草稿 `!a`；
- 结果活区实测：`#result` 的 `role=region`/`aria-label=求值结果`/`aria-live=polite`/`aria-atomic=true`/
  `aria-describedby=meta` 在就绪、求值、真值表、错误、切换、Belnap 求值六个状态保持不变；AX region
  始终 `live=polite`、`atomic=true`，`description` 依次为 `kleene`、`kleene`、`9 行`、`9 行`、空、`belnap`，
  文本同步包含求值结果 `= 1`、真值表 `| 值`、错误时保留的旧表、切换清空后的空内容与 Belnap `= F`；
  `#status` 在全部状态保持 `live=polite` 且 AX 文本跟随状态文案；
- 打印媒体实测（794×1123 A4 96dpi）：就绪态 25 条可见文本最低对比度 7.46:1，错误态状态文本 8.31:1、
  全部文本最低 7.46:1；打印截图平均亮度 0.9771、亮像素占比 0.9797、亮度标准差 0.1364、423 种量化颜色；
  `Page.printToPDF({printBackground:false})` 生成 91328 字节有效 PDF；错误长文案在 A4 宽度无横向滚动，
  247 字符长结果 `#result` 的 scrollWidth=clientWidth=792 成功换行；重置媒体/视口后恢复屏幕深色主题；
- 输入法实测：`exprA`/`exprB`/`assign`/`netlist` 四个输入框各自通过 CDP `Input.imeSetComposition` 进入组合态，
  keydown 均带真实 `isComposing=true`；组合期间 Ctrl+Enter 后两次 rAF 仍 `data-seq`/状态/meta/结果不变、
  焦点与组合文本保持、无 compositionend；取消组合后恢复原值，组合结束后 Ctrl+Enter 正常求值 `a | b = 1`
  且 `data-seq` 只推进一次；修复前该操作会把中间文本立即求值并把 `data-seq` 从 1 推到 2；
- 文本间距实测：注入 WCAG 覆盖后 computed 字距 1.8px、行高 22.5px、词距 2.4px、`.lede` 段后距 28px；
  320×640 就绪/ATPG 长状态栏/错误长文案、1280 错误长文案、375 Belnap 五状态均无横向滚动、控件全部在
  视口内且不重叠、无文本被自身或祖先裁剪；修复前 320px 错误长文案 document/body 宽度 341px 的横向溢出被
  该场景捕获并已修复；
- 未受信内容实测：img 标签、script 标签、HTML 实体双转义三类载荷均以原文进入 `textContent` 且 `innerHTML`
  含转义实体，status/result 子元素为 0、main 内注入元素为 0、`window.__xss` 保持 null、无未捕获异常，
  随后合法赋值 `a=1,b=0,c=0` 求值恢复 `a & (b | c) = 0`；
- 慢加载实测：暂停 `.wasm` 响应期间状态为「正在加载 WASM…」、四按钮禁用、结果为空；Ctrl+Enter 后
  两次 rAF 仍 `data-seq` 不变、状态与结果不变、未捕获异常 0；加载中切 Belnap 并改 `exprA` 为 `a | b`，
  放行后 `body[data-wasm=ready]`、四按钮启用、首次求值结果 `a | b = T`（meta=`belnap`）；
- JS 胶水失败实测：注入 `pkg/trit_wasm.js` 404 后 `body[data-wasm=error]`、状态为 `JS 胶水加载失败：…`
  且 `bad` 样式、四按钮禁用、未捕获异常 0；服务器记录页面请求与胶水 404，且没有 `.wasm` 请求；
  修复前静态 import 页面在 `glue-load-failure` 等待 10s 超时（反向证明被抓），修复后通过；
  变异 `glue-failure-status-ready` 只被该场景抓到；恢复原站后 2767 项检查再次全绿；
- 视觉对比度实测：就绪、错误、Belnap 三态各 24 条可见文本最低为 `#meta` 的 5.99:1，空结果占位符
  `#result::before` 为 4.97:1，11 个焦点轮廓对相邻背景均为 10:1；桌面 1280×900 截图有 489 种量化颜色、
  亮像素占比 0.009、亮度标准差 0.0474，手机 375×812 截图有 413 种、亮像素占比 0.0287、标准差 0.0825；
  成功态→错误态状态区裁剪 1473/31608 个像素变化（4.66%，最大通道差 221）；
- 性能预算实测：WASM ready 约 13–22ms，50 次求值均值 <0.01ms，6 变量三值真值表约 4ms，
  6 变量四值真值表约 9–10ms，等价/Belnap 等价 <1ms，ATPG 约 3ms（预算见 `suites.mjs`，为回归上界）；
- 站外请求 0、失败请求 0、未捕获异常 0、浏览器错误日志 0（正常路径）；
- 浏览器矩阵机制（`cli.mjs --browser` 可重复传入）枚举多个 Edge/Chrome 并逐个跑完整套件；本机只装有 Edge，矩阵实测条目为 1，
  报告字段 `browsers[]` 已记录产品、UA、轮次与指标；多浏览器安装环境可直接扩展矩阵条目。
- 2026-12-21 Linux 云主机追加实测（Chromium 146 headless）：`--repeat 2` 完整套件 2767 项检查 × 2 轮全绿；
  `--repeat 1 --fuzz 0 --mutation` 基线 1558 项检查通过、59/59 变异全杀、恢复原站后 1558 项再全绿，
  新变异 `glue-failure-status-ready` 只命中 `[glue-load-failure]`，`glue-load-failure` 指标记录
  `bodyWasm=error`/`statusPrefix=JS 胶水加载失败：`/四按钮禁用/`requestedWasm=false`；
  修复前静态 import 站点在新场景 10s 等待超时（反向证明被抓）。

**不证明什么**：不证明浏览器引擎或 WASM 核心语义 sound（分别由浏览器/Wasm 规范与仓库 Lean/Verus
锚点负责）；不做跨平台像素基线比对，也不覆盖真实屏幕阅读器软件、色觉障碍模拟、全量 WCAG 规则、
高并发竞态与跨浏览器引擎（Gecko/WebKit）（无障碍树审计只覆盖浏览器生成的 AX 语义树，
键盘工作流只覆盖 Chromium CDP 真实按键事件与 roving tabindex 契约，不模拟屏幕阅读器朗读；
输入法组合输入只通过 CDP `Input.imeSetComposition` 模拟组合事件与 Ctrl+Enter 竞态，不覆盖真实中文/日文
输入法候选窗、上屏引擎与不同操作系统 IME 组合差异；慢加载只通过本地回环服务器暂停 `.wasm` 响应来制造确定窗口，
不模拟真实带宽/丢包、JS 胶水慢加载、离线缓存或多标签页竞态；响应式布局只覆盖 6 个离散视口的几何不变量；
文本间距只按 WCAG 1.4.12 的四条覆盖规则在 5 个状态检查几何与裁剪，不模拟浏览器用户样式扩展或任意字号缩放；未受信内容只覆盖三类 HTML/脚本载荷的
纯文本渲染与 DOM 注入检查，不做完整 XSS 过滤器/富文本消毒审计；打印媒体只通过 CDP 媒体模拟与 `Page.printToPDF`
验证打印样式、对比度、A4 宽度换行与有效 PDF，不覆盖真实打印机驱动、分页/页眉页脚细节、跨引擎打印排版与纸张颜色差异；
强制颜色层只通过 CDP `Emulation.setEmulatedMedia` 的 `forced-colors: active` 模拟验证系统色映射、非颜色状态线索、
焦点与截图像素差分，不覆盖真实 Windows 高对比度主题切换、用户自定义调色板、macOS Increase Contrast 及其他引擎的强制颜色实现；
字段错误语义只通过 DOM 属性与 CDP `Accessibility.getPartialAXTree` 的 `invalid`/`description` 验证错误字段定位、
描述关联与清除，不模拟真实屏幕阅读器朗读顺序、错误摘要或播报延迟；
页签激活层只覆盖三值/Belnap 双页签的鼠标与 Enter/Space/方向键重选、切换清输出与错误态幂等，
不覆盖多页签溢出/拖拽排序、动态页签或未保存草稿离开确认；
结果活区层只通过 DOM 属性与 CDP `Accessibility.getFullAXTree` 验证命名 region、`live`/`atomic` 与
`description` 跟随 meta，不模拟真实屏幕阅读器的整块朗读行为、播报中断/队列或语音输出；
视觉层只覆盖有效颜色对比度、状态样式可区分性与
截图非空白/状态差分）；
模糊层是固定种子语法生成（默认 600 条），不是覆盖率引导或不限量 fuzz；性能预算只是防灾难性回归的
宽松上界，不是基准测试；变异门只在主浏览器上跑。
它证明的是：**同一批输入下，浏览器产物和原生实现一致；页面交互状态机与错误契约在真实事件序列下
成立；键盘焦点、无障碍树语义、页签键盘交互与纯键盘端到端工作流、慢加载态与就绪前交互门控、响应式几何不变量、
WCAG 文本间距下不溢出/不裁剪、未受信内容纯文本渲染、输入法组合输入期间快捷键不误触发、打印媒体白底深字可读与 A4 宽度换行、
强制颜色模式系统色可读与非颜色状态线索、字段级错误定位与无障碍描述关联、
页签重选幂等与切换后输出不残留、结果命名活区与语义上下文关联、
文本/焦点对比度、渲染像素存在性与性能预算不退化；
测试本身对典型坏改动会变红。**