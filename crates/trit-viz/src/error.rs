use std::fmt;

/// 单个 [`crate::Image`] 与 [`crate::Scene3D`] 最多允许的像素数（64 Mi，RGBA8 共 256 MiB）。
pub const MAX_PIXELS: usize = 64 * 1024 * 1024;

/// 3D 场景、相机或光栅化的错误。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Error {
    /// 顶点、相机参数或投影矩阵含 NaN 或无穷大。
    NonFinite,
    /// 索引超出所属批次的顶点范围。`batch` 是在同类批次列表中的下标。
    IndexOutOfRange {
        /// 批次下标。
        batch: usize,
        /// 越界索引。
        index: u32,
    },
    /// 画布为零尺寸，或外部传入的缓冲区尺寸不匹配。
    Size,
    /// 相机退化：视点与目标重合、上方向为零或与视线平行，或近远平面/视场角非法。
    DegenerateCamera,
    /// 像素数超过 [`MAX_PIXELS`]，或无法分配输出缓冲区。
    TooLarge,
    /// 索引列表长度不是图元跨度的整数倍。
    Topology {
        /// 实际索引数。
        len: usize,
        /// 每个图元需要的索引数（线段为 2，三角形为 3）。
        stride: usize,
    },
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NonFinite => write!(f, "3D input contains a non-finite value"),
            Self::IndexOutOfRange { batch, index } => {
                write!(f, "index {index} is out of range in batch {batch}")
            }
            Self::Size => write!(f, "invalid 3D viewport or buffer size"),
            Self::DegenerateCamera => write!(f, "degenerate camera or projection"),
            Self::TooLarge => write!(
                f,
                "3D target exceeds the pixel limit or cannot be allocated"
            ),
            Self::Topology { len, stride } => {
                write!(f, "index count {len} is not a multiple of {stride}")
            }
        }
    }
}

impl std::error::Error for Error {}

pub(crate) fn pixels(width: u16, height: u16) -> Result<usize, Error> {
    if width == 0 || height == 0 {
        return Err(Error::Size);
    }
    let pixels = usize::from(width)
        .checked_mul(usize::from(height))
        .ok_or(Error::TooLarge)?;
    if pixels > MAX_PIXELS {
        return Err(Error::TooLarge);
    }
    Ok(pixels)
}

pub(crate) fn bytes(width: u16, height: u16) -> Result<usize, Error> {
    pixels(width, height)?.checked_mul(4).ok_or(Error::TooLarge)
}
