//! Host-side counterpart of `FitBounds` in `lean/TritFormal/WgslTiled.lean`.
//!
//! The `main_tiled` WGSL proof assumes u32 index arithmetic never wraps:
//!
//! ```text
//! p.m * p.n       < 2^32
//! p.m * p.words   < 2^32
//! p.n * p.words   < 2^32
//! p.words + 7     < 2^32
//! ```
//!
//! `Session::new` casts the host shape into `params = [m, n, words]` as u32 and
//! dispatches a grid computed in u32, so every caller must reject shapes that
//! violate these bounds *before* building buffers or pipelines. We also require
//! positive dimensions, `k <= i32::MAX` (the WGSL i32 accumulator must hold any
//! dot product, `|dot| <= k`), and a 31-column/row margin below u32::MAX so the
//! sibling register-blocked kernels' `workgroup_id * 16` base addresses stay in
//! u32 as well. The margin is stricter than Lean's `FitBounds`, never weaker.

use std::fmt;

use super::MatmulReport;
use super::inputs::Inputs;
use crate::TRITS_PER_WORD;

/// Checked shape fully validated for the u32-addressed ternary kernels.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct MatmulShape {
    pub m: u32,
    pub n: u32,
    pub words: u32,
    /// Packed A words: `m * words`.
    pub a_words: usize,
    /// Packed B words: `n * words`.
    pub b_words: usize,
    /// Output elements / oracle length: `m * n`.
    pub elems: usize,
    /// Logical MAC count: `m * n * k`.
    pub macs: usize,
    /// Dense A elements: `m * k`.
    pub a_elems: usize,
    /// Dense B elements: `k * n`.
    pub b_elems: usize,
}

/// Why a shape cannot be dispatched without u32/usize wrapping.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ShapeError {
    ZeroDimension(&'static str),
    KExceedsI32(usize),
    SideTooLarge(&'static str),
    IndexOverflow(&'static str),
    InputsMismatch(&'static str),
}

impl fmt::Display for ShapeError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::ZeroDimension(axis) => write!(f, "matmul dimension {axis} must be positive"),
            Self::KExceedsI32(k) => {
                write!(
                    f,
                    "k={k} exceeds i32::MAX; the i32 accumulator could overflow"
                )
            }
            Self::SideTooLarge(axis) => write!(
                f,
                "matmul side {axis} is too large for u32 tile-base arithmetic"
            ),
            Self::IndexOverflow(expr) => {
                write!(f, "matmul bound {expr} does not fit in u32")
            }
            Self::InputsMismatch(field) => {
                write!(f, "Inputs.{field} does not match the checked m/n/k shape")
            }
        }
    }
}

impl std::error::Error for ShapeError {}

/// The four no-wrap premises of `TritFormal.FitBounds`, plus `m/n/words` fit u32.
fn check_fit_bounds(m: u32, n: u32, words: u32) -> Result<(), ShapeError> {
    let limit = u64::from(u32::MAX);
    let pair = |a: u32, b: u32, expr: &'static str| -> Result<(), ShapeError> {
        if u64::from(a) * u64::from(b) > limit {
            Err(ShapeError::IndexOverflow(expr))
        } else {
            Ok(())
        }
    };
    pair(m, n, "m*n")?;
    pair(m, words, "m*words")?;
    pair(n, words, "n*words")?;
    // `words + 7 < 2^32` ⇔ `words + 7 <= u32::MAX`.
    if u64::from(words) + 7 > limit {
        return Err(ShapeError::IndexOverflow("words+7"));
    }
    Ok(())
}

impl MatmulShape {
    pub(crate) fn checked(m: usize, k: usize, n: usize) -> Self {
        Self::check(m, k, n).unwrap_or_else(|e| panic!("invalid matmul shape: {e}"))
    }

    /// Validate `m × k · k × n` before any buffer, index, or uniform is built.
    pub fn check(m: usize, k: usize, n: usize) -> Result<Self, ShapeError> {
        if m == 0 {
            return Err(ShapeError::ZeroDimension("m"));
        }
        if n == 0 {
            return Err(ShapeError::ZeroDimension("n"));
        }
        if k == 0 {
            return Err(ShapeError::ZeroDimension("k"));
        }
        if k > i32::MAX as usize {
            return Err(ShapeError::KExceedsI32(k));
        }
        let side_limit = u32::MAX - 31;
        let m_u32 = u32::try_from(m).map_err(|_| ShapeError::SideTooLarge("m"))?;
        let n_u32 = u32::try_from(n).map_err(|_| ShapeError::SideTooLarge("n"))?;
        if m_u32 > side_limit {
            return Err(ShapeError::SideTooLarge("m"));
        }
        if n_u32 > side_limit {
            return Err(ShapeError::SideTooLarge("n"));
        }
        let words = k.div_ceil(TRITS_PER_WORD);
        let words_u32 = u32::try_from(words).map_err(|_| ShapeError::IndexOverflow("words"))?;
        check_fit_bounds(m_u32, n_u32, words_u32)?;

        let a_words = usize::try_from(u64::from(m_u32) * u64::from(words_u32))
            .map_err(|_| ShapeError::IndexOverflow("m*words"))?;
        let b_words = usize::try_from(u64::from(n_u32) * u64::from(words_u32))
            .map_err(|_| ShapeError::IndexOverflow("n*words"))?;
        let elems = usize::try_from(u64::from(m_u32) * u64::from(n_u32))
            .map_err(|_| ShapeError::IndexOverflow("m*n"))?;
        let a_elems = m.checked_mul(k).ok_or(ShapeError::IndexOverflow("m*k"))?;
        let b_elems = k.checked_mul(n).ok_or(ShapeError::IndexOverflow("k*n"))?;
        let macs = elems
            .checked_mul(k)
            .ok_or(ShapeError::IndexOverflow("m*n*k"))?;

        Ok(Self {
            m: m_u32,
            n: n_u32,
            words: words_u32,
            a_words,
            b_words,
            elems,
            macs,
            a_elems,
            b_elems,
        })
    }

    /// Validate an existing [`Inputs`] including every packed/oracle/F32 length.
    pub fn from_inputs(inp: &Inputs) -> Result<Self, ShapeError> {
        let shape = Self::check(inp.m, inp.k, inp.n)?;
        if inp.words != shape.words as usize {
            return Err(ShapeError::InputsMismatch("words"));
        }
        if inp.a_pos.len() != shape.a_words || inp.a_neg.len() != shape.a_words {
            return Err(ShapeError::InputsMismatch("a_pos/a_neg"));
        }
        if inp.b_pos.len() != shape.b_words || inp.b_neg.len() != shape.b_words {
            return Err(ShapeError::InputsMismatch("b_pos/b_neg"));
        }
        if inp.expected.len() != shape.elems {
            return Err(ShapeError::InputsMismatch("expected"));
        }
        if inp.fa.len() != shape.a_elems.next_multiple_of(4) {
            return Err(ShapeError::InputsMismatch("fa"));
        }
        if inp.fb.len() != shape.b_elems.next_multiple_of(4) {
            return Err(ShapeError::InputsMismatch("fb"));
        }
        Ok(shape)
    }

    /// Exact uniform payload: `[m, n, words]`, never a truncating `as u32` cast.
    pub fn params(&self) -> [u32; 3] {
        [self.m, self.n, self.words]
    }
}

/// 跑一次 `m×k · k×n` 矩阵乘实验；没有可用 adapter 时返回 `None`。
///
/// 形状不满足 `main_tiled` 证明的 u32 不回绕约束时直接 panic；需要结构化错误
/// 请用 [`try_run`]。
pub fn run(m: usize, k: usize, n: usize) -> Option<MatmulReport> {
    try_run(m, k, n).unwrap_or_else(|e| panic!("invalid matmul shape: {e}"))
}

/// [`run`] 的可校验入口：在开设备、生成输入或构造 uniform 之前拒绝越界形状。
pub fn try_run(m: usize, k: usize, n: usize) -> Result<Option<MatmulReport>, ShapeError> {
    let shape = MatmulShape::check(m, k, n)?;
    Ok(pollster::block_on(super::run_async(m, k, n, shape)))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fit_bounds_matches_lean_boundaries() {
        // `m*n < 2^32`: u32::MAX passes, 2^32 fails.
        assert!(check_fit_bounds(65_535, 65_536, 1).is_ok());
        assert_eq!(
            check_fit_bounds(65_536, 65_536, 1),
            Err(ShapeError::IndexOverflow("m*n"))
        );
        // `m*words < 2^32` and `n*words < 2^32`.
        let w = 1u32 << 26;
        assert!(check_fit_bounds(63, 1, w).is_ok());
        assert_eq!(
            check_fit_bounds(64, 1, w),
            Err(ShapeError::IndexOverflow("m*words"))
        );
        assert!(check_fit_bounds(1, 63, w).is_ok());
        assert_eq!(
            check_fit_bounds(1, 64, w),
            Err(ShapeError::IndexOverflow("n*words"))
        );
        // `words + 7 < 2^32`: only seven below u32::MAX still fits.
        assert!(check_fit_bounds(1, 1, u32::MAX - 7).is_ok());
        assert_eq!(
            check_fit_bounds(1, 1, u32::MAX - 6),
            Err(ShapeError::IndexOverflow("words+7"))
        );
    }

    #[test]
    fn shape_check_converts_without_truncation() {
        let shape = MatmulShape::check(65_535, 1, 65_536).unwrap();
        assert_eq!(shape.params(), [65_535, 65_536, 1]);
        assert_eq!(shape.elems, 65_535 * 65_536);
        assert_eq!(shape.macs, 65_535 * 65_536);

        let shape = MatmulShape::check(33, 100, 17).unwrap();
        assert_eq!(shape.params(), [33, 17, 4]);
        assert_eq!(shape.a_words, 33 * 4);
        assert_eq!(shape.b_words, 17 * 4);
        assert_eq!(shape.a_elems, 33 * 100);
        assert_eq!(shape.b_elems, 100 * 17);
    }

    #[test]
    fn shape_check_rejects_each_unchecked_boundary() {
        assert_eq!(
            MatmulShape::check(0, 1, 1),
            Err(ShapeError::ZeroDimension("m"))
        );
        assert_eq!(
            MatmulShape::check(1, 1, 0),
            Err(ShapeError::ZeroDimension("n"))
        );
        assert_eq!(
            MatmulShape::check(1, 0, 1),
            Err(ShapeError::ZeroDimension("k"))
        );
        assert_eq!(
            MatmulShape::check(1, i32::MAX as usize + 1, 1),
            Err(ShapeError::KExceedsI32(i32::MAX as usize + 1))
        );
        assert_eq!(
            MatmulShape::check(u32::MAX as usize, 1, 1),
            Err(ShapeError::SideTooLarge("m"))
        );
        assert_eq!(
            MatmulShape::check(65_536, 1, 65_536),
            Err(ShapeError::IndexOverflow("m*n"))
        );
        // k = i32::MAX gives words = 2^26; 64 rows exactly hit 2^32 words.
        assert_eq!(
            MatmulShape::check(64, i32::MAX as usize, 1),
            Err(ShapeError::IndexOverflow("m*words"))
        );
        assert_eq!(
            MatmulShape::check(1, i32::MAX as usize, 64),
            Err(ShapeError::IndexOverflow("n*words"))
        );
        assert!(MatmulShape::check(63, i32::MAX as usize, 1).is_ok());
        assert!(MatmulShape::check(1, i32::MAX as usize, 63).is_ok());
    }
}
