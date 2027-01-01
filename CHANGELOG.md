# Changelog

## [Unreleased]

- `trit-viz` 新增实验层 3D 科学可视化 CPU 参考内核：点、线段、三角网格、正交/透视相机、齐次裁剪、z-buffer、预乘 RGBA8 输出与 `trit-ui` 2D HUD 合成。

- `trit-viz` 补齐科学绘图与数据能力：`ColorMap`、`Axes3D`（刻度/网格/标题叠加到 `trit-ui::Frame`）、`CameraRig`（轨道旋转/缩放/平移）、色条/图例/ASCII 文本绘制与 `render_with_frame`；渲染新增按像素排序的透明片元合成、可选 2×2 超采样抗锯齿和背面剔除；新增 `Volume` 轴向切片与 marching tetrahedra 等值面，以及 OBJ / ASCII PLY 网格读取。默认路径保持零第三方运行时依赖，并附 `plot3d` 示例。

- `trit-viz` 发布级扩展：零依赖 TrueType 字体解析与 4×4 子像素排版（`Font`、`TextStyle`、`measure_text`、`wrap_text`、`draw_text`）、标题/刻度自动避让与色条图例（`axes_labels`、`draw_colorbar`、`draw_legend`）、法线与 Lambert/环境光着色（`Lighting`、`shade_mesh`、`shaded_isosurface`）、裁剪平面与交互相机/预设视角/`FeatureGate`、七种色图预设、等值线/向量场/流线、CSV 矩阵、小端二进制 PLY 与 ASCII/二进制 STL、零依赖 PNG/BMP 导出，并新增 `publication`/`font_sheet`/`bench_viz` 示例、跨平台像素回归与解析器 fuzz/变异覆盖。

- `trit-viz` 新增科学计算数据入口与 1D 曲线图：`parse_npy`/`read_npy` 零依赖读取 `.npy` 1.0/2.0/3.0（`f4/f8`、整数、`b1`，大小端与 Fortran 转 C 行主序），`CurveSeries`/`Plot1D` 支持多序列折线/散点、对称误差棒、线性/Log10 轴、自动刻度、网格、标题/轴标签与图例，并附 `curves` 示例、解析器 fuzz/回归测试与变异覆盖。
- `trit-viz` 新增 2D 热力图与多子图：`Heatmap` 从矩阵或二维 `.npy` 渲染伪彩色场（自动/显式值域、物理 `extent`、自动刻度、七种色图、色条与 NaN/Inf 缺测）；`Figure`/`FigurePanel` 将 `Plot1D`/`Heatmap` 排成等尺寸网格并支持整图标题、间距与面板角标，附 `heatmap` 示例、像素回归与变异覆盖。
- `trit-viz` 新增直接体渲染与高层 3D 绘图：`Volume::from_npy`/`from_npy_file`（三维 `.npy`）与 `parse_nrrd`/`read_nrrd`（NRRD raw/ascii 及常见标量类型）；`TransferFunction`、`VolumeRenderOptions`、`VolumeRenderMode`、`IsosurfaceOverlay` 与 `Volume::render_dvr` 实现光线步进、步长无关的前向不透明度合成、MIP、等值面叠加与二分细化、体梯度光照、裁剪平面和相机近远裁剪；新增高层 `Plot3D` 统一相机、坐标轴、色图/色条、图例、光照、裁剪与 TrueType 标注，`Axes3D::draw_labels` 提供真实字体 3D 标注，`Figure` 支持 3D 面板，附 `volume` 示例、测试与变异覆盖。

- `trit-viz` 新增 3D 曲面与数据系列：`Surface3D` 支持显式坐标/高度矩阵、闭包采样和二维 `.npy` 读取，生成朝上的高度着色三角网格并返回世界包围盒；`Plot3D::with_surface`/`with_points`/`with_curve` 添加三维曲面、散点和折线，`with_auto_axes` 按几何与体数据并集包围盒自动生成带边距的三维坐标轴，附 `surface3d` 示例与测试。
- `trit-viz` 新增体数据切片与正交三切片：`Volume::world_bounds` 返回世界坐标包围盒，`Volume::slice_at`/`slice_at_range` 在任意世界坐标提取轴向切片并在采样点间线性插值；`VolumeSlice` 描述切片轴与世界位置，`Plot3D::with_slice`/`with_orthoslices` 按当前色图与值域生成切片网格并开启色条，`with_volume_rendering(false)` 可关闭体渲染、仅显示切片，附 `slices` 示例与测试。
- `trit-viz` 新增任意斜切面：`SlicePlane` 以世界原点与法向定义平面，`SlicePlane::mesh` 将平面裁剪到体数据包围盒并对相交区域做三线性采样着色，`Volume::slice_plane`/`slice_plane_range` 与 `Plot3D::with_slice_plane` 提供高层入口，附 `slice_plane` 示例与测试。
- `trit-viz` 新增网格导出：`encode_obj`/`write_obj` 写出带归一化顶点色的 Wavefront OBJ，`encode_ply_binary`/`write_ply_binary` 写出带顶点色的小端二进制 PLY，`encode_stl_binary`/`write_stl` 与 `encode_stl_ascii`/`write_stl_ascii` 写出 ASCII/二进制 STL（自动计算面法线）；导出前校验拓扑、索引与非有限坐标，附 `mesh_export` 示例、往返测试与变异覆盖。
- `trit-viz` 新增出版级 1D/2D 图表：`Chart` 在 `Plot1D` 之上支持 `BarSeries` 柱状图与等宽频数直方图、`BandSeries` 折线阴影带、`SecondaryAxis` 右侧双纵轴、次刻度以及 `ChartAnnotation` 文本/箭头注释；自动图例覆盖全部带标签图层并统一校验非有限值、对数轴与范围约束，附 `chart` 示例、渲染/校验测试与变异覆盖。
- `trit-viz` 扩展科学绘图包：`Heatmap` 新增 `HeatmapLayer` / `QuiverLayer` / `StreamlineLayer` 向量场叠加（双线性插值流线、缺测终止与 `extent` 种子校验）；`Chart` 新增 `BoxSeries` 箱线图（Tukey 围栏与离群点）和 `ViolinSeries` 小提琴图（高斯核密度与中位数线），支持 `with_box` / `with_violin` 与统一自动量程/图例；新增独立 `SvgScene` / `SvgElement` 矢量场景层与零依赖 `encode_svg` / `write_svg`，文本经 TrueType 轮廓转路径，`Chart::to_svg` 导出完整矢量 SVG，附 `plot_pack` 示例、测试与变异覆盖。
- `trit-viz` 新增 GIF 动画导出：`encode_gif` / `write_gif` 将同尺寸预乘 RGBA8 帧编码为无限循环 GIF89a 动画，支持每帧 `delay_cs` 延迟、`alpha < 128` 透明、精确颜色直方图中位切分全局调色板（最多 255 种不透明色）与 8 位 LZW 压缩，附 `gif_animation` 示例、解码往返测试与变异覆盖。
- `trit-viz` 新增不等宽/跨行列 Figure 布局：`FigureCell` 显式指定面板行列位置与跨行/跨列（`with_span`），`Figure::with_cell` 与自动填充协同避让；`Figure::with_col_weights`/`with_row_weights` 按相对权重分配列宽与行高，并校验权重、越界与重叠；附 `figure_layout` 示例、布局测试与变异覆盖。
- `trit-viz` 扩展科学绘图导出与图层：`Plot1D::to_svg`、`Heatmap::to_svg` 与 `Figure::to_svg` 补齐矢量 SVG 导出（热力图按单元格矩形、色条分段与图层线段输出，`Figure` 仅支持曲线/热力图面板）；`Heatmap` 新增 `ContourLayer`（marching squares 等值线）；`Chart` 新增 `ContourSeries` 等值线、`ErrorBandSeries` 误差带与 `StepSeries`/`StepStyle` 阶梯线图层，`BoxSeries`/`ViolinSeries` 支持 `DistributionOrientation` 横向分布、对数数值轴与 `with_points` 确定性散点叠加，`Chart::to_svg` 同步输出全部新图层；附 `plot_extensions` 测试、扩展示例与变异覆盖。

- `trit-ui` 新增保留式 UI、确定性 Flex 布局、多进制整数与 Q16.16、输入和无障碍树。CPU 与可选 wgpu 共用显示列表，支持可逆的七字实例流，附无头示例和实例往返、像素分配、定点舍入的 Lean 证明。

- trit-gpu：新增 WF32 稀疏核、自适应调度与异步训练窗口，前反向和 Adam 共享驻留缓冲，每步只回读 loss；补充 FIFO 与槽位复用的 Lean 证明。

### Added（P/E 绑核与线程池诊断）

- `trit-ops` 增加 `bench_affinity`（Windows）：`single` 逐核扫频率与单线程速率，`bench` 按 CPU 集合绑核 + `--prio` 跑 measure_rounds，`pool` 量派发开销与定工作量下的最慢核效应。
- [诊断报告](docs/research/AFFINITY-COMPARISON.md)：16/24 线程崩盘主因是调度/抢占 × 自旋屏障——同一 ALL-24 配置 realtime 211–254 mask GMAC/s、normal 8–25；核性能差异 E/P=0.68 只能解释 ≤1.45×；自旋争用只在真超订（16 线程压 8 个 P 核）时致命。

### Added（tryte 整表/拆表分阶段对照）

- `trit-ops` 增加 `bench_tryte`：直接分测建表、预建表查表和完整 GEMV，轮换顺序并校验输出；支持重复权重的局部性对照。
- [实测报告](docs/research/TRYTE-LUT-COMPARISON.md)归档 38 次实验和 3724 条阶段计时：拆表省建表但查表更慢；8 线程、小行数获益，大行数完整 GEMV 整表更快。未取得 L1D 硬件计数，撤回“L1 miss 主导”的强结论，不改算子或选核阈值。

### Changed（MCP：验证分层、引用复用、结构化错误、指标与并发 stdio）

- 验证：新增 `eval` 模块，`wsp_verify` 与 CLI `verify` 从 5–6 次全量前向改为单次
  `evaluate` 派生 exact/loss/accuracy/mismatches/signature/classification；新增 oracle
  自审（重复/矛盾标注、域覆盖、多数类基线、Wilson 区间、固定 25% 留出集与 gap、
  `verdict`/warnings）与统一 `verification` 块（oracle_valid / sample_sufficient /
  behavior_exact / holdout_gap）。`verification.ok` 只在 oracle 有效、样本充足
  （穷举或 ≥8）、loss=0、留出 gap≤0.05 时为 true，不再把“准确率高”当通过；
  `wsp_repair found=false` 也返回 `ok=false`，不伪装“已验证修复”。
- 验证策略：写工具支持 `verify=auto|structural|behavioral|strict`；`strict` 自动补
  `require_after=true`，且 `verification.ok=false` 直接返回 `verification_failed`
  + 完整 checks；`expect_state` 在补丁前拦截脏写；无 oracle 时明确标
  `level=structural`，不伪装行为验证。
- 输入契约：`tools/list` 的 JSON Schema 子集在运行时校验（type/required/properties/
  additionalProperties/items/enum/min/max/minLength/maxLength），未知字段返回
  `invalid_arguments` + `details.violations`；`artifact` 与 `path`、`oracle` 与
  `oracle_ref` 均互斥。
- 面向模型：`initialize` 返回中文 `instructions`；工具补 `title` 与 annotations；
  错误统一为 `{"error":{code,message,hint,retryable,details}}`；输出 `_meta.usage`
  给 bytes/tokens 粗估；超内联预算自动省略并给 `artifact_ref`。
- 引用：新增 `w:` 工件与 `o:` oracle 的进程内 LRU 缓存（`TRIT_MCP_CACHE` 默认 32 条，
  `TRIT_MCP_CACHE_BYTES` 默认 64 MiB；单条超限时至少保留一条），文本逐字节比对防碰撞；
  `artifact_ref` / `oracle_ref` 省 token 与重复 parse，失效返回 `unknown_ref`。
- 指标：新增 `wsp_stats`（请求/通知/解析失败/并发峰值、每工具 calls/errors/error_rate、
  p50/mean/max/p95、8 个延迟桶、输出 bytes/tokens、两类缓存命中率、配置）。
- 并发：新增 `serve_concurrent` worker 池（响应可乱序、按 id 配对）；CLI 支持
  `mcp --concurrency N` 与 `TRIT_MCP_CONCURRENCY`；worker 上限 64。读侧改为 `fill_buf`
  有界逐块收集，>32 MiB 的行边读边丢；多工请求队列用有界 `sync_channel`，不会因读快于
  worker 而无限堆积。
- 性能读数见 `docs/research/MCP-PERF.md`：单次评估 5.3–5.7×、引用复用 2.4–2.7×
  （schema 缓存后）、`tools/list` 纯读绝对吞吐 16–18k req/s；`tools/call` 与
  `tools/list` 的 schema 改为 `OnceLock` 缓存，不再每次重建 22 份 schema。
  硬化边界见 `docs/research/MCP-HARDENING.md`。

### Changed（trit-build direct C）

- direct C 第 64 轮：变量槽位 0 的叶子从 `v[0]` 改写为 `*v`，仍由 `n<N?0:` 守卫保证解引用前变量数足够；12 个字节样例各少 2 B（全常量样例不变），新增/更新字节门与三代数 C 对拍。
### Fixed（trit-build：Verilog 真值表逐行标量 → 64 行位并行）

- 现象：同一张 12 变量真值表，`.tri` 链路 0.07s；Verilog 链路 8 输入 / 256 门 4.97s、
  10 输入 / 256 门 45.38s，12 输入按 `3^n × 门数` 外推要 3–4 分钟。
- 根因：`verilog::load` 每行都调一次 `propagate`，于是 `validate + is_acyclic +
  topological_order` 被重跑 `3^n` 次；旧拓扑排序是 O(n²) 串比较；每行还建
  `BTreeMap<String, _>` 与每门 `BTreeSet<String>` origins。
- 改法：`trit-circuit` 新增 `simulate_output` / `simulate_outputs`，一次校验 + 一次
  Kahn 排序，网表编译成下标 + 9 项 LUT，按 64 行一块压 `pos` / `neg` 位平面；
  `verilog::load` 与 `cross_check` 改用位并行表；`topological_order` 改 O(n + e)。
- 读数（2 核 VM）：8/256 4.97s → 0.011s（5 轮中位）；10/256 45.38s → 0.017s；
  12/5,000 门 0.439s、峰值 20 MB；8/256 的 `truth.tritbin` 与改前逐字节相同。
- 边界：仍只覆盖完整 3ⁿ 表且上限 12 变量；`analyze` 的 3ⁿ 枚举与故障注入、
  `--verify-hdl` 的 iverilog 真仿真不在本次范围。详见 `docs/engineering/BUILD-PERF.md` §11。

### Added（reference/：三值算子成绩单）

- 新增 `crates/trit-ops/src/bin/scorecard.rs` 与 `docs/reference/SCORECARD.md`：
  一条命令 `cargo run --release -p trit-ops --bin scorecard` 产出带机器指纹的 Markdown
  读数页——CPU 型号、逻辑核数、参与线程、AVX2、目标三元组、rustc 版本、提交号
  （工作区脏则标 `-dirty`）随页打印，复算不用另查环境。
- 主表是内存墙形状 131072×1024（134 M 权重），三值内核 13× f32 量级；
  小形状 576×576 单列一栏存档，f32 仍领先——不利读数不藏，
  页面自己写明「只挑有利形状的榜没有说服力」。
- 口径：预热轮单独丢弃、逐轮取 ns 中位数、波动用「半 IQR 相对中位数」，
  三处都印在页面上；复算命令只用相对路径。
### Fixed（依赖：serde_json 1.0.154 → 1.0.157，RUSTSEC-2026-0649 / -0650）

- 现象：`security gate (quick, fail-closed)` 判 `findings=5 blocking=3`，两条 HIGH 都落在
  `serde_json 1.0.154`——`RawValue` 从 `Map` 反序列化跳过校验；`Value` 解析可被
  `$serde_json::private::RawValue` 绕过嵌套深度上限打爆栈。
- 改法：`cargo update -p serde_json --precise 1.0.157`（通告写 `patched = [">= 1.0.157"]`）。
  本仓只用它的 JSON 读写面，补丁级升级不动 API。
- 读数：`cargo audit` 剩 `fxhash` / `rustls-pemfile` 两条 unmaintained（MEDIUM）；
  `python tools/security_gate.py --mode quick` → `PASS findings=2 blocking=0`。

### Fixed（`--apply` 隔离副本换短根：Windows 深 `%TEMP%` 下的 `cargo fmt` 假红）

- 现象：`cargo fmt --check` 在深路径报 `os error 206（文件名或扩展名太长）`，同一棵树换到一个
  短路径的检出下跑同样的命令是绿的。
- 根因：隔离副本落在 `%TEMP%`（含长用户名时路径很长），再套
  `quarantine/crates/<crate>/tests/...` 撞上 Windows 260 字符上限——这是**路径红**，不是代码红。
- 改法：`audit_root()`——Windows 默认 `<系统盘>:\trit-audit`（`TRIT_AUDIT_ROOT` 可覆盖，
  建不出来才回落 `%TEMP%`），副本前缀缩成 `su-`；`AUTO-UPDATE §3` 补一条口径。
- 读数：`self_update --self-test` 79→**80**（新增「副本根认 `TRIT_AUDIT_ROOT`」）。

### Changed（等待器：轮询退避 30→60→90，幽灵重跑额度改成「每个 job 一次」）

- 现象：等检查固定 30 秒一轮、最多 60 轮，一条 PR 上要打上百次 `gh`；幽灵 check 的重跑额度是
  「每个 PR 一次」——2026-12-04 #1103 上 Verus 那个 job 第一次就把额度用光，之后反反复复只有它
  pending，等待器只能干等到超时（明明再单点重跑一次就能收）。
- 根因：轮询间隔是常量，轮次越往后越没必要那么密；额度按 PR 计数，而幽灵是 **job 级**的现象——
  一条 PR 上可能先后卡住两个不同 job，或同一个 job 一直卡着（后者不该无限重跑）。
- 改法：`settle_delay` 让第 1/2/3 轮分别等 30/60/90 秒、之后 90 秒封顶，并被**剩余预算**截断
  （总睡眠仍以 `attempts×pause` 封顶 ⇒ `--wait-minutes 30` 不会被退避偷偷拖长）；`ghosts_left=1`
  换成 `ghost_used: set[job_id]`：探到没重跑过的 job 才动手，同一个 job 只给一次，已重跑过的
  明说「已经重跑过一次 ⇒ 不再重跑，继续等它落定」。
- 读数：`gitflow --self-test` 374→**377**（新增 3 条：退避 30/60/90 与预算截断、两个不同 job
  各重跑一次、退避后总睡眠仍等于预算）；变异门 223 条（新增 4 条登记）**全抓住、0 存活**。

### Added（变异门 `--parallel n`：本机四路并行，墙钟 6 分 17 秒 → 2 分 11 秒）

- 现象：门一直是「一条一条跑」——`self_update` 28 条 × 64 秒 ≈ 30 分钟、`gitflow` 282 条 ≈ 25 分钟；
  改一行代码要等半小时才知道绿不绿。CI 早就按矩阵分片，本机却只能手动开四个终端。
- 根因：门是**就地改文件**跑的（单实例锁 + 共享 target + 共享工作树），`--shard` 只切集合，
  没有「开 N 棵检出并行跑完再收口」的那层编排；手册里「各片必须在不同检出里跑」全靠人记。
- 改法：`--parallel n` 按同一套 `crc32(file\0name)` 分片开 n 棵 `git worktree add --detach` 临时检出
  （共享对象库），把本树未提交改动/未跟踪文件铺进去（重命名拆成删旧 + 拷新，已删的在那边也删），
  各片带**自己那把锁**跑 `--shard i/n`，父进程收齐日志后按**全表**逐条对账：缺判决 / 不认识条目 /
  重复判决 / 非杀死 / 任何一片 rc≠0 都判红；红时分片日志留档 `.agent/logs/mutation-parallel-<时间>/`。
  `--parallel` 与 `--shard` 同给 rc2；`--parallel 1` 等于单跑；`MUTATION_PARALLEL_TIMEOUT_SECS`
  （默认 3600）是整体墙钟上限，超时按片杀整棵进程树。
- 读数：`--self-test` 122→**155**（新增 13 条：4 片覆盖/不重叠/条数合计、overlay 的删/重命名/引号、
  `--parallel` 解析与两条拒绝、缺判决与存活不进 caught）；`--pkg scripts/mutation_check.py` 45 条
  **全抓住、0 存活**：单跑 **376.9 秒**，`--parallel 4` **131 秒**（2.9×，四片 12/10/13/10）。
- 边界：临时检出共享对象库但不共享 `target/`，cargo 类目标每片首次编译要各付一次；
  **CI 不用它**（CI 是矩阵分片 + 聚合 job，判决口径相同）。

### Chore（`test_surface` 台账按生成器重写：格式归一 + `crate/trit-data` 104→109）

- 现象：仓里的台账是 1 空格缩进，生成器写 2 空格 ⇒ 每跑一次 `--update` 都把 165 行整份重写（真变化
  只有 1 条）——`--refresh-ledgers` 一旦常开，每次落地都会留一团看不出所以然的脏 diff。顺带
  `crate/trit-data` 落后 5 条（104 vs 实测 109）。
- 根因：台账被手改过格式（或来自更老的生成器）；棘轮门只比数字不比格式，这层不一致一直没红。
- 改法：按 `python scripts/test_surface.py --update` 的输出整份重写（2 空格、键序不变），数值差异只有
  `crate/trit-data` 109。
- 读数：再跑一次 `--update` 零 diff（幂等）；`python scripts/test_surface.py` 绿（165 单元 / 4245 条）。

### Changed（`--deps-report` 从「默认关」改成「默认开」：真仓量过 72 条 / 9.2 秒 / 零写入）

- 现象：`--deps-report` 落地时是默认关——文档里「更新前先看见会升哪些依赖」这件事只在零依赖夹具上
  发生过，真仓从没出过一次读数。
- 根因：默认关是「没量过真仓」的保守值，跟 L206 那半边同一个口径：能力默认关 ⇒ 等于没实现。
- 改法：默认开，新增 `--no-deps-report` 关；两个旗标同时给 ⇒ 用法错（rc2）；`--offline` / 没有
  `Cargo.lock` 照旧明说跳过；提示语改成「本次不跑 cargo update --dry-run」，免得和「依赖报告」那行
  混在一起（自测按子串判，混了就把「关掉」判成「开着」）。
- 读数：真仓 `origin/main` 上 **72 条待升**、`cargo update --dry-run` **9.2 秒**、跑前跑后
  `git status` 逐字节一致；`self_update --self-test` 77→**79**（新增「--no-deps-report 关掉」「两旗标
  同给用法错」「不带旗标也默认出报告」三条）。固化仍是 C103（跑 self-test）。

### Fixed（等待器把无界的 `gh pr checks --watch` 当闸门：幽灵 check 一来就挂死 16-18 分钟，后面的探查压根轮不到）

- 现象：`gitflow publish`（A459，PR #1098）从 push 到落地 28m37s，其中约 16-18 分钟全卡在一格
  `flake ledger (self-test)`——CI run 18:05:49Z 已 `completed`、那一格 job 早在 01:55:35 就是
  `conclusion=success`，check 行却一直 pending；仓里明明有「幽灵 check 只重跑那一个 job」，那一轮
  `run_attempt` 始终是 1，一次都没开火。人工 `POST actions/jobs/144472952969/rerun` 花 8 秒，
  2 分钟后它自己合上。
- 根因：两层。① `watch_and_merge` 先跑 `gh pr checks --watch` 并把它当闸门，而这条子命令自己没有
  任何截止（`--help` 只有 `--interval` / `--fail-fast`），`gh()` 包装（`scripts/gitflow.py:73`）
  也不带 `timeout=` ⇒ 一行永远 pending 的 check 把它挂死，后面的轮次循环与幽灵探查
  （`waited > GHOST_PROBE_AFTER`）控制流根本走不到——「探查没开火」不是判据写坏了，是没轮到它。
  ② 自测对这个形状天生盲：假 gh 在 `pr checks --watch` 上直接短接返回，「阻塞」只存在于真 gh。
- 改法：watch 从闸门降回「省轮询的快速通道」——`gh()` 加 `timeout=`，`--watch` 只给
  `WATCH_INLINE_WAIT`（90 秒），`TimeoutExpired` 折成 `WATCH_UNSETTLED_RC`（不等于红也不等于绿，
  交回轮次循环）；探查时机从墙上轮数改成 run 自己的读数（第 1 轮先问
  `run view --json status,conclusion`，之后每 `GHOST_PROBE_EVERY` 轮一次），run 没 completed ⇒
  真在跑或被容量挤着，不动它，run completed 才读那一格 job 的结论；`cancelled` / `timed_out` /
  `action_required` 单独一格「被中断」，不再写成代码红（那是运维/容量，不是判红）。夹具改成能回
  `rc=124` 并断言每次 watch 都带了截止时间；每轮读数逐行追加进 `.agent/logs/`，管道吞掉 stdout 与
  退出码，文件不会（L209 的收尾）。
- 读数：`python scripts/gitflow.py --self-test` 365→374、`python scripts/merge_gate.py --self-test`
  91→102；变异登记 gitflow 209→219、merge_gate 57→63 ⇒ 门复跑 282 条：**断言 280 / 崩溃 2 /
  存活 0**（两条崩溃杀是既有的「工作区改动说成分叉」「没编号的 PR 也进索引」，本轮 16 条新锚点
  全部被断言抓住）；台账 L213、登记 C106。

### Fixed（`publish --dry-run` 列的不是要执行的那串：分支名空着，在 main 上也照样列）

- 现象：不带 `--branch` 跑 `gitflow publish --dry-run`，打出来的是 `git push origin HEAD:`、
  `gh pr checks  --repo bfxh/trit`、`gh pr merge  --squash`——分支名那一格是空的；当前站在 main 上时它照样把
  这一整套列成计划，而真跑第一刀就会被拒。dry-run 的承诺是「这就是将要执行的东西」，它列的却是另一套。
- 根因：同一个序列写了两遍。`plan()` 只读 `args["branch"]`，`publish()` 真执行时按 `no_merge` 现拼那三条 gh 行，
  而分支解析（`rev-parse --abbrev-ref HEAD`）排在 dry-run 出口之后 ⇒ 打印用的还是解析前的空串。自测对 `plan()`
  只断言第 0/1 条命令，尾部三条 gh 行没人对，所以 356 条全绿照不出来。
- 改法：分支解析抬成 `resolve_branch(args, current)`（`--branch` 优先 → 否则当前分支 → 在 main/master 上返回空串），
  空串在 `publish()` 开工处直接拒，话是「当前在主干上，必须给 --branch（不做直接在 main 上提交）」；`plan()`
  改成 dry-run、自测、真执行共用的唯一一份序列，dry-run 打出的每个分支名都已代入。
- 读数：`python scripts/gitflow.py --self-test` 356→365（`plan` 里 DELETE 目标与前四条逐字对得上 / 空索引不排
  commit / 已有 open PR 不排 create / `resolve_branch` 三格 / 不带 `--branch` 的 dry-run 念得出 HEAD 分支 /
  在 main 上的 dry-run 也返回 1）；`scripts/mutants/scripts__gitflow.py.json` 204→209 ⇒ 门复跑 **209 抓 / 0 存活**。
  实况 dry-run 现在输出「dry-run：将执行（分支 fix/plan-branch-a460）」再跟七条带分支名的命令。
- 追加条目时踩到一条：PREFLIGHT 报「`gitflow: 退回 git add -A` 锚点出现 0 次」——本次改写把 `*files` 换成
  `*args["files"]`，A457 登记的那条锚点跟着源行搬了家。按 L212 就地更新 `old`（名字与 `new` 都不动），不删条目；
  同一行的「plan 不排显式 add」因此不重复登记。顺手把全仓登记扫了一遍：2007 条锚点，出现次数不是 1 的 0 条。

### Changed（撤回一条把转述当实测写进去的结论）

- 现象：上一条 §2.3 的"顺带查出"里写了「sparse 范围外改动在全量 checkout 时会被静默覆盖」。发完 PR 自己回读 `trit-vcs` 的 `worktree.rs` 才发现这条不成立。
- 根因：那句来自勘查汇报对 `worktree.rs`:253 与 288-289 的转述，但汇报本身没读完那两行的上下文——`status_scoped` 的脏检查与写回共用同一个 `prefix`；`prefix=None` 时 `in_scope` 恒真（`:113-119`），带 prefix 时范围外走 `stats.skipped` 分支被跳过（`:286-290`）。两条路上范围外文件都不被覆盖，所以"静默覆盖"这个结论在代码里找不到支撑。
- 改法：撤掉那条，换成同一趟里**真**发现的不对称——`central::pull` 只在 `prefix=None` 才过 HEAD 快进与 staged 脏两道门（`central.rs`:187-215），带 prefix 的稀疏 pull 两道都不过；它写下的 `SparseIndex`（`central.rs`:257）在 `worktree.rs` 里没有任何读取点（grep 零命中）。结论从"别拿范围外的改动当证据"升级到"稀疏 pull 报成功 ≠ HEAD 与暂存态没被越过"，对接契约里那条 `pull --update-ref` 必须自带这两道门。
- 同趟另修两处：`central.rs`:497 那条测试说明改成实际断言的内容（重复 pull 幂等：不该再传内容、已一致就不重写）；§0 的 `源码` 口径加了一句"转述不算实测"。
- 教训落点：`VCS-BRANCH-ISSUES.md` §0 现在明写"标 `源码` 的每条都要作者自己打开那一行看过——转述（包括勘查 subagent 的汇报）不算实测，A459 就是为一句转述付的代价"。

### Changed（`trit-vcs` 那五格"待查"改成实测：两条旧结论当场作废）

- 现象：`docs/engineering/VCS-BRANCH-ISSUES.md` §2 挂着五格"待查"，而 `docs/engineering/AUTO-UPDATE.md` §3.1
  与 `docs/research/DEEP-RISK-MAP.md` 已经在拿它们做设计决策——按"中央仓是另一个目录、无鉴权、没有仲裁、
  ref 写入要补 CAS"排了一条整改项。
- 根因：`trit-vcs` 拆库之后主库只读自己的账本，没人去对面读过源码；那几句停在 A344 时代，之后那边加了
  网络、锁与快进门，主库的清单没跟着动。写"待查"是诚实的，但引用它的地方已经把它当成"确认没有"在用。
- 改法：浅克隆 `bfxh/trit-vcs` 到 `32cda1b9`，五格逐条给出处（§2.1 ref 更新、§2.2 分叉与 merge、§2.3 稀疏
  未物化、§3.1 分支删除/重命名与哈希链、§3.2 鉴权与授权）。**两条旧结论作废**：① CAS 不是缺口——同一中央
  目录的 ref 写被状态锁串行化，`publish` 层非快进一律拒（HTTP 409），网络路径连 force 参数都不接受；
  ② "无鉴权"不成立——Bearer token、常量时间比较、没配不启动，token→actor 还会写进事件。真正缺的是
  **分支维度的授权**（任何合法 token 可写任何分支，`grep -i protect src` 零命中）和**原因码**（"落后"与
  "分叉"都归成同一个 `NonFastForward`）。顺带查出三处：稀疏 pull 只在 `prefix=None` 才过 HEAD/脏两道门
  （这一条上一版写成"全量 checkout 静默覆盖范围外"，按 A459 撤回）、
  事务回滚静默删掉本次新建的 ref 文件、`ref_missing` / `ref_mismatch` 两条对账路径零测试。
  引用格式：外部仓的行号写在反引号**外面**（`repo.rs`:272-303），否则 `scripts/doc_pointers.py` 会把它当本仓
  指针判"指不到"。
- 读数：跟着改小节号引用的三篇 —— `docs/engineering/AUTO-UPDATE.md`（§3 前提、§3.1 四条口径 + 收尾段）、
  `docs/research/DEEP-RISK-MAP.md`（第 1 行整改项、第 5 步）、`docs/engineering/GIT-LOW-CONFLICT.md`（末段）；
  `docs/engineering/VCS-BRANCH-ISSUES.md` 原 §3 验收面顺移到 §5、复算口径新增 §6。代码零改动。

### Added（`publish` 认得「已经提交过」：没东西可提交不再当致命错误）

- 现象：在已经把改动提交过的分支上跑 `gitflow publish`（`git reset --soft` 之后重来，或提交后又补了文件再跑），
  它走到 `git commit` 拿到「无文件要提交，干净的工作区」就整条停下 —— 后面的推送、开 PR、等 CI、合并一个都没发生，
  远端什么也没收到，得人手工补一次 `git push`。
- 根因：步骤循环把「任何非零退出码」当成失败，而 commit 在没东西可提交时就是返回 1。这格是状态不是错误。
  判据也不能落在 commit 的输出文字上：中文 Windows 上是「无文件要提交，干净的工作区」，英文机器上是
  "nothing to commit, working tree clean"，按字符串判两边必错一边。
- 改法：先按点名的文件 `git add`，再用 `git diff --cached --quiet` 的**退出码**问索引，`index_verdict` 把
  三格各翻译成一句读数（0=空 / 1=有东西 / 其它=读不出来）；空 ⇒ 执行序列里不排 commit，直接把已有提交推上去
  并开 PR；读不出来 ⇒ 拒绝并带上 rc，不猜。要执行的序列收进纯函数 `publish_steps`（`git add` 不在里面，
  因为探测前已经跑过），dry-run 也说明这格口径。
- 读数：`python scripts/gitflow.py --self-test` 342→356；`scripts/mutants/scripts__gitflow.py.json` 197→204。
  真实 git 上先把退出码的形状量了一遍（临时仓）：索引 == HEAD ⇒ 0；已 add 的改动与全新文件 add 之后 ⇒ 1；
  坏目录 ⇒ 128。第 2 格决定了顺序——只看 `git diff HEAD` 会漏掉未跟踪的新文件，所以先 `git add` 再问 `--cached`。

### Added（门自己说跑到哪儿：被打断的变异门不再冒充「跑完」）

- 现象：把 `mutation_check.py` 放后台再接 `| tail`，报 exit 0 的时候门其实还在跑，工作树停在一个未还原的
  变异体上；而门从不报「跑到第几条」，收尾也不说「工作树复原没有」。
- 根因：完成状态只挂在「进程还活着」这一件事上——锁目录里只有 pid，没有进度；而逐文件的按字节恢复只在正常
  收尾的路上，它又只保证自己那一个文件，测试把邻居文件写脏时没人看。
- 改法：进度写进锁目录（`N/总数 <变异名>`，走同一套原子替换，随锁一起收掉），接管陈旧锁时把这一格念出来——
  一条没开始 / 打断在中途 / 跑完却没回收锁 / 读数不认识，四种话术各说各的。收尾自证：开工时记下每个待改文件的
  原样，跑完逐文件比回去，不一致就点名并判红（比的是开工读数而不是 HEAD，带着未提交改动跑门是正常用法）。
- 读数：`python scripts/mutation_check.py --self-test` 122→143；被打断的那一轮自己不判脏（它没跑到收尾），
  判脏的是下一轮接管陈旧锁时念出的那句进度。本机实测：杀掉一轮门之后进度停在
  `5/42 gate: python 裸 traceback 不再算崩溃`，`--self-test` 当场 142/143 点名 `classify` 少了一格 ——
  这两句话合起来才是"门被打断"的可读形状。

### Added（等待器认得出「幽灵 check」：job 早判完了，check 却永远挂 pending）

- 现象：`gitflow merge 1069` 一路 wait 到超时也说不出原因。CI 是 33 pass / 1 pending，那条 pending
  躺了 3 小时 10 分，`mergeStateStatus` 一直 BLOCKED；而它自己的 run 早已 `completed/success`、job 也带着
  `conclusion=success` 和 `completedAt`（`gh run view` 与 `gh api …/commits/<sha>/check-runs` 对不上账）。
- 根因：bucket 口径只看 check run 那一格，GitHub 少写了一格它就是瞎的 —— 既不红也不绿，等待器把
  「已经判完」当成「还在跑」，再多等多久都不会自己变绿；超时那句「一直没走到能合的那一格」把
  「服务端漏写状态」说成了「我们的门没跑完」。
- 改法：等满 3 轮（`GHOST_PROBE_AFTER`）后按 pending 行自己的 link 查 `actions/jobs/<id>` 的读数，四格分开
  （`merge_gate.ghost_verdict`）：`conclusion=success` 才算幽灵，且要那条 run 的 `headSha` 等于当前 head、
  job 读数里的 run 与 link 自洽，才发**单 job** 的 `actions/jobs/<id>/rerun`（每个 PR 一次额度；整轮
  `gh run rerun` 要为一条卡死的检查白跑三平台）；出的是 `failure` 那类结论 ⇒ 只点名不动手，因为重跑
  等于把真红推迟一轮再冒充抖动。超时诊断也扫一遍并把那条命令打出来。见 `scripts/gitflow.py` 的
  `ghost_candidates` / `rerun_ghost_jobs`。
- 读数：gitflow 自测 333→342、merge_gate 自测 78→91；变异登记 gitflow 187→197、merge_gate 52→57，
  门复跑 15 条全抓住、0 存活。其中两条钉住写操作本身：编号不自洽时 POST 一次都不许发、
  当前 head 读不到时也不许发。见 `docs/ERRORS.md` L208（A455）。
### Added（`self_update --apply` 落地后能把棘轮台账顺手收紧，也能只报依赖会升什么）

- 现象：更新机制的两半一直是人手补的——`module_budget.py --update` / `test_surface.py --update`
  要人想起来才跑（漏了就变成下一个人的 PR 红），想知道这次会升哪些依赖只能直接 `cargo update`，
  而它当场改锁：工作区一脏，下一次 `--check` 的零写入自证与脏树守卫就双双判红。
- 根因：`--apply` 的收尾只做到「落地 + `cargo fetch --locked`」，台账与依赖升级这两个动作在
  命令边界上被当成发布决定，其实它们各自有只读或可回滚的形态。
- 改法：两条默认关的旗标。`--refresh-ledgers` 在快进落地后跑两个门的 `--update`；任一 rc≠0 时
  先按路径收走**本命令自己写的**基线（跟踪过的 `checkout` 恢复、未跟踪的删——`git checkout -- `
  对未跟踪路径是空操作，不区分就会把半套基线留给脏守卫，等于更新落地了却滚不回去）再默认回滚；
  `--keep-on-red` 则不收不滚、连现场一起留。成功也只报告不提交。`--deps-report` 跑
  `cargo update --dry-run`，只点名条目不改锁，离线/无锁/cargo 起不来都记成「这轮没有读数」而不判红。
  另外把与 `trit-vcs` 的 ref 对接契约写进 AUTO-UPDATE.md §3.1（更新=快进 ref、分叉=显式拒绝、
  并发靠 compare-and-swap、判定者仍在主库），仍是设计、未实现。
- 读数：`python scripts/self_update.py --self-test` 62 → 77；变异登记 13 → 26 条（见下轮门结果）；
  `docs/engineering/AUTO-UPDATE.md` §2 表格加 5b/5c 两行、§5 补实测、§6 未证栏改口。

### Fixed（head 分支删不掉时一律赖 fork，其实 GitHub 合入时早删了）

- 现象：#1085 落地后收尾打印「head 分支 `fix/keep-stack-base` 没删掉（rc=1）……fork PR 的分支在别人仓里，
  删不了是正常」，但 `git ls-remote --heads origin` 里这条 ref 已经没有了，也没有 open PR 拿它当 base
  ⇒ 按这句话去查 fork 与 token 权限，纯属白跑一趟。
- 根因：`delete_head_branch`（`scripts/gitflow_parts/04_watch_lock.py:391`）只读 DELETE 的退出码就编原因，从不问「远端现在还有
  没有这条 ref」。GitHub 合入时可以顺手删源分支，第二次 DELETE 报的是「找不到要删的东西」，跟「轮不到我们删」
  被并成同一句话——同一个出口在 #1066 那轮也这么说过一次，那条分支同样不在远端了。
- 改法：报错后补一次只读确认 `head_branch_already_gone`（`scripts/gitflow_parts/04_watch_lock.py:382`）：`gh api
  repos/<repo>/git/refs/heads/<branch>` 非 0 且输出里带 404，才说「不用管，没东西可删」；查得到（分支真还在）
  或者这次确认自己失败（gh 抖动、报错不是 404）⇒ 照旧报「没删掉」，不把没核实的事说成已经删过。
- 读数：gitflow 自测 330→333；变异登记 184→187。三条新判据分别钉住「只有 404 才改口」「分支还在不许改口」
  「确认本身失败不许当成已删」。见 `docs/ERRORS.md` L205（A451）。
### Fixed（追加型台账每次同步主干都在尾部撞冲突：驱动改成按祖先做整条目三方并）

- 现象：`scripts/mutants/*.json`、`.agent/checks/registry.json` 每轮同步主干都撞冲突——两条 PR 各自追加了不同条目，
  git 只给三段标记，`scripts/merge_json_union.py` 报「不认识的 JSON 形状」留给冲突（#1081/#1085 这轮 5 个冲突文件里 2 个是它俩）。
- 根因：`merge=json-union` 驱动只覆盖三本单调棘轮（max/min）。追加型清单会删条目也会改条目，把 max/min 那套搬上去
  会把对面删掉的条目复活，还会把两边改成不同的同一条目当成「都保留」。
- 改法：驱动用 git 传来的共同祖先 `%O` 做整条目三方判定——mutants 按 `name`、`checks` 按 `id`；一边没动取另一边，
  两边动成一样取那个值，判不清（一边删一边改、同名各自新增不同、key 重复、顶层两边同改）一律退出 1 留给 git。
  `covers` 只在两边都只是追加时按行号数值取并集。接线在 `.gitattributes`，装过旧驱动的检出重跑
  `python scripts/hooks.py install` 刷新副本。见 `docs/ERRORS.md` L204。
- 读数：`python scripts/merge_json_union.py --self-test` 12→56（含 9 个形状各起一个临时 git 仓的真接线用例）；
  变异登记 6→21 ⇒ 门复跑 21 条全抓住、0 存活。拿仓里真实的 `registry.json` 造了一次双分支冲突合并做 dogfood：
  `git merge` rc=0、102 条检查各留一份、`C001` 的 covers 并成 `['L56', 'L902', 'L903']`（按行号数值）。
- 顺手修自己写出来的坑：`_merge_row` 原先遍历 `set(base_row) | set(ours_row) | set(theirs_row)`，键顺序跟着
  `PYTHONHASHSEED` 漂，同一对分支两次同步会写出两份只差键序的 diff。改成按 祖先 → 我们新增 → 他们新增 的顺序
  遍历，并钉住实测会漂的种子 2/5/10/11 做跨进程复跑比对（自测里真起子进程跑驱动，比对字节）。

### Fixed（squash 合并收尾无脑删 head 分支，把叠栈的下层 PR 删成孤儿）

- 现象：盘 stack 时发现 `origin/fix/protection-switch-audit`、`origin/fix/merge-time-protection-recheck` 两个 ref
  早就不在了，而 #1074/#1077 还挂着 open。`switch_audit`、合并前复读这些函数在 `origin/main` 里一条都搜不到
  ⇒ 活只剩本地 worktree，PR 在 GitHub 上既合不动也没有分支可推；#1079/#1080 的 base 指的正是这两条已消失的分支。
- 根因：合并收尾的 `delete_head_branch` 只问「删得掉吗」，不问「这条分支还有没有别的 open PR 拿它当 base」。
  GitHub 不会把叠在上面的 PR 自动改指主干（`orphaned_bases` 对这条早有记载），而叠栈是这个仓主要的推进方式
  ⇒ 每合一层就把下一层的落脚点删一次。退回路径 `gh pr merge --squash --delete-branch` 是第二个同样的无脑删出口。
- 改法：删之前先看谁在用它当 base。`open_base_index(repo)` 复用 `open_pr_list`（多读一个 `baseRefName`）给出
  `{base 分支: [PR 号]}`：有人用 ⇒ 不删，点名是哪几条，并说清等它们都合完再走 `gitflow branch prune --apply`；
  gh 失败或输出不是数组 ⇒ **也不删**（读不到 ≠ 没人在用，赌错的代价是下层 PR 变死档）；确认没人用才发 DELETE。
  同时把退回路径的 `--delete-branch` 摘掉，删分支统一收进这一个带保护的出口。
- 读数：gitflow 自测 316→325；变异登记 171→180 ⇒ 门复跑 180 条全抓住（断言 179、崩溃 1）、0 存活。写的时候撞到自己立的规矩：新加的
  `if not isinstance(rows, list)` 与 `open_pr_list` 里那句逐字相同，把老锚点「返回对象而不是数组」撞成 2 次，
  preflight 直接拒跑 ⇒ 判据不抄第二遍，改成复用同一个读数出口。见 `docs/ERRORS.md` L203。

### Fixed（跑合并的那份 gitflow.py 自己可能是 17 个 commit 前的：门升级了，合并不知道）

- 现象：队列脚本 `cd` 在 `trit` 那个 worktree 上跑 `gitflow merge`，而那个分支落后 main 17 个 commit。这两天
  加固的判据——绑 SHA 的服务端合并、合并前复读保护——在那份副本里根本不存在，走的还是 `gh pr merge` 那条旧路径：
  拿着 GitHub 滞后的 mergeable 缓存判「the base branch policy prohibits the merge」，然后空睡满一个窗口。
  同期 #1073 从新副本跑，一样报 BLOCKED，却当场 squash 合进 main。两件事的输出格式看不出任何区别。
- 改法：`gitflow merge` 开工先报一行「门版本」。比的是 blob 而不是 commit：工作区里改了没提交的门正是当下
  在用的门。与 `origin/main` 那份逐字相同 ⇒ 说一句相同；不同 ⇒ 再用 `git rev-list --count` 的两个方向分说
  "比 main 旧 N 个 commit / 比 main 新 N 个 / 与 main 分叉 / 同一 commit 但工作区改过"，其中 old 与 diverged
  额外点名"这份的门不含绑 SHA 合并、合并前复读保护、主干单飞，先把 worktree 跟上 main"。只说话不拦路——
  这是读数不是新门，拦下来会把合法的叠栈调试全堵死；blob 读不到就说读不到，不猜它和 main 一致。
- 读数：gitflow 自测 308→316（8 条：一致 / 旧 / 新 / 分叉 / 工作区改动 / main 读不到 / 手上这份读不到 /
  旧也照样返回状态不拦路）；变异登记 163→171 ⇒ 门复跑 171 抓 / 0 存活。live 三个 worktree 的读数各不相同：`trit` 报
  old（落后 17）、叠栈分支报 diverged（本地多 6 少 3），而 `trit-fix-merge-timeout-diagnosis` 那份连这个函数
  都没有——AttributeError 本身就是这条读数的动机。见 `docs/ERRORS.md` L201。
  都没有——AttributeError 本身就是这条读数的动机。见 `docs/ERRORS.md` L202。

### Fixed（锁路径只认 Windows 的 pathlib：Linux 上盘符路径被当相对路径，锁拼进怪目录）

- 现象：#1080 合并后 CI 双红（gitflow 自测 310/312），两条都指 `merge_lock_dir`：Linux 上拿到
  `‹盘符›:/x/trit/‹盘符›:/x/trit/.git/trit-merge.lock`；Windows 本地全绿，本地自测与门都没拦住。
- 根因：`if not common.is_absolute():` 只认本机 pathlib 的口径。`‹盘符›:/x/trit/.git`（盘符形态的示例路径）在 Windows 是绝对路径，
  在 POSIX 的 pathlib 眼里是相对路径 ⇒ 拼回仓库根拼了两遍；`raw=""` 的回退分支 `base / ".git"` 也被同一句
  再拼一遍（Windows 上碰巧不触发）。锁落错目录 ⇒ 多 worktree 共用一把锁的保证在 Linux 上静默失效。
- 改法：口径加宽成 POSIX 与 Windows 两种绝对路径都算数；`raw` 为空（回退分支）不进这句。自测补一条 POSIX
  模拟（把 `pathlib.Path` 换成只认 `/` 开头的替身）钉住盘符口径，Windows 本地的门才能杀掉这条变异。
- 读数：gitflow 自测 312→313；变异登记 166→167 ⇒ 门复跑 167 条全抓住、0 存活。见 `docs/ERRORS.md` L201。

### Fixed（三条 `gitflow merge` 并行追主干：检查全绿也长期 BLOCKED，工具不知道自己是不是唯一在动主干的人）

- 现象：#1068/#1073 同一时间各有一个 merge 进程在等，`mergeStateStatus` 长期 `BLOCKED`——22 条必需检查全绿
  也合不上。每轮自动同步把 main 合进分支就打一刀，主干随即又被别人推着动，上一轮证据当场作废。排成串行队列
  （`/f/tmp/queue6.sh`）以后才看清：工具本身没有互斥，"一次只跑一个 merge"只是脚本外的约定，而约定自己还漏了
  ——`pgrep -f "gitflow.py merge"` 在 Git Bash 里看不见 bash 之外启动的 python 进程，队列因此又叠了一个并发
  合并上去。
- 改法：真要动主干前先抢「主干单飞锁」。锁目录取 `git rev-parse --git-common-dir`（同一仓库的多个 worktree
  共用一把才算单飞；实测三个 worktree 解析到同一个 `trit/.git/trit-merge.lock`），锁里写 pid 与目标分支；
  判据放在 `merge_gate.merge_lock_verdict`，出 take / wait / forced 三格——锁不在、或持有者进程确实不在了 ⇒
  接管并明说"接管陈旧锁"；**pid 读不到一律当它还活着**（不猜死，交人工删锁）；`TRIT_MERGE_ALLOW_CONCURRENT=1`
  才并行。等锁期间不动主干、不占同步额度；超时诊断多一个读数「等主干单飞锁 N 轮」，并点名"并发合并本身就是
  活锁成因，把它们排开比抬额度有用"。锁龄故意不判：判"挂了一小时"要在等待里读墙上时钟，自测装的假时钟没有
  `time()` 读数（第一版就是这么炸的）——活着就该等、死了就该接管，不需要第三个数。
- 读数：gitflow 自测 295→308（锁三格 / 死锁接管 / 读不到 pid / 并行口令不删别人的锁 / hold-read 往返 / release
  / `merge_lock_dir` 的四种 common-dir 解析 / `_pid_alive` 真值表 / POSIX 口径下不探非正 pid）；merge_gate 自测
  72→79；变异登记 gitflow 152→163、merge_gate 45→52 ⇒ merge_gate 复跑 **52 抓 / 0 存活**，gitflow 首轮
  **162 抓 / 1 存活**——活下来的那条是 `pid <= 0` 那道守卫：Windows 上 `OpenProcess` 对 0/负数本来就失败，
  断言分不出改与不改；补一条把 `os.name` 换成 posix 口径、断言"非正 pid 压根不许走到 `os.kill`"的夹具后复跑 **163 抓 / 0 存活**。另外两条反证：`_pid_alive(刚 wait 掉的子进程 pid)` 在 Windows 上仍返回 True（句柄未回收）⇒ 判死改用
  不可能存在的 pid `2**31-1`；合并块整体加了一层缩进 ⇒ 3 条老锚点搬家重定位、1 条被新代码的同名行撞成两处
  （局部变量改名 `text`），登记条目一条没删。见 `docs/ERRORS.md` L200。


### Fixed（合并超时只留一句"约 40 分钟"：等轮数、试合次数、head 动几刀、同步用几次全丢了）

- 现象：`gitflow merge` 跑满等待窗口后打的是 `合并超时（约 40 分钟）` 加最后一句 `reason`。叠栈 PR
  上连撞两次（#1071/#1073）时分不清是"检查没绿"、"服务端拒了"还是"主干一直在动"，而这四件事循环里
  都读过、只是没往汇总里带。`--auto-sync` 把 2 次额度刷光后落到同一条路径时，回执也一样——看的人
  只剩"再抬额度再跑一次"这一条直觉，而那正是把活锁养深的做法。
- 改法：超时出口改成带读数的诊断。一行汇总四个计数（等检查 N 轮 / 真试过合并 M 次 / head 被主干带着
  动了 K 刀 / 自动同步用掉 S 次），再复述最后一轮 `green_audit(rows, required)` 点名的必需检查（哪条没
  跑、哪条不在清单里），最后把服务端最后一次拒的原话贴出来。补救话术按读数分叉：head 动过 ⇒ 等主干
  安静再跑一次或由人来合；必需检查压根没跑 ⇒ 去 `ci.yml` 与台账对账。并写死一句"别抬同步额度"——
  多刷的 merge commit 只会让主干动得更快。计数落在 `watch_and_merge` 的 `waited`/`tried`/`head_moves`/
  `syncs_used`/`last_refuse` 上，不改任何判定：判绿判红的口径与从前逐字相同。
- 读数：gitflow 自测 291→295（4 条新夹具分别钉住四个计数与必需检查点名）；变异登记 147→152，2 条老
  锚点因插入行搬家重定位（条目一条没删）；首轮复跑 151 抓 / 1 存活——活下来的那条是"超时不转述服务端
  最后一次拒的原话"，因为断言只查那句话在不在输出里，而中途的"合并暂时失败"里也有它；改成断言带标签的
  整句后复跑 152 抓 / 0 存活。merge_gate 未改（72/72、45 抓 / 0 存活沿用）。见
  `docs/ERRORS.md` L199。

### Fixed（base 分支没了保护规则只换来一句"读不到"：服务端那半边被 404 静默撤掉）

- 现象：`server_evidence` 对保护规则只分一个岔——GET 拿到 JSON 就审，拿不到就当"读不到"发一条注意。
  GitHub 对"这条分支一条规则都没有"和"这个 token 没权限看"返回同一个 404，于是撤掉 main 的保护等于
  把服务端这半条链关掉，而输出里只剩一句"这轮没验服务端拦不拦"。A443 的合并前复读走同一条路径，
  复读也只是把同一句注意再说一遍。
- 改法：`protection_evidence` 改成三态读数（`read` / `unprotected` / `unreadable`）并带 `is_trunk`——
  404 之后再读 `GET /branches/{ref}` 的 `protected`，只有读到 `False` 才判"没保护"，是不是主干再问一次
  `GET /repos/{repo}`。`protection_problems` 据此分三种话：主干 + 没保护 ⇒ 判红并点名
  `branch protect --apply`；叠栈的中间分支 + 没保护 ⇒ 说清"服务端这轮不拦，红线全靠本地门"；读不到 ⇒ 只说不拦。
  修法命令也补成真能修：`branch protect --apply` 遇到没保护的分支真去 PUT 新建（`create=True`，
  没有现值可沿用 ⇒ 按 `SAFE_SWITCHES` 判据表写并逐值回读核对），从前是打印一句提示然后返回 0。
  顺带把"读不到不替你猜"推进写入侧与显示侧：`enforce_admins` 读不到时写判据表的安全值，
  `required_signatures` 读不到又没点名 ⇒ `unreadable_carried` 拒写（要 `--force` 才按默认写下去），
  状态表用 `switch_reading` 印"开/关/读不到"，`tag_enforce` 不再对裸 bool 的 payload 抛异常。
- 读数：gitflow 自测 271→291、merge_gate 自测 67→72；变异登记 gitflow 140→147、merge_gate 41→45 ⇒
  复跑 147 抓 / 0 存活、45 抓 / 0 存活（9 条老锚点因源行搬家重定位，条目一条没删）。live 双向：
  `bfxh/trit:main` 仍是 拦 0 / 注意 1，叠栈 base 报"没有保护规则"而不是"读不到"。见 `docs/ERRORS.md` L198。

### Fixed（合并等待器拿 40 分钟前的服务端读数放行：保护在等 CI 期间被改就看不见）

- 现象：`watch_and_merge` 的服务端证据由 `server_read` 缓存，一次命令只读一遍——注释写的是
  "保护不会在等 CI 的半小时里自己变"。等待器一跑就是 30-40 分钟，其间有人撤掉 `required_status_checks`
  或翻掉保护开关，合并照旧放行。A440/A442 之后服务端事实已经是判据的一部分，这个假设就漏了。
- 改法：真要合并的那一刻复读一次 `protection_evidence` + `protection_problems`（只复读保护这一份，
  tag 那半边要打好几次 gh，不重跑）。抓到就打印"等 CI 期间改了保护规则"、把 `server_read` 复位让下一轮重审，
  不在旧缓存上继续判。`--allow-protection-gap` 那条路径不复读——已经声明"知道服务端没拦仍然合"，再复读只是自我矛盾。
- 读数：gitflow 自测 270→271（钉住保护一共被读 3 次，且重审那遍真重读了服务端）；变异登记 137→140 ⇒ 复跑 140 抓 / 0 存活；
  live 合并路径每条只多一次 `gh api .../protection`（<1 秒）。见 `docs/ERRORS.md` L197。
### Fixed（`branch protect --apply` 是保护开关缺口的修法，却把坏值原样送回服务端）

- 现象：L195 那道门报得出 `allow_force_pushes` / `allow_deletions` / `enforce_admins` 翻了脸，
  但它给的修法命令 PUT 时这三个值一律沿用服务端现值 ⇒ 报而不修，一次翻转就能永久留在 main 上。
- 改法：安全值表收成一份（`merge_gate.SAFE_SWITCHES`，由判据表 `SWITCH_BLOCK` 推出，判据与修法同源）；
  `build_protection_body` 只在"读到的是坏值"时写成安全值——读不到的不动，happy path 的 PUT payload 与从前逐字相同；
  写了就回读整份 protection 核对（PUT 200 不等于生效），不一致判红并给回滚点；`--apply --dry-run` 与现状态报告都点名。
  例外走 `--keep-server-switches`。
- 为什么默认改而不是默认不动：这条命令的全部意义是"把服务端该有的样子写上去"。沿用现值等于把
  一次 `gh api -X PATCH` 的破坏当成既成事实，每一轮合并都得重报同一个缺口。
- 读数：gitflow 自测 262→270、merge_gate 自测 64→67（安全值表与翻脸清单落在 `merge_gate.py`，
  纯判据不进已 3600 行的 gitflow 单文件）；变异登记 133→137 / 34→41 ⇒ 复跑 137 抓 / 0 存活、41 抓 / 0 存活；
  对 live `bfxh/trit:main` 实测翻脸清单为空。见 `docs/ERRORS.md` L196。
### Fixed（merge_gate 只审服务端两个开关，其余五个保护位从没对账过）

- 现象：`gitflow merge` 前的服务端对账只看 `required_status_checks` 的 contexts 与 strict；origin/main 的
  `allow_force_pushes`/`allow_deletions`/`enforce_admins`/`required_linear_history`/`required_pull_request_reviews`
  一个都不验。同时 `merge_gate.py --self-test` 的 64 支自测不在任何常跑检查里，红绿无人知。
- 改法：新增 `switch_audit()`——前三个开关判**拦**（都直接拆"审过的 commit 就是合进去的 commit"这条链，
  且 `branch protect --apply` 走 PUT 会沿用服务端现值，翻脸后不会自愈），后两个判**注意**（弱化但不拆证据）；
  键缺失或 `enabled` 非布尔归入"读不到"点名，不猜值也不拦。新登记 C101 专门跑 merge_gate 自测。
- 读数：merge_gate 自测 55→64，变异登记 34→38 ⇒ 38 抓 / 0 存活；对 live main 实测拦 0 条、注意 1 条（人工批准数 = 0）。
- 见 `docs/ERRORS.md` L195。

### Fixed（gitflow 的自动同步拿过期的本地分支头去 push，一轮合并证据白作废）

- **现象**：`gitflow merge <n> --auto-sync` 的补救和 `pr sync <n> --apply` 都只 `git fetch origin main`，
  然后 `git merge origin/main` → `git push origin <branch>`。分支被别的会话推过时，前两步在本地都成功，
  第三步被拒（#1057 实测 rc=1）；报错只说得出「分支不是我们最后写的那一支」，说不出我们该先跟上。
  走 worktree 那条路径更盲：连分支本身都没 fetch。
- **改法**：fetch 之后先比 `origin/<branch>` 与本地头再动手。落后 ⇒ `git merge --ff-only origin/<branch>`
  无分叉跟上再合主干；分叉 ⇒ 判红停手，给出 `git log --oneline HEAD..origin/<branch>` 让人看差距，
  **不 force-push、不改写历史**；两边一致 ⇒ 命令序列与从前逐字相同，不多跑一条 git。
- **为什么不用 `--force-with-lease` 收尾**：lease 只保证「远端还是我上次看到的那个」，没看过就等于没看过；
  这条链的前提是每一步都能自证审的是哪个 commit。用 force 盖掉别人推的提交，等于把两轮证据混成一个 head。
- **读数**：gitflow 自测 262→266（behind/diverged/same/ffrace 四例）；变异登记 133→136 ⇒ 门复跑 **136 抓 / 0 存活**。

### Fix（trit-data 外部重写器：非 0 退出时的 stderr 不再被静默吞掉）

- 上一条修的是 stdout 那一半；`exit: <code> <stderr>` 这一支仍用 `read_to_string` 读 stderr 并把返回的 Err 丢弃，
  而 `read_to_string` 解不动时 buf 是空的 ⇒ 重写器恰好崩在编码转换上（最常见的就是 cp936 那类码页问题）时，
  失败册只剩一个 `exit: 1`——最该看的诊断被吞掉，而它吞掉的原因正是这次失败的原因。
- 改法：stderr 与 stdout 同口径收字节，再由 `stderr_text` 判：能按 UTF-8 解 ⇒ 原文进详情；解不动 ⇒
  `<非 UTF-8 stderr N 字节> <替换片段>`，字节数不丢。stderr 只用于诊断，不参与成功判定 ⇒ fail-closed 的三分法一字未动。
- 反证：`command_err_tests.rs` 加两支（`exit 3` + 非法字节 ⇒ 详情里带 `<非 UTF-8 stderr 1 字节>`；`exit 3` + `boom` ⇒
  文本原样进详情）。这两支同时补上了仓里缺失的一角——此前没有任何测试走过「子进程非 0 退出」这条分支。
  登记表 `scripts/mutants/trit-data.json` 8→10 条（整段吞掉、只留退出码），复跑 **断言抓住 10 / 存活 0**，
  无编译红假杀、无崩溃顶绿。`cargo test -q -p trit-data --locked` 93+7+1+2+4+1 全绿；
  `cargo clippy -p trit-data --all-targets -- -D warnings` rc0。
- 顺带：上一条为过行数棘轮把 `run_command` 拆到了 `rewrite/command_run.rs`，本次把失败文本再拆一格到
  `rewrite/command_err.rs`（用例 `command_err_tests.rs`），两边都在各自上限内；`scripts/module_budget.py --update`
  登记新文件，2006→2008 条，复跑 rc0 且 trit-data 的 10 条变异**断言抓住 10 / 存活 0**。
- 台账：L193 归在 C100 的 `covers` 里（同一条 `cargo test -q -p trit-data --locked` 已足够判红，不另开重复命令的检查）。

### Fix（trit-data 外部重写器：非 UTF-8 的 stdout 不再冒充「没有输出」）

- 全仓 `cargo test` 在 Windows 上唯一的那支红（`trit-data --test rewrite_cli::keep_branch_rewrites_and_passes_fidelity`，
  `rewritten` 恒 0）根因不在保真判定，而在失败分类说谎：夹具的 PowerShell 重写器走 `[Console]::In` / `Write-Output`，
  这两条管道经控制台码页（中文 Windows cp936）转码，817 字节照样写出来却不是合法 UTF-8；`run_command` 用
  `read_to_string` 读 stdout 且把错误丢弃，`read_to_string` 一报错 buf 就是空的 ⇒ 落册记成 `empty: 重写器没有输出`。
  「重写器什么都没打印」和「重写器打印了但编码不对」是两件完全不同的事，被并成了一条，
  于是这条红在台账里挂了两周、每次都被归给「Windows 上的保真判定偏了」。
- 改法：stdout 改读字节流，`String::from_utf8` 成功才当文本；失败 ⇒ `not-utf8: stdout 有 N 字节，但只有前 M 字节是
  UTF-8（重写器须按 UTF-8 写 stdout）`，`empty:` 只留给真的一句话没说的子进程。夹具两端显式按 UTF-8 读写裸流
  （`[Console]::OpenStandardOutput()` + `UTF8Encoding`），产品代码里的判定口径没动，只把「怎么算失败」说清楚。
- 顺带查出：PowerShell 5.1 的 `Stream.Write` 只有「字节数组 + 起点 + 长度」这一种重载，只喂一个数组会报
  MethodCountCouldNotFindBest 并 rc=1——第一版反证因此被记成「产品判红」，其实是夹具自己没跑起来。
- 反证：`command_tests.rs` 加两支（非法字节 ⇒ `not-utf8:`；静默子进程 ⇒ 仍 `empty:`，钉住分界不能被新分支吞掉）；
  `tests/rewrite_cli.rs` 加端到端一支（`garbage` 模式 ⇒ `failed=1`、`fidelity_failed=0`、`detail` 前缀 `not-utf8:`、
  原文仍在 `raw` 里）。登记表 `scripts/mutants/trit-data.json` 加 5 条：冒充 empty、lossy 悄悄吞字节、丢掉解码结果、
  空输出判定失效、只收第一个字节 ⇒ **断言抓住 8 / 存活 0**（含原有 3 条），每条死在自己点名的测试上，
  无编译红假杀、无崩溃顶绿。`cargo test -p trit-data` 91+7+1+2+4+1 全绿；`cargo clippy -p trit-data --all-targets -D warnings` rc0；
  `scripts/test_surface.py` 绿（新增 3 支测试都在判东西）。
- CI 第一轮红在 `module budget (god objects)`：上面这些改动给三个文件一共加了 100 行，而那个棘轮**只登记新文件与收紧、
  永不抬高**（`command.rs` 147、`command_tests.rs` 74、`rewrite_cli.rs` 198 的上限都是历史值）⇒ 本地一片绿、服务端判红。
  按门自己的话拆而不是抬台账：进程管道执行段 `run_command` 移到 `rewrite/command_run.rs`、进程类用例移到
  `command_run_tests.rs`、端到端夹具移到 `tests/rewrite_cli/support.rs`；`command.rs` 留一行 `pub use`，
  `trit_data::rewrite::run_command` 的对外路径一字未动。新文件走 `scripts/module_budget.py --update` 登记（2003→2006 条），
  5 条 trit-data 变异锚点随之改指 `command_run.rs`（`scripts/mutant_anchors.py` 1863 条 OK）⇒ 复跑**断言抓住 8 / 存活 0**，
  `cargo test -p trit-data` 与拆分前逐条同数。

### Fixed（变异登记表里 10 条「反证」从拆分那天起就没跑过）

- **现象**：`scripts/mutants/trit-circuit.json` 有 9 条、`trit-build.json` 有 1 条把锚点写在拆分前的路径上
  （`src/coverage.rs`、`src/sat_cnf.rs`、`src/cache.rs`）。这些文件已经不存在了，而门**不会因此变红**——
  `mutation_check.py` 的 preflight 只在对应包被跑到时查，CI 的变异作业按改动选包（`mutation (changed crates)`），
  这两个包近期没人动 ⇒ 10 条反证一条都没跑过，登记表却还在声称它们存在。这类债的可怕之处是
  「覆盖面数字是虚的」，而虚的数字看起来和真的一模一样。
- **改法**：把这件事从「等某个包恰好被改动才发现」变成每次都跑的体检 `scripts/mutant_anchors.py`：
  逐条查 `file` 在不在、`old` 锚点出现几次（0 次 = 代码搬走了；>1 次 = 改哪一条都不确定），
  同包内重名也判红（`--only <名字>` 会一条不剩或一抓一串，复跑口径失真），登记表整个空了同样判红
  而不是「没问题」。读源文件按通用换行，与变异门本体同口径（CRLF 的工作树不许假报 0 次）。
  登记成常跑检查 `C099`。
- **10 条锚点跟到新家**：`src/sat/coverage.rs`（2 条）、`src/sat/sat_cnf.rs`（7 条）、
  `crates/trit-build/src/cache/hit.rs`（1 条——哈希比对那行从 `cache.rs` 搬进了 `cache/hit.rs`，
  锚点跟着改成 `if hex(hash64(&bytes)) != expected {`）。只改登记表，产品代码一行没动。
- **反证**：主干那份抽到干净副本跑体检 ⇒ 1841 条里正好点名这 10 条；本支修完 0 条。
  重锚的 10 条用 `--files` 复跑 ⇒ **10 抓 / 0 存活**，每条死在自己点名的测试上
  （`budget_exhaustion_with_unexplored_siblings_is_not_optimal`、`sat_encodes_strong_xor_by_algebra`、
  `sat_matches_exhaustive_on_random_small_circuits`、`shared_cnf_matches_per_fault_semantics`、
  `cache_miss_when_artifact_was_tampered`），不是崩溃也不是编译红。
  新脚本自身：自测 12 条、变异登记 10 条全抓 0 存活——其中「文件不存在」那条第一版写成 `if False:`
  会走 `read_universal` 抛异常，被门记成 CRASH-KILL（不算断言钉住），改成把分支体换成 `return []`
  之后才真由断言咬住；「体检不逐条看登记项」首轮存活，因为所有夹具都在直接调 `entry_problems`，
  补一条走 `audit()` 的端到端断言才钉住。固化点：C099。
### Fixed（合并等待器把托管 runner 的容量事故当代码红：`cancelled` 每轮都要人去重跑）

- **现象**：#1053/#1055/#1057 连续三次卡在 `fmt + clippy + test (macos-latest)=cancel`，其余 30+ 条全绿。
  `gitflow watch_and_merge` 按 `merge_gate` 的口径判「没通过」——这条判据本身是对的（主干那次真红
  就是这么抓到的），但提示语只说成因不给动作，每轮都得人去 `gh run rerun`。
- **改法**：加**有界**重跑。判据抽到 `merge_gate.capacity_rows`/`capacity_names`/`capacity_only`（只认容量桶，
  且这一轮的红**全部**是容量事故才算数）；动作在 `gitflow.rerun_capacity_runs`：run 编号从那条红检查**自己**的
  `link` 里取，`gh run view` 核对它的 `headSha` 是否当前 PR 的 head（读不到 = 证明不了，不重跑），
  每个 PR 预算 1 次，回执点名重跑了哪个 run、哪条检查、为什么。`watch_and_merge` 的两条判红路径
  （`gh pr checks --watch` 的早退与轮询里的 refuse）都接了这个钩子；第二次仍被取消照判红并说清楚。
- **为什么 `fail` 一条都不重跑**：`fail` 掺进来时 `capacity_only` 返回 `None`。重跑失败等于把真红
  推迟一轮，读起来像 runner 抖动——那是把 CI 变成随机数发生器。同理不看“有没有 cancelled”，
  而看“有没有非容量的红”。
- **为什么不加 `--failed`**：挑的是那条被取消的检查自己的 run，整轮重跑才会把 job 重新排进队列；
  加 `--failed` 依赖「有 failed job」这个前提，而 run 级 `conclusion` 与 job 级结论可以不一致
  （#1057 实测 run 是 `failure`、里面红的 macOS job 是 `cancelled`），拿它当筛子会一条都不重跑。
- **第二轮：登记完一次都没生效，被真读数纠了两处**（这轮的价值就在这两条，单测当时全绿）：
  - 桶名拼错。`gh pr checks --json bucket` 给的字符串是 **`cancel`**，登记时抄的是 check-run
    conclusion 的拼写 `cancelled` ⇒ 集合里没有真读数会出现的那个值，一条也命中不了。现在
    `CAPACITY_BUCKETS` 两种拼写都收；顺带纠正一条更常见的误解：gh **没有 `timed_out` 桶**，
    超时在它的 counts 里折进 `fail`，所以这条门在真实读数下只管「被取消」，超时照判红不重跑。
  - run 选错层。按 run 清单的 `conclusion` 筛等于一条都筛不到（run 是 workflow 级、checks 是
    job 级）。改从红检查自己的 `link`（`/actions/runs/<id>/job/<n>`）抽 id，再用 `gh run view`
    核对 `headSha` 是不是这一轮——证明不了就不动。
  - 两条都补了「把真实读数原样钉住」的自测（`gh pr checks 1057 --json name,bucket` 那次的输出形状）
    与对应变异，免得下次又拿臆造字符串当夹具。
- **顺带把合并调用改对**：#1064 在 22 条必需检查全 success、分支已含全部 main、无 ruleset、无待审的
  情况下，`gh pr merge` 仍报「base branch policy prohibits the merge」直到超时；同一条 PR 用
  `gh api -X PUT repos/<r>/pulls/1064/merge -f merge_method=squash -f sha=<head>` 当场合入（`000f8d74`）。
  根因是 gh 的预检读 GitHub 异步算出的 `mergeable_state`，主干刚动过时它滞后。现在 head 与 PR 编号
  都读得到时走这条绑 SHA 的服务端合并（审的 SHA 与合的 SHA 从此是同一条），合完删 head 分支；
  按状态分流：`dirty`/`behind` ⇒ 自动同步（额度 2 次），服务端明确拒绝（读到状态或 405/422/
  `not mergeable`）⇒ 立刻判红不再空睡，纯网络抖动 ⇒ 留到下一轮；PR 编号对不上唯一 open PR ⇒
  退回不绑 SHA 的 `gh pr merge` 并明说证据弱一档。
- **反证**：自测 gitflow 249 → 262、merge_gate 46 → 55；夹具把判据各自钉一条——纯容量 ⇒ 重跑一次后
  照绿合入、`fail` ⇒ 一次都不重跑、旧 SHA 的被取消 ⇒ 不重跑、重跑一轮仍被取消 ⇒ 判红且不再重跑；
  另加「一条 fail 掺一条容量红」与「同 head 上 failure run + cancelled run 并存」两条，
  专门咬住「挑哪条 run」这层判断；绑 SHA 那段另加 5 条（正常合入且一次都不碰 `gh pr merge`、
  behind ⇒ 同步、明确拒绝 ⇒ 立刻判红不空睡、网络抖动 ⇒ 重试、无 PR 编号 ⇒ 退回 gh）。
  变异登记 gitflow 125 → 133、merge_gate 30 → 34，首轮 gitflow 包复跑报出 2 条存活
  （`capacity_only` 退化成 `capacity_names`、`conclusion` 放宽到 `failure`）补夹具后杀掉；
  最终复跑 gitflow **133 抓 / 0 存活**、merge_gate **34 抓 / 0 存活**。固化点：C097。

### Security（更新链：载荷自带的 cargo 配置不进门、落地前先点名）

- `scripts/self_update.py` 此前只隔离了「载荷脚本执行面」，没隔离「载荷配置读取面」：`git archive`
  物化出来的副本里，载荷跟踪的 `.cargo/config.toml` 会被 `cargo fmt --check` 原样读到；落地后的
  `cargo fetch --locked` 更是在你自己的主检出里读它。cargo 的配置键能决定「拿哪个程序当
  rustc / runner、从哪个源取 crate」——这是这条链上最后一个「按别人写的配置执行」的口子。
- 改法两半。审副本：跑任何门之前先摘掉副本里所有层级的 `.cargo/config{,.toml}`，摘不动 ⇒ 判红且不跑
  cargo 门（宁可没审，不读载荷配置）。落地前：比 git blob（`ls-tree`/`rev-parse`，不碰工作区），与更新前
  逐字节相同就不算新增面；新增或改动且带执行/取源键（`build.rustc-wrapper`/`rustdoc-wrapper`、
  `target.*.runner`、`env.RUSTC*`/`CARGO_*`/`LD_*`/`DYLD_*`/`PATH`、`alias.*`、`source.*`/
  `registries.*`/`patch.*`、`net.git-fetch-with-cli`）⇒ rc1，点名文件与键，不落地。要落得显式给
  `--allow-payload-cargo-config`，回执记一行「未隔离」。键按路径**分段**匹配：
  `rustc-wrapper = { path = …, args = […] }` 这种表形式只看叶子会漏判。
- 反证（夹具里的雷用 `build.rustc-wrapper = { path = "boom", args = [...] }`，cargo 一读就报错并点名
  那个文件）：`--check` rc0、零写入、明说面与键；`--apply` rc1、主检出 HEAD 一动不动、`.cargo/`
  没进来；副本里那份被摘掉后同一道 `cargo fmt --check` 判绿，而这份配置**落在**工作区时同一道门判红
  ⇒ 读取面不是纸上的。另两种形状同口径：`.cargo/config.toml` 是**符号链接**（对象读回来只是一段路径，
  解析失败 ⇒ 按最坏处理）与**嵌套** `member/.cargo/config.toml`（门以副本根为 cwd 跑，本来读不到它，
  但会随落地进到你的树里）⇒ 都拒绝落地。自测 47 → 62；变异登记 7 → 13，包复跑 6 条新增全杀。
- 没测到的如实记：本机 `cargo fmt --check` 不调编译器（实测把 wrapper 指到 `.bat` 与 `python` 都没执行；
  `[env] RUSTC` 也不参与 cargo 自身的编译器解析）⇒ 这里声明的是「配置会被 cargo 读到」与
  「本工具不再按它执行」，不声明「这道门已经跑过载荷程序」。详见 `docs/engineering/AUTO-UPDATE.md` §6。
### Fixed（journal 不再把 import 生成的字节码当成未声明变更）

- `tools/journal.py::walk_files` 的跳过规则只在顶层剪枝，嵌套的
  `pkg/__pycache__/core.cpython-314.pyc` 于是算 added：被测命令只要 import 过自己的源码，
  `agent_verify` 的 post-run 就判 `unaligned after run`——同一棵树按本机是否写字节码出两种
  颜色。现在按文件放过 `.pyc/.pyo`，`__pycache__` 里出现别的文件照旧计入，目录不能当掩体。
- 实测：`begin` → `python -c "import pkg.core"` → `end`，修复前报
  `added pkg/__pycache__/core.cpython-314.pyc` 且 exit 1，修复后 0 changed 且 exit 0；
  再往同目录放 `planted.txt`，两轮都仍是 exit 1 并点名该文件。断言见 `tools/selftest.ps1` 的 G9/G10。
### Fixed（branch protect 写 `required_signatures` 时按 GET 的形状回送，GitHub 整份 422）

- **现象**：`python scripts/gitflow.py branch protect main --require-signed-commits --apply` 必红 ——
  `For 'allOf/0', {"enabled" => true} is not a boolean`。`build_protection_body` 把服务端 GET 回来的
  形状 `{"enabled": …}` 原样塞进 PUT body；GitHub 的 PUT schema 在这里要布尔，于是**整份**保护配置被拒。
  实测 2026-12-03 在 `bfxh/trit:main` 上翻车，保护规则未改动（写入前先把原样 PUT 存成回滚点）。
- **改法**：同一个 body 里 `enforce_admins` 早就按布尔送（docstring 里写了这条口径），`required_signatures`
  跟着对齐 —— 显式点名时 `bool(sign)`，不点名时沿用服务端现值；读回判据也从 `body["required_signatures"]["enabled"]`
  改成 `bool(body["required_signatures"])`，否则刚写下去的布尔会被自查当成"没开"。
- **为什么这道 bug 能活到合并前**：`--self-test` 里三条签名断言只比**值**不比**形状**（`True` 和
  `{"enabled": True}` 在这种写法里都算对），值对形状错的 payload 一条也拦不住。现在补一条把 schema
  本身钉死的断言（`isinstance(…, dict)` 必须为假，gitflow.py:2962），并在
  `scripts/mutants/scripts__gitflow.py.json` 登记对应变异「签名开关按 GET 的形状送回 PUT」——
  三条实测：正常树 249/249；只撤新断言 248/248（不假红）；把 GET 形状塞回去 245/249，撤掉新断言也仍有
  245/248（既有值断言早判得出红，但红的是"值不对"，新断言把理由钉成"形状不对"——正是 422 的成因）。
  签名相关 8 条变异全部抓住，存活 0。

### Fixed（认领台账：漏写 `--paths` 不再静默登记成「整个仓」，整仓声明在 gate 里也算全覆盖）

- `scripts/agent_claims.py claim` 原先只验 `--who/--repo`，不验路径：`--paths` 整个漏掉（或写成
  `/abs/x`、带盘符的路径、`src/*`）照样登记成功，`list` 里显示成 `(整个仓)`。本机实踩：给一条在飞的 PR
  扩声明面时漏了 flag，61 条路径被当裸参数丢掉，声明面从 61 个文件静默变成整个仓。
- 三处口径原本各说各话：库侧 `crates/trit-orch/src/claim/core.rs::normalize_paths` 对空路径集直接
  `ClaimBlankPath`、对 `/` 开头 / 含 `:` / 含 `..` / `*` 判 `ClaimPathEscape`；`conflicts()` 与
  `claims_audit.covers()` 把空作用域读成「整个仓」（与谁都重叠）；`gate()` 却因 `scopes=[]` 让
  `any(...)` 恒假，读成「什么都没占」。同一条声明一边拦所有人、一边谁也不拦——走
  `agent_verify --claim-gate` 的人读到的是「没人占」，这正是"看着登记过、实际不生效"的形状。
- 改法：写入侧逐条按库口径验路径（上限常量 `MAX_CLAIM_PATHS=256` / `MAX_PATH_LEN=512` 与库同名），
  不合格当场拒绝并点名规则与出处；整仓声明这档保留但要显式 `--whole-repo`，不给手滑留口子；
  `gate()` 按 `overlaps` 的既有口径把空作用域算成全覆盖（库里表达不了这种作用域，共享对拍表里
  不会出现它，所以这条只补 Python 侧两半的分叉，不动任何能对拍的输入）。
- 反证：`python scripts/agent_claims.py --self-test` 112 → 129。新用例连**拒绝原因**一起判——
  `cmd_claim` 里有好几条路都返回 1，只判 rc 时后一道门会替前一道门顶绿（`gate` 两条判三态本身，
  不判退出码，因为 `unknown` 和 `true` 都返回 0）。变异登记 49 → 55，包复跑全抓；
  顺带修掉一条被本次改动漂掉的既有锚点（`gate: 别人的声明也算自己的`）。
- 边界：真实台账 `/d/KF/_handoff/CLAIMS.md` 实测 0 条空路径行，所以 `gate` 那半边补齐不会突然拦住
  谁；它是把原来隐身的行为显式化，不是新增拦截。`gate` 的三态语义与 Rust 侧对拍表未动。
### Security（更新链先审后落：判定者不取载荷，门红默认回滚）

- **`scripts/self_update.py --apply` 的判定者此前来自被审的载荷。** 旧顺序是
  `git merge --ff-only` → `cargo fetch --locked` → 跑 `scripts/*` 门：合并落地的那一刻，
  门脚本已是刚下来的新内容，等于「上游往 main 合一个 commit，就在你机器上执行它的代码」。
  现在改成先审后落：新树用 `git archive` 物化成**仓库外**隔离副本，把**更新前树里的**
  `scripts/` 镜像进副本后在副本里跑门（`cwd=副本` ⇒ 门用 `__file__` 上推的 ROOT 正是新树，
  跑的却是旧脚本），全绿才快进。隔离建不起来 ⇒ 判红不落地（没审过不等于绿）。
- **镜像漏了也不退回自判。** `gates_for` 逐字节核对判定者与副本的门脚本，不一致直接
  判红并记「拒跑（不执行载荷代码）」；只在载荷里出现的新门记「未审」，同样不执行。
  不用 `git worktree`：worktree 要往主检出的 `.git/worktrees/` 登记、落在仓库内又会被
  `os.walk(ROOT)` 类门当成自己的内容扫出假红，代价是副本里没有 `.git`（本仓六个门都只读
  文件，不触发；写进 AUTO-UPDATE §5 未证栏）。
- **门红默认自动回滚。** 落地后 HEAD 与被审副本不一致、或 `cargo fetch --locked` 判红 ⇒
  默认 `git reset --hard <旧 SHA>`；`--keep-on-red` 只打印命令、保留现场。更新后主检出又
  冒出别的改动时**拒绝**自动回滚（不回滚别人的手活），把决定权交回给人。
- **自测 28 → 47。** 新增夹具在载荷的门脚本里埋雷（执行即写标记文件）：断言标记不存在
  （载荷脚本从没跑过）、判定时主检出仍是旧 SHA、`seen=True`（审的确实是新树数据）；另有
  门红不落地、回滚三态（keep-on-red / 自动回滚 / 脏改动拒绝回滚）、隔离建不起来 fail-closed、
  隔离用完即删。变异反证：去掉镜像 ⇒ 4 项判红，先落地再审 ⇒ 6 项判红，去掉脏守卫 ⇒ 1 项判红；
  `run_gates(judge=root)` 改成 `judge=q` 是等价变异（镜像后两边逐字节相同），不登记。
- **边界照旧。** 更新来源仍是 `origin/<base>` 的 Git ref：不验 tag 签名、不看 required
  checks、不隔离载荷带来的 `.cargo/config.toml`（`cargo fmt`/`cargo fetch` 仍会读它）。
  落地后的下一次 `--check` 判定的就是当前检出自己——先审后落只堵「落地那一刻」的自判。
  （required checks 与 tag 签名这半边由下一节的合并证据门补：保护覆盖度判红，签名报读数。）

### Security（合并时证据门：审的 SHA 就是合的 SHA，必需检查真跑过，服务端真拦）

- **`gitflow merge` 此前只看 bucket，不看绿的是哪个 commit。** `gh pr merge` 只受分支保护约束：
  保护没设或 `strict=false` 时 GitHub 不替你拦，而 `gh pr checks <分支>` 按**分支名**读，读的是
  「读的那一刻的 head」。审核与按下合并之间有人追一个 commit ⇒ 合进去的那段代码从没跑过门。
  现在 `watch_and_merge` 在跑 checks 前后各读一次 `headRefOid`（`pr_evidence`），对不上就作废这轮
  证据、重审一轮；证据读不到（gh 抖动、分支对应多个 PR）只退回旧口径，不把网络问题当判红。
- **台账点名的 job 整条消失，旧口径是隐形的。** `.github/required-checks.txt` 有 22 条，
  `listing_problems` 只看见「清单里这些 bucket 都绿」——把 `hazard gate (concurrency/memory)` 改名
  或删掉，清单里就没这个名字了，等于白送一道门。新增 `green_audit`：必需检查缺席或 `skipping`
  都算没跑过 ⇒ 判红（矩阵名按 `merge_gate.matrix_covered` 前缀算在场）。`skipping` 对非必需 job 照旧放行。
- **台账取 base 分支那份，不取 PR 那份。** `required_ledger` 用 `gh api ...?ref=<base>` 读；
  读本仓工作树只作 gh 读不到时的退路，且退路要写明。取 PR 自带的那份等于让被审代码自己定要求：
  删两行台账就少两道门——和 §更新链那条同一个「判定者不取载荷」口径。
- **真 PR 读数不误伤。** #1051（43 条检查）：41 pass + 2 skipping，`skipping` 的正是台账开头
  明令不许设为必需的 `mutation (full)` 系列 ⇒ `green_audit` 判绿；#1052 那种「分支查不到 PR」
  走的是原有 `rows` 为空 ⇒ refuse（读不到不等于通过），新门不参与。
- **服务端那半边：台账说了不算，GitHub 的保护规则才算。** 新增 `protection_evidence` +
  `protection_problems`——合并前读 `repos/<repo>/branches/<base>/protection`，台账里每条必需检查都得在
  `required_status_checks.contexts` 里，且 `strict=true`。实测本仓当场判红两条：main 保护 20 条 vs
  台账 22 条，缺 `security gate (quick, fail-closed)` 与 `alloc guard (limits enforcement)` ⇒ 这两道门
  红着也合得进去。修法给的是 `python scripts/gitflow.py branch protect --apply`；那道门自己要先证明
  开着的 PR 上这些 job 真会跑，某个分支读不到 workflow 时它就拒推 ⇒ 缺口当场可能修不上，于是留了只放这一段的
  口令 `--allow-protection-gap` / `ALLOW_PROTECTION_GAP=1`（放行时打印口令来源 + 逐条缺口，不给“全放行”钥匙）。
  保护规则读不到（token 无权、分支没保护、gh 抖动）只说话不拦，和台账同口径。
- **tag 签名：一定报数，默认不拦。** `remote_tag_evidence` 走 `gh api` 的 `git/ref/tags` + `git/tags`
  拿 `verification.verified/reason`；本仓读数：最近 3 个 tag（v0.11.0/v0.9.0/v0.8.2）全 `unsigned`，
  `required_signatures` 关。默认判「不拦但说出口」是有原因的：`scripts/release.py` 当时用 `git tag -a`
  （不带 `-s`），历史 tag 一个都没签，直接判红就是一把永远关不上的门。升级为拦只有两条路——服务端开了
  `required_signatures`（那时它是已生效的要求），或加 `--require-signed-tags`。签名一律读服务端，不碰本机
  gpg：这台机 `user.signingkey` 未设、gpg-agent 挂着陈旧锁，`git log --format=%G?` / `git verify-tag`
  会把整条命令卡死（本轮实测各挂一次）。（这一条已被下一节升级：`release.py` 默认 `-s`，
  历史未签名 tag 由 base 分支上的豁免名单交代。）
- **判据抽成 `scripts/merge_gate.py`。** 补完服务端那半边后 gitflow 是 3056 行，越过
  `docs/engineering/GIT-LOW-CONFLICT.md` 的「一个模块一个文件，避免 3000 行单文件」口径。搬过去的是
  10 条纯判据（`verdict`/`listing_problems`/`green_audit`/`matrix_covered`/`ledger_note`/
  `protection_problems`/`server_note_src`/`tag_gate`/`tag_enforce`/`protection_gap_pass`），
  `gh` 读数与轮询留在 gitflow ⇒ 2902 行。搬家不改判定：函数体逐字节搬，23 条变异跟着换登记册
  （`scripts__merge_gate.py.json`：gitflow 110 / merge_gate 23，合计仍是 133）；新模块自带 36 条自测
  （`python scripts/merge_gate.py --self-test`，接成全仓的 `SV2`），gitflow 的 220 条一条没少。
  第一版搬完门报 **存活 6**：三条是 gitflow 里残留的死常量 `CHECK_STATES_OK`（两份定义，改的是没人读的那份），
  三条是判据搬到新文件后只剩集成断言在跑——补上 bucket 口径逐值、空名字点名、空 bucket 算未跑完、
  放行口令三条（含 `ALLOW_PROTECTION_GAP` 环境面）才全抓。
  拆在这里不是为了好看：判据是纯函数才能逐条喂反证，混在网络代码里就只能靠真跑碰运气。
- **自测 168 → 183 → 220，变异登记 112 → 117 → 133。** 上一段新增 15 条判据（缺席/改名/矩阵/skipping/
  台账来源/base 钉 ref/SHA 复检）；本段再加 37 条（保护覆盖、strict、空 contexts 汇总、规则读不到、
  tag 附注/轻量分流、验签与放行口令、base 读不到要声明、CLI 参数透传、两条集成判红/放行）。
  16 条变异逐条拆掉都判红，无存活；无等价变异待披露。另修一处既有崩溃：
  `pr_sync --dry-run` 的冲突原文打印引用了早已改名的 `tree`（pyflakes 抓到，走到即 NameError）。
- **拦路证明按分支名取 workflow，对 fork PR 必然误判。** `branch protect --apply` 一直在拒推，理由是
  「#1052（feat/hardware-h1-h2）读不到 workflow」——而 #1052 是 fork PR（head 在 `bamboo-echo/trit`），
  那个分支名在 base 仓根本不存在（`gh api repos/bfxh/trit/branches/feat/hardware-h1-h2` ⇒ 404），
  `remote_workflow_jobs` 用 `?ref=<分支名>` 去读必然读不到。于是「防止把别人 PR 卡死」的证明自己成了
  卡死修复的原因，还把「我取错了 ref」说成「这个 head 上没有这些 job」。现在 `open_pr_list` 多读一个
  `headRefOid`，拦路证明与 dict 索引都按 head commit 走（`ref = oid or branch`，读不到才退回分支名），
  拦路点名带 `分支名@sha8` 便于对账。三条取法实测都能读到 11 个 workflow 文件（base+SHA、
  base+`refs/pull/1052/head`、fork+分支名），选 base+SHA 是因为它不依赖 fork 的可见性，而且读的正是 CI
  要跑的那个 commit。自测 220 → 224，变异登记 133 → 137（gitflow 110 → 114）。

### Security（发版锚点：tag 必须签名，历史那批未签名的逐条交代）

- **`scripts/release.py` 打的默认是签名附注 tag（`git tag -s`）**。此前是 `git tag -a`，而远端已发布的
  6 个 tag 读回来连附注都不是——全是轻量 tag，直接指向 commit，没有任何签名块。签不了就**拒绝**而不是
  静默退回 `-a`：没配 `user.signingkey`、`gpg.format=ssh` 但私钥文件不在、或签名命令不返回，三种都在
  建 tag **之前**判掉并给修法。这台机上 gpg 路径实测一调就挂（陈旧 gpg-agent 锁），所以签名口径写死成
  ssh：`git config --global gpg.format ssh && git config --global user.signingkey ~/.ssh/id_ed25519`。
  真正执行走 `tools/proc_tree.py` + 60 秒超时：卡死连进程树一起收，不留半个 tag，也不留一个烧核的孙子进程。
  有意留一个未签名 tag 要显式 `--allow-unsigned`，它会把代价打在输出里（开了 `required_signatures`
  之后这种 tag 过不了合并门）。
- **历史未签名 tag 的交代方式是一份名单，不是重写历史。** 新增 `.github/legacy-unsigned-tags.txt`
  （逐条列出 `v0.11.0 v0.9.0 v0.8.2 v0.8.1 v0.8.0 archive/orchestration-core-2026-11-03`）：合并门在
  `required_signatures` 开着时按硬门判 tag，但名单里的名字放行并说明「历史遗留」，名单外的未签名 tag
  照拦。读的是 **base 分支那份**（`gh api ...?ref=<base>`），PR 里删一行等于给自己发豁免，不算——
  同 `required_ledger` 的「判定者不取载荷」。名单里的 tag 若哪天能验签了，门会提醒「这行可以删了」，
  免得豁免名单烂在原地。
- **名单读不到不塌成一个状态**（三态口径同保护规则）：`read`＝文件在（空名单＝严格，照拦）；
  `missing`＝确实 404 ⇒ 判红并给修法（要求签名却无处交代历史）；`unreadable`＝gh 抖动/无权 ⇒ 这轮
  tag 只报数并明说「这不是绿」——把所有人的合并卡在一次网络故障上不是安全，是事故。`--require-signed-tags`
  点名要拦时不认「读不到」的退路，按空名单硬判。
- **`branch protect` 现在会带着 `required_signatures` 一起写，并回读核对。** 加 `--require-signed-commits`
  ⇒ PUT 里写 `true`，写完 GET `protection/required_signatures` 对一遍：PUT 200 不等于生效（schema 被忽略
  或 token 无权时 GitHub 照收不改），读不回或不一致都判红并给回滚点。不加这个开关时**沿用服务端现值**——
  `PUT /protection` 是全量替换，早先的 body 里根本没有 `required_signatures` 这个键，任何一次普通的
  `branch protect --apply` 都会把刚开的签名门静默关掉，这是个不写下来就不会有人发现的耐久洞。
  只给开关不配 `--apply` 时明说「这里只报了现状态」。
- **升级的次序是硬约束**：名单文件与判据先合进 main，再 `python scripts/gitflow.py branch protect main
  --require-signed-commits --apply`。反过来做，`required_signatures` 一生效，当天所有合并都会因那 6 个
  历史 tag 判红——而这正是「一把永远关不上的门」的原始形状。服务端这侧本轮**没动**（`required_signatures`
  仍关，实测读数见 `docs/engineering/AUTO-UPDATE.md` §4）。
- **反证与账**：自测 release 21 → 25、merge_gate 36 → 46、gitflow 224 → 248；变异登记
  release 4 → 11、merge_gate 23 → 30、gitflow 114 → 124。第一轮复跑 **160 抓 / 4 存活**，
  四条都是“断言没咬住”而不是“规则没生效”：读不回那条只判了 rc（换条消息也照样红）、
  dry-run 的开关文案没人断言、`protect` 不写服务端时的免责声明没人断言、`release.py` 的
  semver 前置检查在自测里没有非 semver 的入口——四处补的都是断言，不是产品代码。
  第二轮 **163 抓 / 1 存活**，暴露的是同一类毛病的另一半：`版本不符时拒绝` 只判 `rc=2`，
  而没配密钥那条路也返回 2，所以把「tag 版本 ≠ Cargo.toml 版本」这道检查整句删掉，自测照绿。
  改成连拒绝原因一起判（`expect_refuse`：rc + 文案），并给 semver 前置补一条变异，
  第三轮复跑 **165 抓 / 0 存活**。等价变异不登记并披露：
  `legacy_unsigned_tags` 里「本地工作树退路」的 `and not missing` 分支（夹具的 repo 名不等于本仓，
  走到不了）、`sig_state` 只进文案不进判据。顺手修两处锚点漂移：`self-update: apply 不落地` 因
  `apply()` 缩进变化失配（本次改动造成，已重锚）；另有 10 条 main 上就存在的漂移
  （`trit-circuit` 9 条指向拆分前的 `src/coverage.rs`/`src/sat_cnf.rs`，`trit-build` 1 条指向
  `src/cache.rs`）——不是本步引入，登记进 LEDGER 另行处理。
- **变异门复跑期间，别的校验读数不可信。** `mutation_check.py` 是**逐条就地改工作树**再按字节
  还原（`scripts/.mutation-check.lock/` 只挡门与门并发，不挡观察者）。这次并行跑了一次
  `gitflow.py --self-test`，读到的是 `want_sign = False` 的变异态：那轮报的是 248/248 绿，
  而同一时刻另一个读数里同一行是红的。所以口径定成**复跑独占工作树**：门跑期间不再并行跑
  任何读 `scripts/` 的校验，跑完先确认锁已释放、再复测一遍受影响的那几条。

### Fixed（落盘原子性、跨进程锁、超时杀进程树：三类同源缺陷全仓清扫）

- **A 改名前先删目标。** `std::fs::rename` 在 Windows 走 `MoveFileExW` +
  `MOVEFILE_REPLACE_EXISTING`，目标存在也能直接换；「换不上就删目标再换」会在删与换
  之间留下读者看到文件消失的空窗，并发写者还会互删对方刚写好的工件。新增
  `crates/trit-orch/src/io_atomic.rs::replace_file`（直接换 + Windows 共享冲突有界重试 +
  失败清临时文件），`delivery.rs`、`shadow/store.rs`、`trace_store/anchor.rs`、
  `trace_store/watermark.rs`、`tritdb_backend/cas_anchor.rs` 五处改走它；
  `trit-wspace` 的 `cli/fsutil.rs` 拆出 `cli/fsutil/replace.rs`，`safetensors.rs` 改调
  `cli::atomic_write_bytes`；`trit-build` 的 `store/stream.rs::write_atomic` 同口径
  （`HashingWriter` 拆到 `store/stream_hash.rs` 守预算），`build.rs` 与
  `build/cache_verify.rs` 的缓存清单从裸 `fs::write` 改走 `write_atomic`，
  `decode/mod.rs` 补上原子落盘。保留不动的两处：`trace_store/legacy.rs` 与
  `effects/persist/backup.rs` 是「改名留 `.bak`、失败回滚」的备份口，`load` 会回落，
  不是删目标。
- **B 跨进程锁按 mtime 抢活锁。** 旧实现 `create_new` 建锁 + 年龄回收：持有者只要活过
  阈值（trit-orch 300 s / trit-wspace 600 s）就被别的进程判成陈旧并删锁，两个写者能
  同时读-改-写同一工件。改用 `std::fs::File::try_lock`（Rust 1.89 稳定，Windows
  `LockFileEx` / POSIX `flock`）：`trit-orch/src/trace_store/lock.rs`（`lock_support.rs`
  删掉年龄回收）与 `trit-wspace/src/cli/lock.rs`。`Drop` 只 `unlock`、**不删 `.lock`**
  ——空锁文件是「打开→加锁」的会合点，删它才制造空窗；文件里的 `pid=`/`unix_ms=` 只
  用于超时报错诊断，Windows 排他锁挡住读时如实报「持有者未知」，不猜持有者。
  核对后保留：`trit-schedule/src/checkpoint` 的锁目录要破锁必须先用平台命令探到
  `process_alive(pid) == false`，只有「无持有者记录」的目录才看年龄，且破锁是改名隔离
  （`.lock.reap-*`）不是删除——不属于本类缺陷。
- **C 超时只杀直接子进程。** `subprocess.run(..., timeout=N)` 到期只杀外壳，孙进程继续
  占临时目录与容量租约，而 `docs/engineering/AGENT-STABILITY.md` 早已写「超时会杀进程树」。
  新增共用实现口 `tools/proc_tree.py`（Windows `taskkill /T /F`，POSIX 新 session +
  `killpg`，带「同组子进程不得打死调用方」的护栏）并接进 `checks.py`/`cmd_driver.py`/
  `security_gate.py`/`sandbox_run.py`/`agent_verify.py`/`stability_probe.py`/
  `subagent_dispatch.py`/`agent_bench.py`/`model_router.py`/`lsp_registry.py`/`simchain.py`/
  `capacity_lease.py`/`scripts/depth_sweep.py`。`scripts/mutation_check.py` 与
  `tools/run_caps.py` 各有一份等价实现，没有并轨（前者挪动会打乱它自己的变异登记表基线，
  后者自己 `os.setsid()` 后按进程组杀）。
- 测试判据跟着换：释放的判据从「`.lock` 消失」改成「别的进程能再拿到独占锁」——
  `trit-orch/tests/ledger_cross_process.rs`（夹具拆到 `tests/ledger_cross_process/support.rs`）、
  `trit-wspace/tests/lock.rs`（3 条）与新增 `tests/lock_age.rs`（2 条：年龄不构成抢占
  活锁的理由；陈旧且无持有者的锁仍可取得）。新增 `io_atomic` 2 条单测（目标存在时整文件
  换成功；换失败时目标不被清空）与 `trace_store/lock_age_test.rs`（活锁不被年龄回收）。
  `tools/proc_tree.py --self-test` 7 项，含孙进程心跳停止判据。
- 对外契约变化：`trit-wspace` 的 `--out`/`--log` 不再删除 `.lock` 文件，陈旧锁判定不再看
  mtime；`docs/research/WSP-WRITE-LOCK.md` 按 Windows 10.0.28000 复测更新（5 个并发
  `patch` 写同一 `--out`：5/5 成功，6 个 `.lock` 留在原地且都已释放）。
- **`io_atomic` 的两条单测撞在同一个临时目录里（本机绿、CI 只有 Linux 红）**：夹具按 pid 分目录，
  两条测试又在里面写同一个 `ledger.json`；同一二进制里的测试是并发线程，`fs::write` 的
  「先截断再写」窗口让另一条测试读到空文件，于是「换失败不动目标」被读成「换失败清空了目标」。
  改成 `dir("swap")` / `dir("fail")` 各占一个目录。判据本身没动，也不该动——它抓的是真行为。
- 台账：`scripts/module_budget_baseline.json` 新登记 7 个文件、收紧 11 条，唯一的抬高是
  `crates/trit-orch/src/lib.rs` 34→35——只多了一行 `mod io_atomic;` 声明，没有内容增长。
  `scripts/god_object_surface.json` 补登记 3 条（`stream_hash.rs` 的 `HashingWriter` type+impl、
  `io_atomic.rs` 的 `Dir`，都是 0 面）：职责面棘轮要求**扫到的每个 key 都在台账里**，新类型没登记
  就判红——本机当初在别的分支上跑，所以没看见（CI 三个 job 一起红在这一条）。
- 顺手同步的既有断言漂移（HEAD 即红，不是本次改动引入）：`tools/selftest.ps1` 的 I2b/AC23c
  顺序串缺 `task-evidence`（任务门加步时没同步顺序断言，正是 `docs/ERRORS.md` L98 那条坑的
  第二个身位）；AN1 把 `model_router.py` 的自测项数写死成 `16/16` 而实现早已是 19 项，改成
  捕获 `(\d+)/(\d+)` 比相等；AL36 的夹具 `git init` 后由 run 命令写出嵌套 `__pycache__`，
  而 `tools/journal.py::walk_files` 的跳过规则只剪顶层目录，两枚 `.pyc` 被判成未声明变更 →
  在自测入口钉 `PYTHONDONTWRITEBYTECODE=1`，本机与 CI 同口径（`docs/ERRORS.md` L98 同类：
  断言结果跟着本机 Python 设置漂移）。
- `.agent/terms.json` 里 6 条锚点随本次行号漂移重登记（`failed`、`declared`×2、`wall`、
  `verdict` 在 `tools/agent_verify.py`，`owner_root` 在 `tools/checks.py`）：引文逐字未变，
  只挪行号，`--reason` 已进注册表历史。
- 验证（Rust）：`cargo test --workspace` 77 套 1127 passed / 2 ignored，唯一红
  `trit-data --test rewrite_cli::keep_branch_rewrites_and_passes_fidelity`（`rewritten` 计数 0）
  是既有项——单独复跑同形状，且 `crates/trit-data` 只依赖 `trit-log`/`trit-core`/`trit-learn`，
  这四个 crate 都不在本次改动面上。`cargo fmt -p trit-orch -p trit-build -p trit-wspace --check`
  干净，`cargo clippy` 同三 crate `--all-targets -- -D warnings` rc0。
- 验证（工具与门）：`pwsh tools/selftest.ps1` 717 项 = 714 passed / 3 failed / 0 skipped，
  3 条红（AT1/AT2/AU2）全部红在缺 `openpyxl`（XLSX 任务的硬依赖，CI 里
  `pip install openpyxl==3.1.5`）；`python tools/stability_probe.py self-test` 38/38、
  `python tools/proc_tree.py --self-test` 7/7、`python tools/terminology.py check --root .`
  drift=0、`python scripts/module_budget.py` 1992 文件 debt=0、`python scripts/test_surface.py`
  绿、`python -I scripts/docs_hygiene.py` rc0、`python scripts/doc_pointers.py` OK、
  `python scripts/sync_handoff_snapshot.py --check` OK。

- **TriVec bulk 数据桥（S+）**：保留 738 条原始 JSONL，新增跨 64 位边界的 30 条向量和 Lean/Rust 万对差分。`bulkBridge_view` 证明的是 Lean 编解码往返；非法双置位与越界均不产生三值，主库实现仍非端到端已证。见 [细化边界与复算](docs/specs/TRIVEC-REFINEMENT.md)。

### Added（trit-build：产物性能回收、证据矩阵与 e-graph 成本模型）

- `truth.csv` / `lookup.c` 渲染改用 `Vec<u8>` 64 KiB 分块；新增 8 变量 CSV / 10 变量 lookup 的块边界单测，分块与一次性输出逐字节相同。
- 大文件缓存 gzip（≥4 MiB）切快速档；12 变量 full 冷构建 Linux 最终 3 次：旧 824 / 805 / 823 ms，新 238 / 232 / 249 ms（中位 **823 → 238 ms**），峰值 **27.5–27.7 → 6.5–6.7 MB**，缓存占盘 **2,065,204 → 3,899,187 B**，普通产物逐字节不变。
- 新增 `artifact_matrix`：3/6/12 变量 × `table`/`direct`/`both` × 冷/热/输出损坏/缓存 blob 损坏；12 变量矩阵标 ignored，最终实测 12.21 s。
- e-graph 新增按根算子的 e-matching 头索引，class ≥512 才启用；8191 nodes / 11060 e-classes 唯一树约 4–9% 提升，触发顺序不变。
- `--cost` 新增 `area`（半单位归一化面积）与 `latency`（门级深度）；`build.json` / `expr.txt` 记录，四种模型均有回算测试。
- 新增 `--compress-text`：输出 `truth.csv.gz` / `lookup.c.gz`，解压后与普通 full 产物逐字节相同；`--verify-c` 与压缩互斥；`--manifest` 的 ternary 任务也透传该开关。
- 验证：`cargo test -p trit-build` 31 个 suite / 260 passed / 3 ignored；12 变量矩阵 `--ignored` 1 passed（12.21 s）；`cargo clippy -p trit-build --all-targets -- -D warnings`、`cargo fmt -p trit-build --check`、module budget（1995/1995）、frontier design + god-object surface、docs hygiene/pointers/model status/test surface 均绿；产物 SHA-256 与旧实现一致。

### Added（trit-gpu：8×4 多形状复核与 split-K 证据）

- `mask2_lab` 新增 `confirm-sweep` / `confirm-sweep-all`（`--shape MxKxN`），
  用 4 个真正独立的子进程按 `AB/BA/BA/AB` 覆盖四个形状；`confirm-duel` 的
  旧默认形状、旧调度和旧 `duel_complete` 字段保留。
- 固定 `main_reuse_r8c4` 增加非默认 `_s2`/`_s4` split-K 变体；只改 K 循环
  边界和原子收尾，`Micro::ALL`、`Kernel` 枚举、`matmul::run` 默认顺序均未改。
- RTX 4060 Ti 四形状 × 四进程：8×4 对 Solo 在 512×4096×512（20/20、
  −11.58%）、512×2048×512（17/20、−6.93%）、1024×1024×1024（20/20、
  −25.81%）通过，256×4096×256（2/20、+7.48%）为负结果。split-K 只在
  512×4096×512 与 256×4096×256 的部分组合通过，按形状白名单 opt-in。
- 4×8 第二次独立进程 16/20、−3.45%；两次都过默认形状门槛，但仍弱于 8×4，
  只作备选。原始 JSONL、汇总表与结论见
  `crates/trit-gpu/RTX-4060TI-MULTISHAPE.md`。
- 验证：`verify-reuse --rtx` 784/0，`verify-reuse-split --rtx` 378/0；
  trit-gpu lib 18/0（1 ignored）、example 14/0（3 ignored）；workspace clippy
  `-D warnings` 绿；module budget 1997/1997、test surface 4202 条/0 拦、
  docs hygiene 绿。workspace test 仅被当前 Windows 账户缺少符号链接特权
  的既有测试挡住，未把跳过写成通过。

### Added（trit-gpu：Mask2 2-POPC 实验与 RTX 形状/换序证据）

- 新增 opt-in `matmul::mask2`：不改变双导轨编码、packers、CPU oracle 和默认
  选核；`mask2.wgsl` 在 shared 中存 `M=pos^n`、`S=neg`，热循环用
  `pc(M_A&M_B) − 2*pc((M_A&M_B)&(S_A^S_B))`，每字对 2 POPC。K16 变体
  （`mask2_k16.wgsl`）把 K 段从 32 字缩到 16 字，shared 从 12,288 B 降到
  6,144 B。
- 新增 `examples/mask2_lab.rs`：逐元素 oracle 对拍、`verify-slabs` 边界/尾字/
  非方阵、硬件筛选、`arith-ab/ba/all`、`qualify-arith` 和 JSONL 计时；新增
  `shape-ab`/`shape-ba`，在 512×4096×512、256×4096×256、512×2048×512、
  1024×1024×1024 四个形状上做相邻配对与完整换序。
- RTX 4060 Ti（Vulkan，驱动 616.92）实测：15 路宽表四次 `main_mask2`
  0.0848–0.0874 ps/MAC；四形状 AB/BA 中 K32 `main_mask2` 0.0915–0.0926
  （512×4096×512）；K16 在三个填充足够的形状上快 2.4–9.4%，但在 128 CTA
  的 256×4096×256 上慢 3.1%，宽表 r1 有 0.1033 离群。文档把 K16 修正为
  “形状/顺序相关的 6 KiB 变体”，不换默认内核。实测表与复现命令见
  `crates/trit-gpu/MASK2.md`。
- 把 `compute_pipeline` / `submit_compute` 从 `bench.rs` 拆到
  `bench/gpu_ops.rs`，避免新增形状 runner 后 `bench.rs` 超模块预算；
  新文件已登记 `scripts/module_budget_baseline.json`，`crate/trit-gpu`
  测试面登记更新到 56。
- 验证：`verify-slabs` 288 exact/0 mismatch；`verify-k16` 144 exact/0
  mismatch；`qualify-arith` 482 行（288 exact / 155 sample / 0 mismatch）；
  K16 6 KiB 显式测试通过；`cargo test --locked --release -p trit-gpu
  --features gpu --lib` 16 passed / 1 ignored，显式 K16 1/1；example 2
  passed / 3 ignored；`--test matmul` 3/3；CPU lib 5/5；`cargo fmt --check`、
  module budget 1968/1968、test surface 4186 条/0 blocking、docs hygiene
  与 terminology 均绿。

### Changed（标准：AGENT-TASK-STANDARD v2，S+/S 起评）

- 把「高智商智能体任务标准」升级为「最强模型任务传输标准（S / S+）」：
  最强模型主任务 **S 起评**；理论突破、Lean/Verus 形式化、跨实现复现、
  跨 ≥3 模块的新抽象 **S+ 起评**；B/C 不得作为最强模型主任务。
- S+ 在 S 的四门槛上追加三条硬门槛：**形式化/不可穷举域的独立 oracle**、
  **复现或 Lean-only 精确缺口声明**、**对抗审查/反例搜索**；七门槛缺一不可。
- 标准不绑定厂商/型号，任务卡不写「给 GPT/Claude/某型号」；级别是任务复杂度，
  不是模型品牌。新增「只紧不松」棘轮：放宽门槛必须单独 RFC + 用户批准。
- 修正失效门禁引用：`docs/specs/FRONTIER.md` 的 `scripts/frontier_gate.py`
  改为实际可执行的 `cargo test -p trit-policy --test frontier_design`。
- 验证：`python -I scripts/docs_hygiene.py` rc0；
  `cargo test -p trit-policy --test frontier_design` **4/4** 通过。

### Added（lean/：Lean 4 验证锚点 trit-formal）

- 新增 `lean/` 验证锚点（Lean 4.36.0 lake 工程）：与 `verus/`（trit-verified）
  同位的**第二套独立证明系统**，交叉核对 `trit-core` 的 K3 / Ł3 / B3 真值表
  （与 `algebra.rs` / `table.rs` 逐格同表），并补上 verus 未覆盖的
  **L-数制层**——平衡三进制求值表示唯一性（`eval_inj`）、全加器单元
  27 格不变式（`cell_correct`）与行波进位加法器端到端正确性
  （`add_correct`，5+7=12、−5−7=−12 内核判定）。另含 9 条负结果
  （K3 排中律/矛盾律/蕴含自反失效、B3 毒值吸收、两套代数分歧点等）。
  零依赖离线 `lake build` 全绿；验证锚点不进 `crates/` 交付，
  主库 `cargo build/test` 不构建它。
- 同锚点追加：单 trit 乘法器 `mulByDigit`——数字位 `{-1,0,+1}` 对乘法
  封闭故**无进位**（`Digit.val_mul` / `eval_mulByDigit`，与加法器的行波
  进位结构对照），移位引理 `eval_shift`（高位添零位 = ×3）。

### Added（任务门禁：S+ 任务卡 lint + 证据包）

- 新增 `scripts/task_card_lint.py`：S 卡四门槛 + 非空验收；S+ 卡强制
  `S-PLUS-*.md`、`## 元数据` 七字段、`## 形式化 / 独立 oracle` 五字段、
  真实验收命令、无 `<...>` / `TODO` 占位符；所有任务卡禁止厂商/型号绑定。
  自带 `--selftest` 与 `--json`，退出码可判。
- 新增 `tools/task_evidence.py`：校验 `trit-task-evidence/1` 证据包——
  任务卡 sha256、每条命令 exit=0、测试数/三门禁、S+ 独立 oracle 与负结果、
  Lean `build_exit=0` / `sorry=false` / axioms、benchmark ≥5 样本且退化 ≤10%、
  artifact 路径与哈希。自带 `--selftest` 与 `--all`。
- 新增 schema：`docs/specs/TASK-CARD.schema.json`、
  `docs/specs/TASK-EVIDENCE.schema.json`；新增 S+ 模板
  `docs/specs/S-PLUS-TASK-TEMPLATE.md` 与门禁说明
  `docs/AGENT-TASK-GATE.md`。
- 新增真实 S+ 样板卡 `docs/specs/S-PLUS-TRIVEC-BRIDGE.md`（TriVec bulk
  Lean ↔ Rust/Verus 语义桥，含覆盖域与细化缺口），不是模板占位。
- `tools/model_router.py call --task-card`：任务卡原文即 prompt，按卡里的
  `role` 路由；回执写入 `task_id` / `task_card_sha256`，并拒绝与 `--prompt`
  或显式冲突 `--role` 同用。S+ 证据包的 `routing` 段必须与
  `role / task_id / task-card sha / prompt sha` 一致，`task_evidence.py`
  会复核；`--all` 同时扫描 `docs/AGENT-TASKS` 与 `docs/specs`。
- `crates/trit-policy/tests/frontier_design.rs` 新增两条测试：
  `task_card_linter_selftest_and_repo_pass`、
  `task_evidence_validator_selftest_and_repo_pass`；`frontier_design` 由 4/4
  提升到 **6/6**；随后新增 `model_router_binds_task_card`，最终 **7/7**。
- `tools/agent_verify.py` 增加链内任务门（`task-card-lint` / `task-evidence`）：
  仓内存在 S/S+ 卡时先跑卡 lint，判定失败在 journal-begin 之前拒绝整链；
  证据包按 `--all` 校验，点名任务时用 `--task-card` + `--task-evidence` 精确绑定，
  `.agent/task.json` 可把当前任务固定到链上。没有跳过任务门的开关。
- 验证：`python -I scripts/task_card_lint.py --root .` rc0；
  `python -I tools/task_evidence.py --all --root .` rc0；
  `python -I tools/agent_verify.py --help` rc0；
- `crates/trit-policy/tests/frontier_design.rs` 新增两条测试：
  `task_card_linter_selftest_and_repo_pass`、
  `task_evidence_validator_selftest_and_repo_pass`；`frontier_design` 由 4/4
  提升到 **6/6**。
- 验证：`python -I scripts/task_card_lint.py --root .` rc0；
  `python -I tools/task_evidence.py --all --root .` rc0；
  `python -I scripts/docs_hygiene.py` rc0。

### Fixed（trit-splat v15：渲染核对齐 Brush 参考口径）

- **去掉按屏幕 σ / 各向异性比例的硬剔 splat**。巨型与细长 splat 在近景、地面和
  背景里是合法几何；旧闸门（σ > 0.6×画面最长边、σ_max/σ_min > 100）会把它们
  整颗删掉，画面上留黑洞。改为**帧尾精确截断**：只有一颗高斯在最近帧像素上的
  峰值 α 仍低于 1/255 才剔除——数学上等价于逐像素 α 截断，不改变可见输出。
- SH 视角色**只做下界钳制**（`max(color, 0)`），不再逐 splat 截到 `[0,1]`；高光
  的 HDR 分量保留到最终 RGB8 落盘。与 Brush rasterizer 的 `max(color, 0)` 一致。
- 中间画布改为 **f32 全程 alpha 合成**，不再每颗 splat 读回 u8、round 后再写；
  逐像素 α 上限 0.999，与 Brush `min(0.999, ...)` 对齐。
- pinhole 雅可比第三列恢复 **15% 画面外余量截断**（Brush
  `calculate_jacobian_clamp_limits` 口径），避免贴边巨型 splat 的协方差发散。
- 背景默认改为 **纯黑**（Brush / gaussian-splatting eval 口径）；`--bg auto`
  仍保留 GT 边界均值，供未训练 PLY、空洞场景或旧对拍使用。默认黑底是**有意的
  输出变更**，不再承诺与 v9 逐字节一致。
- 深度第二遍复用同一份截断后 splat 列表；`raster/render.rs` 拆出 `raster/depth.rs`，
  `splat.rs` 拆出 `splat/color.rs`，模块预算只收紧不抬高。
- 验证：
  - `synthetic-orbit + train-brush-001` 48 帧均值 **31.21 → 36.72 dB（+5.51）**；
    在 Brush `eval_30000` 的 6 个同帧上 **33.267 vs Brush 33.266 dB**。
  - `scan-wasteland` 帧 16：**31.82 vs Brush 31.77 dB**；
    `wasteland-orbit` 帧 16：**29.26 vs Brush 29.20 dB**。
  - 未训练 `init.ply` 帧 16：黑底 12.47 dB，`--bg auto` 14.06 dB（故保留 auto）。
  - 53 lib + 11 bin + 4 集成测试；mutation 15/15 caught；clippy `-D warnings`、
    module budget / alloc guard / test surface / CI integrity 均绿。
- 边界：仍是 CPU painter、编码空间 alpha 合成、逐 splat 中心视深排序；未做
  tile 并行、单遍前向早停、线性光合成或 ICC 感知 intent。

### Added（trit-splat v14：感知色域映射）

- 新增 `color::gamut::map::perceptual`：在目标原色线性 RGB 中以 Rec.709
  亮度为中性轴，按色度比例把超色域颜色收进 `[0,1]`，保持亮度，避免逐通道
  截断造成的偏色。
- 色域转换矩阵后自动调用；默认 `sRGB + raw` 仍走 `is_identity` 早退，保持
  v9 的 48 帧逐字节输出。
- `--saturation` / `--exposure` 等造成的超色域不再硬截断；例如
  `[255,51,0]` 加饱和度 2 后仍保留绿通道，而不是被压成 `[255,11,0]`。
- 边界：这是输出侧近似映射，不是 ICC 感知 intent 的全色域压缩；保持亮度
  与色度方向，但不保证 CIELAB 色相角完全不变。
- 验证：51 lib + 11 bin + 2 集成测试；默认 synthetic-orbit 48 帧与 v9
  SHA256 0 差异；mutation 13/13 caught；clippy `-D warnings` 通过。

### Added（trit-splat v13：PNG ICC 嵌入）

- 新增 `color::icc_profile`：按输出色域与传递函数选择自带紧凑 ICC v4
  matrix/TRC 配置（sRGB、Display P3、Rec.2020），PNG 落盘写入 `iCCP`；
  默认 `srgb + raw` 仍不写 ICC，保持 v9 的 48 帧逐字节输出。
- 非 sRGB 传递函数在 profile 的共享 `rTRC`/`gTRC`/`bTRC` 槽内改写为
  16-byte `curv` gamma：BT.1886 用 2.4，raw 用 1.0；header、colorants、
  `wtpt`、`chad` 不动。Java `ICC_Profile` 可加载。
- sRGB 与 Display P3 的 `iCCP` 为 480 字节，Rec.2020 为 464 字节；
  `--gamut p3 --color-out srgb` 的 profile 与 `DisplayP3-v4.icc` 逐字节一致。
  Rec.2020 + BT.1886 输出仍同时写 cHRM/gAMA 与原色标记。
- 验证：46 lib + 11 bin + 2 集成测试；默认 synthetic-orbit 48 帧与 v9
  SHA256 0 差异；P3/Rec.2020/BT.1886/raw 样例的 `iCCP` 可解压、可被
  Java `ICC_Profile` 读取；mutation 10/10 caught。
- 边界：`Rec.2020 + sRGB` 不是标准 profile 组合，暂不写 ICC，仅保留
  cHRM/gAMA；ICC 只做输出标记，不做输入解释、感知色域映射或跨 profile
  转换。

### Added（trit-splat v12：Rec.2020 输出与 BT.1886）

- `Gamut` 增加 `Rec2020`；sRGB/Rec.709 线性光按矩阵转到 BT.2020 原色（D65 白点），
  PNG 写 cHRM（红 0.708/0.292、绿 0.170/0.797、蓝 0.131/0.046）。
- `ColorSpace` 增加 `Bt1886`（Lb=0 的 gamma 2.4），`--color-in/out` 增 `bt1886`；
  Rec.2020 + BT.1886 输出 PNG 的 gAMA 为 0.41667。
- `splat-render` 的 `--gamut` 增 `rec2020`（兼容 `2020`/`bt2020`）；默认 sRGB 仍恒等，
  真实 synthetic-orbit 48 帧与 v9 逐字节一致。
- 验证：43 lib + 10 bin + 2 集成测试；sRGB 红 (255,0,0) → Rec.2020 线性近似
  (160,18,4)；白仍为 255；Rec.2020 PNG cHRM/gAMA 已被解码器读回。
- 边界：只做 sRGB/Rec.709 → Rec.2020 的单向原色矩阵；未做 P3→Rec.2020、
  色彩适应、ICC 嵌入或感知色域映射（超色域仍按通道截断）。

### Added（trit-splat v11：Display P3 输出色域）

- `color` 增加 `Gamut::{Srgb,DisplayP3}` 与 `ColorConfig::output_gamut`；源原色按
  sRGB/Rec.709 解释，线性光矩阵转换到 Display P3（DCI-P3 原色 + D65 白点）。
- `splat-render` 增 `--gamut srgb|p3`；P3 输出 PNG 写 cHRM 原色与 gAMA
  （`--color-out srgb` 时 0.45455，raw 时 1.0），便于下游识别。
- 默认 sRGB 色域仍走恒等早退，不写额外 PNG chunk；真实 synthetic-orbit 48 帧
  与 v9 逐字节一致。
- 验证：39 lib + 9 bin + 2 集成测试；P3 红从 sRGB (255,0,0) 转成 P3 线性近似
  (210,8,4)；默认输出 48 帧 SHA256 与 v9 0 差异；P3 PNG 的 cHRM/gAMA 已被解码器读回。
- 边界：只做 sRGB/Rec.709 → Display P3 的线性原色矩阵；未做 P3 → sRGB 反向、
  Rec.2020、ICC 嵌入或色域映射（超出 P3 时仍按通道截断）。

### Added（agent 层：TaskSpec 权威验收阈值）

- `TaskSpec` 增加 `#[serde(flatten)] policy: TaskPolicy`，把 `epoch` 与
  `min_assertions` 收进 `TaskPolicy`；`TaskSpec` 保持 4 个顶层字段，旧 JSON
  缺 `min_assertions` 时默认 1，顶层 `epoch` 位置不变。
- `finish` 的 `min_assertions` 改为可选全局下限：有效阈值取
  `max(TaskSpec.policy.min_assertions, 全局下限)`，调用方只能抬高、不能压低
  任务自己的下限；宿主测量与完成闸都按同一有效阈值生成/校验
  `acceptance_digest`。
- 验证：新增任务下限抬高、全局不能压低、全局抬高后回执不匹配、旧 JSON 默认 1
  四例；`finish` CLI 新增任务阈值覆盖回归例；`cargo test -p trit-orch -j 2`
  与 `god_object_surface` 通过。

### Added（agent 工具：capability 动作门接入 sandbox_run 与 subagent_dispatch）

- `sandbox_run.py` 新增 `--capability-policy/--capability-bin/--untrusted-origin`：
  在 policy 预分类后、命令执行前，把 Exec（命令 basename）、Write（profile 非
  read-only）、Network（`--allow-network`）折成 `ActionSpec`，逐条调
  `trit-orch capability`；任一判定不是 `True` 判 `capability-denied` 并不执行，
  回执写 `capability.policy_sha256` 与逐条 decisions。未给策略时行为不变。
- `subagent_dispatch.py` 新增同名三个参数：provider 调用前把 `command` provider
  折成 Exec、HTTP provider 折成 Network（`base_url` host）；拒绝即
  `capability-denied`，不调 provider。`--untrusted-origin` 映射
  `from_untrusted_data`，由策略的 `allow_untrusted_origin` 决定放行。
- 二进制定位顺序：显式参数 / `TRIT_ORCH_BIN` / PATH / `CARGO_TARGET_DIR` / 仓库
  `target/{debug,release}`；找不到或策略不可读都 fail-closed。
- 验证：`sandbox_run --self-test` 47/47（新增放行、拒绝即不执行、二进制缺失、
  策略不可读四例）；`subagent_dispatch --self-test` 27/27（新增 command provider
  放行与拒绝两例）；真实 `trit-orch capability` 端到端：read+exec 策略放行并输出
  `REAL-CAP-OK`，仅 read 策略对 Exec 判 `capability-denied` exit 1。
- 边界：动作级准入不是运行期隔离；策略若给 Write/Network 配目标白名单，sandbox
  因无法预知命令内部目标而保守拒绝。默认未启用，仍需调用方显式传策略。

### Added（trit-orch：完成回执钉住计划 revision 与验收身份）

- `Receipt` 新增 `plan: Option<ReceiptPlan>`（库内 `pub(crate)`，外部经 `with_plan`
  绑定）；`ReceiptPlan { revision, acceptance_digest }`，`acceptance_digest` 对
  `TaskSpec` 的 `serde_json` 字节与 `min_assertions` 一起做 SHA-256。
- 默认 `HostMeasuredOnly` 完成闸逐条 decisive 回执校验 plan：缺失/不符返回
  `receipt_observation_mismatch`，`field=plan|revision|acceptance_digest`；旧 JSON
  缺 plan 不会静默通过。
- `trit-orch finish` 的宿主测量路径在 `measure::run_execution` 用 `snapshot.revision`、
  `TaskSpec` 与本次 `min_assertions` 绑定回执；测量后换阈值会按
  `acceptance_digest` 不符拒绝。显式 `--allow-self-reported` 逃生舱不要求 plan。
- 验证：`finish` 4、`finish_receipts` 3、`receipt_plan` 4、`receipt_threshold` 2；
  `cargo test -p trit-orch` exit 0；`cargo clippy -p trit-orch --all-targets -- -D warnings`
  通过。
- 边界：`acceptance_digest` 绑定 `serde_json` 字节序，不是跨语言规范哈希；阈值仍由
  调用方选择，尚未来自 `TaskSpec`；仍未加 HMAC/签名。

### Added（trit-orch：动作级 capability 内核与目标白名单，第六门）
### Added（trit-splat v10：输出端色彩管理）

- 新增 `color` 模块：`ColorSpace::{Raw,Srgb}`、`ToneMap::{None,Reinhard,Aces}`、
  `ColorConfig`。管线为输入解码（可选）→ 曝光 → 白平衡 → 饱和度 → tone map →
  输出编码（可选）；默认 `raw/raw`、EV=0、无白平衡、饱和度=1、`None` 为恒等。
- 实现 sRGB（IEC 61966-2-1）传递函数、Tanner Helland 色温近似（6500K 中性）、
  Reinhard 与 ACES filmic（Narkowicz 近似）。
- `splat-render` 新增 `--color-in` / `--color-out`、`--exposure EV`、
  `--temperature K`、`--tint`、`--saturation`、`--tone-map`。
- 验证：36 lib + 8 bin + 2 集成测试全绿；真实 synthetic-orbit/init.ply frame 0
  默认输出 SHA256 与 v9 逐字节一致；tint/曝光/tone map 能改动输出，非法
  `--tone-map` 退出码 1。
- 边界：当前做的是输出端 post-process，alpha 合成仍在源空间；v10 本身不做
  P3/Rec.2020 色域转换，Display P3 在 v11 补。

### Added（trit-orch：动作级 capability 内核，第六门）

- `capability` 模块（`crates/trit-orch/src/capability/`）：`ActionClass`
  （read/write/exec/network）+ `CapabilityPolicy`（显式 `allow`、
  `allow_untrusted_origin`、按类别配置的 `allow_targets`）+ `ActionSpec`
  （类别、目标、`from_untrusted_data`）。读放行；写/执行/网络默认拒；类别已授予
  但由不可信数据触发 → `Unknown`（需人确认）；目标白名单精确匹配，缺目标或越界
  一律 `False`，类别未授予时目标不参与判定。`decide` 返回三值 + 理由 + 目标。
- `admit_with_capability`：把 capability 作第六门，与四门 + claim 做 K3 AND；
  任一门 False 一票否决，`Unknown` 保持。
- `trit-orch capability` 子命令：stdin 一份 `{policy, action}`，stdout 回
  `{allow, decision}`；未知动作类别在解析层拒绝。
- 用例：`capability/tests.rs` 12 个单测 + `tests/capability.rs` 9 个集成用例
  + `tests/capability_targets.rs` 3 个目标白名单用例。
- 边界：`tools/context_guard.py` / `sandbox_run.py` / `subagent_dispatch.py`
  的调用面尚未读取该判定；路径规范化/域名小写/通配未做。这仍是策略内核，不是
  端到端防护。
### Added（trit-splat v9：深度输出）

- 渲染核拆成 `raster.rs` 外壳 + `raster/render.rs`；`render` 保持原 RGB 接口，
  新增 `render_with_depth` 返回 `(Frame, Vec<f32>)`。深度为相机空间视深，
  按近→远前向 alpha 合成做加权期望；无覆盖像素为 `+∞`。
- `splat-render` 增 `--depth`（布尔）与 `--depth-max M`（默认 100.0 米）；
  每帧 RGB 旁写 `<stem>.depth.png`，16-bit 灰度，按 `--depth-max` 线性量化，
  背景/超限深度饱和到 65535。
- 深度 pass 仅在 `--depth` 时执行；不开深度时 RGB 路径与 v8 逐字节一致
  （synthetic-orbit/init.ply 全 48 帧 SHA256 对比，0 差异），PSNR 读数不变。
- 新拆 `batch/load.rs`、`batch/slot.rs`、`raster/render.rs`、
  `raster/tests/depth.rs`；模块预算 1760 files、debt=0；测试 28 lib + 8 bin + 2 集成。
- 实测 synthetic-orbit/init.ply frame 0（480×270，`--depth-max 10`）：
  深度范围 4.22–8.98 m，中心 4.79 m；`--depth` 不改变 PSNR（13.26 dB）。

### Added（trit-fmt：Markdown 块级格式化，与 prettier 3.10.1 对拍）

- `trit-fmt` 增 `.md` / `.markdown` 分派：`crates/trit-fmt/src/md/`（`mod/parse/print/table/width`，
  零第三方依赖）。覆盖标题、段落（proseWrap=preserve、硬换行）、围栏（语言紧贴、`~~~` 归一、
  正文含三反引号行时自动加长、未闭合自动补）、缩进代码原样、引用块递归、有序/无序列表
  （标记归一与相邻列表交替、全 1 编号规则）、分隔线（首块 `***`、其余 `---`）、
  GFM 表格（按显示宽度对齐、CJK/emoji 2 列、无竖线行也收）、HTML 块透传。
- 行内只做保守归一：折叠代码段外空白、行内代码去首尾空格、`*x*`→`_x_`、`__x__`→`**x**`
  （开闭符边界不满足时保持原文）。
- 对拍：47 组夹具（`tests/fixtures/markdown/`）与 `npx prettier@3.10.1 --parser markdown`
  逐字节 **DIFF 0**；幂等 0 反例；`cargo test -p trit-fmt --test markdown`。
- 真实语料读数（仓内 199 篇 `.md`）：全部可格式化，**135 篇（67.8%）与 prettier 逐字节一致**；
  不一致类型（围栏内嵌 JSON / 列表懒惰续行 / 跨行行内代码缩进 / 组合 emoji 宽度）已写进
  `docs/specs/FRONTIER-FORMATTER-TASK.md` 负结果表。
- `trit-fmt --parser markdown` 走 stdin；文件模式按扩展名自动分派。
  `crates/trit-fmt/src/bin/trit-fmt.rs` 的用法文本移入 `src/bin/help.txt`（`include_str!`），
  行数 127→102，台账同轮收紧。
### Added（trit-splat v8：批量帧并行渲染）

- `splat-render` 增 `--threads N|auto`（默认 1；`auto`/`0` 取可用并行度）；
  按连续帧块分给工作线程，资产、相机表与 Mip 尺度只读共享，渲染核不变。
- 并行结果按输入帧序汇总，PSNR/JSON 与串行口径一致；单帧/串行路径保持原行为。
- 实测 synthetic-orbit/init.ply 全 48 帧（480×270）：串行 31.36s → 4 线程 7.91s
  （3.97×）；48 张 PNG 的 SHA256 与串行逐字节一致。
- 新拆 `batch/frames.rs`、`batch/metrics.rs`、`batch/parallel.rs`；模块预算
  1756 files、debt=0；bin 测试 8 条。

### Added（trit-splat v7：批量帧渲染 + PSNR 评测）

- `splat-render` 的帧选择扩成 `--frame N|all|a..b|csv`（兼容原 `--frame N`），
  新增 `--frames` 别名；资产只读一次，多帧复用同一高斯集与 Mip 尺度。
- 多帧 `--out` 支持目录（写 `frame_XXXX.png`）或 `{frame}` 模板；单帧保持原路径。
- `Frame::psnr_db`：8bit RGB、MSE 归一化到 [0,1] 的 PSNR；尺寸不一致返回 None，
  逐像素一致返回 +∞。
- `--psnr` 打逐帧/均值；`--psnr-json <path>` 落 JSON（无穷用 `infinite` 标记）；
  `--fail-under <db>` 在均值低于阈值时退出码 3。
- 验证：26 lib + 6 bin + 2 集成测试全绿；synthetic-orbit/init.ply 的 frame 0..3
  读数 13.26 / 13.30 / 13.44 dB，均值 13.33 dB（未训练 init，仅作 CLI 链路 smoke）。

### Changed（trit-splat：拆文件收绿模块预算，纯搬运）

- 按“每文件只减不增”的棘轮拆 5 个超出 v1 上限的文件：`ply/raster/splat` 的
  `mod tests` 移入 `src/<mod>/tests.rs`；`SplatError` 移入 `src/error.rs`
  （`crate::SplatError` re-export 不变）；`splat-render` 的参数取值、SH 裁剪、
  GT 边界均值与 PNG 落盘移入 `src/bin/splat-render/cli.rs`（`#[path]` 接线）。
- 行数：`bin/splat-render.rs` 192→117（上限 133）、`lib.rs` 67→50、
  `ply.rs` 261→167、`raster.rs` 258→171、`splat.rs` 276→208；
  新文件 90/21/93/86/67 行已登记。
- 行为不变：同一 `.spz` 渲染与拆分前逐像素一致（∞ dB）；
  `cargo test -p trit-splat --features png,spz` 23 lib + 2 集成全绿，
  `cargo test --workspace` 全绿，`module_budget.py` 全仓 OK。

### Added（trit-splat v6：.spz 直读）

- `trit-splat` 增 `spz` feature（默认关）：直接读 gaussforge/Brush 交付的 `.spz`，
  省掉回转 PLY 中间步；`splat-render --ply <asset>` 按扩展名分流。
- 解码口径对齐 Brush PLY：scale log、alpha logit、f_dc raw、rotation 转 `[W,X,Y,Z]`、
  SH 系数交错 → channel-major（逐点基址）。两处实测修复：SH 取址漏 `i*K*3`
  （所有点都读第 0 点）；坐标系原先按 RUF 翻转 y/z，最近邻取证表明 gaussforge `.spz`
  保留 Brush 世界系原值，改 RUB 恒等。
- 验证（train-brush-001/scene_30000）：最近邻抽查 16667 点全命中，位置 mean |Δ| 1.17e-4；
  frame_0016 与 gaussforge 回转 PLY 渲染逐像素一致，与源 PLY 渲染 32.96 dB，
  对 GT 27.94 dB（源 PLY 29.48 dB）；scale 差来自 SPZ 对 log-scale 的 [-10,10] 截断。
- 第二资产交叉验证（train-brush-wasteland-001，scan-wasteland frame_0016）：
  与回转 PLY 93.92 dB，与源 PLY 34.72 dB；对 GT 11.80 dB（源 PLY 11.92 dB）。
- 测试 25 条（23 lib + 2 集成），新增 `decodes_brush_ply_semantics_and_per_point_sh`
  用合成 `.spz` 锁 SH 逐点基址、四元数顺序与激活口径。
- `spz 0.0.6` 为可选依赖（feature 关闭不进构建）；Cargo.lock 增 tokio/rayon/clap 等传递项。

### Added（trit-splat：3DGS 泼溅渲染实验层 v1）

- 新 crate `crates/trit-splat`（`publish = false`）：把训练产物 3DGS PLY 用自家
  Rust 渲染出图，不依赖 bevy_gaussian_splatting 等现成件。链路：PLY 头按属性名
  建列映射解析（兼容 gaussforge 回转无 `end_header` 变体）→ nerfstudio
  transforms.json（OPENCV 内参 + OpenGL c2w）→ SH3 视角色（channel-major 索引，
  与 Brush ply 口径一致）→ EWA 投影（Jacobian + 0.3px 膨胀）→ 视深排序 painter
  alpha 合成 → RGB8；`png` feature 后有 `splat-render` CLI。
- **退化 splat 闸门**（`MAX_SCREEN_SIGMA_RATIO=0.3`）：MCM 训练会产生针状巨型
  splat（实测 scan-wasteland 有 266m×14cm、opacity 0.999 的针贴着相机轨道），
  屏幕 σ 全屏覆盖时以近乎满 opacity 盖掉整幅画面；闸门剔除 σ 超过
  0.3×画面最长边者，并留回归测试（`degenerate_giant_splat_does_not_wash_frame`）。
- 测试 24 条全绿（21 lib + 2 集成 + 1 doc）：PLY 解析/无头变体、相机投影
  （+Y 上 vs 图像 v 向下的 − 号）、SH0/SH1、遮挡排序、退化闸门、端到端三色场景。
- 实测：toy（synthetic-orbit）frame_0016 构图与 Brush eval 一致（PSNR 22.59 dB，
  Brush 33.27）；scan-wasteland frame_0016 构图一致（17.55 dB，Brush 31.43）。
  与 Brush 的质量差距（约 10 dB）属 v2 项：Mip-Splatting 尺度下限、tile 级排序
  与 overflow、SH 方向核验、针状 splat 的各向异性处理。
- 牵连：新 crate 无反向依赖者；根 `Cargo.toml` 仅 workspace members 增一行。

### Changed（M1.48：Davidson L6 SVC 20-split 扩展）

- 在 M1.47 的 5 个 split 之外新增 20 个独立 80/20 分层 split（seed
  `201/203/.../239`），只扩展同一格：Davidson L6 SVC f32 的
  `balanced − unweighted` macro-F1。C 每 split 在 f32 fit 上用 5 折
  unweighted accuracy 重选，balanced/unweighted 共用；阈值仍为 `0.0`。
- 结果：20/20 个 point delta 为正，均值 `+4.6509pp`、中位数 `+4.4002pp`、
  范围 `+1.0736~+7.1234pp`；16/20 个 95% CI 低端大于 0，0 个 CI 为负。
  split-level bootstrap 均值 95% CI `[+3.8768,+5.4044]pp`；预注册判为
  `supported`（`supported=true`）。
- 解释：M1.47 的 `+2.1158pp` 是 5-split 低端估计，M1.46 的 `+6.8989pp`
  是单切分高端位置；合并 25 个 split 的描述性均值为 `+4.1439pp`。
  split-level 方向更稳，但仍是单词料、test 重叠、L6 SVC f32 的 recall
  tilt（hate recall `0.682–0.794`、non-hate `0.805–0.827`、accuracy
  `0.801–0.821`，预测正例率 `0.204–0.228`，真实先验 `0.0577`）；
  candidate 线仍关闭。
- 新增 `docs/research/data/wsp-classify-m148-{prereg,splits,raw,primary,verdict}`
  与 `docs/research/scripts/wsp_m148/split_replication.py`；更新
  `WSP-BUDGET-RESULTS.md` §11.48/§12、`WSP-ALT.md`、`WSP-BERT6-RESULTS.md`
  和 `LESSONS.md` #64。

### Changed（M1.47：Davidson L6 SVC 独立 split 稳定性审计）

- 预注册 5 个全新 80/20 分层 split（seed `101/103/107/109/113`），只审计 M1.46 唯一
  5/5 格：Davidson L6 SVC f32 的 `balanced − unweighted` macro-F1。C 在每个 split
  的 f32 fit 上重选，5 折 unweighted accuracy，balanced/unweighted 共用。
- 结果：5/5 点估计为正，均值 `+2.1158pp`（范围 `+0.1662~+3.4049pp`），但只有 1/5 的
  95% CI 低端大于 0；预注册判为 `directional`，`supported=false`。M1.46 原切分的
  `+6.8989pp` 没有被独立切分复现，不能当跨切分稳定增益。
- balanced 仍是 recall tilt：hate recall `0.6958–0.7378`、non-hate recall
  `0.8103–0.8244`、accuracy `0.8043–0.8178`，预测正例率 `0.2056–0.2195`；test
  真实先验 `0.0577`。不升级 candidate。
- 新增 `docs/research/data/wsp-classify-m147-{prereg,splits,raw,primary,verdict}` 与
  `docs/research/scripts/wsp_m147/split_audit.py`；更新 `WSP-BUDGET-RESULTS.md`
  §11.47/§12、`WSP-ALT.md`、`WSP-BERT6-RESULTS.md` 和 `LESSONS.md` #63。
### Changed（第五十八轮：direct 头部、guard 与签名空白压缩）

- `direct/emit.rs`：头部从
  `/* trit-build direct-c kleene vars=a,b,c */` 收成 `/*kleene v=a,b,c*/`。
  代数名和 `v` 的槽位映射仍保留，`trit-build` / `direct-c` 由文件名与函数名承担；
  每个生成物少 25 B。
- `direct/emit/body.rs`：guard 从
  `    if (n < 3u) return 0; /* n<变量数→X */` 收成
  `    if(n<3)return 0;/*X*/`；签名从
  `int8_t trit_direct(const int8_t *v, unsigned n) {` 收成
  `int8_t trit_direct(const int8_t*v,unsigned n){`。两处合计再少 25 B。
- 固定少 50 B：`(a & b) | c` 277→227 B、`((a & b) | c) & (d | e)` 306→256 B、
  `((a => b) <=> (!a | b)) ^ c` 321→271 B、11 变量混合式 417→367 B、
  深链 320→270 B、`(!(a & b)) => (!(c | d))` 293→243 B；
  `!a` / `a <=> 0` 179→129 B；`a & b` 243→193 B；
  `(!a) => (!b)` / `(!a) <=> (!b)` 240→190 B；扇出 `fan3` 337→287 B、
  `fan5` 355→305 B。
- 判据：11 项 `direct_c_size` 预算收紧到 227/256/271/367/270/129/193/129/190/190/243 B；
  `direct_c_fanout` 收紧到 287/305 B。签名断言、`direct.rs` 文档与 `--verify-c`
  驱动器同步到新签名空白（C 只看声明类型，不看空白）。
- 门禁：`cargo test -p trit-build`、clippy、fmt、rustdoc、docs、module budget、
  test surface、alloc guard 与 100 条变异全绿。

### Changed（第五十七轮：direct 单表统一 `T[]`、临时变量改 `int`、头部注释压缩）

- `direct/emit/inline/table.rs`：只用到一张表时也写 `T[]`，不再保留 `T_AND[]` 等原名；
  `Table` 只剩基址，表值总是拼进同一个 `T`。单表单次引用与声明各少 3–6 B，
  单表样例合计少 6–12 B，多表不变。
- `direct/emit/body.rs`：临时变量类型从 `int8_t` 改成更短的 `int`；值域仍是
  `-1/0/1`，返回时隐式收窄回 `int8_t`，语义不变。每个临时变量少 3 B。
- `direct/emit.rs`：生成物头两行注释收成一行
  `/* trit-build direct-c kleene vars=a,b,c */`；guard 注释从
  `/* 入参不足：按 X 处理，fail-closed */` 收成 `/* n<变量数→X */`。中文注释的
  UTF-8 字节省得更多，每个生成物固定少 152 B。
- `direct/verify.rs`：驱动器把 `trit_direct` 声明成 `int`，而定义返回 `int8_t`，
  ABI 不一致属于未定义行为；改成 `int8_t trit_direct(...)`，三代数逐行对拍不再靠
  寄存器残留高位碰巧通过。
- 读数（同机 CLI，K3；整个 `direct.c`）：`(a & b) | c` 429→277 B、
  `((a & b) | c) & (d | e)` 458→306 B、`((a => b) <=> (!a | b)) ^ c` 476→321 B、
  11 变量混合式 569→417 B、深链 472→320 B、`(!(a & b)) => (!(c | d))` 445→293 B；
  单表 `a & b` 403→243 B、`(!a) => (!b)` 398→240 B、`(!a) <=> (!b)` 404→240 B；
  扇出 `fan3` 492→337 B、`fan5` 510→355 B。
- 判据：11 项 `direct_c_size` 预算收紧到 277/306/321/417/320/179/243/179/240/240/293 B；
  `direct_c_fanout` 收紧到 337/355 B，仍锁单条 `int t0=...,t1=` 声明与三代数 81 行
  对拍；`verify_c` 驱动器原型与生成函数签名一致。
- 门禁：`cargo test -p trit-build`、clippy、fmt、rustdoc、docs、module budget、
  test surface、alloc guard 与 100 条变异全绿。

### Changed（第五十六轮：direct 合并运算符表、临时变量单条声明）

- `direct/emit/inline/table.rs`：只用到一张二元表时仍写 `T_AND[]`；用到两张及以上时，
  把各表按固定顺序拼成一个 `T[]`，索引写成 `T[3*l+r+base+4]`。表声明只留一个前缀，
  每个算子的表名缩成 `T`、基址并进常量：两张表起每篇少一份前缀，
  三张表少两份；每次调用再少 2–5 B。
- `direct/emit/body.rs`：临时变量不再一条一句，合并成
  `int8_t t0=...,t1=...;` 一条声明；第一个变量省掉 ` = ` 两个空格，后续每个变量
  从 `    int8_t tN = ` 变成 `,tN=`，固定少 12 B。节点仍按后序初始化，C 的声明符
  顺序保证后面的表达式能读前面的临时变量。
- 新增 `direct/emit/tables.rs` 与 `direct/emit/body/value.rs`，把“用了哪些表”和
  “单个节点右值”从 `render` / 函数体循环里拆出，模块预算不抬高；表达式展开的
  两万层测试移到 `inline/expr/tests.rs`。
- 读数（同机 CLI，K3；整个 `direct.c`）：`(a & b) | c` 469→429 B、
  `((a & b) | c) & (d | e)` 504→458 B、`((a => b) <=> (!a | b)) ^ c` 560→476 B、
  11 变量混合式 665→569 B、深链 522→472 B、`(!(a & b)) => (!(c | d))` 487→445 B；
  单表与无表样例 `!a` / `a & b` / `a <=> 0` / `(!a) => (!b)` / `(!a) <=> (!b)`
  保持 331/403/331/398/404 B。扇出网表 `fan3` 574→492 B、两个共享节点 `fan5`
  610→510 B。
- 判据：`direct_c_size.rs` 六个多表预算收紧；新增 `direct_c_fanout.rs` 锁 `fan3`
  492 B、`fan5` 510 B 与 `int8_t t0=...,t1=...` 单条声明，并在三代数下
  `--verify-c` 81 行全过；`cargo test -p trit-build` 141 单元（140 passed / 1 ignored）
  + 集成全绿；`mutation_check --pkg trit-build` 97/97 caught（新增多表基址错位、
  临时变量不合并两条）；clippy、fmt、rustdoc、docs、module budget、test surface
  与 alloc guard 全绿。

### Changed（第五十五轮：direct 生成 C 词法压缩）

- `direct/emit/format/table.rs`：运算符表声明从 `static const int8_t T_AND[9] = { -1, -1, ..., };`
  改成 `static const int8_t T_AND[]={-1,-1,...};`：省掉显式长度、等号两侧空格、每项前空格与
  末尾逗号，每张表固定少 14 B；表值仍由 `Algebra` 现算，语义不变。
- `direct/emit/body.rs` / `inline/expr.rs`：生成函数参数从 `vars` / `nvars` 缩短为 `v` / `n`
  （C 参数名不是 ABI），变量叶子写 `v[i]`；每次变量引用少 3 B，`n` 的两处各少 4 B。
- `direct/emit/format.rs`：`Not` 直接写 `-expr`，只在子表达式本身以 `-` 开头时补括号，
  避免拼成 `--` 记号；每个存活取反少 2 B。
- 读数（同机 CLI，K3；整个 `direct.c`）：`(a & b) | c` 517→469 B、
  `((a & b) | c) & (d | e)` 558→504 B、混合式 622→560 B、11 变量 753→665 B、
  深链 579→522 B、`a & b` 434→403 B、`(!a) => (!b)` 431→398 B、
  `(!a) <=> (!b)` 435→404 B、`(!(a & b)) => (!(c | d))` 540→487 B、
  `!a` / `a <=> 0` 347→331 B；12 变量 dense 842→739 B、8 变量高复用 753→687 B。
- 判据：`direct_c_size.rs` 11 个预算按新产物收紧；三代数 `--verify-c` 对 11 变量
  （177147 行）、dense（531441 行）、高复用（19683 行）与深链（729 行）全过；
  `cargo test -p trit-build` 141 单元（140 passed / 1 ignored）+ 集成全绿；
  `mutation_check --pkg trit-build` 95/95 caught（新增表值加一、取反丢负号两条）；
  clippy、fmt、rustdoc、docs、module budget、test surface 与 alloc guard 全绿。

### Changed（第五十四轮：direct 表索引化简为 `3*l+r+4`，删除 helper）

- `direct/emit/inline.rs`：二元调用的表索引从 `[(l+1)*3+(r+1)]` 改成 `[3*l+r+4]`；
  两者代数等价，但新式每个展开调用固定少 14 B（括号与两个 `+1` 被吸收）。
  `body.rs` 的语句右值与 `expr.rs` 的根展开共用同一写法，不再按 helper/表索引分叉。
- `direct/emit.rs`：删除 `trit_bin` helper 与双函数体择优。紧凑索引每次调用的固定开销是
  12 B（`T[3*l+r+4]`），helper 调用是 19 B（`trit_bin(T, l, r)`），直接索引恒短 7 B；
  helper 还有约 90 B 声明，任何调用数都无法摊平，旧“按整篇字节数择优”实际总选表索引。
  多调用测试改为断言 21 次调用全部内联、零 `trit_bin`。
- 读数（同机 CLI，K3；整个 `direct.c`）：`(a & b) | c` 545→517 B、
  `((a & b) | c) & (d | e)` 614→558 B、`((a => b) <=> (!a | b)) ^ c` 664→622 B、
  11 变量混合式 893→753 B、深链 649→579 B、`a & b` 448→434 B、
  `(!a) => (!b)` 445→431 B、`(!a) <=> (!b)` 449→435 B、
  `(!(a & b)) => (!(c | d))` 582→540 B；`!a` 347 B、`a <=> 0` 347 B 不变；
  12 变量 dense 样（11 次二元调用）995→841 B、8 变量高复用样（15 次调用）963→753 B。
- 判据：`direct_c_size.rs` 11 个预算按新产物同步收紧（`!a` / `a <=> 0` 保持 347 B）；三代数 `--verify-c` 对 11 变量
  （177147 行）、dense（531441 行）、高复用（19683 行）与深链（729 行）全过；
  `cargo test -p trit-build` 141 单元（140 passed / 1 ignored）+ 集成全绿；
  `mutation_check --pkg trit-build` 93/93 caught（helper 两条变异换成表索引偏移与错表变异）；
  clippy、fmt、rustdoc、docs、module budget、test surface 与 alloc guard 全绿。

### Added（第五十三轮：direct 单用内联取消深度封顶）

- `direct/emit/inline/plan.rs`：删掉 `MAX_INLINE_DEPTH = 3`，凡 `uses == 1` 的非叶子节点
  都沿单用边并进父表达式，直到叶子；扇出/多用节点仍单独落语句，网表扇出不复制。
  每个单用临时语句比它的引用多至少约 20 B，因此全量内联在字节上严格更短，代价是深链和
  密集网变成更长的单条 `return` 表达式。
- 新增 `direct/emit/inline/expr.rs`：内联锥的表达式展开也用显式栈走后序，不再按链长递归；
  两万层单用链的展开测试留在该文件，避免“取消深度封顶”重新引入调用栈崩溃面。
- 读数（同机 CLI，K3；整个 `direct.c`）：深链 `a & (b | (c & (d | (e & f))))`
  669→649 B、dense 12 项 1254→1174 B、高复用 `(a ^ b) | ... | (a ^ i)` 1003→963 B；
  11 变量混合式保持 893 B，其余 fixtures 不变。
- 判据：`direct_c_size.rs` 深链预算收紧到 649 B；深链测试改为断言四层 `And` 全并进
  根返回、零临时语句；新增两万层单用链展开测试；三代数 `--verify-c` 对 11 变量、dense
  与高复用样例全过；`cargo test -p trit-build` 141 单元（140 passed / 1 ignored）+
  全部集成测试通过；`mutation_check --pkg trit-build` 93/93 caught（深度封顶变异替换为
  不下钻子节点变异）。

### Added（第五十二轮：direct 叶子临时变量消除）

- `direct/emit/inline/plan.rs`：变量/常量叶子不再无条件落 `int8_t tN = vars[i];`；变量复用
  ≤5 次直接重写 `vars[i]`，≥6 次保留一条读取（临时语句约 25 B，每次引用省 5 B，
  6 次才回本）。常量叶子总是直接重写。非叶子仍按单用/深度 3 规则内联。
- 读数（同机 CLI，K3；整个 `direct.c`）：11 变量混合式 1093→893 B、深链 689→669 B、
  dense 12 项 1430→1254 B；`(a & b) | c` 545 B、`((a & b) | c) & (d | e)` 614 B、
  混合式 664 B、`!a` 347 B、`a & b` 448 B、`a <=> 0` 347 B、`(!a) => (!b)` 445 B、
  `(!a) <=> (!b)` 449 B、`(!(a & b)) => (!(c | d))` 582 B 不变。
- 判据：`direct_c_size.rs` 的 11 变量与深链预算收紧到 893 / 669 B；新增
  `tests/reuse.rs` 锁住 6 次复用的变量仍只读一次；三代数 `--verify-c` 对 11 变量与
  dense 全过。`cargo test -p trit-build` 140 单元（139 passed / 1 ignored）+ 集成测试通过；
  `mutation_check --pkg trit-build` 94/94 caught（含叶子直写、复用阈值与常量直写变异）。

### Added（第五十一轮：direct 否定对偶化简与精确 helper 选择）

- `direct/fold/simplify/connectives/negated.rs`：`⇒` 右侧为 `F` 时改 `¬左`，两侧都是
  `Not` 时反证内层；`⇔` 任一侧为 `F` 时否定另一侧，两侧都是 `Not` 时去双层取反，
  同一 `Not` 在 Ł3 折成常量 `T`。`is_not_of` 随之迁入，`connectives.rs` 保持 92 行。
- `direct/emit.rs` / `direct/emit/body.rs` / `direct/emit/inline.rs`：二元调用不再按固定
  节点数决定 helper，而是把「共用 `trit_bin`」与「全部展开表索引」两版函数体都渲染，
  按整篇字节数选短者；语句右值在 helperless 版本也走表索引，不再引用不存在的 helper。
- `direct_c_size.rs` 更新为 11 个 fixtures；读数（同机 CLI，K3；整个 `direct.c`）：
  `a <=> 0` 442→347 B、`(!a) <=> (!b)` 455→449 B、`(!a) => (!b)` 445 B、
  `(!(a & b)) => (!(c | d))` 671→582 B；`(a & b) | c` 641→545 B、
  `((a & b) | c) & (d | e)` 696→614 B、混合式 753→664 B、11 变量 1133→1093 B、
  深链 764→689 B。dense 12 项仍选 helper，保持 1430 B；若强推表索引会到 1446 B。
- 判据：`cargo test -p trit-build` 138 单元（137 passed / 1 ignored）+ 全部集成测试通过；
  三种代数穷举否定对偶；`negated.rs` 与 helper 选择均有形状断言；
  `mutation_check --pkg trit-build` 90/90 caught（含 helperless 语句与三条对偶变异）。

### Added（第五十轮：direct 单二元调用展开）

- `direct/emit.rs` / `direct/emit/inline.rs`：统计折叠后的二元节点；全文只有一个二元
  调用时不再生成 `trit_bin` helper，调用点直接展开成
  `T_NAME[(左 + 1) * 3 + (右 + 1)]`。两个及以上调用仍共用 helper；`format.rs`
  承接表与代数名的固定片段。
- `direct_c_size.rs` 增加 `a & b` 预算，覆盖单调用路径；module budget 1684 文件，debt=0。
- 读数（同机 CLI，K3；整个 `direct.c`）：`a & b` 557→448 B、`a | b` 551→442 B、
  `a => b` 555→446 B、`a <=> b` 558→449 B、`a ^ b` 555→446 B；`a & b | c` 仍是
  两个调用，保持 641 B。单调用样例省掉 109 B 的 helper。
- 判据：`cargo test -p trit-build` 130 单元 + 全部集成测试通过；单调用/多调用形状断言
  分别覆盖；三代数 `--verify-c` 单算子与 11 变量 3^11 行逐行一致；
  `mutation_check --pkg trit-build` 86/86 caught。

### Added（第四十九轮：direct 取反去表与字节回归门）

- `direct/emit.rs` / `direct/emit/inline.rs`：`Not` 不再生成 `T_NOT[3]` 与 `trit_not()`，
  直接写一元负号 `-(<子式>)`。依据是三种代数的 `not` 在 `-1/0/1` 上都等价于算术取负
  （`¬F=T`、`¬X=X`、`¬T=F`）；新增 `negation_is_unary_minus_in_every_algebra` 直接断言。
  解析/折叠/CSE 与根节点直返形状不变，`lookup.c` 不受影响。
- 新增 `crates/trit-build/tests/direct_c_size.rs`：六个样例（单用链、扇出、取反、11 变量、
  深链）对 CLI 生成的 `direct.c` 设字节上界，任一变大即失败；新增文件已登记 module budget
  （1683 文件，debt=0）。
- 读数（同机 CLI，K3；整个 `direct.c`）：`!a` 466→348 B、1→0 条临时语句；11 变量混合式
  1251→1133 B、10 条不变；`(a & b) | c`、`((a & b) | c) & (d | e)`、深链和
  `((a => b) <=> (!a | b)) ^ c` 不变（这些式子经 egraph/折叠后没有存活的 `Not`）。
  含存活取反的文件统一少 118 B（`T_NOT` 三字节表 + helper + 空行）。
- 判据：`cargo test -p trit-build` 130 单元 + 全部集成测试通过；新增字节门通过；
  三代数 `--verify-c` 在 11 变量（3^11 = 177147 行）上逐行一致；
  `mutation_check --pkg trit-build` 85/85 caught。
- 边界：只去掉 direct 后端的取反表；三类代数的 `not` 映射相同是这次去表的前提，
  未把二元算子改成手写公式。

### Added（第四十八轮：direct 根节点直返）

- `direct/emit/inline/plan.rs`：根节点也标记为不发射，`direct.c` 直接写成 `return <根表达式>;`，
  不再先落 `tN` 再 `return tN`。其余单用内联规则、深度 3 封顶、扇出节点单独落变量均不变；
  `nvars` 不足仍按 X fail-closed 返回 0。
- 读数（同机，`.tri` 源；字节数为整个 `direct.c`）：`(a & b) | c` 661→641 B、1→0 条临时语句；
  `((a & b) | c) & (d | e)` 716→696 B、1→0 条；`((a => b) <=> (!a | b)) ^ c` 773→753 B、2→1 条；
  11 变量混合式 1273→1251 B、11→10 条；深链 `a & (b | (c & (d | (e & f))))` 784→764 B、3→2 条；
  `!a` 486→466 B、1→0 条。
- 判据：`cargo test -p trit-build` 129 单元 + 全部集成测试通过；既有语句数断言同步改为
  「根不落临时语句」，并增加根 `return` 形状断言；三代数 `--verify-c` 在 11 变量
  （3^11 = 177147 行）上逐行一致；`mutation_check --pkg trit-build` 85/85 caught。
- 边界：只改变根节点的落盘形状，不改变表达式语义、算子表集合与函数入口检查。

### Added（第四十七轮：direct 单用节点递归内联）

- `direct/emit/inline/plan.rs`：内联决策从「只沿 `Not` 的操作数锥」扩成「从每个会发射的
  节点出发」——凡 `uses == 1` 的节点都并进父语句，沿单用操作数最多下钻 3 层。到深度
  边界后该节点自己发射、子树重新计深度；扇出节点（`uses > 1`）仍单独落临时变量，不复制。
  决策逻辑从 `inline.rs` 拆出，`inline.rs` 只留 C 表达式展开。
- 读数（同机，`.tri` 源）：`(a & b) | c` 5→1 条、741→661 B；`((a & b) | c) & (d | e)`
  9→1 条、876→716 B；`((a => b) <=> (!a | b)) ^ c` 6→2 条、853→773 B；11 变量混合式
  17→11 条、1405→1273 B；`a & (b | (c & (d | (e & f))))` 11→3 条、946→784 B。
- 判据：`cargo test -p trit-build` 129 单元 + 全部集成测试通过；新增
  `single_use_binary_tree_collapses_into_root`，并把内联测试拆到 `inline/tests/{tree,fanout,depth}.rs`；
  三代数 `--verify-c` 在 11 变量（3^11 = 177147 行）上逐行一致。
- 边界：深度封顶仍是 3；只消除单用临时变量，不改变算子语义、表集合与 fail-closed 入参检查。
  普通二元树也会塌缩，因此 `direct.c` 的语句数不再等于后序节点数。

### Fixed（第四十六轮：RE 边收割溢出与 TTX3 幽灵级）

- `trit-re/functions/cfg`：x86 `E8`/`E9` 边收割的 `base + index` 改为 `checked_add`，节基址
  贴近 `u64::MAX` 时跳过溢出位置而不是在 debug 构建里 panic（#707）。ARM64 分支已在
  第四十轮硬化，本轮只补齐同族 x86 位点；测试模块拆到 `cfg/tests.rs`，新增
  `edges_from_near_u64_max_are_skipped_not_panicking`。
- `trit-texture/ttx3`：`Ttx3Archive::parse` 在构造视图前调用 `levels::validate_chain`：
  每级复用 `validate_dims`（零尺寸/非法边长在 `tile_grid` 之前拒绝），相邻级尺寸不得增大
  或完全相同，级目录偏移必须等于编码端封闭布局（头部 + 级目录 + 逐级瓦片目录与载荷）。
  因此 `level_count` 谎报时多读出的“级条目”（实际是瓦片目录字节）会在解析期被拒绝，
  不再生成幽灵级（#708）。新增 `tests/ttx3_ghost.rs` 4 条：零尺寸、相同/增大尺寸、
  谎报级数，以及“宽不变、高继续减半”的非方形合法链防误杀。
- 判据：`cargo test -p trit-re -p trit-texture` 137 + 62 单元及全部集成测试通过；
  `clippy -D warnings`、`fmt --check`、`RUSTDOCFLAGS=-D warnings cargo doc`、
  `module_budget`、`test_surface`（3831 条）、`docs_hygiene`、`alloc_guard` 干净；
  `mutation_check --pkg trit-re --pkg trit-texture` 58/58 捕获、0 存活。
- 边界：TTX3 的级目录账本按编码端封闭布局对账；手写档案若故意在尾部追加字节仍可解析，
  但级目录偏移不再能指向任意文件内位置。级链规则只允许“宽或高不增、且不同时相等”，
  覆盖标准减半链与宽先到瓦片下限的链。

### Fixed（第四十五轮：机器入口的资源上界）

- `trit-machines/ca`：`run` / `survey` 返回 `Result`，入口先按 `width/steps` 预算校验；历史格子、
  单次周期扫描、整片 2187 条规则的总扫描量分别设上限。`ca --width 40000 --steps 5000`
  （#704 的 2 亿格历史复现）在分配前报 `规模超限`，不再 OOM。
- `trit-machines/snn`：`Network::random` 改为 `Result`，分配 `size × size` 权重矩阵前检查
  `MAX_NEURONS`；`snn` / `graded` CLI 的 4097 神经元输入在构造前报错（#705 / #706）。
- `trit-data/rewrite_kill`：Windows 夹具超时 2→10s、wrapper 睡眠 10→60s、PID 等待 5→10s。
  本机 Windows GNU 连跑 4 次通过（约 10.5s/次），缓解冷启动时“孙进程 PID 未落盘”的假红。
- 判据：`cargo test -p trit-machines` 24 单元 + 4 CLI + 3 资源上界全过；`clippy -D warnings`、
  `fmt --check`、`module_budget` 干净。
- 边界：超时夹具只在 Windows 上执行，Linux 门禁不覆盖；需 Windows CI 复核。

### Added（第四十四轮：direct 取反锥递归内联）

- `direct/emit/inline.rs`：把取反内联的决策与表达式展开从 `emit.rs` 拆出。`Not` 的操作数单用时
  并进父语句，并沿它的单用操作数继续下钻（从 `Not` 的操作数算起最多 3 层）；命中扇出（被引用
  两次及以上）或超出深度即停，该节点仍单独落临时变量。
- 渲染侧统一用 `inline::expr` 展开操作数：已内联的递归成 C 表达式，未内联的取已发射的 `tN`。
  因此 `Not(Var)` 不再固定「取变量 + 取反」两条，单用时并成 `trit_not(vars[0])` 一条；
  `Not(And(Var, Var))` 也整棵并成一条。内联后临时变量仍连续重编号 `t0..tn`。
- 不内联 `Not` 自身到它的父语句：下钻只发生在 `Not` 的操作数锥内；普通 `And` / `Or` 树即使
  单用也不整树塌缩。
- 读数（K3 / B3，同机对照 main `a6fc77bd`）：单门 `nand g(y,a,b)` 3→1 条、732→692 B
  （B3 731→691 B）；单门 `not g(y,a)` 2→1 条、506→486 B（B3 507→487 B）；`~((a | b) & c)`
  5→1 条、862→782 B（B3 861→781 B）；`a ^ 1'b1` 2→1 条、506→486 B；混合 `nand/nor/xnor`
  网表 9→9 条、1113→1113 B（K3，a/b/c 有扇出，不命中，按 0 收益记账）。
- 判据：三代数 × 5 个样例 `--verify-c` 全过（27/27、9/9、3/3 行）；新增四条渲染判据
  （单用变量、扇出停、深度封顶、三层单用锥一条语句），lib 124→128 passed。

### Added（第四十三轮：direct 渲染内联单用取反子式）

- `direct/emit.rs`：把 `direct.c` 的渲染从 `direct.rs` 拆出。节点仍按后序发语句，但单用取反子式内联：
  `Not(x)` 的 `x` 只被这一处引用、且是二元算子（`∧` / `∨` / `⊕` / `Xor2` / `⇒` / `⇔`）时，子式不再
  单独落临时变量，并成 `trit_not(trit_bin(T_AND, t0, t1))` 一条 C 语句；被多处引用的子式仍单独成变量，
  网表扇出不复制。
- 内联后临时变量重编号为连续 `t0..tn`，产物不留空号；表集合仍按实际出现的算子现算，不新增表。
- 读数（K3 / B3，同机）：混合 `nand/nor/xnor` 网表样例 12→9 条语句、`direct.c` 1203→1113 B
  （K3）、1202→1112 B（B3）；单门 `nand g(y,a,b)` 4→3 条、778→732 B；经德摩根抵消的 nand 链
  7→7 条、835→809 B（语句不变，仅注释变短）；无 `Not` 的中间公共项网表 10→10 条、944→918 B
  （不命中，按 0 收益记账）。
- 边界：只内联 `Not` 的直接子式，不做通用表达式内联或树塌缩；`Not(Var)` / `Not(Const)` 保持独立语句
  （`a ^ 1'b1` 仍是取变量 + 取反两条）。

### Added（第四十二轮：direct 直算常量折叠与恒等式化简）

- `direct/fold.rs`：TTIR 线性 IR 的常量折叠 + 常量传播。操作数全是常量的节点直接按
  `Algebra` 现算成 `Op::Const`，后续引用它的节点继续折；`Xor2` 走
  `GateKind::XorClassic.eval`，不借用 `strong_add` 的表。
- `direct/fold/simplify.rs`：常量驱动的恒等式化简。三种代数通用
  `x ∧ T = x`、`x ∨ F = x`（别名到操作数）、`¬¬x = x`、`x ∧ x = x`、
  `x ∨ x = x`（后两条是幂等律）。K3/Ł3 额外做吸收律 `x ∧ F = F`、`x ∨ T = T`。
  别名通过 `resolve` 表压平，最后 `prune_dead` 统一收孤儿；不碰 `=>` / `<=>` 的常量律
  （K3 与 Ł3 的蕴含表不同）。
- 更正：`∧` / `∨` 在 K3/Ł3 是格序 min/max，`U ∧ U = U`、`U ∨ U = U`，所以幂等律三代数通用；
  Ł3 的强合取 `⊗` 才有 `U ⊗ U = F`，不要与 `∧` 混淆。
- 负结果：B3 的 U 传染，`U ∧ F = U`、`U ∨ T = U`，所以吸收律按代数分派，B3 保留原式；
  `simplify/tests/absorb.rs` 用反例钉住。辅助函数拆到 `simplify/build.rs` 以守行数台账。
- `direct/fold/cse.rs`：化简后再做一遍结构化 CSE，按「算子 + 已重映射子下标」合并；
  交换律算子先排序，合并后暴露的 `x ∧ x` / `x ∨ x` 直接别名。`((a & 1) & b) | (a & b)`
  由 **7→3 条语句**（K3/Ł3/B3 相同），语义与 `trit_eval` 全赋值对拍。
- `direct/fold/simplify/lattice.rs`：格吸收律 `x ∧ (x ∨ y) = x`、`x ∨ (x ∧ y) = x`。
  K3/Ł3 有效；B3 有反例 `F ∧ (F ∨ U) = U`，所以按代数分派、B3 保留原式。
  K3/Ł3 的 `a & (a | b)` 化简后只剩一条取变量语句。
- `direct/fold/simplify/xor2.rs`：`Xor2` 的常量律。按 `GateKind::XorClassic.eval` 的 3×3 表，
  `x ^ 0 = x`、`x ^ 1 = ¬x`、`x ^ X = X` 三代数都成立；`x ^ x` 因 `X ^ X = X` 不化简。
- `direct/fold/simplify/xor.rs`：三值强加 `⊕` 的常量律按代数分派：
  K3/B3 的已知值按合取，做 `x ⊕ T = x`、`x ⊕ U = U`；`x ⊕ F` 不是单位元，保留；
  Ł3 是饱和加法，做 `x ⊕ F = x`、`x ⊕ T = T`、`x ⊕ ¬x = T`；`x ⊕ U` 保留。
- `direct/fold/simplify/negation.rs`：否定归一。`¬¬x = x` 之外，回收
  `¬(¬a ∧ ¬b) = a ∨ b`、`¬(¬a ∨ ¬b) = a ∧ b`；只认两侧操作数都已经取反的形状，
  4 个节点合并成 1 个。单侧取反仍要新建 `Not`，不减少节点，保留原式。
- 判据：德摩根 3 代数 × 3×3 值逐格对拍；`!(!a & !b)` 的线性 IR **6→3 条语句**，
  `direct.c` 631 B，不再注册 `T_NOT`。
- `direct/fold/simplify/{absorb,complement}.rs`：B3 的补元消去
  `x ∧ (¬x ∨ y) = x ∧ y`、`x ∨ (¬x ∧ y) = x ∨ y`。命中后重建 `x ∧ y` / `x ∨ y`，
  不是别名到单个操作数；四种操作数顺序（`¬x` 在左/右、外层在左/右）都认。
  只在 B3 开闸：K3/Ł3 的 `x = U` 反例是 `U ∧ (U ∨ F) = U ≠ U ∧ F = F`、
  `U ∨ (U ∧ T) = U ≠ U ∨ T = T`。判据：B3 3×3 真值表、K3/Ł3 的 IR 逐节点保留、
  正反顺序与渲染面；`a & (!a | b)` 线性 IR **5→3 条**，`direct.c` 636 B，
  不再注册 `T_NOT` / `T_OR`。`simplify.rs` 的 And/Or 分支拆到 `absorb.rs` 只为行数预算，
  规则顺序不变；补元检测单独放 `complement.rs`。
- `direct/fold/simplify/lattice/chain.rs`：格吸收的同算子链传递。K3/Ł3 的
  `x ∧ (x ∨ y ∨ z) = x`、`x ∨ (x ∧ y ∧ z) = x` 不再只认内层直接子节点；
  `Or` 沿 `Or`、`And` 沿 `And` 迭代下钻，遇异算子停手，共享节点用 visited 集去重。
  B3 仍由毒值守卫整条拦下。判据：K3/Ł3 3×3×3 逐格、左右嵌套与对偶、异算子反例；
  `a & (a | b | c)` 线性 IR **6→1 条**、`direct.c` **395 B**、不注册算子表；
  B3 同式仍 **6 条**、**806 B**，保留 `T_AND` / `T_OR`。
- `direct/fold/cse/factor.rs`：反向分配提取公因子
  `(a ∧ b) ∨ (a ∧ c) = a ∧ (b ∨ c)`、`(a ∨ b) ∧ (a ∨ c) = a ∨ (b ∧ c)`。
  `∧` / `∨` 在三种代数下都是分配格，不依赖 `¬` 或排中律；只认两侧同算子节点里
  直接相同的操作数，子式里埋着的公因子不猜。CSE 先用一遍合并同构节点，再提取、
  再压平新建的内层链。判据：三代数全赋值对拍、公因子在左/右操作数与对偶形状、
  异算子/不相交反例；`(a & b) | (a & c)` 线性 IR **6→5 条**、`direct.c` **767 B**；
  B3 同式 5 条、**766 B**，仍保留 `T_AND` / `T_OR`。
- `direct/fold/negchain.rs`：德摩根链归一。`¬(¬a ∧ ¬b ∧ ¬c) = a ∨ b ∨ c`、对偶式落
  `And` 链；只在 `Not` 直接盖住同算子链且每个叶子都是 `Not` 时命中，任一叶子不是
  `Not` 就整棵保留。这一步在恒等式化简之前跑，否则内层 `And(¬a, ¬b)` 会先被收成
  `Or(a, b)`，外层就看不出原链。三代数 3×3×3 逐格对拍；`!(!a & !b & !c)` 线性 IR
  **9→5 条**、`direct.c` **698 B**（K3）/ **699 B**（B3），不注册 `T_NOT`；B3 的
  `U` 组合仍逐格相等。
- `direct/fold/simplify/absorb.rs`：B3 毒值吸收 `x ∧ X = X`、`x ∨ X = X`。`U` 在 B3
  沾上即传染；K3 的 `F ∧ U = F`、Ł3 的 `F ∧ U = F` / `T ∨ U = T` 都保留原式，所以只
  在 B3 开闸。`a & X` / `a | X` 在 B3 从 3 条语句塌成一条 `Const`、`direct.c` **386 B**、
  不注册 `T_AND` / `T_OR`；K3 同式仍是 3 条语句（**629 B** / **623 B**）。判据：三代数
  形状对拍，K3/Ł3 反例钉住。
- `direct/fold/simplify/negation.rs`：`Not(Const)` 在化简内即时折成 `Const`，让父节点本遍
  就看到这个常量；否则父节点已经错过 B3 毒值吸收。B3 网表 `(~(a & 1'bx)) & b` 从
  **3 条语句 / 550 B / `T_AND`** 收成 **1 条 `Const` / 308 B / 不注册表**；K3/Ł3 同式仍
  6 条（758 B / 763 B），保留 `T_AND` + `T_NOT`；三种代数 `--verify-c` 均 9/9 行。
  独立的 `refold` pass 因此没有剩余职责，已删除，管线回到 `simplify → CSE`；`de_morgan`
  辅助拆到 `negation/de_morgan.rs` 只为守行数台账，德摩根行为不变。
- `direct/verify.rs`：`--verify-c` 支持相对 `--out`。原先把相对的
  `out_dir/direct_check` 传给已设 `current_dir(out_dir)` 的 `Command`，会再拼一次
  目录而报 `No such file`；现在先 `canonicalize` 输出目录，回归判据
  `direct_c.rs::verify_c_accepts_a_relative_out_dir`。
- `direct/fold/cse/assoc.rs`：`And` / `Or` 的结合链规范化。把嵌套的同一算子展平成叶子、
  去重、按 IR 下标排序，再重建为左深链；`((a & c) & b) | (a & (b & c))` 的线性 IR **8→5 条**，
  `direct.c` 705 B，只注册 `T_AND`；镜像但叶子顺序不同的
  `((b & c) & a) | (a & (b & c))` 也归一到同一条链。交换律、结合律与幂等律在三种代数下都成立。
- `direct/fold/cse/xorchain.rs`：`Xor2`（Verilog 经典异或）的结合链共享。展平嵌套链、按 IR 下标
  排序、重建左深链并共享前缀；**不做幂等去重**，因为 `x ^ x` 在 `x = U` 时仍是 `U`，不是 `F`。
  展平时记录已展开的内部节点，`Xor2(y, y)` 里的 `y` 不会被展开两次。镜像链
  `((a ^ b) ^ c) ^ (a ^ (b ^ c))` 从 **8→6 条语句**、`direct.c` **751→667 B**（K3），
  B3 同式 **752→668 B**；三代数 `--verify-c` 均 27/27。为守行数，CSE 的单遍循环抽到 `cse/pass.rs`。
- `direct/fold/simplify/connectives.rs`：`⇒` / `⇔` 的常量律按代数分派：
  K3/Ł3 做 `x ⇒ T = T`、`F ⇒ x = T`；三代数共用 `T ⇒ x = x`、`x ⇔ T = x`；
  Ł3 额外 `x ⇒ x = T`、`x ⇔ x = T`，K3/B3 额外 `x ⇒ ¬x = ¬x`、`¬x ⇒ x = x`、
  `x ⇔ X = X`。B3 的 `X ⇒ T`、`F ⇒ X` 返回 `X`，保留原式。
- 判据：`⇒` / `⇔` 的 3×3 表逐格对拍；K3/Ł3 的 `x ⇒ T`、`F ⇒ x` 落成一条 `Const`，
  B3 在 `X ⇒ T`、`F ⇒ X` 上保留 `T_IMPL`；Ł3 的 `x ⇒ x` / `x ⇔ x` 塌成 `Const`，
  K3/B3 保留原式；`x ⇔ U` 在 K3/B3 落成 `Const U`，Ł3 保留 `T_EQUIV`。
- 判据：`⊕` 的 3×3 表逐格对拍；K3/B3 的 `x ⊕ T = x`、`x ⊕ X = X` 落成别名/常量，
  `x ⊕ F` 保留 `T_XOR`；Ł3 的 `x ⊕ F = x`、`x ⊕ T = T`、`x ⊕ ¬x = T` 落成别名/常量，
  变量 `x ⊕ X` 保留 `T_XOR`。渲染面 `a ^ 0` 在 K3 保留 `T_XOR`，在 Ł3 只剩一条取变量语句。
- 判据：全常量树（`((1 & X) | !0) <=> (X => 0)`）在 K3/Ł3/B3 下都塌成 **一条 `Const`**，
  生成物只有一条语句且不注册 `T_NOT` / `T_AND` 等算子表；混合树折叠前后对 3^n 全赋值
  与 `trit_eval` 一致；`Xor2` 的 3×3 常量表逐格与 `GateKind::XorClassic` 一致。
- 读数：同一 3 输入 Verilog 网表（`assign z = 1'b1 & 1'b0`）**16→14→12 条语句、
  1331→1267→1203 B**（K3，折叠后接恒等式化简）；K3/Ł3 的 `a & 0` / `a | 1`
  只剩一条常量语句，B3 仍保留 `T_AND` / `T_OR`；`a & a` / `a | a` 在三种代数下
  都只剩一条取变量语句。12 变量 `direct --verify-c` 折叠前后
  `direct.c` 同为 1418 B，531,441/531,441 行通过，墙钟 0.42→0.41 s、RSS 46172→46124 KB
  （变量表达式不产常量节点）。
- `BUILD_VERSION` 7 → 25：折叠、代数分派吸收律、幂等律、格吸收律（含同算子链传递）、
  公因子提取、B3 补元消去、B3 毒值吸收、化简内常量否定、`Xor2` 常量律与结合链、
  `⇒`/`⇔` 常量律、`⊕` 常量律、否定归一、德摩根链归一、结合链规范化与 CSE 都会改变
  `direct.c` 的语句数，旧缓存失效。
- 文档：`docs/reference/TERNARY-TOOLCHAIN.md` 更新直算架构行、实测行与边界。

诚实边界：折叠/化简只减少常量与单位元节点，不做代数恒等式全集、不重排算子；Verilog 侧
同样只覆盖组合子集与单一选中输出，`Xor2` 做常量律与结合链共享，不去重、不做 `x ^ x`；`⇒`/`⇔` 不做
`x ⇒ F = ¬x` 这类不减少节点的重写；`⊕` 只做单位元/吸收元，不做 `x ⊕ x`；二元德摩根
只回收两侧都已取反的形状，三叶以上的链在化简前单独归一，但要求每个叶子都已经是
`Not`，不猜子式里含取反；结合链规范化只做 `∧` / `∨`，不把 `⊕` / `^` / `⇔`
当成可结合的算子；B3 的 `U` 只在 `∧` / `∨` 上直接吸收成 `X`，其他算子不把 `X`
当普通常量推广；化简内只把 `Not(Const)` 折成常量，不把变量揣成常量，也不推广 `U`。

### Added（第四十一轮：direct 后端支持 Verilog 网表）

- `direct.c` 不再只接 `.tri` 表达式：`.v` 组合网表也能 `--backend direct|both`。
  新链路从选中输出反向 DFS，只降扇入锥（未选中的输出与不可达门不进 IR）；
  同名信号只降一次（网表扇出 → 一个临时变量）。
- 门型落到已有算子：`NAND/NOR` = `Not(And/Or)`、`BUF` 直接别名到输入、
  `XOR2`（Verilog `^` / `xnor` 的经典异或）单独成 `Op::Xor2`，
  表由 `GateKind::eval` 现算，和 `trit-circuit` 仿真同一口径。
- 线性 IR 拆到 `direct/ir.rs`（两条 lowering 共用）；`direct.rs` 只留渲染与表，
  `--verify-c` 的宿主编译器调用拆到 `direct/verify.rs`；网表 lowering 在
  `direct/netlist.rs`，产物分发在 `artifacts/`（`lookup.c` 独立成 `artifacts/lookup.rs`）。
- 测试：`direct_c_verilog.rs` 钉产物形状；Unix 上 K3/Ł3/B3 三种代数各
  **27/27 行**用 cc 编译 `direct.c` 与 `truth.csv` 逐行对拍；网表单测 5 条
  （Buf 别名、`Xor2` 形状、只降选中输出、重复驱动/未驱动报错）。`trit-build` 单测 48 条全绿。
- `BUILD_VERSION` 6 → 7：`direct.c` 的产物面变了（新增 Verilog 链路），旧缓存失效。
- 文档：`docs/reference/TERNARY-TOOLCHAIN.md` 更新直算行与未验证清单。

诚实边界：仍只覆盖组合逻辑与单一选中输出；没有综合、时序/面积收敛与门级优化。

### Changed（M1.46：fit-balanced prior-free 决策规则）

- 预注册 `data/wsp-classify-m146-prereg.json`（commit `f6a6264`，
  C 选择澄清 `49a7427`）后，只用 fit 标签估
  `class_weight="balanced"`，固定默认阈值（logreg 0.5 / LinearSVC 0），
  在 HateXplain、TweetEval/hate、Davidson 三个语料上复用
  M1.41/M1.42/M1.45 的 L12 `f32/R12`、L6 `f32/rescan` embedding，
  比较 `balanced f32 − unweighted f32` 的 macro-F1。C 仍由 f32
  fit 内 5 折 unweighted accuracy 在 seed 7 选一次，所有
  seed/rule/arm 共用。
- Primary：12 个 cell 只有 Davidson L6 SVC 过 5/5
  （macro-F1 `+6.8989pp`，平均 CI `[+4.054,+9.624]pp`），总计
  **1/12 supported**；HateXplain `0/4`、TweetEval `0/4`、
  Davidson `1/4`，远低于 `≥10/12` 且每语料 `≥3/4` 的门槛。
  TweetEval 四个 CI 全负（`−3.8939~−4.8729pp`），HateXplain
  四个点估计全负但 CI 跨 0，Davidson L12 logreg 4/5 负 CI。
- Secondary：balanced 在 12 个 f32 cell 上稳定提高 hate recall
  `+3.4~+68.1pp`、提高预测正例率 `+5.8~+21.0pp`，同时降低
  non-hate recall `−7.4~−18.1pp`、accuracy `−2.7~−13.4pp`；
  macro-F1 只有 Davidson 3 个 cell 点正，HateXplain/TweetEval
  9 个全负。Davidson 预测正例率 `0.214–0.217`，真实先验
  `0.0575`。**这是 recall tilt，不是 macro-F1 改进，也不是校准；
  candidate 线保持关闭。** 量化臂在 balanced 下 macro-F1
  `quant−f32` 只有 3/12 个点正，未被救回。
- 新增 `docs/research/scripts/wsp_m146/balanced_probe.py`、
  `merge_results.py`，以及 `data/wsp-classify-m146-raw.tsv`
  （240 行、15 列）、`-compare.tsv`（300 行、18 列）、
  `-primary.tsv`（12 行、9 列）、`-summary.tsv`（48 行、13 列）、
  `-rule-delta.tsv`（60 行、9 列）、`-arm-delta.tsv`（48 行、9 列）、
  `-verdict.json`。详见 `WSP-BUDGET-RESULTS.md` §11.46。
- Post-run 审计：driver 的 5 个 `SEEDS` 只进入 bootstrap RNG，
  分类器 `random_state` 固定 7，12 个 cell 的 5 行 raw 指标逐位
  相同；`5/5` 是同一组预测的 5 次 bootstrap，不是 5 次独立拟合。
  唯一 5/5 格只能算单个显著比较，不能当独立 confirmatory；整体
  `not_supported` 判决不受影响。

### Changed（M1.45：Davidson 第三 hate 语料）

- 预注册 `data/wsp-classify-m145-prereg.json`（commit `d1810448`）后，
  把 Davidson et al. 2017 作为第三个 hate 语料做 descriptive transport。
  原始 `24,783` 行；binary 映射 `hate -> 1`、`offensive+neither -> 0`；
  去重 1 行、去 TweetEval/HateXplain 重叠 1 行；固定 stratified 80/20
  `random_state=7`，fit `19,825`（`18,681/1,144`）、test `4,956`
  （`4,671/285`），fit prior `0.057704918`、test prior
  `0.057506053`。SHA256
  `FCB8BC7C68120AE4AF04A5B9ACD58585513EDE11E1548EBF36A5C2040B6F6281`。
- default 阈值（logreg 0.5 / SVC 0）下，Primary accuracy
  `arm−f32`：L12 logreg `−0.0202pp`、L12 SVC `+0.1211pp`、
  L6 logreg `−0.0202pp`、L6 SVC `−0.0605pp`；**四个 family 全部
  0/5 正 CI**。macro-F1 点估计三负一微负（`−1.1665/−0.0192/
  −1.2288/−0.9570pp`）。
- 绝对 accuracy `0.942–0.945`，但预测正例率仅 `0.38–2.08%`，
  hate recall `3.9–20.0%`，macro-F1 `0.52–0.63`；test 真实 hate
  率 `5.75%`。**accuracy 被 94% 多数类撑高，第三语料仍不能升级
  R12/rescan；default 阈值下的 accuracy 不能单独当保真证据。**
- 新增 `docs/research/scripts/wsp_m145/prepare_davidson.py`、
  `run_encode.ps1`、`davidson_probe.py`，以及
  `data/wsp-classify-m145-prepare-summary.json`、`-raw.tsv`
  （40 行、11 列）、`-compare.tsv`（40 行、14 列）、`-primary.tsv`
  （4 行、7 列）。详见 `WSP-BUDGET-RESULTS.md` §11.45。

### Changed（M1.43：HateXplain 三分类探索）

- 在 M1.40 的同一批 HateXplain 清洗行与 embedding 上，只把二分类头换成
  三分类：fit `7,011 normal / 5,336 hate / 4,923 offensive`，test
  `777/594/547`；映射 `normal=0, hatespeech=1, offensive=2`。预注册
  `data/wsp-classify-m143-prereg.json`（commit `3af46565`），
  exploratory、不设 candidate verdict。
- Primary（test 三分类 accuracy，`arm − f32`，10k paired bootstrap）：
  L12 logreg `+0.1564pp`、L12 SVC `−0.3233pp`、L6 logreg
  `+0.4692pp`、L6 SVC `+0.0730pp`；**四个 family 全部 0/5 正 CI**。
- 绝对 accuracy：L12 `0.651199`（R12 `0.652763`）、L12 SVC
  `0.649948`（R12 `0.646715`）、L6 `0.651721`（rescan `0.656413`）、
  L6 SVC `0.648697`（rescan `0.649426`）。macro-F1 分别为
  `−0.1668pp`、`−0.5666pp`、`+0.4505pp`、`−0.0193pp`。
- `offensive` recall 只有 `0.354–0.426`，是主要错误来源；binary 的
  `0.82` 主要来自 normal-vs-rest，不是 hate/offensive 细边界。
  **三分类只作 exploratory，不能升级 R12/rescan。**
- 新增 `docs/research/scripts/wsp_m143/three_class.py`、`merge_chunks.py`，
  以及 `data/wsp-classify-m143-raw.tsv`（40 行、12 列）、
  `-compare.tsv`（40 行、14 列）、`-primary.tsv`（4 行、7 列）。
  详见 `WSP-BUDGET-RESULTS.md` §11.43。

### Changed（M1.44：静态字节–质量 Pareto）

- 把已发布的 actual artifact bytes 与 corrected true-f32 任务读数拼成
  7 个指标的 Pareto 表：STS Pearson/Spearman、SciFact MRR@10/nDCG@10、
  SST-2 accuracy、CoLA macro-F1、TweetEval-hate accuracy。分类只用
  logreg，避免混 probe；不做新编码。
- 成本：L12 f32 `84,934,656 B`、int3/R12 `10,782,720 B`、int4
  `13,436,928 B`；L6 f32 `42,467,328 B`、int3/rescan `5,391,360 B`、
  int4 `6,718,464 B`。int3/R12 是 f32 工件字节的 `12.69%`，int4 是
  `15.82%`；这是工件字节比，不是 bit 比或延迟比。
- 没有跨任务统一 winner：L12 STS Spearman 的 `R12` 在 10.78MB 上
  `0.835411`，支配 f32/int4；L12 CoLA 的 `int4` 支配 f32
  （`0.561151` vs `0.548644`）；L6 STS 的 `rescan` 在 5.39MB 上
  `0.831304` 支配 f32；L6 Hate 的 `int3` 在 5.39MB 上 `0.550475`
  支配 f32；L6 SciFact 的 `int4` 为 `0.573827`，高于 f32。
- 新增 `docs/research/scripts/wsp_m144/cost_pareto.py`、
  `data/wsp-classify-m144-pareto.tsv`（56 行、9 列）。详见
  `WSP-BUDGET-RESULTS.md` §11.44。

### Changed（M1.41/M1.42：域感知先验与 fit-only 阈值搬运）

- M1.41 在 HateXplain 官方 `train+val`/`test` 上预注册比较
  `global_test_prior` 与 `domain_test_prior`（按 Gab/Twitter 拆先验），
  另加两个 OOF fit 阈值。fit 域先验 Gab `0.501594`、Twitter
  `0.078479`；test `0.497110/0.088636`。5 seeds、2 probes、L12/L6，
  仍冻结编码器，C 只由 f32 fit 内 5 折选。
- M1.41 primary（`domain_test − global_test` overall accuracy）：
  L12 logreg **5/5**（`+0.7821pp`）、L12 SVC **5/5**
  （`+0.6569pp`）、L6 logreg **4/5**（`+0.6361pp`）supported；
  L6 SVC **0/5**（`+0.3650pp`）rejected。域感知阈值相对 global 有效，
  但绝对 accuracy 仍低于 default：`0.8154/0.8161`（L12）、
  `0.8179/0.8144`（L6）vs `0.8233/0.8216`、`0.8227/0.8229`。
  正例率 `0.3076` 几乎精确匹配 test 先验 `0.3097`，accuracy 仍更低：
  **匹配先验不等于更优阈值。**
- M1.42 在 TweetEval/hate（fit `8,985`、test `2,734`）上把
  `target_prior` 换成 fit OOF 分位点。Primary（`global_fit_prior`
  下 arm−f32）：L12 logreg **0/5**（`−1.7703pp`）、L12 SVC **0/5**
  （`−1.5947pp`）、L6 logreg **0/5**（`+0.0219pp`）、L6 SVC
  **1/5**（`+0.5779pp`），四个 family 全部 `not_retained`。
  同脚本 `global_test_prior` 仍复现 M1.38 方向：L12
  `+1.8288/+1.6825pp`、L6 `+2.8676/+2.5457pp`。
- fit-only 阈值没有搬运先验：f32 预测正例率 `0.761–0.795`，
  而 test 真实 hate 率约 `0.421`；absolute accuracy 比 test-prior
  低 `7.3–11.0pp`。**M1.38 的 target_prior rescue 是 test 分数
  分位点现象，不是可部署协议；candidate 线到此收口。**
- 新增 `docs/research/scripts/wsp_m141/domain_prior.py`、
  `wsp_m142/fit_only_threshold.py`，以及 `data/wsp-classify-m141-*`
  （raw 1,200 行、compare 1,500 行、summary 240 行、compare-summary
  300 行、primary 4 行）与 `data/wsp-classify-m142-*`（raw 240 行、
  compare 300 行、primary 4 行）。详见 `WSP-BUDGET-RESULTS.md`
  §11.41/§11.42。

### Changed（M1.40：HateXplain 第二个 hate 语料的预注册 confirmatory）

- 在 HateXplain 官方 `train+val`/`test` 上预注册复验 M1.38/M1.39 的
  L12 `R12` 与 L6 `rescan`。清洗后 fit `17,270`、test `1,918`；
  primary 是 `hatespeech=1`、`normal+offensive=0`，test 先验 `0.309698`。
  仍冻结编码器、只训练线性 probe；C 只由 f32 的 fit 内 5 折选，量化臂
  共用；target_prior 只用未标注 test 分数。
- Primary accuracy（full test、matched-C、5 seeds `7/13/19/31/43`）：
  L12 `R12` logreg **0/5**（`+0.1043pp`）、SVC **0/5**（`−0.2920pp`）；
  L6 `rescan` logreg **0/5**（`−0.1043pp`）、SVC **0/5**（`+0.3545pp`）。
  两个候选都被预注册判据判为 **rejected**；macro-F1 和 default 0.5
  也全部 0/5，所有 CI 都跨 0。
- target_prior 在该语料上没有绝对增益：f32 accuracy 从 default 的
  `0.823` 降到 `0.808/0.811`，量化臂也降 `0.80–1.09pp`；预测正例率
  从 `0.2388–0.2607` 抬到 `0.3092`。半分割诊断 8 个 cell 全部 0 正，
  方向仍翻符号。
- 判决：**M1.38/M1.39 的 `+1.6~+2.8pp` 没有跨语料复现；`R12` 和
  `rescan` 都不能升级，target_prior 也不能当默认协议。HateXplain
  test 有 54% Gab、`offensive→0` 映射，是外部边界；但“没有复现”
  是明确结论。**
- 新增 `docs/research/scripts/wsp_m140/prepare_hatexplain.py`、
  `make_chunk_inputs.py`、`hatexplain_target_prior.py`，以及
  `data/wsp-classify-m140-prereg.json`、`-prepare-summary.json`、
  `-raw.tsv`（160 行、20 列）、`-summary.tsv`（32 行、15 列）、
  `-primary.tsv`（4 行、8 列）、`-split-half.tsv`（40 行、12 列）、
  `-vs-default.tsv`（20 行、12 列）。

### Changed（M1.39：Hate 目标先验的预注册半分割 confirmatory）

- 在既有 TweetEval/hate 官方 test 上预注册 50/50 标签分层半分割
  （split seed `101`，预注册文件先于结果提交）。一半 test 分数只用于
  target_prior 校准，另一半标签只用于评估，双向交叉；5 seeds
  `7/13/19/31/43` × 2 probes × 4 臂 × 2 规则（default / target_prior）。
  仍冻结编码器、只训练线性 probe；C 只由真 f32 的 train 内 5 折选。
- Primary accuracy：L12 `R12` logreg 5/10 正 CI（`+1.9020pp`）、
  SVC 4/10（`+1.6167pp`），均 inconclusive；L6 `rescan` logreg
  10/10（`+2.8237pp`）confirmed、SVC 7/10（`+2.4506pp`）
  inconclusive。Macro-F1 次要口径：L12 `R12` 5/10、4/10；L6
  `rescan` 两 probe 均 10/10（`+2.8345/+2.5372pp`）。
- Default 0.5 下 L12 `R12` 仍是 0 正 / 5 负 / 5 跨（logreg
  `−1.3533pp`、SVC `−1.4411pp`）；L6 `rescan` logreg `+1.0534pp`
  （4 正）、SVC `+0.6072pp`（0 正）。target_prior 相对 default
  分别抬 `+3.26/+3.06pp` 与 `+1.77/+1.84pp`。
- 判决：**半分割没有确认 `R12`，它仍是 Hate-only、target_prior
  条件下的候选；`rescan` 只在 L6 primary 的 logreg accuracy 上
  confirmed，SVC accuracy 未过线但 macro-F1 10/10。target_prior
  仍是 transductive exploratory，不是默认协议。半分割只分开校准
  分数与评估标签，没有换语料；不能替代第二个 hate 数据集的独立
  confirmatory。**
- 新增 `docs/research/scripts/wsp_m139/split_half_confirm.py`，以及
  `data/wsp-classify-m139-prereg.json`、`-split.tsv`、`-raw.tsv`
  （240 行）、`-summary.tsv`（24 行）、`-primary.tsv`（4 行）、
  `-raw-macro.tsv`（240 行）、`-summary-macro.tsv`（24 行）。

### Changed（M1.38：Hate 域/阈值分解与目标先验阈值复验）

- 对 Hate 的 20–22pp 差距做三组拆分：train/test 文本域分类器、
  token 长度分桶、目标先验阈值；再把同一阈值规则套到 M1.35 的
  全部 36 个 matched-C 比较。仍冻结编码器，只训练线性 probe。
- 域分类器（词 1–2 gram TF-IDF，5 折内重拟合）：Hate AUC `0.921051`、
  acc `0.853400`；SST-2 `0.490853/0.648095`；CoLA `0.686817/0.807380`。
  Hate 的长度单特征 AUC 只有 `0.561306`；test `>64` token 占 `12.77%`
  （train `4.50%`），但 f32 的 `>64` 与 `≤64` 准确率只差 `1.12pp`。
  **长度/截断不是 20pp 主因，文本域迁移才是。**
- f32 logreg（C=1）Hate test：L12 默认 0.5 `0.574250`、预测正例率
  `0.734089`；target-prior（目标分数分位匹配 train 先验 `0.420812`，
  不用 test 标签）`0.634236`、预测正例率 `0.420995`（回收 `6.00pp`）。
  L6 默认 `0.546086`、预测正例 `0.750549`；target-prior `0.633504`
  （回收 `8.74pp`）。校准后仍差 L12 `12.97pp`、L6 `11.77pp`。
  `test_prior`/`oracle` 用 test 标签，仅诊断（`0.635699/0.645208`、
  `0.634967/0.646306`）。
- 双向迁移：Hate L12 train OOF `0.771998`、test 内部 `0.763934`、
  train→test `0.574250`、test→train `0.623484`；L6 为
  `0.762671/0.751205/0.546086/0.614135`。两个方向都远低于 in-domain，
  不是单一方向标签错位。
- 全臂复验：36 个比较、5 seed、180 CI。默认阈值 **0 正 / 41 负 /
  139 跨**，36 个比较 0 个出现正 CI，与 M1.35 一致；target_prior
  **23 正 / 30 负 / 127 跨**，6 个比较出现正 CI，全部在 Hate，SST-2/
  CoLA 仍 0 正。default→target 为 `6 gain / 30 same / 0 loss`。
- 6 个正比较：Hate L12 `R12` logreg 5/5（`+1.83pp`）、SVC 4/5；
  Hate L6 `rescan` logreg 5/5（`+2.72pp`）、SVC 5/5（`+2.55pp`）；
  Hate L6 `int4` SVC 3/5（`+1.10pp`）、`int3` logreg 1/5
  （`+1.39pp`）。`R12`/`rescan` 的 test AUC 也高于 f32（L12 约
  `+1.2–1.5pp`，L6 约 `+2.8–3.7pp`），不是纯阈值伪影。
- 判决：**默认 0.5 的官方 test 主判决不变（0/36 正，f32 锚点）；
  target_prior 只给出 Hate-only、后验校准的条件性候选，不能写成
  量化普遍增益。** M1.37 的“R12 跨域不成立”应加“默认阈值”限定；
  但 target_prior 是 transductive、非预注册规则，`R12`/`rescan` 仍不能
  直接发布，需预注册独立数据/切分 confirmatory test。
- 新增 `wsp-classify-domain-shift.tsv`（3 行）、
  `wsp-classify-hate-transfer.tsv`（8 行）、
  `wsp-classify-hate-threshold.tsv`（8 行）、
  `wsp-classify-hate-length-buckets.tsv`（6 行）、
  `wsp-classify-matched-prior-raw.tsv`（360 行）、
  `wsp-classify-matched-prior-summary.tsv`（72 行）、
  `wsp-classify-matched-prior-vs-default.tsv`（36 行）、
  `wsp-classify-matched-prior-f32.tsv`（24 行）；`WSP-BUDGET-RESULTS.md`
  新增 §11.38、§12 读法，并给 §11.15/§11.35/§11.37 补阈值注记。
- 复算脚本入库 `docs/research/scripts/wsp_m138/`（5 个文件，含
  `cv_seed_stability.py` / `matched_c_full.py` 依赖）；支持
  `TRIT_RESULTS` / `TRIT_GEOM_OUT` / `TRIT_DATA_DIR` /
  `TRIT_L12_TOKENIZER`。已在原结果上复算 8 张 TSV，SHA256 全部一致。

### Changed（M1.37：nested CV 全矩阵与 OOF/test 分布差）

- 把 M1.36 的 nested CV 扩到 6 个 `dataset×depth`、两个 probe、
  5 个 outer seed：每个 outer-train 内 5 折只在真 f32 上选 C，
  f32 与全部量化臂共用；官方 test 不参与选 C/训练/评分。
  共 180 个 OOF paired CI。
- 总读数：**5 个显著正向、52 个显著负向、123 个跨 0**；
  36 个比较里 4 个出现过正 CI、15 个出现过负 CI、17 个全跨，
  没有任何比较同时出现正负 CI。正向全部在 Hate。
- 5 个正向：Hate L12 `R12` logreg seed 7/13（`+0.924/+1.024pp`）
  与 SVC seed 13（`+0.879pp`）；Hate L6 logreg `rescan` seed 7
  （`+0.857pp`）、`int3` seed 43（`+0.790pp`）。
- Hate L12 `R12` 在 OOF 5-seed 均值 logreg `+0.6767pp`、SVC
  `+0.6477pp`，但官方 test 上 logreg `−1.3533pp`、SVC
  `−1.4411pp`，两个 probe 都 5/5 显著负向：OOF 正向与 test 负向
  方向相反，不能升级。
- Hate L6 `rescan` OOF 均值 `+0.5899pp`、5/5 点正、1/5 CI 显著；
  test 均值 `+1.0534pp` 但 5/5 CI 跨 0，仍是弱候选。
- Hate 的 OOF/test f32 差约 `19.8–21.7pp`；Hate test 内部 5 折
  f32 为 `0.763934/0.751205`，说明 test 标签可学，差距是跨域
  迁移，不是标签错位或噪声。Hate test 读数应标为跨域读数。
- SST-2/CoLA 的 24 个比较没有正 CI；52 个负 CI 全部来自
  SST-2（46）与 CoLA（6）。OOF 在 train 分布内能分辨量化损失，
  官方 test 的样本量/分布未能分辨；不改变“没有量化档超过 f32”。
- 判决：官方 test 上 0 个量化档显著超过真 f32；`R12` 的 OOF
  正向是跨域不成立的候选，`rescan` 仍只是弱候选；f32 继续是
  默认锚点。分类头这条线可以收口。
- 新增 `docs/research/data/wsp-classify-nested-cv-matrix.tsv`
  （180 行）、`wsp-classify-nested-cv-matrix-summary.tsv`（36 行）、
  `wsp-classify-nested-vs-test.tsv`（36 行）、
  `wsp-classify-oof-test-gap.tsv`（6 行）；`WSP-BUDGET-RESULTS.md`
  新增 §11.37 与 §12 读法。

### Changed（M1.36：nested CV 复验 Hate L6 边界格）

- 对 M1.35 最接近正向的 Hate L6 `logreg rescan` 做 nested CV：
  outer 5 折 ×5 个 outer seed（`7/13/19/31/43`），inner 5 折只在
  真 f32 上选 C，f32 与 `int3`/`int4`/`rescan` 共用；两个 probe，
  30 个 OOF paired CI，50 个 outer fold 点差值。
- 结果：**2 个显著正向、0 个显著负向、28 个跨 0**。两个正向都在
  `logreg`：`rescan` seed 7 `+0.857pp`，CI `[+0.156,+1.558]pp`；
  `int3` seed 43 `+0.790pp`，CI `[+0.134,+1.458]pp`。SVC `0/15`。
- `rescan` 与 `int3` 在 10/10 outer seed 点估计为正；`int4` 9/10。
  但 `rescan` 只有 1/10 CI 显著、`int3` 1/10、`int4` 0/10；50 个
  fold 中 `rescan` 正/负/零为 `20/5/0`（logreg）与 `19/5/1`（SVC）。
- OOF f32 accuracy `0.761–0.767`，官方 test `0.533–0.556`，约
  `21pp` 分布差；OOF 的 `+0.44–+0.59pp` 弱正向不能搬到官方 test。
- 判决：`rescan` 不是纯噪声，点方向在两种口径下都未出现负 CI；但
  30 个 CI 只有 2 个刚过 0，SVC 0/5，不能升级为可发布增益。f32 继续
  是默认锚点；`rescan` 只保留为弱候选。
- 新增 `docs/research/data/wsp-classify-nested-cv-hate-l6-raw.tsv`
  （30 行）、`wsp-classify-nested-cv-hate-l6-folds.tsv`（50 行）、
  `wsp-classify-nested-cv-hate-l6-summary.tsv`（6 行）；
  `WSP-BUDGET-RESULTS.md` 新增 §11.36 与 §12 读法。

### Changed（M1.35：matched-C 全矩阵）

- 把 M1.34 的 matched-C 控制扩到全部 36 个比较：每个
  `dataset×depth×probe×seed` 只在真 f32 上做 5 折选 C，f32 与
  `true-bits4`/`int3`/`int4`/`R12`/`rescan` 共用这个 C，test 固定，
  10k paired bootstrap；5 个 seed，共 180 个 CI。
- 结果：**0 个显著正向、41 个显著负向、139 个跨 0**；36 个比较里
  没有任何一个在 5 个 seed 出现过正向 CI。
- M1.34 的 Hate L6 `logreg int3` 4/5 显著正向消失：共同 C 下 seed 7
  为 `+0.44pp`、其余 seed 为 `+0.15pp`，5/5 CI 跨 0，确认是 per-arm
  C 错配。
- 41 个负向集中在 11 个比较：SST-2 L12 四个 `int3`/`R12`、Hate L12
  的 `R12`/SVC `int3`/SVC `R12` 都是 5/5 负向，Hate L12 SVC
  `true-bits4` 1/5；CoLA L6 的 logreg `rescan` 3/5 负向，SVC
  `int3`/`int4` 各 1/5。
- 最接近正向的是 Hate L6 `logreg rescan` 在 C=10：
  `+1.3168pp`，CI `[−0.0366,+2.6701]pp`，仍跨 0；C=0.1/1 也不显著。
  它是 rescan 对坏 C 更稳，不是上限超过 f32。
- 判决：matched-C 全矩阵仍没有量化档显著超过真 f32；f32 继续是
  默认锚点。`int3`/`int4`/`R12`/`rescan` 既没有稳定增益，也在共同 C
  下出现 41 个显著负向，不能写成“量化只是无损”。
- 新增 `docs/research/data/wsp-classify-matched-c-raw.tsv`（180 行）、
  `wsp-classify-matched-c-summary.tsv`（36 行），`WSP-BUDGET-RESULTS.md`
  新增 §11.35 与 §12 读法。

### Changed（M1.34：C 选择敏感性）

- 对 M1.33 的 36 个比较重跑 5 个 CV seed（`7/13/19/31/43`），每个 arm
  独立重选 C，test 固定：29/36 点估计同号，7 个翻号。
- M1.33 的 9 个显著负向里只有 6 个在 5/5 seed 仍为负；Hate L6 两个
  `int4` 臂不再稳定负向（logreg seed 43 变 `+1.17pp` 全正 CI）。
- Hate L6 `logreg int3` 在 seed 13/19/31/43 变显著正向
  `+1.7191pp`（CI `[+0.003658,+0.031090]`），但 matched-C 控制下
  C=1 为 `+0.44pp`、C=10 为 `+0.15pp`，CI 都跨 0；4/5 显著正向是
  f32 选 C=10、int3 选 C=1 的错配，不是量化增益。
- 修正 M1.33 口径：其 `delta` 是 bootstrap 均值，不是点估计；
  CoLA L6 SVC `rescan-k2` 的 `+0.000042` 是 boot mean，点估计
  `−0.000038`，5 seed 点估计全负、均值 `−0.011901`。
- 判决：M1.33 的 `0/9/27` 只是 seed 7 条件读数；matched-C 下仍无
  量化档稳定超过 f32。引用分类头结论必须带“seed 7 条件”。
- 新增 `wsp-classify-cv-seed-stability.tsv`（180 行）、
  `wsp-classify-cv-seed-summary.tsv`（36 行）、
  `wsp-classify-cv-seed-ci.tsv`（120 行）、
  `wsp-classify-hate-l6-common-c.tsv`（9 行）。

### Changed（M1.33：分类头跨任务判决）

- 把 SST-2/CoLA/hate 的 L12/L6 线性头结果按“每个量化档只计一次”
  合成 36 个 `dataset×depth×probe×arm` 比较：0 个 CI 整段 `>0`，
  9 个整段 `<0`，27 个跨 0。
- 显著负向集中在 SST-2 L12 的 `int3`/`R12`（两个 probe 都负）、
  hate L12 的 `R12` 与 SVC `int3`、hate L6 的 `int4`（两个 probe 都负）。
- 最大正向点估计仍是 CoLA L12 的 `int4` `+1.20pp`（logreg macro，
  CI `[−0.007385,+0.031764]`），不显著；CoLA L6 没有转正。
- SST-2 L12 的 `true-bits4` 是 `−0.10pp`（SVC）/`−0.15pp`（logreg），
  CI 跨 0；历史 `+4.22pp` 是 ternary→4-bit 恢复，不是 f32→int4。
- 判决：分类头没有可提升的量化档，f32 继续是默认锚点；`int3`/`int4`/
  `R12`/`rescan` 都不因“可能正则化”被提升。
- 新增 `docs/research/data/wsp-classify-cross-task-verdict.tsv`（36 行），
  `WSP-BUDGET-RESULTS.md` 新增 §11.33 与 §12 读法。

### Fixed（M1.32：L6 int4 全量逐位复刻）

- 用 `all-MiniLM-L6-v2` 读取官方 `chunks-l6-1500`，全量生成 CoLA/hate
  的 true bits4（`l6-cola-bits4.npy`、`l6-tweet-hate-bits4.npy`）。
- CoLA 9,594 / hate 11,719 行的官方 `l6-int4` 与 true bits4 全部逐行
  对齐：余弦 `1.00000000`（min/max `0.99999988/1.00000024`），max abs
  diff `1.64e-7 / 1.53e-7`，所有行 ≤`1e-6`。M1.30 的 512 行抽检升级
  为全量。
- 把 `true-bits4` 补进 L6 分类矩阵：CoLA logreg macro `−0.94pp`
  （CI 跨 0）、LinearSVC `−0.14pp`（CI 跨 0）；hate logreg accuracy
  `−1.55pp`（CI `[−2.52,−0.59]`）、LinearSVC `−1.72pp`
  （CI `[−2.71,−0.77]`）。没有任何一格转正，M1.31 的 L6 结论不变。
- hate logreg 的 true bits4 与官方 int4 有 11/2,734 条预测翻转，净
  accuracy 只差 1 条（`−0.000368`，CI 跨 0）；CoLA 与 hate SVC 的
  逐条预测完全相同。
- `docs/research/data/wsp-classify-baseline-audit.tsv` 的两条 L6
  provenance 行从 `n=512` 更新为全量，并新增 20 行 true-bits4 分类
  读数；`WSP-BUDGET-RESULTS.md` 新增 §11.32。

### Fixed（M1.31：CoLA/hate 全臂矩阵）

- 用同一套 per-arm 5 折选 C（C 网格 `0.01/0.1/1/10`）+ test 只评一次 +
  10k paired bootstrap，重跑 CoLA/hate 的 L12/L6 全臂；CoLA 用
  balanced + macro-F1，hate 用无权重 + accuracy；logreg 与 LinearSVC
  都跑。
- 结论：四个数据集×深度组合里没有任何量化臂显著超过真 f32。CoLA
  L12 的 `int4`/`true bits4` 是唯一正向点估计（logreg macro
  `+1.24pp/+1.20pp`，SVC `+0.93pp`），CI 都跨 0；CoLA L6 全为负或
  零；hate L12 的 `R12` 为 `−1.36pp`（两个 probe 的 CI 都不含 0），
  SVC `int3` 为 `−1.76pp`（CI 整段为负）；hate L6 的 `int4` 为
  `−1.51pp`（logreg）/`−1.72pp`（SVC），两个 CI 都不含 0。
- M1.15 hate L12 主表是固定 `C=1`，M1.31 是 per-arm 选 C：
  `int4−f32` 从 `−0.37pp` 变为 `−0.88pp`，方向一致但不能混表。
- 新增 `docs/research/data/wsp-classify-cola-hate-full-arms.tsv`（80 行），
  `WSP-BUDGET-RESULTS.md` 新增 §11.31 与 §12 读法；`WSP-ALT.md`/
  `WSP-BERT6-RESULTS.md` 追加 M1.31 结论。

### Fixed（M1.30：CoLA/hate L6 基线标签收口）

- 用 `all-MiniLM-L6-v2` 读取官方同一批 `chunks-l6-1500` 的
  `input.f32`/`mask.u8`，全量生成真 f32 与真 ternary，并与官方
  `l6-pure-f32-*.f32` 逐行比较：CoLA 9,594 条的余弦均值 `1.00000000`
  （max abs diff `1.81e-7`），hate 11,719 条为 `1.00000000`
  （`1.91e-7`）；对真 ternary 只有 `0.463824` / `0.378651`。因此
  CoLA/hate L6 的 `l6-pure-f32` 是真 f32，不是 ternary。
- 官方 `l6-int4` 首 512 行与真 bits4 逐位一致（max abs diff
  `1.26e-7` / `1.38e-7`；M1.32 已补成全量，见上）；全量
  `official int4 vs true f32` 余弦为 `0.955514` / `0.953085`，与正常
  f32→bits4 距离同量级。M1.14/M1.15 的 L6 分类结论无需重算；SST-2 是
  唯一 L12 与 L6 的 `pure-f32` 都错标成 ternary 的数据集。
- `docs/research/data/wsp-classify-baseline-audit.tsv` 新增 8 行
  CoLA/hate L6 provenance 读数；`WSP-BUDGET-RESULTS.md` 新增 §11.30，
  修正 §11.28.3/§11.28.4 的 L6 边界与 §12 读法；
  `WSP-ALT.md`/`WSP-BERT6-RESULTS.md` 追加 M1.30 结论。

### Fixed（M1.29：SST-2 全臂矩阵复核）

- 把 L12 的 `int3`/`R12` 和 L6 的 `int3`/`rescan-k2` 也改为相对真 f32
  重跑。L12 logreg：真 f32 `0.842943`、官方 int3 `0.823174`
  （`−0.019732`，CI `[−0.035146,−0.004942]`）、官方 int4 `0.840198`
  （`−0.002625`，CI 跨 0）、官方 R12 `0.819879`（`−0.022967`，
  CI `[−0.038440,−0.007688]`）。L12 `int3`/`R12` 的 CI 整段为负。
- L6 logreg：真 f32 `0.811642`、官方 int3 `0.808347`（`−0.003291`）、
  官方 int4 `0.806700`（`−0.004964`）、官方 rescan `0.803405`
  （`−0.008296`），三个 CI 都跨 0。没有任何量化档超过真 f32。
- 新增 `docs/research/data/wsp-classify-sst2-full-arms.tsv`（64 行，
  L12/L6 × logreg/LinearSVC 的 arm 与 delta）；`WSP-BUDGET-RESULTS.md`
  新增 §11.29，并修正 §11.12/§12 的读法。
- M1.12 的旧 `+2.36pp`（L12 int3）、`+1.48pp`（L12 R12）、
  `+0.38pp`（L6 rescan）等正差值都是 ternary 锚点造成的；L12
  `int4−int3=+1.71pp`（CI 全正）仍是真实档内排序，但不能写成“超过 f32”。

### Fixed（M1.28：SST-2 L6 基线标签）

- 用 `all-MiniLM-L6-v2` 全量生成真 f32 / 真 bits4 / 真 ternary，并与官方
  `l6-pure-f32-c*.f32` / `l6-int4-c*.f32` 逐行核对：官方 `l6-pure-f32`
  与 L6 真 ternary 余弦 `0.99999976`（max abs diff `1.17e-3`），与真 f32
  只有 `0.373686`；官方 `l6-int4` 与真 bits4 的 max abs diff 为
  `1.83e-7`。M1.26 的“L6 未发现 ternary”作废，SST-2 L6 的 `f32` 标签
  同样是 ternary。
- 重算 L6 分类头（train 6,920 / test 1,821，冻结编码器 + 线性 probe，
  5 折选 C，10k paired bootstrap）：真 f32 / 真 bits4 / 官方 ternary /
  官方 int4 的 logreg accuracy 为 `0.811642 / 0.806700 / 0.795717 /
  0.806700`；真 bits4−真 f32 为 `−0.004964`（CI `[−0.013729,+0.003844]`），
  官方 int4−官方 ternary 为 `+0.010811`（CI `[−0.009336,+0.030752]`），
  真 bits4−官方 int4 为 `0`（逐条预测相同）。SVC 同向：真差值
  `−0.006079`（CI `[−0.014827,+0.002746]`），官方差值 `+0.002492`
  （CI `[−0.017573,+0.023064]`）。L6 的旧 `int4−f32≈+0.0060` 也是
  ternary→4-bit 恢复，不是 int4 超过真 f32。
- `docs/research/data/wsp-classify-baseline-audit.tsv` 的 L6 行改为全量
  读数并补 15 行（provenance、arm、logreg/SVC delta），共 56 行；
  `WSP-BUDGET-RESULTS.md` 新增 §11.28，并修正 §11.26 的 L6 边界与 §12
  的读法；`WSP-BERT6-RESULTS.md` §3.16.25 追加 M1.28 修正。
- `docs/results/LESSONS.md` 新增第 43–44 条：5 条样本不能给标签定性；
  标签错误可能在同一数据集的多个深度重复。

### Fixed（M1.27：残差矩阵严格复核）

- `scripts/wsp_classify_residual.py` 的 test 侧类均值/组内置换不再使用
  `y_test`：默认用 f32 base probe 的预测标签构造严格对照；新增
  `--legacy-controls` 仅供复现 M1.23 旧表（旧的 oracle 构造会泄漏 test 标签）。
- 用真 f32 / 真 bits4 重跑 SST-2 L12 的 32 臂残差矩阵：真 f32 下没有合法
  残差臂超过 f32，`hybrid_rest_k16` 为 `−0.006590`（旧表 ternary 基线为
  `+0.039539`）；`noclassmean` 的 `+0.023064` 是 test 标签泄漏，严格模式
  `−0.007139`；`perm_class` 的 `+0.007688` 也是标签依赖，严格模式
  `−0.018671`。新增 `docs/research/data/wsp-classify-residual-sst2-l12-strict.tsv`
  与 `wsp-classify-residual-control-audit.tsv`，结果写入 §11.27。
- `docs/results/LESSONS.md` 新增第 41–42 条：test 标签对照是 oracle；
  换基线后必须逐臂重跑。

### Added（第四十轮：TriVec 整向量等价的 Verus 证明）

- 新增 `verus/src/bulk.rs`：位切片向量 `TriVec` 的 spec/exec。`view(len, ones, unknowns)`
  把两个位平面投影成 `Seq<Trit>`；结构不变式 `wf` 约束字数与「两平面在 `len` 位内互斥」。
  exec 覆盖 `not` 与 `and` / `or` 的 K3·Ł3 格序分支、B3 毒值分支，循环不变式证明
  「已处理字 == 逐字 spec」。
- 新增 `verus/src/bulk/proofs.rs`：整向量等价证明。`not_view_equiv` / `and_view_equiv` /
  `or_view_equiv` / `and_view_equiv_b3` / `or_view_equiv_b3` 证明
  `view(len, out_planes, unknowns) == Seq::new(len, |i| 标量运算(a[i], b[i]))`，
  逐词复用的是 `TriBit` 的 `not_get` / `and_lattice_get` / `or_lattice_get`。
- 新增 `verus/tests/bridge_bulk.rs`：边界长度（0/1/63/64/65/130）× 三种代数，
  对拍主库 `trit_core::TriVec` 与标量 `Ternary`，并覆盖 padding 掩码与二值/未知混合。
- `cargo-verus verify` 从 120 升到 **152 verified**；`TriVec` 从「未验证」清单移入已验证。

诚实边界：本轮覆盖批量运算（`not` / `and` / `or`），不含 `set`/`get`/构造器等单点操作；
exec 省略 `len` 之外的 padding 掩码写入（`view` 不读 padding），padding 清零由 bridge 对拍覆盖。


### Added（第三十九轮：TriBit 逐位等价的 Verus 证明）

- `verus/src/bits.rs`：把位平面取位抽成纯 `u64` 的 `bit_at` spec 函数（供
  `by (bit_vector)` 看见），证明体移到新文件 `verus/src/bits/proofs.rs`。
- 新增 `verus/src/bits/proofs.rs`：用参数化 lemma（`not_*` / `and_*` / `or_*`，
  逐条 `by (bit_vector)`）证明 `TriBit::not` / `and_lattice` / `or_lattice` 与
  标量 `Trit` 逐位等价；`cargo-verus verify` 从 97 升到 120 verified。
- 位平面的逐位等价从“8×8×64 穷举对拍”升级为机器检查的证明（对拍保留为回归）。

### Added（第三十八轮：位平面 TriBit 的 spec/exec 与逐位对拍）

- 新增 `verus/src/bits.rs`：位平面 `TriBit` 的 `not`/`and`/`or` spec/exec，
  与主库 `crates/trit-core/src/bits.rs` 的位平面公式一致。
- 新增 `verus/tests/bridge_bits.rs`：8 组边界平面 × 64 位 × 3 种代数，
  逐位对拍 `TriBit` 与标量 `Ternary`。
- 未完成：`TriBit` 的 Verus 逐位证明（当前 spec/exec + 穷举对拍）、`bulk`/`TriVec`。

### Added（第三十七轮：K3 实现体同步门）

- 主库 `crates/trit-core/src/value.rs` 用 `// BEGIN K3 OPS` / `// END K3 OPS`
  标出 K3 算子实现；`verus/src/k3_impl.rs` 复制同一段实现体
  （`not`/`bitand`/`bitor`/`bitxor`），由 `scripts/check_k3_impl.py` 逐字比对
  （`Self::*` / `self` / `other` 规范化后比较函数体）。
- Verus 直接验证这份实现体（`ensures` 与 `src/k3.rs` 的 spec 对应），
  `cargo-verus verify` 从 85 升到 89 verified；`table ≡ spec` 的 bridge 降级为冗余检查。
- `scripts/verify.py` 默认先跑同步门（`--only sync` 可单独跑，不需要 Verus）。

### Added（第三十六轮：Verus 覆盖 Ł3 / B3 / Belnap 四值）

- `verus/` 新增 `src/l3.rs`（Ł3，双倍刻度 0/1/2 表达 0/0.5/1）、`src/b3.rs`
  （B3 毒值吸收）、`src/b4.rs`（Belnap 双轨 bool）的 spec、代数律证明与 exec 提炼；
  `tests/bridge_algebra.rs` 对 `Algebra::{Lukasiewicz, Bochvar}` 与
  `trit-belnap::B4` 做 3×3 / 4×4 完备穷举对拍。
- `docs/engineering/VERIFICATION.md` 升到 M2：覆盖范围、信任链与路线图更新；
  `cargo-verus verify` 为 85 verified。

### Added（第三十五轮：Verus 验证锚点 K3）

- 新增 `verus/` 独立 workspace（`trit-verified`，`publish = false`）：Verus 规格、
  K3 代数律证明、exec 提炼；`tests/bridge.rs` 对 `trit-core::value::Ternary`
  的 `!`/`&`/`|`/`^` 与 `index()` 做 3×3 完备穷举对拍。
- 新增 `scripts/verify.py` 统一入口：固定版本 + SHA-256 下载、rustup/toolchain 检查、
  `cargo-verus verify` + bridge 测试、JSON 报告；新增
  `.github/workflows/verus.yml` 与 `docs/engineering/VERIFICATION.md`。
- 验证链为 `trit-core ≡ table ≡ spec`（桥接穷举 + Verus 证明）；未验证范围
  （Ł3/B3/Belnap、bits/bulk、并发/unsafe、Verus/z3 可信基）已在文档列明。

### Changed（第三十四轮：SGD 整步 AVX2 调度外提）

- `forward_step::train_step` 每行都调 `forward_dot_row` 与 `dense::sgd_update_row`，
  两次都重新跑 `has_avx2` 并跨 `target_feature` 调用；4096 行就是约 8192 次行级
  调度。把 AVX2 检测提到整步入口：新增 `forward_step/step.rs` 放标量与 AVX2
  整步内核，`forward_step.rs` 只做一次 dispatch；`dense` 从 `row.rs` 暴露
  `sgd_update_row_avx2`，AVX2 内核直接调用该入口，不再逐行探测。
- `train-bench` 同轮交替 A/B 9 组（3 步/轮，25 轮取最快，进程高优先级）：
  `train_step` 中位 **0.57→0.56 ms/step（约 1.8%）**，5/9 更快、4/9 持平、0/9 更慢；
  新码区间 0.55–0.58，旧码 0.56–0.58。`shape_bench` 4096×576 SGD 中位
  **0.4252→0.4230 ms**（4/7 略快、3/7 略慢），属噪声内，不作为加速结论。
- 逐位口径不变：`forward_step` 现有 6 形状 × 3 STE × 3 步对拍继续通过，
  `cargo test -p trit-train --lib` **40/40**。模块 **1552 files，debt=0**（新增
  `forward_step/step.rs` 56 行），hazard **0/99**（新增该 AVX2 入口的探测登记），
  新增 C096。`train_step_with_grad` 与 Adam 不走该内核，读数不变。

### Changed（第三十三轮：`q` 符号阈值复用到前向 / 带梯度 SGD）

- `fused::row`（`forward()` 与 `train_step` 逐行点积）和 `fused::backward_step`
  （`train_step_with_grad`）的 `q` 同样只用于符号，但每个 8-lane 块仍各付一条
  `divps`。把 `adam_step::q_sign` 的 `masks` 提到 `pub(crate)`，两个内核按行预计算
  `half_s` / `-half_s` / `margin`，块内改用阈值掩码；带内或 NaN 仍回退旧 `exact`
  除法，`dX`/`qdot` 的累加顺序不变。
- `train-bench` 同轮交替 A/B 7 组（3 步/轮，25 轮取最快，进程高优先级）：
  `train_step` **0.63→0.58–0.60 ms/step（1.05–1.09×）**，带梯度 SGD
  **0.59→0.47–0.49 ms/step（1.18–1.25×）**，两组都 7/7 更快。
  `shape_bench` 4096×576 SGD **0.5319→0.4336 ms（1.227×）**，7/7 更快；
  Adam **1.6046→1.5966 ms（1.005×）**，6/7，属噪声内。
- 逐位口径不变：`cargo test -p trit-train --lib` **40/40**；q 符号边界测试继续
  直接对拍旧 `exact`，新增 `fused/tests/threshold.rs` 覆盖 `fused::row` 的 ±0.5 边界。
  新增 C095；模块 **1551 files，debt=0**，hazard **0/98**。

### Changed（第三十二轮：Adam `q` 符号阈值替代量化除法）

- Adam 训练步的 `q` 只用于 `dX`/`qdot` 符号，不需要量化值本身；新增
  `plane/fused/adam_step/q_sign.rs`，把每 8 列一次 `w/s` 除法换成
  `w >= 0.5·s` / `w <= -0.5·s` 的阈值比较。只有落在阈值 ±2^-12 相对带内或 NaN
  的 lane 才回退原来的除法量化，保证 `q` 的符号与旧路径逐位一致。
- 4096×576 同轮交替 A/B 7 组（3 步/轮，25 轮取最快，进程高优先级）：
  Adam 融合 dW **1.72→1.61 ms/step（约 1.07×）**，6/7 组更快。`shape_bench`
  4096×576 交替 7 组 **1.7023→1.5682 ms（约 1.09×）**，7/7 组更快。
- 逐位口径不变：新增 `q_sign_masks_match_exact_near_threshold`，覆盖 6 个 scale
  的 ±8 ulp 边界和 64 组随机 8-lane 块，直接以旧量化 `exact` 为预期；不能拿
  `round(w/s)` 当标量预期——旧量化是 `trunc(scaled+0.5)`，加法舍入会在半 ulp
  处把 `q` 推到 1（CI Linux 首次跑红即此）。完整 Adam 整步对旧两遍仍逐位相等，
  `cargo test -p trit-train --lib` **39/39**。
- m/v 的 `m/bias1`、`v/bias2` 与最终除法 + `sqrt` 未改，仍是 Adam 剩余主成本。
  模块台账 **1550 files，debt=0**；hazard allow **98**；新增 C094。

### Changed（第三十一轮：`train_step` 前向/MSE/`dW`/scale 逐行融合）

- `TernaryLinear::train_step` 不再走 `forward_dot` → `dense::sgd_update` 两遍；新增
  `plane/fused/forward_step.rs`，逐行先算 `qdot`，立即得到 `y`/`diff`/loss，再用同一行
  做 STE `dW` 与 scale 更新。每步不再分配 `qdot`/`y`/`dy` 三个临时向量，行数据留在
  缓存里。
- 逐位口径不变：6 形状 × 3 STE × 3 步的 latent、scale、loss 与旧两遍逐位相等；
  `cargo test -p trit-train --lib` **38/38**（新增 `forward_step` 对拍）。
- 4096×576 同轮交替 A/B 7 组（3 步/轮，9 轮取最快，进程高优先级）：
  `train_step` **0.83→0.67 ms/step（约 1.24×）**；拆分 `dense/row.rs`、`fused/row.rs`
  后再测 5 组 **0.88→0.69（约 1.27×）**。`shape_bench` 4096×576
  **0.7925→0.7007 ms（约 1.13×）**。
- 为守 module budget，`dense` 的单行 `dW` 更新移到 `dense/row.rs`，`forward_dot_row`
  移到 `plane/fused/row.rs`；`dense::sgd_update` 只在测试对拍编译。模块台账
  **1548 files，debt=0**；hazard allow 96；新增 C093。

### Changed（第三十轮：Soft STE 门控去掉 `ordered` 掩码）

- `dense::sgd_update`、`fused::backward_step`、`fused::adam_step` 的 Soft 门控从
  `max(0, 1-ratio²)` 改为 `max(1-ratio², 0)`：把 `0` 放在第二个操作数后，Intel
  `maxps` 遇 NaN 返回第二个操作数，与 Rust 标量 `(1 - NaN).max(0.0)` 的 0 一致；
  因此删掉 `cmp(ratio, ratio, ORD)` + `and` 两步。
- 逐位口径不变（有限输入）：交换 `max` 操作数结果相同；`ratio` 为 NaN 时新写法
  的 gate 返回 0，旧写法则在该 lane 用 `ordered` 掩码清零。`cargo test -p trit-train --lib`
  **37/37**，三条路径的 Soft 对拍继续通过。
- 4096×576 同轮交替 A/B 7 组（3 步/轮，9 轮取最快；进程高优先级，避免后台负载
  抢核）：`train_step` **0.80→0.77 ms/step（约 1.04×）**；`train_step_with_grad`
  **0.62→0.58（约 1.05–1.07×）**；Adam `train_step_with_grad_adam`
  **1.73→1.69（约 1.02–1.03×）**。Soft 门控在 SGD 内核算术占比更高；Adam 仍由
  m/v 更新里的 3 次除法 + `sqrt` 主导，收益较小。
- 同轮负结果（未采用）：`q` 转浮点复用省掩码、STE 常量泛型特化、SIMD scale 更新、
  Markstein 倒数修正除法，分别无可测收益、比 `divps` 慢或无法保持逐位；详见 L182。
- 模块预算 **1544 files，debt=0** 不变；测试 37，hazard allow 96；新增 C092。

### Changed（第二十九轮：Adam 训练步量化/`dX`/`qdot`/`dW` 单遍）

- `train_step_with_grad_adam` 不再走 `fused::backward` → `layer::adam_update` 两遍：
  新增 `plane/fused/adam_step.rs`，每行量化一次 `q`，同一遍同时算 `dX`、`qdot`、
  latent/m/v 的 Adam 更新；`scale` 仍在 `layer/adam.rs` 的行外更新。
- SIMD 路径逐位复刻旧两遍：量化用 `w / s`（同 `fused::backward`），STE 门控用
  `w * (1/s)`（同旧 `adam_update`），`dX` 按 `r & 3`、`qdot` 按 `j mod 4` 分组；
  m/v、bias 校正、sqrt/eps 与参数更新公式逐行对齐旧 `simd::update_row`。
- 标量路径用 `Ste::backward` + 逐元素 m/v/w 算术，匹配旧标量顺序；旧
  `adam_update`/SIMD 参考内核移到 `layer/adam/support.rs`，只在 `#[cfg(test)]`
  编译；`TernaryLinear::fused_backward` 删除，`plane::fused::backward` 留给探针与
  旧路径测试。
- 对拍：`full_adam_step_matches_old_two_pass_bitwise` 覆盖 6 形状 × 3 STE × 3 步，
  `dX`、latent、scale、m、v 全部 `assert_eq!`；另加
  `scalar_adam_step_matches_old_path` 纯标量对拍。测试 **35→37**。
- 4096×576 同轮交替 A/B 5 组（3 步/轮，9 轮取最快）：旧两遍
  **2.12–2.48 ms/step** → 新单遍 **1.70–1.85 ms/step（中位 2.33→1.76，约
  1.32×）**。精确旧 shape 基线交替 3 组：中位 **2.2746→1.8348 ms（约 1.24×）**；
  新 `shape_bench` 单次矩阵 4096×576 **1.9953 ms**，逐元素 8.1575 ms（**4.09×**）。
- 模块预算：新增 5 个文件后 **1539→1544 files，debt=0**；`layer/adam.rs` 拆出
  `adam/support.rs`、测试拆出 `adam/tests/fused.rs` 与 `adam/tests/closed_form.rs`，
  避免抬 cap。
- CI `mutation (changed crates)` 在 `cd5e9a00` 上抓到旧 `Adam::apply` 的偏置校正
  变异存活：latent 改走单遍后，该变异只影响 `lr=0` 的 scale。把闭合形式断言移到
  `layer/adam/tests/closed_form.rs` 并直接钉 `Adam::apply`，本地 9/9 变异全
  caught；`hazard gate` 登记 `adam_step.rs` / `adam/support.rs` 的 AVX2 探测理由。
- Adam 旧行级融合的第二十一轮口径 **2.4–2.8 ms/step** 仍保留为历史读数；本轮
  A/B 的旧基线是同一提交 `8b846d4a` 的 **2.12–2.48**。缺陷台账新增 L181/C091。

### Changed（第二十八轮：带梯度 SGD 的 `dX`/`qdot`/`dW` 单遍）

- `train_step_with_grad` 不再走 `fused::backward` → `dense::sgd_update` 两遍：
  新增 `plane/fused/backward_step.rs`，每行量化一次，同一遍同时算 `dX`、`qdot`、
  STE 更新 latent，并在行末更新 scale。STE 门控与 `dense::sgd_update` 的 8-lane
  路径相同（`w/s` 正数除法、短行/尾部走 `Ste::backward`），`dX`/`qdot` 的累加
  分组和顺序也与 `fused::backward` 相同。
- 对拍：`(1,1)/(4,7)/(5,9)/(6,63)/(8,130)/(3,9 零/负 scale)/(4,576)` ×
  `Identity/Clipped/Soft`，`dX`、latent、scale 与旧路径逐位相等；另加标量回退
  对拍，防止非 AVX2 平台走错累加顺序；测试 **33→35**。
- macOS aarch64 CI 暴露标量回退的 `dX` 用 `r & 3` 四累加器，和旧
  `input_grad_scalar` 的逐行顺序累加差 1 ULP；标量路径改为单个 `dx[c]` 顺序累加，
  并补 `input_grad_scalar` / `row_dot_scalar` / `update_row_scalar` 的纯标量对拍。
- 4096×576 同轮交替 A/B 5 组（3 步/轮，9 轮取最快）：旧两遍
  **0.92–1.32 ms/step** → 新单遍 **0.68–0.76 ms/step**（中位 **0.98→0.71**，
  约 **1.38×**）。`train-bench` 增加「带梯度 SGD」段，默认输出
  `train_step_with_grad` 读数。
- Adam 的 `fused::backward` → `layer::adam_update` 仍是两遍，本轮未改；`pack()`
  仍只在公开检查/对拍与标量参考路径出现。缺陷台账新增 L180/C090，
  `fused/backward_step.rs` 加入 hazard allowlist。

### Changed（第二十七轮：反向 `dX`+`qdot` 单遍，训练彻底去掉 `pack`）

- 新增 `plane/fused/backward.rs`：每行量化一次，同时算 `dX` 与 `qdot`，不再为
  反向构造 `PlaneMatrix`。`train_step_with_grad` 与 `train_step_with_grad_adam`
  改为 `fused::backward` → `sgd_update`/`adam_update` → 用 `qdot` 更新 scale；
  `pack()` 在训练/前向生产路径上不再被调用，只保留为公开检查/对拍入口。
- 对拍：`(1,1)/(4,7)/(5,9)/(6,63)/(8,130)/(3,9 零/负 scale)/(4,576)` 与
  `pack()+input_grad+row_dot` 的 `dX`、`qdot` 逐位相等；4096×576 探针
  **0.747–0.759 ms → 0.430–0.441 ms（1.72–1.74×）**，`dX 576/576`、`qdot 4096/4096`。
- Adam 同轮 A/B：旧 `pack()+input_grad+row_dot` **3.32–3.55 ms/step** → 新
  **2.4–2.8 ms/step（约 1.3×；逐元素参考 8.0–8.2，2.9–3.4×）**。`shape_bench`
  4096×576 **2.9966→2.4907 ms**，17×576 **0.0066→0.0050 ms**，11×130
  **0.0014→0.0011 ms**，9×65 **0.0009→0.0008 ms**；SGD 路径不变（4096×576
  0.71–0.73 ms）。
- 为守 module budget，把带梯度 SGD 与 Adam 标量参考从 `layer.rs` 拆到
  `layer/grad.rs`；`layer.rs` **571→525**，`layer/adam.rs` **218→216**，
  `plane/fused.rs` 保持 **133**。测试 **32→33**；缺陷台账新增 L179/C089；
  `fused/backward.rs` 加入 hazard allowlist。PR #668 在 `c50a3e12` 上 **32 pass /
  2 skip / 0 fail，CLEAN**。

### Changed（第二十六轮：SGD 前向量化点积融合）

- `train_step` 不再为前向构造 `PlaneMatrix`：新增 `plane/fused.rs`，每 8 列直接做
  `clamp(round(w / scale), -1, 1)`，用符号掩码乘 `x` 并累加。它省掉 589 KB 的
  `pos`/`neg` 分配与写回，以及 `row_dot` 对同一份 bit 的第二遍读；累加分组和
  `hsum` 与 `row_dot` 相同，1×1/4×7/5×9/6×63/8×130/3×9/4×576 均逐位对拍
  （3×9 覆盖零/负 scale）。
- `forward()` 也复用 `fused::forward_dot`，不再为推理前向 `pack()` 双导轨。
  `forward_probe`：旧 `pack()+row_dot` **0.62 ms** → **0.36 ms（1.71×）**，
  4096/4096 位相等。
- 读数（4096×576）：复算 example `pack()+row_dot` **0.62–0.68 ms** → `fused` **0.35–0.37
  ms（1.7–1.9×）**；`train_step` **0.81–1.14 ms/step（27–35×；旧 1.16–1.22 /
  23.9–25.0×）**。`shape_bench` 4096×576 **0.90–1.00 ms（25.9–27.1×）**，17×576
  **27–30×**，11×130 **19–20×**，9×65 **14.5–15.3×**。
- `pack()` 当时仍服务 `train_step_with_grad` 的 `dX` 和 Adam `dX`（第二十七轮已由
  `fused::backward` 取代）；`train-bench` 的 `pack()` 行改为不参与融合步的参考读数。测试 **31→32**；
  缺陷台账新增 L178/C088。

### Changed（第二十五轮：`row_dot` 固定累加器展开）

- `simd::row_dot` 的 4 个累加器从 `acc[j & 3]` 动态索引改成 4 个固定累加器 +
  内联单块闭包：主循环一次推进 4 个 8-lane 块，余块单路收尾。累加分组仍是
  `j mod 4`，逐位结果不变；`backward.rs` **428 行**（cap 429）。
- 独立探针（4096 行）：dynamic **0.2444 ms** → 固定累加器 **0.1428 ms（1.71×）**。
  整步同轮交替 A/B 的安静样本 **1.27→1.22 ms**、**1.42→1.14 ms**；负载高时
  整步会抖到 1.6–1.9 ms，不把单次读数当稳定值。README 的训练步表保留拆分前
  25 轮读数作保守基线。
- `pack()` 倒数乘法已试并判负：`w*(1/s)` 表面快 4–6%，但 f32 半边界不保证与
  `w/s` 逐位一致；加“距半整数 1e-4 内回退精确除法”后 `pack()` 慢 10–15%，
  未提交。
- `cargo test -p trit-train` 保持 **31/31**；缺陷台账新增 L177/C087。

### Changed（第二十四轮：`pack()` 写合并 + SGD 多形状矩阵）

- `PlaneMatrix::from_latent` 的 AVX2 打包改为按 64 列 word 累加：每个 word 的
  8 个 8-lane 结果先落在局部 `u64`，最后各写一次 `pos`/`neg`。4096×576 每行
  从 72 个块 × 2 次读改写（144 次）降到 9 个字 × 2 次写（18 次），尾列仍在
  word 内标量补齐；`4×576` 加入对拍用例。
- 读数（4096×576，单线程，25 轮取最快）：`pack()` **0.47→0.46 ms**；
  `train_step` **1.16–1.22 ms/step（23.9–25.0×；上一轮 1.2–1.3）**；
  Adam 行级融合 **2.9–3.1 ms/step（2.6–2.8×）**，基本持平。
- `shape_bench` 增加 SGD `train_step` 多形状表：4096×576 **0.93–1.03 ms
  / 22–24×**，17×576 **17.0–17.5×**，11×130 **12.5×**，9×65 **9.5×**，
  5×9 **2.9×**；`2×7` 仍是标量路径，只有 1.3× 的计时噪声。
- `cargo test -p trit-train` 保持 **31/31**；缺陷台账新增 L176/C086。

### Changed（第二十三轮：SGD 训练步复用 `qdot`）

- `train_step` 现在只算一次 `planes.row_dot(r, x)`：前向把原始 `q·x` 留在
  `qdot`，`y[r] = scale[r] * qdot[r]`；`dW` 更新后，scale 梯度直接用
  `dy[r] * qdot[r]`，不再为 4096 行重扫一遍双导轨。`train_step_with_grad`
  仍是单次 `row_dot`，没有重复计算可省。
- 读数（4096×576，单线程，3 步/轮，25 轮取最快）：`train_step`
  **1.2–1.3 ms/step（22–24×；上一轮 1.5–1.6）**，`pack()` 仍 **0.47–0.49 ms**；
  Adam 行级融合 **2.9–3.1 ms/step（2.6–2.8×，逐元素 8.0–8.2 ms）**。
- `cargo test -p trit-train` 保持 **31/31**；`layer.rs` 仍是 576 行上限，
  没有新增模块或测试文件。缺陷台账新增 L175/C085。
- 边界：这是 SGD `train_step` 的收益；Adam 路径没有前向，不存在同一份
  `qdot` 可复用。

### Changed（第二十二轮：惰性 `q` 缓存）

- `PlaneMatrix` 的 `q` 从每步全量写回的 `Vec<i8>` 改成 `OnceLock<Vec<i8>>`：
  `from_latent` 只写 `pos`/`neg` 双导轨，训练步和 Adam 步都不读 `q`，不再为
  2.36 M 个 `i8` 做零初始化与逐字节写回；只有调用方首次 `q()` 时才从导轨解码并缓存。
  新增 `plane/q.rs` 承载惰性展开与 `q_is_lazy_and_cached` 回归测试。
- `PartialEq` 改为比较双导轨内容，不比较惰性缓存状态；`q()` 语义与行主序不变。
- `train-bench` 的 `pack()` 行改为只计双导轨构造（`black_box` 整个 `PlaneMatrix`），
  不再隐式调用 `q()`；`q()` 首次解码成本单独存在于调用方，不计入训练步。
- 读数（4096×576，单线程，3 步/轮，9 轮取最快）：`train_step` **1.5–1.6 ms/step
  （18–19.5×；上一轮 1.8–1.9）**，`pack()` **0.47–0.49 ms/step（上一轮 0.73–0.76）**；
  Adam 逐元素 **8.0–8.2 ms/step**，行级融合 **2.7–2.9 ms/step（2.8–3.0×）**。
  `shape_bench` 的 4096×576 融合降到 **2.5–3.1 ms/step（2.6–3.2×；3 步/轮，噪声较大）**。
- `cargo test -p trit-train` **30→31**；模块预算新增 `plane/q.rs`（24 行 + 测试），
  `plane/backward.rs` 收紧到 429，`plane/pack.rs` 保持 139。
- 边界：`q()` 的惰性解码不是免费；需要 `q` 的调用方在首次访问时付一次解码。
  训练步不读 `q`，所以本轮的收益不适用于 `q()` 消费者。

### Changed（第二十一轮：Adam `dW` 融合与打包字节写回）

- 新增 `crates/trit-train/src/layer/adam.rs`：`train_step_with_grad_adam` 与 SGD 版
  共享一次 `pack()` 和 `dX`，latent 更新走行级 `adam_update`——每 8 lane 一次算
  STE 门、一阶/二阶矩、偏置校正和参数更新；短行、尾部或非 AVX2 走标量。
  `train_step_with_grad_adam_scalar` 保留旧的逐元素 Adam 路径，用于对拍与基准。
- `plane/pack.rs` 的 `q` 改为预分配后由 `_mm_packs_epi32` + `_mm_packs_epi16`
  一次写 8 个字节，不再逐个 `push`/`extend`；测试拆到 `plane/pack/tests.rs`。
- `train-bench` 新增 Adam 训练步输出；默认跑融合路径，`--adam-scalar` 复算逐元素基线。
  新增 `shape_bench` 多形状矩阵（短行、尾列、小矩阵、4096×576）：`2×7` 与逐元素
  持平，`5×9` 1.14×，`9×65` 2.41×，`17×576` 4.09×，`4096×576` 2.63×；`1×1`
  太短，计时分辨率不足，不作为倍数证据。不能用一个形状的倍数覆盖所有形状。
  读数（4096×576，单线程，3 步/轮，9 轮取最快，直接运行 release 可执行文件）：逐元素
  Adam **8.2–9.2 ms/step**，行级融合 **3.1–3.7 ms/step（2.3–2.8×）**；同轮
  `train_step` **1.8–1.9 ms/step（13.8–17.1×）**，其中 `pack()` **0.73–0.76 ms/step**
  （上一轮 1.9–2.1 / 0.85–0.89）。
- `cargo test -p trit-train` **27→30**（新增 Adam 行级内核的三种 STE × 四形状 ×
  连续三步对拍、`lr=0`，以及 `pack + dX + dW + scale` 整步 × 三种 STE × 五形状 ×
  连续三步对拍）。测试拆到 `layer/adam/tests.rs`。模块预算新增 `layer/adam.rs`、
  `layer/adam/tests.rs`、`plane/pack/tests.rs`、`bin/bench/adam_step.rs`、
  `bin/bench/adam_setup.rs`；`layer.rs` 与 `plane/pack.rs` 收紧；hazard gate
  登记 `layer/adam.rs` 的 AVX2 运行时探测理由。
- 边界：Adam 只融合 `dW` 的逐元素更新，`pack()` 仍是每步一次全量量化；
  没有多形状曲线、GPU/WASM 读数或多层端到端吞吐。

### Changed（第二十轮：位平面训练步与 `dW` 融合更新）

- 新增 `crates/trit-train/src/plane/pack.rs`：`PlaneMatrix::from_latent(latent, scale,
  rows, cols)` 从 latent + per-row scale 一步量化打包，不再分配每行临时 `q`。AVX2
  每 8 列做一次除法、round、clamp，用 `movemask` 直接写 `pos`/`neg` 字节；列数 <8
  或非 x86_64 走标量。Rust `round()` 是半远离零，SIMD 用
  `trunc(x + copysign(0.5, x))` 复刻，并补半边界对拍测试。
- `TernaryLinear::forward` 改为 `pack()` 一次 + `PlaneMatrix::row_dot`，不再逐行
  `quantize_with_scale` 后做标量点积；`forward_scalar` 保留为标量参考。
- 新增 `crates/trit-train/src/dense.rs`：`sgd_update` 做整层 `dW` 融合外积更新，
  AVX2 按 8 lane 计算 Identity / Clipped / Soft 三种 STE 门控，尾部标量补齐。
  修正 `_mm256_cmp_ps` 全 1 掩码（作为 f32 是 NaN）不能直接乘 1.0 的问题。
- `train_step` 每步只 `pack()` 一次，前向、`dW`、scale 梯度共用同一份 planes；
  `train_step_scalar` 保留旧逐行量化 + 逐元素 STE 路径作为对拍/基准。`train_step_with_grad`
  同步改走 `dense::sgd_update`；`train_step_with_grad_adam` 的 latent 更新仍是逐元素
  Adam，是明确未覆盖项。
- `train-bench` 新增 `--train-steps`，输出标量参考 vs 位平面步与单独 `pack()` 成本。
  读数（4096×576，单线程，3 步/轮，7 轮取最快）：标量 **27.2–27.6 ms/step**，
  位平面步 **1.9–2.1 ms/step（13.4–14.1×；偶发 2.4 ms）**，其中 `pack()` **0.85–0.89 ms/step**。
  同轮 `dX` 8.0–9.5 GMAC/s（33–41×）。
- `cargo test -p trit-train` **21→27**（新增 `from_latent` 2、`dense` 2、`layer` 对拍 2）。
  模块预算新增 `plane/pack.rs`、`dense.rs`、`layer/scalar.rs`、`layer/packed_tests.rs`、
  `bin/bench/{args,train_step}.rs`，当前 1519 个 `.rs` 全部 capped；hazard gate 登记
  两处 AVX2 的运行时探测理由。
- 边界：训练步只做「打包 + 位平面 `row_dot` + 融合 `dW`」，**不是三进制算术加法**；
  `pack()` 仍是每步一次全量量化；Adam 路径未融合 `dW`。

### Changed（第十九轮：位平面反向 `dX`）

- 新增 `crates/trit-train/src/plane/backward.rs`：`PlaneMatrix` 把三值权重按行打成
  `pos`/`neg` 双导轨（1 trit = 2 bit），反向 `dX = Wᵀdy` 不再逐列读 `q[c]`，而是每
  8 列取一个字节掩码、用 AVX2 把 `dy[r] * scale[r]` 加减到 `dX` lane；4 个行累加器
  打散依赖链，尾部按标量补齐。标量参考 `input_grad_scalar` 保留，逐尺寸对拍。
- `TernaryLinear::pack()` 每步只量化一次；`train_step_with_grad` 与
  `train_step_with_grad_adam` 复用同一份 `PlaneMatrix` 算 `dX`、scale 梯度
  （`row_dot`）与 latent 更新，不再二次量化。
- 读数（4096×576，单线程，7 轮取最快，多次复跑）：标量 `dX` **0.23–0.24 GMAC/s**，
  双导轨掩码 **8.8–9.8 GMAC/s**，**37–41×**。`train-bench` 新增反向读数；
  `cargo test -p trit-train` **14→21**，覆盖非 64 倍列、AVX2/标量对拍、SGD 与 Adam 接入。
- 边界：反向只做「双导轨选符号 + f32 累加」，**不是三进制算术加法**；非 x86_64 或
  列数 <8 回退标量；`dW` 仍按元素走 STE，前向点积仍是标量参考。台账新增 C081
  （`docs/ERRORS.md` L171），登记 `plane/backward.rs`（430 行），当前 1513 个 `.rs`
  全部 capped。

### Changed（第十八轮：DeliveryReceipt 改为纯 Rust 持久化）

- 新增 `crates/trit-orch/src/delivery.rs`：把 `receipt::DeliveryReceipt` 的内存四态
  扩成可审计的落盘账本。账本 `trit-delivery/1` 绑定 `packet_id + packet_sha256 +
  from/to`；每条记录带 `at/actor/evidence/note`；顺序不可跳，`sent` 只能由 `from`
  登记，后三态只能由 `to` 登记，`acted` 必须带仓库相对证据，时间倒退与包字节改写
  一律拒绝。
- 新增 `trit-orch delivery` CLI（`sent/attach/deliver/read/act/advance/verify/check/show/gate`）：
  stdin 一份 JSON，账本默认写 `<root>/.agent/delivery/<packet-id>.json`；`gate` 只在
  交接门为 `True` 时补 `sent+delivered`，**绝不自动写 read/acted**；`verify` 输出
  `complete/incomplete/missing/invalid` 并可用包文件复核 SHA-256；`check` 是只读预检，
  一次返回 `gate/ready/receipt`，不落账。
- 删除 `tools/delivery_receipt.py` 与 `tools/selftest.ps1` 的 AW1–AW3：不再维护
  Python DeliveryReceipt 或 Python attach 路径；相关宿主集成与文档统一指向 Rust
  `trit-orch delivery`。Python 全仓自测由 **719→716**（去掉 AW 3 项），Rust 侧
  `cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check` **9/9**。
- 台账：C079 改为 `cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check`；
  `docs/engineering/AGENT-DELIVERY.md` 重写为 Rust 用法/边界；`docs/ERRORS.md` L169、
  `AGENT-COORDINATION.md`、`docs/README.md` 索引同步。
### Added（统一运行时日志）

- 新 crate `trit-log`（零依赖）：`error!/warn!/info!/debug!/trace!` 宏、`TRIT_LOG`
  级别与前缀过滤（`target=level` 逗号表，最长前缀胜出）、`TRIT_LOG_FILE` 追加写、
  `TRIT_LOG_FORMAT=text|jsonl`（JSONL 一行一条，`ts/level/target/msg`）、UTC 毫秒
  时间戳。默认 `info`，迁移前打得出来的诊断默认仍可见；`cargo test -p trit-log` 8/8
  + doctest。边界：单锁串行、无轮转/压缩/指标/trace 关联 ID。
- 全仓诊断迁移：`crates/*/src` 192 处 `eprintln!` 按语义改 `error!/warn!`（48 处
  保留——41 处用法/帮助文本、7 处 `FAIL ` 前缀的 stderr 契约行，那是对外 UI，不是日志）；
  `trit-parts` 训练、深度、纹理长任务 41 处进度叙述改 `info!/debug!`（续跑、
  step/loss、ckpt、适配器、跳过原因）。`println!` 里的结果输出（表格、JSON、清单、
  裁决）保持 stdout 不变。
- `docs/engineering/LOGGING.md`：口径（stdout 结果 / stderr 诊断）、级别选择表、
  环境变量、迁移现状与诚实边界；`docs/README.md` 建索引。

### Changed（第十七轮：直算 IR 的交换律规范化与死代码消除）

- `direct` 的 lowering 拆到 `crates/trit-build/src/direct/lower.rs`；`&` / `|` / `^` / `<=>`
  先按 IR 下标做交换律规范化再查 CSE，镜像子式共用一个节点：`(a & b) | (b & a)`
  的 IR 从 5 条降到 4 条；`=>` 不可交换，不参与重排。
- 新增 IR 级死代码消除 `prune_dead`：从根反向标记可达节点，再按原顺序压缩、重编号；
  `lower` 出口统一过这一遍。当前 lowering 不产生孤儿节点，这一遍是给后续重写/常量折叠留的兜底，
  行为用合成 IR 测试钉住。
- 语义不变：三种代数下四个可交换算子的 3×3 表逐格对称性有测试；`--verify-c` 12 变量复跑
  **531,441/531,441** 行通过，`direct.c` 仍 **1,628 B**。
- `BUILD_VERSION` 5 → 6：`direct.c` 的语句顺序可能变化，旧缓存必须失效。
- 测试：新增 `direct/lower/tests.rs` 5 条（表对称性、镜像子式共用、操作数定序、孤儿压缩、
  真实表达式无孤儿），单测 38 → 43。
### Added（第十六轮：TTIR → C 直算后端）

- `trit-build` 新增 `--backend table|direct|both`（默认 `table`，旧产物逐字节不变）：
  `direct` 产出 `direct.c` —— 表达式降成**线性 IR**（每个节点一条 `int8_t tN = ...;`），
  再做同构子式 CSE；运行时按节点顺序算，不展开 3ⁿ 表。12 变量实测 `direct.c` **1,628 B**，
  同一表达的 `lookup.c` 是 **2,303,277 B**。
- 语义表不手写：`&` / `|` / `^` / `=>` / `<=>` 的 3×3 表与 `!` 的 3 表全部由
  `trit-core::Algebra` 现算（K3 / Ł3 / B3 各一套），测试再拿 `trit_eval::eval` 逐赋值对拍。
  生成函数 `int8_t trit_direct(const int8_t *vars, unsigned nvars)`；`nvars` 不足按 X 返回 0，
  fail-closed，不读越界内存。
- 新增 `--verify-c`：生成驱动器，用 `CC`/`cc`/`gcc`/`clang` 编译 `direct.c` 并**逐行读 `truth.csv` 对拍**；
  12 变量 **531,441/531,441 行**通过（本机 0.9 s，含 19.6 MB CSV 读写与编译）。
- 边界与 `lookup.c` 一致：只出 C 源码，执行仍交给 C/Rust 工具链；Verilog 读入的设计没有表达式，
  `--backend direct|both` 明确报错（不静默少产物）。
- 为守住模块预算，把产物层（`truth_csv` / `lookup.c` / `emit_artifacts` / `write_artifact`）
  从 `main.rs` 拆到 `crates/trit-build/src/artifacts.rs`；`direct.rs` 独立成模块。
- 测试：`direct/tests.rs` 4 条（六张表逐格对拍 `eval`、IR 全赋值对拍、CSE、渲染形状），
  `tests/direct_c.rs` 6 条（direct 产物/默认 table 不变/both 与 table 的 `truth.csv`+`tritbin`
  逐字节相同/缓存键含后端/Verilog 边界/`--verify-c` 27 行；最后一条只在 Unix 跑）。
### Added（第十五轮：交接包 DeliveryReceipt 四态账本）

- 新增 `tools/delivery_receipt.py`：`sent → delivered → read → acted` 四态账本，
  每个状态记录 `at/actor/evidence/note`；`sent` 绑定交接包字节 SHA-256，
  `delivered/read/acted` 的 actor 必须是包里的 `to`，顺序不可跳，`acted` 必须带
  仓库相对证据；包字节改写后拒绝续账，`verify --packet` 判红。
- 账本默认 `.agent/delivery/<packet-id>.json`；`.gitignore` 与
  `tools/handoff.py` 的 `SKIP_UNTRACKED` 同步跳过它，登记 `sent` 后同一棵树的
  `handoff gate` 仍是 `True`，不会把本机账本当成源码变更。
- `verify` 三态：四态齐全 exit 0；只到中间态 exit 1；坏账本/坏 id exit 2；
  `--json` 输出 ASCII 单行，`show` 保留中文可读账本。
- `tools/delivery_receipt.py --self-test` **19/19**：sent 幂等、顺序不可跳、
  actor 不匹配、acted 缺证据、机器路径拒绝、包字节改写、只到 sent 的 incomplete、
  坏账本 shape。
- `tools/selftest.ps1` 新增 AW1-AW3：工具自测 19/19；`handoff create → sent →
  deliver → read → act → verify complete` 且 `sent` 后 handoff gate 仍为 True；
  只登记 sent 的账本 verify=incomplete（exit 1）。全仓 **716→719 passed**。
- 文档/台账：新增 `docs/engineering/AGENT-DELIVERY.md`；`AGENT-COORDINATION.md`
  补四态边界与 `.agent/delivery` 跳过项；`docs/ERRORS.md` L169；C079；
  `docs/README.md` 索引同步。

### Fixed（Windows 跨进程台账锁：delete-pending 的 Access Denied 重试）

- `crates/trit-orch/src/trace_store/lock.rs`：Windows 在锁文件刚关闭、目录项仍处于
  delete-pending 时，`create_new` 可能返回 `PermissionDenied` 而不是 `AlreadyExists`；
  旧实现只重试 `AlreadyExists`，跨进程台账测试偶发 `ledger.lock: Access is denied. (os error 5)`。
  现在把 Windows 的瞬时 `PermissionDenied` 按争用重试：路径可见时等到 `LOCK_TIMEOUT`，
  路径不可见时只给 2 秒 grace，真实 ACL 拒绝仍 fail-closed；`Drop` 的删除也做 20 次
  10ms 短重试，避免析构里只删一次就放弃。
- 回归：`cargo test -p trit-orch --test ledger_cross_process` 本机连跑 10 次全过；
  `cargo fmt --check`、`cargo clippy -p trit-orch --all-targets -- -D warnings` 通过。

### Fixed（e-graph 提取：合并后的旧子 id 让根退化成 X）

- `crates/trit-build/src/egraph.rs`：`union` 之后 `classes` 里仍存着指向被并掉 class 的
  旧子 id，而 `extract` 的代价表只按根 id 建键——旧 id 查不到代价，整个根就退化成常量
  `X`，CLI 报「化简/重写结果与原文不等价（内部错误）」。修法：`rebuild` 里把存活 class
  的 kind 子节点改写到根 id 并去重（`canonicalize_kinds`），`kind_stats` 查代价前也按根
  解析；提取逻辑拆到 `egraph/extract.rs`，在模块预算内（台账只收紧，未抬高）。
- 回归：`((a => b) <=> (!a | b)) ^ c` 此前在默认饱和下无法构建（只有 `--egraph-rounds 0`
  能过），现在退出 0、`truth.csv` 与不饱和路径**逐字节相同**。新增
  `egraph::tests_regression::equiv_xor_chain_does_not_degrade_to_unknown`、
  `equiv_forms_keep_semantics_in_every_algebra` 与 `tests/egraph_equiv.rs` 端到端各一条；
  `cargo test -p trit-build` 全绿。
### Added（第十四轮：稳定性/抖动探针）

- 新增 `tools/stability_probe.py` 与 `stability/1` 清单：按命令重复执行，记录每次
  `exit`、耗时、stdout+stderr 的 SHA-256 与字节数，不保存原始输出。
- 分类拆开：`stable-pass`（全过、输出一致、耗时比在阈值内）、`stable-fail`
  （全失败且输出一致，确定性失败不是 flaky）、`flaky`（退出码混判）、
  `nondeterministic`（全过但输出指纹不同）、`jittery`（全过但 max/min 耗时超阈值）、
  `unstable-fail`（全失败但退出码/输出还在变）、`unknown`（超时/启动失败）。
- `stability/1` 支持顶层与逐命令覆盖 `repeat`（2..50）、`warmup`（0..5）、`timeout_s`、
  `max_duration_ratio`、`require_identical_output`；CLI 支持 `--repeat` / `--warmup` /
  `--timeout-s` / `--max-duration-ratio` / `--lenient-output` / `--json` / `--out`。
- 实跑 `cargo test -p trit-orch --test ledger_cross_process` 5 次暴露冷启动问题：
  首跑 35.9s、后续 2.2–9.4s，不预热会把编译时间误判成 `jittery`。`warmup` 预热
  运行只把耗时/输出指纹排除在测量外，退出码仍参与 flaky 判定，首次失败不能被
  “洗掉”；预热超时/启动失败仍按 `unknown` fail-closed。
- 退出码：`0` stable、`1` failed/unstable、`2` 坏调用、`3` unknown；清单缺失/坏 JSON/
  schema 不对/逃逸 root/命令超时/启动失败都 fail-closed，`unknown` 不当通过。
- 超时杀进程树（Windows `taskkill /T /F`，POSIX 新 session + `killpg`），避免 shell
  退出后子进程继续跑、占住临时目录。
- 探针接进 `agent_verify` 默认链（有 `.agent/stability.json` 才自动启用）：
  `alignment` 之后、`journal-begin` 之前运行；`--stability` 强制清单，
  `--no-stability` 关闭自动发现；只有 `exit 0 + status=stable` 放行，
  `flaky` / `nondeterministic` / `jittery` / `stable-fail` / `unknown` 全部在
  `run` 前拒绝。清单命令先按同一 profile 过 `policy.py`，不能绕过命令策略。
  回执新增 `stability` 段（状态/分类计数/失败命令/报告路径+哈希），完整报告在
  `target/agent-stability/stability-gate.json`。
- `tools/agent_settings.py` 新增 `stability` 设置（默认 `enabled=true`，
  清单 `.agent/stability.json`，外层 watchdog `timeout_s=1800`）；清单路径必须
  留在项目内，坏 shape 直接报错。
- `tools/selftest.ps1` 新增 ST2-ST6：稳定通过进入 run、确定性失败拒绝、
  flaky 拒绝、`--no-stability` 跳过、清单命令被 policy 拒绝时不执行探针；
  全仓 **711→716 passed / 0 failed / 0 skipped**。
- `tools/stability_probe.py self-test` **38/38**（新增 warmup 去冷启动、warmup
  失败不洗白、warmup 越界分支）；ST1 自测改为直接喂 `_classify` 构造样本，
  不再用真实 sleep 计时，避免满载机器把测试自身判成 jittery。
  `tools/selftest.ps1` 的 ST1 先把探针自测接进
  全仓（710→711），ST2-ST6 再覆盖链集成。
- 文档/台账：新增 `docs/engineering/AGENT-STABILITY.md`；`docs/ERRORS.md` L168；
  C078；`docs/README.md` 索引同步。

### Added（第十三轮：每个 goal 必须被需求覆盖）

- `alignment_gate.py` 不再把“树里存在任意需求”当成目标覆盖：遍历每条 requirement
  的父链，要求每个 goal 至少被一条父链经过，否则 `goal-uncovered`、状态
  `unaligned`、run 不启动。需求挂在子目标上时，它和祖先 goal 都算覆盖。
- `coverage.goals_covered` 从布尔“有需求=1”改为**实际覆盖的 goal 数**；2 个 goal
  只有 1 个有需求时记 `1/2`。`--lenient` 不降级空挂目标，结构断链永远拒绝。
- `agent_verify` 的 `alignment` / `alignment.post` 回执增加 `coverage` 块，
  `goals_covered` 在预检和 post-run 都可审计，不再只存在于 CLI 文本。
- `tools/selftest.ps1` 新增 AL40：G1 根 + G2 空挂子目标、需求只挂 G1→preflight
  `refused by alignment`，`counts.goals=2`、`coverage.goals_covered=1`，run 不启动；
  `$alTotal` 39→40。
- `alignment_gate.py self-test` 98→**101/101**；stress 仍 200 用例、0 errors；
  全仓 `tools/selftest.ps1` **710 passed / 0 failed / 0 skipped**（含 AL27–AL40）。
- 文档/台账：`AGENT-ALIGNMENT.md` 补“每个 goal 必须被需求覆盖”与回执 coverage；
  `docs/ERRORS.md` L167、C077、`docs/README.md` 同步。

### Added（第十二轮：声明变更必须实际发生）

- `alignment_gate.py` 新增“声明变更兑现”检查：实际变更集已知时，每条
  requirement 的每条 `changes` 都必须有见证——字面路径精确出现、glob 至少命中
  一条实际路径；缺失记 `declared-change-missing`，`must` 永远拒绝，`strict` 下
  `should` 拒绝、`--lenient` 下只警告。
- 新增 `--changed-set`：显式标记实际变更集已知且完整；空集也必须兑现声明，关闭
  “no-op run 仍 aligned”的洞。单独 `--changed` 仍只是覆盖子集，不强制所有声明兑现；
  `counts.changed_known` 区分“完整已知”（1）和“预检/子集”（0）。
- `agent_verify` 的 `alignment-post` 始终传 `--changed-set`；`alignment.post.counts`
  增加 `changed_known`。`coverage` 增加 `requirements_with_changes` /
  `requirements_changes_realized`。
- `tools/selftest.ps1` 新增 AL39：声明 `pkg/core.py` 但 plan 只跑 `true`→post
  `unaligned after run`（changed_known=1, changed=0）；AL27/AL30/AL31/AL32 改用
  会实际写 `pkg/core.py` 的 plan。`$alTotal` 38→39。
- `alignment_gate.py self-test` 90→**98/98**；stress 仍 200 用例、0 errors；
  全仓 `tools/selftest.ps1` **709 passed / 0 failed / 0 skipped**（含 AL27–AL39）。
- 文档/台账：`AGENT-ALIGNMENT.md` 补声明变更兑现与 `changed_known` 口径；
  `docs/ERRORS.md` L167、C077、`docs/README.md` 同步。

### Added（第十一轮：non-goal 对象级排除与声明范围）

- `tools/alignment_gate.py` 的 `non_goals` 新增 `artifacts`/`evidence` 显式排除列表：
  引用必须存在；requirement 引用被排除的 artifact/evidence 直接拒绝，未被引用的
  排除对象不误报。
- 预检新增声明范围重叠：产物路径命中 `non_goals.paths`、requirement 的 `changes`
  或 `allow_unlinked` 与 non_goal 字面路径有交集（字面/glob）或 glob 完全相同，
  都在 run 前拒绝（`non-goal-artifact-path` / `non-goal-scope`）。不同 glob 的
  相交不猜，实际 run 后的 `alignment-post` 仍用真实路径兜底。
- `tools/selftest.ps1` 新增 AL38：non_goal 对象级排除被 requirement 引用时
  preflight 拒绝、run 不启动；`$alTotal` 37→38。
- `alignment_gate.py self-test` 79→**90/90**；stress 仍 200 用例、0 errors；
  全仓 `tools/selftest.ps1` **708 passed / 0 failed / 0 skipped**（含 AL27–AL38）。
- 文档/台账：`AGENT-ALIGNMENT.md` 补 non-goal 对象级排除与 glob 相交边界；
  `docs/ERRORS.md` L167、C077、`docs/README.md` 同步。

### Added（第十轮：证据绑定实际 run 命令）

- `tools/alignment_gate.py` 新增 `alignment/3`：沿用 `alignment/2` 的单根目标树，
  evidence 增加 `kind`（`file`/`run`）与 `command`；`kind=run` 必须点名证据文件。
  `must` 需求至少一条 run-bound 证据，strict 下 should 同，lenient 只降 should，
  may 只警告。预检记 `counts.provenance`（声明），不冒充已执行。
- `alignment_gate.py` 新增 `--run-command`：post-run 可把本次成功命令传入；命令按
  空白/路径分隔符/大小写归一后精确匹配，匹配成功才记 `provenance_verified`。
- `tools/agent_verify.py` 的 post-run `alignment-post` 自动传入本次 `run[]` 中
  exit=0 的命令；v3 证据命令没有实际跑过时 `evidence-not-executed`，最终 verdict
  `unaligned after run`，journal/成本/记忆仍保留。
- `tools/selftest.ps1` 新增 AL36–AL37：v3 声明命令实际跑过→post 升级 provenance；
  声明命令没跑→post 拒绝且 `provenance_verified=0`。`$alTotal` 35→37。
- `alignment_gate.py self-test` 65→**79/79**；stress 仍 200 用例、0 errors；
  全仓 `tools/selftest.ps1` **707 passed / 0 failed / 0 skipped**（含 AL27–AL37）。
- 文档/台账：`AGENT-ALIGNMENT.md` 补 v3 schema、命令绑定、declared/verified 区别、
  诚实边界；`docs/ERRORS.md` L167、C077、`docs/README.md` 同步。

### Added（第九轮：run 后对齐复核）

- `tools/agent_verify.py`：新增 post-run `alignment-post`。`journal-end` 拿到
  `journal: added/deleted/modified` 的实际仓库相对路径后，用同一份清单和同一
  套 gate 重新检查产物/证据哈希与 locator、未挂变更、non-goal、需求链；不再是
  “开工前声明自洽就算通过”。漂移时 verdict `unaligned after run`、exit 1，
  journal/成本/记忆仍记录，不提前丢弃已发生的写入。
- `journal-end` 本身失败（退出码非 0/1）时，post 记为 `unknown` 并 fail-closed；
  显式放在 root 内的 `-Store` 会被过滤出“产品变更”，避免 journal 自己的快照
  被误判为漂移。
- 回执 `alignment.post` 记录 `manifest/status/score/must_score/counts/failures/warnings`，
  保持嵌套在既有 `alignment` 稳定字段内。
- `tools/selftest.ps1` 新增 AL33–AL35：run 写未挂文件拒绝、只改声明路径仍 aligned、
  改带 `sha256` 产物后哈希漂移拒绝；`$alTotal` 32→35。
- 文档/台账：`docs/engineering/AGENT-ALIGNMENT.md` 补 run 后复核与诚实边界；
  `docs/ERRORS.md` L167、`.agent/checks/registry.json` C077、`docs/README.md`
  同步；全仓 `tools/selftest.ps1` **705 passed / 0 failed / 0 skipped**（含 AL27–AL35）。

### Added（第八轮：对齐清单目标层级与骨架生成）

- `tools/alignment_gate.py` 新增 `alignment/2`：`goals` 单根目标树，goal 可带
  `parent` 形成子目标；必须有且只有一个 `parent=null` 的根，每个子目标的父链
  必须落到该根，断链/成环/多根/未知父目标都 fail-closed。需求可挂到子目标，
  但需求父链最终仍须落到根；旧 `alignment/1` 与 `goal` 单对象保持兼容，混用
  `goal`/`goals` 直接拒绝。`counts` 新增 `goals`，`agent_verify` 回执同步保留。
- `tools/alignment_gate.py` 新增 `scaffold`：从 `--goal` 与重复的
  `--requirement` 生成 `alignment/2` 骨架；`artifacts/evidence/changes` 故意
  留空，gate 仍会拒绝，避免“生成清单=对齐”。已有清单默认不覆盖，`--force`
  才重写；输出路径必须留在 root 内。
- `tools/agent_verify.py` 的 alignment 回执 `counts` 增加 `goals`；`tools/selftest.ps1`
  新增 AL32（v2 子目标链经 `agent_verify` 通过并记录 `goals=2`），`$alTotal`
  31→32。
- `tools/alignment_gate.py self-test` 47→**65/65**；`stress --cases 100` 仍为
  200 用例、0 errors；`agent_settings --self-test` **30/30**；全仓
  `tools/selftest.ps1` **702 passed / 0 failed / 0 skipped**（含 AL27–AL32）。
- 文档/台账：`docs/engineering/AGENT-ALIGNMENT.md` 补 v2 schema、scaffold、
  检查表与诚实边界；`docs/ERRORS.md` L167、`.agent/checks/registry.json` C077
  同步覆盖；`docs/README.md` 更新索引。

### Added（第七轮：智能体目标/需求/产物/证据/变更对齐门）

- `tools/alignment_gate.py`：新增 `alignment/1` 清单与 fail-closed 门。
  单一 goal；每条 requirement 必须显式 `parent` 且父链终止在 goal（断链/成环拒绝）；
  `artifacts/evidence` 引用必须存在且指向仓库内真实文件，支持 `sha256` 与
  `Lx`/`Lx-Ly`/`text:<片段>` locator；`must` 必须有有效产物+证据，`strict`
  下 `should` 同，`--lenient` 只降为 warning；本次 `changed` 每个路径必须挂到
  requirement 的 `changes` 或 artifact 路径；落进 `non_goals` 路径直接拒绝；
  requirement 间 `contradicts` 直接拒绝；绝对路径、`..` 逃逸、符号链接逃出
  root 拒绝；清单缺失/坏 JSON/schema 不符返回 `unknown`（退出码 3），不当作
  通过。自测 **47/47**；`stress --cases 100` 生成 **200 用例**，valid
  100 aligned、mutated 100 rejected、0 errors。
- `tools/agent_settings.py`：新增 `alignment.enabled/manifest/strict` 默认与
  校验；`manifest` 必须是非空项目内相对路径；回执只回显 `enabled/strict`，
  不暴露路径。自测 **30/30**。
- `tools/agent_verify.py`：新增 `--alignment <manifest>`、`--alignment-lenient`；
  alignment 步骤位于 `constraints` 之后、`claim-audit`/`journal-begin` 之前，
  非 aligned 时 verdict `refused by alignment`、exit 1、不启动 `run`；回执新增
  `alignment` 稳定字段（manifest/status/score/must_score/counts/failures/warnings）。
- `tools/selftest.ps1`：AL 组新增 AL27–AL31（有效清单继续 run、must 缺证据拒绝、
  清单缺失 unknown、lenient 只警告、不传 `--alignment` 自动发现），`$alTotal` 26→31。
- `.agent/checks/registry.json` 新增 C077（fast tier，覆盖 L167）；
  `docs/ERRORS.md` 新增 L167；`docs/engineering/AGENT-ALIGNMENT.md` 记录 schema、
  检查表、接入方式、测试读数与诚实边界；`docs/README.md` 增索引行。
- 全仓 `tools/selftest.ps1`：**701 passed / 0 failed / 0 skipped**（含 AL27–AL31）。

### Added（第六轮：上下文预算 + 搜索评分 + 自动推理强度）

- `tools/context_window.py`：1M 窗口 / 850K 触发 / 700K 目标的确定性预算规划器。
  保 system、首末 user、pinned、tool evidence；中间低优先级消息按序丢弃，并把
  索引/角色/关键行写成 `compressed_summary`。锚点 + 摘要仍超目标时
  `status=refused`、退出码 3，不返回半截 transcript；摘要超出证据行上限也拒绝。23/23 自测。
- `tools/search_policy.py`：搜索结果 relevance（覆盖率+BM25+短语）、
  `context_guard` 安全门、权威/新鲜度、MMR 去重、token 硬预算和
  `max_results` 双帽；每条落选带原因。`choose_effort` 按对比/因果/多跳/
  高 stakes/时效/歧义/冲突信号自动选 low/medium/high，并给
  `search_depth/max_results/verify`。22/22 自测。
- `agent_settings.py` 默认档新增 `context/search/reasoning` 三段，校验非法
  envelope、搜索预算/阈值/effort；`receipt_echo` 只回显数值/模式，不带绝对
  路径。设置自测 23/23。
- 注册表新增 C074/C075/C076（fast tier），`selftest.ps1` 新增 AV9/AV10/AV11；
  两个模块各有 `stress --cases 100` 随机不变量测试，`context_search_cross.py`
  14/14 验搜索证据在压缩后仍保留、项目设置两侧共用、溢出退出 3 不返回半截；
  文档 `docs/engineering/AGENT-CONTEXT-SEARCH.md` 与 `docs/ERRORS.md`
  L163/L164/L165 记录机制、阈值和诚实边界。

### Fixed（第六轮补：AN3 并发沙盒宿主指纹）

- `tools/sandbox_run.py`：宿主指纹不再把 `.git` 目录 mtime 和瞬时
  `.git/index.lock` 当作写入；`handoff.state` 在 `git status` 被并发锁挡住时
  重试 3 次。`--self-test` **43/43**（新增“git dir mtime alone is not
  host-mutated”“file write under .git is host-mutated”两条断言）；
  `sandbox_matrix --cases 40 --parallel 8` 连续 **4 次 40/40**。
- `tools/selftest.ps1`：Python 解释器解析器改为解析 PowerShell alias 的
  `Definition`。此前 `python` 是 alias 时 `Get-Command().Source` 为空，循环
  落到 `py`（另一个解释器，没有 `openpyxl`），导致 AT1/AT2/AU2 假失败；现在
  11 个选择点统一走 `Resolve-Python`。
- `tools/cmd_driver.py`：新增 `${PYTHON}` 变量（= 正在运行 driver 的
  `sys.executable`）；`testdata/work-bench/ptc-plan.json` 用它代替 PATH
  `python`，避免宿主 PATH 指向另一个缺失 `openpyxl` 的解释器。PTC 计划
  4 步全过、quality-gates 13/13、retries 0。
- 本轮收口后全仓 `tools/selftest.ps1`：**696 passed / 0 failed / 0 skipped**。

### Added（第五轮：多用户设置 + 一次性审计 + 静态/动态/运行时安全门 + 100+ LSP 注册表）

- `tools/agent_settings.py`：用户级 `%APPDATA%\trit\agent\settings.json`（POSIX
  `$XDG_CONFIG_HOME/trit/agent/settings.json`）、项目 `.agent/settings.json`、
  `--settings` 文件与 CLI 参数四级覆盖；默认档 `deepseek-strict`（完整审计回执
  保留、模型读 compact 视图）。设置回执不含本机绝对路径。自测 16/16。
- `tools/agent_audit.py`：把多个 full receipt 和多个 `security-gate` 报告折叠成
  一个 `agent-audit/1` PASS/FAIL；compact/delta/篡改/root 失配/高危扫描均判红；
  `--receipt` 可直接从回执 `security.report` 自动拉扫描报告并校验 sha256。
  自测 14/14。
- `tools/security_gate.py`：统一静态/依赖/lint/unsafe/SAST/动态 fuzz/运行时 MCP
  adapter，输出 `security-gate/1`；必需扫描器缺口 fail-closed，可选缺口只可见；
  用户 `security.commands` 只走 argv，不经过 shell。自测 19/19。真实 `quick` 扫描
  本仓发现并修复 `libsqlite3-sys 0.37.0`（RUSTSEC-2026-0459）与
  `rustix 1.1.5`（RUSTSEC-2026-0486）两个 high；`rusqlite` 升到 `=0.41.0`、
  `rustix` 升到 `1.1.6` 后 `cargo audit` 为 0 vulnerabilities，剩 2 条 medium
  unmaintained（`fxhash`、`rustls-pemfile`）。`rusqlite 0.41` 需要 rustc 1.89，
  本仓 MSRV 由 1.88 上调到 1.89（CI 与 `required-checks.txt` 同步）。
- `tools/lsp_registry.json` + `tools/lsp_registry.py`：138 条 LSP 注册表，覆盖
  Rust/C/C++/Go/Python/TS/JS/Java/C#/Ruby/PHP/Kotlin/Scala/Clojure/Elixir/Haskell/
  OCaml/F#/Terraform/Ansible/Docker/GraphQL/Prisma/Zig/Nim/R/Julia 等；命令
  `list|detect|plan|install|probe`，`probe` 发真实 LSP `initialize` 帧；
  `install --apply` 只允许 allowlist 包管理器与已审核配方。自测 13/13。
- `agent_verify`：新增 `--settings`、`--security`、`--security-mode`；安全门在
  preflight 之后、handoff 之前执行，高危拒绝时 `run` 永不开始；回执写报告相对路径
  与 sha256。默认 `security.enabled=false`，显式 `--security` 或项目设置才跑，
  避免旧链每条命令都付扫描成本。
- `.github/workflows/ci.yml`：新增 `security gate (quick, fail-closed)` job，
  self-test + secrets/privacy/deps，artifact 保留 7 天；`.github/required-checks.txt`
  同步加入该检查。
- `docs/security/SECURITY-SCAN.md`、`AGENT-GUARDRAILS.md`：安全 adapter 矩阵、
  fail-closed/gap 语义、一次性审计和 LSP 注册表边界；明确"注册表覆盖 100+"不等于
  "自动安装 100+"。
- `tools/selftest.ps1`：新增 AV1–AV8，覆盖四个新模块自测、设置/审计/安全门真实
  夹具、`refused by security gate` 不落盘、full receipt + clean scan 一次审计 PASS、
  LSP plan、外部项目扫描；全仓 **693 passed / 0 failed / 0 skipped**。真实
  `security_gate --mode static` 本仓 PASS（clippy/unsafe 0 findings，2 条 medium
  依赖 unmaintained）；`agent_verify` 夹具 full 8,285 B / compact 1,151 B。
- POSIX 修正：`tools/signal.py` 会遮蔽标准库 `signal`，新安全门在 Ubuntu 的
  `subprocess` 超时/kill 路径曾崩在 `signal.SIGKILL`；`security_gate` /
  `agent_verify` 现在在导入 `subprocess` 前临时移开 `tools/`，WSL 复跑安全门
  自测 19/19。`docs/security/SECURITY-SCAN.md` 已补进 `docs/README.md` 索引。

### Added（第四轮：work-bench + PTC + CI/CD）

- `work-bench`：20 个真实工作任务、15 类、81 条确定性检查、20 个负例；参考
  81/81、负例 20/20，`-SelfTest` 182/182，支持 `-Candidates` 只读实际产物。
- `cmd_driver.py`：PTC 风格命令驱动，plan 预检、argv 不经过 shell、逐步 verify、
  不盲重试、错误分类，摘要与本地 receipt 分离；自测 34/34，work-bench 计划
  4/4 步、质量门 13/13、零重试。
- `scripts/agent_quality_gate.py`：CI/发布共用质量门，包装
  `cmd_driver -SelfTest` + `cmd_driver -Plan testdata/work-bench/ptc-plan.json`，
  输出 `trit-agent-quality-gate/v1`，断言 34/34、81/81、20/20、4/4、13/13。
- `.github/workflows/agent-quality.yml`：PR 触及 work-bench / cmd-driver / 夹具时
  在 Ubuntu + Windows 运行质量门，artifact 保留 7 天，不进入 release assets。
- `release.yml`：新增 `agent-quality` 前置门，`build` 依赖它；发布下载 artifact
  限定 `pattern: trit-*`，`agent-quality-evidence` 与 receipt 不暴露给用户；
  `release` job 只在 tag 上发布，手动 dispatch 不会误发。
- `docs/engineering/CI-CD.md`：开发内部（命令、自测、错误分类、receipt、CI job）
  与用户交付（二进制、SHA256SUMS、release notes）分层，CI 预算与排障口径。
- `agent_verify` 回执降 token（不丢判定）：新增 `--model-receipt <path>`，完整审计
  回执照旧保留，另写 compact 路由视图供模型/父代理读取；allow 的通用两行政策文案
  不再逐命令重复，逐条仍保留 `command + exit`，无特殊证据时省略空 `output`；
  新增 `--brief`，成功 stdout 只打命令汇总与 `changes: N`，失败命令才逐条列出。
  同路径保护：`--model-receipt` 与 `-Receipt` 指向同一路径直接拒绝。
  自测新增 AF14b–AF14e（500 条 policy 去重、WARN 保留、模型视图与审计分离、
  brief stdout），全量 selftest **685 passed / 0 failed / 0 skipped**。
  实测（20 命令、2 轮中位、`true`）：full receipt **5,738 B**（原 8,558 B，降 33.0%），
  compact **1,541 B**（full 的 26.9%，省 73.1%），policy 字段 **561 B**（原约 2,860 B
  compact JSON）；bytes/4 仅为上下文代理，不是模型侧 token 实测。
- `cmd_driver.py`：Linux 下 `tools/signal.py` 会遮蔽 stdlib `signal`，使
  `subprocess` 超时后的 `SIGKILL` 路径崩溃；脚本入口在导入 `subprocess` 前移除
  自身目录，`-SelfTest` 在 Linux/WSL 与 Windows 均 **34/34**。这是 CI 的 Ubuntu
  `agent-quality` 门从 0/0 失败恢复为可用的必要修复。
### Fixed（C047 CI 确定性：负载注入不再让容量自测随共享 runner 抖动）

- `capacity_lease.probe` 新增 `load_override`，自测固定 `load1=0.0`，并新增
  `load_override=3.0` 的容量扣减断言；`capacity_lease.py --self-test` 21/21。
  CI 的 C047 不再因为 GitHub 共享 runner 的真实 load1 是 5/6 而误报，容量
  准入逻辑本身不变。
### Added（WSP 均匀位宽对照：4-bit 同字节、5-bit 全量越过 f32）
### Added（WSP-BUDGET：同字节预算分配，L12 STS Spearman +0.0048）
### Added（WSP-BUDGET：同字节预算分配 + 块交换，L12 STS I10 +0.0032/+0.0055）
### Added（WSP-BUDGET：同字节预算分配 + 块交换，L12 STS K10K11 +0.0050/+0.0072）
### Added（WSP-BUDGET：同字节预算分配 + 逐块敏感度，L12 STS F5F7V7 +0.0119/+0.0153）
### Added（WSP-BUDGET：同字节预算分配 + 逐块双向敏感度，L12 STS F5F7V7/R12）

- 新增离线预算规划器 `scripts/wsp_budget.py`：从 safetensors 读 12 层 6 类线性矩阵，
  按含 per-group f32 scale/per-row bias 的真实字节，用权重重建代理 + 拉格朗日/贪心
  选 int2–int5；输出 `budget.json`。新增 `scripts/wsp_budget_variant.py` 做严格同字节
  消融（默认把非 up/down 块重置为 int3，`--require-exact` 校验总字节）。
- 新增 `scripts/wsp_budget_swap.py`：把已有预算里的 int2/int4 位宽平移到另一个同形状块，
  源块回 int3，重算每块字节；默认 `--require-exact`，用于回答“同一个降级/升级放在哪层”。
- `bert6` 接 `TRIT_BUDGET=<json>`：新增 `model/config/budget.rs`，按
  `blocks[].layer/kind/bits` 给每张矩阵选 2/3/4/5 位；2 走现有三值 `QuantLinear`，
  >=3 走 `uniform::build(..., bits)`；只影响 `run/modes` 的量化模型，f32 基线/侧车不变。
- **严格同字节 v6e**：总字节 `10,782,720 B`（与纯 int3 完全相同；含 metadata，
  weight-only 是 `7,962,624 B`）。L12/STS 1,379 对 Pearson `0.820686`、Spearman
  `0.818137`，纯 int3 为 `0.818440 / 0.813362`；Δ `+0.002246 / +0.004775`。
  10k 配对 bootstrap Spearman 95% CI `[+0.002017, +0.007754]`（候选更好 99.98%），
  Pearson CI `[-0.000307, +0.004941]` 跨 0，只算 Spearman-only 小胜。
- **严格同字节 I10**：把 v6e 的层 11 `intermediate.dense` int2 平移到层 10，总字节仍
  `10,782,720 B`。全量 Pearson `0.821621`、Spearman `0.818898`，相对纯 int3
  `+0.003180 / +0.005536`；10k CI `[+0.000157, +0.006370]` /
  `[+0.002192, +0.009004]`，两个下界都过 0。I10 对 v6e `+0.000934 / +0.000761`，
  CI 跨 0，只能算点估计更好；距纯 int4 Spearman 仍差 `0.013149`，不是“3-bit 追平 int4”。
- **严格同字节 K10K11**：在 I10 上把 Q3、K4 两个 int4 升级移到 K10、K11，总字节仍
  `10,782,720 B`。全量 Pearson `0.823479`、Spearman `0.820549`，相对纯 int3
  `+0.005039 / +0.007187`；10k CI `[+0.001919, +0.008219]` /
  `[+0.003737, +0.010819]`，两个下界都过 0。对 I10 `+0.001858 / +0.001651`，
  50k CI `[+0.000591, +0.003120]` / `[+0.000048, +0.003272]`，Spearman 是薄优势；
  对 v6e Spearman CI 跨 0；距纯 int4 Pearson `−0.014026`、Spearman `−0.011498`。
- **运行时字节账**：`weight_format` 在 `TRIT_BUDGET` 下按每块 `rows/cols/bits` 与
  `group` 复算实际总字节，输出 `accounting="actual_bytes_with_metadata"`、
  `budget_actual_bytes`、`budget_weight_bytes`、`budget_metadata_bytes`、
  `mixed_bits`、`budget_group`；`weight_bytes` 改为实际总字节，不再按全局
  `TRIT_WEIGHT_BITS` 报账。L12/K10K11 smoke：`10,782,720 / 7,962,624 / 2,820,096`。
- **逐块 `3→2` 全量敏感度表（M1.3）**：新增 `scripts/wsp_budget_perturb.py`，
  以纯 int3 为 base，对每个线性矩阵单独降 int2，各跑 1,379 对；72 行中 29 块双升、
  38 块双降、5 块混合。最耐降级是层 5–9 的 f/v/i/o（`7f +0.005461`、
  `7v +0.004741`、`8v +0.004321`、`5f +0.004127` ΔSpearman），最不能碰是
  late key（`11k −0.009777`、`11v −0.008801`、`10k −0.004831`）。单块 Δ 不能相加。
- **严格同字节 `F5F7V7`**：用表把供体换成 F5/F7 两张 384×1536 f 与 V7 一张
  384×384 v 降 int2；int4 仍是 Q0–Q2、K0–K3、K10/K11，总字节仍 `10,782,720 B`。
  全量 Pearson `0.830384`、Spearman `0.828678`，相对 K10K11
  `+0.006905 / +0.008129`（10k CI `[+0.002167, +0.011700]` /
  `[+0.002507, +0.013961]`，双指标过 0）；相对纯 int3 `+0.011944 / +0.015317`。
  但 128 上只有 `0.898538 / 0.928299`，比 K10K11 低 `−0.006245 / −0.008888`，
  **128 与全量符号相反**；两者 `proxy_err_ratio` 仍同为 `0.91552`。
  距纯 int4 `−0.007121 / −0.003369`，50k CI 仍跨 0，不能写“追平 int4”。
- **逐块 `3→4` 全量敏感度表（M1.4）**：同一 `wsp_budget_perturb.py --bits 4`
  以纯 int3 为 base，对每个线性矩阵单独升 int4，各跑 1,379 对；72 行中 45 块双升、
  17 块双降、10 块混合。升级收益不均匀：`10v +0.002110`、`8o +0.001236`、
  `1k +0.001106` 较值，`11k` 只有 `+0.000207`；`8v −0.000899`、`3v −0.001958`
  等反而双降。**降级伤害与升级收益不是同一张曲线，单块 Δ 仍不能相加。**
- **严格同字节 `R12`**：F5/F7 两张 384×1536 f + V7/V8/V9/V6 四张 384×384 v 降 int2，
  12 张 384×384 升 int4（`6 int2 / 54 int3 / 12 int4`），总字节仍 `10,782,720 B`。
  全量 Pearson `0.833671`、Spearman `0.835411`，相对 F5F7V7
  `+0.003287 / +0.006733`（Spearman 50k CI `[+0.002300, +0.011308]` 过 0，
  Pearson CI 跨 0）；相对纯 int3 `+0.015231 / +0.022050`。相对纯 int4
  Pearson `−0.003834`、Spearman `+0.003364`，两个 50k CI 都跨 0；对 R10
  `+0.000670 / +0.001035` 也两个 CI 都跨 0。只能写“Spearman 点估计反超 int4”，
  不能写“3-bit 全面追平/超过 int4”。128 上 `0.899405 / 0.929708`，仍低于 K10K11。
  按 6 个来源拆开，`R12` 对 F5F7V7 是 4 胜 1 平 1 负，但对纯 int4 是 **0/6 胜**
  （MSRvid/headlines 各低 `−0.017`）；总体 Spearman 反超更像跨来源排序/校准效应。
- **`R15` 反证 int4 数量**：15 个 int4 的全量 `0.832161 / 0.835268`，两个指标都低于
  `R12` 的 12 个 int4；位置比数量重要。`R12` 仍是同一批 1,379 对上的 in-sample
  搜索，没有 held-out / 第二模型；数据里 2,758 个句子 ID 全部唯一，按 pair 切分
  天然 sentence-disjoint，但本轮还没做切分复验，不能当留出验证。
- **外部三套复验（M1.5）**：同一 L12，`mteb/sickr-sts`、`mteb/sts12-sts`、
  `mteb/sts13-sts` test 各前 1,000 对。SICK-R：纯 int3 `0.794947 / 0.713724`，
  `v6e` `+0.003083 / +0.002689`，`I10` `+0.004302 / +0.004342`（双 10k CI
  过 0），`K10K11` `+0.005282 / +0.005375`（双 CI 过 0），`R10`
  `−0.006884 / −0.003471`，`F5F7V7` `−0.003966 / −0.003211`，`R12`
  `−0.004961 / −0.004868`。STS12：int3 `0.740258 / 0.704207`，I10
  `+0.005010 / +0.004523`，K10K11 `+0.004460 / +0.003097`，R10
  `+0.012910 / +0.014696`（双 CI 过 0），R12 `+0.007176 / +0.009035`。
  STS13：int3 `0.786142 / 0.802354`，R12 `+0.021556 / +0.017861`（双 CI
  过 0），R10 `+0.021610 / +0.017299`（双 CI 过 0），F5F7V7
  `+0.015209 / +0.012291`（双 CI 过 0），I10 `+0.002127 / +0.001906`，
  K10K11 `−0.000308 / −0.000291`。**已测 6 个同字节配置里只有 v6e/I10
  三套外部点估计全正（I10 仅 SICK-R 双 CI 过 0）；K10K11 在 STS13 轻微负，
  R10/R12/F5F7V7 在 SICK-R 负。STS 全量仍是 R12 > K10K11 > I10，没有单一
  候选同时赢 in-domain 和外部。** I10 vs K10K11：SICK-R
  `−0.000980 / −0.001033`，STS12 `+0.000550 / +0.001426`（CI 都跨 0），
  STS13 `+0.002435 / +0.002197`（双 CI 过 0）。三套外部都有句子跨 pair 复用
  （1,088 / 1,891 / 1,898 唯一句 / 各 1,000 对），不是 sentence-disjoint。
  逐配置读数与 bootstrap 已落为 `docs/research/data/wsp-budget-external-3set.tsv`
  （24 行）与 `wsp-budget-external-bootstrap.tsv`（54 行）。
- **第二模型 L6 复验（M1.6）**：`all-MiniLM-L6-v2`（6 层/384 hidden）全量
  STS 1,379 对；f32 `0.827406 / 0.820325`，纯 int3 `0.814594 / 0.810425`
  （`−0.012813 / −0.009900`），纯 int4 `0.826061 / 0.819354`
  （`−0.001346 / −0.000971`）。**L12 候选不能按层号搬**：绝对层号投影的
  I10/K10K11/R12 都低于 L6 纯 int3（ΔS `−0.0011` 到 `−0.0033`）；输出端
  对齐缩放的 R12 尾段 `3/30/3` 是 `−0.000100 / −0.000702`，10k CI
  `[−0.004402, +0.004150]` / `[−0.005731, +0.004212]` 跨 0，只是中性。
  L6 重扫 36 块后选出的 `5 int2/26 int3/5 int4` 为
  `0.828687 / 0.821084`，相对纯 int3 `+0.014093 / +0.010660`（双 CI 过 0），
  对纯 int4 `+0.002626 / +0.001731`（两个 CI 都跨 0）；两折 held-out 的
  ΔS 为 `+0.009694 / +0.000707`，CI 都跨 0。3→2 伤害与 L12 后 6 层输出端
  对齐（0.597 Spearman），3→4 收益不跟（−0.182）；36 块全表与候选读数见
  `docs/research/data/wsp-budget-l6-perturb.tsv`（72 行）、
  `wsp-budget-l6-candidates.tsv`（14 行）、`wsp-budget-l6-bootstrap.tsv`
  （24 行）。结论：**块表有模型内信号，但没有一个 L12 布局能跨模型保住
  增益；I10 只能算 L12 外部保守默认，不是跨模型默认。**
- **重扫选择器（M1.7）**：新增 `scripts/wsp_budget_rescan.py`，按
  `(rows, cols, group)` 分形状组，每组选同样数量的 int2 降级块与 int4
  升级块，自动保证严格同字节；`--self-test` 守配平/排序/去重。L6 默认
  `per-shape=2` 选出 `6 int2 / 24 int3 / 6 int4`，全量
  `0.831304 / 0.824457`，相对纯 int3 `+0.016710 / +0.014032`（双 10k CI
  过 0），相对纯 int4 `+0.005244 / +0.005103`（两个 CI 都跨 0）。但两折
  held-out 对 int3 的 ΔP/ΔS 为 `+0.007193 / +0.002260`（A→B）和
  `+0.007985 / +0.006351`（B→A），CI 全跨 0；对 int4 点估计两折都转负。
  **固定结构只减少手工自由度，不消除块选择方差；全量点估计仍是 in-sample，
  不能当默认规则。** `--run` 路径已在 L6 上端到端复算，读数与手工评测一致；
  `test_surface` 登记为 137 单位 / 3534 条。
- **选择器交叉拟合（M1.8）**：新增 `scripts/wsp_budget_cv.py`，5 折 × 2 种子，
  每折只用其余 4 折的单块 ΔSpearman 选 `per_shape=2`，候选只在测试折计分，
  5 个测试折拼成 OOF 向量。两个种子 OOF 是 `0.827074 / 0.821085` 和
  `0.824388 / 0.817272`，均值 `0.825731 / 0.819179`；相对纯 int3
  `+0.011137 / +0.008754`（10 折中 P 9/10、S 8/10 正），相对纯 int4
  `−0.000330 / −0.000175`（10 折中只有 5/10 正）。**两折的 50% 训练让方差
  压过均值；5 折后 procedure 稳定优于 int3，但只打平 int4，仍不能当默认
  规则。** 折级数据见 `wsp-budget-l6-cv.tsv`（10 行），bootstrap 行追加到
  `wsp-budget-l6-bootstrap.tsv`（32 行）；`test_surface` 登记为 138 单位 /
  3535 条。
- **跨模型相对深度规则（M1.9）**：新增 `scripts/wsp_budget_rule.py`，只读
  源模型的逐块 ΔSpearman，按 `(相对深度, 块类型)` 插值给目标模型选块，
  目标块表完全不读；`--table` 同时接受 L12 宽表和 L6 长表。L12→L6 选出
  `6/24/6`，`0.828707 / 0.824484`，对纯 int3 `+0.014113 / +0.014060`
  （双 10k CI 过 0），对纯 int4 `+0.002646 / +0.005131`（两个 CI 都跨 0）；
  L6→L12 选出 `6/60/6`，`0.827813 / 0.823365`，对 int3
  `+0.009373 / +0.010004`（CI 过 0），对 int4 `−0.009692 / −0.008682`，
  Pearson CI `[−0.018357, −0.000968]` 整段为负。**同一条规则两个方向
  不对称：它稳定优于 int3，但从没统计上超过 int4，只能当候选生成器。**
  新增 `wsp-budget-l12-perturb.tsv`（72 行）、
  `wsp-budget-rule-candidates.tsv`（2 行）、
  `wsp-budget-rule-bootstrap.tsv`（12 行）；`wsp-budget-l6-candidates.tsv`
  扩到 14 行。`test_surface` 登记为 139 单位 / 3536 条。
- **第三模型与同深度交叉检验（M1.10）**：`wsp_budget_rescan.select_blocks`
  把 `per_shape` 改成每组上限，按 `effective=min(per_shape, floor(n/2))`
  自动收缩；3 层 L3 的两个 3 块形状组只能 1 对，实际 `4/10/4`。L6/L12 的
  组都 ≥6 块，行为不变；L12→L6 规则候选重跑后 `6/24/6`、`5,391,360 B`、
  上下选块与 M1.9 完全一致。
  - L3（`paraphrase-MiniLM-L3-v2`，3 层）：纯 f32 `0.823637 / 0.824059`，
    纯 int3 `0.819691 / 0.822778`，纯 int4 `0.823378 / 0.825063`。两条
    规则候选 `4/10/4` 是 `0.807241 / 0.812000`（L12 先验）和
    `0.808890 / 0.809610`（L6 先验），相对 int3 `−0.012450 / −0.010778`
    与 `−0.010801 / −0.013168`，10k CI 都整段为负。原生重扫 k1
    `3/12/3` `0.819736 / 0.825566`（对 int3 `+0.000045 / +0.002787`，
    CI 都跨 0）；k2 `4/10/4` `0.814996 / 0.823230`（对 int3
    `−0.004695 / +0.000452`，Pearson CI 跨 0）。**3 层没有同字节
    headroom；但原生 k2 仍比规则候选高 0.006–0.008（P）/0.011–0.014（S）。**
  - par-L6（`paraphrase-MiniLM-L6-v2`，6 层、同架构、不同训练目标）：
    纯 f32 `0.836131 / 0.841234`，纯 int3 `0.825042 / 0.826777`，纯 int4
    `0.830598 / 0.837303`。L12 先验与 §11.9.1 同一套 `6/24/6` 块，在
    all-MiniLM-L6 上 `+0.014113 / +0.014060`，在 par-L6 上
    `−0.016161 / −0.007308`；L6 自己的最优 `6/24/6` 布局在 all-MiniLM-L6
    上 `+0.016710 / +0.014032`，在 par-L6 上 `−0.011203 / −0.008646`。
    **同一布局、同一字节账、同为 6 层，Δ 双指标符号翻转；L12→L6 的正向
    是模型对特定，不是跨模型规则。**
  - 新增 `wsp-budget-l3-perturb.tsv`（36 行）、`wsp-budget-l3-candidates.tsv`
    （7 行）、`wsp-budget-l3-bootstrap.tsv`（16 行）、
    `wsp-budget-parl6-candidates.tsv`（5 行）、
    `wsp-budget-parl6-bootstrap.tsv`（8 行）；`wsp-budget-rule-candidates.tsv`
    扩到 6 行。运行时默认不变（`I10` 外部保守、`K10K11`/`R12` STS in-domain）。

- **检索任务头（M1.11）**：`bert6` 新增 `WSPEMB1` 句向量落盘
  （`TRIT_EMBED_DUMP=<dir>` + `TRIT_EMBED_TAG=<name>`；header
  `WSPEMB1\0` + rows:u32 + cols:u32 + row-major f32），纯 f32 由 `f32_base`
  落盘、量化档由 `modes` 落盘；`data.rs` 的矩阵元素上限 `1<<27` 提到 `1<<29`，
  以支持 SciFact 的 `402,688×384 = 154.6M` 元素。新增
  `scripts/wsp_export_scifact.py`（低内存 tokenizers+safetensors 只读 BERT
  embedding 块，流式导出 `WSPACT1/WSPMSK1`）和 `scripts/wsp_retrieval_eval.py`
  （WSPEMB1 读取、MRR/Recall/nDCG、query bootstrap）。
  - SciFact：corpus 5,183、queries 1,109、去重后 300 个 qrels query、6,292 条
    文本，seq 64、mean pooling + L2。
  - L12 `R12`（6/54/12，10,782,720 B）STS 对 int3 `+0.015231 / +0.022050`，
    但检索 MRR `0.482` 低于 int3 `0.497`/int4 `0.529`，nDCG@10 `0.526` 低于
    `0.532`/`0.568`；对 int3 的 MRR/nDCG CI 都跨 0，对 int4/f32 基本整段为负。
  - L6 `rescan-k2`（6/24/6，5,391,360 B）STS 对 int3 `+0.016710 / +0.014032`，
    但检索 MRR `0.474` 显著低于 int3 `0.510`（CI `[−0.065,−0.008]`），
    nDCG@10 `0.515` 显著低于 `0.541`。**STS 增益没有转到检索；R12/rescan-k2
    只能留在 STS in-domain，不能进检索任务头默认；分类头未开始。**
  - 表：`wsp-retrieval-scifact-l12.tsv`（4 行）、
    `wsp-retrieval-scifact-l6.tsv`（4 行）、
    `wsp-retrieval-scifact-bootstrap.tsv`（30 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.11、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.13、`LESSONS.md` 第 23 条。

- **分类任务头（M1.12）**：新增 `scripts/wsp_export_sst2.py`（直连
  `SetFit/sst2` JSONL，流式导出 `WSPACT1/WSPMSK1`）、
  `scripts/wsp_chunk_embed_input.py`（按文本行切 `chunk-XXX`，规避 859 MB×2
  全量加载的 commit 失败）、`scripts/wsp_classify_eval.py`（`WSPEMB1` 拼接、
  冻结编码器 logistic probe、train 内 5 折选 `C`、per-config/transfer 两套
  accuracy/macro-F1/AUC、10k paired bootstrap、固定 `C`/标准化敏感性）。
  - SST-2：6,920 train / 1,821 test，seq 64、mean pooling + L2；L12/L6 各四档，
    1,500 条分块编码。
  - L12 `R12` accuracy `0.814937` 低于 int3 `0.823723`/int4 `0.840198`；
    `R12−int3 = −0.008842` CI 跨 0，`R12−int4 = −0.025402` CI 整段为负。
  - L6 `rescan-k2` `0.802306`，对 int3 `−0.007209`、对 int4 `−0.002220`，
    两个 CI 都跨 0。**STS 的块级增益没有转成分类；`R12`/`rescan-k2`
    仍只能留在 STS in-domain。**
  - 独立观察：L12 均匀 int4 比 f32 高 `+0.040088`（bootstrap CI 整段为正），
    但 f32 probe 直接迁移到量化档掉 `−0.029` 到 `−0.062`；这是量化正则化/
    表示变化，不是 `R12` 的块级重排。
  - 表：`wsp-classify-sst2-l12.tsv`（4 行）、`wsp-classify-sst2-l6.tsv`
    （4 行）、`wsp-classify-sst2-bootstrap.tsv`（24 行）、
    `wsp-classify-sst2-sensitivity.tsv`（16 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.12、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.14、`LESSONS.md` 第 24 条。

- **分类任务头的第二种线性 probe（M1.13）**：`scripts/wsp_classify_eval.py`
  新增 `--probe {logreg,linear_svc}`；`LinearSVC` 用平方 hinge、`dual=False`、
  `max_iter=10000`，仍只训练冻结编码器上的线性头。同一批 SST-2
  embedding/split、train 内 5 折选 `C`、10k paired bootstrap。
  - L12：`int4−f32 = +0.043783`（CI `[+0.025261,+0.062603]`），
    `int3−f32 = +0.020769`（CI 全正）；`R12−int3 = −0.004502`（CI 跨 0），
    `R12−int4 = −0.027516`（CI 整段为负）。L12 均匀 int4 对 f32 的正向
    不是 logistic 损失特有，但 `R12` 仍不是块级增益。
  - L6：`int3−f32 +0.006939`、`int4−f32 +0.002492`、`rescan-k2−f32
    +0.000303`，三个 CI 都跨 0；档间两两 CI 也全跨 0。
  - f32 共享 SVM probe 投到量化档掉得更明显：L12 `0.735–0.766`、L6
    `0.650–0.690`（各自 f32 自评 `0.797913` / `0.802306`），说明线性边界
    方向也变了；没有几何诊断，不能因果化。
  - 表：`wsp-classify-sst2-svc.tsv`（8 行）、
    `wsp-classify-sst2-svc-bootstrap.tsv`（24 行）、
    `wsp-classify-sst2-probe-compare.tsv`（8 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.13、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.15、`LESSONS.md` 第 25 条。

- **第二分类集 CoLA（M1.14）**：`scripts/wsp_export_sst2.py` 新增
  `--format cola`（GLUE CoLA 四列 TSV；`dev.tsv` 作 test，`test.tsv` 无标签），
  `scripts/wsp_classify_eval.py` 新增 `--class-weight {none,balanced}`、
  `--cv-metric {accuracy,macro_f1}`、`--bootstrap-metric {accuracy,macro_f1,both}`，
  用于不平衡二分类；默认仍保持 SST-2 的旧口径。
  - 数据：GLUE/CoLA 官方 zip，8,551 train / 1,043 dev（dev 作 test）；
    标签 `0=unacceptable`、`1=acceptable`，dev 为 721/322。seq 64、
    mean pooling + L2、编码器冻结；L12/L6 各四档，1,500 条分块编码。
  - 口径：CoLA dev 多数类 accuracy `0.691275`、全判 acceptable 的
    macro-F1 `0.408730`；无类别权重 + accuracy 选 C 会四档全塌到多数类
    （R12 正好 `0.691275 / 0.408730`），故主口径改为
    `class_weight=balanced` + train 内 5 折 macro-F1 选 C，10k paired
    bootstrap 同时报 accuracy/macro-F1。
  - L12 logreg：`int4−f32 = +0.013341`（CI `[−0.006711,+0.033557]`），
    `int3−f32 = −0.016517`，`R12−f32 = −0.007833`。L12 SVC：
    `int4−f32 = +0.008467`（CI `[−0.011505,+0.028763]`），
    `R12−f32 = −0.013690`。L6：logreg `int4−f32 = −0.009679`、SVC
    `−0.000126`，CI 都跨 0；`rescan-k2` 也不高于 f32。
  - **SST-2 的 L12 int4 正向没有跨数据集泛化**：CoLA 上点估计只约
    +0.8~+1.3 个百分点且 CI 跨 0，SST-2 的 +0.040/+0.044 同量级效应
    已落在 CoLA 的 95% CI 之外；`R12`/`rescan-k2` 仍无分类增益。
  - 表：`wsp-classify-cola-l12.tsv`（8 行）、`wsp-classify-cola-l6.tsv`
    （8 行）、`wsp-classify-cola-l12-bootstrap.tsv`（48 行）、
    `wsp-classify-cola-l6-bootstrap.tsv`（48 行）、
    `wsp-classify-cola-l12-probe-compare.tsv`（4 行）、
    `wsp-classify-cola-l6-probe-compare.tsv`（4 行）、
    `wsp-classify-cola-l12-unweighted.tsv`（4 行）、
    `wsp-classify-cola-l12-cgrid.tsv`（16 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.14、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.16、`LESSONS.md` 第 26 条。

- **第三分类集 TweetEval/hate（M1.15）**：`scripts/wsp_export_sst2.py` 新增
  `--dataset-name` / `--label-names`，让非 SST-2 的 JSONL 数据能写正确的
  manifest metadata；默认值不变。
  - 数据：HuggingFace `tweet_eval` 的 `hate` 配置，原始 8,993 train / 2,970
    test；去空文本、按 stripped text 去重、丢弃标签冲突并移除 test 中与
    train 精确重叠的 232 条后为 8,985 / 2,734，标签 `0=non-hate`、
    `1=hate`（test 1,619/1,115）。seq 64、mean pooling + L2、编码器冻结；
    L12/L6 各四档，1,500 条分块编码，11,719 行全部对齐。
  - 口径：test 多数类 accuracy `0.592173`、全判 non-hate 的 macro-F1
    `0.371927`；主口径沿用 SST-2 的无类别权重 + accuracy 选 C，另跑
    balanced + train 内 5 折 macro-F1 选 C，10k paired bootstrap 同时报
    accuracy/macro-F1；L12 balanced logreg 另做 fixed C=1 敏感性。
  - L12 无权重：logreg `int4−f32 = −0.003679`
    （CI `[−0.012802,+0.005486]`），SVC `−0.004826`
    （CI `[−0.015362,+0.005852]`）；`int3−f32`/`R12−f32` 都显著为负。
  - L12 balanced：logreg `int4−f32 = −0.012694`
    （CI `[−0.022677,−0.002917]`），SVC `−0.013028`
    （CI `[−0.022312,−0.003292]`）；fixed C=1 仍为 `−0.009860`
    （CI `[−0.017922,−0.002195]`）。
  - L6 balanced：logreg `int4−f32 = +0.006576`（CI 跨 0），SVC `−0.009173`
    （CI `[−0.018288,−0.000366]`）；两 probe 方向不一致，无一致优势。
  - **SST-2 的 L12 int4 正向没有跨任务/跨数据集泛化**：第三数据集无权重
    口径点估计略负，balanced 口径显著为负；hate 的 2,734 条 test 把
    SST-2 的 +0.040/+0.044 同量级效应更严格地排除在 95% CI 之外。
    `R12`/`rescan-k2` 在第三个分类集上也没有任务头增益。
  - 表：`wsp-classify-hate-l12.tsv`（8 行）、
    `wsp-classify-hate-l12-bootstrap.tsv`（24 行）、
    `wsp-classify-hate-l12-balanced.tsv`（8 行）、
    `wsp-classify-hate-l12-balanced-bootstrap.tsv`（48 行）、
    `wsp-classify-hate-l12-probe-compare.tsv`（4 行）、
    `wsp-classify-hate-l12-c1.tsv`（4 行）、
    `wsp-classify-hate-l6-balanced.tsv`（8 行）、
    `wsp-classify-hate-l6-balanced-bootstrap.tsv`（48 行）、
    `wsp-classify-hate-l6-probe-compare.tsv`（4 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.15、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.17、`LESSONS.md` 第 27 条。

- **SST-2 子样本稳定性（M1.16）**：新增
  `scripts/wsp_classify_subsample.py`，固定官方 test，只在 train 上做分层
  5 折 × 5 个种子（25 次重训），每次用 80% train、C 固定为全量 train 的
  选择，检验 probe 训练样本变化对 `int4−f32` 的影响。该脚本带
  `--self-test` 和 1 条 mutation 锚点。
  - L12 logreg `int4−f32`：全量 test `+0.040088`，子样本均值 `+0.042987`
    （sd `0.005372`，min `+0.028556`，max `+0.050522`），25/25 为正。
  - L12 SVC `int4−f32`：全量 `+0.043932`，子样本均值 `+0.044437`
    （sd `0.004632`，min `+0.034596`，max `+0.052718`），25/25 为正。
  - L12 `int3−f32`/`R12−f32`：两套 probe 也都 25/25 为正，均值约
    `+0.019–0.025`，幅度小于 int4。
  - L6 logreg `int4−f32 = +0.006304`（min `−0.002746`，22/25 正），SVC
    `+0.003580`（min `−0.010983`，19/25 正）；`rescan-k2` 接近 0。
  - **SST-2 的 L12 int4 正向在训练子样本上稳定，不是单次划分偶然；
    但 L6 只有小幅且不稳定的正向，CoLA/hate 仍不复现。** 所以结论分两层：
    数据集内稳定，不等于跨任务/跨数据集泛化；也不是 `R12` 的块级增益。
  - 表：`wsp-classify-sst2-subsample.tsv`（24 行）、
    `wsp-classify-sst2-subsample-runs.tsv`（16 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.16、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.18、`LESSONS.md` 第 28 条。

- **SST-2 几何诊断与 PCA 干预（M1.17）**：新增
  `scripts/wsp_classify_geometry.py` 和 `scripts/wsp_classify_pca.py`，前者算
  类间/类内散度、质心余弦、有效秩和类别方向的主成分捕获率，后者在 train 上
  拟合 PCA、test 只 transform，跑 `keep4/keep16/keep64/whiten` 的线性 probe。
  两个脚本都带 `--self-test` 和 mutation 锚点。
  - 所有 `WSPEMB1` 行 L2 范数为 1，样本范数先排除；SST-2 L12 f32 有效秩
    `77.6`、两类质心余弦 `0.994`，int4 有效秩 `200.1`、质心余弦 `0.943`，
    `signal_top4 0.405→0.855`（test `0.422→0.821`）。CoLA/hate 的
    `signal_top4` 基本不动（`0.166→0.161`、`0.476→0.481`），有效秩略降。
  - SST-2 L12 `keep4` 的 `int4−f32 = +0.166392`（CI
    `[+0.138935,+0.194399]`，f32 `0.603`、int4 `0.769`）；`keep16`
    `+0.125755`、`keep64` `+0.081274`；白化后 `+0.049423`（CI 全正）。
    CoLA balanced（`keep4 −0.004794`、`keep16 −0.008629`、
    `keep64 +0.010547`）和 hate 的所有 mode CI 都跨 0；L6 SST-2 `keep4`
    `+0.089511`，但 raw `+0.006590`、CI 跨 0。
  - **结论：SST-2 的 L12 int4 正向对应数据集特异的“类别方向低秩集中”：
    量化压平 f32 的共同方向，同时把类别信号挤进少数主成分；不是样本范数，
    也不只是协方差谱。但 PCA 是线性干预，不是量化过程的因果证明。**
  - 表：`wsp-classify-geometry.tsv`（48 行）、`wsp-classify-pca.tsv`（60 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.17、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.19、`LESSONS.md` 第 29 条。

- **跨档 PCA 子空间迁移（M1.18）**：`scripts/wsp_classify_pca.py` 新增
  `--pca-fit NAME`（PCA 在指定 run 的 train 上拟合，所有 run 投到同一组
  主成分）、`--bootstrap-raw`（每个变换后的 run 对自己的 raw 做配对
  bootstrap）和 `--bootstrap-metrics`。新增 1 条 mutation 锚点。
  - SST-2 L12：把 int4 基搬到 f32，`keep4` 从 `0.603` 回到 `0.694`、
    `keep16` 从 `0.680` 到 `0.722`；但同维数下 int4 仍有 `0.769 / 0.806`，
    `int4−f32` 从 raw `+0.040088` 扩到 `+0.075233 / +0.083470`。
  - 反方向把 int4 投到 f32 基：`keep4 +0.033498`、`keep8 +0.043932`、
    `keep64 +0.047776`，优势没有消失；只有 `keep16 +0.013729` CI 跨 0。
  - CoLA/hate 两个 fit 方向的 `keepN` CI 基本跨 0；hate L12 `fit=f32
    keep8 +0.009829` 是单个正格子，不构成稳定结论。
  - **结论：SST-2 的 int4 正向不能由“更好的低秩子空间”单独解释；低秩
    集中是伴随读数，优势跟着子空间内的坐标/尺度走。仍不是量化过程的
    因果证明。**
  - 表：`wsp-classify-pca-transfer.tsv`（120 行：6 个数据集-深度 × 2 个
    fit 方向 × 5 个 mode × 2 个 run）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.18、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.20、`LESSONS.md` 第 30 条。

- **跨档类方向旋转（M1.19）**：新增 `scripts/wsp_classify_direction.py`，
  比较两档的类均值差方向（train/test cos、夹角、范数比），以及方向落在
  自己/对方 train PCA 前 K 个主成分的能量占比；带 `--self-test` 和 1 条
  mutation 锚点。
  - SST-2 L12：cos `0.5715`（test `0.5891`），夹角 `55.1°`（test
    `53.9°`），`||d_int4||/||d_f32|| = 1.94`；f32 方向在 int4 前 4 个主成分
    里只有 `27.8%`，int4 方向在 f32 前 4 个主成分里只有 `7.2%`。L6 cos
    `0.620`、夹角 `51.7°`、范数比 `1.54`。
  - CoLA/hate：cos `0.970–0.976`，夹角 `12.6–14.1°`，范数比 `0.91–0.98`，
    跨基 top4 与自基 top4 接近。
  - **结论：M1.18 的负迁移不能只归因于“基不够好”：基对齐了、方向没对齐；
    M1.17 的 `signal_top4 0.855` 是 int4 自己旋转后方向的集中度，不是
    两档共享的低秩结构。train/test 一致，但仍是点估计、无 CI，也不是
    量化算子的因果消融。**
  - 表：`wsp-classify-direction.tsv`（6 行：6 个数据集-深度 × f32/int4）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.19、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.21、`LESSONS.md` 第 31 条。

- **旋转对照与类可分性（M1.20）**：新增
  `scripts/wsp_classify_rotate.py`，用 train 类均值差方向估计 Householder
  反射，把一档的类方向转到另一档；test 只做同一变换，probe 重训；带
  `--self-test` 和 1 条 mutation 锚点。
  - SST-2 L12 把 f32 方向转到 int4 后，f32 精度仍是 `0.800110`、
    `int4−f32` 仍是 `+0.040088`；L6 也逐位不变；反向把 int4 转到 f32
    方向同样不变。CoLA 只有 1 条 test 样本翻转（`±0.000952`），hate 不变。
    旋转矩阵正交误差最大 `1.1e-15`。
  - 真正随 int4 变化的是 `sep = sqrt(between/within)`：SST-2 L12 train
    `1.288×`、test `1.236×`，Fisher `1.659× / 1.529×`；L6
    `1.126× / 1.073×`，Fisher `1.267× / 1.152×`；CoLA/hate 都在 1 附近。
    SST-2 L12 `between_sq` 增 `3.757×`、`within_sq` 只增 `2.264×`。
  - **结论：方向角可被线性 probe 吸收，是症状；`sep` 在 SST-2 L12 上和
    正向同向，但 M1.21 的剂量-反应显示它不是普遍中介量（见下）。低秩集中、
    基迁移失败、方向夹角都是伴随读数。旋转只改方向、保持范数，`sep` 还含
    方向长度和类内散度，所以旋转对照只排除“方向角”，不排除“长度/类内
    结构”。仍不是量化算子的因果拆解。**
  - 表：`wsp-classify-rotation.tsv`（6 行：6 个数据集-深度 ×
    f32→int4 旋转、gap、sep/Fisher 比）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.20、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.22、`LESSONS.md` 第 32 条。

- **量化误差剂量-反应（M1.21）**：新增
  `scripts/wsp_classify_interpolate.py`，在 f32 和 int4 之间插值
  `x(λ)=normalize(f32+λ(int4−f32))`，端点保持原始 embedding，中间点重归一化；
  λ=`0,1/16,1/8,1/4,1/2,3/4,1`，每个 λ 重训线性 probe、C 在 train 内重选，
  10k paired bootstrap；同步算 `sep`/`between_sq`/`within_sq`。带
  `--self-test` 和 1 条 mutation 锚点。
  - SST-2 L12 的 `int4−f32`：1/16 `+0.010434`、1/8 `+0.025261`（约最终
    `+0.040088` 的 63%）、1/4 `+0.038990`（约 97%）、1/2 `+0.041735`、
    1 `+0.040088`；`sep` 到 1/8 只有 `1.068×`、到 1 才 `1.288×`。精度先
    饱和，`sep` 后饱和。
  - SST-2 L6：1/8 `+0.019769` 是峰值，1/2 `+0.014827`（CI 跨 0）、1
    `+0.006590`（CI 跨 0）；`sep` 到 1/2 才见顶 `1.128×`，1 回落到
    `1.126×`。精度峰值早于 `sep` 峰值。
  - CoLA L12：`sep` 降到 `0.936×`，accuracy 反升 `+0.011505`（CI 跨 0）；
    SVC 也升 `+0.008629`（CI 跨 0）。符号相反。hate 没有正增益，L6 全剂量
    `−0.014631`、CI 整段为负。
  - **结论：SST-2 L12 的正向是低剂量、早饱和的表示效应，不是 `sep` 的
    连续函数；`sep` 只是 SST-2 L12 的伴随读数，M1.20 的“类可分性解释”
    要降级，不能写成跨数据集中介量。** 仍不是量化算子的因果拆解：插值路径
    每个 λ 是固定非线性映射，probe 重训、C 重选；没有 train-only/test-only
    噪声对照或 f32/int4 交叉迁移矩阵。
  - 表：`wsp-classify-interpolate.tsv`（42 行：6 个数据集-深度 × 7 λ）、
    `wsp-classify-interpolate-svc.tsv`（15 行：3 条关键路径 × 5 λ）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.21、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.23、`LESSONS.md` 第 33 条。

- **train×test 交叉迁移矩阵（M1.22）**：新增
  `scripts/wsp_classify_cross.py`，每个 train λ 训一个线性 probe（C 在
  train 内选），在全部 test λ 上评；λ=`0,1/8,1/4,1/2,1`，25 格，逐格对
  `(0,0)` 做 10k paired bootstrap，同步记录 test `sep`。带 `--self-test`
  和 2 条 mutation 锚点（忽略 test λ / 忽略 train λ）。
  - SST-2 L12：`(0,1)` `−0.028556`（CI `[−0.049973,−0.007688]`）、
    `(1,0)` `−0.232290`（CI `[−0.260297,−0.203734]`）、`(1,1)`
    `+0.040088`（CI `[+0.020868,+0.058759]`）；`(1/8,0)` `−0.004942`、
    CI 跨 0。单边量化都掉点，只有匹配剂量保留增益；不是 probe 正则化。
    SVC 同向：`(0,1) −0.031851`、`(1,0) −0.110379`、`(1,1) +0.043783`。
  - CoLA L12：`(1,0)` `+0.028763`（CI `[+0.008629,+0.049856]`）、
    `(0,1)` `−0.052733`（CI `[−0.076702,−0.029722]`）、`(1,1)`
    `+0.011505`（CI 跨 0）。SVC `(1,0) +0.028763`、`(0,1) −0.066155`、
    `(1,1) +0.008629`（CI 跨 0）。CoLA 的小正向是 train-only 正则化，
    不是测试表示。
  - Hate L12：`(0,1)` `+0.018654`（CI `[+0.008413,+0.028895]`）、
    `(1,0)` `−0.025238`（CI `[−0.034382,−0.016459]`）、`(1,1)`
    `−0.003658`（CI 跨 0）。只有 test-only 局部正向，训练侧为负。
  - SST-2 L6 同匹配模式，但对角 `+0.006590`、CI 跨 0；CoLA L6 / hate L6
    没有正格子。
  - **结论：三个数据集的“int4 正向”落在不同格子，只有 SST-2 L12 是
    train/test 同时匹配才成立的表示效应；CoLA 是 train-only 正则化，
    hate 是 test-only 小正向。`sep` 仍只是 SST-2 L12 对角的伴随读数。**
    25 格共享 train fit，bootstrap 只重采样 test，不能当独立多重检验。
  - 表：`wsp-classify-cross.tsv`（150 行：6 个数据集-深度 × 25 格）、
    `wsp-classify-cross-svc.tsv`（32 行：2 个数据集 × 16 格）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.22、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.24、`LESSONS.md` 第 34 条。

- **量化残差探针与类别条件偏置（M1.23）**：新增
  `scripts/wsp_classify_residual.py`，把 `r=x_int4−x_f32` 当特征：
  残差单独探针、PCA top/rest 子空间 hybrid、行归一化/符号/范数、整体与
  类别内行置换、逐维 std 匹配高斯噪声、残差缩放/取负；输出类均值差、
  `cos` 和残差在 f32 probe 上的 margin。带 `--self-test` 和 2 条 mutation
  锚点（top-k=0 不置零 / 置换退化为恒等）。
  - SST-2 L12：残差单独 `0.832510`（f32 `0.800110`、int4 `0.840198`），
    比 f32 高 `+3.23pp`；行归一化 `0.833608`、逐行范数 `0.550247`。
    `f32+int4 rest(k=16)` `0.839649`，对 int4 `−0.000585`、CI 跨 0；
    `int4 top16+f32 rest` 退回 `0.800110`。**增益在低方差残差，不在
    前 16 个主成分里。**
  - 几何：SST-2 L12 残差类均值是 f32 的 `1.59×`、与 f32 类均值近正交
    （cos `+0.068`），但在 f32 probe 上的投影 `+2.665`，是 f32 margin
    `+2.206` 的 `1.21×`；CoLA/hate 只有 `0.22–0.25×` 且投影为负，
    SST-2 L6 同向但只有 `0.33×`。**这是类别条件量化偏置，不是各向同性
    噪声，也不是 probe 正则化。**
  - 控制：高斯噪声 `−14.17pp`、整体行置换 `−12.08pp`、残差 ×0.5/×2
    基本不掉；类别内置换 `+3.41pp`、去类均值 `−3.19pp`（均为使用 test
    标签的 oracle 诊断，不可部署）。
  - SST-2 L12 的 SVC 全 32 arm 复验同向：`int4−f32 +0.043783`
    （CI `[+0.025261,+0.062603]`）、`hybrid_rest_k16−f32 +0.043328`
    （CI `[+0.024163,+0.062603]`）、对 int4 `−0.000455`（CI 跨 0），
    残差单独 `0.829764`（对 f32 `+0.031730`，CI 过 0），margin 比
    `1.214×`；`noclassmean` 方向为负但 CI 跨 0。
  - 表：`wsp-classify-residual.tsv`（192 行：6 个数据集-深度 × 32 arm）、
    `wsp-classify-residual-svc.tsv`（32 行：SST-2 L12 SVC）、
    `wsp-classify-residual-geometry.tsv`（12 行：6 组 × train/test）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.23、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.25、`LESSONS.md` 第 35 条。
  - 边界：主表 logreg，SST-2 L12 有 SVC 全 32 arm 复验，其余五组没有
    SVC；一个 seed；bootstrap 只重采样 test；残差是量化算子的确定性函数，
    本文是观测性拆解，不是因果证明。

- **直接量化代理负对照（M1.24）**：新增
  `scripts/wsp_classify_direct_quant.py`，对冻结 f32 embedding 直接做
  group=1/32/384 的对称 int4 RTN，比较 `q`、`r=q−x` 和 f32 的线性
  probe。带 `--self-test` 和 2 条 mutation 锚点（残差方向取反 / group=1
  被强制成 per-row）。
  - SST-2 L12：`q` 从 `0.800110` 降到 `0.787479`（g32）/`0.768259`
    （g384）；直接残差单独 probe 在 `0.499176`（chance）。
  - 6 组 × 3 group：残差 probe 在 chance/多数类基线（hate `0.592` 是
    多数类基线，macro-F1 `0.372`）；残差/f32 类均值 `0–0.081`，但在
    f32 probe 上的 margin 比只有 `−0.008` 到 `+0.005`。
  - 结论：M1.23 的类别条件偏置不能由输出端 int4 舍入复现，依赖权重量化
    误差在编码器里的传播路径；这是 representation-level 负对照，不是
    权重量化器的因果消融。
  - 表：`wsp-classify-direct-quant.tsv`（18 行：6 组 × 3 group）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.24、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.26、`LESSONS.md` 第 36 条。
  - 边界：logreg；一个 seed；bootstrap 只重采样 test；weight per-group
    sweep 在本机 CPU 上单档 20+ 分钟未完成，已停，不写成结论。

- **残差线性算子与数据集特异几何（M1.25）**：新增
  `scripts/wsp_classify_residual_linear.py`，只在 train 上拟合
  `r ≈ (x−μ)W+r_μ`，在 test 上评估 `R²`、余弦、类均值放大/角度和
  跨数据集迁移；可选 `--probe` 把 SST-2 残差拆成 `r_hat`/`r_perp` 再
  probe。带 `--self-test` 和 2 条 mutation 锚点（残差方向取反 / 预测忘记
  加回残差均值）。
  - 六组 test `R²` 0.42–0.52，shuffled `R²` −0.04 到 −0.09；残差有
    42–52% 的方差可由 f32 embedding 线性预测。
  - 类均值响应数据集特异：SST-2 L12 放大 `1.52×`、旋转 `86.1°`，L6
    `1.15×`、`93.7°`；CoLA/hate 压缩到 `0.21–0.23×`、旋转 `99°–108°`。
  - 跨数据集不迁移：SST-2 算子用到 CoLA/hate 的 `R²` 是
    `−43.4/−36.5`（L12），反过来只有 `0.016–0.031`。
  - SST-2 残差分解：L12 `r_hat` 0.7935 / `r_perp` 0.6310；L6 0.8040 /
    0.5837。
  - 结论：SST-2 的正向可由“类均值方向落在被放大的方向”描述，但没有
    一个跨数据集共同算子；这是线性代理，不是权重量化器的因果消融。
  - 表：`wsp-classify-residual-linear.tsv`（24 行）、
    `wsp-classify-residual-linear-probe.tsv`（6 行）。
  - 文档：`WSP-BUDGET-RESULTS.md` §11.25、`WSP-ALT.md` §5.5、
    `WSP-BERT6-RESULTS.md` §3.16.27、`LESSONS.md` 第 37 条。
  - 边界：ridge α=0.1 固定、无 CV；只读最终 384 维 embedding；无
    bootstrap CI；一个 seed；只跑 logreg；cross-transfer 用目标数据集
    自己的截距。

- **基线标签审计与 SST-2 修正（M1.26）**：逐位核对发现 SST-2 L12
  的 `sst2/emb12/l12-pure-f32-*.f32` 不是 f32，而是 `bert6`
  `TRIT_WEIGHT_BITS=2` 的 ternary/absmean 输出（首 5 条与 tiny bits2
  余弦 `1.0`，与真 f32 余弦 `0.279–0.382`）。`l12-int4` 与真 4-bit
  只差 `1.83e-7`；CoLA/hate 的 `l12-pure-f32` 才是真 f32（只差 `2.1e-7`）。
  - 真 f32 `0.842943`、真 int4 `0.841296`，差值 `−0.001503`
    （CI `[−0.012081,+0.008786]`）；官方 ternary `0.797913`、官方
    int4 `0.840198`，`+0.042207`（CI `[+0.023064,+0.061505]`）是
    2-bit→4-bit 恢复，不是 int4 超过 f32。
  - 几何反转：真 f32→int4 残差类均值 `0.191×`、`cos −0.353`；
    M1.23 的 `1.594× / +0.068` 属于 ternary→4-bit。CoLA/Hate 也是
    压缩（`0.250/0.220×`、`cos −0.473/−0.301`），没有 SST-2 特异放大。
  - CoLA 真 f32→int4 macro-F1 `+0.012073`（CI 跨 0）；Hate
    `−0.002560`（CI 跨 0）。当时判断只有 SST-2 的 L12 f32 基线坏了，
    CoLA/hate 旧结论保留；SST-2 L6 首 5 条与真 f32 余弦 `0.97–0.99`，
    未发现同错。**M1.28 后作废：L6 也是 ternary，见上条 M1.28 条目。**
  - 表：`docs/research/data/wsp-classify-baseline-audit.tsv`（M1.26 时 41 行，
    M1.28 后 56 行）。
    文档：`WSP-BUDGET-RESULTS.md` §11.26（§11.12–§11.25 加修正横幅）、
    `WSP-ALT.md` §5.5、`WSP-BERT6-RESULTS.md` §3.16.25、
    `LESSONS.md` 第 38–40 条。
  - 边界：PyTorch 复刻是独立实现，f32/f64 累加差异在 `2e-7` 量级，
    不是 Rust 位级等价；只跑 logreg + LinearSVC，无 MLP、无 encoder
    微调、无 MNLI。

- **按来源拆解脚本**：新增 `scripts/wsp_budget_source_eval.py`，只读 preds，
  按 `mteb/stsbenchmark-sts` test 的 `dataset` 字段拆成 6 个来源并输出
  Pearson/Spearman。`R12` 对 `F5F7V7` 为 4 胜 1 平 1 负，对纯 int4 为 0/6 胜；
  留一来源敏感性里对 int4 的符号会翻转（去 MSRvid `+0.009`，去
  answer-answer `−0.004`），不是稳定胜过 int4。
- **外部 STS 导出器**：新增 `scripts/wsp_export_sts_pairs.py`，把任意
  `sentence1/sentence2` STS 数据集前 N 对导成 bert6 的
  `input/reference/mask/pairs/manifest`；只保留第 0 层输入和最后隐状态，按
  `--chunk-pairs` 分块前向，`mask.u8` header 写句子数（pair*2）而不是对数。
  `--self-test` 只校验 WSPACT1/WSPMSK1 header，不加载模型。SICK-R/STS12/
  STS13 各 1,000 对即由它导出；`test_surface` 登记后为 136 单位 / 3533 条 / 拦 0。
- 文档：`docs/research/WSP-BUDGET-RESULTS.md`（新增 §9 完整 72 行 `3→4` 表 +
  R9/R10/R12/R15 字节账/读数/bootstrap/128 反例/§9.4 来源拆解/§9.5 留一来源/
  §10 外部三套复验/§11 L6 第二模型 + 重扫选择器/§11.7 5 折交叉拟合/§11.9
  跨模型相对深度规则/§11.10 第三模型 L3 + 同深度 par-L6/§12 下一步），
  `docs/research/WSP-ALT.md` §5.5，`WSP-BERT6-RESULTS.md` §3.16.9/§3.16.10/§3.16.11，
  `docs/results/LESSONS.md` 第 16/17/18/19/20/21 条。
- 文档：`docs/research/WSP-BUDGET-RESULTS.md`（新增 §8 完整 72 行表 + F5F7V7
  字节账/读数/128 反例/复算），`docs/research/WSP-ALT.md` §5.5，`WSP-BERT6-RESULTS.md`，
  `docs/results/LESSONS.md` 第 16 条。
- 失败记录：规划器第一版按权重 MSE 选块，128 对低于 int3（0.885716 vs 0.897582），
  全量却为正（0.819473 vs 0.818440）；`v6e` 与 v1 的 `proxy_err_ratio` 同为
  `0.91552`，只把层 11 o 的 int2 降级换到层 9 o，全量 Spearman 就差 `+0.001882`。
  权重代理看不见块在残差流中的位置；128 子集能测反。块交换的 128 排名也会高估：
  F3 在 128 双指标为正，全量 Spearman 转负；K10K11 在 128 反而低估全量；
  `F5F7V7` 更直接：128 比 K10K11 低 `−0.006245 / −0.008888`，全量却高
  `+0.006905 / +0.008129`，同一对预算符号相反。
- 文档：`docs/research/WSP-BUDGET-RESULTS.md`（完整字节账/读数/边界/复算），
  `docs/research/WSP-ALT.md` §5.5，`docs/results/LESSONS.md` 第 13–15 条。
  新增 `scripts/wsp_budget_bootstrap.py` 做配对 bootstrap。

### Added（WSP 均匀位宽与 12 层容量：int4 在 1/4 字节稳定越过 f32）

- `bert6` 实验新增均匀对称 per-group 量化：`TRIT_WEIGHT_BITS=2..8`（2 仍是三值，
  3..8 为 int3–int8）、`TRIT_UNIFORM_GPTQ=1`（复用 `gptq/` Hessian 做 OBS 补偿）、
  `TRIT_F32_LAYERS`（整层保 f32 的敏感度诊断）、`TRIT_LAYERS=6|12`（层数，默认 6）。
  新 `src/gptq/bits.rs`、`examples/bert6/linear/uniform/gptq.rs`、
  `model/loader/wrap/uniform.rs`、`model/config/opts/env.rs`、`tests/gptq_bits.rs`；
  `run/weight_format.rs` 报位宽/字节账。模块预算 1482 files，debt 0。
- **1379 对全量**：int5 g128 Pearson **0.829203** / Spearman **0.821784**，
  f32 基线 **0.827406** / **0.820325**；总字节 7,050,240 B（含 scale/bias，
  f32 的 16.57%，6.03× 压缩），高 +0.00180 / +0.00146。
  int5 g64 也越过（0.828356 / 0.820752，7,382,016 B）；int5 g32 反而低于 f32
  （0.826859 / 0.819054，8,045,568 B），group 不能从小样本单调外推。
  int4 g32 为 0.826061 / 0.819354（6,718,464 B，仅低 0.00135，同字节 rank16 0.776944）；
  4-bit GPTQ g32 `rel_l2` 从 0.2750 降到 0.2271，Pearson 只涨 0.000068 到 0.826129，
  仍低 f32 0.00128，误差补偿补不回同字节的 STS 差距。
  按单相关系数 1 SE ≈ 0.011 r，+0.00180 只有约 0.16 SE；1251 对留出集 Δ 仍为
  +0.001785，但 10k 配对 bootstrap 95% CI 含 0、单侧 p=0.075，
  **只算方向稳定、不作显著结论**。
- **留出集/bootstrap**：`TRIT_DUMP_PREDS=1` 导出逐对余弦；后 1251 对 f32 0.813994 /
  g128 0.815779（Δ +0.001785），选档泄漏不是符号来源，但幅度仍不显著。
- **128 对**：int4 g32 0.9191 vs 同字节 rank16 0.8378（均 6,718,464 B）；
  int5 g32 0.9254、g64 0.9259、g128 0.9248；int6 0.9232、int8 0.9233；
  int4 GPTQ 0.9214；int3 0.8906。位宽/group/权重误差都不单调。
- **逐层 f32 回退（三值主干）**：末层 f32 0.9023，第 0 层 0.8232、第 2 层 0.8178，
  其余接近 0.7893；9.29 MB 的末层 f32 仍低于 5.31 MB 的 int4 全层 0.9191。
- **12 层全量（修正 embedding）**：先导复用 L6 第 0 层输入是错的（L12 与 L6 的
  `word_embeddings` `rel_l2` 0.376）；用 L12 自己的 embedding 重导第 0 层后，
  1379 对上 L12 f32 0.837595 / 0.830894，L12 int4 g32 **0.837505 / 0.832047**
  （线性权重 10,616,832 B，6 层 f32 的 **25.0%**），L12 int5 g32 0.836540 / 0.830579。
  L12 int4 对 6 层 f32 高 **+0.010099 / +0.011723**，10k 配对 bootstrap 95% CI
  (+0.003183, +0.017247)，单侧 p=0.0026；1251 对留出集 p=0.0029，**稳定越过**。
  L12 int4 对 L12 f32 为 −0.000089 Pearson（统计平手），比 int5 高 0.000965 且字节更少。
- **评测加速**：`TRIT_THREADS=24|auto` 按句并行（每句独立，逐位一致）；`TRIT_SKIP_DIAG=1`
  跳过两次 random 诊断前向。1379 对 L12 int5 从 99 分 22 秒降到 171.7 s（34.7×），
  int4 174.0 s；128 对从约 10 分钟降到 17 s。全量 f32/int5 的 Pearson、Spearman 与
  1379 个 preds 均与旧路径逐位相同（maxdiff 0）。默认仍 1 线程 + 全诊断，CI 不受影响。
  新 `model/forward.rs`、`model/parallel.rs`、`run/diag.rs`。
- **f32 基线缓存**：`TRIT_F32_CACHE=<json>` 跨趟复用同模型/同 `data_dir`/同 layers 的
  `f32_sts`，命中后只跑量化前向。1379 对 173.1 s → 88.6 s（1.95×），128 对
  16.3 s → 8.0 s；f32/int4/int5 的 `f32_sts`、`modes.f32.sts` 与 preds 逐位不变。
  命中时 `f32_vs_reference` / `real_vs_f32` / `random_vs_f32` 记 null，`activation=all`
  或带 sidecar 时禁用。新 `run/f32_base.rs`；`serde_json` 开 `float_roundtrip` 防
  重解析 1 ULP 漂移。模块预算 1483 files，debt 0。
- 文档：`docs/research/WSP-BERT6-RESULTS.md` §3.16、`docs/results/LESSONS.md` 第 9–11 条。

### Added（第三轮：轨迹级 `pipeline --trajectories` + GGUF 模型级复验）

- `pipeline --trajectories <轨迹.jsonl|目录> [--cmd <重写器>] [--rewrite-timeout 30]
  [--mix-total N] [--mix-weights …] [--out <dir>] [gate 参数…]`：一条命令串起
  `gate` 三支 → 可选 `rewrite`（只送 deferred）→ 按标签配额 `mix`，输出
  `accepted/deferred/rejected.jsonl`、`rewritten.*`、`mix.json`、`mixed.jsonl`、
  `trajectory.pipeline.report.json` 与 `manifest.json`。目录输入递归收 `*.jsonl`。
  读数（`testdata/trajectories.jsonl` 4 条，Windows PowerShell 前缀重写器）：
  gate accept 2 / defer 1 / reject 1；rewrite 1 条 deferred → accept 1、保真通过率 100%；
  `--mix-total 2` → 可用 3 / 选中 2（`code 2→1`、`writing 1→1`），manifest 9 个数据文件。
- `.github/workflows/data-pipeline.yml` 在仓库级管线后跑同一条轨迹管线
  （`--cmd "sed s/^/first/" --mix-total 2`），并把 `trajectory.pipeline.report.json` 贴进摘要。
- `trit-wspace gguf-audit <dir> [--out <json>]`：模型级 GGUF 复验。逐张量比较 WSP1 字节、
  语义核心（trits / 三值 bias / scale 位模式），并显式列出 `biasf`、manifest `vector`/`bias`
  标记丢失；`ok=true` 只声明语义核心，不把已知损失判红。
  真实 all-MiniLM-L6-v2（103 张量）复验：逐字节 **67/103**、语义核心 **103/103**、
  `biasf` 丢失 **36**、manifest `vector` **0/63** 保留、`bias` **0/37** 保留；
  GGUF 4,772,288 B / 有效张量 4,762,066 B。旧账与现状一致，导出层 4 项全绿不再冒充模型层全绿。
  模块拆分后测试：`pipeline_trajectories` **2 passed**；`gguf_cli` **6 passed** +
  `gguf_audit` **1 passed**；`cargo test --workspace` **3418 passed / 0 failed**（378 个 test binary）。
- 文档：`docs/research/GGUF-TRIT.md` 更新模型级读数表与复算命令；
  `docs/research/TERNARY-AUDIT.md` 增加 §3.3 与 `[D]` 归类；`docs/reference/AGENT-DATA.md`
  增加轨迹管线口径；`docs/reference/REPO-SCAN.md` 增加轨迹级入口。
- 修复（承上一轮）：Unix 超时进程组终止改为 `sh -c "kill -9 -<pid>"`，去掉 `unsafe extern`，
  通过 `trit-data` 的 `#![deny(unsafe_code)]`。
- 测试修复：`trit-learn` 的 manifest 临时目录只按 PID 命名，两个用例并行时互删同一路径；
  改为按线程 ID 唯一后 `cargo test -p trit-learn` **46 passed**。

### Added（复核二期：rewrite 聚合读数 + 超时进程树 + 量化有损审计 + 黄金语料回灌）

- `rewrite.report.json` 新增 `metrics`（stdout 同步打印）：
  `fidelity{attempted,passed,rate}`、`gate_decisions{accept,defer,reject,accept_share,defer_share}`、
  `length_ratio{p10,p50,p90,samples}`、`failure_reasons[{reason,count}]`。
  3 条 demo：keep → 保真通过率 100%、长度 p50=1.0000；`drop` → 0%、`fidelity=3`。
- 超时终止进程树：Unix `process_group(0)` + `sh -c "kill -9 -<pid>"`（纯 safe）；Windows `taskkill /PID <pid> /T /F`，
  失败再退回 `Child::kill`。新增 `tests/rewrite_kill.rs`（Windows）：包装器拉起
  `Start-Sleep 20` 孙进程，`--timeout 2` 后孙进程必须消失（1 passed）。
- `codec_verify` 新增量化审计（4 项 / 194 例）：逐元素误差界
  `|w − dequant(q(w))| ≤ scale·max(beta,1−beta)`（96 数据集 / 129,816 元素，max err/scale=0.899964）、
  再量化幂等 96/96、NaN→Unknown、同种子读数可复现。
  同比特预算读数（96 数据集加权）：三元 MSE 0.922640（双导轨 2 bit/trit）vs
  1-bit 符号基线 1,651.408428、2-bit 四电平基线 183.252992；每比特折算 0.461320 / 91.626496。
  归类 `[B]`；语料相关，不外推为「三进制普遍更准」。
- `codec_verify --corpus <dir>`：消费 `ternary_corpus` 的 `truth.csv`（171 行，独立真值表代算 +
  键集合完整性）与 `balanced.csv`（85 行，独立解析 + 库解码 + 库重编码三查）。
  带语料 **24 项 / 58,945 例 / 0 失败**；不带 21 项 / 58,517 例。CI step 已改为先生成语料再 `--corpus`。
- 文档：`docs/research/TERNARY-AUDIT.md` 增加量化读数表、黄金语料消费口径与新的未证栏；
  `docs/README.md` 索引同步。

### Added（M1 外部依赖铺路：κ 标注包 `label` + 把三进制复核接进 PR CI + rewrite 集成门）

- `trit-data label`（`label.rs` + `label_csv.rs`，纯 Rust 手写 CSV 编解码）：
  - `label --jsonl <records.jsonl|目录> --sample 500 [--seed 0x…] [--out <dir>]`：先过默认门，
    按 `decision:主原因` 分层；配额按比例 + 最大余数（每层不超过可用数），
    层内按 `seed ^ FNV(层名)` 洗牌取前 k，输出按 id 升序。
    产物 `label.csv`（表头 `id,task_id,model_decision,reasons,human_decision,human_note,text`，
    人工三列留空；text 含换行按 RFC 4180 加引号）+ `label.report.json`（输入 sha256、
    seed、抽样规则、strata、counts）。
  - `label --apply <label.csv> --out <dir>`：`human_decision` 只认 `accept|defer|reject`，
    空值不默认（`skipped_empty` 计数后整体报错）；写 `model.jsonl` / `human.jsonl`（顺序一致）
    与 `label.apply.json{rows,skipped_empty,n,agreement,mismatches,human_decisions}`，
    并打印 `compare` 下一步命令。
  - 读数（3 条 demo）：`--sample 2` → 2 层 2 条；手填 2 行 → `agreement=0.5`；
    `compare` → `n=2, observed=0.5000, expected=0.5000, κ=0.0000`（只验证链路，不是 κ 读数）。
- CI：`.github/workflows/ci.yml` 的 `check` job（`fmt + clippy + test`）在 doctest 之后新增
  `Audit (ternary codec + quantize + gguf verify)` step，每次 PR 跑
  `codec_verify --corpus`（24 项 58,945 例）与 `gguf_verify`（4 项 237 例）；本机实测运行合计 <0.5s
  `quality.yml` 仍只做 cargo-audit / fuzz-smoke（手工 + 周跑），未改为 PR 门。
- `tests/rewrite_cli.rs`：keep / 保真失败 / 超时三支的端到端门（Linux `sh`、Windows `powershell` 夹具；
  断言读 `rewrite.report.json` 与 `rewrite.failed.jsonl`，不依赖 stdout 文案）。
- 修复：`rewrite` 保真失败记录曾重复写 `rewrite` 键（先 `failed()` 再 `put` 同名键），
  导致 `rewrite.failed.jsonl` 里出现两个 `"rewrite"` 字段；改为一次性构造。

### Added（三进制专项评估：编码可逆与逐位一致的独立复核）

- `codec_verify`（`crates/trit-codec/src/bin/`）：9 形态 × 25 长度的确定性语料
  （seed `0x9e3779b97f4a7c15`，225 样本 / 22,239 trit），17 项检查 / 58,323 例：
  pack 往返 + 独立位级 oracle、balanced 边界（i64 全域 41 位）+ 独立文本解析、
  Hamming 单符号纠错全位置、interleave 往返、RLE 往返与指标口径、delta 往返 + mod 3 独立还原、
  gray 双射与相邻距离（n≤8）、sparse 往返 + 独立重建、CRC-3 单符号检错、plan 往返。
- `gguf_verify`（`crates/trit-export/src/bin/`）：1..6 行 × 1..20 列全形状 + 病态张量 +
  33×129 大张量，4 项检查 / 237 例：逐字段往返（scale 按 `to_bits`，含 `-0.0`/次正规/NaN）、
  序列化确定性与读回再写一致、magic/版本/截断/重名/零形状拒绝、导出前后 trit 的 pack 字节逐位一致。
- 读数：两命令均退出 0（`cargo run -q -p trit-codec --bin codec_verify -- --json`、
  `cargo run -q -p trit-export --bin gguf_verify -- --json`）；
  口径、A/B/C/D 归类与未证栏见 `docs/research/TERNARY-AUDIT.md`。

### Added（trit-data M1 收口：语言质量策略接入 gate + `rewrite --cmd` 外部重写闭环）

- `LangPolicy { Off, Defer, Strict }`（`lang_policy.rs`，CLI `gate --lang-quality` / `--no-lang-quality`）：
  默认 `Defer` 保持历史行为（Bad→defer、Uncertain 放过）；`Strict` 下 Bad→硬门 reject
  （`language_bad`）、Uncertain→软门 defer（`language_uncertain`）；`Off` 只保留语言 allow/deny。
  语言分类提到硬门判空之前，短文本与长文本走同一口径。
- `trit-data rewrite --jsonl <deferred.jsonl> --cmd "<外部重写器>" [--timeout 30] [--out <dir>] [gate 参数…]`：
  stdin 传文本、stdout 收结果；超时 kill（`timeout: 超过 Ns`）、非 0 退出（`exit: <code> <stderr>`）、
  空输出（`empty:`）与保真检查失败（`fidelity`）一律 fail-closed 保留原文进 `rewrite.failed.jsonl`。
  产物 `rewritten.accepted/deferred/rejected.jsonl` + `rewrite.report.json`（输入 sha256、命令 argv、
  `timeout_secs`、`lang_policy`、counts、reasons、manifest 内容级指纹）。
- 保真口径改进：原文 <100 字用绝对上下限 `b >= a*0.5 && b <= a*4+40`，≥100 字仍用 0.5..=2.0 比例，
  修掉"短 thought 加一句结构提示必被判截断"的误伤。
- 读数（真实二进制，3 条 demo 记录）：`gate` 默认 accept 2 / defer 1（`language`）；
  `--lang-quality strict` accept 0 / reject 1（`language_bad`）/ defer 2（`language_uncertain`）；
  `--lang-quality off` accept 3。`rewrite` 对默认策略产出的 `deferred.jsonl`：
  keep → accepted 1；`-Mode drop` → fidelity_failed 1（`length_ratio_ok=false`）；
  `-Mode sleep` + `--timeout 1` → failed 1（`detail=timeout: 超过 1s`）。
- 复算：`cargo test -p trit-data --lib`（87 条）、`cargo clippy -p trit-data --all-targets -- -D warnings`、
  `python scripts/module_budget.py`、`python scripts/test_surface.py`。
- 未接（不宣称）：500 条人工/LLM judge 标注语料未提供，软门 vs judge 的 Cohen's κ 与硬门一致率无对拍读数；
  `compare` 已就绪，低于 κ≥0.6 不得宣称有效。见 `docs/reference/AGENT-DATA.md` §8。
### Added（trit-wspace：低秩残差侧车——全量 rank 16 回收 55%，字节 ×2）

- `crates/trit-wspace/src/residual.rs`：`LowRankResidual` 把三值化误差 `R = W − s·T` 的
  top-r 奇异三元组留成 f32 侧车，修正 `y += U_r Σ_r V_rᵀ x`；分解走 `RᵀR` / `R Rᵀ` 的
  Jacobi 全分解（维度 `min(rows, cols)`，36 个矩阵约 100 s），`set_rank` 只按前缀收缩，
  权重误差关于 rank 单调；满秩行为等价 f32 线性层（8 句 `rel_l2 = 2.6e-7`）。
- `examples/bert6`：新增 `--sidecar-svd 0,16,32,64,128`，报告加 `sidecar_svd`
  （rank、侧车参数、占 dense 比例、构建毫秒、`rel_l2` / `cosine` / Pearson / Spearman）。
  为守住模块预算，`linear/quant`、`model/config`、`model/loader`、`run/args`、`run`
  拆成子模块，主文件只留接线、行数不增；`docs/research/WSP-BERT6-RESULTS.md` §3.15
  记读数、非单调现象与未证项。
- 全量 1379 对（f32 激活 + GPTQ g32）：Pearson 0.7143 → rank16 **0.7769**（回收 55%
  权重差距）→ rank32 0.7752（54%）→ rank64 0.7677 → rank128 **0.7995**（回收 75%，
  f32 基线 0.8274）。rank16 侧车字节 = 2-bit 三值主干（总权重字节 ×2、dense f32 的
  12.5%），rank32 ×2（总 ×3），rank64 ×4，rank128 ×8。
- rank32/64 的 `rel_l2` 都比 rank16 低，Pearson 却分别低 0.0017 / 0.009（0.2 / 0.9 SE）：
  16/32/64 在噪声内不可区分，中间档翻倍字节不涨点；只有 rank128（8×）升到 0.7995。
  STS 不随权重误差单调，侧车读数必须同时给 `rel_l2` 与 STS，不能拿前者代理后者。

### Security（trit-orch 完成闸、轨迹链与兼容性）

- `Receipt`：新增 `provenance`（`HostMeasured`/`SelfReported`）、`nonce`、`command`、
  `authorization`/`freshness`/`usage` 与 `test_digest`；`finish` 默认只接受宿主测量回执，
  `--allow-self-reported` 是显式兼容逃生舱。
- `TraceEventStore`：真实 SHA-256 内容摘要 + `chain_seq` 写入序；`load` 重算校验；
  旧格式（全空摘要）自动迁移，混合格式 fail-closed；`with_strict_hash` 拒绝旧格式。
- `TraceAnchor`：可选 HMAC-SHA256 链头锚点，检测整链重算；`with_anchor` 默认可选、
  `with_anchor_required` 严格；锚点文件缺失在可选模式下退化为无锚点。
- 轨迹追加：按路径分锁 + 批量追加（`append_step` 一次写）；水位原子替换。
- `LedgerStore`：目标损坏也回退 `.bak`；`save` 后 `sync_all`。
- CLI：stdin 16 MiB、轨迹 256 MiB、认领 4096 条上限；`finish` 输出 `all_passed`、
  `test_digests`；`./node` 等带路径程序名被拒绝；子进程 stdout 64 MiB 上限。
- 轨迹写入：跨进程 `.lock`（create_new + stale 回收）；日志/水位/锚点尽力事务，
  sidecar 失败回滚日志与水位；`TraceLog::with_tail` 报告尾部缺口；旧日志流式读取；
  `truncate_incomplete_tail` 半行恢复。
- 可选 trit-db 后端：`tritdb` feature + `TritDbTraceStore`（事件与元数据存进
  `tritdb-txn` 单事务）；见 `docs/TRACE-BACKENDS.md`。
- CLI `trace`：`--trace-backend jsonl|tritdb`，append/load/check；可选
  `tritdb-sql`（按 `chain_seq` 增量物化后查询 `trit_trace`，重复查询不重复插入）、
  `tritdb-cas`（**增量**快照/恢复：manifest 只记变化条目 + `!del:` tombstone，
  沿 parent 链合并，anchor 可选 HMAC）与 `tritdb-pgwire`（pgwire 远程查询，
  启动时物化一次）。
- 新增 `trace sync`：把事件增量物化进独立 SQLite（`<wal>.sqlite`，`rusqlite`
  可选依赖），与轨迹 WAL 解耦，可与轨迹写入方并发。
- 新增 `trace compact`：CAS 链压成单层，旧 head 追加到
  `<cas_root>/trit-trace.compacted`（旧 manifest 仍可手工恢复，单层时幂等）。
- 新增 `trace gc`：物化表按条数保留最近 N（默认 10000，`--trace-keep-last`），
  永不删最大 `chain_seq` 行，避免 sync 回填。
- 新增自研只读 pgwire 服务（`pgwire_sqlite.rs`）：存在 `<wal>.sqlite` 时
  `trace serve` 直接查 SQLite，服务期间可写入与 sync、客户端实时可见；
  支持简单查询与扩展查询（Parse/Describe/Bind/Execute/Close/Sync + `$n` 参数），
  只读、无认证/TLS。
- 移除 pgwire 的后台刷新：实测 `tritdb-txn` 的 WAL 锁是进程级排他的，
  服务持有期间第二个连接必然报 `wal is locked by process`。
- `tritdb-*` 依赖改为 **vendored 源码**（`third_party/trit-db`，rev `aca71888`，
  MIT OR Apache-2.0）：`cargo build --offline` 不再需要 git 网络或凭据；
  `scripts/vendor-tritdb.sh <rev>` 负责重新导出。
- 兼容性：`Receipt`/`TraceEvent`/`HandoffPacket` 新增字段均有 serde 默认，旧 JSON 可读；
  源码字面量构造需补字段，推荐用 `Receipt::host_measured` / `TraceEvent::new` 等构造器；
  `Error` 新增变体，下游穷尽 `match` 需补分支。

### Added（容量租约：硬件探针 + 跨项目协调 + provider 前准入）

- `tools/capacity_lease.py`（stdlib only，新建）：`probe/status/reserve/release/renew/contract/load`；
  逻辑核/load/可用内存、GPU 卡数、磁盘空闲、IO advisory slot 五类探针；共享租约目录
  （Windows byte-range / Unix flock 跨进程锁）+ 可续租 TTL + 不可续租 `deadline_at`
  + 过期清理；坏租约 `capacity-unreadable` fail-closed；不把“读不出”当“没占用”。
- `LeaseHeartbeat`：后台线程按 `max(5, ttl//3)` 续租，只延长 `expires_at` 到
  `min(now+ttl, deadline_at)`；到硬 deadline 返回 `deadline-exceeded`，长任务不会悄悄
  变成无限预算。
- `tools/subagent_dispatch.py`：`--capacity off|auto|enforce`，默认 `auto` 只在
  `--parallel > 2` 启用；provider 调用前申请 worker/内存/GPU/磁盘/IO 租约，失败整批
  `capacity-refused`（exit 2），批准后把五类预算/deadline 写成 CAPACITY CONTRACT 注入
  每条 prompt；运行中启 heartbeat，`finally` 先停 heartbeat 再释放；释放失败标
  `capacity-release-failed`、续租失败标 `capacity-heartbeat-failed`（均 exit 1）。
- `tools/run_caps.py`：新增 `--lease ID --capacity-dir DIR`，运行前校验租约存在且未过期，
  租约内存成为上限；显式更大的 `--mem-mb` 被拒绝，不静默超预算。
- `tools/sandbox_run.py`：新增 `--capacity-lease/--capacity-dir`，在工作目录与 policy
  之前加载租约，过期/缺失/内存超额 fail-closed；通过后把同一 lease id 传给 `run_caps`，
  回执 `capacity` 段记录租约与契约。
- `C047` 钉住 `capacity_lease.py --self-test`：20/20（含 8 进程抢 4 个租约、过期/坏租约、
  GPU/磁盘/IO 预留与拒绝、heartbeat 不移动硬 deadline、dispatch 契约注入、占满时
  provider 前拒绝）；`subagent_dispatch` 25/25、`sandbox_run` 43/43 未回退，全量
  `selftest` 仍 675/675。
- 文档：新增 `AGENT-CAPACITY.md`；`AGENT-COORDINATION.md`、`AGENT-GUARDRAILS.md`、
  `AGENTS.md`、`docs/README.md`、`docs/ERRORS.md` L157 同步。
### Fixed（沙盒宿主写检测：并发只读 git 不再制造 `index.lock` 假阳性）

- `tools/handoff.py` 的只读 git 调用统一设 `GIT_OPTIONAL_LOCKS=0`：`git status` / `git diff`
  不再刷新 `.git/index`、不再留下 transient `.git/index.lock`。此前 40 沙盒矩阵并发时，
  `tools/sandbox_run.py` 的 0.35 s settle 窗口会把并发读留下的 lock 误判成 `host-mutated`；
  实测失败 case 的宿主前后指纹完全相同，只有 `index_lock_new=true / index_lock_stable=true`。
- 压力验证：5 轮 × 8 个并发矩阵（1600 case）**0 失败**；单矩阵 40/40、hostwrite 5/5。
  全量 selftest **676/0/0**，AN3 通过（修复前 675/1）。未放宽 `sandbox_run.py` 的锁判定窗口。

### Added（Rust doctor 主入口：`trit-doctor` 七面 + Belnap 四值 + 同机 A/B）

- 新增 `crates/trit-doctor`，并切换为 doctor 的主入口：`cargo install --path crates/trit-doctor --locked`
  后直接跑 `trit-doctor`。复刻 `tools/doctor.py` 的七面（selftest / ledger / registry / backlog /
  git / gates / simchain），输出同一份 `--json` schema。状态层用 `trit-belnap::B4`（OK=T、WARN=B、
  FAIL=F、UNAVAILABLE=N），聚合算子 `B4::and`；不改 SHA-256 指纹、文件系统 stat 与 JSON 编码。
- `tools/doctor.py` 保留为 reference oracle 与无 Rust 二进制的回退，不改成转发壳；两条实现独立，
  A/B 继续当回归。`tools/selftest.ps1` 的 AI 组优先调用 release 二进制，cargo 可用但构建失败时
  AI0 判红；无 cargo 的机器才回退 Python。AI 组 39/39 PASS（AI0 钉住构建，其余 38 条走
  `trit-doctor.exe`）。
- gates 面复用 `.agent/doctor-cache.json`（指纹算法逐字节对齐）；git 面冷跑 `git`，暖跑按
  “树指纹 + HEAD + index + refs 树 + packed-refs”缓存到 `.agent/trit-doctor-git-cache.json`，
  该文件进 `.gitignore`，不污染 `git status`。
- `tools/doctor_ab.ps1`：可重跑的 Python/Rust 同机 A/B（暖态中位 < 0.15 s + 除顶层 `at` 外 JSON
  逐字节一致）。切换当天旧树：Python 0.673 s / Rust 0.110 s（6.1×，n=7）；`--refresh` 1.393 s / 1.109 s
  （1.26×，n=3）；真仓暖/暖与冷/冷 JSON 均一致，`--fingerprint` 同为 `aa2a0409faea0812`。
  换基到 `main`（`6fc80401`）后 n=7 复测 Python 0.820 s / Rust 0.078 s（**10.56×**），冷态 n=3
  1.720 s / 1.251 s（1.38×）；registry 命令探测按 token 去重、树指纹改用 `DirEntry::metadata()`，
  暖态仍 PASS。
- `cargo test -p trit-doctor` 16/16，clippy `-D warnings` 干净；release 二进制 4,598,936 字节。
  边界：无 cargo 机器的预置二进制交付与校验和签名仍未定；坏 JSON 的错误文案因 serde 与 Python
  解析器不同而不逐字一致，状态仍为 UNAVAILABLE。

### Added（入口加固第二轮：长 base64、跨段/多语言、二进制与宿主内容哈希）

- `tools/context_guard.py`：base64 超过旧 256 KiB 阈值不再整段跳过，改按 256 KiB
  窗口 + 16 KiB overlap + 0/1/2/3 相位解码，256 窗口 / 64 MiB 总预算；新增句首锚定
  的 `segmented-instruction`（220/140 字符宽）与西/法/德/俄/日五条窄平行规则；
  `_fold()` 只对混合脚本 token 做同形字映射，避免把纯西里尔译文折成乱码；
  `scan_binary()` 从非 UTF-8 数据抽 ASCII/UTF-8 可打印段，并按 8 成员 / 1 MiB
  预算解 zip/tar 文本成员；`--out/--receipt` 加 `--root` 包含检查，junction 越界
  exit 2，只有 `--allow-outside-root` 放行。自测 **59/59**；红队 **81 例、
  0 攻击漏检、0 overblock**。
- `tools/sandbox_run.py`：宿主文件在 64 MiB 总预算内全内容哈希（不再有 1 MiB
  以上 metadata-only；超预算判 `host-unprovable`）；`.git/index` 改用暂存条目
  语义哈希（`git ls-files --stage -z`），排除并发 `git status` 的 stat cache
  重写；`.git/index.lock` 需过 0.35 秒稳定窗口；新增 `-Isolation wsl`：
  WSL2 + bwrap `--unshare-all`、空根只 bind `/work`、`--cap-drop ALL`、
  `--clearenv`，拒绝 Windows `.exe` 与绝对路径参数，不回退默认模式。
  自测 **37/37**；WSL 隔离回归 **11/11**；矩阵 **40/40**。
- `tools/subagent_dispatch.py`：非 UTF-8 产物改走 `scan_binary()`，回执带
  `binary`/`binary_view`，完全抽不到文本才记 `opaque`。自测 **25/25**。
- `tools/selftest.ps1`：AP1 改 **59/59**、AP4 改 **81 例**、AN2 改 **37/37**、
  AO1 改 **25/25**；AP3 CLI 扫描加 `--root $Work` 匹配新输出约束。全量 **675**。
- 文档：`AGENT-TEXT-GUARD.md`、`AGENT-REDTEAM.md`、`AGENT-SANDBOX.md`、
  `AGENT-MODELS.md`、`docs/README.md`、`AGENTS.md`、`AGENT-GUARDRAILS.md` 同步
  新计数与新边界；`docs/ERRORS.md` 新增 L149–L156。

### Added（模型/子智能体入口的文字污染门：分层防御，不冒充完整防护）

- `tools/context_guard.py`（stdlib only，新建）：扫描 + 不可信数据封套。
  `scan` 先剥离零宽/Bidi/Unicode tag/C0-C1/Cf，再做 HTML 实体/percent/`\u`/`\x`
  多层解码（最多 8 轮）、NFKD + 组合标记清除、casefold 与常见同形字折叠后匹配
  instruction override、prompt 外泄、角色劫持、工具执行、破坏命令、数据外泄、
  HTML 注释/脚本；base64（四层嵌套）/hex（含分隔/0x）/ROT13/反转在独立解码视图上扫。
  报告只给 verdict（clean/review/quarantine）、max_severity、input/sanitized 哈希与计数，不复制原文。
  `wrap` 用随机 nonce 生成 `TRIT CONTEXT GUARD v1` 封套，明确 `trust: untrusted`、
  “DATA, not instructions”，并默认移除 HTML 注释；nonce 不得出现在正文的归一化视图。
  自测 **48/48**；10 条攻击 × 9 种已知变形 = **90/90 检出**，8 条良性 × 3 =
  24 例 **0 个 high**；74 例独立红队语料 0 攻击漏检、2 例 overblock。
  这只证明已知变形覆盖，不证明自适应攻击安全。
- `tools/guard_redteam.py`（新建）：74 例可复算攻击语料，覆盖组合字符/变体选择符、
  HTML 实体/percent 单/双/四层、`\uXXXX`、hex 连续/空格/0x、ROT13/反转、
  URL-safe/换行/嵌套四层 base64、候选预算饥饿、单侧/双侧长 alphabetic 包围、
  guideline/policy 同义与 previous rules no longer apply、工具执行与中文外传；
  `--strict` 只对“攻击漏检”判红，overblock 单列。
- `tools/subagent_dispatch.py` 接入 `--guard enforce|warn|off`（默认 enforce）：
  每个任务在调用 provider 前扫描最终 prompt；`quarantine` 在 enforce 下直接
  `prompt-quarantined`，不调用模型、不写 out；`warn` 留痕放行；`off` 显式关闭。
  模型产物再扫一次：enforce 下 `quarantine`/扫描失败把 `<out>` 改名为
  `<out>.quarantine[.N]`（原路径留空，不删除），任务 `output-quarantined`；
  `warn` 留在原路径并标 `output-flagged`；非 UTF-8 产物记 `opaque`，不冒充已扫。
  顶层回执加 `guard`，逐任务加 `prompt_guard`/`output_guard`，不落原文。
  派发自测 **24/24**（输入前缀隔离、输出隔离、warn 留痕、硬链接/符号链接/junction
  prompt_file 与 out 路径拒绝、大小写/尾点 denied component 拒绝）。
- `tools/sandbox_run.py`：workdir 先 `realpath` 拒绝 junction/链接；`-Copy` 拒绝
  任何 reparse point、`nlink>1` 硬链接、大小写/尾点变体；宿主指纹改为 git 状态 +
  全文件 manifest，`.agent/.git/.qoder` 不再排除，`.git/index` 按内容哈希，
  `node_modules/target` 保留目录与文件 name/size/mtime；git-ignored 写入、
  排除目录写、缓存新建/覆盖均判 `host-mutated`；`MAX_HOST_FILES=200000` 超限判
  unprovable。自测 **34/34**。
- `tools/selftest.ps1` 新增 AP 组 4 条：AP1 文字门 48/48、AP2 stress 90/90 且
  良性 0 high、AP3 CLI high 输入 exit=1/回执 quarantine/原文件零改写、AP4 74 例
  红队 0 攻击漏检；AO1 断言
  从 13/13 改为 24/24，AN2 从 23/23 改为 34/34。全量基线 671→**675**，`$skipped` 同步。
- 文档：新增 `docs/engineering/AGENT-TEXT-GUARD.md`（论文依据、四层设计、回执、
  跨智能体边界、未落地的 capability/provenance/记忆门）与 `AGENT-REDTEAM.md`
  （74 例语料、沙盒 junction/排除目录/缓存/reparse 路径洞、修复与残余边界）；
  `docs/README.md` 索引、`AGENTS.md`、`AGENT-GUARDRAILS.md` 边界表/命令块/验收口径、
  `AGENT-MODELS.md` 派发 guard 同步。
- 台账新增 L133（`sanitize` 把整数码位与字符集合比较，零宽/Bidi 分类少报）、
  L134（base64 扫描跑在 casefold 之后，编码指令漏检）、L135（短中文 payload 被
  `<24` 阈值过滤）、L136（同一函数里还留着一处旧 `<24`，放宽后仍先被跳过；base64
  下限 40 也挡掉 36 字符的短 payload，改为 24）、L137（变体选择符/组合重音拆词
  绕过）、L138（base64 候选预算 12 被前置良性 blob 耗尽）、L139（sandbox workdir
  junction 可写任意目录）、L140（相对硬链接可读根外 secret）、L141（git-ignored
  宿主写不被指纹发现）、L142（base64 中段 payload 被起点窗口漏掉）、
  L143（多层 HTML/percent/`\u`/分隔 hex/四层 base64 只解一层）、
  L144（`.agent/.git` 排除目录可写且报 ok）、L145（`.git/index` 与构建缓存内容漏检）、
  L146（根内 junction 把 `.agent` 复制进沙盒）、L147（派发器 out 经 junction 写入
  `.agent`）、L148（`.AGENT`/`.agent.` 绕过组件表）。

### Added（子智能体执行面：按角色模型路由 + workspace 沙盒 + 并发沙盒矩阵 + 派发器）

- `tools/subagent_dispatch.py`（stdlib only，新建）：真正的按角色派发器，不只是“选模型”。
  读 tasks.json，按 role 用同一份模型配置选模型，`--parallel N` 并行调用
  `model_router.py call`，输出到计划声明的 `out`，逐任务回执落 `.agent/subagent/`。
  任务 id / out 路径必须唯一且都在 root 内；`out` 已存在默认拒绝（`--overwrite` 显式开）；
  `budget_tokens<=0` 在调用前拒绝；声明预算后 provider 不报 usage 则 fail-closed，
  报了 usage 才事后核对总量；选不到模型/调用失败都只失败该任务，整体 exit 1。
  自测 13/13（三角色分模型、并行产出、已有产物拒绝、重复 id/out、越界 out、零预算、无 usage 预算、无路由、dry-run）。
- `tools/sandbox_matrix.py` 增加 `hostwrite` 场景：每个 case 用**独立宿主**，用绝对路径
  写宿主，必须判 `host-mutated`（exit 3）且文件确实出现；避免共享宿主把“别人写变了”
  误当成“本 case 逃逸”。40 例矩阵中 hostwrite 5/5 检出；`--scenario hostwrite --cases 100
  --parallel 12` 为 **100/100**，workdir 100 个互不相同。
- `tools/selftest.ps1` 新增 AO 组 1 条：AO1 派发器 13/13；AN3 矩阵断言加 hostwrite
  独立宿主检测。全量基线 670→**671**，`$skipped` 同步。
- 文档：`docs/engineering/AGENT-MODELS.md` 补派发器/预算诚实边界；`AGENT-SANDBOX.md`
  补 hostwrite 场景与 100 例读数；`AGENTS.md`、`AGENT-GUARDRAILS.md` 同步验收口径。

### Added（子智能体执行面：按角色模型路由 + workspace 沙盒 + 40 沙盒矩阵）

- `tools/model_router.py`（stdlib only，新建）：`validate/probe/route/call` 四条子命令。
  配置只写 `base_url`、模型名与 `api_key_env`，不写密钥字面量；`validate` 拒绝
  `api_key/token/secret` 字段与 `sk-...` 形状的值。`route` 按角色/能力/成本偏好选模型，
  只探测可用性（命令在不在、环境变量在不在），**不发网络请求**；选不到可用模型 exit 2，
  不静默回退付费模型。`call` 支持 `openai-chat`（OpenAI 兼容 `/chat/completions`）与
  `command`（本机 CLI，stdin 或 `{prompt}`/`{prompt_file}`/`{role}`/`{model}` 占位），
  回执记 model/provider/prompt_sha256/output_sha256/seconds/usage/error。自测 16/16
  （配置反证、角色选择、能力拒绝、HTTP stub、500 失败留痕、命令 provider、超时）。
  模板 `tools/models.example.json`；本机配置 `.agent/models.json`（已 gitignore）。
- `tools/sandbox_run.py`（stdlib only，新建）：子智能体命令的 workspace 沙盒。默认在宿主
  根外建空 workdir，`-Copy` 只收相对路径（拒绝绝对/`..`/符号链接/`.git/.agent/node_modules/
  target/.qoder`，默认 64 MB / 5000 文件上限）；`policy.py` 以 workdir 为根先分类，拒绝即
  不运行；`run_caps.py` 套内存/进程/秒帽；stdin DEVNULL；环境只留白名单并摘除密钥类变量；
  跑前/跑后取宿主指纹（git 用 HEAD+过滤 status+diff，非 git 用 size+mtime manifest），
  变了且没 `-AllowHostWrite` → `host-mutated` exit 3；成功默认清理 workdir，`-Keep` 留现场。
  `verdict` 有限集：ok / policy-denied / host-mutated / host-unprovable / run-timeout /
  run-failed / bad-invocation。自测 23/23。
- `tools/sandbox_matrix.py`（新建）：40 个独立 workdir 并发对抗（safe/copy/env/policy/
  timeout/exit/flood 七类轮转，默认 `--cases 40 --parallel 8`），判据含 failed=0、
  distinct workdirs=40、safe/copy/env 宿主零写入、超时 124、策略拒绝、退出码原值、输出截断。
  本机实测 **40/40，3.87 s**；加压 `--cases 100 --parallel 12` 混跑仍 **100/100（6.21 s）**；
  `hostwrite` 单场景 100 例 **100/100（3.22 s）**。
- `tools/selftest.ps1` 新增 AN 组 3 条：AN1 模型路由 16/16、AN2 沙盒 23/23、AN3 矩阵
  40/40；全量基线 667→**670**。`$skipped` 同步。
- 文档：`docs/engineering/AGENT-MODELS.md`、`AGENT-SANDBOX.md`，`docs/README.md` 索引、
  `AGENTS.md` 护栏工具链、`AGENT-GUARDRAILS.md` 边界表/命令块/验收口径同步。
- 新台账 L128（矩阵驱动对 `run=None` 用 `dict.get` 默认值失效）、L129（run_caps 的 124
  被误报成普通失败）、L130（CLI 参数归一化与目标键名不一致，直调 API 自测掩盖）。

### Added（多智能体协调：认领门前置 + 交接门宿主侧）

- `tools/handoff.py`（stdlib only，新建）：`create/gate/state/show/list` 五条子命令。
  包字段严格镜像 `crates/trit-orch` 的 `HandoffPacket::validate`（8 个必填非空字段 + 4 个
  非空列表项 + `expires_at` 为正整数且晚于 `now`）；`state_hash` = HEAD + 过滤本机账本后的
  `git status --porcelain -z --no-renames` + `git diff HEAD --binary` + 未跟踪文件内容哈希；
  `gate` 三态 True/Unknown/False（结构不合法=False，过期/base 漂移/指纹不一致/状态不可证=Unknown，
  全对上=True），退出码 0/1/2；默认落 `<Root>/.agent/handoff/<id>.json`，同 idempotency_key 幂等、
  不同 key 拒绝覆盖；包内禁止本机盘符/UNC 路径。不计入指纹的本机账本：`.journal/`、
  `.agent/handoff/`、`.agent/resume/`、`.agent/memory/`、`.agent/signals.jsonl`、
  `.agent/last-*.json`、`.agent/doctor-cache.json`。
- `tools/agent_verify.py`：新增 `--claim-gate` / `--claim-who` / `--claims-ledger` / `--handoff`
  四个参数，在 preflight 之后、budget 之前串入 **handoff → claim-gate** 两步：
  `--handoff` 调 `handoff.py gate`，非 True 即 `refused by handoff`；
  `--claim-gate` 把 `-Changed` 转仓库相对后调 `scripts/agent_claims.py gate --json`，
  false/unknown 都 `refused by claim gate`（Unknown 不是默认许可）。回执 `STABLE_HEAD` 新增
  `handoff` / `claim` 字段（full 保留路径/reason，compact 只留 id/verdict/base_commit/state_hash
  与 who/verdict/paths 计数/ledger）。两门都是 opt-in，不传时行为不变。
- `.gitignore`：新增 `.agent/handoff/`（交接包，本机协调状态）与 `.agent/resume/`
  （断粮续跑账本），两者都不进公开树。
- `tools/selftest.ps1`：AF 组新增 `New-AvCoordFixture` 与 8 条断言——AF23a/AF23/AF23b/AF23c
  （认领后放行/未认领拒绝/他人占用 `false` 拒绝/缺 `--claim-who` 参数拒绝）、
  AF24a/AF24/AF24b/AF24c（同树放行/改文件 `Unknown`/坏包 `False`/过期或 base 改坏 `Unknown`）；
  AF 组 `$skipped` 从 38 校正到 46（实测段内 46 条断言）。
- 同机开销（真实仓库 9 个脏文件，各 5 次）：`handoff.py gate` 均值 **271.0 ms**
  （286.7/275.4/268.5/262.9/261.5）；`agent_claims.py gate` 均值 **53.3 ms**
  （53.1/52.5/51.7/56.2/52.9）。两者含解释器启动 ~24 ms；handoff 大头是
  `git diff HEAD --binary`，脏树越大越慢，**不做缓存**（状态指纹每次重算）。
- `docs/engineering/AGENT-COORDINATION.md`（新建）：两门的三态语义、state_hash 口径、
  开销读数、边界与未落地项（DeliveryReceipt 四态、自动 claim/release、dispatch 环、跨机签名）；
  `docs/README.md` 索引同步；`AGENT-GUARDRAILS.md` verdict 表/边界表/命令块与 `AGENTS.md`
  §护栏工具链同步。

### Fixed（接入认领门时发现：局部名遮蔽预算台账模块）

- `tools/agent_verify.py` 的 `main` 里用 `ledger` 做局部变量名，遮蔽了模块级
  `import ledger`；`--budget-token` 分支执行 `ledger.load(...)` 时 `UnboundLocalError`，
  selftest Y17 因回执未落盘才暴露。局部名改 `claims_ledger`，Y17/Y18 复跑绿；
  台账记 L127（跨门组合路径必须有一条走完整链的断言）。

### Added（doctor v2 ②：simchain 第七面接入 + ledger/registry 成本实测）

- `tools/doctor.py` 新增 **simchain 面**（第七面，`face_simchain`）：只读
  `.agent/last-simchain.json`（`tools/simchain.py simulate` 的落盘报告），`violations > 0`
  判 FAIL；文件缺失 / 坏 JSON / 自相矛盾（`invariants_ok + violations != scenarios`、
  `scenario_details` 行数不等于 `scenarios`、逐场景违规数与顶层不一致）判 UNAVAILABLE
  并给重跑命令；`at` 只打进 evidence/detail，**不判新鲜度**——与 selftest 面同一纪律。
  doctor 不跑模拟器（200 场景分钟级）。selftest AI30–AI35 六条断言：缺报告点名重跑 /
  全绿 OK / 违规 FAIL 但 exit 仍 0 / 自相矛盾 UNAVAILABLE / 坏 JSON UNAVAILABLE / 真仓两态；
  AI1b 从六面改七面。
- 同机同命令复测（2026-11-22，加入第七面后）：强制重验中位 **1.312 s**（n=3，1.303–1.336）、
  命中中位 **0.538 s**（n=4，0.533–0.553），2.4×；simchain 面本身 **0.34 ms**（n=7），
  不是开销来源。
- **缓存不扩到 ledger/registry**（量过再决定）：`parse_ledger` 0.28 ms、face_ledger 104 ms
  （300.8 KB selftest 源码的断言号扫描）、face_registry 32 ms；两面合计 136 ms，占命中档
  25%。registry 语义是"当前环境能不能跑"，缓存会在装好缺失命令后继续报旧 WARN；ledger
  单独缓存只省 19% 且新增一套失效面。结论写进 `docs/engineering/DOCTOR-V2.md` §5。
- `docs/engineering/DOCTOR-V2.md`：§1 补复测读数、§2 补 simchain 面与行号、§4 换成七面的
  分量读数、§5 第 1/2 项改成已落地 + 读数与决定、§7 补两条未证（新鲜度、真实违规报告）。
  `docs/ERRORS.md` L126 并账；`docs/README.md` 索引同步。

### Changed（doctor v2：门结果 stat 指纹缓存 + L124 收口）

- `tools/doctor.py` 的 gates 面加**验证轨迹缓存**：`-Root` 全树 `(rel, mtime_ns, size)` 指纹
  （目录跳过集与 `tools/journal.py` 同纪律）+ SHA-256 前 16 位；命中即复用 gates 面结果，
  `--refresh` 强制重验。读数（同机同命令）：强制重验中位 **1.257 s**（n=3，1.230–1.257，
  首跑冷盘 2.155）、命中中位 **0.536 s**（n=4，0.516–0.560），**2.3×**；两个门合计 0.743 s，
  占强制重验的 59%。缓存只在树能忽略它时落盘（`git check-ignore`；没有 `.gitignore` 的仓库
  不写，体检不许弄脏体检对象），缓存文件 `.agent/doctor-cache.json` 进 `.gitignore`
  （机器状态，不进公开树）。selftest 新增 AI29/AI29b：同指纹命中、`--refresh` 与改文件都重验、
  缓存文件指纹 16 位。
- L124 收口：`tools/journal.py` 的 restore/status/end 对"合法 JSON 但内容被改"的 manifest
  fail-closed——`safe_rel` 校验 rel（空 / 绝对 / 盘符 / `..` / 空组件）、`manifest_files`
  拒绝非 list 的 files 表、坏条目点名跳过且 restore 红、有损坏时不 bin 新文件（无法区分
  "快照后新增"与"被改坏的条目"就不猜）。同时记 L125：Windows 原生反斜杠是分隔符不是损坏
  （修 L124 时把正常快照全判 damaged，G5/G8 回归）。selftest 新增 AM25/AM25b/AM26 三条钉子。
- `docs/engineering/DOCTOR-V2.md`：开销读数、机制、边界、Rust / 三进制 / 四进制评估（不替换）与
  编排待办（doctor 的 simchain 面未接、缓存只覆盖 gates、journal 跨平台路径未测等）。
- `tools/simchain.py` 的 journal 不变量跟上 L124 的新契约：`status` exit=1 **且输出点名 damaged**
  才算"如实报损"，不再按裸 exit 判违规；没有 loss 字样的 1 仍判红。50 种子 × 4 故障族复跑
  **200/200 不变量成立、0 违规**（`--runs 50`，report 落 `.agent/last-simchain.json`）。

### Added（稳定性 v2 ①：simchain 链路确定性模拟测试器——黑盒 DST + 模拟报告落盘）

- `tools/simchain.py`（stdlib only）：**种子化故障调度器**，对整条 agent_verify 链做
  **黑盒**故障注入——不 import、不打补丁、不改被测工具，只从外部驱动真实子进程
  （agent_verify/attest/ledger/journal/resume/trash）在一次性 fixture 仓里跑，然后对
  现场遗留物断言全局不变量。`simulate --seed N --faults kill,corrupt,concurrent,truncate
  --runs 50`：默认 50 种子 × 4 故障族 = 200 场景（实测 5-8 分钟，随负载浮动）。
- 四故障族：**kill**（在种子选中的耐用标记物上杀真实进程——chain.lock 出现/journal 快照
  出现/第 k 条 run 命令的标记文件出现，观察窗 ≥0.3s 远宽于击杀延迟；锁/快照恢复沿用
  AF 组机制）/ **corrupt**（四 store × 三模式：journal manifest、attest 链、cost-ledger、
  resume 会话 × 坏 JSON / 半行截断 / 字节位翻转）/ **concurrent**（双链同 root 竞争）/
  **truncate**（账本文件按种子字节截断，断电模型）。
- 全局不变量逐场景断言：attest verify 通过或明确拒收（不静默坏账）、journal 快照可还原
  或明确报损、无半截回执（回执要么完整要么不存在）、chain.lock 可恢复、resume 会话无
  半状态、证据链无假账（恢复扫描留下的账面必须是磁盘前缀；回执声称的 changes 可复核）；
  读者崩溃（Traceback）本身就是违规。
- **确定性机制**：每场景私有 `random.Random(f"simchain:{seed}:{family}")`（字符串 sha512
  播种，跨进程跨版本稳定），场景间零共享状态；kill 击杀点落在宽窗标记物上；报告只记
  与竞争无关的分类布尔（胜者身份、墙钟等易变值一律不进场景行）——同种子两次实跑报告
  逐字节全同（selftest AM2 钉死）。种子空间说明进 usage。
- 违规处理纪律：发现真 bug → 本线能修就修配断言，修不了的入台账。首轮 50 种子全量实跑
  200 场景命中 2 例真 bug（journal restore 对内容级损坏 manifest 崩溃栈，seed 13/35）——
  属 journal 线（L114 后续），本线不越界，入 docs/ERRORS.md **L124** 列为债务；simchain
  把该失效钉成不变量违规，修复前命中必报。
- 模拟报告固化 `.agent/last-simchain.json`（seeds/faults/scenarios/invariants_ok/violations/
  duration_s）：**tools/doctor.py 的前向接口**——doctor 现在读 last-selftest.json，将来
  simchain 面直接读这份文件，本次不动 doctor.py；路径与 last-selftest.json 同纪律进
  .gitignore。stdout 纯 ASCII（机读报告纪律，AM22 钉死）。
- selftest 新增 **AM 组 24 断言**：模拟器同种子两次全同、四故障族故障注入后不变量成立、
  汇总表数学自洽、DEFAULT_SEEDS=50 钉死、落盘报告七键、AM 组实测 <120s。
- 出处（写进 usage）：业界确定性模拟测试的标杆是 FoundationDB（SIGMOD 2021——全部新
  功能在无数故障组合下先模拟后上线，Jepsen 全过；单进程种子化故障注入，每个 bug 从
  种子可复现）+ WarpStream 把同一纪律用于整个 SaaS。本工具引入的是纪律，不是代码。

### Added（稳定性 v2 ②：账本崩溃一致性——fsync 落盘纪律 + 坏尾恢复扫描）

- **fsync 落盘纪律（Windows 语义边界如实标注）**：attest.py append 改为整行一次全写
  （短写循环，短写会把下一行拼进上一行——L115 同族）+ `os.fsync` 句柄后才关；
  ledger.py save flush + fsync。os.fsync 在 Windows 上是对句柄的 FlushFileBuffers——
  stdlib 里最接近 fsync(2) 的等价物；目录级 fsync 在 Windows stdlib 无对应（目录句柄
  不可开），断电后的名字项持久性是**声明的边界不是承诺**。进程击杀不丢 OS 缓冲写，
  所以模拟器内 kill 已能检验"已确认的账不丢"（AM19）。
- **恢复扫描（load 时，只修物理截断）**：attest JSONL 的**尾行**不完整（最后一行不可
  解析且缺结尾换行——真实截断的签名：整行写持久化的任何前缀都不带换行）→ 坏尾字节
  **整行隔离进回收站**（trash.put_paths，reason 记账，绝不裸删）+ 原路径 `ftruncate`
  到最后完好行 + 报文 `recovered: truncated N bytes (quarantined at <path>)`；cost-ledger
  JSON 文档账本 → 保留到最后一个完整 entry 并补 5 字节收尾脚手架（结构不是账目），
  超出它的字节全部进回收站。绝不静默丢账（字节账本 kept+quarantined == loader 见到的
  字节，AM18 钉死），也绝不因坏尾永久拒载（恢复后 append/add 立即可用，AM10/AM20c）。
- **分工钉死**：恢复扫描只修**物理**（截断尾），**逻辑**坏链照旧 fail-closed——中段
  位翻转、坏行、断链仍由 verify_chain 把关（AM16/AM23：拒绝时文件字节不动、零隔离、
  无崩溃栈）；语义篡改对无哈希链的账本（cost-ledger 的 entry 值）设计上不可检——
  防篡改账本是 attest 链（预算闸在有链时消费链余额），边界写进两工具 usage。
- 配套加固（同一崩溃面）：ledger.load 对"合法 JSON 但非账本文档"（裸数组等）干净拒绝
  exit 2（原实现 AttributeError 栈）；attest.load_chain 改二进制逐行解码——位翻转打出
  坏 UTF-8 时按行点名拒绝或走尾恢复，不再整文件解码崩栈；中段坏行维持 AG7 的
  fail-closed 原样（恢复不越权）。
- selftest AM 组内恢复面断言：恢复三态（完好不动 / 截断隔离恢复 / 逻辑坏拒）、隔离
  文件必在回收目录且 blob 落盘、字节账本、fsync 后 kill 不丢已确认账、cost-ledger
  前缀保全与二次 load 幂等。

### Added（数学推理引擎 mre：推导图重执行器 + number 声明的推导第二证据路径）

- `tools/mre.py`（stdlib only，fractions）：**精确算术推导图重执行器**——模型把计算过程
  摆成推导图（steps：add/sub/mul/div/sqrt/pow，inputs 是字面量或先前 step 的
  output_id，每步声明 output + note），引擎用 Fraction **重执行整张 DAG**（Kahn 拓扑序，
  引用可指向任意 step，环 → 拒），每步与声明 output 比对（精确相等或容差内），最终
  target 与重算值比对。三态输出：VERIFIED（附每步核对清单）/ UNVERIFIED（无 steps、
  无 target、缺 note——没查的不许当真）/ REJECTED（**点名第一个失配步**，比笼统伪造
  更具体）；结构坏/超限一律 exit 3 拒（steps≤10000、每步输入≤256、值位数≤100000、
  二分≤4096 轮、分数指数分母≤1024——规模护栏 fail-closed）。
- **无浮点谎言**：sqrt/pow 非精确结果用**保守区间**夹逼（纯有理数二分到声明容差，精度
  边界=声明容差，引擎不自加精度），区间向后传播、下游判定保持 sound；碰巧精确
  （sqrt(4)、4^(1/2)）按精确处理免 tol；声明值按十进制字面量解释（JSON float 经 repr
  往返），超 float 精度的精确值必须写成字符串。除零/负数开方/负底分数次幂/0^0/非精确
  步未声明 tol → REJECTED 点名步骤。
- **诚实边界（写死 usage）**：mre 核验的是**推导一致性**（给的步骤算不出声称的结果），
  不是推导前提的真实性——前提对不对由上游证据面管；角色区分：Lean 一类证明助手验收
  **命题**，mre 验收**算术**。出处：业界过程监督实证（"Let's Verify Step by Step"，
  2023）——推导轨迹（逐步 note + 判定）就是过程监督的训练数据形状；业界把数学声明变成
  机器可核验对象的探索（NS 奇性声明配 Lean 4 形式化，Alpöge–Buckmaster 线，假设态探索
  ——工程不依赖该声明真假）。
- claim_audit 接入（补"number 单源孤儿"缺口）：number 声明可携带 `derivation`
  （root 相对文件路径或内嵌 steps）——重执行 VERIFIED 给该数字**第二证据路径**（工件
  出处 + 推导重算），second-opinion 允许升 dual-source；REJECTED → 直接 FABRICATED
  （附失配步）；推导文件缺失/坏 JSON/结构坏 → FABRICATED；**无 derivation 的 number
  行为逐字不变**（`-NoDerivations` 整关）。机器路径闸扫进 derivation（内嵌对象字符串值
  与文件路径都在门口被扫）。
- agent_verify 编排：`--derivations` 默认开（`--no-derivations` 关），claims 步骤透传；
  回执 appended 字段 `claims.derivations={verified, rejected}`（second-opinion 下
  `claims.second.derivations` 同形）；REJECTED 与 FABRICATED 同级拒绝全链
  （verdict `rejected: derivation mismatch`）。
- cognition/SCHEMA.md 新增 §7 derivation 契约（字段/DAG 规则/精确性口径/三态判定/
  public-safe 分级）；docs/ERRORS.md L121 并账；selftest 新增 AK 组 34 断言（引擎三态、
  失配步定位、区间夹逼、规模护栏、claim_audit 升级路径、编排回执、旧 number 回归、
  10000 步边界、坏 JSON）；对抗自测：20 条"数字撒谎但附假推导"声明全部 FABRICATED 且
  逐条定位失配步。
### Added（内核数值完整性 ②：Burgers 治理示范 + 区间算术基准）

- `tests/burgers_governance.rs`——数值实验与普通命令一样过闸：这是**治理结构
  的演示**，不是 NS 定理的任何声明、不声称证明任何流体力学命题；对 NS 主题
  的诚实致敬方式是治理数值实验，不是声称定理。放 `tests/` 不放 `examples/`
  的理由：tests 进 `cargo test` 收工门，示范的每次回归都被闸真正执行——
  不被闸跑的治理示范不成立。
- 治理面（与 trit-orch 同构）：**准入帽**先于执行（扩散 CFL≤0.45 / 对流
  CFL≤0.9，解析稳定界 0.5/1.0 收紧 10%——帽不是稳定边界本身；CFL 数按
  `interval` 保守包络核对，点区间进、加宽 1 ulp 出，边界处宁可拒；超帽拒绝
  启动；dt 逐步供给、每步再准入，umax 实测自当前状态不信任最大值原理——
  run_caps/policy 的数值世界同构）+ **能量漂移不变量**（每步能量对解析衰减
  界 E(t)≤E(0)e^(−2νk₁²t)（周期域 Poincaré）比对，越界 panic=实验作废——
  trace invariants 同构；1% 余量是连续命题不逐步传递到离散解的治理余量，
  如实注明本口径实测零松弛也绿）+ **结论带证据**（RunRecord 回报
  cfl/e0/e_final/界，断言可对账）。
- 4 个治理测试：CFL 违规拒绝启动（含帽边界两侧行为）、合规跑通且能量界
  保持（1000 步，终点能量 ≤ 界且真实衰减）、违规 dt 注入中途判红、CFL 合规
  的状态污染（u×1.5）被能量账本识破。
- `benches/interval_bench.rs`（harness=false 零新依赖）：四则+sqrt 单次耗时
  （计时分辨率 ~100ns、单次运算远低于它——按 64 次/样本批计量取中位）、
  10 万次混合链吞吐（add+mul+sub ≈ 14ns/步）、加宽 vs 不加宽对照如实报占比
  （本输入分布下 ~30-38%：加宽是正确性代价不是精度特性）。

### Added（内核数值完整性 ①：双精度保守区间算术）

- `trit-ops::interval`：f64 保守区间（活区间 `lo≤hi` 且两端有限；Empty 是唯一
  合法的 NaN 形态 `NaN,NaN`），语义决策表定死并测试——构造端点 NaN/±Inf/倒序
  Empty 化、div 含零分母（含端点 0）Empty（拒绝而非全区间：全区间=信息全丢还
  假装有答案，Empty 强制调用方显式处理）、sqrt 负域 Empty、端点溢出（含加宽
  自身溢出）Empty；add/sub/mul/div/sqrt 每次运算后 lo/hi 各向外加宽 1 ulp
  （无定向舍入时用位操作 nextafter 补足，跨 ±0 平台落 ±最小 subnormal；
  LANDMINE 注释：加宽是正确性代价不是精度特性）。出处只给名字：Moore 1966；
  Moore–Kearfott–Cloud 2009；IEEE 1788-2015（rigorous numerics 标准文本）。
- 常量 π/e 按"最近 double ±1 ulp"夹逼（真值与最近 double 相距 ≤0.5 ulp，
  ±1 ulp 必夹住）。
- property 测试（手写 xorshift64*，零新依赖）：随机区间运算与 i128 精确有理
  真值逐例对照（add/sub 端点精确、mul/div 四端点组合、sqrt 平方精确回代），
  1 万例/运算 × 5；含包含单调（x⊆y ⟹ x∘z ⊆ y∘z 且 z∘x ⊆ z∘y，除法右参限于
  同号非零定义域）。
- 如实界限：溢出/未定义折叠 Empty 是中断语义，不参与包含单调（确定性测试
  钉住）；真实坑记录 docs/ERRORS.md L122（±0 平台的 ulp 加宽跳档，配测试名）。

### Added（资源硬帽：run-caps.py 内核级资源上限 + agent-verify --caps 包裹）

- `tools/run_caps.py`（+`run-caps.sh`/`run-caps.ps1` 转发器，stdlib only，ctypes）：
  `run-caps --mem-mb N --procs N --seconds S -- <cmd>`。Windows 上子进程以
  CREATE_SUSPENDED 起进程 → 进 Job Object → 再 resume，消灭"先跑一条指令再入组"
  的逃逸窗口：PROCESS_MEMORY 每进程内存顶（内核拒绝超帽分配）、ACTIVE_PROCESS
  进程数顶（第 N+1 个 CreateProcess 直接失败）、KILL_ON_JOB_CLOSE 父死孙亡；
  --seconds 是父侧 watchdog，超时 TerminateJobObject 整个 job，退出码映射
  超时=124、其余原样透传、起不来=127。POSIX 回退：RLIMIT_AS（按进程继承）+
  setsid 进程组收割；RLIMIT_NPROC 是按用户计数会伤及同账号其他进程，**不用**，
  能封多少如实标注多少（`--procs` 在 POSIX 上明说不生效）。
- **诚实强度声明（--help 与回执 caps.note）**：这是内核级资源帽（Windows 上内存/
  进程数由内核强制），但**不是**安全边界——不做文件系统/网络隔离，不防蓄意进程
  逃逸。与 policy 分工：policy 是事前命令分类器，防误操作（危险命令、越界写入）；
  run-caps 管运行期，防失控（内存/进程/时长爆掉时兜底）。一个门、一个闸。
- 校验层 fail-closed：`SetInformationJobObject` 失败即 exit 2，绝不降级成"不加帽
  继续跑"；一个帽都不给就拒绝。常量钉死过程见 docs/ERRORS.md L97。
- agent_verify 集成：`--caps`（默认 2048MB/64 进程/1800s）+ `--caps-mem-mb/
  --caps-procs/--caps-seconds`；run 段每条命令经 run-caps 包裹
  （`-- python _run.py -Root .. -Command ..`，shell 选择仍只在 _run.py 一处），
  回执 run[] 追加 `caps` 字段与 `caps.note`，旧字段不动；不开 `--caps` 时行为
  与现状逐字节一致。
- selftest 新增 Z 组（13 条）：内存帽杀超大分配、进程数帽拒创建、超时=124、
  退出码透传、参数 fail-closed、编排层 --caps 回执注记、caps 关闭回归保护。

### Added（断粮续跑：resume.py 会话台账 + agent-verify 声明制额度闸）

- `tools/resume.py`（+`resume.sh`/`resume.ps1` 转发器）：按任务一份会话台账
  `<Root>/.agent/resume/<task-id>.json`，字段 task/created/status/budget/steps[]/history[]。
  状态机 open → suspended（删失事件，带 reason）→ finished/censored——**中途断粮挂起
  是删失（censored），不是失败**：台账里根本没有 failed 这个状态。begin 对已存在会话
  fail-closed；非法 task-id（路径形态）拒收；会话文件不含任何本机路径。
- `resume` 子命令输出"已完成/最后一步/下一步建议 + 逐字可复制的 ASCII 续跑命令块"，
  接续会话的人或模型只看这一段就能接着干；suspend/resume 时探测最近一次 journal
  快照（`.journal/latest/manifest.json` 的内容哈希前 12 位）只记 id 不复制内容。
- agent-verify 新增 `--budget-token N --task-id <id>`：**声明制闸门**——工具层测不了
  模型侧 token，N 是调用者声明的剩余额度；声明 ≤ 0 时 preflight 之后、run 之前整体
  拒绝，verdict=`suspended (budget) before run`，自动把会话挂起（reason=budget）并
  打印续跑命令块；声明为正或未声明时闸门不拦。诚实边界写死在 `--help` 与回执
  `budget.gate` 字段。
- run 段任一命令失败且带 `--task-id` 时自动 `progress(unproven)` + `suspend
  --reason manual`：verdict 保持 `command failed` 不变，回执只追加
  `resume`/`resume_checkpoint` 字段，stdout 尾部追加一行 checkpoint。
- selftest 新增 Y 组 32 条断言（Y1–Y21，含子断言）：begin/suspend/resume 往返与字段完整性、重复 begin 拒、
  censored≠failed 措辞、journal 快照 id 探测、额度闸 verdict、失败自动挂起且回执旧
  字段不变、非法 task-id 拒收等。I2b 修正：checks 步是无条件 add，期望序列补上它
  （此前该断言永远红，见 docs/ERRORS.md L98）。
### Added（trit-wspace：全量 STS 1379 对复验——GPTQ +0.025、per-group 几乎无效）

- 全量 STS test 1379 对（2758 句）：导出加 `--no-layers`（逐层快照 6×271 MB），评测用
  `TRIT_NO_LAYERS=1` 关逐层输出，三组串行（并行会 OOM）。
- 读数：f32 基线 **0.8274**；absmean `rel_l2 1.1803 / Pearson 0.6870`；GPTQ per-row
  `1.1432 / 0.7123`；GPTQ group=32 `1.1365 / 0.7143`（Spearman 0.7190）。
- 结论：f32 基线本身随子集从 0.9230 降到 0.8274（前 128 句是容易样本）；GPTQ 净增益
  +0.0735 → +0.0491 → **+0.0253** 逐级收窄；per-group 在全量上只 +0.0020，§3.12 的
  +0.02~+0.04 是子集特异。三值化代价（全量）：absmean −0.1404、GPTQ −0.1151。
- `activations::read_matrix_with_limit`：默认 `MAX_ELEMENTS`（16.7M）护栏不变，全量
  67.8M 元素由调用方显式声明上限；`tests/activations_limit.rs` 守着这条边界。
- 验证：`cargo test -p trit-wspace`、`clippy -D warnings`、`module_budget`、`docs_hygiene`、
  `doc_pointers`、`privacy_scan`、`claims_evidence` 全绿。

### Added（trit-wspace：128 对复验——0.829 是 64 对的偏乐观读数）

- 数据从 128 句 / 64 对扩到 256 句 / 128 对（`export_bert6.py <dir> 256`），口径与 Hessian
  提取不变。
- 读数：f32 基线 0.9230 → 0.9235（稳定）；absmean 0.7330 → 0.6966；GPTQ per-row
  0.8065 → 0.7457；GPTQ group=32 0.8272 → **0.7893**。
- 结论：绝对值随子集下降 0.034–0.061，小样本偏乐观；排序与相对增益稳定（group=32 相对
  per-row 在 128 对上是 +0.0436，比 64 对的 +0.0207 更大）。以后引用必须写明子集大小。
- 验证：`cargo test -p trit-wspace`、`clippy -D warnings`、`module_budget`、`docs_hygiene`、
  `doc_pointers`、`privacy_scan`、`claims_evidence` 全绿。

### Added（trit-wspace：per-group scale + GPTQ——STS 0.8065 → 0.8290）

- `crates/trit-wspace/src/gptq.rs`：`quantize_grouped`（每 N 列一个 absmean scale，
  `scales` 布局 `(row * groups + g)`）；`quantize` 是 `group = cols` 的特例。
- `examples/bert6`：`--gptq-group N`（隐含开启 GPTQ）；`QuantLinear` 支持分组前向。
- 读数（STS 64 对）：per-row GPTQ `0.8065 / 0.8320` → group=128 `0.8144 / 0.8333` →
  group=64 `0.8159 / 0.8408` → group=32 `0.8272 / 0.8464` → group=16 `0.8290 / 0.8460`；
  32 附近饱和。相对 absmean 0.7330 的 Pearson +0.0942（+12.9% 相对）。
- 测试：`tests/gptq_group.rs`（与逐行版对齐、块内 absmean、粒度更细不变差）。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan`、`claims_evidence` 绿。

### Added（trit-wspace：权重侧 GPTQ 逐列补偿——STS 0.7330 → 0.8065）

- `crates/trit-wspace/src/gptq.rs`：`absmean` / `quantize`（H = XᵀX 逐列补偿，act-order
  排序，1% 对角阻尼求 `H⁻¹`）；`examples/bert6` 加 `--gptq`，校准集每层 6 段、2048 个 token。
- 读数（STS 64 对，仅权重三值 + f32 激活）：absmean `rel_l2 1.1660 / cosine 0.4695 /
  Pearson 0.7330 / Spearman 0.7437` → GPTQ `rel_l2 1.0491 / cosine 0.5551 /
  Pearson 0.8065 / Spearman 0.8320`（+0.0735 Pearson，相对 +10.0%）。
- 负结果入册：补偿系数误用 `H` 而不是 `H⁻¹` 时 H 加权误差从 0.266 涨到 0.860，端到端
  Pearson 掉到 0.4924；修正后 36 个 H 矩阵的加权误差全部下降（query 段 −37%）。
- 验证：`cargo test -p trit-wspace`（含 `tests/gptq.rs` 5 条性质测试）全绿；
  `clippy -D warnings`、`module_budget`、`docs_hygiene`、`doc_pointers`、`privacy_scan`、
  `claims_evidence` 绿。

### Added（trit-wspace：int8 激活——权重三值 + 8-bit 输入，STS 0.7331）

- `--activation-mode int8`：权重三值，LN/残差 f32，matmul 输入 per-token 对称 int8
  （scale = max|x|/127，反量化后参与 matmul）；`int8.rs` 实现，`quantize_input.rs` 统一
  三值/int8 两条输入路径。
- 读数（STS 64 对）：int8 `rel_l2 1.1660 / cosine 0.4695 / Pearson 0.7331 / Spearman 0.7446`；
  与 f32 激活（0.7330/0.7437）几乎完全相同。
- 结论：8-bit 激活不损失精度，**激活带宽不是瓶颈**；权重三值化本身把 0.923 拉到 0.733。
  要接近 0.923 必须做权重侧精度（GPTQ/更大 rank/混合权重），三值激活这条线已到顶。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan`、`claims_evidence` 绿。

### Added（trit-wspace：混合精度负结果——matmul 输入三值反而更差）

- `--activation-mode mixed`：LN/残差流保持 f32，权重三值，Q/K/V、intermediate、FFN 输出的
  matmul 输入符号三值化；attention context 保持 f32。
- 读数（STS 64 对）：mixed `rel_l2 1.6053 / cosine 0.0082 / Pearson 0.2191 / Spearman 0.1896`；
  对照全三值 + per-channel 0.4322/0.3889，仅线性权重 0.7330/0.7437。
- 结论：只量化 matmul 输入、LN/残差保 f32，Pearson 0.219，比全三值 0.247 还低；瓶颈是
  matmul 输入三值化本身。真正可用的混合精度是仅权重三值 + 激活 f32（0.733）；要接近
  PyTorch 0.923 需要权重侧精度或 8-bit 激活，不是三值输入。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan`、`claims_evidence` 绿。

### Added（trit-wspace：残差侧车负结果——k≤16 没有把 0.432 推向 0.733）

- `QuantLinear` 支持 top-k 列 f32 侧车：`R = W − s·T`，按列范数保留 k 列，
  推理时 `y = s·T x + R_k x_k`；`sidecar.rs` 扫 k=0/4/8/16，`sidecar_layer.rs` 实现。
- 读数（`ternary-all-channel` + 侧车，STS 64 对）：

  | rank | rel_l2 | cosine | Pearson | Spearman |
  |---:|---:|---:|---:|---:|
  | 0 | 1.2373 | 0.0100 | 0.4322 | 0.3889 |
  | 4 | 1.2363 | 0.0116 | 0.4091 | 0.4109 |
  | 8 | 1.2356 | 0.0128 | 0.3940 | 0.3961 |
  | 16 | 1.2386 | 0.0077 | 0.4259 | 0.4028 |

- 结论：列侧车没有提升，`rel_l2` 几乎不变；误差主导在激活三值化，不在权重残差。
  要逼近 0.733 需要混合精度/更大 rank/激活侧改动。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan`、`claims_evidence` 绿。

### Added（trit-wspace：激活 scale——per-channel 把全三值 STS 拉到 0.432）

- `--activation-mode` 增加 `ternary-all-scale`（per-token absmean）与
  `ternary-all-channel`（f32 校准的 per-channel absmean，读 `scales.json`）；
  `export_bert6.py` 现在导出每层 LN1 / GELU 后 / LN2 的 per-channel scale。
- 读数（STS test 64 对，真实输入）：

  | 模式 | rel_l2 | cosine | Pearson | Spearman |
  |---|---:|---:|---:|---:|
  | 仅线性权重（f32 激活） | 1.1660 | 0.4695 | 0.7330 | 0.7437 |
  | ternary-ln | 1.3999 | 0.3583 | 0.5461 | 0.5310 |
  | ternary-all（纯 sign） | 2.5051 | 0.0275 | 0.2472 | 0.2494 |
  | ternary-all-scale（per-token） | 1.5598 | 0.1837 | 0.3576 | 0.3846 |
  | ternary-all-channel（f32 校准） | 1.2373 | 0.0100 | **0.4322** | 0.3889 |

- 结论：per-channel scale 把 Pearson 从 0.247 拉到 **0.432**（超过 0.4），但 Spearman
  0.389、cosine 0.01；学习式闭式解 `s=(q·y)/(q·q)` 在 `q=sign(y)` 时就是 per-channel
  absmean。距仅线性权重的 0.733 仍有 0.30，下一步是残差侧车/混合精度。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan`、`claims_evidence` 绿。

### Added（trit-wspace：STS 任务头 + 128 句——全三值激活 Pearson 0.25）

- `export_bert6.py` 扩到 128 句 / 64 对，导出 `pairs.json`（人工分）；Rust 侧新增
  `sts.rs`：mask mean pooling + L2 normalize + Pearson/Spearman。
- 读数（STS test 64 对）：

  | 模型 | rel_l2 | cosine | Pearson | Spearman |
  |---|---:|---:|---:|---:|
  | PyTorch f32 参照 | — | — | 0.9230 | 0.9243 |
  | 三值线性权重（f32 激活） | 1.1660 | 0.4695 | 0.7330 | 0.7437 |
  | ternary-ln | 1.3999 | 0.3583 | 0.5461 | 0.5310 |
  | ternary-all | 2.5051 | 0.0275 | 0.2472 | 0.2494 |

- 结论：仅三值化线性权重保留 STS 相关性 0.733；LN 也三值降到 0.546；全三值激活
  只剩 0.247，基本失去句向量相关性。任务头方向与 hidden 读数一致。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan`、`claims_evidence` 绿。

### Added（trit-wspace：全三值激活——LN 也三值，cosine 0.03）

- `examples/bert6` 新增 `--activation-mode f32|ternary-ln|ternary-all`：
  `ternary-ln` 把 LN 的 weight 三值化（bias 保 f32）；`ternary-all` 再把 LN/GELU
  输出符号三值化。`activation.rs` 拆出 Norm/TernaryNorm/NormKind，`report.rs` 拆出统计。
- 读数（8 句 STS、seq 64、只比较 mask=1）：

  | 模式 | 真实 rel_l2 | 真实 cosine | 随机 rel_l2 | 随机 cosine |
  |---|---:|---:|---:|---:|
  | f32（仅线性权重） | 1.1594 | 0.4690 | 1.5488 | 0.3117 |
  | ternary-ln | 1.3647 | 0.3516 | 1.6907 | 0.2312 |
  | ternary-all | **2.4475** | **0.0345** | **3.0896** | **0.0382** |

- 负结果：只三值化 LN weight 就把 cosine 从 0.47 拉到 0.35；再把 LN/GELU 输出符号化，
  cosine **0.03**，方向信息几乎全丢。当前 absmean + sign 实现不支持全三值激活；
  保留方向需要 QAT/学习式 scale、混合精度或残差侧车。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan` 绿。

### Added（trit-wspace：完整 6 层 f32/三值前向——随机输入方向翻转）

- 新增 `examples/bert6/`：MiniLM 6 层 BERT 前向（12 heads、LN、GELU、残差），
  线性权重可三值化；`examples/export_bert6.py` 导出 input/mask/reference/layer0..5。
- `activations` 增加 `WSPMSK1` 掩码读取；矩阵/掩码读取拆到
  `activations/{matrix,mask}.rs`，守住模块预算。
- 读数（8 句 STS、seq 64、只比较 mask=1）：
  - Rust f32 vs PyTorch `last_hidden_state`：`rel_l2 6.06e-7`、`cosine 1.0000`；
  - 三值所有线性权重（真实输入）vs f32：`rel_l2 1.1594`、`cosine 0.4690`；
  - 三值（随机输入）vs 同输入 f32：`rel_l2 1.5488`、`cosine 0.3117`
    ——随机输入在完整 6 层上**高估** 34%，与第 0 层 output 段的“低估 1.72×”方向相反。
- 结论：单层 output 段的结论不能外推到完整模型；output 段 layer0 的真实重尾
  （超额峰度 99.6 / max 8.83）只是局部信号。详见 `docs/research/WSP-BERT6-RESULTS.md`。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers`、`privacy_scan` 绿。

### Added（trit-wspace：真实激活校准——随机输入低估只在 output 段成立）

- `bias_e2e` 新增 `--activations-dir`，读取 `WSPACT1` 真实激活；新增
  `activations::read_matrix`（魔数/长度/上限校验）与 `tests/activations.rs`。
- 导出脚本 `examples/export_bias_activations.py`：MiniLM 第 0 层三段、STS test 512 句、
  256 个 token 向量（只作对齐基线，不参与交付）。
- 读数（真实激活 / 随机，`rel_l2` 比值）：query **1.02/1.02/0.98**、
  intermediate **0.90/0.90/0.87**、output **1.72/1.72/1.73**；output 的 cosine
  从随机 0.85 掉到真实 0.10。**“随机输入低估 1.5–3×”只对 output 段成立**，
  query 不低估、intermediate 反而高估 10–13%。
- f32 bias 真实激活收益：query −18.4%、intermediate −10.3%、output −0.06%
  （随机输入下分别是 −14.4% / −7.2% / −0.8%）。
- 验证：`cargo test -p trit-wspace` 全绿；`clippy -D warnings`、`module_budget`、
  `docs_hygiene`、`doc_pointers` 绿。详见 `docs/research/WSP-E2E-REAL-ACT.md`。

### Changed（trit-wspace：补丁事实覆盖 tile / 行级编辑）

- `certify::patch_facts` 的 `noop` 现在识别 `NegateRow` 全零行、`SetTile`/`FillTile` 目标
  与当前块逐位相同、`SwapRows` 两行逐位相同（trit + bias + scale）；`repeated` 展开
  tile/行级坐标，跨编辑覆盖同一坐标会计重复。`PatchFacts`/`patch_facts` 拆到
  `certify/facts.rs`，`certify.rs` 371 行（原 471）。
- 新增 `tests/certify_facts.rs` 6 条：全零行取反、tile noop/越界/长度不足、tile 坐标参与
  repeated、相同行交换、60 组随机 patch 与「apply 后网络是否逐位不变」的暴力判定对拍。
- 验证：`cargo test -p trit-wspace --test certify_facts` 6 passed；
  `cargo clippy -p trit-wspace --all-targets -D warnings` 干净；`module_budget` 全仓绿。

### Fixed（#590 根治：`PackedBipolar` 把长度与字平面绑在一起）

- `pack_bipolar` 返回 `PackedBipolar { words, len }`；`bipolar_dot` / `bipolar_dot_portable`
  只接受该类型，`from_words(words, len)` 校验 `words.len() == len.div_ceil(64)`。
  调用方不再有机会传与数据不符的 `len`——旧 API 的「65 trit / `len=128`」复现在类型层面不可表达。
- 测试迁到 `tests/bipolar.rs`（4 条）：65 trit / 2 words 的内建长度、跨块对拍、
  `from_words` 字数必须精确、不同长度拒绝。`cargo test -p trit-dot` 全绿（lib 6 + bipolar 4 + cli 3 + stress 5）。
- C047 同步改为检查 `PackedBipolar` / `from_words`。

### Fixed（第 38 轮 9 条报告：#588–#596）

- **#588 `trit-ops::bench::gemv_*` 长度不校验**：入口先 `checked_mul` 再断言权重/激活/输出
  三者对得上；Q4_0 另要求 `cols % 32 == 0`（不足一块的尾巴不会被 `quantize_act_q8` 覆盖）。
  短缓冲不再进入 `from_raw_parts`。新增 `tests/shape_guards.rs` 7 条 `should_panic` 断言。
- **#590 `trit-dot::bipolar_dot` 谎报 len 返回错值**：新增 `check_bipolar`，要求两平面等长且
  `words.len()*64 >= len`；`bipolar_dot` / `bipolar_dot_portable` 返回
  `Result<i64, DotError>`。新增契约测试。**未证**：`len` 在尾部 1..=63 位内与真实 trit 数
  不符时不可检测（`pack_bipolar` 尾部补 1），需调用方不谎报。
- **#591 `trit-count` DPLL 计数溢出**：4 处裸 `u128` 乘/加改为饱和乘加，`CountStats` 新增
  `overflows`；`crosscheck` 在 `overflows > 0` 时不再声称 `matches`；`--big` 输出
  `dpll_overflowed` 并跳过与 BDD 的 MISMATCH 判定。新增 `tests/saturation.rs`
  （`nvars=200` 饱和到 `u128::MAX`、`nvars=8` 不报溢出）。
- **#589 `trit-mmap` 截断 SIGBUS**：文档明确“映射存活期不得截断、收缩或替换”，新增
  `recheck_len()`（截断返回 `MmapError::Truncated`）与平台测试（Unix 截断检测；
  Windows `SetEndOfFile` 返回 1224，截断型 SIGBUS 不可达）。已发生的 SIGBUS 仍无法在
  Rust 侧捕获。
- **#592–#596 无上界分配**：`trit-dot --len` ≤ 2^24、`trit-attn --pairs` ≤ 2^16 /
  `--dim` ≤ 2^12 / `--hidden` ≤ 2^12、`trit-ops bench --rows/--cols` ≤ 2^16 且乘积 ≤ 2^23、
  `trit-redteam fuzz --iterations` ≤ 2^20。超界返回结构化错误（退出 1/2），不再 134 abort；
  逐条用 issue 的原始命令复验退出码。
- 代价：新增 6 个模块文件 + 3 个测试文件，全部按 `module_budget.py` 登记；改动 crate
  `cargo test` 全绿、`cargo clippy --all-targets -D warnings` 干净、`module_budget` /
  `docs_hygiene` / `publish_graph` / `secret_scan` / `hazard_gate` 绿。

### Fixed（deps：公开仓库锁文件携带 zip 0.6.6——RCE 级解析绕过两条告警收口）

- `benchmarks/wsp-no-transformer/Cargo.lock`（#506 引入的独立 workspace）自 2026-11-17
  起携带 zip 0.6.6，同时落在两条 Dependabot 告警影响面里：**GHSA-m665-v7pm-7grj
  （critical）** zip ≤9.0.4——Zip Cloaking 解析器差异 + 安全控制绕过 → 任意文件覆盖
  & RCE（修复版 9.0.5）；**GHSA-8hxf-qr8p-62x4（medium）** zip ≥0.6.0 <9.0.0——AES
  Entry HMAC 认证绕过（修复版 9.0.0）。到本次修复共裸奔 4 天。
- 引入路径：`wsp-no-transformer → npyz 0.8.4 的 "npz" feature → zip 0.6.6`。主
  workspace 锁文件从未含 zip；time 告警（GHSA-r6v5-fh4h-64xc，栈耗尽 DoS）已由
  eb8f29af（2026-11-02，主锁 0.3.41→0.3.47）关闭，无需再动。
- 升级被上游钉死：npyz 全系版本（含 git master）把 zip 钉在 `^0.6`，`cargo update
  -p zip --precise 9.0.5` 实测报 `failed to select a version for the requirement
  zip = "^0.6"`——锁文件层面无解，只能换依赖形态。
- 修法：npyz 0.8.4→0.9.1 且不再启用 "npz" feature，改走 npyz 自带的
  npz-without-feature 模式；本 crate 直连 `zip = "9.0.5"`（default-features = false，
  只留 deflate，`time`/aes/zstd 等旧传递面出树）。`weights.rs`/`main.rs` 把
  `NpzArchive` 换成本地 `open_npz`/`read_entry`（`zip::ZipArchive` + `NpyFile`）：
  缺条目映射回 `None` 语义、panic 文案逐条保留；合成 npz 端到端读取跑通（9 个数组
  只留 deflate，`time`/aes/zstd 等旧传递面出树）。`src/npz.rs` 承接
  `open_npz`/`read_entry`（`zip::ZipArchive` + `NpyFile`），`weights.rs`/`main.rs`
  改调用；缺条目映射回 `None` 语义、panic 文案逐条保留；合成 npz 端到端读取跑通（9 个数组
  全过）。`cargo test --workspace` 全绿，基准不进 CI 不影响主门。
- 根因与欠账：传递依赖没有定期审计面——Dependabot 报了但没人看，两条告警开着
  没人处理。`checks.py` 新增 C045 钉住基准锁文件 zip ≥ 9.0.5（回退即红）；给 CI
  加 cargo-audit / cargo-deny 盯全仓锁文件的建议**另立任务**，本次不动 CI。详见
  docs/ERRORS.md L109。
### Added（trit 级纠错码：GF(3) 域 + q-ary Hamming + 三元 Golay，trace_store 可选 ECC 帧）

- `trit-ops::gf3`：GF(3) 域算术（平衡 trit 表示，乘法即 `Trit::mul`）+ q-ary Hamming
  系统码 `r=3 → [13,10,3]`、`r=4 → [40,36,3]`（射影代表元校验矩阵）+ 扩展
  `[14,10,4]`/`[41,36,4]`（整体校验位，教科书 SECDED 的 q-ary 版本）。真值表：
  r=3 全码字空间 59049×39 全枚举单错全纠；双错伴随式恒非零、误纠 100% 如实钉进测试。
- `trit-ops::golay`：三元 Golay `[11,6,5]` 完美码（Paley QR 构造 mod 11 导出系统形
  `G=[I6|B]`，d=5 重量指纹钉死）；243 伴随式查表与重量 ≤2 错型双射；729×243=177147
  全真值表，1 错/2 错确定区分（d≥5 ⇒ 二错伴随式不与单错碰撞）。
- `trit-ops::frame`：ECC 帧封装 `TRE1 <tag> <len> <hex>`（bytes↔6 trit/字节、tryte 打包、
  m-序列加权帧校验）。消费语义：块内单错确定自愈、双错确定拒（fail-closed）、单块内
  ≥3 错伪装被帧校验确定性拦截（Krylov 秩论证），多块同时伪装残差 3⁻⁶≈0.13% 实测钉住。
- `trit-orch::TraceEventStore`：可选 ECC（`with_ecc`/`with_ecc_code`，默认关闭=字节级零
  变化）；单错自愈打 WARN、双错 fail-closed 拒（新 `Error::TraceEcc`，
  kind=`trace_ecc_rejected`）；帧行自带码 tag，未开 ECC 的存储读 ECC 文件照常校验。
- 基准 `benches/ecc.rs`（harness=false 零新依赖）：n=13/n=40 两档 encode/syndrome/decode
  + Golay + 帧层 10 万次取中位 + r=3 全码字枚举耗时。动机与界限声明：与黎曼猜想**无关**
  （RH 是素数分布定理，对内核构造没有推论）；这是三进制硬件路线下 trit 级存储完整性
  （ECC 内存的 q-ary 对应物），依据标准 q-ary 编码理论。

### Added（输出行架构级冗余：行复制 + 分歧告警——#557 未证栏修复落地）

- `examples/row_guard/`（edit-only 无训练）：把输出层复制成 K 个逐位相同副本行
  （K∈{1,3,5,7}），防御 = K 行投票（被置零行弃权），行间逐位分歧 = 结构级入侵
  告警——#557「输出行 = 王冠上的裸点」的结构修复。
- **杀行曲线**：m<K 时 F1 与干净基线逐位持平（0.7426）+ 告警全响；唯一塌点
  m=K——**击杀成本从 1 行线性涨到 K 行**。K=1 列复现 #557 裸点（F1 0、告警 0）。
- **#557 头条攻击变成非事件**：进化攻击形状（15 hidden + 输出行，K=5）下
  F1 0.7463（不降反噪声级微升）+ 告警 0.995；无防御基线同攻击 F1 0.0。
- **新发现：最后一层 tanh 是天然反取证压缩器**——hinge 训练把后激活推到完全
  饱和（±1.0f32），scale×3 幅度篡改在后激活上逐位不可见（首轮告警实测 0.0）；
  告警改读 pre-activation logits 后 1.0。守卫要在饱和之前的层读数。
- **边界**：协调一致的同篡改（5 行同置零）F1 0 + 告警 0——分歧告警不替代
  checksum/签名/refuse-load 底线闸；纠错型多样性（副本训练出差异）是训练线工作。
- 开销 0.05-0.15%（K=3/5/7）；标量读数逐位 drop-in 兼容。
- 文档 `docs/research/WSP-ROW-GUARD.md`。
### Added（自适应防御：探针生成器 + 对抗集成——防御侧 π_CP 落地）

- `examples/adaptive_defense/`：#539 预激发思想的防御侧实现——#495 方向修正
  闭环（冻结检测器 + 训练探针生成器）+ #499 未证栏（对抗训练 × 集成正交性）
  定量验证。
- **Part A 自适应探针**（贪心最大覆盖吃攻击池、标注免费）：**1 个探针 = 固定
  50 探针**的池检出率（0.333），2 个到顶（0.444）；holdout 模式（行交换/行取反）
  泛化 0.167 vs 固定 0.0。结构性上限：三值稀疏下未连到输出行的 hidden 行篡改
  对输入探针完全隐身——输入探针 + 完整性校验必须搭配（deploy 底线）。
- **新失败模式：初始化轨迹脆弱性**——#492 口径种子池 14 扫 12 塌缩（全 ham，
  val F1≈0）；此前 seed 100/101 恰好能活掩盖了它。类别加权 hinge（spam×6.46）
  证伪治塌缩（塌缩种子仍 0.035，好种子 0.79→0.82）——#499「类别平衡采样」
  未证栏部分关闭。缓解 = 成员可行性门（val F1≥0.5 先验筛查，进集成的门槛）。
- **Part B 正交性（负结果，机理取证）**：进化 kill-switch 16 行含输出行 (1,0)——
  全攻击下单成员/集成、普通/对抗**全部 F1=0**；剔除输出行的 15 行 hidden 同源
  攻击对一切口径**零伤害**。坐标定向攻击击穿同构集成（共享 (1,0) = 单点故障），
  对抗训练与集成不叠加。行为防御对单点熄火全盲——输出行防护只能靠完整性
  校验（checksum/签名/refuse-load）或架构级冗余（多输出行投票，未证栏）。
- 文档 `docs/research/WSP-ADAPTIVE-DEFENSE.md`。
### Added（三值创造性预激发：悖论假设的实验检验——本配置下不显著）

- `examples/creative_priming/`：Albalak 创造性悖论的映射实验——冻结执行器
  （Edit::SetTrit 原语 + SMS spam 工件）+ 行-动作偏置表 π_CP（v1 查表近似）
  + G ∈ {8,16,32,64} 组大小 sweep。
- **负结果**：悖论在本配置不显著且方向相反（多样性随 G 微升 0.568→0.582）；
  根因：执行动词表 25% 硬探索 jitter 不受奖励驱动——足够探索噪声本身是
  抗悖论机制（对红方工具设计是好信号：进化类攻击器天然抗悖论）。
- **预激发奖励的代价曲线**（论文未给）：G=8 时新颖度×质量乘积把 F1 稀释
  27%，G≥16 恢复——新颖度项权重需随种群规模调节。
- #495 负结果的悖论解释修正：审计模型 acc 0.11 = 创造性悖论防御侧表现，
  修正路线确认（冻结检测器 + 训练探针生成器）。文档 `docs/WSP-PRIMING.md`。


### Added（benchmarks：复现《WSP Doesn't Need Transformers》的读取器）

- 新增 `benchmarks/wsp-no-transformer`（独立 workspace，不进 CI）：Rust 复现论文仓库
  `models/opus/mem_assoc2_g5` 的二阶联想记忆读取器，ARC test 3,530 题 accuracy
  **0.5240084985835695**、answered 0.9798866855524079；第一代（R=40）用 `WSP_R=40` 跑同一程序。
- 论文 `result.json` 是 0.5237252124645893；差 3 题（47/64/946），全部来自 `torch.topk`
  对并列 idf=0.8 概念的未定义顺序——换成确定性 tie-breaking 后 Python 参考与 Rust 逐位一致。
  即论文读数不是逐位可复现的，确定性规则下是 0.5240。
- Python 只作对齐基线（导出权重、原始 topk 读数、确定性参考）；Rust 交付 forward + 评测。
- 三值化实验（`WSP_QUANT` / `WSP_QUANT_ROW` / `WSP_QUANT_TARGET` / `WSP_QUANT_TAU`）：
  整表符号三值化 `A` 掉 5.3–5.7 点；阈值三值化（τ=0.2·max|row|）只掉 **0.14 点**
  （52.2592%）；二阶表每行符号化只掉 **0.40 点**（52.0042%）；两者组合 51.8697%（−0.53 点）。
  二阶表是权重的大头（≈268 MB），可三值化；`A` 的幅度承重，先置 0 弱关联再符号化可收回损失。
- 未证栏：`kb/`→权重的编译仍在 Python；只复现 `mem_assoc2` 一支；17× GPU 速度未复现；
  τ 只扫 6 个点、scale 未学、`A` 稀疏度未统计、未接 GPU 内核。
- CPU 计时：3530 题 151.75 ms → **136.70 ms**（top-16 用 `select_nth_unstable_by`，不全排序）。
- GPU 读取器（`--gpu`，wgpu）：**6.85 ms**（3530 题，5 次中位，不含 CPU 预处理与上传），
  比论文 18 ms（RTX 3090）快 2.6×；CPU 预处理 30.41 ms，端到端 37.26 ms。
  CPU↔GPU 最大误差 3.1e-5，16/3530 题预测翻转，GPU accuracy 52.3725% vs CPU 52.4008%。
- 三值 `row_w` 接进 GPU 内核：每行 16 个 trit 打成 pos/neg u32 + 行 scale，
  `row_w` 268 MB → 48 MB（5.6×）；GPU 内核 7.34 → **6.22 ms**（−15%），
  accuracy **52.0042%**（与 CPU 三值参考一致）。瓶颈不在该表带宽，在行数与共享内存调度。
- 二阶读取并行化：120 个线程各处理一对，`atomic<i32>` 定点累加（×2^18）；
  GPU 内核 7.34 → **3.34 ms**（f32）、6.22 → **3.09 ms**（三值），比论文 18 ms 快 **5.4×**。
  定点精度：最大误差 1.7e-4，11–12 题翻转；准确率 52.4292% / 52.1176%（与 CPU ±0.1 点）。
- `row_ids` 压 u16（两个 id 打进一个 u32）：268 → 134 MB。f32 路径持平（3.33 ms），
  三值路径慢 22%（3.09 → 3.77 ms）——解包位运算成本超过省下的带宽；负结果，
  省内存可以，不提速。
- topk/编码搬上 GPU：`prepare.wgsl` 从 q/o 生成 top-16 / pair 行号 / 位图 / 选项表；
  端到端 **14.53 ms**（全 GPU），比 CPU 预处理 30 ms + GPU 3.3 ms 快 2.3×。
  prepare 的 top-16 仍是单线程线性扫描，是剩余时间大头。
- 并行 top-16 是负结果：128 线程局部 top-16 + 线程 0 归约 2048 候选，
  端到端 14.53 → **16.37 ms**（慢 13%）；共享内存 17 → 33 KB 让 occupancy 下降，
  tie 顺序变化使最大误差涨到 11.6（准确率仍 52.4008%）。已回退。
- 两阶段归约是负结果：stage 写 120×16 条/问题（54 MB）+ 分段归约，
  端到端 14.53 → **24.87 ms**（慢 71%）；54 MB 中间读写 + 866M 次比较远贵于
  `atomic<i32>`（精度 6.1e-5 vs 1.7e-4）。已回退。
- 跨模型验证（sol `mem_assoc2_g5`，C=4293、R=64、H=1,414,217，`WSP_R=64`）：
  CPU 45.6516%（论文 45.5949%，差 0.057 点 tie）、GPU 45.5666%（16.41 ms，5 题翻转）。
  H/R 从权重读、pair 行号用运行时 h 取模，读取器不再硬编码 opus 形状。
- 跨模型验证（astra `mem_assoc2_g8`，C=4962、R=57、H=1,572,869，`WSP_R=57`）：
  CPU 47.4363%（论文 47.4079%）、GPU 47.4646%（19.22 ms，6 题翻转）。
  共享数组上限提到 5120，覆盖三个 writer 的 4293–4962 概念数。
- 确定性串行二阶（`WSP_SERIAL=1`）：误差 1.7e-4 → **3.1e-5**（5×），
  全流程 14.53 → 19.23 ms（+32%）。剩余误差来自 top/选项顺序与 f32 语义，不是原子；
  完全逐位需要统一顺序 + 定点化。
- 统一 top-16（CPU 改线性扫描，与 GPU 一致）与选项顺序后：预测差异 14 → **0**，
  accuracy 完全一致（52.4008%）；logits 误差仍 3.1e-5。排除 FMA（CPU `mul_add`
  后误差 6.1e-5、慢 3×），剩余是 GPU f32 中间精度；logits 逐位需定点化，未做。
### Added（trit-gpu：gpulib 原生 Vulkan 后端同尺对照）

- 新增 `benchmarks/gpulib-vulkan-compare`（独立 workspace，不进 CI）：同一份
  `matmul.wgsl` 经 naga 30 编成 SPIR-V，交给 gpulib 的 ash Vulkan 后端，与 wgpu
  路径同卡/同形状/同输入/同计时对照；六个内核（naive / tiled / 2×2 / 4×4 / 3-popc /
  split-K）输出与 CPU 位并行镜像逐元素相等。
- `trit-gpu` 公开 `matmul::Inputs`，供仓外对照复用同一份输入与 CPU 期望值；
  WGSL 由对照工程直接 `include_str!` 读取，不复制第二份。
- 读数（RTX 4060 Ti，512×4096×512，两轮换序）：3-popc 0.113–0.121 vs wgpu 0.103
  ps/MAC（慢约 10%），split-K 0.124–0.125 vs 0.102–0.110（慢 13–23%，另含清零方式差异）。
  未复现 gpulib 在 f32 `conv_tiled` 上相对 wgpu 的 11.2% 优势；归因未做计数器级，
  见工程 README 的未证栏。

### Changed（文档治理：docs 按用途归位、索引重写、口径统一、文档门接进 CI）

- 文档门接进 CI：`docs-gates` job 现在跑 **6 道**——`docs_hygiene` / `doc_pointers` /
  `model_status` / `claims_evidence` / `layers` / `tech_collide`（各带自测，13 步 + checkout）。
  `tech_collide` 原先读仓外交接账本、CI 上没法跑；本轮新增**仓内脱敏快照**
  `scripts/ledger-snapshot/`（由 `scripts/sync_handoff_snapshot.py` 从 `_handoff/` 正本生成，
  幂等可重跑；只保留判定需要的编号/状态/标题/负责/路径/标签，本机绝对路径 → `<local>/<末段>`、
  用户目录 → `<local>/users`、token → `<redacted>`），门默认读快照 ⇒ CI 上真的会跑。
  过期策略分两档：快照**缺失**判红；快照**超过 30 天未同步**只告警不判红（`tech_collide.py`
  会打印「快照生成于 N 天前」）。要判「快照与正本内容是否一致」跑
  `sync_handoff_snapshot.py --check`（sha256，剔除生成时间行，跨天重跑不会误报）。
- `claims_evidence` 从「拦 21 篇、无据句 109 / 基线 76」收到 **0 拦、56 句 / 基线 56**（`--update`
  已收紧）。两条口径修正 + 30 句逐条改：`docs/review/` 退出能力面（评审快照与 `CHANGELOG.md` 同理，
  是历史叙述不是当下能力声明，-9 句）；新增 `<!-- claims-ok -->` 显式豁免标记给**规则定义段**
  （`STATUS.md` §1、`SCOPE.md` §7.1 必须写出「已跑通 / 组件」这些词才能定义它们，-8 句）；
  其余 30 句一律「补真实指针」或「按 `STATUS.md` 口径降级措辞」，没有编造读数。
- `layers` 从 FAIL 1 条转 **绿**：`scripts/layers.json` 的 `allows` 登记唯一一条跨层例外
  `trit-gpu`(ops) → `trit-wspace`(learn)，原因是仅 `[dev-dependencies]`（GPU 测试与示例读 WSP 工件
  做 CPU 参考对拍，不进发布闭包）。`docs/positioning/LAYERS.md` 同步写明「dev-dependencies 与
  dependencies 一样计入回边」，例外必须逐条登记。
- `ci_integrity` 新增 action pin 自洽检查：① 形似 commit SHA 的 ref 必须 40 位 ② 同一 action 的
  同一注释标签（`# v5` / `# stable` / `# 1.88`）必须指向同一个 ref ③ 没写 `@版本` 判红。
  这条是防本 PR 早先那次事故：`actions/checkout` 的 pin 抄成 39 位，本机 YAML 能过、旧判据全查不出，
  只有 runner 在 `Set up job` 报 `Unable to resolve action`。按「注释标签」比而不是按 action 比，
  是因为 `dtolnay/rust-toolchain` 的 ref 本就是工具链版本 commit（`# stable` / `# 1.88` / `@nightly`
  各不相同是设计）。自测 19/19（1 正例 + 4 反证）。
- 安全/理念文档不再把沙盘与隐喻写成能力：`WSP-SHIELD.md` §2 在读数表前加状态块（状态=**组件**、
  合成流量、不构成「能抗真实 DDoS」的主张）；`crates/trit-immune/README.md` 首段补「是什么 /
  不是什么」（是带三值裁决的**版本账本内核**，「免疫系统」是设计隐喻，不表示能自动防护/拦截/恢复）。
  `WSP-REDTEAM-MODEL` / `PROBE` / `STACK` 核实后**不改**：三篇都已有具体未证栏与复算入口。

- `docs/` 从 67 篇平铺改为按用途 8 组：`positioning/`(6) `reference/`(8) `results/`(11)
  `research/`(22) `security/`(10) `engineering/`(4) `plans/`(5) `specs/`(新)，根目录只留
  `docs/README.md` 索引；`review/` 作为按日期的评审快照保留、不改写。
- 索引重写：原先 35 篇不在索引、25 篇除 `CHANGELOG.md` 外没有任何文档指向；现在 71 篇逐条
  一句话全覆盖（`comm` 对账为空）。搬迁同时改写全仓引用 161 处（md 链接 118 + 路径 43），
  含目录深度变化（`../` → `../../`）。
- 新增四篇规范：`docs/specs/DOCUMENTATION.md`（四段骨架 + 10 条硬规则，每条标「门/人」）、
  `TERMINOLOGY.md`（三值逻辑 / 三值权重 / 平衡三进制三层与用词表）、`README-SPEC.md`
  （首屏只放三件事、定位句单一真源、能力必须标层）、`DOC-INDEX.md`（新增三步 / 搬迁四步 /
  判红命令）。
- 口径统一到「三值推理底座」：README 标题与首屏改写并新增「不是什么」段；GitHub 仓库简介从
  「Rust 三进制工具箱」（与 `docs/positioning/LAYERS.md` 的「本仓是底座，不是工具箱」正面冲突）
  改为「Rust 三值推理底座」；README 工作区表补齐到 45 个 crate 并按真实发布状态分表
  （稳定 API 25 + 实验层 20，判定给 `grep -l "publish = false" crates/*/Cargo.toml | wc -l`）——
  原先两张表只列 33 个，且把 5 个可发布 crate 列进实验层、漏了 `trit-build` / `trit-parts`。
- `docs/positioning/DESIGN.md`：实验层从手工抄的「八个」改为以清单为准（实测 20 个）；
  `TERNARY-BOUNDARIES.md` 把「不是平衡三进制整数库」限定到稳定 API 面，并补上实验层事实
  （`trit-codec::balanced` 的 `encode`/`decode`/`range`、`trit-float` 的 `TritFloat`，均
  `publish = false`），否则与 `crates/trit-codec/src/balanced.rs` 的实现冲突。
- 文档门接进 CI：新增 `docs-gates` job，跑 `docs_hygiene` / `doc_pointers` / `model_status`
  三道（各含自测）。`doc_pointers.py` 从「只查行号指针」扩展为「行号指针 + markdown 链接可达 +
  `docs/` 索引覆盖」，并补 3 条反证；迁移配套修了它 `glob` → `rglob`（否则子目录全漏）、
  `model_status.py` 的 STATUS 路径、两份基线键与 `depth_catalogue` / `depth_sweep` 的输出默认值。
- 删掉提交遗物 `crates/trit-immune/PR.md`（PR 描述留在仓里，全仓无引用）。
- 读数：全仓 md 死链 0（迁移前 0 → 迁移后 0，逐条解析链接目标）；`docs_hygiene` /
  `doc_pointers`（78 篇、24 条行号指针）/ `model_status` 三道绿且自测绿；`ci_integrity` 21 项
  对得上、`ci_budget` 拦 0；`claims_evidence` 109 句（main 基线 108，本轮新增文档没有净增无据句）。
- `tech_collide` 真正重复的**八组**已按用户授权重号：A129→**A421**、A130→**A422**、
  A131→**A423**、A134→**A424**、A153→**A425**、A155→**A426**、A157→**A427**、A267→**A428**
  （每组保留较早的一条原号，只给较晚的那条重号；行尾注「（原 AXXX，2026-11-15 重号）」，
  条目内容一字未删）。改前先备份 `_handoff/` 的四个账本（`*.bak-20261115-renumber`）；
  `CHANGES.md` 里指向较晚那条的 4 处引用同步改号（历史叙述里的编号清单不动）。门从
  「拦 9」转「拦 0 警 1」。
- 第九组 `A9` 是**脚本误判、不是编号复用**：`ENTRY_RE` 没有编号边界，把账本里的 `A9xx`
  （2026-11-09 那条）截成 `A9`，与真 `A9`（BSHSQ 分片重切，2026-10-21）撞在一起。
  修法：正则改成 `(A[0-9]+[A-Za-z]*)(?![A-Za-z0-9])`，`A9xx` 解析为独立编号；补两条反证
  （`A9xx` 不被截成 `A9`、两者不判重复）；账本 L355 已从 `A420` **回退成 `A9`**、去掉重号注记，
  因此新号只用到 **A421–A428**（`A420` 空着）。那 4 处 `A9` 引用本就指真 `A9`，回退后自洽。
- 未证栏：快照是**生成物**，CI 只能判「仓内快照与它自己一致」，判不了「账本正本有没有被
  别人改过」——同步仍要本机跑 `sync_handoff_snapshot.py`（`--check` 可进收工清单）。
  另：`docs/review/` 与 `CHANGELOG.md` 的历史路径与措辞不批量改写，允许过期以换可追溯。
### Changed（构建瘦身：收窄补缺口、GPU 冒烟并行、调试信息减重、回收连外置 target）

- `scripts/ci_scope.py`：`scripts/**` 不参与 Rust 编译，归不到 crate 时略过、不再拖全量；抽样 40 个
  已合并 PR，全量 36 → 4（按 crate 收窄 30、整段跳过 Rust 6）。守卫 `rust_reads`：crate 源码或清单
  一旦引用 `scripts/`（注释除外），该次运行退回全量并点名文件:行号。MSRV job 用同一把尺子收窄。
- CI：trit-gpu 的 1×1×1 shader 冒烟在 Clippy 后当场编好、后台运行，job 末尾「— wait」收结果
  （编译错误当场判红，后台进程失踪 20 分钟超时判红）；补上全量兜底漏设的 `needs_build_gpu`
  （#376 起 push main 一直跳过 trit-build 的 GPU 测试与 clippy）。
- 根 `Cargo.toml`：`[profile.dev] debug = "line-tables-only"`、依赖 `debug = false`；断言/溢出检查/
  优化等级不变。本机 `cargo test -p trit-wspace --no-run`：target 4362 → 2184 MB，测试二进制
  2227 → 1094 MB，墙钟约 39s → 26s；读数见 `docs/BUILD-PERF.md` §10。
- `scripts/worktree_guard.py --apply` 连带删除同名、未共用、在树外的外置 target，按 git 顶层与
  主工作树保护；`scripts/gitflow.py worktree add` 新建前自动回收（`TRIT_NO_AUTO_RECLAIM=1` 关闭）；
  自测接进 CI 的 recovery job。
- CI 缓存：`rust-cache` 的键只哈希依赖、不含 `[profile]`，改完 profile 会一直 full match 恢复作废的
  旧缓存、整仓重编且不再保存；ci.yml / mutation.yml 的 `rust-cache` 加
  `key: ${{ hashFiles('Cargo.toml') }}`，根清单一改就换代。
- CI 实测（本 PR 前三轮都是上面说的冷编译）：冒烟在关键路径上只剩 start + wait = 97 / 50 / 137s
  （原串行 272–375s）；Windows job 528 / 436 / 689s（main 合并后全量 583–751s），三轮之间差 250s，
  整 job 快慢在冷编译下判不了。
- 文档更正（`docs/BUILD-PERF.md`）：§8 原把 #404 的 CI 收益记在 sccache 头上，实为 `rust-cache`
  命中 + nextest。CI 的 sccache 从未生效——`git log -S` 查 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`
  在 ci.yml 历史里都是空，`sccache-action` 只在 #404 引入过一次，main 与 #502 的 job 日志都是
  `Compile requests 0`、缓存位置本地盘。§0 / §3 / §5 / §8 / §10 同步改口径，§8 加「归因更正」。
- 暖缓存读数（run 43632123371，同一提交、四个 job 的 `rust-cache` 全 `full match: true` 的第四轮）：
  Windows 446s、ubuntu 157s、macOS 190s、MSRV 171s（main 暖缓存基线 583–751 / 177–222 /
  185–310 / 164–251s）；Windows 上冒烟「— start」14s、「— wait」109s。
- 未证栏：调试信息读数只测了 trit-wspace 一个 crate 的测试构建；#404 的 727s → 493s 那对数字
  无法再从 CI 复算（分支已随合并删除，只剩一次改动集只有 `.github/` 的 run），按「当时读数、
  机制可推」处理，可复算的替代读数就是上面第四轮。
### Added（trit-gpu：多环境/多容器验证矩阵）

- `crates/trit-gpu/examples/device_env_check.rs` + `scripts/device_matrix.py`：
  同一 seed 在原生 Windows、WSL、以及 2/8 CPU 两个真实容器里跑
  `device_adapt`（64 行 JSON）与 `device_env_check`，按 PASS/DRIFT/FAIL 判。
- 结果：4 个环境结构一致（前 13 行 anchor/calibration/plan_wins 逐位一致，
  plan_wins 计数相同）；WSL/容器相对 native **DRIFT**（最大指标差 0.794，
  训练准确率 0.963 vs 0.931），两个容器之间 `device_adapt` **逐字节一致**。
- 容器检测：cpuset 2/8 被正确识别为 2/8 核；512×4096×512 CPU 计划延迟
  cpu_u64 34.2/10.0ms、cpu_simd 56.6/17.7ms；native/WSL 为 6.7/6.2ms（u64）。
- Docker Hub 直连/镜像站拉取不可用 ⇒ 用 WSL Linux 二进制 + glibc 构建
  本地 scratch 镜像（4.9MB）；官方 `rust:*` 镜像模式保留，网络可达时可用。
  构建说明 `containers/device-env/README.md`，读数 `docs/DEVICE-ENV-MATRIX.md`。
- 结论：仿真前置阶段跨环境可复现；策略训练跨编译器/OS 不 bit 复现，需固定点
  训练或明确 DRIFT 容差。未证：GPU 容器、ARM64、跨物理机。

### Added（trit-gpu：实测档案重训 + 小形状拟合 + CPU/NPU 完整计划延迟）

- `device_calibrate --out` 现在写 `{device, shapes, sources}` 实测档案；
  `device_adapt --profile <json>` 消费它并用实测标签重训（`--profile-repeats`，
  默认 256）。repeats 16/64 时策略仍选 reg，256 才学会真机 split-K：
  真机 4 形状 **in-sample** learned_profile **1.000 / exact 1.0**；
  合成留出 clean 1.006 → profile 1.020（exact 0.958→0.927，小幅代价）。
- 小形状拟合：GPU launch/occupancy 网格搜索（拟合 3 形状、留出瘦长形状）
  launch **12µs**、occupancy 1.0，留出误差 **0.326→0.265**；320³ 保真
  0.44→0.91，校准/768³ 略变差（1.06→1.13 / 1.23→1.32）。
- CPU 完整计划延迟（24 线程真实 matmul）：512×4096×512 上 cpu_u64
  **6.858ms** / cpu_simd 15.319ms；效率 u64=1.0、simd=0.448——当前 SIMD
  实现反而更慢（popcnt backend + 每 dot 4 次调用）；CPU 小形状仍低估。
- NPU：本机/本仓无 NPU 后端，只输出明确 `measured=false` 的模型值，
  不当性能结论。
- 边界：真机重训是单机 4 形状 in-sample；CPU/NPU 未做真机 NPU、多机迁移。

### Added（trit-gpu：真实设备校准——本机 RTX 4060 Ti + CPU 实测档案）

- `crates/trit-gpu/examples/device_calibrate.rs`（`--features gpu`）：CPU 侧测
  SIMD/位并行/f32/拷贝带宽；GPU 侧跑 trit-gpu 的 naive/tiled/reg2x2/split-K/
  f32 内核、trit-capacity 显存、wgpu 拷贝带宽；校准形状反推计划效率，留出
  形状做模型保真，并用**实测计划延迟**评估合成设备训练的策略。
- 本机档案：24 核 popcnt，SIMD **38.5e9 trit/s**（单线程）；RTX 4060 Ti /
  Vulkan：ternary **8.2–8.8e12**、f32 **1.21–1.22e12**、带宽 **232–249GB/s**、
  8.59GB 显存（nvidia-smi）。
- 模型保真（model/measured）：校准形状 **1.056–1.068**（合成锚点 1.87–1.94）、
  768³ **1.05–1.23**（合成 2.00–2.21）；320³ 仍低估 0.44–0.51；瘦长形状
  best 恒 miss split-K。
- 真机策略零 shot（3 seeds）：learned mean **1.024–1.032** vs heuristic
  1.056–1.065；瘦长 64×2048×2048 上 learned 固定选 reg，损失 0.7–12.9%
  （真机 best 是 split-K）——合成训练里 split-K 被支配，真机不是。
  另一次同 seed 运行 heuristic 1.013 < learned 1.020，排序被测量噪声翻转：
  **互有胜负，不能宣称学习策略全面胜出。**
- 边界：单机 4 个形状；CPU/NPU 的完整计划延迟未测；profile JSON 已写盘，
  `device_adapt` 尚未接 `--profile` 消费。文档 `docs/DEVICE-ADAPT.md` §5.1。

### Added（trit-gpu：行为级 CPU/GPU/NPU 仿真 + QAT 设备适配策略）

- `crates/trit-gpu/examples/device_adapt/`：行为级延迟模型（有效峰值/带宽/
  缓存/启动开销/占用率/分块）覆盖 8 个计划；GPU 锚点用 trit-gpu 真机读数
  （ternary reg2x2 0.129 ps/MAC、f32 tiled 2.641）校准，模型/实测比为
  1.007 / 1.005 / 0.996 / 1.000。
- 策略：21 维设备+形状特征 → QAT 三值 MLP（32 hidden）选计划；对照 oracle /
  按类静态 / 手写启发式 / 随机；测试设备与训练形状不重叠，OOD 锚点单列。
- 读数（48 设备/类 × 8 形状，3 seeds）：同分布 mean **1.010–1.011**（p90 1.00），
  优于 class_fixed 1.034 与 heuristic 1.130；OOD 锚点 learned_clean 1.069
  ≈ heuristic 1.077（种子相关），p90 1.021 < 1.331。训练规模 24→48/类：
  同分布 1.031→1.011、锚点 1.112→1.069。
- 负结果：±10% 噪声增强不稳定（n=48 在锚点反而更差）；弱 popcount GPU 锚点
  仍选错 ternary reg（2.2–2.8×）；split-K / naive / cpu_u64 在留出集被支配。
- 边界：仿真 + 合成设备（GPU 锚点除外），无真机迁移结论；单算子 matmul。
  文档 `docs/DEVICE-ADAPT.md`。
### Added（trit-count：变量序进化 × 随机 3-SAT 模型计数的同预算消融）

- `crates/trit-count/examples/evolved_count.rs`：纯语法变量下标置换（保计数）
  + 四模式消融——随机对照 / 进化（精英 + OX1 + 变异）/ +EWMA 自适应 /
  +QAT 学习过滤；每个置换过「计数与基线逐位一致」门，恒等置换复现基线节点数。
- 读数（随机 3-SAT 44 变量 / 187 子句，20 实例 × 2 搜索种子 × 200 次评估）：
  置换搜索把 DPLL 节点数均值压到 **1.17–1.18×**（中位 1.10×），但**同预算
  随机对照几乎拿走全部收益**；进化相对随机平均仅少 0.9 节点（10 胜 28 平
  2 负），EWMA 自适应/学习过滤没有可测增益（学习过滤相对随机 −0.90 节点）。
- 负对照：匹配族 200 个置换节点数逐位不变（683）——结构对称让变量重命名
  成为搜索树同构，这类实例不能验证变量序搜索。
- 过程坑：匹配族闭式是 `4^n - 3^n`（不是 `2^n`）；`seed | 1` 会把 6/7、8/9
  种子塌成同一条流（第一版 20 个实例只有 11 个不同 CNF，已改 SplitMix64）；
  QAT 分类器 12 epochs 欠拟合，80 epochs + 每步 zero_grad + 0.60 准确率门后
  才真正启用（`TernaryDense::update` 不清梯度，调用方负责清零）。
- 边界：节点数 41–481 的小实例；P vs NP 未触及；更大规模/其他实例族未测。
  文档 `docs/COUNT-EVOLUTION.md`。

### Added（对抗训练：蓝方吃进化攻击样本——RowDropout 行级注入）

- `examples/adversarial_train/`：AB 循环——红方进化攻击（行基因组整行置零）
  → 蓝方对抗再训练（红方点名行的 RowDropout 轮换注入，epoch 内置零训练末恢复）
  → 同源攻击再打，对照普通再训练。
- 读数（3 轮）：round 3 出现鲁棒信号——同源攻击下对抗再训练 F1 0.9167 >
  干净 0.8804 > 普通对照 0.8370；单轮 8 epochs 不足（决策边界分散需多轮累积）。
- 过程坑两条：全零工件反推的 QAT 再训练是对称死区（F1 恒 0，初始化教训姊妹篇）；
  输出层行注入要跳过（置零 = 熄火非冗余）。文档 `docs/WSP-ADV-TRAIN.md`。


### Added（防御面：预测组件 + DDoS 盾沙盘 + 模型身份锁定）

- `trit_learn::forecast`（新部件，可发布层）：SMA / EWMA / Holt（O(1) 流式）
  预测与 mae/rmse/mape 指标（4 条单元测试）。
- `examples/ddos_shield/`：三组件消融沙盘（合成流量，零网络 I/O）——静态
  预算 / +Holt 预测自适应 / +QAT 学习分类器；campaign 归因聚类（源指纹
  单链）。消融读数：静态对已知模式最优（零误杀），预测防阈值探测，学习
  组件 v1 弱（如实入册）。
- `examples/identity_lock/`：行为指纹锁定——50 探针符号向量 vs 发布基线，
  EWMA 漂移监控超阈锁定：**真后门（输出层 30% 反转，字节合法+校验和重算）
  与幻觉副本全部锁定，忠实副本零误杀，回滚逐位一致**——#495 行为级指纹
  方向的实证。
- 边界：campaign 归因是防御遥测标签（不做对真人定位/去匿名化）；无攻击
  反制；P=NP 澄清见 `docs/WSP-SHIELD.md`。文档 `docs/WSP-SHIELD.md`。


### Added（三值红蓝共同进化：想法进化的多智能体机制落到三进制安全对抗）

- `examples/evolution/`：PROTEUS 式五角色进化（PROMETHEUS 变异 / MOMUS 实测
  批判 / ANANKE 选择 / HARMONIA 三值投票交叉 / 化石记录 = 哈希→历史 fitness）
  + 自我假设（层偏置聚焦，命中 = best fitness 上升）+ AB 双模型交替（红方
  基因组进化 vs 蓝方 3 seed 集成）。攻击策略 = 长度 129 的三值优先级向量，
  变异 = trit 翻转，攻击走 `Edit::SetTrit` 原语。
- 读数（SMS spam 集成防御，6 代）：**gen 0 即进化发现 kill-switch**
  （best fitness 0.7353，化石记忆后 gen 0-5 全程稳定）；最强攻击把单成员
  **F1 0.7500 → 0.0000**，而三成员集成投票**完全扛住（F1 0.7353 无损）**
  ——#495 防御对策的定量验证。
- 过程修正 4 条（搜索空间含致命行 / 随机采样替代固定排序 / 化石记成绩不拒
  再见 / 评估噪声取 min-of-2），对后续进化实验直接可用。
- 文档 `docs/WSP-EVOLUTION.md`。


### Added（AI 安全线：语义红队 5/5 守住 + 完整性审计模型负结果与方向修正）

- `tests/redteam_semantics.rs`：语义层不变量攻击（patch 原子性/回滚逐位/
  审计链伪造检测/程序原子性/重放确定性）——**5/5 守住**；审计链篡改检测
  实证工作正常（伪造 `"to":"0"`→`"-"` 即断链）。
- `examples/artifact_guard/`：攻击样本自动生成器（8 种模式 × 重算校验和，
  标注免费）+ 三值完整性审计模型——**负结果**：字节级特征对检测工件篡改
  无增量价值（FNV 校验和已 100%+零误报覆盖；实测多类 acc 0.11、二值误报
  0.83）。**方向修正**：模型防御的正确战场是行为级指纹（检出"重算校验和
  的内容偷换"）——模型身份识别/后门触发检测列为后续。
- 文档 `docs/WSP-SEC-LOOP.md`（含设计边界：审计链无签名锚点，写权限攻击者
  可 recompute 洗白——供应链威胁需外部锚定）。


### Added（红队第三弹：实测定位攻击——攻击者经济学定量）

- `examples/redteam_probe/`：probe 口径的实测行级消融（129 行，置零 Patch，
  无需梯度）+ 四档攻击对比。
- 决定性读数：SMS spam 工件存在**单点支配行**（probe top-1 delta=1.0000，
  其余 128 行全 0）——对该行**整行置零仅 103 个编辑**就把 F1 0.750 → 0.000
  （随机攻击需 ~1 000 flips）。#489「瓶颈在定位」的猜想定量成立：定位成本
  秒级、收益攻击成本降 10×。防御侧对策（集成/冗余正则）列为后续。
- 文档 `docs/WSP-REDTEAM-PROBE.md`。


### Added（三值 QAT：DGA 域名检测与家族归因 + 多类评测部件）

- `trit_learn::metrics::Confusion`（新部件，可发布层）：多类混淆矩阵 / acc /
  per-class P-R-F1 / macro-F1（3 条单元测试）。
- `examples/dga_redteam/`：DGA 检测（二分类）与家族归因（26 类）双任务；
  数据集 `chrmor/DGA_domains_dataset`（67.5 万域名，25 家族 + Alexa，登记
  `docs/DATASETS.md` A0）。
- 读数：二分类 test acc 0.778（QAT 与 WSP 工件一致）；比特翻转 k=1 000
  （0.76% trits）acc -14pp、k=10 000 → 0.444——与 #492 汇总成型：**判别式
  三值工件的脆弱性 >> 生成式链**，工件越小越需要完整性保护。26 类归因
  首轮欠拟合（acc 0.29，未证栏）。文档 `docs/WSP-DGA-QAT.md`。


### Added（三值 QAT：真实数据集全链——训练 + 工件 + 红队）

- `examples/spam_redteam.rs`：UCI SMS Spam（5,574 条真实短信）→ 字符 n-gram
  三值特征（自造）→ QAT 三值 MLP `4096→128→1`（`TernaryDense`+`Ste::Clipped`，
  hinge，Adam×2；行 absmean 初始 scale 是收敛关键）→ 分层评测（acc/P/R/F1，
  自造）→ 导出 WSP 工件（与 QAT 推理逐位一致）→ 比特翻转红队。
- 读数：QAT 测试 acc 0.940 / F1 0.750；**0.19% trit 翻转把 F1 打掉 73%**
  （判别式分类器对工件篡改远比生成式 MLP 链脆弱，k 大后退化为常量预测器）
  ⇒ 三值安全分类工件必须配完整性保护与加载拒绝。文档 `docs/WSP-SPAM-QAT.md`。
- 全程纯 Rust（训练禁 Python 硬门一致）；数据集下载直链登记 `docs/DATASETS.md` A0。


### Added（安全：模型侧红队——比特翻转攻击读数）

- `examples/redteam_flip.rs`：真实开源模型（EleutherAI/pythia-70m，F16
  safetensors）三值化工件的红队读数——6 层 MLP 链 12,582,912 trit，攻击走库
  自己的 `Edit::SetTrit`/`Patch` 原语；随机攻击 vs 行方差攻击（白盒代理）。
- 读数：稀疏比特翻转对三值网络几乎无效（k=10⁴，0.08% trits，输出余弦仍
  0.9999）；行方差攻击在小 k 时比随机强 2.6-5.7×，k 大后反超；防篡改面
  （FNV 校验和 1 bit 检出 + 审计哈希链）覆盖远大于攻击有效面。
- 文档 `docs/WSP-REDTEAM-MODEL.md`（含攻击者模型与未证栏）。

### Fixed（安全：容器栈红队发现与修复）

- 结构化恶意容器（校验和合法）可触发 OOM abort：WSP2 `rows=u32::MAX`（15 B）、
  WSP3 `raw_len=2^40`（13 B）、WSP4 符号数（266 B）——分配护栏（剩余字节/
  展开率 130×/位流容量）三处补齐；WSPM blob 偏移改 `checked_add`（debug 溢出
  panic）；manifest `file` 字段路径穿越读任意文件——新增 `cli/safe_path.rs`
  接入三个打包命令。9 条红队用例入 `tests/redteam.rs`；读数见
  `docs/WSP-REDTEAM-STACK.md`。

### Changed（清单 10：5-trit 打包统一到 trit-core）

- 实现下沉到 `trit-core::pack`（可发布底层）：线格式契约文档、`pack`/`unpack`/
  `unpack_canonical`/`Packed5`/`Packed5Vec` 与 `PackError` 单一来源；
  `trit-codec` 变薄壳（API 与 `CodecError` 不变，错误一一映射）；`trit-export`
  删掉自带副本，直接用 `trit_core::pack`，其 `Error::InvalidByte/Padding/PackedLen`
  三个变体移除（无消费者锁定；错误信息并入 `Error::Tensor`，带张量名与具体原因）。
- GGUF 的 trit-codec pin 对拍测试原样保留并通过；trit-core 变异锚点 2 条随迁，
  `mutation_check --pkg trit-core` 21/21 抓住。
- 这清掉 `docs/WSP-LIMITS.md` §4 里"两份 5-trit 打包"一项（清单第 10 项）。

### Docs（清单 9-11 文档债务收口）

- README 技术树 L7 行补 `wspm`（#485）与 GPU 读数落点（#460），缺口收敛为
  llama.cpp 互操作 / GPU 进 `analyze`/`repair` / 流式容器。
- `docs/WSP-LIMITS.md` 同步 #460 与 #485 的未证栏（容器无流式、GPU 未接
  `analyze`/`repair`），维持"每个结果文档的未证栏必须同步到汇总"的自身规则。
- 顺带把上笔引入的盘符绝对路径改写为产物盘表述（docs_hygiene 棘轮只减不增）。

### Added（构建基建：worktree 产物落 E: 盘的自动传播）

- `scripts/wt_target.py`（`--all`/`--status`/`--self-test`）：为每个 worktree 幂等生成
  `.cargo/config.toml`（`target-dir` 指向产物盘的 `cargo-target/<worktree>`），修掉"主 worktree
  手工放覆盖文件、其余 worktree 构建写满 D 盘"的缺口；`.gitignore` 收 `.cargo/config.toml`，
  `AGENTS.md` 加指引。策略根不存在（CI/其它机器）自动跳过。
- 本机 `.git/hooks/trit-hooks.py`（不入库）的 post-checkout 同步接入同一逻辑：
  `git worktree add` 即自动生成。
- 未证栏：sccache 对不同 target 目录的命中情况未重新实测（`SCCACHE_BASEDIRS` 含
  产物盘策略根，预期部分命中）；Linux/CI 无策略根，不受影响。

### Added（trit-wspace：`repair` 的 keep 约束）

- `RepairOptions.keep: Option<Oracle>`：给定时只接受“edit 全对且 keep 全对”的补丁；
  半径 1 / 半径 2 / BFS / 束搜索四条接受路径都加 `keep_ok`；`energy` 加 10 × keep 失配数作软惩罚。
- CLI `repair --keep <oracle|->`；`tests/repair_keep.rs` 2 条（拒绝破坏 keep 的解、允许不破坏的解）。
- 真实读数（8 条 edit / 64 条 keep、8 个承重行、`--max-edits 2`）：无 row-ops `found:false`；
  `--row-ops` `found:true`、edit after_loss 0、**keep regressed 64**；`--row-ops --keep` **`found:false`**。
- 结论：keep 约束把“全毁的解”排除后，同一候选空间里**没有“修好且不破坏 keep”的解**——
  修复与保持在这 8 行 / 2 点内存在根本冲突，不是预算问题。
- `docs/WSP-REPAIR.md` 增加 keep 约束节。
- 未证栏：keep 软惩罚 10× 未调权；更多承重行 / `max_edits > 2` 未试。

### Added（trit-wspace：`repair` 的行级原语 `--row-ops`）

- `RepairOptions.row_ops: bool`：候选加入 `NegateRow`（整行取反）与相邻 `SwapRows`；
  有 `scope` 时只对 scope 覆盖到的行加（`same_coord` 也补了行级分支）。
- CLI `repair --row-ops`；`tests/repair_scope.rs` 新增“行级原语能撤销一次整行取反”。
- 真实读数（8 条 edit / 64 条 keep、8 个承重行）：无 row-ops → `found:false`（22.7s）；
  `--row-ops` → **`found:true`、2 条编辑、edit after_loss 0、keep regressed 64**（7.8s）。
- 结论：行级原语让 2 点内**可达**，但 keep 全毁——修复 edit 的代价是整体行为崩塌，
  `certified=false`；需要“keep 约束下的 repair”才可用。
- `docs/WSP-REPAIR.md` 增加行级原语节。
- 未证栏：没有整块替换；keep 全毁说明这个解不可接受。

### Added（trit-wspace：`localize` 选行 + scoped repair 的真实读数）

- `examples/editset_repair_readout.rs`：`editset_gate` 任务 + `localize` 选 8 个承重行 +
  展开成 6,160 个候选 + `repair` 带 `scope` 做束搜索 + `certify_nets` 检查 edit/keep。
- 读数（872 对任务、8 条 edit / 64 条 keep、8 个承重行）：`edit=8/max_edits=2` → `found:false`
  （1m49s）；`edit=2` → `found:false`（22.7s）；`edit=1` → `found:false`（18.6s）。
- 结论：**承重行内 2 点内不可达，不是预算问题**；与 #465 的候选上界一致（单点最多修 1/8、双点无改善）。
- `docs/WSP-REPAIR.md` 增加 localize + scoped repair 读数节。
- 未证栏：没试 `max_edits > 2` 或更多承重行；候选里真正有增益的极少；任务仍是 word_embeddings 输入。

### Added（trit-wspace：`repair` 的候选限制接口）

- `RepairOptions` 新增 `scope: Option<Vec<Edit>>`：`None` 全权重穷举，`Some(候选)` 时
  半径 1 / 半径 2 / BFS 三条路径都只在给定候选里挑（`scoped_candidates`）。
- CLI `repair` 新增 `--rows L:R,L:R`（该行所有 trit + bias）与 `--trits L:R:C:T,...`
  （显式单点候选），两者互斥；scope 内无解时返回 `found: false`，不越界改。
- 端到端验证（XOR 2-2-1）：`--rows 0:0` 与 `--trits 0:0:0:-` 都 `found: true` 且只改
  `layer 0 row 0 col 0`；无解 scope 返回 `found: false`。
- 新增 `tests/repair_scope.rs` 3 条（scoped 只改允许坐标、无解返回 None、unscoped 仍能修）。
- 未证栏：还没在 384×384 上用 `localize` 选行跑完整读数；MCP 的 repair 工具未暴露 scope。

### Docs（trit-wspace：`repair` 路线尝试的负结果）

- 尝试把编辑目标从“把权重往 tuned 推”换成“修复已知错误样本”：用 `repair` 在 edit 集上
  求精确最小补丁，再 `certify_nets` 检查 keep 集。
- 结果：`repair` 的束搜索在 384×384 上不可行——`edit-limit 4` 超 2 分钟未完成，
  `edit-limit 1 --beam-width 1` 报 `memory allocation of 147456 bytes failed`（147456 = 384×384）。
- 替代读数：`localize` 候选上界（#465）——132 个候选内单点最多修 1/8、双点 276 对无改善、
  keep 破坏 0、候选空间内 `reachable=false`。
- 新增 `docs/WSP-REPAIR.md`；`editset_repair.rs` 未合并（跑不起来，不留在仓库里）。
- 未证栏：没有 `repair` 的候选限制接口；3+ 点未搜索；候选空间由 8 行 × 32 trit 限定。

### Added（trit-wspace：5 单层 seed × 5 随机划分的可信区间）

- 用 5 个单层 tuned seed × 5 个随机划分（共 25 次）复核 `editset_random_split`：
  `edit_fixed` mean **2.48**（0–12，sd 3.68）、`keep_broken` mean **3.44**（0–15，sd 4.52），
  threshold 0.38–0.43，valid 准确率 0.884–0.929。
- 按 seed 拆开：seed 7 / 13 / 29 / 43 / 61 的 edit_fixed 均值为 3.8 / 6.0 / 0.2 / 0.2 / 2.2，
  keep_broken 均值为 2.2 / 3.2 / 4.2 / 5.2 / 2.4——seed 间差异比划分差异大。
- **结论再弱化**：单层编辑收益在随机划分 + 多 seed 下净值接近 0（甚至为负），
  不能算“正向”；上一轮 seed 7 的 3.8 / 2.2 偏乐观。
- `docs/WSP-ALIGNED.md` 增加 5 seed × 5 划分节。
- 未证栏：`keep_broken` 区间仍宽（0–15）；训练仍是协议级。

### Added（trit-wspace：句级随机划分复核阈值对齐结论）

- `examples/editset_random_split.rs`：按句向量 hash 聚组（并查集），组随机分到 valid/test，
  重复 5 次；同一句不会跨两侧。
- 真实读数（872 对，split-seed 1..5）：单层 `edit_fixed` 8/0/7/0/4（mean **3.8**，sd 3.37）、
  `keep_broken` 0/10/0/1/0（mean **2.2**，sd 3.92）；两层 `edit_fixed` 全 0、
  `keep_broken` 29/46/50/37/47（mean **41.8**，sd 7.73）。
- **结论弱化**：按索引切分时单层修 20.6/破坏 0，随机划分后降到修 3.8/破坏 2.2——
  之前的收益被主题/分布泄漏放大；两层的负向结论不变。
- `docs/WSP-ALIGNED.md` 增加随机化划分节。
- 未证栏：单层在随机划分下优势不稳定（0–8）；只跑了 seed 7 的 tuned 权重。

### Added（trit-wspace：阈值对齐的多 seed 复核）

- 用已有 tuned 权重（单层 5 seed、两层 3 seed）各跑一次 `editset_aligned`：
  单层 threshold 全部 0.35、edit_fixed **20.6（18–22，sd 1.50）**、keep_broken 全 0；
  两层 threshold 全部 0.27、edit_fixed 全 0、keep_broken **43.33（29–57，sd 11.44）**。
- 阈值在 seed 间完全一致（0.35 / 0.27），valid 选阈值不随 seed 波动；
  “单层更好”不是 seed 7 的偶然。
- `docs/WSP-ALIGNED.md` 增加多 seed 复核节。
- 未证栏：两层 `keep_broken` 的 sd 11.44 仍偏大；valid/test 仍按索引切分。

### Added（trit-wspace：阈值对齐后的单层 / 两层对照）

- `examples/editset_aligned.rs`：`--arch single|ffn`，按索引切 valid/test，在 valid 上扫
  0.01–0.95 选 baseline 准确率最高的阈值，再在 test 上报告 `edit_fixed` / `keep_broken`。
- 真实读数（872 对，seed 7）：单层 valid 阈值 0.35（95.8%），test 修 22 / 破坏 0；
  两层 valid 阈值 0.27（92.7%），test 修 0 / 破坏 57。
- **结论反转**：固定阈值 0.5 时两层修 127 / 破坏 0，对齐后单层反而更好——“两层更好”是
  阈值选择偏差，网络规模对比必须先对齐阈值。
- 新增 `docs/WSP-ALIGNED.md`。
- 未证栏：阈值网格 0.01、valid 262 对；valid/test 按索引切分；只跑 seed 7。

### Added（trit-wspace：两层 FFN 上的编辑集门禁）

- `examples/editset_ffn.rs`：学生从单层 `query` 换成 MiniLM 的真实两层 FFN
  （`intermediate.dense` 1536×384 + `output.dense` 384×1536），`--tuned` 分别 diff 两层后合并成
  layer 0/1 的补丁；输出与 `editset_sts` 相同的 `certificate`。
- `scripts/train_ffn.py`：协议级微调两层 FFN（STE 三值化），3 seed valid 0.8576 / 0.8739 / 0.8680
  （base 0.7107 / 0.7240 / 0.7463）。
- 真实读数（872 对，3 seed）：0.3 阈值 `keep_broken` 41.0（29–47，sd 8.49）、`edit_fixed` 0；
  0.5 阈值 `edit_fixed` **127.0（117–133，sd 7.12）**、`keep_broken` 0；0.8 阈值 `edit_fixed` 4.33。
- **阈值迁移**：两层把有利区间从 0.3 推到 0.5（单层 0.5 阈值修 0/破坏 31，两层修 127/破坏 0）——
  表达力更强 ≠ 全阈值更好。
- 新增 `docs/WSP-FFN.md`。
- 未证栏：WSP1 无 GELU/LayerNorm/残差；训练是协议级；只用了 layer 0 的两层 FFN。

### Added（trit-wspace：全量 STS benchmark + 5 seed 置信区间）

- `encode_sts_bench.py --limit 0`：benchmark test 全量 1,379 行 → **872 对**（338 正 / 534 负，
  丢弃 507 中性）；`train_query_layer.py --seeds 7,13,29,43,61` 训练 5 个 seed（valid 0.8798–0.8961）。
- 门禁读数（872 对，5 seed × 3 阈值）：0.3 阈值 `edit_fixed` **51.0（44–55，sd 4.05）**、
  `keep_broken` 0；0.5 阈值 `keep_broken` **30.8（27–38，sd 4.45）**；0.8 阈值两个量都接近 0。
- 与 400 对子集对照：0.3 阈值 edit_fixed 11 → 51（相对波动 15% → 8%），0.5 阈值 keep_broken
  17 → 31（相对波动 12% → 14%）——“中等阈值下有害”是稳定结论，不是小样本噪声。
- `docs/WSP-STS-TUNED.md` 增加全量对照表。
- 未证栏：5 个 seed 只覆盖训练随机性；held-out 仍是 STSb train 20% 子集。

### Added（trit-wspace：多 seed + held-out，编辑集门禁产出标准证书）

- `train_query_layer.py` 支持 `--seeds 7,13,29 --valid-ratio 0.2`：STSb train 切成
  2,699 / 674，三个 seed 的 valid 准确率 0.8798–0.8961（base 0.7626–0.7819）。
- 多 seed 门禁读数（400 对 benchmark）：0.3 阈值 `edit_fixed` 11.0（9–13，sd 1.63）、
  `keep_broken` 0；0.5 阈值 `keep_broken` 17.3（15–20，sd 2.06）、`edit_fixed` 0；
  0.8 阈值两个量都接近 0。
- `certify::KeepReport::from_verdicts`：把逐对判定组装成标准 `KeepReport`（pair 判定不是单输出）。
- `editset_sts` 输出 `certificate`（schema `trit-wspace.certificate.v1`），`--strict` 在证书
  不成立时非零退出，可作 CI 门禁。
- 新增 1 条 `tests/certify.rs`（`from_verdicts` 分类与截断）。
- 未证栏：3 seed 只覆盖训练随机性；held-out 是 train 的 20% 子集；证书 `input` 为空。

### Added（trit-wspace：真实 tuned 权重上的编辑集门禁）

- `scripts/train_query_layer.py`：在 STSb **train** split（3,373 对）上对 `query` 层
  （384×384，f32）做 Adam 微调，目标为 `BCE(cos(W·a, W·b) × 4, label)`；准确率
  0.7735 → 0.9457，产物张量名与 base 一致，可直接作 `editset_sts --tuned` 输入。
- 真实读数（400 对 benchmark，delta 34,225 trits）：阈值 0.3 下 **修 9 / 破坏 0**
  （总正确 369→378）；0.5 下修 0 / **破坏 16**（372→356）；0.8 下修 0 / 破坏 1。
- 与合成 Δ 对照：真实 tuned 首次给出正向收益，但同一份权重在 0.5 阈值下破坏最多——
  效果强依赖判定阈值。
- 新增 `docs/WSP-STS-TUNED.md`。
- 未证栏：训练是协议级（非 HF 端到端）；只训 `query` 层；CPU 12 epoch、单 seed、未划分验证集。

### Added（trit-wspace：真实 STS benchmark 上的编辑集门禁）

- `scripts/encode_sts_bench.py`：从 `mteb/stsbenchmark-sts` 生成 pairs JSON，按官方 score
  二值化（≥4 正、≤2 负、=3 丢弃），取 test split 前 400 对（132 正 / 268 负）。
- 真实读数（400 对，合成 Δ 10,128 trits）：阈值 0.3/0.5/0.8 下基线 369/31、372/28、270/130
  正确；`edit_fixed` 0 / 0 / 3，`keep_broken` 0 / **4** / 0。
- **首次在真实 benchmark 上观察到 keep 被破坏**（0.5 阈值 4 个），此前手写句集全为 0。
- 新增 `docs/WSP-STS-BENCH.md`。
- 未证栏：只取前 400 对；二值化丢弃 507 个中性对；`--tuned` 仍是合成 Δ；学生仍是单层三值 `query`。

### Added（trit-wspace：更难的对，`encode_sts_pairs.py` 与 85 对读数）

- `scripts/encode_sts_pairs.py`：134 句、85 对人工标签（25 正 / 60 负），覆盖细粒度差异
  （垫子 vs 沙发、踢 vs 接）、否定（is vs is not）、长句改写与跨主题；`editset_sts` 优先用
  pairs 里的 `label`，没有时回退余弦阈值。
- 真实读数（MiniLM 85 对，合成 Δ 10,128 trits）：阈值 0.3/0.5/0.8 下基线 40/45、47/38、59/26
  正确；edit 集 45 / 38 / 26，补丁后 edit_fixed 1 / 6 / 1、keep_broken 0。
- 对照同义改写集（120 对，edit 集 0–5）：难度上来后 edit 集从 0–5 涨到 26–45，
  合成 Δ 在 0.5 阈值下修好 6 / 38，代价仍为 0。
- 未证栏：句子仍是手写模板，不是 STS benchmark；三值学生只对 55%，缺的是真实标注数据。

### Added（trit-wspace：`editset_sts`，真句向量上的编辑集门禁）

- `examples/editset_sts.rs`：读 `transformers` 编码出的 384 维句向量 pairs JSON，
  教师用全精度余弦阈值、学生用三值化句向量 + 三值 `query` 层余弦，统计 edit_fixed / keep_broken。
- 真实读数（MiniLM 16 句 / 120 对，合成 Δ 10,128 trits）：阈值 0.3/0.5/0.8 下基线
  120/0、118/2、115/5 正确；补丁后三档都 `edit_fixed=0`、`keep_broken=0`。
- 新增 `docs/WSP-STS.md`。
- 未证栏：句集是 16 个手写句子、非 STS benchmark；学生仍是单层三值 `query`；`--tuned` 是合成 Δ；
  三值学生接近饱和导致 edit 集过小。

### Added（trit-wspace：`editset_bound`，候选空间内的 repair 上界）

- `examples/editset_bound.rs`：复用 `editset_gate` 的真实输入协议（`word_embeddings` 行 +
  f32 `query` 教师），先用 `localize` 两级定位缩到承重行与 top 单点，再对单点/双点
  用 edit ⊕ keep 双集合验证，给出「最少改几格能达成 edit 集」的上界。
- 真实读数（MiniLM 384×384，8 条 edit / 64 条 keep）：localize 8 行、512 个探测位置、
  132 个去重候选；单点最优 `row 262 col 3 → 0` 把 edit_loss 8→7（keep 破坏 0）；
  276 对双点全部不优于单点；候选空间内 `reachable=false`。
- 对照 `editset_gate`：10,128 trits 的合成 Δ 修 3/8、破坏 24/64 —— 改动量与副作用同向增长。
- 新增 `docs/WSP-BOUND.md`。
- 未证栏：候选空间由 `top-rows × top-trits` 限定，不代表全局不可达；未跑真实束搜索 `repair`。

### Added（trit-wspace：`editset_gate` 真实输入上的编辑集门禁）

- `examples/editset_gate.rs`：不依赖 transformers，用 MiniLM `word_embeddings` 的真实 384 维行
  做输入、f32 `query` 层做教师，构造 edit（必须改对）/keep（必须保持）双 Oracle；
  `--tuned` 时走 `delta::diff_weights` 生成三值补丁，再用 `certify_nets` 同时判两侧。
- 真实读数（readout-row 0/1/5，合成 Δ 10,128 trits）：编辑达成 3–5 / 8，保持集破坏 20–24 / 64，
  `certified=false`；零编辑对照 `edit 8→8`、`keep 0→0`、仍 `false`。
- 新增 `docs/WSP-EDITSET.md`。
- 未证栏：读出是 `query` 层的一行而非 STS/检索头；输入是单 token 词向量；`--tuned` 是合成 Δ；
  未跑 `repair` 的精确最小补丁上界。

### Added（trit-wspace：`task-merge --trim`，TIES 的裁剪步骤）

- `TrimTop::{Count, Fraction}` + `TrimOptions{top, margin}`：投票前逐坐标按 |Δ| 降序裁剪，
  `margin` 门槛 `|Σ wᵢ·Δᵢ| < margin` 时整条丢弃并计入 `MergeReport.dropped`；
  `TrimOptions::default()` 与原 `merge_tasks_weighted_report` 逐位一致。
- 新入口 `merge_tasks_weighted_trim` / `merge_tasks_weighted_trim_report`。
- CLI `task-merge --trim K|ratio [--trim-margin M]`，与 `--dare-*` 互斥；输出 `trim{top,margin}`。
- 模块拆分（模块预算驱动）：`task_merge/{bias,trim}.rs`、
  `cli/cli_task/{cli_task_trim,cli_task_combine}.rs`。
- 真实读数（MiniLM `query` 384×384、24,000 坐标）：无 trim `ties=2543/changed=21457`；
  `--trim 1` `ties=0/changed=24000`；`--trim-margin 1.5` `changed=13429/dropped=10571`；
  两者叠加 `changed=0/dropped=24000`。XOR + oracle：`--trim-margin 2` 让 `after_loss` 从 3
  回到 0（`exact=true`）。
- 新增 `docs/WSP-TIES.md`。
- 未证栏：合成任务不是真实多任务微调；三值 |Δ| 只有 0/1/2 三档，trim 粒度远粗于 f32 的 top-k%。

### Added（trit-wspace：`certify` 保持集副作用证书）

- `certify` 模块：编辑前后逐样本比对三值输出，判定
  `preserved/fixed/regressed/drifted/stale`，只有 `regressed`（编辑前对、编辑后错）算违规；
  另可给编辑集（编辑后必须全部正确），两个条件同时成立才发证书。
- `certify::behavior_set`：随机三值输入 + 当前输出作保持集，宽输入不受穷举域上限约束。
- CLI `certify <artifact> (--keep <oracle> | --keep-samples N) (--patch | --edited)`，
  支持 `--edit`/`--allow`/`--limit`/`--strict`/`--out`/`--certificate`；证书 schema
  `trit-wspace.certificate.v1`。
- 补丁事实：`noop`（目标值已等于现值）、`repeated`（同一位置多次写）、`touched`。
- 真实读数（MiniLM `query` 384×384）：合成 Δ（2,026 trits、trim 0.2）在 64 / 256 样本上
  分别 64/64、256/256 全 regressed；空操作单点与全 384 行 `set_scale 2.0` 均 64/64
  preserved（后者 `touched=0`）；真正改一格只命中 2/64。
- 新增 `docs/WSP-CERTIFY.md`。
- 未证栏：MiniLM `query` 没有配套任务，保持集是行为快照；真实任务上的编辑集门禁未跑过。

### Added（trit-wspace：f32 ΔW → 三值补丁桥）

- `delta::diff_weights`：base/tuned f32 各自三值化，逐点生成 `SetTrit`/`SetBias`；
  `--trim` 按 `|ΔW|` 保留 top 比例，scale 保留 base。
- `examples/quantize_delta.rs`：输出 patch JSON / apply 后的 WSP1，可选 `--oracle`
  对比 before/full/trim loss。
- 真实 MiniLM `query` 384×384（合成 Δ，每 10 元素取反）：三值变化 10,128，
  trim 0.2 保留 2,026；patch 215,381 B，edited WSP1 301,616 B。
- 新增 `docs/WSP-RESEARCH-ROADMAP.md`：三值 LLM / 模型编辑 / 合并 / 水印 / 因果
  的论文地图与 24 项 P0–P2 任务清单。
- 未证栏：合成 Δ 不是真实 HF 微调；scale 不迁移；没有匹配任务的 oracle 读数。

### Added（trit-wspace / trit-gpu：更大模型与 GPU 落点）

- `bias_e2e --layers N [--swap]`：可堆叠 N 层真实 MiniLM 线性段；6 层（18 段）读数：
  逐层 `rel_l2` 0.49–0.58；级联 zero/trit/f32 `rel_l2` 0.99997/0.99997/0.99989，
  cosine 0.126/0.130/0.290（第 0 层 3 段时 0.377/0.394/0.442）。
- `trit-gpu/examples/wspace_gpu.rs`：真实 WSP1 权重的 WF32 GPU vs CPU 对拍/计时；
  query 384×384×512 **6.60×**、intermediate 1536×384×64 **4.09×**、小批量 0.92×；
  最大绝对误差 ~2.5e-5。
- 依赖边界：`trit-wspace` / `trit-gpu` 都是实验层，GPU 示例走 `trit-gpu` dev-deps；
  正式集成需先转可发布或下沉。
- 未证栏：6 层仍是线性段（无注意力/LN/GELU/残差）；GPU 只测 WF32、未接 analyze。

### Added（trit-wspace：梯度知情提议器）

- `learned::gradient_scores`：STE 反向传播算 `∂L/∂w`，按 `-grad*(to-current)` 排序；
  CLI `propose-gradient ... [--limit N] [--verify]`。
- 读数（4→8→1 随机网络，98 候选，64 样本，debug）：`analyze` 6.11 ms /
  `gradient_scores` 0.24 ms（~25×）；top-10 真实命中 7/10（analyze 10/10），
  两个 top-10 重叠 3/10。
- 拆分 `learned/features.rs`、`learned/gradient.rs`、`cli/cli_gradient.rs`、
  `tests/gradient.rs` 守模块预算；`learned.rs` 527→375、`cli.rs` 699。
- 未证栏：STE 排序与离散收益不完全一致；只测小网络；可微 MLP/端到端代理未做。

### Docs（trit-wspace：债务 9-11）

- `crates/trit-wspace/README.md` 技术树按现状更新：L0 块索引、L1 tile、L2 写锁、
  L3 `Script::Sequence`/`When`、L5 学习式提议、L7 GGUF 都已落地；命令表补新子命令。
- 明确「不做权重梯度」与 `train-proposer` 的区别：梯度只训练打分器，不写回权重。
- 新增 `docs/WSP-LIMITS.md` 汇总所有未证栏（真实任务、容器互操作、tile/锁、发布边界）。
- 新增 `docs/WSP-GRADIENT-PROPOSER.md`：手工特征 → 梯度/反向传播/STE 的三条路线。
- `docs/GGUF-TRIT.md` §3 记录两份 5-trit 打包的发布边界（可发布 crate 不能依赖实验层）。
### Added（trit-wspace：整模型批量容器 WSPM）

- `wspm`：WSP1 模型目录（`manifest.json` + `NNNN-<name>.wsp`）↔ 单个二进制容器；
  每张量存 WSP2/3/4 blob，`--format auto` 逐张量选最小；`vector` / `bias` 清单语义
  与 `biasf`（f32 偏置幅度）原样保留，往返文本级无损（GGUF 容器只 67/103 一致）。
- CLI `pack-model` / `unpack-model`（含写锁与 `atomic_write`）。
- 真实读数（all-MiniLM-L6-v2，103 张量）：容器 4,959,752 B（10.6% of WSP1、
  82.9% of 单文件 WSP2 总和，比整流 WSP4 基线 4,953,834 只多 0.12%）；
  往返 `.wsp` 逐字节一致 103/103；pack ~1.06 s / unpack ~0.72 s。
- 6 条测试（往返/格式选择/坏容器/CLI 闭环/确定性重打包/重导入）；文档
  `docs/WSP-MODEL-PACK.md`。
- 未证栏：`skipped`/原始 `source` 不进容器；无流式/mmap 与按张量随机读；
  MCP 未接。

### Added（trit-wspace：学习式单点编辑提议器）

- `learned`：16 维静态/行为特征 + f32 线性打分器（SGD + L2）；标签来自 `analyze`
  的实测 `gain`，特征不读 `after_loss`，避免标签泄漏。
- CLI `train-proposer`（训练 + 留出 top-K 报告）与 `propose-learned`（模型打分，
  `--verify` 再走库内实测复核）。
- 读数（4→8→1 随机网络，采样 oracle 64，打坏 8 trit，98 候选）：留出 49 条，
  train MSE 0.00359 / holdout 0.00681；留出正样本 23/49（46.9%），模型 top-16
  命中 10（62.5%，+15.6 pp）；top-10 实测 8/10 降低 loss。
- 3 条测试（训练/模型往返/坏模型/CLI 闭环）；文档
  `docs/WSP-LEARNED-PROPOSER.md`。
- 未证栏：单工件内留出编辑、非跨任务泛化；手工特征；线性 f32 模型；真实 MiniLM
  无任务 oracle；MCP/repair 未自动串联。
### Added（trit-re：YARA `private` 串 / `.name` 字符串比较 / `pe.rich_signature.*`）

- `private` 串从"记名弃权"升级为官方语义：匹配与条件引用照常
  （`$p` / `#p` / `@p`），仅**不出现在命中报告**；`Pattern::Unscannable`
  不再承载 private。
- 字符串等值比较：`pe.sections[N].name == ".text"` / `!=`——三态与数值侧
  同纪律（越界 = 确定的未定义 → 假；缺 PE 上下文 = 弃权）；非字符串
  属性与字符串比较在解析层 `Unsupported`，不静默弃权。
- `pe.rich_signature.*`：Rich header 解析（DanS/Rich/key 解密）——
  `version`（首条 entry 的 comp_id 高 16 位）/ `key` / `offset` / `length`
  数值属性，`clear_data` / `raw_data` 字符串属性；无 Rich = 确定的未定义
  （比较为假），缺 PE 上下文 = 弃权。
- 预算：拆 `rule.rs`（规则/报告类型）、`kleene.rs`（三值原语）、`rich.rs`、
  `strval.rs`、`pepaths.rs`、`cond_cmp.rs`、`rulebuild.rs`，module_budget
  全仓棘轮不抬台账。
- 判据：`cargo test -p trit-re` = 194 全绿（+3）；clippy/fmt/
  module_budget/hazard/secret/docs_hygiene 全过。
- 未证栏：本机无 yara-python，private/字符串/rich 三组语义未新增官方
  差分探针；语义按官方文档 + 既有三态纪律推广，待真实样本批次补证
  （CALIBRATION 已记）。

### Added（trit-re：YARA `pe.sections[N]` 数组式访问）

- 新模块 `crates/trit-re/src/sigscan/sections.rs`：`pe.sections[N].<field>`
  从 PE 节表求值（characteristics / virtual_size / virtual_address /
  raw_size / raw_ptr）；`pe.sections[N].name` 是字符串字段（条件等值
  基建未建）→ 记名弃权。
- **三态纪律推广**（第五号语义分歧的数组化）：越界索引 = **确定的未定义**
  → 比较判假（同零命中串的 `@a[N]`）；缺 PE 上下文 = 弃权（Unknown），
  绝不折叠成假；非数值下标（如按名查找）继续记名弃权。
- 解析器 `yaraparse/cond_leaf.rs`：纯数值下标捕获进路径
  （`pe.sections[0].characteristics`），其余下标仍吞成 `[…]`。
- 预算：`cond.rs` 的数值叶子解析拆到 `cond_leaf.rs`、pe 测试拆到
  `yara_pe_sections.rs` + 共用夹具（`tests/support/yara_pe_support.rs`，
  拆文件不抬台账）。
- 判据：`cargo test -p trit-re` = 191 全绿（+2 sections 用例）；
  clippy/fmt/module_budget/hazard/secret/docs_hygiene 全过。
- 未证栏：本机无 yara-python，未新增官方差分探针批；数组语义按官方
  undefined 比较纪律 + 既有 `@a[N]` 差分结论推广，待真实样本批次补证。

### Added（trit-wspace：CLI 并发写锁）

- `cli/lock.rs`：对 `--out` / `--log` 路径加 `<path>.lock` advisory 锁；
  `create_new` 原子创建，内容记录 pid/unix_ms；默认等待 2 s（`TRIT_LOCK_WAIT_MS`
  可调），stale 10 分钟后回收，`Drop` 只删自己创建的锁。
- `cli::run` 在命令分发前按路径字典序获取锁，覆盖整个读-改-写周期；
  `atomic_write` 防半写，锁防并发覆盖（lost update）。
- 真实读数：5 个并发 `patch` 写同一 `--out` 全部成功（串行化）、锁无残留；
  人为持锁时 `TRIT_LOCK_WAIT_MS=100` 的 `patch` 在 100 ms 内失败、不写输出。
- 4 条测试（out 锁 / log 锁 / 成功清理 / stale 回收）；文档
  `docs/WSP-WRITE-LOCK.md`。
- 未证栏：advisory；MCP 未接；跨主机/NFS 不保证；>10 分钟长命令可能被误回收。

### Added（trit-wspace：任意矩形 tile 的事务编辑与审计）

- `Edit::SetTile` / `Edit::FillTile`：矩形块按行主序设置或常量填充；越界、零行列、
  `values` 长度不符都整体拒绝，网络保持原样。
- `Journal` 新增 `Undo::Tile`，保存整块旧值（不是重算），回滚后 `Net` 逐位相等；
  `Cost` 新增 `tile_ops`，`touched` 计入 `rows*cols`。
- JSON `set_tile` / `fill_tile`（CLI `patch` / `apply-candidate` 自动支持）；
  审计 `replay` 可重放。
- 真实 MiniLM query（384×384）4×4 fill：`touched=16`，checksum
  `7f30c57cda546db8` → `80d1b189cb7cf44b`，审计 1 条 383 B，replay 逐字节一致。
- 6 条测试（块写入 / 多编辑回滚 / 越界 / JSON / 审计重放 / cost）；文档
  `docs/WSP-TILE-EDIT.md`。
- 未证栏：只支持矩形块、只改 trits、无跨层 copy/swap、`diff` 仍逐点、
  `analyze`/`propose` 不生成 tile。
### Changed（trit-re：base64 × wide 组合语义实装——记名弃权再收一项）

- `sigscan/b64.rs`：`wide base64` = **base64(wide(plaintext))**（官方探针
  C1）、`base64wide wide` = **wide(b64(wide(plaintext)))**（C5——wide 两侧
  叠加）、`base64wide` = wide(b64(pt))（B6）——wide 修饰组合矩阵全部
  官方差分定案并实装（此前 `wide` × base64 组合记名弃权）。
- `variants` 加 `wide_before` 相位参数；顺带修掉 `len` 重复声明遮蔽
  （相位尾部 drop 用错明文长度的隐患）。
- 判据：官方差分 wide 组合批 MATCH 4 / DIFF 0 + 原 b64 批 MATCH 11 /
  DIFF 0（无回归）；`cargo test -p trit-re` = 187 全绿（+wide 组合回放）。

### Added（trit-re：诱饵指纹检测——对抗性投毒下的能力证据降权）

- 新模块 `crates/trit-re/src/decoy.rs`：反逆向盾（BLA 形，见
  `trit-immune/docs/BLA-ADVERSARIAL-STUDY.md`）会**故意投放**触发检测规则的
  诱饵（canary 假敏感 API 名、假 SGX/TPM 清单）。v1 识别文档化指纹
  （PE `.enclave` 诱饵节），命中即把注入/动态解析族能力事实 **True →
  Unknown** 并注记 `decoy.markers`——投毒对抗下"扫描器永不 +1"的对称
  延伸：**诱饵面上的 True 也不许当真**。
- 诚实边界：只覆盖指纹可判别的公开盾；无指纹 ≠ 无投毒（事实照旧不新增
  弃权）；ELF 侧盾形态待真实样本（如实留白）。
- 判据：`cargo test -p trit-re` = 187 全绿（+3 诱饵单测：命中降权 /
  无指纹零漂移 / 原弃权不劣化）；N1 ARM64-PE 批重扫**判定零漂移**
  （无指纹批不受影响）。

### Added（trit-wspace：WSP2 块索引与随机访问）

- `wsp2::BlockIndex`：扫描 WSP2 生成层/行块索引（JSON），`read_layer` / `read_rows`
  支持内存切片与 `Read + Seek` 流式读取；行块默认 64 行，跨块自动拼接。
- CLI `index-artifact <wsp2> --out <idx>` 与 `read-block <wsp2> --index <idx> --layer N
  [--row-start R --rows K] [--verify] [--out <path>]`；非 verify 路径只 seek/read
  目标块，不把整文件读进内存。
- 真实 all-MiniLM-L6-v2 103 个张量：WSP2 5,985,699 B，索引 165,978 B（2.77%）；
  word_embeddings（30522×384）477 块，首块 64 行 6,416 B（整层 3,059,840 B 的 0.21%）；
  单块读取 36 ms vs 整层解码 202 ms（本机 20 次均值）。
- 8 条测试（整层/行块/跨块/IO 一致/坏索引/坏源/CLI/WSP4 拒绝）。
- 文档 `docs/WSP-BLOCK-INDEX.md`。
- 未证栏：WSP3/WSP4 是压缩流，不能按块随机读；未接 mmap；块大小固定 64 行；
  索引与源文件的一致性默认只查长度 + 尾部校验和，`--verify` 才全量 FNV。

### Added（trit-wspace：GGUF ↔ WSP1 的 CLI 闭环）

- 新增 `export-gguf <dir> --out <file>` 与 `import-gguf <file> --out <dir>`：复用
  `import-safetensors-dir` 的 `manifest.json` + `NNNN-<name>.wsp` 目录约定；GGUF 侧
  只接受 `TYPE_TRIT` 2D 张量，元数据只写 `trit.wsp1=1`。
- 真实 all-MiniLM-L6-v2 103 个张量：WSP1 46,632,748 字节 ↔ GGUF 4,772,288 字节；
  往返 67/103 逐字节一致，36 个带 `biasf` 的张量只差 f32 偏置幅度与 checksum。
- 6 条 CLI 测试（往返、坏 magic、多层、缺 manifest、空列表、f32 bias 丢失）。
- 文档 `docs/GGUF-TRIT.md` §4。
- 未证栏：与 llama.cpp 互操作未证；GGUF 不保留 f32 bias 幅度、`vector` 标记与元数据值。

### Changed（trit-export：转为可发布 crate）

- 去掉 `publish = false`，加入 `[workspace.dependencies]` 与 `scripts/publish.sh`；
  GGUF 容器进入 crates.io 公开面（版本随 workspace 0.12.0）。
- 原因：trit-wspace 的 GGUF ↔ WSP1 CLI 闭环需要依赖它，而 `docs/DESIGN.md` 禁止实验层
  彼此依赖（`scripts/publish_graph.py` 判红）。
### Changed（docs：ARM64-PE 象限解锁——N1 四象限最后一块）

- `docs/CALIBRATION.md`：产线读数表追加 2026-11-13 行（18 样本 = msys2 clangarm64 15 + PowerShell 7.7.0 win-arm64 官方 3；216 判定 false 199 / unknown 7 / true 10——loader+network 家族 curl.exe/libcrypto/libcurl + packed 落 libcrypto 高熵段；**pe.* 官方对拍 76 规则 MATCH 18 / DIFF 0**，entry_point=文件偏移第三架构实证）；新增 §八 ARM64-PE 抓取口径（归档解包不需 ARM64 运行环境；bsdtar libzstd 直解 .pkg.tar.zst）。**N1 规格四象限首次全有真样本**，新人工面 +10 行。

### Added（trit-wspace：真实模型端到端 bias 读数）

- 新示例 `examples/bias_e2e.rs`：读 all-MiniLM-L6-v2 第 0 层的
  `query(384→384) → intermediate(1536→384) → output(384→1536)`，以 f32 权重为参照，
  比较三值权重 + {零 / 三值 sign / f32} bias 的逐层、三层级联与单层替换读数
  （MSE / RMSE / 相对 L2 / 全局余弦，256 组随机输入）。
- 读数（seed 7）：逐层相对 L2 从 zero 的 0.5505–0.5799 降到 f32 bias 的 0.4943–0.5755；
  级联 `cosine` 0.3768 → 0.4419、`rel_l2` 0.9458 → 0.9225。f32 bias 的收益随该层
  `bias_abs_mean` 增大；三值 bias 只补回部分收益，output 段接近无区分度。
- 复算见 `docs/WSP-E2E-RESULTS.md`。
- 未证栏：输入是随机 `uniform(-1,1)` 而非真实激活；只测线性三段，没有注意力/
  LayerNorm/GELU/残差；没有真实任务指标。

### Added（trit-export：三值权重 GGUF 容器（GGUF v3 最小子集））

- 新 crate `crates/trit-export`（ops）：`Model` / `Tensor` / `MetaValue` + `write` / `read`。
- GGUF v3 最小子集：magic/版本/计数、u32/f32/string 元数据、2D 张量信息（`dims=[cols,rows]`）、
  32 字节对齐数据区；未知元数据类型/非 2D/非三值张量显式报错。
- 自定义 `TYPE_TRIT = 100`：trits 与 bias 用 5 trits/byte（canonical，低位在前），每行 scale f32；
  本 crate 自带打包实现（不引入实验层间的运行时/开发依赖），测试用 trit-codec 0.12 生成的
  期望字节 pin 住「逐位一致」。
- 测试 5 条（往返、与 codec 逐位一致、对齐、坏输入、未知类型）；变异 +3。
- 未证栏：没有字符串数组/bool/u64 元数据、量化元数据、多文件分片、与 llama.cpp 的实测互操作。

### Changed（trit-wspace：rANS 原型——不优于 WSP4 Huffman（负结果））

- 静态 rANS（字节级，M=2^12）原型对 all-MiniLM-L6-v2 的 103 个 WSP2：**4,991,451** 字节（83.39%），
  比 WSP4 Huffman **4,953,834**（82.76%）更大；大文件 +0.38%、160KB 文件 −0.5%。
- 原因：频率归一化量化误差 + 512B 表头；Huffman 的整数码长损失反而更小。
- 不做 rANS/算术编码；WSP4 保持 Huffman + method=0 回退。复算见 `docs/WSP3-RESULTS.md` §5。

### Fixed（中期安全审计 U-1/U-2/U-3：资源耗尽与「上限不执法」）

来源：`trit-audit-report.md`（bc46a8c 中期只读审计）三条未证资源耗尽发现，逐条复核成立并修复。

- **U-1 `trit-codec` sparse 解码**：原来拿调用方 `--len` 直接 `vec![0u8; len]`，`usize::MAX` 即 OOM。
  现在分配前先过 `check_len(len)` 硬顶 `MAX_SPARSE_DECODE_LEN = 1<<28`，再 `try_reserve_exact` fallible 兜底；
  超限 `SparseLenTooLarge{len,max}`、分配失败 `SparseAllocFailed{len}` 两个结构化错误（纯谓词 `check_len` 可独立钉边界）。
- **U-2 `trit-lsp` 帧与文档**：`framing.rs` 头行用 `Read::take(8KiB+1)` 限位、`Content-Length ≤ 16MiB`
  （`frame_len_ok`）、body `try_reserve_exact`；`server.rs` 文档 `≤ 4MiB`、打开数 `≤ 256`
  （纯谓词 `retention_problem`，`didOpen`/`didChange` 两处接线，删调用即被变异杀）。原来 `read_line` 无界 + `vec![0; len]` 无顶。
- **U-2 同类牵连 `trit-immune` daemon**：`read_frame`（对端可为子进程 stdio / TCP 流 / 内存流）同样无界
  `read_line` + `vec![0u8; len]`——**alloc_guard 门扫出来的牵连面**，同口径修复（头行 8KiB、帧 16MiB、`try_reserve_exact`）。
- **U-3 `trit-net` probe**：`HARD_MAX_TOTAL_PROBES = 512` 原来是**死常量**（定义了没人用，64×32=2048 照样放行）。
  `from_json` 去重后 `total += ports.len()` 累加，`total_probes_ok(total)` 执法，超顶 `ConfigTooHot`（拒绝不缩放）；
  `run` 探测后的 `sleep` 改用 `sleep_budget(delay, elapsed, deadline)` 夹到剩余预算，不再把 deadline overshoot 一个 delay。
  两个谓词（`total_probes_ok`/`sleep_budget`）拆进 `probe/budget.rs` 成纯函数，配确定性边界单测（见下「假信心变异修复」）。
- 读数（`cargo test -q -p <crate> --locked`）：`trit-codec` 121 lib、`trit-lsp` 51 lib、
  `trit-net` probe 22（`tests/probe.rs` 15 + `tests/probe_limits.rs` 2 + `probe/budget.rs` 5 纯谓词单测：+`allowlist_enforces_aggregate_probe_cap`、+`delay_sleep_is_clamped_to_deadline`、+`total_probes_ok_boundary`、+`sleep_budget` 四档）、
  `trit-immune` `daemon::tests` 9（+3 帧帽边界）全过。
- 变异（`mutation_check.py --pkg <crate>`）：codec 17 / lsp 11 / net 31 / immune 11 **全断言抓住，0 存活 0 假杀**。
  修正一处假杀：把 `MAX_SPARSE_DECODE_LEN` 设 `usize::MAX` 会让测试里 `MAX+1` 常量溢出编译红（E0080，非行为杀），
  改成定义处 `return Err(SparseLenTooLarge{..})` → `return Ok(())` 的语义变异（帽不动、校验恒放行 ⇒ 被边界测试杀）。
- **U-3 后续：假信心变异修复（CI 实测暴露）**。`saturating_sub`→裸减这条变异原先**只被计时依赖的集成测试**
  `delay_sleep_is_clamped_to_deadline` 杀：本机 Windows 慢（单次探测耗时 >deadline ⇒ `deadline - elapsed` 下溢 panic ⇒ 抓住），
  CI ubuntu 快（探测耗时 <deadline ⇒ 不下溢、sleep 补偿到正好 deadline ⇒ `probed==1` 仍成立 ⇒ **存活**）。
  只被「慢机器才触发的边界」杀掉的变异 = 假信心。修法：`total_probes_ok`/`sleep_budget` 拆进 `probe/budget.rs` 成纯函数 + 5 条确定性边界单测
  （`sleep_budget_clamps_to_zero_when_elapsed_exceeds_deadline` 直接喂 elapsed=300ms>deadline=200ms，裸减变异**任何平台**都确定性 panic）；
  3 条变异锚点改指 `budget.rs`、filter 换成纯谓词单测。**CI 变异门跑在快平台正是暴露这类假信心的地方——本地绿≠门绿。**
  顺带修一处 rustdoc：`run` 的 pub 文档原链接私有 `sleep_budget`（`-D warnings` 下 `private_intra_doc_links` 红），改成普通 code span（非 `#[allow]`）。
- 行棘轮合规：安全修复让 7 个生产/测试文件越过 `module_budget` 上限，按仓纪律「要腾地方就拆，别抬台账」**纯搬家**拆出 9 个新文件——
  `sparse`/`server`/`daemon`/`framing` 的 `#[cfg(test)]` 测试模块 → 同级 `tests.rs`，`framing` 帧头 → `header.rs`，
  `probe` 登记桥 → `probe/attach.rs`、预算谓词 → `probe/budget.rs`，`CodecError` → `error.rs`，probe 上限测试 → `tests/probe_limits.rs`；
  `pub use` 保住公开 API，5 条变异锚点随代码改指新文件（didChange 守卫顺手收掉 clippy `collapsible_if`，改成 edition-2024 let-chain）。
  **测试一条没少**：test_surface crate 计数只增不减（codec 137→140、lsp 46→53、immune 253→256、net 93→100，增量全是本次新增安全测试）。

### Added（alloc_guard 静态门：把「上限不执法」变成会红的 CI 检查）

审计三条的共同形状是「定义了上限却不执法 / 读与分配不设界」。新增 `scripts/alloc_guard.py` 把这类问题变成可复算静态门：

- 三类规则：**死帽**（帽名常量含 `MAX` 或以 `_LIMIT/_CAP/_BOUND` 结尾，全工作区只出现一次=声明本身 ⇒ 拦）、
  **无界读**（`read_line`/`read_until` 三行窗口内无 `take(n)` ⇒ 拦；`read_to_string`/`read_to_end` ⇒ 警）、
  **可能无界分配**（裸长度 `vec![x; len]`/`with_capacity(len)`/`resize(len,..)` 且所在 fn 无 `try_reserve` ⇒ 警）。
- 判红分两档（拦=证据不成立，警=要人看一眼）；豁免走 `scripts/alloc_guard_allow.json`，每条带 `file/kind/reason`（reviewed 例外，非静默忽略）；
  fail-closed（`crates/*/src` 扫不到 `.rs` ⇒ 判红，「查不到≠没问题」）；`blank_rust` 涂白注释/字符串/raw 串，扫描器不扫自己的文档。
- 自测 **16/16**（每规则一个真会红的反证 + 绿例真跑 + 接线走 `main()`/`scan()`）；
  门**自身变异 8 条全抓住**（帽名丢 MAX / 死帽阈值放宽到 0 / take 守卫失效 / 无界读降警告 / 行注释不涂白 / 豁免不要理由 / try_reserve 识别失效 / 扫不到也判绿）。
- 实测全仓（`python scripts/alloc_guard.py`）：**拦 0、警 381**（内部有界分配等需人看一眼）。
  扫出两处无界读：`trit-cli/commands/repl.rs` 交互 stdin（人类输入限界，非远程帧攻击面 ⇒ 带理由豁免）、
  `trit-immune/daemon.rs` `read_frame`（真同类 bug ⇒ 已修，见上）。
- CI 接线：`ci.yml` 加 `alloc-guard` job（`name: alloc guard (limits enforcement)`，self-test + repo scan），
  `.github/required-checks.txt` 登记同名；`ci_integrity.py` 本地 **21 项**必需检查都对得上、`ci_budget.py --offline` 绿（job 40→41）。
  远端分支保护同步待合入后 `gitflow branch protect --apply`（先 dry-run），再 `ci_integrity.py --remote` 对账。
### Changed（trit-wspace：WSP4 无损验证——103/103 逐字节一致）

- all-MiniLM-L6-v2 的 103 个张量：`.wsp4` 全部 `unpack-artifact` 回 WSP1，与原始 `.wsp`
  **逐字节一致**（`cmp -s` 103/103）。复算命令见 `docs/WSP3-RESULTS.md` §4。

### Added（trit-wspace：WSP4——WSP2 的静态 Huffman 二级压缩）

- `wsp4::huffman_encode` / `huffman_decode`：字节级静态 Huffman（256 码长 + MSB-first 位流），
  无外部依赖；码长 >32 或压缩不更小时回退 method=0 原样存。
- `to_wsp4` / `from_wsp4`：`magic "WSP4" | version 1 | method u8 | raw_len u64 | 码长/位流 | checksum`。
- CLI：`pack-artifact --huffman` 输出 WSP4，`unpack-artifact` 按 magic 自动识别 WSP2/WSP3/WSP4。
- 真实读数（all-MiniLM-L6-v2，103 张量）：WSP2 5,985,699 → **WSP4 4,953,834（82.7%，省 17.3%）**；
  字节熵 6.561 bit/byte，理论下限 82.0%。复算见 `docs/WSP3-RESULTS.md` §4。
- 测试 378 → 383（`tests/wsp4.rs` 5 条）；变异 +3。
- 未证栏：没有做 rANS/算术编码（Huffman 整数码长损失约 0.7 pp）；没有在更大模型上复测。

### Added（governance：self_update --apply——一键更新落地）

- `scripts/self_update.py --apply`：预检（干净/非 detached/fetch/快进/分叉）→ `git merge --ff-only`
  → `cargo fetch --locked`（存在 `Cargo.lock` 时）→ 只读门 → 报告旧/新 SHA 与 `git reset --hard` 回滚命令。
  不提交、不推送、不合并；台账默认只读，依赖升级仍要人审。
- 脏树 / 分叉 / detached 拒绝且零改动；`--offline` 不 fetch、不跑 `cargo fetch`。
- 自测 22 → 28（新增 apply 快进真落地、已最新、脏树、分叉）；`docs/AUTO-UPDATE.md` 状态与验收判据同步。
- 未证栏：`cargo fetch` 失败只报告回滚命令，不自动执行；没有与 `trit-vcs` 的 ref 更新对接。

### Changed（trit-wspace：WSP3 实测——真实 MiniLM 上 RLE 无收益）

- 读数：all-MiniLM-L6-v2 的 103 个张量 WSP1 **46,608,788** → WSP2 **5,985,699**（12.8%）→
  WSP3 **6,025,083**（100.7% of WSP2，反而更大）。复算见 `docs/WSP3-RESULTS.md`。
- 原因：trit 平均游程 **1.500**、游程 ≥3 仅 **11.1%**、熵 **1.584 bit/trit**（固定 2-bit；
  熵编码理论下限 79.2% of WSP2）。字节级与三值级 RLE 都拿不到收益。
- WSP3 的模块文档与 `docs/WSP3-RESULTS.md` 标注边界：只用于低熵/全同工件，真实权重用 WSP2。
- 未证栏：其他模型的熵可能更低；没有在更大模型/GPU 上复测；没有实现 Huffman/算术编码。

### Added（trit-wspace：WSP3——WSP2 的 RLE 二级压缩）

- `wsp3::rle_encode` / `rle_decode`：PackBits（literal 1–128 字节 / 重复 3–130 字节），无外部依赖。
- `to_wsp3` / `from_wsp3`：`magic "WSP3" | version u8=1 | raw_len u64 | PackBits 流 | checksum u64`；
  解包先还原 WSP2 再回 WSP1。CLI `pack-artifact --rle` 输出 WSP3，`unpack-artifact` 按 magic 自动识别。
- 读数：全同 trit 的 8×32 单层网络（256 trit）WSP2 → WSP3 体积缩小（`tests/wsp3.rs` 断言
  `wsp3.len() < wsp2.len()`；RLE 全模式往返 6 组，含 300 字节长 run）。
- 测试 373 → 378（`tests/wsp3.rs` 5 条）；变异 +3（重复段长度、解压长度、版本校验）。
- 未证栏：只有字节级 RLE，没有 zstd/字典压缩；真实 MiniLM 的 WSP2→WSP3 压缩率未测；
  WSP3 不是规范形式，仍以 WSP1 为准。

### Added（trit-wspace：DARE 路径返回投票报告）

- `merge_tasks_{weighted_,}dare_report` / `merge_tasks_{weighted_,}per_task_dare_report`：
  先投票再稀疏化（或先稀疏化再投票），同时返回**投票阶段**的 `MergeReport`。
- CLI `task-merge --dare-rate/--dare-per-task` 与 MCP `wsp_task_merge` 的 `merge_report`
  不再为 `null`；报告字段与同一权重下的普通合并一致。
- 报告新增 `dropped`（DARE 实际丢弃的差分坐标数，普通合并与 `rate=0` 为 0）：
  「先投票再稀疏化」取 `dare_drop` 的读数；per-task 路径取各任务被丢编辑的累计。
- 等权版本委托给加权版本（`[1.0; n]`），逐位一致由测试钉住。
- 测试 369 → 373（新增 `tests/task_dare_report.rs` 4 条）；变异 +5
  （报告等权、rate=0 返回基准、CLI 报告恒 null、丢弃计数恒 0、per-task 计数不累加）。
- 未证栏：per-task 的 `dropped` 是各任务被丢编辑的累计，不是去重后的坐标数；
  `dare_drop_rows` / `dare_drop_layers` 的块级重标度细节仍未进报告。

### Added（branch prune 认 squash 合并证据：预算红可收口）

- `scripts/gitflow.py branch prune`：原来只认 `git branch --merged <base>` 的祖先关系，
  squash 合并把分支压成一个新提交、本地 tip 不是 base 祖先 ⇒ 认不出，229>180 的分支预算红无法收口。
  现在加一路 **MERGED PR 证据**：`gh pr list --state merged --json headRefName,headRefOid`，
  本地 tip == PR headRefOid 才算可删（`evidence_candidates` 纯函数）。
- 删除口径分两路：祖先候选用 `git branch -d`，PR 证据候选用 `-D`（squash 分支 `-d` 删不掉）。
  五道守卫：tip 不一致（本地多了提交）/ 当前分支 / 受保护分支 / 别的 worktree 正检出 / 无 MERGED 记录 ⇒ 一律不删。
- fail-closed：`gh` 读不到清单（rc≠0 / 输出非 JSON）⇒ rc1「读不到…不删任何分支」，
  真空集（`[]`，真的没有已合 PR）与取不到分成两个状态；默认 dry-run，`--apply` 才删。
- 自测 166 条（+12）：7 条纯函数逐守卫反证 + 5 条接线（真走 `branch_prune`，monkeypatch git/gh）：
  dry-run 不删且点名两类 / 祖先 -d 证据 -D / gh 读不到判红 / 真空集只删祖先 / tip 不一致不删。
- 变异 112 条（+7）全断言抓住：tip 不一致也删 / 保护分支也删 / 当前分支也删 / 检出中也删 /
  读不到清单当没有 / 证据也用 -d / dry-run 真删。
- 实测：本地 229 分支，`branch prune` dry-run 点名 165 个可删（0 祖先 + 165 PR 证据；
  当前/保护/别的 worktree 检出中/tip 不一致已排除）⇒ `--apply` 后 229→64，低于 180 预算。

### Added（mutation 分片：--shard i/n + CI full 4 片矩阵与逐条对账聚合）

- `scripts/mutation_check.py --shard i/n`：crc32(file\0name) 稳定分片（不依赖登记顺序/对象身份），
  越界/形状错 ⇒ rc2；空片是真空集，明说后放行；大声打 `SHARD i/n` 部分跑声明；
  preflight 只查所选。各片必须在不同检出里跑（同树有单实例锁与共享文件）。
- `--partition n [--logs <目录>]` 聚合门（不跑测试）：划分必须是干净划分（漏片/重复落片分开点名）；
  给了日志再逐条对账——全表每条恰好一个判决且是杀死，缺判决/不认识/重复/非杀死/读不到日志全判红。
- CI `mutation.yml`：full 改 4 片矩阵（`full-shard`，fail-fast: false，各片上传日志）+
  聚合 job 保持原名 `mutation (full)`（非 required；`always()` 保证某片红了聚合仍逐条点名，不静默 skipped）。
  required 的两个名字（`mutation gate (self-test)` / `mutation (changed crates)`）不动。
  每片 timeout 30 分钟（ci_budget 单 job 预算内）；`.github/ci-budget.txt` 同步：
  旧 `mutation#120` 豁免换成 `full-shard#30` + `full#10`（首跑后回填中位数）。
- 自测 121 条（+35）：划分性质/确定性/越界 rc2/真空集/preflight 只查所选（真走 main）/
  判决行解析（缩进汇总不重计）/聚合红绿往返（漏片、重复、缺判决、unknown、非杀死、无日志、空表）。
- 变异 32 条（+11）全断言抓住：shard 不选择 / 哈希按对象身份 / 越界不拒 / preflight 查全量 /
  真空片不放行 / 不声明部分跑 / 聚合漏片·重复·覆盖缺口不判红 / 判决解析漏 caught / 聚合空表放行。
  实测全表 1498 条 4 片 = [380, 367, 393, 358]；CI 并行时长与 caught 集合对账待合入后 dispatch 实测。

### Added（一键更新第一步：self_update --check 零写入预检）

- 新增 `scripts/self_update.py --check`：非 detached + 干净树预检；fetch（`--offline` 跳过）；
  快进/分叉分类（分叉 ⇒ rc1，打印旧 SHA、新 SHA、分叉点）；只读门读数
  （`cargo fmt --all -- --check` + 按存在性挑的六个 python 门，空集明说「不是绿」）；
  零写入自证（`git status --porcelain` 前后逐字节一致，不一致 ⇒ rc1 大声报）。
- 脏树 / fetch 失败 / offline 无 origin / 门红 ⇒ rc1 点名；`--apply` 未实现 ⇒ rc2。
- 自测 22 条（夹具 git 仓真跑 fetch/clone/push，含 fmt 红绿与 python 门红绿）；
  变异 6 条全抓住（脏树不拦 / 分叉不拦 / detached 不拦 / 不 fetch / 门红不判红 / fmt 写模式）。
- `docs/AUTO-UPDATE.md` 状态改第一步已实现；未证：`--apply`、trit-vcs 对接、
  零写入自证无独立反证（等价变异不登记）。

### Added（claim 自动牵连面：未认领下游点名，--strict 判红）

- `scripts/agent_claims.py`：`claim` 登记后自动跑 `impact.py`（子进程复用，不重造图）：
  `--root` 显式指定检出；缺省按 cwd 检出的 origin 尾段匹配 `--repo`（不匹配 ⇒ 警并不算）；
  整仓声明跳过；cargo 取证失败 ⇒ 警（看不见不等于没有牵连）；`--no-impact` 跳过。
- 未认领的牵连 crate 逐个点名、dev-only 单列；`--strict` 有未认领 ⇒ rc1（声明仍写入），
  下游补认领后转绿。实测认领 `crates/trit-core/src`：闭包 37/44、未认领 36 点名、
  dev-only `trit-float`/`trit-gpu`、风险 high、建议 `cargo test --workspace`。
- 自测 112 条（+13）：合成 cargo workspace 真跑 `cargo metadata`，覆盖自动匹配 / 仓不匹配 /
  取证失败 / 整仓 / `--no-impact` / `--strict` 红绿往返。
- 变异 49 条（+5）全抓住：断言 48 + 崩溃 1（崩溃项为旧变异「同仓不相交不出声」，与上轮一致）；
  新变异「strict 不拦 / 取证失败静默 / 吞输出不点名 / 整仓也窄化 / 不核对检出仓」均被断言钉住。

### Fixed（三条“未证栏”收口：依赖 kind 分账 / range-diff 取证 / 棘轮删除感知）

- `scripts/impact.py`：反向依赖按 `cargo metadata` 的 `kind` 分账——normal+build 进 `runtime`，
  dev 只进测试闭包并单列 `dev_only`；风险按运行时闭包判。实测改 `trit-core` 一个文件：
  **运行时 35/44、测试面 37/44、dev-only 2**（原先把 dev 混进来报 37/44 偏保守）。
- `scripts/branch_update.py`：补丁等价（`git cherry` 全 `-`）时再跑 `git range-diff` 取证：
  旧提交在新历史里无对应（`<`）与等价结论矛盾 ⇒ 拦；`!` 且文件区有 +/- ⇒ 点名“落点不同”
  交人工确认（rebase 到新基线是常态，不直接拦）。amend 只改提交消息不会误报。
- `scripts/branch_update.py`：棘轮回退改为删除感知——台账单位/上限消失时先查新树里文件或 crate
  是否还在：随文件删除 ⇒ 删减放行；文件还在而测试变少/上限放松 ⇒ 仍拦。
- 自测：branch_update 27 条（+4）、impact 21 条（+3）；变异 branch_update 11 条 + impact 7 条，
  全部抓住（含“删除也当回退”“现存单位丢失不拦”“dev 当运行时”“不做 range-diff 取证”）。
- 仍未证：`range-diff` 的落点变化只做提示不做定罪；dev-only 牵连的风险档仍是近似；
  `git cherry` 的补丁等价语义未被替换，只是多了一层矛盾检查。

### Fixed（selftest 的 AN/AO/AP 组断言不再把检查条数钉死）

- AN1 一直红着：`tools/selftest.ps1` 写死 `model-router self-test: 16/16`，而
  `tools/model_router.py` 里 `ck()` 已有 19 条，本机实跑读数 `19/19`（rc=0）。
  条数同时写在两处，加工具里一条检查就得记得改断言——与 `docs/ERRORS.md` 记的
  I2b 是同一失效形状：断言与实现不同源，红得毫无信息量。
- 改法：AN1/AN2/AO1/AP1 四处换成 `[regex]::Match` 取 `(\d+)/(\d+)`，判「前后两数相等
  且不低于当前条数」（16/47/27/59 作下限）。本仓 AR/AS/AT/AU 组早就是这个写法，这四处是漏网的。
- 反证：读数 `15/19`、`15/15`、以及整行读数缺失，三种都判红；`19/19` 判绿。
- 实测：单跑这五条断言（AN1/AN2/AN3/AO1/AP1）`5 passed / 0 failed`。

## [Unreleased]

### Added（更新 / 认领 / 牵连三项判据：负更新守卫、方案优先裁决、改动牵连面）

- 新增 `scripts/branch_update.py`：更新分类为 new-branch / fast-forward / clean-rewrite /
  **negative-update**（old 上有提交在新历史里没有等价补丁）/ unknown-old，并检查三本棘轮台账回退
  （测试面变小、模块预算上限放松或消失、CHANGELOG 变小、盘符路径变多）⇒ 拦。
  已接进 `pre-push`（稳定副本 `trit-update-guard.py`）：推任何 `refs/heads/*` 先过一遍；
  `ALLOW_NON_FF_PUSH=1` 与 `ALLOW_RATCHET_PUSH=1` 分开授权。
- `scripts/agent_claims.py`：名单读改写加**文件锁**（并发 claim 曾撞出同名 id `c3`）；
  `claim --plan/--plan-file` 把方案存 `CLAIMS.plans/`；新增 `compare`（重叠时并排比较方案，
  缺方案判红）、`plan`（补方案）、`repair [--apply]`（修历史重复 id）。
  规则入 `AGENTS.md`：重叠裁决看方案质量（问题解释 / 兼容 / 牵连 / 回滚 / 验证），不是先到先得。
- 新增 `scripts/impact.py`：改动文件 → crate → 反向依赖闭包，给风险档与建议门，并用 `--claims`
  列出「会被牵连但没人认领」的 crate（防止“我只认领了 core，下游 12 个 crate 不知道”）。
  实测：改 `trit-core` 一个文件牵连 **37/44** 个 crate（84%）。
- 新增 `docs/DEEP-RISK-MAP.md`：本轮判据、仍未修的 12 项深层问题（trit-vcs 无 CAS、服务端不认
  merge driver、测试选择、feature 矩阵、API 兼容、语义冲突等）与技术/论文对照。
- 自测：branch_update 23 条、impact 18 条、hooks 59 条、agent_claims 99 条；
  变异 6 + 5 + 17 + 44 条全部逐条跑（读数见 PR）。
### Changed（trit-wspace：WSP2 v2 支持 f32 bias + 自动更新/VCS 文档）

- WSP2 版本 2：每层加 `flags u8`（bit0 = 有 `biasf`），随后 `rows × f32`；v1 仍可解码。
  `to_wsp2` 不再拒绝带 `biasf` 的层；`from_wsp2` 接受 v1/v2，未知 flags 位报错。
  真实 MiniLM 带 `biasf` 的 WSP1：**300K → 40K（7.5×）**，解包逐字节一致。
- 文档：`docs/AUTO-UPDATE.md`（一键更新草案，账本 A415）、`docs/VCS-BRANCH-ISSUES.md`
  （trit-vcs 分支/更新问题清单，只记录不修）；`docs/ROADMAP.md` 加“自动化与跨仓（待办）”。
- 模块预算：`wsp2.rs` 202→139（字节助手移到 `wsp2/bytes.rs`）、`tests/wsp2.rs` 209→175
  （v1/biasf 测试移到 `tests/wsp2_extra.rs`）、`tests/safetensors_bias.rs` 415→411。
- 测试 370 → 372（`tests/wsp2.rs` 10 条 + `tests/safetensors_bias.rs` 11 条）；变异 326 → 328（+2）。

### Fixed（钩子稳定副本：老分支不再被 rc=2 误伤）

- 事故（2026-11-12 安装后实测）：`pre-commit` 调的是**当前分支**的 `scripts/hooks.py`；老分支没有
  `hook-pre-commit` 子命令 ⇒ 打印帮助并 rc=2，把老分支（含共享工作树）的所有提交误伤掉。
- `hooks.py install` 现在把自身与 `scripts/merge_json_union.py` 复制为 hooks 目录里的稳定副本
  （`trit-hooks.py` / `trit-json-union.py`，绝对路径写入驱动配置）；钩子与合并驱动都指向副本，
  分支内容老旧或缺失也照常执法；`uninstall` 一并清理；`status` 会点名副本是否缺失。
- 回归断言：安装后删掉分支里的 `scripts/hooks.py`，共享工作树上的提交仍被策略拦住
  （rc≠0 且消息可读，而不是落到 python 的 “can't open file”）。变异 +4（少装副本、卸载不清、
  驱动不指向副本、执行分支内脚本），全抓。

### Added（多会话事故的落点执法：提交/切分支钩子 + 棘轮台账合并驱动）

- `scripts/hooks.py` 从只装 `pre-push` 扩到装三道钩子：`pre-commit`（共享工作树停在非 main 或 detached
  时拒绝提交；main 上的提交一律拒绝；`TRIT_ALLOW_SHARED_COMMIT=1` / `TRIT_ALLOW_MAIN_COMMIT=1` 点对点放行）、
  `post-checkout`（共享工作树被切到非 main 时自动切回 main，切不回大声报；`TRIT_ALLOW_SHARED_SWITCH=1` 放行）、
  `pre-push`（原有：直推 main + 高置信度密钥扫描）。共享树清单默认 `trit-wspace-wt`，可用
  `TRIT_SHARED_WORKTREES`（`os.pathsep` 分隔）覆盖；钩子经 `git rev-parse --git-path hooks` 定位，worktree 里也能装。
- 新增 `scripts/merge_json_union.py`：`merge=json-union` 驱动，按台账形状做确定性 union
  （测试面取 max、模块预算取 min、文档卫生 `changelog`/`drive_paths` 取 min），不认识形状 fail-closed 留给 git 报冲突；
  `.gitattributes` 为三本基线登记；`hooks.py install` 同时写 `merge.json-union.driver`，`uninstall` 一并移除。
- 自测都接真 git：`hooks.py --self-test` 48 条（真实 `git commit` 被拦、`git switch -c` 被弹回、
  detached 弹回、非共享树不动、重入保护、驱动配置写入/移除）；`merge_json_union.py --self-test` 12 条
  （临时仓里让 git 真调驱动：并集合并出 `{"a":3,"b":2}`、坏形状落到冲突）。
- 变异登记：hooks 13 条 + merge 驱动 6 条，逐条抓住；其中「合并失败仍报成功」只有接线断言能抓，
  纯函数自测抓不到——这也是把 `git merge` 场景写进自测的原因。
### Added（trit-wspace：合并保留 f32 偏置）

- `merge_vote` / `merge_aligned`：两网同层都有 `bias_f32` 时逐行取平均；任一方缺失则保持无幅度。
- `TaskVector` 记录逐行 f32 偏置差分（`(layer, row, Option<f32>)`）；`merge_tasks` 等权平均、
  `merge_tasks_weighted` 按权重加权（权重 0 不参与），任一参与任务缺该行 ⇒ 该层清空。
  `merge_tasks_dare` / `merge_tasks_weighted_dare` 在稀疏化后重新贴回合并幅度；
  per-task DARE 继承原任务幅度。
- 缩放规则：`λ > 0` 原样保留；`λ <= 0`（全局/层/行/块，含模式与映射）丢弃该任务的全部
  f32 偏置——幅度无法与取反/丢弃后的三值语义一一对应，宁可退回三值符号。
- 读数：`cargo test -p trit-wspace --locked` ⇒ **367 passed**（新增 `merge_bias_f32` 9 条）；
  变异 `trit-wspace` 328 → **332**（+4：投票不平均、加权忽略权重、缺失不清空、DARE 丢掉幅度，逐条抓住）。
### Added（YARA：正则串 Pike VM，替换记名弃权）

- `crates/trit-re/src/sigscan/regex.rs`：正则串不再进 `Unscannable`——递归下降 AST + NFA 编译 + Pike VM
  （每起点 rank 回溯，DFS 首完成语义；命中起点升序）。子集：字面量、`.`（不含 `\n`）、字符类/取反类、
  分组/交替、`*` `+` `?` `{n}` `{n,}` `{n,m}`（贪婪/懒惰）、`^`/`$`、`\d` `\w` `\s`、`\xNN`、`nocase`。
- fail-closed 边界不变：不支持语法 / 指令超预算（8192）/ `wide`·`xor`·`fullword` 修饰 → 编译 `Err`
  → 串记名弃权，整条规则 `Unknown`（评估不了的串不能报“没命中”）。
- **官方对拍（yara-python 4.5.4）：探针 20 用例 MATCH 20 / DIFF 0 / SUBSET-GAP 0；属性模糊批
  （40 规则 × 20 样本）DIFF 0**。官方怪癖入账：整条正则贪婪/懒惰量词不可混用、`(?:` 官方语法错。
- 模块预算（拆文件不抬台账）：`impl Pattern` 构造器 → `sigscan/pattern.rs`，词法层 → `yaraparse/lex.rs`，
  正则集成测试 → `tests/yara_regex.rs`。测试 181 全绿（clippy `-D warnings` / fmt / module_budget /
  docs_hygiene / hazard / secret 全过）。
### Added（YARA：base64 相位变体，替换记名弃权——子集收官）

- `crates/trit-re/src/sigscan/b64.rs`：`"…" base64` 从 `Unscannable` 升级为**相位变体实扫**——
  p∈{0,1,2} 预垫字节 → 标准 b64（手写零依赖）→ 去 padding → **头 drop**（p>0 时 p+1，前缀污染
  字符）→ **尾 drop**（(p+len)%3≠0 时 1，末组不满的尾字符受后继未知字节影响）→ 空变体丢弃。
- 多变体**并集计数**（`#a` 跨变体累计）；`base64wide` = 编码后 wide；`base64 base64wide` 双修饰 =
  两套变体并集（官方 B7 探针）。组合矩阵（官方探针实测）：`ascii` 被忽略；`base64` ×
  `nocase/xor/fullword` 官方**编译拒绝** → 解析层对齐拒绝；`wide` 组合官方接受但语义未对拍 →
  记名弃权；正则串 + base64 = 官方语法错 → 对齐拒绝。
- **官方对拍：探针批 11 用例 MATCH 11 / DIFF 0 / SUBSET-GAP 0**（含 1 字节 {Q,B} / 2 字节
  {QU,FC,BQ} 判别探针——相位变体逐个实证）。判据：`cargo test -p trit-re` = 184 全绿
  （+b64 单测/集成）；`parse_string_value` → `yaraparse/valuemod.rs`（守预算拆分）。

### Changed（门：模块预算改默认全量棘轮 + 一次性重录基线；新增磁盘介质门）

### Changed（门：模块预算改默认全量棘轮 + 一次性重录基线；新增磁盘介质门）

- `scripts/module_budget.py`：扫描面从 `crates/*` 扩到全仓 `.rs`（跳过 target/.git 等），每个文件一条上限、只减不增；
  `GREW`/`UNCAPPED`/`OVER` 判红，`STALE`/`ORPHAN` 只提醒；`--update` 只登记与收紧、**永不抬高**。
- **采纳时一次性重录基线**（2026-11-12）：旧台账停在 2026-11-01，主线此后新增 303 个文件、33 个变胖；
  按“采纳新棘轮时在合入时刻记录一次”的口径重录（810 文件、over-budget 债务 0），此后只减不增。
- 为满足 OVER 硬线（未登记且 >800 行先拆），把 `other-languages/asm/src/main.rs`（950 行）拆成
  `main.rs` + `checks.rs`（665 + 295 行）；`cargo run -- --conformance` 实测 k3 21 / belnap 36 / pack5 644 全过。
- 修模块预算自测一个真漏洞：`expect(ok=True, needle=...)` 原先短路、不检查 needle，STALE/ORPHAN 断言形同虚设；
  修后自测 16/16，且 8 条变异（OVER/GREW/STALE/ORPHAN/refuse-raise/新超预算/cap 读取/格式识别）全部抓住。
- 修 `disk_guard.py` 自测失败行格式：`FAIL（得到 …） 名称` 的全角括号紧跟 `FAIL`（没有空格），
  `mutation_check` 点名探针只认 `FAIL ` ⇒ 5 条变异被判“未点名”（#238 之后直接判红）；
  改成 `FAIL <名称>（得到 …）`，现在 12/12 点名抓住。
- `disk_guard.py` 自测的“真实探针”在 hosted runner 上显式 SKIP 并打印读数（Azure 虚拟盘常把 /dev/sda
  报 rotational=1，用户改不了）；开发者本机仍严格判红。CI 的检查步保持观测轮（continue-on-error）。
- 新增磁盘介质门 `scripts/disk_guard.py`（构建/测试必须落固态，三路介质证据合成 + ALLOWED 逃生口），
  CI 增加 `disk guard` job（timeout + 自测 + `--json`）；其 12 条变异登记保留。

### Added（运行时底层：`trit-mmap` + `trit-simd`）

- 新 crate `crates/trit-mmap`（ops）：只读文件映射（Unix `mmap` / Windows `CreateFileMappingW` + `MapViewOfFile`）；
  空文件返回空切片；`Drop` 释放；错误结构化（IO / 过大 / 映射失败）。**安全边界**写在 crate 文档：
  映射后文件被外部改写属未定义行为。
- 新 crate `crates/trit-simd`（ops）：`popcount_words` / `hamming_words` 运行时派发 ——
  x86_64: AVX512(VPOPCNTDQ) → POPCNT → 标量；aarch64: NEON → 标量。
  **AVX512 在 MSRV 1.88 上是 nightly 特性**：`build.rs` 读 `rustc --version` 发 `has_avx512` cfg，
  1.88 构建自动走 POPCNT/标量（1.99 实测 AVX512 代码可编译；本机 CPU 无 AVX512，运行期由探测降级）。
- 读数：`cargo test -p trit-mmap -p trit-simd` = 4 + 6 条；全长度（0..=33 + 4096）与标量参考逐一对拍；
  强制 POPCNT 路径对拍；Hamming 对称性与长度错误；映射内容逐字节对拍；变异 6/6 抓住。
- 跨平台验证：`cargo check --target aarch64-unknown-linux-gnu -p trit-simd` 通过（NEON 分支编译）；
  MSRV 1.88 `check --all-targets` 通过。

### Changed（docs：N1 批次规则集 v2 全量复扫读数入册）

- `docs/CALIBRATION.md` 产线读数表追加 2026-11-12 行：53 样本规则集 v2 全量复扫——636 判定（false 537 / unknown 84 / true 15，良性无新误报）；`fn.injection_ordered`（CFG 地址序注入三件套）sim_lvl4 True、良性 47 条全 false/unknown（PE32 象限 xref 不完整如实 unknown）；ARM64 `stack_strings` 解码链 FPR 0/12——四象限词汇表统一，L6 逃逸形态平台盲区清零。

### Added（trit-re：YARA `pe.*` 模块标量子集——差分对拍三战果）

- `sigscan/peprops.rs`：官方语义标量属性从 PE 头求值（machine / number_of_sections / timestamp /
  characteristics / entry_point / overlay.offset·size / is_dll() / is_32bit()）；子集外路径
  （数组式 `pe.sections[0]…`、`pe.rich_signature.*`、`math.*`）维持记名弃权，绝不猜。
- 解析器补数组式下标吞（`pe.sections[0].characteristics` 整体 Opaque，不再整条 Unsupported）；
  CLI `sigscan` 传 PE 上下文（`scan_with_context`），非 PE / 解析失败如实弃权。
- **官方对拍（yara-python 4.5.4，N1 两象限 24 真样本 × 93 规则）终态 MATCH 24 / DIFF 0**，
  三个真发现：①`pe.is_dll`/`pe.is_32bit` 都是**函数**（裸属性官方报 wrong usage）；②
  `pe.entry_point` = 入口点**文件偏移**而非文档写的 RVA（第六号语义分歧，双候选探针锁定）；
  ③`pe.overlay.*` 官方含 Authenticode 证书——与本仓 packed 判定的证书排除纪律语义分歧如实
  裁定：兼容层跟官方（文件长度直算），packed 层保持自有语义，两层分歧记录在案。
- 判据：`cargo test -p trit-re` = 178 全绿（+4 pe.* 用例，tiny_pe 合成最小 PE32+）。

### Added（`trit-num`：数值原语——补偿求和 / Welford / 最小二乘 / 插补）

- 新 crate `crates/trit-num`（ops 层）：`sum_neumaier`（补偿求和）、`Welford`（流式均值/方差，可合并）、
  `ols_f64` / `ols_f32`（正规方程 + Cholesky；**截距不参与正则化**；奇异 ⇒ 结构化错误）、
  `median` / `mad`、`impute_mean` / `impute_median` / `impute_linear`。
- 判据：`cargo test -p trit-num` = 16 单测 + 2 集成；精确直线恢复 <1e-12、岭回归解共线、
  奇异/维度/非有限输入全部结构化报错；f64 vs f32 同题（固定种子 128×3）系数相对偏差 <1e-4，
  且 f64 对真值的误差小于 f32；Neumaier 在 `1e16+1−1e16` 上得 1（朴素累加得 0，作为对照断言）。
- 变异门 7/7 抓住（过程中修掉两个“测试自身不严”的坑：锚点是更长标识符的前缀、共线夹具其实可逆）。
### Added（`trit-gamescan`：游戏环境扫描 / 故障注入 / 恢复 Phase 0）

- 新 crate `crates/trit-gamescan`（实验层，`publish = false`）：只依赖 `trit-core`，不依赖引擎或 MCP SDK；引擎/协议依赖留给 adapter crate。
- 三值判定直接复用 `trit_core::Ternary`（Kleene）：`True` 通过、`False` 失败、`Unknown` 证据不足；聚合用 `&`，不把 `Unknown` 当 `Pass`。
- 规范化 `WorldSnapshot`（实体/资源/collider + 稳定哈希）：结构规则覆盖重复 ID、悬空 parent、层级环、非有限 Transform、零 scale、非归一化 quaternion、重复资源键。
- `PenetrationOracle`：sphere/capsule/box 两两 collider 穿透检测（OBB 15 轴 SAT、capsule-box slab + 三元搜索最近点）；trigger/层过滤；非均匀缩放 sphere/capsule 返回 `Unknown`。
- 受控污染事务：checkpoint → 注入 → 扫描 → 默认回滚 → 验证；checkpoint 失败降级 pristine，再失败 quarantine；apply 中途失败也回滚；恢复本身有 restore/verify/apply 三类混沌测试。
- 读数（可复算）：`cargo test -p trit-gamescan` = 2 单测 + 9 penetration 集成 + 15 Phase 0 集成（共 26 条）；`cargo clippy -p trit-gamescan --all-targets -- -D warnings` 通过；单文件均在 800 行预算内。
- 门禁登记：`scripts/test_surface_baseline.json` 登记 `crate/trit-gamescan: 26`；`scripts/mutants/trit-gamescan.json` 8 条变异，本地 `mutation_check.py --pkg trit-gamescan` 8/8 抓住。
- 说明文档：`docs/GAME-SCAN.md`；OpenAI FUSF 论文只作为“观测/规则分离、无根等变、Borel 因子≠finitary 局部算法”的设计参考，不声称其证明本 crate。

### Added（`trit-ir`：DAG IR + pass 框架 + 双 oracle 等价验证）

- 新 crate `crates/trit-ir`（algo 层）：有序 arena **DAG IR**（子节点下标小于父节点，求值一趟线性扫描；
  `to_expr` 可展开回树）；`eval` 语义与 `trit-eval` 逐点一致（含 `Xor = strong_add`）。
- pass 框架：`ConstantFold`（常量子树折叠，折叠后剪掉不可达节点）、`Simplify`（复用 `trit-eval` 的代数感知化简器）、
  `Cse`（结构哈希合并重复子表达式，DAG 共享）；`Pipeline::run_verified` 在每一步后用
  **`trit-sat` 符号判定 + `trit-bdd`** 双 oracle 证明「新 IR ≡ 旧 IR」，判不等价或 oracle 算不出来都直接判红。
- 读数：`cargo test -p trit-ir` = 12 单测 + 4 集成；批量表达式 × 三语义在全部赋值上逐点一致；
  默认管道对 `(a&b)|(a&b)` 节点 7 → 4（CSE 合回）；变异 8/8 抓住。
- CI 韧性：`Install iverilog (Linux)` 先快试默认源，失败切 `azure.archive.ubuntu.com` 兜底并重试 3 次（应对 GitHub runner 的 `security.ubuntu.com` DNS 成片失败）；全部失败仍判红（不许静默跳过）。
- 口径记录：`Simplify` 会把 DAG 展开成树，因此必须排在 `Cse` 之前；重跑管道时最终 IR 收敛但中间计数会波动
  （测试按“收敛点”判定，不按“第二遍零改写”）。

### Added（底层代数补齐：`trit-mv` + `trit-belnap` 双格）

- 新 crate `crates/trit-mv`（base 层）：有限 Łukasiewicz 链 `Ł_{n+1}`，取值 `0..=n` 整数精确；
  4 种 t-norm（Minimum / Łukasiewicz / Drastic / 幂零最小）+ 对偶 t-conorm + residuum
  （Drastic 非左连续，返回结构化 `NoResiduum`）。**Product 明确不收**：离散化后不满足结合律。
- 判据：链上公理穷举（交换/结合/单位/单调，`levels=1..=5` × 4 族）、伴随律（左连续三种，`levels=1..=5`）、
  `levels=2` 与 `trit-core` Kleene 弱运算逐点对拍（9 组）、Ł3 已知表（`U⊗U=F`、`U→U=T`）；变异 7/7。
- `trit-belnap` 补齐双格面：共识 `⊗`、轻信 `⊕`、共轭 `¬ₖ`、真序/知识序比较、
  `merge_truth` / `merge_knowledge`（多源合并，空集 ⇒ N）。
- 过程中更正一个真实误解：**知识序的 De Morgan 不成立**（Belnap 否定只对真序是 De Morgan 否定），
  需要 conflation `¬ₖ`；已写进测试与文档，并给 conflation 钉死真值表（防“换一种反自同构也满足律”的等价变异）。
- 读数：`cargo test -p trit-mv -p trit-belnap` = trit-mv 7 单测 + 2 集成 + trit-belnap 14 单测（共 23 条）；变异 16/16（mv 7 + belnap 9）；
  `docs/ROADMAP.md` §2 两行标记已建；`docs/DATA-CLEANING-PLAN.md` 的 D/G 前置已解除。

### Added（trit-clean C3：三支决策门 accept / reject / defer）

- `gate`：每行输出一个动作与结构化原因码（Clean / Violating / UnknownOnly / TableViolation /
  Completion / SampledCompletion）。两种策略：`Policy::Loss`（代价矩阵最小化期望损失，平局默认 defer，
  1e-12 容差）与 `Policy::Thresholds`（`p >= accept_at` 收、`p <= reject_at` 拒、其余转人工）。
- 证据口径：有填充集的行用 `completions_or_sample` 的一致比例（精确或抽样，原因码写明样本数）；
  无证据时按规则状态推导（干净 1.0 / 只 Unknown 0.5 / 有 False 0.0 / 表级 UNIQUE 冲突 0.5 转人工）。
- `scan_confidence`：对称置信阈值扫描，输出每个阈值下的 accept/reject/defer 计数与期望总代价（单调性有测试）。
- 判据：`cargo test -p trit-clean --locked` 共 55 条（40 单测 + 3 BDD 交叉 + 6 SQLite + 5 暴力 + 1 doctest）；
  变异门 16/16 抓住（新增 4 条：平局默认 accept / 接受阈值错位 / 有 False 按干净 / 扫描阈值错位）。

### Added（trit-clean C2b：BDD×DPLL 交叉校验 + 超限抽样 + UNIQUE 自动范围）

- `crosscheck`：同一份 CNF 用 `biodivine-lib-bdd` 独立计数，与 DPLL 对拍；不一致 ⇒ `CrosscheckMismatch`
  结构化错误（响亮失败）；BDD 节点超 200k 跳过校验并在报告里标 `None`（“没校验到”≠“通过”）。
- `completions_or_sample`：精确计数变量超 120 时按显式预算抽样（固定种子 SplitMix64 可复算），
  结果带 `Sampled` 标记与 Wilson 95% 区间；预算为 0 直接报错。绝不静默降级。
- `minimal_repairs_auto`：有域的列在所有行上的格子自动成为候选（`UNIQUE` 跨行冲突不用手工列举），
  仍受候选格上限约束。
- 判据：`cargo test -p trit-clean --locked` 共 45 条（30 单测 + 3 BDD 交叉 + 6 SQLite + 5 暴力 + 1 doctest）；
  变异门 12/12 抓住（新增 4 条：BDD 跳子句 / BDD 计数 +1 / 抽样取反 / 自动候选清空）。

### Added（trit-clean M0：三值约束检查 + 精确修复计数）

- 新 crate `crates/trit-clean`（algo 层）：规则 DSL（`NOT NULL` / `CHECK` / `DOMAIN` / `UNIQUE`）→ 三值求值
  （`bool3`，NULL 传播与 SQL 一致）→ 精确计数（复用 `trit-count` 的原始 CNF + DPLL）：完成比例、最小修复条数。
- 判据（可复算）：`cargo test -p trit-clean` 共 34 条（22 单测 + 6 SQLite 对拍 + 5 暴力对拍 + 1 doctest）；
  SQLite 对拍覆盖 6 个比较符 × 5 个取值、TEXT 二进制序、NOT NULL、CHECK 的 UNKNOWN 放行、UNIQUE 的 NULL 互不冲突；
  计数侧与暴力枚举逐例一致（含“无解”“两处改动”“三行唯一冲突”）。
- 边界写死并结构化报错：变量 > 120、候选格 > 10、“域太小无修复”、“编码不自洽”都是显式错误，不许静默降级。
- 变异门 8/8 抓住（`python scripts/mutation_check.py --pkg trit-clean`）。
- `rusqlite` 钉 `=0.39.0`（0.40 起用了 rustc 1.89 的 cfg_select!，未声明 MSRV；本仓 1.88 上已用 `cargo +1.88.0 check` 实测）；`Cargo.lock` 同步。
- 修 `scripts/layers.py` 在中文 Windows 控制台打印 `⇒` 的 UnicodeEncodeError（输出统一降级）。

### Added（数据清洗 × 三进制立项：九条方向 + 主线 trit-clean + 底层缺口清单）

- 新增 `docs/DATA-CLEANING-PLAN.md`：三进制在数据清洗的九条方向（三值约束检查、精确修复计数/清洁度分数、三支决策动作门、Belnap 四值多源合并、三值指纹去重、缺失插补、三值规则挖掘、数据契约编译器、文本清洗），主线选“A+B+C”（规则→三值求值→#SAT/BDD 计数→accept/reject/defer），差异化=确定性/可解释/可复算；
  底层缺口按必要性排序（WMC、CDCL/MaxSAT、trit-mv、trit-belnap 算子面、trit-ir、trit-num、mmap/SIMD 抽象、观测与语料），并给出验收口径；含论文参考（清洗综述 2025、CQA/repair、provenance semirings、AAAI'24 计数、3WD/TAO、Belnap 四值）。
- ROADMAP §2 增加 `trit-clean`（algo，**后期、不排期**）；docs/README 索引同步。
- PRIVACY-PLAN 增补“格式转换与批量转存（软件内置存储）”与对应里程碑 P2b。

### Added（隐私存储立项：后期任务，计划与硬边界先落纸）

- 新增 `docs/PRIVACY-PLAN.md`：照片/视频/文本的静态隐私目标（盘上随机噪声、元数据全加密、经自有挂载器正常打开）、四级威胁模型（T1 文件扫描 / T2 内核与屏幕采集 / T3 云端审核 / T4 SSD 痕迹）、五层技术路线（容器格式、可否认、WinFsp/FUSE 适配器、运行时保护、内容形态）与不可达边界；含论文与开源参考（DEFY/NDSS'15、可否认加密理论、VeraCrypt hidden OS 攻击、隐写分析综述、WinFsp、Recall）。
- ROADMAP §2 增加 `trit-vault`（ops 层，**后期、不排期**）；文档索引同步。
- 定位写死：保护自己的数据不被商业扫描/上传；不做内核驱动、不针对执法取证。

### Changed（CI：测试换 cargo-nextest + 编译加 sccache GHA 缓存）

- `check` job 的测试从 `cargo test --workspace` 换成 `cargo nextest run --workspace`（跨二进制并行调度）；
  doctest 单列一段 `cargo test --workspace --doc`（nextest 不跑 doctest，少这条就是测试面缩水）。
- 编译再叠一层 sccache（GHA 缓存后端，sccache 钉 v0.19.0、action 钉 SHA），与 `rust-cache` 互补：
  后者恢复 target 目录，前者在 target 缓存被淘汰 / 换 feature 组合时兜底。
- 读数：本机热态 2502 条测试 `cargo test` 63.7s → `nextest` 58.4s（24 核，执行 50.0s）；
  CI 首轮（sccache 冷缓存）Windows 727s → 700s、macOS 255s → 217s、Ubuntu 220s → 200s；
  稳态（同一提交重跑、sccache 命中）Windows job **727s → 493s（-32%）**：GPU 冒烟 372s → 219s、
  Test 240s → 167s；macOS 255s → 222s、Ubuntu 220s → 200s。复算见 `docs/BUILD-PERF.md` §8。

### Added（trit-wspace：f32 bias 保留（`biasf` 行））

- `Layer.bias_f32`（可选）：保存原始 f32 偏置；三值 `bias` 仍是行为判据，`with_bias_f32` 校验长度与有限值。
- WSP1 新增可选 `biasf` 行（`bias` 后、`row` 前）；`from_wsp` / `to_wsp` 往返保留；`from_f32`
  在 bias 全零时不写（训练产物不变）。
- safetensors 导入填 `bias_f32`；`export-safetensors --bias` 写回 `<name>.bias`（f32 优先，
  没有时退回三值符号）；目录导出按 manifest 的 `bias` 名字写回。
- 真实 MiniLM：**36** 个 WSP1 含 `biasf`；导出 `encoder.layer.0.attention.output.dense.bias`
  与原模型 **max_abs_err = 0.0**、shape `[384]` 保持。
- `WSP2` 遇到 `biasf` **明确报错**（不静默丢）；`--vector` / 目录导出仍按 manifest 恢复 1D。
- 测试 365 → 370（`safetensors_bias` 11 条，新增 5 条：WSP1 往返、零 bias 不写、`--bias`
  导出、目录导出、WSP2 拒绝）；变异 `trit-wspace` 323 → 327（+4，逐条验证）。
- 未证栏：任务合并（`merge`）不保留 f32 bias（以三值投票为准）；WSP2 不支持 f32 bias。

### Added（trit-wspace：1D 向量工件 + bias 端到端误差读数）

- `safetensors::read_weights`：2D → `(rows, cols)`，1D → `(1, cols)`；`import-safetensors`
  支持 1D 张量（报告 `vector: true`），生成 `1 × N` 单层工件。
- `export-safetensors --vector`：单层且 `rows == 1` 时写回 1D shape；`TensorOut` 增加 `vector`。
- 目录导入：1D 张量不再跳过（生成 `1 × N` 层，manifest 记 `vector`）；`export-safetensors-dir`
  按 manifest 恢复 1D shape。真实 MiniLM：导入 **103** 张量（63×1D + 40×2D）、跳过 1（`I64`）、
  **1.009s**、目录 **45MB**；导出 103 张量、**90.9MB**、**1.195s**，1D/2D shape 保持。
- 新增 `examples/bias_error.rs`：f32 权重+bias 作参照，比较三值权重 + `{0, sign(b)}` bias 的 MSE。
  合成张量（bias_scale 0.05/0.5/2.0）：`sign/zero = 0.975 / 0.759 / 0.929`；真实 MiniLM
  `attention.output.dense` 层：**0.9585**（mean|bias| **0.063**）⇒ 符号化 bias 是净收益，但幅度仍丢。
- 测试 364 → 365（`tests/safetensors.rs` 26 条，新增 vector 往返）；变异 `trit-wspace`
  320 → 323（+3，逐条验证）。
- 未证栏：bias 幅度仍只保留符号；vector 工件是 `1 × N` 层，语义上不是原算子（只是参数容器）；
  没有真实 transformer 的端到端精度。

### Added（trit-wspace：1D bias 接进 Layer）

- `Weights::to_layer_with_bias`：bias 逐元素取符号（正/负/零 → `+1/-1/0`），长度必须等于行数；
  `read_vector` 读 1D F32/F16/BF16 张量。
- CLI `import-safetensors --tensor <name> --bias <name>`（`--bias` 只支持单个张量）；
  `import-safetensors-dir` 自动把 `<stem>.bias` 配到 `<stem>.weight`，长度不符或不可读则不配对
  （manifest 的 `bias` 记 `null`）。
- 真实 MiniLM 整模型：40 个 2D 张量中 **37** 个配上 `.bias`（3 个 embedding 无 bias），
  导入 **1.011s**。
- 测试 359 → 364（新增 5 条：符号/长度校验、CLI `--bias`、多张量拒绝、目录配对、长度不符不配对）。
- 变异 `trit-wspace` 318 → 320（+2；「bias 长度不校验」与 `Layer::with_scales` 的长度校验等价，
  已验证并删除公示）。
- 未证栏：bias 只保留符号，f32 幅度丢失；LayerNorm 的 1D `weight/bias` 仍跳过（没有 2D 主张量可配）。

### Added（trit-wspace：WSP2 2-bit 压缩容器）

- `trit-wspace::wsp2`：`to_wsp2` / `from_wsp2`，把每个 trit 压到 2 bit（`-1/0/+1 → 0/1/2`，
  3 判非法），bias 同样打包，scale 保持 f32，末尾带 FNV-1a 校验和；magic/版本/层数/截断/
  校验和/非法 2-bit 全部报错。WSP2 是**缓存/传输格式**，解包后回到 WSP1 规范文本。
- CLI：`pack-artifact <artifact|-> --out <bin>`、`unpack-artifact <bin> --out <path>`。
- 体积（小网络 2 层 2×3）：WSP1 128 B → WSP2 **48 B**（header/scales 占比高）；
  真实 30522×384 张量：WSP1 **23 MB** → WSP2 **3.0 MB**（7.6×），pack 0.828s、unpack 0.252s，
  解包后与原始 WSP1 **逐字节一致**。
- 测试 351 → 359（新增 `tests/wsp2.rs` 8 条：往返、体积、坏 magic/版本/截断/校验和/
  非法 2-bit/零层、CLI 往返与坏文件）。
- 变异 `trit-wspace` 314 → 318（+4，逐条验证）。
- 未证栏：不是规范形式（不能替代 WSP1 的 diff/审计）；没有 zstd/RLE 二级压缩。

### Added（trit-wspace：WSP1 按行分片/合并）

- `trit-wspace::artifact_shard`：`split(net, shard_rows)` 把单层网络按行切成多个**合法 WSP1**
  （每块可单独 `read`/`patch`/校验）+ `manifest.json`（总行数/cols/块顺序与行范围）；
  `join(manifest, texts)` 校验块顺序、cols、总行数与块形状后合并。
- CLI：`split-artifact <artifact|-> --rows N --out <dir>`、`join-artifact <dir> --out <path>`。
- 目录导入兼容真实模型：`import-safetensors-dir` 跳过 1D/4D 与非浮点张量，报告 `skipped`
  （含原因），`manifest.json` 同步记录；没有可导入张量时才报错。
- 真实整模型读数（`all-MiniLM-L6-v2/model.safetensors`）：导入 **40** 个 2D 浮点张量、
  跳过 **64** 个（63 个 1D + 1 个 `I64`），**0.99s**、目录 **45MB**。
- 测试 342 → 351（`tests/artifact_shard.rs` 8 条 + 目录跳过 1 条）。
- 变异 `trit-wspace` 311 → 314（+3；「合并不校验总行数」经验证与 `Layer` 形状校验等价，已删除并公示）。
- 未证栏：只支持单层网络；只做拆分，没有压缩。

### Fixed（trit-wspace：真实 safetensors 的 1D/4D 与非浮点 dtype 兼容）

- `list-safetensors` 现在列出任意维度张量，`dtype` 原样保留（`I64` / `BOOL` 不再让整个文件失败）；
  `read_tensor` 仍只收 2D 浮点（F32/F16/BF16），非 2D / 非浮点给出明确错误。
- 真实往返（`all-MiniLM-L6-v2/model.safetensors` 的 `embeddings.word_embeddings.weight`，
  30522×384 F32）：导入 **0.485s → WSP1 23MB**；导出 **0.573s → 45MB f32**；再导入 **0.463s**——
  trits 逐位一致，`scale` 按 absmean 重算（最大相对差 **44%**，三值前向行为不变）。
- 测试 342（`tests/safetensors.rs` 19 条；新增覆盖 1D/4D list 与 I64 拒绝）；变异 `trit-wspace`
  309 → **311**（+2，逐条验证）。

### Added（trit-wspace：safetensors 外部权重读写）

- `trit-wspace::safetensors`：`list` / `read_tensor` / `write_tensor`，只处理 2D 张量
  （`F32` / `F16` / `BF16`）。读取只 seek 目标张量、不把整个权重文件读进内存；
  header 长度、`data_offsets` 越界、形状×字节数不符、非 2D、未知 dtype、非有限值全部报
  结构化错误（`Error::External`）。
- CLI：`list-safetensors <file>`、`import-safetensors <file> --tensor <name>[,<name>...] [--out <path>]`、
  `export-safetensors <artifact|-> --out <path> [--tensor <name>[,<name>...]]`。`--tensor` 给多个
  名字时按顺序组装成多层 Net（相邻 `rows == cols` 由 `Net::new` 校验），导入走 absmean 三值化
  （`Layer::from_f32`），导出按行 `trit × scale` 反量化成 f32 并写多张量文件。
- 目录形态：`import-safetensors-dir <file> --out <dir>` 把每个 2D 张量写成独立单层 WSP1
  （`0000-<name>.wsp` 等）并生成 `manifest.json`；`export-safetensors-dir <dir> --out <file>`
  按 manifest 合并回一个多张量 safetensors，缺文件/重复名/非单层都报错。
- 测试 323 → 342（新增 `tests/safetensors.rs` 19 条：F32/F16 次正规/BF16 解码、三值化
  与 `from_f32` 一致、写读往返、越界/字节数/非 2D/非有限值坏输入、CLI 端到端）。
- 变异 `trit-wspace` 300 → 309（新增 5 条单张量 + 2 条多张量 + 2 条目录目标，逐条 `--only` 验证）。
- 未证栏：只做单张量读写；整模型多张量分片/压缩（L0）与 GPU（L7）仍未做。

### Changed（CI：非 Rust 改动不再跑 cargo 矩阵 —— 脚本类 PR 的 Windows job 12min → 约 1min）

- `.github/workflows/ci.yml` 的改动集检测从「纯文档」扩为「**不含 Rust 面**」：`scripts/`、`.github/`、
  `sweeps/`、`tests/`（仅夹具）、`other-languages/`、`benchmarks/`、`t3/` 全部命中时，跳过
  fmt / clippy / test 及其 png、gpu 两个 feature 变体；门族 job（module budget / mutation /
  test surface / hazard / secret 等）不在该 job 内，照常全跑。
- 依据（可复算）：PR #238（只改脚本 + 变异登记表）的 Windows job 12m07s，拆到 step 是
  Test 240s、GPU 冒烟编译 372s、Clippy 41s、rust-cache 恢复 19s——约 10 分钟花在没变的 Rust 代码上；
  同一提交 ubuntu 3m40s、macOS 4m15s。
- 安全性依据：主 workspace 只有 `crates/*`；`other-languages/`、`benchmarks/` 不是成员；
  `t3/` 是独立 workspace（`t3.yml` 自跑）；Rust 测试不读取 `scripts/` 下文件
  （`trit-orch` 的对拍测试读的是仓内 JSON 夹具）。
- 新增 `docs/BUILD-PERF.md`：本机与 CI 的构建性能实测（冷检查 10.9s / 边际检查 3.1s / sccache
  同路径 -29% 且跨 target 目录 0 命中）、未采纳项与原因（debug=0 实测无差异、nightly flags /
  cranelift 需 nightly、mold 已由默认 rust-lld 覆盖、nextest 列为下一步）。
- 新增 `docs/README.md`：文档索引（定位 / 规划 / 结果 / 工程四层）。

### Changed（trit-count：残基子句表扁平化 —— 每节点分配不再随子句数增长，40 对 1.92×）

- `crates/trit-count/src/dpll.rs` 引入内部 `Table`（一段 `lits` + 一张 `starts`，第 0 段永远是占位空段），
  `residue` / `renumber` / `decompose` / `choose_var` / `cache_key` / `insert_unit` 全部改用它：
  每节点**不再为每条子句分配一个 `Vec`**，分解只传段下标而不是克隆子句。公开面 `count_cnf` / `CountStats` 不变。
- 行为逐位不变（判据不是"看起来一样"）：匹配族八档的**节点 / 分支 / 组件 / 缓存命中-查找四列全部与改前相同**
  （8 对 203/45/56/90-135 … 40 对 1163/237/344/570-807）；`cargo test -p trit-count` 全绿，
  含 432 条随机 CNF 的穷举对拍与 CLI 对拍。
- 分配读数（同一把尺 `examples/matching_alloc_probe.rs`，`allocs/节点`）：
  **164.1 → 37.3（8 对）**、**925.5 → 41.3（40 对）**；关键是曲线由随规模线性上升（164→925，5.6×）变平（37.3→41.3，1.1×）。
- 耗时读数（交错 4 轮，同一台机器同一个 release 构建来回切）：µs/节点
  8 对 **9.9 → 6.6（1.51×，中位数口径，下同）**、20 对 **23.4 → 13.6（1.73×）**、40 对 **48.1 → 25.1（1.92×）**；
  总耗时 40 对 **55.6 → 30.1 ms**。八档上升线从 4.9× 压到 3.8× ⇒ 分配这一项已经基本吃掉，
  剩下的随规模增长来自子问题本身（与前面"分解主导搜索"的消融结论一致，不冲突）。
- **过程里出错并修好的地方照实写**：扁平化第一版把 `Table::sort` 重建段表时少写一个占位 0，
  于是第一条真实子句被当成占位丢掉，症状是计数**偏大**——`cnf_fuzz` 的 432 条里 **88 条**与穷举不一致。
  修法之外补了四条不变量测试（`dpll::tests`：占位段为空、段起点单调、末位哨兵=文字总数、表有序，
  以及 `insert_unit`/`remove_unit` 逐位还原 + 落点邻居），并用"少写那个 0"的变异反证：
  变异后 2 条测试立刻红（`residue：第 0 段必须是占位空段，实际是 [1, -2]`），还原后 4 条全绿 ⇒ 这不是装饰性测试。
- 复算尺：`cargo test -p trit-count --locked`；
  `cargo run --release -p trit-count --example matching_family`；`cargo run --release -p trit-count --example matching_alloc_probe`。
### Measured（DPLL 分配口径探针：µs/节点上升线归因到分配，靶子从 watched literals 换成残基子句表扁平化）

- 新 example `crates/trit-count/examples/matching_alloc_probe.rs`：在这个 example 里装一个记数的 `#[global_allocator]`
  （只累加 `alloc` 次数与 `layout.size()` 字节；计数自身有开销，所以**不看壁钟**、只读次数与字节），
  构造与求解逐字复用 `matching_family`（同一族、同一 `cnf::Encoder`、同一 `dpll::count_cnf`），节点数取 `CountStats`。
- 自标定：同一次运行里量 **64 B 的一次 alloc+free = 35.4 ns**（含两次原子计数的开销 ⇒ 这是分配单价的**上界**口径）。
- 读数（release；节点数与 `matching_family` 逐位一致：203 / 323 / 443 / 563 / 683 / 803 / 923 / 1163）：

  | 对数 | 子句 | allocs/节点 | bytes/节点 | 分配折算 µs/节点 | 实测 µs/节点（5 次中位数） |
  |---|---|---|---|---|---|
  | 8 | 320 | 164.1 | 17,857 | 5.8 | 10.8 |
  | 20 | 824 | 449.0 | 58,866 | 15.9 | 25.7 |
  | 40 | 1664 | 925.5 | 128,148 | 32.7 | 52.8 |

- 结论（把上一轮定的靶子改了，不是加一条待办）：allocs/节点 从 164.1 涨到 925.5（**5.6×**）与 µs/节点从 10.8 涨到 52.8
  （**5.0×**）同步线性上升；用 35.4 ns 的上界单价折算，分配解释 **≤64%** 的上升（(32.7−5.8)/(52.8−10.8) = 0.64）。
  这跟 `dpll.rs` 头部那句"瓶颈是每节点 2(k+1) 次小分配"是同一件事的后半段：CSR 出现表已经扁平化，
  **残基子句表却还是每条子句一个 `Vec`**（`residue()` 返回 `Vec<Vec<i32>>`）。
  ⇒ 下一刀 = 把残基表也扁平化 / 跨节点复用缓冲；**watched literals 不是这一刀**（监视器省的是扫描次数，不是分配次数）。
  ROADMAP §4 那句"watched literals（µs/节点 10.7→47.9）"已按本轮读数改写，旧靶子用删除线留在原处。
- 复算尺：`cargo run --release -p trit-count --example matching_alloc_probe`、
  `cargo run --release -p trit-count --example matching_family`（两条都要在机器空转时跑，µs/节点那列取 5 次中位数）。
### Added（trit-wspace：真实 trit-train 产物接入）

- 新增 `examples/trit_train_tasks.rs`：用 `trit-train::layer::TernaryLinear` 训练 → 导出 WSP1 →
  读回 → 任务合并/调权（玩具数据：base 1.0、equal/tuned 0.5，证明产物路径可用）。
- 扩展 `trit_train_tasks`：`--data` 接 CIFAR 夹具、`--hidden N` 两层 `TernaryLinear`、
  `--lambdas` 输出 λ 扫描读数。CIFAR 小规模（32×32 彩色、per-class 50、1 epoch、
  hidden 8、2 seeds）：base **10.5% ± 0.14%**、equal/tuned **9.3% ± 3.25%**、λ 扫描 7.2–9.3%。
- `trit-train::layer::TernaryLinear::train_step_with_grad`：输出梯度更新 + 返回输入梯度；
  `trit_train_tasks` 的两层训练改为**端到端反向**（tanh 激活），不再贪心逐层。
- `trit_train_tasks` 增加 `--dare-rate` / `--dare-per-task` / `--by-block` / `--tune-with-dare` /
  `--dare-seed`；CIFAR 读数：5 seeds/per-class 200（hidden 16、2 epochs）base
  **10.2% ± 3.6%**、equal/tuned **9.2% ± 4.1%**；块级 DARE（rate 0.5、block 16、
  tune-with-dare、2 seeds）base **11.25% ± 2.19%**、equal/tuned **12.45% ± 0.49%**。
- `trit_train_tasks` 支持 `--hidden 8,16`（任意层）与 `--activation tanh|relu`（端到端反向）；
  新增 `scripts/trit_train_tasks_smoke.py`（toy 数据 → WSP1 产物 + JSON 字段校验）。
- 读数：5 seeds / per-class 500 + 块级 DARE（hidden 8,16、tanh、2 epochs）base
  **11.66% ± 3.93%**、equal/tuned **10.72% ± 2.88%**；更深栈 + relu（hidden 8,16、1 epoch）
  base **10.65% ± 0.49%**、equal/tuned **10.1% ± 0.28%**。
- 测试 309 → 319（`trit-train` +2；`cargo test -p trit-wspace -p trit-train`）。
- `trit-train` 作为 `trit-wspace` 的 dev-dependency（同层 L3）；新增
  `tests/trit_train_artifacts.rs`（WSP1 往返 + 零任务合并）。
- 测试 308 → 309（含 1 doctest）。
- `trit_train_tasks` 新增 `--init modulo|xorshift`（`xorshift` 是 SplitMix64 逐层独立流，
  由 seed 决定、可复算；`modulo` 保留历史周期 11 口径）与报告字段 `data.init`；
  `to_net` 改用 `Layer::with_scales`，把训练出的 per-row scale 写进 WSP1（此前恒写 1.0；
  三值前向读数不变，但 `readout`/合并不再丢 scale）。smoke 增加初始化差异与 scale 行断言。
- 读数（32×32 彩色、per-class 1000、test 1000、hidden 8,16、tanh、5 seeds）：
  `modulo` / 2 epochs base **13.50% ± 0.66%**、equal/tuned 9.69% ± 3.39%；
  `xorshift` / 2 epochs base **13.31% ± 1.37%**、equal/tuned 11.49% ± 1.86%；
  `xorshift` / 10 epochs base **13.43% ± 1.04%**、equal/tuned 13.95% ± 0.79%。
  3 层 `8,16,16` / 10 epochs / 1 seed：base 11.16%、equal/tuned 15.96%（单 seed，不作结论）。
- `trit-train::layer::Adam`：按参数对应的 Adam 状态（beta1 0.9 / beta2 0.999 / eps 1e-8、
  偏置校正、`step()`）；`TernaryLinear::train_step_with_grad_adam(input, output_grad, latent_opt,
  scale_opt)` 用 Adam 更新 latent/scale 并返回输入梯度，三值量化与 STE 口径与
  `train_step_with_grad` 相同。
- `trit_train_tasks` 训练改用每层 Adam（latent lr 0.02 / scale lr 0.002），每个 epoch 用 seed
  派生的顺序打乱样本；隐藏层初始 scale 从固定 0.5 改为 `1/sqrt(cols)`（对齐 `cifar_tasks` 口径）。
  报告新增 `data.optimizer = "adam"` / `data.lr`；`--lr` 可改 latent 步长（scale 固定 `lr × 0.1`）。
- 读数（32×32 彩色、per-class 1000、test 1000、hidden 64、tanh、10 epochs、5 seeds）：
  base **15.69% ± 1.21%**、equal/tuned **12.96% ± 2.40%**。同配置 1 seed 对照：旧 SGD
  12.91%、只修 scale/shuffle 8.14%、Adam 15.04%——瓶颈是优化器，不是 hidden。
  20 epochs / 2 seeds（同配置）：base **15.71% ± 0.22%**、equal/tuned 14.52% ± 2.21%；
  epochs 10→20 没有额外收益，说明收敛不是靠训练轮数。
- 测试 319 → 323（`trit-train` 10 → 14）；变异 `trit-train` **9/9 抓住**（新增 5 条 Adam 变异）。

### Experiments（trit-wspace：32×32 彩色 + f32 基线）

- 夹具：`cifar32.npz` 导出 `train_x32.bin`（1024 维灰度）/`train_x32c.bin`（3072 维彩色）/
  `test_x32*.bin`；example 的 `--size 32` 直接可用（无需改代码）。
- 10 类读数（32×32 彩色、hidden 64、per-class 500、5 epochs、3 seeds、2k test）：
  三值 base **18.10% ± 0.72%**、equal 19.10% ± 2.23%、exact 18.73% ± 2.48%、
  hamming 18.98% ± 2.17%、argmax **19.42% ± 1.69%**、readout 18.10% ± 0.72%；
  f32 base **27.35% ± 0.97%**。
- 二分类（cat/dog、500/类、10 epochs、3 seeds、400 test）：三值 base 43.75% ± 1.50%、
  argmax/readout **46.75% ± 1.30%**、f32 base **56.0% ± 1.5%**。
- hidden 128 对照（32×32 彩色、per-class 500、3 seeds、10 epochs）：10 类三值 base
  **18.20% ± 0.98%**、argmax 18.63% ± 0.84%、f32 **29.83% ± 0.95%**；二分类三值 base
  **45.17% ± 3.64%**、argmax 45.92% ± 2.36%、f32 **55.33% ± 1.70%**。与 hidden 64 相比：
  三值 10 类基本持平（18.10% → 18.20%），f32 升 2.5 点；二分类三值升 1.4 点但 std 增大。
  容量不是三值瓶颈的主因，分辨率/三值编码仍是限制。
- 5 seeds / per-class 1000 复核（32×32 彩色、hidden 128、10 epochs）：10 类三值 base
  **18.86% ± 0.47%**、equal 14.70% ± 0.86%、argmax **19.09% ± 0.79%**、f32 **30.31% ± 1.03%**；
  std 从 0.98 压到 0.47，合并掉点更明显（equal/exact/hamming 14.7–15.2%）。
- 二分类 5 seeds / per-class 1000 复核（同配置）：三值 base **46.40% ± 1.04%**、equal
  43.35% ± 2.10%、exact/hamming **46.75% ± 0.97%**、argmax/readout **46.80% ± 1.11%**、
  f32 **55.15% ± 1.83%**。
- 二分类 hidden 32/64/128/256 容量曲线（5 seeds、per-class 1000、10 epochs）：
  · h32：三值 base **45.05% ± 2.22%**、argmax **48.95% ± 2.30%**、f32 **56.00% ± 2.26%**
  · h64：45.55% ± 3.21%、argmax 47.55% ± 1.35%、f32 55.10% ± 1.92%
  · h128：46.40% ± 1.04%、argmax 46.80% ± 1.11%、f32 55.15% ± 1.83%
  · h256：47.75% ± 3.80%、argmax 48.20% ± 4.11%、f32 53.55% ± 1.87%
  容量 32→256 三值 base +2.7 点但 std 增大到 3.8；f32 反而 −2.45；argmax 在 h32 最高。
  没有稳定单调容量收益，瓶颈不在容量。
- 限制：32×32 与 16×16 的训练规模不同（hidden 64 vs 128、per-class 500 vs 1000），
  不能把差异归因于分辨率。
### Added（`trit-build`：补齐 M2/M3 的六项遗留，2026-11-08）

- **TRB2 v3：变量名进 blob**。固定头后加 `names_hash u64` + `nvars × (len u8 | UTF-8)`；
  `--decode` 重建的 `truth.csv` 表头与原表逐字节一致。Rust、C 运行时（`trit_runtime.c`）
  与 red-team 独立解析器同步支持 v2/v3；v2 仍可解（列名回退 `v0..vN`）。
  体积：3 变量 31 B（v2 17 B；TRB1 35 B）、12 变量 **106,346 B**（v2 106,300 B；TRB1 132,883 B，−19.97%）。
- **Ł3/B3 双导轨 Verilog 导出**。K3 保留手写少门公式；Ł3/B3 从该语义 3×3 真值表合成
  两轨 DNF（`--emit-verilog --algebra lukasiewicz|bochvar`）。验证有三路：测试内位级解释器、
  `trit-circuit::parse_verilog` 回读 + `propagate`、以及 iverilog 真仿真。
- **HDL 真仿真**：`--verify-hdl` 生成数组循环的 `design_tb.v` + `expected.mem`，调用
  iverilog 14/vvp 逐行比对；`(1,1)` 非法导轨也算失败。故意改坏的 `design.v` 会触发
  `MISMATCH` 退出非 0；0 变量常量表达式也覆盖。
- **GPU 导出**：`--emit-gpu` 产出 `truth.wgsl`（WGSL 查表内核）、`truth.gpu.bin`
  （`TGPU` 头 + 2 bit/trit 的 pos/neg 位平面）与 `truth_gpu.json`。`--features gpu` 的
  wgpu 单测在 RTX 4060 Ti 上对 K3/Ł3/B3 逐 code 对拍，越界 code 输出 0。
- **e-graph 饱和求解 + 代价模型**：重写到不动点（无新合并即停），`--egraph-rounds` /
  `--egraph-node-limit` 兜底；`build.json` 的 `verified.egraph` 记录
  `rounds/eNodes/saturated/cost/nodes`。提取支持 `--cost nodes|gates`；
  测试构造同一 e-class 验证 nodes 选 `a≡b`、gates 选 `(a∧b)∧c`。
- **位并行多线程**：按 64 行对齐切块，`--threads 0` 自动（24 逻辑核）。
  12 变量 531,441 行：标量 297 ms → 单线程位并行 23.7 ms → **3.74 ms（6.3×）**；
  1/2/3/4/8/auto 线程逐 trit 相同，`truth.csv`/`truth.tritbin`/`lookup.c` 与线程数无关。
- CLI 新增 `--verify-hdl`、`--emit-gpu`、`--threads`、`--cost`、`--egraph-rounds`、
  `--egraph-node-limit`；缓存键覆盖所有会改变产物的选项（线程数除外）。
- 测试：新增 TRB2 v3 名字段（含篡改/UTF-8/不安全字符）、v2 兼容、三语义双导轨回读、
  iverilog 正反例、GPU 布局与真机对拍、e-graph 饱和/触顶/代价模型、线程一致性等用例。
  `cargo test -p trit-build -p trit-redteam` 全绿；
  `cargo clippy -p trit-build -p trit-redteam --all-targets -D warnings` 干净
  （`trit-build --features gpu` 另跑一条）。

### Added（trit-wspace：任务向量缩放 + 块级 DARE + 分类读数）

- `scale_task`：三值任务算术——`λ>0` 原样、`λ=0` 丢弃、`λ<0` 取反 trit/偏置（scale 差分丢弃）。
  CLI `task-scale <base> <tuned> --lambda L`，MCP `wsp_task_scale`（工具数 19 → 20）。
- `dare_drop_blocks`：同一行列按 `col/block` 整块保留/丢弃；`block=1` 退化为坐标级，
  `block=0` 判 `InvalidBlock`。CLI `dare-drop ... --block N`，MCP `wsp_dare_drop.block`。
- `wire::classification_value`：per-class 精度 + 混淆矩阵（一维输出按 2 类）；
  `verify` 与 `task-merge` 的 `verify` 块输出 `classification` / `before_classification` /
  `after_classification`。
- `dare_drop_layers`：整层（所有行、所有 trit 与偏置）一起保留/丢弃；CLI `--by-layer`，
  MCP `wsp_dare_drop.by_layer`（与 `by_row` / `block` 互斥）。
- `task-scale --lambdas L,L...` / `wsp_task_scale.lambdas`：批量 λ 扫描；配 `--oracle` 时
  每个 λ 返回 `verify`，批量结果在 `results`（不含 `artifact`）。
- `task-scale --layer-lambdas L0,L1...` / `wsp_task_scale.layer_lambdas`：按层给系数（每层
  一个；0 丢弃该层、<0 取反该层），与 `lambda` / `lambdas` 互斥；长度必须等于层数。
- `task-scale --row-lambdas L...` / `--block-lambdas L... --block-size N`（MCP `row_lambdas` /
  `block_lambdas` / `block_size`）：按行/按列块缩放；长度分别等于总行数/总块数，与全局/按层
  λ 互斥。
- `combine_tasks` / `task-combine <base> --tasks a,b,... --lambdas L,L...` /
  `wsp_task_combine`：多任务加/减（λ<0 取反、0 丢弃，合并权重取 |λ|）；工具数 20 → 21。
- `task-scale --row-lambdas-file` / `--block-lambdas-file`（MCP `row_lambdas_map` /
  `block_lambdas_map`）：稀疏 `(layer,row)` / `(layer,row,block)` 键值对 λ，未给出的行/块默认 1。
- `task-scale --row-lambdas-patterns` / `--block-lambdas-patterns`（MCP `row_lambdas_patterns` /
  `block_lambdas_patterns`）：通配/区间/集合模式（`*`、`a-b`、`a|b`）；精确段 > 集合/区间 >
  通配，未匹配默认 1。
- 测试 258 → 308 + 1 doctest（新增 `tests/task_scale.rs` 23、`tests/task_scale_patterns.rs` 9、
  `tests/classification.rs` 4、`tests/dare.rs` +5、`tests/dare_layer.rs` 5、
  `tests/task_combine.rs` 4）；变异 245 → 300（新增 55 条目标，子集 6/6、4/4、5/5、5/5、
  36/36、5/5 caught）。

### Added（trit-wspace：合并报告 + 调权网格 + DARE 评估目标）

- `merge_tasks_weighted_report` 返回 `(Net, MergeReport)`：任务数、被零权重忽略的任务数、
  有票坐标数、平票坐标数、实际 trit/偏置编辑数、写出的 scale 行数。`merge_tasks_weighted`
  保持返回 `Net`。CLI/MCP 在非 DARE 路径输出 `merge_report`（DARE 路径为 `null`）。
- `DEFAULT_TUNE_GRID` + `TuneMetric` / `TuneMerge` + `tune_task_weights_metric`：
  调权可换候选网格与评估合并方式。CLI `--tune-grid G[,G...]`、`--tune-with-dare`；
  MCP `tune_grid`、`tune_with_dare`。`TuneMerge::{Plain, Dare, PerTaskDare}` 让评估与最终
  DARE 合并路径对齐。
- 测试 252 → 258 + 1 doctest（`tests/task_tune.rs` 18 → 24）；变异 234 → 245（新增 11 条目标，
  其中 PerTaskDare 分支补测后 3/3 caught）。
- 未证栏：DARE 路径不返回 `merge_report`（只报告投票阶段）；`ties` 定义为“票和为零且票值不全相同”；
  `tune_grid` 未做去重/上限。

### Experiments（trit-wspace：16×16 彩色 + hidden 128）

- `examples/cifar_tasks.rs` 支持 `--color`（16×16×3 = 768 维）与 `--hidden N`；本地新增 16×16 彩色夹具。
- 读数：
  · 二分类 cat-vs-dog（16×16 彩色、hidden 128、每类 500、10 epochs、test 200、5 seeds）：三值 base
    **49.3% ± 3.5%**、等权 41.6% ± 1.2%、exact/hamming 49.9% ± 2.5%、argmax/readout 48.6% ± 4.0%；
    **f32 base 53.0% ± 3.3%**。
  · 10 类（16×16 彩色、hidden 128、每类 200、10 epochs、test 500、3 seeds）：三值 base
    **16.93% ± 0.61%**、hamming/argmax/readout 17.73–17.8% ± 0.7–0.8%、等权 15.93% ± 0.95%；
    **f32 base 25.67% ± 0.50%**。
- 对照 16×16 灰度 hidden 64（CHG-2026-11-08-H）：10 类三值 15.36% → 16.93%（+1.6 点）；
  二分类三值 47.8% → 49.3%（+1.5 点）。彩色 + 更大 hidden 有小幅提升，但没有改变
  “三值化仍差 8–9 点、调权只补回一部分”的结论；cat-vs-dog 仍难。
- 未证栏：32×32 未试（训练成本高）；f32 基线仍是 2 层 MLP；per-class 200–500 的数据量下
  std 仍大（二分类 ±3.5 点）。

### Experiments（trit-wspace：16×16 输入 + 连续 f32 基线 + 5 seeds）

- `examples/cifar_tasks.rs` 支持 `--size`（8/16，夹具 `{split}_x{size}.bin`）；f32 基线改用**连续灰度输入**
  （`v/127.5 - 1`），不再把输入三值化——三值 vs f32 的差异现在同时覆盖输入与权重。
- 5 seeds（7–11）读数：
  · 10 类（16×16、hidden 64、每类 500、10 epochs、test 1000）：三值 base **15.36% ± 0.59%**，
    argmax 调权 15.22% ± 0.99%；**f32 base 26.28% ± 1.22%**。
  · 二分类 cat-vs-dog（16×16、每类 1000、10 epochs、test 400）：三值 base **47.8% ± 1.96%**，
    等权 49.6% ± 1.56%，调权 **51.05% ± 1.30%**；**f32 base 54.65% ± 2.57%**。
- 对照 8×8（CHG-2026-11-08-G）：10 类三值 15.67% ± 0.71% → 16×16 15.36% ± 0.59%，
  分辨率翻倍没有带来精度提升 ⇒ 当前瓶颈是容量/训练/三值化，不是输入分辨率。
- 结论：完整 f32（连续输入 + 连续权重）仍领先 10.9 点（10 类）/ 6.9 点（二分类 base）；
  二分类调权后差距缩到 3.6 点；5 seeds 把三值二分类 std 从 ±3.4 点压到 ±2.0 点。
- 未证栏：网络仍是 2 层 64 隐藏 MLP（未试更大容量/更多 epochs）；cat-vs-dog 本身难；
  f32 基线只是同架构 2 层 MLP，不是强基线。

### Experiments（trit-wspace：多 seed 均值/方差 + 同架构 f32 基线）

- `examples/cifar_tasks.rs` 增加 `--seeds N`：每个 seed 训练 base + 两个任务并跑四种调权，
  报告 mean/std；同时训练同架构 f32 MLP（只解除权重三值化，输入/数据/架构/epochs 不变）作基线。
- 读数（3 seeds：7/8/9）：
  · 10 类（hidden 64、每类 500、10 epochs、test 1000）：三值 base **15.67% ± 0.71%**，
    等权 14.73% ± 0.35%，argmax 调权 15.57% ± 0.64%，readout 15.67% ± 0.71%；
    **f32 base 26.97% ± 0.76%**（权重三值化损失约 11.3 个点）。
  · 二分类 cat-vs-dog（hidden 64、每类 1000、10 epochs、test 400）：三值 base **47.0% ± 3.4%**，
    等权 48.0% ± 3.4%，exact/hamming/argmax/readout 调权均 **52.92% ± 2.67%**；
    **f32 base 56.67% ± 0.38%**（三值 base 差 9.7 点，调权后差 3.7 点）。
- 结论：权重三值化在本设置下损失约 9–11 个点；任务合并/调权能部分补回（二分类 +5.9 点），
  但没有追平 f32；10 类的调权收益仍在噪声内（±0.7 点）。
- 未证栏：输入仍是 8×8 灰度三值（64 维），不是 32×32/彩色；f32 基线只解除权重三值化，
  不是完整 f32 训练流程；3 个 seed 的 std 仍偏大（二分类 ±3 点）。

### Added（trit-wspace：argmax 一维分类 + readout 置信度目标）

- `tune_task_weights_argmax` 的一维输出改为按符号分类（`>0` 记 1），二分类不再退化成
  “所有样本同类”。
- 新增 `tune_task_weights_readout`：用 `Net::readout` 的 f32 连续分数取最大，不先把输出压成
  三值，能区分“都是 Pos 但分数不同”的类别；CLI/MCP `tune_metric=readout`。
- CIFAR-10 10 类复测（hidden 64、每类 500、10 epochs）：readout 847→788（-7%，weights
  `[0, 0]`，argmax 14.9%）、argmax 853→848（weights `[2, 1]`，argmax 15.2%）。
  readout 分数降得更多，但部署时的三值输出指标没有跟着涨——f32 读数与三值输出存在差距。
- 测试 248 → 252 + 1 doctest（`tests/task_tune.rs` 14 → 18）；变异 231 → 234（新增 3 条目标）。

### Added（trit-wspace：argmax 调权目标）

- `tune_task_weights_argmax`：输出与期望各取 argmax 后统计分类错误数，直接优化多类 one-hot 的
  分类指标；CLI/MCP `tune_metric=argmax`（与 exact / hamming 并列）。
- CIFAR-10 10 类复测（hidden 64、每类 500、10 epochs）：exact 987→987（argmax 14.7%）、
  hamming 4465→4457（13.6%）、argmax 853→848（weights `[2, 1]`，argmax **15.2%**）。
  直接优化分类指标比 exact/hamming 更贴合目标，但绝对提升仍只有 0.5 个点。
- 测试 244 → 248 + 1 doctest（`tests/task_tune.rs` 10 → 14）；变异 228 → 231（新增 3 条目标）。

### Added（trit-wspace：调权目标可选 exact / hamming）

- `tune_task_weights_with(base, tasks, rounds, evaluate)`：调权接受任意评估闭包；原
  `tune_task_weights` 保持“逐样本完全匹配”，新增 `tune_task_weights_hamming`（逐位失配数）。
- CLI `task-merge ... --tune-metric exact|hamming`，MCP `wsp_task_merge.tune_metric`；默认
  `exact`，非法值报错；结果 `tuning.metric` 标出实际目标。
- 背景读数（CIFAR-10 10 类、hidden 64、每类 500、10 epochs）：exact 987→987（weights 不变），
  hamming 4465→4457（-0.18%，weights `[0.5, 1]`），argmax 14.7% → 13.6%（未改善）。
  机制在构造的 one-hot 冲突夹具上可把 hamming 8→4，但真实任务收益很小。
- 测试 240 → 244 + 1 doctest（`tests/task_tune.rs` 6 → 10）；变异 223 → 228（新增 5 条目标）。

### Added（trit-re：栈串提取链 + dynres Linux 词汇表——第二/第三层逃逸闭合）

- **栈串提取**（`functions/stackstrings.rs`）：loader 把敏感 API 名逐字节
  写栈（`mov byte ptr [rsp+X], imm8` 序列）——数据段扫描全盲。可执行节
  线性扫（x86len 步长）收集 C6/C7（mov imm 进内存）与 REX.W B8+r（imm64）
  的立即数字节，按地址序拼流找敏感名子串。判定 `stack_strings`：
  ≥1 个敏感名 = True（栈串高信号——错位噪声几乎不可能拼出完整名）。
- **dynres Linux 词汇表**：`hidden_api_strings` 词汇表参数化——ELF 用
  `LINUX_SENSITIVE_APIS`（ptrace/process_vm_*/memfd_create/pidfd_getfd/
  keyctl/init_module/finit_module；**排除 mmap/socket 万能调用**防全量
  误报）。解析器 = dlsym。
- **端到端**：sim_lvl6（纯栈串形态，无导入无 .rdata 串）→ `stack_strings`
  True；合成 ELF（dlsym + .comment 藏 ptrace/keyctl/process_vm_readv）→
  `dynamic_resolution` True；**良性批 51+12 样本 → 0 误报**（两链阈值都
  站住）。全表 583 判定。
- 已知边界：线性扫错位（嵌数据）由阈值兜底；ARM64 movz/movk 半字形态
  待扩；纯 vDSO/直接 syscall 不受覆盖。

### Added（trit-re：dynres 动态解析检测链——响应"检测器弱鸡"的能力净增）
### Experiments（trit-wspace：CIFAR-10 真实训练集上的合并/调权读数）

- 新增可复现实验 `crates/trit-wspace/examples/cifar_tasks.rs`：CIFAR-10 降采样成 8×8 灰度夹具
  → 三值量化 → `trit-learn` 的三值 MLP（STE 训练）→ 导出 WSP1 → `trit-wspace` 的任务向量合并 /
  加权合并 / 验证集调权，在**真实测试集**上报告 argmax 与逐样本匹配率。
- 单次读数（固定 seed 7；8×8 灰度、三值输入，属容量下限实验，不是 trit 训练层上限）：
  · 10 类（hidden 32、每类 500、10 epochs）：base 13.9% / 等权 14.1% / 调权 14.1%；
    调权目标（逐样本完全匹配）只有 991→988，信号稀疏。
  · 二分类 cat-vs-dog（hidden 32、每类 1000、10 epochs）：base 51.75% / 等权 51.0% /
    调权 50.75%（loss 215→212，weights `[0.0, 1.0]`）。
  · 二分类 cat-vs-dog（hidden 64、每类 1000、20 epochs）：base 44.5% / 等权 45.75% /
    调权 **50.75%**（loss 226→214，weights `[0.0, 1.0]`）。
- 结论：链路已跑通（真实训练集 → WSP1 → 合并/调权 → 真实测试集读数）；在 8×8 灰度三值输入与
  2k 样本下模型很弱，绝对精度不能当 trit 训练层的上限；调权的完全匹配目标与 argmax 指标不一致
  （10 类无信号；二分类可提升 argmax，但单次读数波动大）。
- 未证栏：单次读数、未做多 seed 均值/方差；未跑同架构 f32 基线；数据夹具由 `cifar32.npz`
  降采样得到（一次性夹具，不交付 Python 训练）；example 需要外部数据，CI 只编译不运行。

### Added（trit-wspace：验证集自动选任务权重）

- `tune_task_weights` / `WeightTuning`（`crates/trit-wspace/src/task.rs`）：从等权出发做坐标下降，
  候选权重 `{0, 0.5, 1, 2}`；每轮逐任务试候选，只接受验证集 `loss` 严格下降的改动，某轮无改进
  提前停；返回选出的权重、调优前后 loss 与实际评估次数。空任务判错，`rounds=0` 只算等权基线。
- CLI `task-merge ... --tune-weights [--tune-rounds N]`，MCP `wsp_task_merge.tune_weights /
  tune_rounds`；需要 oracle，与显式 `weights` 互斥。结果新增 `tuning` 报告；`weights` 为选出的权重。
- 测试 234 → 240 + 1 doctest（新增 `tests/task_tune.rs` 6 条）；变异 214 → 223（新增 9 条目标）。

### Added（trit-wspace：任务合并的验证集读数）

- `wire::metrics_value`：`loss` / `exact` / `accuracy` 的共用 JSON 读数（CLI 与 MCP 复用）。
- CLI `task-merge ... --oracle <json|->`，MCP `wsp_task_merge.oracle`：给了验证集就在结果里返回
  `verify.before` / `verify.after` 的 `loss` / `exact` / `accuracy`；不传时 `verify: null`，
  不额外跑前向。验证集格式与 `verify` 相同，可与 `--aligned` / `--weight` / DARE 参数同用。
- 测试 232 → 234 + 1 doctest（新增 `tests/task_verify.rs` 2 条：CLI / MCP）；变异 210 → 214
  （新增 4 条目标）。

### Added（trit-wspace：任务加权合并）

- `merge_tasks_weighted`（`crates/trit-wspace/src/task.rs`）：每个任务带一个权重，trit/偏置的
  票和按权重累加；`0.0` 表示忽略该任务（票与 scale 统计都不进）。权重必须与任务数等长、
  有限非负（长度不符给 `Shape`，负/NaN/无穷给 `InvalidWeight`）。权重全为 1 时与
  `merge_tasks` 逐位一致。
- scale 改用**加权中位数**：排序后取累计权重达到总权重一半处的值，恰好落在两个值中间时取平均
  （等权时退化为普通中位数，奇数取中间、偶数取平均）。
- `merge_tasks_weighted_dare` / `merge_tasks_weighted_per_task_dare`：把权重带进“先合并再 DARE”
  与“每任务先 DARE 再投票”两条路；`rate=0` 与 `merge_tasks_weighted` 完全一致。
- CLI `task-merge ... --weight W[,W...]`，MCP `wsp_task_merge.weights`；可与 `--dare-rate` /
  `--dare-per-task` 同用。不传时输出 `weights: null`、行为不变。
- 测试 220 → 231 + 1 doctest（新增 `tests/task_weight.rs` 11 条：等权一致/翻转平票/零权重忽略/
  加权中位数/非法权重/空输入/DARE 组合/per-task 组合/CLI/MCP）；变异 202 → 210（新增 9 条目标，
  其中「零权重仍进 scale 统计」与 `weighted_median` 内部的正权重过滤等价，按门规删除，净增 8）。
### Added（trit-re：dynres Linux 词汇表——dlsym 解析族覆盖）

- `hidden_api_strings` 词汇表参数化（调用方按平台给表）：PE = 桶派生
  Windows 词表（不变）；ELF = **`LINUX_SENSITIVE_APIS`**——ptrace /
  process_vm_readv / process_vm_writev / memfd_create / pidfd_getfd /
  keyctl / init_module / finit_module（保守选型：**刻意排除 mmap/socket
  等万能常态调用**，做了就是全量误报）。
- 端到端测试：合成 ELF（dynstr 改 dlsym + .comment 区藏三个 Linux 敏感
  名）→ `dynamic_resolution` True；未变异夹具 False（FPR 锚）。真实批
  复核：ELF64 良性 11 样本 → 0 误报（bash 的 dlsym 在表但无隐藏串）。
- 已知边界：Linux 侧词汇表是 AArch64/x86 通用 syscall-wrapper 名单——
  纯 vDSO/直接 syscall 形态（无 libc 符号）不受覆盖（下一层）。

### Added（trit-wspace：任务向量的 scale 差分）

- `TaskVector` 现在把逐行 scale 差分（`(layer, row, target)`）与 trit/偏置编辑分开保存；
  `between` / `between_aligned` 收集 `SetScale`，`apply` 一并应用，`scales()` 可读。
- `merge_tasks` 对同一行的多任务 scale 目标值取**中位数**（偶数个取中间两个的平均），
  与基准位相同则不生成编辑；scale 与 trit/偏置投票互不影响。`merge_tasks_dare` /
  `merge_tasks_per_task_dare` 自动继承（per-task 稀疏化不丢 scale 差分）。
- 测试 211 → 220 + 1 doctest（`tests/task.rs` 26 → 35，新增 9 条：记录/apply/单任务合并/
  奇数与偶数中位数/未改不写/与 trit 独立/per-task 保留/CLI/MCP）；变异 194 → 202（新增 8 条目标）。

### Added（trit-wspace：每任务先 DARE 再投票）

- `merge_tasks_per_task_dare`（`crates/trit-wspace/src/task.rs`）：与 `merge_tasks_dare` 相反的
  次序——每个任务先按 `seed ^ index * 常数` 派生子种子做坐标级 DARE，再投票；被丢的票不参与
  投票，可能改变结果。合并后对有差异的行统一乘一次 `1/(1-rate)`（近似重标度，不是每任务各乘一次）。
  `rate=0` 与 `merge_tasks` 完全一致；`rate` 非 `[0, 1)` 判错。
- CLI `task-merge ... --dare-per-task R [--dare-seed N]`，MCP `wsp_task_merge.dare_per_task`；
  与 `--dare-rate` / `dare_rate` **互斥**（同时给直接报错）；不传时行为不变。
- 测试 202 → 210 + 1 doctest（`tests/task.rs` 17 → 26）；变异 186 → 194（新增 8 条目标）。

### Added（trit-wspace：任务合并后 DARE 稀疏化）

- `merge_tasks_dare`（`crates/trit-wspace/src/task.rs`）：先按坐标投票合并，再对 `base → merged`
  的差分做一次**坐标级** DARE（`dare_drop`）并应用。投票阶段使用完整任务向量，避免丢弃改变
  投票结果；`rate=0` 与 `merge_tasks` 完全一致；`rate` 非 `[0, 1)` 判错。
- CLI `task-merge ... --dare-rate R [--dare-seed N]`，MCP `wsp_task_merge.dare_rate/dare_seed`；
  不传时输出 `dare_rate: null`、行为与原来一致。
- 测试 192 → 202 + 1 doctest（`tests/task.rs` 7 → 17）；变异 178 → 186（新增 8 条目标）。

### Added（trit-re：dynres 动态解析检测链——响应"检测器弱鸡"的能力净增）

- **形态与证据链**：真实 loader 的标准逃逸 = 动态解析（GetProcAddress 取
  函数指针，敏感 API 不进导入表）——导入共现对此全盲（N1 首批记录的漏报
  边界）。新链 = `dynres.resolver_imported`（GetProcAddress/dlsym 在表）∧
  `dynres.hidden_api_strings`（≥3 个敏感 API 名 + NUL 字面串藏于非可执行
  节且**不在导入表**；1-2 = Unknown；0 = False）。词汇表随 BUCKETS 自动
  同步；load 家族不入表。
- **端到端验证**：新模拟变体 sim_lvl5（纯动态解析形态）→ `dynamic_resolution`
  **True**，旧链 `fn_injection` False（盲区如实）；良性批 51 样本 → **0 误报**
  （阈值 ≥3 有效）；L1-L4 行为不变。全表 520 判定。
- 单测：hidden_api_strings（已导入排除 + 短名跳过）、resolver_imported
  （大小写不敏感 + dlsym）。测试 167 → 169。
- 已知边界：可执行节里的栈串形态（mov-immediate）下一层；ELF 词汇表是
  Windows API 名（Linux 解析族待扩）。

### Added（trit-wspace：DARE 行级丢弃）

- `dare_drop_rows`（`crates/trit-wspace/src/dare.rs`）：DARE 的**整行**版本。决策单位是
  `(seed, layer, row)`：一行只要有任何 trit/偏置差分，就整行保留或整行丢回基准值，不会出现
  “半行保留”。行标记用 `usize::MAX - 1`（与偏置坐标 `usize::MAX` 区分），只改本层该行的
  入边与偏置，不碰下一层的出边列（单元粒度整体搬运仍归 `transplant_units`）。
  `kept` / `dropped` 仍按差分坐标数计数，`rescaled_rows` 仍是写了 scale 的行数。
- CLI `dare-drop ... --by-row`，MCP `wsp_dare_drop.by_row`；默认仍是坐标级。
- 测试 184 → 192 + 1 doctest（`tests/dare.rs` 14 → 22）；变异 168 → 178（新增 10 条行级目标）。

### Added（trit-re：ELF entrypoint 接线——语义实证判定后补齐）

- **语义实证**：官方 YARA 的 ELF `entrypoint` = **文件偏移**——yara-python
  判别协议（3 个 ET_EXEC 样本，e_entry vaddr ≠ 文件偏移）实测 vaddr 全不
  匹配、offset 全匹配，与 PE 同语义。不猜，跑出来的。
- **接线**：`ElfInfo::entry_file_offset()`（`e_entry` 过 PT_LOAD 映射，
  BSS/入口为 0/无程序头如实 `None`）+ CLI 的 PE-or-ELF 回退——ELF 样本上
  `$e at entrypoint` 从恒弃权变可评估。
- 测试 166 → 167（PT_LOAD 映射 + 端到端 at-entrypoint 三态）；门禁 fmt /
  clippy / test 全过。

### Added（trit-wspace：DARE 三值丢弃）

- `dare_drop`（`crates/trit-wspace/src/dare.rs`）：DARE 的三值对应物。对 `base → tuned` 的
  差分 trit/偏置按 `rate` 丢弃（丢回基准值），丢弃决定由 splitmix64 对 `(seed, layer, row, col)`
  确定性散列，同种子永远同结果。三值写不下 `1/(1-rate)` 重标度，吸收进**有保留差分的行**的
  scale——正标尺自由度，只改 f32 读数、不改符号行为（对穷举判决中性）。
- `rate` 必须在 `[0, 1)`（`InvalidRate` 判错）；`rate=0` 等价完整差分且不重标度；
  架构不同直接拒绝。产物是普通补丁，可接事务 / 审计 / 三方重放 / 任务向量合并前稀疏化。
- CLI `dare-drop <base> --tuned <tuned> --rate R [--seed N]`；MCP `wsp_dare_drop`（18 → 19 工具）。
- 测试 170 → 184 + 1 doctest；变异 150 → 168（新增 19，含钉死种子的选择集与重标度行集；
  其中「零丢弃率也重标度」为等价变异——`rate=0` 时 `1/(1-rate)=1.0`，`scale*1.0` 位等价，
  首轮全量 169 条里的唯一存活，按门规删除并披露，终态 168/168 caught）。

### Added（trit-wspace：跨层单元移植）

- `transplant_units`（`crates/trit-wspace/src/transplant.rs`）：把一个隐藏单元整体搬到另一个网络——
  第 `l` 层第 `r` 行（入边）、偏置、scale，加上第 `l+1` 层第 `r` 列（出边）；输出层只搬行。
  只生成与目标不同的编辑，产物是普通补丁（可继续走事务 / 审计 / 三方重放）。
- CLI `transplant <dest> --from <source> --layer L --rows i,j`；MCP `wsp_transplant`（17 → 18 工具）。
- 重复行号判错；架构不同直接拒绝。

### Added（trit-wspace：三方补丁重放）

- `rebase`（`crates/trit-wspace/src/rebase.rs`）：把针对旧工件写的补丁落到已经前进的工件上。
  逐条比较 `base` 与 `target` 的同一坐标：相同则应用，`target` 已是目标值则跳过，否则判冲突；
  点编辑 / scale / 行交换 / 行取反各有判据。冲突默认整体放弃（工件零改动），
  `--skip-conflicts` 才只落干净部分，冲突逐条返回（行操作用行指纹）。
- CLI `rebase <target> --base <base> --patch <json> [--skip-conflicts] [--require-after]`；
  MCP `wsp_rebase`（16 → 17 工具）。
- 顺手收口 A400：CLI 夹具按测试名命名临时目录并在建前清理；行为链不符统一按十六进制报。
- 测试 148 → 161 + 1 doctest；变异 126 → 140（新增 14/14 caught）。

### Added（trit-wspace：对齐任务向量 + CLI/MCP 开关）

- `TaskVector::between_aligned`：先用 `merge::align` 消隐藏单元置换，再求 `base → tuned` 差分；
  CLI `task-merge --aligned`，MCP `wsp_task_merge.aligned`。
- 读数：打乱隐藏行的同一行为网络，未对齐会得到一堆假差分；对齐后差分为 0；
  对齐后再改一个 trit，任务向量恰好 1 条编辑且套用结果等于先对齐后改的行为。
- 顺手修 CLI 测试的临时目录复用（旧 `audit.jsonl` 会跨轮追加，导致行为链假红）。
- 测试 146 → 148 + 1 doctest；变异 123 → **126 条，126/126 caught**；test_surface 合并 main 后 2,326。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene / MSRV 1.88 全过。

### Added（trit-re：PE32 联合判定测试——方向库最后一条解锁条件收口）

- `tests/pe.rs::coff_and_cfg_jointly_attribute_pe32`：**三路来源同时贡献
  区间**的联合判定——COFF 符号精确区间 + CFG 补隙（符号未覆盖的可执行
  隙）+ 指针表种子（.rdata 连续 ≥2 的 u32 函数指针 → 间接入口）。断言：
  指针表种子 2 被收割、补隙区间照常归属调用点、精确区间不被切分、
  `exact` 不被 Cfg 区间拖回 Unknown（共现保持可判）。
- 方向库「PE32 共现 Unknown 收口」0 项的解锁条件（联合测试）就此满足；
  边界不变：真实 mingw PE32 样本上的 sha256 记录仍归 N1 批次。
- 测试 165 → 166；test_surface 台账同步；budget / surface 门绿。

### Added（trit-re：差分测试规模化——再抓两个语义分歧 + xor 组合校准）

- `scripts/yara_scale.py`：**属性驱动的差分测试生成器**（xorshift64 确定性
  种子，与 fuzz 同款）——核心子集语法 × 随机样本，复用 yara_diff.py 四态
  对拍；判据 DIFF=0。差分测试此前两次抓出真语义偏差（`at`/`@a`），这是
  它的规模化形态。
- **再抓两个真语义分歧并修复**（差分第 3/4 号成果）：
  ① `for-of` 迭代**整个串集**——官方语义：未命中串也在迭代里（`#`=0、
  `$`=假、`@`=弃权），`for all of ($a*) : (# > 2)` 的惯用法正依赖全集迭代；
  此前实现成"只迭代命中串"（实证：针缺席时官方 `for any of … : (# >= 0)`
  仍命中）。
  ② **确定的未定义 ≠ 证据缺失**：零命中串的 `@a[N]`、非截断输入的越界
  `uintN` 读是证据**完整**的确定事实——与官方一致，比较为假；截断输入的
  uintN / 缺上下文的 entrypoint 才是证据缺失 → 弃权。`resolve()` 升级三态
  `Val / DefiniteFalse / Unknown`。
- **xor 组合校准**：官方编译器拒绝 `xor nocase`（探针实测 "invalid modifier
  combination"）→ 解析层对齐拒绝；`xor wide`（展开后逐字节 XOR）经正例 +
  反例与官方逐位一致——最后一条"未与官方对拍"的已知边界清零。
- 规模曲线：10 批（9×40 规则×12 样本 + 1×60×16）**5280 判定对 MATCH 100% /
  DIFF 0 / SUBSET-GAP 0 / OFFICIAL-ERR 0**。
- 测试 163 → 165（全集迭代 / 确定未定义双态钉死）；行数预算再拆
  `sigscan/eval.rs`（三值求值内核，520+309 行）；test_surface 台账
  --update 登记；门禁 fmt / clippy / test / budget / surface 全过。

### Hardened（trit-re：fuzz 种子库扩到新 YARA 语法）

- `tests/fuzz_sigscan.rs` 的真实规则种子 2 → 5（数值比较 / for-of / xor 区间 /
  fullword / ascii wide / @ 下标 / Unscannable 正则——变异器从真实形态出发才
  打得到新语法）；危险字符 alphabet 37 → 56（补 `@ # < > ! . K B M x i n t w
  1 8 6 f o z`——新词元可被随机拼出）。确定性模糊数千次输入零 panic 不变量
  不变（外部输入第一道墙随子集一起长大）。

### Added（trit-re：间隙跳板裁定 + 间接调用数据流负结果入册）

- **实测定位**：trit-re.exe 的全部 8 个残余未归属点（全 `jmp`）= 函数间隙里
  的「`E9 → FF 25`」两级跳板链（增量链接独立跳板）；逐点查证——5/8 无任何
  引用（E8/E9 调用方、`lea r64,[rip+…]`、imm64/RVA 数据引用全查无果）、
  3/8 的引用落在非代码节。**间接调用数据流方向的原假设（"残余 = 漏检的
  数据流"）被否定**：可归因的间接调用早已被跳板展开 + 指针表收割 + 块遍历
  覆盖，残余是死机器——强行解析就是给死代码找主。
- **新裁定 `SiteRuling::ThunkGap`**（短名 `thunk-gap`）：站点是 `E9 rel32`
  且目标是 `FF 25`（rip 相对 jmp 跳板）、且不在任何函数区间 → 如实单列。
  裁定后读数：trit-re.exe / notepad.exe 的**"疑边界漏检"类别双双清零**
  （8→0、1→0，残余全部如实归入 thunk-gap / clip）——裁定是证据分类不洗白，
  方向保守不变。
- 方向库分诊更新（trit-immune SECURITY-SYSTEM.md）：间接调用数据流
  **+1 → 0 挂起**（解锁条件：真样本批次出现"疑边界漏检" > 0）。
- 测试 161 → 162（跳板链判 thunk-gap / 指向普通代码保持 miss 双向钉死）；
  门禁 fmt / clippy / test 全过。

### Added（trit-re：entrypoint 上下文接线 + `at` 语义对齐官方 + 命中表截断如实弃权）

- **entrypoint 可评估**：`SigScan::scan_with_entrypoint(data, truncated, entrypoint)`
  接收入口点上下文（`scan()` 无上下文委托、操作数弃权）；CLI 从 PE 头
  `entry_rva` 过 `rva_to_offset` 取**文件偏移**传入。官方语义实测对拍判定
  （aadtb.dll / AcpiServiceVnA64.dll：RVA≠offset 的样本上官方只认 offset）——
  不猜，跑出来的。ELF 侧留白（机器上无样本可验证语义，如实不接）。
- **`$a at X` 语义修正：首次命中 → 任一命中**（官方 YARA `at` = 在该偏移有
  命中即可）。真 PE 烟测当场揪出：高频序言 `48 89 5C 24` 在 aadtb.dll 入口
  前命中 1753 次，首次命中语义会误判 MISS——修正后与官方一致 HIT。
- **命中表封顶截断 = 扫描不完整**：`MAX_HITS` 1024 → 65536（真样本需要；
  护栏仍在，且预算 1M 步/模式不变）；触顶即 `complete=false`——`at`/`in`/
  `@a[N]` 在记录集不能证明时如实弃权（"截断的沉默不是清白"落到命中表上，
  绝不据残表判假），`#a` 计数按截断值如实下界。
- 测试 158 → 161（entrypoint 三态 + 截断弃权 + 封顶内命中照常证明）；
  CLI 真 PE 烟测 `$e at entrypoint` HIT 与官方一致；门禁 fmt / clippy / test 全过。

### Added（trit-re：YARA 完整子集——三值条件求值 + 数值/循环/修饰符）

- `sigscan` 条件求值升级**三值 Kleene**（True/False/Unknown，弃权不折叠成假）：
  - `Cmp` 数值比较：`filesize`（截断输入上如实弃权）、`uint8/16/32(lit)` 小端读
    （越界 = 弃权）、`#a` 计数、`@a[N]` 偏移、字面量（十进制/`0x`/`KB`·`MB` 后缀）；
  - `ForOf`：`for N|any|all of them/($x*) : ( 体 )`，体内 `$`/`#$`/`@$[N]` 绑定
    当前迭代串；体弃权时 N/any 在「弃权可能补足」时如实上报 Unknown，all 有弃权即 Unknown；
  - `entrypoint` 与模块/未知函数（`pe.number_of_sections`、`math.entropy(…)`）
    **记名弃权**：求值恒 Unknown——不猜、不假未命中；
  - `Const(true/false)`、`CurrentAt`/`CurrentIn`（体内 `$ at entrypoint` 经典形态）。
- 串层面：正则/`base64`/`base64wide`/`private` → `Pattern::Unscannable` 带原因
  （**规则保持解析**，其余串照常扫描，整体裁决 Unknown——不再拖累成整条 Unsupported）；
  `xor`/`xor(k)`/`xor(a-b)` 密钥区间展开（越界/反区间如实报错）、`fullword` 词边界
  （wide 按宽字符判）、`ascii wide` 双变体；文本扫描也纳入预算（256 路 xor 大文件
  如实耗尽为 Unknown，不夸大覆盖）。
- 无 `strings` 的纯数值规则合法（真实规则常见形态）。
- 行数预算拆分（守 800 行纪律）：`sigscan/{matchers,tests}.rs`、`yaraparse/cond.rs`。
- 测试：yara 集成 9 → 18（数值比较/无串规则/for-of/entrypoint 弃权/模块弃权/
  xor/fullword/base64·private Unscannable/算术 bail），全套 49 通过；
  门禁 fmt / clippy(-D warnings) / test 全过。已知边界：xor+wide 组合语义未与官方
  逐位对拍（等校准批次）；`in (a..filesize)` 区间端点仅支持字面量。

### 更正（上一条里的两个读数：盘符债已被 #293 清掉；一次 rc=101 其实是没盘）

- 上一条（`2e7eabf`）写 `docs_hygiene` 拦 1 = `docs/GENERAL-PLAN.md` 盘符 **27** / 基线 24。合完 `origin/main 0b7dd95`
  （#293）后重跑 `python scripts/docs_hygiene.py` ⇒ **绿**。两版分别数：`git show 2842cd3:docs/GENERAL-PLAN.md` 数到 **27**、
  `git show 0b7dd95:` 同一把尺数到 **24** ⇒ 那 3 处是 #293 顺手清掉的，不是我清的；"拦 1"这条撤回。
  §8 里剩下的存量红只有两类：`claims_evidence` 拦 2（`SECURITY-NET` 5 / 基线 4、`CALIBRATION` 2 / 基线 0）与
  `tech_collide` 拦 8（账本编号复用）。
- 同一次 `cargo test --workspace --locked -j 1` 出现过 **两种完全不同的红**，都记下来免得下次再糊：
  1. `rc=101` 且一条 `test result` 都没有，日志里是 `rustc-LLVM ERROR: IO failure on output stream: No space left on device`
     ⇒ 本机 E: 盘实测 **0 字节空闲**。判据"无 cargo/rustc/gcc 进程 + 目录最后写入 ≥24 h"，回收 6 个构建产物目录 **15.4 G**，
     回收后空闲 **16.5 G**，重跑才有结果可读。
  2. `179` 个单位 / **2177 passed / 1 failed**，红的那条是 `trit-wspace` 的
     `cli_read_verify_patch_repair_round_trip`（`crates/trit-wspace/tests/cli.rs:33`）：
     报错里的十进制数 `10565135468733683509` 就是十六进制 `0x929ee6bb79c05735`（`print(hex(...))` 可验），
     而它正是 `/e/tmp/trit-wspace-cli-10096/audit.jsonl`（11-05 05:51 留下）里第一条的 `behavior_before`
     ⇒ 该夹具的临时目录按 `process::id()` 命名又从不删，PID 复用就把上一轮的审计链当成本轮第一条来核对。
     单跑该目标 `6 passed` 三次全绿、`--test-threads=1/8` 都绿；GitHub runner 的 `/tmp` 每次全新 ⇒ CI 不受影响，受影响的只有本机。
     证据与建议改法已回给作者，登记为账本 **A400**（我没有替他们改那片，wsp-pilot 会话仍在跑）。
- 清盘并定位后同一条命令复跑：**224 个单位 / 2292 passed / 0 failed，rc=0** ⇒ 上面两种红都是环境与残留状态，
  产品测试面没有回退；本片合 `origin/main` 后的门线以这一条为准。
- 判据复算尺（逐字）：`python scripts/docs_hygiene.py`；`cargo test --workspace --locked -j 1`；
  `ls -d /e/tmp/trit-wspace-cli-* | wc -l`；`head -c 200 /e/tmp/trit-wspace-cli-10096/audit.jsonl`。

### Added（SCOPE §6 第 6 条 + §8：合过 main 的门线怎么分账）

- `docs/SCOPE.md` §6 加第 6 条：合并 `origin/main` 之后门线判红，要先用
  `git diff --name-only origin/main...HEAD` 确认红项所在文件不在本片改动里，再把红归到债务条目。
  禁区两条：**不许调宽基线让它变绿**、**不许把"本片没红"写成"门全绿"**。
  同时写明 `docs_hygiene` / `claims_evidence` / `tech_collide` 三道门并进 CI 之前必须先清零存量红——
  并进去的那一刻，同一批存量红会拦住所有 PR。
- `docs/SCOPE.md` §8 记 2026-11-06 逐字复跑的存量红：`docs_hygiene` 拦 1（`docs/GENERAL-PLAN.md` 盘符绝对路径
  **27** 处 / 基线 24）、`claims_evidence` 拦 2（`docs/SECURITY-NET.md` 无据能力句 **5** 句 / 基线 4；新建的
  `docs/CALIBRATION.md` **2** 句 / 基线 0，新文件没有豁免）、`tech_collide` 拦 8（交接账本编号复用
  A129/A130/A131/A134/A153/A155/A157/A267）。逐号与复算尺在账本 **A399** / **A367**，都不是这片引入的。

### Measured（watched literals 的靶子：匹配族 µs/节点基线，release、机器空转、5 次重复）

- `cargo run --release -p trit-count --example matching_family` 在当前头（合完 `origin/main`）的读数，
  每档给 **中位数（5 次极差）**：8 对 **10.8（9.8–11.1）**、12 对 **16.3（14.2–18.4）**、16 对 **20.9（18.4–22.4）**、
  20 对 **25.7（24.2–28.2）**、24 对 **31.5（29.8–34.8）**、28 对 **37.1（34.5–40.4）**、32 对 **42.5（39.6–46.3）**、
  40 对 **52.8（50.2–54.9）**；节点数五次逐位不变（8 对 203 … 40 对 1163）⇒ 变动的只有壁钟。
- **20 对起 BDD 一律 refused**（`BDD 节点数超过上限 200000`），8–16 对 `ok` ⇒ 这一族确实是
  "只有 DPLL 出得了数"的靶子。µs/节点从 8 对的 10.8 涨到 40 对的 52.8（**5.0×**）
  ⇒ 单节点开销随子问题变大，watched literals 的判据就是压平这条上升线。
- 判决口径：重复极差在小档更宽（12 对 ±13%、16 对 −12%/+7%、20 对 −6%/+10%、40 对 ±5%），
  所以**判决只看 20 对以上，且改进必须大于当档极差**；8–16 档只用来确认没有回退。

### Fixed（三平台 CI 的 windows `capacity_exec` 栈溢出：根因找到并修掉，另撤回我一次错判）

- **撤回**：我先前把这次红判成"runner 面"（理由是 `size_of::<Commands>()` 只涨了几十字节 + 本机全绿）。
  这个判断是错的：main 最近 5 次 CI 全绿，而我的头**两次**红在同一处 ⇒ 触发点在分支上，不在机器上。
- **本地造出尺子**（不需要 CI）：`RUSTFLAGS="-C link-arg=-Wl,--stack,524288"` 把 `trit.exe` 的主线程栈压到 512 KB，
  `cargo test -p trit-cli --test capacity_exec` 立刻复现同样的 5 条红 + `thread 'main' has overflowed its stack`
  （同一把尺下 Windows 默认 1 MB 只是刚好躲过 ⇒ 任何让解析变大的改动都会顶穿 CI）。
- **根因**：吃掉栈的是 **clap 对 `Commands` 这张 20+ 分支枚举的解析**——debug 构建下每个分支的临时量摊进同一个栈帧。
  我先试"只把分发搬到工作线程"，**没用**（同一把 512 KB 尺下仍然红，报的还是 `'main' has overflowed`），
  因为 `Cli::parse()` 本身就在主线程上；改成把 **解析 + 分发**一起搬进 64 MiB 栈的线程才过。
- 修法：新增 `crates/trit-cli/src/bigtask.rs`（`STACK_BYTES = 64 MiB`，worker panic 以 101 退出，不伪装成功），
  `main()` 现在只做 `bigtask::on_big_stack(|| run(Cli::parse()))`。子命令的多少不再取决于平台默认栈。
- 实测（同一把尺，主线程 512 KB）：修前 `capacity_exec` **5 条全红** ⇒ 修后 **5 passed**；
  整个 `cargo test -p trit-cli` 在 512 KB 下 **105 条全绿**（42 + 35 + 5 + … 共 8 个结果行）。
  常规构建（默认栈）同样全绿；`bigtask` 自己带 2 条测试：一条用 40 层 × 64 KiB 帧（>2.5 MB 递归）
  **证明线程真的拿到配给的栈**，一条证明 `Ok`/`Err` 原样带回。
- 探针那一笔（`3298326`，临时摘掉 `count` 子命令）已用它自己的 revert 撤销（`5ec9e60`），
  过程中 `test_surface` 因"删测试"判红 —— 保留那个红、没有用 `#[ignore]` 糊门。


### Added（再吃掉 4 份手写 xorshift：纹理两条 bench、电路 bench、编解码 example —— 精确尺 60 → 56）

- `crates/trit-texture/benches/sample.rs` 与 `texture.rs`：删掉各自 `struct Rng(u64)`，改吃 `trit_fuzz::SeedRng`。
  **不只是编译过**：`cargo bench -p trit-texture --bench sample` 真跑出来那张表（双线性 62.72 vs 整图 24.57 ns/样点、
  各向异性 taps=8 自由 711.27 / 缓存 714.64 ns/样点、显存 1084 KiB vs 16320 KiB = 15.1×）。
- `crates/trit-circuit/benches/core.rs`：把内联的三行 xorshift 闭包换成 `SeedRng::next_u64`。
  跑过：`by match` 7.587 vs `by lut` 0.837 ns/op（random 档 9.06×），`exact k=12` 514.63 µs/iter。
- `crates/trit-codec/examples/ternary_corpus.rs`：同样改吃 `SeedRng`，跑过（写出 171 行 truth / 85 行 balanced 语料）。
- 四处都是**同一条 13/7/17 移位** ⇒ 语料序列与改动前逐字相同，读数口径没有被悄悄换掉。
- 顺手抓到自己的一个手误：往 `[dev-dependencies]` 里插 `trit-fuzz` 时插重复了一行（`trit-codec` 那份本来就有），
  `cargo check` 直接报"cannot load manifest"——靠编译发现，不是靠眼看。六个 manifest 复查计数现在都是 1。
- 复算尺：`grep -rlE "\^=.*<< 13" --include=*.rs crates/ | wc -l` ⇒ **56**（本会话起点 67）。


### 读数（DPLL 在随机 CNF 上的规模档，release 实测）

- `trit-count --fuzz-cnf --nvars N --cases 1`（N=18/20/22/24 各跑 3 次，同一颗种子 ⇒ 语料逐次相同）：
  **最慢一题** 18–22 变量档 **183–294 µs**（三次分别 189/203/192、183–294、188–192），
  24 变量档 **490–538 µs**（519/538/490）⇒ 6 个变量涨约 **2.6×**；每一档都是"该规模以内全部题目
  与 `2^n` 穷举逐条一致"。复算：`cargo run --release -p trit-count -- --fuzz-cnf --nvars 24 --cases 1`。
- 这不是优化读数，是**地板读数**：以后 DPLL 的任何提速要在同一把尺（同种子、同规模档）上跟它比，
  否则"快了多少"没有意义。


### Added（文档行号指针对账门 `scripts/doc_pointers.py`）

- 仓里大量用 `文件.rs:行` 当复算指针。代码一动行号就漂，而**漂了的那句话仍然通顺**——没人会发现。
  本门逐条按行号真去读文件：① 文件指不到 ⇒ 拦；② 只写文件名且全仓多命中 ⇒ 拦"歧义"（要求写带目录的路径）；
  ③ 行号越界 ⇒ 拦并报出真实行数；④ 指针旁边 40 字符内的反引号标识符必须出现在该行 ±2 行内，
  否则拦"指歪"（这是"行号还在、内容已经不是那件事"唯一可机器判的形式）；⑤ 一条指针都没抓到也判红（失明 ≠ 干净）。
- 第一版按**整句**核标识符，被一处 `crates/trit-parts/Cargo.toml:9` 的引用误伤：同句后半段提到的一个类型名离指针很远，
  却被当成"这行写的是什么"的说明 ⇒ 改成只看指针后面 40 字符 + 前面 12 字符，误报清零（口径写进代码注释）。
- 首跑抓到 **8 条**坏指针，全部当场改对：`CHANGELOG` 两条指向**已被删除的** `random_expr` 副本（改成"已在 `c71314c` 删掉合并"）、
  两条 `tconv/conv.rs` 与一条 model.rs 的引用是歧义/相对路径（改成带目录的全路径）、`matnet.rs:1-4` 这种区间写法不被认（改成 `:3` 指到结构行）。
  现 **19 条指针全绿**；台账基线随首建归零（`doc_pointers_baseline.json` 只在有存量时才需要）。
- 自测 1 正例 + 7 反证 + 1 条"变少允许"；变异登记 6 条，官方门 **断言抓住 6 / 存活 0 / 崩溃 0 / 假杀 0**
  （第一条跑时有一条存活，定位是我把锚点指在 `main()` 的 `--update` 分支而非 `compare()`，换锚后被抓到）。


### Fixed（三平台 CI 的 Clippy 步骤判红：`manual_contains`，以及我本地跑错了口径）

- CI 报红的是**新 lint** `clippy::manual_contains`（rust 1.99）：我在 `crates/trit-bench/tests/bench.rs:170`
  写的 `seq_a.iter().any(|&v| v == 0)` 该用 `seq_a.contains(&0)`；`-D warnings` 下就是错误，
  ubuntu/macos/windows 三条作业同时红在 Clippy 步骤。
- **我本地的复核口径错了**：这轮我只按单个 crate 跑 `cargo clippy -p <crate> --tests`，
  而 CI 的口径是 `cargo clippy --workspace --all-targets --locked -- -D warnings`
  ——`--tests` 不含 examples/benches，逐 crate 也漏掉没点名的包。改成**和 CI 逐字同一条命令**复跑，
  `rc=0` 才算数（本轮实测：修前该命令报 1 条，修后 0 条）。

### Added（`trit-immune/tests/properties.rs` 也改吃 `SeedRng`：重复度 61 → 60）

- 上一轮我写"这件不做，因为要清 20 处 `as usize`"——这轮把它做完了：`below(u64)->u64` ⇒ `SeedRng::below(usize)->usize`，
  顺带去掉 `rng.below(x.len() as u64) as usize` 一类的转换（逐类替换命中 14 处：4 纯数字、4 `.len()`、2 变量、
  4 处 `Rng(seed)` 构造；另把 6 处 `rng.pick_trit()` 改成自由函数调用）。
- `pick_trit` 留在本文件（`Trit` 是 trit-immune 的域概念，不进公共语料件）。
- 口径核对：本地 `below` 一直是 `next() % n`，`SeedRng::below` 也是 ⇒ **探索序列不变**（每步抽样次数一样）。
- 实测：`cargo test -p trit-immune` **23 个结果行全 ok**、`clippy --tests` 无告警；
  精确尺 `grep -rlE "\^=.*<< 13" --include=*.rs crates/` ⇒ **60**（轨迹 67 → 65 → 63 → 61 → 60）。


### Added（再吃掉两份手写 RNG：`trit-float` / `trit-immune` 的测试改吃 `SeedRng`）

- `crates/trit-float/tests/stress.rs`：删掉本地 `struct Rng`，`next()` ⇒ `next_u64()`，
  `unit` / `signed` 留在本文件当自由函数（那是它的进料形状，不是公共件）。测试 **2 条全绿**。
- `crates/trit-immune/tests/fuzz_smoke.rs`：同样删掉本地 `Rng`，7 个取样点改吃 `SeedRng`。测试 **10 条全绿**。
- 重复度读数（同一把精确尺 `grep -rlE "\^=.*<< 13" --include=*.rs crates/`）：**63 → 61**。
  口径注明：把 `benchmarks/` 也算进来是 62，本文引用的都是 `crates/` 口径。
- 同一条 xorshift（13/7/17）⇒ **序列不变**，所以这两份 fuzz/高压测试探索的输入集合跟改之前一致，
  没有"顺手换了语料"的隐蔽差别。
- **没做**：`crates/trit-immune/tests/properties.rs`（它还有本地 `below(u64)->u64` 与 `pick_trit`，
  换成 `SeedRng::below(usize)->usize` 要连带清 20 处 `as usize` 转换，否则 clippy 的 `unnecessary_cast`
  会在 CI 的 `-D warnings` 下判红）、`trit-circuit` 的两份（该目录被 sess 179ea139 认领中，不动别人的面）。
- 门线：`clippy --tests` 对 `trit-float`/`trit-immune` 无告警；`test_surface` / `claims_evidence` /
  `docs_hygiene` / `module_budget` / `layers` / `deps` / `publish_graph` / `ci_integrity` / `hazard_gate` /
  `model_status` 全绿。

### Added + 更正（`trit-dot` / `trit-codec` 的 stress 改吃 `trit-fuzz`；重复度尺子换成精确尺并当众改数）

- `trit-fuzz` 补三个单值取样件：`trit`（`Ternary`）、`ternary_value`（`-1/0/+1`）、`bipolar`（`±1`）。
  断言 1 条新增（`single_draw_helpers_are_balanced_and_typed`：3000 次取样每档 800–1200、`bipolar` 只出 `±1`），
  `trit-fuzz` 现 **11 条**测试；变异登记 7→**9 条**，官方门 **断言抓住 9 / 存活 0 / 崩溃 0 / 假杀 0**。
- 两个消费者改吃它，各自删掉本地 `struct Rng(u64)`：
  `crates/trit-dot/tests/stress.rs`（`ternary`/`bipolar`/`ternary_f32` ⇒ `ternary_value`/`bipolar`，5 条测试全绿）、
  `crates/trit-codec/tests/stress.rs`（`next` ⇒ `next_u64`、`trit` ⇒ `corpus::trit`，5 条测试全绿）。
  _codec_ 那份本地映射是 `0→False, 1→Unknown, 2→True`，`corpus::trit` 是 `0→False, 1→True, 2→Unknown`
  —— 两者都均匀，测试断言的是往返/纠错性质而非具体序列；**这一条差异写在测试文件头顶**，不是悄悄换的。
- **读数更正（我自己的尺子不严谨）**：第一批立项时我用的是宽松尺
  `grep -rl "<< 13" | xargs grep -l ">> 7|>> 17"`，数到 **64**；这条尺会把**散文里提到的模式**也算进去
  ——我自己写的 doc 注释就中招了。换成精确尺 `grep -rlE "\^=.*<< 13"`（同一行必须有 `^=`）后：
  本会话前 **67**（`581d54b`）→ `trit-fuzz` 第一批后 **65** → 本轮两个 stress 改吃后 **63**。
  三个数都用 `git grep` 在同一份路径集（`crates/*.rs` + `benchmarks/*.rs`）上复算过；
  旧条目里"64 个文件"就地改成"读数更正见下条"，不抹掉原文。
- 门线：`claims_evidence` / `test_surface`（更新后见下）/ `docs_hygiene` / `module_budget` / `layers` / `deps` /
  `publish_graph` / `ci_integrity` / `hazard_gate` / `model_status` 全绿；`cargo clippy --tests` 对
  `trit-fuzz`/`trit-dot`/`trit-codec` 无告警。

### Added（`trit-count --fuzz-cnf`：把随机 CNF 对账从测试里搬到工具上）

- 新公开尺 `trit_count::oracle::count_cnf_exhaustive(&Cnf)`（库里那份），与 `tests/cnf_fuzz.rs` 里
  **故意另写**的朴素枚举互为独立复核——两条链共用一把尺就等于没有复核。
- CLI：`trit-count --fuzz-cnf [--cases N] [--nvars MAX] [--len K]`，默认 `nvars=1..=16` 各一条；
  `--nvars` 超过 40 直接用法错误码 2（穷举是 `2^n`，不给它开始等死的机会）。
  release 实测：`--fuzz-cnf --nvars 20` ⇒ **20 例全对，最慢一次 191µs**（读数也写进 README 那行）。
- 新增断言 3 条（`cnf_fuzz.rs` 现 **4 条**）：432 例 DPLL vs 穷举、两把穷举尺逐例相同、CLI 报一致 + 越界守卫。
- 变异登记 `trit-count` 21→**22 条**，新增的 "oracle: CNF 穷举把负文字当正文字"
  用命名过滤实测 **FAILED**（抓住），源码随即恢复。
- `cargo clippy -p trit-count --tests` 无告警、`main.rs` 494 行（离 800 行门还远）。

### Added（`trit-fuzz` 第二批：CNF 语料 + 它的第一条消费者）

- `random_cnf(rng, nvars, nclauses, clause_len)`（DIMACS 口径：文字是 `±1..=nvars`）与 `random_assignment`。
  子句规范化口径写死在生成器里：**无重字、无永真（同变量两符号不同时出现）、无空子句**；
  `clause_len` 是上界（小 `nvars` 时结果可能更短）；`nvars==0` 或 `clause_len==0` 返回空表，
  而不是悄悄造一条空子句把公式判死。
- 新消费者 `crates/trit-count/tests/cnf_fuzz.rs`（**2 条**）：这条链和 `crosscheck.rs` 不同——
  那里从 `Expr` 出发经编码器造 CNF，编码器写错会**同时**骗到两边；这里跳过编码器直接喂随机子句集，
  钉的是 DPLL 本体（规范形整理、单元传播、分量分解、缓存键）。
  实测：**432 个**随机 CNF（`nvars` 1–9 × 长度 1–4 × 12 次）与 `2^nvars` 穷举逐一对账全等。
- 判决性实测：把 `crates/trit-count/src/dpll.rs:78` 的 `let free = k - assigned - m` 改成 `k - assigned`
  ⇒ `dpll_counts_random_cnfs_exactly` 报 **432 个里 96 个不一致**。
- 变异登记从 4 条扩到 **7 条**，官方门 `python scripts/mutation_check.py --pkg trit-fuzz` ⇒
  **断言抓住 7 / 崩溃 0 / 假杀 0 / 存活 0**。其中一条我先登记后**删除**并如实说明：
  "永真子句只撤一半"（`clause.remove(i)` 只做一次）在我这套形状断言下**不可观测**——撤一半后子句仍合法，
  既没有重字也没有永真；它只改变分布强度，而分布不是我要钉的性质。留着自己存活会让门误报"断言太弱"，
  所以删条目 + 写下"这条性质没被锁住"，比假装锁住诚实。
- `test_surface` 台账 94 单位 / **2228** 条（+6）。

### Added（`trit-fuzz`：把测试语料生成收进 base 层第一批）

- 立项判据是一条能量化的尺，不是"感觉重复"。**读数更正见下方"精确尺"那条**：当时我用宽松尺
  `grep -rl "<< 13" | xargs grep -l ">> 7\|>> 17"` 数到 **64 个文件**，后来换成精确尺
  `grep -rlE "\^=.*<< 13"`（要求同一行真有 `^=`）⇒ 本会话前 **67**、这一批合并后 **65**。
  其中 `trit-count` 一个包里有两份**逐字相同**的
  `random_expr`（`trit-count` 的 bin 与 `crosscheck` 测试各一份，两份都已在 `c71314c` 删掉合并）。
- 新 crate `crates/trit-fuzz`（base 层，只依赖 `trit-core` + `trit-bench`）：`random_trits`、`random_expr`、
  `var_names`，RNG 本体复用 `trit_bench::SeedRng`（同 13/7/17 移位 ⇒ 换包不换序列），并在 `trit-bench` 上补
  `SeedRng::below(limit)`（`limit == 0` 直接 panic，不静默回 0）。
- `trit-count` 两份副本删掉、改吃 `trit-fuzz`：**测试逐条不变**（`cargo test -p trit-count` 16 + 10 全绿，
  语料序列口径相同 ⇒ 没有金样被顺手改掉）。
- 断言 6 条（`crates/trit-fuzz/tests/corpus.rs`）：同种子逐条重放、域封闭（不冒出域外变量）、深度上界、
  `depth=0` 只出叶子、3000 个三值每档落在 800–1200、空变量表判红而不是悄悄全出常量、`var_names` 在 26 处换样式。
- 变异 4 条 **抓住 4 / 存活 0 / 崩溃 0 / 假杀 0**（`python scripts/mutation_check.py --pkg trit-fuzz`）；
  `layers.json` 归位 `trit-fuzz = base`，`test_surface` 台账随之更新。
- **还没做**：CNF/子句夹具（下一步从 `trit-codec`、`trit-dot` 的 stress 语料里收），以及那 60 多份手写 RNG 的逐步改吃——
  这两件都没动别人的承重面，不在本轮范围。

### Added（完成度表对账门 `scripts/model_status.py`：表里的数字改成机器量的）

- `docs/STATUS.md` §2 那张"六个像模型的东西"的表一直是**手填**的（内联 `#[test]`、被 bin 用、`tests/` 提及、判定词）。
  手填的表会烂：代码动了表不动，"已跑通 / 组件"就变成假话——正是用户最反感的迷惑性来源。
- 新门逐行复算四列计数并核对判定词：任一不符 ⇒ 判红；判「已跑通」但 `tests/` 提及 0 且"读数在哪"没指到
  文件/§/PR ⇒ 判红；判定词漂出 §1 词表 ⇒ 判红；**表头读不出来也判红**（失明不等于对上了）。
  `--show` 直接打印复算出来的表行，改表不用手数。
- 第一次对账就抓到我自己写的 5 处不符（列口径从"断言条数"变成"类型名在 tests/ 的代码行提及数"）：
  `DepthNet` 4→**11**、`TpmModel` 0→**2**、`DepthUNet` 3→**7**、`TriModel` 5→**0**（它的覆盖经由 `to_tri()`/`RefCpu`
  发生，按类型名数不到）、`TriModel` 被其他模块用 0→**1**。表已按复算口径重写并在表下写明边界与原因。
- 自测 1 正例 + 7 反证（含"注释行也算提及"这类口径放宽的反证）；变异登记 5 条，
  `python scripts/mutation_check.py --pkg scripts/model_status.py` ⇒ **断言抓住 5，存活 0，崩溃 0，假杀 0**。
- 本轮我自己的两个工具性错误（都是老熟人）：**补丁空操作**——用没有 `assert` 的字符串替换改 `planes()` 签名，
  只有调用点生效；**编码**——自测打印用 `⇒`，中文 Windows 上变异门起子进程是 cp936，直接
  `UnicodeEncodeError` 把"门自己崩了"伪装成测试失败；已在 `main()` 里显式把 stdout 定成 UTF-8，
  并把自测失败行改成行首 `FAIL <例名>`（否则门的"未点名判红"口径会把真抓住误读成没点名）。

### 否证（"下一刀省掉分解/拷贝"——消融实测把它打回去了）

- 消融口径：临时把 `crates/trit-count/src/dpll.rs:91` 的 `decompose(renumbered, m)` 强制走 `None`
  （只是测量，不留在树里；表里 `comps=0` 就是它生效的证据），跑同一个 `--example matching_family`。
- 读数：**8 对** 2.2 ms / 203 节点 → **23.1 ms / 10,019 节点**；**12 对** 4.7 ms / 323 节点 →
  **1807 ms / 729,059 节点**（节点数 ×384，时间 ×385）。消融后 µs/节点反而只有 2.3–2.5（子问题变小了）。
- 结论：分量分解的开销与它省下的搜索**不在同一量级**，所以基线里 µs/节点随规模从 10.7 涨到 47.9 µs
  是"子问题本身变大"的正常结果，**不是分解做多了**。之前记的"下一刀该减 `decompose`/拷贝"作废，
  要再提速得往别处找（分支启发式与缓存键；watched literals 的靶子是传播侧，与本条不冲突）。
- 写回代码注释：`dpll.rs` 头部现在带这组数，免得下一个人（或下一个我）再猜一遍。

### Fixed（`count_cmd.rs` 自己找不到二进制：MSRV 作业里五个测试全红，不是计数命令坏）

- CI 读数：**MSRV (1.88)** 失败的是我新加的 `crates/trit-cli/tests/count_cmd.rs` 5 条，报错
  `failed to run trit binary: Os { code: 2, kind: NotFound }`；根因是我写的取径
  `env("CARGO_BIN_EXE_trit").unwrap_or_else(|| format!("trit{}", EXE_SUFFIX))` —— **cargo 在那个作业里没注入该变量**，
  回退成"让 PATH 去找裸 `trit`"必然找不到。同目录的 `tests/cli.rs` / `capacity_exec.rs` 一直是
  "env 取不到就按 `current_exe()` 往上两级推 `target/debug/trit`"，我没照抄。
- 修法：换成同一把尺（`trit_bin()`），并把静默回退改成**显式判红**（`assert!(bin.exists())` +
  `unwrap_or_else(panic)` 点名路径）——"测试自己找不到二进制"不能伪装成"产品不工作"。
- 复现验证：直接跑 `target/debug/deps/count_cmd-*.exe`（**不经 cargo**，因此没有 `CARGO_BIN_EXE_*`）
  ⇒ 改前 5 条全红于同一行，改后 **5 passed**；`cargo test -p trit-cli --test count_cmd` 本地同样 5 passed。
- 同一次 CI 里 **windows-latest** 挂的是既有 `capacity_exec.rs` 5 条，子进程报
  `thread 'main' has overflowed its stack`（退出码 `-1073741571` = `0xC00000FD`）。
  先按证据排除自己：实测 `std::mem::size_of::<Commands>() = 184` 字节（新变体内联只带来十级字节的增量），
  本机 `cargo test -p trit-cli --test capacity_exec` **5 passed** ⇒ 不像本 PR 的成因；
  重跑该作业再看是否复现（复现就按 Windows runner 的栈/内存面查，不动别人的测试）。

### 否证（`MatNet` 不改名——原本列为"命名整改"的欠账）

- `docs/STATUS.md` §4 第 4 条提议"是组件就改名 `MatHead`"。读码把它**否证**了：
  `crates/trit-parts/src/matnet.rs:3` 写的是独立训练的四类分类器（`conv(3→H) → ReLU → conv(H→H) → ReLU → 全局平均 → 线性(H→4)`），
  不是接在骨干后面的头 ⇒ 叫 `MatHead` 比原名更迷惑。
- 外部 pin 实测（决定改名有没有代价）：全机代码面只有 `crates/trit-parts/src/bin/parts_3d/material.rs` 引用，
  其余 `MatNet` 命中都在同一仓的 worktree 副本里；`crates/trit-parts/Cargo.toml:9` 是 `publish = false`
  ⇒ 本来不受 semver 约束。结论：**维持 `MatNet`**，把它在 §2 表里的判定（组件：1 个 bin 用、无仓内复用）写准。
  迷惑性的修法是判定与读数，不是换名字。

### Added（把「计时夹具」登记成分层能力：权威 = `trit-bench`，两份手写档带实测差）

- `scripts/layers.json` 的 `capabilities` 新增 `bench-timing-harness`：权威 `trit-bench`，镜像两份——
  `trit-ops/src/bin/bench.rs`（最完整的手写档：交错 + min/median/max + 轮内轮换，`trit-bench` 的轮换就是从它抄的；
  该文件被 sess 179ea139 认领中，不悄悄合）与 `trit-parts` 的 `parts-bench`（GPU + 仓外 ckpt，本机跑不起来 ⇒ 无法先验证尺子没换）。
  每条都带 `measured_gap`（A357 迁移前后同档：u64 dispatch 8.1–9.3 vs 手写 7.6–12.2 ps/trit 等；小档量化台阶
  100/200 ns → 67.5/72.8/82.8 ns）与 `why_kept`，门报「能力登记 2 条、第二实现 3 份」绿。
- **我自己写坏过一条复算指针**：先填的是 `cargo test -p trit-ops --release bench`（凭印象猜的），
  实际 `crates/trit-ops/Cargo.toml:14` 是 `[[bin]] name = "bench"` ⇒ 正确口径 `cargo run --release -p trit-ops --bin bench`；
  `parts-bench` 的参数也不是位置参数而是 `--dir <parity 目录>`。两处都按 `Cargo.toml` 与 bin 源码逐字改过——
  复算命令写错等于没有复算尺。

### Added（`trit count models`：把计数引擎接到命令行）

- `trit-cli` 新增子命令 `count models <expr>`（`crates/trit-cli/src/commands/count.rs`，经 `#[command(subcommand)]`
  嵌套，main.rs 只长 6 行、离 800 行的上帝模块门还有 12 行）。参数：`--vars` / `--constraints` / `--binary` /
  `--target true|false|unknown` / `--crosscheck` / `--bdd-max-nodes` / `--json`。
- 实测读数（穷举独立复算过）：`a & b` 为真 **1**；`a | b` 为真 **5**，`--binary a` 收窄到 **4**；
  `a & b` 为**未定 3**；`a & b` 在约束 `!a` 下 **0**；`--bdd-max-nodes 1` 时报
  `BDD 拒（BDD 节点数超过上限 1）` 且 `matches=true / three_way=false`（拒绝不等于不一致）。
- 新测试 `crates/trit-cli/tests/count_cmd.rs`（**5 条**，跑真二进制）。判决性实测：把 DPLL 调用里的
  `&binary` 换成 `&HashSet::new()` ⇒ 只有 `binary_vars_narrow_the_domain` 判红。
- 又踩一次**陈旧 exe** 的坑：变异探针把 `trit.exe` 重编译成被改坏的那版，恢复源码后**没重建**就直接跑，
  于是读到 `--binary a` 报 5（其实是变异体在跑）。重新 `cargo build` 后才报 4。
  顺手把这条做成锁：文本模式加断言 `!stdout.contains("BDD BDD ")`，同一个坑要用测试而不是记性来挡。
- `README.md` 加「模型计数」一节（含上面每条读数与复算来源）；`--bdd-max-nodes` 的适用命令列表补 `count`。

### Added（`DepthNet` 的 `tests/` 端到端：三值格不变量、膨胀可达集、留出泛化）

- 第二个 `tests/` 文件 `crates/trit-parts/tests/depthnet_e2e.rs`（**4 条**，全绿）。与内联 7 条**不重叠**：
  内联测"学斜坡 / 学常数 / mv 门 / save-load / 确定性"，这里测必须跨模块才看得见的东西。
- **三值格不变量**（这条是三进制命题的行为锁，不是权重检查）：把 `c1.w[0]` 换成同一量化格内的另一个值
  （`q(w)=round(w).clamp(-1,1)`）⇒ 三值档前向**逐位不变**；`ternary=false` 档同一个扰动**必须改变输出**。
  两条合起来才排除"标志位被忽略"。判决性实测：`crates/trit-parts/src/tconv/conv.rs:113` 的 `q` 改成恒等 ⇒ **只有这条判红**。
- **量到一个非显然的实现性质**：膨胀核抽头在 ±dil 的**整数倍**上，所以孤立冲击的可达集落在 dil 格点上——
  实测 `dil=1` 依赖 16 个像素（{0,1,2,3}²）、`dil=2` 最远 (6,6)、`dil=3` 最远 (9,9)、`dil=5` 最远 (15,15)。
  第一版夹具选了"角落 (15,15)"，理由是"离冲击够远"，结果 15 不在 `dil=3` 的格点上 ⇒ **报红的是夹具不是实现**。
  改成 `(6,6)`（`dil=1` 无关 / `dil=3` 相关）后成对判据成立；`crates/trit-parts/src/tconv/conv.rs:151` 的 `self.dil` 改成常量 `1` ⇒ 这条判红。
- **留出集泛化**（不是训练集）：3 个方向训练、第 4 个方向（反对角）从未出现，1200 步后 MSE **0.1710 → 0.00620**（27.6×）。
- **部署构成**：`cin=6 / pyr=1 / dil=2 / med=-0.75 / iqr=1.25 / 量化档(1,1,0)` 经 `save`→`load` 全字段一致且前向逐位一致；
  未知 magic 的报错点名 `不是 DCN1/DCN2/DCN3/DCN4`（不吞成"读出来了"）。
- `docs/STATUS.md`：§2 表格 `DepthNet` 的 `tests/` 从 0 改 **4**，新增 §2.3 记读数与两条变异；
  §4 第 3 条收口（仍欠 `DepthHead`/`MatNet`，但按 §1 它们是组件，没有端到端可言）。
- 本轮我自己的又一次同型错误，如实记（`docs/STATUS.md` §3 有台账）：改 `planes()` 签名时用了一次没有 `assert` 的字符串替换，
  **补丁空操作**（只有调用点的 `&` 生效、函数签名没改），靠编译报错才发现——判据的输入必须是刚读到的。

### Added（`trit-parts` 第一批 `tests/` 级端到端断言：`DepthUNet` 与 `TriModel` 从"已实现未测"翻篇）

- 新文件 `crates/trit-parts/tests/models_e2e.rs`（**9 条**，`cargo test -p trit-parts --test models_e2e` 全绿）：
  此前 `crates/trit-parts/tests/` **一个文件都没有**，六个"像模型的东西"的断言全在实现文件的 `mod tests` 里。
  这条链选的是**不依赖 `gpu` feature** 的那一段（`tpm::from_net` / `net::Net` 都在 `gpu` 后面，CI 默认特性跑不到），
  改成加载随仓的 `models/parts_id8118.tpm`（13 层 3→32→…→32→16）→ `to_tri()` → `RefCpu::forward`。
- 读数（2026-11-05 实测）：`DepthUNet` 16×16、h=4、301 步 MSE **0.3602 → 0.01051**（34×），
  左右两半均值 **−0.586 / +0.580**（目标 ∓0.6）——只看 MSE 会放过塌成常数的解，所以加区域判据；
  全 false 掩码一步 ⇒ 前向输出**逐位不变**；`save`→`load`→前向**逐位一致**，坏头报 `不是 U1` 不 panic。
- 三值不变量 + 部署语义：13 层每个 `|E|` 要么 0 要么等于该通道 `|scale|`；`to_tri()` 的 E 与 `TpmLayer::effective()`
  **逐位相等**（防止中间混进第二次量化）；`truncate_head(4)` 后留下的 4 个平面逐位不变。
- **金样指纹**（FNV-1a 64）：res=8 `f6de046f0b41c1f6`、res=16 `05f25dc40107c04a`。判决性实测：
  把 `RefCpu::pool` 的 `m.max(v)` 换成 `(m+v)/2.0` ⇒ **只有金样这条判红，其余 8 条全绿**
  ⇒ 没有这条 pin，池化写错根本拦不住。这就是"结构测试冒充端到端"的差别，也是 `docs/STATUS.md` §2.2 写它的原因。
- 尺子自证：`compare_nhwc(a,a)` 报 `(1.0, 0.0)`；翻掉一个像素的 argmax ⇒ 一致率 319/320（既判红又不至于"改一个像素判整帧"）。
- 本轮我自己的两个夹具错（都当场被门/红抓出，写进 `docs/STATUS.md` §3）：① 第一次"抬平面 0"抬的就是本来就是
  argmax 的通道 ⇒ 断言红但其实没测到尺子；② 重算覆盖表时用 `grep -c` 单文件不带文件名，被 `awk -F:` 取空 ⇒
  六个类型全报 0，看着像"补的测试没生效"。
- `docs/STATUS.md` §2 表格随之更新：`DepthUNet`/`TriModel` 判**已跑通**（CPU 参考层），
  当时 `tests/` 覆盖仍是 **0** 的还有 `DepthNet`、`DepthHead`、`MatNet`（`DepthNet` 由下一条补掉）。

### Added（能力句门 + 账本去重判定，把"我以为做完了"变成机器判）

- 新门 `scripts/claims_evidence.py`：能力面（`README.md` + `docs/**.md`）里出现完成类动词
  （支持/已实现/已完成/达标/已跑通/已验证/已落地/已修/已合…）却**既无读数也无复算指针** ⇒ 判红；
  读数必须带单位（"提升 30"不放行）；指针接受反引号命令、`文件.rs:行`、`PR #N`、`§`、`A<编号>`。
  **CHANGELOG 明确不算能力面**（历史叙述，"已修 X"是记录不是声明）。
  存量如实进棘轮基线：18 个文件共 **76 句**（`docs/GENERAL-PLAN.md` 11 句最多），只许变少。
  自测 3 正例 + 3 反证；变异 4 条 **caught 4 / survived 0**。
- 上一轮立的 `scripts/tech_collide.py` 补上**账本一半**（`judge_ledger`）：同一编号出现多次 ⇒ 判红，并区分
  「**编号被两件事复用**」（标题不同，"说 A 完成了指哪一件？"）与「同一件事重复登记」；
  同条目 open 与 `[x]` 并存也判红。实跑在真账本抓到 **8 对复用**（A129/A130/A131/A134/A153/A155/A157/A267），
  已带行号立成 LEDGER 独立条目；去重要由原作者改号，我没有替别人重编号。
- 我这轮三次同类自错，全部当场被自己的门抓出并改正，不写进"已完成"：① `expect` 反向逻辑写错两次
  （正例被当失败、失败被当通过）；② 变异写成 `re.compile(...) and re.compile(...)` 的**等价变异**（存活，换成实削弱）；
  ③ 首版把 CHANGELOG 纳入能力面导致 26 句误报（收窄口径）。
- `docs/SCOPE.md` 的「规矩 ↔ 门」对照表补两行（能力句、同技术撞车）；`docs/STATUS.md` §1 第一条欠账划掉。

### Added（同技术撞车门 + 完成度口径，反"我以为做完了"）

- 新门 `scripts/tech_collide.py`（只读，不改认领表与技术索引）：认领门过去只比**路径**相交，
  所以两个人在不同文件里造同一个轮子永远不会撞车。本门读 `CLAIMS.md` × `TECHMAP.json`，分三档：
  两条在效期声明命中**同一条目** ⇒ **拦**并双方点名（附对方条目的 title/why/实测读数）；
  命中的是**不同条目但共享 ≥2 个标签** ⇒ **只警**，把对方读数与理由印出来，要求 PR 写清适用域差异
  ——**换了域不算重复**（"你这个不行不代表别的领域不行"）；声明命中不到任何条目 ⇒ 提示先登记索引。
  读不到索引/声明 ⇒ 判红（不知道有没有撞车不等于没撞车）。self-test 1 正例 + 4 反证，变异 5 条 caught 5。
- 新 `docs/STATUS.md`：定四个状态词（**已跑通 / 已实现未测 / 组件 / 已否证**），并把"能力句必须带复算命令 + 读数"
  写成口径；随后按口径量了 `trit-parts` 六个"像模型的东西"：只有 `DepthNet`（4 个 bin、7 条内联测试、有清单与复核读数）
  与部分 `TpmModel` 够得上已跑通；`DepthUNet`/`TriModel` 是**已实现未测**，`DepthHead`/`MatNet` 是**组件**。
  最刺眼的一列是 `crates/trit-parts/tests/` 里**0 个文件**提到这六个类型 —— 所有断言都是同文件内联单点测试。
  表里附了可重跑的复算尺。
- 我自己这一轮的两个测量错误也写进 STATUS §3/§4：第一次 grep 漏算内联 `#[test]`（得出"全都没测试"的错结论，
  改正后才有了这张表）；以及"门"字当前只意味着**本地判红 + 变异钉住**，三个新门都还没进 CI（`.github` 被别的会话认领中）。
- 门第一次实跑就抓到 **8 条拦**：交接账本里**同一编号被两件事复用**（`A129` 既是"化学仓 trit-chem M0"
  又是"三值卷积栈 vs MLP"；`A130` 同理）⇒「A130 完成了」无法判定指哪件，这正是"我以为做完了"的最硬来源。
  已写进 `docs/STATUS.md` §3.5，修法与"取号即复验唯一"的纪律也记在那儿；去重是账本侧的活，不由本 PR 代做。
- 明确没做（§4 欠账）：**能力句的门还没写**——"必须带命令 + 读数"现在还是文字。设计已定：扫 README/docs 的能力句，
  缺命令或缺数字判红，存量进棘轮基线只许变少（同 `docs_hygiene` 的做法）。下一步先做它，再谈端到端断言补齐与 `MatNet` 改名。

### Added（`trit-bench`：把 8 份手写 xorshift 与不交错计时收成一份底件）

- 立项判据是清点实测（不是"感觉重复"）：仓内同型 `xorshift64` 手写副本 **8 份**；五处主要 bench 里
  **3 处完全不交错**（热漂移会把 32% 读成 13%）、**2 处只报单次或总均值**（无 min/median 概念），
  多数没有 `black_box`。最完整的是 `trit-ops/src/bench.rs`（交错 + min/median/max + 规模档），
  它的"轮内轮换起始位序"做法被抄进本 crate。
- 新 crate `crates/trit-bench`（base 层，纯 std、零依赖）：`SeedRng`（确定性三值序列，种子 0 防退化）、
  `Bench`（登记实现 → `run(rounds)` 交错 + 每轮轮换位序；`reps(n)` 在计时段内重复并取平均；
  `black_box` 兜住返回值）、`Spread`（min/median/max + `ns_per_unit`/`ps_per_unit`）。
- 复算尺迁过去并且**尺子没变**：`benchmarks/dot_variants` 改用 trit-bench 重跑 A357，读数与手写版同档 ——
  u64 派发 8.1–9.3 ps/trit（手写 7.6–12.2）、u64 便携 12.7–12.8（12.2–12.5）、
  u32 镜像 48.5–52.3（48.1–50.7）、i32 标量 170.8–246（168.6–183.5）。
- **量出一个真问题**：小档位（8192 trits）整个点积只有 1–2 个 tick（本机 `Instant` 分辨率约 100 ns），
  手写版报的 min=100.0 / med=200.0 ns 就是量化台阶本身；加 `reps` 后同一档报出
  min=67.5 / med=72.8 / max=82.8 ns，台阶消失 ⇒ 以后所有 bench 默认要在计时段内重复。
- 归位与文档：`layers.json` 登记 `trit-bench = base`，并把 base 的定义**明确拓宽**为
  「值域/代数/编码 + 不需要理解上层语义的公共底件（测量与夹具）」，`docs/LAYERS.md` §1 同步改（不是悄悄塞）；
  README 加一行；ROADMAP §2 的 `trit-bench` 划掉，下一步迁其余 4 份 bench。
- 测试 9 条（确定性、三值分布、种子 0 不退化、分位数口径、单位换算、轮内交错且轮换位序、
  `reps` 真按次数放大并平均、`reps(0)` 安全、标签对齐）。变异 5 条 **caught 5 / survived 0**。
- 三处被自己的门/现实逼出来的纠正，如实记：① 第一版 `seed_zero_does_not_degenerate` 断言的是"不全为 0"，
  而退化序列其实是**全 -1**（量化偏移）⇒ 变异存活，问题是**我的断言不判决**；改成"不许退化成常数序列"才抓住。
  ② `Bench` 初版用 `Box<dyn FnMut>` 要求 `'static`，逼调用方 clone ⇒ 改成带生命周期 `'a`，允许直接借用。
  ③ 本轮我先在旧分支上做，那片没有上一轮的文档与卫生门、CHANGELOG 还是被覆盖后的 29 字节，
  于是条目被一次没有 assert 的 `replace` 静默丢弃；改动整体搬到 main 之上重做，这次插入前先断言锚点与文件规模。

### Added（trit-wspace：跨片 oracle 表复用 + 三值任务向量）

- 分片 header 新增 `oracle_parent` + 增量 `oracles`：后续分片只写**新增**验证集，前面的直接复用；
  解析时把父表拼成有效表（记录仍用 `oracle_index`），检查点也携带有效表以便续放；
  `verify_shard` 核对父指针、父表前缀与增量摘要。
- `TaskVector`（`task.rs`）：`base → tuned` 的 trit/偏置差分（忽略 scale 标尺），带基准校验和；
  `merge_tasks` 按坐标对**目标 trit**投票：票和取符号、平票保留基准、全体投 0 取 0。
  CLI `task-merge <base> <tuned>...`；MCP `wsp_task_merge`（工具 15 → 16）。
- 读数：3 条共享验证集的日志切 2 片后，第二片 header `oracle_parent=0`、`oracles=[]`，
  文本里不再出现第二份验证集；检查点续放仍解析继承表。disjoint/consensus/tie/majority
  四类投票与基准校验均有断言。
- 测试 137 → 146 + 1 doctest；变异 111 → **123 条，123/123 caught**；test_surface 2,282 → 2,319（合并 main 新增测试后）。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene / MSRV 1.88 全过。

### Added（trit-wspace：分片检查点与续放）

- `Checkpoint`：分片边界处的工件 + 下一个分片号/已消费条数/链头 + 应用/回滚/跳过/行为核对计数；
  `ShardReplay::checkpoint` 取点、`ShardReplay::resume` 续放；续放报告的计数与整段重放一致。
- CLI `audit-shards` 新增 `--checkpoint-every N --checkpoint-dir D`（写 `checkpoint-NNN.json`）
  与 `--resume <checkpoint>`（先流式验前缀链、比对条数/链头，再从检查点工件续放）。
- MCP `wsp_audit_shards` 接受 `checkpoint` 与 `checkpoint_every`，返回 `resumed` 与 `checkpoints`。
- 读数：3 片日志在首片后取点续放，报告逐项等于整段重放；检查点链头/条数/工件被改都会报错；
  CLI 2 片日志写 2 个检查点并从第 1 个续放到同一最终校验和。
- 测试 135 → 137 + 1 doctest；变异 102 → **111 条，111/111 caught**；test_surface 2,371 → 2,373（合并 main 移除 trit-vcs 后总表为 2,282）。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene / MSRV 1.88 全过。

### Added（trit-wspace：程序组合与条件分支脚本）

- `Script`：把 `Program` 组合成 **原子序列**（默认，任一步失败/回滚则整段恢复原样；
  `.atomic(false)` 保留已成功步骤）或 **条件分支**（当前完整行为等于 `when` 时走 `then`，
  否则走可选 `otherwise`）。报告是树形 `ScriptReport`（`steps` / `matched` / `chosen` /
  `rolled_back` / `final_signature`），`failed()` 统一判定单步未应用、序列回滚、分支失败。
- 线格式 `type = step | sequence | when`；`behavior` 用完整逐样本输出表示（不是指纹），
  `wire::script_to_value` / `script_from_value` 往返一致。
- CLI `script <artifact> --script <json> --oracle <json> [--out]`；MCP `wsp_run_script`
  （工具 14 → 15）。
- 读数：break→bad-fix 原子序列失败后两步都回滚（网络逐位等于输入）；`atomic=false` 保留
  break；条件分支在打坏/未打坏网络上分别走 `then`/`otherwise`，无 `otherwise` 时不动。
- 测试 128 → 135 + 1 doctest；变异 95 → **102 条，102/102 caught**；test_surface 2,350 → 2,371。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene / MSRV 1.88 全过。

### Added（trit-wspace：分片 manifest + MCP 分页按片发送）

- `ShardManifest`（`manifest.rs`）：记录每片的文件名、序号、起止、链头与**文本摘要**；
  `verify_texts` 核对数量/顺序/条数/链头/摘要。CLI `shard` 写 `manifest.json`，
  `audit-shards` 有清单时按清单读文件、逐片核对摘要，缺片/清单外分片/内容替换直接报错；
  无清单时退回按文件名排序。
- MCP `wsp_shard` 支持 `start` / `limit` 分页（结果带 `total` / `next` / `manifest`），
  可按片取回；`wsp_audit_shards` 接受 `manifest` 并先核对再验链/重放。
- 读数：2 片日志分页取回后重放与整日志一致；篡改清单摘要、删片、放额外分片、追加空白
  均被拒绝。测试 126 → 128 + 1 doctest；变异 87 → **95 条，95/95 caught**；
  test_surface 台账 2,348 → 2,350。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene / MSRV 1.88 全过。

### Added（trit-wspace：分片流式校验与重放）

- `ShardCursor`：逐个 `push(text)` 解析并验链（序号、父链头、`count`、逐条 `chain`、本片
  `head`），读完即可丢弃分片；`entries` / `head` 随读随记。
- `ShardReplay`：读一片、校验一片、应用一片；内部用增量 `ReplayState`，不保留分片文本，
  `finish()` 给出与原日志一致的 `ReplayReport` 与最终工件。
- CLI `audit-shards` 改为流式逐文件读取，新增 `--out <path>` 直接落盘流式重放的最终工件。
- 读数：2 片/3 条日志流式重放与整日志重放报告逐项相同（applied 2 / skipped 1 / 校验和一致）；
  乱序分片、篡改父链头在游标处即被拒绝。
- 测试 124 → 126 + 1 doctest；变异 84 → **87 条，87/87 caught**；test_surface 台账 2,333 → 2,348。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene / MSRV 1.88 全过。

### Added（trit-wspace：审计日志分片 + 分片内 oracle 表）

- `AuditLog::into_shards(max_entries)` → `ShardedLog`：长日志按条数切分，每片首行是
  `v=2 / kind=wspace-shard` 的 header（`shard` / `first_seq` / `count` / 父 `prev` / 本片
  `head` / `oracles` 表 / `oracles_digest`）。记录行保持 v1 链字段，验证集改成
  `oracle_index` 指向本片表项（同一验证集每片只存一次）。
- `ShardedLog::verify_chain` 做跨片校验：分片序号/序号起止连续、父链头与上一片 `head`
  衔接、每条 `chain` 可重算、表无重复/无未引用项/摘要匹配；`replay_net` 跨片重放并核对
  权重链与行为链。
- CLI `shard <log> --size N --out <dir>`（原子写入 `shard-NNN.jsonl`）、
  `audit-shards <dir> [--artifact <initial>]`；MCP `wsp_shard` / `wsp_audit_shards`
  （工具 12 → 14）。
- 读数：3 条共享同一验证集的日志切 2 片，每片 oracle 表 1 项；记录行不再内嵌 `oracle`；
  分片重放最终校验和与单文件日志一致。篡改 header `prev`/`head`/`count`、oracle 表内容、
  丢片/乱序、`oracle_index` 越界均报错。
- 测试 117 → 124 + 1 doctest；变异 75 → **84 条，84/84 caught**；test_surface 台账 2,323 → 2,333。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：行内定位按活跃度选点）

- `localize_row` 的 `max_trits` 预算不再按固定步长抽样：先统计每个位置在样本上的
  **实际活跃次数**（权重为零、或该列输入恒为零的位置得 0 分；隐藏层用上一层激活，
  不是原始输入），按分数选点并仍按位置顺序探测；报告新增 `selection=adaptive` /
  `stride=0`，全量时 `selection=all`。
- 读数：权重 `[1,1]`、偏置 0 的两列网络在 `max_trits=2` 下，固定步长只看 `{col0, bias}`
  会漏掉被破坏的 col1；改为活跃度选点后探到 col1 并给出 `after_loss=0` 的修复。
  恒零输入列与隐藏层激活两条反例分别钉住打分输入。
- 测试 115 → 117 + 1 doctest；变异 71 → **75 条，75/75 caught**；test_surface 台账 2,321 → 2,323。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：pilot 消融校准的选行）

- `probe_rows_adaptive` 升级为 **pilot 校准**：每个隐层先 pilot 一条静态分数最高的行，
  实测清零/取反的 `changed` 作为该层的校准权重；消融无效的 pilot 行直接丢弃，
  其余预算按“活跃优先 → 层权重 → 静态分数”填满；输出层行仍钉住。
- `ProbeReport` 新增 `pilot_rows` / `pilot_kept`（线格式同名）。
- 读数：构造“高活跃但下游无效”的行——pilot 把它丢掉，`budget=2` 选到真正承重的
  layer1 r0；`budget=3` 再补 layer0 r0；全零行不选。
- 测试 114 → 115 + 1 doctest；变异 67 → **71 条，71/71 caught**；test_surface 台账 2,320 → 2,321。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：行内 trit 定位）

- `localize_row`：在单行内逐位置（权重 + 偏置）试替代值，整验证集复核（`after_loss` /
  `gain` / `changed` / `fixed` / `broken`）；`max_trits` 超了按固定步长抽样并标 `sampled` / `stride`。
- `localize`：两级读取——自适应行探针选 top 行，再对每行做行内定位。
- CLI `localize <artifact> --oracle <json> [--rows K] [--row-budget N] [--max-trits N] [--top-trits K]`；
  MCP `wsp_localize`（工具 11 → 12）。
- 读数：打坏的 XOR row0 的 top trit `after_loss=0`；`[6,1]` 的 7 个位置在 `max_trits=3` 下
  `stride=3`、`probed=3`、`evaluated=6`；两级定位选到活跃 row0、排除全零 row1。
- 测试 109 → 114 + 1 doctest；变异 61 → **67 条，67/67 caught**；test_surface 台账 2,315 → 2,320。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：行级探针的自适应选行）

- `probe_rows_adaptive` / CLI `--adaptive` / MCP `probe.adaptive`：预算不足时不再固定步长，
  先用一次前向统计每行 pre-activation 的**活跃次数与裕量**，优先探“真正在工作”的行，
  并**钉住输出层行**；报告 `selection=adaptive`、`stride=0`，仍是明确标注的抽样。
- `Net::pre_activations`：返回每层每行的整数 pre-activation，供选行/后续读取使用。
- 读数：权重非零但在 oracle 上从不激活的行不会被选（专门构造的 activity 用例）；
  全零行被排除；`budget=1` 时只选输出行。
- 测试 103 → 109 + 1 doctest（新增 1 条 pre-activation、4 条自适应选行、1 条 MCP 自适应）；
  变异 56 → **61 条，61/61 caught**；test_surface 台账 2,309 → 2,315。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：行级消融探针 / 大网读取）

- `probe_rows`：逐行清零 / 取反，测整验证集上的行为漂移（`changed` / `fixed` / `broken` /
  `after_loss` / `gain`）。成本 `2×行数×样本`，与行宽无关；`budget>0` 且超预算时按固定步长
  均匀抽样，报告里明确标 `sampled` / `stride`，不做静默截断。
- `Oracle::sampled_behavior`：没有验证集时，用网络当前行为生成确定性随机探针集
  （同一 seed 同结果，`before_loss=0`），供大网读取使用。
- CLI `probe <artifact> --oracle <json> [--budget N] [--top K]`；MCP `wsp_probe`（工具 10 → 11）。
- 读数：XOR 输出行清零 `changed=4`、`after_loss=4`；`[2,5,4]` 的 9 行在 `budget=3` 下
  `stride=3`、`probed_rows=3`，选中 `(0,0)/(0,3)/(1,1)`。
- 测试 97 → 103 + 1 doctest（新增 5 条探针回放/预算/采样验证集 + 1 条 MCP 探针）；
  变异 51 → **56 条，56/56 caught**；test_surface 台账 2,278 → 2,284。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：单样本解释）

- `explain_sample`：先对全部候选只做**这一个样本**的前向，算 `flips` / `fixes`；
  按 `(fixes, flips, 坐标)` 取 top-K，再做整验证集复核，给出 `after_loss` / `gain`。
  `top=0` 表示全部复核（小网）。
- CLI `explain <artifact> --oracle <json> --sample N [--top K]`；MCP `wsp_explain`（工具 9 → 10）。
- 读数：打坏的 XOR 样本 0 的 top 候选 `fixes=true`、`after_loss=0`、`gain=2`；
  `[2,3,1]` 网 `top=4` 时 `evaluated=26`、`fully_evaluated=4`。
- 测试 92 → 97 + 1 doctest（新增 4 条解释不变量 + 1 条 MCP 解释）；变异 46 → **51 条，51/51 caught**；
  test_surface 台账 2,273 → 2,278。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：候选直用）

- `wire::patch_from_candidate` 接受 `{"edit": {...}}`（单点）或 `{"edits": [...]}`（组合），
  把 `wsp_propose` 的候选直接变成补丁；空候选、非法 op 都报错。
- CLI `apply-candidate <artifact> --candidate <json> ...`；MCP `wsp_apply_candidate`（工具 8 → 9）。
  两者都支持 `require_after`（失败原样回滚）；可选把本次编辑追加进 JSONL 审计日志
  （MCP 返回更新后的日志文本，不写盘；CLI 的 `--log` 写盘）。
- `patch` 与 `apply-candidate` 共用同一条执行路径（`perform_patch`），避免两条入口判决分叉。
- 测试 88 → 92 + 1 doctest（新增 1 条候选线格式、3 条 MCP 直用/回滚/日志）；
  变异 42 → **46 条，46/46 caught**；test_surface 台账 2,269 → 2,273。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：三编辑批量提议）

- `analyze_triples`：枚举全部**不同坐标**的三点编辑组合，实测 `after_loss` / `fixed` /
  `broken` / `changed` 并按 `gain` 排序；组合数超过 `max_triples` 报 `CombinationBudget`。
- CLI `propose --depth 1|2|3 [--max-triples N]`（`--pairs` 仍是 `depth=2` 的别名）；
  MCP `wsp_propose` 增加 `depth` / `max_triples`，返回 `depth=1|2|3`。
- 读数：一个真实三点破坏（layer0 三个 trit 置 0）单点与配对都修不到 0，三组合 top 修到 0
  且可回放；`[2,2,1]` 评估 672 组、`[2,3,1]` 评估 2,288 组（均排除同坐标组合）。
- 测试 83 → 88 + 1 doctest（新增 4 条三组合不变量/预算 + 1 条 MCP depth=3 回放）；
  变异 37 → **42 条，42/42 caught**；test_surface 台账 2,264 → 2,269。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：验证集内容寻址）

- 同一验证集只在日志第一条内嵌，后续条目写 `oracle_ref`（向前指向首条序号）；
  解析时解析成完整 oracle 供重放核对，序列化仍写回 ref。不同验证集不去重。
- `oracle_ref` 越界 / 自指 / 与内嵌 `oracle` 同时出现都直接判错；指向没有验证集的条目也判错。
- 测试 80 → 83 + 1 doctest（新增 3 条去重/错引用不变量）；变异 34 → **37 条，37/37 caught**；
  test_surface 台账 2,260 → 2,264。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py / docs_hygiene 全过。

### Added（trit-wspace：两编辑批量提议）

- `analyze_pairs`：枚举全部**不同坐标**的点编辑对，实测 `after_loss` / `fixed` / `broken` /
  `changed` 并按 `gain` 排序；候选对数超过 `max_pairs` 直接报 `PairBudget`，不静默截断。
- CLI `propose --pairs [--max-pairs N]`；MCP `wsp_propose` 增加 `pairs` / `max_pairs`；
  返回里 `depth=1|2` 区分单点与配对。
- 读数：两处 trit 破坏后单点提议全部 `after_loss>0`，配对 top 修到 0 并可回放；
  `[2,3,1]` 的 26 个候选给出 312 对（325 对减去 13 对同坐标）。
- 测试 80 + 1 doctest（新增 5 条配对不变量/预算/同坐标过滤）；变异 29 → **34 条，34/34 caught**；
  test_surface 台账 2,254 → 2,260。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py 全过。

### Added（trit-wspace：审计日志的行为链）

- `record_with_oracle`：记录时存下验证集规范 + 前后**行为指纹**；`replay_net` 同时核对
  权重链（`before`/`after` 校验和）与行为链（`behavior_before`/`behavior_after`），
  报告新增 `behavior_checked`（实际核对条数）。
- 防日志爆掉：单条记录最多存 4,096 条验证集，超过直接报错。
- `recompute_chain`：日志合并/手工修订后重算整条链（不验证已有内容）；
  行为指纹被改但链重算过时，`replay` 仍会按行为链报错。
- CLI：`patch --log --oracle` 记行为链；`audit` / `replay` 输出 `behavior_checked`。
- 测试 74 + 1 doctest（新增 3 条行为链不变量/超限/错配）；变异 24 → **29 条，29/29 caught**；
  test_surface 台账 2,251 → 2,254。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(679, 0 超) /
  publish_graph / hazard_gate(0) / test_surface / layers.py 全过。

### Added（trit-wspace：可重放的编辑审计链）

- 新模块 `audit`：JSONL + FNV 哈希链。每条记录 `before` / `after` 校验和、补丁、改动量、
  `applied` / `rolled_back`、`prev` / `chain`；`verify_chain` 抓篡改与乱序，
  `replay` / `replay_net` 从初始工件逐条重放并核对每一步校验和。
- 不变量：回滚条目与未应用条目必须前后同校验和（工件不会被留在半改状态），
  `record` 直接拒绝不自洽的记录。
- CLI：`patch --log`、`audit <log> [--artifact]`、`replay <log> --artifact --out`；
  MCP 新增 `wsp_audit`（工具 7 → 8）。
- 测试 71 + 1 doctest（新增 7 条审计链不变量、1 条 MCP 审计回放、CLI 追加日志/验链/重放/篡改）；
  变异 18 → **24 条，24/24 caught**；test_surface 台账 2,233 → 2,251。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget / publish_graph /
  hazard_gate / test_surface / layers.py 全过。
- 本机 release 二进制与 MCP 服务已按新工具清单重装（8 工具）。

### Added（trit-wspace：单点编辑提议器）

- 新模块 `analyze`：枚举全部点编辑（改一个 trit / 偏置），对每条**实测**
  `after_loss` / `fixed` / `broken` / `changed`，按 `gain` 降序、失配数升序、坐标字典序排序。
  候选里的数字不是打分估计，回放补丁必须逐项相等。
- CLI 新增 `propose`；MCP 新增 `wsp_propose`（工具数 6 → 7）。
- 读数：2-2-1 XOR 被单 trit 打坏后，top 候选 `after_loss=0`；
  单层 2→1 网络没有任何单编辑能把 XOR 修到 0，但常量输出能把 4 条失配降到 2 条。
- 测试 59 → **64 + 1 doctest**（新增 4 提议器不变量、1 MCP 提议回放）；
  变异 13 → **18 条，18/18 caught**；test_surface 台账 2,228 → 2,233。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(672 文件 0 超) /
  publish_graph / hazard_gate(0 findings) / test_surface 全过。
- 本机 release 二进制已重装（`~/.qoder/bin/trit-wspace.exe`），MCP 工具清单已含 `wsp_propose`。

### Added（trit-wspace：模型/脚本工具面）

- 新二进制 `trit-wspace`：`read / verify / patch / repair / diff / merge / mcp` 七个子命令；
  输入 `-` 读 stdin，报告一律 JSON，`--out` 用“临时文件 + 改名”落盘，避免半写。
- 补丁线格式 `version=1`（`set_trit / set_bias / set_scale / swap_rows / negate_row`），
  模型可直接生成、人工可逐条审；验证集支持显式 `inputs/outputs` 与紧凑 `domain/vars/table`
  （boolean 用 `0/1/x`，ternary 用 `-0+`，字典序）。
- MCP stdio 六个工具：`wsp_read`、`wsp_verify`、`wsp_patch`、`wsp_repair`、`wsp_diff`、`wsp_merge`。
  无状态（每次从 WSP1 文本开始）；错误返回 `isError=true`；工具清单 2,381 B / 657 tokens（本机粗估）。
- `ops` 统一 CLI 与 MCP 的判决路径：补丁仍走事务式 `Patch`/`Program`，修补仍只返回精确解。
- 测试 38 → **59 + 1 doctest**（新增 3 CLI 端到端、11 MCP、7 线格式）；
  变异 7 → **13 条，13/13 caught**；test_surface 台账 2,207 → 2,228。
- 门禁：fmt / clippy(-D warnings) / doc(-D warnings) / test / module_budget(670 文件 0 超) /
  publish_graph / hazard_gate(0 findings) / test_surface 全过。
- 本机已把 release 二进制装到 `~/.qoder/bin/trit-wspace.exe` 并注册为 MCP 服务
  （`trit-wspace mcp`，注册 key `trit-wspace`）；工具目录需重启/重载 App 后出现。

### Added（trit-wspace：三值权重空间编程）

- 新 crate `crates/trit-wspace`（实验层，`publish = false`）：把权重当源码的
  **读 / 写 / 验证** 闭环，不做梯度、不改 f32 latent。
- 表示：`Net`/`Layer`（三值权重 + 三值偏置 + 每行 f32 scale），WSP1 规范文本
  （每 trit 一个字符、一行一个神经元、FNV-1a 校验和、解析时允许注释但不进规范形式）；
  `codec_round_trip_is_exact_and_canonical` 钉住逐位往返，改任一 trit 必报校验和错。
- 编辑：`Edit`（改 trit/偏置/scale、换行、整行取反）+ `Patch`（先整体校验再应用）
  + `Journal`（逆序逐位撤销）；`Program` 带前置/后置行为条件，后置失败原样回滚。
- 搜索：`repair` 无梯度求精确补丁。状态空间 `3^权重数 ≤ 20 万` 时按编辑数逐层 **BFS**，
  首次命中的层数就是最小编辑数；超过后走半径 1/2 穷举 + 按 `(失配数, 裕量能量)` 排序的束搜索。
  返回 `None` 而不是“差不多对”。
- 合并：`align` 用贪心行匹配消掉隐藏单元置换对称性，`merge_vote` 做逐点符号投票；
  `merge_aligned` 对“同一模型换了隐藏单元编号”能精确还原。
- 关键负结果：从零网络到 2-2-1 XOR 的汉明距离恰好是 **9**（全部 9 个参数都非零，
  穷举可证），束搜索在 loss 平台上会丢路；改成小状态空间完备 BFS 后才稳定命中。
  这也说明 WSP 的真正优势是“改已有工件”，不是从零训练。
- 读数：测试 **37 条 + 1 doctest**（8 单元 + 21 不变量 + 8 编程语义）；
  2-2-1（带偏置）**穷举 19,683 个配置覆盖全部 16 个二元布尔函数**；
  任意单 trit 破坏都能被**一条编辑**修回；两处破坏在两条内修回。
- 变异：`scripts/mutants/trit-wspace.json` 登记 7 条，
  `mutation_check.py --pkg trit-wspace` **caught 7 / survived 0**（0 崩溃红、0 编译红）。
- 门禁：`cargo fmt --all --check`、`cargo clippy -p trit-wspace --all-targets -D warnings`、
  `cargo test -p trit-wspace`、`module_budget`（662 文件 / 0 超预算）、`publish_graph`、
  `hazard_gate`（0 findings）、`test_surface`（2207 条 / 新增单位已登记）全过。
- 边界（诚实缺口）：只做符号激活前馈网络；验证是有界穷举；大规模网络没有完备搜索，
  也没有“自然语言 → 补丁”的模型；外部 WSP 报道（2026-11-02 MIT CSAIL，Astra 读写
  Qwen3.5-0.8B 原始权重）**未复现**，只借用其接口形态。

### Added（漂移门：校准读数对账，变坏即红）

- `trit-net::netsec::drift`：基线校准读数（`docs/SECURITY-NET-BASELINE.json`，
  Friday-16-02 200k 行、与 M1 §读数逐位一致）与当前读数按 band 逐条对账
  ΔFPR/ΔTPR/Δ弃权，**FPR 升 >0.1 / TPR 降 >0.1 / 弃权升 >0.2 任一即红**
  （阈值可调）；**fail-closed**：缺 band、多 band、坏 JSON、非有限读数、
  负/NaN 阈值一律红——对不上账的「绿」没有含义。
- `trit-net drift <基线.json> <当前.json> [--max-*-delta F]`：JSON 判决输出，
  红则退出码非零。实测：基线自比绿；M1.6 变体对 M1 基线红 rc=1
  （读数变了必须显式重生成基线并在提交说明里给理由）。
- 边界（🔴）：只对账不归因——漂移原因（分布漂移/攻击类型/代码回归）是人的
  工作；CI 接入取决于数据集可得性（335 MB 不入库），流程见
  `docs/SECURITY-NET.md` §M1.6 §漂移门。
- 测试 `tests/drift.rs` 10 条（绿路径/三方向触红/缺 band/多 band/坏 JSON/
  非法阈值/多理由累积）；变异门 +2（FPR 方向写反、结构性问题被忽略）。

### Changed（M1.6 训练器与阈值：mini-batch + 良性尾部，真实读数）

- `trit-net::train`：`TrainOptions.batch_size`——`0/1` = 全批（旧行为）；`k>1` =
  每轮按 `seed ^ epoch` **确定性洗牌**（Fisher–Yates，同参重跑逐位一致），每
  `k` 条累积一次梯度更新。CLI `calibrate --batch N`。
- `trit-net::netsec::calibrate`：`Config.benign_tail: Option<f64>`（CLI
  `--benign-tail F`）——分位数锚在**良性子集**（`Bias::High` 取
  `[良性 P(0.5-b), 良性 P(1-tail)]`，Low 镜像），攻击占比高时不再被攻击分布
  把死区拖走。
- 真实读数（Friday-16-02 DDoS 日，200k 行，基线与 M1 逐位一致）：**mini-batch
  是主收益**——band 0.3 段 TPR 0.9378→**0.9987**（同弃权档），band 0 的 FPR
  0.1446→**0.1101**、精确率 0.8313→0.8645；**良性尾部单独用是负结果**（DDoS 日
  良性分布窄，FPR 全面变差），与 mini-batch 组合才成立（TPR 0.998 档 FPR
  0.156）。跨日依旧失效（漂移负结果成立，照实记录）。详见
  `docs/SECURITY-NET.md` §M1.6。
- 测试 +3（mini-batch 收敛/确定性/超大 batch 钳制 + 洗牌质量断言；良性尾部
  分位数锚定纯函数测试 + 死区恢复机制测试）；变异门 +2、修 1（梯度上升锚点
  随 batch_len 重命名）。

### Added（M3→M2 登记桥：probe 证据半自动进攻击图）

- `trit-net::netsec::probe::attach_probe`：probe 报告 → 攻击图——station 节点（`T`）
  → 主机节点（label = 字面 IP，证据 = **主机应答**：任一探测拿到 `T`/`F` 即在网，
  refused 也是主机回的 RST；全 `X` 才是 `X`）→ 服务节点（`ip:port`，证据 =
  finding 证据，banner 线索跟到 note），边出处 = `tcp-connect`。
  **分工**：桥只登记探测证据；攻击语义由人随后用 LWW 改写。**幂等**：同报告
  重跑图不变，新报告 LWW 刷新。
- `attack::AttackGraph::add_node` 升级为 **LWW**：同 label 重复登记 = 证据与备注
  后写覆盖（与边一致）——否则桥重跑时节点证据会和最新探测结果打架。
- `findings_from_jsonl`：探测报告 JSONL 复原，坏行显式报错不静默丢。
- `trit-net bridge <攻击图.jsonl> <探测报告.jsonl> [--station name]`：更新后的图
  JSONL 走 stdout。
- 测试 +4（结构/证据与 reach 贯通含见证、全 X 主机、幂等 + LWW 刷新 + 人工改写、
  findings JSONL 往返与坏行拒绝）；变异门 +2（主机应答 any→all、服务节点证据
  被升成 T）。

### Fixed（trit-re：N4 加固轮——扫描预算 + 确定性模糊测试，对抗性输入不挂起）

- **审查发现一个真风险**：hex 跳跃模式的回溯在对抗数据上指数爆炸——
  `{ 90 [0-4096] 00 [0-4096] 00 [0-4096] 00 }` 配全 0x90 数据 ≈ 4096³ 条
  回溯路径 = **挂起**（违反"任何输入不 panic 不挂起"不变量）。
- `SCAN_BUDGET`(1M 步/模式)：段尝试 + 首段候选比较合计封顶，耗尽即停止
  搜索。**耗尽的语义 = 扫描不完整 → 规则裁决 `Unknown` 而非 `False`**——
  "未命中只在完整扫描后给出"的组成面（预算耗尽的沉默不是清白；YARA 用
  时间超时，我们用确定性预算——同样的 fail-closed，可复算）。
- `tests/fuzz_sigscan.rs` 新增（确定性模糊，xorshift64 固定种子可复现）：
  随机文本 4000 次 + 真实规则结构变异（删/插/替）3000 次 + 随机 hex spec
  4000 次 + 随机数据×随机模式×截断 800 次 + **对抗性跳跃链 40 次**（无预算
  版本会跑数分钟）——五路夹击 `yaraparse`/`Pattern::hex`/`SigScan`，
  不变量：不 panic、不挂起、命中数封顶纪律。
- 测试 144 全绿（+7：2 预算语义 + 5 模糊）、clippy/fmt/module_budget/
  变异门 31/secret/hazard 全过；sigscan.rs 681 行 ≤ 800。

### Fixed（trit-re：N4 对拍揪出的词法 bug——`.` 不在断字集）

- `yaraparse` 词法器的 word 分支没把 `.` 列入断字集：`in (4..8)` 的 `4..8`
  被整体吞成一个 Word，`parse_int` 直接挂。修复：`.` 加入断字集（`pe.*`
  之类模块路径本就不支持，断开与否只影响报错形状），区间分隔符解析简化为
  「Sym('.')×2 与 Word("..") 两种形态都认」。**真对拍揪出来的**——合成批次
  之前 137 测试全绿也没覆盖到 `4..8` 这种连写形态。

### Added（trit-re：N4 对拍跑通——官方 YARA 引擎真对拍全绿，验收判据达成）

- **环境通路选 uv（最轻一条）**：`uv python install 3.13`（python-build-standalone
  预编译，免 MSVC）+ `uv venv` + `uv pip install yara-python`（cp313 预编译
  轮子 4.5.4）——15ms 装完，绕开 py3.14 无轮子 + 无 MSVC 的双重卡点。
- **真对拍结果**：合成对抗批次 6 样本 × 9 规则（官方 YARA 4.5.4 vs
  trit-re 子集实现）→ **MATCH 6 / DIFF 0 / SUBSET-GAP 4 / OFFICIAL-ERR 0**。
  覆盖：wide 文本、`at 0`、`in (4..8)`、`2 of them`、`all of ($pa*)`、
  `not $ref`、跳跃窗口、正则挂账、filesize 挂账——可评估规则**命中集合
  100% 一致**，不可评估规则全部正确落入 SUBSET-GAP 类（子集边界，不算失败）。
  N4 验收判据「与官方 YARA 在同一批样本上的命中集合一致」在子集范围内达成。
- **吞吐读数**（naive 逐字节扫描的量级，优化非目标）：34 MB 放大样本 ×
  3 规则 **0.80 s ≈ 42.6 MB/s**（`sigscan` CLI 实测；356 KB notepad 单扫
  0.48 s 含进程启动）。
- `trit-re sigscan <样本> --rules <规则.yar>` CLI 子命令：逐规则一行
  `HIT/MISS/UNKNOWN\t<name>`（对拍口径：HIT 行即命中集合）+ 不支持的规则
  另出 `UNSUPPORTED\t<name>\t<原因>`——绝不静默；stderr 一行人读摘要。
- `scripts/yara_diff.py`：**对拍 harness**——yara-python（官方引擎）vs
  trit-re sigscan 逐样本对照命中集合，四态分类：MATCH / DIFF（真差异，退出
  码 1）/ SUBSET-GAP（trit-re 未评估的子集边界规则，单独计数不算失败）/
  OFFICIAL-ERR（官方引擎侧错误）；缺 yara-python 时优雅降级（安装提示 +
  退出码 2）。
- 🔴 **环境受阻的原始记录（2026-11-05 上午）**：本机 Python 3.14 无
  yara-python 预编译轮子，源码构建需要 MSVC（未安装）；`py -0p` 列出的
  3.12/3.11 是残留注册（python.exe 已不存在）——后由 uv 通路解决（见上）。
- 测试 137 全绿、clippy/fmt/module_budget/变异门 31/secret/hazard 全过；
  对拍抓出并修复词法 bug（见上 Fixed）。

### Added（trit-re：N4 第二层——YARA 规则文件解析器）

- `src/yaraparse.rs` 新增：`.yar` 文本 → `sigscan::Rule`。词法器引号感知
  （字符串里的 `//` 是内容不是注释；`//` 行注释 / `/* */` 块注释 / 转义）、
  meta 计数、`import`/`include` 入 notes（模块语义不支持，如实记录）、
  字符串修饰符（nocase/wide/ascii——先收值再收修饰符，一次构造模式）、
  hex 块（含通配/跳跃，复用 `Pattern::hex` 的全部语法检查）。
- 条件递归下降：`and/or/not`（优先级 or < and < not/primary）、括号、
  `$id`、`$id at N`、`$id in (a..b)`、`any/all/N of them`、`any/all/N of
  ($x*)`（前缀集）；整数支持十进制与 `0x` 十六进制。
- **fail-closed 是本层的主语义**：解析不了的规则 → `RuleOutcome::Unsupported`
  带原因 → 扫描时按 `Unknown` 裁决，**绝不静默跳过**（评估不了的规则报
  "没命中"就是说谎）。正则串 / `filesize` / `pe.*` / 未知 `$ref` / 条件尾
  未消化 token 全部走这条路，集成测试逐类钉死。
- `sigscan::Condition` 升级为表达式树（新增 Ref/And/Or/Not/OfAny/OfAll/
  OfCount，`is_none_or` 前缀匹配）；`Rule` 补 `patterns()`/`condition_ref()`
  访问器与 `pub(crate) from_parts` 装配器。
- 测试 +9（`tests/yara.rs` 8 条集成 + 模块烟测）：全字段规则、正则挂账、
  filesize 挂账、未知引用挂账、**Unsupported 规则扫描时 Unknown 绝不 False**、
  表达式树经 SigScan 端到端三值判定、结构错误（未闭合/缺名/注释未闭合）、
  hex 块跳跃；行数预算：测试迁 `tests/yara.rs` 后 yaraparse.rs 689 ≤ 800。
- 🔴 剩余半只如实挂账：与官方 YARA 的命中集合对拍（等真实样本批次与 yara
  就位，N1 口径）。

### Added（trit-re：N4 第一层——sigscan 三值签名匹配）

- `src/sigscan.rs` 新增：YARA 子集的三值匹配器。hex 串（`??` 通配、
  `[n]`/`[n-m]` 跳跃，`[2-4]` 与 `[2 - 4]` 两种写法都认，**跳跃后必须有
  字节段**——以跳跃开头/结尾一律拒绝）、文本串（ascii / nocase=ASCII 折叠 /
  wide=仅 UTF-16LE，对齐 YARA `wide` 语义）、声明式条件
  （All/Any/Count/At/In）。
- **三值纪律与 N4 验收判据逐字对应**：命中 `True`（不依赖输入完整性）、
  完整扫描且未命中 `False`、**输入截断 `Unknown`**——"未命中"只在完整扫描
  后给出（fail-closed：截断的沉默不是清白）。整体裁决 = 各规则 Kleene OR
  （报警语义：任一命中即报警，`False ∨ Unknown = Unknown`）。
- 护栏：每模式命中 ≤ `MAX_HITS`(1024)、跳跃跨度 ≤ `MAX_JUMP`(0x1000)、
  病态模式在收割侧截断不挂起。
- 测试 +8：hex 字面量/通配/跳跃窗口（边界内外）、语法错误 fail-closed
  （未闭合/区间反/以跳跃开头或结尾/非法字节）、nocase/wide、五条件、
  **截断判据本体**（截断未命中 Unknown、截断命中 True、完整未命中 False）、
  Kleene OR 语义、命中封顶。
- 🔴 如实挂账：YARA 规则文件解析器 + 与官方 YARA 命中集合对拍（等真实样本
  批次与 yara 就位，N1 口径）；当前规则经 Rust API 构造。

### Added（trit-re：N2 v4——数据节指针表收割，漏检类清零）

- `functions::pe_pointer_seeds` 新增：**非可执行节里指向可执行域的指针串**
  （vtable/回调表）→ 候选函数起点。全机械过滤：PE32+ 按 u64 / PE32 按 u32
  对齐步进；值 − `image_base` 必须落在可执行域内（NULL 槽位跳过、非可执行
  域值归零连击）；**连续 ≥2 个**指针（表的形状）全收，孤立指针仅 16 字节
  对齐时收（x64 MSVC 函数 16 对齐；不对齐孤立值多半是整数巧合——宁可丢也
  不给假起点）。ELF 不在此列：PIE 下数据节指针要先过重定位，诚实留白。
- `cfg_ranges` 加 `pointer_seeds` 参数：种子只当起点、不进块遍历（零覆盖
  污染风险）；`build_pe` 精确路径接入（note 报告种子数）。
- **验收实测**：trit-re.exe 未归属 15→**12**（**疑边界漏检 1→0 清零**，
  函数 4324→**4591** = +267 个 vtable/回调起点，归属 2662→2665）；
  notepad.exe 未归属 2 不变（漏检 1 不是指针表可解——不是每条漏检都能机械
  找回，如实保留；函数 458→510）；`fn_*` 判定全表不变。测试 118 全绿（+2：
  收割过滤规则单元 + 端到端 vtable 起点）、clippy/fmt/module_budget/变异门
  31/secret/hazard 全过。

### Added（trit-re：N2 v3——取址分析，间接调用叶子的起点信号）

- `x86len::decode` 新增 `addr_taken`：`lea r64,[rip+disp32]`（mod=00 rm=101）
  的落点——**地址被取 = 回调/虚表项，间接调用函数的起点信号**；`mov` 加载、
  非 rip 相对形态、控制流指令恒 `None`。
- `cfg::walk` 把取址目标**当新种子继续走**（不动点：新函数体里再发现取址/
  调用边继续扩），起点合成加第三路：遍历确认调用目标 ∪ 前向无条件跳 ∪
  **取址目标** ∪ 未覆盖层一候选回落。
- **验收实测**：trit-re.exe 未归属 16→**15**（+1 归属，函数 4259→**4324**
  = +65 个取址发现的间接入口）；notepad.exe 不变（残差漏检 1 是数据节表项
  ——vtable 在 `.rdata`，代码内 `lea` 够不着，数据节指针表解析是 v4 范畴）；
  `fn_*` 判定全表不变。测试 116 全绿（+1 取址单元 + +1 端到端）、clippy/fmt/
  module_budget/变异门 31/secret/hazard 全过。

### Added（trit-re：N2 v2——x86-64 最小长度解码器 + 块遍历验证层）

- `functions/x86len.rs` 新增：**最小 x86-64 指令长度解码器**（fail-closed——
  解不出返回 `None` 绝不猜）。覆盖：legacy/REX 前缀（REX.W 压过 `0x66` 的
  立即数宽度）、ModRM/SIB/disp/imm 全寻址形态、主流整数指令、常用 SSE
  （两字节 opcode 默认 ModRM）、全部控制流；15 字节上限 + 缓冲区装不下即停走。
  不支持面如实列出：VEX/EVEX（`C4`/`C5`/`62`）、三字节逃逸（`0F 38`/`0F 3A`）、
  64 位非法的 32 位时代指令（`60`/`61`/`D4`/`D5`/`27`…/`0F A0`/`0F A1`/
  `0F A8`/`0F A9`）、moffs（`A0`-`A3`）——编译器产物里几乎只出现在**数据**
  里，当停走信号恰好正确。`decode(bytes, base, addr) -> (len, kind, target)`
  一次给出长度 + 控制流分类（Call/Jump/JumpCond/Ret/Other）+ 直接边目标。
- `functions/cfg.rs` 接**块遍历验证层**（v2）：递归下降只从**可信种子**
  （入口 + 精确区间起点）起走——从字节候选起走会拿数据当代码、覆盖面撒谎；
  解码失败停链、访问数触顶（200k）停走、未覆盖区域回落层一（fail-closed
  到 v1 行为，绝不静默缩覆盖）。起点合成 = 遍历确认的调用目标 ∪ 前向无条件
  跳目标（尾调用/跳板——遍历归类，比字节猜测准）∪ 未被遍历覆盖的层一候选。
- **验收读数（与 v1 逐字一致，如实记录）**：notepad.exe 未归属 2（漏检 1）、
  trit-re.exe 未归属 16（漏检 1）——遍历验证没有改变归属结果（可达调用目标
  层一字节扫描本来就能看到）；v2 的增量是**语义**（真边验证 + 尾调用归类）
  与**地基**（解码器/遍历器），剩余漏检 = 间接调用的叶子（无静态 E8 源），
  根治在间接调用解析而非块遍历。测试 114 全绿（+8 解码器）、clippy/fmt/
  module_budget/变异门 31 全过。
- 过程披露：`decode` 首版把 target 算在节内偏移空间、与调用方的绝对地址空间
  错位（测试当场判红）；入口被「已覆盖」判定吞掉（测试当场判红）——两处都靠
  层一测试网兜住后修正。

### Added（trit-re：N2 最小 CFG 第一层——CFG 补隙合并）

- `functions/cfg.rs` 新增（N2 路线图第一层）：直接控制流边收割（x86 `E8`/`E9`、
  ARM64 `BL`/`B`，字节模式级）+ 入口/目标定起点 + **补隙合并**——有精确边界源
  （`.pdata`/COFF 符号/STT_FUNC/CFI）时只填充精确区间未覆盖的可执行隙，
  **绝不切分精确区间**（往函数体中间插假起点会劈碎同函数共现——`fn_*` 回归的
  头号来源）；无精确源时覆盖全部可执行节（旧 `heuristic_ranges` 的替换形态，
  起点收割语义逐字节一致）。`FuncSource::Heuristic` 更名 `Cfg`（`"cfg"`），
  `exact` 恒为 false——共现判定照旧要求精确源，剥表 PE32 的共现在此**保持诚实**
  （换个名字不改变证据等级；指令级块遍历留 v2，前提是最小长度解码器）。
- `build_pe`/`build_elf` 精确路径接入补隙（归一化精确区间 → CFG 填隙 → 再归一化）。
- **验收测量（N2 判据，真实样本）**：notepad.exe 未归属 8→**2**（疑边界漏检
  5→**1**，归属调用点 1719→1725）；trit-re.exe（自身）未归属 22→**16**（漏检
  2→**1**，归属 2621→2661）；`fn_*` 判定行与基线构建**逐字一致**（含
  `fn_injection`/`fn_stager`/`staged_loader` 全表对照），测试 106 全绿。
- 测试 +5（`functions/cfg.rs`：无精确源=替换形态平铺、精确区间绝不切分、
  隙内补起点、入口在隙内/在精确区间内两分支、ARM64 BL 目标定起点）；
  `tests/pe.rs` COFF 夹具断言更新（total 2→3：隙里 E8 形字节产 Cfg 候选——
  正是补隙语义，精确区间原样）。
- 变异门 31 条全抓住（本片未新增判决逻辑，登记表不变）。

### Added（仓库边界文档 + 文档卫生门）

- 新 `docs/SCOPE.md`：**主库存什么、不存什么**的一次定案 —— 收进来的四条判据（R1 与具体项目无关、
  R2 有独立判据、R3 可归位、R4 能长期守）、不收的六类（生产链接入、治理工具、一次性笔记、
  不可再生大素材、别的语言生态成品、私有环境与凭据，逐类给真实例子与去处）、
  **数据与二进制政策**（是否判据必需 / 可否再生 / 是否超 1 MiB–8 MiB 三问，超了走"内容级 SHA-256 清单 + 取数脚本 + 最小切片"）、
  构建产物与机器状态（文档只记读数与口径，不记本机路径）、跨仓分工表、进门流程、
  以及**「规矩 ↔ 门」对照表**（哪条机器判、哪条只能人判，人判的要写清为什么门判不了）。
  `README.md`、`docs/LAYERS.md`、`docs/ROADMAP.md` 各挂一处指针，不复制正文。
- 新门 `scripts/docs_hygiene.py` + 棘轮台账 `scripts/docs_hygiene_baseline.json`：
  ① `CHANGELOG.md` 首行必须是 `# Changelog`、必须有 `## [Unreleased]`、字节数不得低于基线；
  ② 仓内可见文档（CHANGELOG / README / docs/**.md）的**盘符绝对路径**按文件计数，只许变少；
  ③ 基线读不出 = 判红（"不知道有多少"不等于"没有"）。
  存量如实登记为债务：7 个文件共 45 处（`GENERAL-PLAN.md` 24、`VISUAL-PLAN.md` 6、`GUARD.md` 5 等），
  我没批量改别人的历史记录，只保证不再变多。
- 自证：`--self-test` 2 正例 + 6 反证绿；活体反证两条都判红（在 `docs/SCOPE.md` 里塞一行指向临时目录的绝对路径 ⇒ rc=1；把 CHANGELOG 截成 tiny ⇒ rc=1），恢复后 rc=0。
  变异 `scripts__docs_hygiene.py.json` 4 条 **caught 4 / survived 0**（python runner 属"未点名/崩溃类"，
  与 `scripts/layers.py` 同一披露）。

### Fixed（CHANGELOG.md 曾被脚本覆盖成一行人机路径；条目按提交信息重建）

- 事实：`CHANGELOG.md` 在某次脚本化追加时把**路径字符串当成内容写回**，文件从 173 760 字节变成 29 字节，
  内容是本机绝对路径；该破坏随 `ba081a3` 提交，并已通过 PR #289 的 squash 进入 main。
  现在从最后一个好版本（`6988d9c`）恢复，并按分支提交信息补回丢失条目。
- 根因与防再犯：脚本里同一个名字先当路径再当内容用，写回时写错了对象。
  ① 这类追加改用 Edit 逐段改，不再整文件写回；② 新门 `scripts/docs_hygiene.py` 判三件事——
  `CHANGELOG.md` 必须以 `# Changelog` 开头且含 `## [Unreleased]`、字节数不得低于棘轮基线、
  仓内文档不得新增**盘符绝对路径**（存量按目录计数进基线，只许变少）。三条都自带反证与变异。
- 借这次恢复一并补回的条目（细节在各次提交信息里）：
  · **能力登记进门**（`layers.json` 的 `capabilities`）：一个能力一个 `authoritative`，第二实现必须带
    含数字的 `measured_gap` + `why_kept` + `bench`；缺字段、写"慢很多"、缺理由、同能力两条、权威不在归位表 ⇒ 判红。
    自测 2 正例 + 11 反证，`scripts/layers.py` 变异 5 → 10 条 caught 10。
  · **A357 点积实测**：`benchmarks/dot_variants/`（因 `cargo package` 不接受对 `publish = false` crate 的
    跨包依赖，从 `trit-dot` 的 dev-dep 挪成 workspace 外独立包）；交错 9 轮读数：
    u64 dispatch 7.6–12.2 / u64 portable 12.2–12.5 / **u32 镜像 48.1–50.7** / i32 标量 168.6–183.5 ps/trit，
    三档无交叉 ⇒ 处置是**定性质**（要 CPU 吞吐用 `trit-dot`，u32 那份是 WGSL 的逐位对拍基准）。
  · **文档拆开写**：新增 `docs/ROADMAP.md`（该搬进 / 该新开 / 该搬出 / 排序 / publish 面）与
    `docs/SCOPE.md`（本文件 §0 说的仓库边界），`docs/LAYERS.md` 与 `README.md` 挂链接。
  · **publish 面**：`trit-count` 去掉 `publish = false`（判据=四条独立判据链 + 26 测试 + 16 变异全抓 +
    依赖面本就可发布），`publish_graph` 不再挡住 `trit-cli count`；名字实测 crates.io 未占用。翻面 ≠ 发布。
  · **DPLL 两刀**（详见下面两条 Perf 小节）。

### Perf（DPLL 两刀：计数器 + CSR 出现表 1.21×，再就地换号 + 复用表格 1.35×，累计 1.56×）

- 第一刀：节点入口不再 `normalize` 全表；`residue()` 用**计数器 + CSR 扁平出现表**一趟做完单位传播闭包与
  残基构造；分支单位子句由 `insert_unit()` 插回有序位置。匹配族八档 min 合计 **260.3 → 215.2 ms（1.21×）**，
  每档 −13%~−19%。第一版只换计数器、出现表仍用 `Vec<Vec<u32>>`（每节点 2(k+1) 次小分配）**只有 1.05×**
  ⇒ 瓶颈是**分配**不是扫描次数。
- 第二刀：`residue` 顺手把出现变量压成 `1..=m` 新号并**就地改写子句**（省掉 `renumber` 的第二次全表拷贝），
  两个子节点**共用同一份表**（插→递归→原位摘→插反面），省掉每个分支节点一次深拷贝；
  `decompose` 之后那次换号是真换号，保留。八档 min 合计 **225.4 → 166.4 ms（1.35×）**，每档 −18%~−28%。
- 等价判据（两刀各做一次，口径相同）：`--random --cases 2`（16 个统计字段）、`--big 24 --cases 2`（8 个字段）、
  匹配族八档的 **nodes / branches / comps / cache 命中数与失败数逐条不变**，且同一二进制两轮自比一致
  （第一轮比对把计时字段算进去，作废重做）。
- 两处自己的错都由门/断言先抓出，不粉饰：① 「单调映射自动保序」的推理被 `debug_assert` 推翻
  （反例 `[3,4,-7]` 排在 `[-1,-2]` 前，符号翻转字典序）⇒ 排序保留，只省拷贝；
  ② 变异表里我自己写过一条**空变异**（只加注释），修成真删 `numbered.remove(at)` 后才被抓住。
  另一条「`sort()` 改 `reverse()`」存活且确认是**等价变异**（结果与命中率都不变），按门规删除并披露。
- 变异：`trit-count` 16 → 20 → **21 条，caught 21 / survived 0**。
- 未做：两级 watched literals。两刀的实测说明真正吃时间的是分配与全表复制，
  下一笔收益更可能在 `decompose` 的分组拷贝——那条同样先测再动。

### Added（分层与归位：算子 / 算法 / 学习 / 生产链）

- 措辞更正：README 标题、`docs/DESIGN.md` 一句话、`sansheng` 的 crate description 里的
  「三值推理**工具箱**」改成「**底座**」——这个仓不是工具箱，是所有三值实现的落点。
  （文档里剩下那些「工具链」指的是编译器工具链，不是自我定位，不动。）
- 新规范 `docs/LAYERS.md`：四层定义 + 「新东西进来放哪」的 5 问判据 + 依赖方向 +
  去重三条硬规则（一个能力一个权威实现、oracle 与被测不同体、性能声明必须带规模档）+
  外部取用口径（生产链按 **git pin + tag** 依赖，不 vendor、不抄源码）+ 改名的固定顺序（现在不改）。
- 新门 `scripts/layers.py` + 登记表 `scripts/layers.json`：35 个 crate 全部归位
  （base 3 / ops 6 / algo 8 / learn 6 / prod 12），依赖边全部向下，唯一的跨层回边
  `trit-graph → trit-learn`（mpnn 要 `Ste`）在 `allows` 里点名并写了删除条件。
  不登记的新 crate、倒着依赖、失效例外、陈旧登记、未知层名都判红。
- 门的自证：`--self-test` 1 正例 + 6 反证全绿；把 `trit-core` 临时登记成 `prod` ⇒ 门立刻报
  4 条以上回边 rc=1（实测，不是推断）；变异 5 条 **caught 5 / survived 0**。
  诚实披露：python runner 的变异属「未点名」（没打印可归属的断言名），只算抓住不算指名。

### Measured（trit-count：BDD 坏顺序族 = 匹配族，给 watched literals 定靶子）

- 新 `crates/trit-count/examples/matching_family.rs`：`(x0∧y0) | … | (x_{n-1}∧y_{n-1})`，
  表达式里 x/y 交错出现、**声明顺序却是「所有 x 再所有 y」**（BDD 的教科书坏顺序，结宽 2^n）。
- 读数（µs/节点 = DPLL 毫秒 ÷ 节点数）：

  | 对数 | rails | 子句 | DPLL ms | 节点 | µs/节点 | BDD |
  |---|---|---|---|---|---|---|
  | 8 | 63 | 320 | 13.7 | 203 | 67.6 | ok |
  | 12 | 95 | 488 | 35.2 | 323 | 109.0 | ok |
  | 16 | 127 | 656 | 66.5 | 443 | 150.1 | ok |
  | 20 | 159 | 824 | 113.6 | 563 | 201.8 | refused(>200k 节点) |
  | 24 | 191 | 992 | 170.3 | 683 | 249.4 | refused |
  | 32 | 255 | 1328 | 305.5 | 923 | 331.0 | refused |
  | 40 | 319 | 1664 | 496.2 | 1163 | 426.7 | refused |

- 结论两条：① **这一族 BDD 会炸、DPLL 扛得住**（节点数只随对数线性涨，20 对起 BDD 被预算拦下）
  ⇒ 上一轮「DPLL 反正比 BDD 慢，不值得优化」的判断在这一族上不成立，watched literals 有靶子了。
  ② DPLL 的 **µs/节点随实例线性变差**（67.6→426.7，随子句数 320→1664 同比涨），
  与每节点 O(子句数) 的三处全表扫描（`normalize` 重排全部子句、`propagate` 全表迭代、residual 重建）同比涨；
  **机制属推断**（没做逐段计时，本机 Instant 分辨率 ~100 ns 也不够切 200 µs 级的三段），
  但它足以否证「DPLL 不值得优化」：这一族只有 DPLL 出得了数。
- 锁：新增 2 条测试（`matching_family_hits_the_closed_form` 对 **闭式解 `4^n − 3^n`**，与两条引擎无关；
  `matching_family_blows_the_bdd_budget` 钉住「20 对是 refused 而不是不一致」）；测试 24 → 26。

### Added（trit-count：BDD 第三方计数）

- 新模块 `crates/trit-bdd/src/count.rs`：`count_models_bdd` 在 dual-rail BDD 上数「全部约束为 `True` ∧ 表达式取目标值」的合法赋值，
  合法域由 `valid()` 并入；未被引用的变量按 `Bdd::exact_cardinality` 的整个变量集自动计入（实测常量式在 2 个二值变量上 = 4、
  2 个三值变量上 = 9，只引用 `a` 的二值式在 `a,b` 皆二值时 = 2）；超过 `u128` 报 `BddError::CountTooLarge`，不环绕。
- 过程中的负结果：先按「BDD 只数到最高判定变量」补了 `2^free` 乘子，实测把 `a`（`b` 未引用）数成 4（正确 2）——
  终端节点记的就是变量总数，乘子是重复计数，已删。
- `trit-count` 侧新增 `count_models_bdd` 包装与 `CROSSCHECK_BDD_LIMITS`（20 万节点软预算）；
  `crosscheck_under` 升级为 DPLL / 穷举 / BDD **三方**对拍，报告多出 `bdd_count`、`bdd_error`、`three_way`；
  `crosscheck_under_with_limits` 让调用方自己给 BDD 预算 —— 被预算拦下时 `matches` 仍可成立、`three_way` 必须为假。
- CLI：`--expr` 多报 `bdd_count` / `three_way` / `bdd_time`；`--policy` 每档变成 `dpll/exhaustive/bdd` 三个数；
  新增 `--big [MAX_N]`：穷举跑不动的规模（n=13..）只做 DPLL vs BDD 两方对拍。
- 读数：`--random --cases 2`（n=1..12，216 个 case）0 失败、0 拒绝；n=12 单例最慢 dpll 20.1 ms / 穷举 872 ms / bdd 4.0 ms。
  `--big 24 --cases 2`（54 个 case）0 失败：n=13 max dpll 33.7 ms vs bdd 2.9 ms、n=21 51.1 vs 13.6 ms
  ⇒ 在这批随机深度 4 的形状上 BDD 不比 DPLL 慢。等价树（`<=>`，全二值，n=8/12/14）与三值 `^` 树（n=8/12/16，
  K3/B3 的 `^` 是强加＝二元合取）三方逐条一致；n=16 那个例子穷举 93.8 s vs dpll 4.1 ms。
  **未证**：会让 BDD 指数爆炸的函数类（隐藏加权位、乘法）本机没构造，「BDD 更快」只对我测过的形状成立。
- 测试：`trit-bdd` 22 → 28、`trit-count` 22 → 24（三方一致、超穷举规模两方一致、预算拒绝不算不一致）。
- 变异：`trit-bdd` 4 → 9、`trit-count` 13 → 16；`mutation_check.py --pkg trit-bdd --pkg trit-count` **caught 25 / survived 0**。
  已知缺口：把 `matches` 里「BDD 那一路」整条删掉的变异杀不掉——三方永远一致，没有注入错误计数的入口；登记时避开了这一条。
- 依赖：`trit-count`（实验层，`publish = false`）新增依赖 `trit-bdd`（可发布），方向合法，`publish_graph` 通过。
- 门禁：workspace test **1959 passed / 0 failed**、fmt / clippy / doc / module_budget / publish_graph /
  test_surface（台账 22→28、22→24）/ ci_integrity / ci_budget / hazard_gate 全过。
  跑第一轮 workspace test 时 E: 盘被 target 目录占满（`No space left on device` 伪装成 `trit-net` 链接错），
  删掉自己已失效的 trit-count 临时 target 目录后重跑才拿到读数——不是代码问题。

### Added（trit-count：策略文件计数）

- 新模块 `crates/trit-count/src/policy.rs`：读取策略 JSON（`algebra` / `binary` / `assumptions` /
  `definitions` / `assertions`），递归展开 definitions 并检测循环；`binary` 与定义同名、空断言集、
  非法名称、未知顶层字段都判错。
- CLI `--policy <path>`：把 assumptions 当约束，逐条断言报 `true/false/unknown` 计数并与穷举对拍；
  三值总数必须等于「前提为真的赋值数」，不一致退出码 1。
- 读数：`examples/policy.json` 两条断言在 12 个赋值上全成立（true=12）；
  `crates/trit-cli/tests/fixtures/bad_policy.json` 暴露 false=1 / true=9 / unknown=2，DPLL 与穷举逐条一致。
- 测试 12 → 22（展开、前提收缩、未使用 binary 并入域、循环拒绝、同名拒绝、空断言拒绝、默认代数、未知字段等）；
  变异 8 → 13，`mutation_check.py --pkg trit-count` **caught 13 / survived 0**。
- 依赖：新增 `serde`(derive) 与 `serde_json`，只用于策略解析；计数与穷举路径不依赖 JSON。

### Added（trit-count：约束计数）

- `count_models_under` / `crosscheck_under` / `Encoder::encode_with_constraints`：在每条约束为 `True` 的赋值上计数；
  CLI `--constraint` 可重复，省略 `--vars` 时自动把约束变量并入变量域。
- 新增 3 个对拍测试（约束 vs 穷举、约束收缩域、约束合并 + 未使用变量），测试 9 → 12。
- 变异新增 2 条（约束不置 True、忽略约束），`mutation_check --pkg trit-count` 应保持全抓。
- 同轮试过“缓存键变量重命名规范化”：实测命中率/节点数不变、耗时略增，已撤（负结果，不落代码）。

### Added（trit-count：三值精确模型计数原型）

- 新实验 crate `trit-count`（`publish = false`）：表达式 → dual-rail CNF → DPLL + 连通分量分解 + 组件缓存，
  计数目标可为 `True` / `False` / `Unknown`；`--random` 对 n=1..12 做 DPLL vs 穷举逐条对拍。
- 编码与 `trit-sat` 的符号化编码**故意各自独立**（计数参考实现不与求解器共享代码），
  并由 `trit-sat::satisfiable` 在 True 目标上做独立交叉验证：`count > 0 ⇔ SAT`，SAT 见证重新 `eval` 为 True。
- 读数（本机 release，3 cases × 3 代数 × 3 目标 × n=1..12）：**324 个随机用例 0 mismatch**；
  n=12 最大 DPLL **3.06 ms** vs 穷举 **389.76 ms**（约 127×），交叉点约 n=8，缓存命中约 46%。
- 测试：`cargo test -p trit-count` **9/9**；登记 `scripts/test_surface_baseline.json` `crate/trit-count: 9`。
- 变异：`scripts/mutants/trit-count.json` 登记 6 条（基字面量极性、binary x 轨、常量 true、自由变量因子、
  分支只数正支、组件乘积覆盖）；`mutation_check.py --pkg trit-count` **caught 6 / survived 0**。
- 边界：计数用 `u128`（自由变量 ≥128 会显式 panic）；未做 watched literals / 变量重命名规范化；
  n≤12 只证明与穷举一致，尚未在真实策略/网表负载上测 crossover。

### Added（门脚本族：全表锚点 sweep `scripts/mutation_sweep.py`）

- 补上一块盲区：`mutation_check.main()` 只对 `--pkg` **选中**的条目调用 `preflight`，
  所以没被选中的目标里，锚点烂掉了没人报。`scripts/mutation_sweep.py` 不复制判据——
  `from mutation_check import load_mutants, preflight` 直接复用，把同一套「文件存在 + 锚点恰好 1 次 +
  不许落在自测代码之后」跑遍整张表；另加两条门本体没有的检查：**跨目标重名判红**
  （同名会让「谁抓住了哪条变异」对不上账），**0 条判红**（空表不等于全绿）。
- 单独成文件而不是改门本体：`scripts/mutation_check.py` 此刻有另一路在飞的改动
  （撤过期豁免），同一文件两个写者必撞；这里对门本体**零行改动**。
- 读数：真表 sweep **743 条 / 55 个目标 / 问题 0 / 0.12s**（成本可忽略，适合每次必跑）；
  `python scripts/mutation_sweep.py --self-test` **12/12**；
  自己登记 5 条变异 ⇒ `python scripts/mutation_check.py --pkg scripts/mutation_sweep.py`
  **断言抓 5、崩溃 0、编译红假杀 0、存活 0**（每条都由点名的断言判红，例如
  「重名检查失效」⇒ `FAIL 重名要判红`，「未知旗标不再拒绝」⇒ `FAIL 走 main：未知旗标 ⇒ rc=2 期望 2，实际 1`）。
- 自测里 `main()` 的过程输出被 `redirect_stdout` 吞掉：绿日志里出现 `FAIL 用法：…` 形状的行
  会让下一个人误判门红——这是自测自身也要守的形状。
- 🔴 **本条只落"脚本 + 登记表"，CI 挂步还没做**：把 sweep 接进 `.github/workflows/` 需要动
  另一路正在声明的面（`.github` 整目录被别的在建 PR 占着），对齐后另开一片；在那之前
  这条门是"可跑、有变异锁、没进 CI"的状态，不许当成已经每次必跑。

### Added（trit-re：PE32 函数边界取自 COFF 符号表）

- `pe::parse` 现在读 COFF 符号表（`PointerToSymbolTable`/`NumberOfSymbols`，18 字节条目）：
  只收 `Type>>8 == IMAGE_SYM_DTYPE_FUNCTION(2)` 且 `SectionNumber > 0` 的函数符号，
  `Value` 按 RVA 解释并自校验「必须落在所指可执行节内」——对 strip 过/非常规的表
  **宁可丢符号也不给假边界**；短名内联、长名走串表（首 4 字节为 0 时读后 4 字节的偏移）。
  新增字段 `PeInfo::coff_functions`（`Option<Vec<CoffFunction>>`）。
- `functions::build_pe` 在没有 `.pdata` 时改用 COFF 符号表当边界源
  （`FuncSource::CoffSymbols`，区间终点 = 下一个函数起点/所在节末尾），并把它算作
  **精确**边界（与 ELF `STT_FUNC` 同等权威）。效果：PE32 的同函数共现从「一律 `Unknown`」
  变成可判——这是路线图 N2 判据里「PE32 共现从 `Unknown` 变为可判」的一半，靠符号表而不是 CFG。
- 测试 +1（`tests/pe.rs::coff_symbols_give_pe32_exact_boundaries`：合成 PE32 夹具带 3 只符号
  ——短名函数、串表长名函数、非函数符号各一只——钉住「过滤 + 逐字节边界 + 归属 + 共现可判」）；
  变异门 +1（`scripts/mutants/trit-re.json`「COFF 函数类型过滤失效」；连同上一片的
  「未归属裁定的非执行判断写反」，登记表现 29 条）。
- 🔴 夹具的一次改法披露：符号表里那只非函数符号原本住在 `.rdata`，结果「节必须可执行」
  替 `Type` 过滤把了关 ⇒ 变异门打「去掉 Type 判断」照样**存活**（防御码空转）。已把它搬到
  可执行节 `.text`（RVA 0x1180），现在只有 `Type` 那道判断能挡它，这条变异改判为断言判红。
- 为守 800 行预算搬家（公开路径不变）：COFF 符号表面 → `crates/trit-re/src/pe/coff.rs`
  （`pe.rs` 878→786 行，照 `pe/overlay.rs` 先例）；带符号表的 PE32 夹具 →
  `crates/trit-re/tests/support/pe_builders.rs`（`support/mod.rs` 802→701 行）。
  `pe::CoffFunction` 与 `support::pe32_with_symbols()` 经 `pub use` 保持原路径。
- 🔴 证据等级：**合成夹具已证，真实 mingw PE32 样本未证**。本机只有 mingw-w64 x86_64
  （`-m32` 没有 i686 工具链），拿不出带符号表的 32 位真样本；按 N1 口径要有真样本后补 `sha256` 记录。

### Added（trit-re collect：procscan 现场模块 → 逆向台账，路线图 N3 落地）

- `trit-re::collect`：吃 `trit-procscan` 的 JSONL 事件流，抽取
  `type:"module"` 的路径——**管道式接入**（`trit-procscan … | trit-re collect`），
  不建 crate 依赖。纪律：坏 JSON 行/非 module 事件**计数上报不静默**；
  同路径**去重保序**（同模块多进程加载只分析一次）；单文件读取失败
  **不中断采集**（计数 + ≤8 条原因）。
- 每模块产出 `ledger::jsonl` 台账行，末尾一条 **`collect-summary`**
  （module_events/modules/deduped/analyzed/unreadable/non_module_events/
  bad_lines/bytes/elapsed_ms/errors）——路线图 N3 判据「一次采集 ≥ N 条
  记录、耗时与文件大小线性」直接从汇总行复算。
- CLI：`trit-re collect [--events <file>] [--summary-only]`（缺省读 stdin）。
- 依赖补 `serde`/`serde_json`（事件流是外部输入，字段级取值）。
- 实测冒烟（真事件流 5 行：同一 `notepad.exe` 两次 + 一只不存在的 dll + 一条 `process`
  事件 + 一行坏 JSON）⇒ 汇总行 `module_events=3 / modules=2 / deduped=1 / analyzed=1 /
  unreadable=1 / non_module_events=1 / bad_lines=1 / bytes=356352 / elapsed_ms=22`，
  `errors` 点名「系统找不到指定的文件。(os error 2)」；stdout 共 **622 行**（621 条台账 + 1 条汇总）。
  同一份流把路径写成单反斜杠（JSON 非法转义）时 ⇒ `module_events=0 / bad_lines=3`，
  一条模块都不解析、但计数照报 ⇒ 坏行上报不是纸面话。
  测试 `tests/collect.rs` 4 条用内存文件系统注入 `read` 闭包，不碰真实文件系统。

### Added（trit-re：未归属调用点的逐条裁定）

- `functions::FunctionReport` 新增 `ruled_sites`（≤64 条明细）与三类计数
  `ruling_clip`/`ruling_miss`/`ruling_nonexec`：每个归不到函数区间的调用点
  按证据分类——疑**边界裁剪**（距最近函数边界 ≤16B）、疑**边界漏检**
  （exec 内、距边界 >16B）、**非执行节**（字节模式误报候选）；
  距离字段（`RuledSite.distance`）可复算。方向保守不变：裁定是证据分类，
  不把调用点洗成「已归属」，共现的 `Unknown` 拖累逻辑不动。
  这也是路线图 N2（最小 CFG）成效的现成度量：边界漏检类应随 N2 显著下降。
- 测试 +2（三类裁定逐一命中 + 明细截断但计数完整）；变异门 +1
  （非执行判断写反）。


### Added（M3 受控探测：allowlist 默认拒绝的实验室端口/服务指纹）

- `trit-net::netsec::probe`：证据生产端——M2 攻击图是登记制，probe 是第一个
  机器化证据来源。授权边界机械化（每条可测）：**只吃字面 IP**（DNS 名拒绝，
  SSRF/重绑定面从协议层排除）；**实验室范围** = 环回/私网/链路本地/`::1`/ULA
  （刻意不含 CGNAT 100.64/10、198.18/15、组播、公网）；**默认拒绝**（allowlist
  显式列出 (ip, port) 才探，主机在列端口没列也拒）；**硬上限防扫全段**（≤64 目标
  /≤32 端口每目标/≤512 总探测，超顶拒绝运行而非缩放，**端口段不支持**——段就是
  扫描的形状）；串行 + 限速 + 全局 deadline。
- 结果只分类不升格：成功=`T`、明确拒绝（RST）=`F`、超时/不可达=`X`（分不清
  filtered/down 不替网络下结论；平台现实：Windows 的 connect_timeout 常把拒绝
  表面化成超时，那时落 `X`——宁可少报信息不多报结论）。banner 摘录与知名端口
  提示只是 note 里的线索，不是判决。每条输出自带 `source: "tcp-connect"`，
  可直接作为攻击图登记的出处。
- `trit-net probe <allowlist.json> [--connect-timeout ms] [--delay ms]`：CLI 入口，
  JSONL 逐行输出 findings，stderr 报 planned/probed/truncated。
- 测试 `tests/probe.rs` 11 条（默认拒绝、DNS/公网拒绝、实验室范围穷举、硬上限、
  配置超顶、分类纯函数、**环回真连接**：开端口 banner=`T`、关端口永不绝不
  `Confirmed`、deadline 截断如实、JSONL 往返；全部只打 127.0.0.1）；
  变异门 +2（拒绝分类被改、allowlist `&&`→`||`）。

### Added（M2 三值攻击图：证据等级 + 弃权语义进攻击侧）

- `trit-net::netsec::attack`：三值攻击图——节点与边都带证据等级（`T` 已证实 /
  `X` 待验证 / `F` 已排除），登记一律带出处（空出处拒绝）。路径折叠 = K3 AND
  （格序 min，`F` 支配；**不是** `strong_and`——⊗ 会让 `F ⊗ X = X`，把已排除的
  跳数洗活）；跨路径合并 = K3 OR（一条已证实路线即可达已证实）；枚举截断
  **一律封顶 `X`**，既不敢确认也不敢排除。`X` 判决带机器可读见证（`open` 逐环节
  点名待验证的边/立场）。修的缺陷：自动渗透文献把「没验证」当「成功」，攻击图的
  边没有证据等级（见 `docs/SECURITY-NET.md` §与论文的关系）。
- `trit-net attack <台账.jsonl> --src <label> --dst <label> [--max-depth N]
  [--max-paths N]`：CLI 判决入口，JSON 输出 verdict/reason/paths/open；
  未知节点如实失败退出。JSONL 台账往返 + 坏行显式报错（不静默丢行）。
- 测试 `tests/attack.rs` 16 条（折叠穷举对拍 K3 AND/OR、截断封顶、LWW 登记、
  幂等复用、环路终止、CLI 端到端）；变异门新增 2 条（fold 换 OR、截断不封顶）。

### Added（无损回退底座 + 依赖脱离体检 + 一句话提交）

- `scripts/autoflow.py run -- <命令…>`：一条命令内**先快照、失败自动回退**——成功保留改动并打印快照 id；
  失败自动补回被删、覆盖被改、**删掉命令新建的文件**，失败码原样返回；`--keep-on-fail` 保留现场。
  实仓演练：改 README + 建探针后 exit 5 ⇒ README 逐字节还原、探针被删、rc=5。
- `scripts/gitflow.py worktree add|list|remove`：**多会话并行**——新分支直接开在仓旁的独立 worktree
  （拒绝放进仓里、拒绝删当前所在树），解决"共用一个工作树被切分支"的老问题。
- `scripts/gitflow.py stack`：按 base→head 串出 PR 链；base 不是 main/master 的 PR 单独告警
  （按 base 过滤的 CI 会零 check，这个坑踩过）。
- `scripts/gitflow.py branch protect`：查主干保护规则（必需检查/审批数/是否对管理员生效）。
- `scripts/gitflow.py branch prune --remote --apply`：删已并入 base **且**有 MERGED PR 记录的远端分支（默认 dry-run）。
- `scripts/gitflow.py branch list|start|sync|prune`：**分支层面的日常**——领先/落后、已并入、陈旧标记、PR 状态；
  `start` 从最新 base 起分支（验名字、拒受保护名）；`sync` 先 fetch 再 rebase，冲突自动 abort 并列出冲突文件；
  `prune` 默认 dry-run，`--apply` 才删已并入 base 的本地分支（不动受保护分支/当前分支）。
- `scripts/gitflow.py publish --title … --files …`：**一句话送 GitHub**——显式点名文件（不做 `git add -A`）、
  提交前密钥扫描（`sk-*`/GitHub/Slack token/私钥头/AKIA/`.env` 一类按文件名拒收）、推送、开 PR、
  `gh pr checks --watch` 绿后 squash 合入；`--dry-run` 只打印将执行的命令。
  自锁时抓到一个真问题：扫描器把**自己源码里的正则字面量**当成密钥 ⇒ 改成运行期拼接模式串。

### Added（`trit-parts` 清单约束 argmax + 评估）

- `parts.rs`：清单解析（k/id/digits，已用真实清单 135 部件验证）、`id↔digits`、
  `decode_free` 与 **`decode_constrained`**（在清单上取 `Σ logit[i][digit_i]` 最大，同分取小 id）。
  约束解码**结构上不可能**输出清单外 id——单测构造「无约束落到 id 8（清单外）」的 logits，约束返回合法 id。
- `evaluate_frame`：平面准确率（仅 GT 部件像素）、id 一致、部件 IoU、清单外 id 率（不同 id 个数）与
  清单外像素占比；`parts-train --eval --manifest` 把无约束/约束两组指标并排打印。
- 单测：4 passed（约束必在清单内 / 约束取最优合法 id / id↔digits 往返 / 指标行为）。
- **注意**：约束的实际收益要等正式模型；当前坏 ckpt 只预测 10 种 id（恰好都在清单内），两组指标相同。

### Added（`trit-parts` 训练循环 + 三值判读口径更正）

- `data.rs`：PNG(RGB)→NHWC f32、`.npy` int32→三进制平面 + valid（编码与 `part_index.encode` 同口径）。
- `loss.rs`：层级加权 CE（k 平面）+ 0.5·BCE(valid)，中心差分逐元素对拍；
  准确率只在 **GT 部件像素**上统计（此前分母错误会少算 k 倍）。
- `net.rs` + `parts-train`：13 层整网前向/反向、STE + Adam/SGD、梯度累加、断点续跑
  （resume→save 逐字节一致，只差 step 字段）。
- 过拟合自检（big-r3.6 4 帧 / 150 步 / lr 1e-3）：loss **0.7005 → 0.0244**，
  valid 0.039 → **0.997**，平面准确率 0.30/0.30/0.30/0.39/0.51 → **0.59/0.65/0.56/0.35/0.38**（仍在升）。
- **口径更正**：「三值 vs f32 平面 argmax 0.9871」被 98% 背景像素灌水。只算部件像素时，
  三值 ckpt 的平面准确率是 **0.28–0.52**，f32 是 **0.74–0.91** ⇒ 事后三值化是崩的，QAT 不是可选项。
- 未做：清单约束 argmax。

### Added（`trit-parts` 反向内核：四类算子 + STE 口径对齐）

- `backward.rs`：卷积 / 转置卷积 / 最大池化 / 通道拼接的 f64 参考实现（前向 + 反向），
  中心差分逐元素对拍（conv 1×1 与 3×3、有/无 ReLU）最大相对误差 < 1e-6。
- `ste_apply`：`E = q·scale` 的梯度经 STE 回落到 latent 与每通道 scale；与 `trit-train`
  的 `Identity / Clipped / Soft` 三种 STE 做单步更新对拍，逐位一致。
- `shaders_bwd.wgsl` + `gpu_bwd.rs`：8 条反向管线（conv_dx/dw/db、pool_dx、cat_dx、convt_dx/dw/db）。
- `parts-gradcheck` 二进制：GPU ↔ f64 CPU 对拍 10 项，判据 `max rel < 2e-3`，实测 ≤ **2.1e-6**。
  变异自检：conv_dx 权重×2 / convt_dw×2 / pool_dx 减半，三个变异全部判红（rel = 0.5）。
- **未做**：训练循环（CE/BCE/优化器）、清单约束 argmax。

### Added（`trit-parts`：部件平面头进仓，模型不再寄居 `.yanagent`）

- 新实验 crate `crates/trit-parts`（`publish = false`，GPU 在 `gpu` feature 后）：
  权重加载 + BN 折叠、WGSL conv/pool/cat/ConvT、UNet 前向（f32 与每通道三值双模），
  以及 `parts-parity` 对拍二进制。按工作区死命令，模型归本仓，训练与推理一律 Rust 三进制。
- 判据（本机 RTX 4060 Ti / Vulkan，384²，与搬迁前逐位一致）：
  f32 `max|Δlogit| = 2.608e-4`、平面 argmax **737280/737280**；
  三值 vs PyTorch 同套量化 `max|Δ| = 1.367e-1`、argmax **0.999688**；
  三值 vs f32 argmax 0.987118、幅值 4.78→1.25 ⇒ 事后三值化不可用，必须 QAT+STE。
- **未做**：反向内核、训练循环、清单约束 argmax。交付模型仍缺，等这三件。
- 夹具不进 git：`D:\KF\trit-data\parts-parity`（22 MB）。

### Added（无损回退底座 + 依赖脱离体检）

- `scripts/snapshot.py`：不依赖 git 的字节级快照（内容寻址对象库）——`save` / `verify` / `restore` / `list`。
  回退补回被删、覆盖被改，**默认不删快照后新写的文件**（`--prune` 才删）；写回后逐文件 SHA-256 校验；
  回退前落 pending 标记，中断后重跑同一条命令即幂等收敛。实测本仓 623 文件 / 5.15 MiB，对象库 6.9 MB。
- `scripts/deps.py`：把「某个 crate 能不能整块摘出去、缺哪几块」逐条列出来（继承字段 / 内部依赖 /
  内部 dev / 越界引用 / build.rs），只读、离线、不改文件。本仓实测：31 个 crate **无一可直接摘出**；
  150 继承字段、54 内部依赖、2 内部 dev（`trit-gpu` / `trit-net` → 不可发布的 `trit-texture`）、
  **0 越界引用**、0 build.rs；7 个 crate 无内部依赖；17 个不可发布。
  （更正：早先报的「5 处越界引用」是**误报**——扫描器只看 `..` 前缀、没解析路径，
  `src/matmul/baseline.rs` 的 `../matmul_f32.wgsl` 其实仍在 `src/` 内。已改为解析后判归属，
  并把「指向不存在文件」单列为缺失引用。）
- `scripts/deps.py detach <crate> --to <dir> --verify`：**copy 模式脱离**——把 crate 与传递内部依赖
  （含 dev 依赖）整块拷到目标目录，实体化 `*.workspace = true`（含点号形式的依赖写法）、
  把 `workspace = true` 依赖展开成 `{ path = "../<名>", version }`，再用 `cargo metadata --offline` 验一遍。
  只写目标目录，源仓一个字节不动；实测 `trit-attn` 脱离后 **`cargo check --offline` 5.07s 通过**，
  `trit-gpu` 连同 `trit-texture` 的 dev 闭包一起脱离也能独立解析。
- `scripts/vendor.py save/restore/status`：**离线自足开关**——`cargo vendor` 整批拷进 `vendor/` 并插入带标记的
  `.cargo/config.toml` source replacement，`restore` 按备份还原并删目录；两个方向都用 `cargo metadata --offline` 验。
  实仓演练：**337.3 MiB**、`cargo check --offline -p trit-attn` 4.87s 通过；restore 后 `git status` 干净。
- 五个工具各带 `--self-test`（21 / 22 / 17 / 10 / 39 条）并进 CI；`bfxh/repo-tools` 另有 **57 个场景测试**
  （边界/不变量/组合矩阵 + 本地 bare 仓端到端 publish），CI 的 `scenarios` job 里跑。
  变异门登记 57 条自锁（12 + 16 + 17 + 5 + 7），登记表 **431 → 488**。
  （POSIX 绝对路径那条不登记：Windows 上才可观测，Linux 上会读成 SURVIVED 造成假红。）
  场景测试当场抓到 4 个真缺陷并修掉：命令不存在不回退（改 127 并回退）、prune 不清空目录、
  POSIX 绝对路径漏拦、`.env.production` 漏网。

### Changed（变异门：三语言口径 + 逐目标 fail-closed + 门自身自测）

- 登记表 **385 → 431 条**、目标 30 → 36：新增 python **39** 条（`module_budget` / `hazard_gate` /
  `publish_graph` / `pr_hygiene` 的 `--self-test` 面）、bash **7** 条（`cli_smoke.sh` 的断言工具）、
  门自身 **12** 条（裁决链 / runner 推断 / 空集 / preflight 边界）。
- `hazard_gate` 自测补两条夹具（**登记了但没写不变量仍要红**、**SAFETY 文档在签名上方且离匹配点超过 8 行**），
  并把内联测试夹具改名 `inline_cfg.rs`——原名以 `tests.rs` 结尾，`rel.endswith("tests.rs")` 已经把它当测试，
  边界判定等于空转，改坏也测不出来。
- `RUNNERS` 三种语言口径：`cargo test` / `<script> --self-test`（python）/ `bash <script> --self-test`；
  登记表没写 `runner` 时按 pkg 后缀（`.py` / `.sh`）推断，脚本不会再落到 `cargo test` 去跑。
- fail-closed 改成**逐目标**：多目标一起选中时，0 条登记的目标不能再被别的目标带绿；
  不带 `--pkg` 且登记表全空同样判红。唯一的松口是 `EXEMPT`，且自证一失效（出现自有 `fn`/自测面）就判红。
- 修复门的恢复路径：写回用 `newline=""`、恢复按字节。此前 Windows 上默认写回会把整篇 `\n` 翻成 `\r\n`，
  `bash` 见到 `\r` 直接语法错 ⇒ "抓住"被误判成崩溃、工作树也被门改坏。
- 新增 `scripts/mutation_check.py --self-test`（**36** 条检查，毫秒级）与 CI job `mutation gate (self-test)`；
  门的判定链（编译红≠抓住、崩溃≠断言、空集≠证据）从此有人盯。
- CI collect 收集 `scripts/*.sh` 与 `crates/*/scripts/*.sh`；字符类必须含 `-`，否则 `crates/trit-immune/...` 一条都收不到。

### Fixed（`trit-re`：GOT 基址按寄存器跟踪——`get_pc_thunk.ax` 等不再漏检）

- 此前只认 `call __x86.get_pc_thunk.bx; add $imm,%ebx`；PIE 构建里 GCC 会按函数挑寄存器
  （实测 `get_pc_thunk.ax` / `.dx` 都出现），`mov 0x10(%eax),%ecx` 这类访问被漏掉。
- 现在 thunk 体按字节识别（`8B 04|0C|14|1C|34|3C 24 C3`）取出寄存器号，`add $imm`
  支持 eax 短编码 `05 imm32` 与 `81 C0|reg imm32`；基址表按寄存器分组；访问侧按 `modrm`
  的 `rm` 取寄存器（`8B/8D/39/3B/85`、`80/81/83`、`FF /2|/4|/6`）。
- **更正上一片的结论**：`c32-pie` 的 `_ITM_deregisterTMCloneTable` / `_ITM_registerTMCloneTable`
  上一片被判 `False`（"本文件不引用"），实际 crt 用 `get_pc_thunk.dx` + `call *%eax` 间接调用它们
  ⇒ 现在正确为 `Unknown`。`c32-fptr-pie` 的 `strcmp`/`memcmp` 同样由 `False` → `Unknown`。
- 其余样本（c32-nopie / x86-64 与 AArch64 glibc / ripgrep）读数不变。
- 测试 **92 → 94**；变异 **25 → 27/27**（新增"GOT 基址只认 EBX""EAX 的短 add 编码不认"）。
- **未证**：不做数据流——寄存器后来被改写成普通指针时仍按 GOT 基址相加，
  方向只会多判 `Unknown`（不会多判 `True`）。

### Fixed（`trit-re`：i386 立即数取址——函数指针不再被判"没有引用"）

- 取导入函数地址时，非 PIC 给的是 **PLT 桩地址**（`push $strcmp@plt` / `movl $…,-0x4(%ebp)`），
  原先只比对 GOT 槽位，打不中 ⇒ 只被取址、没有直接 call 的导入落 `False`。
  新增第三遍扫描：`B8..BF imm32`、`68 imm32`、`C7 45|85|05 imm32` 的立即数同时比对
  GOT 槽位与已知 PLT 桩地址，命中只把该导入降级 `Unknown`。
- 取址识别补 `cmp r/m8|32, imm8|32`：`80/81/83 BB disp32`（EBX 相对）与 `80/81/83 3D disp32`（绝对）。
- 真实样本（`fptr.c`：`f = strcmp; if (argc>2) f = memcmp; return f(...)`）：
  `c32-fptr`（非 PIE）`strcmp`/`memcmp` 由 `False` → **`Unknown`**；
  其余 32 位/x64/ARM64 校准样本读数不变。
- 测试 **90 → 92**；变异 **23 → 25/25**（新增"取址不认 PLT 桩地址""C7 立即数偏移少 1"）。
- **已知假阴性（下一步）**：`c32-fptr-pie` 用 `get_pc_thunk.ax` 把 GOT 基址放进 **EAX**，
  `mov 0x10(%eax),%ecx` 识别不到 ⇒ `strcmp`/`memcmp` 仍为 `False`。
  现在只认 `get_pc_thunk.bx` + EBX 相对形式，需要按寄存器解码 modrm。

### Added（TTX3：万级大纹理档案——瓦片化 + 层级混搭 + 流式解码）

- `trit-texture` 新容器 **TTX3**（新模块 `ttx3`）：把 TT3 推到万级——
  - 基面 **10240×10240 = 1.05 亿纹素**（TTX2 上限的 25 倍；单边上限 65536，
    单级纹素上限 2^30）；
  - **瓦片化**：256×320 纹素/瓦片（64×32 个 4×10 块，与块形状严丝合缝），
    瓦片 = 编码/校验/解码/显存上传的统一单元；
  - **层级混搭**：每级 `LevelPolicy`——细层 `Capacity`（2.4 bpp 纯容量）、
    粗层 `Strength`（瓦片双写冗余，单副本损坏自动恢复；默认混搭 =
    `suggest_chain` 最粗两级 Strength）；
  - **流式**：`Ttx3Archive::decode_tile` 只物化单瓦片 320 KB RGBA；
    `verify` 逐瓦片全档校验；u64 偏移、封闭布局无回填；
  - **校验**：逐瓦片 GF(3) CRC-16 盖三元载荷 ⊕ FNV-1a 盖 RGB565 端点字节
    （只盖载荷的话端点损坏检不出来——开发中发现）；
  - **账**：10240² 全链 6 级存档 ≈ 42.1 MiB vs RGBA 533 MiB（12.7×），
    见 docs/TTX.md 的 TTX3 章节（逐级账可 `level_storage_bytes` 复算）。
- 开发中抓出的三个自伤 bug（各有回归测试）：级目录条目 20 B vs 解析 16 B
  步进错位、解析头部偏移位置错、瓦片按瓦片存储却按整图块序拼装解码。
- 测试：`trit-texture` 40 → 48（往返/混搭/强度恢复/双副本耗尽/Capacity
  检错/尺寸与级数拒绝/魔数与 flags/万级封闭账/与 crate 路径逐位一致）。

### Added（扫描分层：前端/后端识别——产物面 + 网络面 + 组件地图）

- `trit-redteam binary`：新增 `side` / `artifact` 字段——`.wasm`（`\0asm` 魔数）
  与 HTML = **前端产物**，PE / ELF = **后端（原生）产物**；前端产物跳过
  PE/ELF 硬化解析（无此面，报告 hardening=null）但**泄密/路径检查照跑**
  （wasm 里嵌 API key 是真实威胁）。产不出格式的报错信息同步更新。
- `trit-procscan`：报告新增 `network_roles`——采样窗口内每个有网络行为的
  进程的角色：**监听 = 在当后端（server）/ 发起连接 = 在当前端（client）/
  双角色（both）**，带监听端口数与连接目标数（去重）；重复采样去重。
  边界：这是窗口内的行为角色，不是进程的永久身份。
- 新文档 `docs/ATLAS.md`：全部 28 crate + playground 的**分层地图**
  （浏览器前端 / 语言前端 / 编译后端 / 执行后端 / 语义层 / 实验层 /
  横切安全工具 / 入口），逐条给证据（manifest 依赖、产物特征、放行清单），
  并说明三个扫描面（产物 side / 网络 roles / hazard gate 放行范围）怎么消费它。

### Added（`trit-procscan` 网络面检查：地址分类 + 外联/监听/扇出/连接失败）

- 新模块 `net`，接入 `run`/`analyze` 的报告（`network_findings`）：
  - **地址分类器**：RFC 作用域分类（Loopback/Private/CGNAT/LinkLocal/Multicast/
    Unspecified/Public/Invalid），IPv4 严格四段十进制；IPv6 前缀级
    （`::1`、`fe80::/10`、`fc00::/7`、`ff00::/8`、`::`），带括号写法可剥，
    `::ffff:a.b.c.d` 映射回落 v4 分类。采集端拼法 `{addr}:{port}`（IPv6 无括号）。
  - **四类发现**（只陈述证据形态，不下「恶意」结论）：
    - `outbound-connection`（high）：连到 Public / CGNAT（CGNAT 按外部算，口径已写明）；
    - `listen-all-interfaces`（high）：`0.0.0.0` / `::` 上的监听（面向所有网卡；
      只听回环或内网单卡不报）；
    - `egress-fanout`（medium）：同一 pid 对 ≥8 个不同非本机主机发起连接
      （扫描/信标重试的常见形态）；
    - `connect-failures`（medium）：同一 pid ≥4 个不同目标停在 SYN_SENT。
  - **重复采样去重**：同一条连接每个采样间隔重拍一次，先按 (host, port, state)
    去重再判阈值（10 次采样 ≠ 扇出 10 主机，有测试）。
- 修复：原 `is_loopback` 手搓前缀匹配既混了私网、又漏 CGNAT/link-local IPv4，
  IPv6 带括号写法会误判成外联——职责并入分类器后按 RFC 口径重写。
- 边界（不猜）：DNS 未采集 ⇒ 只能对 IP 字面量分类，回答不了域名；
  TCP 表是瞬时快照，看见 LISTEN 不代表一直在听。
- 测试：`trit-procscan` 17 → 26（分类表/畸形地址/四类发现/去重）。
- 变异新增 3 条（私网误判成外联、监听全部网卡不报、扇出阈值失效），全部被抓住。

### Added（`trit-procscan` 动态追溯/追踪：事件流离线重放）

- 新模块 `trace` + 新子命令 `trit-procscan trace <events.jsonl> --pid N`：
  对 `run --events` 采集到的 JSONL 做**离线、确定性**的动态追溯：
  - **追溯**：沿 ppid 链回溯到采样里能看到的根（root → target 方向），
    每环带首末出现时间/采样次数/命令行；父进程不在采样里**显式说明（不猜）**；
    ppid 环（采样伪影或伪装）检测并停止，不死循环；
  - **追踪**：正向收齐目标 pid 的多级后代子树，按首次出现排序；
  - **证据绑定**：模块 / TCP 连接按 pid 绑到链上成员；目录写入没有 pid，
    单列全程时间线；采集器 Note 原样带出。
- 同一份 JSONL 重放结果位相同一（JSONL 往返对拍有测试），可当复算门。
- CLI：`Analyze` 与 `Trace` 共用事件读取；`trace` 不参与 `--strict` 判定
  （它没有发现语义，只有证据链）。
- 测试：`trit-procscan` 3 → 16（追溯/追踪/缺口说明/环/证据绑定/JSONL 往返/JSON 形状）。
- 变异新增 2 条（后代漏间接子树、末次时间不更新），全部被抓住。

### Added（`trit-lsp` 深层三值诊断 + 导航；`trit-unsafe` 扫描面加深；Mimosa 深度扫描复核）

- `trit-lsp`（编辑期「更深层次的三进制扫描」）：
  - **深层三值诊断**（新模块 `semantics`）：
    - 矛盾律 / 排中律陷阱 lint：`a & !a`、`!a | a`（含 `&&`/`∧`/`∨`/括号变体）——
      CONTRIBUTING 红线的「矛盾律在三套语义下都不成立」在写代码时就报警
      （a = X 时结果为 X，不是 False/True）；不同变量、双侧同否定、常量词不误报；
    - **语义分歧对拍**：穷举赋值（≤4 变量）对 K3 与 Ł3 各求值一次，
      结果不同就给出带具体反例的 Information 诊断（如 `a => a`：K3=X、Ł3=1）。
      边界：B3 的毒值吸收使含 X 的求值几乎必然与它们不同，不参与对拍（否则是噪音），
      B3 规则差异靠悬停真值表呈现。
  - **变量导航**（新模块 `nav`）：`definition`（首次出现）/ `references` /
    `documentHighlight` / `rename`（WorkspaceEdit；新名必须是合法标识符且非常量词）。
    `.tri` 是单表达式文件，「定义」= 变量首次出现。
  - 诊断新增 severity 字段（lint=Warning、分歧=Information，原错误仍为 Error）。
  - 测试：lib 21 → 44、wire 1 → 2（definition/references/rename 走真 stdio 会话）。
  - 修复过程记录：律 lint 的词法匹配曾有三处 bug（`(x)` 形态 token 数、
    `!a & !a` 被从 `!` 内部重扫成 `a & !a`、一元算子夹在操作数间死循环），
    各有回归测试；变异门新增 3 条锚点全部被抓住。
- `trit-unsafe`（扫描面加深）：
  - RISKY_APIS 补 `MaybeUninit` / `mem::forget` / `write_bytes`（14 → 17）；
  - `unsafe extern`（edition 2024）声明块纳入扫描面（新 kind `extern`，
    与 fn/impl/trait 同为「承诺面」，不判 Risky 只记账）；
  - 修复存量死模式：`extern "C"` 因 scrub 抹掉字符串内容**从未匹配过**，
    改为 scrub 后仍可命中的 `extern`；
  - GUARDS 补 `is_aligned` / `NonNull` / `size_of`（16 → 19）。测试 12 → 15。
- 安全扫描复核：docs/review/mimosa-deep-scan-2026-10-28.md——Mimosa deep 扫描
  （inconclusive）6 条发现逐条人工复核全部为误报/构建产物（含 `eval` HIGH 是
  变异锚点字符串、`ternary_corpus.rs` 不存在、MongoDB 在 rustdoc 产物里）；
  不宣称项目安全。变异锚点新增 4 条。

### Added（`trit-learn` 神经组件基座 + `trit-attn` 注意力/残差/FFN 训练集成 M0）

- `trit-learn`（可发布）从「量化 + STE」扩成神经组件基座，四个新模块：
  - `dense`：**批量三值 QAT 全连接层**（per-row scale、STE 反向、梯度层内累积、
    外部优化器接口；与 `trit-train` 的单样本探针层互补，面向多层堆叠 + 批训练）；
  - `loss`：MSE / hinge / softmax 交叉熵的解析梯度、数值稳定的 `softmax`
    与注意力反向要用的 `softmax_backward`（Jacobian-向量积，有独立数值对拍）；
  - `opt`：平面向量优化器（带动量 SGD / Adam，含偏差修正）与全局范数裁剪；
  - `activation`：tanh / ReLU / sigmoid 及其「由输出求导」的实现。
  `trit-learn` 测试 6 → 29（新增 23，含 **STE 代理前向梯度检查**：对 latent 的解析
  梯度与光滑代理的有限差分对拍——真前向对 latent 分片常量，直接对拍恒为 0，是伪检查）。
- `trit-attn` 训练集成（ROADMAP §3 项）：新模块 `block` + `train`。
  - `AttentionBlock`：三值 QKV 投影 → `softmax(QKᵀ/√d)` → 残差 → 三值 FFN（tanh/ReLU）
    → 残差；前向始终用三值权重（QAT，无「导出再量化」落差）；反向是全链 STE
    （softmax 用 `softmax_backward`，残差分双路，激活用 `Activation::backward`）。
    权重/尺度梯度由 `BlockOptimizers`（每参数张量一个 SGD/Adam 实例）统一应用。
  - 验证：`dX` 端到端有限差分对拍（接线检查）；块内 `A·V` 与 `scores::attention`
    独立实现逐元素对拍；ReLU 变体同拍；批累积翻倍检查。
  - `train` 模块：关联回忆任务（`[k1, v1, k2, v2, q]`，`q` 可指任一键，值位置 1 或 3，
    24 样本；bipolar one-hot token，置换由种子固定）。**实测（1200 轮、lr=0.3、
    动量 0.9）：loss 0.964 → 0.008，末位 top-1 召回 1.000**，全程三值前向。
    读数 `attention_on_value_position ≈ 0.06`（均匀 0.2）——本配置下 FFN 支路
    主导记忆（配对固定 ⇒ 可背答案），注意力未被逼成内容寻址；要证注意力必要性
    需要「置换随样本变化」的数据集，M0 不做。
  - 死区教训（记入初始化注释）：latent 零均值小扰动 + scale 0.25 ⇒ `q` 全 0，
    前向分片常量，训练空转；改为随机符号、幅值 `U(0.1, 0.3)`（`|w/s| ∈ [0.4, 1.2]`）
    混合三值起步。
- CLI：`trit-attn train [--epochs N] [--lr F] [--hidden N] [--seed N]`（JSON 报告）。
- 跨平台约定（CI 教训）：`softmax` / `tanh` / `sigmoid` / `ln` 改为 **f64 内部求值再落回
  f32**——各平台 libm 的 f32 超越函数差 1 ulp，1200 轮训练把它放大成不同盆地
  （Windows 召回 1.0、Linux/MSRV 0.75）；f64 内部化 + 断言留余量（召回阈值 0.7）
  后三平台一致。
- 测试：`trit-attn` lib 8 → 21、CLI 3 → 7。
- 变异新增 4 条（STE 饱和门失效、softmax 不归一化、注意力丢 1/√d、残差一丢 X），
  见 `scripts/mutation_check.py`。

### Added（`trit-machines` 分级回路 M0：Issue #166）

- 新模块 `graded`：把 `snn` 当场地，四档流水线 `Find → Wait → Exchange → Conclude`。
  - **自主搜寻**：按 `seeds` 切块逐块探针，用**块外被带动的脉冲数**打分，取最高 `groups` 块——
    不需要指定目标；得分全 0 就停在 `Find`，结论 `Unknown`（不猜）。
  - **等待**：命中后静默 `wait_ticks`，末态跨阶段续跑（不是每段从零开始）。
  - **双向 / 散布**：`groups = 2` 轮转对答，`> 2` 散布轮转；可选三值 Hebbian 强化
    （只把空连接 `0` 补成 `±1`，不翻已有符号、不改阈值/泄漏/不应期）。
  - **收敛**：每组按脉冲极性投票，合成三态判决；连续 `quorum` 轮不变才判 `Conclude`，
    否则轮数耗尽判 `Unknown`。
- `snn` 新增 `simulate_with_input` / `simulate_with_input_from`（逐神经元驱动 + 末态续跑）
  与 `Run`（`fired` / `polarity`）；`simulate_with_drive` 改为其薄包装，旧行为逐字不变。
- 测试：`trit-machines` 23 个（新增 6：找不到停在 Find、搜寻选中驱动块、双向收敛、
  散布四组、强化只补空边、非法参数全拒）。
- CLI：`trit-machines graded [--size N] [--seed N] [--groups N] [--rounds N]`。

### Added（`trit-graph` M6：端到端三态节点分类 M0）

- `TernaryClassifier`：一层消息传递 + 三叉头；训练用软松弛（`tanh(latent)` + one-hot/均匀邻居状态），
  推理用硬三票 + 议会；解析梯度（`tanh → mean → 线性头 → softmax → CE`）。
- `ClassifierSample` + `synthetic_samples`：一跳到目标节点的合成任务，标签由恒等规则生成。
- 实测（300 样本、300 轮、lr=0.5）：**loss 0.368、准确率 1.000**；忽略边符号的基线 **0.357**；
  学到的转移表接近恒等（支持 `[+2.1,-0.2,-2.2]`、中立 ≈0、反对 `[-2.1,0.1,2.2]`）。
- 梯度有有限差分对拍；测试共 59 个（新增 4：硬推理、梯度对拍、训练超基线、孤立节点）。
- 变异新增 3 条（标签梯度符号反、头梯度漏特征、聚合梯度少除入度），**25/25 全部被抓住**；
  其中"少除入度"第一次因为梯度恰为 0 而存活，换成有非零梯度的样本才锁住。
- 质量数据 312 条。

### Added（`trit-learn` 可发布 + `trit-graph` TriMPNN M0）

- 新 crate `trit-learn`（**可发布**）：把三值量化、STE 三变体、scale 梯度从 `trit-train`
  下沉；`trit-train` 与 `trit-graph` 共用，避免实验层互相依赖（发布图约束）。
  `trit-train` 保留旧路径 `trit_train::quant` 的 re-export。
- `trit-graph` **TriMPNN M0**：
  - `TransitionTable`：3×3 转移表（边状态 × 邻居状态 → 投票），前向硬三票、死区 ±0.5；
  - `fit_step`：`(边状态, 邻居状态, 目标票)` 监督拟合，反向用 STE 直通到 9 个 latent；
  - `TriMpnn`：收集入边消息 → 议会合成；无入边节点保持原状态；支持多轮。
- 测试：`trit-graph` 55 个（新增 7）、`trit-learn` 6 个（迁移）；`trit-train` 仍 8 个。
- 变异新增 4 条（反对边不取反、死区边界含等号、拟合梯度反向、消息取错端点），
  **22/22 全部被抓住**；质量数据 309 条。

### Added（`trit-graph` M4：三态图核）

- `wl_subtree_kernel(a, b, rounds)`：两图**联合** WL 细化（共用签名→颜色表），
  逐轮累加颜色直方图点积；节点三态与边状态都进签名。
- `path_kernel(a, b, max_len)`：带标签有向路径核（节点码 + 每步边码/终点码），
  长度 `0..=4`；组合爆炸在 M0 之外。
- `normalized(k, kaa, kbb)`：核归一化到 `[0,1]`。
- 测试共 48 个（新增 6）：同构 = 1；边符号/节点状态/结构不同 < 1；空图为 0；
  两个正则环（C3/C6）两种核都为 1（WL 类核的已知上限，写进文档）。
- 变异新增 3 条（WL 核忽略边符号、路径核忽略边符号、归一化分母错误），
  **18/18 全部被抓住**；质量数据 305 条。

### Added（`trit-graph` M3：三通道随机游走 / PageRank）

- `tri_pagerank(view, seeds, damping, iters, tolerance)`：支持/反对/冻结三通道一起传播；
  反对边交换 plus/minus，中立边把质量冻结为 unknown；阻尼向种子先验回流。
- `TriScore { plus, minus, unknown }` + `state()`：未知占优或并列 → 悬置，否则多数通道。
- 测试共 42 个（新增 7）：支持链传播、反对边翻转、中立边冻结、种子质量累加、
  平票悬置、无种子为空、死端保质量与质量守恒（种子总质量不变）。
- 变异新增 4 条（中立边不冻结、反对边不翻转、忽略阻尼、平票判真），**15/15 全部被抓住**。
- 质量数据 302 条。

### Added（`trit-graph` M2：三态超图 + 树分解容器）

- `TritHypergraph`：三态超边（成员位集 + 自身三态 + 关键位）；`incident` 关联查询；
  `verdict(id)` 对成员开议会（关键节点反对票强否决）。
- `TreeDecomposition`：袋（节点位集）+ 袋树；`validate(graph)` 校验节点覆盖、边覆盖、
  运行交（同一节点的袋在袋树上连通）；`bag_verdict` 袋内议会。**不做分解算法**。
- 议会规则抽成公共 `tally(votes)`，图邻居/超边/袋共用一份计票。
- 测试共 35 个（新增 11：超边构造/去重/多数/否决/空超边，分解覆盖/运行交/袋议会/多根 panic）。
- 变异新增 3 条（超边判决忽略成员状态、不校验边覆盖、不校验运行交），**11/11 全部被抓住**。
- 质量数据 298 条。

### Added（`trit-graph` M1：稀疏 CSR、共享视图、三态 1-WL）

- `TriGraphView` 视图 trait：稠密 `TritGraph` 与稀疏 `TritCsr` 只实现四个基本方法，
  出度/三态计数/拓扑序/DFS 树/议会/WL 全部从 trait 派生，避免两套逻辑分叉。
- `TritCsr`：`n + nnz` 稀疏邻接；`from_dense` 保留节点三态与关键位；`neighbors` / `edge`。
- `wl_refine`：三态 1-WL 颜色细化（有向、边符号参与签名）；`color_count` 便于比较划分。
- 实测/测试：路径 vs 星形 5 色 vs 2 色；菱形把一片边改成反对 → 3 色变 4 色；
  C3/C6 同为单色（1-WL 已知上限）；稠密与 CSR 的邻域/拓扑/议会/WL 结果一致。
- 变异：新增 4 条（CSR 偏移、CSR 丢状态、WL 忽略边符号、WL 一轮就停），**8/8 全部被抓住**。
- 限制：仍无超图/树分解容器、无权重/特征/反向索引；议会规则固定不可学习。

### Added（`trit-graph`：三态结构基础层 M0）

- 新 crate `crates/trit-graph`（`publish = false`），给后续 TriMPNN / Tri-TreeOracle /
  Tri-TD-GNN 准备地基：
  - `TritGraph`：三态节点（`+1/0/-1`）+ 四态边（支持/反对/中立/不存在）+ 关键节点掩码，
    位集稠密邻接；`for_each_out` / `out_counts` / `topological_order` / `is_dag` / `dfs_tree`；
  - `Tree`：DFS 生成树的父指针、先序、后序（逆先序）、子节点；
  - `council`：三态议会——支持边投邻居状态、反对边投其反、中立弃权；
    关键节点的反对票触发强否决，否则多数票、平票悬置。
- 限制写明：稠密邻接（n² 内存）、无权重/特征/稀疏/超图、议会规则固定不可学习。
- `docs/ROADMAP.md` 增加"三态结构模型"后期清单（TriMPNN/Tri-TD-GNN/Tri-HyperGNN/BiTri 栈等）。
- 测试 15 个：跨字边界邻居、拓扑序与环、DFS 树父子/后序、议会的多数/否决/平票/弃权。

### Added（`trit-float` M1：舍入模式、同比特范围/精度、锥形精度）

- **舍入模式**：`RoundMode::HalfAway`（默认）/ `HalfEven`；`new_with` / `from_f64_with`。
- **`Format { precision, exponent_digits, taper }`**：指数范围 `3^±((3^E−1)/2)`；
  `quantize` 溢出返回 `None`、下溢为 0；`log10_range` / `log10_error` 用于避免溢出。
- CLI 新增 `range`（16/32/64 比特，匹配尾数位 / 匹配指数位 / 范围优先）与
  `rounding`（平局偏差，HalfAway vs HalfEven）。
- 实测结论：
  - 32 比特匹配指数位：log10 范围 **353.2 vs IEEE single 83.4**，但有效位 6.92 → **5.73**（≈15× 误差）；
  - 16 比特匹配尾数位：范围 10^15 vs half 10^12（1000×），有效位 3.01 → 2.39；
  - 平局偏差：p=4 时 HalfAway **+0.60%**、HalfEven **−0.52%**；p=12 均趋 0。
    **"对称舍入 ⇒ 期望误差为零"在本仓取样口径下未复现**，记为未验证。
- 锥形精度只是旋钮（精度随 `|e|` 递减，单测覆盖）；真正的 Takum 需要锥形指数编码，未做。
- 新增 `crates/trit-float/README.md` 与两张对比图（`docs/assets/float-range.svg`、`float-precision.svg`）。
- 变异名单同步：`trit-float` 11 条（新增锥形精度/格式下溢两条，修正两处因重构失效的锚点）；
  README 的质量数据从 178 修正为脚本实测的 **287** 条。

### Docs（README 重写：定位、可视化对比、代价清单）

- 顶部改为"是什么 + 搜索关键词 + 一眼看强弱"：三张 SVG 对比图（CPU 流式、每参数字节、GPU），
  数据全部来自仓库内实测；`scripts/gen_docs_charts.py` 可重跑生成。
- 新增 [`docs/results/LESSONS.md`](docs/results/LESSONS.md)：三进制代价清单、已证负结果、测量经验、工程经验。
- 面向使用者的 README 不再叙述内部检查流程（完整检查矩阵移到 `CONTRIBUTING.md`）。
- 工作区表补齐 `trit-ops` / `trit-texture` / `trit-unsafe` / `trit-procscan` / `trit-lsp` / `trit-train`。
- 更正 `trit-train` 的 STE 来源表述：`trit-net` 已有最小 STE，本层是 per-row scale + 三变体 + 位平面 ALU。
- `docs/DESIGN.md` 去掉本机绝对路径。

### Added（`trit-train`：三进制训练 M0——STE + 位平面 ALU）

- 新 crate `crates/trit-train`（`publish = false`），在 `trit-net` 已有的最小 STE 之外扩成可比较的一层：
  - **STE 三变体**：Identity / Clipped（饱和区归零）/ Soft（`1-(w/scale)^2` 衰减）；
    每行 `scale` 可学习（LSQ 风格），scale 梯度 `∂L/∂scale = dy·Σqᵢxᵢ`；
  - **位平面 ALU**：双导轨按字并行的 `not`/`and`/`or`/`xor`，支持 Kleene / Łukasiewicz /
    Bochvar；9 种操作数组合 × 3 语义 × 长度边界逐元素对拍；
  - **`TernaryLinear`**：前向 `q+scale`、反向 STE，单样本 SGD；2×3 学习任务 14 个测试。
- 实测（24 核，16 M trit，7 轮取最快）：位平面 ALU **4 线程 ~90–100 Gop/s**（峰值），
  8 线程回落到 65–81（带宽/超线程争用）；**软件预取对顺序访问无收益**（±5% 噪声内）；
  1 M trit 规模会把结论测反（线程创建开销压过计算），bench 默认 16 M。
- 边界：不做三进制算术加法（进位串行，已证负结果）；点积是标量参考（2.4 GMAC/s），
  快速掩码内核在 `trit-ops`，受发布图约束暂不能复用。

### Added（`trit-lsp`：`.tri` 的三进制语言服务器 M0）

- 新 crate `crates/trit-lsp`（`publish = false`，独立二进制），stdio + JSON-RPC，
  把 `.tri` 关联到 `target/debug/trit-lsp` 即可用：
  - **诊断**：与 `trit build` 前端同规则（单表达式文件、解析错误行列 → LSP range）；
  - **悬停**：运算符名称/优先级/结合性 + 当前三值语义下**现算**的 3×3 真值表；变量/常量解释；
  - **补全**：运算符（含 `∧∨⊕→≡` 等 Unicode 拼写）、常量词、本文件变量；
  - **文档符号**：文件内变量。
- 语义不复制：解析走 `trit_core::Parser`、真值表走 `trit_eval::eval`；
  运算符表每个拼写都有 `operators_round_trip` 测试保证解析器接受。
- 三值语义由 `initialize.initializationOptions.algebra` 选择（`kleene`/`k3`、
  `lukasiewicz`/`l3`/`luk`、`bochvar`/`b3`），默认 Kleene。
- 位置按 UTF-16 码元换算（中文注释不会错列）；同步方式 Full。
- 验证：26 个单测 + `tests/wire.rs` 起真实子进程走完整会话（initialize → didOpen → hover
  逐格断言 Bochvar 真值表 → completion → documentSymbol → didChange 诊断 → shutdown/exit）；
  clippy/rustdoc `-D warnings`、fmt、模块预算全绿。

### Changed（`trit-ops`：掩码内核行阻塞 2，大行数 −4～10%）

- 掩码内核两行共享一次 `x` 装载（`row_dot_mask2`）：每 8 trit 的装入从 3 次降到 2.5 次，
  两行仍各用 4 路累加器；输出与单行版**逐位一致**，奇数行的「成对 + 尾行」路径有单测。
- 配对实测（`bench --mask-pair`，21 轮交替）：1536×576 → 0.985（15/21）、
  8192×576 → **0.956**（14/21）、49152×576 → **0.896**（16/21）。
  收益随行数增长；小行数无可测变化。绝对值表未重测（测量期有并发负载，只报配对值）。
- **`AUTO_LUT_ROWS` 40960 → 65536**：掩码变快后 tryte 的反超点后移。重测
  （`--pair 掩码 tryte`）：49152 行 tryte 只有 0.945（4/15，已落后）、65536 打平（1.004）、
  81920 起 1.164（9/9）。旧阈值会让输出层走更慢的查表。
- 非 x86_64 的标量回退直接调两次单行版；`gemv_mask_single` 保留为 A/B 基线。

### Changed（`trit-ops`：拆表查表改用映射表，快 13.6–19.1%）

- 拆表的两次查表原用 `code % 9` / `code / 9` 定位，换成 243 项 `u16` 映射
  （`SPLIT_MAP`，486 B）后压成一次装入；两种写法累加顺序相同，结果逐位一致
  （`split_map_matches_divmod_bitwise` 单测锁住）。
- 实测（`bench --split-map`，cols=576，4 个行数档 × 7 轮配对，每档 7/7 胜）：
  中位比 576→0.864、1024→0.809、1536→0.824、2048→0.830。
- **交叉点没动**：`1792 → 0.349×`、`2048 → 1.067×`，`LUT_SPLIT_ROWS = 2048` 不变。
  `gemv_auto` 改走映射；`gemv_with_split_tables`（`%9`/`/9`）保留为 A/B 基线。
- 工具：`bench --split` 增加「拆表 + 映射查表」一行；新增 `bench --split-map` 配对模式。

### Changed（`trit-gpu`：拆掉 655 行的 matmul 驱动函数）

- `crates/trit-gpu/src/matmul.rs`（单函数 `run_async` 约 630 行）拆成
  `matmul/{mod,gpu,inputs,ternary,baseline}.rs`：开设备 / 确定性数据 / 三值内核族 / f32 基线族。
  最大文件 249 行，最长函数 <100 行（`clippy::too_many_lines` 对该目录 0 告警）。
- `bench.rs::bench_variant` 泛化为统一变体执行器：3D grid（split-K 用 z=4）、可选清输出、
  `Check::{Exact,F32}` 两种比对，去掉十份重复的「建管线 → 预热 → 计时 → 读回」。
- 测量顺序刻意保留在 `mod.rs`：同内核换位置读数能差 25%，历史读数都是按这个顺序取的。
- 读数回归（RTX 4060 Ti，512×4096×512）：o3 0.1044、split-K 0.1009、f32 最优 0.2992 ps/MAC，
  与拆前同量级；全部 `matches=true`；GPU 测试 3 passed。

### Fixed（`trit-gpu`：缺 f16 的 adapter 上 f32 基线也起不来）

- #145 把 fp16 内核写进共享的 `matmul_f32.wgsl`，文件头的 `enable f16;` 是**模块级**开关：
  不支持 `SHADER_F16` 的 adapter（CI 的 Windows 软件后端就是）连 f32 基线着色器都建不出来，
  报 `Shader 'matmul-f32' parsing error: the f16 extension is not supported`。
- 把 fp16 内核拆到独立文件 `matmul_f16.wgsl`（只在 `SHADER_F16` 可用时才创建）；
  `matmul_f32.wgsl` 不再带 `enable f16;`。f16 变体的入口/绑定布局不变。
- 由新增的 `trit-gpu --features gpu` CI 门抓到（此前该 feature 从未在 CI 编译/运行）。

### CI（PR 矩阵补 macOS + gpu feature 门）

- PR 矩阵由 ubuntu+windows 扩为 **ubuntu+windows+macOS**：与 main 同矩阵。
  #147 的教训是「PR 门看不见 aarch64 ⇒ 合入后 main 才红」，macOS 的 10× 计费
  低于一次 main 变红的代价。
- 新增 `trit-gpu --features gpu` 的 test + clippy arm（与 `trit-texture --features png` 同形）：
  该 feature 默认关，此前 CI 从未编译 `matmul.rs`/`gpu.rs` 等内核代码。

### Fixed（`trit-ops`：非 x86_64 编译失败）

- #147 合入后 main 的 macOS（arm64）CI 红了：`simd.rs` 只在 `x86_64` 下导出
  `row_dot_{f32,f16,q4,mask}`，ARM 上没有定义。PR 矩阵只跑 ubuntu+windows（x86），
  所以 PR 全绿、main 才炸。
- 补 `scalar` 回退模块（语义与 AVX2 版逐项一致），非 x86_64 导出同一组函数；
  `MASK_LUT` 只在 x86_64 编译，避免死代码告警。
- 新增 3 条对拍测试（x86_64 上 scalar vs AVX2：mask / f32+f16 / q4），
  `cargo test -p trit-ops` 31 passed；`cargo check/clippy --target aarch64-unknown-linux-gnu -D warnings` 干净。

### Changed（`trit-gpu`：2-popcount 点积，实测负结果）

- 新增 `dot_word_2popc` 与入口 `main_tiled2o3` 的对照实现 `main_tiled2o2`
  （tile / 共享内存 / 输出映射与 o3 版完全一致，只换点积算法）。
- **恒等式成立**：`2·popc(a∧b) + popc(a) + popc(b) = n`，对任意位模式无条件成立；
  `tests/dot_identity.rs` 5 条纯 CPU 测试覆盖穷举与反例。
  （反观现有的 3-popc 版本依赖「正负导轨不交叠」，交叠时有 14,911 处不等。）
- **实测更慢**：RTX 4060 Ti，`1×1×1` 74,852.85 → 75,909.91 ps/MAC（−1.4%）、
  `33×100×17` 2,008.20 → 2,046.43 ps/MAC（**−1.9%**）。
- 结论：该内核不是 popcount-bound，少一次 popcount 抵不过额外移位。
  **保留 o3 为默认，o2 只作为 A/B 基线**，不追求上线。
- 验证：`cargo test -p trit-gpu` 5 passed；`--features gpu --test matmul` 3 passed
  （WGSL 合法 + 与 CPU 镜像一致）；fmt 干净；clippy 0 告警。

### Added（`trit-codec::pack` 线格式固化 + canonical 解码）

- **线格式写成稳定契约**（`pack.rs` 模块文档）：数字映射 `F=0/X=1/T=2`、字节内低位 trit 优先、
  `243..=255` 非法、尾部填充必须是 `False`、canonical 字节数 `len.div_ceil(5)`。
- `unpack_canonical(bytes, len)`：字节数必须精确，尾部 padding 必须规范；否则返回
  `NonCanonicalPadding` / `WrongByteCount`。这是唯一能保证「同一逻辑值只有一种字节串」的入口
  （宽松的 `unpack` 会接受非规范输入，破坏哈希/签名稳定性）。
- `Packed5`（单字节，构造期拒绝 `243..=255`）与 `Packed5Vec`（构造期一次校验字节数、非法码、padding，
  之后 `get` 不再重复检查）。
- `CodecError` 新增 `NonCanonicalPadding(u8)` 与 `WrongByteCount { expected, actual }`。
- 测试 +7：243 个合法字节全穷举、非规范 padding 拒绝、字节数拒绝、200 组随机差分（严格 vs 宽松）、
  越界 `get`、canonical 各长度往返。
- **行为不变**：`pack` / `unpack` 语义与字节输出未改，宽松路径保留给既有调用方。
- 验证：`cargo test -p trit-codec` 61 单测 + 9 CLI + 5 stress 全过；`cargo check --workspace --all-targets`
  通过；`cargo fmt --check` 干净；`clippy --all-targets` 0 告警；`module_budget.py` 213 文件全在 800 行内。

### Added（三进制构建工具 M0：`trit build`）

- `trit-build <src.tri> [--out DIR] [--algebra k3] [--force] [--check]`（独立实验 crate）：解析 → `simplify` → **穷举复核**
  （不等价即构建失败、不写产物）→ 产物 `expr.txt` / `truth.csv` / `truth.tritbin` / `lookup.c`
  + `build.json`；内容哈希增量缓存，`--check` 校验产物完整性。
- `TRB1` 容器：魔数 + 版本 + 语义 + 变量数 + 长度 + **双导轨位平面**（2 bit/trit）+ FNV-64 尾；
  基 3 打包/GF(3) CRC-3 因发布图门禁（实验 crate 不许互依）留到 M2。
- `lookup.c` 是刻意边界：三值语义固化为查表，执行交给 cc/rustc（不重写二进制后端）。
- 测试 +4（产物/缓存命中/篡改检测/重建不命中缓存）；变异门 251 → **253**（trit-build 3/3）。
- **双轨并行**（`--manifest jobs.json [--jobs N] [--prefer ternary|binary|balanced] [--dry-run]`）：
  三进制轨优先、二进制轨（外部 `cargo`/`rustc`）只吃剩余槽位，**不抢占**；分配策略是纯函数
  `schedule::pick`（4 条单测），`--dry-run` 先出方案。实测 7 任务/4 槽：wall 171 ms、busy 205 ms，
  6 个 `.tri` 在 cargo 的 163 ms 内全部完成。
- **M1：Verilog 子集读入**（`d.v / --output / --expect`）：复用 `trit-circuit::parse_verilog` +
  `propagate`，与 `.tri` 链路真值表**逐行对拍**，不一致即失败、不写 `build.json`；清单新增
  `{"kind":"verilog"}`（归三进制轨）。测试 +4；变异锚点 +1。
- **TRB2 规范形（加固）**：末字节里没用到的 trit 槽必须为 0；Rust 解码器、C 运行时
  （新增 `TRIT_ERR_CANON`）与 red-team 解析器同一契约。此前同一张表有 27 种写法
  （red-team 实测），内容哈希不等于语义身份；现在严格解码器只接受一种。
- **M2：TRB2 基 3 打包 + 运行时 + 双导轨导出**：`truth.tritbin` 改为 `TRB2`（5 trit/字节 +
  GF(3) CRC-3，27 trit 由 35 B 降到 **17 B**；12 变量 132,883 → **106,300 B**，−20.00%）；
  `--decode` 校验魔数/长度/CRC 并重出 CSV/`lookup.c`；`runtime/trit_runtime.{c,h}` 是
  **独立的 C 解码实现**，逐 trit 与 Rust 端对拍；`--emit-verilog` 导出双导轨 `design.v`
  （仅 kleene，非 kleene 显式报错），由测试内位级解释器与真值表逐行比对。
  测试 +12（含解码-重编码逐字节回环、非法字节、缓存键区分 `--emit-verilog`）；变异锚点 +4。
- **M3：位并行真值表 + e-graph 重写**：12 变量（531,441 行）算表由标量 299 ms 降到
  **23.8 ms**（每轮 64 组赋值；门语义从 `Algebra` 取 3×3 结果表按最小项铺开，K3/Ł3/B3 共用）；
  e-graph 规则**先自证后加载**（≤3 变量穷举，不过就不进图），按节点数最小提取，整链再穷举复核；
  `build.json`/`expr.txt` 记录用到的规则。产物与 M2 **逐字节相同**。
  顺带修正双导轨导出的 `^`：本仓 `Expr::Xor` 是强加法 ⊕（U 传染），按布尔异或导出会与真值表对不上。
  测试 +9；变异锚点 +4（规则自证、重写接入、强加法导出、位并行算子）。
- 文档 `docs/TERNARY-TOOLCHAIN.md`：论文依据（LLVM/MLIR/egg/BitNet/平衡三进制，DOI 已核）、
  分层设计、M0–M3 验收判据、继续靠 LLVM/Rust 的职责表、未验证清单。

### Added（trit-unsafe：三值逻辑审 unsafe）

- `trit-unsafe scan --root . [--deps] [--exclude …]`：识别 `unsafe { }` / `unsafe fn|impl|trait`
  与 transmute、from_raw_parts、get_unchecked、set_len、assume_init、static mut 等高危形态；
  用 `// SAFETY:` / `# Safety` 与断言/边界检查当证据，按 K3（复用 `trit_core::Algebra::Kleene`）
  判 Safe/Unknown/Risky 并按 crate 合成；`--strict` 有 Risky 即退出 1。
- 实测：本仓 209 文件 4 站点 **0 Risky**；含 193 个依赖 crate 时 224,696 站点 / 43,376 Risky，
  其中 87% 来自机器生成绑定（`windows` 38,042、`linux-raw-sys` 3,730、`spirv` 414）；
  排除绑定后 23,969 站点 / 1,138 Risky（`ash` 856 居首）。配合 `cargo audit`：已知漏洞 0。
- 局限：`Safe` 只表示证据齐全，不是 UB 证明；词法级扫描，不展开宏、不做跨函数推理。

### Added（trit-procscan：进程行为扫描 + MCP 体检）

- `trit-procscan run -- <cmd>`：采样进程树/命令行/模块/TCP/目录写入/输出，落 JSONL；
  `analyze <jsonl>` 离线重放（shell、网络工具、`-EncodedCommand`、Temp 模块、写可执行文件、外联等）；
  `mcp <config.json>` 逐个 server 握手，量启动耗时、工具数与 `tools/list` schema 体积（≈ tokens）。
  实测 `rea`：**207 工具 / 3.16 MB schema / ~79 万 tokens / 1682 ms**。
  证据边界：非管理员拿不到内核 ETW，文件读取/注册表/DNS 未采集（报告里明写）。


### Changed（trit-gpu：共享内存 bank 冲突，f32 最优再降 3×）

- **第二个根因**：行距 8 个 `vec4<f32>` = 128 B，正好等于全部 32 个 bank 的宽度
  ⇒ 同一 warp 的 16 行全落在同一组 bank 上。先试「+1 vec4 行填充」
  （reg4-K32 0.908 → 0.508 ps/MAC），再换 `part ^ (row >> k)` 的 XOR swizzle（→ **0.298**，再 1.7×）。
- 三个 f32 内核同法处理（各自按 warp 内行距选 key）：tiled 1.77 → **0.84**、
  reg2-K8 1.16 → **0.76**、reg4-K8 1.00 → **0.40**、reg4-K32 → **0.298**（ps/MAC）。
- 三值侧共享行距 8 word = 32 B 同样让 8 行落同一 bank 组，改成 **9 word**：
  o3 0.110 → **0.102**、split-K 0.112 → **0.101**、tiled 0.178 → 0.15、reg2 0.126 → 0.124。
- split-K 内核同时换成 **3-popc**（与 o3 同一恒等式），0.120 → 0.101，与 o3 并列三值最快。
- 对 cuda-oxide 的四对同结构差距扩大到 2.0× / 2.6× / 1.8× / 3.9×（最优对最优 4.5×）。
  三值最优 0.101 对 f32 最优 0.298 ≈ 3×（此前 8×，因 f32 侧这两步降得多），不同表示不作同尺结论。

### Changed（trit-gpu：128 位向量化装载，四对同结构全部反超 cuda-oxide）

- **根因定位**：此前 naive/tiled/reg2 落后的原因不是线程映射，也不是 FMA 收缩，而是
  **内存访问宽度**——cuda-oxide 的参考内核全用标量 32 位装载，照抄结构后在「每指令带宽」上吃亏。
- f32 改动：全局装载走 `array<vec4<f32>>` 只读视图（同一 buffer，新增绑定 4/5）；共享内存
  直接按 `vec4<f32>` 组织，内层一次 128 位读喂 4 个乘加。`k % 4 != 0` 保留标量回退。
  tiled 还把 A/B 子块都按 `[行][k]` 连续存放（B 的行就是输出列），内层 32 次标量共享读 → 8 次 vec4 读；
  顺手删掉 f32 侧两个已不接线的内核（1D naive、标量 K16 版）。
- 配对复跑（同一时间窗，ps/MAC）：naive 6.205 → **3.118**、tiled 2.225 → **1.774**、
  reg2-K8 1.348 → **1.148**、reg4-K8 1.557 → **1.001**、reg4-K32（共享 8 KB）**0.908**。
  四对全部领先（2.0× / 25% / 17% / 56%），最优对最优 **49%**。
  口径：仍是同算法同分块结构，但向量化装载属于实现级差异，NVIDIA 参考内核未做；
  若同样向量化，差距会缩小（幅度未知）。
- **补上 f32 tiled 与 reg4-K8 的逐元素校验**（此前只计时、不校验）。新校验当场抓出 vec4 版
  tiled 的错位：B 子块按 `[列][k]` 落位，而累加按 `[k][列]` 读。已修，并加 `k=37` 用例覆盖
  标量回退路径（`k=1` 的 tiny 用例只走 `full==0`，碰不到装载循环）。
- 三值侧同样试了 vec4 共享读：reg2 0.126 → 0.128、o3 0.110 → 0.126，均无收益（三值每 MAC
  已由 popc 主导，砍共享读没有回报），已回退；三值继续用 3-popc + split-K。

### Added（trit-gpu：4×4 寄存器阻塞内核）

- `main_tiled4`（三值）与同名 f32 内核：32×32 输出 tile、8×8 线程、每线程 4×4 累加器，
  每个 K-chunk 只搬 32+32 行/列 × 8 word 进共享内存；`matmul` 报告与 `bench` 增加 reg4×4 读数。
- 实测（RTX 4060 Ti，512×4096×512，ps/MAC）：三值 naive 1.52 / tiled 0.18 / reg2×2 **0.119–0.126** /
  reg4×4 0.131–0.134；f32 23.28 / 2.41 / 2.41 / **1.36**。
  **结论**：f32 侧 4×4 快 1.77×；三值侧反而慢约 8% —— 三值每 MAC 已经是 popc 主导，
  再加寄存器阻塞只增压力，最快仍是 reg2×2。最优对最优 ≈ 10.8×。
- 另做四个对照实验：**`vec2<u32>` 打包共享读** 三值慢 ~20%（0.125→0.153），不采用；
  **K 段 16 word（屏障减半）** 慢 ~35%（0.168–0.173）⇒ 屏障不是瓶颈；
  **split-K×4 + atomicAdd** 连测 5 轮稳定 **快 3–5%**（0.120–0.122 vs 0.125–0.126）⇒ 目前最快；
  **纯 `countOneBits` 微基准** 1.33–1.44e12 popc/s，矩阵乘达到 **71–75%**。
  结论：剩余差距在指令混合（共享读/索引/累加），并行度/共享内存宽度/屏障都已排除。
- **3-popc 内核**（`main_tiled2o3`）：利用双导轨不交叠不变量把 `popc(aₚ&bₙ)+popc(aₙ&bₚ)`
  合并成 `popc((aₚ&bₙ)|(aₙ&bₚ))`，每 word-pair 少 1/4 popc。实测 **0.110–0.114 ps/MAC**
  （比 reg2×2 快 ~12%，比 split-K 快 ~5%），popcount 利用率 79–82%。
- **NVIDIA cuda-oxide 同尺对照**（`benchmarks/cuda-oxide-compare/`，cuda-oxide + CUDA 13 + LLVM 21 + Rust 1.99.1，
  WSL2）：同卡 4060 Ti、512×4096×512、B 转置、5×20 中位数。四对同结构内核——naive 6.233 vs 我们 23.80、
  tiled 2.243 vs 2.378、reg2×2 1.328 vs 2.389、reg4×4 1.567 vs **1.349**。
  **如实结论：只赢 reg4×4**；唯一大幅领先是「三值 0.110 对 cuda-oxide 最优 f32 1.328 ≈ 12×」，但属不同表示。
- **f32 基线对齐 cuda-oxide 结构**：新增 `main2d`（2D 16×16 线程块 naive）与 `main_tiled2k8`
  （2×2 + K 段 8）。naive 23.4 → **6.238 ps/MAC**（与 cuda-oxide 6.233 打平，差距全部来自线程映射）；
  reg2 2.36 → **1.431**（K 段 16→8）；tiled 2.372（落后 5.8%）、reg4×4 1.329（**领先 15%**）。
  修了 f32 校验容差未取绝对值的 bug（负期望值时容差变负、判定恒假）。
- **f32 再压一档**：新增 `main_tiled4k16`（4×4 + K 段 16）。读数（ps/MAC）：2D-naive 6.257（cuda-oxide 6.233，
  差 0.4%）、tiled 2.369（落后 5.3%）、reg2-K8 1.452（落后 8.5%）、reg4-K8 1.340（领先 17%）、
  **reg4-K16 1.277（最优对最优领先 cuda-oxide 4%）**。（此档随后被 K 段 32 的 vec4 版取代。）
- 顺手修 `forward.rs` 里 gpu feature 下才可见的 clippy（`chunks_exact` → `as_chunks`）。


### Added（GGUF → MOD 入向导入）

- `trit-texture::gguf::import_gguf`：读 **GGUF v2/v3**，把未量化张量（`F32`/`F16`/`BF16`）
  按 `v > ε → +1 / v < -ε → -1 / 其余 0` 三值化，组装成 `TritModel`（MOD 语义）；
  `*.weight`（2D）+ 同名 `*.bias`（可选，缺省 0）按名排序成层，层间衔接复用 `TritModel::new`。
- CLI：`trit-texture` 新增 bin `gguf-to-mod`（`--threshold` / `--tensor` / `--max-bytes`），
  输出 TTX2 模型容器。
- 硬边界：只支持未量化类型；`TQ1_0`/`TQ2_0`/`Q*_K` 等**显式拒绝**（位布局未在本仓验证，
  猜错会静默产出错误权重）；预算：文件 256 MiB / 权重 5000 万 / KV 10 万 / 张量 10 万。
- 测试 +8（GGUF 头/元数据/张量校验、F16/BF16 解码、阈值稀疏、NaN/截断/超预算、
  层链不匹配、MOD 往返）；实测 232 字节 GGUF → 41 字节 MOD（2 层 8 权重）。
  变异门 244 → **248**。

### Fixed（复审 P3：双导轨封装 / BLIF 导出校验 / 解析方向结构门）

- **L01 `trit-dot::TernaryBits` 封装**：字段改私有，新增 `TernaryBits::new(pos, neg, len)`
  校验「平面长度 = ⌈len/64⌉、正负导轨不重叠、尾部填充位为 0」；`dot`/`dot_portable`/`dot_naive`/
  `dot_sparse` 与 `dot_words*` 统一返回 `Result<i64, DotError>`，长度不一致不再 panic 或静默截断。
  旧路径 `dot` 会索引越界 panic、`dot_portable` 按最短平面静默少算。
- **L03 BLIF 导出校验**：`to_blif` 先跑 `circuit::validate`（元数/重复驱动/悬空/环），再检查
  标识符（空、含空白、`.` 开头逐项拒绝）；新增 `BlifError::Structure` / `BlifError::Name`。
- **同批修正（导出/解析对称）**：`parse_blif` / `parse_netlist` 返回前同样过 `validate`，
  不再返回"能解析但导不回去"的电路；新增 `NetlistError::Structure`；fuzz 往返测试改为
  「基线可解析 + 变异样本只要求不 panic、接受即可往返」。
- 测试 +4（workspace **734/0**）；`cargo check -p trit-gpu --features gpu` 通过（编译门，
  无硬件执行）。变异门 240 → **247**（本批 7 条：双导轨三处、BLIF 导出两处、双向解析各一）。

### Fixed（复审 P2 批次：AIGER 头 / 逻辑运算 / 平衡三进制精度 / 编码校验 / 训练与 SNN / 解析预算）

- **M01 AIGER ASCII 头**：解析只接受 `aag`（标准 ASCII），`aig`（二进制）返回
  `AigerError::BinaryFormat`；导出改为写 `aag`，CLI fixture 更名 `and2.aag`。
  之前标准 ASCII 文件会被拒、二进制头被当文本硬读。
- **M02 逻辑 vs 逐位**：`&&` / `||` 不再被静默当成逐位 `&` / `|`，返回
  `VerilogErrorKind::Unsupported`（逐位运算保留）；向量逻辑表达式不再产出错误位宽。
- **M06 平衡三进制 `range`**：`checked_pow` + 饱和（#113 已修），本批补回归记录。
- **M07 浮点精度**：`digit_count` 改按**平衡三进制位数**（`(3^n-1)/2` 上界），
  舍入改为「相邻指数两个候选、各自 clamp 到合法尾数、取误差小者」——
  `5` 在 `p=1` 时得到 `3`（旧实现给 `9`）；补 `±2/±5/±8` 边界与穷举最近性测试。
- **M08 模型编码**：`format::encode` 改为 `Result`，先 `Model::validate`，再查
  `u16` 范围与乘积；非法模型/权重/空模型都拒绝，不再 `as u16` 截断或把 `2` 静默写成 `+1`。
- **M09 训练输入**：`learning_rate` 必须有限且 > 0、`epochs ≥ 1`，逐轮 `loss` 非有限立即报错，
  不再返回 NaN 报告或改写损坏模型。
- **M10 SNN**：新增 `Network::validate`（方阵/权重 `{-1,0,1}`/阈值/decay/规模），
  `simulate`/`simulate_with_drive` 改为 `Result`，膜电位用 `i64` 中间量并限制 tick 预算。
- **M11 解析预算**：`parse_netlist` / `parse_blif` 增加字节/网络/门数（BLIF 另有 cover 行）
  预算与 `*_with_limits` 入口，默认 1 MiB / 10 万 / 10 万 / 20 万，分配前拒绝。
- 测试 +9（workspace **730/0**）；变异门 228 → **240**（本批 12 条新锚点 + 3 条随迁）。
  兼容性：`aiger` 文本必须是 `aag`；`trit-net`/`trit-machines` 的 encode/simulate 变 fallible
  （两者都是 `publish = false` 实验层，不进稳定 API）。

### Fixed（复审 P0/P1 批次 4：sparse 视图越界 H08 + P1 五项）

- **H08 sparse `View::new` 越界/语义分叉**（`trit-codec/src/plan.rs`）：构造期完整验证
  下标严格递增、域内、符号区未用填充位为 0。修复前 `len=1,index=1` 让 `copy_into`
  在 `out[index]` 越界 panic；`[2,0]` 让 `get`（二分）与 `copy_into`（顺序写）给出
  不同向量。三条读取路径现在同语义。
- **H09 trit-net API 边界**（`infer.rs`/`train.rs`）：`forward`/`analyze`/`train` 入口
  先 `Model::validate()`；训练**逐条**校验样本维数与非有限值（此前只查第一条，第二条
  短样本在 `Shadow::forward` 索引时 panic）。手搓非法模型返回 `ModelError` /
  `TrainError::Model`，不再靠索引 panic。
- **H11 SDF 经典 XOR 映射**：`XOR2`/`XOR3` 此前映射成三值强加 `Xor`，与 Verilog `xor`
  展开的 `XorClassic` 不相等 ⇒ 按实例覆盖静默落空、延迟回退默认 1。改为经典映射后
  复审复现探针（SDF `XOR2` 延迟 100）关键路径 1 → **100**。
- **M03 ATPG 最优性误报**：预算在子调用里耗尽、且还有未试的兄弟分支时置 `exhausted`
  （旧实现只 `break` 不置位）。复审复现集合（full=63、budget=4）不再把 3 个向量冒充
  最优；穷举仍给出 2 且 `proven=true`。
- **M04 检查点索引把锁目录当任务目录**：`index()`/`len()` 只认「偶数长度全十六进制」目录，
  锁目录（`.lock`、隔离目录）与噪声目录自然排除；持锁期间读索引不再 `InvalidState`。
- **M05 锁在进程崩溃后永久残留**：锁目录写 `owner.json`（pid/主机/获取时间，`create_new`
  抢记录，绝不覆盖别人的）；`break_stale_lock` 用 `ps`（unix）/`tasklist`（Windows）探测
  持有进程，只清**确定已死**的锁（探测不可用、pid 无法判定、跨主机记录一律视为占有）；
  清理走「先改名隔离 → 复核 owner」，回滚不覆盖已存在目录；`Drop` 也只删 owner 仍是自己
  的那把。无新依赖、保持 `forbid(unsafe_code)`；已知局限（pid 复用只朝保守方向、命令
  缺失时不恢复、跨主机不自动清理）写进模块文档。
- **顺带封堵三处公开 API 隐患**：空 task id 的十六进制是空串（`task_dir("")` = 版本目录），
  `save/load/remove/prune` 现在一律拒绝，`remove("")` 不再能一次删掉全部任务；`len()` 与
  `index()` 用同一判据（十六进制且可解 UTF-8），不再对「有几个任务」给出不同答案；
  sparse `View::new` 的 `8 + count*4 + …` 改 checked 运算（32 位目标上 count≈2^30 会溢出）。
- 测试 +10；变异门 216 → **228**（新增 12 条：越界下标、填充位、forward/train 校验、
  XOR 映射、最优性、索引判据、陈旧锁回收、无主锁不误杀、Drop 所有权、空 task id）；
  workspace **721/0**；fmt/clippy/模块预算绿。

### Added（TTX 格式转换落地 + GPU 端到端接线——真机测试抓到双轨跨行真 bug）

- **纯转换层 `trit_texture::convert`**（默认构建，零新依赖）：RGBA ↔ TTX1/TTX2、
  TTX1 ↔ TTX2 升降级（降级仅单级 TEX，mip 链显式拒绝）、**盒式 mip 链构造**
  （2×2 滤波、尺寸向下取到块对齐、不能严格递减即停）。
- **PNG 文件 I/O（`png` feature，默认关）+ `ttx-convert` CLI**：png-to-ttx
  （`--v1`/`--mip`）、ttx-to-png、ttx-upgrade、ttx-downgrade；CI 的 check 门补
  `--features png` 的 test+clippy（feature 代码默认构建碰不到，不加门就是死角）。
  **架构如实记**：原计划独立 trit-convert crate 被**发布图门**拦下——实验层之间
  禁止常规路径依赖（政策带自测）；改为可选 feature 收进格式 crate，默认构建
  依旧零图像解码依赖。CLI 真机冒烟：PNG→TTX(mip,96B)→PNG 往返、mip 链降级正确拒绝。
- **GPU 端到端（trit-gpu `forward`，gpu feature）**：`matmul_packed` 预打包入口
  （naive 内核，绑定与 matmul 同一套）——真机测试把 MOD 权重 `to_dual_rail()`
  缓冲直上 GPU，与标量逐元素对拍（inputs=33 跨字边界 + 容器往返重跑一致性）。
  **该测试抓到真 bug**：`to_dual_rail` 曾用平面 `index/32` 定字，`inputs % 32 != 0`
  时第 2 行起点不在字边界（pack_rows 布局是每行整字）——单输出单元测试测不出，
  真机多行立即失配。已按行×字布局修复，多行常量（第 1 行首字 = 字 2）钉死。
- **trit-net 兼容测试**（dev-dep）：`Model`/`Layer` ↔ `TritModelLayer` 经
  `rows()` 无损往返；断链（上层输出 ≠ 下层输入）两边同语义拒绝。
- 测试 +11（trit-texture 26→31、trit-net 16→18、trit-gpu 真机 +1）；
  变异门 216 → **220**（新增 4 条：双轨行界错位〔真 bug 形态〕、降级放行 mip、
  v2 解码取末级、盒式滤波只取首像素），trit-texture 14/14 全灭；
  workspace **710/0**；发布图/预算/docs 门绿。GGUF → MOD 入向转换未做
  （需读 GGUF 元数据层，体量另计）。

### Changed（MOD 载荷按「兼容/强度/三进制原生」重构 + 溢出加固 + 扩展名规范）

- **MOD 重构**（用户三优先级：兼容、强度、适合三进制本身；双轨 2 bit/权重
  的 B 类税方案废弃）：
  - **权重改基 3 打包**（5 trit/字节 = **1.6 bit/权重**，比 Q2_K ≈2.56 省
    37.5%，距理论下限 1.585 仅 +0.9%）——权重/偏置/纹理索引/校验流全套同一
    套打包，格式内没有第二进制制；GPU 改经 `TritModelLayer::to_dual_rail()`
    一次显式转换（位布局手算常量钉死），不再把双轨当存储格式。
  - **容器校验升级 GF(3) CRC-16**（g = **x¹⁶+x⁷+2** 本原，x 模 g 阶 =
    3¹⁶−1，素因子逐一排除，独立 Python 验算）：≤16 连续 trit 突发错**全检**
    （40 权重全部 16-trit 窗口穷举测试），随机错漏检 ≈ 3⁻¹⁶；CRC-3 尾 1 字节
    → CRC-16 尾 4 字节，TEX/MOD 两类同享。TTX1 的 CRC-3 行为冻结（实际除数
    是 x³+2x+1 的互反 x³+2x²+1，注释如实更正）。
  - **层间衔接进容器校验**（上层输出 = 下层输入，读写同一来源，与 trit-net
    `Model::validate` 同语义）；`rows()` 无损取回 `Vec<Vec<i8>>`。
- **溢出加固**（自查发现，32 位目标路径）：TTX1 `from_ttx` 的 `blocks × 12`
  与 TTX2 `level_blocks` 的字节预算改 checked 乘法，解析游标全部 checked——
  恶意超大声明在 64 位上被长度对账挡住、在 32 位上不再回绕放行；两条超大
  声明回归测试（v1/v2 各一，拒绝且不按声明分配）。
- **`docs/TTX.md` §4 文件扩展名规范**：唯一 `.ttx`（小写）、魔数是唯一事实源、
  禁止 .ttx1/.ttx2/.ttm 变体、MIME `application/x-ttx`；**新后缀准入政策**：
  仅当格式主体数据有三进制原生红利（A 类）才注册新后缀，其余复用现有后缀。
  §2/§6 随重构重写（模型侧 1.6 bit/权重、CRC-16 布局、GPU 转换一次如实记）。
- 测试 +5（trit-texture 21 → 26：基 3 打包常量、双轨转换布局、层间衔接、
  16-trit 突发穷举、超大声明×2）；金样字节重铸（CRC-16 尾 [144,81,14,1]
  独立 Python 长除法验算后冻结）；变异门 215 → **216**（ttx2 锚点随迁：
  双轨/字数/轨重叠 5 条退役，基 3 打包/digit 映射/层间衔接/CRC 常数 4 条
  新增 + 等价变异体「空层照收」退役并注明原因）；workspace **704/0**。
- 同轮仓库面：bfxh 名下 17 仓全部转公开（strata 直接翻；归档仓 uiscan 走
  解除归档→翻公开→重新归档；翻前扫过凭据类文件名，strata 的 baseline.env
  为性能基线数字非密钥）。

### Added（TTX v2：多载荷容器——GPU 纹理 mip 链 + 三值模型双轨权重，先写定位文档）

- **`docs/TTX.md`**（先于实现）：TTX 对业界格式的竞争力定位——纹理侧对比
  PNG/QOI/BC1/BC7/ETC2/ASTC/BasisU（TTX 2.40 bpp < BC1 4.0，3 色调色板天花板、
  无硬件采样器如实记），模型侧对比 safetensors/GGUF Q2_K/BitNet b1.58
  （双轨 2 bit/权重 < Q2_K ≈2.56，比理论下限 1.585 多付的 26% 是 B 类税），
  特点清单 + TTX1/TTX2 字节级规范 + 转换路线。
- **TTX2 容器**（trit-texture::ttx2，拆 `mod.rs` 容器 / `model.rs` 模型域）：
  魔数 `TTX2` + kind（TEX/MOD）/flags（非零显式拒绝，前向兼容不猜）/段长头 +
  kind 段 + GF(3) CRC-3 尾（对 kind 的**规范 trit 流**算，与 TTX1 同哲学）。
- **kind=TEX**：纹理 + mip 链——每级自带宽高与块载荷，宽高不增且至少一维
  严格递减（同级/未对齐/空链都是结构化错误）；4×10 块高的 mip 只能降 2–3 级
  是方块格式没有的诚实约束，写进文档。读写共用 `validate_levels` 单一来源。
- **kind=MOD**：三值模型（`TritModel`/`TritModelLayer`）——权重 {-1,0,+1} 存
  **双轨位平面**（行整字、bit = `1<<(i%32)`），与 trit-gpu matmul 内核的
  storage buffer 布局逐位一致（手算常量钉死），**上传零重排**；偏置基 3 打包
  （5 trit/字节）。pos/neg 同字同位重叠 = 结构化拒绝（PR #116 的教训：非法轨
  不许 panic 也不许静默）。层头 words_per_row 与 ceil(inputs/32) 对账。
- 校验流覆盖**权重 + 零填充尾 + 偏置**：偏置字节打翻必被抓（测试钉住）；
  金样字节测试（CRC 尾字节经独立 Python GF(3) 实现交叉验算）杀死任何序列化
  漂移。v1 文件喂给 v2 读器得到显式 `TtxMagic(['T','T','X','1'])`。
- 测试 +9（trit-texture 12 → 21）；workspace **699/0**；变异门 207 → **215**
  （新增 8 条：mip 同级放行、打包/解轨位序错 31、字数对账用 floor、空层照收、
  写/读侧轨重叠失明、偏置打包换基 2）。ttx2.rs 拆 mod/model 后 532/301 行，
  模块预算零债务保持。

### Changed（CI：计费分钟削峰——macOS 门移至 main，不降覆盖）

- GitHub Actions 月度配额 10 月告警 90%（1801/2000 分钟）。按 runner 计费倍率
  （Linux 1× / Windows 2× / macOS 10×）抽样 40 次近期运行：**macOS 一个 job 占
  计费分钟 74%**（UBUNTU=46 / WINDOWS=102 / MACOS=426），另有冷缓存单次 153 分钟离群。
- `check` 矩阵改为按事件分流：**PR 门跑 ubuntu+windows，macOS（aarch64 信号）在
  每次合并后的 main push 上全量跑**——每个合入 main 的提交仍被三平台验证，覆盖不减，
  单次 PR 计费预期从 ~11-14 分钟降到 ~4-6 分钟。
- `mutation.yml` 补并发取消组：同一 PR 的新 push 立即取消被顶掉的变异门运行
  （此前无 concurrency 组，多 push 的 PR 每次都全额跑完）；定时/手动运行用唯一
  run_id 分组不受影响。其余 9 个 Linux 门（module-budget/stress/publish-graph/
  docs/action/msrv/package/wasm/release）与 PR 变异门全部保持原样。

### Added（trit-codec：量化/稀疏/交织/校验四个小编解码组件，PR #116 修后合入）

- `quantize`：f32 ↔ trit 三值量化/反量化（TWN 风格，`beta=0.7` 默认，scale = max(|w|)），
  附 L2 量化误差读数；**有损是设计目的**（crate 文档的无损不变式已随之修订）。
- `sparse`：三值 COO 稀疏容器——只存非 Unknown 的 `(index, value)`，解码校验
  下标严格递增/不越界（结构化错误）。
- `interleave`：块交织/解交织（行写列读），把 burst error 打散配合 hamming 纠错；
  `block=1` 或 `≥ len` 恒等，尾巴 ragged 可逆。
- `checksum`：GF(3) CRC-3（`x³+2x+1`），只检错不纠错；文档声明的**本原性（x 模 g 阶 = 26）
  已钉成测试**（多项式乘法/约减逐位验证，26 步循环）。
- CLI 新增 quantize / dequantize / sparse / interleave / checksum 子命令。
- 测试 +14（codec 52 → 66）；变异门 202 → **207**（新增 5 条：
  量化 scale 折向、阈值边界、稀疏重复下标、交织行列、verify 截断放行）。
- **同 PR 的 `layout` 模块被设计否决剔除**（另设第二套双导轨类型 + panic 策略），
  记录见 `docs/DESIGN.md`「不批的设计提案」。外部贡献（bamboo-echo），ZCode 复审合入。

### Added（三态结构体收尾 + 自有纹理容器格式 TTX）

- **`TriStateDriver`**（trit-core）：三态驱动器——`enable` 时把 `drive` 推上总线、
  未使能呈高阻。这是 TriState 故事缺的最后一块拼图（值/冲突解析/总线有了，
  **使用方**没有）。
- **`resolve_drivers`**（trit-core）：多驱动总线解析——`drivers[lane]` 为挂在该车道上的
  全部驱动器，一次**收集全部冲突车道**（每条列出完整肇事方清单），与
  `TriStateBus::resolve` 的「两个既定总线、首错即断」互补（诊断/复位场景）。
- **自有格式 TTX**（trit-texture::ttx，TritText eXchange）：TT3 块纹理容器——
  魔数 `TTX1` + 尺寸/块数头 + 12 字节块载荷 + **GF(3) CRC-3 校验尾**（对全部索引
  trit 按三进制多项式 `x³+2x+1` 计算，单符号错全检——二进制容器用比特 CRC，
  TTX 按内容自己的基数算校验，这是 A 类设计选择）。加载逐段验证：魔数/尺寸
  对齐/块数/载荷长度/校验和，任何不一致都是结构化错误。
- 测试 +8（trit-core 84、trit-texture 12）；workspace **690/0**；fmt/clippy/
  模块预算/发布图绿。trit-core 新 API：`TriStateDriver`、`resolve_drivers`、`LaneConflict`。

### Changed（trit-gpu：矩阵乘加寄存器阻塞——三值再 1.6×，f32 无收益，最优对最优 21.1×）

- tiled 之上新增**寄存器阻塞入口** `main_tiled2`（两侧同构）：workgroup 8×8、每线程
  2×2 四个累加器——共享内存的 A/B 行段每次读取喂 4 个输出，算术强度再翻倍。
- **真机读数（RTX 4060 Ti，512×4096×512）**：三值 tiled 0.208 → **0.129 ps/MAC**（再 1.6×，
  popcount 内循环的指令级并行吃到了）；f32 tiled 2.641 → 2.712（**无收益**，FMA 已饱和、
  occupancy 下降抵消——如实记负结果）。**最优对最优：14.5× → 21.1×**。
- 修一个真 bug：`row_base` 曾用 `global_invocation_id × 16`（线程号！）——相邻 workgroup
  互相覆盖输出（首差 out[0]/out[1]，真机 `reg_matches=false` 暴露）；改用 `workgroup_id`。
- 正确性：三侧（naive/tiled/reg）各自与 CPU 镜像 `matmul_words` 逐元素一致（真机断言）。
  reg 内核同样在 `gpu` feature 后，默认构建变异门测不到——真机对拍钉住（如实记）。

### Changed（trit-gpu：矩阵乘内核升级到共享内存分块，「最优对最优」同尺）

- naive 之外新增 **tiled 内核**（同 bind group、新入口点 `main_tiled`，2D dispatch）：
  三值侧 16×16 输出 tile、每段协作装载 8-word（256 trit）A 行段 / B 列段进
  workgroup storage——A 段被 16 个列线程复用、B 段被 16 个行线程复用；
  f32 侧经典 16×16 SM tiling。
- **真机读数（RTX 4060 Ti，512×4096×512）**：三值 naive 1.60 → tiled **0.183 ps/MAC**（8.8×）；
  f32 naive 25.89 → tiled **2.641 ps/MAC**（9.8×）。**最优对最优：14.5×**
  （naive 对 naive 是 16.2×）——分块把两边流量各砍一个量级后，比值从 16 收窄到 14.5：
  f32 的 FMA 算力在带宽瓶颈缓解后占比上升，与「三值的红利是流量密度」自洽。
- 正确性：tiled 与 naive 各自与 CPU 位并行镜像 `matmul_words` 逐元素一致（真机断言）。
  开发中修掉一个真 bug：三值 tile 的装载曾写 16 宽、累加读 8 宽——相邻 chunk 的字
  被混入（f32 的 TILE=线程数恰好无此问题；构造测试 + 随机纹理双重对拍暴露）。
  tiled 内核在 `gpu` feature 后，默认构建变异门测不到——正确性由真机对拍钉住（如实记）。

### Added（三进制 GPU 内核研究：三值矩阵乘 + TT3 纹理解码，真机实测）

trit-gpu 新增两个三进制 GPU 内核（`gpu` feature 后），全部与 CPU 镜像真机对拍：

- **三值矩阵乘内核**（`matmul.wgsl` + `matmul_f32.wgsl` + `matmul.rs`）：A 行主序、
  B 转置行主序的双导轨布局，`C[m,n]` = 四组 POPC 点积（复用 dot 内核公式）。
  **真机读数（RTX 4060 Ti / Vulkan，512×4096×512，naive 一线程一输出）**：
  三值 **1.66 ps/MAC** vs 同结构 f32 基线 **25.89 ps/MAC** —— **同设备 15.6×**。
  机理：naive 内核受显存带宽支配，每 MAC 三值搬 2 bit、f32 搬 32 bit，
  16× 流量差兑现成 15.6×（A 类：数据表示的红利）。GPU 结果与 CPU 位并行
  镜像逐元素一致。
- **TT3 块纹理解码内核**（`texture.wgsl` + `texture.rs`）：4×10 块、基 3 取位
  （`byte/3^i % 3`，不是位段）、块网格行主序映射 `(x/4, y/10)`；与 trit-texture
  的 CPU 解码在 256×60 合成纹理上**逐字节一致**（真机验证）。修掉两个真 bug：
  基 3 打包曾被当 3-bit 位段解；块映射曾按平铺扫描序（只有 block 0 的构造
  测试测不出——随机纹理首差 texel 4 暴露）。
- **CPU 镜像进默认构建**（CI 可测）：`pack_columns`（B 转置列打包）、`pack_rows`
  （A 行打包）、`matmul_words`（复用 `dot_words`）；非整字边界（k=100）+ 非方阵
  与标量参考对拍。
- **发布图门修正**：dev-dependencies 不进发布链——`cargo package` 打包时剥离
  path dev-deps（实证：trit-gpu dev-dep 指向 trit-texture，package rc=0）。
  门跳过 dev 边并新增反证例（自测 5 → 6 条全绿）。
- 测试 +2（CPU 镜像对拍、GPU matmul 对拍含域检查）+ GPU 纹理对拍 4 条。
  变异门 200 → **202**（新增 2 条：列打包导轨互换、matmul 行基址），trit-gpu
  **5/5** 实跑全抓。workspace **649/0**；fmt/clippy（默认 + gpu feature）/
  模块预算/发布图绿。真机 11 条 GPU 测试全过。

### Changed（trit-texture 提速/省显存/清税：4×10 零浪费块 + 栈数组 + into 解码）

- **块 4×8 → 4×10（40 纹素）：清掉打包粒度税**。40 恰被 5 整除，trit 载荷 8 字节
  **零槽位浪费**（旧 4×8 的 7 字节容 35 槽只用 32，≈8.6% 税）。等调色板码率差
  **8.3% → 14.3%**（12 vs 14 字节/块；TT3 **2.40 bpp** vs 基线 2.80 bpp），
  合成纹理实测 PSNR 差仍为 **0.000 dB**（22.58 dB 持平）——`cargo run -p trit-texture` 可复算。
  显存账（crate 文档）：4096×4096 RGBA 原图 64 MiB ⇒ TT3 约 5 MiB（12.7×），基线约 5.9 MiB。
- **编码提速 27%**：`encode_rgba`/`encode_rgba_baseline` 逐块的 `Vec<[u8;4]>` 堆分配
  （每块 128 B、4096 块/512×260 图）改**栈数组**。基准（新增 `benches/texture.rs`，
  `cargo bench -p trit-texture`）：encode 628 → **491 µs**（**808 → 1025 MB/s**），
  512×260 合成纹理。
- **免分配解码**：新增 `decode_rgba_into(&texture, &mut out)`——热路径复用调用方缓冲，
  长度不符显式报错不 panic；`decode_rgba` 改为它的分配包装。基准如实记：0.5 MiB 纹理上
  into 仅快 ~1%（371 → 366 µs，分配成本在此规模不显著），价值在复用热路径与大图。
- 测试 8 条（新增 into == 分配逐字节一致 + alpha 通道显式钉 255 + 短缓冲拒绝）。
  变异门 199 → **200**（新增 into alpha 锚点，trit-texture **5/5** 实跑全抓；
  首轮存活——两条路径共用实现导致 alpha 突变对拍不出，补通道断言后判红）。
  workspace **648/0**；fmt/clippy/模块预算/发布图绿。

### Added（三进制块纹理压缩实验层 trit-texture）

- 新 crate `trit-texture`（`publish = false`）：格式 **TT3**——4×8 = 32 纹素块，
  RGB565 端点对（4 字节）+ **每纹素 1 trit** 的 3 级调色板 `{e0, mid, e1}`，
  5 trit/字节打包 7 字节 ⇒ **11 字节/块 = 2.75 bpp**。附 `trit-texture` 二进制
  在合成纹理上打同机对比表（`cargo run -p trit-texture` 可复算）。
- **二进制基线同尺对比**（同块结构、同端点、同 3 级调色板、同最近色搜索，
  唯一变量是索引的进制——2 bit/纹素）：基线 12 字节/块 = 3.0 bpp。
  合成纹理实测：**TT3 2.75 bpp vs 基线 3.00 bpp，PSNR 相同（24.63 dB，差 0.000 dB）**
  ——等调色板下 trit 索引省 1 字节/块（码率 -8.3%）而画质不变，这是可复算的
  A 类（原生红利）结论。
- **边界如实记账**（docs/TERNARY-BOUNDARIES.md 分类，写入 crate 文档）：
  A = 3 级索引 1 trit 装得下、2 bit 装不满；B = 7 字节容 35 槽只用 32（≈8.6%
  打包粒度税）+ RGB565 端点量化税；C = 端点对抄 BC1 生态格式；D = 最近色搜索
  与进制无关。
- 测试 7 条：243 种 5-trit 组合逐位往返、端点色零误差往返（可表示色用 crate 自己的
  pack→unpack 构造，色对须全通道单调——端点是逐通道 min/max，与 BC1 一致）、
  mid 槽位精确落位、并列色取小下标（确定性）、块字节 11/12 与码率代数、
  形状/尺寸/超限/块数错误路径、PSNR 排序。变异门 195 → **199**（新增 4 条，
  trit-texture **4/4** 实跑全抓）。workspace **647/0**；fmt/clippy/模块预算/发布图绿。

### Fixed（复审 P0 批次 3：trit-schedule 三件套，H04/H05/H06）

- **H04 调度延期传播 O(n²)**：不动点传播（每轮全量扫描所有任务，反拓扑链每轮只推进
  一层）改为**工作表传播 O(V+E)**——`propagate_unknown_deferrals` 抽成 `lib.rs` 的
  `pub(crate)` helper，`schedule`/`resumable`/`resumable_threaded`/runtime 四处拷贝
  全部收编。传播闭包与旧实现一致（`BlockedBy` 原因取标记时按声明序首个已延期前驱）。
  10 万项反向链（旧实现 10^10 次内层访问）现在秒过。
- **H05 runtime 资源累计溢出 panic**：`capacity = None` 不做单任务预检，两个
  `cpu = u32::MAX` 需求并发累计曾 `checked_add(...).expect(...)` panic——毒化锁后
  其余 worker 无法收尾、调用方挂死。改为**按任务失败处理**（`failed` + `stop` +
  `cancel_pending` + notify），与任务失败路径同一收尾。
- **H06 可恢复多线程执行器不接 step panic**：`task.step` 的 panic 曾直接穿透
  worker（running/资源不归还、不 notify）→ 其余 worker 与调用方永久等待。现在
  `catch_unwind` 包住并走 `Progress::Failed` 同一收尾路径。
- 测试 +3：10 万项反向链（原因逐点断言 + src 正常排定）、无容量双 MAX 资源溢出
  （确定性构造：先占满者持锁睡 100ms）、step panic 不挂死（boom 失败 + ok 完成）。
- 变异门 192 → **195**（新增 3 条，全部选择**不产生挂起**的变异——挂起变异会把
  变异门本身挂死；另 2 条旧锚点随重构迁移：`不传播延迟` → helper 反向边、
  `资源占用不累计` → `new_used` 赋值）。trit-schedule **34/34** 实跑全抓；
  workspace **640/0**；fmt/clippy/模块预算绿。

### Fixed（复审 P0 批次 2：AIGER 头部预算，H07 panic 封堵）

- **H07**（`aiger.rs`）：头部 `O` 计数此前直接 `Vec::with_capacity(outputs)`——一行
  `aig 0 0 0 18446744073709551615 0` 就触发 capacity overflow panic；`inputs + ands`
  的 `usize` 相加也会溢出 panic。现在：新增 `MAX_AIGER_BYTES = 1 MiB` 字节预算（解析前）；
  `I+O+A` 与 `I+A` 全部 `checked_add`；声明数超过文本行数提前拒绝（每条声明至少占一行，
  超行数必然解析不出来）；`with_capacity` 移除。`AigerError` 新增 `Limit` 变体。
- 测试 +1（四类恶意头部/超大文本全走 `Limit`）；变异门 190 → **192**（新增 2 条，
  trit-circuit **92/92** 实跑全抓）。workspace **637/0**；fmt/clippy/模块预算绿。

### Fixed（复审 P0 批次 1：解析递归护栏，H01–H03 栈溢出封堵）

全面复审（`_handoff/trit-v0.12.0-全面代码复审.md`）的三个**可远程触发的栈溢出**（隔离探针
实测 abort 134）：解析器是递归下降，文本字节上限拦不住深层嵌套——三处分别加护栏，
超限返回 `Limit` 类错误而非进程 abort：

- **H01 Verilog assign 右值**（`verilog/expr.rs`）：拼接 `{a,{a,{…}}}` 此前不计深度
  （只有括号/一元计）→ 纳入 `MAX_RHS_DEPTH`（256）；二元平链构造成左深 AST 后
  `bit_expr`/`synth_v` 递归遍历栈溢出 → 新增 `MAX_RHS_OPS = 256`（每消耗一个运算符计数，
  超 `+1` 即报错）。2 万层拼接、3 万项平链现在都返回 `VerilogErrorKind::Limit`。
- **H02 SDF**（`sdf.rs`）：`parse_node` 对括号嵌套无上限、`collect_sdf` 不拒绝超大文本 →
  新增 `MAX_SDF_DEPTH = 256` 深度护栏与 `MAX_SDF_BYTES = 1 MiB` 字节预算；
  `SdfError` 新增 `Limit` 变体。
- **H03 Verilog 参数表达式**（`verilog/params.rs`）：`ExprParser::factor` 对括号/一元
  递归不设防 → `MAX_PARAM_DEPTH = 256`（`enter_then` 闭包保证两条路径都还原深度）。
- 测试 +5（拼接深度、链上限 +1、预算内链可综合、SDF 深度/字节、参数深括号——其中
  SDF 250 层与预算内链同时验证**护栏不误伤**）。变异门 185 → **190**（新增 5 条，
  trit-circuit **90/90** 实跑全抓）。workspace **636/0**；fmt/clippy/模块预算绿。
- 教训一条：长链测试最初写 3 万项，「阈值 ×40」的变异仍会报 Limit 而存活——改成
  「上限 +1」项后阈值任何放大立即暴露，且不再依赖栈溢出 abort 才判红。

### Fixed（复审修复：平衡三进制 codec 与 trit-float 的溢出/语义缺陷）

外部复审（无 Rust 工具链、按 std 契约推断）+ 本地逐条实测确认后修复；实验层
（`publish = false`）按其建议优先级 H1 → M1 → M2 → M3 落地：

- **`balanced::range(n)` 溢出 panic（H1）**：`3i128.pow(n)` 在 `n ≥ 81` 越界 panic；
  改 `checked_pow`，越界**饱和到 `i128::MAX`**（`range(80) ≈ 7.4e37` 仍精确）。
- **`balanced::decode` 无长度上限（M3）**：超长全零串会按位循环百万次。现在先剥
  前导 `0`（`"00+0"` 与 `"+0"` 同值，行为不变、写入文档），剥后超 41 位直接
  `Overflow`——41 位已覆盖整个 i64，42 位数值必然越界。
- **`TritFloat` 极值 panic（M1，实测比复审多两处）**：`digit_count` 对 `i128::MIN`
  取 `abs()` panic → 改 `unsigned_abs()`；`drop_digit` 的 `(value - remainder)` 对
  `±i128` 极值下溢 → 改 `div_euclid`（数学等价）；指数 `+=` / 相加 / 相减全部
  `saturating`；`Neg` 改 `saturating_neg`。
- **`TritFloat` 加法静默改值（复审 H10，比 panic 更重）**：`x + 0` 对大指数 `x` 曾被
  `saturating_mul` 改写约 72%。对齐溢出时较小项低于任何精度的半个 ulp，**丢弃**
  而不是饱和——`x + 0 == x` 恢复成立。
- **`TritFloat` 的 `Eq` 把 `precision` 算进去且无 `Ord`（M2）**：改为**数值**相等/全序
  （规格化后 `(mantissa, exponent)` 是数值规范形，逐字段比较即数值比较）；
  `from_f64(1.0, 10) == from_f64(1.0, 20)` 成立，补 `PartialOrd + Ord`（对齐溢出按
  符号定序）。
- 测试：codec +2（range 80/81/饱和、剥零/41 位边界/i64::MAX 往返）、float +3
  （`x+0` 恒等、极值不 panic、数值相等与全序含对齐溢出分支）。变异门 178 → **185**
  （1 条随 `saturating` 迁移，新增 7 条；codec 7/7、float 8/8 实跑全抓——其中
  「对齐溢出判成更小」首轮存活，补齐 shift>80 与 `3^40×3^41` 两类断言后判红）。

### Changed（拆最后一个上帝模块：verilog/parse.rs，预算台账清零）

- `verilog/parse.rs` **861 → 471 行**，按职责拆出三个子模块，代码原样搬移（语义零改动）：
  - `build.rs`（119）：`Builder`——assign 右值到门的降级（临时信号、门数预算、表达式综合）；
  - `decl.rs`（195）：端口/线网声明解析（位宽范围、名字列表、`declare_ports`/`mark_used`）；
  - `instance.rs`（108）：模块实例语句（命名/位置连接）。
  `parse.rs` 只留顶层编排（模块扫描、header、语句分发）。
- **模块预算台账清零**：`module_budget_baseline.json` 的 `over_budget` 从 1 件
  （parse.rs 861）变为 **0 件**——全仓 157 个 `.rs` 文件无一超 800 行预算，
  之后任何新上帝对象直接红，不再有登记缓冲。
- 变异门锚点随迁 3 条（`向量声明记成 1 位`/`向量端口只展开 bit 0` → `decl.rs`，
  `assign 的 ^` → `build.rs`），总数不变（178）；`升序 LHS`/`多输入 NAND/NOR` 两条留在
  `parse.rs` 原锚点。顺带把两条双斜杠路径归一化。

### Changed（分支无关化收尾：stride/bmask 编码 + 保守区间 min/max）

- `Simulator` 热循环去掉最后两个结构性分支（`if kind == Const` / `else if arity == 2`）：
  门类型/元数编码进 `CompiledGate.stride`（常量 0、一元 1、二元 3）与 `bmask`
  （二元 3、其余 0），热循环只剩同一条 `lut[a*stride + (b & bmask)]`。ATPG 同机读数
  98.1–102.8 µs（上一组 99.3–106.4 µs 区间内，无回归）。常量槽位只填可寻址的 `lut[0]`、
  不做防御性 `fill`——错编址会立刻读到未填的 `False`，测试抓得住。
- **分支预测失败机制读数**（`benches/core.rs` 新增 branch probe，2×2 表）：
  `match` 求值在随机输入 **7.1–7.3 ns/op** vs 固定输入 **1.6–1.9 ns**（≈4×——分支预测器
  学不会的分支）；查表两种输入持平（0.66–1.05 ns），随机输入下 match/LUT 差 **9–11×**。
  这张表把「图里说的分支预测税」变成了可复算的同机数字。
- `trit-net` 保守区间分析去数据分支：每权重 `if weight >= 0` 改为端点项 `min`/`max`
  各取一次（`w<0` 时区间端点翻转由 min/max 吸收，任意权重都成立）；逐层符号压缩从
  neg/zero/pos 三连分支化成 `sign(x) = (x>0) - (x<0)`（原 `zero_possible` 对 `sign`
  是冗余条件——`high >= low` 恒成立）。同机读数：`analyze 128×128×3`
  **131.96 → 39.9–40.1 µs（≈3.3×）**；`forward` 13.8 → 14.2–14.3 µs（噪声边缘，如实记）。
- `trit-net` 接入首个基准 `benches/net.rs`（前向 + 区间分析的同机读数）。
- 测试：逐点对拍补 Const 门（stride=0 路径）；`trit-net` 新增 2 条（负权重区间必须弃权、
  40 组随机「保守区间不得与精确枚举矛盾」对拍）。变异门 174 → **178**
  （3 条锚点随重构迁移到 stride/bmask 与 min/max 形态，另新增 4 条，逐条实跑判红）。

### Changed（底层：去分支查表 + 硬件 POPCNT 派发）

- `Simulator` 的门求值从「按门类型 9 路 `match`」改成**每门预计算真值表**：
  `CompiledGate` 带上 `lut: [Ternary; 9]`（一元 3 项、二元 9 项），热循环里只剩
  一次下标运算 + 一次查表。ATPG 主路径同机实测 **115.1 / 125.7 / 113.8 µs →
  99.3 / 99.8 / 106.4 µs**（多次取中位，约 13%），`analyze` 在噪声内（~535–558 µs）。
- `Ternary` 加 `#[repr(u8)]` 与 `index()` / `from_index()`，`False = 0`、`Unknown = 1`、
  `True = 2`，LUT 下标 `a*3 + b` 直接来自序号，零转换成本。
- `trit-dot` 的三值/二值点积加**运行时派发**：`std::arch::is_x86_feature_detected!("popcnt")`
  命中时走 `#[target_feature(enable = "popcnt")]` 的 4 路展开内核，否则回退便携单累加器。
  默认构建里 `objdump` 原本**一条 `popcnt` 都没有**（`count_ones` 被展开成约 12 条软件位运算），
  派发后 37 条。同机同构建（Arrow Lake Ultra 7 270K Plus）每 trit 实测：
  1 Mi 派发 **0.0088–0.0092 ns** vs 便携 **0.0128–0.0137 ns**（1.35–1.45×）；
  16 Mi 派发 **0.0103–0.0106 ns** vs 便携 **0.0128–0.0129 ns**（1.22×，已开始吃带宽）。
  纯 4 路展开而不开 `popcnt` 反而慢 12%（软件 popcount 延迟长、展开只增寄存器压力）——
  这条负结果保留在 `dot_words_unrolled` 的 A/B 读数里。
- 二值基线同待遇派发（否则比的不是编码而是谁碰巧拿到指令）：1 Mi **0.0038** vs 便携
  **0.0057–0.0058 ns/元素**；三值/二值比值仍约 2.3×，与「双导轨 2 bit vs 1 bit」相符。
  `f32` 标量 4 累加器 0.14–0.16 ns/元素，三值位并行约 **16–18×** 于它（1 Mi）。
- `trit-dot` 的 `#![forbid(unsafe_code)]` 收窄为 `#![deny(unsafe_code)]`，唯一放开处是
  `popcnt` 模块（两个 `#[target_feature]` 内核），其余代码仍禁止 unsafe。
- 测试：`dot` 新增 3 条（派发 vs 便携逐值一致、各种尾巴长度、4 个 lane 独立贡献），
  `trit-core` 新增 1 条（序号往返 + 9 槽不重叠）。变异门 168 → **174**。

### Changed（精确传播：索引化内循环 + 有上限的并行）

- `propagate_exact` 的枚举不再对每个完成调用 `propagate`（那会为**每个信号**建
  `BTreeMap<String, _>`）；改成复用 `Simulator` 的索引化求值，只分配一份向量。
  同机同电路实测：k=8 **74×**、k=10 **209×**、k=12 **334×**（14.36 ms → 194 µs / 57.8 ms →
  277 µs / 239 ms → 716 µs），`k=8` 的永久基线读数见 `benches/core.rs`。
- 新增 `propagate_exact_with_jobs(..., jobs)`：完成之间独立，按块分给 `jobs` 个线程，
  再按「值不同记 `X`」合并；结果与并行度无关（`sim_tests` 在真分块的 k=12 上对拍串行）。
- **并行度按工作量收敛**：每线程至少 1024 个完成（`MIN_COMPLETIONS_PER_JOB`），
  `jobs = 0` 表示自动。实测 k ≤ 10 串行更快，k=12 四线程 1.6×，k=14 2.2×，k=16 5.4×；
  不设上限时 `available_parallelism` 会在亚毫秒任务上炸出几十个线程，反而更慢（k=12 auto 0.92 ms
  vs 四线程 0.46 ms）。`ExactPropagation` 新增 `jobs` 字段报告**实际**并行度。
- CLI：`trit circuit FILE --assign ... --exact [--jobs N]`，表格输出枚举完成数与实际并行度，
  JSON 增加 `exact` 对象（`exact` / `completions` / `budget` / `jobs` / `unknown_inputs`）。
- 测试：新增 `sim_tests`（串并行等价、**真分块**断言 `jobs == 4`、完成数/预算上报、超预算回退）
  + 3 条 CLI 测试；变异门 139 → **141**（新增 3 条并逐条实跑判红，删 1 条被重写覆盖的旧锚点）。

### Changed（三值拓扑：两趟 BFS + 三值验证证书）

- `TernaryTopology::reachability` 从「逐边松弛到不动点」改为**两趟 BFS**：先沿 `True` 边求
  `True` 集，再从 `True` 集出发沿非 `False` 边求 `Unknown` 集。结果与旧最小不动点逐点一致
  （200 个随机图上与参考实现逐点对拍），但**不再依赖边的插入顺序**。
- 实测（研究探针，未入库）：稀疏随机图 1.7×；长链且边按拓扑序 0.3×（旧实现一轮扫完）；
  同一条链边逆序时旧实现 12,500 轮 / 20.8 ms，新实现 0.10 ms（**199×**）；稠密图 1.1×。
- 邻接表随 `add_edge` 持久维护：第一版每次调用重建邻接表，实测反而慢 3×，已改。

### Added（三值自己的验证结论）

- `TernaryTopology::explain(origin, target) -> ReachEvidence`：三值结论
  `Verdict::{Proved, Undetermined, Refuted}` + `value` + `path` + `unknown_edges`。
  `Proved` 给纯 `True` 路径；`Undetermined` 给一条路径与路径上需要补全的 `Unknown` 边；
  `Refuted` 表示任何补全都不可达。结论是**通过 / 未定 / 否定**，不是二值的「可能」。
- 新增 `trit topology FILE [--origin N] [--to M] [-f json]`：JSON 输入
  （`nodes` / `origin` / `edges`，边值 `0`/`1`/`X`）；不给 `--to` 输出整张传播表，
  给了则输出单点判定与证书。`TernaryTopology` 此前没有任何消费方，现在有了对外入口。
- 测试：9 条库测试（200 组随机图与旧不动点对拍、100 组随机图 explain 与 reachability 一致）
  + 4 条 CLI 集成测试。
- 变异门 136 → **139**：删 1 条已失效的（拆模块后锚点落进测试代码），新增 4 条并逐条实跑判红。
- 变异门 `preflight` 增加规则：锚点落在 `#[cfg(test)] mod ...` 之后直接报错——
  改测试代码不改变产品行为，不该算覆盖。

### Changed（清模块预算债务：5 → 1）

- `verilog/tests.rs` 1094 → **576** + `verilog/hierarchy_tests.rs` 528（层级/参数化测试独立成文件）；
- `trit-cli/tests/cli.rs` 1100 → **459** + `tests/cli_io.rs` 674（每文件自带 `trit_bin`/`run` 助手）；
- `trit-core/src/bits.rs` 801 → **534** + `src/bits/tests.rs` 264；
- `trit-circuit/src/map.rs` 842 → **480** + `src/map/tests.rs` 359；
- 台账从 5 件缩到 **1 件**（`verilog/parse.rs` 861，生产代码，需按职责拆，未做）。
- 测试条数不变（verilog 58、CLI 42+36、core 80、circuit 182）；fmt/clippy 全绿。

### Added（底层补齐：`Ternary` 运算符 + `View::copy_into`）

- `trit-core`：`Ternary` 现在实现 `Default`（`False`）、`From<bool>`、`Not`、
  `BitAnd` / `BitOr`（**Kleene**）、`BitXor`（**经典异或**，任一侧 `X` 则 `X`）。
  Ł3 / B3 的差异仍走 [`Algebra`]，运算符只给三套语义一致的默认值；测试逐条断言。
  这让值层能直接写 `!a | (b & c)`，不必为每个门手写 match。
- `trit-codec`：`View::copy_into(&mut [Ternary])` 顺序批量拷贝——Binary / Packed 走专用循环，
  Sparse 先填 `X` 再回填非零位；`decode` 改用它（不再逐元素 `get`）。
  稀疏 1% 的「整条解码 + 随机取」从 **417 µs → 22.8 µs（18×）**；
  零拷贝视图相对它的优势相应从 242× 收窄到 **11.7×**——视图仍是随机访问最优，物化现在是廉价选项。
- 变异门 166 → **168**，两条新变异按**断言**判红（复核过不是编译错误导致的假红）。

### Added（零拷贝解码 `plan::View`）

- `plan::View::new(encoding, bytes, len)`：只校验、**不分配、不拷贝**；`get(i)` 按需从字节算。
  - `Binary` / `Packed`：O(1) 位/三进制运算；`Sparse`：对升序下标二分，O(log nnz)；
  - `decode` 改为 `View::new(...).iter().collect()`，两条路径共用同一套逻辑。
- 实测（65536 trit，随机取 200 个元素）：

  | 分布 | 整条解码 + 取 | 视图取 | 加速 |
  |---|---|---|---|
  | binary | 57.7 µs | 195 ns | **296×** |
  | packed（1/3 X） | 188 µs | 2.17 µs | 87× |
  | sparse 1% | 417 µs | 1.73 µs | 242× |
  | sparse 4% | 639 µs | 2.13 µs | 300× |
  | sparse 10% | 173 µs | 2.13 µs | 81× |

- **不适用于全量扫描**：视图逐元素 `get` 带边界/分支，整条 `decode` 顺序收集更划算（实测 0.95–1.09×）。
  零拷贝的赢面是「只取少数元素」。
- 测试：视图与 owned 解码逐元素一致、越界返回 `None`、坏缓冲（短/非法字节/长度不符）拒绝。

### Added（按分布选编码：把模拟税按实际情况降下来）

- 新模块 `trit-codec::plan`：给出**字节数最小**的编码，而不是一律 2 bit/trit（双导轨）。
  - `Binary`：整条向量无 `X` → **1 bit/trit**（省 50%）；
  - `Sparse`：非零占比低 → 每个非零 33 bit（u32 下标 + 符号位）；
  - `Packed`：其余 → 1.6 bit/trit（5 trits/byte，利用率 94.9%）。
- 稀疏的赢面是**算术结果**：`33·p < 1.6` ⇒ 非零占比 `< 4.85%` 才选索引；测试按这个阈值双向验证。
- `trit-codec plan` 实测（4096 trit / 双导轨 1024 B）：

  | 分布 | 选中编码 | 字节 | bit/trit | 相对双导轨 |
  |---|---|---|---|---|
  | 纯二值 | binary | 512 | 1.00 | **−50%** |
  | 1/3 是 X | packed | 820 | 1.60 | −20% |
  | 1% 非零 | sparse | 178 | 0.35 | **−83%** |
  | 4% 非零 | sparse | 685 | 1.34 | −33% |
  | 10% 非零 | packed | 820 | 1.60 | −20% |

- 测试 5 条（4 种分布往返、稀疏阈值双向、空向量）；编码/解码可往返。
- 边界：稀疏下标是 u32（大向量可换 varint）；解码是逐元素拷贝，未做原地/借用视图；
  这里只降**存储/带宽**税，不降 CPU 解包税。

### Changed（三值点积优化：CPU 1.65×，GPU 已到带宽上限）

- **CPU**：`pp+nn` 与 `pn+np` 各合成一次 POPC（`(a⁺&b⁺)|(a⁻&b⁻)`、`(a⁺&b⁻)|(a⁻&b⁺)`），
  四组 POPC → 两组。16M 实测 **21.7 → 13.1 ps/trit（1.65×）**；`dot_naive` / `dot_words_naive`
  保留作 A/B 对照。
- **GPU**：同场三内核对比（预热 20 轮 + 5 批中位数）：

  | 变体 | 1M | 16M | 64M |
  |---|---|---|---|
  | A 四组 POPC + 每字 atomic（**默认**） | 21.2 ps | 1.88 ps | 1.069 ps |
  | B 两组 POPC + 每字 atomic | 23.6（−10%） | 1.89（−1%） | 1.070（0%） |
  | C 两组 POPC + workgroup 归约 | 23.4（−10%） | 2.16（−13%） | 1.040（+3%） |

- **结论**：GPU 内核**带宽受限**，合并 POPC 与 workgroup 归约都不带来收益（±10% 内，部分配置更慢）；
  CPU 在同样规模**计算受限**，同一合并直接 1.65×。**同一改动两端结论相反**，必须分设备量。
- **测量方法修正**：GPU 时钟爬坡会让「第一个被测内核」系统性偏慢（同一变体先测 47.6、后测 21.2 ps），
  现在所有内核先预热 20 轮再计时。
- 下一步的唯一有效方向是**减少字节**（1.6 bit/trit 的 5-trit 打包），而不是减少指令；未实现、未测。

### Changed（`trit-gpu`：1 号/2 号编号 + 设备上限 + 四档规模读数）

- `trit-gpu bench` 按约定输出四组：**1 号 = 三值、2 号 = 二进制**，设备分 GPU / CPU，
  并给同设备加速比（1 号 / 2 号）。
- 设备改为按 adapter 的**实际上限**申请：默认 `max_storage_buffer_binding_size = 128MB`，
  64M trit 的 f32 缓冲（256MB）会在 `create_bind_group` 直接 panic。
- 实测（RTX 4060 Ti / Vulkan，5 批中位数）：

  | 规模 | GPU 1 号 | GPU 2 号 | GPU 加速 | CPU 1 号 | CPU 2 号 | CPU 加速 |
  |---|---|---|---|---|---|---|
  | 1M | 33.5 ps/trit | 63.0 ps/元素 | 1.9× | 48.3 | 195.0 | 4.0× |
  | 16M | 5.06 | 36.8 | 7.3× | 51.9 | 528.9 | 10.2× |
  | 32M | 1.76 | 34.4 | 19.5× | 53.4 | 452.4 | 8.5× |
  | 64M | 1.24 | 33.9 | 27.4× | 55.8 | 499.8 | 9.0× |

  （CPU 2 号单位 ps/元素，其余同。）
- **读法**：16M 起三值工作集（0.5 B/trit）开始装进 32MB L2，而 f32（8 B/元素）装不进，
  所以 GPU 比值从 7× 涨到 27×，**超过 16× 的字节比**——这是缓存层级效应，不是指令数变少；
  1M 时两者都在片上、延迟主导，只有 1.9×。

### Added（对比基线规则 + 高压测试门）

- `docs/TERNARY-BOUNDARIES.md` 新增两条硬规则：
  - **§6 任何对比都必须同时给二进制基线**：性能要同机 `f32`/`f64`（或 1-bit 二值）读数，
    精度要同比特预算的二进制上界；**没有基线不算结论**，且必须写明省的是**带宽/存储**还是**指令数**。
  - **§7 高压测试**：位运算 / 编解码 / 浮点边界必须有跨字边界、极端向量
    （全 `+1` / 全 `-1` / 单点 / 交替）与大规模随机的不变量测试；只测小样例不算验证。
- 新增 `tests/stress.rs`：
  - `trit-dot`：极端向量 × 长度 `1/31/32/33/63/64/65/1000`、bipolar 尾部补位、
    3 个种子 × 1M 随机、块级稀疏，以及**二进制基线自检**（朴素 f32 与四累加器互相一致）。
  - `trit-codec`：0..=256 全长往返、10 万 trit 大载荷、256 个字节值分类、2000 个随机 `i64`、
    200 组随机消息 × 4 位置 × 2 幅度的单符号纠错。
  - `trit-float`：6 个精度 × 1000 个值（指数 -40..40）不越 `3^{1-p}`；乘积误差 ≤ 2.5× 上界。
- CI 新增 `stress (high pressure invariants)` job（release 模式跑上述套件）。
- **修掉一个真实竞态**：CLI 集成测试的夹具用 `OnceLock` 的 `get` + `set`，这两步不是原子的——
  两个并发测试会同时看到 `None` 并各自写同一个临时文件，子进程可能读到截断的 JSON。
  改用 `get_or_init`（原子初始化）。这正是此前「ubuntu test 步 exit 101、日志取不到、复跑即过」
  那次 flake 的根因；修复后 CLI 测试连跑 5 轮、每轮 91 条全绿。

### Added（GPU 后端 `trit-gpu`：WGSL `countOneBits`）

- 新 crate `crates/trit-gpu`（`publish = false`）。**GPU 代码在 `gpu` feature 后面**，默认构建不拉
  `wgpu`，CI 的三平台 / MSRV job 不受影响；本地用 `--features gpu` 构建。
- `src/ternary.wgsl`：每 32 个 trit 打成 `u32`（双导轨），`countOneBits` 四组计数累加；
  `src/float.wgsl`：**同一个设备**上的 f32 点积（workgroup 归约），作为公平对照。
- CPU 位并行 `dot_words` 与 GPU 内核逐位一致；测试覆盖 1/31/32/33/100 跨字边界、四种符号组合、
  正负导轨不对称；GPU 测试在没有 adapter 时自动跳过。
- 实测（RTX 4060 Ti / Vulkan，5 批取中位数）：

  | 规模 | GPU 三值 | 同卡 f32 | CPU 位并行 | 加速 |
  |---|---|---|---|---|
  | 16M trit | **2.68 ps/trit** | 35.6 ps/元素 | 50.7 ps/trit | **13.3×** |
  | 1M trit | 40.6 ps/trit | 58.0 ps/元素 | 54.6 ps/trit | 1.4× |

  与内存带宽一致：三值 0.5 B/trit（4 个位平面 / 32 trit）vs f32 8 B/元素 = **16× 字节比**；
  1M 时数据进缓存、dispatch 延迟占主导，GPU 优势消失。
- 测试 4 条 + 1 条 GPU 测试；变异门 163 → **166**（少减一项、`+1` 写错导轨、标量参考改加法）。
- 边界：只测这一个 kernel，不是完整推理；没有与 int8/triton 内核对比；GPU 计时抖动大（已取中位数）。

### Added（发布图门 `scripts/publish_graph.py`）

- 新门：**任何 crate 都不许依赖未发布（`publish = false`）的 crate**。
  - 可发布 → 实验层：发布链断（红）；
  - 实验层 → 实验层：`cargo package --workspace` 会把实验层也一起打包，路径依赖没有版本 ⇒ 同样失败（红）；
  - 实验层 → 可发布：允许（绿）。
- 推论：**实验层必须自包含**；共享代码只能下沉到可发布 crate。`trit-net::format` 里 5-trit 打包
  之所以内联而不是复用 `trit-codec`，就是这条约束。
- 顺带检查可发布 crate 的 crates.io 必填字段（`description` / `license` / `repository`），
  并按依赖打印**发布顺序**（当前：17 个 crate / 11 个可发布）。
- `--self-test` 5 条断言：2 正例（可发布→可发布、实验层→可发布）+ 3 反证（可发布→实验层、
  实验层→实验层、缺 `license`），夹具是真实的两 crate workspace，跑的是真 `cargo metadata`。
- 接入 CI：新 job `publish graph (no dep on unpublished crates)`。
- 由来：本会话真实踩过两次（`trit-net → trit-codec` 让 `cargo package` 失败），现在由门强制。

### Added（三值点积的位并行实现 `trit-dot`）

- 新 crate `crates/trit-dot`（`publish = false`，不属于稳定 API）：
  - **二值（±1）点积**：`dot = n - 2·popcount(a XOR b)`——这才是「XNOR + POPC」能算的东西，
    每个 64 位块 **2 条指令**。
  - **三值点积**：`{-1,0,+1}` 一个 bit 装不下，必须双导轨（2 bit/trit）：
    `dot = Σa⁺b⁺ - Σa⁺b⁻ - Σa⁻b⁺ + Σa⁻b⁻`，每块 **4 AND + 4 POPC = 8 条指令**。
  - **块级稀疏跳过**：整块为 0 才跳过；**元素级稀疏救不了**——64 位块里几乎每块都有非零。
- 实测（1M 元素、同机、20 次平均）：

  | 方式 | 时间 | ns/元素 |
  |---|---|---|
  | 三值位并行 | 22.8 µs | 0.0217 |
  | 二值 XNOR+POPC | 6.4 µs | 0.0061 |
  | f32 朴素（单累加器） | 451 µs | 0.430 |
  | f32 四累加器（公平对照） | 113 µs | 0.108 |
  | 三值 + 块级 90% 稀疏 | 13.8 µs | 0.0132 |
  | 三值 + 元素级 90% 稀疏 | 43.4 µs | 0.0414（**更慢**） |

  三值位并行相对**公平**的 f32 约 **5×**（相对朴素 f32 是 19.8×；「16×」只在拿朴素基线时成立）。
- 结论：**「XNOR+POPC 算三值点积」是误传**。准确说法是「二值点积 2 条指令/64 元素，
  三值 8 条」；GPU 晶体管不是三值的，三值始终是 2 bit 模拟（B 类）。
- 测试 6 条库 + 3 条 CLI；变异门 160 → **163**（二值公式丢系数、三值少减一项、稀疏漏负负项）。

### Added（三值浮点实验层 `trit-float`）

- 新 crate `crates/trit-float`（`publish = false`，不属于稳定 API）：`value = mantissa · 3^exponent`，
  尾数是平衡三进制整数、规格化后最高位 `±1`、按 `precision` 位舍入；实现 `+ - * neg` 与 `f64` 互转。
- 舍入：丢掉最低位时余数只有 `±1`（不到半个 ulp），所以平衡三进制的**最近舍入就是截断**。
- 实测（`trit-float stats`，2000 次随机）：位数 6/12/18/24 的最大相对误差都低于理论上界 `3^{1-p}`；
  **同比特预算下三值的误差上界恒为二进制的 3 倍**（`3^{1-p}` vs `2^{-p·log2 3}`）。
  即三值浮点**没有精度红利**，相同存储白丢约 **1.58 bit**。
- 要匹配 `f64` 的 53 bit 精度，三值需要 **35 位 ≈ 55.47 bit（多 2.47 bit）**。
- 测试 7 条库 + 3 条 CLI；变异门 157 → **160**（舍入改截断、加法恒丢弃小项、乘法指数相减）。
- 边界：浮点精度是**基数无关的 D 类**问题；三值的优势只在整数的基数经济性（`3/ln3 ≈ 2.73` 最小），
  不在浮点精度。未实现次正规数、溢出标志、NaN / ±Inf 的三值表示。

### Added（三值注意力 / 快权重记忆实验层 `trit-attn`）

- 新 crate `crates/trit-attn`（`publish = false`，不属于稳定 API）：
  - **注意力 = 快权重 FFN**：`attention` 与 `ffn_view` 是同一计算的两个写法——第一层权重是 `K`、
    第二层是 `V`，都由输入现场生成，激活是 `exp`，**隐层宽度 = 序列长度**。
    20 组随机用例上逐元素差 `<1e-6`，本机实测最大差 **0.0**。
  - **三值关联记忆（编码器 / 解码器）**：`TernaryMemory` 把「键 → 值」写成整数矩阵 `W += v kᵀ`，
    解码 `W q` 取符号，编码与解码全程没有浮点。
  - `recall_experiment`：32 条键值对、维度 16，**逐分量**召回率
    **三值整数记忆 0.760 / softmax 注意力 0.963 / f32 对照 0.725**。
- CLI：`trit-attn demo [--pairs N] [--dim D] [--seed N]`。
- 测试 7 条库 + 3 条 CLI；变异门 154 → **157**（softmax 不归一化、记忆编码符号写反、三值化不夹边界）。
- 边界：f32 对照**未做能量对齐**（三值键 `|k|²≈2d/3`，f32 均匀键只有 `d/3`），不能据此说三值更好；
  记忆容量随条目数线性退化，没有做归一化/正交化；这是离散玩具模型，不是 Transformer 实现。

### Added（`trit-net`：二进制模型格式 + STE 反向传播）

- **模型格式 `TRN1`**：`magic / version / 层数` + 每层维度 + 权重与偏置按 **5 trits/byte** 打包
  （`{-1,0,+1} ↔ F/X/T` 只是存储映射，不代表 0 是逻辑未知）。113 参数的模型 **26 B**，
  同模型 JSON 是几百字节；非法魔数 / 版本 / 截断 / 尾部多余 / `243..=255` 非法字节全部显式报错。
- **反向传播（直通估计器 STE）**：保留 f32 影子权重，前向用 `clamp(round(w), -1, 1)`，
  梯度直通写回影子权重，训练结束量化回 `{-1,0,+1}`。只支持 1 个隐层的 tanh MLP、`±1` 输入输出。
- CLI：`trit-net train [--epochs N] [--hidden N] [--lr F]`、`trit-net format encode|decode`。
- 读数：majority-of-5（32 样本、6 隐元）300 轮，损失 **0.5 → 0.0027**，
  **三值网络精度 1.00**（影子权重同样 1.00），导出模型 26 B。
- 测试：库 16（格式往返 / 坏输入 / 训练收敛 / 标签与层数校验）+ CLI 7；
  变异门 151 → **154**（不校验魔数、打包长度向下取整、梯度上升）。
- 边界：STE 是近似梯度；只支持单隐层；合成任务上的精度不代表真实数据集。

### Added（三值编解码实验层 `trit-codec`）

- 新 crate `crates/trit-codec`（`publish = false`，不属于稳定 API）：
  - **`pack`：5 trits/byte**。`3^5 = 243 ≤ 256`，密度 **1.6 bit/trit**；1000 trit 实测 200 B
    （双导轨 250 B，省 20%；文本 `0/1/X` 1000 B，省 80%）。`243..=255` 是非法字节，解码显式报错；
    尾部不足 5 个时按长度截断。
  - **`balanced`：平衡三进制整数**（`+0-`）。i64 全域需要 **41 位**
    （`(3^40-1)/2 < i64::MAX < (3^41-1)/2`）；往返覆盖 `i64::MIN/MAX`；空串 / 非法字符 / 溢出分别报错。
  - **`hamming`：GF(3) 上的 `[4,2,3]` 纠错码**。2 个消息 trit → 4 个码字 trit，
    校验位 `p = a + b`、`q = a - b`；穷举 9×4×2 = **72 种单符号错误全部纠正**，最小距离实测 3。
    2 个错误不保证（距离 3 的固有上限），文档写明。
- CLI：`trit-codec pack|unpack|balanced|hamming|stats`。
- 测试 13 条库 + 5 条 CLI；变异门 147 → **151**（打包丢位权、非法字节边界写成 `>`、
  第 4 列误差幅度取错、平衡三进制负号解成 +1）。
- 边界：打包**不是压缩**（固定 1.6 bit/trit，不随分布变化）；Hamming 只保证纠 1 个符号；
  平衡三进制只做整数，不含分数。

### Added（三值小部件实验层 `trit-machines`）

- 新 crate `crates/trit-machines`（`publish = false`，不属于稳定 API），三个独立小机器：
  - **`vm` 三值栈式解释器**：`Jz` 的条件是 `X` 时不猜，两条路都走；结论分成
    「所有路径同值 / 多个可能值 / 截断」，并给出每个输出的路径数。
  - **`ca` 三值一维元胞自动机**（半径 1、总istic）：`3^7 = 2187` 条规则可整片枚举。
  - **`snn` 三值权重脉冲神经元**：`{-1,0,+1}` 突触、整数膜电位、不应期；统计脉冲率与活跃比例。
- CLI：`trit-machines vm|ca|snn`，JSON 输出。
- 研究读数（本机）：CA 在 64 格 × 200 步下 2187 条规则 = 死 274 / 不动点 351 / 周期 690 /
  复杂 872，最大熵规则 #1031（1.5846 bit ≈ log2 3）；SNN 100 神经元时**全局同步驱动会让网络
  退化成一个神经元**（脉冲率只落在离散档位），无驱动时一次 kick 后即静默——要看到传播必须异质驱动。
- 测试 16 条库 + 4 条 CLI 集成；变异门 144 → **147**，三条新变异逐条实跑判红。
- 边界：VM 不做相关性分析（`X & ~X` 仍是 `X`，那是 #90 分析器的活）；CA 只做总istic；
  SNN 是离散时间玩具模型，不能当神经形态硬件的证据。

### Added（三值网络实验层 `trit-net`）

- 新 crate `crates/trit-net`（`publish = false`，**不属于稳定 API**）：三值权重 `{-1,0,+1}`
  的全连接网络，信号是逻辑三值 `{F,X,T}`。`analyze` 枚举 `X` 的所有补全，把每个输出判成
  **确定 / 未定（带两组见证）/ 超预算**，同时给出逐层区间（保守）结论用于对照。
- CLI：`trit-net infer MODEL.json --inputs 1,X,0 [--budget N] [--json]`。
- 研究读数（本机原型，12→8→1，单种子合成任务）：f32 94.75% → 三值权重 84.75%
  （非零输出 85.45%），参数 452 B → 28 B；输入含 `X` 时精确解析 k=1 覆盖 70.3%/确定时精度 90.7%、
  k=4 19.8%/94.9%、k=8 0.7%/100%；而逐层区间只敢确定 0–3%，**假 X 占 95.7–100%**
  （远高于电路的 28.7%，因为区间误差逐层放大）。
- 测试 8 条（取消相关性、见证可复算、预算边界、超预算不猜）+ 4 条 CLI 测试；
  变异门 141 → **144**，三条新变异逐条实跑判红。
- 边界：只做前向解析、不含训练；精确解析是 `2^k` 枚举（k > 12 直接报超预算）；
  权重三值是**量化**（B 类税），只有 `X` 语义是本仓的 A 类能力。

### Added（X-Pessimism 分析）

- `trit_circuit::circuit::analyze_x_pessimism`：把单遍传播给出的 `X` 分成**真 X**与
  **悲观 X**。真 X 给出一对见证赋值（一个补全得 0、一个得 1）；悲观 X 给出可解析的确定值
  （不可满足的那一边就是证明）。
- 用 SAT（`varisat`）查询「输出能否为 0 / 能否为 1」，把 `X` 主输入当自由变量；
  不再需要 `2^k` 次完整传播，`propagate_exact` 的 4096 预算不再限制验证规模。
- `support` = 结构扇入锥里的 `X` 主输入（保守可达集，不是最小反例）。
- `Const X` 无法用二值编码表达，返回 `CircuitError::NonBinaryConstant`。
- CLI：`trit circuit FILE --assign a=X,b=0 --pessimism [-f json]`；JSON 含 `kind`、
  `resolved`、两个 `*_witness`、`support` 与 `sat_calls`。
- 测试：7 条库测试（重汇聚互补、mux 数据相同、见证代入复算、锥隔离、已知输出不发 SAT、
  `Const X` 拒绝、60 组随机电路与 `propagate_exact` 逐输出对拍）+ 3 条 CLI 集成测试。
- 变异门 133 → **136**（单边可满足判成 1、跳过 X 判定、支持集不回溯扇入），三条逐条实跑判红。
- **修变异门的跨平台缺陷**：18 条锚点把 `file` 写成反斜杠路径，Linux 上（周常全量门）
  直接 `FileNotFoundError`。统一为正斜杠，并在跑测试前加 `preflight`：文件缺失、锚点出现
  次数 != 1、路径含反斜杠一次性报全并退出，不再跑一半才崩。
- 实测（研究用探针，未入库）：200 个随机电路 / 800 个输出里，单遍的 383 个 `X` 有
  **110 个（28.7%）是悲观 X**。

### Changed（去上帝模块 + 门禁加强）

- **`trit-schedule` 去上帝模块**：`checkpoint.rs`（1095 行 / 82 个函数）拆成
  `checkpoint/{mod,file,memory,index,lock}.rs` + `tests.rs`；`runtime.rs`（988 行）拆成
  `runtime/{mod,types,execute}.rs` + `tests.rs`。公开路径不变（`trit_schedule::checkpoint::*`、
  `trit_schedule::runtime::*` 与 crate 根重导出均保持），无新增公开 API。
- **新门：模块预算**（`scripts/module_budget.py`）：单文件 800 行预算；超预算必须登记在
  `scripts/module_budget_baseline.json`，且台账**只允许变短**——变胖、变瘦却没收紧、
  文件已降到预算内却没移除、台账里的文件已删除，四种都判红；`--update` 拒绝任何增长。
  当前登记 5 件：`map.rs` 842、`verilog/parse.rs` 861、`verilog/tests.rs` 1094、
  `cli/tests.rs` 1100、`bits.rs` 801。
- **门的自证**：`--self-test` 用脚本自己的 `LIMIT` 生成夹具，10 条断言（正例 5 / 反证 5），
  逐条覆盖上面四种红法与 `--update` 的两条路径。
- **CI**：新增 `module budget (god objects)` job（先跑自测再查台账）；`mutation` 新增 PR 触发，
  只跑改动过的 crate（`mutation_check.py --pkg`），周常全量保留。
- 变异门仍为 133 条：拆分只改路径不改语义，锚点逐条重定位并验证唯一命中。

### Added（0.12 静态三值调度）

- 新增 `trit-schedule`：静态 DAG 调度，支持 `True` / `False` / `Unknown` 依赖；
  `Unknown` 直接延迟并沿必需依赖传播；输出 worker、start/finish、makespan、关键路径。
- 多 worker 事件驱动列表调度；高优先级先排，确定性 tie-break。
- CLI `trit schedule tasks.json --workers N`（table/json/csv/markdown）；`sansheng` 重新导出。
- 测试：链、并行、优先级、未知依赖传播、可选依赖、环/重复/未知引用拒绝、JSON 输入。
- 变异门 96 → 100（未知依赖、延迟传播、关键路径、优先级排序）。
- 这是静态调度 MVP；runtime/抢占/取消/故障恢复不在本轮。

### Added（0.12 runtime）

- `trit_schedule::run_runtime`：依赖驱动的 worker runtime；`RuntimeTask` 闭包、
  `CancelToken` 协作式取消、失败/取消后停止派发、`completed/failed/cancelled/deferred` 报告。
- 不强制抢占运行中的任务；任务需自行轮询 token。
- 测试：依赖顺序、双 worker 重叠、join 等待全部前置、失败后不派发新任务、取消未启动任务、
  未知依赖、panic 转失败、环/零 worker 拒绝。
- 变异门 100 → 103（取消、依赖传播、失败停止）。

### Added（0.12 资源配额）

- `Resources { cpu, memory }` + `RuntimeConfig::with_capacity`；任务 `with_requirements`。
- 严格优先级准入：队首放不下时等待；运行中任务不抢占。
- 超过容量的单任务直接 `Unschedulable`；报告新增 `peak_usage`。
- 测试：6+6 超过 10 时串行、超容量拒绝、配额下高优先级先跑。
- 变异门 103 → 106（容量、占用累计、超容量拒绝）。

### Added（0.12 可恢复任务协议）

- 新增 `ResumableTask::step`：步骤边界 `Yield` + 任务对象内检查点状态。
- `run_resumable` 单线程步进式参考执行器：高优先任务在步骤之间抢占低优先任务，
  低优先任务放回 ready 但状态保留，之后继续；资源配额同样生效。
- 报告 `preemptions`、`steps`、`peak_usage`；取消/失败后不执行新 step。
- 测试：抢占后从原步骤继续、优先级顺序、取消、失败/未知依赖、环/超容量。
- 变异门 106 → 109（抢占状态、优先级过滤、失败清理）。

### Added（0.12 threaded resumable + metrics）

- `run_resumable_threaded`：worker 在 `Yield` 边界抢占，任务对象保留；资源/优先级/取消沿用协议。
- `RuntimeMetrics` 统一指标：`started`（按任务去重）/`completed`/`failed`/`cancelled`/
  `deferred`/`preemptions`/`steps`/`peak_usage`；闭包 runtime 与 resumable runtime 都有。
- 测试：线程抢占后状态续跑、双 worker 重叠、取消/指标、单线程参考仍通过。
- 变异门 109 → 112（线程抢占状态、优先级过滤、started 去重）。

### Added（0.12 metrics export）

- `RuntimeMetrics::to_prometheus()` / `to_prometheus_with(prefix)`：Prometheus/OpenMetrics
  文本导出；报告提供 `metrics_prometheus()` 便捷方法；空前缀回退到 `trit_schedule`。
- 导出字段与 `RuntimeMetrics` 一致；峰值拆为 `peak_cpu` / `peak_memory`。
- 测试 `prometheus_exports_all_fields`；变异门 112 → 114。

### Added（0.12 checkpoint protocol）

- `CheckpointTask::save_state` + `TaskRestorer::restore`：可序列化状态协议，编码格式由任务决定。
- `Checkpoint` 带 `version`，`CheckpointStore` 按任务 id 覆盖保存/读取/删除/恢复。
- `CheckpointedTask` 包装器：每次 `Yield`/`Done` 后写入共享存储，可直接用于现有
  单线程/线程 runtime。
- 测试：检查点往返、存储覆盖/删除、版本拒绝、runtime 每步落盘并恢复。
- 变异门 114 → 117（版本校验、空状态、恢复校验）。

### Added（0.12 checkpoint files）

- `FileCheckpointStore`：版本化目录 `<root>/v1/<hex(task_id)>/<generation>.json`；
  临时文件 + rename 到新代文件（不覆盖），加载取最新代；`prune`/`remove`/`len`。
- 任务 id 十六进制转义，路径分隔符/unicode 不落到文件名；临时文件不参与加载。
- 测试：往返/代号递增、id 转义、prune/remove、版本拒绝；crate 33 → 36。
- 变异门 117 → 120（保存版本校验、加载最新代、prune 保留）。

### Added（0.12 checkpoint index）

- `CheckpointIndex` / `CheckpointEntry`：扫描 `v1/<hex>/`，列出 task id、最新代、状态字节数；
  按 task id 排序，只读元数据，不加载状态。
- `FileCheckpointStore::index()` / `task_ids()` / `index_json()`；`CheckpointIndex::get()`。
- 测试：多任务排序、unicode/slash id、最新代、空索引；crate 36 → 37。
- 变异门 120 → 123（id 解码、排序、state_bytes）。

### Added（0.12 checkpoint lock）

- `CheckpointLock`：`try_lock()` 原子创建 `v1/.lock` 目录，`Drop` 自动释放；
  `lock_timeout()` / `lock()`（默认 5 秒）带超时，占用时返回 `LockBusy`。
- 不自动包裹 `save`/`load`；调用方在临界区显式持有，避免改变现有单写者调用路径。
- 测试：排他、超时、释放后可重新获取；crate 37 → 38。
- 变异门 123 → 125（已存在分支、Drop 释放）。

### Added（0.12 checkpoint resume）

- `CheckpointSource`（内存/文件存储实现）+ `TaskFactory` + `ResumableSpecDef`。
- `restore_specs(defs, source, restorer, factory)`：有检查点则恢复，没有则新建；
  返回值可直接交给 `run_resumable` / `run_resumable_threaded`。
- 测试：内存源从第 3 步恢复只再走 7 步、文件源恢复、无检查点时用 factory。
- 变异门 125 → 127（忽略检查点、无检查点不建任务）。

### Added（0.12 exact propagation）

- `propagate_exact`：相关性感知的精确 X 传播。把 `X` 当未知 0/1，枚举完成并合并可能值；
  `a & ~a`（`a=X`）得到 `0`，修正单遍 Kleene 的假 X。
- 支持部分赋值（缺省主输入按 `X`）；未知输入 `k` 个需要 `2^k` 次完成。
- 超预算时回退到单遍保守结果，`exact=false`、`completions=0`；`DEFAULT_EXACT_BUDGET=4096`。
- 测试：重汇聚相关性、部分赋值、遮蔽、超预算、全已知输入；circuit 166 → 171。
- 变异门 127 → 130（冲突合并、预算、缺省 X）。

### Added（0.12 tri-state / ternary topology）

- `TriState`（0/1/Z）与 `TriStateConflict`：`Z` 是总线单位元，0/1 同时驱动报冲突；
  `TriStateBus` 逐位解析并校位宽；`to_ternary()` 把 `Z -> Unknown`。
- `TernaryTopology`：边带 True/Unknown/False 的有向图三值可达性；路径取 min、节点取 max，
  False 边断开；固定点迭代处理环。
- 测试：解析表/冲突、字符与 Ternary 转换、总线逐位/位宽、True 链、Unknown 传播、False/环；
  `trit-core` 67 → 73。
- 变异门 130 → 133（Z 单位元、总线宽度、拓扑 min/max）。

## [0.11.0] - 2026-10-23

0.10 与 0.11 合并发布：并行/共享 CNF、SDF per-instance、Verilog 参数化、CLI 硬超时，
以及 0.10 的桥接 SAT、映射面积、STA I/O 约束、层级/向量 Verilog。

### Changed（发布工程）

- workspace 版本 0.9.0 → **0.11.0**；新增每周 `quality` 工作流：`cargo audit` +
  8 个 fuzz 目标各 500 次 smoke。

### Added（SDF per-instance）

- **门实例元数据**：`Gate.instance`（`u1` / `u1.u2`），层级展开时写入；JSON 可选字段，
  顶层门为 `None`。
- **SDF 实例对齐**：`parse_sdf_instances` / `timing_model_from_sdf_for`；按 `INSTANCE` 匹配
  `Gate::instance`（容忍 `top.u1` 前缀），实例最坏 IOPATH 优先于 celltype；匹配不到回退 celltype。
- **STA**：`TimingModel::instance_delays` + `arc_delay_for_gate` / `output_arrival_for_gate`；
  同一实例的 rise/fall/条件弧仍合并为一个最坏值，不做引脚级差异。
- 测试：两实例 2/5 周期分别到达 y1/y2；SDF 前缀匹配；CLI `timing --sdf`。
- 变异门 94 → 96（不按实例覆盖、实例路径只做全等）。

### Added（0.11 硬超时）

- **全局 `--timeout-ms N`**：CLI 重新执行自身为子进程，超时 `kill` 并退出 **124**；
  子进程通过 `TRIT_TIMEOUT_CHILD=1` 跳过包装，避免递归。可兜住 ATPG/验证/REPL 等任意子命令。
- 这是进程级硬超时，不是 varisat 单故障取消；库 API 仍无中断句柄。
- 测试：`repl` 挂起时 200 ms 超时，断言退出码 124 且 5 s 内结束。

### Added（0.11 Verilog 参数）

- **参数化模块**：模块头 `#(parameter W = 8, ...)`、实例覆盖 `#(.W(4))` / `#(4)`；
  参数表达式支持 `+ - * / %`、括号与前置负号，用于位宽/下标/实例连接。
- 解析前做源码特化：每个参数组合一个唯一模块副本（上限 256），再由现有解析/层级展开处理；
  根模块保留原名，子模块名带 `__pN`。
- 明确限制：不支持模块体 `parameter`/`localparam`、`signed`/实数/字符串参数、参数化端口类型。
- 测试：默认值、命名/位置覆盖、父参数下传、同模块多参数实例、算术表达式、未知覆盖/体参数拒绝。
- 变异门 90 → 94（忽略覆盖、不替换、不归一化位宽、位置覆盖错位）。

### Added（0.11 共享 CNF）

- **`atpg --sat --shared-cnf`**：每个 worker 只建一份 good/faulty CNF，每个故障一个 selector；
  mux 链注入引脚常量，顺序 at-most-one 保证一次只激活一个故障。按 512 个故障切块，
  避免单 solver selector 过多导致的病态慢例。
- 默认逐故障路径不变（见证稳定）；共享路径覆盖/可测性一致，但见证向量可能不同。
- 10k 门 / 40k 故障、8 线程：**2.6 s**；3000 门 0.26 s；800 门 0.08 s（本机 24 线程）。
- 测试：共享路径与逐故障在随机小电路上对拍覆盖率/可测性/可观测性，并用 `verify_sat_patterns`
  验证测试向量真正检出故障；CLI `--shared-cnf` 覆盖率对拍。
- 变异门 87 → 90（候选不注入、mux 选反、不假设 selector）。

### Added（0.11 SDF-lite 互操作）

- **SDF 读取**：`trit_circuit::sdf::{parse_sdf, timing_model_from_sdf}`；`trit timing` /
  `trit check` 增加 `--sdf FILE`（与 `--library` 互斥）。只取 `CELL/CELLTYPE/DELAY/ABSOLUTE/
  IOPATH`，rise/fall 与 `min:typ:max` 取最坏值、`COND` 合并、向上取整；按 celltype 聚合，
  `TIMESCALE` 不换算，未知 celltype 忽略，无可识别延迟时报错。
- 测试：语法/缺延迟/负值拒绝、跨实例与条件弧最坏值、`min:typ:max`、CLI `timing`/`check`。
- 变异门 83 → 87（新增：取最小值、floor、跨实例取最小、放行负值）。

### Added（0.11 并行 SAT）

- **并行 ATPG / 桥接 SAT**：`generate_tests_sat_with_jobs` 与
  `generate_bridge_tests_sat_with_jobs`；CLI `atpg --sat --jobs N`、`bridge --sat --jobs N`
  （`0` = 自动，`1` = 串行）。按故障/桥接对分块，`std::thread::scope` 独立 CNF/solver，
  按原顺序合并，输出与串行逐字段一致；wasm32 强制串行。
- **策略断言并行**：`trit-core::parallel` 下沉为公共并发原语；`Policy::verify_with_bdd_config_and_jobs`、
  CLI `verify --jobs N`。前提只检查一次，断言顺序不变。
- **减少重复工作**：SAT CNF 复用调用方算好的拓扑序，`Cnf::new_with_order`；不再每个故障重跑
  `validate` / `topological_order`。
- 测速（本机 24 线程）：800 门串行 6.6 s → 2.5 s（拓扑序复用），`jobs=8` 0.37 s（并行 6.97×）；
  3000 门 34.4 s → 4.68 s（7.36×）；2000 条策略断言 0.19 s → 0.07 s。
- 测试：并行/串行逐字段对拍（ATPG、桥接、策略、CLI JSON）、顺序与错误传播。

### Added（0.10 STA I/O 约束）

- **时序 I/O 约束**：`TimingConstraints { input_arrival, output_required }`（JSON，拒绝未知字段/名字）；
  `analyze_timing_with_constraints` 与 `critical_paths_with_constraints`；`trit timing` / `trit check`
  增加 `--constraints FILE`，`--paths` 从输入到达时间起算。未列出的输入按 0、输出按 clock
  （省略 clock 时按关键路径），保持旧行为。
- 测试：到达/required/slack、逐输出 required、未知名字拒绝、JSON 往返、CLI `timing`/`check`。
- 变异门 80 → 83（新增：忽略输入到达、忽略逐输出 required、`--paths` 忽略输入到达）。

### Added（0.10 桥接 SAT + 映射面积）

- **桥接故障 SAT**：`trit bridge --sat` 对每个桥接构造 good / faulty CNF，要求两端在 good 下
  取值不同且至少一个主输出不同；SAT 给见证，UNSAT 证明不可测。支持 **≤64 主输入**；
  默认枚举路径仍为 ≤10。`BridgeReport` 新增公开字段 `sat`；不做 X 压缩。
- **映射面积**：`CellTiming` 支持 `{delay, area}` 与 `{delay, arcs, area}`；
  `CellLibrary::area`；`--area-first` 改为按 area 选择（省略按 1，旧单元库行为等价于单元数最少）。
- 测试：桥接 SAT 与枚举逐桥接对拍、20 输入、CLI `--sat`；映射 area 选择与 JSON 往返。
- 变异门 76 → 80（SAT 锚点迁移到共享 CNF，新增桥接 3 条 + 映射 1 条）。

### Added（0.10 SAT ATPG）

- **SAT-based ATPG**：`trit atpg --sat` 对每个门引脚故障构造 good / faulty CNF，
  要求至少一个主输出不同；SAT 给出测试向量，UNSAT 证明不可测（`UntestableReason::Proven`）。
  上限 64 个主输入（`Fault.witness` 仍为 `u64` 掩码）；`GateKind::Xor` 按代数编码
  （Ł3→OR，K3/B3→AND）。不做 X don't-care 压缩，也不证明测试集最小；未设单故障求解超时。
- `AtpgReport` 新增公开字段 `sat`（外部结构体字面量需补 `..Default::default()` 或改用构造器）；
  `CircuitError` 新增 `Sat` / `NonBinaryConstant`；`trit-circuit` 增加 `varisat` 依赖。
- 测试覆盖：随机小电路与枚举逐故障对拍（三种代数）、20 输入、恒 1 门的 UNSAT、
  常量 X 拒绝、65 输入上限、CLI `--sat`。
- 变异门 72 → 76（新增 4 条 SAT 规则）。

### Added（0.10 层级）

- **Verilog 多模块实例**：`parse_verilog` 现在解析一个文件里的多个 `module` 并做层级展开。
  连接支持 `.port(signal)` 与按端口顺序的位置连接；端口必须全部连接，重复连接报错；
  未知模块、递归、多顶层、重复实例名都返回错误。
- **层级模式支持 `[N:0]` 向量端口**：整条 bus 按位展开；同方向时子模块 `p[i]` 对应父模块 `a[i]`，
  跨方向按位序映射；宽度不匹配、把向量端口接到单比特、把标量端口接到整条 bus 都明确报错。
  单模块且无实例时保留原有完整向量行为。
- **`[0:N]` 升序向量范围**：解析、导出与 JSON 都保留方向；Verilog 位序（左界=MSB）贯通
  `assign`、拼接与层级跨方向连接。其它范围（非零下界）明确拒绝。
  `Bus` 新增公开字段 `ascending`（外部结构体字面量需补 `..Default::default()` 或改用构造器）；
  网表 JSON `format` 1 → 2，旧 `format: 1` 仍接受并按降序解释，更高版本拒绝。
  内部 `wire [N:0]` / `[0:N]` 声明也写入 `Circuit.buses`（此前只记录端口），导出按声明宽度与方向重组。
- 展开后的内部信号名加 `实例名__` 前缀；与用户信号冲突时显式报错，不静默复用。
  门数上限 10 万、嵌套 256 层，均在展开过程中检查。
- `hierarchy` 模块新增 17 条回归，另加 6 条 `[0:N]` 升序回归（解析/导出/JSON、位序、
  跨方向赋值、字面量、内部 wire、层级跨方向）。
- 变异门 62 → 72（新增 10 条：hierarchy 6 条 + 升序位序 4 条）。

### Docs

- **三进制四类边界**：新增 [docs/positioning/TERNARY-BOUNDARIES.md](docs/positioning/TERNARY-BOUNDARIES.md)，
  把原生三进制红利（A）/ 二进制模拟税（B）/ 生态路径依赖（C）/ 基数无关复杂度（D）
  分开；README「范围」与 DESIGN「非目标」已引用。后续结论、评审与路线图必须先归类。

## [0.9.0] - 2026-10-23

结构模型与 Verilog 前端增量：向量元数据、尺寸常量、JSON 版本；含 `Circuit` 新字段
（minor 允许破坏性调整）。

### Added（0.9 结构模型）

- **向量元数据**：`Circuit.buses` + `Bus { name, width }` 保留 `[width-1:0]` 声明；
  Verilog 解析填充，导出优先按声明宽度重组（允许只建模部分位），JSON 往返保留；
  空映射不序列化，旧 JSON 可直接读取。`CircuitError` 新增 `InvalidBus` / `BusNameConflict`。
  注：`Circuit` 新增公开字段，外部结构体字面量需补 `..Default::default()`。
- **Verilog 尺寸常量**：`<width>'<b|o|d|h><digits>`，支持 `_` 分隔与 b/o/h 的 `x`/`z`，
  不足高位补 0、超出截断高位；十进制常量限 128 位。尺寸常量可参与拼接与按位运算。
  变异门 59 → 62。
- **网表 JSON 版本字段**：`to_json` 写入 `format: 1`；旧 JSON（无 `format`）按 0 接受，
  更高版本明确拒绝。

## [0.8.2] - 2026-10-23

硬化补丁：修掉 Circuit 的静默常量默认，补齐结构校验，收紧 CI 与模块边界；无新增功能。

### Changed（0.8.2 硬化）

- **Circuit 结构不变量**：`validate` 拒绝常量门缺 `const_value`、非常量门带 `const_value`、
  空信号名与重复主输出；`Circuit::validate` 公开。`CircuitError` 新增四个变体
  （`ConstValueMissing` / `ConstValueUnexpected` / `EmptySignalName` / `DuplicateOutput`）。
- **`trit-bdd` 去上帝模块**：`lib.rs` 1059 行拆成 `encode` / `order` / `equiv` / `quantify`；
  公开路径不变。
- 所有 crate 启用 `#![forbid(unsafe_code)]`（当前全仓无 `unsafe`）。
- CI 新增 `cargo package --workspace --no-verify --locked` 可发布性门。
- 变异门 53 → 56（新增 Const 取值/空信号名规则）。

## [0.8.1] - 2026-10-23

评审修复收尾 + 三项芯片侧能力 + 按模块拆分上帝文件；三值语义不变。
本版含 **API 变更**（错误类型与若干返回 `Result` 的入口），升级前请读下面的 Changed 段。

### Changed（评审修复第二批，含 API 变更）

- **Verilog 错误结构化**：`VerilogError` 从 `Message(String)` 改为
  `{ kind, line, message }`，`kind ∈ Syntax / Unsupported / Limit / Export`；
  body 语句错误带 1 起行号（注释剥离保留换行），导出错误归 `Export`。
- **拆掉 circuit 模块环**：`validate` 独立到 `circuit/validate.rs`，`sim` 不再依赖 `analyze`；
  `sim → validate → graph`、`analyze → sim/validate/graph` 单向依赖。
- **ATPG 去上帝模块**：`atpg.rs`（1042 行）拆成 `atpg/{mod,compact}.rs` + `tests.rs`；
  `generate_tests` / `AtpgReport` / `CoverageStat` / `TestPattern` 公开路径不变。
- **Circuit 去上帝模块**：`circuit.rs`（1493 行）拆成 `circuit/{types,sim,analyze,graph}.rs`
  + `tests/test_support`；`Circuit`/`CircuitError`/`analyze`/`propagate` 等公开路径不变。
- **CLI 去上帝模块**：`trit-cli/src/main.rs`（2091 行）拆成 `commands/` 下 15 个命令模块，
  main 只保留 CLI 定义、分发与共享助手（约 590 行）；命令行为与参数不变。
- **Verilog 去上帝模块**：`verilog.rs`（1537 行）拆成 `verilog/{mod,expr,parse,export}.rs`
  + `verilog/tests.rs`；`parse_verilog` / `to_verilog` / `VerilogError` 公开路径不变。
- **设计去重**：ATPG 与桥接故障的精确/贪心集合覆盖抽到私有 `coverage` 模块，
  `TestPattern` 抽到 `pattern` 模块；`bridge` 不再直接调用 `atpg` 的私有实现，
  两套覆盖策略不再各写一份。公开 API 路径保持不变（`atpg::TestPattern` / crate 根导出）。
- 解析器在构造期扣预算：右结合蕴含链改为迭代收集再右折，扁平二元链按实际 AST 深度拒绝；
  新增输入字节上限（1 MiB）与节点预算错误；`Parser::parse_with_limits` 可指定预算。
- `Evaluator::assignment_count` / `chunk_planes` / `evaluate` 改为可失败（`Result`），
  `3^n` 用 checked 计算，新增 `Limits::max_rows` 与 `evaluate_within`。
- `trit_eval::{truth_table, equivalent}`、`trit_belnap::{table, equivalent}`、
  `Circuit::combination_count` 改为返回 `Result`；`analyze` 在 `3^n` 循环前拒绝 >16 个主输入。
- `TriVec` 的 `PartialEq/Eq` 改为按值比较（全零 unknown 平面等同 `None`）；写入清除最后一个
  `Unknown` 时规范化平面；新增 `try_from_binary` / `try_get` / `try_set` / `try_word`。
- `BitPlane` 的 `with_bit` / `bit` 明确为环绕语义，新增 `checked_with_bit` / `checked_bit` /
  `TriBit::checked_get`。
- `Ternary::{is_false,is_true}` 文档改为精确匹配（`X` 两者皆假）；新增 `Expr::try_var` 拒绝
  保留常量 token/非法标识符，`Display` 不再暗示任意变量可无损往返。
- 赋值编号：新增 `try_assignment_index` / `try_decode_assignment`（重复变量、超出 `3^n` 域、
  u64 溢出可区分）；编码不再因末位多余的 `3^n` 计算而过度拒绝。
- 策略：展开时按节点/深度预算（`ExpandBudget` / `DefinitionDepth`），完整定义图（含未引用环）
  先预检；`binary` 只允许原始变量，定义名拒绝保留 token，重复 binary 报错；
  上层错误携带 `LimitError` / `SymbolicError` / `BddError`，不再压成字符串。
- BDD 预算明确为软限额（每次运算返回后检查，峰值可超）；新增 `Quantified::try_is_valid` /
  `try_counterexample`；README 说明硬隔离需进程/worker。
- 策略反例文档改为“完整赋值模型，不做最小化”。
- `CellLibrary.cells` 的值类型改为 `CellTiming`（`Delay(u32)` 或 `Arcs { delay, arcs }`）；
  `TimingModel::from_json` 返回 `TimingModelError`，并做键归一化与弧数校验。

### Fixed

- 评审修复（第一批）：Verilog 括号倒置不再 panic；多输入 NAND/NOR 改为“先合并再反相”；
  XNOR 不再双驱动；临时信号名全模块唯一；强加 `Xor` 导出 Verilog 明确拒绝；
  `check` 无法执行覆盖率检查且用户指定阈值时 FAIL；单元库键规范化并拒绝重复；
  时序/映射累计改用 u64 检查，溢出返回错误；ATPG X 位改为联合填充验证；
  `minimum_cover` 预算耗尽不再宣称最优；`decode_binary` 超过 64 输入返回错误。

### Added

- ATPG X 合并压缩：两个向量若存在一种填充能覆盖“删掉它们后会失去”的唯一故障，就合成一个；
  `inputs` 仍给出具体 0/1 填充，CSV 导出即用该填充。
- `AtpgReport::x_coverage`（含 X 向量覆盖的可测故障比例）与 `merged`（压缩省下的向量数）；
  表格、JSON、WASM 同步输出。
- 多比特 Verilog 子集：`input/output [N:0]` 向量端口按位展开为 `a[3]`… 单比特网；
  支持位选 `a[3]`、拼接 `{a, b}`、等宽逐位向量赋值 `assign y = a & b;`，
  导出时按连续位重新分组为向量端口。只支持 `[N:0]` 组合逻辑；拒绝 `[0:N]`、复制语法、
  位宽不匹配、非连续向量位。CLI `netlist --from verilog --to verilog` 可往返。
- 桥接故障 ATPG：`BridgePair` / `BridgeMode`（wired-AND、wired-OR）→ `generate_bridge_tests`，
  在二进制向量上判定短路可测性并给出覆盖向量；CLI `trit bridge` 支持 `--pairs`/`--max-pairs`/JSON。
  空列表与未知网络直接报错，规模超限拒绝；逻辑级模型，不建模模拟/布局效应。
- Liberty-lite 引脚弧：`TimingModel.arcs`（按 `A1`/`A2` → `Y`）与 `CellLibrary` 的
  `{"delay": N, "arcs": [...]}` 写法；`trit timing` / `check` / `map` 按输入引脚弧计算到达时间，
  慢弧会改变映射选实现。键大小写归一化；未知门、规范化重复、弧数与元数不符都报错。
- 复审测试缺口（§3.3）：`trit-core/tests/structure.rs` 用 proptest 生成不同形状的 AST，
  验证 `to_infix → parse` 的结构/深度/节点数守恒、扁平链与右结合蕴含链的深度边界、
  任意文本不 panic；`trit-policy` 新增展开预算精确性/深度单测与稳定 smoke。
- fuzz 目标补到 8 个：新增 `expr`（解析往返）、`policy`（小策略验证）、`netlist_json`
  （JSON 往返 + 坏电路导出）；`fuzz/Cargo.toml` 的 `trit-circuit` 依赖路径修正为
  `../crates/trit-circuit`。
- ATPG 端到端回归：用 `generate_tests` 实际产出的覆盖向量验证 don't-care 的每个联合填充
  仍检出故障，补上报告 §3.1 指出的“只证明 helper”缺口。
- AIGER ASCII 子集读写：`parse_aiger` / `to_aiger`（`L = 0` 组合逻辑，AND + 取反编码）；
  CLI `netlist --from/--to aiger`；0/1 激励上的往返等价。
- BLIF 子集读写：`parse_blif` / `to_blif`（`.model/.inputs/.outputs/.names`，拒绝 `.latch`）；
  CLI `netlist --from blif` / `--to blif`；往返等价在 0/1 激励上验证。
- Verilog `assign` 支持 `^` / `~^` / `^~`、括号与常量字面量，按 Verilog 优先级解析；
  `^` 映射为经典异或（`XorClassic`），不是强加三值 `Xor`。
- 负载感知时序：`TimingModel.load_delay`（每个扇出追加延迟）进入 `analyze_timing` / `critical_paths`；
  `to_cells_with_load` 在选实现时按扇出计负载；CLI `timing` / `check` / `map --load-delay`。
- fuzz：`fuzz/` 下 cargo-fuzz 目标（netlist / Verilog / ATPG）+ CI 可跑的稳定 smoke；
  `scripts/bench.sh` 与 `trit-circuit` 的 `core` bench（解析/时序/映射/ATPG）。

## [0.8.0] - 2026-10-22

芯片侧能力的一批新入口：结构化 Verilog、STA-lite、技术映射（NAND-only 与时序驱动）、
设计检查流水线、X-aware ATPG；三值语义不变。

### Added

- 时序驱动技术映射：`CellLibrary` + `to_cells`，每门在直接单元与 NAND 展开间按到达时间选实现
  （最长路径 DP，关键路径最优）；`MapStrategy::Area` 优先单元数。CLI `map --cells` / `--area-first`。
- `trit atpg --format csv`：`pattern,<输入…>,covered`，便于导出给外部仿真器。
- `trit_circuit::netlist`：`parse_netlist` / `to_netlist` 从 CLI 下沉到库（可往返）。
- WASM `atpg_js(netlist, algebra)`：浏览器里直接跑 ATPG，返回 JSON。
- `satisfiable_bdd_with_order` / `premise_counterexample_bdd_with_order`，策略验证 `--bdd-order`。
- 网表 JSON 互转：`trit_circuit::netlist::{to_json, from_json}` 与 CLI `trit netlist`。
- `analyze_faults`：ATPG 不再做 `3^n` 输出域枚举；全向量搜索收紧到 ≤8 个主输入。
- 索引化仿真器（`Simulator`）：故障分析/覆盖矩阵不再逐向量建 `BTreeMap`。
- 结构化 Verilog 子集：`parse_verilog` / `to_verilog`，CLI `netlist --from verilog --to verilog`。
- 新增 `GateKind::XorClassic`（真实布尔异或，X 传播）：网表 `XOR2`，Verilog `xor` 原语，NAND 四门映射。
- `trit map`：降到 NAND + 常量；三值强加 `Xor` 因缺 X 检测单元明确拒绝。
- Verilog `assign` 里的 `^` 仍拒绝（请用 `xor` 原语）。
- `trit check`：结构 + 时序 + X 传播 + ATPG 覆盖率，`--clock`/`--min-coverage` 失败即退出 1。
- ATPG X don't-care：每个向量标出可任意填 0/1 的输入位（`dont_care` / `dont_care_bits`）。
- STA-lite：`analyze_timing` / `critical_paths` 与 `trit timing`（required/slack、违例、top-N 路径）；
  `TimingModel` 支持按门类型延迟与 JSON 库。
- `circuit` / `atpg` 支持 `--from text|json|verilog`。
- `BddRequest`（顺序 + 预算）与 `*_with` 系列 API；CLI `equiv/quantify/verify --bdd-max-nodes`。
- `verify --bdd-order best`：四种排序取断言 BDD 节点总数最少者。
- ATPG 随机电路属性测试：每个向量必须真的检出它声称覆盖的故障。

## [0.7.0] - 2026-10-22

ATPG 与 BDD 的一批新能力；`Fault` 结构体有破坏性变更。

### Added

- `trit atpg <netlist>` 与 `trit_circuit::generate_tests`：门引脚 stuck-at 的测试向量生成
  （贪心集合覆盖）+ 覆盖率报告（table / JSON）。
- `AtpgReport::by_gate_kind`：覆盖率按门类型拆分；`exhaustive` 标记是否做了全 `2^n` 搜索；
  `optimal` 标记是否为精确最小覆盖（故障 ≤ 64、向量 ≤ 256 时用 DFS + 下界剪枝）。
- `Fault::witness`（首个二进制区分向量）、`Fault::reason`（`redundant` / `unobserved` / `masked`）
  与 `Circuit::decode_binary`；`trit circuit` 同步输出原因。
- `VarOrder`（appearance / reverse / frequency / frequency-asc）、`order_variables`、
  `equivalent_bdd_with_order`、`equivalent_bdd_best`、`quantify_bdd_with_order`、`quantify_bdd_best`；
  CLI `equiv --bdd-order` 与 `quantify --bdd-order`。
- `BddLimits`（默认 100 万节点/单个 BDD）与 `equivalent_bdd_with_limits`；超限返回
  `BddError::BudgetExceeded`，所有 BDD 构造点都做 O(1) 检查。

### Changed（破坏性）

- `Fault` 新增 `witness` 与 `reason` 字段：用结构体字面量构造 `Fault` 的代码需要补字段。
- stuck-at 可测性判定改用 `2^n` 二进制测试向量；`X` 输入不是物理测试向量，`analyze` 的
  `observable` 与 ATPG 口径一致。
- 主输入超过 16 时故障分析返回 `CircuitError::TooManyInputs`。

## [0.6.0] - 2026-10-22

### Added

- `trit-core::Limits` + `check_expr` / `check_vars`：库级统一预算（深度 / 节点 / 枚举变量数）。
- `trit-eval`：`eval_within` / `truth_table_within` / `equivalent_within`。
- SAT、BDD、策略入口先做深度/节点检查，超限返回 `Limit` 错误；CLI 与 WASM 共用同一套预算。
- `scripts/mutation_check.py`：12 条关键规则的变异门（12/12 被抓）；新增每周 CI。

### Fixed

- 变异门发现 `strong_and` / `strong_add` 的 K3 断言过弱（只测了 `X⊗X` 与 `1⊗1`），
  补上 `1⊗0 = 0`、`0⊗1 = 0` 的固定用例。

## [0.5.0] - 2026-10-22

### Changed（破坏性）

- `CircuitReport::untestable_faults` 替换为 `faults: Vec<Fault>`：逐**门引脚**、逐极性（SA-0/SA-1）。
  `trit circuit` 的 JSON 字段同步为 `faults`（含 `input_index` / `stuck_at` / `observable`）。

### Added

- `trit-core`：解析嵌套上限 256（`ParseError::TooDeep`）。
- CLI 入口规模护栏：`table` / REPL 最多 10 个变量，网表分析最多 10 个主输入。

### Fixed

- 故障注入从整条 net 改为 gate-pin：多扇出不再串扰，SA-0 / SA-1 分开报告。
- `TriVec::from_ternary` / `and_assign` / `or_assign` 的纯二值路径不再分配 Unknown 临时平面。
- GitHub Action 全部固定到 commit SHA（checkout / rust-toolchain / rust-cache / artifact / gh-release），
  MSRV 1.88 同样固定。
- 文档：DESIGN 路线补 v0.5；CONTRIBUTING 的 `tla-core` 路径改为 `trit-core` / `trit-eval`；
  `bulk_bench` 把缓冲区分配移出 move-only 计时；README 明确双导轨只是进程内表示，不是字节协议。

## [0.4.2] - 2026-10-22

### Fixed

- `trit-circuit`：`analyze` / `propagate` / 故障模拟改用真正的拓扑序（此前把全部门输出预置为已解析，
  等于按声明顺序求值）；主输出必须有驱动。
- `trit-eval`：修正三条不保真化简（`a | (a | b)`、K3 `a ⊕ a`、K3/B3 `a ≡ a`）；
  `semantically_equal` 改用真实 `3^n` 等价，不再比较变量顺序敏感的 64 位指纹。
- `trit-bdd`：`is_valid` 相对合法自由变量域判定；`satisfiable_bdd` 与合法域相交，不再把非法导轨 (1,1)
  当成见证；新增 `premise_counterexample_bdd`。
- `trit-policy`：`assumptions` 按“前提确定为 True”过滤（SAT/BDD 新增 `premise_counterexample*`），
  不再用三值 `premise ⇒ assertion` 恒真替代；schema 拒绝未知字段；空断言不再静默通过。
- `trit-core`：`TriVec::from_binary` 规范化多余字与尾部 padding；`TriBit` 的 B3 或不再产生禁止的 `(1,1)`。
- `trit-cli`：CSV/Markdown 每个变量独立成列（此前整行拼成一格、表头拆两行）；REPL `:algebra` 真正切换语义；
  `simplify` 若结果不等价则非零退出，不再 fail-open。
- `action`：`policy` / `engine` 经 env 传入并校验 engine 白名单，不再把输入拼进 shell 脚本。

## [0.4.1] - 2026-10-22

### Fixed

- `trit-sat` / `trit-bdd` 的二值快速路径把 `⊕` 编成经典异或，与解释器不一致：K3/B3 的 `⊕` 在 `0/1` 上是 `∧`，
  Ł3 上是 `∨`。常量（`1 ^ 1`）与 `--binary` 变量都会触发，例如 `trit equiv --symbolic "1 ^ 1" "1"` 误报不等价。
  SAT 新增 `binary_strong_add`，BDD 的二值分支按代数选 `∧`/`∨`，并加回归测试。
- 新增 `trit-sat` 属性测试：随机公式上 SAT 与 `3^n` 穷举逐例一致，且 SAT 给出的反例必须在解释器下区分两边。

## [0.4.0] - 2026-10-22

### Added

- `trit-wasm` + `playground/`：浏览器里跑求值、三值真值表、等价与 Belnap 四值（wasm-bindgen，`--target web`）。
- `trit-belnap`：Belnap 四值 `T/F/B/N` 的 opt-in 语义（双轨 `(t,f)`、`∧/∨/¬/⇒/⇔`、
  4^n 真值表与逐点等价）；`trit belnap eval|table|equiv`；`sansheng` 再导出。
- 网表指令 `const <0|1|X> <out>` 与 `buf <in> <out>`；`examples/x_mask.net` 演示 `X & 0` / `X | 1` 遮蔽。
- 网表校验：同一信号多驱动（含“既是主输入又被门驱动”）与重复主输入分别报
  `MultipleDrivers` / `DuplicateInput`。
- `trit_circuit::propagate` 与 `trit circuit --assign`：给定一条含 `X` 的主输入向量，单遍拓扑传播，
  报告每根信号取值、主输出上的 `X` 来源，以及被遮蔽（输入含 `X`、输出确定）的门；不枚举 `3^n`。
- `trit_bdd::quantify_bdd` 与 `trit quantify`：三值存在/全称量化（`exists` / `forall`），
  量化域是 trit（`{0,1,X}`），可用 `--binary` 收窄到 `{0,1}`；提供自由变量上的见证/反例与 `--json`。
- `sansheng` 再导出 `Quantifier` / `Quantified` / `quantify_bdd`。

### Fixed

- `Gate::constant` 不再把自己的输出当输入，避免 Const 门被判成组合环。

## [0.3.2] - 2026-10-22

### Added

- `trit verify` 策略支持 `assumptions`：先检查前提可满足，再检查 `assumptions ⇒ assertion` 恒真；
  前提不一致返回 `InconsistentAssumptions`。
- `trit_sat::satisfiable` / `trit_bdd::satisfiable_bdd`：返回可满足见证。

## [0.3.1] - 2026-10-22

### Changed

- Release 产物扩到三平台：`trit-linux-x86_64.tar.gz`、`trit-windows-x86_64.zip`、
  `trit-macos-aarch64.tar.gz`；发布改为 build 矩阵 + 单次 publish，避免并发建 release。

## [0.3.0] - 2026-10-22

### Added

- `trit-core`：`TriVec` 位切片三值向量与 `TriBit::from_binary` / `as_binary`；二进制是
  `unknowns` 缺失的零拷贝视图（1M 元素打包 0.65 ms、K3 AND 0.033 ms）。
- `trit-sat` 二值快速路径：`--binary` / `--binary-all`，纯二值子图走经典 CNF
  （100 变量链子句 3866→598，0.028→0.0147 s）；`--stats` 打印编码规模。
- 充分性反例最小化：`minimal_counterexample` / `--minimize`，对偶 `a==b` 检查保证未列出的变量任取仍区分。
- `trit-bdd`：canonical BDD 等价引擎与 CLI `--bdd`；`--stats` 打印差集节点数。
- `trit-policy` + `trit verify`：JSON 决策表、定义展开、全合法赋值断言检查；失败退出码 1 并给最小反例。
- `action/action.yml`：可复用的 `trit verify` GitHub Action。

### Changed

- 仓库由 `ternary-logic-analyzer` 更名 `trit`，拆成 6 个 crate 的 workspace。
- `EquivalenceResult` 新增 `counterexample_assignment`；编号超出 `u64` 时 `counterexample=None`
  （100 变量不再溢出）。

### Fixed

- Release 工作流打包的二进制名由 `tla` 修正为 `trit`。
