mod chart;
mod draw;
mod heatmap;
mod svg;
use crate::ext::{DataError, advanced::text::TextStyle, advanced::ttf::Font};
use crate::{Color, Image};
pub use chart::{
    BandSeries, BarSeries, BoxSeries, Chart, ChartAnnotation, ContourSeries,
    DistributionOrientation, ErrorBandSeries, SecondaryAxis, StepSeries, StepStyle, ViolinSeries,
};
pub use heatmap::{
    ContourLayer, Figure, FigureCell, FigurePanel, Heatmap, HeatmapLayer, PanelContent,
};
pub use heatmap::{QuiverLayer, StreamlineLayer};
/// 一维曲线图的坐标轴缩放方式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AxisScale {
    /// 线性坐标。
    Linear,
    /// 以 10 为底的对数坐标；非正值会被跳过。
    Log10,
}
impl AxisScale {
    fn transform(self, value: f64) -> Option<f64> {
        if !value.is_finite() {
            return None;
        }
        match self {
            Self::Linear => Some(value),
            Self::Log10 => (value > 0.0).then(|| value.log10()),
        }
    }
}
/// 1D 曲线图中的一个数据系列（折线、散点，或带对称误差棒的组合）。
#[derive(Debug, Clone, PartialEq)]
pub struct CurveSeries {
    /// 横坐标；与 [`CurveSeries::y`] 等长，允许 NaN/Inf 作为断点。
    pub x: Vec<f64>,
    /// 纵坐标；与 [`CurveSeries::x`] 等长，允许 NaN/Inf 作为断点。
    pub y: Vec<f64>,
    /// 线、标记和误差棒的直通 RGBA8 颜色。
    pub color: Color,
    /// 折线线宽（像素），至少按 1 绘制。
    pub line_width: u16,
    /// 是否连接相邻有效点绘制折线。
    pub show_lines: bool,
    /// 是否绘制数据点标记。
    pub show_markers: bool,
    /// 标记半径（像素）。
    pub marker_radius: u16,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
    /// 对称 x 误差；为空或与 `x` 等长，元素必须有限且非负。
    pub error_x: Vec<f64>,
    /// 对称 y 误差；为空或与 `x` 等长，元素必须有限且非负。
    pub error_y: Vec<f64>,
}
impl CurveSeries {
    /// 构造折线系列；`x` 与 `y` 必须等长且非空。
    pub fn line(x: Vec<f64>, y: Vec<f64>, color: Color) -> Result<Self, DataError> {
        validate_points(&x, &y)?;
        Ok(Self {
            x,
            y,
            color,
            line_width: 2,
            show_lines: true,
            show_markers: false,
            marker_radius: 2,
            label: String::new(),
            error_x: Vec::new(),
            error_y: Vec::new(),
        })
    }
    /// 构造纯散点系列。
    pub fn scatter(
        x: Vec<f64>,
        y: Vec<f64>,
        color: Color,
        marker_radius: u16,
    ) -> Result<Self, DataError> {
        let mut series = Self::line(x, y, color)?;
        series.show_lines = false;
        series.show_markers = true;
        series.marker_radius = marker_radius;
        Ok(series)
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }

    /// 设置折线线宽（像素）。
    pub fn with_line_width(mut self, width: u16) -> Self {
        self.line_width = width;
        self
    }

    /// 打开数据点标记并设置标记半径。
    pub fn with_markers(mut self, radius: u16) -> Self {
        self.show_markers = true;
        self.marker_radius = radius;
        self
    }

    /// 开关折线绘制。
    pub fn with_lines(mut self, show: bool) -> Self {
        self.show_lines = show;
        self
    }

    /// 设置对称 x 误差；长度必须与 `x` 相同，且全为有限非负数。
    pub fn with_error_x(mut self, errors: Vec<f64>) -> Result<Self, DataError> {
        validate_errors(&errors, self.x.len(), "x")?;
        self.error_x = errors;
        Ok(self)
    }

    /// 设置对称 y 误差；长度必须与 `y` 相同，且全为有限非负数。
    pub fn with_error_y(mut self, errors: Vec<f64>) -> Result<Self, DataError> {
        validate_errors(&errors, self.y.len(), "y")?;
        self.error_y = errors;
        Ok(self)
    }
}

/// 输出到 [`Image`] 的 1D 曲线图。
///
/// 支持多条折线/散点、对称误差棒、自动或显式坐标范围、线性/常用对数坐标、
/// TrueType 标题与坐标轴标签、自动刻度、网格和图例。数据与图像尺寸校验在
/// [`Plot1D::render`] 中进行。
#[derive(Debug, Clone, PartialEq)]
pub struct Plot1D {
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
    /// 横轴缩放方式。
    pub x_scale: AxisScale,
    /// 纵轴缩放方式。
    pub y_scale: AxisScale,
    /// 显式横轴范围；`None` 时自动计算。
    pub x_range: Option<(f64, f64)>,
    /// 显式纵轴范围；`None` 时自动计算。
    pub y_range: Option<(f64, f64)>,
    /// 是否绘制图例。
    pub legend: bool,
    /// 数据系列。
    pub series: Vec<CurveSeries>,
}

impl Plot1D {
    /// 创建指定像素尺寸的空图表。
    pub fn new(width: u16, height: u16) -> Self {
        Self {
            width,
            height,
            background: [16, 20, 28, 255],
            title: String::new(),
            x_label: String::new(),
            y_label: String::new(),
            x_scale: AxisScale::Linear,
            y_scale: AxisScale::Linear,
            x_range: None,
            y_range: None,
            legend: true,
            series: Vec::new(),
        }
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

    /// 设置显式横轴范围；要求有限且 `min < max`。
    pub fn with_x_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        validate_range(min, max)?;
        self.x_range = Some((min, max));
        Ok(self)
    }

    /// 设置显式纵轴范围；要求有限且 `min < max`。
    pub fn with_y_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        validate_range(min, max)?;
        self.y_range = Some((min, max));
        Ok(self)
    }

    /// 设置横轴缩放方式。
    pub fn with_x_scale(mut self, scale: AxisScale) -> Self {
        self.x_scale = scale;
        self
    }

    /// 设置纵轴缩放方式。
    pub fn with_y_scale(mut self, scale: AxisScale) -> Self {
        self.y_scale = scale;
        self
    }

    /// 设置是否显示图例。
    pub fn with_legend(mut self, show: bool) -> Self {
        self.legend = show;
        self
    }

    /// 追加一个数据系列。
    pub fn with_series(mut self, series: CurveSeries) -> Self {
        self.series.push(series);
        self
    }

    /// 渲染曲线图。
    pub fn render(&self, font: &Font, style: &TextStyle) -> Result<Image, DataError> {
        if self.width == 0 || self.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "plot needs a non-empty viewport and positive font size",
            ));
        }
        if self.series.is_empty() {
            return Err(DataError::new("plot needs at least one series"));
        }
        for series in &self.series {
            validate_series(series)?;
        }
        let (x_lo, x_hi) = resolve_range(self.x_range, self.x_scale, &self.series, true)?;
        let (y_lo, y_hi) = resolve_range(self.y_range, self.y_scale, &self.series, false)?;
        draw::render_plot(self, font, style, x_lo, x_hi, y_lo, y_hi)
    }
}
fn validate_range(min: f64, max: f64) -> Result<(), DataError> {
    if !min.is_finite() || !max.is_finite() || min >= max {
        return Err(DataError::new("plot range must be finite with min < max"));
    }
    Ok(())
}

fn validate_points(x: &[f64], y: &[f64]) -> Result<(), DataError> {
    if x.len() != y.len() || x.is_empty() {
        return Err(DataError::new(
            "curve x and y must have the same non-zero length",
        ));
    }
    Ok(())
}

fn validate_errors(errors: &[f64], expected: usize, axis: &str) -> Result<(), DataError> {
    if errors.len() != expected {
        return Err(DataError::new(format!(
            "curve error_{axis} has {} values, expected {expected}",
            errors.len()
        )));
    }
    if errors
        .iter()
        .any(|error| !error.is_finite() || *error < 0.0)
    {
        return Err(DataError::new(format!(
            "curve error_{axis} values must be finite and non-negative"
        )));
    }
    Ok(())
}
fn validate_series(series: &CurveSeries) -> Result<(), DataError> {
    validate_points(&series.x, &series.y)?;
    if !series.error_x.is_empty() {
        validate_errors(&series.error_x, series.x.len(), "x")?;
    }
    if !series.error_y.is_empty() {
        validate_errors(&series.error_y, series.y.len(), "y")?;
    }
    Ok(())
}

fn x_tick_target(width: u16) -> usize {
    (usize::from(width) / 80).clamp(2, 6)
}
fn y_tick_target(height: u16) -> usize {
    (usize::from(height) / 56).clamp(2, 6)
}
fn resolve_range(
    explicit: Option<(f64, f64)>,
    scale: AxisScale,
    series: &[CurveSeries],
    x_axis: bool,
) -> Result<(f64, f64), DataError> {
    if let Some((min, max)) = explicit {
        validate_range(min, max)?;
        if scale == AxisScale::Log10 && min <= 0.0 {
            return Err(DataError::new("logarithmic plot range must be positive"));
        }
        return Ok((min, max));
    }
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    for series in series {
        let values = if x_axis { &series.x } else { &series.y };
        let errors = if x_axis {
            &series.error_x
        } else {
            &series.error_y
        };
        for (index, &value) in values.iter().enumerate() {
            let error = errors.get(index).copied().unwrap_or(0.0);
            for candidate in [value - error, value + error] {
                if !candidate.is_finite() {
                    continue;
                }
                if scale == AxisScale::Log10 && candidate <= 0.0 {
                    continue;
                }
                low = low.min(candidate);
                high = high.max(candidate);
            }
        }
    }
    if !low.is_finite() || !high.is_finite() {
        return Err(DataError::new(
            "plot series has no finite value usable on this axis",
        ));
    }
    if scale == AxisScale::Log10 {
        let log_low = low.log10();
        let log_high = high.log10();
        let span = log_high - log_low;
        let pad = if span <= 0.0 { 0.25 } else { span * 0.05 };
        return Ok((10_f64.powf(log_low - pad), 10_f64.powf(log_high + pad)));
    }
    if high <= low {
        let pad = if low == 0.0 {
            1.0
        } else {
            (low.abs() * 0.1).max(0.5)
        };
        return Ok((low - pad, high + pad));
    }
    let pad = (high - low) * 0.05;
    Ok((low - pad, high + pad))
}
