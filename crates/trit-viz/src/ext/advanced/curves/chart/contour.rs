use super::super::AxisScale;
use super::Chart;
use super::primitives::{ClipRect, draw_line};
use super::render::{AxisWindow, Layout};
use crate::ext::DataError;
use crate::ext::advanced::contour_segments;
use crate::{Color, Image};

/// 叠加在 [`Chart`] 坐标平面上的二维等值线系列。
#[derive(Debug, Clone, PartialEq)]
pub struct ContourSeries {
    /// 网格横坐标，严格递增且至少两个节点。
    pub x: Vec<f64>,
    /// 网格纵坐标，严格递增且至少两个节点。
    pub y: Vec<f64>,
    /// 行主序标量网格，长度等于 `x.len() * y.len()`，全部有限。
    pub values: Vec<f64>,
    /// 需要提取的等值线数值，非空且全部有限。
    pub levels: Vec<f64>,
    /// 等值线颜色。
    pub color: Color,
    /// 线宽（像素），至少按 1 绘制。
    pub line_width: u16,
    /// 图例标签；空字符串不参与图例。
    pub label: String,
}

impl ContourSeries {
    /// 构造等值线系列；校验网格尺寸、坐标单调性、数值有限性与 levels。
    pub fn new(
        x: Vec<f64>,
        y: Vec<f64>,
        values: Vec<f64>,
        levels: Vec<f64>,
        color: Color,
    ) -> Result<Self, DataError> {
        let series = Self {
            x,
            y,
            values,
            levels,
            color,
            line_width: 1,
            label: String::new(),
        };
        series.validate()?;
        Ok(series)
    }

    /// 设置线宽（至少按 1 绘制）。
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
        if self.x.len() < 2 || self.y.len() < 2 {
            return Err(DataError::new(
                "contour grid axes must each have at least 2 nodes",
            ));
        }
        if self
            .x
            .iter()
            .zip(self.x.iter().skip(1))
            .any(|(a, b)| !a.is_finite() || !b.is_finite() || b <= a)
            || self
                .y
                .iter()
                .zip(self.y.iter().skip(1))
                .any(|(a, b)| !a.is_finite() || !b.is_finite() || b <= a)
        {
            return Err(DataError::new(
                "contour grid axes must be finite and strictly increasing",
            ));
        }
        let expected = self
            .x
            .len()
            .checked_mul(self.y.len())
            .ok_or_else(|| DataError::new("contour grid dimensions overflow"))?;
        if self.values.len() != expected {
            return Err(DataError::new(
                "contour values length does not match grid dimensions",
            ));
        }
        if self.values.iter().any(|value| !value.is_finite()) {
            return Err(DataError::new("contour values must be finite"));
        }
        if self.levels.is_empty() || self.levels.iter().any(|level| !level.is_finite()) {
            return Err(DataError::new(
                "contour levels must be non-empty and finite",
            ));
        }
        Ok(())
    }

    fn data_point(&self, col: f64, row: f64) -> (f64, f64) {
        (interpolate(&self.x, col), interpolate(&self.y, row))
    }
}

fn interpolate(coords: &[f64], index: f64) -> f64 {
    let lower = index.floor().clamp(0.0, (coords.len() - 1) as f64) as usize;
    let upper = (lower + 1).min(coords.len() - 1);
    let t = index - lower as f64;
    coords[lower] + (coords[upper] - coords[lower]) * t
}

pub(super) fn pixel_segments(
    series: &ContourSeries,
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
) -> Vec<(f64, f64, f64, f64)> {
    let mut lines = Vec::new();
    for &level in &series.levels {
        let Ok(segments) = contour_segments(&series.values, series.x.len(), series.y.len(), level)
        else {
            continue;
        };
        for (a, b) in segments {
            let (ax, ay) = series.data_point(a[0], a[1]);
            let (bx, by) = series.data_point(b[0], b[1]);
            let (Some(x0), Some(y0), Some(x1), Some(y1)) =
                (map_x(ax), map_y(ay), map_x(bx), map_y(by))
            else {
                continue;
            };
            lines.push((x0, y0, x1, y1));
        }
    }
    lines
}

pub(super) fn draw_contours(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    chart: &Chart,
) {
    for series in &chart.contours {
        for (x0, y0, x1, y1) in pixel_segments(
            series,
            |value| window.x(layout, value),
            |value| window.y(layout, value),
        ) {
            draw_line(
                image,
                clip,
                x0,
                y0,
                x1,
                y1,
                series.color,
                series.line_width.max(1),
            );
        }
    }
}

pub(super) fn validate_chart_layers(chart: &Chart) -> Result<(), DataError> {
    for series in &chart.contours {
        series.validate()?;
        if chart.base.x_scale == AxisScale::Log10 && series.x.iter().any(|value| *value <= 0.0) {
            return Err(DataError::new(
                "contour grids on a logarithmic x axis require positive coordinates",
            ));
        }
        if chart.base.y_scale == AxisScale::Log10 && series.y.iter().any(|value| *value <= 0.0) {
            return Err(DataError::new(
                "contour grids on a logarithmic y axis require positive coordinates",
            ));
        }
    }
    Ok(())
}

impl Chart {
    /// 追加一个二维等值线系列。
    pub fn with_contour(mut self, series: ContourSeries) -> Self {
        self.contours.push(series);
        self
    }

    /// 查看已添加的等值线系列。
    pub fn contours(&self) -> &[ContourSeries] {
        &self.contours
    }
}

pub(super) fn push_legend<'a>(chart: &'a Chart, entries: &mut Vec<(Color, &'a str)>) {
    for series in &chart.contours {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
}
