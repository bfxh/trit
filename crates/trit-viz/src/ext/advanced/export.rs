use crate::Image;
use crate::ext::DataError;
use std::path::Path;
use trit_fsguard::save;
mod mesh_export;
pub use mesh_export::*;
mod svg;
pub use svg::*;

/// 把预乘 RGBA8 图像编码为不压缩（stored deflate）的 PNG 文件。
///
/// PNG 内部使用直通 alpha；零依赖实现只做无损存储，适合科学图导出而非追求最小体积。
pub fn encode_png(image: &Image) -> Result<Vec<u8>, DataError> {
    let width = usize::from(image.width);
    let height = usize::from(image.height);
    let expected = width
        .checked_mul(height)
        .and_then(|count| count.checked_mul(4))
        .ok_or_else(|| DataError::new("image too large for PNG"))?;
    if image.rgba.len() != expected {
        return Err(DataError::new(
            "image buffer length does not match dimensions",
        ));
    }
    let row_bytes = width
        .checked_mul(4)
        .and_then(|value| value.checked_add(1))
        .ok_or_else(|| DataError::new("image too large for PNG"))?;
    let mut raw = Vec::new();
    raw.try_reserve_exact(row_bytes.saturating_mul(height))
        .map_err(|_| DataError::new("cannot allocate PNG scanlines"))?;
    for y in 0..height {
        raw.push(0);
        for x in 0..width {
            let offset = 4 * (y * width + x);
            raw.extend_from_slice(&unpremultiply([
                image.rgba[offset],
                image.rgba[offset + 1],
                image.rgba[offset + 2],
                image.rgba[offset + 3],
            ]));
        }
    }
    let mut zlib = Vec::with_capacity(raw.len() + raw.len() / 65535 * 5 + 16);
    zlib.extend_from_slice(&[0x78, 0x01]);
    let mut chunks = raw.chunks(65535);
    let mut first = true;
    loop {
        let chunk = chunks.next().unwrap_or(&[]);
        let last = chunks.len() == 0;
        zlib.push(if last { 1 } else { 0 });
        let len = chunk.len() as u16;
        zlib.extend_from_slice(&len.to_le_bytes());
        zlib.extend_from_slice(&(!len).to_le_bytes());
        zlib.extend_from_slice(chunk);
        if last || (first && chunk.is_empty()) {
            break;
        }
        first = false;
        if chunk.is_empty() {
            break;
        }
    }
    zlib.extend_from_slice(&adler32(&raw).to_be_bytes());
    let mut out = Vec::new();
    out.extend_from_slice(b"\x89PNG\r\n\x1a\n");
    let mut ihdr = Vec::with_capacity(13);
    ihdr.extend_from_slice(&u32::from(image.width).to_be_bytes());
    ihdr.extend_from_slice(&u32::from(image.height).to_be_bytes());
    ihdr.extend_from_slice(&[8, 6, 0, 0, 0]);
    write_chunk(&mut out, b"IHDR", &ihdr);
    write_chunk(&mut out, b"IDAT", &zlib);
    write_chunk(&mut out, b"IEND", &[]);
    Ok(out)
}
/// 把图像写成 PNG 文件。
pub fn write_png(path: impl AsRef<Path>, image: &Image) -> Result<(), DataError> {
    let path = path.as_ref();
    let bytes = encode_png(image)?;
    save::write(path, bytes, "输出文件").map_err(DataError::new)
}
/// 把预乘 RGBA8 图像编码为 24 位 BMP（按白色背景展平 alpha）。
pub fn encode_bmp(image: &Image) -> Result<Vec<u8>, DataError> {
    let width = usize::from(image.width);
    let height = usize::from(image.height);
    let expected = width
        .checked_mul(height)
        .and_then(|count| count.checked_mul(4))
        .ok_or_else(|| DataError::new("image too large for BMP"))?;
    if image.rgba.len() != expected {
        return Err(DataError::new(
            "image buffer length does not match dimensions",
        ));
    }
    let row_stride = (width * 3 + 3) & !3;
    let pixel_bytes = row_stride
        .checked_mul(height)
        .ok_or_else(|| DataError::new("image too large for BMP"))?;
    let file_size = pixel_bytes
        .checked_add(54)
        .ok_or_else(|| DataError::new("image too large for BMP"))?;
    let mut out = Vec::new();
    out.try_reserve_exact(file_size)
        .map_err(|_| DataError::new("cannot allocate BMP"))?;
    out.extend_from_slice(b"BM");
    out.extend_from_slice(&(file_size as u32).to_le_bytes());
    out.extend_from_slice(&0_u16.to_le_bytes());
    out.extend_from_slice(&0_u16.to_le_bytes());
    out.extend_from_slice(&54_u32.to_le_bytes());
    out.extend_from_slice(&40_u32.to_le_bytes());
    out.extend_from_slice(&(image.width as i32).to_le_bytes());
    out.extend_from_slice(&(image.height as i32).to_le_bytes());
    out.extend_from_slice(&1_u16.to_le_bytes());
    out.extend_from_slice(&24_u16.to_le_bytes());
    out.extend_from_slice(&0_u32.to_le_bytes());
    out.extend_from_slice(&(pixel_bytes as u32).to_le_bytes());
    out.extend_from_slice(&2835_u32.to_le_bytes());
    out.extend_from_slice(&2835_u32.to_le_bytes());
    out.extend_from_slice(&0_u32.to_le_bytes());
    out.extend_from_slice(&0_u32.to_le_bytes());
    for row in (0..height).rev() {
        let row_start = out.len();
        for column in 0..width {
            let offset = 4 * (row * width + column);
            let alpha = u32::from(image.rgba[offset + 3]);
            let white = 255 - alpha;
            let r = (u32::from(image.rgba[offset]) + white).min(255) as u8;
            let g = (u32::from(image.rgba[offset + 1]) + white).min(255) as u8;
            let b = (u32::from(image.rgba[offset + 2]) + white).min(255) as u8;
            out.push(b);
            out.push(g);
            out.push(r);
        }
        while (out.len() - row_start) % 4 != 0 {
            out.push(0);
        }
    }
    Ok(out)
}

/// 把图像写成 BMP 文件。
pub fn write_bmp(path: impl AsRef<Path>, image: &Image) -> Result<(), DataError> {
    let path = path.as_ref();
    let bytes = encode_bmp(image)?;
    save::write(path, bytes, "输出文件").map_err(DataError::new)
}

fn unpremultiply(pixel: [u8; 4]) -> [u8; 4] {
    let alpha = u32::from(pixel[3]);
    if alpha == 0 {
        return [0, 0, 0, 0];
    }
    let convert =
        |channel: u8| -> u8 { ((u32::from(channel) * 255 + alpha / 2) / alpha).min(255) as u8 };
    [
        convert(pixel[0]),
        convert(pixel[1]),
        convert(pixel[2]),
        pixel[3],
    ]
}

fn write_chunk(out: &mut Vec<u8>, kind: &[u8; 4], data: &[u8]) {
    out.extend_from_slice(&(data.len() as u32).to_be_bytes());
    out.extend_from_slice(kind);
    out.extend_from_slice(data);
    let mut crc = Crc32::new();
    crc.update(kind);
    crc.update(data);
    out.extend_from_slice(&crc.finish().to_be_bytes());
}
struct Crc32 {
    value: u32,
}

impl Crc32 {
    fn new() -> Self {
        Self { value: 0xFFFF_FFFF }
    }

    fn update(&mut self, bytes: &[u8]) {
        for &byte in bytes {
            self.value ^= u32::from(byte);
            for _ in 0..8 {
                let mask = if self.value & 1 != 0 { 0xEDB8_8320 } else { 0 };
                self.value = (self.value >> 1) ^ mask;
            }
        }
    }

    fn finish(self) -> u32 {
        self.value ^ 0xFFFF_FFFF
    }
}

fn adler32(bytes: &[u8]) -> u32 {
    let mut a = 1_u32;
    let mut b = 0_u32;
    for chunk in bytes.chunks(5552) {
        for &byte in chunk {
            a += u32::from(byte);
            b += a;
        }
        a %= 65521;
        b %= 65521;
    }
    (b << 16) | a
}
