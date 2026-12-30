use super::super::render::Layout;
use super::{ClipRect, Window, add_line, add_polygon};
use crate::Color;
use crate::ext::advanced::curves::{BarSeries, BoxSeries, CurveSeries, ViolinSeries};
use crate::ext::advanced::export::{SvgElement, SvgScene};

pub(super) fn draw_bars_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    window: Window,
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
        let left = x0.min(x1).max(clip.x0);
        let right = x0.max(x1).min(clip.x1);
        let top = baseline.min(value).max(clip.y0);
        let bottom = baseline.max(value).min(clip.y1);
        if right > left && bottom > top {
            scene.push(SvgElement::Rect {
                x: left,
                y: top,
                width: right - left,
                height: bottom - top,
                fill: Some(bars.color),
                stroke: None,
                stroke_width: 0.0,
            });
        }
    }
}

pub(super) fn fill_band_svg(
    scene: &mut SvgScene,
    clip: &ClipRect,
    run: &[(f64, f64, f64)],
    color: Color,
) {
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
    add_polygon(scene, clip, &polygon, Some(color), None, 0.0);
}

fn opaque(color: Color) -> Color {
    [color[0], color[1], color[2], 255]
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

pub(super) fn draw_box_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    window: Window,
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
        let lower_whisker = sorted
            .iter()
            .copied()
            .find(|value| *value >= q1 - 1.5 * iqr)
            .unwrap_or(q1);
        let upper_whisker = sorted
            .iter()
            .rev()
            .copied()
            .find(|value| *value <= q3 + 1.5 * iqr)
            .unwrap_or(q3);
        let (Some(box_low), Some(box_high), Some(mid_y)) = (
            window.y(layout, q1),
            window.y(layout, q3),
            window.y(layout, median),
        ) else {
            continue;
        };
        let left = edge_left.min(edge_right).max(clip.x0);
        let right = edge_left.max(edge_right).min(clip.x1);
        let top = box_low.min(box_high).max(clip.y0);
        let bottom = box_low.max(box_high).min(clip.y1);
        if right > left && bottom > top {
            scene.push(SvgElement::Rect {
                x: left,
                y: top,
                width: right - left,
                height: bottom - top,
                fill: Some(series.color),
                stroke: Some(outline),
                stroke_width: 1.0,
            });
        }
        add_line(scene, clip, left, mid_y, right, mid_y, outline, 2.0);
        if let (Some(low_y), Some(high_y)) = (
            window.y(layout, lower_whisker),
            window.y(layout, upper_whisker),
        ) {
            add_line(
                scene, clip, center_x, box_high, center_x, high_y, outline, 1.0,
            );
            add_line(
                scene, clip, center_x, box_low, center_x, low_y, outline, 1.0,
            );
            let cap = (right - left) * 0.25;
            add_line(
                scene,
                clip,
                center_x - cap,
                high_y,
                center_x + cap,
                high_y,
                outline,
                1.0,
            );
            add_line(
                scene,
                clip,
                center_x - cap,
                low_y,
                center_x + cap,
                low_y,
                outline,
                1.0,
            );
        }
        if series.show_outliers {
            for &value in &sorted {
                if (value < lower_whisker || value > upper_whisker)
                    && let Some(py) = window.y(layout, value)
                    && clip.contains(center_x, py)
                {
                    scene.push(SvgElement::Circle {
                        cx: center_x,
                        cy: py,
                        r: 2.0,
                        fill: Some(outline),
                        stroke: None,
                        stroke_width: 0.0,
                    });
                }
            }
        }
    }
}

pub(super) fn draw_violin_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    window: Window,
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
        if high <= low {
            if let Some(py) = window.y(layout, low) {
                add_line(
                    scene,
                    clip,
                    edge_a.min(edge_b),
                    py,
                    edge_a.max(edge_b),
                    py,
                    outline,
                    2.0,
                );
            }
            continue;
        }
        let count = sorted.len() as f64;
        let mean = sorted.iter().sum::<f64>() / count;
        let variance = sorted.iter().map(|v| (v - mean) * (v - mean)).sum::<f64>() / count;
        let mut bandwidth = 1.06 * variance.sqrt() * count.powf(-0.2);
        bandwidth = (bandwidth * series.bandwidth_scale).max((high - low) * 1e-4);
        let mut grid = Vec::with_capacity(series.density_points);
        let mut densities = Vec::with_capacity(series.density_points);
        let mut max_density = 0.0_f64;
        for index in 0..series.density_points {
            let t = index as f64 / (series.density_points - 1) as f64;
            let y = low + (high - low) * t;
            let density: f64 = sorted
                .iter()
                .map(|sample| {
                    let z = (y - sample) / bandwidth;
                    (-0.5 * z * z).exp()
                })
                .sum();
            max_density = max_density.max(density);
            grid.push(y);
            densities.push(density);
        }
        if max_density <= 0.0 {
            continue;
        }
        let half_px = (edge_b - edge_a).abs() * 0.5;
        let mut polygon = Vec::with_capacity(series.density_points * 2);
        let mut right = Vec::new();
        let mut left = Vec::new();
        for (&y, &density) in grid.iter().zip(&densities) {
            if let Some(py) = window.y(layout, y) {
                let width = half_px * density / max_density;
                right.push((center + width, py));
                left.push((center - width, py));
            }
        }
        if right.len() < 2 {
            continue;
        }
        polygon.extend(right);
        polygon.extend(left.into_iter().rev());
        add_polygon(
            scene,
            clip,
            &polygon,
            Some(series.color),
            Some(outline),
            1.0,
        );
        if series.show_median
            && let Some(py) = window.y(layout, quantile(&sorted, 0.5))
        {
            add_line(
                scene,
                clip,
                center - half_px * 0.35,
                py,
                center + half_px * 0.35,
                py,
                outline,
                2.0,
            );
        }
    }
}

pub(super) fn draw_series_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    window: Window,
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
                add_line(
                    scene,
                    clip,
                    last_x,
                    last_y,
                    px,
                    py,
                    series.color,
                    f64::from(series.line_width.max(1)),
                );
            }
            previous = Some((px, py));
        }
        if series.show_markers && clip.contains(px, py) {
            scene.push(SvgElement::Circle {
                cx: px,
                cy: py,
                r: f64::from(series.marker_radius),
                fill: Some(series.color),
                stroke: None,
                stroke_width: 0.0,
            });
        }
        let error_y = series.error_y.get(index).copied().unwrap_or(0.0);
        if error_y > 0.0
            && let (Some(lo_py), Some(hi_py)) =
                (window.y(layout, y - error_y), window.y(layout, y + error_y))
        {
            add_line(scene, clip, px, lo_py, px, hi_py, series.color, 1.0);
            add_line(
                scene,
                clip,
                px - 3.0,
                lo_py,
                px + 3.0,
                lo_py,
                series.color,
                1.0,
            );
            add_line(
                scene,
                clip,
                px - 3.0,
                hi_py,
                px + 3.0,
                hi_py,
                series.color,
                1.0,
            );
        }
        let error_x = series.error_x.get(index).copied().unwrap_or(0.0);
        if error_x > 0.0
            && let (Some(lo_px), Some(hi_px)) =
                (window.x(layout, x - error_x), window.x(layout, x + error_x))
        {
            add_line(scene, clip, lo_px, py, hi_px, py, series.color, 1.0);
            add_line(
                scene,
                clip,
                lo_px,
                py - 3.0,
                lo_px,
                py + 3.0,
                series.color,
                1.0,
            );
            add_line(
                scene,
                clip,
                hi_px,
                py - 3.0,
                hi_px,
                py + 3.0,
                series.color,
                1.0,
            );
        }
    }
}
