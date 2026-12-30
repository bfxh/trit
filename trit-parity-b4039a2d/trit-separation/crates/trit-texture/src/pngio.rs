//! PNG 文件 I/O（`png` feature，默认关）。
//!
//! 只做 RGBA8 ↔ PNG：灰度/RGB 自动补 alpha=255（灰度复制到三通道），16 位与
//! 调色板图拒绝。像素/容器之间的纯转换在 [`crate::convert`]（默认构建就有）；
//! 本模块只补文件这一层。

use std::fs::File;
use std::io::BufReader;
use std::path::Path;

use crate::convert::RgbaImage;

/// PNG 模块的错误（文件 I/O 层，不走 `TextureError`——那套是格式语义错误）。
#[derive(Debug, thiserror::Error)]
pub enum PngError {
    /// PNG 解码/编码失败（透传 `png` crate 的错误文本）。
    #[error("PNG I/O 失败：{0}")]
    Io(String),
}

impl From<std::io::Error> for PngError {
    fn from(error: std::io::Error) -> Self {
        Self::Io(error.to_string())
    }
}

impl From<png::DecodingError> for PngError {
    fn from(error: png::DecodingError) -> Self {
        Self::Io(error.to_string())
    }
}

impl From<png::EncodingError> for PngError {
    fn from(error: png::EncodingError) -> Self {
        Self::Io(error.to_string())
    }
}

fn checked_dimensions(width: u32, height: u32) -> Result<(usize, usize), PngError> {
    let width = width as usize;
    let height = height as usize;
    let Some(pixels) = width.checked_mul(height) else {
        return Err(PngError::Io("PNG 尺寸溢出".into()));
    };
    if pixels > crate::MAX_TEXTURE_PIXELS {
        return Err(PngError::Io(format!(
            "PNG 尺寸 {width}x{height} = {pixels} 像素，超过上限 {}",
            crate::MAX_TEXTURE_PIXELS
        )));
    }
    Ok((width, height))
}

/// 读 PNG 文件成 RGBA8。
pub fn load_png_rgba(path: &Path) -> Result<RgbaImage, PngError> {
    let reader = BufReader::new(File::open(path)?);
    let limits = png::Limits { bytes: 64 << 20 }; // 64 MiB
    let decoder = png::Decoder::new_with_limits(reader, limits);
    let mut reader = decoder.read_info()?;
    let info = reader.info();
    if info.bit_depth != png::BitDepth::Eight {
        return Err(PngError::Io(format!(
            "位深 {:?} 不支持：请先转成 8 位",
            info.bit_depth
        )));
    }
    let (width, height) = checked_dimensions(info.width, info.height)?;
    let mut buffer = vec![0u8; reader.output_buffer_size()];
    let frame = reader.next_frame(&mut buffer)?;
    buffer.truncate(frame.buffer_size());
    match frame.color_type.samples() {
        4 => Ok(RgbaImage {
            width,
            height,
            rgba: buffer,
        }),
        3 => {
            let mut rgba = Vec::with_capacity(width * height * 4);
            for pixel in buffer.as_chunks::<3>().0 {
                rgba.extend_from_slice(pixel);
                rgba.push(255);
            }
            Ok(RgbaImage {
                width,
                height,
                rgba,
            })
        }
        2 => {
            // 灰度 + alpha：三通道复制灰度，alpha 原样
            let mut rgba = Vec::with_capacity(width * height * 4);
            for px in buffer.as_chunks::<2>().0 {
                rgba.extend_from_slice(&[px[0], px[0], px[0], px[1]]);
            }
            Ok(RgbaImage {
                width,
                height,
                rgba,
            })
        }
        1 => {
            let mut rgba = Vec::with_capacity(width * height * 4);
            for &g in &buffer {
                rgba.extend_from_slice(&[g, g, g, 255]);
            }
            Ok(RgbaImage {
                width,
                height,
                rgba,
            })
        }
        other => Err(PngError::Io(format!(
            "颜色类型 {other} 字节/像素不支持：请先转成灰度/RGB/RGBA"
        ))),
    }
}

/// 把 RGBA8 写成 PNG：先内存编码，再过 `trit_fsguard::save::write` 闸门并原子替换。
pub fn save_png_rgba(path: &Path, image: &RgbaImage) -> Result<(), PngError> {
    let mut encoded = Vec::new();
    {
        let mut encoder = png::Encoder::new(&mut encoded, image.width as u32, image.height as u32);
        encoder.set_color(png::ColorType::Rgba);
        encoder.set_depth(png::BitDepth::Eight);
        let mut writer = encoder.write_header()?;
        writer.write_image_data(&image.rgba)?;
        writer.finish()?;
    }
    trit_fsguard::save::write(path, encoded, "PNG 输出").map_err(PngError::Io)
}

#[cfg(test)]
mod tests;
