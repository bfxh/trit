//! 三角网格与包围球。
use super::SceneError;

/// 网格顶点：位置与法线都在模型空间。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Vertex {
    /// 模型空间位置。
    pub position: [f32; 3],
    /// 模型空间法线；着色器会变换并归一化。
    pub normal: [f32; 3],
}

/// 已校验的三角网格，缓存用于视锥剔除的包围球。
#[derive(Clone, Debug, PartialEq)]
pub struct Mesh {
    vertices: Vec<Vertex>,
    indices: Vec<u32>,
    center: [f32; 3],
    radius: f32,
}

impl Mesh {
    /// 校验顶点与三角形索引，并计算包围球。
    ///
    /// 要求至少一个顶点、索引数非零且是 3 的倍数、数值有限、每个索引都在顶点表内。
    pub fn new(vertices: Vec<Vertex>, indices: Vec<u32>) -> Result<Self, SceneError> {
        if vertices.is_empty() {
            return Err(SceneError::EmptyMesh);
        }
        if indices.is_empty() || !indices.len().is_multiple_of(3) {
            return Err(SceneError::BadIndexCount);
        }
        for vertex in &vertices {
            if !vertex.position.iter().all(|v| v.is_finite())
                || !vertex.normal.iter().all(|v| v.is_finite())
            {
                return Err(SceneError::NonFinite("vertex"));
            }
        }
        for (i, &index) in indices.iter().enumerate() {
            if index as usize >= vertices.len() {
                return Err(SceneError::IndexOutOfBounds(i));
            }
        }
        let mut min = [f32::INFINITY; 3];
        let mut max = [f32::NEG_INFINITY; 3];
        for vertex in &vertices {
            for axis in 0..3 {
                min[axis] = min[axis].min(vertex.position[axis]);
                max[axis] = max[axis].max(vertex.position[axis]);
            }
        }
        let center = [
            (min[0] + max[0]) * 0.5,
            (min[1] + max[1]) * 0.5,
            (min[2] + max[2]) * 0.5,
        ];
        let mut radius_sq: f32 = 0.0;
        for vertex in &vertices {
            let d = [
                vertex.position[0] - center[0],
                vertex.position[1] - center[1],
                vertex.position[2] - center[2],
            ];
            radius_sq = radius_sq.max(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
        }
        Ok(Self {
            vertices,
            indices,
            center,
            radius: radius_sq.sqrt(),
        })
    }

    /// 顶点表。
    pub fn vertices(&self) -> &[Vertex] {
        &self.vertices
    }

    /// 三角形索引表。
    pub fn indices(&self) -> &[u32] {
        &self.indices
    }

    /// 包围球中心。
    pub fn center(&self) -> [f32; 3] {
        self.center
    }

    /// 包围球半径。
    pub fn radius(&self) -> f32 {
        self.radius
    }

    /// 三角形数。
    pub fn triangle_count(&self) -> usize {
        self.indices.len() / 3
    }
}
