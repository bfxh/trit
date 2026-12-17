//! Statically named 4/8 by 4/8 direct register tiles. Materialize WGSL once
//! at pipeline construction, not in the timer. No dynamic array of accumulators.
use std::sync::OnceLock;

#[path = "reuse/render.rs"]
mod render;
pub use render::Split;
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Micro {
    R4C4,
    R8C4,
    R4C8,
    R8C8,
    R8C4S2,
    R8C4S4,
}
impl Micro {
    pub const ALL: [Self; 4] = [Self::R4C4, Self::R8C4, Self::R4C8, Self::R8C8];
    pub const SPLITS: [Self; 2] = [Self::R8C4S2, Self::R8C4S4];
    fn spec(self) -> (usize, usize, usize, &'static str) {
        match self {
            Self::R4C4 => (0, 4, 4, "main_reuse_r4c4"),
            Self::R8C4 => (1, 8, 4, "main_reuse_r8c4"),
            Self::R4C8 => (2, 4, 8, "main_reuse_r4c8"),
            Self::R8C8 => (3, 8, 8, "main_reuse_r8c8"),
            Self::R8C4S2 => (1, 8, 4, "main_reuse_r8c4_s2"),
            Self::R8C4S4 => (1, 8, 4, "main_reuse_r8c4_s4"),
        }
    }
    pub fn entry(self) -> &'static str {
        self.spec().3
    }
    pub fn dims(self) -> (usize, usize) {
        let (_, r, c, _) = self.spec();
        (r, c)
    }
    pub fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        let (r, c) = self.dims();
        let z = match self {
            Self::R8C4S2 => 2,
            Self::R8C4S4 => 4,
            _ => 1,
        };
        (n.div_ceil((8 * c) as u32), m.div_ceil((8 * r) as u32), z)
    }
    pub fn wgsl(self) -> &'static str {
        if matches!(self, Self::R8C4S2 | Self::R8C4S4) {
            let split = if self == Self::R8C4S2 {
                Split::S2
            } else {
                Split::S4
            };
            return split.wgsl(Self::R8C4);
        }
        static SOURCES: OnceLock<[String; 4]> = OnceLock::new();
        &SOURCES.get_or_init(|| Self::ALL.map(|m| render::kernel(m, m.entry(), None)))
            [self.spec().0]
    }
}
