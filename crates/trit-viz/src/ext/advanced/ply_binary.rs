use std::fs;
use std::path::Path;

use crate::ext::DataError;
use crate::{Color, Mesh, Vertex3};

const DEFAULT_COLOR: Color = [200, 200, 200, 255];

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Scalar {
    I8,
    U8,
    I16,
    U16,
    I32,
    U32,
    F32,
    F64,
}

impl Scalar {
    fn parse(name: &str) -> Option<Self> {
        match name {
            "char" | "int8" => Some(Self::I8),
            "uchar" | "uint8" => Some(Self::U8),
            "short" | "int16" => Some(Self::I16),
            "ushort" | "uint16" => Some(Self::U16),
            "int" | "int32" => Some(Self::I32),
            "uint" | "uint32" => Some(Self::U32),
            "float" | "float32" => Some(Self::F32),
            "double" | "float64" => Some(Self::F64),
            _ => None,
        }
    }

    fn is_integer(self) -> bool {
        !matches!(self, Self::F32 | Self::F64)
    }

    fn is_float(self) -> bool {
        matches!(self, Self::F32 | Self::F64)
    }
}

struct Property {
    name: String,
    kind: Scalar,
    list: Option<(Scalar, Scalar)>,
}

struct Element {
    name: String,
    count: usize,
    properties: Vec<Property>,
}

/// 读取并解析小端二进制 PLY 文件；解析错误包含文件路径。
pub fn read_ply_binary(path: impl AsRef<Path>) -> Result<Mesh, DataError> {
    let path = path.as_ref();
    let bytes = fs::read(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_ply_binary(&bytes)
}

/// 解析小端二进制 PLY 网格。
///
/// 支持 `vertex`（标量属性，至少 `x/y/z`，可选 `red/green/blue`）和 `face`（列表属性，
/// 多边形按扇形三角化）。ASCII、大端、未知元素和非整数面索引会被拒绝。
pub fn parse_ply_binary(bytes: &[u8]) -> Result<Mesh, DataError> {
    let (elements, data_offset) = parse_header(bytes)?;
    let vertex_index = elements
        .iter()
        .position(|element| element.name == "vertex")
        .ok_or_else(|| DataError::new("PLY header has no vertex element"))?;
    let vertex_element = &elements[vertex_index];
    if vertex_element.count == 0 {
        return Err(DataError::new("PLY contains no vertices"));
    }
    let prop_index = |name: &str| {
        vertex_element
            .properties
            .iter()
            .position(|property| property.name == name && property.list.is_none())
    };
    let x_index = prop_index("x").ok_or_else(|| DataError::new("PLY vertex has no x property"))?;
    let y_index = prop_index("y").ok_or_else(|| DataError::new("PLY vertex has no y property"))?;
    let z_index = prop_index("z").ok_or_else(|| DataError::new("PLY vertex has no z property"))?;
    let red = prop_index("red");
    let green = prop_index("green");
    let blue = prop_index("blue");
    let color_indices = match (red, green, blue) {
        (Some(r), Some(g), Some(b)) => Some((r, g, b)),
        _ => None,
    };
    let float_color = color_indices.is_some_and(|(r, g, b)| {
        [r, g, b]
            .into_iter()
            .all(|index| vertex_element.properties[index].kind.is_float())
    });
    let mut cursor = data_offset;
    let mut vertices = Vec::with_capacity(vertex_element.count);
    let mut faces: Vec<Vec<u32>> = Vec::new();
    for element in &elements {
        if element.name == "vertex" {
            for _ in 0..element.count {
                let mut values = Vec::with_capacity(element.properties.len());
                for property in &element.properties {
                    if property.list.is_some() {
                        return Err(DataError::new("PLY vertex properties must be scalar"));
                    }
                    values.push(read_scalar(bytes, &mut cursor, property.kind)?);
                }
                let position = [values[x_index], values[y_index], values[z_index]];
                if position.iter().any(|value| !value.is_finite()) {
                    return Err(DataError::new("PLY vertex coordinate is not finite"));
                }
                let color = if let Some((r, g, b)) = color_indices {
                    let convert = |value: f64| -> u8 {
                        let scaled = if float_color && value.abs() <= 1.0 {
                            value * 255.0
                        } else {
                            value
                        };
                        scaled.round().clamp(0.0, 255.0) as u8
                    };
                    [
                        convert(values[r]),
                        convert(values[g]),
                        convert(values[b]),
                        255,
                    ]
                } else {
                    DEFAULT_COLOR
                };
                vertices.push(Vertex3::new(position, color));
            }
        } else if element.name == "face" {
            for _ in 0..element.count {
                let mut face: Option<Vec<u32>> = None;
                for property in &element.properties {
                    if let Some((count_kind, item_kind)) = property.list {
                        if !count_kind.is_integer() || !item_kind.is_integer() {
                            return Err(DataError::new("PLY face list must use integer types"));
                        }
                        let count = read_scalar(bytes, &mut cursor, count_kind)?;
                        if !count.is_finite() || count < 0.0 || count > 1_000_000.0 {
                            return Err(DataError::new("PLY face vertex count is invalid"));
                        }
                        let count = count as usize;
                        let mut indices = Vec::with_capacity(count);
                        for _ in 0..count {
                            let index = read_scalar(bytes, &mut cursor, item_kind)?;
                            if !index.is_finite() || index < 0.0 || index > u32::MAX as f64 {
                                return Err(DataError::new("PLY face index is invalid"));
                            }
                            indices.push(index as u32);
                        }
                        if face.is_none() {
                            face = Some(indices);
                        }
                    } else {
                        read_scalar(bytes, &mut cursor, property.kind)?;
                    }
                }
                let face = face.ok_or_else(|| DataError::new("PLY face has no list property"))?;
                if face.len() < 3 {
                    return Err(DataError::new("PLY face needs at least 3 vertices"));
                }
                faces.push(face);
            }
        } else {
            return Err(DataError::new(format!(
                "PLY element {:?} is not supported",
                element.name
            )));
        }
    }
    let mut indices = Vec::new();
    for (face_index, face) in faces.iter().enumerate() {
        for &index in face {
            if index as usize >= vertices.len() {
                return Err(DataError::new(format!(
                    "PLY face {face_index} index {index} out of range"
                )));
            }
        }
        for corner in 1..face.len() - 1 {
            indices.extend_from_slice(&[face[0], face[corner], face[corner + 1]]);
        }
    }
    Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
}

fn parse_header(bytes: &[u8]) -> Result<(Vec<Element>, usize), DataError> {
    let mut cursor = 0_usize;
    let first =
        read_line(bytes, &mut cursor)?.ok_or_else(|| DataError::new("PLY file is empty"))?;
    if first.trim() != "ply" {
        return Err(DataError::new("PLY must start with 'ply'"));
    }
    let mut format_seen = false;
    let mut elements: Vec<Element> = Vec::new();
    loop {
        let line = read_line(bytes, &mut cursor)?
            .ok_or_else(|| DataError::new("PLY header ended before end_header"))?;
        let line = line.trim();
        if line == "end_header" {
            break;
        }
        if line.is_empty() || line.starts_with("comment") || line.starts_with("obj_info") {
            continue;
        }
        let tokens: Vec<&str> = line.split_whitespace().collect();
        match tokens.as_slice() {
            ["format", format, _version] => {
                if *format != "binary_little_endian" {
                    return Err(DataError::new(format!(
                        "only binary_little_endian PLY is supported, got {format:?}"
                    )));
                }
                format_seen = true;
            }
            ["element", name, count] => {
                let count: usize = count
                    .parse()
                    .map_err(|_| DataError::new("PLY element count is invalid"))?;
                if !matches!(*name, "vertex" | "face") {
                    return Err(DataError::new(format!(
                        "PLY element {name:?} is not supported"
                    )));
                }
                if elements.iter().any(|element| element.name == *name) {
                    return Err(DataError::new(format!(
                        "PLY element {name:?} appears twice"
                    )));
                }
                elements.push(Element {
                    name: (*name).to_owned(),
                    count,
                    properties: Vec::new(),
                });
            }
            ["property", "list", count_kind, item_kind, name] => {
                let element = elements
                    .last_mut()
                    .ok_or_else(|| DataError::new("PLY property appears before any element"))?;
                let count_kind = Scalar::parse(count_kind)
                    .ok_or_else(|| DataError::new("PLY property type is unsupported"))?;
                let item_kind = Scalar::parse(item_kind)
                    .ok_or_else(|| DataError::new("PLY property type is unsupported"))?;
                element.properties.push(Property {
                    name: (*name).to_owned(),
                    kind: item_kind,
                    list: Some((count_kind, item_kind)),
                });
            }
            ["property", kind, name] => {
                let element = elements
                    .last_mut()
                    .ok_or_else(|| DataError::new("PLY property appears before any element"))?;
                let kind = Scalar::parse(kind)
                    .ok_or_else(|| DataError::new("PLY property type is unsupported"))?;
                element.properties.push(Property {
                    name: (*name).to_owned(),
                    kind,
                    list: None,
                });
            }
            _ => return Err(DataError::new("PLY header contains an unsupported line")),
        }
    }
    if !format_seen {
        return Err(DataError::new("PLY header has no format line"));
    }
    if !elements.iter().any(|element| element.name == "vertex") {
        return Err(DataError::new("PLY header has no vertex element"));
    }
    Ok((elements, cursor))
}

fn read_line<'a>(bytes: &'a [u8], cursor: &mut usize) -> Result<Option<&'a str>, DataError> {
    if *cursor >= bytes.len() {
        return Ok(None);
    }
    let start = *cursor;
    let Some(offset) = bytes[start..].iter().position(|&byte| byte == b'\n') else {
        return Err(DataError::new("PLY header line is not terminated"));
    };
    let end = start + offset;
    *cursor = end + 1;
    let mut line = &bytes[start..end];
    if line.last() == Some(&b'\r') {
        line = &line[..line.len() - 1];
    }
    std::str::from_utf8(line)
        .map(Some)
        .map_err(|_| DataError::new("PLY header is not UTF-8"))
}

fn read_scalar(bytes: &[u8], cursor: &mut usize, kind: Scalar) -> Result<f64, DataError> {
    let size = match kind {
        Scalar::I8 | Scalar::U8 => 1,
        Scalar::I16 | Scalar::U16 => 2,
        Scalar::I32 | Scalar::U32 | Scalar::F32 => 4,
        Scalar::F64 => 8,
    };
    let end = cursor
        .checked_add(size)
        .ok_or_else(|| DataError::new("PLY cursor overflow"))?;
    if end > bytes.len() {
        return Err(DataError::new("PLY ended before all data was read"));
    }
    let slice = &bytes[*cursor..end];
    *cursor = end;
    let value = match kind {
        Scalar::I8 => f64::from(slice[0] as i8),
        Scalar::U8 => f64::from(slice[0]),
        Scalar::I16 => f64::from(i16::from_le_bytes([slice[0], slice[1]])),
        Scalar::U16 => f64::from(u16::from_le_bytes([slice[0], slice[1]])),
        Scalar::I32 => f64::from(i32::from_le_bytes([slice[0], slice[1], slice[2], slice[3]])),
        Scalar::U32 => f64::from(u32::from_le_bytes([slice[0], slice[1], slice[2], slice[3]])),
        Scalar::F32 => f64::from(f32::from_le_bytes([slice[0], slice[1], slice[2], slice[3]])),
        Scalar::F64 => f64::from_le_bytes([
            slice[0], slice[1], slice[2], slice[3], slice[4], slice[5], slice[6], slice[7],
        ]),
    };
    Ok(value)
}
