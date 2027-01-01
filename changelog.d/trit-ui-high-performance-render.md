### Added（trit-ui 高性能渲染与 3D 管线）

`gpu` 特性新增持久环形缓冲 UI 渲染器：3 帧在途、`encode_into` 校验复用、按视口/裁剪/透明度/字形掩码剔除、实例缓冲倍增扩容与 `RenderStats`，每帧不再分配缓冲或 bind group。新增默认可用的 `scene` 模块（`Vertex`、`Mesh`、`Instance`、`Camera`、`SceneError`）与 `gpu` 特性下的 `SceneRenderer`（`Depth32Float` 深度、方向光 Lambert 着色、法线逆转置、包围球视锥剔除、按网格分桶实例化绘制），附 `scene_check`、`render_bench`、`gpu_pipeline` 测试及中英文 README。
