use super::super::draw::{format_axis_value, linear_ticks};
use super::Heatmap;
use crate::ext::DataError;
use crate::ext::advanced::text::{TextAlign, TextStyle, measure_text};
use crate::ext::advanced::ttf::Font;
use crate::ext::overlay::format_number;

pub(super) struct HeatmapLayout {
    pub(super) left: i32,
    pub(super) top: i32,
    pub(super) plot_w: i32,
    pub(super) plot_h: i32,
    pub(super) line_height: i32,
    pub(super) title_block: i32,
    pub(super) x_ticks: Vec<f64>,
    pub(super) y_ticks: Vec<f64>,
}

pub(super) fn compute_layout(
    heatmap: &Heatmap,
    font: &Font,
    style: &TextStyle,
    low: f64,
    high: f64,
    extent: (f64, f64, f64, f64),
) -> Result<HeatmapLayout, DataError> {
    let (x_min, x_max, y_bottom, y_top) = extent;
    let width_i = i32::from(heatmap.width);
    let height_i = i32::from(heatmap.height);
    let line_height = font.line_height(style.size).max(1);
    let tick_style = TextStyle {
        align: TextAlign::Left,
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
    Ok(HeatmapLayout {
        left,
        top,
        plot_w,
        plot_h,
        line_height,
        title_block,
        x_ticks,
        y_ticks,
    })
}
