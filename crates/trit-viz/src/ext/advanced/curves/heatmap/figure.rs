use super::{Figure, FigurePanel, PanelContent};
use crate::Image;
use crate::ext::DataError;
use crate::ext::advanced::text::{TextAlign, TextStyle, draw_text};
use crate::ext::advanced::ttf::Font;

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

fn validate_weights(weights: &[f64], expected: usize, axis: &str) -> Result<(), DataError> {
    if weights.is_empty() || weights.len() != expected {
        return Err(DataError::new(format!(
            "figure needs {expected} {axis} weights"
        )));
    }
    if weights
        .iter()
        .any(|weight| !weight.is_finite() || *weight <= 0.0)
    {
        return Err(DataError::new(format!(
            "figure {axis} weights must be finite and positive"
        )));
    }
    Ok(())
}

fn resolved_weights(weights: &[f64], expected: usize, axis: &str) -> Result<Vec<f64>, DataError> {
    if weights.is_empty() {
        return Ok(vec![1.0; expected]);
    }
    validate_weights(weights, expected, axis)?;
    Ok(weights.to_vec())
}

#[derive(Debug, Clone, Copy, PartialEq)]
struct GridRect {
    row: usize,
    col: usize,
    row_span: usize,
    col_span: usize,
}

pub(super) fn render_figure(
    figure: &Figure,
    font: &Font,
    style: &TextStyle,
) -> Result<Image, DataError> {
    if figure.width == 0 || figure.height == 0 || style.size == 0 {
        return Err(DataError::new(
            "figure needs a non-empty viewport and positive font size",
        ));
    }
    if figure.rows == 0 || figure.cols == 0 {
        return Err(DataError::new("figure needs non-zero rows and cols"));
    }
    let capacity = figure
        .rows
        .checked_mul(figure.cols)
        .ok_or_else(|| DataError::new("figure grid dimensions overflow"))?;
    if figure.panels.is_empty() {
        return Err(DataError::new("figure needs at least one panel"));
    }
    if figure.panels.len() > capacity {
        return Err(DataError::new(format!(
            "figure has {} panels, grid holds at most {capacity}",
            figure.panels.len()
        )));
    }
    let line_height = font.line_height(style.size).max(1);
    let content_top = if figure.title.is_empty() {
        8_i32
    } else {
        4_i32.saturating_add(line_height).saturating_add(6)
    };
    let outer = 8_i32;
    let gap = i32::from(figure.gap);
    let cols =
        i32::try_from(figure.cols).map_err(|_| DataError::new("figure has too many columns"))?;
    let rows =
        i32::try_from(figure.rows).map_err(|_| DataError::new("figure has too many rows"))?;
    let avail_w =
        i64::from(figure.width) - 2 * i64::from(outer) - i64::from(gap) * i64::from(cols - 1);
    let avail_h = i64::from(figure.height)
        - i64::from(content_top)
        - i64::from(outer)
        - i64::from(gap) * i64::from(rows - 1);
    if avail_w <= 0 || avail_h <= 0 {
        return Err(DataError::new(
            "figure cells are too small for the viewport and labels",
        ));
    }
    let max_cols = (avail_w / 32 + 1) as usize;
    let max_rows = (avail_h / 32 + 1) as usize;
    if figure.cols > max_cols || figure.rows > max_rows {
        return Err(DataError::new(
            "figure cells are too small for the viewport and labels",
        ));
    }
    let avail_w = i32::try_from(avail_w).unwrap_or(i32::MAX);
    let avail_h = i32::try_from(avail_h).unwrap_or(i32::MAX);
    let col_weights = resolved_weights(&figure.layout.col_weights, figure.cols, "column")?;
    let row_weights = resolved_weights(&figure.layout.row_weights, figure.rows, "row")?;
    let col_offsets = track_offsets(avail_w, &col_weights);
    let row_offsets = track_offsets(avail_h, &row_weights);
    if col_offsets.windows(2).any(|pair| pair[1] - pair[0] < 32)
        || row_offsets.windows(2).any(|pair| pair[1] - pair[0] < 32)
    {
        return Err(DataError::new(
            "figure cells are too small for the viewport and labels",
        ));
    }
    let rects = resolve_placements(figure)?;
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
    for (index, panel) in figure.panels.iter().enumerate() {
        let rect = rects[index];
        let x = outer + col_offsets[rect.col] + gap * rect.col as i32;
        let y = content_top + row_offsets[rect.row] + gap * rect.row as i32;
        let panel_w = col_offsets[rect.col + rect.col_span] - col_offsets[rect.col]
            + gap * (rect.col_span as i32 - 1);
        let panel_h = row_offsets[rect.row + rect.row_span] - row_offsets[rect.row]
            + gap * (rect.row_span as i32 - 1);
        let cell_width = u16::try_from(panel_w).unwrap_or(u16::MAX);
        let cell_height = u16::try_from(panel_h).unwrap_or(u16::MAX);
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
        blit(&mut image, &rendered, x, y);
        if !panel.label.is_empty() {
            draw_text(
                &mut image,
                font,
                x.saturating_add(4),
                y.saturating_add(4),
                &label_style,
                &panel.label,
            );
        }
    }
    Ok(image)
}

fn track_offsets(available: i32, weights: &[f64]) -> Vec<i32> {
    let total: f64 = weights.iter().sum();
    let mut offsets = Vec::with_capacity(weights.len() + 1);
    offsets.push(0);
    let mut cumulative = 0.0;
    for (index, weight) in weights.iter().enumerate() {
        cumulative += *weight;
        let next = if index + 1 == weights.len() {
            available
        } else {
            (f64::from(available) * cumulative / total).round() as i32
        };
        let previous = offsets.last().copied().unwrap_or(0);
        offsets.push(next.max(previous));
    }
    offsets
}

fn resolve_placements(figure: &Figure) -> Result<Vec<GridRect>, DataError> {
    let count = figure.panels.len();
    if figure.layout.placements.len() > count {
        return Err(DataError::new("figure layout has more cells than panels"));
    }
    let mut rects: Vec<Option<GridRect>> = vec![None; count];
    let mut occupied = vec![false; figure.rows * figure.cols];
    for (index, placement) in figure.layout.placements.iter().enumerate() {
        let Placement::Cell {
            row,
            col,
            row_span,
            col_span,
        } = placement
        else {
            continue;
        };
        let rect = validated_rect(figure, *row, *col, *row_span, *col_span)?;
        mark_occupied(&mut occupied, figure.cols, rect)?;
        rects[index] = Some(rect);
    }
    for (index, slot) in rects.iter_mut().enumerate() {
        if slot.is_some() {
            continue;
        }
        let mut found = None;
        for row in 0..figure.rows {
            for col in 0..figure.cols {
                if !occupied[row * figure.cols + col] {
                    found = Some(GridRect {
                        row,
                        col,
                        row_span: 1,
                        col_span: 1,
                    });
                    break;
                }
            }
            if found.is_some() {
                break;
            }
        }
        let rect = found.ok_or_else(|| {
            DataError::new(format!("figure has no free grid cell for panel {index}"))
        })?;
        occupied[rect.row * figure.cols + rect.col] = true;
        *slot = Some(rect);
    }
    Ok(rects.into_iter().flatten().collect())
}

fn validated_rect(
    figure: &Figure,
    row: usize,
    col: usize,
    row_span: usize,
    col_span: usize,
) -> Result<GridRect, DataError> {
    if row_span == 0 || col_span == 0 {
        return Err(DataError::new("figure cell span must be at least 1"));
    }
    let end_row = row
        .checked_add(row_span)
        .ok_or_else(|| DataError::new("figure cell rows overflow"))?;
    let end_col = col
        .checked_add(col_span)
        .ok_or_else(|| DataError::new("figure cell columns overflow"))?;
    if row >= figure.rows || col >= figure.cols || end_row > figure.rows || end_col > figure.cols {
        return Err(DataError::new(format!(
            "figure cell at ({row}, {col}) with span {row_span}x{col_span} exceeds the {}x{} grid",
            figure.rows, figure.cols
        )));
    }
    Ok(GridRect {
        row,
        col,
        row_span,
        col_span,
    })
}

fn mark_occupied(occupied: &mut [bool], cols: usize, rect: GridRect) -> Result<(), DataError> {
    for row in rect.row..rect.row + rect.row_span {
        for col in rect.col..rect.col + rect.col_span {
            let slot = &mut occupied[row * cols + col];
            if *slot {
                return Err(DataError::new(format!(
                    "figure panels overlap at cell ({row}, {col})"
                )));
            }
            *slot = true;
        }
    }
    Ok(())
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
