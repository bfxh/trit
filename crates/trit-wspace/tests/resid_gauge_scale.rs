//! 残差跳连下的 **scale 行为无关性**：`SetScale` 不改变三值前向。
//!
//! 与 `resid_gauge.rs` 里的结构规则反例互为对照：
//!
//! - `NegateRow` / `SwapAdjacentRow` 在跳连下**会**改变前向
//!   （Lean 侧 `SkipConn.skip_negate_row_breaks` / `resid2x2_negate_breaks`），
//!   所以 `GaugeRule::check` / `apply` 对残差层直接拒绝；
//! - `SetScale` 在跳连下**不会**改变前向——它只写 `Layer::scales`
//!   （`net.rs::set_scale`），而三值判决路径 `Layer::activate` 与
//!   `residual::skip`（`net/residual.rs`）**都不读 `scales`**。
//!
//! `resid_gauge.rs::set_scale_on_residual_layer_still_allowed` 已经钉住一个 2×2 的
//! 单点例子；本文件把它扩到**逐层改 scale**、**多个输入**与**f32 读数**三个维度。
//!
//! Lean 侧对应 `TritFormal.WSP.SkipConn` 的 `skip_act_scale_indep`（层级，零公理）/
//! `skipNet_forward_scale_indep`（网络级，公理面 `[propext]`）/
//! `resid2x2_setScale_anchor`（锚点），两边用同一张网、同一组数字。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::{Layer, Net, Trit};

/// 与 `resid_gauge.rs::net()` 同一张 2×2 跳连网：
/// 第 0 层 `w = [[1,0],[0,1]]`、`b = [1,0]`（带残差），第 1 层 `w = [[1,1],[1,-1]]`。
fn net() -> Net {
    let l0 = Layer::with_scales(2, 2, &[1, 0, 0, 1], &[1, 0], vec![1.0, 1.0])
        .expect("2×2")
        .residual();
    let l1 = Layer::with_scales(2, 2, &[1, 1, 1, -1], &[0, 0], vec![1.0, 1.0]).expect("2×2");
    Net::new(vec![l0, l1]).expect("两层")
}

#[test]
fn set_scale_on_every_layer_preserves_forward() {
    // 逐层改 scale（每层每行都改），三值前向逐点不变。
    let base = net();
    let mut scaled = base.clone();
    for layer in 0..base.depth() {
        for row in 0..base.layer(layer).expect("层").rows() {
            GaugeRule::SetScale {
                layer,
                row,
                value: 2.5,
            }
            .apply(&mut scaled)
            .expect("跳连层改 scale 应允许");
        }
    }

    for x in [
        vec![Trit::Pos, Trit::Pos],
        vec![Trit::Neg, Trit::Pos],
        vec![Trit::Zero, Trit::Neg],
        vec![Trit::Zero, Trit::Zero],
    ] {
        assert_eq!(
            base.forward(&x).expect("前向"),
            scaled.forward(&x).expect("前向"),
            "逐层改 scale 不应改变前向（输入 {x:?}）"
        );
    }
}

#[test]
fn set_scale_really_changed_the_scales() {
    // 前一条只说「前向不变」；这条钉住「scale 确实改了」，避免变成空断言。
    let mut scaled = net();
    GaugeRule::SetScale {
        layer: 1,
        row: 0,
        value: 3.0,
    }
    .apply(&mut scaled)
    .expect("改 scale 应允许");
    assert_eq!(scaled.layer(1).expect("层").scale(0), Some(3.0));
}

#[test]
fn set_scale_changes_output_layer_f32_readout_only() {
    // scale 不是完全的自由度：它进 `Net::readout` 的 f32 读数。
    // 这条钉住「行为无关」说的是**三值前向**，不是「读数也不变」。
    //
    // 隐藏层的 scale 对 `readout` 无影响（隐藏层走三值 `activate`，幅值被 `sign_f32`
    // 丢弃）；输出层的 scale 才进读数。
    let base = net();
    let base_readout = base.readout(&[1.0, 1.0]).expect("读数");

    let mut hidden_scaled = base.clone();
    GaugeRule::SetScale {
        layer: 0,
        row: 0,
        value: 99.0,
    }
    .apply(&mut hidden_scaled)
    .expect("改隐藏层 scale 应允许");
    assert_eq!(
        hidden_scaled.readout(&[1.0, 1.0]).expect("读数"),
        base_readout,
        "隐藏层 scale 不进 f32 读数"
    );

    let mut out_scaled = base.clone();
    GaugeRule::SetScale {
        layer: 1,
        row: 0,
        value: 2.0,
    }
    .apply(&mut out_scaled)
    .expect("改输出层 scale 应允许");
    assert_ne!(
        out_scaled.readout(&[1.0, 1.0]).expect("读数"),
        base_readout,
        "输出层 scale 应改变 f32 读数"
    );
}
