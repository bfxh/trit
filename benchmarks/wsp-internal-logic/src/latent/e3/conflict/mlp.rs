//! E3 冲突实验的可配置深度三值 MLP：输入 4 维，隐藏层每层 sign STE，最后一层标量输出。
//!
//! 这是 4-bit 玩具夹具，不是 f32 大模型。

use trit_train::layer::{Adam, TernaryLinear};
use trit_train::quant::Ste;
use trit_wspace::net::{Layer, Net};

use crate::latent::util::{next_unit, uniform};

const LR: f32 = 0.005;
const SCALE0: f32 = 0.5;

#[derive(Clone)]
pub(super) struct Mlp {
    layers: Vec<TernaryLinear>,
}

impl Mlp {
    /// `widths = [输入维, 隐藏1, ..., 输出维]`，输出层固定 1 行。
    pub(super) fn new(widths: &[usize], seed: u64) -> Self {
        assert!(widths.len() >= 3, "至少一层隐藏");
        assert_eq!(widths.last(), Some(&1), "输出维必须为 1");
        let mut s = seed ^ 0xE3C0_2026;
        let mut layers = Vec::new();
        for pair in widths.windows(2) {
            let (cols, rows) = (pair[0], pair[1]);
            layers.push(TernaryLinear::new(
                rows,
                cols,
                |_, _| uniform(&mut s) as f32,
                Ste::Identity,
                LR,
                SCALE0,
            ));
        }
        Self { layers }
    }

    fn hidden(linear: &TernaryLinear, x: &[f32]) -> Vec<f32> {
        linear
            .forward(x)
            .into_iter()
            .map(|v| {
                if v > 0.0 {
                    1.0
                } else if v < 0.0 {
                    -1.0
                } else {
                    0.0
                }
            })
            .collect()
    }

    #[cfg(test)]
    pub(super) fn forward(&self, x: &[f32]) -> f32 {
        let mut h = x.to_vec();
        let last = self.layers.len() - 1;
        for layer in &self.layers[..last] {
            h = Self::hidden(layer, &h);
        }
        self.layers[last].forward(&h)[0]
    }

    /// QAT 训练：标签 `labels[index]` 为 ±1。
    pub(super) fn train(&mut self, inputs: &[[f32; 4]], labels: &[i8], epochs: usize) {
        assert_eq!(inputs.len(), labels.len());
        let mut opt_latent: Vec<Adam> = self
            .layers
            .iter()
            .map(|l| Adam::new(l.rows() * l.cols(), LR))
            .collect();
        let mut opt_scale: Vec<Adam> = self
            .layers
            .iter()
            .map(|l| Adam::new(l.rows(), 0.0))
            .collect();
        let mut order: Vec<usize> = (0..inputs.len()).collect();
        let mut shuffle = 0x9E37_79B9_u64 ^ (epochs as u64);
        for _ in 0..epochs {
            for i in (1..order.len()).rev() {
                let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
                order.swap(i, j);
            }
            for &idx in &order {
                let mut hs = vec![inputs[idx].to_vec()];
                let last = self.layers.len() - 1;
                for layer in &self.layers[..last] {
                    let h = Self::hidden(layer, hs.last().expect("input"));
                    hs.push(h);
                }
                let y = self.layers[last].forward(hs.last().expect("hidden"))[0];
                let mut grad = vec![y - f32::from(labels[idx])];
                for layer_idx in (0..self.layers.len()).rev() {
                    grad = self.layers[layer_idx].train_step_with_grad_adam(
                        &hs[layer_idx],
                        &grad,
                        &mut opt_latent[layer_idx],
                        &mut opt_scale[layer_idx],
                    );
                }
            }
        }
    }

    pub(super) fn to_net(&self) -> Net {
        let layers: Vec<Layer> = self
            .layers
            .iter()
            .map(|linear| {
                let flat: Vec<i8> = linear.quantized().into_iter().flatten().collect();
                Layer::with_scales(
                    linear.rows(),
                    linear.cols(),
                    &flat,
                    &vec![0i8; linear.rows()],
                    linear.scales().to_vec(),
                )
                .expect("layer")
            })
            .collect();
        Net::new(layers).expect("net")
    }

    #[cfg(test)]
    pub(super) fn hidden_widths(&self) -> Vec<usize> {
        self.layers[..self.layers.len() - 1]
            .iter()
            .map(|l| l.rows())
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn three_layer_forward_and_net_match_shapes() {
        let model = Mlp::new(&[4, 6, 5, 1], 7);
        let x = [1.0, -1.0, 1.0, -1.0];
        let y = model.forward(&x);
        assert!(y.is_finite());
        let net = model.to_net();
        assert_eq!(net.layers().len(), 3);
        assert_eq!(model.hidden_widths(), vec![6, 5]);
        assert_eq!(net.layers()[0].rows(), 6);
        assert_eq!(net.layers()[1].rows(), 5);
        assert_eq!(net.layers()[2].rows(), 1);
    }

    #[test]
    fn depth_two_and_three_are_clonable_and_trainable() {
        let inputs = [
            [1.0, 1.0, 1.0, 1.0],
            [1.0, -1.0, 1.0, -1.0],
            [-1.0, 1.0, -1.0, 1.0],
            [-1.0, -1.0, -1.0, -1.0],
        ];
        let labels = [1, -1, -1, 1];
        for widths in [&[4, 8, 1][..], &[4, 8, 6, 1][..]] {
            let mut model = Mlp::new(widths, 11);
            let clone = model.clone();
            model.train(&inputs, &labels, 20);
            let before = clone.forward(&inputs[0]);
            let after = model.forward(&inputs[0]);
            assert!(before.is_finite() && after.is_finite());
        }
    }
}
