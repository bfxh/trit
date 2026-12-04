//! Shader-source selection: which WGSL a kernel compiles, and whether it needs
//! the SUBGROUP feature. Split out of `kinds` so the identity/geometry table
//! stays inside its line budget.

use std::borrow::Cow;

use super::Kernel;

impl Kernel {
    pub(super) fn subgroup(self) -> bool {
        match self {
            Self::KStripe(s) => s.subgroup(),
            Self::Kpre(d) => d.subgroup(),
            Self::Kstg(d) => d.subgroup(),
            _ => false,
        }
    }
    pub(super) fn slab_words(self) -> Option<u32> {
        match self {
            Self::Mask2 | Self::Mask2Split2 => Some(32),
            Self::Mask2K16 | Self::Mask2K16Split2 => Some(16),
            _ => None,
        }
    }
    /// A dedicated WGSL source for this kernel, or `None` to use a slab module.
    pub(super) fn specialized(self, words: usize) -> Option<Cow<'static, str>> {
        match self {
            Self::Calc(f) => Some(f.wgsl().into()),
            Self::KStripe(s) => Some(s.wgsl_for(words).into()),
            Self::Col(p) => Some(p.wgsl().into()),
            Self::Direct(s) => Some(s.wgsl().into()),
            Self::Kpre(d) => Some(Cow::Owned(d.wgsl(words))),
            Self::Kstg(d) => Some(Cow::Owned(d.wgsl())),
            _ => None,
        }
    }
}
