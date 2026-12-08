//! SPIR-V for the two entries under test.
//!
//! The baseline is compiled from the repo's own WGSL by naga at run time, so it
//! is always exactly what `crates/trit-gpu` ships. The candidate is a
//! pre-compiled cooperative-matrix module, because naga 30 has no cooperative
//! matrix support and cannot emit or re-emit one.

use naga::back::spv;
use naga::front::wgsl;
use naga::valid::{Capabilities, ValidationFlags, Validator};
use trit_gpu::matmul::mask2::stripe::Stripe;

pub use crate::coopmat_words::COOPMAT_GEMM;

/// The candidate's tile geometry. These must match the `#define`s baked into
/// the pre-compiled module; `main` refuses a mismatch it can see (the declared
/// workgroup size) and the rest is checked by the full-matrix readback.
#[derive(Clone, Copy, Debug)]
pub struct Tile {
    pub bm: u32,
    pub bn: u32,
    pub sgr: u32,
    pub sgc: u32,
    /// Width of the N operand of one cooperative multiply-add: 8 selects the
    /// m16n8k32 shape, 16 the m16n16k32 one.
    pub tn: u32,
}

impl Tile {
    /// Chosen by measurement over 20 geometries: it is the fastest of them, and
    /// 2.5x slower than the baseline. See `README.md` for the sweep.
    pub const DEFAULT: Tile = Tile {
        bm: 32,
        bn: 32,
        sgr: 2,
        sgc: 2,
        tn: 16,
    };

    pub fn wgsize(self) -> u32 {
        self.sgr * self.sgc * 32
    }

    /// `As`/`Bs` (32 bytes per row and per column) + `arow`/`bcol` + the striped
    /// reduction partials + the edge-tile scratch (`es`).
    pub fn shared_bytes(self) -> u32 {
        (self.bm + self.bn) * 32
            + (self.bm + self.bn) * 4
            + (self.bm + self.bn) * 8 * 4
            + self.sgr * self.sgc * 16 * self.tn * 4
    }

    /// The candidate packs its tile grid into a 1-D dispatch: `by` selects the
    /// row block, `bx` the column block, with `by` the slow index.
    pub fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        (m.div_ceil(self.bm) * n.div_ceil(self.bn), 1, 1)
    }
}

pub fn baseline_grid(m: u32, n: u32) -> (u32, u32, u32) {
    Stripe::Shuffle8.grid(m, n)
}

pub fn baseline_wgsl() -> &'static str {
    Stripe::Shuffle8.wgsl_for(usize::MAX)
}

pub fn compile_wgsl(src: &str) -> Result<Vec<u32>, String> {
    let module = wgsl::parse_str(src).map_err(|e| format!("wgsl parse: {e}"))?;
    let info = Validator::new(ValidationFlags::all(), Capabilities::all())
        .validate(&module)
        .map_err(|e| format!("naga validate: {e}"))?;
    spv::write_vec(&module, &info, &spv::Options::default(), None)
        .map_err(|e| format!("naga spv write: {e}"))
}

/// Every `OpExecutionMode LocalSize` in a module. Used to refuse a pre-compiled
/// blob whose workgroup geometry drifted from the tile constants.
pub fn local_sizes(words: &[u32]) -> Vec<(u32, u32, u32)> {
    const OP_EXECUTION_MODE: u32 = 16;
    const EXEC_MODE_LOCAL_SIZE: u32 = 17;
    let mut out = Vec::new();
    let mut i = 5usize;
    while i < words.len() {
        let len = (words[i] >> 16) as usize;
        if len == 0 || i + len > words.len() {
            break;
        }
        if words[i] & 0xffff == OP_EXECUTION_MODE
            && len >= 6
            && words[i + 2] == EXEC_MODE_LOCAL_SIZE
        {
            out.push((words[i + 3], words[i + 4], words[i + 5]));
        }
        i += len;
    }
    out
}
