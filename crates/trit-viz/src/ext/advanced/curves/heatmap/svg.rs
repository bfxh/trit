use super::super::draw::{format_axis_value, is_light};
use super::Heatmap;
use super::layout::{HeatmapLayout, compute_layout};
use super::vector::collect_layer_segments;
use crate::ext::DataError;
use crate::ext::advanced::export::{SvgElement, SvgScene};
use crate::ext::advanced::text::{TextAlign, TextStyle, measure_text};
use crate::ext::advanced::ttf::Font;
use crate::ext::overlay::format_number;

impl Heatmap {
    /// 导出为 SVG 矢量场景。
    ///
    /// 热力图按数据单元格输出矢量矩形，向量场与等值线图层输出线段，色条按
    /// 采样分段输出，文本以字形轮廓路径表示；不内嵌位图。
    pub fn to_svg(&self, font: &Font, style: &TextStyle) -> Result<SvgScene, DataError> {
        if self.width == 0 || self.height == 0 || style.size == 0 {
            return Err(DataError::new(
                "heatmap needs a non-empty viewport and positive font size",
            ));
        }
        if self.rows == 0 || self.cols == 0 {
            return Err(DataError::new("heatmap needs non-zero rows and cols"));
        }
        let expected = self
            .rows
            .checked_mul(self.cols)
            .ok_or_else(|| DataError::new("heatmap dimensions overflow"))?;
        if self.data.len() != expected {
            return Err(DataError::new(format!(
                "heatmap has {} values, expected {expected}",
                self.data.len()
            )));
        }
        let (low, high) = self.resolve_value_range()?;
        let extent = self
            .extent
            .unwrap_or((0.0, self.cols as f64, self.rows as f64, 0.0));
        super::validate_extent(extent.0, extent.1, extent.2, extent.3)?;
        self.validate_layers(extent)?;
        render_heatmap_svg(self, font, style, low, high, extent)
    }
}

fn render_heatmap_svg(
    heatmap: &Heatmap,
    font: &Font,
    style: &TextStyle,
    low: f64,
    high: f64,
    extent: (f64, f64, f64, f64),
) -> Result<SvgScene, DataError> {
    let (x_min, x_max, y_bottom, y_top) = extent;
    let width_i = i32::from(heatmap.width);
    let height_i = i32::from(heatmap.height);
    let layout = compute_layout(heatmap, font, style, low, high, extent)?;
    let left = layout.left;
    let top = layout.top;
    let plot_w = layout.plot_w;
    let plot_h = layout.plot_h;
    let line_height = layout.line_height;
    let title_block = layout.title_block;
    let x_ticks = layout.x_ticks.clone();
    let y_ticks = layout.y_ticks.clone();
    let tick_style = TextStyle {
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
    let mut scene =
        SvgScene::new(heatmap.width, heatmap.height).with_background(heatmap.background);
    let span = high - low;
    let cell_w = f64::from(plot_w) / heatmap.cols as f64;
    let cell_h = f64::from(plot_h) / heatmap.rows as f64;
    for row in 0..heatmap.rows {
        for col in 0..heatmap.cols {
            let value = heatmap.data[row * heatmap.cols + col];
            if !value.is_finite() {
                continue;
            }
            let color = heatmap.color_map.sample((value - low) / span);
            scene.push(SvgElement::Rect {
                x: f64::from(left) + col as f64 * cell_w,
                y: f64::from(top) + row as f64 * cell_h,
                width: cell_w,
                height: cell_h,
                fill: Some(color),
                stroke: None,
                stroke_width: 0.0,
            });
        }
    }
    let clip = ClipRect {
        x0: f64::from(left),
        y0: f64::from(top),
        x1: f64::from(left + plot_w - 1),
        y1: f64::from(top + plot_h - 1),
    };
    for segment in collect_layer_segments(heatmap, left, top, plot_w, plot_h, extent) {
        if let Some((x0, y0, x1, y1)) =
            clip_segment(&clip, segment.x0, segment.y0, segment.x1, segment.y1)
        {
            scene.push(SvgElement::Line {
                x1: x0,
                y1: y0,
                x2: x1,
                y2: y1,
                stroke: segment.color,
                stroke_width: f64::from(segment.width.max(1)),
            });
        }
    }
    let light = is_light(heatmap.background);
    let axis = if light {
        [42, 48, 58, 255]
    } else {
        [205, 214, 226, 255]
    };
    let border_bottom = f64::from(top + plot_h);
    scene.push(SvgElement::Rect {
        x: f64::from(left),
        y: f64::from(top),
        width: f64::from(plot_w),
        height: f64::from(plot_h),
        fill: None,
        stroke: Some(axis),
        stroke_width: 1.0,
    });
    let x_span = x_max - x_min;
    for &tick in &x_ticks {
        let u = (tick - x_min) / x_span;
        let px = (f64::from(left) + (u * f64::from(plot_w - 1)).round()).round();
        scene.push(SvgElement::Line {
            x1: px,
            y1: border_bottom,
            x2: px,
            y2: border_bottom + 4.0,
            stroke: axis,
            stroke_width: 1.0,
        });
        let label = format_axis_value(tick);
        let label_w = i32::from(measure_text(font, &label, &tick_style).width);
        let label_x = ((px.round() as i32) - label_w / 2).clamp(0, width_i.saturating_sub(label_w));
        scene.add_text(font, label_x, top + plot_h + 5, &tick_style, &label)?;
    }
    let y_span = y_top - y_bottom;
    for &tick in &y_ticks {
        let norm = (tick - y_bottom) / y_span;
        let py = (f64::from(top) + ((1.0 - norm) * f64::from(plot_h - 1)).round()).round();
        scene.push(SvgElement::Line {
            x1: f64::from(left) - 4.0,
            y1: py,
            x2: f64::from(left),
            y2: py,
            stroke: axis,
            stroke_width: 1.0,
        });
        let label = format_axis_value(tick);
        let label_y = (py.round() as i32) - line_height / 2;
        scene.add_text(font, left - 7, label_y, &right_style, &label)?;
    }
    if heatmap.colorbar {
        draw_colorbar_svg(&mut scene, heatmap, &layout, low, high, font, style)?;
    }
    if !heatmap.title.is_empty() {
        scene.add_text(font, width_i / 2, 4, &center_style, &heatmap.title)?;
    }
    if !heatmap.y_label.is_empty() {
        scene.add_text(font, left, 4 + title_block, &tick_style, &heatmap.y_label)?;
    }
    if !heatmap.x_label.is_empty() {
        scene.add_text(
            font,
            width_i / 2,
            height_i.saturating_sub(line_height).saturating_sub(2),
            &center_style,
            &heatmap.x_label,
        )?;
    }
    Ok(scene)
}

fn draw_colorbar_svg(
    scene: &mut SvgScene,
    heatmap: &Heatmap,
    layout: &HeatmapLayout,
    low: f64,
    high: f64,
    font: &Font,
    style: &TextStyle,
) -> Result<(), DataError> {
    let bar_x = layout.left + layout.plot_w + 10;
    let bar_w = 14;
    let bar_h = layout.plot_h;
    let bands = 64_i32;
    for band in 0..bands {
        let t = 1.0 - (band as f64 + 0.5) / f64::from(bands);
        let color = heatmap.color_map.sample(t);
        scene.push(SvgElement::Rect {
            x: f64::from(bar_x),
            y: f64::from(layout.top) + f64::from(bar_h) * f64::from(band) / f64::from(bands),
            width: f64::from(bar_w),
            height: f64::from(bar_h) / f64::from(bands),
            fill: Some(color),
            stroke: None,
            stroke_width: 0.0,
        });
    }
    scene.push(SvgElement::Rect {
        x: f64::from(bar_x),
        y: f64::from(layout.top),
        width: f64::from(bar_w),
        height: f64::from(bar_h),
        fill: None,
        stroke: Some([205, 214, 226, 255]),
        stroke_width: 1.0,
    });
    let text_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let text_x = bar_x + bar_w + 5;
    let mid = (low + high) * 0.5;
    scene.add_text(font, text_x, layout.top, &text_style, &format_number(high))?;
    let mid_y = layout
        .top
        .saturating_add(bar_h / 2)
        .saturating_sub(font.line_height(style.size) / 2);
    scene.add_text(font, text_x, mid_y, &text_style, &format_number(mid))?;
    let low_y = layout
        .top
        .saturating_add(bar_h)
        .saturating_sub(font.line_height(style.size));
    scene.add_text(font, text_x, low_y, &text_style, &format_number(low))?;
    Ok(())
}

struct ClipRect {
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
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
