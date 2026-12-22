//! CLI `task-scale` 的数组长度校验：只读基座形状，装载 `tuned` 前完成。

use crate::net::Net;

pub(super) fn check(
    base: &Net,
    dims: &[(usize, usize)],
    layer_lambdas: Option<&[f32]>,
    row_lambdas: Option<&[f32]>,
    block_lambdas: Option<&[f32]>,
    block_size: usize,
) -> Result<(), String> {
    if let Some(layer_lambdas) = layer_lambdas
        && layer_lambdas.len() != base.layers().len()
    {
        return Err(format!(
            "--layer-lambdas 需要 {} 个（每层一个），得到 {}",
            base.layers().len(),
            layer_lambdas.len()
        ));
    }
    if let Some(row_lambdas) = row_lambdas {
        let total: usize = dims.iter().map(|(rows, _)| *rows).sum();
        if row_lambdas.len() != total {
            return Err(format!(
                "--row-lambdas 需要 {total} 个（每行一个），得到 {}",
                row_lambdas.len()
            ));
        }
    }
    if let Some(block_lambdas) = block_lambdas {
        let total: usize = dims
            .iter()
            .map(|(rows, cols)| *rows * cols.div_ceil(block_size))
            .sum();
        if block_lambdas.len() != total {
            return Err(format!(
                "--block-lambdas 需要 {total} 个（每块一个），得到 {}",
                block_lambdas.len()
            ));
        }
    }
    Ok(())
}
