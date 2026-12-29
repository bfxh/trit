# trit-viz

`trit-viz` 是 `trit-ui` 之上的实验层 3D 科学可视化内核（L2 算法库，`publish = false`）。默认只用 Rust 标准库，禁止 unsafe；CPU 参考光栅输出与 `trit-ui` 相同的行主序预乘 RGBA8，可直接叠加 2D HUD，并提供科学绘图、渲染质量选项和体数据/网格文件能力。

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
cargo test -p trit-viz
cargo clippy -p trit-viz --all-targets -- -D warnings
```

`headless3d` 绘制三维散点、手工坐标轴和参数曲面；`plot3d` 演示坐标轴网格、标量色图、色条、图例与 2×2 超采样抗锯齿。两个示例不传输出路径时只打印尺寸、像素校验和与图元计数；传入 PPM 路径时要求文件尚不存在。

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

- `slice(axis, index, &map)` 提取垂直 X/Y/Z 轴的切片三角网格，顶点颜色由标量值经色图映射。
- `isosurface(level, &map)` 用 marching tetrahedra 提取等值面；每个立方体拆成 6 个四面体，避免 Marching Cubes 的歧义面，并按网格边去重顶点。

网格文件接口支持文本格式：

- `parse_obj` / `read_obj`：读取 `v` 与 `f`，支持多边形扇形三角化、负索引、`v/vt/vn` 索引写法和可选顶点色；忽略材质、法线与纹理语句。
- `parse_ply` / `read_ply`：读取 ASCII PLY 的 `x/y/z`、可选 `red/green/blue` 颜色和多边形面；拒绝二进制 PLY 与不支持的元素。

数据解析、体数据和绘图参数错误使用 `DataError`；输入必须有限，`Volume` 每轴至少 2 个采样点，`Axes3D` 每轴刻度区间为 1 到 32。

## 与 2D HUD 合成

`Scene3D::render_cpu_with_hud(&mut trit_ui::Ui)` 先渲染 3D，再取 `Ui::frame()` 经 `trit_ui::rasterize` 得到预乘图层，用 `Image::composite_over` 做逐像素 source-over。UI 视口尺寸必须与场景宽度、高度一致。`Image::composite_over` 也接受任意同尺寸预乘 RGBA8 图层；`composite_frame` 对独立 `Frame` 做同样的事。

## 边界

当前版本仍只实现 CPU 参考路径：没有光照、纹理、阴影、系统字体或完整 Unicode 文字；文字层是 3×5 ASCII 点阵。透明合成采用逐片元列表，适合正确性参考和小规模科学图，不是高性能透明引擎；等值面使用 marching tetrahedra 而非经典 Marching Cubes 查表；PLY 只支持 ASCII，OBJ 不导入材质和纹理。可选 wgpu 3D 管线留待有原生 GPU 后端的场景，并且需要按真实 GPU 结果单独验证。网格使用逐三角形 CPU 循环，定位是正确性参考和小规模科学图，不是高性能引擎。