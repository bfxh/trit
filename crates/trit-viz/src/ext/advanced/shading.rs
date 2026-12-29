use crate::ext::{ColorMap, DataError, Volume};
use crate::math::Vec3;
use crate::{Color, Mesh, Vertex3};

/// 简单的方向光 + 环境光模型，用于科学曲面和等值面的可读性着色。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Lighting {
    /// 指向光源的方向，不需预先单位化，但必须有限且非零。
    pub direction: [f64; 3],
    /// 环境光比例，通常位于 `[0, 1]`。
    pub ambient: f64,
    /// 漫反射比例，通常位于 `[0, 1]`。
    pub diffuse: f64,
    /// 是否按双面光照计算（背光面取法向点积的绝对值）。
    pub two_sided: bool,
}

impl Default for Lighting {
    fn default() -> Self {
        Self {
            direction: [0.4, 0.7, 0.6],
            ambient: 0.28,
            diffuse: 0.78,
            two_sided: true,
        }
    }
}

impl Lighting {
    /// 构造光照参数；方向必须有限且非零，强度必须有限且非负。
    pub fn new(direction: [f64; 3], ambient: f64, diffuse: f64) -> Result<Self, DataError> {
        let lighting = Self {
            direction,
            ambient,
            diffuse,
            two_sided: true,
        };
        lighting.normalized_direction()?;
        Ok(lighting)
    }

    /// 设置是否双面光照。
    pub fn with_two_sided(mut self, two_sided: bool) -> Self {
        self.two_sided = two_sided;
        self
    }

    fn normalized_direction(&self) -> Result<Vec3, DataError> {
        if !self.ambient.is_finite()
            || !self.diffuse.is_finite()
            || self.ambient < 0.0
            || self.diffuse < 0.0
        {
            return Err(DataError::new(
                "lighting ambient/diffuse must be finite and non-negative",
            ));
        }
        let direction = Vec3::from_array(self.direction);
        direction
            .normalized()
            .filter(|value| value.is_finite())
            .ok_or_else(|| DataError::new("lighting direction must be finite and non-zero"))
    }
}

fn validate_indices(mesh: &Mesh) -> Result<(), DataError> {
    if !mesh.indices.len().is_multiple_of(3) {
        return Err(DataError::new("mesh index count must be a multiple of 3"));
    }
    if !mesh
        .vertices
        .iter()
        .all(|vertex| vertex.position.iter().all(|value| value.is_finite()))
    {
        return Err(DataError::new("mesh vertex position must be finite"));
    }
    for &index in &mesh.indices {
        if index as usize >= mesh.vertices.len() {
            return Err(DataError::new(format!(
                "mesh index {index} is out of range"
            )));
        }
    }
    Ok(())
}

/// 计算逐顶点面积加权法线；零面积邻域的顶点回退到 `[0, 0, 1]`。
pub fn vertex_normals(mesh: &Mesh) -> Result<Vec<[f64; 3]>, DataError> {
    validate_indices(mesh)?;
    let mut normals = vec![[0.0_f64; 3]; mesh.vertices.len()];
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let a = mesh.vertices[triangle[0] as usize].position;
        let b = mesh.vertices[triangle[1] as usize].position;
        let c = mesh.vertices[triangle[2] as usize].position;
        let normal = (Vec3::from_array(b) - Vec3::from_array(a))
            .cross(Vec3::from_array(c) - Vec3::from_array(a))
            .to_array();
        for &index in triangle {
            let slot = &mut normals[index as usize];
            slot[0] += normal[0];
            slot[1] += normal[1];
            slot[2] += normal[2];
        }
    }
    Ok(normals
        .into_iter()
        .map(|raw| {
            Vec3::from_array(raw)
                .normalized()
                .map_or([0.0, 0.0, 1.0], Vec3::to_array)
        })
        .collect())
}

/// 计算逐三角形单位法线；退化三角形回退到 `[0, 0, 1]`。
pub fn face_normals(mesh: &Mesh) -> Result<Vec<[f64; 3]>, DataError> {
    validate_indices(mesh)?;
    let mut normals = Vec::with_capacity(mesh.indices.len() / 3);
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let a = mesh.vertices[triangle[0] as usize].position;
        let b = mesh.vertices[triangle[1] as usize].position;
        let c = mesh.vertices[triangle[2] as usize].position;
        let normal = (Vec3::from_array(b) - Vec3::from_array(a))
            .cross(Vec3::from_array(c) - Vec3::from_array(a))
            .normalized()
            .map_or([0.0, 0.0, 1.0], Vec3::to_array);
        normals.push(normal);
    }
    Ok(normals)
}

fn shade_factor(normal: [f64; 3], light: Vec3, lighting: &Lighting) -> f64 {
    let raw = Vec3::from_array(normal).dot(light);
    let facing = if lighting.two_sided {
        raw.abs()
    } else {
        raw.max(0.0)
    };
    (lighting.ambient + lighting.diffuse * facing).clamp(0.0, 4.0)
}

fn shade_color(color: Color, factor: f64) -> Color {
    let convert =
        |channel: u8| -> u8 { (f64::from(channel) * factor).round().clamp(0.0, 255.0) as u8 };
    [
        convert(color[0]),
        convert(color[1]),
        convert(color[2]),
        color[3],
    ]
}

/// 按光照模型给网格着色。
///
/// `smooth = true` 使用面积加权顶点法线并保留原索引；`smooth = false` 使用逐面法线
/// 并拆成逐三角形顶点（每个三角形 3 个顶点），颜色保留原 alpha。
pub fn shade_mesh(mesh: &Mesh, lighting: &Lighting, smooth: bool) -> Result<Mesh, DataError> {
    validate_indices(mesh)?;
    let light = lighting.normalized_direction()?;
    if smooth {
        let normals = vertex_normals(mesh)?;
        let vertices = mesh
            .vertices
            .iter()
            .zip(normals)
            .map(|(vertex, normal)| {
                let factor = shade_factor(normal, light, lighting);
                Vertex3::new(vertex.position, shade_color(vertex.color, factor))
            })
            .collect();
        Mesh::new(vertices, mesh.indices.clone()).map_err(|error| DataError::new(error.to_string()))
    } else {
        let normals = face_normals(mesh)?;
        let mut vertices = Vec::with_capacity(mesh.indices.len());
        let mut indices = Vec::with_capacity(mesh.indices.len());
        for (triangle, normal) in mesh.indices.as_chunks::<3>().0.iter().zip(normals) {
            let factor = shade_factor(normal, light, lighting);
            let base = vertices.len() as u32;
            for &index in triangle {
                let source = mesh.vertices[index as usize];
                vertices.push(Vertex3::new(
                    source.position,
                    shade_color(source.color, factor),
                ));
            }
            indices.extend_from_slice(&[base, base + 1, base + 2]);
        }
        Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
    }
}

/// 为 [`Volume`] 增加带光照的等值面快捷方法。
pub trait VolumeShading {
    /// 提取等值面并按光照模型着色；`smooth` 控制平滑或逐面法线。
    fn shaded_isosurface(
        &self,
        level: f64,
        map: &ColorMap,
        lighting: &Lighting,
        smooth: bool,
    ) -> Result<Mesh, DataError>;
}

impl VolumeShading for Volume {
    fn shaded_isosurface(
        &self,
        level: f64,
        map: &ColorMap,
        lighting: &Lighting,
        smooth: bool,
    ) -> Result<Mesh, DataError> {
        let mesh = self.isosurface(level, map)?;
        shade_mesh(&mesh, lighting, smooth)
    }
}
