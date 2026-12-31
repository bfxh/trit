use std::fmt::Write as _;
use std::path::Path;

use trit_fsguard::save;

use crate::Mesh;
use crate::ext::DataError;

/// 把网格编码为小端二进制 STL。
///
/// 只导出三角形；每个三角形写入几何法线，属性字节为 0。STL 不保存顶点颜色，
/// 读回时顶点使用默认灰色。
pub fn encode_stl_binary(mesh: &Mesh) -> Result<Vec<u8>, DataError> {
    validate(mesh)?;
    let triangles = mesh.indices.len() / 3;
    let count = u32::try_from(triangles)
        .map_err(|_| DataError::new("STL triangle count exceeds u32 range"))?;
    let capacity = triangles
        .checked_mul(50)
        .and_then(|size| size.checked_add(84))
        .ok_or_else(|| DataError::new("STL output is too large"))?;
    let mut out = Vec::new();
    out.try_reserve_exact(capacity)
        .map_err(|_| DataError::new("cannot allocate STL output"))?;
    let mut header = [0_u8; 80];
    let label = b"trit-viz binary STL";
    header[..label.len()].copy_from_slice(label);
    out.extend_from_slice(&header);
    out.extend_from_slice(&count.to_le_bytes());
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let corners = triangle_corners(mesh, triangle)?;
        let normal = triangle_normal(corners);
        push_vec3_f32(&mut out, normal)?;
        for corner in corners {
            push_vec3_f32(&mut out, corner)?;
        }
        out.extend_from_slice(&0_u16.to_le_bytes());
    }
    Ok(out)
}

/// 把网格写成小端二进制 STL 文件。
pub fn write_stl(path: impl AsRef<Path>, mesh: &Mesh) -> Result<(), DataError> {
    let path = path.as_ref();
    let bytes = encode_stl_binary(mesh)?;
    save::write(path, bytes, "输出文件").map_err(DataError::new)
}

/// 把网格编码为 ASCII STL 文本。
pub fn encode_stl_ascii(mesh: &Mesh) -> Result<String, DataError> {
    validate(mesh)?;
    let mut out = String::from("solid trit-viz\n");
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let corners = triangle_corners(mesh, triangle)?;
        let normal = triangle_normal(corners);
        writeln!(
            &mut out,
            "  facet normal {} {} {}",
            normal[0], normal[1], normal[2]
        )
        .expect("writing to a String cannot fail");
        out.push_str("    outer loop\n");
        for corner in corners {
            writeln!(
                &mut out,
                "      vertex {} {} {}",
                corner[0], corner[1], corner[2]
            )
            .expect("writing to a String cannot fail");
        }
        out.push_str("    endloop\n  endfacet\n");
    }
    out.push_str("endsolid trit-viz\n");
    Ok(out)
}

/// 把网格写成 ASCII STL 文件。
pub fn write_stl_ascii(path: impl AsRef<Path>, mesh: &Mesh) -> Result<(), DataError> {
    let path = path.as_ref();
    let text = encode_stl_ascii(mesh)?;
    save::write(path, text.into_bytes(), "输出文件").map_err(DataError::new)
}

/// 把网格编码为 Wavefront OBJ 文本。
///
/// 顶点坐标保留 `f64` 精度，`v` 行附带归一化 RGB 顶点色；不写 UV、法线或材质。
/// 颜色 alpha 通道不会写入 OBJ。
pub fn encode_obj(mesh: &Mesh) -> Result<String, DataError> {
    validate(mesh)?;
    let mut out = String::from("# trit-viz OBJ\n");
    for vertex in &mesh.vertices {
        writeln!(
            &mut out,
            "v {} {} {} {:.9} {:.9} {:.9}",
            vertex.position[0],
            vertex.position[1],
            vertex.position[2],
            f64::from(vertex.color[0]) / 255.0,
            f64::from(vertex.color[1]) / 255.0,
            f64::from(vertex.color[2]) / 255.0
        )
        .expect("writing to a String cannot fail");
    }
    for triangle in mesh.indices.as_chunks::<3>().0 {
        writeln!(
            &mut out,
            "f {} {} {}",
            triangle[0] as usize + 1,
            triangle[1] as usize + 1,
            triangle[2] as usize + 1
        )
        .expect("writing to a String cannot fail");
    }
    Ok(out)
}

/// 把网格写成 Wavefront OBJ 文件。
pub fn write_obj(path: impl AsRef<Path>, mesh: &Mesh) -> Result<(), DataError> {
    let path = path.as_ref();
    let text = encode_obj(mesh)?;
    save::write(path, text.into_bytes(), "输出文件").map_err(DataError::new)
}

/// 把小端二进制 PLY 网格编码为字节流。
///
/// 顶点包含 `x/y/z`（`float`）和 `red/green/blue`（`uchar`）属性，面写为三角形列表。
pub fn encode_ply_binary(mesh: &Mesh) -> Result<Vec<u8>, DataError> {
    validate(mesh)?;
    for &index in &mesh.indices {
        if index > i32::MAX as u32 {
            return Err(DataError::new(
                "PLY vertex index exceeds signed 32-bit range",
            ));
        }
    }
    let triangles = mesh.indices.len() / 3;
    let vertices_len = u32::try_from(mesh.vertices.len())
        .map_err(|_| DataError::new("PLY vertex count exceeds u32 range"))?;
    let faces_len =
        u32::try_from(triangles).map_err(|_| DataError::new("PLY face count exceeds u32 range"))?;
    let header = format!(
        "ply\nformat binary_little_endian 1.0\ncomment trit-viz\nelement vertex {vertices_len}\nproperty float x\nproperty float y\nproperty float z\nproperty uchar red\nproperty uchar green\nproperty uchar blue\nelement face {faces_len}\nproperty list uchar int vertex_indices\nend_header\n"
    );
    let data_size = mesh
        .vertices
        .len()
        .checked_mul(15)
        .and_then(|size| {
            triangles
                .checked_mul(13)
                .and_then(|faces| size.checked_add(faces))
        })
        .ok_or_else(|| DataError::new("PLY output is too large"))?;
    let mut out = Vec::new();
    out.try_reserve_exact(
        header
            .len()
            .checked_add(data_size)
            .ok_or_else(|| DataError::new("PLY output is too large"))?,
    )
    .map_err(|_| DataError::new("cannot allocate PLY output"))?;
    out.extend_from_slice(header.as_bytes());
    for vertex in &mesh.vertices {
        for &coordinate in &vertex.position {
            let narrow = narrow_f32(coordinate, "PLY")?;
            out.extend_from_slice(&narrow.to_le_bytes());
        }
        out.extend_from_slice(&vertex.color[..3]);
    }
    for triangle in mesh.indices.as_chunks::<3>().0 {
        out.push(3);
        for &index in triangle {
            out.extend_from_slice(&(index as i32).to_le_bytes());
        }
    }
    Ok(out)
}

/// 把网格写成小端二进制 PLY 文件。
pub fn write_ply_binary(path: impl AsRef<Path>, mesh: &Mesh) -> Result<(), DataError> {
    let path = path.as_ref();
    let bytes = encode_ply_binary(mesh)?;
    save::write(path, bytes, "输出文件").map_err(DataError::new)
}

fn validate(mesh: &Mesh) -> Result<(), DataError> {
    if mesh.indices.is_empty() {
        return Err(DataError::new("mesh contains no triangles"));
    }
    if !mesh.indices.len().is_multiple_of(3) {
        return Err(DataError::new("mesh index count must be a multiple of 3"));
    }
    for (index, vertex) in mesh.vertices.iter().enumerate() {
        if vertex.position.iter().any(|value| !value.is_finite()) {
            return Err(DataError::new(format!(
                "mesh vertex {index} contains a non-finite coordinate"
            )));
        }
    }
    for (corner, &index) in mesh.indices.iter().enumerate() {
        if index as usize >= mesh.vertices.len() {
            return Err(DataError::new(format!(
                "mesh index {index} at corner {corner} is out of range"
            )));
        }
    }
    Ok(())
}

fn triangle_corners(mesh: &Mesh, triangle: &[u32; 3]) -> Result<[[f64; 3]; 3], DataError> {
    let mut corners = [[0.0_f64; 3]; 3];
    for (slot, &index) in triangle.iter().enumerate() {
        let Some(vertex) = mesh.vertices.get(index as usize) else {
            return Err(DataError::new(format!(
                "mesh index {index} is out of range"
            )));
        };
        corners[slot] = vertex.position;
    }
    Ok(corners)
}

fn triangle_normal(corners: [[f64; 3]; 3]) -> [f64; 3] {
    let a = corners[0];
    let u = [
        corners[1][0] - a[0],
        corners[1][1] - a[1],
        corners[1][2] - a[2],
    ];
    let v = [
        corners[2][0] - a[0],
        corners[2][1] - a[1],
        corners[2][2] - a[2],
    ];
    let cross = [
        u[1] * v[2] - u[2] * v[1],
        u[2] * v[0] - u[0] * v[2],
        u[0] * v[1] - u[1] * v[0],
    ];
    let length = (cross[0] * cross[0] + cross[1] * cross[1] + cross[2] * cross[2]).sqrt();
    if length == 0.0 || !length.is_finite() {
        [0.0, 0.0, 0.0]
    } else {
        [cross[0] / length, cross[1] / length, cross[2] / length]
    }
}

fn push_vec3_f32(out: &mut Vec<u8>, values: [f64; 3]) -> Result<(), DataError> {
    for value in values {
        let narrow = narrow_f32(value, "STL")?;
        out.extend_from_slice(&narrow.to_le_bytes());
    }
    Ok(())
}

fn narrow_f32(value: f64, format: &str) -> Result<f32, DataError> {
    let narrow = value as f32;
    if narrow.is_finite() {
        Ok(narrow)
    } else {
        Err(DataError::new(format!(
            "{format} coordinate is outside f32 range"
        )))
    }
}
