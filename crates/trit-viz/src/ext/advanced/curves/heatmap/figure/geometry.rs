use super::super::Figure;
use super::Placement;
use crate::ext::DataError;
use crate::ext::advanced::text::TextStyle;
use crate::ext::advanced::ttf::Font;

pub(super) fn validate_weights(
    weights: &[f64],
    expected: usize,
    axis: &str,
) -> Result<(), DataError> {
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
pub(super) struct GridRect {
    pub(super) row: usize,
    pub(super) col: usize,
    pub(super) row_span: usize,
    pub(super) col_span: usize,
}

pub(super) struct PanelBox {
    pub(super) x: i32,
    pub(super) y: i32,
    pub(super) width: i32,
    pub(super) height: i32,
}

pub(super) struct FigureGeometry {
    pub(super) panels: Vec<PanelBox>,
}

pub(super) fn figure_geometry(
    figure: &Figure,
    font: &Font,
    style: &TextStyle,
) -> Result<FigureGeometry, DataError> {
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
    let mut panels = Vec::with_capacity(figure.panels.len());
    for rect in rects {
        let x = outer + col_offsets[rect.col] + gap * rect.col as i32;
        let y = content_top + row_offsets[rect.row] + gap * rect.row as i32;
        let width = col_offsets[rect.col + rect.col_span] - col_offsets[rect.col]
            + gap * (rect.col_span as i32 - 1);
        let height = row_offsets[rect.row + rect.row_span] - row_offsets[rect.row]
            + gap * (rect.row_span as i32 - 1);
        panels.push(PanelBox {
            x,
            y,
            width,
            height,
        });
    }
    Ok(FigureGeometry { panels })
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
