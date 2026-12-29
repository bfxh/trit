//! 多层 query 学生网络的构造与逐层输入激活（供坐标下降编辑使用）。

use trit_wspace::safetensors;
use trit_wspace::{Net, Trit};

/// 按逗号分隔的 tensor 名构造顺序多层网络；单层时与旧路径完全一致。
pub(crate) fn build_query_net(safetensors_path: &str, query_spec: &str) -> (Net, usize) {
    let mut layers = Vec::new();
    let mut dim = 0usize;
    for name in query_spec
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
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
        layers.push(query.to_layer().expect("ternary query"));
    }
    assert!(!layers.is_empty(), "至少需要一个 query 层");
    (Net::new(layers).expect("student net"), dim)
}

/// 计算给定句子在 `layer_idx` 层的三值输入激活（即前 `layer_idx` 层的输出）。
pub(crate) fn layer_inputs(net: &Net, sentences: &[Vec<Trit>], layer_idx: usize) -> Vec<Vec<i8>> {
    assert!(layer_idx < net.depth(), "layer index out of range");
    let mut current = sentences.to_vec();
    for layer in net.layers().iter().take(layer_idx) {
        let mut next = Vec::with_capacity(current.len());
        for input in &current {
            let mut out = Vec::with_capacity(layer.rows());
            for row in 0..layer.rows() {
                let mut acc = i32::from(layer.bias_trit(row).expect("bias").to_i8());
                for (col, value) in input.iter().enumerate() {
                    let weight = layer.trit(row, col).expect("trit").to_i8();
                    acc += i32::from(weight) * i32::from(value.to_i8());
                }
                out.push(Trit::sign_of(acc));
            }
            next.push(out);
        }
        current = next;
    }
    current
        .iter()
        .map(|row| row.iter().map(|trit| trit.to_i8()).collect())
        .collect()
}

#[cfg(test)]
mod tests {
    use super::layer_inputs;
    use trit_wspace::{Layer, Net, Trit};

    #[test]
    fn layer_inputs_matches_full_forward_with_identity_tail() {
        let l0 = Layer::new(2, 2, &[1, -1, 0, 1], &[0, 0]).expect("l0");
        let l1 = Layer::new(2, 2, &[1, 1, -1, 0], &[0, 0]).expect("l1");
        let tail = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("tail");
        let net = Net::new(vec![l0, l1, tail]).expect("net");
        let sentences = vec![
            vec![Trit::Pos, Trit::Pos],
            vec![Trit::Pos, Trit::Neg],
            vec![Trit::Neg, Trit::Pos],
        ];
        let got = layer_inputs(&net, &sentences, 2);
        let want: Vec<Vec<i8>> = sentences
            .iter()
            .map(|sentence| {
                net.forward(sentence)
                    .expect("forward")
                    .iter()
                    .map(|trit| trit.to_i8())
                    .collect()
            })
            .collect();
        assert_eq!(got, want);
    }
}
