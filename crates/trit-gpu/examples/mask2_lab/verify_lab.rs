//! Shared helpers for the sweep lab: the mode table the CLI dispatches on, the
//! kernel list entry names resolve against, and the full-matrix verification
//! entry points.

use serde_json::json;

use crate::colmap_lab::{controls, verify_set};
use trit_gpu::matmul::mask2::{
    Kernel::{self, Col, Direct},
    TrialDevice,
    colmap::Panel,
    reuse::Micro,
    verify::{prefetch_kernels, stage_kernels, sweep_case},
};

/// Modes `sweep_lab::run` owns; everything else falls through to the suites.
pub(crate) fn handles(mode: &str) -> bool {
    matches!(
        mode,
        "confirm-duel"
            | "confirm-sweep"
            | "confirm-sweep-all"
            | "verify-reuse-split"
            | "verify-prefetch"
            | "verify-stage"
    )
}

/// Every kernel this device can plan, so a sweep can name any entry.
pub(super) fn all_kernels(g: &TrialDevice) -> Vec<Kernel> {
    let mut all = controls(g);
    all.extend(Panel::ALL.map(Col));
    all.extend(Micro::ALL.into_iter().chain(Micro::SPLITS).map(Direct));
    all.extend(prefetch_kernels(g));
    all.extend(stage_kernels(g));
    all
}

pub(super) fn run(g: &TrialDevice, mode: &str) -> Result<(), String> {
    let (kinds, extra) = sweep_case(mode, g).ok_or_else(|| format!("not a verify mode: {mode}"))?;
    let n = verify_set(g, &kinds, extra)?;
    println!(
        "{}",
        json!({"event":"verified","full_matrix_checks":n,"entries":kinds.iter().map(|k|k.entry()).collect::<Vec<_>>(),"subgroup_enabled":g.subgroups()})
    );
    Ok(())
}
