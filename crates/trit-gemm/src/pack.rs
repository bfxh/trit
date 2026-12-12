//! 双导轨位打包：行主序（给 A）与列主序（给 B）。
//!
//! 两种布局解决的是同一件事：**让一条点积只碰连续的字**。
//! A 按行打包，同一行的 `pos`/`neg` 落在连续的 `k/64` 个字里，逐行扫时被整段复用；
//! B 按列打包，第 `j` 列的 `k/64` 个字连续，内层循环顺序读。
//!
//! 边界补 0，不补 `+1`：0 对点积没有贡献，补 0 不需要在收尾时扣掉尾部。

use std::fmt;

/// 打包/矩阵乘的错误。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum GemmError {
    /// 元素个数与 `rows × cols` 对不上。
    Shape {
        /// 期望个数。
        expected: usize,
        /// 实际个数。
        got: usize,
    },
    /// 出现 `{-1, 0, +1}` 之外的元素。
    Value(i8),
    /// A 的列数与 B 的行数不一致。
    Mismatch {
        /// A 的列数（内积维）。
        k: usize,
        /// B 的行数。
        rows: usize,
    },
}

impl fmt::Display for GemmError {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Shape { expected, got } => {
                write!(formatter, "元素个数不对：期望 {expected}，实际 {got}")
            }
            Self::Value(value) => write!(formatter, "三值之外的元素：{value}"),
            Self::Mismatch { k, rows } => {
                write!(formatter, "内积维对不上：A 有 {k} 列，B 有 {rows} 行")
            }
        }
    }
}

impl std::error::Error for GemmError {}

/// 已打包的三值矩阵：每个 trit 2 bit（`pos` / `neg` 两张平面），64 trit 一个字。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PackedMatrix {
    rows: usize,
    cols: usize,
    words: usize,
    pos: Vec<u64>,
    neg: Vec<u64>,
}

impl PackedMatrix {
    /// 行数。
    #[must_use]
    pub fn rows(&self) -> usize {
        self.rows
    }

    /// 列数。
    #[must_use]
    pub fn cols(&self) -> usize {
        self.cols
    }

    /// 一条点积要扫多少个 64 位字。
    #[must_use]
    pub fn words(&self) -> usize {
        self.words
    }

    /// 第 `row` 行的导轨切片（行主序布局）。
    ///
    /// # Panics
    /// `row >= rows()`。
    #[must_use]
    pub fn row_words(&self, row: usize) -> (&[u64], &[u64]) {
        let base = row * self.words;
        (
            &self.pos[base..base + self.words],
            &self.neg[base..base + self.words],
        )
    }

    /// 第 `col` 列的导轨切片（列主序布局）。
    ///
    /// # Panics
    /// `col >= cols()`。
    #[must_use]
    pub fn col_words(&self, col: usize) -> (&[u64], &[u64]) {
        let base = col * self.words;
        (
            &self.pos[base..base + self.words],
            &self.neg[base..base + self.words],
        )
    }

    fn allocate(rows: usize, cols: usize, words: usize) -> Self {
        Self {
            rows,
            cols,
            words,
            pos: vec![0; rows.max(1) * words.max(1)],
            neg: vec![0; rows.max(1) * words.max(1)],
        }
    }

    fn set_bit(&mut self, word: usize, bit: u64, value: i8) {
        let mask = 1u64 << bit;
        if value > 0 {
            self.pos[word] |= mask;
        } else if value < 0 {
            self.neg[word] |= mask;
        }
    }
}

/// 行主序打包（给 A）：`values` 是 `rows × cols` 的行主序三值。
pub fn pack_rows(rows: usize, cols: usize, values: &[i8]) -> Result<PackedMatrix, GemmError> {
    expect_len(rows * cols, values.len())?;
    let words = cols.div_ceil(64);
    let mut packed = PackedMatrix::allocate(rows, cols, words);
    for row in 0..rows {
        for col in 0..cols {
            let value = values[row * cols + col];
            check_value(value)?;
            packed.set_bit(row * words + col / 64, (col % 64) as u64, value);
        }
    }
    Ok(packed)
}

/// 列主序打包（给 B）：输入仍是 `rows × cols` 的行主序三值，存成按列连续。
pub fn pack_cols(rows: usize, cols: usize, values: &[i8]) -> Result<PackedMatrix, GemmError> {
    expect_len(rows * cols, values.len())?;
    let words = rows.div_ceil(64);
    let mut packed = PackedMatrix::allocate(rows, cols, words);
    for col in 0..cols {
        for row in 0..rows {
            let value = values[row * cols + col];
            check_value(value)?;
            packed.set_bit(col * words + row / 64, (row % 64) as u64, value);
        }
    }
    Ok(packed)
}

fn expect_len(expected: usize, got: usize) -> Result<(), GemmError> {
    if expected == got {
        Ok(())
    } else {
        Err(GemmError::Shape { expected, got })
    }
}

fn check_value(value: i8) -> Result<(), GemmError> {
    if (-1..=1).contains(&value) {
        Ok(())
    } else {
        Err(GemmError::Value(value))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn row_and_col_layouts_agree_on_dots() {
        // 3×2 的 A 与 2×2 的 B 手工算：C = [[1·1+0·0, 1·0+0·(-1)], ...]
        let a = pack_rows(1, 3, &[1, 0, -1]).expect("合法");
        let b = pack_cols(3, 1, &[1, -1, 1]).expect("合法");
        let (ap, an) = a.row_words(0);
        let (bp, bn) = b.col_words(0);
        assert_eq!(ap.len(), 1);
        assert_eq!(an.len(), 1);
        assert_eq!(bp.len(), 1);
        assert_eq!(bn.len(), 1);
        // 1·1 + 0·(-1) + (-1)·1 = 0
        let matches = ((ap[0] & bp[0]) | (an[0] & bn[0])).count_ones();
        let mismatches = ((ap[0] & bn[0]) | (an[0] & bp[0])).count_ones();
        assert_eq!(i64::from(matches) - i64::from(mismatches), 0);
    }

    #[test]
    fn rejects_wrong_length_and_values() {
        assert_eq!(
            pack_rows(2, 2, &[0, 0, 0]),
            Err(GemmError::Shape {
                expected: 4,
                got: 3
            })
        );
        assert_eq!(pack_rows(1, 1, &[2]), Err(GemmError::Value(2)));
    }

    #[test]
    fn padding_bits_stay_zero() {
        let packed = pack_rows(1, 65, &[1; 65]).expect("合法");
        assert_eq!(packed.words(), 2);
        // 第 2 个字的最高位（第 64 个 trit 之后）必须是 0，否则尾部会静默参与点积。
        assert_eq!(packed.pos[1] >> 1, 0);
    }
}
