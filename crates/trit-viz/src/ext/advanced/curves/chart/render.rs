use super::super::draw::{axis_ticks, format_axis_value, is_light};
use super::super::{AxisScale, CurveSeries, x_tick_target, y_tick_target};
use super::primitives::{
    ClipRect, draw_line, draw_marker, fill_polygon, fill_rect, minor_tick_values,
};
use super::{BandSeries, BarSeries, Chart, ChartAnnotation};
use crate::ext::DataError;
use crate::ext::advanced::labels::draw_legend;
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text, measure_text};
use crate::ext::advanced::ttf::Font;
use crate::{Color, Image};
pub(super) struct AxesRanges {
    pub(super) x_lo: f64,
    pub(super) x_hi: f64,
    pub(super) y_lo: f64,
    pub(super) y_hi: f64,
    pub(super) secondary: Option<(f64, f64)>,
}
#[derive(Debug, Clone, Copy)]
pub(super) struct AxisWindow {
    x_scale: AxisScale,
    x_min: f64,
    x_max: f64,
    y_scale: AxisScale,
    y_min: f64,
    y_max: f64,
}

impl AxisWindow {
    pub(super) fn x(self, layout: &Layout, value: f64) -> Option<f64> {
        layout.map_x(self.x_scale, self.x_min, self.x_max, value)
    }

    pub(super) fn y(self, layout: &Layout, value: f64) -> Option<f64> {
        layout.map_y(self.y_scale, self.y_min, self.y_max, value)
    }
}

pub(super) fn render_chart(
    chart: &Chart,
    font: &Font,
    style: &TextStyle,
    ranges: AxesRanges,
) -> Result<Image, DataError> {
    let base = &chart.base;
    let x_ticks = axis_ticks(
        base.x_scale,
        ranges.x_lo,
        ranges.x_hi,
        x_tick_target(base.width),
    );
    let y_ticks = axis_ticks(
        base.y_scale,
        ranges.y_lo,
        ranges.y_hi,
        y_tick_target(base.height),
    );
    let secondary_ticks = match (&chart.secondary, ranges.secondary) {
        (Some(secondary), Some((lo, hi))) => {
            axis_ticks(secondary.scale, lo, hi, y_tick_target(base.height))
        }
        _ => Vec::new(),
    };
    let line_height = font.line_height(style.size).max(1);
    let layout = Layout::new(chart, style, line_height, &y_ticks, &secondary_ticks, font)?;
    let mut image = Image::new(base.width, base.height, base.background)
        .map_err(|error| DataError::new(format!("cannot allocate plot image: {error}")))?;
    let light = is_light(base.background);
    let grid = if light {
        [205, 212, 222, 255]
    } else {
        [54, 62, 78, 255]
    };
    let axis = if light {
        [42, 48, 58, 255]
    } else {
        [205, 214, 226, 255]
    };
    let clip = ClipRect {
        x0: layout.left,
        y0: layout.top,
        x1: layout.right,
        y1: layout.bottom,
    };
    let primary = AxisWindow {
        x_scale: base.x_scale,
        x_min: ranges.x_lo,
        x_max: ranges.x_hi,
        y_scale: base.y_scale,
        y_min: ranges.y_lo,
        y_max: ranges.y_hi,
    };
    let secondary = match (&chart.secondary, ranges.secondary) {
        (Some(sec), Some((lo, hi))) => Some((
            sec.series.as_slice(),
            AxisWindow {
                x_scale: base.x_scale,
                x_min: ranges.x_lo,
                x_max: ranges.x_hi,
                y_scale: sec.scale,
                y_min: lo,
                y_max: hi,
            },
        )),
        _ => None,
    };

    for &tick in &x_ticks {
        if let Some(px) = primary.x(&layout, tick) {
            draw_line(
                &mut image,
                clip,
                px,
                f64::from(clip.y0),
                px,
                f64::from(clip.y1),
                grid,
                1,
            );
        }
    }
    for &tick in &y_ticks {
        if let Some(py) = primary.y(&layout, tick) {
            draw_line(
                &mut image,
                clip,
                f64::from(clip.x0),
                py,
                f64::from(clip.x1),
                py,
                grid,
                1,
            );
        }
    }
    for bars in &chart.bars {
        draw_bars(&mut image, clip, &layout, primary, bars);
    }
    for band in &chart.bands {
        draw_band(&mut image, clip, &layout, primary, band);
    }
    super::distribution::draw_distributions(&mut image, clip, &layout, primary, chart);
    for series in &base.series {
        draw_series(&mut image, clip, &layout, primary, series);
    }
    if let Some((series, window)) = secondary {
        for item in series {
            draw_series(&mut image, clip, &layout, window, item);
        }
    }
    let frame = ClipRect {
        x0: 0,
        y0: 0,
        x1: i32::from(base.width) - 1,
        y1: i32::from(base.height) - 1,
    };
    let border = [
        (clip.x0, clip.y0, clip.x1, clip.y0),
        (clip.x1, clip.y0, clip.x1, clip.y1),
        (clip.x1, clip.y1, clip.x0, clip.y1),
        (clip.x0, clip.y1, clip.x0, clip.y0),
    ];
    for (x0, y0, x1, y1) in border {
        draw_line(
            &mut image,
            clip,
            f64::from(x0),
            f64::from(y0),
            f64::from(x1),
            f64::from(y1),
            axis,
            1,
        );
    }
    for &tick in &x_ticks {
        if let Some(px) = primary.x(&layout, tick) {
            draw_line(
                &mut image,
                frame,
                px,
                f64::from(clip.y1),
                px,
                f64::from(clip.y1) + 4.0,
                axis,
                1,
            );
        }
    }
    for &tick in &y_ticks {
        if let Some(py) = primary.y(&layout, tick) {
            draw_line(
                &mut image,
                frame,
                f64::from(clip.x0) - 4.0,
                py,
                f64::from(clip.x0),
                py,
                axis,
                1,
            );
        }
    }
    if let Some((_, window)) = secondary {
        for &tick in &secondary_ticks {
            if let Some(py) = window.y(&layout, tick) {
                draw_line(
                    &mut image,
                    frame,
                    f64::from(clip.x1),
                    py,
                    f64::from(clip.x1) + 4.0,
                    py,
                    axis,
                    1,
                );
            }
        }
    }
    if chart.minor_ticks {
        for value in minor_tick_values(base.x_scale, ranges.x_lo, ranges.x_hi, &x_ticks) {
            if let Some(px) = primary.x(&layout, value) {
                draw_line(
                    &mut image,
                    frame,
                    px,
                    f64::from(clip.y1),
                    px,
                    f64::from(clip.y1) + 2.0,
                    axis,
                    1,
                );
            }
        }
        for value in minor_tick_values(base.y_scale, ranges.y_lo, ranges.y_hi, &y_ticks) {
            if let Some(py) = primary.y(&layout, value) {
                draw_line(
                    &mut image,
                    frame,
                    f64::from(clip.x0) - 2.0,
                    py,
                    f64::from(clip.x0),
                    py,
                    axis,
                    1,
                );
            }
        }
        if let (Some((_, window)), Some((lo, hi))) = (secondary, ranges.secondary) {
            for value in minor_tick_values(window.y_scale, lo, hi, &secondary_ticks) {
                if let Some(py) = window.y(&layout, value) {
                    draw_line(
                        &mut image,
                        frame,
                        f64::from(clip.x1),
                        py,
                        f64::from(clip.x1) + 2.0,
                        py,
                        axis,
                        1,
                    );
                }
            }
        }
    }
    for annotation in &chart.annotations {
        draw_annotation(
            &mut image,
            clip,
            &layout,
            primary,
            annotation,
            font,
            style,
            line_height,
        );
    }
    if base.legend {
        let mut entries: Vec<(Color, &str)> = Vec::new();
        for bars in &chart.bars {
            if !bars.label.is_empty() {
                entries.push((bars.color, bars.label.as_str()));
            }
        }
        for band in &chart.bands {
            if !band.label.is_empty() {
                entries.push((band.color, band.label.as_str()));
            }
        }
        super::distribution::push_legend(chart, &mut entries);
        for series in &base.series {
            if !series.label.is_empty() {
                entries.push((series.color, series.label.as_str()));
            }
        }
        if let Some(sec) = &chart.secondary {
            for series in &sec.series {
                if !series.label.is_empty() {
                    entries.push((series.color, series.label.as_str()));
                }
            }
        }
        if !entries.is_empty() {
            draw_legend(&mut image, clip.x0 + 8, clip.y0 + 8, &entries, font, style)?;
        }
    }
    draw_labels(
        &mut image,
        font,
        style,
        line_height,
        &layout,
        chart,
        &primary,
        &x_ticks,
        &y_ticks,
        secondary.map(|(_, window)| window),
        &secondary_ticks,
    );
    Ok(image)
}

pub(super) struct Layout {
    pub(super) left: i32,
    pub(super) top: i32,
    pub(super) right: i32,
    pub(super) bottom: i32,
}

impl Layout {
    pub(super) fn new(
        chart: &Chart,
        style: &TextStyle,
        line_height: i32,
        y_ticks: &[f64],
        secondary_ticks: &[f64],
        font: &Font,
    ) -> Result<Self, DataError> {
        let tick_style = TextStyle {
            align: TextAlign::Left,
            wrap_width: 0,
            ..*style
        };
        let mut widest_left = 0_i32;
        for &tick in y_ticks {
            let width = measure_text(font, &format_axis_value(tick), &tick_style).width;
            widest_left = widest_left.max(i32::from(width));
        }
        let mut widest_right = 0_i32;
        for &tick in secondary_ticks {
            let width = measure_text(font, &format_axis_value(tick), &tick_style).width;
            widest_right = widest_right.max(i32::from(width));
        }
        let left = widest_left.saturating_add(14);
        let right_margin = if chart.secondary.is_some() {
            widest_right.saturating_add(20)
        } else {
            14
        };
        let right = i32::from(chart.base.width).saturating_sub(right_margin);
        let title_block = if chart.base.title.is_empty() {
            0
        } else {
            line_height + 4
        };
        let has_y_label = !chart.base.y_label.is_empty()
            || chart
                .secondary
                .as_ref()
                .is_some_and(|secondary| !secondary.label.is_empty());
        let y_label_block = if has_y_label { line_height + 2 } else { 0 };
        let top = 4_i32
            .saturating_add(title_block)
            .saturating_add(y_label_block)
            .saturating_add(6);
        let bottom = i32::from(chart.base.height)
            .saturating_sub(if chart.base.x_label.is_empty() {
                0
            } else {
                line_height + 4
            })
            .saturating_sub(line_height)
            .saturating_sub(8);
        if right - left < 24 || bottom - top < 24 {
            return Err(DataError::new(
                "plot area is too small for the viewport and labels",
            ));
        }
        Ok(Self {
            left,
            top,
            right,
            bottom,
        })
    }

    fn map_x(&self, scale: AxisScale, low: f64, high: f64, value: f64) -> Option<f64> {
        let t0 = scale.transform(low)?;
        let t1 = scale.transform(high)?;
        let value = scale.transform(value)?;
        let u = (value - t0) / (t1 - t0);
        Some(f64::from(self.left) + u * f64::from(self.right - self.left))
    }

    fn map_y(&self, scale: AxisScale, low: f64, high: f64, value: f64) -> Option<f64> {
        let t0 = scale.transform(low)?;
        let t1 = scale.transform(high)?;
        let value = scale.transform(value)?;
        let u = (value - t0) / (t1 - t0);
        Some(f64::from(self.bottom) - u * f64::from(self.bottom - self.top))
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_labels(
    image: &mut Image,
    font: &Font,
    style: &TextStyle,
    line_height: i32,
    layout: &Layout,
    chart: &Chart,
    primary: &AxisWindow,
    x_ticks: &[f64],
    y_ticks: &[f64],
    secondary: Option<AxisWindow>,
    secondary_ticks: &[f64],
) {
    let left_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let right_style = TextStyle {
        align: TextAlign::Right,
        wrap_width: 0,
        ..*style
    };
    let center_style = TextStyle {
        align: TextAlign::Center,
        wrap_width: 0,
        ..*style
    };
    if !chart.base.title.is_empty() {
        draw_text(
            image,
            font,
            i32::from(image.width) / 2,
            4,
            &center_style,
            &chart.base.title,
        );
    }
    let title_block = if chart.base.title.is_empty() {
        0
    } else {
        line_height + 4
    };
    if !chart.base.y_label.is_empty() {
        draw_text(
            image,
            font,
            layout.left,
            4 + title_block,
            &left_style,
            &chart.base.y_label,
        );
    }
    if let Some(secondary) = &chart.secondary
        && !secondary.label.is_empty()
    {
        draw_text(
            image,
            font,
            layout.right,
            4 + title_block,
            &right_style,
            &secondary.label,
        );
    }
    if !chart.base.x_label.is_empty() {
        draw_text(
            image,
            font,
            i32::from(image.width) / 2,
            i32::from(image.height)
                .saturating_sub(line_height)
                .saturating_sub(2),
            &center_style,
            &chart.base.x_label,
        );
    }
    for &tick in x_ticks {
        if let Some(px) = primary.x(layout, tick) {
            let label = format_axis_value(tick);
            let text_width = i32::from(measure_text(font, &label, &left_style).width);
            let x = (px.round() as i32 - text_width / 2)
                .clamp(0, i32::from(image.width).saturating_sub(text_width));
            draw_text(image, font, x, layout.bottom + 5, &left_style, &label);
        }
    }
    for &tick in y_ticks {
        if let Some(py) = primary.y(layout, tick) {
            let label = format_axis_value(tick);
            let y = py.round() as i32 - line_height / 2;
            draw_text(image, font, layout.left - 7, y, &right_style, &label);
        }
    }
    if let Some(window) = secondary {
        for &tick in secondary_ticks {
            if let Some(py) = window.y(layout, tick) {
                let label = format_axis_value(tick);
                let y = py.round() as i32 - line_height / 2;
                draw_text(image, font, layout.right + 7, y, &left_style, &label);
            }
        }
    }
}

fn draw_bars(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    bars: &BarSeries,
) {
    let Some(baseline) = window.y(layout, bars.baseline) else {
        return;
    };
    let half = bars.width * 0.5;
    for (&center, &height) in bars.centers.iter().zip(&bars.heights) {
        let (Some(x0), Some(x1), Some(value)) = (
            window.x(layout, center - half),
            window.x(layout, center + half),
            window.y(layout, height),
        ) else {
            continue;
        };
        let left = x0.min(x1);
        let right = x0.max(x1);
        let top = baseline.min(value);
        let bottom = baseline.max(value);
        fill_rect(image, clip, left, top, right, bottom, bars.color);
    }
}

fn draw_band(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    band: &BandSeries,
) {
    let mut run: Vec<(f64, f64, f64)> = Vec::new();
    for index in 0..band.x.len() {
        let mapped = (
            window.x(layout, band.x[index]),
            window.y(layout, band.lower[index]),
            window.y(layout, band.upper[index]),
        );
        match mapped {
            (Some(x), Some(lower), Some(upper)) => run.push((x, lower, upper)),
            _ => {
                fill_band_run(image, clip, &run, band.color);
                run.clear();
            }
        }
    }
    fill_band_run(image, clip, &run, band.color);
}

fn fill_band_run(image: &mut Image, clip: ClipRect, run: &[(f64, f64, f64)], color: Color) {
    if run.len() < 2 {
        return;
    }
    let mut polygon = Vec::with_capacity(run.len() * 2);
    for &(x, _, upper) in run {
        polygon.push((x, upper));
    }
    for &(x, lower, _) in run.iter().rev() {
        polygon.push((x, lower));
    }
    fill_polygon(image, clip, &polygon, color);
}

fn draw_series(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    series: &CurveSeries,
) {
    let mut previous: Option<(f64, f64)> = None;
    for (index, (&x, &y)) in series.x.iter().zip(&series.y).enumerate() {
        let Some(px) = window.x(layout, x) else {
            previous = None;
            continue;
        };
        let Some(py) = window.y(layout, y) else {
            previous = None;
            continue;
        };
        if series.show_lines {
            if let Some((last_x, last_y)) = previous {
                draw_line(
                    image,
                    clip,
                    last_x,
                    last_y,
                    px,
                    py,
                    series.color,
                    series.line_width,
                );
            }
            previous = Some((px, py));
        }
        if series.show_markers {
            let center_x = px.round() as i32;
            let center_y = py.round() as i32;
            if clip.contains(center_x, center_y) {
                draw_marker(
                    image,
                    clip,
                    center_x,
                    center_y,
                    series.marker_radius,
                    series.color,
                );
            }
        }
        let error_y = series.error_y.get(index).copied().unwrap_or(0.0);
        if error_y > 0.0
            && let (Some(lo_py), Some(hi_py)) =
                (window.y(layout, y - error_y), window.y(layout, y + error_y))
        {
            draw_line(image, clip, px, lo_py, px, hi_py, series.color, 1);
            draw_line(
                image,
                clip,
                px - 3.0,
                lo_py,
                px + 3.0,
                lo_py,
                series.color,
                1,
            );
            draw_line(
                image,
                clip,
                px - 3.0,
                hi_py,
                px + 3.0,
                hi_py,
                series.color,
                1,
            );
        }
        let error_x = series.error_x.get(index).copied().unwrap_or(0.0);
        if error_x > 0.0
            && let (Some(lo_px), Some(hi_px)) =
                (window.x(layout, x - error_x), window.x(layout, x + error_x))
        {
            draw_line(image, clip, lo_px, py, hi_px, py, series.color, 1);
            draw_line(
                image,
                clip,
                lo_px,
                py - 3.0,
                lo_px,
                py + 3.0,
                series.color,
                1,
            );
            draw_line(
                image,
                clip,
                hi_px,
                py - 3.0,
                hi_px,
                py + 3.0,
                series.color,
                1,
            );
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_annotation(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    window: AxisWindow,
    annotation: &ChartAnnotation,
    font: &Font,
    style: &TextStyle,
    line_height: i32,
) {
    let (Some(anchor_x), Some(anchor_y)) = (
        window.x(layout, annotation.x),
        window.y(layout, annotation.y),
    ) else {
        return;
    };
    if let Some((target_x, target_y)) = annotation.arrow
        && let (Some(px), Some(py)) = (window.x(layout, target_x), window.y(layout, target_y))
    {
        draw_line(image, clip, anchor_x, anchor_y, px, py, annotation.color, 1);
        let dx = px - anchor_x;
        let dy = py - anchor_y;
        let length = (dx * dx + dy * dy).sqrt();
        if length > 1.0 {
            let ux = dx / length;
            let uy = dy / length;
            let wing_x = -uy * 3.0;
            let wing_y = ux * 3.0;
            for sign in [-1.0, 1.0] {
                draw_line(
                    image,
                    clip,
                    px,
                    py,
                    px - ux * 6.0 + sign * wing_x,
                    py - uy * 6.0 + sign * wing_y,
                    annotation.color,
                    1,
                );
            }
        }
    }
    if annotation.text.is_empty() {
        return;
    }
    let text_style = TextStyle {
        color: annotation.color,
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let text_width = i32::from(measure_text(font, &annotation.text, &text_style).width);
    let max_x = i32::from(image.width).saturating_sub(text_width + 4);
    let max_y = i32::from(image.height).saturating_sub(line_height + 4);
    let text_x = (anchor_x.round() as i32 + 4).clamp(4.min(max_x), max_x.max(4));
    let text_y = (anchor_y.round() as i32 - line_height - 2).clamp(4.min(max_y), max_y.max(4));
    draw_text(image, font, text_x, text_y, &text_style, &annotation.text);
}
