//! Verification shape lists and plannable-kernel lists for the experiment
//! variants, kept out of the variant modules so those stay in budget.

use super::prefetch::Prefetch;
use super::reuse::Micro;
use super::stage::Stage;
use super::{Kernel, TrialDevice};

/// Stripe edge shapes on top of the shared matrix: tail blocks, non-word-aligned
/// K and non-square M/N in both directions.
pub const PREFETCH_EDGES: [(usize, usize, usize); 10] = [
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

/// Staging adds a chunk boundary the other paths do not have: words is
/// k.div_ceil(32) and each chunk covers 32 of them, so the interesting cases
/// are words equal to, just under and just over a multiple of the chunk.
pub const STAGE_EDGES: [(usize, usize, usize); 12] = [
    (3, 1, 5),
    (7, 33, 9),
    (5, 63, 7),
    (9, 65, 17),
    (31, 1023, 32),
    (32, 1025, 33),
    (33, 2047, 15),
    (17, 2049, 31),
    (35, 4095, 23),
    (31, 4097, 35),
    (5, 97, 7),
    (63, 4095, 63),
];

pub fn prefetch_kernels(g: &TrialDevice) -> Vec<Kernel> {
    Prefetch::ALL
        .into_iter()
        .filter(|d| !d.subgroup() || g.subgroups())
        .map(Kernel::Kpre)
        .collect()
}

pub fn stage_kernels(g: &TrialDevice) -> Vec<Kernel> {
    Stage::ALL
        .into_iter()
        .filter(|d| !d.subgroup() || g.subgroups())
        .map(Kernel::Kstg)
        .collect()
}

/// Extra shapes the split-K reuse variants are verified against.
const SPLIT_EDGES: [(usize, usize, usize); 3] =
    [(512, 2048, 512), (1024, 1024, 1024), (256, 4096, 256)];

/// Kernel list plus the extra shapes one verification mode checks.
pub type SweepCase = (Vec<Kernel>, &'static [(usize, usize, usize)]);

/// Kernels and extra shapes one full-matrix verification mode checks, or `None`
/// when the mode is not a verification mode at all.
pub fn sweep_case(mode: &str, g: &TrialDevice) -> Option<SweepCase> {
    match mode {
        "verify-prefetch" => Some((prefetch_kernels(g), &PREFETCH_EDGES)),
        "verify-stage" => Some((stage_kernels(g), &STAGE_EDGES)),
        "verify-reuse-split" => Some((Micro::SPLITS.map(Kernel::Direct).to_vec(), &SPLIT_EDGES)),
        _ => None,
    }
}
