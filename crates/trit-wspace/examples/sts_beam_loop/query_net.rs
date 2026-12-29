//! query 网络的构造：tensor 名 `residual:<name>` 表示带残差跳连的层，
//! `residual_zero` 表示全零可训练残差层（初始为恒等，保持基线）。

use trit_wspace::safetensors;
use trit_wspace::{Layer, Net};

/// 按逗号分隔的 tensor 名构造顺序多层网络；单层时与旧路径完全一致。
pub(crate) fn build_query_net(safetensors_path: &str, query_spec: &str) -> (Net, usize) {
    let mut layers = Vec::new();
    let mut dim = 0usize;
    for raw in query_spec
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        if raw == "residual_zero" {
            assert!(dim > 0, "residual_zero 前必须先给出维度");
            layers.push(Layer::zeros(dim, dim).expect("residual zero").residual());
            continue;
        }
        let (name, residual) = raw
            .strip_prefix("residual:")
            .map_or((raw, false), |name| (name, true));
        let query = safetensors::read_tensor(safetensors_path, name).expect("query tensor");
        assert!(
            query.rows == query.cols && query.rows > 0,
            "query 必须为方阵"
        );
        if dim == 0 {
            dim = query.rows;
        } else {
            assert_eq!(query.rows, dim, "多层 query 维度必须一致");
        }
        let layer = query.to_layer().expect("ternary query");
        layers.push(if residual { layer.residual() } else { layer });
    }
    assert!(!layers.is_empty(), "至少需要一个 query 层");
    (Net::new(layers).expect("student net"), dim)
}

#[cfg(test)]
mod tests {
    use trit_wspace::{Layer, Net, Trit};

    fn identity_tail() -> Net {
        let l0 = Layer::new(2, 2, &[1, -1, 0, 1], &[0, 0]).expect("l0");
        let tail = Layer::zeros(2, 2).expect("tail").residual();
        Net::new(vec![l0, tail]).expect("net")
    }

    #[test]
    fn residual_zero_layer_is_identity_on_ternary_inputs() {
        let net = identity_tail();
        assert!(net.layers()[1].is_residual());
        for input in [
            vec![Trit::Pos, Trit::Pos],
            vec![Trit::Pos, Trit::Neg],
            vec![Trit::Neg, Trit::Pos],
            vec![Trit::Zero, Trit::Neg],
        ] {
            let out = net.forward(&input).expect("forward");
            let want: Vec<Trit> = {
                let l0 = &net.layers()[0];
                let mut v = Vec::new();
                for row in 0..2 {
                    let mut acc = 0i32;
                    for (col, x) in input.iter().enumerate() {
                        acc += i32::from(l0.trit(row, col).expect("trit").to_i8())
                            * i32::from(x.to_i8());
                    }
                    v.push(Trit::sign_of(acc));
                }
                v
            };
            assert_eq!(out, want);
        }
    }
}
