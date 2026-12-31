use std::fs;
use std::path::Path;

use crate::ext::DataError;

const MAGIC: &[u8; 6] = b"\x93NUMPY";

/// 解析后的 NumPy `.npy` 数组：形状保持原样，数据统一按 C 行主序存为 `f64`。
///
/// 支持版本 1.0 / 2.0 / 3.0 的 `.npy`，`descr` 支持 `f4/f8`、`i1/i2/i4/i8`、
/// `u1/u2/u4/u8` 与 `b1`（小端、大端和 `|` 单字节），`fortran_order=True` 会转成
/// C 行主序。返回的数值不校验有限性（NaN/Inf 按原值保留，方便缺测数据）。
#[derive(Debug, Clone, PartialEq)]
pub struct NpyArray {
    shape: Vec<usize>,
    data: Vec<f64>,
}

impl NpyArray {
    /// 数组形状；标量数组为空切片。
    pub fn shape(&self) -> &[usize] {
        &self.shape
    }

    /// C 行主序的 `f64` 数据。
    pub fn data(&self) -> &[f64] {
        &self.data
    }

    /// 取走底层 `f64` 数据。
    pub fn into_data(self) -> Vec<f64> {
        self.data
    }

    /// 元素总数。
    pub fn len(&self) -> usize {
        self.data.len()
    }

    /// 数组是否为空。
    pub fn is_empty(&self) -> bool {
        self.data.is_empty()
    }

    /// 若是一维数组，返回其数据切片；否则返回错误。
    pub fn as_1d(&self) -> Result<&[f64], DataError> {
        if self.shape.len() != 1 {
            return Err(DataError::new(format!(
                "NPY array is not one-dimensional: shape {:?}",
                self.shape
            )));
        }
        Ok(&self.data)
    }

    /// 按 C 行主序坐标读取元素；维数或坐标越界返回 `None`。
    pub fn get(&self, index: &[usize]) -> Option<f64> {
        if index.len() != self.shape.len() {
            return None;
        }
        let mut flat = 0_usize;
        for (&coordinate, &dimension) in index.iter().zip(&self.shape) {
            if coordinate >= dimension {
                return None;
            }
            flat = flat.checked_mul(dimension)?.checked_add(coordinate)?;
        }
        self.data.get(flat).copied()
    }
}

#[derive(Debug, Clone, Copy)]
enum Endian {
    Little,
    Big,
}

#[derive(Debug, Clone, Copy)]
struct Dtype {
    kind: char,
    width: usize,
    endian: Endian,
}

/// 读取并解析 `.npy` 文件；I/O 错误包含文件路径。
pub fn read_npy(path: impl AsRef<Path>) -> Result<NpyArray, DataError> {
    let path = path.as_ref();
    let bytes = fs::read(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_npy(&bytes)
}

/// 解析 `.npy` 字节流。
///
/// 支持 `.npy` 1.0/2.0/3.0，拒绝不支持的 dtype、截断/多余的载荷、非法形状，
/// 并在 `fortran_order=True` 时把数据转换为 C 行主序。
pub fn parse_npy(bytes: &[u8]) -> Result<NpyArray, DataError> {
    let (header, payload_start) = parse_header(bytes)?;
    let descr = parse_string_literal(header_field(header, "descr")?, "descr")?;
    let dtype = parse_dtype(descr)?;
    let fortran_order = parse_bool(header_field(header, "fortran_order")?)?;
    let shape = parse_shape(header_field(header, "shape")?)?;
    let mut count = 1_usize;
    for &dimension in &shape {
        count = count
            .checked_mul(dimension)
            .ok_or_else(|| DataError::new("NPY shape element count overflows usize"))?;
    }
    let expected = count
        .checked_mul(dtype.width)
        .ok_or_else(|| DataError::new("NPY payload size overflows usize"))?;
    let payload = &bytes[payload_start..];
    if payload.len() != expected {
        return Err(DataError::new(format!(
            "NPY payload has {} bytes, expected {expected}",
            payload.len()
        )));
    }
    let mut data = Vec::new();
    data.try_reserve_exact(count)
        .map_err(|_| DataError::new("cannot allocate NPY data"))?;
    for chunk in payload.chunks_exact(dtype.width) {
        data.push(decode_scalar(chunk, dtype));
    }
    if fortran_order && shape.len() > 1 {
        data = fortran_to_c_order(&data, &shape)?;
    }
    Ok(NpyArray { shape, data })
}

fn parse_header(bytes: &[u8]) -> Result<(&str, usize), DataError> {
    if bytes.len() < 10 || &bytes[..6] != MAGIC {
        return Err(DataError::new("NPY file has bad magic bytes"));
    }
    let (major, minor) = (bytes[6], bytes[7]);
    let (length_start, header_length) = match (major, minor) {
        (1, 0) => (
            10_usize,
            usize::from(u16::from_le_bytes([bytes[8], bytes[9]])),
        ),
        (2, 0) | (3, 0) => {
            if bytes.len() < 12 {
                return Err(DataError::new("NPY header length is truncated"));
            }
            (
                12_usize,
                u32::from_le_bytes([bytes[8], bytes[9], bytes[10], bytes[11]]) as usize,
            )
        }
        _ => {
            return Err(DataError::new(format!(
                "unsupported NPY version {major}.{minor}"
            )));
        }
    };
    let payload_start = length_start
        .checked_add(header_length)
        .ok_or_else(|| DataError::new("NPY header length overflows usize"))?;
    if payload_start > bytes.len() {
        return Err(DataError::new("NPY header is truncated"));
    }
    let header = std::str::from_utf8(&bytes[length_start..payload_start])
        .map_err(|_| DataError::new("NPY header is not valid UTF-8"))?;
    Ok((header, payload_start))
}

fn header_field<'a>(header: &'a str, key: &str) -> Result<&'a str, DataError> {
    for quote in ['\'', '"'] {
        let needle = format!("{quote}{key}{quote}");
        if let Some(position) = header.find(&needle) {
            let rest = header[position + needle.len()..].trim_start();
            let Some(rest) = rest.strip_prefix(':') else {
                return Err(DataError::new(format!(
                    "NPY header field {key:?} has no colon"
                )));
            };
            return Ok(rest.trim_start());
        }
    }
    Err(DataError::new(format!(
        "NPY header is missing field {key:?}"
    )))
}

fn parse_string_literal<'a>(field: &'a str, name: &str) -> Result<&'a str, DataError> {
    let quote = field
        .chars()
        .next()
        .filter(|character| *character == '\'' || *character == '"')
        .ok_or_else(|| DataError::new(format!("NPY {name} is not a string")))?;
    let rest = &field[quote.len_utf8()..];
    let end = rest
        .find(quote)
        .ok_or_else(|| DataError::new(format!("NPY {name} string is unterminated")))?;
    Ok(&rest[..end])
}

fn parse_bool(field: &str) -> Result<bool, DataError> {
    let token = field
        .split(|character: char| character.is_whitespace() || character == ',' || character == '}')
        .next()
        .unwrap_or("");
    match token {
        "True" => Ok(true),
        "False" => Ok(false),
        _ => Err(DataError::new(format!(
            "NPY fortran_order is not a bool: {token:?}"
        ))),
    }
}

fn parse_shape(field: &str) -> Result<Vec<usize>, DataError> {
    let Some(inner) = field.trim_start().strip_prefix('(') else {
        return Err(DataError::new("NPY shape is not a tuple"));
    };
    let Some(close) = inner.find(')') else {
        return Err(DataError::new("NPY shape tuple is unterminated"));
    };
    let inside = inner[..close].trim();
    if inside.is_empty() {
        return Ok(Vec::new());
    }
    let mut parts = inside.split(',').peekable();
    let mut shape = Vec::new();
    while let Some(part) = parts.next() {
        let part = part.trim();
        if part.is_empty() {
            if parts.peek().is_none() {
                break;
            }
            return Err(DataError::new("NPY shape has an empty dimension"));
        }
        let dimension: usize = part
            .parse()
            .map_err(|_| DataError::new(format!("invalid NPY shape dimension {part:?}")))?;
        shape.push(dimension);
    }
    Ok(shape)
}

fn parse_dtype(descr: &str) -> Result<Dtype, DataError> {
    let descr = descr.trim();
    let mut characters = descr.chars();
    let order = characters
        .next()
        .ok_or_else(|| DataError::new("NPY descr is empty"))?;
    let endian = match order {
        '<' | '=' | '|' => Endian::Little,
        '>' => Endian::Big,
        _ => {
            return Err(DataError::new(format!(
                "unsupported NPY byte order in {descr:?}"
            )));
        }
    };
    let kind = characters
        .next()
        .ok_or_else(|| DataError::new(format!("invalid NPY dtype {descr:?}")))?;
    let width_text: String = characters.collect();
    let width: usize = width_text
        .parse()
        .map_err(|_| DataError::new(format!("invalid NPY dtype {descr:?}")))?;
    let supported = matches!(
        (kind, width),
        ('f', 4) | ('f', 8) | ('i', 1 | 2 | 4 | 8) | ('u', 1 | 2 | 4 | 8) | ('b', 1)
    );
    if !supported || (order == '|' && width != 1) {
        return Err(DataError::new(format!(
            "unsupported NPY dtype {descr:?}; supported: f4/f8, i1/i2/i4/i8, u1/u2/u4/u8, b1"
        )));
    }
    Ok(Dtype {
        kind,
        width,
        endian,
    })
}

fn decode_scalar(bytes: &[u8], dtype: Dtype) -> f64 {
    let big = matches!(dtype.endian, Endian::Big);
    match (dtype.kind, dtype.width) {
        ('b', 1) => {
            if bytes[0] == 0 {
                0.0
            } else {
                1.0
            }
        }
        ('u', 1) => f64::from(bytes[0]),
        ('u', 2) => f64::from(u16_of(bytes, big)),
        ('u', 4) => f64::from(u32_of(bytes, big)),
        ('u', 8) => u64_of(bytes, big) as f64,
        ('i', 1) => f64::from(bytes[0] as i8),
        ('i', 2) => f64::from(u16_of(bytes, big) as i16),
        ('i', 4) => f64::from(u32_of(bytes, big) as i32),
        ('i', 8) => (u64_of(bytes, big) as i64) as f64,
        ('f', 4) => f64::from(f32::from_bits(u32_of(bytes, big))),
        ('f', 8) => f64::from_bits(u64_of(bytes, big)),
        _ => f64::NAN,
    }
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

fn fortran_to_c_order(values: &[f64], shape: &[usize]) -> Result<Vec<f64>, DataError> {
    let mut strides = Vec::with_capacity(shape.len());
    let mut stride = 1_usize;
    for &dimension in shape {
        strides.push(stride);
        stride *= dimension;
    }
    let mut ordered = Vec::new();
    ordered
        .try_reserve_exact(values.len())
        .map_err(|_| DataError::new("cannot allocate NPY data"))?;
    for c_index in 0..values.len() {
        let mut remainder = c_index;
        let mut f_index = 0_usize;
        for axis in (0..shape.len()).rev() {
            let dimension = shape[axis];
            if dimension == 0 {
                break;
            }
            let coordinate = remainder % dimension;
            remainder /= dimension;
            f_index += coordinate * strides[axis];
        }
        ordered.push(values[f_index]);
    }
    Ok(ordered)
}
