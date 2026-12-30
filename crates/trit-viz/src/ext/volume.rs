use std::collections::HashMap;

use crate::ext::DataError;
use crate::ext::colormap::ColorMap;
use crate::math::Vec3;
use crate::{Color, Mesh, Vertex3};

const TETRAHEDRA: [[usize; 4]; 6] = [
    [0, 1, 3, 7],
    [0, 1, 5, 7],
    [0, 2, 3, 7],
    [0, 2, 6, 7],
    [0, 4, 5, 7],
    [0, 4, 6, 7],
];

const TET_EDGES: [(usize, usize); 6] = [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)];

/// 规则网格标量体数据：`values` 按 `x + nx * (y + ny * z)` 排列。
///
/// 提供轴向切片网格和无歧义的 marching tetrahedra 等值面提取。
#[derive(Debug, Clone, PartialEq)]
pub struct Volume {
    /// 三个方向的采样点数，每个方向至少为 2。
    pub dims: [usize; 3],
    /// 标量值，长度必须等于 `nx * ny * nz` 且全部有限。
    pub values: Vec<f64>,
    /// 世界坐标原点（对应网格下标 `[0, 0, 0]`）。
    pub origin: [f64; 3],
    /// 各方向采样间距，必须为有限正数。
    pub spacing: [f64; 3],
}

impl Volume {
    /// 校验并构造体数据。
    pub fn new(
        dims: [usize; 3],
        values: Vec<f64>,
        origin: [f64; 3],
        spacing: [f64; 3],
    ) -> Result<Self, DataError> {
        let volume = Self {
            dims,
            values,
            origin,
            spacing,
        };
        volume.validate()?;
        Ok(volume)
    }

    /// 提取垂直指定轴的切片网格；`axis` 为 0/1/2，`index` 是网格下标。
    pub fn slice(&self, axis: usize, index: usize, map: &ColorMap) -> Result<Mesh, DataError> {
        self.validate()?;
        if axis >= 3 || index >= self.dims[axis] {
            return Err(DataError::new("slice axis or index is out of range"));
        }
        let (u, v) = match axis {
            0 => (1, 2),
            1 => (0, 2),
            _ => (0, 1),
        };
        let (low, high) = self.range();
        let nu = self.dims[u];
        let nv = self.dims[v];
        let mut vertices = Vec::with_capacity(nu * nv);
        for iv in 0..nv {
            for iu in 0..nu {
                let mut grid = [0_usize; 3];
                grid[axis] = index;
                grid[u] = iu;
                grid[v] = iv;
                let value = self.at(grid[0], grid[1], grid[2]);
                let color = map.sample(normalize(value, low, high));
                vertices.push(Vertex3::new(self.world(grid), color));
            }
        }
        let mut indices = Vec::with_capacity((nu - 1) * (nv - 1) * 6);
        for iv in 0..nv - 1 {
            for iu in 0..nu - 1 {
                let a = (iv * nu + iu) as u32;
                let b = a + 1;
                let c = a + nu as u32;
                let d = c + 1;
                indices.extend_from_slice(&[a, b, c, b, d, c]);
            }
        }
        Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
    }

    /// 用 marching tetrahedra 提取 `level` 等值面，顶点颜色由 `map` 在 `level` 处采样。
    pub fn isosurface(&self, level: f64, map: &ColorMap) -> Result<Mesh, DataError> {
        self.validate()?;
        if !level.is_finite() {
            return Err(DataError::new("isosurface level must be finite"));
        }
        let (low, high) = self.range();
        let color: Color = map.sample(normalize(level, low, high));
        let mut vertices = Vec::new();
        let mut indices = Vec::new();
        let mut edges: HashMap<(usize, usize), u32> = HashMap::new();
        let [nx, ny, nz] = self.dims;
        for z in 0..nz - 1 {
            for y in 0..ny - 1 {
                for x in 0..nx - 1 {
                    let mut grid_index = [0_usize; 8];
                    let mut positions = [[0.0; 3]; 8];
                    let mut values = [0.0; 8];
                    for corner in 0..8 {
                        let gx = x + (corner & 1);
                        let gy = y + ((corner >> 1) & 1);
                        let gz = z + ((corner >> 2) & 1);
                        grid_index[corner] = self.index(gx, gy, gz);
                        positions[corner] = self.world([gx, gy, gz]);
                        values[corner] = self.values[grid_index[corner]];
                    }
                    for tetra in TETRAHEDRA {
                        self.extract_tetra(
                            tetra,
                            &grid_index,
                            &positions,
                            &values,
                            level,
                            color,
                            &mut vertices,
                            &mut indices,
                            &mut edges,
                        )?;
                    }
                }
            }
        }
        Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
    }

    #[allow(clippy::too_many_arguments)]
    fn extract_tetra(
        &self,
        tetra: [usize; 4],
        grid_index: &[usize; 8],
        positions: &[[f64; 3]; 8],
        values: &[f64; 8],
        level: f64,
        color: Color,
        vertices: &mut Vec<Vertex3>,
        indices: &mut Vec<u32>,
        edges: &mut HashMap<(usize, usize), u32>,
    ) -> Result<(), DataError> {
        let inside = [
            values[tetra[0]] > level,
            values[tetra[1]] > level,
            values[tetra[2]] > level,
            values[tetra[3]] > level,
        ];
        let count = inside.iter().filter(|&&flag| flag).count();
        if count == 0 || count == 4 {
            return Ok(());
        }
        let mut inside_center = [0.0; 3];
        let mut inside_count = 0.0;
        let mut outside_center = [0.0; 3];
        let mut outside_count = 0.0;
        for (&corner, flag) in tetra.iter().zip(inside) {
            let target = if flag {
                &mut inside_center
            } else {
                &mut outside_center
            };
            for axis in 0..3 {
                target[axis] += positions[corner][axis];
            }
            if flag {
                inside_count += 1.0;
            } else {
                outside_count += 1.0;
            }
        }
        for axis in 0..3 {
            inside_center[axis] /= inside_count;
            outside_center[axis] /= outside_count;
        }
        let outward = Vec3::from_array(outside_center) - Vec3::from_array(inside_center);

        let mut crossings: Vec<u32> = Vec::with_capacity(4);
        for (i, j) in TET_EDGES {
            if inside[i] == inside[j] {
                continue;
            }
            let ca = tetra[i];
            let cb = tetra[j];
            let ga = grid_index[ca];
            let gb = grid_index[cb];
            let key = if ga < gb { (ga, gb) } else { (gb, ga) };
            let id = if let Some(&id) = edges.get(&key) {
                id
            } else {
                let denominator = values[cb] - values[ca];
                if denominator == 0.0 {
                    return Err(DataError::new("degenerate isosurface edge"));
                }
                let t = ((level - values[ca]) / denominator).clamp(0.0, 1.0);
                let pa = positions[ca];
                let pb = positions[cb];
                let point = [
                    pa[0] + (pb[0] - pa[0]) * t,
                    pa[1] + (pb[1] - pa[1]) * t,
                    pa[2] + (pb[2] - pa[2]) * t,
                ];
                let id = vertices.len() as u32;
                vertices.push(Vertex3::new(point, color));
                edges.insert(key, id);
                id
            };
            crossings.push(id);
        }
        if crossings.len() < 3 {
            return Ok(());
        }
        let center = crossings.iter().fold(Vec3::new(0.0, 0.0, 0.0), |sum, &id| {
            sum + Vec3::from_array(vertices[id as usize].position)
        }) / crossings.len() as f64;
        let mut normal = Vec3::new(0.0, 0.0, 0.0);
        for index in 0..crossings.len() {
            let a = Vec3::from_array(vertices[crossings[index] as usize].position) - center;
            let b = Vec3::from_array(
                vertices[crossings[(index + 1) % crossings.len()] as usize].position,
            ) - center;
            normal = normal + a.cross(b);
        }
        let Some(normal) = normal.normalized() else {
            return Ok(());
        };
        let u_axis = (Vec3::from_array(vertices[crossings[0] as usize].position) - center)
            .normalized()
            .ok_or_else(|| DataError::new("degenerate isosurface polygon"))?;
        let v_axis = normal.cross(u_axis);
        let mut points: Vec<(Vec3, u32)> = crossings
            .iter()
            .map(|&id| (Vec3::from_array(vertices[id as usize].position), id))
            .collect();
        points.sort_by(|a, b| {
            let da = a.0 - center;
            let db = b.0 - center;
            let angle_a = da.dot(v_axis).atan2(da.dot(u_axis));
            let angle_b = db.dot(v_axis).atan2(db.dot(u_axis));
            angle_a.total_cmp(&angle_b)
        });
        if normal.dot(outward) < 0.0 {
            points.reverse();
        }
        for index in 1..points.len() - 1 {
            indices.extend_from_slice(&[points[0].1, points[index].1, points[index + 1].1]);
        }
        Ok(())
    }

    pub(crate) fn validate(&self) -> Result<(), DataError> {
        for axis in 0..3 {
            if self.dims[axis] < 2 {
                return Err(DataError::new("volume dims must each be at least 2"));
            }
            if !self.origin[axis].is_finite() {
                return Err(DataError::new("volume origin must be finite"));
            }
            if !self.spacing[axis].is_finite() || self.spacing[axis] <= 0.0 {
                return Err(DataError::new("volume spacing must be finite and positive"));
            }
        }
        let expected = self.dims[0]
            .checked_mul(self.dims[1])
            .and_then(|n| n.checked_mul(self.dims[2]))
            .ok_or_else(|| DataError::new("volume dimensions overflow"))?;
        if self.values.len() != expected {
            return Err(DataError::new("volume value count does not match dims"));
        }
        if self.values.iter().any(|value| !value.is_finite()) {
            return Err(DataError::new("volume values must be finite"));
        }
        Ok(())
    }

    fn range(&self) -> (f64, f64) {
        let mut low = f64::INFINITY;
        let mut high = f64::NEG_INFINITY;
        for &value in &self.values {
            low = low.min(value);
            high = high.max(value);
        }
        (low, high)
    }

    fn index(&self, x: usize, y: usize, z: usize) -> usize {
        x + self.dims[0] * (y + self.dims[1] * z)
    }

    fn at(&self, x: usize, y: usize, z: usize) -> f64 {
        self.values[self.index(x, y, z)]
    }

    fn world(&self, grid: [usize; 3]) -> [f64; 3] {
        [
            self.origin[0] + grid[0] as f64 * self.spacing[0],
            self.origin[1] + grid[1] as f64 * self.spacing[1],
            self.origin[2] + grid[2] as f64 * self.spacing[2],
        ]
    }
}

fn normalize(value: f64, low: f64, high: f64) -> f64 {
    if high <= low {
        0.5
    } else {
        (value - low) / (high - low)
    }
}
