//! Full-matrix verification entry points for the sweep lab.

use serde_json::json;

use crate::colmap_lab::verify_set;
use trit_gpu::matmul::mask2::{
    Kernel::{self, Direct, Kpre},
    TrialDevice,
    prefetch::Prefetch,
    reuse::Micro,
};

const SPLIT_EDGES: [(usize, usize, usize); 3] =
    [(512, 2048, 512), (1024, 1024, 1024), (256, 4096, 256)];
// Stripe edge shapes on top of the shared matrix: tail blocks, non-word-aligned
// K and non-square M/N in both directions.
const PREFETCH_EDGES: [(usize, usize, usize); 10] = [
    (512, 2048, 512),
    (1024, 1024, 1024),
    (256, 4096, 256),
    (7, 223, 15),
    (9, 257, 17),
    (31, 993, 32),
    (32, 1057, 33),
    (5, 97, 7),
    (5, 129, 7),
    (31, 385, 35),
];

pub(super) fn prefetch_kernels(g: &TrialDevice) -> Vec<Kernel> {
    Prefetch::ALL
        .into_iter()
        .filter(|d| !d.subgroup() || g.subgroups())
        .map(Kpre)
        .collect()
}

pub(super) fn run(g: &TrialDevice, mode: &str) -> Result<(), String> {
    let (kinds, extra): (Vec<Kernel>, &[(usize, usize, usize)]) = if mode == "verify-prefetch" {
        (prefetch_kernels(g), &PREFETCH_EDGES)
    } else {
        (Micro::SPLITS.map(Direct).to_vec(), &SPLIT_EDGES)
    };
    let n = verify_set(g, &kinds, extra)?;
    println!(
        "{}",
        json!({"event":"verified","full_matrix_checks":n,"entries":kinds.iter().map(|k|k.entry()).collect::<Vec<_>>(),"subgroup_enabled":g.subgroups()})
    );
    Ok(())
}
