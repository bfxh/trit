use super::super::super::draw::format_axis_value;
use super::super::Chart;
use super::super::render::Layout;
use super::{ClipRect, Window, add_line, add_polygon};
use crate::Color;
use crate::ext::DataError;
use crate::ext::advanced::curves::{BarSeries, CurveSeries};
use crate::ext::advanced::export::{SvgElement, SvgScene};
use crate::ext::advanced::text::{TextAlign, TextStyle, measure_text};
use crate::ext::advanced::ttf::Font;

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

#[allow(clippy::too_many_arguments)]
pub(super) fn draw_labels_svg(
    scene: &mut SvgScene,
    font: &Font,
    style: &TextStyle,
    line_height: i32,
    layout: &Layout,
    chart: &Chart,
    primary: Window,
    x_ticks: &[f64],
    y_ticks: &[f64],
    secondary: Option<Window>,
    secondary_ticks: &[f64],
) -> Result<(), DataError> {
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
        scene.add_text(
            font,
            i32::from(scene.width) / 2,
            4,
            &center_style,
            &chart.base.title,
        )?;
    }
    let title_block = if chart.base.title.is_empty() {
        0
    } else {
        line_height + 4
    };
    if !chart.base.y_label.is_empty() {
        scene.add_text(
            font,
            layout.left,
            4 + title_block,
            &left_style,
            &chart.base.y_label,
        )?;
    }
    if let Some(sec) = &chart.secondary
        && !sec.label.is_empty()
    {
        scene.add_text(
            font,
            layout.right,
            4 + title_block,
            &right_style,
            &sec.label,
        )?;
    }
    if !chart.base.x_label.is_empty() {
        scene.add_text(
            font,
            i32::from(scene.width) / 2,
            i32::from(scene.height)
                .saturating_sub(line_height)
                .saturating_sub(2),
            &center_style,
            &chart.base.x_label,
        )?;
    }
    for &tick in x_ticks {
        if let Some(px) = primary.x(layout, tick) {
            let label = format_axis_value(tick);
            let text_width = i32::from(measure_text(font, &label, &left_style).width);
            let x = (px.round() as i32 - text_width / 2)
                .clamp(0, i32::from(scene.width).saturating_sub(text_width));
            scene.add_text(font, x, layout.bottom + 5, &left_style, &label)?;
        }
    }
    for &tick in y_ticks {
        if let Some(py) = primary.y(layout, tick) {
            let label = format_axis_value(tick);
            let y = py.round() as i32 - line_height / 2;
            scene.add_text(font, layout.left - 7, y, &right_style, &label)?;
        }
    }
    if let Some(window) = secondary {
        for &tick in secondary_ticks {
            if let Some(py) = window.y(layout, tick) {
                let label = format_axis_value(tick);
                let y = py.round() as i32 - line_height / 2;
                scene.add_text(font, layout.right + 7, y, &left_style, &label)?;
            }
        }
    }
    Ok(())
}
