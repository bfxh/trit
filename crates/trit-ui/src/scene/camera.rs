//! 透视相机、列主序矩阵乘法和视锥剔除。
use super::{Mat4, SceneError};

/// 右手透视相机，深度输出到 wgpu 的 `[0, 1]`。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Camera {
    /// 相机位置。
    pub eye: [f32; 3],
    /// 观察目标。
    pub target: [f32; 3],
    /// 上方向，不能与视线平行。
    pub up: [f32; 3],
    /// 垂直视场角，弧度。
    pub fov_y_radians: f32,
    /// 宽高比，必须为正。
    pub aspect: f32,
    /// 近裁面距离，必须为正。
    pub near: f32,
    /// 远裁面距离，必须大于 near。
    pub far: f32,
}

fn sub(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

fn dot(a: [f32; 3], b: [f32; 3]) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

fn cross(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    ]
}

fn length(a: [f32; 3]) -> f32 {
    dot(a, a).sqrt()
}

fn normalize(a: [f32; 3]) -> Option<[f32; 3]> {
    let len = length(a);
    if !len.is_finite() || len < 1e-6 {
        return None;
    }
    Some([a[0] / len, a[1] / len, a[2] / len])
}

fn mul(a: &Mat4, b: &Mat4) -> Mat4 {
    let mut out = [[0.0; 4]; 4];
    for (col, column) in out.iter_mut().enumerate() {
        for (row, value) in column.iter_mut().enumerate() {
            *value = (0..4).map(|k| a[k][row] * b[col][k]).sum();
        }
    }
    out
}

impl Camera {
    /// 默认 60° 视场角、`near = 0.1`、`far = 1000`，上方向为 +Y。
    pub fn new(eye: [f32; 3], target: [f32; 3], aspect: f32) -> Self {
        Self {
            eye,
            target,
            up: [0.0, 1.0, 0.0],
            fov_y_radians: 60.0_f32.to_radians(),
            aspect,
            near: 0.1,
            far: 1000.0,
        }
    }

    /// 设置垂直视场角（弧度）。
    pub fn with_fov(mut self, radians: f32) -> Self {
        self.fov_y_radians = radians;
        self
    }

    /// 设置近裁面与远裁面。
    pub fn with_clip(mut self, near: f32, far: f32) -> Self {
        self.near = near;
        self.far = far;
        self
    }

    /// 检查相机参数；非法时返回具体字段名。
    pub fn validate(&self) -> Result<(), SceneError> {
        if !self.eye.iter().all(|v| v.is_finite()) {
            return Err(SceneError::InvalidCamera("eye"));
        }
        if !self.target.iter().all(|v| v.is_finite()) {
            return Err(SceneError::InvalidCamera("target"));
        }
        if !self.up.iter().all(|v| v.is_finite()) {
            return Err(SceneError::InvalidCamera("up"));
        }
        if !self.fov_y_radians.is_finite()
            || self.fov_y_radians <= 0.0
            || self.fov_y_radians >= std::f32::consts::PI
        {
            return Err(SceneError::InvalidCamera("fov"));
        }
        if !self.aspect.is_finite() || self.aspect <= 0.0 {
            return Err(SceneError::InvalidCamera("aspect"));
        }
        if !self.near.is_finite() || self.near <= 0.0 {
            return Err(SceneError::InvalidCamera("near"));
        }
        if !self.far.is_finite() || self.far <= self.near {
            return Err(SceneError::InvalidCamera("far"));
        }
        let forward =
            normalize(sub(self.target, self.eye)).ok_or(SceneError::InvalidCamera("target"))?;
        normalize(cross(forward, self.up)).ok_or(SceneError::InvalidCamera("up"))?;
        Ok(())
    }

    /// 列主序 view-projection 矩阵，深度范围 `[0, 1]`。
    pub fn view_projection(&self) -> Result<Mat4, SceneError> {
        self.validate()?;
        let forward = normalize(sub(self.target, self.eye)).expect("validated");
        let z = [-forward[0], -forward[1], -forward[2]];
        let x = normalize(cross(self.up, z)).expect("validated");
        let y = cross(z, x);
        let view: Mat4 = [
            [x[0], y[0], z[0], 0.0],
            [x[1], y[1], z[1], 0.0],
            [x[2], y[2], z[2], 0.0],
            [-dot(x, self.eye), -dot(y, self.eye), -dot(z, self.eye), 1.0],
        ];
        let f = 1.0 / (self.fov_y_radians * 0.5).tan();
        let range = self.near - self.far;
        let proj: Mat4 = [
            [f / self.aspect, 0.0, 0.0, 0.0],
            [0.0, f, 0.0, 0.0],
            [0.0, 0.0, self.far / range, -1.0],
            [0.0, 0.0, self.near * self.far / range, 0.0],
        ];
        Ok(mul(&proj, &view))
    }

    pub(crate) fn frustum_planes(&self) -> Result<[[f32; 4]; 6], SceneError> {
        let m = self.view_projection()?;
        let row = |r: usize| [m[0][r], m[1][r], m[2][r], m[3][r]];
        let (r0, r1, r2, r3) = (row(0), row(1), row(2), row(3));
        let add = |a: [f32; 4], b: [f32; 4]| [a[0] + b[0], a[1] + b[1], a[2] + b[2], a[3] + b[3]];
        let sub = |a: [f32; 4], b: [f32; 4]| [a[0] - b[0], a[1] - b[1], a[2] - b[2], a[3] - b[3]];
        let raw = [
            add(r0, r3),
            sub(r3, r0),
            add(r1, r3),
            sub(r3, r1),
            r2,
            sub(r3, r2),
        ];
        let mut planes = [[0.0; 4]; 6];
        for (slot, plane) in planes.iter_mut().zip(raw) {
            let len = (plane[0] * plane[0] + plane[1] * plane[1] + plane[2] * plane[2]).sqrt();
            if !len.is_finite() || len < 1e-12 {
                return Err(SceneError::InvalidCamera("fov"));
            }
            *slot = [
                plane[0] / len,
                plane[1] / len,
                plane[2] / len,
                plane[3] / len,
            ];
        }
        Ok(planes)
    }

    /// 包围球是否与视锥相交；相机或半径非法时返回 false。
    pub fn sees_sphere(&self, center: [f32; 3], radius: f32) -> bool {
        if !center.iter().all(|v| v.is_finite()) || !radius.is_finite() || radius < 0.0 {
            return false;
        }
        match self.frustum_planes() {
            Ok(planes) => sphere_visible(&planes, center, radius),
            Err(_) => false,
        }
    }
}

pub(crate) fn sphere_visible(planes: &[[f32; 4]; 6], center: [f32; 3], radius: f32) -> bool {
    planes
        .iter()
        .all(|p| p[0] * center[0] + p[1] * center[1] + p[2] * center[2] + p[3] >= -radius)
}
