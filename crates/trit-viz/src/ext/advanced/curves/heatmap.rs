mod draw;
mod vector;
use super::Plot1D;
use crate::ext::advanced::Plot3D;
use crate::ext::advanced::npy::NpyArray;
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text};
use crate::ext::advanced::ttf::Font;
use crate::ext::{ColorMap, DataError};
use crate::{Color, Image};
pub use vector::{HeatmapLayer, QuiverLayer, StreamlineLayer};
/// 输出到 [`Image`] 的二维标量热力图（矩阵伪彩色图）。
///
/// 数据按 C 行主序存放，第 0 行画在顶部。默认坐标范围是列/行索引
/// `(0, cols, rows, 0)`（`x` 自左向右、`y` 自上向下）；可用 [`Heatmap::with_extent`]
/// 改成物理坐标。非有限值（NaN/Inf）以背景色显示，不参与自动值域计算。
#[derive(Debug, Clone, PartialEq)]
pub struct Heatmap {
    /// 输出宽度（像素）。
    pub width: u16,
    /// 输出高度（像素）。
    pub height: u16,
    /// 背景直通 RGBA8 颜色。
    pub background: Color,
    /// 图表标题。
    pub title: String,
    /// 横轴标题。
    pub x_label: String,
    /// 纵轴标题。
    pub y_label: String,
    /// 矩阵行数。
    pub rows: usize,
    /// 矩阵列数。
    pub cols: usize,
    /// C 行主序的矩阵数据；长度必须等于 `rows × cols`。
    pub data: Vec<f64>,
    /// 值到颜色的映射。
    pub color_map: ColorMap,
    /// 显式值域；`None` 时按有限数据自动计算。
    pub value_range: Option<(f64, f64)>,
    /// 显式坐标范围 `(x_min, x_max, y_bottom, y_top)`；`None` 时使用矩阵索引。
    pub extent: Option<(f64, f64, f64, f64)>,
    /// 是否绘制右侧色条。
    pub colorbar: bool,
    /// 叠加在热力图上的向量场图层。
    pub(crate) layers: Vec<HeatmapLayer>,
}
impl Heatmap {
    /// 创建热力图；`rows`、`cols` 必须非零且 `data` 长度匹配。
    pub fn new(
        width: u16,
        height: u16,
        rows: usize,
        cols: usize,
        data: Vec<f64>,
    ) -> Result<Self, DataError> {
        if rows == 0 || cols == 0 {
            return Err(DataError::new("heatmap needs non-zero rows and cols"));
        }
        let expected = rows
            .checked_mul(cols)
            .ok_or_else(|| DataError::new("heatmap dimensions overflow"))?;
        if data.len() != expected {
            return Err(DataError::new(format!(
                "heatmap has {} values, expected {expected}",
                data.len()
            )));
        }
        Ok(Self {
            width,
            height,
            background: [16, 20, 28, 255],
            title: String::new(),
            x_label: String::new(),
            y_label: String::new(),
            rows,
            cols,
            data,
            color_map: ColorMap::viridis(),
            value_range: None,
            extent: None,
            colorbar: true,
            layers: Vec::new(),
        })
    }
    /// 从二维 [`NpyArray`] 创建热力图；非二维数组返回错误。
    pub fn from_npy(array: &NpyArray, width: u16, height: u16) -> Result<Self, DataError> {
        let shape = array.shape();
        if shape.len() != 2 {
            return Err(DataError::new(format!(
                "heatmap needs a two-dimensional NPY array, got shape {shape:?}"
            )));
        }
        Self::new(width, height, shape[0], shape[1], array.data().to_vec())
    }
    /// 设置标题。
    pub fn with_title(mut self, title: impl Into<String>) -> Self {
        self.title = title.into();
        self
    }
    /// 设置横轴和纵轴标题。
    pub fn with_labels(mut self, x_label: impl Into<String>, y_label: impl Into<String>) -> Self {
        self.x_label = x_label.into();
        self.y_label = y_label.into();
        self
    }
    /// 设置背景色。
    pub fn with_background(mut self, background: Color) -> Self {
        self.background = background;
        self
    }
    /// 设置色图。
    pub fn with_color_map(mut self, color_map: impl Into<ColorMap>) -> Self {
        self.color_map = color_map.into();
        self
    }
    /// 设置显式值域；要求有限且 `min < max`。
    pub fn with_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        validate_range(min, max)?;
        self.value_range = Some((min, max));
        Ok(self)
    }
    /// 设置坐标范围 `(x_min, x_max, y_bottom, y_top)`。
    ///
    /// 要求所有值有限、`x_min < x_max` 且 `y_bottom != y_top`；`y_top < y_bottom`
    /// 表示纵轴数值向下增大（矩阵索引默认方向）。
    pub fn with_extent(
        mut self,
        x_min: f64,
        x_max: f64,
        y_bottom: f64,
        y_top: f64,
    ) -> Result<Self, DataError> {
        validate_extent(x_min, x_max, y_bottom, y_top)?;
        self.extent = Some((x_min, x_max, y_bottom, y_top));
        Ok(self)
    }

    /// 设置是否显示右侧色条。
    pub fn with_colorbar(mut self, show: bool) -> Self {
        self.colorbar = show;
        self
    }

    /// 渲染热力图。
    pub fn render(&self, font: &Font, style: &TextStyle) -> Result<Image, DataError> {
        if self.width == 0 || self.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "heatmap needs a non-empty viewport and positive font size",
            ));
        }
        if self.rows == 0 || self.cols == 0 {
            return Err(DataError::new("heatmap needs non-zero rows and cols"));
        }
        let expected = self
            .rows
            .checked_mul(self.cols)
            .ok_or_else(|| DataError::new("heatmap dimensions overflow"))?;
        if self.data.len() != expected {
            return Err(DataError::new(format!(
                "heatmap has {} values, expected {expected}",
                self.data.len()
            )));
        }
        let (low, high) = self.resolve_value_range()?;
        let extent = self
            .extent
            .unwrap_or((0.0, self.cols as f64, self.rows as f64, 0.0));
        validate_extent(extent.0, extent.1, extent.2, extent.3)?;
        self.validate_layers(extent)?;
        draw::render_heatmap(self, font, style, low, high, extent)
    }

    fn resolve_value_range(&self) -> Result<(f64, f64), DataError> {
        if let Some((min, max)) = self.value_range {
            validate_range(min, max)?;
            return Ok((min, max));
        }
        let mut low = f64::INFINITY;
        let mut high = f64::NEG_INFINITY;
        for &value in &self.data {
            if value.is_finite() {
                low = low.min(value);
                high = high.max(value);
            }
        }
        if !low.is_finite() || !high.is_finite() {
            return Err(DataError::new(
                "heatmap has no finite value for automatic range",
            ));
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

/// 子图面板的内容。
#[derive(Debug, Clone, PartialEq)]
pub enum PanelContent {
    /// 1D 曲线图面板。
    Curve(Plot1D),
    /// 2D 热力图面板。
    Heatmap(Heatmap),
    /// 3D 场景/体渲染面板。
    Plot3D(Box<Plot3D>),
}

/// 多子图版式中的一个面板及其角标。
#[derive(Debug, Clone, PartialEq)]
pub struct FigurePanel {
    /// 绘制在面板左上角的角标（例如 `(a)`）；空字符串不绘制。
    pub label: String,
    /// 面板内容。
    pub content: PanelContent,
}

impl FigurePanel {
    /// 用 1D 曲线图创建面板。
    pub fn curve(plot: Plot1D) -> Self {
        Self {
            label: String::new(),
            content: PanelContent::Curve(plot),
        }
    }

    /// 用 2D 热力图创建面板。
    pub fn heatmap(plot: Heatmap) -> Self {
        Self {
            label: String::new(),
            content: PanelContent::Heatmap(plot),
        }
    }

    /// 设置面板角标。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }
}

/// 把多个曲线图/热力图排成等尺寸网格的科研多子图。
///
/// 面板按行主序依次填入网格；渲染时每个面板会被重新排版到所在单元格的尺寸。
#[derive(Debug, Clone, PartialEq)]
pub struct Figure {
    /// 输出宽度（像素）。
    pub width: u16,
    /// 输出高度（像素）。
    pub height: u16,
    /// 背景直通 RGBA8 颜色。
    pub background: Color,
    /// 整张图的标题。
    pub title: String,
    /// 网格行数。
    pub rows: usize,
    /// 网格列数。
    pub cols: usize,
    /// 单元格间距（像素）。
    pub gap: u16,
    /// 面板列表，按行主序填充。
    pub panels: Vec<FigurePanel>,
}

impl Figure {
    /// 创建指定尺寸与网格的空多子图。
    pub fn new(width: u16, height: u16, rows: usize, cols: usize) -> Result<Self, DataError> {
        if rows == 0 || cols == 0 {
            return Err(DataError::new("figure needs non-zero rows and cols"));
        }
        Ok(Self {
            width,
            height,
            background: [16, 20, 28, 255],
            title: String::new(),
            rows,
            cols,
            gap: 10,
            panels: Vec::new(),
        })
    }

    /// 设置整张图的标题。
    pub fn with_title(mut self, title: impl Into<String>) -> Self {
        self.title = title.into();
        self
    }

    /// 设置背景色。
    pub fn with_background(mut self, background: Color) -> Self {
        self.background = background;
        self
    }

    /// 设置单元格间距（像素）。
    pub fn with_gap(mut self, gap: u16) -> Self {
        self.gap = gap;
        self
    }

    /// 按行主序追加一个面板。
    pub fn with_panel(mut self, panel: FigurePanel) -> Self {
        self.panels.push(panel);
        self
    }

    /// 渲染多子图。
    pub fn render(&self, font: &Font, style: &TextStyle) -> Result<Image, DataError> {
        if self.width == 0 || self.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "figure needs a non-empty viewport and positive font size",
            ));
        }
        if self.rows == 0 || self.cols == 0 {
            return Err(DataError::new("figure needs non-zero rows and cols"));
        }
        let capacity = self
            .rows
            .checked_mul(self.cols)
            .ok_or_else(|| DataError::new("figure grid dimensions overflow"))?;
        if self.panels.is_empty() {
            return Err(DataError::new("figure needs at least one panel"));
        }
        if self.panels.len() > capacity {
            return Err(DataError::new(format!(
                "figure has {} panels, grid holds at most {capacity}",
                self.panels.len()
            )));
        }
        let mut image = Image::new(self.width, self.height, self.background)
            .map_err(|error| DataError::new(format!("cannot allocate figure image: {error}")))?;
        let line_height = font.line_height(style.size).max(1);
        let center_style = TextStyle {
            align: TextAlign::Center,
            wrap_width: 0,
            ..*style
        };
        let mut content_top = 8_i32;
        if !self.title.is_empty() {
            draw_text(
                &mut image,
                font,
                i32::from(self.width) / 2,
                4,
                &center_style,
                &self.title,
            );
            content_top = 4_i32.saturating_add(line_height).saturating_add(6);
        }
        let outer = 8_i32;
        let gap = i32::from(self.gap);
        let cols =
            i32::try_from(self.cols).map_err(|_| DataError::new("figure has too many columns"))?;
        let rows =
            i32::try_from(self.rows).map_err(|_| DataError::new("figure has too many rows"))?;
        let avail_w = i32::from(self.width) - 2 * outer - gap * (cols - 1);
        let avail_h = i32::from(self.height) - content_top - outer - gap * (rows - 1);
        let cell_w = avail_w / cols;
        let cell_h = avail_h / rows;
        if cell_w < 32 || cell_h < 32 {
            return Err(DataError::new(
                "figure cells are too small for the viewport and labels",
            ));
        }
        let cell_width = u16::try_from(cell_w).unwrap_or(u16::MAX);
        let cell_height = u16::try_from(cell_h).unwrap_or(u16::MAX);
        let label_style = TextStyle {
            align: TextAlign::Left,
            wrap_width: 0,
            ..*style
        };
        for (index, panel) in self.panels.iter().enumerate() {
            let row = (index / self.cols) as i32;
            let col = (index % self.cols) as i32;
            let x = outer + col * (cell_w + gap);
            let y = content_top + row * (cell_h + gap);
            let rendered = match &panel.content {
                PanelContent::Curve(plot) => {
                    let mut cell = plot.clone();
                    cell.width = cell_width;
                    cell.height = cell_height;
                    cell.render(font, style)?
                }
                PanelContent::Heatmap(plot) => {
                    let mut cell = plot.clone();
                    cell.width = cell_width;
                    cell.height = cell_height;
                    cell.render(font, style)?
                }
                PanelContent::Plot3D(plot) => plot.in_cell(cell_width, cell_height, font, style)?,
            };
            blit(&mut image, &rendered, x, y);
            if !panel.label.is_empty() {
                draw_text(
                    &mut image,
                    font,
                    x.saturating_add(4),
                    y.saturating_add(4),
                    &label_style,
                    &panel.label,
                );
            }
        }
        Ok(image)
    }
}

fn validate_range(min: f64, max: f64) -> Result<(), DataError> {
    if !min.is_finite() || !max.is_finite() || min >= max {
        return Err(DataError::new(
            "heatmap range must be finite with min < max",
        ));
    }
    Ok(())
}

fn validate_extent(x_min: f64, x_max: f64, y_bottom: f64, y_top: f64) -> Result<(), DataError> {
    if !x_min.is_finite()
        || !x_max.is_finite()
        || !y_bottom.is_finite()
        || !y_top.is_finite()
        || x_min >= x_max
        || y_bottom == y_top
    {
        return Err(DataError::new(
            "heatmap extent must be finite with x_min < x_max and y_bottom != y_top",
        ));
    }
    Ok(())
}

fn blit(dst: &mut Image, src: &Image, x: i32, y: i32) {
    let dst_width = i32::from(dst.width);
    let dst_height = i32::from(dst.height);
    let src_width = usize::from(src.width);
    for (sy, row) in src.rgba.chunks_exact(4 * src_width).enumerate() {
        let dy = y.saturating_add(sy as i32);
        if dy < 0 || dy >= dst_height {
            continue;
        }
        for (sx, source) in row.as_chunks::<4>().0.iter().enumerate() {
            let dx = x.saturating_add(sx as i32);
            if dx < 0 || dx >= dst_width {
                continue;
            }
            let alpha = u32::from(source[3]);
            if alpha == 0 {
                continue;
            }
            let offset = 4 * (dy as usize * usize::from(dst.width) + dx as usize);
            let pixel = &mut dst.rgba[offset..offset + 4];
            let keep = 255 - alpha;
            for channel in 0..3 {
                let under = (u32::from(pixel[channel]) * keep + 127) / 255;
                pixel[channel] = (u32::from(source[channel]) + under).min(255) as u8;
            }
            let under_alpha = (u32::from(pixel[3]) * keep + 127) / 255;
            pixel[3] = (alpha + under_alpha).min(255) as u8;
        }
    }
}
