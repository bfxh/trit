use std::fs;
use std::path::Path;

use crate::ext::advanced::npy::{NpyArray, read_npy};
use crate::ext::{DataError, Volume};

impl Volume {
    /// 从三维 [`NpyArray`] 构造体数据；原点为 `[0, 0, 0]`，三轴间距为 `1`。
    pub fn from_npy(array: &NpyArray) -> Result<Self, DataError> {
        let shape = array.shape();
        if shape.len() != 3 {
            return Err(DataError::new(format!(
                "volume needs a three-dimensional NPY array, got shape {shape:?}"
            )));
        }
        Self::new(
            [shape[0], shape[1], shape[2]],
            array.data().to_vec(),
            [0.0; 3],
            [1.0; 3],
        )
    }

    /// 读取 `.npy` 文件并构造三维体数据。
    pub fn from_npy_file(path: impl AsRef<Path>) -> Result<Self, DataError> {
        let array = read_npy(path)?;
        Self::from_npy(&array)
    }
}

/// 读取并解析 NRRD 体数据文件。
pub fn read_nrrd(path: impl AsRef<Path>) -> Result<Volume, DataError> {
    let path = path.as_ref();
    let bytes = fs::read(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_nrrd(&bytes)
}

/// 解析 NRRD 字节流；支持三维 `raw` 与 `ascii` 编码及常见标量类型。
pub fn parse_nrrd(bytes: &[u8]) -> Result<Volume, DataError> {
    let (fields, payload) = split_header(bytes)?;
    let dimension = parse_usize(required(&fields, "dimension")?, "dimension")?;
    if dimension != 3 {
        return Err(DataError::new(format!(
            "NRRD volume needs dimension 3, got {dimension}"
        )));
    }
    let dims = parse_sizes(required(&fields, "sizes")?)?;
    let scalar_type = parse_type(required(&fields, "type")?)?;
    let encoding = required(&fields, "encoding")?.to_ascii_lowercase();
    let origin = match fields.get("origin") {
        Some(text) => parse_values::<3>(text, "origin")?,
        None => [0.0; 3],
    };
    let spacing = match fields.get("spacings").or_else(|| fields.get("spacing")) {
        Some(text) => parse_spacing(text)?,
        None => match fields.get("space directions") {
            Some(text) => parse_space_directions(text)?,
            None => [1.0; 3],
        },
    };
    let count = dims
        .iter()
        .try_fold(1_usize, |total, &dimension| total.checked_mul(dimension))
        .ok_or_else(|| DataError::new("NRRD voxel count overflows usize"))?;
    let values = match encoding.as_str() {
        "raw" => {
            let big = match fields.get("endian").map(String::as_str) {
                Some("big") => true,
                Some("little") | None => false,
                Some(other) => {
                    return Err(DataError::new(format!("unsupported NRRD endian {other:?}")));
                }
            };
            decode_raw(payload, scalar_type, big, count)?
        }
        "ascii" | "txt" | "text" => decode_ascii(payload, count)?,
        other => {
            return Err(DataError::new(format!(
                "unsupported NRRD encoding {other:?}; supported: raw, ascii"
            )));
        }
    };
    Volume::new(dims, values, origin, spacing)
}

fn split_header(
    bytes: &[u8],
) -> Result<(std::collections::HashMap<String, String>, &[u8]), DataError> {
    if !bytes.starts_with(b"NRRD") {
        return Err(DataError::new("NRRD file has bad magic bytes"));
    }
    let mut fields = std::collections::HashMap::new();
    let mut lines = bytes.split_inclusive(|byte| *byte == b'\n');
    let magic = lines
        .next()
        .ok_or_else(|| DataError::new("NRRD header is truncated"))?;
    if magic.trim_ascii() != b"NRRD" {
        return Err(DataError::new("NRRD file has bad magic line"));
    }
    let mut offset = magic.len();
    let mut found_blank = false;
    for line in lines {
        offset += line.len();
        let text = std::str::from_utf8(line)
            .map_err(|_| DataError::new("NRRD header is not valid UTF-8"))?
            .trim_end_matches(['\r', '\n']);
        if text.is_empty() {
            found_blank = true;
            break;
        }
        if text.starts_with('#') {
            continue;
        }
        let Some((key, value)) = text.split_once(':') else {
            return Err(DataError::new(format!("invalid NRRD header line {text:?}")));
        };
        let key = key.trim().to_ascii_lowercase();
        let value = value.trim();
        if key.is_empty() || value.is_empty() {
            return Err(DataError::new(format!("invalid NRRD header line {text:?}")));
        }
        fields.insert(key, value.to_owned());
    }
    if !found_blank {
        return Err(DataError::new(
            "NRRD header is missing terminating blank line",
        ));
    }
    Ok((fields, &bytes[offset..]))
}

fn required<'a>(
    fields: &'a std::collections::HashMap<String, String>,
    key: &str,
) -> Result<&'a str, DataError> {
    fields
        .get(key)
        .map(String::as_str)
        .ok_or_else(|| DataError::new(format!("NRRD header is missing {key:?}")))
}

fn parse_sizes(text: &str) -> Result<[usize; 3], DataError> {
    let tokens: Vec<&str> = text.split_whitespace().collect();
    if tokens.len() != 3 {
        return Err(DataError::new(format!(
            "NRRD sizes needs 3 values, got {}",
            tokens.len()
        )));
    }
    let mut dims = [0_usize; 3];
    for (index, token) in tokens.iter().enumerate() {
        let value = parse_usize(token, "sizes")?;
        if value < 2 {
            return Err(DataError::new(format!(
                "NRRD size must be at least 2, got {value}"
            )));
        }
        dims[index] = value;
    }
    Ok(dims)
}

fn parse_usize(text: &str, name: &str) -> Result<usize, DataError> {
    let value: usize = text
        .trim()
        .parse()
        .map_err(|_| DataError::new(format!("invalid NRRD {name} {text:?}")))?;
    if value == 0 {
        return Err(DataError::new(format!("NRRD {name} must be positive")));
    }
    Ok(value)
}

fn parse_values<const N: usize>(text: &str, name: &str) -> Result<[f64; N], DataError> {
    let tokens: Vec<&str> = text
        .split(|character: char| character.is_whitespace() || character == ',')
        .filter(|token| !token.is_empty())
        .collect();
    if tokens.len() != N {
        return Err(DataError::new(format!(
            "NRRD {name} needs {N} values, got {}",
            tokens.len()
        )));
    }
    let mut values = [0.0; N];
    for (slot, token) in values.iter_mut().zip(tokens) {
        let value: f64 = token
            .parse()
            .map_err(|_| DataError::new(format!("invalid NRRD {name} value {token:?}")))?;
        if !value.is_finite() {
            return Err(DataError::new(format!("NRRD {name} values must be finite")));
        }
        *slot = value;
    }
    Ok(values)
}

fn parse_spacing(text: &str) -> Result<[f64; 3], DataError> {
    let spacing = parse_values::<3>(text, "spacings")?;
    if spacing.iter().any(|value| *value <= 0.0) {
        return Err(DataError::new("NRRD spacings must be positive"));
    }
    Ok(spacing)
}

fn parse_space_directions(text: &str) -> Result<[f64; 3], DataError> {
    let mut vectors = Vec::new();
    let mut rest = text.trim();
    while !rest.is_empty() {
        let Some(inner) = rest.strip_prefix('(') else {
            return Err(DataError::new("invalid NRRD space directions"));
        };
        let Some(close) = inner.find(')') else {
            return Err(DataError::new("invalid NRRD space directions"));
        };
        vectors.push(parse_values::<3>(&inner[..close], "space directions")?);
        rest = inner[close + 1..].trim_start();
    }
    if vectors.len() != 3 {
        return Err(DataError::new("NRRD space directions needs 3 vectors"));
    }
    let mut spacing = [0.0; 3];
    for (row, vector) in vectors.iter().enumerate() {
        for (col, value) in vector.iter().enumerate() {
            if row != col && value.abs() > 1e-12 {
                return Err(DataError::new(
                    "NRRD space directions must be axis-aligned for Volume",
                ));
            }
        }
        if vector[row] <= 0.0 {
            return Err(DataError::new(
                "NRRD space directions diagonal must be positive",
            ));
        }
        spacing[row] = vector[row];
    }
    Ok(spacing)
}

#[derive(Debug, Clone, Copy)]
enum ScalarType {
    U8,
    I8,
    U16,
    I16,
    U32,
    I32,
    F32,
    F64,
}

impl ScalarType {
    fn width(self) -> usize {
        match self {
            Self::U8 | Self::I8 => 1,
            Self::U16 | Self::I16 => 2,
            Self::U32 | Self::I32 | Self::F32 => 4,
            Self::F64 => 8,
        }
    }
}

fn parse_type(text: &str) -> Result<ScalarType, DataError> {
    match text.trim().to_ascii_lowercase().as_str() {
        "unsigned char" | "uchar" | "uint8" | "uint8_t" => Ok(ScalarType::U8),
        "signed char" | "int8" | "int8_t" => Ok(ScalarType::I8),
        "unsigned short" | "ushort" | "uint16" | "uint16_t" => Ok(ScalarType::U16),
        "short" | "short int" | "int16" | "int16_t" => Ok(ScalarType::I16),
        "unsigned int" | "uint" | "uint32" | "uint32_t" => Ok(ScalarType::U32),
        "int" | "signed int" | "int32" | "int32_t" => Ok(ScalarType::I32),
        "float" => Ok(ScalarType::F32),
        "double" => Ok(ScalarType::F64),
        other => Err(DataError::new(format!("unsupported NRRD type {other:?}"))),
    }
}

fn decode_raw(
    payload: &[u8],
    scalar_type: ScalarType,
    big: bool,
    count: usize,
) -> Result<Vec<f64>, DataError> {
    let width = scalar_type.width();
    let expected = count
        .checked_mul(width)
        .ok_or_else(|| DataError::new("NRRD payload size overflows usize"))?;
    if payload.len() != expected {
        return Err(DataError::new(format!(
            "NRRD payload has {} bytes, expected {expected}",
            payload.len()
        )));
    }
    let mut values = Vec::new();
    values
        .try_reserve_exact(count)
        .map_err(|_| DataError::new("cannot allocate NRRD data"))?;
    for chunk in payload.chunks_exact(width) {
        let value = match scalar_type {
            ScalarType::U8 => f64::from(chunk[0]),
            ScalarType::I8 => f64::from(chunk[0] as i8),
            ScalarType::U16 => f64::from(u16_of(chunk, big)),
            ScalarType::I16 => f64::from(u16_of(chunk, big) as i16),
            ScalarType::U32 => f64::from(u32_of(chunk, big)),
            ScalarType::I32 => f64::from(u32_of(chunk, big) as i32),
            ScalarType::F32 => f64::from(f32::from_bits(u32_of(chunk, big))),
            ScalarType::F64 => f64::from_bits(u64_of(chunk, big)),
        };
        if !value.is_finite() {
            return Err(DataError::new("NRRD values must be finite"));
        }
        values.push(value);
    }
    Ok(values)
}

fn decode_ascii(payload: &[u8], count: usize) -> Result<Vec<f64>, DataError> {
    let text = std::str::from_utf8(payload)
        .map_err(|_| DataError::new("NRRD ASCII payload is not valid UTF-8"))?;
    let token_count = text.split_whitespace().count();
    if token_count != count {
        return Err(DataError::new(format!(
            "NRRD ASCII payload has {token_count} values, expected {count}"
        )));
    }
    let mut values = Vec::new();
    values
        .try_reserve_exact(count)
        .map_err(|_| DataError::new("cannot allocate NRRD data"))?;
    for token in text.split_whitespace() {
        let value: f64 = token
            .parse()
            .map_err(|_| DataError::new(format!("invalid NRRD ASCII value {token:?}")))?;
        if !value.is_finite() {
            return Err(DataError::new("NRRD values must be finite"));
        }
        values.push(value);
    }
    Ok(values)
}

fn u16_of(bytes: &[u8], big: bool) -> u16 {
    let pair = [bytes[0], bytes[1]];
    if big {
        u16::from_be_bytes(pair)
    } else {
        u16::from_le_bytes(pair)
    }
}

fn u32_of(bytes: &[u8], big: bool) -> u32 {
    let quad = [bytes[0], bytes[1], bytes[2], bytes[3]];
    if big {
        u32::from_be_bytes(quad)
    } else {
        u32::from_le_bytes(quad)
    }
}

fn u64_of(bytes: &[u8], big: bool) -> u64 {
    let octet = [
        bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
    ];
    if big {
        u64::from_be_bytes(octet)
    } else {
        u64::from_le_bytes(octet)
    }
}
