use super::{Figure, FigurePanel, PanelContent};
mod geometry;
mod svg;
use crate::Image;
use crate::ext::DataError;
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text};
use crate::ext::advanced::ttf::Font;
use geometry::{figure_geometry, validate_weights};

/// 多子图网格中带显式行列位置和跨度的面板。
#[derive(Debug, Clone, PartialEq)]
pub struct FigureCell {
    /// 面板内容与角标。
    pub panel: FigurePanel,
    /// 起始行（从 0 开始）。
    pub row: usize,
    /// 起始列（从 0 开始）。
    pub col: usize,
    /// 跨越的行数，至少为 1。
    pub row_span: usize,
    /// 跨越的列数，至少为 1。
    pub col_span: usize,
}

impl FigureCell {
    /// 在 `(row, col)` 放置一个默认 1×1 的面板。
    pub fn new(panel: FigurePanel, row: usize, col: usize) -> Self {
        Self {
            panel,
            row,
            col,
            row_span: 1,
            col_span: 1,
        }
    }

    /// 设置跨行数与跨列数；要求两者都至少为 1。
    pub fn with_span(mut self, row_span: usize, col_span: usize) -> Result<Self, DataError> {
        if row_span == 0 || col_span == 0 {
            return Err(DataError::new("figure cell span must be at least 1"));
        }
        self.row_span = row_span;
        self.col_span = col_span;
        Ok(self)
    }
}

#[derive(Debug, Clone, Copy, PartialEq)]
enum Placement {
    Auto,
    Cell {
        row: usize,
        col: usize,
        row_span: usize,
        col_span: usize,
    },
}

#[derive(Debug, Clone, PartialEq, Default)]
pub(super) struct FigureLayout {
    placements: Vec<Placement>,
    col_weights: Vec<f64>,
    row_weights: Vec<f64>,
}

impl FigureLayout {
    pub(super) fn push_auto(&mut self) {
        self.placements.push(Placement::Auto);
    }
}

impl Figure {
    /// 按指定行列位置放置带跨行/跨列的面板。
    pub fn with_cell(mut self, cell: FigureCell) -> Self {
        self.layout.placements.push(Placement::Cell {
            row: cell.row,
            col: cell.col,
            row_span: cell.row_span,
            col_span: cell.col_span,
        });
        self.panels.push(cell.panel);
        self
    }

    /// 设置各列宽度权重（相对比例）；长度必须等于列数，所有值有限且大于 0。
    pub fn with_col_weights(
        mut self,
        weights: impl IntoIterator<Item = f64>,
    ) -> Result<Self, DataError> {
        let weights: Vec<f64> = weights.into_iter().collect();
        validate_weights(&weights, self.cols, "column")?;
        self.layout.col_weights = weights;
        Ok(self)
    }

    /// 设置各行高度权重（相对比例）；长度必须等于行数，所有值有限且大于 0。
    pub fn with_row_weights(
        mut self,
        weights: impl IntoIterator<Item = f64>,
    ) -> Result<Self, DataError> {
        let weights: Vec<f64> = weights.into_iter().collect();
        validate_weights(&weights, self.rows, "row")?;
        self.layout.row_weights = weights;
        Ok(self)
    }
}

pub(super) fn render_figure(
    figure: &Figure,
    font: &Font,
    style: &TextStyle,
) -> Result<Image, DataError> {
    let geometry = figure_geometry(figure, font, style)?;
    let mut image = Image::new(figure.width, figure.height, figure.background)
        .map_err(|error| DataError::new(format!("cannot allocate figure image: {error}")))?;
    let center_style = TextStyle {
        align: TextAlign::Center,
        wrap_width: 0,
        ..*style
    };
    if !figure.title.is_empty() {
        draw_text(
            &mut image,
            font,
            i32::from(figure.width) / 2,
            4,
            &center_style,
            &figure.title,
        );
    }
    let label_style = TextStyle {
        align: TextAlign::Left,
        wrap_width: 0,
        ..*style
    };
    for (panel, slot) in figure.panels.iter().zip(&geometry.panels) {
        let cell_width = u16::try_from(slot.width).unwrap_or(u16::MAX);
        let cell_height = u16::try_from(slot.height).unwrap_or(u16::MAX);
        let rendered = match &panel.content {
            PanelContent::Curve(plot) => {
                let mut cell = plot.clone();
                cell.width = cell_width;
                cell.height = cell_height;
                cell.render(font, style)?
            }
            PanelContent::Heatmap(plot) => {
                let mut cell = plot.clone();
                cell.width = cell_width;
                cell.height = cell_height;
                cell.render(font, style)?
            }
            PanelContent::Plot3D(plot) => plot.in_cell(cell_width, cell_height, font, style)?,
        };
        blit(&mut image, &rendered, slot.x, slot.y);
        if !panel.label.is_empty() {
            draw_text(
                &mut image,
                font,
                slot.x.saturating_add(4),
                slot.y.saturating_add(4),
                &label_style,
                &panel.label,
            );
        }
    }
    Ok(image)
}

fn blit(dst: &mut Image, src: &Image, x: i32, y: i32) {
    let dst_width = i32::from(dst.width);
    let dst_height = i32::from(dst.height);
    let src_width = usize::from(src.width);
    for (sy, row) in src.rgba.chunks_exact(4 * src_width).enumerate() {
        let dy = y.saturating_add(sy as i32);
        if dy < 0 || dy >= dst_height {
            continue;
        }
        for (sx, source) in row.as_chunks::<4>().0.iter().enumerate() {
            let dx = x.saturating_add(sx as i32);
            if dx < 0 || dx >= dst_width {
                continue;
            }
            let alpha = u32::from(source[3]);
            if alpha == 0 {
                continue;
            }
            let offset = 4 * (dy as usize * usize::from(dst.width) + dx as usize);
            let pixel = &mut dst.rgba[offset..offset + 4];
            let keep = 255 - alpha;
            for channel in 0..3 {
                let under = (u32::from(pixel[channel]) * keep + 127) / 255;
                pixel[channel] = (u32::from(source[channel]) + under).min(255) as u8;
            }
            let under_alpha = (u32::from(pixel[3]) * keep + 127) / 255;
            pixel[3] = (alpha + under_alpha).min(255) as u8;
        }
    }
}
