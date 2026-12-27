use super::ShaderCase;
use naga::valid::Capabilities;

pub(super) const D: &[ShaderCase] = &[
    (
        "resident_attn.wgsl",
        include_str!("../../src/resident_attn.wgsl"),
        Capabilities::empty(),
        &[("direct_attn_forward", [256, 1, 1])],
    ),
    (
        "resident_ln2.wgsl",
        include_str!("../../src/resident_ln2.wgsl"),
        Capabilities::empty(),
        &[("ln2_fused", [64, 1, 1])],
    ),
    (
        "matmul_wf32_tiled64x32.wgsl",
        include_str!("../../src/matmul_wf32_tiled64x32.wgsl"),
        Capabilities::empty(),
        &[("main", [256, 1, 1])],
    ),
    (
        "resident_epilogue.wgsl",
        include_str!("../../src/resident_epilogue.wgsl"),
        Capabilities::empty(),
        &[("main_epi", [256, 1, 1])],
    ),
    (
        "resident_qkv_epilogue.wgsl",
        include_str!("../../src/resident_qkv_epilogue.wgsl"),
        Capabilities::empty(),
        &[("main_qkv", [256, 1, 1])],
    ),
];
