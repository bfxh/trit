use super::ShaderCase;
use naga::valid::Capabilities;

const E: Capabilities = Capabilities::empty();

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

pub(super) const D: &[ShaderCase] = &[
    case!(
        "resident_attn.wgsl",
        &[("direct_attn_forward", [256, 1, 1])]
    ),
    case!("resident_ln2.wgsl", &[("ln2_fused", [64, 1, 1])]),
    case!("matmul_wf32_tiled64x32.wgsl", &[("main", [256, 1, 1])]),
    case!("resident_epilogue.wgsl", &[("main_epi", [256, 1, 1])]),
    case!("resident_qkv_epilogue.wgsl", &[("main_qkv", [256, 1, 1])]),
    case!("resident_w3_split.wgsl", &[("main_w3s", [256, 1, 1])]),
    case!("resident_w3_reduce.wgsl", &[("main_w3r", [256, 1, 1])]),
];
