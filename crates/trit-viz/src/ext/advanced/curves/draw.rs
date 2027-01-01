use super::{AxisScale, CurveSeries, Plot1D, x_tick_target, y_tick_target};
use crate::ext::DataError;
use crate::ext::advanced::labels::draw_legend;
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text, measure_text};
use crate::ext::advanced::ttf::Font;
use crate::image::premultiply;
use crate::{Color, Image};

pub(super) fn render_plot(
    plot: &Plot1D,
    font: &Font,
    style: &TextStyle,
    x_lo: f64,
    x_hi: f64,
    y_lo: f64,
    y_hi: f64,
) -> Result<Image, DataError> {
    let x_ticks = axis_ticks(plot.x_scale, x_lo, x_hi, x_tick_target(plot.width));
    let y_ticks = axis_ticks(plot.y_scale, y_lo, y_hi, y_tick_target(plot.height));
    let line_height = font.line_height(style.size).max(1);
    let layout = Layout::new(plot, style, line_height, &y_ticks, font)?;
    let mut image = Image::new(plot.width, plot.height, plot.background)
        .map_err(|error| DataError::new(format!("cannot allocate plot image: {error}")))?;
    let light = is_light(plot.background);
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
    for &tick in &x_ticks {
        if let Some(px) = layout.map_x(plot.x_scale, x_lo, x_hi, tick) {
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
            draw_line(
                &mut image,
                clip,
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
        if let Some(py) = layout.map_y(plot.y_scale, y_lo, y_hi, tick) {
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
            draw_line(
                &mut image,
                clip,
                f64::from(clip.x0) - 4.0,
                py,
                f64::from(clip.x0),
                py,
                axis,
                1,
            );
        }
    }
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
    for series in &plot.series {
        draw_series(
            &mut image,
            clip,
            series,
            &layout,
            plot.x_scale,
            x_lo,
            x_hi,
            plot.y_scale,
            y_lo,
            y_hi,
        );
    }
    if plot.legend {
        let entries: Vec<(Color, &str)> = plot
            .series
            .iter()
            .filter(|series| !series.label.is_empty())
            .map(|series| (series.color, series.label.as_str()))
            .collect();
        if !entries.is_empty() {
            draw_legend(&mut image, clip.x0 + 8, clip.y0 + 8, &entries, font, style)?;
        }
    }
    draw_plot_text(
        &mut image,
        font,
        style,
        line_height,
        &layout,
        plot,
        &x_ticks,
        &y_ticks,
        plot.x_scale,
        x_lo,
        x_hi,
        plot.y_scale,
        y_lo,
        y_hi,
    );
    Ok(image)
}

pub(super) fn axis_ticks(scale: AxisScale, min: f64, max: f64, target: usize) -> Vec<f64> {
    if scale == AxisScale::Log10 {
        return log_ticks(min, max, target);
    }
    linear_ticks(min, max, target)
}

pub(super) fn linear_ticks(min: f64, max: f64, target: usize) -> Vec<f64> {
    let span = max - min;
    if !span.is_finite() || span <= 0.0 {
        return vec![min];
    }
    let raw = span / target.max(1) as f64;
    let magnitude = 10_f64.powf(raw.log10().floor());
    if !magnitude.is_finite() || magnitude <= 0.0 {
        return vec![min, max];
    }
    let normalized = raw / magnitude;
    let factor = if normalized <= 1.0 {
        1.0
    } else if normalized <= 2.0 {
        2.0
    } else if normalized <= 5.0 {
        5.0
    } else {
        10.0
    };
    let step = factor * magnitude;
    let first = (min / step).ceil() * step;
    let mut ticks = Vec::new();
    for index in 0..64 {
        let value = first + index as f64 * step;
        if value > max + step * 1e-9 {
            break;
        }
        if value < min - step * 1e-9 {
            continue;
        }
        let value = if value.abs() < step * 1e-9 {
            0.0
        } else {
            value
        };
        if ticks
            .last()
            .is_none_or(|last: &f64| (value - last).abs() > step * 1e-9)
        {
            ticks.push(value);
        }
    }
    if ticks.is_empty() {
        vec![min, max]
    } else {
        ticks
    }
}

fn log_ticks(min: f64, max: f64, target: usize) -> Vec<f64> {
    let low_exp = min.log10().floor() as i32;
    let high_exp = max.log10().ceil() as i32;
    let mut ticks = Vec::new();
    for exponent in low_exp..=high_exp {
        let value = 10_f64.powi(exponent);
        if value >= min * (1.0 - 1e-12) && value <= max * (1.0 + 1e-12) {
            ticks.push(value);
        }
    }
    if ticks.len() < 2 {
        let mut minor = Vec::new();
        for exponent in low_exp..=high_exp {
            for multiplier in [1.0, 2.0, 5.0] {
                let value = multiplier * 10_f64.powi(exponent);
                if value >= min * (1.0 - 1e-12)
                    && value <= max * (1.0 + 1e-12)
                    && minor
                        .last()
                        .is_none_or(|last: &f64| (value - last).abs() > last.abs() * 1e-9)
                {
                    minor.push(value);
                }
            }
        }
        ticks = minor;
    }
    let limit = target.saturating_mul(2).saturating_add(2).max(3);
    if ticks.len() > limit {
        let stride = ticks.len().div_ceil(limit);
        ticks = ticks.into_iter().step_by(stride).collect();
    }
    if ticks.len() < 2 {
        vec![min, max]
    } else {
        ticks
    }
}

pub(super) fn format_axis_value(value: f64) -> String {
    if value == 0.0 {
        return "0".to_owned();
    }
    let magnitude = value.abs();
    if !(1e-3..1e5).contains(&magnitude) {
        let raw = format!("{value:.2e}");
        if let Some((mantissa, exponent)) = raw.split_once('e') {
            return format!("{}e{exponent}", trim_decimal(mantissa));
        }
        return raw;
    }
    let mut text = format!("{value:.3}");
    while text.ends_with('0') {
        text.pop();
    }
    if text.ends_with('.') {
        text.pop();
    }
    if text == "-0" { "0".to_owned() } else { text }
}

fn trim_decimal(text: &str) -> String {
    let mut text = text.to_owned();
    while text.ends_with('0') {
        text.pop();
    }
    if text.ends_with('.') {
        text.pop();
    }
    text
}

pub(super) fn is_light(color: Color) -> bool {
    u32::from(color[0]) + u32::from(color[1]) + u32::from(color[2]) > 384
}

#[derive(Debug, Clone, Copy)]
pub(super) struct Layout {
    pub(super) left: i32,
    pub(super) top: i32,
    pub(super) right: i32,
    pub(super) bottom: i32,
}

impl Layout {
    pub(super) fn new(
        plot: &Plot1D,
        style: &TextStyle,
        line_height: i32,
        y_ticks: &[f64],
        font: &Font,
    ) -> Result<Self, DataError> {
        let tick_style = TextStyle {
            align: TextAlign::Left,
            wrap_width: 0,
            ..*style
        };
        let mut widest_y = 0_i32;
        for &tick in y_ticks {
            let width = measure_text(font, &format_axis_value(tick), &tick_style).width;
            widest_y = widest_y.max(i32::from(width));
        }
        let left = widest_y.saturating_add(14);
        let right = i32::from(plot.width).saturating_sub(14);
        let title_block = if plot.title.is_empty() {
            0
        } else {
            line_height + 4
        };
        let y_label_block = if plot.y_label.is_empty() {
            0
        } else {
            line_height + 2
        };
        let top = 4_i32
            .saturating_add(title_block)
            .saturating_add(y_label_block)
            .saturating_add(6);
        let x_label_block = if plot.x_label.is_empty() {
            0
        } else {
            line_height + 4
        };
        let bottom = i32::from(plot.height)
            .saturating_sub(if plot.x_label.is_empty() {
                0
            } else {
                x_label_block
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

    pub(super) fn map_x(&self, scale: AxisScale, low: f64, high: f64, value: f64) -> Option<f64> {
        let t0 = scale.transform(low)?;
        let t1 = scale.transform(high)?;
        let value = scale.transform(value)?;
        let u = (value - t0) / (t1 - t0);
        Some(f64::from(self.left) + u * f64::from(self.right - self.left))
    }

    pub(super) fn map_y(&self, scale: AxisScale, low: f64, high: f64, value: f64) -> Option<f64> {
        let t0 = scale.transform(low)?;
        let t1 = scale.transform(high)?;
        let value = scale.transform(value)?;
        let u = (value - t0) / (t1 - t0);
        Some(f64::from(self.bottom) - u * f64::from(self.bottom - self.top))
    }
}

#[derive(Debug, Clone, Copy)]
struct ClipRect {
    x0: i32,
    y0: i32,
    x1: i32,
    y1: i32,
}

impl ClipRect {
    fn contains(self, x: i32, y: i32) -> bool {
        x >= self.x0 && x <= self.x1 && y >= self.y0 && y <= self.y1
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_plot_text(
    image: &mut Image,
    font: &Font,
    style: &TextStyle,
    line_height: i32,
    layout: &Layout,
    plot: &Plot1D,
    x_ticks: &[f64],
    y_ticks: &[f64],
    x_scale: AxisScale,
    x_min: f64,
    x_max: f64,
    y_scale: AxisScale,
    y_min: f64,
    y_max: f64,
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
    if !plot.title.is_empty() {
        draw_text(
            image,
            font,
            i32::from(image.width) / 2,
            4,
            &center_style,
            &plot.title,
        );
    }
    let title_block = if plot.title.is_empty() {
        0
    } else {
        line_height + 4
    };
    if !plot.y_label.is_empty() {
        draw_text(
            image,
            font,
            layout.left,
            4 + title_block,
            &left_style,
            &plot.y_label,
        );
    }
    if !plot.x_label.is_empty() {
        draw_text(
            image,
            font,
            i32::from(image.width) / 2,
            i32::from(image.height)
                .saturating_sub(line_height)
                .saturating_sub(2),
            &center_style,
            &plot.x_label,
        );
    }
    for &tick in x_ticks {
        if let Some(px) = layout.map_x(x_scale, x_min, x_max, tick) {
            let label = format_axis_value(tick);
            let text_width = i32::from(measure_text(font, &label, &left_style).width);
            let x = (px.round() as i32 - text_width / 2)
                .clamp(0, i32::from(image.width).saturating_sub(text_width));
            draw_text(image, font, x, layout.bottom + 5, &left_style, &label);
        }
    }
    for &tick in y_ticks {
        if let Some(py) = layout.map_y(y_scale, y_min, y_max, tick) {
            let label = format_axis_value(tick);
            let y = py.round() as i32 - line_height / 2;
            draw_text(image, font, layout.left - 7, y, &right_style, &label);
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_series(
    image: &mut Image,
    clip: ClipRect,
    series: &CurveSeries,
    layout: &Layout,
    x_scale: AxisScale,
    x_min: f64,
    x_max: f64,
    y_scale: AxisScale,
    y_min: f64,
    y_max: f64,
) {
    let mut previous: Option<(f64, f64)> = None;
    for (index, (&x, &y)) in series.x.iter().zip(&series.y).enumerate() {
        let Some(px) = layout.map_x(x_scale, x_min, x_max, x) else {
            previous = None;
            continue;
        };
        let Some(py) = layout.map_y(y_scale, y_min, y_max, y) else {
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
        if error_y > 0.0 {
            let low = y - error_y;
            let high = y + error_y;
            if let (Some(lo_py), Some(hi_py)) = (
                layout.map_y(y_scale, y_min, y_max, low),
                layout.map_y(y_scale, y_min, y_max, high),
            ) {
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
        }
        let error_x = series.error_x.get(index).copied().unwrap_or(0.0);
        if error_x > 0.0 {
            let low = x - error_x;
            let high = x + error_x;
            if let (Some(lo_px), Some(hi_px)) = (
                layout.map_x(x_scale, x_min, x_max, low),
                layout.map_x(x_scale, x_min, x_max, high),
            ) {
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
}

fn blend_pixel(image: &mut Image, x: i32, y: i32, color: Color) {
    if x < 0 || y < 0 || x >= i32::from(image.width) || y >= i32::from(image.height) {
        return;
    }
    let alpha = u32::from(color[3]);
    if alpha == 0 {
        return;
    }
    let source = premultiply(color);
    let keep = 255 - alpha;
    let offset = 4 * (y as usize * usize::from(image.width) + x as usize);
    let pixel = &mut image.rgba[offset..offset + 4];
    for channel in 0..3 {
        let under = (u32::from(pixel[channel]) * keep + 127) / 255;
        pixel[channel] = (u32::from(source[channel]) + under).min(255) as u8;
    }
    let under_alpha = (u32::from(pixel[3]) * keep + 127) / 255;
    pixel[3] = (alpha + under_alpha).min(255) as u8;
}

fn stamp(image: &mut Image, clip: ClipRect, x: i32, y: i32, color: Color, width: u16) {
    let (size, offset) = (i32::from(width.max(1)), i32::from(width.max(1)) / 2);
    for dy in -offset..size - offset {
        for dx in -offset..size - offset {
            let px = x + dx;
            let py = y + dy;
            if clip.contains(px, py) {
                blend_pixel(image, px, py, color);
            }
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_line(
    image: &mut Image,
    clip: ClipRect,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
    color: Color,
    width: u16,
) {
    let Some((ax, ay, bx, by)) = clip_segment(clip, x0, y0, x1, y1) else {
        return;
    };
    let dx = bx - ax;
    let dy = by - ay;
    let steps = dx.abs().max(dy.abs()).ceil() as i32;
    if steps <= 0 {
        stamp(
            image,
            clip,
            ax.round() as i32,
            ay.round() as i32,
            color,
            width,
        );
        return;
    }
    for step in 0..=steps {
        let t = f64::from(step) / f64::from(steps);
        let px = ax + dx * t;
        let py = ay + dy * t;
        stamp(
            image,
            clip,
            px.round() as i32,
            py.round() as i32,
            color,
            width,
        );
    }
}

fn clip_segment(
    clip: ClipRect,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
) -> Option<(f64, f64, f64, f64)> {
    let dx = x1 - x0;
    let dy = y1 - y0;
    let mut t0 = 0.0_f64;
    let mut t1 = 1.0_f64;
    let boundaries = [
        (-dx, x0 - f64::from(clip.x0)),
        (dx, f64::from(clip.x1) - x0),
        (-dy, y0 - f64::from(clip.y0)),
        (dy, f64::from(clip.y1) - y0),
    ];
    for (p, q) in boundaries {
        if p.abs() < f64::EPSILON {
            if q < 0.0 {
                return None;
            }
            continue;
        }
        let r = q / p;
        if p < 0.0 {
            if r > t1 {
                return None;
            }
            if r > t0 {
                t0 = r;
            }
        } else {
            if r < t0 {
                return None;
            }
            if r < t1 {
                t1 = r;
            }
        }
    }
    if t0 > t1 {
        return None;
    }
    Some((x0 + t0 * dx, y0 + t0 * dy, x0 + t1 * dx, y0 + t1 * dy))
}

fn draw_marker(
    image: &mut Image,
    clip: ClipRect,
    center_x: i32,
    center_y: i32,
    radius: u16,
    color: Color,
) {
    let radius = i32::from(radius);
    if radius <= 0 {
        stamp(image, clip, center_x, center_y, color, 1);
        return;
    }
    let limit = radius * radius;
    for dy in -radius..=radius {
        for dx in -radius..=radius {
            if dx * dx + dy * dy <= limit {
                let x = center_x + dx;
                let y = center_y + dy;
                if clip.contains(x, y) {
                    blend_pixel(image, x, y, color);
                }
            }
        }
    }
}
