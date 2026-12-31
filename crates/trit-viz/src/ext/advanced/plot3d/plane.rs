use std::cmp::Ordering;

use super::Plot3D;
use super::slices::{data_range, normalize};
use crate::{ColorMap, DataError, Mesh, Vertex3, Volume};

const BOX_EDGES: [(usize, usize); 12] = [
    (0, 1),
    (0, 2),
    (0, 4),
    (1, 3),
    (1, 5),
    (2, 3),
    (2, 6),
    (3, 7),
    (4, 5),
    (4, 6),
    (5, 7),
    (6, 7),
];

/// 任意方向的平面切片定义：平面经过 `origin`，法向为 `normal`。
///
/// 构造时会把法向归一化；通过结构体字面量直接创建时，`mesh` 仍会重新归一化。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct SlicePlane {
    /// 平面上的任意一点（世界坐标）。
    pub origin: [f64; 3],
    /// 平面法向，非零且有限。
    pub normal: [f64; 3],
}

impl SlicePlane {
    /// 构造切片平面；要求 `origin`、`normal` 有限且法向非零。
    pub fn new(origin: [f64; 3], normal: [f64; 3]) -> Result<Self, DataError> {
        let unit = unit_normal(&normal)?;
        if !origin.iter().all(|value| value.is_finite()) {
            return Err(DataError::new("slice plane origin must be finite"));
        }
        Ok(Self {
            origin,
            normal: unit,
        })
    }

    /// 对体数据做三线性采样，生成平面与体数据包围盒相交区域的色图切片网格。
    ///
    /// `samples` 为平面内两个参数方向上的采样点数（含边界），每轴必须在 2 到 4096
    /// 之间；`range` 为 `None` 时使用体数据全局有限值域。平面不与体数据内部相交、
    /// 或只擦到边/角时返回 `DataError`。
    pub fn mesh(
        &self,
        volume: &Volume,
        map: &ColorMap,
        range: Option<(f64, f64)>,
        samples: [usize; 2],
    ) -> Result<Mesh, DataError> {
        volume.validate()?;
        let normal = unit_normal(&self.normal)?;
        if !self.origin.iter().all(|value| value.is_finite()) {
            return Err(DataError::new("slice plane origin must be finite"));
        }
        if samples[0] < 2 || samples[1] < 2 || samples[0] > 4096 || samples[1] > 4096 {
            return Err(DataError::new(
                "slice plane samples must be between 2 and 4096 per axis",
            ));
        }
        let (low, high) = resolve_range(volume, range)?;
        let (min, max) = volume.world_bounds()?;
        let scale = (max[0] - min[0])
            .max(max[1] - min[1])
            .max(max[2] - min[2])
            .max(1e-12);
        let eps = 1e-9 * scale;
        let (u_axis, v_axis) = plane_basis(normal);
        let polygon = plane_section(min, max, &self.origin, normal, eps)?;
        let polygon: Vec<[f64; 2]> = polygon
            .iter()
            .map(|point| {
                let relative = sub(*point, self.origin);
                [dot(relative, u_axis), dot(relative, v_axis)]
            })
            .collect();
        let polygon = order_polygon(polygon, eps)?;
        let (umin, umax, vmin, vmax) = polygon.iter().fold(
            (
                f64::INFINITY,
                f64::NEG_INFINITY,
                f64::INFINITY,
                f64::NEG_INFINITY,
            ),
            |(umin, umax, vmin, vmax), point| {
                (
                    umin.min(point[0]),
                    umax.max(point[0]),
                    vmin.min(point[1]),
                    vmax.max(point[1]),
                )
            },
        );
        let mut vertices = Vec::new();
        let mut indices = Vec::new();
        let du = (umax - umin) / (samples[0] - 1) as f64;
        let dv = (vmax - vmin) / (samples[1] - 1) as f64;
        for j in 0..samples[1] - 1 {
            let v0 = vmin + dv * j as f64;
            let v1 = vmin + dv * (j + 1) as f64;
            for i in 0..samples[0] - 1 {
                let u0 = umin + du * i as f64;
                let u1 = umin + du * (i + 1) as f64;
                let cell = [[u0, v0], [u1, v0], [u1, v1], [u0, v1]];
                let clipped = clip_convex(&cell, &polygon, eps);
                let clipped = clean_polygon(clipped, eps);
                if clipped.len() < 3 {
                    continue;
                }
                let base = vertices.len() as u32;
                for &point in &clipped {
                    let world = add(
                        self.origin,
                        add(scale_vec(u_axis, point[0]), scale_vec(v_axis, point[1])),
                    );
                    let value = trilinear(volume, world);
                    let color = map.sample(normalize(value, low, high));
                    vertices.push(Vertex3::new(world, color));
                }
                for k in 1..clipped.len() - 1 {
                    indices.extend_from_slice(&[base, base + k as u32, base + k as u32 + 1]);
                }
            }
        }
        if vertices.is_empty() {
            return Err(DataError::new(
                "slice plane intersection has no renderable area",
            ));
        }
        Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
    }
}

impl Volume {
    /// 用任意方向的平面切出切片网格；采样密度按体数据最大边长自动选择。
    pub fn slice_plane(&self, plane: &SlicePlane, map: &ColorMap) -> Result<Mesh, DataError> {
        self.slice_plane_range(plane, map, None)
    }

    /// 同 [`Volume::slice_plane`]，但可用 `range` 显式指定颜色映射值域。
    pub fn slice_plane_range(
        &self,
        plane: &SlicePlane,
        map: &ColorMap,
        range: Option<(f64, f64)>,
    ) -> Result<Mesh, DataError> {
        plane.mesh(self, map, range, default_samples(self))
    }
}

impl Plot3D {
    /// 添加任意方向的平面切片；按当前色图与值域生成网格并开启色条。
    ///
    /// 需要先设置体数据；采样点数按体数据最大边长自动选择（每轴最多 256）。
    pub fn with_slice_plane(mut self, plane: SlicePlane) -> Result<Self, DataError> {
        let volume = self
            .volume
            .as_ref()
            .ok_or_else(|| DataError::new("plot3d slice plane requires a volume"))?;
        let range = self.color_range.or(self.volume_options.value_range);
        let mesh = plane.mesh(volume, &self.color_map, range, default_samples(volume))?;
        self.scene.add_mesh(mesh);
        self.colorbar = true;
        Ok(self)
    }
}

fn default_samples(volume: &Volume) -> [usize; 2] {
    let longest = volume.dims[0].max(volume.dims[1]).max(volume.dims[2]);
    let samples = longest.clamp(2, 256);
    [samples, samples]
}

fn resolve_range(volume: &Volume, range: Option<(f64, f64)>) -> Result<(f64, f64), DataError> {
    match range {
        Some((low, high)) => {
            if !low.is_finite() || !high.is_finite() || low >= high {
                return Err(DataError::new(
                    "slice color range must be finite with min < max",
                ));
            }
            Ok((low, high))
        }
        None => Ok(data_range(&volume.values)),
    }
}

fn unit_normal(normal: &[f64; 3]) -> Result<[f64; 3], DataError> {
    if !normal.iter().all(|value| value.is_finite()) {
        return Err(DataError::new("slice plane normal must be finite"));
    }
    let length = dot(*normal, *normal).sqrt();
    if length <= 1e-12 || !length.is_finite() {
        return Err(DataError::new(
            "slice plane normal must be finite and non-zero",
        ));
    }
    Ok(scale_vec(*normal, 1.0 / length))
}

fn plane_basis(normal: [f64; 3]) -> ([f64; 3], [f64; 3]) {
    let components = [normal[0].abs(), normal[1].abs(), normal[2].abs()];
    let helper = if components[0] <= components[1] && components[0] <= components[2] {
        [1.0, 0.0, 0.0]
    } else if components[1] <= components[2] {
        [0.0, 1.0, 0.0]
    } else {
        [0.0, 0.0, 1.0]
    };
    let u = normalize_vec(cross(helper, normal));
    let v = cross(normal, u);
    (u, v)
}

fn plane_section(
    min: [f64; 3],
    max: [f64; 3],
    origin: &[f64; 3],
    normal: [f64; 3],
    eps: f64,
) -> Result<Vec<[f64; 3]>, DataError> {
    let mut corners = [[0.0; 3]; 8];
    for (index, corner) in corners.iter_mut().enumerate() {
        *corner = [
            if index & 1 == 0 { min[0] } else { max[0] },
            if index & 2 == 0 { min[1] } else { max[1] },
            if index & 4 == 0 { min[2] } else { max[2] },
        ];
    }
    let distances: Vec<f64> = corners
        .iter()
        .map(|corner| dot(sub(*corner, *origin), normal))
        .collect();
    if distances.iter().all(|value| *value > eps) || distances.iter().all(|value| *value < -eps) {
        return Err(DataError::new("slice plane does not intersect the volume"));
    }
    let mut points = Vec::new();
    let tolerance = eps * 10.0;
    for (index, distance) in distances.iter().enumerate() {
        if distance.abs() <= eps {
            push_unique(&mut points, corners[index], tolerance);
        }
    }
    for (first, second) in BOX_EDGES {
        let (d_first, d_second) = (distances[first], distances[second]);
        let crosses = (d_first > eps && d_second < -eps) || (d_first < -eps && d_second > eps);
        if crosses {
            let t = d_first / (d_first - d_second);
            let point = add(
                corners[first],
                scale_vec(sub(corners[second], corners[first]), t),
            );
            push_unique(&mut points, point, tolerance);
        }
    }
    Ok(points)
}

fn push_unique(points: &mut Vec<[f64; 3]>, point: [f64; 3], tolerance: f64) {
    let limit = tolerance * tolerance;
    let duplicate = points
        .iter()
        .any(|existing| dot(sub(*existing, point), sub(*existing, point)) <= limit);
    if !duplicate {
        points.push(point);
    }
}

fn order_polygon(points: Vec<[f64; 2]>, eps: f64) -> Result<Vec<[f64; 2]>, DataError> {
    if points.len() < 3 {
        return Err(DataError::new(
            "slice plane intersection has no renderable area",
        ));
    }
    let count = points.len() as f64;
    let center_u = points.iter().map(|point| point[0]).sum::<f64>() / count;
    let center_v = points.iter().map(|point| point[1]).sum::<f64>() / count;
    let mut ordered = points;
    ordered.sort_by(|left, right| {
        let angle_left = (left[1] - center_v).atan2(left[0] - center_u);
        let angle_right = (right[1] - center_v).atan2(right[0] - center_u);
        angle_left
            .partial_cmp(&angle_right)
            .unwrap_or(Ordering::Equal)
    });
    let area = polygon_area(&ordered);
    if area.abs() <= eps * eps {
        return Err(DataError::new(
            "slice plane intersection has no renderable area",
        ));
    }
    if area < 0.0 {
        ordered.reverse();
    }
    Ok(ordered)
}

fn polygon_area(points: &[[f64; 2]]) -> f64 {
    let mut doubled = 0.0;
    for index in 0..points.len() {
        let current = points[index];
        let next = points[(index + 1) % points.len()];
        doubled += current[0] * next[1] - next[0] * current[1];
    }
    doubled * 0.5
}

fn clip_convex(subject: &[[f64; 2]], clip: &[[f64; 2]], eps: f64) -> Vec<[f64; 2]> {
    let mut output = subject.to_vec();
    for edge in 0..clip.len() {
        if output.is_empty() {
            break;
        }
        let start = clip[edge];
        let end = clip[(edge + 1) % clip.len()];
        let edge_length = (end[0] - start[0]).hypot(end[1] - start[1]);
        if edge_length <= 0.0 {
            continue;
        }
        let distance = |point: [f64; 2]| {
            ((end[0] - start[0]) * (point[1] - start[1])
                - (end[1] - start[1]) * (point[0] - start[0]))
                / edge_length
        };
        let input = std::mem::take(&mut output);
        let mut previous = *input.last().expect("non-empty subject polygon");
        let mut previous_distance = distance(previous);
        let mut previous_inside = previous_distance >= -eps;
        for &current in &input {
            let current_distance = distance(current);
            let current_inside = current_distance >= -eps;
            if current_inside != previous_inside {
                let denominator = previous_distance - current_distance;
                let t = if denominator.abs() > 0.0 {
                    previous_distance / denominator
                } else {
                    0.0
                };
                output.push(add2(
                    previous,
                    scale2(sub2(current, previous), t.clamp(0.0, 1.0)),
                ));
            }
            if current_inside {
                output.push(current);
            }
            previous = current;
            previous_distance = current_distance;
            previous_inside = current_inside;
        }
    }
    output
}

fn clean_polygon(points: Vec<[f64; 2]>, eps: f64) -> Vec<[f64; 2]> {
    let mut cleaned: Vec<[f64; 2]> = Vec::new();
    for point in points {
        if cleaned
            .last()
            .is_none_or(|last| (point[0] - last[0]).hypot(point[1] - last[1]) > eps)
        {
            cleaned.push(point);
        }
    }
    if cleaned.len() > 1 {
        let first = cleaned[0];
        let last = *cleaned.last().expect("non-empty polygon");
        if (first[0] - last[0]).hypot(first[1] - last[1]) <= eps {
            cleaned.pop();
        }
    }
    if cleaned.len() < 3 || polygon_area(&cleaned).abs() <= eps * eps {
        cleaned.clear();
    }
    cleaned
}

fn trilinear(volume: &Volume, point: [f64; 3]) -> f64 {
    let mut low = [0_usize; 3];
    let mut high = [0_usize; 3];
    let mut fraction = [0.0; 3];
    for axis in 0..3 {
        let coordinate = ((point[axis] - volume.origin[axis]) / volume.spacing[axis])
            .clamp(0.0, (volume.dims[axis] - 1) as f64);
        low[axis] = (coordinate.floor() as usize).min(volume.dims[axis] - 1);
        high[axis] = (low[axis] + 1).min(volume.dims[axis] - 1);
        fraction[axis] = coordinate - low[axis] as f64;
    }
    let value =
        |x: usize, y: usize, z: usize| volume.values[x + volume.dims[0] * (y + volume.dims[1] * z)];
    let x00 = lerp(
        value(low[0], low[1], low[2]),
        value(high[0], low[1], low[2]),
        fraction[0],
    );
    let x10 = lerp(
        value(low[0], high[1], low[2]),
        value(high[0], high[1], low[2]),
        fraction[0],
    );
    let x01 = lerp(
        value(low[0], low[1], high[2]),
        value(high[0], low[1], high[2]),
        fraction[0],
    );
    let x11 = lerp(
        value(low[0], high[1], high[2]),
        value(high[0], high[1], high[2]),
        fraction[0],
    );
    lerp(
        lerp(x00, x10, fraction[1]),
        lerp(x01, x11, fraction[1]),
        fraction[2],
    )
}

fn lerp(start: f64, end: f64, fraction: f64) -> f64 {
    start + (end - start) * fraction
}

fn dot(left: [f64; 3], right: [f64; 3]) -> f64 {
    left[0] * right[0] + left[1] * right[1] + left[2] * right[2]
}

fn cross(left: [f64; 3], right: [f64; 3]) -> [f64; 3] {
    [
        left[1] * right[2] - left[2] * right[1],
        left[2] * right[0] - left[0] * right[2],
        left[0] * right[1] - left[1] * right[0],
    ]
}

fn sub(left: [f64; 3], right: [f64; 3]) -> [f64; 3] {
    [left[0] - right[0], left[1] - right[1], left[2] - right[2]]
}

fn add(left: [f64; 3], right: [f64; 3]) -> [f64; 3] {
    [left[0] + right[0], left[1] + right[1], left[2] + right[2]]
}

fn scale_vec(vector: [f64; 3], factor: f64) -> [f64; 3] {
    [vector[0] * factor, vector[1] * factor, vector[2] * factor]
}

fn normalize_vec(vector: [f64; 3]) -> [f64; 3] {
    let length = dot(vector, vector).sqrt();
    scale_vec(vector, 1.0 / length)
}

fn sub2(left: [f64; 2], right: [f64; 2]) -> [f64; 2] {
    [left[0] - right[0], left[1] - right[1]]
}

fn add2(left: [f64; 2], right: [f64; 2]) -> [f64; 2] {
    [left[0] + right[0], left[1] + right[1]]
}

fn scale2(vector: [f64; 2], factor: f64) -> [f64; 2] {
    [vector[0] * factor, vector[1] * factor]
}
