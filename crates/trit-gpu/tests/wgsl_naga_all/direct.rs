use super::ShaderCase;
use naga::valid::Capabilities;

pub(super) const DIRECT: &[ShaderCase] = &[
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
];
