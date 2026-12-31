use trit_ui::{Frame, Quad, RasterError, Rect, font};

use crate::ext::{ColorMap, DataError};
use crate::{Color, Error, Image};

/// 把 `trit-ui` 显示列表光栅化并合成到已有图像上；尺寸必须一致。
pub fn composite_frame(image: &mut Image, frame: &Frame) -> Result<(), Error> {
    if image.width != frame.width || image.height != frame.height {
        return Err(Error::Size);
    }
    let layer = trit_ui::rasterize(frame).map_err(|error| match error {
        RasterError::Size => Error::Size,
        RasterError::TooLarge => Error::TooLarge,
    })?;
    image.composite_over(&layer)
}

/// 用内置 3×5 ASCII 点阵在显示列表上绘制一行文字，返回文字宽度（像素）。
///
/// 不支持的字符由字体表替换成 `?`，小写映射成大写。
pub fn paint_text(frame: &mut Frame, x: i32, y: i32, scale: u8, color: Color, text: &str) -> u16 {
    let s = scale.max(1);
    let viewport = frame.viewport();
    for (index, ch) in text.chars().enumerate() {
        let mask = font::glyph(ch);
        if mask == 0 {
            continue;
        }
        let offset = i32::try_from(index * 4 * usize::from(s)).unwrap_or(i32::MAX);
        let x0 = x.saturating_add(offset);
        let width = 3 * u16::from(s);
        let height = 5 * u16::from(s);
        let bounds = Rect::new(x0, y, width, height);
        frame.quads.push(Quad::glyph(bounds, viewport, color, mask));
    }
    font::measure(text, s).0
}

/// 在显示列表上绘制竖直色条：上端为 `high`，下端为 `low`，右侧标出三档刻度。
#[allow(clippy::too_many_arguments)]
pub fn paint_colorbar(
    frame: &mut Frame,
    x: i32,
    y: i32,
    width: u16,
    height: u16,
    map: &ColorMap,
    low: f64,
    high: f64,
) -> Result<(), DataError> {
    if width == 0 || height == 0 || !low.is_finite() || !high.is_finite() || high <= low {
        return Err(DataError::new(
            "colorbar needs positive size and finite low < high",
        ));
    }
    let clip = frame.viewport();
    for row in 0..height {
        let t = 1.0 - (f64::from(row) + 0.5) / f64::from(height);
        let color = map.sample(t);
        frame.quads.push(Quad::solid(
            Rect::new(x, y.saturating_add(i32::from(row)), width, 1),
            clip,
            color,
            0,
        ));
    }
    let text_color = [225, 230, 238, 255];
    let text_x = x.saturating_add(i32::from(width)).saturating_add(3);
    paint_text(frame, text_x, y, 1, text_color, &format_number(high));
    let mid = (low + high) * 0.5;
    paint_text(
        frame,
        text_x,
        y.saturating_add(i32::from(height / 2)).saturating_sub(2),
        1,
        text_color,
        &format_number(mid),
    );
    paint_text(
        frame,
        text_x,
        y.saturating_add(i32::from(height)).saturating_sub(5),
        1,
        text_color,
        &format_number(low),
    );
    Ok(())
}

/// 在显示列表上绘制图例：半透明深色底板、色块和标签。
pub fn paint_legend(frame: &mut Frame, x: i32, y: i32, entries: &[(Color, &str)]) {
    if entries.is_empty() {
        return;
    }
    let clip = frame.viewport();
    let mut text_width = 0_u16;
    for (_, label) in entries {
        text_width = text_width.max(font::measure(label, 1).0);
    }
    let width = text_width.saturating_add(26);
    let height = (entries.len() as u16).saturating_mul(10).saturating_add(4);
    frame.quads.push(Quad::solid(
        Rect::new(x, y, width, height),
        clip,
        [8, 12, 20, 220],
        2,
    ));
    for (index, (color, label)) in entries.iter().enumerate() {
        let row = y.saturating_add(i32::try_from(index * 10).unwrap_or(i32::MAX));
        let row = row.saturating_add(4);
        frame.quads.push(Quad::solid(
            Rect::new(x.saturating_add(4), row, 7, 7),
            clip,
            *color,
            0,
        ));
        paint_text(
            frame,
            x.saturating_add(14),
            row.saturating_add(1),
            1,
            [225, 230, 238, 255],
            label,
        );
    }
}

pub(crate) fn format_number(value: f64) -> String {
    if !value.is_finite() {
        return "NAN".to_owned();
    }
    let rounded = value.round();
    if (value - rounded).abs() < 0.0005 {
        return format!("{rounded:.0}");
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
