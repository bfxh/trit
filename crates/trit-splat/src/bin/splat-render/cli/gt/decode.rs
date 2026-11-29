//! 8bit PNG 解码为 RGB8 帧；灰度、调色板等格式统一转换。
use std::path::Path;
use trit_splat::Frame;
#[path = "decode/convert.rs"]
mod convert;
pub fn decode_gt_rgb(path: &Path) -> Option<Frame> {
    let file = match std::fs::File::open(path) {
        Ok(f) => f,
        Err(e) => {
            eprintln!("warn: 读不到 GT（{}）: {e}", path.display());
            return None;
        }
    };
    let mut reader = match png::Decoder::new(file).read_info() {
        Ok(r) => r,
        Err(e) => {
            eprintln!("warn: GT 头解析失败: {e}");
            return None;
        }
    };
    let mut buf = vec![0u8; reader.output_buffer_size()];
    let info = match reader.next_frame(&mut buf) {
        Ok(info) => info,
        Err(e) => {
            eprintln!("warn: GT 解码失败: {e}");
            return None;
        }
    };
    let rgb = match convert::to_rgb(&info, reader.info().palette.as_deref(), &buf) {
        Ok(rgb) => rgb,
        Err(e) => {
            eprintln!("warn: GT 颜色格式不支持: {e}");
            return None;
        }
    };
    Some(Frame {
        width: info.width,
        height: info.height,
        rgb,
    })
}

#[cfg(test)]
#[path = "decode/tests.rs"]
mod tests;
