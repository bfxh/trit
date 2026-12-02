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
    let expected = shape.rows * shape.cols;
    if values.len() != expected {
        return Err(Error::InputLen {
            expected,
            actual: values.len(),
        });
    }
    let need = shape.weights_len();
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
    let need = shape.table_len();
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
    for row in 0..shape.rows {
        let mut acc = 0.0f32;
        for group in 0..gpr {
            let index = row * gpr + group;
            let code = weights[index];
            if code as usize >= TRYTE_STATES {
                return Err(Error::InvalidWeightByte {
                    index,
                    byte: code,
                });
            }
            acc += tables[group * TRYTE_STATES + code as usize];
        }
        out[row] = acc;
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
    let need = shape.table_len();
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

        let mut sum = 0i32;
        for value in xv {
            sum = sum.saturating_add(value);
        }
        tables[base] = -sum;
        let mut pow = 1usize;
        for &xi in &xv {
            for code in 0..pow {
                let previous = tables[base + code];
                tables[base + code + pow] = previous.saturating_add(xi);
                tables[base + code + 2 * pow] =
                    previous.saturating_add(xi.saturating_mul(2));
            }
            pow *= 3;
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
    for row in 0..shape.rows {
        let mut acc = 0i64;
        for group in 0..gpr {
            let index = row * gpr + group;
            let code = weights[index];
            if code as usize >= TRYTE_STATES {
                return Err(Error::InvalidWeightByte {
                    index,
                    byte: code,
                });
            }
            acc += i64::from(tables[group * TRYTE_STATES + code as usize]);
        }
        out[row] = acc.clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32;
    }
    Ok(())
}

fn check_gemv_buffers(
    shape: &Shape,
    weights: &[u8],
    table_len: usize,
    out_len: usize,
) -> Result<(), Error> {
    let need_weights = shape.weights_len();
    if weights.len() < need_weights {
        return Err(Error::WeightLen {
            expected: need_weights,
            actual: weights.len(),
        });
    }
    if table_len < shape.table_len() {
        return Err(Error::ScratchLen {
            expected: shape.table_len(),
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
mod tests {
    use super::*;
    use trit_ops::TryteMatrix;

    fn reference(weights: &[i8], x: &[f32], shape: &Shape, out: &mut [f32]) {
        for row in 0..shape.rows {
            let mut acc = 0.0;
            for col in 0..shape.cols {
                acc += f32::from(weights[row * shape.cols + col]) * x[col];
            }
            out[row] = acc;
        }
    }

    #[test]
    fn pack_matches_trit_core() {
        let values: Vec<i8> = (0..18).map(|i| [1, -1, 0][i % 3]).collect();
        let shape = Shape::new(2, 9).unwrap();
        let mut packed = vec![0u8; shape.weights_len()];
        pack_rows_i8(&values, &shape, &mut packed).unwrap();

        let trits: Vec<Ternary> = values
            .iter()
            .map(|&v| match v {
                -1 => Ternary::False,
                0 => Ternary::Unknown,
                _ => Ternary::True,
            })
            .collect();
        let row0 = trit_core::pack::pack(&trits[..9]);
        let row1 = trit_core::pack::pack(&trits[9..]);
        assert_eq!(&packed[..shape.gpr()], &row0[..]);
        assert_eq!(&packed[shape.gpr()..], &row1[..]);
    }

    #[test]
    fn f32_gemv_matches_naive_and_tryte_matrix() {
        let shape = Shape::new(7, 23).unwrap();
        let mut weights = vec![0i8; shape.rows() * shape.cols()];
        let mut x = vec![0.0f32; shape.cols()];
        let mut state = 0x1234_5678u32;
        for value in &mut weights {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            *value = ((state >> 16) % 3) as i8 - 1;
        }
        for value in &mut x {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
        }

        let mut packed = vec![0u8; shape.weights_len()];
        pack_rows_i8(&weights, &shape, &mut packed).unwrap();

        let mut tables = vec![0.0f32; shape.table_len()];
        build_tables_f32(&shape, &x, &mut tables).unwrap();
        let mut got = vec![0.0f32; shape.rows()];
        gemv_f32(&shape, &packed, &tables, &mut got).unwrap();

        let mut expected = vec![0.0f32; shape.rows()];
        reference(&weights, &x, &shape, &mut expected);

        let rows: Vec<Vec<trit_ops::Trit>> = (0..shape.rows())
            .map(|r| {
                weights[r * shape.cols()..(r + 1) * shape.cols()]
                    .iter()
                    .map(|&v| trit_ops::Trit::new(v).unwrap())
                    .collect()
            })
            .collect();
        let matrix = TryteMatrix::from_rows(&rows, shape.cols());
        let mut tryte_out = vec![0.0f32; shape.rows()];
        matrix.gemv(&x, &mut tryte_out);

        for row in 0..shape.rows() {
            assert!((got[row] - expected[row]).abs() <= 1e-4, "row {row}");
            assert!((got[row] - tryte_out[row]).abs() <= 1e-5, "row {row} vs tryte");
        }
    }

    #[test]
    fn f32_384x384_matches_tryte_matrix() {
        let shape = Shape::new(384, 384).unwrap();
        let mut weights = vec![0i8; shape.rows() * shape.cols()];
        let mut x = vec![0.0f32; shape.cols()];
        let mut state = 0xdead_beefu32;
        for value in &mut weights {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            *value = ((state >> 16) % 3) as i8 - 1;
        }
        for value in &mut x {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
        }

        let mut packed = vec![0u8; shape.weights_len()];
        pack_rows_i8(&weights, &shape, &mut packed).unwrap();
        let mut tables = vec![0.0f32; shape.table_len()];
        build_tables_f32(&shape, &x, &mut tables).unwrap();
        let mut got = vec![0.0f32; shape.rows()];
        gemv_f32(&shape, &packed, &tables, &mut got).unwrap();

        let rows: Vec<Vec<trit_ops::Trit>> = (0..shape.rows())
            .map(|r| {
                weights[r * shape.cols()..(r + 1) * shape.cols()]
                    .iter()
                    .map(|&v| trit_ops::Trit::new(v).unwrap())
                    .collect()
            })
            .collect();
        let matrix = TryteMatrix::from_rows(&rows, shape.cols());
        let mut expected = vec![0.0f32; shape.rows()];
        matrix.gemv(&x, &mut expected);

        let mut max_abs = 0.0f32;
        for row in 0..shape.rows() {
            let diff = (got[row] - expected[row]).abs();
            if diff > max_abs {
                max_abs = diff;
            }
        }
        assert!(max_abs <= 1e-6, "384×384 与 TryteMatrix 差异过大：{max_abs}");
    }

    #[test]
    fn q16_gemv_matches_f32_reference() {
        let shape = Shape::new(5, 17).unwrap();
        let mut weights = vec![0i8; shape.rows() * shape.cols()];
        let mut x = vec![0.0f32; shape.cols()];
        let mut state = 0x9e37_79b9u32;
        for value in &mut weights {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            *value = ((state >> 16) % 3) as i8 - 1;
        }
        for value in &mut x {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
        }

        let mut packed = vec![0u8; shape.weights_len()];
        pack_rows_i8(&weights, &shape, &mut packed).unwrap();

        let x_q16: Vec<i32> = x
            .iter()
            .map(|&v| (v * 65_536.0).round() as i32)
            .collect();
        let mut tables = vec![0i32; shape.table_len()];
        build_tables_q16(&shape, &x_q16, &mut tables).unwrap();
        let mut got = vec![0i32; shape.rows()];
        gemv_q16(&shape, &packed, &tables, &mut got).unwrap();

        let mut expected = vec![0.0f32; shape.rows()];
        reference(&weights, &x, &shape, &mut expected);
        for row in 0..shape.rows() {
            let got_f32 = got[row] as f32 / 65_536.0;
            assert!((got_f32 - expected[row]).abs() <= 1e-3, "row {row}");
        }
    }
}
