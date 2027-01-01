use std::path::Path;
use trit_fsguard::save;

use crate::Color;
use crate::ext::DataError;
use crate::ext::advanced::text::{TextAlign, TextMetrics, TextStyle};
use crate::ext::advanced::ttf::{Font, flatten_contour};
mod merge;
/// SVG 矢量场景中的一个元素。
///
/// 颜色为直通 RGBA8；alpha 会编码为 `fill-opacity` / `stroke-opacity`。
#[derive(Debug, Clone, PartialEq)]
pub enum SvgElement {
    /// 矩形（含填充与可选描边）。
    Rect {
        /// 左上角 x 坐标（像素）。
        x: f64,
        /// 左上角 y 坐标（像素）。
        y: f64,
        /// 宽度（像素）。
        width: f64,
        /// 高度（像素）。
        height: f64,
        /// 填充颜色；`None` 表示不填充。
        fill: Option<Color>,
        /// 描边颜色；`None` 表示不描边。
        stroke: Option<Color>,
        /// 描边宽度（像素）。
        stroke_width: f64,
    },
    /// 线段。
    Line {
        /// 起点 x 坐标。
        x1: f64,
        /// 起点 y 坐标。
        y1: f64,
        /// 终点 x 坐标。
        x2: f64,
        /// 终点 y 坐标。
        y2: f64,
        /// 线条颜色。
        stroke: Color,
        /// 线宽（像素）。
        stroke_width: f64,
    },
    /// 折线（不闭合、不填充）。
    Polyline {
        /// 顶点序列。
        points: Vec<[f64; 2]>,
        /// 线条颜色。
        stroke: Color,
        /// 线宽（像素）。
        stroke_width: f64,
    },
    /// 多边形。
    Polygon {
        /// 顶点序列。
        points: Vec<[f64; 2]>,
        /// 填充颜色；`None` 表示不填充。
        fill: Option<Color>,
        /// 描边颜色；`None` 表示不描边。
        stroke: Option<Color>,
        /// 描边宽度（像素）。
        stroke_width: f64,
    },
    /// 圆。
    Circle {
        /// 圆心 x 坐标。
        cx: f64,
        /// 圆心 y 坐标。
        cy: f64,
        /// 半径（像素）。
        r: f64,
        /// 填充颜色；`None` 表示不填充。
        fill: Option<Color>,
        /// 描边颜色；`None` 表示不描边。
        stroke: Option<Color>,
        /// 描边宽度（像素）。
        stroke_width: f64,
    },
    /// 由若干闭合子路径组成的复合路径，按 `fill-rule="nonzero"` 填充。
    ///
    /// 文本轮廓使用该元素输出，字形孔洞由 TrueType 反向绕向轮廓自然形成。
    Path {
        /// 子路径列表；每个子路径至少包含 2 个点。
        subpaths: Vec<Vec<[f64; 2]>>,
        /// 填充颜色；`None` 表示不填充。
        fill: Option<Color>,
        /// 描边颜色；`None` 表示不描边。
        stroke: Option<Color>,
        /// 描边宽度（像素）。
        stroke_width: f64,
    },
}

/// 独立于光栅后端的 SVG 矢量场景。
///
/// 场景记录画布尺寸、背景色与矢量元素；文本通过 [`Font`] 轮廓转换为路径，
/// 因而不依赖查看器字体。调用 [`encode_svg`] 或 [`write_svg`] 生成零依赖 SVG。
#[derive(Debug, Clone, PartialEq)]
pub struct SvgScene {
    /// 画布宽度（像素）。
    pub width: u16,
    /// 画布高度（像素）。
    pub height: u16,
    /// 背景直通 RGBA8 颜色；alpha 为 0 时不输出背景矩形。
    pub background: Color,
    /// 按绘制顺序排列的矢量元素。
    pub elements: Vec<SvgElement>,
}

impl SvgScene {
    /// 创建指定像素尺寸的透明背景场景。
    pub fn new(width: u16, height: u16) -> Self {
        Self {
            width,
            height,
            background: [0, 0, 0, 0],
            elements: Vec::new(),
        }
    }

    /// 设置背景色。
    pub fn with_background(mut self, background: Color) -> Self {
        self.background = background;
        self
    }

    /// 追加一个矢量元素。
    pub fn push(&mut self, element: SvgElement) {
        self.elements.push(element);
    }

    /// 追加一个矢量元素并返回自身，便于链式构建。
    pub fn with_element(mut self, element: SvgElement) -> Self {
        self.elements.push(element);
        self
    }

    /// 按 [`TextStyle`] 把文本轮廓加入场景，返回与光栅文本一致的排版度量。
    pub fn add_text(
        &mut self,
        font: &Font,
        x: i32,
        y: i32,
        style: &TextStyle,
        text: &str,
    ) -> Result<TextMetrics, DataError> {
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
            let mut subpaths = Vec::new();
            for ch in line.chars() {
                if style.color[3] > 0
                    && let Some(gid) = font.glyph_id(ch)
                {
                    let scale = f64::from(style.size) / f64::from(font.units_per_em());
                    for contour in font.glyph_outline(gid, 0)? {
                        let polygon = flatten_contour(&contour, scale);
                        if polygon.len() < 3 {
                            continue;
                        }
                        subpaths.push(
                            polygon
                                .into_iter()
                                .map(|(px, py)| [f64::from(pen) + px, f64::from(baseline) + py])
                                .collect(),
                        );
                    }
                }
                pen = pen.saturating_add(font.advance(ch, style.size));
            }
            if !subpaths.is_empty() {
                self.elements.push(SvgElement::Path {
                    subpaths,
                    fill: Some(style.color),
                    stroke: None,
                    stroke_width: 0.0,
                });
            }
        }
        Ok(metrics)
    }
}

/// 把场景编码为 SVG 文本；所有坐标必须有限且画布尺寸非零。
pub fn encode_svg(scene: &SvgScene) -> Result<String, DataError> {
    if scene.width == 0 || scene.height == 0 {
        return Err(DataError::new("SVG scene needs a non-empty viewport"));
    }
    let mut out = format!(
        "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"{}\" height=\"{}\" viewBox=\"0 0 {} {}\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n",
        scene.width, scene.height, scene.width, scene.height
    );
    if scene.background[3] > 0 {
        out.push_str(&format!(
            "<rect x=\"0\" y=\"0\" width=\"{}\" height=\"{}\"{}/>\n",
            scene.width,
            scene.height,
            paint_attrs(Some(scene.background), None, 0.0)?
        ));
    }
    for element in &scene.elements {
        out.push_str(&encode_element(element)?);
        out.push('\n');
    }
    out.push_str("</svg>\n");
    Ok(out)
}

/// 把 SVG 场景写入文件。
pub fn write_svg(path: impl AsRef<Path>, scene: &SvgScene) -> Result<(), DataError> {
    let bytes = encode_svg(scene)?.into_bytes();
    save::write(path.as_ref(), bytes, "输出文件").map_err(DataError::new)
}

fn encode_element(element: &SvgElement) -> Result<String, DataError> {
    match element {
        SvgElement::Rect {
            x,
            y,
            width,
            height,
            fill,
            stroke,
            stroke_width,
        } => {
            if *width < 0.0 || *height < 0.0 {
                return Err(DataError::new("SVG rect dimensions must be non-negative"));
            }
            Ok(format!(
                "<rect x=\"{}\" y=\"{}\" width=\"{}\" height=\"{}\"{}/>",
                num(*x)?,
                num(*y)?,
                num(*width)?,
                num(*height)?,
                paint_attrs(*fill, *stroke, *stroke_width)?
            ))
        }
        SvgElement::Line {
            x1,
            y1,
            x2,
            y2,
            stroke,
            stroke_width,
        } => Ok(format!(
            "<line x1=\"{}\" y1=\"{}\" x2=\"{}\" y2=\"{}\"{}/>",
            num(*x1)?,
            num(*y1)?,
            num(*x2)?,
            num(*y2)?,
            paint_attrs(None, Some(*stroke), *stroke_width)?
        )),
        SvgElement::Polyline {
            points,
            stroke,
            stroke_width,
        } => Ok(format!(
            "<polyline points=\"{}\" fill=\"none\"{}/>",
            points_attr(points)?,
            stroke_only_attrs(*stroke, *stroke_width)?
        )),
        SvgElement::Polygon {
            points,
            fill,
            stroke,
            stroke_width,
        } => Ok(format!(
            "<polygon points=\"{}\"{}/>",
            points_attr(points)?,
            paint_attrs(*fill, *stroke, *stroke_width)?
        )),
        SvgElement::Circle {
            cx,
            cy,
            r,
            fill,
            stroke,
            stroke_width,
        } => {
            if *r < 0.0 {
                return Err(DataError::new("SVG circle radius must be non-negative"));
            }
            Ok(format!(
                "<circle cx=\"{}\" cy=\"{}\" r=\"{}\"{}/>",
                num(*cx)?,
                num(*cy)?,
                num(*r)?,
                paint_attrs(*fill, *stroke, *stroke_width)?
            ))
        }
        SvgElement::Path {
            subpaths,
            fill,
            stroke,
            stroke_width,
        } => {
            let mut data = String::new();
            for path in subpaths {
                if path.len() < 2 {
                    continue;
                }
                for (index, point) in path.iter().enumerate() {
                    let command = if index == 0 { 'M' } else { 'L' };
                    data.push_str(&format!("{command}{} {} ", num(point[0])?, num(point[1])?));
                }
                data.push_str("Z ");
            }
            Ok(format!(
                "<path d=\"{}\" fill-rule=\"nonzero\"{}/>",
                data.trim_end(),
                paint_attrs(*fill, *stroke, *stroke_width)?
            ))
        }
    }
}

fn points_attr(points: &[[f64; 2]]) -> Result<String, DataError> {
    let mut out = String::new();
    for (index, point) in points.iter().enumerate() {
        if index > 0 {
            out.push(' ');
        }
        out.push_str(&format!("{},{}", num(point[0])?, num(point[1])?));
    }
    Ok(out)
}

fn paint_attrs(
    fill: Option<Color>,
    stroke: Option<Color>,
    stroke_width: f64,
) -> Result<String, DataError> {
    if !stroke_width.is_finite() || stroke_width < 0.0 {
        return Err(DataError::new(
            "SVG stroke width must be finite and non-negative",
        ));
    }
    let mut attrs = String::new();
    match fill {
        Some(color) => {
            attrs.push_str(&format!(" fill=\"{}\"", hex(color)?));
            if color[3] < 255 {
                attrs.push_str(&format!(
                    " fill-opacity=\"{}\"",
                    num(f64::from(color[3]) / 255.0)?
                ));
            }
        }
        None => attrs.push_str(" fill=\"none\""),
    }
    match stroke {
        Some(color) if stroke_width > 0.0 && color[3] > 0 => {
            attrs.push_str(&format!(
                " stroke=\"{}\" stroke-width=\"{}\"",
                hex(color)?,
                num(stroke_width)?
            ));
            if color[3] < 255 {
                attrs.push_str(&format!(
                    " stroke-opacity=\"{}\"",
                    num(f64::from(color[3]) / 255.0)?
                ));
            }
        }
        _ => {}
    }
    Ok(attrs)
}

fn stroke_only_attrs(color: Color, width: f64) -> Result<String, DataError> {
    let mut attrs = String::new();
    if width > 0.0 && color[3] > 0 {
        attrs.push_str(&format!(
            " stroke=\"{}\" stroke-width=\"{}\"",
            hex(color)?,
            num(width)?
        ));
        if color[3] < 255 {
            attrs.push_str(&format!(
                " stroke-opacity=\"{}\"",
                num(f64::from(color[3]) / 255.0)?
            ));
        }
    }
    Ok(attrs)
}

fn hex(color: Color) -> Result<String, DataError> {
    Ok(format!("#{:02x}{:02x}{:02x}", color[0], color[1], color[2]))
}

fn num(value: f64) -> Result<String, DataError> {
    if !value.is_finite() {
        return Err(DataError::new("SVG coordinates must be finite"));
    }
    let mut text = format!("{value:.3}");
    if text.contains('.') {
        while text.ends_with('0') {
            text.pop();
        }
        if text.ends_with('.') {
            text.pop();
        }
    }
    if text == "-0" {
        text = "0".to_owned();
    }
    Ok(text)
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
