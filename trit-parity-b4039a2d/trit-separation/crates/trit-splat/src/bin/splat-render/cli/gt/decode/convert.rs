//! 把 PNG 解码结果统一转换成 RGB8；只接受 8-bit，所有下标都做长度检查。

use png::{BitDepth, OutputInfo};

#[path = "convert/pixels.rs"]
mod pixels;

/// 返回 `width * height * 3` 的 RGB 缓冲；缓冲区不足或颜色格式不支持时返回 Err。
pub(super) fn to_rgb(
    info: &OutputInfo,
    palette: Option<&[u8]>,
    buf: &[u8],
) -> Result<Vec<u8>, String> {
    let pixels = (info.width as usize)
        .checked_mul(info.height as usize)
        .ok_or("GT 尺寸溢出")?;
    let channels = info.color_type.samples();
    let need = pixels.checked_mul(channels).ok_or("GT 尺寸溢出")?;
    if info.bit_depth != BitDepth::Eight {
        return Err(format!("GT 位深 {:?}，仅支持 8-bit", info.bit_depth));
    }
    let src = buf
        .get(..need)
        .ok_or_else(|| format!("GT 缓冲区 {} 字节，至少需要 {need}", buf.len()))?;
    let out_len = pixels.checked_mul(3).ok_or("GT 尺寸溢出")?;
    pixels::expand(info.color_type, palette, src, out_len)
}
