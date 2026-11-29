//! `Frame::new` 的实现：先过尺寸预算，再用 `try_reserve` 避免 capacity/OOM abort。

use crate::dims;
use crate::{Frame, SplatError};

pub(crate) fn new(width: u32, height: u32, background: [f32; 3]) -> Result<Frame, SplatError> {
    let pixels = dims::pixels(width, height)?;
    let mut rgb = Vec::new();
    rgb.try_reserve_exact(pixels * 3)
        .map_err(|_| dims::too_large(width, height))?;
    for _ in 0..pixels {
        rgb.extend_from_slice(&[
            (background[0] * 255.0).round() as u8,
            (background[1] * 255.0).round() as u8,
            (background[2] * 255.0).round() as u8,
        ]);
    }
    Ok(Frame { width, height, rgb })
}
