mod marks;
use super::super::draw::{axis_ticks, format_axis_value, is_light};
use super::super::{AxisScale, x_tick_target, y_tick_target};
use super::primitives::minor_tick_values;
use super::render::{AxesRanges, Layout};
use super::{Chart, ChartAnnotation};
use crate::Color;
use crate::ext::DataError;
use crate::ext::advanced::export::{SvgElement, SvgScene};
use crate::ext::advanced::text::{TextAlign, TextStyle, measure_text};
use crate::ext::advanced::ttf::Font;
use marks::{draw_bars_svg, draw_box_svg, draw_series_svg, draw_violin_svg, fill_band_svg};

impl Chart {
    /// 导出为 SVG 矢量场景；文本以字形轮廓路径输出，不依赖查看器字体。
    pub fn to_svg(&self, font: &Font, style: &TextStyle) -> Result<SvgScene, DataError> {
        let axes = self.resolve_axes(style)?;
        render_chart_svg(self, font, style, axes)
    }
}

pub(super) fn render_chart_svg(
    chart: &Chart,
    font: &Font,
    style: &TextStyle,
    ranges: AxesRanges,
) -> Result<SvgScene, DataError> {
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
    let clip = ClipRect::new(layout.left, layout.top, layout.right, layout.bottom);
    let primary = Window {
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
            Window {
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
    let mut scene = SvgScene::new(base.width, base.height).with_background(base.background);
    for &tick in &x_ticks {
        if let Some(px) = primary.x(&layout, tick) {
            add_line(
                &mut scene,
                &clip,
                px,
                f64::from(layout.top),
                px,
                f64::from(layout.bottom),
                grid,
                1.0,
            );
        }
    }
    for &tick in &y_ticks {
        if let Some(py) = primary.y(&layout, tick) {
            add_line(
                &mut scene,
                &clip,
                f64::from(layout.left),
                py,
                f64::from(layout.right),
                py,
                grid,
                1.0,
            );
        }
    }
    for bars in &chart.bars {
        draw_bars_svg(&mut scene, &layout, &clip, primary, bars);
    }
    for band in &chart.bands {
        let mut run: Vec<(f64, f64, f64)> = Vec::new();
        for index in 0..band.x.len() {
            match (
                primary.x(&layout, band.x[index]),
                primary.y(&layout, band.lower[index]),
                primary.y(&layout, band.upper[index]),
            ) {
                (Some(x), Some(lower), Some(upper)) => run.push((x, lower, upper)),
                _ => {
                    fill_band_svg(&mut scene, &clip, &run, band.color);
                    run.clear();
                }
            }
        }
        fill_band_svg(&mut scene, &clip, &run, band.color);
    }
    for series in &chart.boxes {
        draw_box_svg(&mut scene, &layout, &clip, primary, series);
    }
    for series in &chart.violins {
        draw_violin_svg(&mut scene, &layout, &clip, primary, series);
    }
    for series in &base.series {
        draw_series_svg(&mut scene, &layout, &clip, primary, series);
    }
    if let Some((series, window)) = secondary {
        for item in series {
            draw_series_svg(&mut scene, &layout, &clip, window, item);
        }
    }
    draw_frame_svg(
        &mut scene,
        &layout,
        chart,
        &x_ticks,
        &y_ticks,
        &secondary_ticks,
        primary,
        secondary.map(|(_, window)| window),
        axis,
        ranges,
    );
    for annotation in &chart.annotations {
        draw_annotation_svg(
            &mut scene,
            &layout,
            &clip,
            primary,
            annotation,
            font,
            style,
            line_height,
        )?;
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
        draw_legend_svg(
            &mut scene,
            layout.left + 8,
            layout.top + 8,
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
        chart,
        primary,
        &x_ticks,
        &y_ticks,
        secondary.map(|(_, window)| window),
        &secondary_ticks,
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

#[derive(Clone, Copy)]
struct Window {
    x_scale: AxisScale,
    x_min: f64,
    x_max: f64,
    y_scale: AxisScale,
    y_min: f64,
    y_max: f64,
}

impl Window {
    fn x(self, layout: &Layout, value: f64) -> Option<f64> {
        map_coord(
            layout.left,
            layout.right,
            self.x_scale,
            self.x_min,
            self.x_max,
            value,
        )
    }

    fn y(self, layout: &Layout, value: f64) -> Option<f64> {
        let t0 = self.y_scale.transform(self.y_min)?;
        let t1 = self.y_scale.transform(self.y_max)?;
        let value = self.y_scale.transform(value)?;
        let u = (value - t0) / (t1 - t0);
        Some(f64::from(layout.bottom) - u * f64::from(layout.bottom - layout.top))
    }
}

fn map_coord(
    start: i32,
    end: i32,
    scale: AxisScale,
    min: f64,
    max: f64,
    value: f64,
) -> Option<f64> {
    let t0 = scale.transform(min)?;
    let t1 = scale.transform(max)?;
    let value = scale.transform(value)?;
    let u = (value - t0) / (t1 - t0);
    Some(f64::from(start) + u * f64::from(end - start))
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
    if let Some((x0, y0, x1, y1)) = clip_segment(clip, x0, y0, x1, y1) {
        scene.push(SvgElement::Line {
            x1: x0,
            y1: y0,
            x2: x1,
            y2: y1,
            stroke: color,
            stroke_width: width,
        });
    }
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

fn clip_polygon(points: &[(f64, f64)], clip: &ClipRect) -> Vec<[f64; 2]> {
    let mut output: Vec<(f64, f64)> = points.to_vec();
    let edges = [
        (clip.x0, true, false),
        (clip.x1, true, true),
        (clip.y0, false, false),
        (clip.y1, false, true),
    ];
    for (bound, is_x, keep_greater) in edges {
        let input = std::mem::take(&mut output);
        if input.is_empty() {
            break;
        }
        let inside = |point: (f64, f64)| {
            let value = if is_x { point.0 } else { point.1 };
            if keep_greater {
                value <= bound + 1e-9
            } else {
                value >= bound - 1e-9
            }
        };
        let intersect = |a: (f64, f64), b: (f64, f64)| {
            if is_x {
                let t = (bound - a.0) / (b.0 - a.0);
                (bound, a.1 + t * (b.1 - a.1))
            } else {
                let t = (bound - a.1) / (b.1 - a.1);
                (a.0 + t * (b.0 - a.0), bound)
            }
        };
        let mut previous = *input.last().unwrap_or(&(0.0, 0.0));
        for current in input {
            let current_inside = inside(current);
            let previous_inside = inside(previous);
            if current_inside != previous_inside {
                output.push(intersect(previous, current));
            }
            if current_inside {
                output.push(current);
            }
            previous = current;
        }
    }
    output.into_iter().map(|(x, y)| [x, y]).collect()
}

fn add_polygon(
    scene: &mut SvgScene,
    clip: &ClipRect,
    points: &[(f64, f64)],
    fill: Option<Color>,
    stroke: Option<Color>,
    stroke_width: f64,
) {
    let clipped = clip_polygon(points, clip);
    if clipped.len() >= 3 {
        scene.push(SvgElement::Polygon {
            points: clipped,
            fill,
            stroke,
            stroke_width,
        });
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_frame_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    chart: &Chart,
    x_ticks: &[f64],
    y_ticks: &[f64],
    secondary_ticks: &[f64],
    primary: Window,
    secondary: Option<Window>,
    axis: Color,
    ranges: AxesRanges,
) {
    let secondary_scale = chart.secondary.as_ref().map(|secondary| secondary.scale);
    let frame_clip = ClipRect::new(
        0,
        0,
        i32::from(chart.base.width) - 1,
        i32::from(chart.base.height) - 1,
    );
    for (x0, y0, x1, y1) in [
        (layout.left, layout.top, layout.right, layout.top),
        (layout.right, layout.top, layout.right, layout.bottom),
        (layout.right, layout.bottom, layout.left, layout.bottom),
        (layout.left, layout.bottom, layout.left, layout.top),
    ] {
        add_line(
            scene,
            &frame_clip,
            f64::from(x0),
            f64::from(y0),
            f64::from(x1),
            f64::from(y1),
            axis,
            1.0,
        );
    }
    for &tick in x_ticks {
        if let Some(px) = primary.x(layout, tick) {
            add_line(
                scene,
                &frame_clip,
                px,
                f64::from(layout.bottom),
                px,
                f64::from(layout.bottom) + 4.0,
                axis,
                1.0,
            );
        }
    }
    for &tick in y_ticks {
        if let Some(py) = primary.y(layout, tick) {
            add_line(
                scene,
                &frame_clip,
                f64::from(layout.left) - 4.0,
                py,
                f64::from(layout.left),
                py,
                axis,
                1.0,
            );
        }
    }
    if let Some(window) = secondary {
        for &tick in secondary_ticks {
            if let Some(py) = window.y(layout, tick) {
                add_line(
                    scene,
                    &frame_clip,
                    f64::from(layout.right),
                    py,
                    f64::from(layout.right) + 4.0,
                    py,
                    axis,
                    1.0,
                );
            }
        }
    }
    if chart.minor_ticks {
        for value in minor_tick_values(primary.x_scale, ranges.x_lo, ranges.x_hi, x_ticks) {
            if let Some(px) = primary.x(layout, value) {
                add_line(
                    scene,
                    &frame_clip,
                    px,
                    f64::from(layout.bottom),
                    px,
                    f64::from(layout.bottom) + 2.0,
                    axis,
                    1.0,
                );
            }
        }
        for value in minor_tick_values(primary.y_scale, ranges.y_lo, ranges.y_hi, y_ticks) {
            if let Some(py) = primary.y(layout, value) {
                add_line(
                    scene,
                    &frame_clip,
                    f64::from(layout.left) - 2.0,
                    py,
                    f64::from(layout.left),
                    py,
                    axis,
                    1.0,
                );
            }
        }
        if let (Some(window), Some(scale), Some((lo, hi))) =
            (secondary, secondary_scale, ranges.secondary)
        {
            for value in minor_tick_values(scale, lo, hi, secondary_ticks) {
                if let Some(py) = window.y(layout, value) {
                    add_line(
                        scene,
                        &frame_clip,
                        f64::from(layout.right),
                        py,
                        f64::from(layout.right) + 2.0,
                        py,
                        axis,
                        1.0,
                    );
                }
            }
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_annotation_svg(
    scene: &mut SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    window: Window,
    annotation: &ChartAnnotation,
    font: &Font,
    style: &TextStyle,
    line_height: i32,
) -> Result<(), DataError> {
    let (Some(anchor_x), Some(anchor_y)) = (
        window.x(layout, annotation.x),
        window.y(layout, annotation.y),
    ) else {
        return Ok(());
    };
    if let Some((target_x, target_y)) = annotation.arrow
        && let (Some(px), Some(py)) = (window.x(layout, target_x), window.y(layout, target_y))
    {
        add_line(
            scene,
            clip,
            anchor_x,
            anchor_y,
            px,
            py,
            annotation.color,
            1.0,
        );
        let dx = px - anchor_x;
        let dy = py - anchor_y;
        let length = (dx * dx + dy * dy).sqrt();
        if length > 1.0 {
            let ux = dx / length;
            let uy = dy / length;
            let wing_x = -uy * 3.0;
            let wing_y = ux * 3.0;
            for sign in [-1.0, 1.0] {
                add_line(
                    scene,
                    clip,
                    px,
                    py,
                    px - ux * 6.0 + sign * wing_x,
                    py - uy * 6.0 + sign * wing_y,
                    annotation.color,
                    1.0,
                );
            }
        }
    }
    if annotation.text.is_empty() {
        return Ok(());
    }
    let text_style = TextStyle {
        color: annotation.color,
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let text_width = i32::from(measure_text(font, &annotation.text, &text_style).width);
    let max_x = i32::from(scene.width).saturating_sub(text_width + 4);
    let max_y = i32::from(scene.height).saturating_sub(line_height + 4);
    let text_x = (anchor_x.round() as i32 + 4).clamp(4.min(max_x), max_x.max(4));
    let text_y = (anchor_y.round() as i32 - line_height - 2).clamp(4.min(max_y), max_y.max(4));
    scene.add_text(font, text_x, text_y, &text_style, &annotation.text)?;
    Ok(())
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
