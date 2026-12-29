use std::fs;
use std::path::Path;

use crate::ext::DataError;
use crate::{Color, Mesh, Vertex3};

const DEFAULT_COLOR: Color = [200, 200, 200, 255];

/// 读取并解析 ASCII OBJ 文件；解析错误包含文件路径。
pub fn read_obj(path: impl AsRef<Path>) -> Result<Mesh, DataError> {
    let path = path.as_ref();
    let text = fs::read_to_string(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_obj(&text)
}

/// 解析 OBJ 文本：支持 `v`、`f`（三角形/多边形扇形三角化、负索引）和可选顶点色。
///
/// 颜色支持 `v x y z r g b` 或带齐次项的 `v x y z w r g b`；三通道都不超过 1 时按
/// `[0, 1]` 浮点颜色解释，否则按 `0..255` 解释。缺省顶点色为灰色。
pub fn parse_obj(source: &str) -> Result<Mesh, DataError> {
    let mut vertices = Vec::new();
    let mut indices = Vec::new();
    for (line_number, raw) in source.lines().enumerate() {
        let line = raw.split('#').next().unwrap_or("").trim();
        if line.is_empty() {
            continue;
        }
        let mut tokens = line.split_whitespace();
        let Some(tag) = tokens.next() else {
            continue;
        };
        match tag {
            "v" => {
                let numbers = parse_numbers(tokens, "OBJ vertex", line_number + 1)?;
                if numbers.len() < 3 {
                    return Err(DataError::new(format!(
                        "OBJ line {}: vertex needs at least 3 coordinates",
                        line_number + 1
                    )));
                }
                let color = if numbers.len() >= 6 {
                    obj_color(&numbers[numbers.len() - 3..])
                } else {
                    DEFAULT_COLOR
                };
                vertices.push(Vertex3::new([numbers[0], numbers[1], numbers[2]], color));
            }
            "f" => {
                let mut face = Vec::new();
                for token in tokens {
                    let raw_index = token.split('/').next().unwrap_or("");
                    let index: i64 = raw_index.parse().map_err(|_| {
                        DataError::new(format!(
                            "OBJ line {}: invalid face index {raw_index:?}",
                            line_number + 1
                        ))
                    })?;
                    if index == 0 {
                        return Err(DataError::new(format!(
                            "OBJ line {}: face index cannot be 0",
                            line_number + 1
                        )));
                    }
                    let resolved = if index > 0 {
                        index - 1
                    } else {
                        vertices.len() as i64 + index
                    };
                    if resolved < 0 || resolved as usize >= vertices.len() {
                        return Err(DataError::new(format!(
                            "OBJ line {}: face index {index} out of range",
                            line_number + 1
                        )));
                    }
                    face.push(resolved as u32);
                }
                if face.len() < 3 {
                    return Err(DataError::new(format!(
                        "OBJ line {}: face needs at least 3 vertices",
                        line_number + 1
                    )));
                }
                for corner in 1..face.len() - 1 {
                    indices.extend_from_slice(&[face[0], face[corner], face[corner + 1]]);
                }
            }
            _ => {}
        }
    }
    if vertices.is_empty() {
        return Err(DataError::new("OBJ contains no vertices"));
    }
    Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
}

/// 读取并解析 ASCII PLY 文件；解析错误包含文件路径。
pub fn read_ply(path: impl AsRef<Path>) -> Result<Mesh, DataError> {
    let path = path.as_ref();
    let text = fs::read_to_string(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_ply(&text)
}

/// 解析 ASCII PLY 文本：支持 `x/y/z` 顶点、可选 `red/green/blue` 颜色和多边形面。
///
/// 二进制 PLY、其他元素以及其他顶点属性会被拒绝或忽略；面按扇形三角化。
pub fn parse_ply(source: &str) -> Result<Mesh, DataError> {
    let mut lines = source.lines();
    let first = lines
        .next()
        .ok_or_else(|| DataError::new("PLY file is empty"))?
        .trim();
    if first != "ply" {
        return Err(DataError::new("PLY must start with 'ply'"));
    }
    let mut ascii = false;
    let mut vertex_count = None;
    let mut face_count = 0_usize;
    let mut vertex_props: Vec<(String, String)> = Vec::new();
    let mut face_has_list = false;
    let mut section = "";
    for raw in lines.by_ref() {
        let line = raw.trim();
        if line == "end_header" {
            break;
        }
        if line.is_empty() || line.starts_with("comment") || line.starts_with("obj_info") {
            continue;
        }
        let tokens: Vec<&str> = line.split_whitespace().collect();
        match tokens.as_slice() {
            ["format", format, _version] => ascii = *format == "ascii",
            ["element", name, count] => {
                let count: usize = count
                    .parse()
                    .map_err(|_| DataError::new("PLY element count is invalid"))?;
                section = name;
                match *name {
                    "vertex" => vertex_count = Some(count),
                    "face" => face_count = count,
                    _ => {
                        return Err(DataError::new(format!(
                            "PLY element {name:?} is not supported"
                        )));
                    }
                }
            }
            ["property", kind, rest @ ..] if section == "vertex" => {
                if *kind == "list" || rest.len() != 1 {
                    return Err(DataError::new("PLY vertex properties must be scalar"));
                }
                let name = rest[0].to_owned();
                vertex_props.push(((*kind).to_owned(), name));
            }
            ["property", "list", ..] if section == "face" => {
                face_has_list = true;
            }
            _ => {}
        }
    }
    if !ascii {
        return Err(DataError::new("only ASCII PLY is supported"));
    }
    let vertex_count =
        vertex_count.ok_or_else(|| DataError::new("PLY header has no vertex element"))?;
    if !face_has_list && face_count > 0 {
        return Err(DataError::new("PLY face element has no list property"));
    }
    let find = |name: &str| vertex_props.iter().position(|(_, prop)| prop == name);
    let x_index = find("x").ok_or_else(|| DataError::new("PLY vertex has no x property"))?;
    let y_index = find("y").ok_or_else(|| DataError::new("PLY vertex has no y property"))?;
    let z_index = find("z").ok_or_else(|| DataError::new("PLY vertex has no z property"))?;
    let color_indices = match (find("red"), find("green"), find("blue")) {
        (Some(r), Some(g), Some(b)) => Some((r, g, b)),
        _ => None,
    };
    let mut data = lines.filter(|line| {
        let trimmed = line.trim();
        !trimmed.is_empty() && !trimmed.starts_with("comment")
    });
    let mut vertices = Vec::with_capacity(vertex_count);
    for index in 0..vertex_count {
        let line = data
            .next()
            .ok_or_else(|| DataError::new("PLY ended before all vertices were read"))?;
        let values: Vec<f64> = line
            .split_whitespace()
            .map(|token| token.parse::<f64>())
            .collect::<Result<_, _>>()
            .map_err(|_| DataError::new(format!("PLY vertex {index} has a non-numeric value")))?;
        if values.len() < vertex_props.len() {
            return Err(DataError::new(format!(
                "PLY vertex {index} has too few properties"
            )));
        }
        let position = [values[x_index], values[y_index], values[z_index]];
        if position.iter().any(|value| !value.is_finite()) {
            return Err(DataError::new("PLY vertex coordinate is not finite"));
        }
        let color = if let Some((r, g, b)) = color_indices {
            let float_color = ["red", "green", "blue"].iter().all(|name| {
                vertex_props
                    .iter()
                    .find(|(_, prop)| prop == name)
                    .is_some_and(|(kind, _)| kind.contains("float") || kind.contains("double"))
            });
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
    let mut indices = Vec::new();
    for face in 0..face_count {
        let line = data
            .next()
            .ok_or_else(|| DataError::new("PLY ended before all faces were read"))?;
        let tokens: Vec<&str> = line.split_whitespace().collect();
        let count: usize = tokens
            .first()
            .and_then(|token| token.parse().ok())
            .ok_or_else(|| DataError::new(format!("PLY face {face} has invalid vertex count")))?;
        if count < 3 || tokens.len() < count + 1 {
            return Err(DataError::new(format!(
                "PLY face {face} must have at least 3 vertex indices"
            )));
        }
        let mut face_indices = Vec::with_capacity(count);
        for token in &tokens[1..=count] {
            let index: u32 = token
                .parse()
                .map_err(|_| DataError::new(format!("PLY face {face} has invalid index")))?;
            if index as usize >= vertices.len() {
                return Err(DataError::new(format!(
                    "PLY face {face} index {index} out of range"
                )));
            }
            face_indices.push(index);
        }
        for corner in 1..count - 1 {
            indices.extend_from_slice(&[
                face_indices[0],
                face_indices[corner],
                face_indices[corner + 1],
            ]);
        }
    }
    if vertices.is_empty() {
        return Err(DataError::new("PLY contains no vertices"));
    }
    Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
}

fn parse_numbers<'a>(
    tokens: impl Iterator<Item = &'a str>,
    what: &str,
    line: usize,
) -> Result<Vec<f64>, DataError> {
    let mut numbers = Vec::new();
    for token in tokens {
        let value: f64 = token
            .parse()
            .map_err(|_| DataError::new(format!("{what} at line {line} is not numeric")))?;
        if !value.is_finite() {
            return Err(DataError::new(format!(
                "{what} at line {line} is not finite"
            )));
        }
        numbers.push(value);
    }
    Ok(numbers)
}

fn obj_color(channels: &[f64]) -> Color {
    let float_color = channels.iter().all(|channel| channel.abs() <= 1.0);
    let convert = |value: f64| -> u8 {
        let scaled = if float_color { value * 255.0 } else { value };
        scaled.round().clamp(0.0, 255.0) as u8
    };
    [
        convert(channels[0]),
        convert(channels[1]),
        convert(channels[2]),
        255,
    ]
}
