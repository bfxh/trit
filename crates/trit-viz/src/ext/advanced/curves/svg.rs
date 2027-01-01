use super::draw::{Layout, axis_ticks, format_axis_value, is_light};
use super::{AxisScale, CurveSeries, Plot1D, x_tick_target, y_tick_target};
use crate::Color;
use crate::ext::DataError;
use crate::ext::advanced::export::{SvgElement, SvgScene};
use crate::ext::advanced::text::{TextAlign, TextStyle, measure_text};
use crate::ext::advanced::ttf::Font;

impl Plot1D {
    /// 导出为 SVG 矢量场景；文本以字形轮廓路径输出，不依赖查看器字体。
    pub fn to_svg(&self, font: &Font, style: &TextStyle) -> Result<SvgScene, DataError> {
        if self.width == 0 || self.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "plot needs a non-empty viewport and positive font size",
            ));
        }
        if self.series.is_empty() {
            return Err(DataError::new("plot needs at least one series"));
        }
        for series in &self.series {
            super::validate_series(series)?;
        }
        let (x_lo, x_hi) = super::resolve_range(self.x_range, self.x_scale, &self.series, true)?;
        let (y_lo, y_hi) = super::resolve_range(self.y_range, self.y_scale, &self.series, false)?;
        render_plot_svg(self, font, style, x_lo, x_hi, y_lo, y_hi)
    }
}

fn render_plot_svg(
    plot: &Plot1D,
    font: &Font,
    style: &TextStyle,
    x_lo: f64,
    x_hi: f64,
    y_lo: f64,
    y_hi: f64,
) -> Result<SvgScene, DataError> {
    let x_ticks = axis_ticks(plot.x_scale, x_lo, x_hi, x_tick_target(plot.width));
    let y_ticks = axis_ticks(plot.y_scale, y_lo, y_hi, y_tick_target(plot.height));
    let line_height = font.line_height(style.size).max(1);
    let layout = Layout::new(plot, style, line_height, &y_ticks, font)?;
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
    let clip = ClipRect::new(layout.left, layout.top, layout.right, layout.bottom);
    let mut scene = SvgScene::new(plot.width, plot.height).with_background(plot.background);
    for &tick in &x_ticks {
        if let Some(px) = layout.map_x(plot.x_scale, x_lo, x_hi, tick) {
            add_line(&mut scene, &clip, px, clip.y0, px, clip.y1, grid, 1.0);
        }
    }
    for &tick in &y_ticks {
        if let Some(py) = layout.map_y(plot.y_scale, y_lo, y_hi, tick) {
            add_line(&mut scene, &clip, clip.x0, py, clip.x1, py, grid, 1.0);
        }
    }
    for series in &plot.series {
        draw_series_svg(
            &mut scene,
            &clip,
            &layout,
            plot.x_scale,
            x_lo,
            x_hi,
            plot.y_scale,
            y_lo,
            y_hi,
            series,
        );
    }
    draw_frame_svg(
        &mut scene, &layout, &clip, &x_ticks, &y_ticks, plot, x_lo, x_hi, y_lo, y_hi, axis,
    );
    if plot.legend {
        let entries: Vec<(Color, &str)> = plot
            .series
            .iter()
            .filter(|series| !series.label.is_empty())
            .map(|series| (series.color, series.label.as_str()))
            .collect();
        draw_legend_svg(
            &mut scene,
            clip.x0 as i32 + 8,
            clip.y0 as i32 + 8,
            &entries,
            font,
            style,
        )?;
    }
    draw_labels_svg(
        &mut scene,
        font,
        style,
        line_height,
        &layout,
        plot,
        &x_ticks,
        &y_ticks,
        x_lo,
        x_hi,
        y_lo,
        y_hi,
    )?;
    Ok(scene)
}

struct ClipRect {
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
}

impl ClipRect {
    fn new(x0: i32, y0: i32, x1: i32, y1: i32) -> Self {
        Self {
            x0: f64::from(x0),
            y0: f64::from(y0),
            x1: f64::from(x1),
            y1: f64::from(y1),
        }
    }

    fn contains(&self, x: f64, y: f64) -> bool {
        x >= self.x0 && x <= self.x1 && y >= self.y0 && y <= self.y1
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_frame_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    x_ticks: &[f64],
    y_ticks: &[f64],
    plot: &Plot1D,
    x_lo: f64,
    x_hi: f64,
    y_lo: f64,
    y_hi: f64,
    axis: Color,
) {
    for (x0, y0, x1, y1) in [
        (clip.x0, clip.y0, clip.x1, clip.y0),
        (clip.x1, clip.y0, clip.x1, clip.y1),
        (clip.x1, clip.y1, clip.x0, clip.y1),
        (clip.x0, clip.y1, clip.x0, clip.y0),
    ] {
        add_line(scene, clip, x0, y0, x1, y1, axis, 1.0);
    }
    for &tick in x_ticks {
        if let Some(px) = layout.map_x(plot.x_scale, x_lo, x_hi, tick) {
            add_line(scene, clip, px, clip.y1, px, clip.y1 + 4.0, axis, 1.0);
        }
    }
    for &tick in y_ticks {
        if let Some(py) = layout.map_y(plot.y_scale, y_lo, y_hi, tick) {
            add_line(scene, clip, clip.x0 - 4.0, py, clip.x0, py, axis, 1.0);
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_series_svg(
    scene: &mut SvgScene,
    clip: &ClipRect,
    layout: &Layout,
    x_scale: AxisScale,
    x_lo: f64,
    x_hi: f64,
    y_scale: AxisScale,
    y_lo: f64,
    y_hi: f64,
    series: &CurveSeries,
) {
    let mut previous: Option<(f64, f64)> = None;
    for (index, (&x, &y)) in series.x.iter().zip(&series.y).enumerate() {
        let Some(px) = layout.map_x(x_scale, x_lo, x_hi, x) else {
            previous = None;
            continue;
        };
        let Some(py) = layout.map_y(y_scale, y_lo, y_hi, y) else {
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
                r: f64::from(series.marker_radius.max(1)),
                fill: Some(series.color),
                stroke: None,
                stroke_width: 0.0,
            });
        }
        let error_y = series.error_y.get(index).copied().unwrap_or(0.0);
        if error_y > 0.0
            && let (Some(lo_py), Some(hi_py)) = (
                layout.map_y(y_scale, y_lo, y_hi, y - error_y),
                layout.map_y(y_scale, y_lo, y_hi, y + error_y),
            )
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
            && let (Some(lo_px), Some(hi_px)) = (
                layout.map_x(x_scale, x_lo, x_hi, x - error_x),
                layout.map_x(x_scale, x_lo, x_hi, x + error_x),
            )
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
fn add_line(
    scene: &mut SvgScene,
    clip: &ClipRect,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
    color: Color,
    width: f64,
) {
    let Some((ax, ay, bx, by)) = clip_segment(clip, x0, y0, x1, y1) else {
        return;
    };
    scene.push(SvgElement::Line {
        x1: ax,
        y1: ay,
        x2: bx,
        y2: by,
        stroke: color,
        stroke_width: width,
    });
}

fn clip_segment(
    clip: &ClipRect,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
) -> Option<(f64, f64, f64, f64)> {
    let dx = x1 - x0;
    let dy = y1 - y0;
    let mut t0 = 0.0_f64;
    let mut t1 = 1.0_f64;
    for (p, q) in [
        (-dx, x0 - clip.x0),
        (dx, clip.x1 - x0),
        (-dy, y0 - clip.y0),
        (dy, clip.y1 - y0),
    ] {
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
            t0 = t0.max(r);
        } else {
            if r < t0 {
                return None;
            }
            t1 = t1.min(r);
        }
    }
    (t0 <= t1).then_some((x0 + t0 * dx, y0 + t0 * dy, x0 + t1 * dx, y0 + t1 * dy))
}

fn draw_legend_svg(
    scene: &mut SvgScene,
    x: i32,
    y: i32,
    entries: &[(Color, &str)],
    font: &Font,
    style: &TextStyle,
) -> Result<(), DataError> {
    if style.size == 0 {
        return Err(DataError::new("legend font size must be positive"));
    }
    if entries.is_empty() {
        return Ok(());
    }
    let line_height = font.line_height(style.size).max(1);
    let label_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let mut text_width = 0_i32;
    for (_, label) in entries {
        text_width = text_width.max(i32::from(measure_text(font, label, &label_style).width));
    }
    let panel_width = text_width.saturating_add(24);
    let panel_height = line_height
        .saturating_mul(entries.len() as i32)
        .saturating_add(8);
    scene.push(SvgElement::Rect {
        x: f64::from(x),
        y: f64::from(y),
        width: f64::from(panel_width),
        height: f64::from(panel_height),
        fill: Some([8, 12, 20, 220]),
        stroke: None,
        stroke_width: 0.0,
    });
    for (index, (color, label)) in entries.iter().enumerate() {
        let row_y = y.saturating_add(4 + index as i32 * line_height);
        scene.push(SvgElement::Rect {
            x: f64::from(x + 4),
            y: f64::from(row_y),
            width: 8.0,
            height: f64::from(line_height.min(10)),
            fill: Some(*color),
            stroke: None,
            stroke_width: 0.0,
        });
        scene.add_text(font, x + 16, row_y, &label_style, label)?;
    }
    Ok(())
}

#[allow(clippy::too_many_arguments)]
fn draw_labels_svg(
    scene: &mut SvgScene,
    font: &Font,
    style: &TextStyle,
    line_height: i32,
    layout: &Layout,
    plot: &Plot1D,
    x_ticks: &[f64],
    y_ticks: &[f64],
    x_lo: f64,
    x_hi: f64,
    y_lo: f64,
    y_hi: f64,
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
    if !plot.title.is_empty() {
        scene.add_text(
            font,
            i32::from(scene.width) / 2,
            4,
            &center_style,
            &plot.title,
        )?;
    }
    let title_block = if plot.title.is_empty() {
        0
    } else {
        line_height + 4
    };
    if !plot.y_label.is_empty() {
        scene.add_text(
            font,
            layout.left,
            4 + title_block,
            &left_style,
            &plot.y_label,
        )?;
    }
    if !plot.x_label.is_empty() {
        scene.add_text(
            font,
            i32::from(scene.width) / 2,
            i32::from(scene.height)
                .saturating_sub(line_height)
                .saturating_sub(2),
            &center_style,
            &plot.x_label,
        )?;
    }
    for &tick in x_ticks {
        if let Some(px) = layout.map_x(plot.x_scale, x_lo, x_hi, tick) {
            let label = format_axis_value(tick);
            let text_width = i32::from(measure_text(font, &label, &left_style).width);
            let x = (px.round() as i32 - text_width / 2)
                .clamp(0, i32::from(scene.width).saturating_sub(text_width));
            scene.add_text(font, x, layout.bottom + 5, &left_style, &label)?;
        }
    }
    for &tick in y_ticks {
        if let Some(py) = layout.map_y(plot.y_scale, y_lo, y_hi, tick) {
            let label = format_axis_value(tick);
            let y = py.round() as i32 - line_height / 2;
            scene.add_text(font, layout.left - 7, y, &right_style, &label)?;
        }
    }
    Ok(())
}
