//! 多层 query 学生网络的构造与逐层输入激活（供坐标下降编辑使用）。
#[path = "query_net.rs"]
mod query_net;
#[path = "structural_common.rs"]
pub(crate) mod structural_common;
#[path = "structural_trits.rs"]
pub(crate) mod structural_trits;
pub(crate) use query_net::build_query_net;
use trit_wspace::{Net, Trit};

/// 计算给定句子在 `layer_idx` 层的三值输入激活（即前 `layer_idx` 层的输出）。
pub(crate) fn layer_inputs(net: &Net, sentences: &[Vec<Trit>], layer_idx: usize) -> Vec<Vec<i8>> {
    assert!(layer_idx < net.depth(), "layer index out of range");
    if layer_idx == 0 {
        return sentences
            .iter()
            .map(|row| row.iter().map(|trit| trit.to_i8()).collect())
            .collect();
    }
    let prefix = Net::new(net.layers()[..layer_idx].to_vec()).expect("prefix net");
    sentences
        .iter()
        .map(|sentence| {
            prefix
                .forward(sentence)
                .expect("forward")
                .iter()
                .map(|trit| trit.to_i8())
                .collect()
        })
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

    #[test]
    fn residual_prefix_matches_full_forward_with_identity_tail() {
        let l0 = Layer::new(2, 2, &[1, -1, 0, 1], &[0, 0]).expect("l0");
        let r = Layer::zeros(2, 2).expect("r").residual();
        let tail = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("tail");
        let net = Net::new(vec![l0, r, tail]).expect("net");
        let sentences = vec![vec![Trit::Pos, Trit::Neg], vec![Trit::Neg, Trit::Pos]];
        let prefix = layer_inputs(&net, &sentences, 2);
        let want: Vec<Vec<i8>> = sentences
            .iter()
            .map(|s| {
                net.forward(s)
                    .expect("forward")
                    .iter()
                    .map(|t| t.to_i8())
                    .collect()
            })
            .collect();
        assert_eq!(prefix, want);
    }
}
