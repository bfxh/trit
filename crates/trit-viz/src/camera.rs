use crate::error::Error;
use crate::math::{Mat4, Vec3};

/// 相机投影方式。`near` 与 `far` 都是沿视线方向的正距离。
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Projection {
    /// 正交投影，`half_height` 是视口半高（世界单位）。
    Orthographic {
        /// 视口半高，必须为有限正数。
        half_height: f64,
        /// 近裁剪面距离，必须大于 0。
        near: f64,
        /// 远裁剪面距离，必须大于 `near`。
        far: f64,
    },
    /// 透视投影，输出 NDC 深度范围为 `[0, 1]`。
    Perspective {
        /// 垂直视场角（度），必须位于 `(0, 180)`。
        fov_y_deg: f64,
        /// 近裁剪面距离，必须大于 0。
        near: f64,
        /// 远裁剪面距离，必须大于 `near`。
        far: f64,
    },
}

impl Projection {
    /// 近裁剪面距离。
    pub fn near(self) -> f64 {
        match self {
            Self::Orthographic { near, .. } | Self::Perspective { near, .. } => near,
        }
    }

    /// 远裁剪面距离。
    pub fn far(self) -> f64 {
        match self {
            Self::Orthographic { far, .. } | Self::Perspective { far, .. } => far,
        }
    }
}

/// 右手系观察相机：位于 `eye`，看向 `target`，以 `up` 确定上方向，观察方向为 `-Z`。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Camera {
    eye: Vec3,
    target: Vec3,
    up: Vec3,
    projection: Projection,
    view: Mat4,
}

impl Camera {
    /// 校验并构造相机。坐标参数接受 [`Vec3`] 或 `[f64; 3]`。
    ///
    /// 视点与目标不能重合，上方向不能为零，也不能与视线平行。
    pub fn new(
        eye: impl Into<Vec3>,
        target: impl Into<Vec3>,
        up: impl Into<Vec3>,
        projection: Projection,
    ) -> Result<Self, Error> {
        let eye = eye.into();
        let target = target.into();
        let up = up.into();
        if !eye.is_finite() || !target.is_finite() || !up.is_finite() {
            return Err(Error::NonFinite);
        }
        let direction = target - eye;
        let direction_len = direction.length();
        let up_len = up.length();
        if !direction_len.is_finite() || direction_len == 0.0 {
            return Err(Error::DegenerateCamera);
        }
        if !up_len.is_finite() || up_len == 0.0 {
            return Err(Error::DegenerateCamera);
        }
        let right_raw = direction.cross(up);
        let right_len = right_raw.length();
        if !right_len.is_finite() || right_len <= 1e-12 * direction_len * up_len {
            return Err(Error::DegenerateCamera);
        }
        match projection {
            Projection::Orthographic {
                half_height,
                near,
                far,
            } => {
                let valid = half_height.is_finite()
                    && half_height > 0.0
                    && near.is_finite()
                    && near > 0.0
                    && far.is_finite()
                    && far > near;
                if !valid {
                    return Err(Error::DegenerateCamera);
                }
            }
            Projection::Perspective {
                fov_y_deg,
                near,
                far,
            } => {
                let valid = fov_y_deg.is_finite()
                    && fov_y_deg > 0.0
                    && fov_y_deg < 180.0
                    && near.is_finite()
                    && near > 0.0
                    && far.is_finite()
                    && far > near;
                if !valid {
                    return Err(Error::DegenerateCamera);
                }
            }
        }
        let forward = direction / direction_len;
        let right = right_raw / right_len;
        let true_up = right.cross(forward);
        let view = Mat4::from_rows([
            [right.x, right.y, right.z, -right.dot(eye)],
            [true_up.x, true_up.y, true_up.z, -true_up.dot(eye)],
            [-forward.x, -forward.y, -forward.z, forward.dot(eye)],
            [0.0, 0.0, 0.0, 1.0],
        ]);
        Ok(Self {
            eye,
            target,
            up,
            projection,
            view,
        })
    }

    /// 构造正交相机。
    pub fn orthographic(
        eye: impl Into<Vec3>,
        target: impl Into<Vec3>,
        up: impl Into<Vec3>,
        half_height: f64,
        near: f64,
        far: f64,
    ) -> Result<Self, Error> {
        Self::new(
            eye,
            target,
            up,
            Projection::Orthographic {
                half_height,
                near,
                far,
            },
        )
    }

    /// 构造透视相机；`fov_y_deg` 为垂直视场角（度）。
    pub fn perspective(
        eye: impl Into<Vec3>,
        target: impl Into<Vec3>,
        up: impl Into<Vec3>,
        fov_y_deg: f64,
        near: f64,
        far: f64,
    ) -> Result<Self, Error> {
        Self::new(
            eye,
            target,
            up,
            Projection::Perspective {
                fov_y_deg,
                near,
                far,
            },
        )
    }

    /// 视点位置。
    pub fn eye(&self) -> Vec3 {
        self.eye
    }

    /// 观察目标。
    pub fn target(&self) -> Vec3 {
        self.target
    }

    /// 上方向参考向量。
    pub fn up(&self) -> Vec3 {
        self.up
    }

    /// 投影方式。
    pub fn projection(&self) -> Projection {
        self.projection
    }

    /// 世界坐标到相机坐标的矩阵。
    pub fn view_matrix(&self) -> Mat4 {
        self.view
    }

    /// 相机坐标到 NDC 的矩阵；NDC 的 x、y 位于 `[-1, 1]`，z 位于 `[0, 1]`。
    ///
    /// # Panics
    ///
    /// `aspect` 不是有限正数时 panic。
    pub fn projection_matrix(&self, aspect: f64) -> Mat4 {
        assert!(
            aspect.is_finite() && aspect > 0.0,
            "aspect must be finite and positive"
        );
        match self.projection {
            Projection::Orthographic {
                half_height,
                near,
                far,
            } => {
                let width = half_height * aspect;
                let depth = far - near;
                Mat4::from_rows([
                    [1.0 / width, 0.0, 0.0, 0.0],
                    [0.0, 1.0 / half_height, 0.0, 0.0],
                    [0.0, 0.0, -1.0 / depth, -near / depth],
                    [0.0, 0.0, 0.0, 1.0],
                ])
            }
            Projection::Perspective {
                fov_y_deg,
                near,
                far,
            } => {
                let focal = 1.0 / (fov_y_deg.to_radians() * 0.5).tan();
                let depth = far - near;
                Mat4::from_rows([
                    [focal / aspect, 0.0, 0.0, 0.0],
                    [0.0, focal, 0.0, 0.0],
                    [0.0, 0.0, -far / depth, -near * far / depth],
                    [0.0, 0.0, -1.0, 0.0],
                ])
            }
        }
    }

    /// 世界坐标到 NDC 的矩阵，等于投影矩阵左乘视图矩阵。
    ///
    /// # Panics
    ///
    /// `aspect` 不是有限正数时 panic。
    pub fn view_projection(&self, aspect: f64) -> Mat4 {
        self.projection_matrix(aspect) * self.view
    }
}
