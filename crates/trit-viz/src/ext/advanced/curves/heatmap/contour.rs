#[path = "contour_options.rs"]
mod contour_options;
use super::{Heatmap, segment::LayerSegment};
use crate::{Color, ext::DataError};

/// 叠加在 [`Heatmap`] 上的等值线图层。
///
/// 等值线在热力图数据网格上按 marching squares 提取，网格节点线性铺满
/// [`Heatmap::extent`]；包含 NaN/Inf 的网格单元会被跳过。
#[derive(Debug, Clone, PartialEq)]
pub struct ContourLayer {
    /// 需要绘制的等值线数值；非空且全部有限。
    pub levels: Vec<f64>,
    /// 等值线颜色（直通 RGBA8，可带透明度）。
    pub color: Color,
    /// 等值线线宽（像素），至少按 1 绘制。
    pub line_width: u16,
}

impl ContourLayer {
    /// 创建等值线图层；levels 不能为空且必须全部有限。
    pub fn new(levels: Vec<f64>, color: Color) -> Result<Self, DataError> {
        if levels.is_empty() || levels.iter().any(|level| !level.is_finite()) {
            return Err(DataError::new(
                "contour levels must be non-empty and finite",
            ));
        }
        Ok(Self {
            levels,
            color,
            line_width: 1,
        })
    }

    /// 设置等值线线宽。
    pub fn with_line_width(mut self, width: u16) -> Self {
        self.line_width = width;
        self
    }

    pub(super) fn validate(&self) -> Result<(), DataError> {
        if self.levels.is_empty() || self.levels.iter().any(|level| !level.is_finite()) {
            return Err(DataError::new(
                "contour levels must be non-empty and finite",
            ));
        }
        Ok(())
    }
}

#[allow(clippy::too_many_arguments)]
pub(super) fn segments(
    heatmap: &Heatmap,
    layer: &ContourLayer,
    extent: (f64, f64, f64, f64),
    left: i32,
    top: i32,
    plot_w: i32,
    plot_h: i32,
) -> Vec<LayerSegment> {
    let mut output = Vec::new();
    if heatmap.rows < 2 || heatmap.cols < 2 {
        return output;
    }
    let (x_min, x_max, y_bottom, y_top) = extent;
    let width = f64::from((plot_w - 1).max(1));
    let height = f64::from((plot_h - 1).max(1));
    let map_grid = |col: f64, row: f64| -> (f64, f64) {
        let x = x_min + col / (heatmap.cols - 1) as f64 * (x_max - x_min);
        let y = y_top + row / (heatmap.rows - 1) as f64 * (y_bottom - y_top);
        let px = f64::from(left) + (x - x_min) / (x_max - x_min) * width;
        let norm = (y - y_bottom) / (y_top - y_bottom);
        let py = f64::from(top) + (1.0 - norm) * height;
        (px, py)
    };
    for &level in &layer.levels {
        for row in 0..heatmap.rows - 1 {
            for col in 0..heatmap.cols - 1 {
                let corners = [
                    (
                        [col as f64, row as f64],
                        heatmap.data[row * heatmap.cols + col],
                    ),
                    (
                        [(col + 1) as f64, row as f64],
                        heatmap.data[row * heatmap.cols + col + 1],
                    ),
                    (
                        [(col + 1) as f64, (row + 1) as f64],
                        heatmap.data[(row + 1) * heatmap.cols + col + 1],
                    ),
                    (
                        [col as f64, (row + 1) as f64],
                        heatmap.data[(row + 1) * heatmap.cols + col],
                    ),
                ];
                if corners.iter().any(|(_, value)| !value.is_finite()) {
                    continue;
                }
                let mut crossings = Vec::with_capacity(4);
                for index in 0..4 {
                    let (a, va) = corners[index];
                    let (b, vb) = corners[(index + 1) % 4];
                    if (va >= level) != (vb >= level) {
                        let denominator = vb - va;
                        let t = if denominator == 0.0 {
                            0.5
                        } else {
                            ((level - va) / denominator).clamp(0.0, 1.0)
                        };
                        crossings.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
                    }
                }
                let mut push = |a: [f64; 2], b: [f64; 2]| {
                    let (x0, y0) = map_grid(a[0], a[1]);
                    let (x1, y1) = map_grid(b[0], b[1]);
                    output.push(LayerSegment {
                        x0,
                        y0,
                        x1,
                        y1,
                        color: layer.color,
                        width: layer.line_width.max(1),
                    });
                };
                match crossings.as_slice() {
                    [a, b] => push(*a, *b),
                    [a, b, c, d] => {
                        push(*a, *b);
                        push(*c, *d);
                    }
                    _ => {}
                }
            }
        }
    }
    output
}
