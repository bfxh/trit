use crate::error::{Error, Result};
use crate::net::Net;
use crate::trit::Trit;

/// 按真实前向重放前 `layer` 层，返回该层输入（含残差跳连）。
pub(super) fn layer_input(net: &Net, input: &[Trit], layer: usize) -> Result<Vec<Trit>> {
    let pre = net.pre_activations(input)?;
    let mut current = input.to_vec();
    for prior in 0..layer {
        let prior_layer = net.layer(prior).ok_or(Error::OutOfBounds {
            layer: prior,
            row: 0,
            col: 0,
        })?;
        let pre = pre.get(prior).ok_or(Error::OutOfBounds {
            layer: prior,
            row: 0,
            col: 0,
        })?;
        let mut next: Vec<Trit> = pre.iter().map(|value| Trit::sign_of(*value)).collect();
        if prior_layer.is_residual() {
            if next.len() != current.len() {
                return Err(Error::Shape {
                    what: "residual",
                    expected: next.len(),
                    got: current.len(),
                });
            }
            for (slot, &skip) in next.iter_mut().zip(&current) {
                *slot = Trit::sign_of(i32::from(slot.to_i8()) + i32::from(skip.to_i8()));
            }
        }
        current = next;
    }
    Ok(current)
}
