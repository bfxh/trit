use super::AxisScale;
use super::Chart;
use super::primitives::{ClipRect, draw_line, draw_marker, fill_polygon, fill_rect};
use super::render::{AxisWindow, Layout};
use crate::ext::DataError;
use crate::{Color, Image};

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
        validate_axis_support(chart, &series.positions, series.width)?;
    }
    for series in &chart.violins {
        series.validate()?;
        validate_axis_support(chart, &series.positions, series.width)?;
    }
    Ok(())
}

fn validate_axis_support(chart: &Chart, positions: &[f64], width: f64) -> Result<(), DataError> {
    if chart.base.y_scale == AxisScale::Log10 {
        return Err(DataError::new(
            "box and violin plots require a linear y axis",
        ));
    }
    if chart.base.x_scale == AxisScale::Log10
        && positions
            .iter()
            .any(|position| position - width * 0.5 <= 0.0)
    {
        return Err(DataError::new(
            "distributions on a logarithmic x axis require positive edges",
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
        draw_boxes(image, clip, layout, window, series);
    }
    for series in &chart.violins {
        draw_violins(image, clip, layout, window, series);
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

fn draw_boxes(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    series: &BoxSeries,
) {
    let outline = opaque(series.color);
    let half = series.width * 0.5;
    for (position, group) in series.positions.iter().zip(&series.samples) {
        let (Some(edge_left), Some(edge_right), Some(center_x)) = (
            window.x(layout, position - half),
            window.x(layout, position + half),
            window.x(layout, *position),
        ) else {
            continue;
        };
        let sorted = sorted(group);
        let q1 = quantile(&sorted, 0.25);
        let median = quantile(&sorted, 0.5);
        let q3 = quantile(&sorted, 0.75);
        let iqr = q3 - q1;
        let lower_fence = q1 - 1.5 * iqr;
        let upper_fence = q3 + 1.5 * iqr;
        let lower_whisker = sorted
            .iter()
            .copied()
            .find(|value| *value >= lower_fence)
            .unwrap_or(q1);
        let upper_whisker = sorted
            .iter()
            .rev()
            .copied()
            .find(|value| *value <= upper_fence)
            .unwrap_or(q3);
        let (Some(box_low), Some(box_high), Some(mid_y)) = (
            window.y(layout, q1),
            window.y(layout, q3),
            window.y(layout, median),
        ) else {
            continue;
        };
        let left = edge_left.min(edge_right);
        let right = edge_left.max(edge_right);
        fill_rect(
            image,
            clip,
            left,
            box_low.min(box_high),
            right,
            box_low.max(box_high),
            series.color,
        );
        for (x0, y0, x1, y1) in [
            (left, box_low, right, box_low),
            (right, box_low, right, box_high),
            (right, box_high, left, box_high),
            (left, box_high, left, box_low),
        ] {
            draw_line(image, clip, x0, y0, x1, y1, outline, 1);
        }
        draw_line(image, clip, left, mid_y, right, mid_y, outline, 2);
        if let (Some(low_y), Some(high_y)) = (
            window.y(layout, lower_whisker),
            window.y(layout, upper_whisker),
        ) {
            draw_line(
                image, clip, center_x, box_high, center_x, high_y, outline, 1,
            );
            draw_line(image, clip, center_x, box_low, center_x, low_y, outline, 1);
            let cap_half = (right - left) * 0.25;
            draw_line(
                image,
                clip,
                center_x - cap_half,
                high_y,
                center_x + cap_half,
                high_y,
                outline,
                1,
            );
            draw_line(
                image,
                clip,
                center_x - cap_half,
                low_y,
                center_x + cap_half,
                low_y,
                outline,
                1,
            );
        }
        if series.show_outliers {
            for &value in &sorted {
                if (value < lower_whisker || value > upper_whisker)
                    && let Some(py) = window.y(layout, value)
                {
                    draw_marker(
                        image,
                        clip,
                        center_x.round() as i32,
                        py.round() as i32,
                        2,
                        outline,
                    );
                }
            }
        }
    }
}

fn draw_violins(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    series: &ViolinSeries,
) {
    let outline = opaque(series.color);
    let half = series.width * 0.5;
    for (position, group) in series.positions.iter().zip(&series.samples) {
        let (Some(center), Some(edge_a), Some(edge_b)) = (
            window.x(layout, *position),
            window.x(layout, position - half),
            window.x(layout, position + half),
        ) else {
            continue;
        };
        let sorted = sorted(group);
        let low = sorted[0];
        let high = *sorted.last().unwrap_or(&low);
        let median = quantile(&sorted, 0.5);
        if high <= low {
            if let Some(py) = window.y(layout, low) {
                draw_line(
                    image,
                    clip,
                    edge_a.min(edge_b),
                    py,
                    edge_a.max(edge_b),
                    py,
                    outline,
                    2,
                );
            }
            continue;
        }
        let count = sorted.len() as f64;
        let mean = sorted.iter().sum::<f64>() / count;
        let variance = sorted.iter().map(|v| (v - mean) * (v - mean)).sum::<f64>() / count;
        let std = variance.sqrt();
        let mut bandwidth = 1.06 * std * count.powf(-0.2);
        bandwidth = (bandwidth * series.bandwidth_scale).max((high - low) * 1e-4);
        let mut grid = Vec::with_capacity(series.density_points);
        let mut densities = Vec::with_capacity(series.density_points);
        let mut max_density = 0.0_f64;
        for index in 0..series.density_points {
            let t = index as f64 / (series.density_points - 1) as f64;
            let y = low + (high - low) * t;
            let mut density = 0.0;
            for &sample in &sorted {
                let z = (y - sample) / bandwidth;
                density += (-0.5 * z * z).exp();
            }
            max_density = max_density.max(density);
            grid.push(y);
            densities.push(density);
        }
        if max_density <= 0.0 {
            continue;
        }
        let center_px = center;
        let half_px = (edge_b - edge_a).abs() * 0.5;
        let mut right_points = Vec::with_capacity(series.density_points);
        let mut left_points = Vec::with_capacity(series.density_points);
        for (&y, &density) in grid.iter().zip(&densities) {
            let Some(py) = window.y(layout, y) else {
                continue;
            };
            let width = half_px * density / max_density;
            right_points.push((center_px + width, py));
            left_points.push((center_px - width, py));
        }
        if right_points.len() < 2 {
            continue;
        }
        let mut polygon = right_points.clone();
        polygon.extend(left_points.iter().rev().copied());
        fill_polygon(image, clip, &polygon, series.color);
        for pair in polygon.windows(2) {
            draw_line(
                image, clip, pair[0].0, pair[0].1, pair[1].0, pair[1].1, outline, 1,
            );
        }
        draw_line(
            image,
            clip,
            polygon[polygon.len() - 1].0,
            polygon[polygon.len() - 1].1,
            polygon[0].0,
            polygon[0].1,
            outline,
            1,
        );
        if series.show_median
            && let Some(py) = window.y(layout, median)
        {
            draw_line(
                image,
                clip,
                center_px - half_px * 0.35,
                py,
                center_px + half_px * 0.35,
                py,
                outline,
                2,
            );
        }
    }
}
