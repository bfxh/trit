//! 81-lane balanced-trit word and its native ternary ALU.
//!
//! A lane is a balanced ternary digit `N/Z/P = {-1, 0, +1}`. The same value is
//! also a Kleene logic value (`N = False`, `Z = Unknown`, `P = True`). The two
//! readings share one operation for negation: balanced negation and K3 NOT are
//! both `N <-> P, Z -> Z`.
//!
//! Host storage is two disjoint bitsets `(pos, neg)`, so a whole word is 81
//! lanes wide (`3^4`) and every ALU operation is a fixed handful of word ops.

use trit_core::value::Ternary;

/// Lanes in one native ternary register: `3^4 = 81`.
pub const LANES: usize = 81;
/// Register file size: `3^2 = 9`.
pub const REGS: usize = 9;
/// Data memory size in words: `3^5 = 243`.
pub const MEM_WORDS: usize = 243;

const LANE_MASK: u128 = (1u128 << LANES) - 1;

/// One balanced ternary digit / Kleene logic value.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Trit {
    /// `-1`; K3 `False`.
    Neg,
    /// `0`; K3 `Unknown`.
    Zero,
    /// `+1`; K3 `True`.
    Pos,
}

impl Trit {
    /// All three values in `N, Z, P` order.
    pub const ALL: [Self; 3] = [Self::Neg, Self::Zero, Self::Pos];

    /// Value in `F₃` standard digits: `N = 2`, `Z = 0`, `P = 1`.
    #[inline(always)]
    pub const fn f3(self) -> u8 {
        match self {
            Self::Neg => 2,
            Self::Zero => 0,
            Self::Pos => 1,
        }
    }

    /// Inverse of [`Self::f3`] for values in `0..3`.
    #[inline(always)]
    pub const fn from_f3(value: u8) -> Option<Self> {
        match value {
            0 => Some(Self::Zero),
            1 => Some(Self::Pos),
            2 => Some(Self::Neg),
            _ => None,
        }
    }

    /// Compact encoding code used by `SPLAT`: `N = 0`, `Z = 1`, `P = 2`.
    #[inline(always)]
    pub const fn code(self) -> u8 {
        match self {
            Self::Neg => 0,
            Self::Zero => 1,
            Self::Pos => 2,
        }
    }

    /// Inverse of [`Self::code`].
    #[inline(always)]
    pub const fn from_code(code: u8) -> Option<Self> {
        match code {
            0 => Some(Self::Neg),
            1 => Some(Self::Zero),
            2 => Some(Self::Pos),
            _ => None,
        }
    }

    /// View as the crate's Kleene value.
    #[inline(always)]
    pub const fn ternary(self) -> Ternary {
        match self {
            Self::Neg => Ternary::False,
            Self::Zero => Ternary::Unknown,
            Self::Pos => Ternary::True,
        }
    }

    /// Lift a Kleene value to a balanced trit.
    #[inline(always)]
    pub const fn from_ternary(value: Ternary) -> Self {
        match value {
            Ternary::False => Self::Neg,
            Ternary::Unknown => Self::Zero,
            Ternary::True => Self::Pos,
        }
    }

    /// Native negation: both balanced `-x` and K3 `!x`.
    #[inline(always)]
    pub const fn neg(self) -> Self {
        match self {
            Self::Neg => Self::Pos,
            Self::Zero => Self::Zero,
            Self::Pos => Self::Neg,
        }
    }

    /// Kleene `AND`.
    #[inline(always)]
    pub const fn and(self, other: Self) -> Self {
        match (self, other) {
            (Self::Neg, _) | (_, Self::Neg) => Self::Neg,
            (Self::Pos, Self::Pos) => Self::Pos,
            _ => Self::Zero,
        }
    }

    /// Kleene `OR`.
    #[inline(always)]
    pub const fn or(self, other: Self) -> Self {
        match (self, other) {
            (Self::Pos, _) | (_, Self::Pos) => Self::Pos,
            (Self::Neg, Self::Neg) => Self::Neg,
            _ => Self::Zero,
        }
    }

    /// Kleene `XOR`: `Unknown` if either side is unknown, else classical XOR.
    #[inline(always)]
    pub const fn xor(self, other: Self) -> Self {
        match (self, other) {
            (Self::Zero, _) | (_, Self::Zero) => Self::Zero,
            (Self::Pos, Self::Pos) | (Self::Neg, Self::Neg) => Self::Neg,
            _ => Self::Pos,
        }
    }

    /// Digitwise `F₃` addition.
    #[inline(always)]
    pub const fn add3(self, other: Self) -> Self {
        match (self.f3() + other.f3()) % 3 {
            0 => Self::Zero,
            1 => Self::Pos,
            _ => Self::Neg,
        }
    }

    /// Digitwise `F₃` multiplication.
    #[inline(always)]
    pub const fn mul3(self, other: Self) -> Self {
        match (self.f3() * other.f3()) % 3 {
            0 => Self::Zero,
            1 => Self::Pos,
            _ => Self::Neg,
        }
    }
}

/// 81-lane balanced-trit word in two disjoint bitsets.
///
/// Invariant: `pos & neg == 0` and all bits outside the low 81 lanes are zero.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct TritWord {
    pos: u128,
    neg: u128,
}

impl Default for TritWord {
    fn default() -> Self {
        Self::ZERO
    }
}

impl TritWord {
    /// All lanes zero (`Unknown`).
    pub const ZERO: Self = Self { pos: 0, neg: 0 };

    /// Broadcast one scalar trit to all 81 lanes.
    pub const fn splat(value: Trit) -> Self {
        match value {
            Trit::Neg => Self {
                pos: 0,
                neg: LANE_MASK,
            },
            Trit::Zero => Self::ZERO,
            Trit::Pos => Self {
                pos: LANE_MASK,
                neg: 0,
            },
        }
    }

    /// Build a word from at most 81 digits; missing high lanes are zero.
    ///
    /// # Panics
    ///
    /// Panics if `lanes.len() > LANES`.
    pub fn from_slice(lanes: &[Trit]) -> Self {
        assert!(lanes.len() <= LANES, "TritWord has at most {LANES} lanes");
        let mut word = Self::ZERO;
        for (i, &value) in lanes.iter().enumerate() {
            match value {
                Trit::Neg => word.neg |= 1u128 << i,
                Trit::Zero => {}
                Trit::Pos => word.pos |= 1u128 << i,
            }
        }
        word
    }

    /// Expand all 81 lanes into an array.
    pub fn to_lanes(self) -> [Trit; LANES] {
        let mut lanes = [Trit::Zero; LANES];
        for (i, slot) in lanes.iter_mut().enumerate() {
            *slot = self.get(i);
        }
        lanes
    }

    /// Read one lane.
    ///
    /// # Panics
    ///
    /// Panics if `lane >= LANES`.
    #[inline(always)]
    pub fn get(self, lane: usize) -> Trit {
        assert!(lane < LANES, "lane {lane} out of range");
        let bit = 1u128 << lane;
        if self.pos & bit != 0 {
            Trit::Pos
        } else if self.neg & bit != 0 {
            Trit::Neg
        } else {
            Trit::Zero
        }
    }

    /// Check the two-bitset invariant (disjoint planes, no bits above 81).
    pub const fn is_valid(self) -> bool {
        (self.pos & self.neg) == 0 && ((self.pos | self.neg) & !LANE_MASK) == 0
    }

    /// Raw bitplanes `(pos, neg)`; valid words keep them disjoint inside the
    /// low 81 lanes. Used by host bridges and the binary baseline.
    pub const fn bits(self) -> (u128, u128) {
        (self.pos, self.neg)
    }

    /// Lane-wise native negation (balanced negation = K3 NOT).
    #[inline(always)]
    pub const fn neg(self) -> Self {
        Self {
            pos: self.neg,
            neg: self.pos,
        }
    }

    /// Lane-wise Kleene `AND`.
    #[inline(always)]
    pub const fn and(self, other: Self) -> Self {
        Self {
            pos: self.pos & other.pos,
            neg: (self.neg | other.neg) & LANE_MASK,
        }
    }

    /// Lane-wise Kleene `OR`.
    #[inline(always)]
    pub const fn or(self, other: Self) -> Self {
        Self {
            pos: (self.pos | other.pos) & LANE_MASK,
            neg: self.neg & other.neg,
        }
    }

    /// Lane-wise Kleene `XOR`.
    #[inline(always)]
    pub fn xor(self, other: Self) -> Self {
        let known = (self.pos | self.neg) & (other.pos | other.neg);
        let diff = (self.pos ^ other.pos) & LANE_MASK;
        Self {
            pos: known & diff,
            neg: known & (!diff) & LANE_MASK,
        }
    }

    /// Lane-wise `F₃` addition.
    #[inline(always)]
    pub fn add3(self, other: Self) -> Self {
        let az = (!(self.pos | self.neg)) & LANE_MASK;
        let bz = (!(other.pos | other.neg)) & LANE_MASK;
        let pos = ((self.neg & other.neg) | (self.pos & bz) | (az & other.pos)) & LANE_MASK;
        let neg = ((self.pos & other.pos) | (self.neg & bz) | (az & other.neg)) & LANE_MASK;
        Self { pos, neg }
    }

    /// Lane-wise `F₃` multiplication.
    #[inline(always)]
    pub fn mul3(self, other: Self) -> Self {
        let pos = ((self.pos & other.pos) | (self.neg & other.neg)) & LANE_MASK;
        let neg = ((self.pos & other.neg) | (self.neg & other.pos)) & LANE_MASK;
        Self { pos, neg }
    }

    /// Sum all 81 lanes in `F₃`, returning one scalar trit.
    #[inline(always)]
    pub fn sum3(self) -> Trit {
        let total = self.pos.count_ones() + 2 * self.neg.count_ones();
        match total % 3 {
            0 => Trit::Zero,
            1 => Trit::Pos,
            _ => Trit::Neg,
        }
    }

    /// `F₃` dot product of two 81-lane words, returning one scalar trit.
    #[inline(always)]
    pub fn dot3(self, other: Self) -> Trit {
        let pos = ((self.pos & other.pos) | (self.neg & other.neg)) & LANE_MASK;
        let neg = ((self.pos & other.neg) | (self.neg & other.pos)) & LANE_MASK;
        let total = pos.count_ones() + 2 * neg.count_ones();
        match total % 3 {
            0 => Trit::Zero,
            1 => Trit::Pos,
            _ => Trit::Neg,
        }
    }
}
