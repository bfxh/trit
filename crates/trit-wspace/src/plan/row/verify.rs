use super::RowCheck;
use super::row_output;
use super::row_preactivation;
use crate::error::{Error, Result};
use crate::net::Layer;
use crate::trit::Trit;

/// 校验一组行记录是否与给定行权重 / 偏置一致且逐样本命中目标。
pub fn verify_row_checks(
    layer: &Layer,
    row: usize,
    weights: &[Trit],
    bias: Trit,
    checks: &[RowCheck],
) -> Result<bool> {
    if row >= layer.rows() {
        return Err(Error::OutOfBounds {
            layer: 0,
            row,
            col: 0,
        });
    }
    if weights.len() != layer.cols() {
        return Err(Error::Shape {
            what: "row weights",
            expected: layer.cols(),
            got: weights.len(),
        });
    }
    for check in checks {
        let pre = row_preactivation(layer, row, weights, bias, &check.input)?;
        if pre != check.preactivation {
            return Ok(false);
        }
        let output = row_output(layer, row, weights, bias, &check.input)?;
        if output != check.target {
            return Ok(false);
        }
    }
    Ok(true)
}
