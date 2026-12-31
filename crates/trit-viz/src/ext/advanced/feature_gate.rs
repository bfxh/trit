use crate::ext::advanced::clip::{ClipPlane, clip_scene};
use crate::ext::advanced::labels::draw_axes_labels;
use crate::ext::advanced::text::TextStyle;
use crate::ext::advanced::ttf::Font;
use crate::ext::{Axes3D, DataError, RenderOptions};
use crate::{Camera, CameraRig, Image, Scene3D};

/// 把相机交互、裁剪、抗锯齿和文字标注组合起来的发布级渲染入口。
///
/// 它不会改变传入的 [`Scene3D`]；每次 [`FeatureGate::render`] 都在场景副本上应用
/// 当前环绕相机和裁剪平面。
#[derive(Debug, Clone, PartialEq)]
pub struct FeatureGate {
    options: RenderOptions,
    rig: CameraRig,
    clip: Option<ClipPlane>,
}

impl FeatureGate {
    /// 从已有场景的相机推导一个等价的环绕相机控制器。
    ///
    /// 相机必须使用 Y 轴向上；若相机接近正上/正下，会把俯仰限制到 ±89.9°。
    pub fn new(scene: &Scene3D) -> Result<Self, DataError> {
        scene
            .validate()
            .map_err(|error| DataError::new(error.to_string()))?;
        let delta = scene.camera.eye() - scene.camera.target();
        let distance = delta.length();
        if !distance.is_finite() || distance <= 0.0 {
            return Err(DataError::new("camera has zero or non-finite distance"));
        }
        let ratio = (delta.y / distance).clamp(-1.0, 1.0);
        let pitch = ratio.asin().to_degrees().clamp(-89.9, 89.9);
        let yaw = delta.x.atan2(delta.z).to_degrees();
        let rig = CameraRig::new(
            scene.camera.target(),
            distance,
            yaw,
            pitch,
            scene.camera.projection(),
        )
        .map_err(|error| DataError::new(error.to_string()))?;
        Ok(Self {
            options: RenderOptions::default(),
            rig,
            clip: None,
        })
    }

    /// 当前渲染选项。
    pub fn options(&self) -> RenderOptions {
        self.options
    }

    /// 设置渲染选项并返回自身。
    pub fn with_options(mut self, options: RenderOptions) -> Self {
        self.options = options;
        self
    }

    /// 设置裁剪平面并返回自身。
    pub fn with_clip_plane(mut self, clip: Option<ClipPlane>) -> Self {
        self.clip = clip;
        self
    }

    /// 更新裁剪平面。
    pub fn set_clip_plane(&mut self, clip: Option<ClipPlane>) {
        self.clip = clip;
    }

    /// 当前裁剪平面。
    pub fn clip_plane(&self) -> Option<ClipPlane> {
        self.clip
    }

    /// 当前环绕相机。
    pub fn rig(&self) -> &CameraRig {
        &self.rig
    }

    /// 可变环绕相机，用于接入拖拽、滚轮和预设视角。
    pub fn rig_mut(&mut self) -> &mut CameraRig {
        &mut self.rig
    }

    /// 当前相机。
    pub fn scene_camera(&self) -> Result<Camera, DataError> {
        self.rig
            .camera()
            .map_err(|error| DataError::new(error.to_string()))
    }

    /// 应用当前相机与裁剪平面，返回准备渲染的场景副本。
    pub fn apply_scene(&self, scene: &Scene3D) -> Result<Scene3D, DataError> {
        let mut copy = scene.clone();
        copy.camera = self.scene_camera()?;
        match self.clip {
            Some(plane) => clip_scene(&copy, &plane),
            None => {
                copy.validate()
                    .map_err(|error| DataError::new(error.to_string()))?;
                Ok(copy)
            }
        }
    }

    /// 渲染场景（不叠加坐标轴文字）。
    pub fn render(&self, scene: &Scene3D) -> Result<Image, DataError> {
        let prepared = self.apply_scene(scene)?;
        self.options
            .render(&prepared)
            .map_err(|error| DataError::new(error.to_string()))
    }

    /// 渲染场景并用 TrueType 字体叠加坐标轴刻度与标题。
    pub fn render_with_labels(
        &self,
        scene: &Scene3D,
        axes: &Axes3D,
        font: &Font,
        style: &TextStyle,
    ) -> Result<Image, DataError> {
        let prepared = self.apply_scene(scene)?;
        let mut image = self
            .options
            .render(&prepared)
            .map_err(|error| DataError::new(error.to_string()))?;
        draw_axes_labels(
            &mut image,
            axes,
            &prepared.camera,
            prepared.width,
            prepared.height,
            font,
            style,
        )?;
        Ok(image)
    }
}
