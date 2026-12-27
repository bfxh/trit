use super::ShaderCase;
use naga::valid::Capabilities;

pub(super) const TILED: &[ShaderCase] = &[(
    "attn_fused_tiled.wgsl",
    include_str!("../../src/attn_fused_tiled.wgsl"),
    Capabilities::empty(),
    &[("tiled_attn_forward", [256, 1, 1])],
)];
