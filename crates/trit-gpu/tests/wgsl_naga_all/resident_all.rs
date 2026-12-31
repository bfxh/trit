use super::ShaderCase;

const E: naga::valid::Capabilities = naga::valid::Capabilities::empty();

macro_rules! case {
    ($file:literal, $entries:expr) => {
        (
            $file,
            include_str!(concat!("../../src/", $file)),
            E,
            $entries,
        )
    };
}

#[rustfmt::skip]
pub(super) const D: &[ShaderCase] = &[
    case!("resident_attn.wgsl", &[("direct_attn_forward", [256, 1, 1])]),
    case!("resident_attn64.wgsl", &[("direct_attn_forward", [256, 1, 1])]),
    case!("resident_ln2_tok.wgsl", &[("ln2_tok", [64, 1, 1])]),
    case!("resident_ln2.wgsl", &[("ln2_fused", [64, 1, 1])]),
    case!("matmul_wf32_tiled64x32.wgsl", &[("main", [256, 1, 1])]),
    case!("resident_epilogue.wgsl", &[("main_epi", [256, 1, 1])]),
    case!("resident_qkv_epilogue.wgsl", &[("main_qkv", [256, 1, 1])]),
    case!("resident_w3_split.wgsl", &[("main_w3s", [256, 1, 1])]),
    case!("resident_w3_reduce.wgsl", &[("main_w3r", [256, 1, 1])]),
];
