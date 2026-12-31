use crate::ext::DataError;
use crate::math::Vec3;
use crate::{Color, LineBatch, Mesh, PointBatch, Scene3D, Vertex3};

/// 世界空间半空间裁剪平面：保留满足 `dot(normal, p) + offset >= 0` 的一侧。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ClipPlane {
    normal: [f64; 3],
    offset: f64,
}

impl ClipPlane {
    /// 由单位化前的法线和平面上一点构造裁剪平面。
    pub fn new(normal: [f64; 3], point: [f64; 3]) -> Result<Self, DataError> {
        let unit = Vec3::from_array(normal)
            .normalized()
            .filter(|value| value.is_finite())
            .ok_or_else(|| DataError::new("clip plane normal must be finite and non-zero"))?;
        if !point.iter().all(|value| value.is_finite()) {
            return Err(DataError::new("clip plane point must be finite"));
        }
        let offset = -unit.dot(Vec3::from_array(point));
        if !offset.is_finite() {
            return Err(DataError::new("clip plane offset is not finite"));
        }
        Ok(Self {
            normal: unit.to_array(),
            offset,
        })
    }

    /// 由法线和平面常数构造裁剪平面：`dot(normal, p) + offset >= 0` 保留。
    pub fn from_offset(normal: [f64; 3], offset: f64) -> Result<Self, DataError> {
        let unit = Vec3::from_array(normal)
            .normalized()
            .filter(|value| value.is_finite())
            .ok_or_else(|| DataError::new("clip plane normal must be finite and non-zero"))?;
        if !offset.is_finite() {
            return Err(DataError::new("clip plane offset must be finite"));
        }
        Ok(Self {
            normal: unit.to_array(),
            offset,
        })
    }

    /// 单位法线。
    pub fn normal(&self) -> [f64; 3] {
        self.normal
    }

    /// 平面常数项。
    pub fn offset(&self) -> f64 {
        self.offset
    }

    /// 世界点到平面的有符号距离；正值位于保留侧。
    pub fn signed_distance(&self, point: [f64; 3]) -> f64 {
        Vec3::from_array(self.normal).dot(Vec3::from_array(point)) + self.offset
    }
}

fn lerp_channel(a: u8, b: u8, t: f64) -> u8 {
    (f64::from(a) + (f64::from(b) - f64::from(a)) * t)
        .round()
        .clamp(0.0, 255.0) as u8
}

fn lerp_color(a: Color, b: Color, t: f64) -> Color {
    [
        lerp_channel(a[0], b[0], t),
        lerp_channel(a[1], b[1], t),
        lerp_channel(a[2], b[2], t),
        lerp_channel(a[3], b[3], t),
    ]
}

fn lerp_position(a: [f64; 3], b: [f64; 3], t: f64) -> [f64; 3] {
    [
        a[0] + (b[0] - a[0]) * t,
        a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t,
    ]
}

fn clip_segment(plane: &ClipPlane, a: Vertex3, b: Vertex3) -> Option<(Vertex3, Vertex3)> {
    let da = plane.signed_distance(a.position);
    let db = plane.signed_distance(b.position);
    if da < 0.0 && db < 0.0 {
        return None;
    }
    if da >= 0.0 && db >= 0.0 {
        return Some((a, b));
    }
    let denominator = da - db;
    if denominator == 0.0 {
        return None;
    }
    let t = (da / denominator).clamp(0.0, 1.0);
    let crossing = Vertex3::new(
        lerp_position(a.position, b.position, t),
        lerp_color(a.color, b.color, t),
    );
    if da >= 0.0 {
        Some((a, crossing))
    } else {
        Some((crossing, b))
    }
}

fn clip_triangle(plane: &ClipPlane, triangle: [Vertex3; 3]) -> Vec<Vertex3> {
    let mut polygon = Vec::with_capacity(4);
    for index in 0..3 {
        let a = triangle[index];
        let b = triangle[(index + 1) % 3];
        let da = plane.signed_distance(a.position);
        let db = plane.signed_distance(b.position);
        if da >= 0.0 {
            polygon.push(a);
        }
        if (da >= 0.0) != (db >= 0.0) {
            let t = (da / (da - db)).clamp(0.0, 1.0);
            polygon.push(Vertex3::new(
                lerp_position(a.position, b.position, t),
                lerp_color(a.color, b.color, t),
            ));
        }
    }
    polygon
}

/// 用平面裁剪场景中的点、线和三角网格，返回新的 [`Scene3D`]。
///
/// 平面保留侧为 `signed_distance >= 0`；被切开的线段和三角形会按线性插值生成新顶点。
pub fn clip_scene(scene: &Scene3D, plane: &ClipPlane) -> Result<Scene3D, DataError> {
    scene
        .validate()
        .map_err(|error| DataError::new(error.to_string()))?;
    if !plane.normal.iter().all(|value| value.is_finite()) || !plane.offset.is_finite() {
        return Err(DataError::new("clip plane must be finite"));
    }
    let mut clipped = Scene3D::new(scene.width, scene.height, scene.camera)
        .map_err(|error| DataError::new(error.to_string()))?;
    clipped.background = scene.background;
    for batch in &scene.points {
        let vertices = batch
            .vertices
            .iter()
            .copied()
            .filter(|vertex| plane.signed_distance(vertex.position) >= 0.0)
            .collect();
        clipped.add_points(PointBatch::new(vertices, batch.radius));
    }
    for batch in &scene.lines {
        let mut vertices = Vec::new();
        let mut indices = Vec::new();
        for pair in batch.indices.as_chunks::<2>().0 {
            let a = batch.vertices[pair[0] as usize];
            let b = batch.vertices[pair[1] as usize];
            if let Some((a, b)) = clip_segment(plane, a, b) {
                let base = vertices.len() as u32;
                vertices.push(a);
                vertices.push(b);
                indices.push(base);
                indices.push(base + 1);
            }
        }
        let lines = LineBatch::new(vertices, indices, batch.width)
            .map_err(|error| DataError::new(error.to_string()))?;
        clipped.add_lines(lines);
    }
    for mesh in &scene.meshes {
        let mut vertices = Vec::new();
        let mut indices = Vec::new();
        for triangle in mesh.indices.as_chunks::<3>().0 {
            let corners = [
                mesh.vertices[triangle[0] as usize],
                mesh.vertices[triangle[1] as usize],
                mesh.vertices[triangle[2] as usize],
            ];
            let polygon = clip_triangle(plane, corners);
            if polygon.len() < 3 {
                continue;
            }
            let base = vertices.len() as u32;
            vertices.extend_from_slice(&polygon);
            for corner in 1..polygon.len() - 1 {
                indices.extend_from_slice(&[base, base + corner as u32, base + corner as u32 + 1]);
            }
        }
        let clipped_mesh =
            Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))?;
        clipped.add_mesh(clipped_mesh);
    }
    Ok(clipped)
}
