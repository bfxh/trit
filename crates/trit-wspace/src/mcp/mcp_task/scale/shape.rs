//! 数组型 λ 的长度校验：只依赖基座层形状，读入 `tuned` 前即可拒绝不匹配数组。

use serde_json::Value;

use super::precheck::raw;
use crate::net::Net;

pub(super) fn check(args: &Value, base: &Net, dims: &[(usize, usize)]) -> Result<(), String> {
    if let Some(layer_raw) = raw(args, "layer_lambdas")
        && layer_raw.len() != base.layers().len()
    {
        return Err(format!(
            "layer_lambdas 需要 {} 个（每层一个），得到 {}",
            base.layers().len(),
            layer_raw.len()
        ));
    }
    if let Some(row_raw) = raw(args, "row_lambdas") {
        let total: usize = dims.iter().map(|(rows, _)| *rows).sum();
        if row_raw.len() != total {
            return Err(format!(
                "row_lambdas 需要 {total} 个（每行一个），得到 {}",
                row_raw.len()
            ));
        }
    }
    if let Some(block_raw) = raw(args, "block_lambdas") {
        let block = super::block_size::check(args, true)?.ok_or("block_size 需要正整数")?;
        let total: usize = dims
            .iter()
            .map(|(rows, cols)| *rows * cols.div_ceil(block))
            .sum();
        if block_raw.len() != total {
            return Err(format!(
                "block_lambdas 需要 {total} 个（每块一个），得到 {}",
                block_raw.len()
            ));
        }
    }
    Ok(())
}
