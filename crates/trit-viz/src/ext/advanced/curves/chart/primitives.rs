use super::super::AxisScale;
use crate::image::premultiply;
use crate::{Color, Image};

#[derive(Debug, Clone, Copy)]
pub(super) struct ClipRect {
    pub(super) x0: i32,
    pub(super) y0: i32,
    pub(super) x1: i32,
    pub(super) y1: i32,
}

impl ClipRect {
    pub(super) fn contains(self, x: i32, y: i32) -> bool {
        x >= self.x0 && x <= self.x1 && y >= self.y0 && y <= self.y1
    }
}

pub(super) fn minor_tick_values(
    scale: AxisScale,
    min: f64,
    max: f64,
    major_ticks: &[f64],
) -> Vec<f64> {
    let near_major = |value: f64| {
        major_ticks
            .iter()
            .any(|major| (value - major).abs() <= major.abs().max(1.0) * 1e-9)
    };
    let mut values = Vec::new();
    match scale {
        AxisScale::Linear => {
            let mut step = 0.0_f64;
            for pair in major_ticks.windows(2) {
                let diff = (pair[1] - pair[0]).abs();
                if diff > 0.0 && (step == 0.0 || diff < step) {
                    step = diff;
                }
            }
            if step == 0.0 {
                step = (max - min) / 5.0;
            }
            if !step.is_finite() || step <= 0.0 {
                return values;
            }
            let magnitude = 10_f64.powf(step.log10().floor());
            let normalized = if magnitude > 0.0 {
                step / magnitude
            } else {
                1.0
            };
            let subdivisions = if (normalized - 2.0).abs() < 0.5 { 4 } else { 5 };
            let substep = step / f64::from(subdivisions);
            let start = (min / step).floor() * step;
            for index in 0..4096 {
                let value = start + f64::from(index) * substep;
                if value > max + step * 1e-9 {
                    break;
                }
                if value >= min - step * 1e-9
                    && !near_major(value)
                    && values
                        .last()
                        .is_none_or(|last: &f64| (value - last).abs() > substep * 1e-9)
                {
                    values.push(value);
                }
            }
        }
        AxisScale::Log10 => {
            let low_exp = min.log10().floor() as i32 - 1;
            let high_exp = max.log10().ceil() as i32 + 1;
            for exponent in low_exp..=high_exp {
                let base = 10_f64.powi(exponent);
                if !base.is_finite() || base <= 0.0 {
                    continue;
                }
                for multiplier in 2..=9 {
                    let value = base * f64::from(multiplier);
                    if value >= min * (1.0 - 1e-12)
                        && value <= max * (1.0 + 1e-12)
                        && !near_major(value)
                        && values
                            .last()
                            .is_none_or(|last: &f64| (value - last).abs() > value.abs() * 1e-9)
                    {
                        values.push(value);
                    }
                }
            }
        }
    }
    if values.len() > 256 {
        let stride = values.len().div_ceil(256);
        values = values.into_iter().step_by(stride).collect();
    }
    values
}

pub(super) fn blend_pixel(image: &mut Image, x: i32, y: i32, color: Color) {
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

pub(super) fn stamp(image: &mut Image, clip: ClipRect, x: i32, y: i32, color: Color, width: u16) {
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
pub(super) fn draw_line(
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

pub(super) fn clip_segment(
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

pub(super) fn draw_marker(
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

#[allow(clippy::too_many_arguments)]
pub(super) fn fill_rect(
    image: &mut Image,
    clip: ClipRect,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
    color: Color,
) {
    let first_x = ((x0 - 0.5).ceil() as i32).max(clip.x0);
    let last_x = ((x1 - 0.5).floor() as i32).min(clip.x1);
    let first_y = ((y0 - 0.5).ceil() as i32).max(clip.y0);
    let last_y = ((y1 - 0.5).floor() as i32).min(clip.y1);
    if first_x > last_x || first_y > last_y {
        return;
    }
    for y in first_y..=last_y {
        for x in first_x..=last_x {
            blend_pixel(image, x, y, color);
        }
    }
}

pub(super) fn fill_polygon(image: &mut Image, clip: ClipRect, points: &[(f64, f64)], color: Color) {
    if points.len() < 3 || color[3] == 0 {
        return;
    }
    let min_y = points
        .iter()
        .map(|point| point.1)
        .fold(f64::INFINITY, f64::min);
    let max_y = points
        .iter()
        .map(|point| point.1)
        .fold(f64::NEG_INFINITY, f64::max);
    if !min_y.is_finite() || !max_y.is_finite() {
        return;
    }
    let first_y = (min_y.floor() as i32).max(clip.y0);
    let last_y = (max_y.ceil() as i32).min(clip.y1);
    let mut intersections: Vec<f64> = Vec::new();
    for y in first_y..=last_y {
        let scan_y = f64::from(y) + 0.5;
        intersections.clear();
        for index in 0..points.len() {
            let (x1, y1) = points[index];
            let (x2, y2) = points[(index + 1) % points.len()];
            if (y1 <= scan_y && y2 > scan_y) || (y2 <= scan_y && y1 > scan_y) {
                let t = (scan_y - y1) / (y2 - y1);
                intersections.push(x1 + t * (x2 - x1));
            }
        }
        intersections.sort_by(|a, b| a.total_cmp(b));
        for pair in intersections.as_chunks::<2>().0 {
            let first_x = ((pair[0] - 0.5).ceil() as i32).max(clip.x0);
            let last_x = ((pair[1] - 0.5).floor() as i32).min(clip.x1);
            for x in first_x..=last_x {
                blend_pixel(image, x, y, color);
            }
        }
    }
}
