# trit-viz

`trit-viz` 是 `trit-ui` 之上的实验层 3D 科学可视化内核（L2 算法库，`publish = false`）。默认不引入第三方渲染/解析依赖，写文件统一走仓内 `trit-fsguard` 输出闸门，禁止 unsafe；CPU 参考光栅输出与 `trit-ui` 相同的行主序预乘 RGBA8，可直接叠加 2D HUD，并提供科学绘图、渲染质量选项和体数据/网格文件能力。

## 最小示例

```rust
use trit_viz::{Camera, PointBatch, Scene3D};

let camera = Camera::orthographic(
    [0.0, 0.0, 5.0],
    [0.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    1.0,
    0.1,
    20.0,
)?;
let mut scene = Scene3D::new(160, 120, camera)?;
scene.add_points(PointBatch::uniform(&[[0.0, 0.0, 0.0]], [255, 0, 0, 255], 1));
let image = scene.render_cpu()?;
assert_eq!(image.pixel(79, 59), Some([255, 0, 0, 255]));
# Ok::<(), Box<dyn std::error::Error>>(())
```

在仓库根目录运行：

```sh
cargo run -p trit-viz --example headless3d
cargo run -p trit-viz --example plot3d
cargo run -p trit-viz --example plot3d -- plot3d.ppm
cargo run -p trit-viz --example publication
cargo run -p trit-viz --example font_sheet
cargo run -p trit-viz --example curves -- curves.png curves-log.png
cargo run -p trit-viz --example chart -- chart.png histogram.png
cargo run -p trit-viz --example heatmap -- heatmap.png figure.png
cargo run -p trit-viz --example figure_layout -- figure_layout.png
cargo run -p trit-viz --example plot_pack
cargo run -p trit-viz --example volume -- volume.png
cargo run -p trit-viz --example surface3d -- surface3d.png
cargo run -p trit-viz --example slices -- slices.png
cargo run -p trit-viz --example slice_plane -- slice_plane.png
cargo run -p trit-viz --example mesh_export -- mesh
cargo run -p trit-viz --example gif_animation -- animation.gif
cargo run -p trit-viz --example bench_viz
cargo test -p trit-viz
cargo clippy -p trit-viz --all-targets -- -D warnings
```

`headless3d` 绘制三维散点、手工坐标轴和参数曲面；`plot3d` 演示坐标轴网格、标量色图、色条、图例与 2×2 超采样抗锯齿。两个示例不传输出路径时只打印尺寸、像素校验和与图元计数；传入 PPM 路径时要求文件尚不存在。`publication` 渲染带真实字体标注、法线与光照、plasma 色图、色条和图例的 640×480 曲面并输出 PNG/BMP；`font_sheet` 输出包含拉丁、重音、希腊字母、CJK、换行和对齐的字体样张；`curves` 演示 `Plot1D` 的多序列折线、散点误差棒、图例和对数轴并输出 PNG；`chart` 演示 `Chart` 的阴影带、右侧双纵轴、次刻度与文本/箭头注释，以及 `BarSeries::histogram` 直方图并输出 PNG；`heatmap` 演示 `Heatmap` 热力图、色条与 `Figure` 多子图排版并输出 PNG；`figure_layout` 演示 `FigureCell` 跨行跨列与不等宽/不等高行列权重并输出 PNG；`volume` 演示 `Plot3D` 直接体渲染、等值面叠加、体梯度光照、色条、图例与真实字体三维坐标轴并输出 PNG；`surface3d` 演示 `Surface3D` 规则网格曲面、自动坐标轴、光照、色条与图例并输出 PNG；`slices` 演示体数据正交三切片、自动坐标轴、光照、色条与图例并输出 PNG；`slice_plane` 演示任意方向斜切面、包围盒裁剪、自动坐标轴、光照、色条与图例并输出 PNG；`mesh_export` 用 `Surface3D` 生成 sinc 曲面网格，传入路径前缀时写出 `.obj`、`.stl` 和小端二进制 `.ply`；`gif_animation` 用 `Heatmap` 生成 24 帧行波热力图，演示 `encode_gif`/`write_gif` 的 GIF89a 动画导出（420×320、每帧 6 厘秒、无限循环）并写出 GIF；`plot_pack` 演示 `Heatmap` 的 `ContourLayer` / `QuiverLayer` / `StreamlineLayer` 图层、横向 `BoxSeries` / `ViolinSeries` 分布图与散点叠加、`Plot1D`/`Chart`/`Heatmap`/`Figure` 的 SVG 导出，以及 `ContourSeries` / `ErrorBandSeries` / `StepSeries` 叠加图层，并写出 PNG 与 SVG；`bench_viz` 输出大网格、2× 超采样和 128³ 等值面的构建与渲染耗时。

## 坐标与相机

- 右手坐标系；相机位于 `eye`，看向 `target`，观察方向是相机空间的 `-Z`，上方向由 `up` 消歧。
- 近、远裁剪面参数 `near`、`far` 都是沿视线方向的正距离，要求 `0 < near < far`。
- `Projection::Orthographic` 用 `half_height` 指定视口半高，横向范围按宽高比换算。
- `Projection::Perspective` 用垂直视场角 `fov_y_deg`（度）。
- 投影后的 NDC：x、y 位于 `[-1, 1]`，z 位于 `[0, 1]`，其中 0 是近裁剪面、1 是远裁剪面。
- 变换、裁剪与深度插值全部使用 `f64`；屏幕光栅按整数像素中心采样，像素坐标原点在左上角。
- `CameraRig` 提供环绕交互：`orbit` 叠加偏航/俯仰，`zoom` 调整正交半高或透视距离，`pan` 在屏幕平面平移目标点；俯仰限制在 `(-90°, 90°)`。

## 图元与渲染

`Scene3D` 保存宽、高、相机、背景色以及三类批次：

| 类型 | 内容 | 绘制规则 |
| --- | --- | --- |
| `PointBatch` | 顶点池与统一半径（像素） | 屏幕圆盘；像素中心到投影点的距离不大于半径即覆盖 |
| `LineBatch` | 顶点池、成对索引、线宽（像素） | 屏幕胶囊；像素中心到线段的距离不大于半线宽即覆盖，深度与颜色沿屏幕参数插值 |
| `Mesh` | 顶点池、每三个一组的索引 | 不做背面剔除；齐次裁剪后扇形三角化，用 z-buffer 与重心插值 |

所有顶点颜色是直通 RGBA8，输出是预乘 RGBA8。不透明图元直接写 z-buffer；半透明图元先收集为逐像素片元，再按像素分组、按深度从远到近排序并合成，因此透明物体顺序与绘制顺序无关，也不会遮挡不透明物体。半透明片元不写 z-buffer；每个片元占一条记录，特大透明网格应控制规模。

`Scene3D::render_cpu` 保持默认行为：单采样、不剔除背面。需要质量选项时使用 `RenderOptions`：

```rust
use trit_viz::{Antialias, RenderOptions};
# use trit_viz::{Camera, Scene3D};
# let camera = Camera::orthographic(
#     [0.0, 0.0, 5.0], [0.0, 0.0, 0.0], [0.0, 1.0, 0.0], 1.0, 0.1, 20.0,
# )?;
# let scene = Scene3D::new(160, 120, camera)?;
let options = RenderOptions::new()
    .with_antialias(Antialias::Supersample2)
    .with_backface_culling(true);
let image = options.render(&scene)?;
# Ok::<(), Box<dyn std::error::Error>>(())
```

`Antialias::Supersample2` 按 2×2 超采样后对预乘 RGBA8 做箱式下采样；背面剔除按顶点逆时针绕序判定，正交相机用视线方向、透视相机用片元到视点方向。`RenderOptions::render_with_frame` 可再把同尺寸 `trit_ui::Frame` 合成到图像上。

裁剪在齐次空间完成：对 `x ± w`、`y ± w`、`z`、`w - z` 六个半空间逐面裁剪；线段用端点区间裁剪，三角形用 Sutherland–Hodgman 生成多边形后扇形三角化。相机或任意顶点含 NaN/无穷大返回 `Error::NonFinite`；索引越界、索引数不是跨度整数倍、零尺寸或超过 `MAX_PIXELS` 分别返回对应错误。

## 科学绘图

- `ColorMap` 提供 `viridis`、`coolwarm`、`grayscale` 和自定义色标；`sample(t)` 把 `t` 夹到 `[0, 1]` 并在色标间线性插值。
- `Axes3D` 根据包围盒生成三条坐标轴、盒状边框、三面背景网格和刻度短线；`tick_values` 返回线性刻度，`lines` 生成 `LineBatch`。
- `Axes3D::overlay` 把刻度和轴标题投影成 `trit_ui::Frame` 上的 3×5 ASCII 文字层，视口外的点自动跳过。
- `paint_colorbar` 绘制竖直色条和三档刻度，`paint_legend` 绘制图例底板、色块和标签，`paint_text` 可绘制任意 ASCII 说明文字。
- `composite_frame` 把显示列表光栅化后 source-over 到已有 `Image`；`RenderOptions::render_with_frame` 把渲染与叠加合成一步完成。

## 体数据与网格文件

`Volume` 保存规则网格标量场（`dims`、`values`、`origin`、`spacing`）：

- `slice(axis, index, &map)` 提取垂直 X/Y/Z 轴的切片三角网格，顶点颜色由标量值经色图映射；`slice_at(axis, position, &map)` 在世界坐标处提取切片并沿法向轴线性插值，`slice_at_range` 可显式指定值域，`world_bounds` 返回世界坐标包围盒。
- `isosurface(level, &map)` 用 marching tetrahedra 提取等值面；每个立方体拆成 6 个四面体，避免 Marching Cubes 的歧义面，并按网格边去重顶点。

网格文件接口支持读取与导出：

- `parse_obj` / `read_obj` / `encode_obj` / `write_obj`：读取 `v` 与 `f`，支持多边形扇形三角化、负索引、`v/vt/vn` 索引写法和可选顶点色，忽略材质、法线与纹理语句；导出写入 `f64` 顶点坐标、归一化 RGB 顶点色与三角形 `f` 面。
- `parse_ply` / `read_ply`：读取 ASCII PLY 的 `x/y/z`、可选 `red/green/blue` 颜色和多边形面；拒绝二进制 PLY 与不支持的元素。
- `parse_ply_binary` / `read_ply_binary` / `encode_ply_binary` / `write_ply_binary`：读写小端二进制 PLY（`float x/y/z`、`uchar red/green/blue` 与三角面索引列表）。
- `parse_stl` / `read_stl` / `encode_stl_binary` / `write_stl` / `encode_stl_ascii` / `write_stl_ascii`：解析 ASCII/二进制 STL；导出二进制（写入几何法线）或 ASCII STL，STL 不保存顶点颜色。

数据解析、体数据和绘图参数错误使用 `DataError`；输入必须有限，`Volume` 每轴至少 2 个采样点，`Axes3D` 每轴刻度区间为 1 到 32。

## 发布级扩展

`trit_viz::ext::advanced` 提供面向论文和报告的发布级能力，默认不引入外部渲染/解析依赖（写文件经由 `trit-fsguard` 闸门）：

- **真实字体与排版**：`Font::parse` 读取零依赖 TrueType（`glyf` 简单/复合字形、`cmap` format 4/12），拒绝 OTTO/CFF/TTC；`TextStyle`、`measure_text`、`wrap_text` 和 `draw_text` 支持 UTF-8、4×4 子像素覆盖率、换行与左/中/右对齐；`axes_labels`、`draw_axes_labels`、`draw_colorbar` 和 `draw_legend` 负责标题、刻度自动避让和色条/图例排版。
- **法线与光照**：`Lighting` 提供方向光、环境光、漫反射和双面照明；`vertex_normals`、`face_normals` 与 `shade_mesh` 支持平滑或平面着色，`VolumeShading::shaded_isosurface` 为体数据等值面补光照。
- **裁剪与交互**：`ClipPlane` 与 `clip_scene` 裁剪点、线段和三角形；`CameraController` 把指针拖拽、滚轮、预设视角（`ViewPreset`）、键盘和正交/透视切换映射到 `CameraRig`；`FeatureGate` 组合相机、渲染选项、裁剪平面与坐标轴标注，提供发布级渲染入口。
- **数据与导出**：`ColorMapPreset` 增加 `plasma`、`inferno`、`magma`、`turbo`（连同 `viridis`、`coolwarm`、`grayscale` 共七种），`color_map_from_name` 支持按名称查找；`contour_segments`、`contour_line_batch`、`quiver` 和 `streamlines` 生成等值线、向量杆和流线；`parse_csv_matrix` 读取数值 CSV；`parse_npy` / `read_npy` 零依赖读取 `.npy` 1.0/2.0/3.0（`f4/f8`、`i1/i2/i4/i8`、`u1/u2/u4/u8`、`b1`，支持大小端与 Fortran 转 C 行主序）；`parse_ply_binary` 与 `parse_stl` 支持小端二进制 PLY 和 ASCII/二进制 STL；`encode_obj` / `write_obj`、`encode_ply_binary` / `write_ply_binary` 与 `encode_stl_binary` / `encode_stl_ascii` / `write_stl` / `write_stl_ascii` 导出 OBJ、小端二进制 PLY 和 ASCII/二进制 STL 网格；`encode_png` / `write_png` 输出零依赖 RGBA8 PNG（stored deflate），`encode_bmp` / `write_bmp` 输出 24 位 BMP；`encode_gif` / `write_gif` 输出无限循环 GIF89a 动画，支持每帧 `delay_cs` 延迟、`alpha < 128` 透明、精确颜色直方图中位切分全局调色板（最多 255 种不透明色）与 8 位 LZW 压缩；`SvgScene` / `SvgElement` 提供独立矢量场景元素，`encode_svg` / `write_svg` 输出零依赖 SVG，文本经 TrueType 轮廓转为路径。
- **1D 曲线图**：`CurveSeries` 与 `Plot1D` 支持多序列折线/散点、对称 x/y 误差棒、自动或显式坐标范围、线性与 Log10 坐标轴、自动刻度、网格、标题/轴标签、图例和 NaN/Inf 断线，输出预乘 RGBA8 `Image`。
- **出版级 1D/2D 图表**：`Chart` 在 `Plot1D` 之上增加 `BarSeries` 柱状图/等宽频数直方图（`BarSeries::histogram`，可设基线与半透明填充）、`BandSeries` 折线阴影带（`fill_between`，支持 NaN/Inf 断开）、`SecondaryAxis` 右侧双纵轴（线性/Log10 与显式范围）、次刻度（`with_minor_ticks`）以及 `ChartAnnotation` 文本/箭头注释；柱、带、主曲线与次轴曲线按图层顺序合成，自动图例覆盖所有带标签图层，并校验非有限值、柱宽/基线、对数轴正值与阴影带上下界；`BoxSeries` 与 `ViolinSeries`（`with_box` / `with_violin`）增加 Tukey 箱线图与高斯核密度小提琴图，支持 `DistributionOrientation` 横向分布、数值/类别轴对数坐标与 `with_points` 确定性散点叠加；`ContourSeries`（`with_contour`）、`ErrorBandSeries`（`with_error_band`）与 `StepSeries` / `StepStyle`（`with_step`）增加等值线、误差带与阶梯线图层，`Chart::to_svg` 导出含全部图层的矢量 SVG 场景。
- **2D 热力图与子图**：`Heatmap` 从矩阵或二维 `.npy` 渲染伪彩色热力图，支持自动/显式值域、矩阵索引或物理 `extent` 坐标、自动刻度、七种色图、右侧色条、标题/轴标签与 NaN/Inf 缺测背景；`Figure` / `FigurePanel` 把 `Plot1D` 与 `Heatmap` 排成多子图网格，支持整图标题、间距与 `(a)`/`(b)` 角标；`FigureCell` 按显式行列位置和跨行/跨列放置面板，未显式放置的面板自动填入首个空位，`with_col_weights` / `with_row_weights` 按正有限相对权重分配列宽与行高；`QuiverLayer` 与 `StreamlineLayer`（`with_quiver` / `with_streamlines`）在热力图上叠加规则抽样箭头和双线性插值流线，`ContourLayer`（`with_contour` / `with_contours`）以 marching squares 叠加等值线，`HeatmapLayer` 统一图层类型；`Plot1D::to_svg`、`Heatmap::to_svg` 与 `Figure::to_svg` 补齐矢量导出（热力图按单元格输出矩形、色条分段与图层线段，文本转轮廓路径；`Figure` 面板支持曲线与热力图，含 `Plot3D` 面板时报错）。
- **3D 曲面与数据系列**：`Surface3D` 由 `x`/`y` 坐标向量和行主序高度矩阵构造规则网格曲面，坐标映射为世界 X/Z、高度映射为世界 Y；`from_fn` 按矩形区域采样闭包生成网格，`from_npy` 读取二维 `.npy` 高度矩阵；`with_color_map`/`with_range` 控制高度着色，`bounds` 返回世界包围盒，`mesh` 生成朝上的色图三角网格。`Plot3D::with_surface` 加入曲面并同步色图/色条值域，`with_points` 与 `with_curve` 添加三维散点和折线，`with_auto_axes` 按几何与体数据并集包围盒生成带 5% 边距的 `Axes3D`。
- **直接体渲染与高层 3D 绘图**：`Volume::from_npy` / `from_npy_file` 读取三维 `.npy`，`parse_nrrd` / `read_nrrd` 读取三维 NRRD（`raw`/`ascii`、`uchar/int8/ushort/short/uint/int/float/double`、大小端、`origin`、`spacings` 与轴对齐 `space directions`）；`TransferFunction` / `TransferPoint` 定义分段线性颜色与不透明度，`VolumeRenderOptions` 组合 `VolumeRenderMode::Composite`（前向不透明度积分，按步长归一化保持透明积分稳定）或 `MaxIntensity`（MIP）、值域、步长、`Lighting` 体梯度光照、`IsosurfaceOverlay` 等值面叠加（12 次二分细化）与 `ClipPlane`，由 `Volume::render_dvr` 光线步进渲染并遵守相机近远裁剪面；`Plot3D` 把相机、`Axes3D`、体渲染、色图/色条、图例、光照、裁剪与 TrueType 排版合为一个入口，`Axes3D::draw_labels` 提供真实字体三维刻度/轴标题标注，`Figure` / `FigurePanel::plot3d` 支持 3D 面板。
- **体数据切片与正交三切片**：`Volume::world_bounds` 返回世界坐标包围盒，`Volume::slice_at` / `slice_at_range` 在任意世界坐标提取轴向切片（采样点间线性插值，可显式值域）；`VolumeSlice` 描述切片轴与世界位置并提供 `mesh` 生成切片网格，`Plot3D::with_slice` / `with_orthoslices` 按调用时的色图与值域把切片网格加入场景并自动开启色条，`with_volume_rendering(false)` 使用 `VolumeRenderMode::Disabled` 关闭体渲染、仅显示切片而保留体数据用于自动坐标轴。
- **任意斜切面**：`SlicePlane` 定义任意世界平面（`origin` + 归一化 `normal`），`SlicePlane::mesh` 计算平面与体数据包围盒的相交多边形并用三线性采样生成带色图的裁剪网格，`Volume::slice_plane` / `slice_plane_range` 与 `Plot3D::with_slice_plane` 提供高层入口；平面只擦到边/角或完全在体数据外时报错。

## 与 2D HUD 合成

`Scene3D::render_cpu_with_hud(&mut trit_ui::Ui)` 先渲染 3D，再取 `Ui::frame()` 经 `trit_ui::rasterize` 得到预乘图层，用 `Image::composite_over` 做逐像素 source-over。UI 视口尺寸必须与场景宽度、高度一致。`Image::composite_over` 也接受任意同尺寸预乘 RGBA8 图层；`composite_frame` 对独立 `Frame` 做同样的事。

## 边界

当前版本仍只实现 CPU 参考路径：没有纹理、阴影和原生 GPU 后端；可选 wgpu 3D 管线留待有原生 GPU 后端的场景，并且需要按真实 GPU 结果单独验证。TrueType 支持 `glyf` 轮廓的简单/复合字形，不支持 CFF/OTTO/TTC、彩色字体或位图字体；光照是 Lambert 漫反射加环境光，没有 PBR 材质或半球光。旧接口的 3×5 ASCII 文字层仍保留，新排版 API 使用真实字体位图；透明合成仍采用逐片元列表，适合正确性参考和小规模科学图，不是高性能透明引擎；等值面使用 marching tetrahedra 而非经典 Marching Cubes 查表；PLY 支持 ASCII 与小端二进制顶点色，OBJ 不导入材质和纹理；网格导出时 STL 与二进制 PLY 把坐标收窄到 `f32`，STL 不保存顶点颜色，OBJ/PLY 不写入 alpha 通道。网格使用逐三角形 CPU 循环，定位是正确性参考和小规模科学图，不是高性能引擎；`.npy` 仅支持数值标量类型（不含复数、字符串、结构化/对象 dtype 或压缩 `.npz`）；1D 曲线图为静态 CPU 图，误差棒只支持对称误差，不含交互缩放或平移；`Chart` 同为静态 CPU 图，柱状图只支持竖直柱，次刻度仅按主刻度线性/对数细分且不单独标注，阴影带不支持堆叠或曲线间自动求交，箱线图/小提琴图在数值轴为对数坐标时要求全部样本为正、类别轴为对数坐标时要求须线范围为正，小提琴图使用固定高斯核密度且不绘制尾须，散点蜂群采用确定性黄金比例抖动；2D 热力图为静态 CPU 图，非有限值作为缺测显示为背景，不参与自动值域计算，向量场图层必须与热力图网格同形且流线种子须位于 `extent` 内，等值线图层在含 NaN/Inf 的网格单元跳过；`Chart::to_svg`、`Plot1D::to_svg`、`Heatmap::to_svg` 与 `Figure::to_svg` 均为纯矢量导出（文本转轮廓路径、不内嵌位图），`Figure::to_svg` 仅支持曲线与热力图面板，含 `Plot3D` 面板时返回错误；`Figure` 使用统一间距和网格轨道，支持跨行跨列与相对行列权重，但不支持嵌套子图或逐面板独立间距；显式单元必须在网格内且不能重叠。GIF 导出使用单张全局调色板（最多 255 种不透明颜色），不做抖动或局部调色板，`alpha < 128` 的像素统一映射为透明，帧延迟单位为百分之一秒且总是无限循环；仅输出静态 GIF 动画，不支持 APNG 或逐帧增量透明合成。NRRD 仅支持三维标量、`raw`/`ascii` 编码与轴对齐 `space directions`，不支持 `gzip`/分块、四维或非对齐方向；直接体渲染是单线程 CPU 光线步进参考实现，适合中小体数据与科学制图，不是实时体渲染引擎；`Axes3D::overlay` 的旧 3×5 ASCII 标注仍保留，`Plot3D` 与 `Axes3D::draw_labels` 使用 TrueType 字体；`Surface3D` 仅支持规则张量网格（坐标严格递增），不处理非结构三角网或自适应细分，`Plot3D::with_auto_axes` 只按当前几何/体数据并集包围盒加统一边距；轴向体数据切片仅支持轴对齐平面，位置超出体数据范围会报错；斜切面通过平面与体数据包围盒的相交多边形裁剪采样，只渲染单个平面且不生成封口或等值线。
