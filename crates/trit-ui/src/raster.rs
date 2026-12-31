use crate::{Color, Frame, Kind, Quad, Rect};

/// 输出缓冲区不符合要求。
#[derive(Debug, PartialEq, Eq)]
pub enum RasterError {
    /// 超过 64 Mi 像素，长度无法表示，或系统无法分配输出缓冲区。
    TooLarge,
    /// 调用者的缓冲区长度不是宽 × 高 × 4。
    Size,
}

impl std::fmt::Display for RasterError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "invalid raster target ({self:?})")
    }
}
impl std::error::Error for RasterError {}

fn len(frame: &Frame) -> Result<usize, RasterError> {
    usize::from(frame.width)
        .checked_mul(usize::from(frame.height))
        .and_then(|n| n.checked_mul(4))
        .ok_or(RasterError::TooLarge)
}

/// 得到行主序预乘 RGBA8。超大画布可自行分配并调用 rasterize_into。
pub fn rasterize(frame: &Frame) -> Result<Vec<u8>, RasterError> {
    let size = len(frame)?;
    if size > 256 * 1024 * 1024 {
        return Err(RasterError::TooLarge);
    }
    let mut out = Vec::new();
    out.try_reserve_exact(size)
        .map_err(|_| RasterError::TooLarge)?;
    out.resize(size, 0);
    draw(frame, &mut out);
    Ok(out)
}

/// 清空并复用缓冲区，按显示列表顺序进行 source-over。
pub fn rasterize_into(frame: &Frame, out: &mut [u8]) -> Result<(), RasterError> {
    if len(frame)? != out.len() {
        return Err(RasterError::Size);
    }
    out.fill(0);
    draw(frame, out);
    Ok(())
}

fn draw(frame: &Frame, out: &mut [u8]) {
    for quad in &frame.quads {
        let rect = frame.viewport().intersect(quad.clip).intersect(quad.bounds);
        if rect.empty() || quad.color[3] == 0 {
            continue;
        }
        for y in rect.y..rect.y + i32::from(rect.h) {
            for x in rect.x..rect.x + i32::from(rect.w) {
                if !covers(quad, x, y) {
                    continue;
                }
                let i = 4 * (y as usize * usize::from(frame.width) + x as usize);
                blend(&mut out[i..i + 4], quad.color);
            }
        }
    }
}

// 在两倍坐标上计算圆角 SDF 的符号，像素中心为奇数。
pub(crate) fn rounded(rect: Rect, radius: u16, x: i32, y: i32) -> bool {
    if !rect.contains(x, y) {
        return false;
    }
    if radius == 0 {
        return true;
    }
    let r = (2 * u32::from(radius)).min(rect.w.min(rect.h).into());
    let delta = |p: i32, o: i32, size: u16| {
        let s = u32::from(size);
        let d = (2 * p.abs_diff(o) + 1).abs_diff(s).saturating_sub(s - r);
        u64::from(d).pow(2)
    };
    delta(x, rect.x, rect.w) + delta(y, rect.y, rect.h) <= u64::from(r).pow(2)
}

fn covers(q: &Quad, x: i32, y: i32) -> bool {
    let b = q.bounds;
    if !rounded(b, q.radius, x, y) {
        return false;
    }
    if q.kind == Kind::Solid {
        return true;
    }
    let col = (2 * x.abs_diff(b.x) + 1) * 3 / (2 * u32::from(b.w));
    let row = (2 * y.abs_diff(b.y) + 1) * 5 / (2 * u32::from(b.h));
    q.mask & (1 << (row * 3 + col)) != 0
}

fn blend(dst: &mut [u8], src: Color) {
    let a = u32::from(src[3]);
    for (d, c) in dst.iter_mut().zip([src[0], src[1], src[2], 255]) {
        *d = ((u32::from(c) * a + u32::from(*d) * (255 - a) + 127) / 255) as u8;
    }
}
