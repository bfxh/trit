//! 4x4 direct register tiles. Different ways to assign the packed-word index.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Stripe {
    Solo,
    Lds8,
    Wave,
    Shuffle8,
    BurstFold,
    BurstLate,
}
impl Stripe {
    pub const ALL: [Self; 4] = [Self::Solo, Self::Lds8, Self::Wave, Self::Shuffle8];
    pub const BURSTS: [Self; 2] = [Self::BurstFold, Self::BurstLate];
    pub fn burst(self) -> bool {
        matches!(self, Self::BurstFold | Self::BurstLate)
    }
    pub fn entry(self) -> &'static str {
        match self {
            Self::BurstFold => "main_burst_fold",
            Self::BurstLate => "main_burst_late",
            Self::Solo => "main_stripe_solo",
            Self::Lds8 => "main_stripe_lds8",
            Self::Wave => "main_stripe_wave",
            Self::Shuffle8 => "main_stripe_shuffle8",
        }
    }
    pub fn subgroup(self) -> bool {
        matches!(self, Self::Wave | Self::Shuffle8)
    }
    pub fn shared(self) -> u32 {
        if self == Self::Lds8 { 4096 } else { 0 }
    }
    pub fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        if self == Self::Solo || self.burst() {
            (n.div_ceil(32), m.div_ceil(32), 1)
        } else {
            (n.div_ceil(16), m.div_ceil(8), 1)
        }
    }
    pub fn wgsl(self) -> &'static str {
        self.wgsl_for(128)
    }
    pub fn wgsl_for(self, words: usize) -> &'static str {
        if self.burst() {
            if words.is_multiple_of(4) {
                concat!(
                    include_str!("burst_core.wgsl"),
                    "\n",
                    include_str!("burst_vec.wgsl")
                )
            } else {
                concat!(
                    include_str!("burst_core.wgsl"),
                    "\n",
                    include_str!("burst_scalar.wgsl")
                )
            }
        } else if self.subgroup() {
            concat!(
                include_str!("stripe_core.wgsl"),
                "\n",
                include_str!("stripe_wave.wgsl")
            )
        } else {
            include_str!("stripe_core.wgsl")
        }
    }
}
