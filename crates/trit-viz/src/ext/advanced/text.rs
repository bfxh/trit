use crate::ext::advanced::ttf::{Font, GlyphBitmap};
use crate::{Color, Image};

/// 文本对齐方式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TextAlign {
    /// 左对齐（`x` 是文本块左边界）。
    Left,
    /// 居中对齐（`x` 是文本块中线）。
    Center,
    /// 右对齐（`x` 是文本块右边界）。
    Right,
}

/// 文本绘制样式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct TextStyle {
    /// 字号（像素）。
    pub size: u16,
    /// 直通 RGBA8 文字颜色。
    pub color: Color,
    /// 行距（像素）；为 0 时使用字体的 ascender - descender。
    pub line_height: u16,
    /// 多行文本的水平对齐方式。
    pub align: TextAlign,
    /// 自动换行宽度（像素）；为 0 时不自动换行，只按 `\n` 分行。
    pub wrap_width: u16,
}

impl Default for TextStyle {
    fn default() -> Self {
        Self {
            size: 16,
            color: [230, 236, 245, 255],
            line_height: 0,
            align: TextAlign::Left,
            wrap_width: 0,
        }
    }
}

/// 文本排版后的包围盒。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct TextMetrics {
    /// 文本块宽度（像素）。
    pub width: u16,
    /// 文本块高度（像素）。
    pub height: u16,
    /// 排版后的行数。
    pub lines: usize,
}

impl TextStyle {
    /// 构造指定字号和颜色的左对齐样式。
    pub fn new(size: u16, color: Color) -> Self {
        Self {
            size,
            color,
            ..Self::default()
        }
    }

    /// 设置行距；0 表示使用字体默认行高。
    pub fn with_line_height(mut self, line_height: u16) -> Self {
        self.line_height = line_height;
        self
    }

    /// 设置水平对齐。
    pub fn with_align(mut self, align: TextAlign) -> Self {
        self.align = align;
        self
    }

    /// 设置自动换行宽度；0 表示关闭。
    pub fn with_wrap_width(mut self, wrap_width: u16) -> Self {
        self.wrap_width = wrap_width;
        self
    }
}

fn effective_line_height(font: &Font, style: &TextStyle) -> i32 {
    if style.line_height == 0 {
        font.line_height(style.size).max(1)
    } else {
        i32::from(style.line_height)
    }
}

fn line_width(font: &Font, text: &str, size: u16) -> i32 {
    text.chars().map(|ch| font.advance(ch, size)).sum()
}

fn wrapped_lines(font: &Font, text: &str, style: &TextStyle) -> Vec<String> {
    let mut lines = Vec::new();
    let max_width = i32::from(style.wrap_width);
    for paragraph in text.split('\n') {
        if style.wrap_width == 0 || line_width(font, paragraph, style.size) <= max_width {
            lines.push(paragraph.to_owned());
            continue;
        }
        let mut current = String::new();
        let mut current_width = 0_i32;
        for ch in paragraph.chars() {
            let advance = font.advance(ch, style.size);
            while current_width + advance > max_width && !current.is_empty() {
                if let Some(index) = current.rfind(char::is_whitespace) {
                    let prefix = current[..index].trim_end();
                    let rest = current[index..].trim_start();
                    if !prefix.is_empty() {
                        lines.push(prefix.to_owned());
                        current = rest.to_owned();
                        current_width = line_width(font, &current, style.size);
                    } else {
                        current = rest.to_owned();
                        current_width = line_width(font, &current, style.size);
                        if current.is_empty() {
                            break;
                        }
                    }
                } else {
                    lines.push(std::mem::take(&mut current));
                    current_width = 0;
                }
            }
            current.push(ch);
            current_width += advance;
        }
        lines.push(current);
    }
    lines
}

fn measure_lines(font: &Font, lines: &[String], style: &TextStyle) -> TextMetrics {
    let width = lines
        .iter()
        .map(|line| line_width(font, line, style.size))
        .max()
        .unwrap_or(0)
        .max(0);
    let width = u16::try_from(width).unwrap_or(u16::MAX);
    let height =
        u16::try_from(effective_line_height(font, style) * lines.len() as i32).unwrap_or(u16::MAX);
    TextMetrics {
        width,
        height,
        lines: lines.len(),
    }
}

/// 按样式测量文本块大小，包含 `\n` 与自动换行。
pub fn measure_text(font: &Font, text: &str, style: &TextStyle) -> TextMetrics {
    let lines = wrapped_lines(font, text, style);
    measure_lines(font, &lines, style)
}

/// 按最大像素宽度对文本做贪心换行；保留原有 `\n` 段落。
pub fn wrap_text(font: &Font, text: &str, size: u16, max_width: u16) -> Vec<String> {
    let style = TextStyle {
        size,
        wrap_width: max_width,
        ..TextStyle::default()
    };
    wrapped_lines(font, text, &style)
}

/// 把 TrueType 文本以 source-over 合成到预乘 RGBA8 图像上。
pub fn draw_text(
    image: &mut Image,
    font: &Font,
    x: i32,
    y: i32,
    style: &TextStyle,
    text: &str,
) -> TextMetrics {
    let lines = wrapped_lines(font, text, style);
    let metrics = measure_lines(font, &lines, style);
    let line_height = effective_line_height(font, style);
    let ascent = font.ascent(style.size);
    for (line_index, line) in lines.iter().enumerate() {
        let width = line_width(font, line, style.size).max(0);
        let start_x = match style.align {
            TextAlign::Left => x,
            TextAlign::Center => x - width / 2,
            TextAlign::Right => x - width,
        };
        let baseline = y
            .saturating_add(i32::try_from(line_index).unwrap_or(i32::MAX) * line_height)
            .saturating_add(ascent);
        let mut pen = start_x;
        for ch in line.chars() {
            if let Some(bitmap) = font.glyph_bitmap(ch, style.size) {
                let gx = pen.saturating_add(bitmap.x_offset);
                let gy = baseline.saturating_add(bitmap.y_offset);
                blend_glyph(image, gx, gy, style.color, &bitmap);
            }
            pen = pen.saturating_add(font.advance(ch, style.size));
        }
    }
    metrics
}

fn blend_glyph(image: &mut Image, x: i32, y: i32, color: Color, bitmap: &GlyphBitmap) {
    let width = i32::from(bitmap.width);
    let height = i32::from(bitmap.height);
    let image_width = i32::from(image.width);
    let image_height = i32::from(image.height);
    let color_alpha = u32::from(color[3]);
    for row in 0..height {
        let py = y + row;
        if py < 0 || py >= image_height {
            continue;
        }
        for column in 0..width {
            let px = x + column;
            if px < 0 || px >= image_width {
                continue;
            }
            let coverage = u32::from(bitmap.coverage[(row * width + column) as usize]);
            if coverage == 0 {
                continue;
            }
            let alpha = (coverage * color_alpha + 127) / 255;
            if alpha == 0 {
                continue;
            }
            let keep = 255 - alpha;
            let offset = 4 * (py as usize * image.width as usize + px as usize);
            let pixel = &mut image.rgba[offset..offset + 4];
            for channel in 0..3 {
                let src = (u32::from(color[channel]) * alpha + 127) / 255;
                let dst = (u32::from(pixel[channel]) * keep + 127) / 255;
                pixel[channel] = (src + dst).min(255) as u8;
            }
            let dst_alpha = (u32::from(pixel[3]) * keep + 127) / 255;
            pixel[3] = (alpha + dst_alpha).min(255) as u8;
        }
    }
}
