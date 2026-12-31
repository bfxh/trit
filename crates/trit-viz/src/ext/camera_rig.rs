use crate::camera::Projection;
use crate::math::Vec3;
use crate::{Camera, Error};

/// 可交互的环绕相机：围绕目标点维护偏航、俯仰、距离和投影方式。
///
/// 偏航以 `+Z` 为 0°，绕 `+Y` 轴旋转；俯仰必须位于 `(-90°, 90°)`。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct CameraRig {
    target: Vec3,
    distance: f64,
    yaw_deg: f64,
    pitch_deg: f64,
    projection: Projection,
}

impl CameraRig {
    /// 创建环绕相机，参数非法时返回 [`Error::NonFinite`] 或 [`Error::DegenerateCamera`]。
    pub fn new(
        target: impl Into<Vec3>,
        distance: f64,
        yaw_deg: f64,
        pitch_deg: f64,
        projection: Projection,
    ) -> Result<Self, Error> {
        let rig = Self {
            target: target.into(),
            distance,
            yaw_deg,
            pitch_deg,
            projection,
        };
        rig.validate()?;
        rig.camera()?;
        Ok(rig)
    }

    /// 按当前姿态构造普通相机。
    pub fn camera(&self) -> Result<Camera, Error> {
        self.validate()?;
        let eye = self.eye();
        Camera::new(eye, self.target, [0.0, 1.0, 0.0], self.projection)
    }

    /// 相对旋转：`delta_yaw_deg` 和 `delta_pitch_deg` 叠加到当前角度。
    pub fn orbit(&mut self, delta_yaw_deg: f64, delta_pitch_deg: f64) -> Result<(), Error> {
        if !delta_yaw_deg.is_finite() || !delta_pitch_deg.is_finite() {
            return Err(Error::NonFinite);
        }
        let mut next = *self;
        next.yaw_deg += delta_yaw_deg;
        next.pitch_deg += delta_pitch_deg;
        if !(-89.9..=89.9).contains(&next.pitch_deg) {
            return Err(Error::DegenerateCamera);
        }
        next.validate()?;
        *self = next;
        Ok(())
    }

    /// 缩放：`factor < 1` 拉近，`factor > 1` 拉远。
    ///
    /// 正交投影缩小视口半高；透视投影缩短或拉长视点到目标点的距离。
    pub fn zoom(&mut self, factor: f64) -> Result<(), Error> {
        if !factor.is_finite() {
            return Err(Error::NonFinite);
        }
        if factor <= 0.0 {
            return Err(Error::DegenerateCamera);
        }
        let mut next = *self;
        match &mut next.projection {
            Projection::Orthographic { half_height, .. } => {
                *half_height *= factor;
                if !half_height.is_finite() || *half_height <= 0.0 {
                    return Err(Error::DegenerateCamera);
                }
            }
            Projection::Perspective { .. } => {
                next.distance *= factor;
                if !next.distance.is_finite() || next.distance <= 0.0 {
                    return Err(Error::DegenerateCamera);
                }
            }
        }
        next.validate()?;
        *self = next;
        Ok(())
    }

    /// 在相机屏幕平面内平移目标点：`right` 向右为正，`up` 向上为正。
    pub fn pan(&mut self, right: f64, up: f64) -> Result<(), Error> {
        if !right.is_finite() || !up.is_finite() {
            return Err(Error::NonFinite);
        }
        let basis = self.basis();
        let right_axis = basis.0;
        let up_axis = basis.1;
        let target = self.target + right_axis * right + up_axis * up;
        if !target.is_finite() {
            return Err(Error::NonFinite);
        }
        self.target = target;
        self.validate()
    }

    /// 当前相机位置。
    pub fn eye(&self) -> Vec3 {
        let yaw = self.yaw_deg.to_radians();
        let pitch = self.pitch_deg.to_radians();
        let direction = Vec3::new(
            pitch.cos() * yaw.sin(),
            pitch.sin(),
            pitch.cos() * yaw.cos(),
        );
        self.target + direction * self.distance
    }

    /// 当前目标点。
    pub fn target(&self) -> Vec3 {
        self.target
    }

    /// 当前距离。
    pub fn distance(&self) -> f64 {
        self.distance
    }

    /// 当前偏航角（度）。
    pub fn yaw_deg(&self) -> f64 {
        self.yaw_deg
    }

    /// 当前俯仰角（度）。
    pub fn pitch_deg(&self) -> f64 {
        self.pitch_deg
    }

    fn validate(&self) -> Result<(), Error> {
        if !self.target.is_finite()
            || !self.distance.is_finite()
            || !self.yaw_deg.is_finite()
            || !self.pitch_deg.is_finite()
        {
            return Err(Error::NonFinite);
        }
        if self.distance <= 0.0 || !(-89.9..=89.9).contains(&self.pitch_deg) {
            return Err(Error::DegenerateCamera);
        }
        Ok(())
    }

    fn basis(&self) -> (Vec3, Vec3) {
        let eye = self.eye();
        let forward = (self.target - eye)
            .normalized()
            .unwrap_or(Vec3::new(0.0, 0.0, -1.0));
        let right = forward
            .cross(Vec3::new(0.0, 1.0, 0.0))
            .normalized()
            .unwrap_or(Vec3::new(1.0, 0.0, 0.0));
        let up = right.cross(forward);
        (right, up)
    }
}
