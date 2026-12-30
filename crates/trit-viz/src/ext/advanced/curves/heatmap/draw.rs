use super::super::draw::{format_axis_value, is_light, linear_ticks};
use super::Heatmap;
use crate::ext::DataError;
use crate::ext::advanced::labels::draw_colorbar;
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text, measure_text};
use crate::ext::advanced::ttf::Font;
use crate::ext::overlay::format_number;
use crate::image::premultiply;
use crate::{Color, Image};
pub(super) fn render_heatmap(
    heatmap: &Heatmap,
    font: &Font,
    style: &TextStyle,
    low: f64,
    high: f64,
    extent: (f64, f64, f64, f64),
) -> Result<Image, DataError> {
    let (x_min, x_max, y_bottom, y_top) = extent;
    let width_i = i32::from(heatmap.width);
    let height_i = i32::from(heatmap.height);
    let line_height = font.line_height(style.size).max(1);
    let tick_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let center_style = TextStyle {
        align: TextAlign::Center,
        wrap_width: 0,
        ..*style
    };
    let right_style = TextStyle {
        align: TextAlign::Right,
        wrap_width: 0,
        ..*style
    };
    let x_target = (usize::from(heatmap.width) / 90).clamp(2, 6);
    let y_target = (usize::from(heatmap.height) / 64).clamp(2, 6);
    let x_ticks = linear_ticks(x_min, x_max, x_target);
    let (y_lo, y_hi) = if y_bottom < y_top {
        (y_bottom, y_top)
    } else {
        (y_top, y_bottom)
    };
    let y_ticks = linear_ticks(y_lo, y_hi, y_target);
    let mut widest_y = 0_i32;
    for &tick in &y_ticks {
        let label = format_axis_value(tick);
        let width = measure_text(font, &label, &tick_style).width;
        widest_y = widest_y.max(i32::from(width));
    }
    let mut right_margin = 14_i32;
    if heatmap.colorbar {
        let mut widest_bar = 0_i32;
        for value in [low, (low + high) * 0.5, high] {
            let label = format_number(value);
            let width = measure_text(font, &label, &tick_style).width;
            widest_bar = widest_bar.max(i32::from(width));
        }
        right_margin = 10 + 14 + 5 + widest_bar + 6;
    }
    let title_block = if heatmap.title.is_empty() {
        0
    } else {
        line_height + 4
    };
    let y_label_block = if heatmap.y_label.is_empty() {
        0
    } else {
        line_height + 2
    };
    let top = 4_i32
        .saturating_add(title_block)
        .saturating_add(y_label_block)
        .saturating_add(6);
    let bottom = height_i
        .saturating_sub(if heatmap.x_label.is_empty() {
            0
        } else {
            line_height + 4
        })
        .saturating_sub(line_height)
        .saturating_sub(8);
    let left = widest_y.saturating_add(14);
    let right = width_i.saturating_sub(right_margin);
    let plot_w = right - left;
    let plot_h = bottom - top;
    if plot_w < 24 || plot_h < 24 {
        return Err(DataError::new(
            "heatmap area is too small for the viewport and labels",
        ));
    }
    let mut image = Image::new(heatmap.width, heatmap.height, heatmap.background)
        .map_err(|error| DataError::new(format!("cannot allocate heatmap image: {error}")))?;
    let span = high - low;
    let colors: Vec<Option<Color>> = heatmap
        .data
        .iter()
        .map(|&value| {
            value
                .is_finite()
                .then(|| premultiply(heatmap.color_map.sample((value - low) / span)))
        })
        .collect();
    let plot_h_usize = plot_h as usize;
    let plot_w_usize = plot_w as usize;
    for oy in 0..plot_h_usize {
        let row = (oy * heatmap.rows / plot_h_usize).min(heatmap.rows - 1);
        let py = top + oy as i32;
        for ox in 0..plot_w_usize {
            let col = (ox * heatmap.cols / plot_w_usize).min(heatmap.cols - 1);
            let Some(color) = colors[row * heatmap.cols + col] else {
                continue;
            };
            let px = left + ox as i32;
            let offset = 4 * (py as usize * usize::from(heatmap.width) + px as usize);
            image.rgba[offset..offset + 4].copy_from_slice(&color);
        }
    }
    super::vector::draw_layers(&mut image, heatmap, left, top, plot_w, plot_h, extent);
    let light = is_light(heatmap.background);
    let axis = if light {
        [42, 48, 58, 255]
    } else {
        [205, 214, 226, 255]
    };
    let border_right = left + plot_w;
    let border_bottom = top + plot_h;
    fill_rect(&mut image, left - 1, top - 1, border_right + 1, top, axis);
    fill_rect(
        &mut image,
        left - 1,
        border_bottom,
        border_right + 1,
        border_bottom + 1,
        axis,
    );
    fill_rect(&mut image, left - 1, top - 1, left, border_bottom + 1, axis);
    fill_rect(
        &mut image,
        border_right,
        top - 1,
        border_right + 1,
        border_bottom + 1,
        axis,
    );
    let x_span = x_max - x_min;
    for &tick in &x_ticks {
        let u = (tick - x_min) / x_span;
        let px = left + (u * (plot_w - 1) as f64).round() as i32;
        fill_rect(
            &mut image,
            px,
            border_bottom,
            px + 1,
            border_bottom + 4,
            axis,
        );
        let label = format_axis_value(tick);
        let label_w = i32::from(measure_text(font, &label, &tick_style).width);
        let label_x = (px - label_w / 2).clamp(0, width_i.saturating_sub(label_w));
        draw_text(
            &mut image,
            font,
            label_x,
            border_bottom + 5,
            &tick_style,
            &label,
        );
    }
    let y_span = y_top - y_bottom;
    for &tick in &y_ticks {
        let norm = (tick - y_bottom) / y_span;
        let py = top + ((1.0 - norm) * (plot_h - 1) as f64).round() as i32;
        fill_rect(&mut image, left - 4, py, left, py + 1, axis);
        let label = format_axis_value(tick);
        draw_text(
            &mut image,
            font,
            left - 7,
            py - line_height / 2,
            &right_style,
            &label,
        );
    }
    if heatmap.colorbar {
        let bar_x = border_right + 10;
        let bar_height = u16::try_from(plot_h).unwrap_or(u16::MAX);
        draw_colorbar(
            &mut image,
            bar_x,
            top,
            14,
            bar_height,
            &heatmap.color_map,
            low,
            high,
            font,
            style,
        )?;
    }
    if !heatmap.title.is_empty() {
        draw_text(
            &mut image,
            font,
            width_i / 2,
            4,
            &center_style,
            &heatmap.title,
        );
    }
    if !heatmap.y_label.is_empty() {
        draw_text(
            &mut image,
            font,
            left,
            4 + title_block,
            &tick_style,
            &heatmap.y_label,
        );
    }
    if !heatmap.x_label.is_empty() {
        draw_text(
            &mut image,
            font,
            width_i / 2,
            height_i.saturating_sub(line_height).saturating_sub(2),
            &center_style,
            &heatmap.x_label,
        );
    }
    Ok(image)
}

fn fill_rect(image: &mut Image, x0: i32, y0: i32, x1: i32, y1: i32, color: Color) {
    let color = premultiply(color);
    let min_x = x0.max(0);
    let max_x = x1.min(i32::from(image.width));
    let min_y = y0.max(0);
    let max_y = y1.min(i32::from(image.height));
    if min_x >= max_x || min_y >= max_y {
        return;
    }
    for y in min_y..max_y {
        let start = 4 * (y as usize * usize::from(image.width) + min_x as usize);
        let end = 4 * (y as usize * usize::from(image.width) + max_x as usize);
        for pixel in image.rgba[start..end].as_chunks_mut::<4>().0 {
            pixel.copy_from_slice(&color);
        }
    }
}
