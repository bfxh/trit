//! Panel-width experiment: predeclared P8-vs-Solo4, template control, screen,
//! and a separate fresh-process repeat. No decisions from historical timings.
use super::{SHAPES, SLAB_EDGES, stripe_lab::run_block, verify_cases};
use serde_json::json;
use trit_gpu::matmul::{
    Inputs,
    mask2::{
        Kernel::{self, *},
        TrialDevice,
        arith::ARITH_KERNELS,
        colmap::Panel,
        stripe::Stripe,
    },
};
const SOLO: Kernel = KStripe(Stripe::Solo);
const TARGET: (usize, usize, usize) = (512, 4096, 512);
const EDGES: [(usize, usize, usize); 12] = [
    (3, 31, 5),
    (33, 33, 7),
    (32, 256, 8),
    (31, 257, 9),
    (33, 513, 15),
    (32, 511, 16),
    (35, 33, 23),
    (33, 127, 24),
    (34, 129, 25),
    (63, 4095, 63),
    (64, 4064, 64),
    (65, 4097, 65),
];
const PATS: [&str; 7] = ["++", "--", "00", "+-", "random", "last", "col-id"];
fn entrants() -> Vec<Kernel> {
    std::iter::once(SOLO).chain(Panel::ALL.map(Col)).collect()
}
pub(super) fn verify_set(
    g: &TrialDevice,
    kinds: &[Kernel],
    extra: &[(usize, usize, usize)],
) -> Result<usize, String> {
    for shapes in [&SHAPES[..], &SLAB_EDGES[..], &EDGES[..], extra] {
        verify_cases(Some(g), kinds, shapes, &PATS)?;
    }
    Ok((SHAPES.len() + SLAB_EDGES.len() + EDGES.len() + extra.len()) * PATS.len() * kinds.len())
}
fn verify(g: &TrialDevice) -> Result<usize, String> {
    verify_set(g, &entrants(), &[])
}
pub(super) fn controls(g: &TrialDevice) -> Vec<Kernel> {
    let mut v = vec![
        Reg2,
        Reg4,
        O3,
        O2,
        Split4,
        Mask2,
        Mask2Split2,
        Naive,
        Tiled,
        Mask2K16,
        Mask2K16Split2,
    ];
    v.extend(ARITH_KERNELS);
    v.extend(
        Stripe::ALL
            .into_iter()
            .filter(|s| !s.subgroup() || g.subgroups())
            .map(KStripe),
    );
    v.extend(Stripe::BURSTS.map(KStripe));
    v
}
fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(f64::total_cmp);
    (v[(v.len() - 1) / 2] + v[v.len() / 2]) / 2.0
}
pub(super) fn series(
    g: &TrialDevice,
    inp: &Inputs,
    id: &str,
    block0: usize,
    pair: [Kernel; 2],
    schedule: &[bool],
    target: bool,
) -> Result<(), String> {
    println!(
        "{}",
        json!({"event":"series_start","id":id,"first_block":block0,"nblocks":schedule.len(),"base":pair[0].entry(),"candidate":pair[1].entry(),"m":inp.m,"k":inp.k,"n":inp.n,"words":inp.words})
    );
    let mut ds = Vec::new();
    let mut times = Vec::new();
    for (i, &rev) in schedule.iter().enumerate() {
        let (m, d) = run_block(g, inp, &pair, block0 + i, Some(rev))?;
        ds.extend(d);
        times.push(m[1].1);
    }
    println!(
        "{}",
        json!({"event":"series_result","id":id,"base":pair[0].entry(),"candidate":pair[1].entry(),"base_first":ds.len()/2,"pairs":ds.len(),"wins":ds.iter().filter(|t|**t<0.0).count(),"median_paired_time_change_pct":median(ds),"strict_4060ti":target,"all_blocks_below_0_129ps":target.then(||times.iter().all(|t|*t<0.000129))})
    );
    Ok(())
}
pub(super) fn run(g: &TrialDevice, mode: &str, target: bool) -> Result<(), String> {
    let abba = [false, true, true, false];
    let baab = [true, false, false, true];
    let p8 = [SOLO, Col(Panel::P8)];
    println!(
        "{}",
        json!({"event":"colmap_design","mode":mode,"primary":[p8[0].entry(),p8[1].entry()],"aa":Panel::P1.entry(),"panels":[1,2,4,8],"target":[512,4096,512],"subgroup_enabled":g.subgroups(),"new_entries_require_subgroup":false,"gate":"advance only on two balanced target-shape series, each with >=15/20 wins and median time change <= -2%"})
    );
    if mode == "colmap-strides" {
        for (i, k) in [4064, 4095, 4097].into_iter().enumerate() {
            let inp = Inputs::generate(512, k, 512);
            series(
                g,
                &inp,
                "stride_probe",
                2 * i + 1,
                p8,
                if i % 2 == 0 {
                    &[false, true]
                } else {
                    &[true, false]
                },
                target,
            )?;
        }
        println!(
            "{}",
            json!({"event":"colmap_complete","mode":mode,"probe_shapes":3})
        );
        return Ok(());
    }
    if !mode.starts_with("colmap-repeat") {
        let n = verify(g)?;
        println!("{}", json!({"event":"verified","full_matrix_checks":n}));
        if mode == "verify-colmap" {
            return Ok(());
        }
    }
    let (m, k, n) = TARGET;
    let inp = Inputs::generate(m, k, n);
    if mode.starts_with("colmap-repeat") {
        let panel = match mode {
            "colmap-repeat2" => Panel::P2,
            "colmap-repeat4" => Panel::P4,
            _ => Panel::P8,
        };
        series(
            g,
            &inp,
            "fresh_process_repeat",
            1,
            [SOLO, Col(panel)],
            &baab,
            target,
        )?;
        println!("{}", json!({"event":"colmap_complete","mode":mode}));
        return Ok(());
    }
    let mut all = controls(g);
    all.extend(Panel::ALL.map(Col));
    let (broad, _) = run_block(g, &inp, &all, 0, None)?;
    // Select only for the secondary series. Never replace the primary opponent.
    let fastest = |new: bool| {
        broad
            .iter()
            .copied()
            .filter(|(k, _)| {
                if new {
                    matches!(k, Col(Panel::P2 | Panel::P4 | Panel::P8))
                } else {
                    !matches!(k, Col(_))
                }
            })
            .min_by(|a, b| a.1.total_cmp(&b.1))
            .unwrap()
    };
    let (base, t0) = fastest(false);
    let (best, t1) = fastest(true);
    println!(
        "{}",
        json!({"event":"selection","best_remap":best.entry(),"fastest_prior":base.entry(),"screen_ratio_prior_over_remap":t0/t1,"primary_unchanged":true,"strict_4060ti":target})
    );
    series(g, &inp, "primary", 1, p8, &abba, target)?;
    series(
        g,
        &inp,
        "aa",
        5,
        [SOLO, Col(Panel::P1)],
        &[true, false],
        target,
    )?;
    series(
        g,
        &inp,
        "matched",
        7,
        [Col(Panel::P1), Col(Panel::P8)],
        &[false, true],
        target,
    )?;
    if [base, best] != p8 {
        series(g, &inp, "screen_winners", 9, [base, best], &baab, target)?;
    } else {
        println!(
            "{}",
            json!({"event":"already_measured","id":"screen_winners","reuse":"primary"})
        );
    }
    println!("{}", json!({"event":"colmap_complete","mode":mode}));
    Ok(())
}
/// 32-lane, 32-byte-sector address model, first warp of a full aligned tile.
/// A logical scalar instruction only; no assumption about driver lowering or caches.
fn sectors(panel: u32, j: u32) -> (usize, usize) {
    use std::collections::BTreeSet;
    let mut b = BTreeSet::new();
    let mut c = BTreeSet::new();
    for lane in 0..32 {
        let x = lane % 8;
        let r = 4 * (lane / 8);
        let col = 4 * panel * (x / panel) + (x % panel) + j * panel;
        b.insert((col * 128) / 8);
        c.insert((512 * r + col) / 8);
    }
    (b.len(), c.len())
}
#[cfg(not(target_arch = "wasm32"))]
pub(super) fn ir() -> Result<(), String> {
    use wgpu::naga::{
        self as n, AddressSpace, Expression as E, MathFunction, TypeInner as T,
        valid::{Capabilities, ValidationFlags, Validator},
    };
    fn fragment<'a>(s: &'a str, start: &str, end: &str) -> Result<&'a str, String> {
        let (_, rest) = s
            .split_once(start)
            .ok_or_else(|| format!("missing {start}"))?;
        rest.split_once(end)
            .map(|(v, _)| v)
            .ok_or_else(|| format!("missing {end}"))
    }
    let golden = Stripe::Solo.wgsl();
    for kind in entrants() {
        let (src, panel) = match kind {
            Col(p) => (p.wgsl(), p.width()),
            _ => (golden, 1),
        };
        if fragment(src, "fn dot4(", "fn partial4(")?
            != fragment(golden, "fn dot4(", "fn partial4(")?
            || fragment(src, "    var s:Block;", "    return s;")?
                != fragment(golden, "    var s:Block;", "    return s;")?
        {
            return Err("arithmetic or K loop differs from Solo control".into());
        }
        let mut m = n::front::wgsl::parse_str(src).map_err(|e| e.emit_to_string(src))?;
        let validate = |m: &n::Module| {
            Validator::new(ValidationFlags::all(), Capabilities::empty())
                .validate(m)
                .map_err(|e| e.to_string())
        };
        validate(&m)?;
        m.entry_points.retain(|ep| ep.name == kind.entry());
        if m.entry_points.len() != 1 {
            return Err("no unique entry".into());
        }
        n::compact::compact(&mut m, n::compact::KeepUnused::No);
        let info = validate(&m)?;
        let mut rails = [0; 4];
        let mut pops = 0;
        let mut wg_vars = 0;
        for (_, g) in m.global_variables.iter() {
            if g.space == AddressSpace::WorkGroup {
                wg_vars += 1;
            }
        }
        for (fh, f) in m.functions.iter() {
            for (eh, e) in f.expressions.iter() {
                match e {
                    E::Math {
                        fun: MathFunction::CountOneBits,
                        ..
                    } => {
                        if f.name.as_deref() != Some("dot4")
                            || !matches!(info[fh][eh].ty.inner_with(&m.types),T::Vector{size:n::VectorSize::Quad,scalar} if *scalar==n::Scalar::U32)
                        {
                            return Err("unexpected POPC owner or type".into());
                        }
                        pops += 1;
                    }
                    E::Load { pointer } if f.name.as_deref() == Some("partial4") => {
                        let mut h = *pointer;
                        loop {
                            match f.expressions[h] {
                                E::Access { base, .. } | E::AccessIndex { base, .. } => h = base,
                                E::GlobalVariable(gh) => {
                                    if let Some(b) = &m.global_variables[gh].binding
                                        && b.group == 0
                                        && b.binding < 4
                                    {
                                        rails[b.binding as usize] += 1;
                                    }
                                    break;
                                }
                                _ => break,
                            }
                        }
                    }
                    _ => {}
                }
            }
        }
        if rails != [4; 4]
            || pops != 2
            || wg_vars != 0
            || m.entry_points[0].workgroup_size != [64, 1, 1]
        {
            return Err(format!(
                "{}: IR resource mismatch rails={rails:?} pops={pops} wg={wg_vars}",
                kind.entry()
            ));
        }
        let addr = std::array::from_fn::<_, 4, _>(|j| sectors(panel, j as u32));
        println!(
            "{}",
            json!({"event":"colmap_ir","entry":kind.entry(),"panel":panel,"hot_loop_text_identical_to_solo":true,"dot_text_identical_to_solo":true,"reachable_vec4_popc_sites":pops,"scalar_load_sites_per_rail":rails,"shared_bytes":0,"workgroup":[64,1,1],"address_model_warp32_sector32B_B_C_by_j":addr})
        );
    }
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn each_guarded_output_is_owned_once() {
        for p in Panel::ALL.map(|p| p.width() as usize) {
            for m in [1_usize, 17, 31, 32, 33, 65] {
                for n in 1_usize..=66 {
                    let mut seen = vec![0_u8; m * n];
                    for gy in 0..m.div_ceil(32) {
                        for gx in 0..n.div_ceil(32) {
                            for tid in 0..64 {
                                let x = tid % 8;
                                let base = 32 * gx + 4 * p * (x / p) + x % p;
                                for i in 0..4 {
                                    for j in 0..4 {
                                        let r = 32 * gy + 4 * (tid / 8) + i;
                                        let c = base + j * p;
                                        if r < m && c < n {
                                            seen[r * n + c] += 1;
                                        }
                                    }
                                }
                            }
                        }
                    }
                    assert!(seen.iter().all(|&v| v == 1), "p={p} m={m} n={n}");
                }
            }
        }
    }
    #[test]
    fn scalar_aligned_address_model() {
        for (p, c) in [(1, 16), (2, 16), (4, 8), (8, 4)] {
            for j in 0..4 {
                assert_eq!(sectors(p, j), (8, c));
            }
        }
    }
    #[test]
    fn fingerprint_agrees_with_unchanged_oracle() {
        let inp = crate::lab_core::inputs(33, 97, 65, "col-id");
        for (i, &v) in inp.expected.iter().enumerate() {
            assert_eq!(
                v,
                (1 + i % 65) as i64 * if (i / 65) % 2 == 0 { 1 } else { -1 }
            );
        }
    }
    #[cfg(not(target_arch = "wasm32"))]
    #[test]
    fn matched_live_loop_and_bindings() {
        super::ir().unwrap();
    }
}
