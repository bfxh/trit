use trit_ui::{Input, Key};

use crate::ext::DataError;
use crate::ext::advanced::clip::ClipPlane;
use crate::{Camera, CameraRig, Error, Projection};

/// 指针事件的修饰键快照。
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct Modifiers {
    /// 按住 Shift 时拖拽执行平移而不是旋转。
    pub shift: bool,
    /// 备用修饰键，可同样用于平移。
    pub alt: bool,
    /// 保留给上层应用的修饰键状态。
    pub control: bool,
}

/// 常用视角预设。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ViewPreset {
    /// 从 +Z 看向原点。
    Front,
    /// 从 -Z 看向原点。
    Back,
    /// 从 -X 看向原点。
    Left,
    /// 从 +X 看向原点。
    Right,
    /// 从 +Y 俯视原点。
    Top,
    /// 从 -Y 仰视原点。
    Bottom,
    /// 标准等轴测视角。
    Isometric,
}

impl ViewPreset {
    fn angles(self) -> (f64, f64) {
        match self {
            Self::Front => (0.0, 0.0),
            Self::Back => (180.0, 0.0),
            Self::Left => (-90.0, 0.0),
            Self::Right => (90.0, 0.0),
            Self::Top => (0.0, 89.9),
            Self::Bottom => (0.0, -89.9),
            Self::Isometric => (45.0, 35.264_389_682_0),
        }
    }

    /// 下一个视角预设（用于键盘 Tab 循环）。
    pub fn next(self) -> Self {
        match self {
            Self::Front => Self::Right,
            Self::Right => Self::Back,
            Self::Back => Self::Left,
            Self::Left => Self::Top,
            Self::Top => Self::Bottom,
            Self::Bottom => Self::Isometric,
            Self::Isometric => Self::Front,
        }
    }

    /// 预设名称。
    pub fn name(self) -> &'static str {
        match self {
            Self::Front => "front",
            Self::Back => "back",
            Self::Left => "left",
            Self::Right => "right",
            Self::Top => "top",
            Self::Bottom => "bottom",
            Self::Isometric => "isometric",
        }
    }
}

/// 把 `trit-ui` 的指针/键盘输入映射到 [`CameraRig`] 的交互控制器。
#[derive(Debug, Clone, PartialEq)]
pub struct CameraController {
    initial: CameraRig,
    rig: CameraRig,
    viewport_width: u16,
    viewport_height: u16,
    dragging: bool,
    last_pointer: Option<(i32, i32)>,
    orbit_deg_per_px: f64,
    pan_scale: f64,
    preset: Option<ViewPreset>,
    clip_plane: Option<ClipPlane>,
}

impl CameraController {
    /// 创建控制器；视口尺寸必须非零。
    pub fn new(rig: CameraRig, width: u16, height: u16) -> Result<Self, Error> {
        if width == 0 || height == 0 {
            return Err(Error::Size);
        }
        rig.camera()?;
        Ok(Self {
            initial: rig,
            rig,
            viewport_width: width,
            viewport_height: height,
            dragging: false,
            last_pointer: None,
            orbit_deg_per_px: 0.45,
            pan_scale: 1.0,
            preset: None,
            clip_plane: None,
        })
    }

    /// 当前环绕相机。
    pub fn rig(&self) -> &CameraRig {
        &self.rig
    }

    /// 按当前环绕参数构造普通相机。
    pub fn camera(&self) -> Result<Camera, Error> {
        self.rig.camera()
    }

    /// 更新视口尺寸（用于缩放和平移的速度换算）。
    pub fn set_viewport(&mut self, width: u16, height: u16) -> Result<(), Error> {
        if width == 0 || height == 0 {
            return Err(Error::Size);
        }
        self.viewport_width = width;
        self.viewport_height = height;
        Ok(())
    }

    /// 开始一次指针拖拽。
    pub fn pointer_down(&mut self, x: i32, y: i32) {
        self.dragging = true;
        self.last_pointer = Some((x, y));
    }

    /// 处理指针移动；返回相机是否发生变化。
    pub fn pointer_move(&mut self, x: i32, y: i32, modifiers: Modifiers) -> Result<bool, Error> {
        let Some((last_x, last_y)) = self.last_pointer else {
            return Ok(false);
        };
        self.last_pointer = Some((x, y));
        if !self.dragging {
            return Ok(false);
        }
        let dx = f64::from(x - last_x);
        let dy = f64::from(y - last_y);
        if dx == 0.0 && dy == 0.0 {
            return Ok(false);
        }
        if modifiers.shift || modifiers.alt {
            let scale = self.world_units_per_pixel() * self.pan_scale;
            self.rig.pan(-dx * scale, dy * scale)?;
        } else {
            self.rig
                .orbit(-dx * self.orbit_deg_per_px, -dy * self.orbit_deg_per_px)?;
        }
        self.preset = None;
        Ok(true)
    }

    /// 结束一次指针拖拽。
    pub fn pointer_up(&mut self) {
        self.dragging = false;
        self.last_pointer = None;
    }

    /// 滚轮缩放；正值放大，负值缩小。
    pub fn scroll(&mut self, delta: f64) -> Result<(), Error> {
        if !delta.is_finite() {
            return Err(Error::NonFinite);
        }
        if delta == 0.0 {
            return Ok(());
        }
        let factor = 0.9_f64.powf(delta);
        self.rig.zoom(factor)?;
        self.preset = None;
        Ok(())
    }

    /// 回到创建控制器时的初始视角。
    pub fn reset(&mut self) -> Result<(), Error> {
        self.rig = self.initial;
        self.preset = None;
        self.dragging = false;
        self.last_pointer = None;
        Ok(())
    }

    /// 跳到指定预设视角，保留当前距离和投影方式。
    pub fn set_preset(&mut self, preset: ViewPreset) -> Result<(), Error> {
        let (target_yaw, target_pitch) = preset.angles();
        let mut delta_yaw = (target_yaw - self.rig.yaw_deg()).rem_euclid(360.0);
        if delta_yaw > 180.0 {
            delta_yaw -= 360.0;
        }
        let delta_pitch = target_pitch - self.rig.pitch_deg();
        self.rig.orbit(delta_yaw, delta_pitch)?;
        self.preset = Some(preset);
        Ok(())
    }

    /// 切换到下一个预设视角并返回它。
    pub fn cycle_view(&mut self) -> Result<ViewPreset, Error> {
        let next = self.preset.unwrap_or(ViewPreset::Front).next();
        self.set_preset(next)?;
        Ok(next)
    }

    /// 在正交与透视投影之间切换，保留目标点、朝向和距离。
    pub fn toggle_projection(&mut self) -> Result<(), Error> {
        let projection = self.rig.camera()?.projection();
        let next = match projection {
            Projection::Orthographic {
                half_height,
                near,
                far,
            } => Projection::Perspective {
                fov_y_deg: 45.0,
                near,
                far: far.max(near * 1.000_001 + half_height * 0.1),
            },
            Projection::Perspective {
                fov_y_deg,
                near,
                far,
            } => Projection::Orthographic {
                half_height: self.rig.distance() * (fov_y_deg * 0.5).to_radians().tan(),
                near,
                far,
            },
        };
        self.rig = CameraRig::new(
            self.rig.target(),
            self.rig.distance(),
            self.rig.yaw_deg(),
            self.rig.pitch_deg(),
            next,
        )?;
        Ok(())
    }

    /// 处理一个 `trit-ui` 输入事件；返回相机是否发生变化。
    pub fn handle_input(&mut self, input: Input, modifiers: Modifiers) -> Result<bool, Error> {
        match input {
            Input::Move(x, y) => self.pointer_move(x, y, modifiers),
            Input::Down(x, y) => {
                self.pointer_down(x, y);
                Ok(true)
            }
            Input::Up(_, _) | Input::Leave => {
                let was_dragging = self.dragging;
                self.pointer_up();
                Ok(was_dragging)
            }
            Input::Key(Key::Escape) => {
                self.reset()?;
                Ok(true)
            }
            Input::Key(Key::Tab) => {
                self.cycle_view()?;
                Ok(true)
            }
            Input::Key(Key::Enter) => {
                self.toggle_projection()?;
                Ok(true)
            }
            Input::Key(_) => Ok(false),
        }
    }

    /// 设置可选的裁剪平面。
    pub fn set_clip_plane(&mut self, plane: Option<ClipPlane>) {
        self.clip_plane = plane;
    }

    /// 当前裁剪平面。
    pub fn clip_plane(&self) -> Option<ClipPlane> {
        self.clip_plane
    }

    fn world_units_per_pixel(&self) -> f64 {
        let height = f64::from(self.viewport_height.max(1));
        match self.rig.camera().map(|camera| camera.projection()) {
            Ok(Projection::Orthographic { half_height, .. }) => 2.0 * half_height / height,
            Ok(Projection::Perspective { fov_y_deg, .. }) => {
                2.0 * self.rig.distance() * (fov_y_deg * 0.5).to_radians().tan() / height
            }
            Err(_) => 1.0,
        }
    }
}

/// 便于测试的数值边界：从控制器导出平面裁剪后的场景。
pub fn controller_clip(
    scene: &crate::Scene3D,
    controller: &CameraController,
) -> Result<crate::Scene3D, DataError> {
    let mut copy = scene.clone();
    copy.camera = controller
        .camera()
        .map_err(|error| DataError::new(error.to_string()))?;
    match controller.clip_plane() {
        Some(plane) => crate::clip_scene(&copy, &plane),
        None => Ok(copy),
    }
}
