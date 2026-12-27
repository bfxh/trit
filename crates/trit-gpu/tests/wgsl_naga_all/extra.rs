use super::ShaderCase;
use naga::valid::Capabilities;

/// 新增 WF32 融合/打包/统计 WGSL 的入口校验用例；由父模块的
/// `all_standalone_wgsl_modules_validate_without_gpu` 一起遍历，
/// `every_wgsl_file_is_validated_or_a_known_fragment` 也从这里取文件名。
pub(super) const EXTRA: &[ShaderCase] = &[
    (
        "wf32_packed.wgsl",
        include_str!("../../src/wf32_packed.wgsl"),
        Capabilities::empty(),
        &[("packed8", [64, 1, 1]), ("sparse_list", [64, 1, 1])],
    ),
    (
        "attn_fused.wgsl",
        include_str!("../../src/attn_fused.wgsl"),
        Capabilities::empty(),
        &[
            ("score_softmax", [64, 1, 1]),
            ("out_from_p", [64, 1, 1]),
            ("softmax_out", [64, 1, 1]),
        ],
    ),
    (
        "ln_proj.wgsl",
        include_str!("../../src/ln_proj.wgsl"),
        Capabilities::empty(),
        &[("ln_pack_fwd", [64, 1, 1])],
    ),
    (
        "train_block/window/loss_stats.wgsl",
        include_str!("../../src/train_block/window/loss_stats.wgsl"),
        Capabilities::empty(),
        &[("acc_loss", [1, 1, 1])],
    ),
];
