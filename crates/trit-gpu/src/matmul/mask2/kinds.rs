//! Per-kernel identity and launch geometry, split out of the module root.

use super::Kernel;

impl Kernel {
    pub fn entry(self) -> &'static str {
        match self {
            Self::Calc(f) => f.entry(),
            Self::KStripe(s) => s.entry(),
            Self::Col(p) => p.entry(),
            Self::Direct(s) => s.entry(),
            Self::Kpre(d) => d.entry(),
            Self::Naive => "main",
            Self::Tiled => "main_tiled",
            Self::Reg2 => "main_tiled2",
            Self::Reg4 => "main_tiled4",
            Self::O3 => "main_tiled2o3",
            Self::O2 => "main_tiled2o2",
            Self::Split4 => "main_splitk",
            Self::Mask2 => "main_mask2",
            Self::Mask2Split2 => "main_mask2_s2",
            Self::Mask2K16 => "main_mask2_k16",
            Self::Mask2K16Split2 => "main_mask2_k16_s2",
        }
    }
    pub(super) fn slab_words(self) -> Option<u32> {
        match self {
            Self::Mask2 | Self::Mask2Split2 => Some(32),
            Self::Mask2K16 | Self::Mask2K16Split2 => Some(16),
            _ => None,
        }
    }
    pub fn shared_bytes(self) -> u32 {
        match self {
            Self::KStripe(s) => s.shared(),
            Self::Kpre(d) => d.shared(),
            Self::Naive | Self::Col(_) | Self::Direct(_) => 0,
            Self::Reg4 => 4608,
            Self::Calc(_) | Self::Mask2 | Self::Mask2Split2 => 12288,
            Self::Mask2K16 | Self::Mask2K16Split2 => 6144,
            _ => 2304,
        }
    }
    pub(super) fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        match self {
            Self::KStripe(s) => s.grid(m, n),
            Self::Kpre(d) => d.grid(m, n),
            Self::Direct(s) => s.grid(m, n),
            Self::Calc(_) => (n.div_ceil(32), m.div_ceil(16), 1),
            Self::Naive => ((m * n).div_ceil(64), 1, 1),
            Self::Reg4 | Self::Col(_) => (n.div_ceil(32), m.div_ceil(32), 1),
            Self::Mask2 | Self::Mask2Split2 | Self::Mask2K16 | Self::Mask2K16Split2 => (
                n.div_ceil(32),
                m.div_ceil(16),
                if matches!(self, Self::Mask2 | Self::Mask2K16) {
                    1
                } else {
                    2
                },
            ),
            _ => (
                n.div_ceil(16),
                m.div_ceil(16),
                if self == Self::Split4 { 4 } else { 1 },
            ),
        }
    }
}
