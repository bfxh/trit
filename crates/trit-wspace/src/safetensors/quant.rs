//! 行 absmean 三值化：先拒绝非有限权重/偏置；有限但绝对值求和溢出的行用 f64 均值兜底。

use crate::error::{Error, Result};

fn row_quantized(values: &[f32]) -> (Vec<i8>, f32) {
    let sum = values.iter().map(|value| value.abs()).sum::<f32>();
    let scale = if sum.is_finite() {
        sum / values.len() as f32
    } else {
        (values
            .iter()
            .map(|value| f64::from(value.abs()))
            .sum::<f64>()
            / values.len() as f64) as f32
    };
    if scale == 0.0 {
        (vec![0; values.len()], 0.0)
    } else {
        (trit_learn::quantize_with_scale(values, scale), scale)
    }
}

pub(super) fn layer_parts(
    values: &[f32],
    bias: Option<&[f32]>,
    rows: usize,
    cols: usize,
) -> Result<(Vec<i8>, Vec<f32>, Vec<i8>)> {
    let mut trits = Vec::with_capacity(values.len());
    let mut scales = Vec::with_capacity(rows);
    for row in 0..rows {
        let chunk = &values[row * cols..(row + 1) * cols];
        if let Some((col, value)) = chunk
            .iter()
            .enumerate()
            .find(|(_, value)| !value.is_finite())
        {
            return Err(Error::Wire(format!(
                "权重第 {row} 行第 {col} 列是 {value}（非有限值不能三值化）"
            )));
        }
        let (quantized, scale) = row_quantized(chunk);
        trits.extend_from_slice(&quantized);
        scales.push(if scale == 0.0 { 1.0 } else { scale });
    }
    let bias_trits: Vec<i8> = match bias {
        Some(values) => {
            if let Some((row, value)) = values
                .iter()
                .enumerate()
                .find(|(_, value)| !value.is_finite())
            {
                return Err(Error::Wire(format!(
                    "bias 第 {row} 个元素是 {value}（非有限值不能三值化）"
                )));
            }
            values
                .iter()
                .map(|value| {
                    if *value > 0.0 {
                        1
                    } else if *value < 0.0 {
                        -1
                    } else {
                        0
                    }
                })
                .collect()
        }
        None => vec![0; rows],
    };
    Ok((trits, scales, bias_trits))
}
