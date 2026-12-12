//! tryte GEMV：`3^5 = 243` 项查表，权重 5 trits/byte。
//!
//! 算法与 `trit-ops::TryteMatrix` 相同：每一组 5 个 trit 对应一张 243 项的表，
//! 表项是该组 5 个 trit 与激活 `x` 的加权和；GEMV 变成「按权重码查表 + 累加」。
//! 区别是本 crate 不分配：表、输出都由调用方给。

use crate::Error;
use trit_core::value::Ternary;

/// 一个字节能装几个 trit。
pub const TRITS_PER_BYTE: usize = 5;

/// 每个 tryte 的状态数：`3^5 = 243`。
pub const TRYTE_STATES: usize = 243;

/// 矩阵形状与每行 tryte 数。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Shape {
    rows: usize,
    cols: usize,
    gpr: usize,
}

impl Shape {
    /// 构造形状；行列都必须非零。
    pub fn new(rows: usize, cols: usize) -> Result<Self, Error> {
        if rows == 0 || cols == 0 {
            return Err(Error::ZeroDim);
        }
        Ok(Self {
            rows,
            cols,
            gpr: cols.div_ceil(TRITS_PER_BYTE),
        })
    }

    /// 行数。
    #[inline]
    pub const fn rows(&self) -> usize {
        self.rows
    }

    /// 列数。
    #[inline]
    pub const fn cols(&self) -> usize {
        self.cols
    }

    /// 每行 tryte 数（`ceil(cols / 5)`）。
    #[inline]
    pub const fn gpr(&self) -> usize {
        self.gpr
    }

    /// 打包后的权重字节数：`rows × gpr`。
    #[inline]
    pub const fn weights_len(&self) -> usize {
        self.rows * self.gpr
    }

    /// 一张 243 项表的总项数：`gpr × 243`。
    #[inline]
    pub const fn table_len(&self) -> usize {
        self.gpr * TRYTE_STATES
    }

    /// f32 表需要的字节数。
    #[inline]
    pub const fn table_bytes_f32(&self) -> usize {
        self.table_len() * core::mem::size_of::<f32>()
    }

    /// Q16.16 表需要的字节数。
    #[inline]
    pub const fn table_bytes_q16(&self) -> usize {
        self.table_len() * core::mem::size_of::<i32>()
    }
}

/// 把 `rows × cols` 的 `-1/0/+1` 权重按行打包成 5 trits/byte。
///
/// `values` 必须正好 `rows × cols` 个；每行独立补齐到 `gpr` 字节，
/// 补齐槽位是 `False`（线格式契约）。`out` 至少 `shape.weights_len()` 字节。
pub fn pack_rows_i8(values: &[i8], shape: &Shape, out: &mut [u8]) -> Result<(), Error> {
    let expected = shape.rows.checked_mul(shape.cols).ok_or(Error::InputLen {
        expected: usize::MAX,
        actual: values.len(),
    })?;
    if values.len() != expected {
        return Err(Error::InputLen {
            expected,
            actual: values.len(),
        });
    }
    let need = shape.rows.checked_mul(shape.gpr).ok_or(Error::WeightLen {
        expected: usize::MAX,
        actual: out.len(),
    })?;
    if out.len() < need {
        return Err(Error::WeightLen {
            expected: need,
            actual: out.len(),
        });
    }

    for (index, &value) in values.iter().enumerate() {
        if !(-1..=1).contains(&value) {
            return Err(Error::InvalidTrit { index, value });
        }
    }

    let cols = shape.cols;
    let gpr = shape.gpr;
    for row in 0..shape.rows {
        let row_values = &values[row * cols..(row + 1) * cols];
        for group in 0..gpr {
            let start = group * TRITS_PER_BYTE;
            let take = (cols - start).min(TRITS_PER_BYTE);
            let mut trits = [Ternary::False; TRITS_PER_BYTE];
            for (slot, &value) in row_values[start..start + take].iter().enumerate() {
                trits[slot] = match value {
                    -1 => Ternary::False,
                    0 => Ternary::Unknown,
                    1 => Ternary::True,
                    _ => unreachable!("已在上面的循环里校验过"),
                };
            }
            let mut byte = [0u8; 1];
            // 5 个 trit 恰好 1 字节，长度永远够，错误分支只是兜底。
            trit_core::pack::pack_into(&trits, &mut byte).map_err(|_| Error::WeightLen {
                expected: 1,
                actual: 0,
            })?;
            out[row * gpr + group] = byte[0];
        }
    }
    Ok(())
}

/// 建 f32 查表：`gpr × 243` 项，表只依赖 `x`，与行数无关。
pub fn build_tables_f32(shape: &Shape, x: &[f32], tables: &mut [f32]) -> Result<(), Error> {
    if x.len() != shape.cols {
        return Err(Error::InputLen {
            expected: shape.cols,
            actual: x.len(),
        });
    }
    let need = shape
        .gpr
        .checked_mul(TRYTE_STATES)
        .ok_or(Error::ScratchLen {
            expected: usize::MAX,
            actual: tables.len(),
        })?;
    if tables.len() < need {
        return Err(Error::ScratchLen {
            expected: need,
            actual: tables.len(),
        });
    }

    for group in 0..shape.gpr {
        let base = group * TRYTE_STATES;
        let start = group * TRITS_PER_BYTE;
        let take = (shape.cols - start).min(TRITS_PER_BYTE);

        let mut xv = [0.0f32; TRITS_PER_BYTE];
        xv[..take].copy_from_slice(&x[start..start + take]);

        tables[base] = -xv.iter().sum::<f32>();
        let mut pow = 1usize;
        for &xi in &xv {
            for code in 0..pow {
                let previous = tables[base + code];
                tables[base + code + pow] = previous + xi;
                tables[base + code + 2 * pow] = previous + 2.0 * xi;
            }
            pow *= 3;
        }
    }
    Ok(())
}

/// `out[r] = dot(weights[r], x)`，表由 [`build_tables_f32`] 预先生成。
pub fn gemv_f32(
    shape: &Shape,
    weights: &[u8],
    tables: &[f32],
    out: &mut [f32],
) -> Result<(), Error> {
    check_gemv_buffers(shape, weights, tables.len(), out.len())?;

    let gpr = shape.gpr;
    for (row, slot) in out.iter_mut().enumerate() {
        let mut acc = 0.0f32;
        for group in 0..gpr {
            let index = row * gpr + group;
            let code = weights[index];
            if code as usize >= TRYTE_STATES {
                return Err(Error::InvalidWeightByte { index, byte: code });
            }
            acc += tables[group * TRYTE_STATES + code as usize];
        }
        *slot = acc;
    }
    Ok(())
}

/// 建 Q16.16 查表；`x` 每个元素是 `real * 65536`。
pub fn build_tables_q16(shape: &Shape, x: &[i32], tables: &mut [i32]) -> Result<(), Error> {
    if x.len() != shape.cols {
        return Err(Error::InputLen {
            expected: shape.cols,
            actual: x.len(),
        });
    }
    let need = shape
        .gpr
        .checked_mul(TRYTE_STATES)
        .ok_or(Error::ScratchLen {
            expected: usize::MAX,
            actual: tables.len(),
        })?;
    if tables.len() < need {
        return Err(Error::ScratchLen {
            expected: need,
            actual: tables.len(),
        });
    }

    for group in 0..shape.gpr {
        let base = group * TRYTE_STATES;
        let start = group * TRITS_PER_BYTE;
        let take = (shape.cols - start).min(TRITS_PER_BYTE);

        let mut xv = [0i32; TRITS_PER_BYTE];
        xv[..take].copy_from_slice(&x[start..start + take]);

        let mut idx = base;
        for w4 in -1i64..=1 {
            let s4 = w4 * i64::from(xv[4]);
            for w3 in -1i64..=1 {
                let s3 = s4 + w3 * i64::from(xv[3]);
                for w2 in -1i64..=1 {
                    let s2 = s3 + w2 * i64::from(xv[2]);
                    for w1 in -1i64..=1 {
                        let s1 = s2 + w1 * i64::from(xv[1]);
                        for w0 in -1i64..=1 {
                            let exact = s1 + w0 * i64::from(xv[0]);
                            tables[idx] =
                                exact.clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32;
                            idx += 1;
                        }
                    }
                }
            }
        }
    }
    Ok(())
}

/// `out[r] = dot(weights[r], x)`，Q16.16 输入输出；累加用 i64 防溢出。
pub fn gemv_q16(
    shape: &Shape,
    weights: &[u8],
    tables: &[i32],
    out: &mut [i32],
) -> Result<(), Error> {
    check_gemv_buffers(shape, weights, tables.len(), out.len())?;

    let gpr = shape.gpr;
    for (row, slot) in out.iter_mut().enumerate() {
        let mut acc = 0i64;
        for group in 0..gpr {
            let index = row * gpr + group;
            let code = weights[index];
            if code as usize >= TRYTE_STATES {
                return Err(Error::InvalidWeightByte { index, byte: code });
            }
            acc += i64::from(tables[group * TRYTE_STATES + code as usize]);
        }
        *slot = acc.clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32;
    }
    Ok(())
}

fn check_gemv_buffers(
    shape: &Shape,
    weights: &[u8],
    table_len: usize,
    out_len: usize,
) -> Result<(), Error> {
    let need_weights = shape.rows.checked_mul(shape.gpr).ok_or(Error::WeightLen {
        expected: usize::MAX,
        actual: weights.len(),
    })?;
    if weights.len() < need_weights {
        return Err(Error::WeightLen {
            expected: need_weights,
            actual: weights.len(),
        });
    }
    let need_table = shape
        .gpr
        .checked_mul(TRYTE_STATES)
        .ok_or(Error::ScratchLen {
            expected: usize::MAX,
            actual: table_len,
        })?;
    if table_len < need_table {
        return Err(Error::ScratchLen {
            expected: need_table,
            actual: table_len,
        });
    }
    if out_len != shape.rows {
        return Err(Error::OutputLen {
            expected: shape.rows,
            actual: out_len,
        });
    }
    Ok(())
}

#[cfg(test)]
#[path = "gemv_tests.rs"]
mod tests;
