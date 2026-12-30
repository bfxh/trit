use super::curves::{FigurePanel, PanelContent};
use crate::ext::advanced::clip::{ClipPlane, clip_scene};
use crate::ext::advanced::labels::{draw_axes_labels, draw_colorbar, draw_legend};
use crate::ext::advanced::shading::{Lighting, shade_mesh};
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text};
use crate::ext::advanced::ttf::Font;
use crate::ext::advanced::volume_render::{TransferFunction, VolumeRenderOptions};
use crate::{Axes3D, Camera, Color, ColorMap, DataError, Image, RenderOptions, Scene3D, Volume};
mod plane;
mod series3d;
mod slices;
pub use plane::SlicePlane;
pub use series3d::Surface3D;
pub use slices::VolumeSlice;
/// 高层 3D 科研绘图入口：组合相机、坐标轴、体渲染、色图/色条、图例、光照和裁剪。
#[derive(Debug, Clone, PartialEq)]
pub struct Plot3D {
    /// 输出宽度（像素）。
    pub width: u16,
    /// 输出高度（像素）。
    pub height: u16,
    /// 背景直通 RGBA8 颜色。
    pub background: Color,
    /// 整图标题。
    pub title: String,
    /// 几何场景（点、线、网格）；相机取自 `scene.camera`。
    pub scene: Scene3D,
    /// 可选三维坐标轴。
    pub axes: Option<Axes3D>,
    /// 可选标量体数据。
    pub volume: Option<Volume>,
    /// 体渲染配置；仅在 `volume` 存在时使用。
    pub volume_options: VolumeRenderOptions,
    /// 色图，用于色条和默认传递函数。
    pub color_map: ColorMap,
    /// 色条显示的显式值域；`None` 时从体数据自动推导。
    pub color_range: Option<(f64, f64)>,
    /// 是否显示右侧色条。
    pub colorbar: bool,
    /// 图例条目（颜色 + 文本）。
    pub legend: Vec<(Color, String)>,
    /// 网格可选的额外光照；同时会传给体渲染。
    pub lighting: Option<Lighting>,
    /// 可选的几何裁剪平面；同时会传给体渲染。
    pub clip: Option<ClipPlane>,
    /// 几何光栅化选项。
    pub options: RenderOptions,
}
impl Plot3D {
    /// 从已有 [`Scene3D`] 创建高层 3D 图。
    pub fn new(scene: Scene3D) -> Result<Self, DataError> {
        scene
            .validate()
            .map_err(|error| DataError::new(error.to_string()))?;
        let width = scene.width;
        let height = scene.height;
        Ok(Self {
            width,
            height,
            background: scene.background,
            title: String::new(),
            scene,
            axes: None,
            volume: None,
            volume_options: VolumeRenderOptions::default(),
            color_map: ColorMap::viridis(),
            color_range: None,
            colorbar: false,
            legend: Vec::new(),
            lighting: None,
            clip: None,
            options: RenderOptions::default(),
        })
    }
    /// 从标量体数据创建高层 3D 图，默认开启色条与体渲染。
    pub fn new_volume(
        volume: Volume,
        width: u16,
        height: u16,
        camera: Camera,
    ) -> Result<Self, DataError> {
        volume.validate()?;
        let scene = Scene3D::new(width, height, camera)
            .map_err(|error| DataError::new(error.to_string()))?;
        let mut plot = Self::new(scene)?;
        plot.volume = Some(volume);
        plot.colorbar = true;
        Ok(plot)
    }
    /// 替换相机。
    pub fn with_camera(mut self, camera: Camera) -> Self {
        self.scene.camera = camera;
        self
    }
    /// 设置标题。
    pub fn with_title(mut self, title: impl Into<String>) -> Self {
        self.title = title.into();
        self
    }
    /// 设置背景色。
    pub fn with_background(mut self, background: Color) -> Self {
        self.background = background;
        self.scene.background = background;
        self
    }
    /// 设置三维坐标轴。
    pub fn with_axes(mut self, axes: Axes3D) -> Self {
        self.axes = Some(axes);
        self
    }
    /// 设置体数据和体渲染配置。
    pub fn with_volume(mut self, volume: Volume, options: VolumeRenderOptions) -> Self {
        self.volume = Some(volume);
        self.volume_options = options;
        self
    }
    /// 设置色图，并把体渲染的传递函数同步为同色图。
    pub fn with_color_map(mut self, color_map: ColorMap) -> Self {
        self.volume_options.transfer = TransferFunction::from_color_map(&color_map, 200);
        self.color_map = color_map;
        self
    }
    /// 设置色条和体渲染的显式值域；要求有限且 `min < max`。
    pub fn with_color_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        if !min.is_finite() || !max.is_finite() || min >= max {
            return Err(DataError::new(
                "plot3d color range must be finite with min < max",
            ));
        }
        self.color_range = Some((min, max));
        self.volume_options.value_range = Some((min, max));
        Ok(self)
    }
    /// 设置是否显示右侧色条。
    pub fn with_colorbar(mut self, show: bool) -> Self {
        self.colorbar = show;
        self
    }
    /// 追加一条图例。
    pub fn with_legend_entry(mut self, color: Color, label: impl Into<String>) -> Self {
        self.legend.push((color, label.into()));
        self
    }
    /// 启用光照；同时作用于网格和体渲染。
    pub fn with_lighting(mut self, lighting: Lighting) -> Self {
        self.lighting = Some(lighting);
        self.volume_options.lighting = Some(lighting);
        self
    }
    /// 设置裁剪平面；同时作用于几何和体渲染。
    pub fn with_clip(mut self, clip: ClipPlane) -> Self {
        self.clip = Some(clip);
        self.volume_options.clip = Some(clip);
        self
    }
    /// 设置光栅化抗锯齿/背面剔除选项。
    pub fn with_options(mut self, options: RenderOptions) -> Self {
        self.options = options;
        self
    }
    /// 渲染整张 3D 图，并用 TrueType 字体绘制标题、坐标轴、色条与图例。
    pub fn render(&self, font: &Font, style: &TextStyle) -> Result<Image, DataError> {
        if self.width == 0 || self.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "plot3d needs a non-empty viewport and positive font size",
            ));
        }
        self.scene
            .validate()
            .map_err(|error| DataError::new(error.to_string()))?;
        let mut image = match &self.volume {
            Some(volume) => {
                let mut options = self.volume_options.clone();
                options.value_range = self.color_range.or(options.value_range);
                options.lighting = self.lighting.or(options.lighting);
                options.clip = self.clip.or(options.clip);
                options.background = self.background;
                volume.render_dvr(self.width, self.height, &self.scene.camera, &options)?
            }
            _ => Image::new(self.width, self.height, self.background).map_err(|error| {
                DataError::new(format!("cannot allocate plot3d image: {error}"))
            })?,
        };
        let mut scene = self.scene.clone();
        scene.width = self.width;
        scene.height = self.height;
        scene.background = [0, 0, 0, 0];
        if let Some(lighting) = self.lighting {
            for mesh in &mut scene.meshes {
                let shaded = shade_mesh(mesh, &lighting, true)?;
                *mesh = shaded;
            }
        }
        if let Some(axes) = &self.axes {
            scene.add_lines(axes.lines()?);
        }
        let scene = match self.clip {
            Some(plane) => clip_scene(&scene, &plane)?,
            None => scene,
        };
        if !scene.points.is_empty() || !scene.lines.is_empty() || !scene.meshes.is_empty() {
            let layer = self
                .options
                .render(&scene)
                .map_err(|error| DataError::new(error.to_string()))?;
            image
                .composite_over(&layer.rgba)
                .map_err(|error| DataError::new(error.to_string()))?;
        }
        if let Some(axes) = &self.axes {
            draw_axes_labels(
                &mut image,
                axes,
                &self.scene.camera,
                self.width,
                self.height,
                font,
                style,
            )?;
        }
        let center = TextStyle {
            align: TextAlign::Center,
            wrap_width: 0,
            ..*style
        };
        if !self.title.is_empty() {
            draw_text(
                &mut image,
                font,
                i32::from(self.width) / 2,
                4,
                &center,
                &self.title,
            );
        }
        if self.colorbar {
            let (low, high) = self.colorbar_range()?;
            let bar_height = self.height.saturating_sub(56);
            if bar_height < 16 || self.width < 96 {
                return Err(DataError::new(
                    "plot3d viewport is too small for the colorbar",
                ));
            }
            let bar_x = i32::from(self.width).saturating_sub(74);
            draw_colorbar(
                &mut image,
                bar_x,
                30,
                12,
                bar_height,
                &self.color_map,
                low,
                high,
                font,
                style,
            )?;
        }
        if !self.legend.is_empty() {
            let entries: Vec<(Color, &str)> = self
                .legend
                .iter()
                .map(|(color, label)| (*color, label.as_str()))
                .collect();
            draw_legend(&mut image, 10, 30, &entries, font, style)?;
        }
        Ok(image)
    }

    pub(crate) fn in_cell(
        &self,
        width: u16,
        height: u16,
        font: &Font,
        style: &TextStyle,
    ) -> Result<Image, DataError> {
        let mut cell = self.clone();
        cell.width = width;
        cell.height = height;
        cell.scene.width = width;
        cell.scene.height = height;
        cell.render(font, style)
    }

    fn colorbar_range(&self) -> Result<(f64, f64), DataError> {
        if let Some((min, max)) = self.color_range {
            return Ok((min, max));
        }
        if let Some((min, max)) = self.volume_options.value_range {
            return Ok((min, max));
        }
        let Some(volume) = &self.volume else {
            return Err(DataError::new(
                "plot3d colorbar needs an explicit color range or volume",
            ));
        };
        let mut low = f64::INFINITY;
        let mut high = f64::NEG_INFINITY;
        for &value in &volume.values {
            low = low.min(value);
            high = high.max(value);
        }
        if !low.is_finite() || !high.is_finite() {
            return Err(DataError::new("plot3d volume has no finite values"));
        }
        if high <= low {
            let pad = if low == 0.0 {
                1.0
            } else {
                (low.abs() * 0.1).max(0.5)
            };
            return Ok((low - pad, high + pad));
        }
        Ok((low, high))
    }
}

impl FigurePanel {
    /// 用高层 3D 图创建面板。
    pub fn plot3d(plot: Plot3D) -> Self {
        Self {
            label: String::new(),
            content: PanelContent::Plot3D(Box::new(plot)),
        }
    }
}

impl Axes3D {
    /// 用 TrueType 字体把刻度与轴标题绘制到图像上，返回实际绘制的标签数。
    ///
    /// 这是旧的 3×5 ASCII [`Axes3D::overlay`] 的发布级替代；屏幕空间避让策略与
    /// [`draw_axes_labels`] 相同。
    pub fn draw_labels(
        &self,
        image: &mut Image,
        camera: &Camera,
        font: &Font,
        style: &TextStyle,
    ) -> Result<usize, DataError> {
        draw_axes_labels(image, self, camera, image.width, image.height, font, style)
    }
}
