//! 3D 场景模型：网格、实例、相机与校验。这里的类型不依赖图形设备。
//!
//! 模型矩阵使用列主序 `m[列][行]`，与 WGSL `mat4x4<f32>` 的内存布局一致。
//! 配合 `gpu` 特性的 `gpu::SceneRenderer` 使用：上传 [`Mesh`]，每帧提交
//! [`Instance`] 切片和一台 [`Camera`]，在带 `Depth32Float` 深度附件的 render pass 中绘制。
mod camera;
mod mesh;
pub use camera::Camera;
#[cfg(feature = "gpu")]
pub(crate) use camera::sphere_visible;
pub use mesh::{Mesh, Vertex};

/// 列主序 4×4 矩阵。
pub type Mat4 = [[f32; 4]; 4];

/// 场景、网格、相机与实例校验错误。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SceneError {
    /// 网格没有顶点。
    EmptyMesh,
    /// 索引数为零或不是 3 的倍数。
    BadIndexCount,
    /// 索引引用不存在的顶点，参数为索引表位置。
    IndexOutOfBounds(usize),
    /// 出现非有限数，参数为字段名。
    NonFinite(&'static str),
    /// 相机参数非法，参数为字段名。
    InvalidCamera(&'static str),
    /// 光源参数非法，参数为字段名。
    InvalidLight(&'static str),
    /// 实例数据非法，参数为实例下标。
    InvalidInstance(usize),
    /// 实例引用了不存在的网格，参数为网格下标。
    UnknownMesh(usize),
    /// 网格或实例数超过设备缓冲上限。
    DeviceLimit,
}

impl std::fmt::Display for SceneError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "invalid scene ({self:?})")
    }
}
impl std::error::Error for SceneError {}

/// 一个场景实例：网格下标、列主序模型矩阵和 RGBA 颜色。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Instance {
    /// 引用的网格下标。
    pub mesh: usize,
    /// 列主序模型矩阵，最后一行应为 `0 0 0 1`。
    pub model: Mat4,
    /// 未预乘 RGBA，片元按环境光与方向光调制 RGB。
    pub color: [f32; 4],
}

impl Instance {
    /// 只带平移的实例，模型矩阵其他部分为单位阵。
    pub fn new(mesh: usize, translation: [f32; 3], color: [f32; 4]) -> Self {
        let model = [
            [1.0, 0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0, 0.0],
            [0.0, 0.0, 1.0, 0.0],
            [translation[0], translation[1], translation[2], 1.0],
        ];
        Self { mesh, model, color }
    }

    /// 使用完整模型矩阵的实例。
    pub fn with_model(mesh: usize, model: Mat4, color: [f32; 4]) -> Self {
        Self { mesh, model, color }
    }
}

/// 把列主序仿射矩阵作用到点 `(x, y, z, 1)`，返回齐次坐标。
pub fn transform_point(m: &Mat4, p: [f32; 3]) -> [f32; 4] {
    let mut out = [0.0; 4];
    for (row, value) in out.iter_mut().enumerate() {
        *value = m[0][row] * p[0] + m[1][row] * p[1] + m[2][row] * p[2] + m[3][row];
    }
    out
}
