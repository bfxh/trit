# trit-viz

`trit-viz` 是 `trit-ui` 之上的实验层 3D 科学可视化内核（L2 算法库，`publish = false`）。默认只用 Rust 标准库，禁止 unsafe；第一版完成 CPU 参考光栅，输出与 `trit-ui` 相同的行主序预乘 RGBA8，可直接叠加 2D HUD。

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
cargo run -p trit-viz --example headless3d -- viz3d.ppm
cargo test -p trit-viz
cargo clippy -p trit-viz --all-targets -- -D warnings
```

示例绘制一组三维散点、坐标轴线段和参数曲面三角网格，叠加 `trit-ui` 的标题与色条；不传输出路径时只打印尺寸、像素校验和与图元计数。传入 PPM 路径时要求文件尚不存在。

## 坐标与相机

- 右手坐标系；相机位于 `eye`，看向 `target`，观察方向是相机空间的 `-Z`，上方向由 `up` 消歧。
- 近、远裁剪面参数 `near`、`far` 都是沿视线方向的正距离，要求 `0 < near < far`。
- `Projection::Orthographic` 用 `half_height` 指定视口半高，横向范围按宽高比换算。
- `Projection::Perspective` 用垂直视场角 `fov_y_deg`（度）。
- 投影后的 NDC：x、y 位于 `[-1, 1]`，z 位于 `[0, 1]`，其中 0 是近裁剪面、1 是远裁剪面。
- 变换、裁剪与深度插值全部使用 `f64`；屏幕光栅按整数像素中心采样，像素坐标原点在左上角。

## 图元与渲染

`Scene3D` 保存宽、高、相机、背景色以及三类批次：

| 类型 | 内容 | 绘制规则 |
| --- | --- | --- |
| `PointBatch` | 顶点池与统一半径（像素） | 屏幕圆盘；像素中心到投影点的距离不大于半径即覆盖 |
| `LineBatch` | 顶点池、成对索引、线宽（像素） | 屏幕胶囊；像素中心到线段的距离不大于半线宽即覆盖，深度与颜色沿屏幕参数插值 |
| `Mesh` | 顶点池、每三个一组的索引 | 不做背面剔除；齐次裁剪后扇形三角化，用 z-buffer 与重心插值 |

所有顶点颜色是直通 RGBA8，输出是预乘 RGBA8。写入像素前先与 z-buffer 比较，深度更小才通过；更新时按 source-over 与已有像素合成。没有透明度排序或 OIT，所以半透明图元仍会写深度并可能遮挡后面的图元，科学绘图默认使用不透明颜色。

裁剪在齐次空间完成：对 `x ± w`、`y ± w`、`z`、`w - z` 六个半空间逐面裁剪；线段用端点区间裁剪，三角形用 Sutherland–Hodgman 生成多边形后扇形三角化。相机或任意顶点含 NaN/无穷大返回 `Error::NonFinite`；索引越界、索引数不是跨度整数倍、零尺寸或超过 `MAX_PIXELS` 分别返回对应错误。

## 与 2D HUD 合成

`Scene3D::render_cpu_with_hud(&mut trit_ui::Ui)` 先渲染 3D，再取 `Ui::frame()` 经 `trit_ui::rasterize` 得到预乘图层，用 `Image::composite_over` 做逐像素 source-over。UI 视口尺寸必须与场景宽度、高度一致。`Image::composite_over` 也接受任意同尺寸预乘 RGBA8 图层。

## 边界

当前版本只实现 CPU 参考路径：没有光照、纹理、体数据、透明度排序、抗锯齿、系统字体或文字标注 API；可选 wgpu 3D 管线留待第二阶段，并且需要按 GPU 实测结果单独验证。网格使用逐三角形 CPU 循环，定位是正确性参考和小规模科学图，不是高性能引擎。