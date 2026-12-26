use super::ShaderCase;
use naga::valid::Capabilities;
pub(super) fn collect_wgsl(dir: &std::path::Path, root: &std::path::Path, out: &mut Vec<String>) {
    for entry in std::fs::read_dir(dir).expect("读取 WGSL 目录") {
        let entry = entry.expect("读取 WGSL 目录项");
        let path = entry.path();
        if path.is_dir() {
            collect_wgsl(&path, root, out);
        } else if path.extension().and_then(|e| e.to_str()) == Some("wgsl") {
            out.push(
                path.strip_prefix(root)
                    .expect("相对路径")
                    .to_string_lossy()
                    .replace('\\', "/"),
            );
        }
    }
}

pub(super) const TRAINING: &[ShaderCase] = &[
    (
        "adam.wgsl",
        include_str!("../../src/adam.wgsl"),
        Capabilities::empty(),
        &[("adam_step", [256, 1, 1]), ("adam_projection", [256, 1, 1])],
    ),
    (
        "attn_core.wgsl",
        include_str!("../../src/attn_core.wgsl"),
        Capabilities::empty(),
        &[
            ("scores", [64, 1, 1]),
            ("softmax", [32, 1, 1]),
            ("out", [64, 1, 1]),
            ("dp", [64, 1, 1]),
            ("dv", [64, 1, 1]),
            ("ds", [32, 1, 1]),
            ("dq", [64, 1, 1]),
            ("dk", [64, 1, 1]),
        ],
    ),
    (
        "block/training.wgsl",
        include_str!("../../src/block/training.wgsl"),
        Capabilities::empty(),
        &[
            ("project", [64, 1, 1]),
            ("reorder", [128, 1, 1]),
            ("mse", [256, 1, 1]),
        ],
    ),
    (
        "f32_gemm.wgsl",
        include_str!("../../src/f32_gemm.wgsl"),
        Capabilities::empty(),
        &[
            ("main", [64, 1, 1]),
            ("main_tiled", [16, 16, 1]),
            ("main_tile64", [16, 16, 1]),
        ],
    ),
    (
        "ln.wgsl",
        include_str!("../../src/ln.wgsl"),
        Capabilities::empty(),
        &[
            ("ln_fwd", [64, 1, 1]),
            ("ln_bwd_dx", [64, 1, 1]),
            ("ln_bwd_param", [64, 1, 1]),
        ],
    ),
    (
        "matmul_wf32_sparse.wgsl",
        include_str!("../../src/matmul_wf32_sparse.wgsl"),
        Capabilities::empty(),
        &[("main", [64, 1, 1])],
    ),
    (
        "quant.wgsl",
        include_str!("../../src/quant.wgsl"),
        Capabilities::empty(),
        &[
            ("main", [64, 1, 1]),
            ("main_t", [64, 1, 1]),
            ("main_dual", [64, 1, 1]),
        ],
    ),
    (
        "resident.wgsl",
        include_str!("../../src/resident.wgsl"),
        Capabilities::empty(),
        &[("main", [128, 1, 1])],
    ),
    (
        "row_scale.wgsl",
        include_str!("../../src/row_scale.wgsl"),
        Capabilities::empty(),
        &[("row_scale", [64, 1, 1])],
    ),
];
