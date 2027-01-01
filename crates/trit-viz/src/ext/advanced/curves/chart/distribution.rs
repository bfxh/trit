mod geometry;
mod options;
pub(super) mod svg;

use super::AxisScale;
use super::Chart;
use super::primitives::{ClipRect, draw_line, draw_marker, fill_polygon, fill_rect};
use super::render::{AxisWindow, Layout};
use crate::ext::DataError;
use crate::{Color, Image};

/// 分布图的排布方向。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DistributionOrientation {
    /// 类别位置沿横轴、样本值沿纵轴（默认）。
    Vertical,
    /// 类别位置沿纵轴、样本值沿横轴。
    Horizontal,
}

/// 箱线图系列：在若干横坐标位置绘制一个或多个样本组的五数概括。
///
/// 箱体覆盖第一到第三四分位数，中位数线加粗，须线延伸到 `1.5 × IQR` 围栏内的
/// 最小/最大样本，围栏外样本按离群点绘制。
#[derive(Debug, Clone, PartialEq)]
pub struct BoxSeries {
    /// 每个箱体的横坐标中心；与 [`BoxSeries::samples`] 等长。
    pub positions: Vec<f64>,
    /// 每个箱体的样本组；每组至少一个有限样本。
    pub samples: Vec<Vec<f64>>,
    /// 箱体宽度（与横轴同单位），必须有限且大于 0。
    pub width: f64,
    /// 箱体填充颜色（直通 RGBA8，可带透明度）。
    pub color: Color,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
    /// 是否绘制围栏外的离群点。
    pub show_outliers: bool,
    /// 排布方向。
    pub(super) orientation: DistributionOrientation,
    /// 是否叠加确定性抖动的样本散点。
    pub(super) show_points: bool,
    /// 散点半径（像素），至少为 1。
    pub(super) point_radius: u16,
}

impl BoxSeries {
    /// 构造箱线图系列；位置与样本组必须等长且非空，数值必须有限。
    pub fn new(
        positions: Vec<f64>,
        samples: Vec<Vec<f64>>,
        width: f64,
        color: Color,
    ) -> Result<Self, DataError> {
        let series = Self {
            positions,
            samples,
            width,
            color,
            label: String::new(),
            show_outliers: true,
            orientation: DistributionOrientation::Vertical,
            show_points: false,
            point_radius: 2,
        };
        series.validate()?;
        Ok(series)
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }

    /// 开关离群点绘制。
    pub fn with_outliers(mut self, show: bool) -> Self {
        self.show_outliers = show;
        self
    }

    pub(crate) fn validate(&self) -> Result<(), DataError> {
        validate_distribution(&self.positions, &self.samples, self.width)?;
        Ok(())
    }
}

/// 小提琴图系列：用高斯核密度估计展示各样本组的分布形状。
#[derive(Debug, Clone, PartialEq)]
pub struct ViolinSeries {
    /// 每个小提琴的横坐标中心；与 [`ViolinSeries::samples`] 等长。
    pub positions: Vec<f64>,
    /// 每个小提琴的样本组；每组至少一个有限样本。
    pub samples: Vec<Vec<f64>>,
    /// 小提琴最大宽度（与横轴同单位），必须有限且大于 0。
    pub width: f64,
    /// 小提琴填充颜色（直通 RGBA8，可带透明度）。
    pub color: Color,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
    /// 是否绘制中位数横线。
    pub show_median: bool,
    /// 核密度估计的纵向网格点数，范围为 4..=512。
    pub density_points: usize,
    /// 高斯核带宽缩放系数，必须有限且大于 0。
    pub bandwidth_scale: f64,
    /// 排布方向。
    pub(super) orientation: DistributionOrientation,
    /// 是否叠加确定性抖动的样本散点。
    pub(super) show_points: bool,
    /// 散点半径（像素），至少为 1。
    pub(super) point_radius: u16,
}

impl ViolinSeries {
    /// 构造小提琴图系列；位置与样本组必须等长且非空，数值必须有限。
    pub fn new(
        positions: Vec<f64>,
        samples: Vec<Vec<f64>>,
        width: f64,
        color: Color,
    ) -> Result<Self, DataError> {
        let series = Self {
            positions,
            samples,
            width,
            color,
            label: String::new(),
            show_median: true,
            density_points: 64,
            bandwidth_scale: 1.0,
            orientation: DistributionOrientation::Vertical,
            show_points: false,
            point_radius: 2,
        };
        series.validate()?;
        Ok(series)
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }

    /// 开关中位数横线。
    pub fn with_median(mut self, show: bool) -> Self {
        self.show_median = show;
        self
    }

    /// 设置核密度估计的纵向网格点数；必须在 4..=512。
    pub fn with_density_points(mut self, points: usize) -> Result<Self, DataError> {
        if !(4..=512).contains(&points) {
            return Err(DataError::new("violin density points must be in 4..=512"));
        }
        self.density_points = points;
        Ok(self)
    }

    /// 设置高斯核带宽缩放系数；必须为有限正数。
    pub fn with_bandwidth_scale(mut self, scale: f64) -> Result<Self, DataError> {
        if !scale.is_finite() || scale <= 0.0 {
            return Err(DataError::new(
                "violin bandwidth scale must be finite and positive",
            ));
        }
        self.bandwidth_scale = scale;
        Ok(self)
    }

    pub(crate) fn validate(&self) -> Result<(), DataError> {
        validate_distribution(&self.positions, &self.samples, self.width)?;
        if !(4..=512).contains(&self.density_points) {
            return Err(DataError::new("violin density points must be in 4..=512"));
        }
        if !self.bandwidth_scale.is_finite() || self.bandwidth_scale <= 0.0 {
            return Err(DataError::new(
                "violin bandwidth scale must be finite and positive",
            ));
        }
        Ok(())
    }
}

impl Chart {
    /// 追加一组箱线图。
    pub fn with_box(mut self, series: BoxSeries) -> Self {
        self.boxes.push(series);
        self
    }

    /// 追加一组小提琴图。
    pub fn with_violin(mut self, series: ViolinSeries) -> Self {
        self.violins.push(series);
        self
    }

    /// 查看已添加的箱线图系列。
    pub fn boxes(&self) -> &[BoxSeries] {
        &self.boxes
    }

    /// 查看已添加的小提琴图系列。
    pub fn violins(&self) -> &[ViolinSeries] {
        &self.violins
    }
}

pub(super) fn validate_chart_layers(chart: &Chart) -> Result<(), DataError> {
    for series in &chart.boxes {
        series.validate()?;
        validate_axis_support(
            chart,
            &series.positions,
            &series.samples,
            series.width,
            series.orientation,
        )?;
    }
    for series in &chart.violins {
        series.validate()?;
        validate_axis_support(
            chart,
            &series.positions,
            &series.samples,
            series.width,
            series.orientation,
        )?;
    }
    Ok(())
}

fn validate_axis_support(
    chart: &Chart,
    positions: &[f64],
    samples: &[Vec<f64>],
    width: f64,
    orientation: DistributionOrientation,
) -> Result<(), DataError> {
    let category_scale = if orientation == DistributionOrientation::Horizontal {
        chart.base.y_scale
    } else {
        chart.base.x_scale
    };
    let value_scale = if orientation == DistributionOrientation::Horizontal {
        chart.base.x_scale
    } else {
        chart.base.y_scale
    };
    if category_scale == AxisScale::Log10
        && positions
            .iter()
            .any(|position| position - width * 0.5 <= 0.0)
    {
        return Err(DataError::new(
            "distributions on a logarithmic category axis require positive edges",
        ));
    }
    if value_scale == AxisScale::Log10
        && samples
            .iter()
            .flat_map(|group| group.iter())
            .any(|value| *value <= 0.0)
    {
        return Err(DataError::new(
            "box and violin plots on a logarithmic value axis require positive samples",
        ));
    }
    Ok(())
}

fn validate_distribution(
    positions: &[f64],
    samples: &[Vec<f64>],
    width: f64,
) -> Result<(), DataError> {
    if positions.is_empty() || positions.len() != samples.len() {
        return Err(DataError::new(
            "distribution positions and samples must have the same non-zero length",
        ));
    }
    if positions.iter().any(|value| !value.is_finite()) {
        return Err(DataError::new("distribution positions must be finite"));
    }
    if !width.is_finite() || width <= 0.0 {
        return Err(DataError::new(
            "distribution width must be finite and positive",
        ));
    }
    for group in samples {
        if group.is_empty() {
            return Err(DataError::new(
                "distribution sample groups must be non-empty",
            ));
        }
        if group.iter().any(|value| !value.is_finite()) {
            return Err(DataError::new("distribution samples must be finite"));
        }
    }
    Ok(())
}

pub(super) fn draw_distributions(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    chart: &Chart,
) {
    for series in &chart.boxes {
        for shape in geometry::box_shapes(
            |value| window.x(layout, value),
            |value| window.y(layout, value),
            series,
        ) {
            draw_shape(image, clip, &shape);
        }
    }
    for series in &chart.violins {
        for shape in geometry::violin_shapes(
            |value| window.x(layout, value),
            |value| window.y(layout, value),
            series,
        ) {
            draw_shape(image, clip, &shape);
        }
    }
}

fn draw_shape(image: &mut Image, clip: ClipRect, shape: &geometry::DistShape) {
    match shape {
        geometry::DistShape::Rect {
            x0,
            y0,
            x1,
            y1,
            fill,
            stroke,
            stroke_width,
        } => {
            fill_rect(image, clip, *x0, *y0, *x1, *y1, *fill);
            let width = stroke_width.round().max(1.0) as u16;
            for (ax, ay, bx, by) in [
                (*x0, *y0, *x1, *y0),
                (*x1, *y0, *x1, *y1),
                (*x1, *y1, *x0, *y1),
                (*x0, *y1, *x0, *y0),
            ] {
                draw_line(image, clip, ax, ay, bx, by, *stroke, width);
            }
        }
        geometry::DistShape::Polygon {
            points,
            fill,
            stroke,
            stroke_width,
        } => {
            fill_polygon(image, clip, points, *fill);
            let width = stroke_width.round().max(1.0) as u16;
            for pair in points.windows(2) {
                draw_line(
                    image, clip, pair[0].0, pair[0].1, pair[1].0, pair[1].1, *stroke, width,
                );
            }
            if let (Some(first), Some(last)) = (points.first(), points.last()) {
                draw_line(
                    image, clip, last.0, last.1, first.0, first.1, *stroke, width,
                );
            }
        }
        geometry::DistShape::Line {
            x0,
            y0,
            x1,
            y1,
            color,
            width,
        } => {
            draw_line(
                image,
                clip,
                *x0,
                *y0,
                *x1,
                *y1,
                *color,
                width.round().max(1.0) as u16,
            );
        }
        geometry::DistShape::Circle {
            cx,
            cy,
            radius,
            color,
        } => {
            draw_marker(
                image,
                clip,
                cx.round() as i32,
                cy.round() as i32,
                *radius,
                *color,
            );
        }
    }
}

pub(super) fn push_legend<'a>(chart: &'a Chart, entries: &mut Vec<(Color, &'a str)>) {
    for series in &chart.boxes {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
    for series in &chart.violins {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
}

fn sorted(values: &[f64]) -> Vec<f64> {
    let mut values = values.to_vec();
    values.sort_by(f64::total_cmp);
    values
}

fn quantile(sorted: &[f64], q: f64) -> f64 {
    let position = q * (sorted.len() - 1) as f64;
    let lower = position.floor() as usize;
    let upper = position.ceil() as usize;
    let fraction = position - lower as f64;
    sorted[lower] * (1.0 - fraction) + sorted[upper] * fraction
}

fn opaque(color: Color) -> Color {
    [color[0], color[1], color[2], 255]
}
