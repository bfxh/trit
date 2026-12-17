//! GPU-facing arithmetic kernel table; pure WGSL generation lives in wgsl_sources.
pub use crate::wgsl_sources::arith::Formula;

use super::Kernel;

/// 四条算术路径与同一个 KW32 tile 配对，供实验串口遍历。
pub const ARITH_KERNELS: [Kernel; 4] = [
    Kernel::Calc(Formula::Raw4),
    Kernel::Calc(Formula::Union2),
    Kernel::Calc(Formula::Hot2),
    Kernel::Calc(Formula::Staged2),
];
