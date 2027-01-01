# trit-ui

`trit-ui` 是实验层的保留式 GUI 框架（L2 算法库，`publish = false`）。默认运行时只用 Rust 标准库，禁止 unsafe。宿主负责窗口、系统事件和帧循环。树、输入、布局与绘制都可以离线使用。

## 从一个按钮开始

```rust
use trit_ui::{EventKind, Input, Node, Style, Ui, gpu, rasterize};

let root = Node::panel("menu").style(Style::new().padding(4));
let mut ui = Ui::new(120, 40, root);
let id = ui.add(ui.root(), Node::button("RUN"));
ui.dispatch(Input::Down(10, 10));
let events = ui.dispatch(Input::Up(10, 10));
assert!(events.iter().any(|e| e.target == id && e.kind == EventKind::Click));

let frame = ui.frame();
let stream = gpu::encode(&frame)?;
let back = gpu::decode(&stream)?;
assert_eq!(frame, back);
assert_eq!(rasterize(&frame)?, rasterize(&back)?);
# Ok::<(), Box<dyn std::error::Error>>(())
```

在仓库根目录运行下列命令。PPM 文件必须尚不存在，避免覆盖已有输出。

```sh
cargo run -p trit-ui --example headless
cargo run -p trit-ui --example headless -- radix.ppm
cargo test -p trit-ui
cargo clippy -p trit-ui --all-targets -- -D warnings
cargo tree -p trit-ui -e normal
```

示例把 42 同时显示为多种数制。鼠标悬停并点击 STEP +1，再用 Tab 和 Enter 激活 STEP +3。最终值为 46。终端输出事件、以前序展开的无障碍树、十进制／平衡三进制／十六进制坐标和预乘 RGBA8 的 FNV-1a 校验和。720×440 样例含 160 个四边形，实例区占 1,120 个字。

## 数据如何流动

1. `Ui` 用连续表保存节点，`NodeId` 在同一棵树内稳定。根为填满视口的 Panel，只有 Panel 能接收子节点。Label、Button、Spacer 分别承担文字、交互和留白。节点的 `style` 替换整份样式。用 `ui.style(id)` 取出原样式再链式修改，可以保留其他设置。
2. `layout` 先反向测量，再以前序分配盒子。宽高包含边框和内边距，外边距另算。主轴先扣除子项基准长度、外边距和 gap，再把非负余量按 grow 比例向下取整，余下像素按余数从大到小各补一个。同余数时靠前的兄弟优先。没有增长权重时使用 justify。交叉轴 Stretch 只改变自动尺寸。内容超长时不收缩，可由祖先裁剪。
3. 添加、改标签、改样式或改变视口会使整树布局失效。读坐标、事件分派、导出和绘制会按需重排，`layout()` 返回是否重算。相同值写入和输入状态变化复用缓存。隐藏节点及后代从布局、命中、绘制和无障碍树中消失。
4. `dispatch` 先更新悬停，再发移动、按下或抬起事件。按下时聚焦，抬起发给原按钮，只有释放点仍命中它才产生 Click。Tab 和 Shift+Tab 按树序循环，Enter 和 Space 激活，Escape 清除焦点。裁剪后盒子完全为空的按钮不可聚焦。无障碍列表由 id 和 parent 还原层次，保留原始标签和未裁剪的边框盒。
5. `frame` 按画家顺序生成一份独立的 `Frame`。其中每个 `Quad` 都含原始矩形、继承的裁剪、直通 RGBA8 颜色、半径、类型和 64 位掩码。CPU 和 GPU 都从这份表示出发，无需再读 UI 树。

## 数制与精度

`number::System` 提供 `digits`、`from_digits`、`format`、`parse`。数字序列高位在前，支持整个 i128 区间。格式错误、非法基数、非法数字、符号冲突和溢出均以 Result 报告。`Node::number` 和 `Node::fixed` 直接产生可测量、可访问的数值标签。

| 表示 | 约定 | 示例 |
| --- | --- | --- |
| Base | 2 到 36，输出大写字母，解析不分大小写 | 255 的十六进制为 FF |
| Balanced | 负一、零、正一分别写为 `-`、`0`、`+`，没有独立符号位 | 8 写为 `+0-` |
| Negative | 任意小于等于 -2 的 i32，欧几里得余数。基数绝对值大于 36 时用冒号分隔十进制字段 | -13 的负二进制为 110111 |
| Mixed | 基数表高位在前，输出至少补足表宽，超长时左侧重复首基数 | 3661 在 24:60:60 下为 01:01:01 |
| Factoradic | 权重从右到左为 0!、1!、2! 等，末位恒为零 | 463 写为 341010 |
| Zeckendorf | 权重从右到左为 1、2、3、5 等，禁止连续两个 1 | 100 写为 1000010100 |
| Bijective | 2 到 35，数字从 1 到基数本身，单个 0 表示零 | 13 在基数 3 下为 111 |

除 Balanced 和 Negative 外，负数都以独立负号表示。Mixed 适合显示可延长的数，固定范围的时间字段可使用 `pack_word(&[秒, 分, 时], &[60, 60, 24])`。字内字段**低位在前**。基数均须至少为 2，总容量的乘积至多为 2³²，解包拒绝非零剩余高位。

`Q16(raw)` 表示 raw / 65536。格式化支持基数 b 为 2 到 36 的小数，位数 p 为 0 到 4096。长除后的余数决定一次舍入，连锁进位可以跨越小数点。解析从右到左计算小数部分乘 131072 的整数部分，从而在任意输入长度下保留半单位判据。两端都就近舍入，中点远离零。格式化绝对误差不超过 1/(2bᵖ)，解析再增加至多 1/131072。因此 bᵖ ≥ 65536 时可以精确往返，例如二进制 16 位、十六进制 4 位或三进制 11 位。低精度可能把最大值舍入为 32768，重新解析会报告溢出。

## 七字实例流

`gpu::encode` 和 `gpu::decode` 默认可用。`Stream.viewport` 单独保存宽和高，基数为 65536、65536。每个实例恰为 7 个小端 u32，无额外填充。下表字段从低位到高位排列，编码公式为 `d0 + b0 * (d1 + b1 * d2)`，更多字段同理。WGSL 依次用 `%` 取位和 `/` 消位。

| 字下标 | 字段 | 基数 | 范围与含义 |
| --- | --- | --- | --- |
| 0 | x + 20000，y + 20000，kind | 40000，40000，2 | 两坐标均为 -20000 到 19999，实心为 0，字形为 1。字值 ≥ 3200000000 拒绝 |
| 1 | 宽，高，半径 | 4096，4096，256 | 宽高 0 到 4095，半径 0 到 255 |
| 2 | R，G，B，A | 256，256，256，256 | 未预乘通道 |
| 3 | mask 低半字 | 2³² | 位 0 到 31 |
| 4 | mask 高半字 | 2³² | 位 32 到 63 |
| 5 | clip.x + 32768，clip.y + 32768 | 65536，65536 | 两坐标均为 -32768 到 32767 |
| 6 | clip 宽，clip 高 | 65536，65536 | 0 到 65535 |

越界会返回实例下标和字段名，尾部不满七个字会返回长度错误。即使渲染时只用掩码低 15 位，整份 64 位也参与往返。表内任意合法帧都应满足 `decode(encode(frame)) == frame`，两份帧的 CPU 输出逐字节相等。

## 像素与设备

矩形左上闭、右下开。采样点是像素中心，以两倍整数坐标求圆角 SDF 的符号，半径夹到短边一半。字形按原矩形归一化到 3 列 5 行，行主序位 0 位于左上角。裁剪只限制采样范围，不改变字形比例。边框是圆角底层，内层背景按边框宽度缩进，透明背景会透出底层。子树裁剪使用边框内侧的矩形。

CPU 输出为透明底、行主序的预乘 RGBA8。每通道只在合成后舍入一次，整数公式为 `(src * a + dst * (255 - a) + 127) / 255`，alpha 通道的 src 取 255。WGSL 输出 `(rgb * a, a)`。设备用单采样线性 Rgba8Unorm、透明清屏及预乘 source-over，颜色和 alpha 的源因子均为 One，目标因子均为 OneMinusSrcAlpha。驱动的浮点与定点舍入可能有差异，不能从实例流无损推得任意设备逐字节相等。

`gpu` 特性开启 wgpu 管线。宿主创建一次 `gpu::Renderer`，每帧向相同尺寸的 render pass 调用 `draw`。顶点步进单位为实例，两个属性为 Uint32x4 和 Uint32x3，偏移为 0、16 字节，步长 28 字节。组 0 绑定 0 是视口 uniform。每实例使用 6 个顶点。默认测试用开发依赖 Naga 离线解析、校验 WGSL 和入口，开发依赖 pollster 仅供设备示例使用。

```sh
cargo run -p trit-ui --features gpu --example gpu_check
```

该示例需要可用的图形适配器。它先回读两组各 128×64 的像素，要求不透明样例完全一致、半透明样例最大通道差不超过 1。随后复用无头示例的界面与输入，逐帧去掉回读行尾的对齐填充，检查初始状态和六次输入后共七帧的 RGBA8 完全一致。无适配器时命令会返回错误。

## 高性能渲染与 3D 管线

`gpu` 特性下的 UI `Renderer` 为持久环形缓冲实现，默认 3 帧在途（`FRAMES_IN_FLIGHT`）。`Renderer::new(&device, &queue, format)` 一次创建管线、绑定布局与每槽顶点缓冲、视口 uniform 和 bind group；每帧 `draw(&mut self, frame, &mut pass)` 先完整调用 `encode_into` 校验（无效帧不改动 GPU 状态），再按视口与裁剪求交、非零透明度和字形掩码精确剔除不可见 quad，只写入可见实例并通过 `queue.write_buffer` 更新当前槽，然后单次调用 `draw(0..6, 0..drawn)`。每帧不新建缓冲或 bind group；只有实例数超过当前容量时才倍增扩容。`RenderStats`（`quads`、`drawn`、`capacity`、`slot`）由 `stats()` 读取。

默认（不开启 `gpu`）也可用的 `scene` 模块提供纯 CPU 场景模型：`Vertex`（位置、法线）、`Mesh::new`（校验非空顶点、三角形索引、有限数值与索引越界并缓存包围球）、`Instance`（网格下标、列主序 `Mat4` 模型矩阵、RGBA 颜色）、`Camera`（右手透视，`view_projection` 输出 wgpu `[0, 1]` 深度，`validate` 与 `sees_sphere` 可用于视锥判断），错误统一为 `SceneError`。

开启 `gpu` 后，`SceneRenderer::new(&device, &queue, format)` 使用 `scene.wgsl` 与 `Depth32Float` 深度附件绘制 3D 网格：`upload_mesh` 上传 `Mesh` 得到 `GpuMesh`，`set_light` 设置方向光与漫反射环境光，`draw(&camera, &meshes, &instances, &mut pass)` 校验相机与实例、按包围球做视锥剔除、按网格分桶后以 3 槽环形实例缓冲批量实例化绘制，返回 `SceneStats`（`instances`、`drawn`、`culled`、`draw_calls`、`triangles`、`capacity`、`slot`）。顶点着色器用法线的逆转置矩阵变换到世界空间，片元按归一化法线与方向光做 Lambert 着色并乘上实例颜色与 alpha。近平面裁剪、透视校正插值与深度测试由 GPU 完成，实例化绘制每个非空网格仅一次 `draw_indexed` 调用。

当前 3D 管线定位为单方向光、无纹理、无阴影、无透明排序、无 LOD 与 MSAA 的实时网格渲染路径。与 `trit-engine` 的 `trit-swrast` 参考 CPU 软光栅相比，它经 GPU 支持任意三角网格、近平面裁剪与硬件深度，但尚未提供完整游戏引擎所需的材质系统、骨骼动画与后处理。UI 渲染仍只支持现有圆角矩形与点阵字形。

```sh
cargo test -p trit-ui --features gpu
cargo run -p trit-ui --features gpu --example gpu_check
cargo run -p trit-ui --features gpu --example scene_check
cargo run -p trit-ui --features gpu --example render_bench
```

`scene_check` 渲染 960×540 的 101 个实例场景并打印剔除与三角形统计、中位帧耗时，命令行第一个参数若是路径则额外写出一帧 P6 PPM。`render_bench` 在同机依次测量 160 与 10000 个 UI quad 和 1024 个实例的 32×32 立方体场景，打印适配器名、中位帧耗时与统计；软件适配器上的数字只用于回归对比。

## 验证与边界

```sh
lean -DwarningAsError=true lean/TritFormal/UiStream.lean
lean -DwarningAsError=true lean/TritFormal/UiFlex.lean
lean -DwarningAsError=true lean/TritFormal/UiFixed.lean
python scripts/mutation_check.py --pkg trit-ui
```

三个独立证明位于 `lean/TritFormal/`，随 `lake build` 编译；使用仓库指定的 Lean 4.37.1 和 Init，每个模块都含正向定理、反例和带前提的正确性定理。

- `UiStream` 对合法字段证明混合进制字往返、容量上界、任意长度的七字实例序列往返、视口和坐标偏置。它也给出越界碰撞和保留码反例。Rust 的 `seven_word_lean_fixture` 检查同一组七字向量。
- `UiFlex` 从权重列表构造候选，按余数降序、下标升序排序。它证明任意截断处入选者的优先级都不低于落选者，并且只要权重和为正，全体子项分到的额外像素恰等于余量。Rust 的 `hamilton_ties_are_stable_and_weights_are_not_rounded_early` 检验实现。
- `UiFixed` 对数值的绝对值证明小数进位算法、就近舍入的半单位误差界以及 bᵖ ≥ 65536 时的精确往返。Rust 的 `fixed_resolution_threshold` 覆盖一整周期的 65,536 个定点余数，并复现精度不足的反例。

证明针对数学模型。Rust 解析器的语法和边界检查、编译器、WGSL 执行和设备混合由其他测试或宿主负责。

当前支持单行 ASCII 点阵，小写映到大写，缺字显示问号。无系统字体、自动换行、窗口或平台无障碍桥接。布局不做换行和 flex-shrink。自动分配的 CPU 输出上限为 64 Mi 像素，更大图像可用 `rasterize_into` 自备缓冲区。CPU 能表示的部分几何超出实例范围，转 GPU 前应处理编码错误。
