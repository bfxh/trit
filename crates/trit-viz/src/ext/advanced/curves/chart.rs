mod primitives;
mod render;

use super::{AxisScale, CurveSeries, Plot1D, resolve_range, validate_range, validate_series};
use crate::ext::DataError;
use crate::ext::advanced::text::TextStyle;
use crate::ext::advanced::ttf::Font;
use crate::{Color, Image};

/// 柱状图或直方图的一组竖直柱体。
#[derive(Debug, Clone, PartialEq)]
pub struct BarSeries {
    /// 每个柱体的横坐标中心；与 [`BarSeries::heights`] 等长。
    pub centers: Vec<f64>,
    /// 每个柱体的纵向高度；与 [`BarSeries::centers`] 等长。
    pub heights: Vec<f64>,
    /// 柱体宽度（与横轴同单位），必须有限且大于 0。
    pub width: f64,
    /// 填充颜色（直通 RGBA8，可带透明度）。
    pub color: Color,
    /// 柱体起始基线，默认 0。
    pub baseline: f64,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
}

impl BarSeries {
    /// 由柱体中心与高度构造柱状图；长度必须一致且非空，数值必须有限。
    pub fn bars(
        centers: Vec<f64>,
        heights: Vec<f64>,
        width: f64,
        color: Color,
    ) -> Result<Self, DataError> {
        let series = Self {
            centers,
            heights,
            width,
            color,
            baseline: 0.0,
            label: String::new(),
        };
        series.validate()?;
        Ok(series)
    }

    /// 对有限样本按等宽箱统计频数并构造直方图柱体。
    pub fn histogram(samples: &[f64], bins: usize, color: Color) -> Result<Self, DataError> {
        if samples.is_empty() {
            return Err(DataError::new("histogram needs at least one sample"));
        }
        if bins == 0 {
            return Err(DataError::new("histogram needs at least one bin"));
        }
        if samples.iter().any(|value| !value.is_finite()) {
            return Err(DataError::new("histogram samples must be finite"));
        }
        let mut low = f64::INFINITY;
        let mut high = f64::NEG_INFINITY;
        for &value in samples {
            low = low.min(value);
            high = high.max(value);
        }
        if high <= low {
            low -= 0.5;
            high += 0.5;
        }
        let width = (high - low) / bins as f64;
        let mut counts = vec![0.0_f64; bins];
        for &value in samples {
            let slot = ((value - low) / width).floor() as usize;
            counts[slot.min(bins - 1)] += 1.0;
        }
        let centers = (0..bins)
            .map(|index| low + (index as f64 + 0.5) * width)
            .collect();
        Self::bars(centers, counts, width, color)
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }

    /// 设置柱体起始基线；要求有限。
    pub fn with_baseline(mut self, baseline: f64) -> Result<Self, DataError> {
        if !baseline.is_finite() {
            return Err(DataError::new("bar baseline must be finite"));
        }
        self.baseline = baseline;
        Ok(self)
    }

    fn validate(&self) -> Result<(), DataError> {
        if self.centers.is_empty() || self.centers.len() != self.heights.len() {
            return Err(DataError::new(
                "bar centers and heights must have the same non-zero length",
            ));
        }
        if self.centers.iter().any(|value| !value.is_finite())
            || self.heights.iter().any(|value| !value.is_finite())
        {
            return Err(DataError::new("bar centers and heights must be finite"));
        }
        if !self.width.is_finite() || self.width <= 0.0 {
            return Err(DataError::new("bar width must be finite and positive"));
        }
        if !self.baseline.is_finite() {
            return Err(DataError::new("bar baseline must be finite"));
        }
        Ok(())
    }
}

/// 折线上下界之间的填充阴影带（`fill_between`）。
#[derive(Debug, Clone, PartialEq)]
pub struct BandSeries {
    /// 横坐标；与 [`BandSeries::lower`]、[`BandSeries::upper`] 等长，允许 NaN/Inf 断点。
    pub x: Vec<f64>,
    /// 下边界；非有限值处断开填充，有限值必须不大于上边界。
    pub lower: Vec<f64>,
    /// 上边界；非有限值处断开填充。
    pub upper: Vec<f64>,
    /// 填充颜色（直通 RGBA8，通常带透明度）。
    pub color: Color,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
}

impl BandSeries {
    /// 构造阴影带；要求至少两个点、三组坐标等长，且有限上下界满足 `lower <= upper`。
    pub fn new(
        x: Vec<f64>,
        lower: Vec<f64>,
        upper: Vec<f64>,
        color: Color,
    ) -> Result<Self, DataError> {
        if x.len() < 2 || x.len() != lower.len() || x.len() != upper.len() {
            return Err(DataError::new(
                "band x, lower and upper must have the same length of at least 2",
            ));
        }
        for index in 0..x.len() {
            if lower[index].is_finite() && upper[index].is_finite() && lower[index] > upper[index] {
                return Err(DataError::new(format!(
                    "band lower bound exceeds upper bound at point {index}"
                )));
            }
        }
        Ok(Self {
            x,
            lower,
            upper,
            color,
            label: String::new(),
        })
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }
}

/// 右侧第二纵轴及其数据系列。
#[derive(Debug, Clone, PartialEq)]
pub struct SecondaryAxis {
    /// 右侧纵轴标题。
    pub label: String,
    /// 右侧纵轴缩放方式。
    pub scale: AxisScale,
    /// 显式右侧纵轴范围；`None` 时按系列自动计算。
    pub range: Option<(f64, f64)>,
    /// 映射到右侧纵轴的曲线系列；至少需要一个系列。
    pub series: Vec<CurveSeries>,
}

impl SecondaryAxis {
    /// 创建带标题的右侧纵轴配置。
    pub fn new(label: impl Into<String>) -> Self {
        Self {
            label: label.into(),
            scale: AxisScale::Linear,
            range: None,
            series: Vec::new(),
        }
    }

    /// 设置右侧纵轴缩放方式。
    pub fn with_scale(mut self, scale: AxisScale) -> Self {
        self.scale = scale;
        self
    }

    /// 设置显式右侧纵轴范围；要求有限且 `min < max`，对数轴还要求 `min > 0`。
    pub fn with_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        validate_range(min, max)?;
        if self.scale == AxisScale::Log10 && min <= 0.0 {
            return Err(DataError::new("logarithmic plot range must be positive"));
        }
        self.range = Some((min, max));
        Ok(self)
    }

    /// 向右侧纵轴追加一个曲线系列。
    pub fn with_series(mut self, series: CurveSeries) -> Self {
        self.series.push(series);
        self
    }
}

/// 图表中的数据坐标文本注释，可选从文本锚点指向目标点的箭头。
#[derive(Debug, Clone, PartialEq)]
pub struct ChartAnnotation {
    /// 文本锚点（以及箭头起点）的横坐标。
    pub x: f64,
    /// 文本锚点（以及箭头起点）的纵坐标。
    pub y: f64,
    /// 注释文本；空字符串表示只画箭头。
    pub text: String,
    /// 文本与箭头颜色。
    pub color: Color,
    /// 箭头目标点；`None` 时只画文本。
    pub arrow: Option<(f64, f64)>,
}

impl ChartAnnotation {
    /// 在数据坐标 `(x, y)` 创建文本注释；坐标必须有限。
    pub fn new(x: f64, y: f64, text: impl Into<String>, color: Color) -> Result<Self, DataError> {
        if !x.is_finite() || !y.is_finite() {
            return Err(DataError::new("annotation position must be finite"));
        }
        Ok(Self {
            x,
            y,
            text: text.into(),
            color,
            arrow: None,
        })
    }

    /// 添加从注释锚点指向 `(target_x, target_y)` 的箭头；目标坐标必须有限。
    pub fn with_arrow(mut self, target_x: f64, target_y: f64) -> Result<Self, DataError> {
        if !target_x.is_finite() || !target_y.is_finite() {
            return Err(DataError::new("annotation arrow target must be finite"));
        }
        self.arrow = Some((target_x, target_y));
        Ok(self)
    }
}

/// 出版级 1D/2D 单坐标系图表。
///
/// 在 [`Plot1D`] 基础上增加柱状图/直方图（[`BarSeries`]）、`fill_between` 阴影带
/// （[`BandSeries`]）、右侧双纵轴（[`SecondaryAxis`]）、次刻度以及箭头/文本注释
/// （[`ChartAnnotation`]）。基础画布、标题、坐标轴、主曲线与图例布局仍由
/// [`Chart::base`] 配置；默认不启用新增图层时保持与 `Plot1D` 相同的视觉语言。
#[derive(Debug, Clone, PartialEq)]
pub struct Chart {
    /// 基础画布、坐标轴配置与主纵轴曲线系列。
    pub base: Plot1D,
    /// 柱状图/直方图系列，绘制在主曲线后方。
    pub bars: Vec<BarSeries>,
    /// 阴影带系列，绘制在柱体之后、主曲线之前。
    pub bands: Vec<BandSeries>,
    /// 右侧第二纵轴及对应曲线系列。
    pub secondary: Option<SecondaryAxis>,
    /// 文本与箭头注释，绘制在数据与曲线之上。
    pub annotations: Vec<ChartAnnotation>,
    /// 是否在主/次坐标轴外侧绘制次刻度。
    pub minor_ticks: bool,
}

impl Chart {
    /// 创建指定像素尺寸的空图表。
    pub fn new(width: u16, height: u16) -> Self {
        Self {
            base: Plot1D::new(width, height),
            bars: Vec::new(),
            bands: Vec::new(),
            secondary: None,
            annotations: Vec::new(),
            minor_ticks: false,
        }
    }

    /// 复用已有 [`Plot1D`] 的画布、标题、坐标轴、系列与图例配置。
    pub fn from_plot(plot: Plot1D) -> Self {
        Self {
            base: plot,
            bars: Vec::new(),
            bands: Vec::new(),
            secondary: None,
            annotations: Vec::new(),
            minor_ticks: false,
        }
    }

    /// 向主纵轴追加一个曲线系列。
    pub fn with_series(mut self, series: CurveSeries) -> Self {
        self.base.series.push(series);
        self
    }

    /// 追加一组柱体或直方图。
    pub fn with_bars(mut self, bars: BarSeries) -> Self {
        self.bars.push(bars);
        self
    }

    /// 追加一条阴影带。
    pub fn with_band(mut self, band: BandSeries) -> Self {
        self.bands.push(band);
        self
    }

    /// 设置右侧第二纵轴（覆盖已有配置）。
    pub fn with_secondary(mut self, axis: SecondaryAxis) -> Self {
        self.secondary = Some(axis);
        self
    }

    /// 追加一条文本/箭头注释。
    pub fn with_annotation(mut self, annotation: ChartAnnotation) -> Self {
        self.annotations.push(annotation);
        self
    }

    /// 打开或关闭次刻度。
    pub fn with_minor_ticks(mut self, show: bool) -> Self {
        self.minor_ticks = show;
        self
    }

    /// 渲染图表。
    pub fn render(&self, font: &Font, style: &TextStyle) -> Result<Image, DataError> {
        if self.base.width == 0 || self.base.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "plot needs a non-empty viewport and positive font size",
            ));
        }
        for series in &self.base.series {
            validate_series(series)?;
        }
        for bars in &self.bars {
            bars.validate()?;
        }
        for band in &self.bands {
            if band.x.len() < 2
                || band.x.len() != band.lower.len()
                || band.x.len() != band.upper.len()
            {
                return Err(DataError::new(
                    "band x, lower and upper must have the same length of at least 2",
                ));
            }
            for index in 0..band.x.len() {
                if band.lower[index].is_finite()
                    && band.upper[index].is_finite()
                    && band.lower[index] > band.upper[index]
                {
                    return Err(DataError::new(format!(
                        "band lower bound exceeds upper bound at point {index}"
                    )));
                }
            }
        }
        if self.base.series.is_empty() && self.bars.is_empty() && self.bands.is_empty() {
            return Err(DataError::new(
                "chart needs at least one series, bar set or band",
            ));
        }
        if self.base.y_scale == AxisScale::Log10 && !self.bars.is_empty() {
            return Err(DataError::new("bars require a linear y axis"));
        }
        if self.base.x_scale == AxisScale::Log10 {
            for bars in &self.bars {
                if bars
                    .centers
                    .iter()
                    .any(|center| center - bars.width * 0.5 <= 0.0)
                {
                    return Err(DataError::new(
                        "bars on a logarithmic x axis require positive edges",
                    ));
                }
            }
        }
        let secondary_range = if let Some(secondary) = &self.secondary {
            if secondary.series.is_empty() {
                return Err(DataError::new("secondary axis needs at least one series"));
            }
            for series in &secondary.series {
                validate_series(series)?;
            }
            Some(resolve_range(
                secondary.range,
                secondary.scale,
                &secondary.series,
                false,
            )?)
        } else {
            None
        };
        let (x_lo, x_hi) = resolve_x_range(self)?;
        let (y_lo, y_hi) = resolve_y_range(self)?;
        render::render_chart(
            self,
            font,
            style,
            render::AxesRanges {
                x_lo,
                x_hi,
                y_lo,
                y_hi,
                secondary: secondary_range,
            },
        )
    }
}

fn resolve_x_range(chart: &Chart) -> Result<(f64, f64), DataError> {
    if let Some((min, max)) = chart.base.x_range {
        validate_range(min, max)?;
        if chart.base.x_scale == AxisScale::Log10 && min <= 0.0 {
            return Err(DataError::new("logarithmic plot range must be positive"));
        }
        return Ok((min, max));
    }
    let scale = chart.base.x_scale;
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    let mut consider = |value: f64| {
        if !value.is_finite() || (scale == AxisScale::Log10 && value <= 0.0) {
            return;
        }
        low = low.min(value);
        high = high.max(value);
    };
    for series in &chart.base.series {
        for (index, &value) in series.x.iter().enumerate() {
            let error = series.error_x.get(index).copied().unwrap_or(0.0);
            consider(value - error);
            consider(value + error);
        }
    }
    if let Some(secondary) = &chart.secondary {
        for series in &secondary.series {
            for (index, &value) in series.x.iter().enumerate() {
                let error = series.error_x.get(index).copied().unwrap_or(0.0);
                consider(value - error);
                consider(value + error);
            }
        }
    }
    for bars in &chart.bars {
        for &center in &bars.centers {
            consider(center - bars.width * 0.5);
            consider(center + bars.width * 0.5);
        }
    }
    for band in &chart.bands {
        for &value in &band.x {
            consider(value);
        }
    }
    if !low.is_finite() || !high.is_finite() {
        return Err(DataError::new(
            "chart has no finite value usable on the x axis",
        ));
    }
    Ok(pad_range(low, high, scale))
}

fn resolve_y_range(chart: &Chart) -> Result<(f64, f64), DataError> {
    if let Some((min, max)) = chart.base.y_range {
        validate_range(min, max)?;
        if chart.base.y_scale == AxisScale::Log10 && min <= 0.0 {
            return Err(DataError::new("logarithmic plot range must be positive"));
        }
        return Ok((min, max));
    }
    let scale = chart.base.y_scale;
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    let mut consider = |value: f64| {
        if !value.is_finite() || (scale == AxisScale::Log10 && value <= 0.0) {
            return;
        }
        low = low.min(value);
        high = high.max(value);
    };
    for series in &chart.base.series {
        for (index, &value) in series.y.iter().enumerate() {
            let error = series.error_y.get(index).copied().unwrap_or(0.0);
            consider(value - error);
            consider(value + error);
        }
    }
    for bars in &chart.bars {
        consider(bars.baseline);
        for &height in &bars.heights {
            consider(height);
        }
    }
    for band in &chart.bands {
        for &value in &band.lower {
            consider(value);
        }
        for &value in &band.upper {
            consider(value);
        }
    }
    if !low.is_finite() || !high.is_finite() {
        return Err(DataError::new(
            "chart has no finite value usable on the y axis",
        ));
    }
    Ok(pad_range(low, high, scale))
}

fn pad_range(low: f64, high: f64, scale: AxisScale) -> (f64, f64) {
    if scale == AxisScale::Log10 {
        let log_low = low.log10();
        let log_high = high.log10();
        let span = log_high - log_low;
        let pad = if span <= 0.0 { 0.25 } else { span * 0.05 };
        return (10_f64.powf(log_low - pad), 10_f64.powf(log_high + pad));
    }
    if high <= low {
        let pad = if low == 0.0 {
            1.0
        } else {
            (low.abs() * 0.1).max(0.5)
        };
        return (low - pad, high + pad);
    }
    let pad = (high - low) * 0.05;
    (low - pad, high + pad)
}
