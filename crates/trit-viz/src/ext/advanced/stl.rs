use std::collections::HashMap;
use std::fs;
use std::path::Path;

use crate::ext::DataError;
use crate::{Color, Mesh, Vertex3};

const DEFAULT_COLOR: Color = [200, 200, 200, 255];

/// 读取并解析 STL 文件（自动识别 ASCII 与二进制）。
pub fn read_stl(path: impl AsRef<Path>) -> Result<Mesh, DataError> {
    let path = path.as_ref();
    let bytes = fs::read(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_stl(&bytes)
}

/// 解析 STL 字节流；ASCII 和二进制 STL 都按三角形网格读取。
pub fn parse_stl(bytes: &[u8]) -> Result<Mesh, DataError> {
    if bytes.len() >= 84 {
        let count = u32::from_le_bytes([bytes[80], bytes[81], bytes[82], bytes[83]]) as usize;
        if count.checked_mul(50).and_then(|size| size.checked_add(84)) == Some(bytes.len()) {
            return parse_binary_stl(bytes, count);
        }
    }
    parse_ascii_stl(bytes)
}

fn parse_binary_stl(bytes: &[u8], count: usize) -> Result<Mesh, DataError> {
    let mut builder = MeshBuilder::default();
    let mut cursor = 84_usize;
    for index in 0..count {
        cursor += 12; // 面法线，渲染时由几何重新计算。
        let mut corners = [[0.0_f64; 3]; 3];
        for corner in &mut corners {
            for slot in corner.iter_mut() {
                let offset = cursor;
                let raw = [
                    bytes[offset],
                    bytes[offset + 1],
                    bytes[offset + 2],
                    bytes[offset + 3],
                ];
                *slot = f64::from(f32::from_le_bytes(raw));
                cursor += 4;
            }
            if corner.iter().any(|value| !value.is_finite()) {
                return Err(DataError::new(format!(
                    "STL triangle {index} contains a non-finite coordinate"
                )));
            }
        }
        cursor += 2; // 属性字节数。
        builder.push_triangle(corners);
    }
    builder.finish()
}

fn parse_ascii_stl(bytes: &[u8]) -> Result<Mesh, DataError> {
    let text = std::str::from_utf8(bytes)
        .map_err(|_| DataError::new("STL is neither binary nor valid ASCII/UTF-8"))?;
    let mut builder = MeshBuilder::default();
    let mut pending: Vec<[f64; 3]> = Vec::with_capacity(3);
    for (line_number, raw) in text.lines().enumerate() {
        let line = raw.trim();
        if line.is_empty() {
            continue;
        }
        let mut tokens = line.split_whitespace();
        let Some(tag) = tokens.next() else {
            continue;
        };
        if tag != "vertex" {
            continue;
        }
        let numbers: Vec<&str> = tokens.collect();
        if numbers.len() != 3 {
            return Err(DataError::new(format!(
                "STL line {}: vertex needs exactly 3 coordinates",
                line_number + 1
            )));
        }
        let mut position = [0.0_f64; 3];
        for (axis, token) in numbers.iter().enumerate() {
            position[axis] = token.parse::<f64>().map_err(|_| {
                DataError::new(format!("STL line {}: invalid coordinate", line_number + 1))
            })?;
            if !position[axis].is_finite() {
                return Err(DataError::new(format!(
                    "STL line {}: coordinate is not finite",
                    line_number + 1
                )));
            }
        }
        pending.push(position);
        if pending.len() == 3 {
            builder.push_triangle([pending[0], pending[1], pending[2]]);
            pending.clear();
        }
    }
    if !pending.is_empty() {
        return Err(DataError::new("STL ASCII facet has an incomplete triangle"));
    }
    builder.finish()
}

#[derive(Default)]
struct MeshBuilder {
    vertices: Vec<Vertex3>,
    indices: Vec<u32>,
    seen: HashMap<[u64; 3], u32>,
}

impl MeshBuilder {
    fn push_triangle(&mut self, corners: [[f64; 3]; 3]) {
        for corner in corners {
            let key = [
                corner[0].to_bits(),
                corner[1].to_bits(),
                corner[2].to_bits(),
            ];
            let index = if let Some(&existing) = self.seen.get(&key) {
                existing
            } else {
                let index = self.vertices.len() as u32;
                self.vertices.push(Vertex3::new(corner, DEFAULT_COLOR));
                self.seen.insert(key, index);
                index
            };
            self.indices.push(index);
        }
    }

    fn finish(self) -> Result<Mesh, DataError> {
        if self.indices.is_empty() {
            return Err(DataError::new("STL contains no triangles"));
        }
        Mesh::new(self.vertices, self.indices).map_err(|error| DataError::new(error.to_string()))
    }
}
