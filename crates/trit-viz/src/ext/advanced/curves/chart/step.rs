use super::super::AxisScale;
use super::Chart;
use super::primitives::{ClipRect, draw_line, draw_marker, fill_polygon};
use super::render::{AxisWindow, Layout};
use crate::ext::DataError;
use crate::{Color, Image};

/// 阶梯图的连线方式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum StepStyle {
    /// 先保持前一点纵值水平延伸，再在当前横坐标跳到新值。
    Pre,
    /// 先在当前横坐标跳到新值，再水平延伸到下一点。
    Post,
    /// 在两点横坐标中点跳变。
    Mid,
}

/// 阶梯线系列：用水平/竖直折线连接相邻数据点。
#[derive(Debug, Clone, PartialEq)]
pub struct StepSeries {
    /// 横坐标；允许 NaN/Inf 断点。
    pub x: Vec<f64>,
    /// 纵坐标；允许 NaN/Inf 断点。
    pub y: Vec<f64>,
    /// 线条颜色（直通 RGBA8）。
    pub color: Color,
    /// 线宽（像素），至少按 1 绘制。
    pub line_width: u16,
    /// 阶梯跳变方式。
    pub style: StepStyle,
    /// 是否在原始数据点绘制标记。
    pub show_markers: bool,
    /// 标记半径（像素），至少按 1 绘制。
    pub marker_radius: u16,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
}

impl StepSeries {
    /// 构造阶梯系列；横纵坐标必须等长且至少包含两个点。
    pub fn new(x: Vec<f64>, y: Vec<f64>, color: Color) -> Result<Self, DataError> {
        if x.len() < 2 || x.len() != y.len() {
            return Err(DataError::new(
                "step x and y must have the same length of at least 2",
            ));
        }
        Ok(Self {
            x,
            y,
            color,
            line_width: 2,
            style: StepStyle::Post,
            show_markers: false,
            marker_radius: 2,
            label: String::new(),
        })
    }

    /// 设置阶梯跳变方式。
    pub fn with_style(mut self, style: StepStyle) -> Self {
        self.style = style;
        self
    }

    /// 设置线宽（至少按 1 绘制）。
    pub fn with_line_width(mut self, width: u16) -> Self {
        self.line_width = width.max(1);
        self
    }

    /// 打开原始数据点标记并设置半径。
    pub fn with_markers(mut self, radius: u16) -> Self {
        self.show_markers = true;
        self.marker_radius = radius.max(1);
        self
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }

    pub(crate) fn validate(&self) -> Result<(), DataError> {
        if self.x.len() < 2 || self.x.len() != self.y.len() {
            return Err(DataError::new(
                "step x and y must have the same length of at least 2",
            ));
        }
        Ok(())
    }
}

/// 误差带系列：中心曲线加上下对称误差阴影带。
#[derive(Debug, Clone, PartialEq)]
pub struct ErrorBandSeries {
    /// 横坐标；允许 NaN/Inf 断点。
    pub x: Vec<f64>,
    /// 中心纵坐标；非有限值处断开。
    pub y: Vec<f64>,
    /// 对称误差，必须有限且非负；非有限处断开。
    pub error: Vec<f64>,
    /// 阴影带颜色（直通 RGBA8，通常带透明度）。
    pub color: Color,
    /// 中心曲线线宽（像素），至少按 1 绘制。
    pub line_width: u16,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
}

impl ErrorBandSeries {
    /// 构造误差带；三组坐标等长且至少两个点，误差必须有限且非负。
    pub fn new(x: Vec<f64>, y: Vec<f64>, error: Vec<f64>, color: Color) -> Result<Self, DataError> {
        if x.len() < 2 || x.len() != y.len() || x.len() != error.len() {
            return Err(DataError::new(
                "error band x, y and error must have the same length of at least 2",
            ));
        }
        if error.iter().any(|value| !value.is_finite() || *value < 0.0) {
            return Err(DataError::new(
                "error band errors must be finite and non-negative",
            ));
        }
        Ok(Self {
            x,
            y,
            error,
            color,
            line_width: 2,
            label: String::new(),
        })
    }

    /// 设置中心曲线线宽（至少按 1 绘制）。
    pub fn with_line_width(mut self, width: u16) -> Self {
        self.line_width = width.max(1);
        self
    }

    /// 设置图例标签。
    pub fn with_label(mut self, label: impl Into<String>) -> Self {
        self.label = label.into();
        self
    }

    pub(crate) fn validate(&self) -> Result<(), DataError> {
        if self.x.len() < 2 || self.x.len() != self.y.len() || self.x.len() != self.error.len() {
            return Err(DataError::new(
                "error band x, y and error must have the same length of at least 2",
            ));
        }
        if self
            .error
            .iter()
            .any(|value| !value.is_finite() || *value < 0.0)
        {
            return Err(DataError::new(
                "error band errors must be finite and non-negative",
            ));
        }
        Ok(())
    }
}

pub(super) struct StepGeometry {
    pub(super) polylines: Vec<Vec<(f64, f64)>>,
    pub(super) markers: Vec<(f64, f64, u16)>,
}

pub(super) fn step_geometry(
    series: &StepSeries,
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
) -> StepGeometry {
    let mut polylines = Vec::new();
    let mut markers = Vec::new();
    let mut run: Vec<(f64, f64)> = Vec::new();
    for (index, (&x, &y)) in series.x.iter().zip(&series.y).enumerate() {
        let mapped = map_x(x).zip(map_y(y));
        let Some(point) = mapped else {
            if !run.is_empty() {
                polylines.push(std::mem::take(&mut run));
            }
            continue;
        };
        if series.show_markers {
            markers.push((point.0, point.1, series.marker_radius.max(1)));
        }
        if let Some(&previous) = run.last() {
            match series.style {
                StepStyle::Pre => {
                    run.push((point.0, previous.1));
                    run.push(point);
                }
                StepStyle::Post => {
                    run.push((previous.0, point.1));
                    run.push(point);
                }
                StepStyle::Mid => {
                    let mid = (previous.0 + point.0) * 0.5;
                    run.push((mid, previous.1));
                    run.push((mid, point.1));
                    run.push(point);
                }
            }
        } else {
            run.push(point);
        }
        let _ = index;
    }
    if !run.is_empty() {
        polylines.push(run);
    }
    StepGeometry { polylines, markers }
}

pub(super) struct ErrorBandGeometry {
    pub(super) polygons: Vec<Vec<(f64, f64)>>,
    pub(super) lines: Vec<Vec<(f64, f64)>>,
}

pub(super) fn error_band_geometry(
    series: &ErrorBandSeries,
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
) -> ErrorBandGeometry {
    let mut polygons = Vec::new();
    let mut lines = Vec::new();
    let mut upper: Vec<(f64, f64)> = Vec::new();
    let mut lower: Vec<(f64, f64)> = Vec::new();
    let mut line: Vec<(f64, f64)> = Vec::new();
    let finish = |upper: &mut Vec<(f64, f64)>,
                  lower: &mut Vec<(f64, f64)>,
                  line: &mut Vec<(f64, f64)>,
                  polygons: &mut Vec<Vec<(f64, f64)>>,
                  lines: &mut Vec<Vec<(f64, f64)>>| {
        if upper.len() >= 2 {
            let mut polygon = std::mem::take(upper);
            polygon.extend(lower.iter().rev().copied());
            polygons.push(polygon);
            lines.push(std::mem::take(line));
        }
        upper.clear();
        lower.clear();
        line.clear();
    };
    for index in 0..series.x.len() {
        let x = series.x[index];
        let y = series.y[index];
        let error = series.error[index];
        let mapped = if x.is_finite() && y.is_finite() && error.is_finite() && error >= 0.0 {
            map_x(x).zip(map_y(y)).and_then(|(px, py)| {
                let high = map_y(y + error)?;
                let low = map_y(y - error)?;
                Some((px, py, high, low))
            })
        } else {
            None
        };
        let Some((px, py, high, low)) = mapped else {
            if !upper.is_empty() {
                finish(&mut upper, &mut lower, &mut line, &mut polygons, &mut lines);
            }
            continue;
        };
        upper.push((px, high));
        lower.push((px, low));
        line.push((px, py));
    }
    if !upper.is_empty() {
        finish(&mut upper, &mut lower, &mut line, &mut polygons, &mut lines);
    }
    ErrorBandGeometry { polygons, lines }
}

pub(super) fn draw_error_bands(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    chart: &Chart,
) {
    for series in &chart.error_bands {
        let geometry = error_band_geometry(
            series,
            |value| window.x(layout, value),
            |value| window.y(layout, value),
        );
        for polygon in &geometry.polygons {
            fill_polygon(image, clip, polygon, series.color);
        }
        for line in &geometry.lines {
            for pair in line.windows(2) {
                draw_line(
                    image,
                    clip,
                    pair[0].0,
                    pair[0].1,
                    pair[1].0,
                    pair[1].1,
                    opaque(series.color),
                    series.line_width.max(1),
                );
            }
        }
    }
}

pub(super) fn draw_steps(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    chart: &Chart,
) {
    for series in &chart.steps {
        let geometry = step_geometry(
            series,
            |value| window.x(layout, value),
            |value| window.y(layout, value),
        );
        for polyline in &geometry.polylines {
            for pair in polyline.windows(2) {
                draw_line(
                    image,
                    clip,
                    pair[0].0,
                    pair[0].1,
                    pair[1].0,
                    pair[1].1,
                    series.color,
                    series.line_width.max(1),
                );
            }
        }
        for &(x, y, radius) in &geometry.markers {
            draw_marker(
                image,
                clip,
                x.round() as i32,
                y.round() as i32,
                radius,
                opaque(series.color),
            );
        }
    }
}

pub(super) fn validate_chart_layers(chart: &Chart) -> Result<(), DataError> {
    for series in &chart.steps {
        series.validate()?;
    }
    for series in &chart.error_bands {
        series.validate()?;
        if chart.base.y_scale == AxisScale::Log10
            && series
                .x
                .iter()
                .zip(&series.y)
                .zip(&series.error)
                .any(|((&x, &y), &error)| {
                    x.is_finite() && y.is_finite() && error.is_finite() && y - error <= 0.0
                })
        {
            return Err(DataError::new(
                "error bands on a logarithmic y axis require y - error > 0",
            ));
        }
    }
    Ok(())
}

impl Chart {
    /// 追加一条误差带系列。
    pub fn with_error_band(mut self, series: ErrorBandSeries) -> Self {
        self.error_bands.push(series);
        self
    }

    /// 追加一条阶梯线系列。
    pub fn with_step(mut self, series: StepSeries) -> Self {
        self.steps.push(series);
        self
    }

    /// 查看已添加的误差带系列。
    pub fn error_bands(&self) -> &[ErrorBandSeries] {
        &self.error_bands
    }

    /// 查看已添加的阶梯线系列。
    pub fn steps(&self) -> &[StepSeries] {
        &self.steps
    }
}

pub(super) fn push_legend<'a>(chart: &'a Chart, entries: &mut Vec<(Color, &'a str)>) {
    for series in &chart.error_bands {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
    for series in &chart.steps {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
}

fn opaque(color: Color) -> Color {
    [color[0], color[1], color[2], 255]
}
