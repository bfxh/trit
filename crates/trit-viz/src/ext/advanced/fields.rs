use crate::ext::DataError;
use crate::math::Vec3;
use crate::{Color, LineBatch, Vertex3};

/// 二维等值线段的两个端点（网格下标空间）。
pub type ContourSegment = ([f64; 2], [f64; 2]);

/// 在规则二维标量网格上提取等值线段（marching squares）。
///
/// `values` 按行主序存储，长度为 `cols × rows`（`cols/rows >= 2`）；返回值坐标是网格
/// 下标空间 `(col, row)` 中的线段端点。遇到水平/垂直边精确等于 `level` 时可能产生
/// 零长度线段，调用方可自行过滤。
pub fn contour_segments(
    values: &[f64],
    cols: usize,
    rows: usize,
    level: f64,
) -> Result<Vec<ContourSegment>, DataError> {
    if cols < 2 || rows < 2 {
        return Err(DataError::new("contour grid must be at least 2x2"));
    }
    let expected = cols
        .checked_mul(rows)
        .ok_or_else(|| DataError::new("contour grid dimensions overflow"))?;
    if values.len() != expected {
        return Err(DataError::new("contour values length does not match grid"));
    }
    if !level.is_finite() || !values.iter().all(|value| value.is_finite()) {
        return Err(DataError::new("contour values and level must be finite"));
    }
    let mut segments = Vec::new();
    for row in 0..rows - 1 {
        for col in 0..cols - 1 {
            let corners = [
                ([col as f64, row as f64], values[row * cols + col]),
                ([(col + 1) as f64, row as f64], values[row * cols + col + 1]),
                (
                    [(col + 1) as f64, (row + 1) as f64],
                    values[(row + 1) * cols + col + 1],
                ),
                (
                    [(col) as f64, (row + 1) as f64],
                    values[(row + 1) * cols + col],
                ),
            ];
            let mut crossings = Vec::with_capacity(4);
            for index in 0..4 {
                let (a, va) = corners[index];
                let (b, vb) = corners[(index + 1) % 4];
                let inside_a = va >= level;
                let inside_b = vb >= level;
                if inside_a != inside_b {
                    let denominator = vb - va;
                    let t = if denominator == 0.0 {
                        0.5
                    } else {
                        ((level - va) / denominator).clamp(0.0, 1.0)
                    };
                    crossings.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
                }
            }
            match crossings.as_slice() {
                [a, b] => segments.push((*a, *b)),
                [a, b, c, d] => {
                    segments.push((*a, *b));
                    segments.push((*c, *d));
                }
                _ => {}
            }
        }
    }
    Ok(segments)
}

/// 把标量网格等值线映射到三维并生成线段批次。
pub fn contour_line_batch<F>(
    values: &[f64],
    cols: usize,
    rows: usize,
    level: f64,
    map_point: F,
    color: Color,
    width: u16,
) -> Result<LineBatch, DataError>
where
    F: Fn(f64, f64) -> [f64; 3],
{
    let segments = contour_segments(values, cols, rows, level)?;
    let mut vertices = Vec::with_capacity(segments.len() * 2);
    let mut indices = Vec::with_capacity(segments.len() * 2);
    for (a, b) in segments {
        let pa = map_point(a[0], a[1]);
        let pb = map_point(b[0], b[1]);
        if !pa.iter().all(|value| value.is_finite()) || !pb.iter().all(|value| value.is_finite()) {
            return Err(DataError::new(
                "contour mapping returned a non-finite point",
            ));
        }
        let base = vertices.len() as u32;
        vertices.push(Vertex3::new(pa, color));
        vertices.push(Vertex3::new(pb, color));
        indices.push(base);
        indices.push(base + 1);
    }
    LineBatch::new(vertices, indices, width).map_err(|error| DataError::new(error.to_string()))
}

/// 由起点和向量数组生成箭头杆（无箭头端帽）线段批次。
pub fn quiver(
    origins: &[[f64; 3]],
    vectors: &[[f64; 3]],
    scale: f64,
    color: Color,
    width: u16,
) -> Result<LineBatch, DataError> {
    if origins.len() != vectors.len() {
        return Err(DataError::new(
            "quiver origins and vectors must have equal length",
        ));
    }
    if !scale.is_finite() {
        return Err(DataError::new("quiver scale must be finite"));
    }
    if origins.len() > u32::MAX as usize / 2 {
        return Err(DataError::new("too many quiver arrows"));
    }
    let mut vertices = Vec::with_capacity(origins.len() * 2);
    let mut indices = Vec::with_capacity(origins.len() * 2);
    for (origin, vector) in origins.iter().zip(vectors) {
        if !origin.iter().all(|value| value.is_finite())
            || !vector.iter().all(|value| value.is_finite())
        {
            return Err(DataError::new("quiver input must be finite"));
        }
        let start = Vec3::from_array(*origin);
        let end = start + Vec3::from_array(*vector) * scale;
        if !end.is_finite() {
            return Err(DataError::new("quiver endpoint is not finite"));
        }
        let base = vertices.len() as u32;
        vertices.push(Vertex3::new(origin.to_owned(), color));
        vertices.push(Vertex3::new(end.to_array(), color));
        indices.push(base);
        indices.push(base + 1);
    }
    LineBatch::new(vertices, indices, width).map_err(|error| DataError::new(error.to_string()))
}

/// 从最近邻散点向量场积分出流线折线。
///
/// 每一步在 `field_points` 中找离当前位置最近的点，沿其单位向量前进 `step`；`max_steps`
/// 必须位于 `1..=10000`。这是轻量示意实现，不保证与连续场的严格数值积分一致。
#[allow(clippy::too_many_arguments)]
pub fn streamlines(
    field_points: &[[f64; 3]],
    field_vectors: &[[f64; 3]],
    seeds: &[[f64; 3]],
    step: f64,
    max_steps: usize,
    color: Color,
    width: u16,
) -> Result<LineBatch, DataError> {
    if field_points.len() != field_vectors.len() || field_points.is_empty() {
        return Err(DataError::new(
            "streamline field must be non-empty and aligned",
        ));
    }
    if !step.is_finite() || step <= 0.0 || max_steps == 0 || max_steps > 10_000 {
        return Err(DataError::new(
            "streamline needs positive finite step and 1..=10000 steps",
        ));
    }
    let mut vertices = Vec::new();
    let mut indices = Vec::new();
    for seed in seeds {
        if !seed.iter().all(|value| value.is_finite()) {
            return Err(DataError::new("streamline seed must be finite"));
        }
        let mut position = Vec3::from_array(*seed);
        let mut chain = vec![position];
        for _ in 0..max_steps {
            let mut nearest = 0;
            let mut nearest_distance = f64::INFINITY;
            for (index, point) in field_points.iter().enumerate() {
                let candidate = Vec3::from_array(*point);
                if !candidate.is_finite() {
                    return Err(DataError::new("streamline field point is not finite"));
                }
                let distance = (candidate - position).length_squared();
                if distance < nearest_distance {
                    nearest_distance = distance;
                    nearest = index;
                }
            }
            let direction = Vec3::from_array(field_vectors[nearest]);
            if !direction.is_finite() {
                return Err(DataError::new("streamline field vector is not finite"));
            }
            let Some(unit) = direction.normalized() else {
                break;
            };
            position = position + unit * step;
            if !position.is_finite() {
                break;
            }
            chain.push(position);
        }
        if chain.len() < 2 {
            continue;
        }
        let base = vertices.len() as u32;
        for point in &chain {
            vertices.push(Vertex3::new(point.to_array(), color));
        }
        for index in 0..chain.len() - 1 {
            indices.push(base + index as u32);
            indices.push(base + index as u32 + 1);
        }
    }
    LineBatch::new(vertices, indices, width).map_err(|error| DataError::new(error.to_string()))
}
