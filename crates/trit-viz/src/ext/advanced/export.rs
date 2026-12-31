use crate::Image;
use crate::ext::DataError;
use std::path::Path;
use trit_fsguard::save;
mod gif;
pub use gif::*;
mod mesh_export;
pub use mesh_export::*;
mod png;
pub use png::*;
mod svg;
pub use svg::*;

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
