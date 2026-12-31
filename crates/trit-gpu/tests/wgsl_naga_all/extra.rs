use super::ShaderCase;
use naga::valid::Capabilities;

#[rustfmt::skip] macro_rules! c {
    ($f:literal, $e:expr) => {
        ($f, include_str!(concat!("../../src/", $f)), Capabilities::empty(), $e)
    };
}

#[rustfmt::skip] pub(super) const EXTRA: &[ShaderCase] = &[
    c!("wf32_packed.wgsl", &[("packed8", [64, 1, 1]), ("sparse_list", [64, 1, 1])]),
    c!("attn_fused.wgsl", &[("score_softmax", [64, 1, 1]), ("out_from_p", [64, 1, 1]), ("softmax_out", [64, 1, 1])]),
    c!("ln_proj.wgsl", &[("ln_pack_fwd", [64, 1, 1])]),
    c!("resident_ln1_vec.wgsl", &[("ln_pack_vec", [64, 1, 1])]),
    c!("resident_ln2_vec.wgsl", &[("ln2_vec", [64, 1, 1])]),
    c!("train_block/window/loss_stats.wgsl", &[("acc_loss", [1, 1, 1])]),
];
