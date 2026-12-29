use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text, measure_text};
use crate::ext::advanced::ttf::Font;
use crate::ext::overlay::format_number;
use crate::ext::{Axes3D, ColorMap, DataError};
use crate::image::premultiply;
use crate::math::Vec3;
use crate::{Camera, Color, Image};

/// 一个已排版的坐标轴标签，坐标是文本块左上角。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PlacedLabel {
    /// 标签文字。
    pub text: String,
    /// 左上角横坐标。
    pub x: i32,
    /// 左上角纵坐标。
    pub y: i32,
    /// 直通 RGBA8 颜色。
    pub color: Color,
}

#[derive(Debug, Clone, Copy)]
struct LabelBox {
    x: i32,
    y: i32,
    w: i32,
    h: i32,
}

impl LabelBox {
    fn overlaps(self, other: Self) -> bool {
        self.x < other.x + other.w
            && other.x < self.x + self.w
            && self.y < other.y + other.h
            && other.y < self.y + self.h
    }

    fn inside(self, width: i32, height: i32) -> bool {
        self.x >= 0 && self.y >= 0 && self.x + self.w <= width && self.y + self.h <= height
    }
}

fn project(camera: &Camera, point: [f64; 3], width: u16, height: u16) -> Option<[f64; 2]> {
    let aspect = f64::from(width) / f64::from(height);
    let [x, y, z, w] = camera
        .view_projection(aspect)
        .transform_point(Vec3::from_array(point));
    if !x.is_finite() || !y.is_finite() || !z.is_finite() || !w.is_finite() || w <= 0.0 {
        return None;
    }
    let ndc = [x / w, y / w, z / w];
    if ndc[0].abs() > 1.0 || ndc[1].abs() > 1.0 || !(0.0..=1.0).contains(&ndc[2]) {
        return None;
    }
    Some([
        (ndc[0] * 0.5 + 0.5) * f64::from(width),
        (1.0 - (ndc[1] * 0.5 + 0.5)) * f64::from(height),
    ])
}

fn reserved_boxes(
    axes: &Axes3D,
    camera: &Camera,
    width: u16,
    height: u16,
    font: &Font,
    style: &TextStyle,
    labels: &mut Vec<PlacedLabel>,
) -> Result<Vec<LabelBox>, DataError> {
    let width_i = i32::from(width);
    let height_i = i32::from(height);
    let mut boxes: Vec<LabelBox> = Vec::new();
    for axis in 0..3 {
        let mut endpoint = axes.min();
        endpoint[axis] = axes.max()[axis];
        let Some([sx, sy]) = project(camera, endpoint, width, height) else {
            continue;
        };
        let title = axes.labels()[axis];
        let size = measure_text(font, title, style);
        let (w, h) = (i32::from(size.width), i32::from(size.height));
        let candidates: [(i32, i32); 6] = match axis {
            0 => [
                (8, 4),
                (8, -h - 4),
                (-w - 8, 4),
                (8, 8),
                (4, 4),
                (-w - 4, -h - 4),
            ],
            1 => [
                (-w - 8, -h - 8),
                (8, -h - 8),
                (-w - 8, 4),
                (-w / 2, -h - 8),
                (8, 4),
                (-w - 4, -h - 4),
            ],
            _ => [
                (8, 8),
                (8, -h - 4),
                (-w - 8, 8),
                (4, 4),
                (-w - 4, 4),
                (8, 4),
            ],
        };
        let color = [
            [255, 96, 96, 255],
            [102, 238, 138, 255],
            [110, 176, 255, 255],
        ][axis];
        if let Some((x, y, candidate)) = choose_candidate(
            sx.round() as i32,
            sy.round() as i32,
            w,
            h,
            &candidates,
            width_i,
            height_i,
            &boxes,
        ) {
            boxes.push(candidate);
            labels.push(PlacedLabel {
                text: title.to_owned(),
                x,
                y,
                color,
            });
        }
    }
    Ok(boxes)
}

#[allow(clippy::too_many_arguments)]
fn choose_candidate(
    anchor_x: i32,
    anchor_y: i32,
    width: i32,
    height: i32,
    candidates: &[(i32, i32)],
    viewport_width: i32,
    viewport_height: i32,
    occupied: &[LabelBox],
) -> Option<(i32, i32, LabelBox)> {
    for &(dx, dy) in candidates {
        let candidate = LabelBox {
            x: anchor_x.saturating_add(dx),
            y: anchor_y.saturating_add(dy),
            w: width,
            h: height,
        };
        if candidate.inside(viewport_width, viewport_height)
            && !occupied.iter().any(|other| candidate.overlaps(*other))
        {
            return Some((candidate.x, candidate.y, candidate));
        }
    }
    None
}

/// 为三维坐标轴计算不重叠的刻度与标题布局。
///
/// 标题优先放置，刻度标签依次选择第一个不与已放置标签重叠且落在视口内的候选位置；
/// 没有可用位置的标签会被省略。
pub fn axes_labels(
    axes: &Axes3D,
    camera: &Camera,
    width: u16,
    height: u16,
    font: &Font,
    style: &TextStyle,
) -> Result<Vec<PlacedLabel>, DataError> {
    if width == 0 || height == 0 || style.size == 0 {
        return Err(DataError::new(
            "axes label layout needs a non-empty viewport and font size",
        ));
    }
    let mut labels = Vec::new();
    let layout_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let mut boxes = reserved_boxes(
        axes,
        camera,
        width,
        height,
        font,
        &layout_style,
        &mut labels,
    )?;
    let width_i = i32::from(width);
    let height_i = i32::from(height);
    for axis in 0..3 {
        let color = [[255, 84, 84, 255], [84, 230, 120, 255], [88, 156, 255, 255]][axis];
        for value in axes.tick_values(axis)? {
            let mut point = axes.min();
            point[axis] = value;
            let Some([sx, sy]) = project(camera, point, width, height) else {
                continue;
            };
            let text = format_number(value);
            let size = measure_text(font, &text, &layout_style);
            let (w, h) = (i32::from(size.width), i32::from(size.height));
            let candidates: [(i32, i32); 8] = match axis {
                0 => [
                    (4, 4),
                    (4, -h - 4),
                    (-w - 4, 4),
                    (-w - 4, -h - 4),
                    (4, -h / 2),
                    (-w - 4, -h / 2),
                    (8, 0),
                    (8, -h),
                ],
                1 => [
                    (-w - 4, -h - 4),
                    (-w - 4, 4),
                    (4, -h - 4),
                    (4, 4),
                    (-w - 4, -h / 2),
                    (4, -h / 2),
                    (-w / 2, -h - 4),
                    (-w / 2, 4),
                ],
                _ => [
                    (-w - 4, 4),
                    (4, 4),
                    (-w - 4, -h - 4),
                    (4, -h - 4),
                    (-w - 4, -h / 2),
                    (4, -h / 2),
                    (-w / 2, 4),
                    (-w / 2, -h - 4),
                ],
            };
            if let Some((x, y, candidate)) = choose_candidate(
                sx.round() as i32,
                sy.round() as i32,
                w,
                h,
                &candidates,
                width_i,
                height_i,
                &boxes,
            ) {
                boxes.push(candidate);
                labels.push(PlacedLabel { text, x, y, color });
            }
        }
    }
    Ok(labels)
}

/// 计算并把 TrueType 坐标轴刻度与标题绘制到图像上，返回实际绘制的标签数。
#[allow(clippy::too_many_arguments)]
pub fn draw_axes_labels(
    image: &mut Image,
    axes: &Axes3D,
    camera: &Camera,
    width: u16,
    height: u16,
    font: &Font,
    style: &TextStyle,
) -> Result<usize, DataError> {
    if image.width != width || image.height != height {
        return Err(DataError::new(
            "axes label image size does not match viewport",
        ));
    }
    let labels = axes_labels(axes, camera, width, height, font, style)?;
    let count = labels.len();
    let layout_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    for label in labels {
        let label_style = TextStyle {
            color: label.color,
            ..layout_style
        };
        draw_text(image, font, label.x, label.y, &label_style, &label.text);
    }
    Ok(count)
}

/// 把色条与 TrueType 刻度文字绘制到图像上。
#[allow(clippy::too_many_arguments)]
pub fn draw_colorbar(
    image: &mut Image,
    x: i32,
    y: i32,
    width: u16,
    height: u16,
    map: &ColorMap,
    low: f64,
    high: f64,
    font: &Font,
    style: &TextStyle,
) -> Result<(), DataError> {
    if width == 0
        || height == 0
        || !low.is_finite()
        || !high.is_finite()
        || high <= low
        || style.size == 0
    {
        return Err(DataError::new(
            "colorbar needs positive size, font size and finite low < high",
        ));
    }
    let image_width = i32::from(image.width);
    let image_height = i32::from(image.height);
    for row in 0..height {
        let py = y + i32::from(row);
        if py < 0 || py >= image_height {
            continue;
        }
        let t = 1.0 - (f64::from(row) + 0.5) / f64::from(height);
        let color = premultiply(map.sample(t));
        for column in 0..width {
            let px = x + i32::from(column);
            if px < 0 || px >= image_width {
                continue;
            }
            let offset = 4 * (py as usize * image.width as usize + px as usize);
            image.rgba[offset..offset + 4].copy_from_slice(&color);
        }
    }
    let text_x = x.saturating_add(i32::from(width)).saturating_add(5);
    let text_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    let mid = (low + high) * 0.5;
    draw_text(image, font, text_x, y, &text_style, &format_number(high));
    let mid_y = y
        .saturating_add(i32::from(height / 2))
        .saturating_sub(font.line_height(style.size) / 2);
    draw_text(image, font, text_x, mid_y, &text_style, &format_number(mid));
    let low_y = y
        .saturating_add(i32::from(height))
        .saturating_sub(font.line_height(style.size));
    draw_text(image, font, text_x, low_y, &text_style, &format_number(low));
    Ok(())
}

/// 在图像上绘制带底板、色块与 TrueType 标签的图例。
pub fn draw_legend(
    image: &mut Image,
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
    let mut text_width = 0;
    for (_, label) in entries {
        text_width = text_width.max(i32::from(measure_text(font, label, &label_style).width));
    }
    let panel_width = text_width.saturating_add(24);
    let panel_height = line_height
        .saturating_mul(entries.len() as i32)
        .saturating_add(8);
    for row in 0..panel_height {
        let py = y + row;
        if py < 0 || py >= i32::from(image.height) {
            continue;
        }
        for column in 0..panel_width {
            let px = x + column;
            if px < 0 || px >= i32::from(image.width) {
                continue;
            }
            let offset = 4 * (py as usize * image.width as usize + px as usize);
            let pixel = &mut image.rgba[offset..offset + 4];
            for (channel, tone) in [8_u32, 12, 20].into_iter().enumerate() {
                let under = (u32::from(pixel[channel]) * 35 + 127) / 255;
                let src = (tone * 220 + 127) / 255;
                pixel[channel] = (src + under).min(255) as u8;
            }
            let under = (u32::from(pixel[3]) * 35 + 127) / 255;
            pixel[3] = (220 + under).min(255) as u8;
        }
    }
    for (index, (color, label)) in entries.iter().enumerate() {
        let row_y = y.saturating_add(4 + index as i32 * line_height);
        for row in 0..line_height.min(10) {
            for column in 0..8 {
                let px = x + 4 + column;
                let py = row_y + row;
                if px < 0 || py < 0 || px >= i32::from(image.width) || py >= i32::from(image.height)
                {
                    continue;
                }
                let offset = 4 * (py as usize * image.width as usize + px as usize);
                let color = premultiply(*color);
                image.rgba[offset..offset + 4].copy_from_slice(&color);
            }
        }
        draw_text(image, font, x + 16, row_y, &label_style, label);
    }
    Ok(())
}
