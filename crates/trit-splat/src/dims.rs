//! 渲染尺寸预算：不可信 transforms.json 的 w/h 在分配前统一卡住。

use crate::SplatError;

pub(crate) const MAX_SIDE: u32 = 32_768;
pub(crate) const MAX_PIXELS: usize = 67_108_864;

pub(crate) fn too_large(width: u32, height: u32) -> SplatError {
    SplatError::InvalidArgs(format!(
        "帧尺寸 {width}×{height} 超过上限（边长≤{MAX_SIDE}，总像素≤{MAX_PIXELS}）"
    ))
}

/// 返回像素数；0 尺寸、超边长、乘法溢出或超总像素预算都报错。
pub(crate) fn pixels(width: u32, height: u32) -> Result<usize, SplatError> {
    if width == 0 || height == 0 || width > MAX_SIDE || height > MAX_SIDE {
        return Err(too_large(width, height));
    }
    (width as usize)
        .checked_mul(height as usize)
        .filter(|n| *n <= MAX_PIXELS)
        .ok_or_else(|| too_large(width, height))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_zero_side_and_over_budget() {
        assert!(pixels(0, 1).is_err());
        assert!(pixels(1, 0).is_err());
        assert!(pixels(MAX_SIDE + 1, 1).is_err());
        assert!(pixels(30_000, 30_000).is_err());
    }

    #[test]
    fn accepts_normal_sizes() {
        assert_eq!(pixels(2, 2).unwrap(), 4);
        assert_eq!(pixels(8192, 4096).unwrap(), 33_554_432);
    }
}
