use super::{
    colmap_lab::{controls, series, verify_set},
    stripe_lab::run_block,
};
use serde_json::json;
use trit_gpu::matmul::{
    Inputs,
    mask2::{
        Kernel::{self, *},
        TrialDevice,
        colmap::Panel,
        reuse::Micro,
        stripe::Stripe,
    },
};
const SOLO: Kernel = KStripe(Stripe::Solo);
fn prior(g: &TrialDevice) -> Vec<Kernel> {
    let mut k = controls(g);
    k.extend(Panel::ALL.map(Col));
    k
}
pub(super) fn confirm(
    g: &TrialDevice,
    base: &str,
    candidate: &str,
    target: bool,
) -> Result<(), String> {
    let mut all = prior(g);
    all.extend(Micro::ALL.map(Direct));
    let find = |e: &str| {
        all.iter()
            .copied()
            .find(|k| k.entry() == e)
            .ok_or_else(|| format!("unknown or unsupported entry: {e}"))
    };
    let pair = [find(base)?, find(candidate)?];
    if pair[0] == pair[1] {
        return Err("distinct kernels required".into());
    }
    let inp = Inputs::generate(512, 4096, 512);
    series(
        g,
        &inp,
        "frozen_pair_in_fresh_process",
        1,
        pair,
        &[true, false, false, true],
        target,
    )?;
    println!(
        "{}",
        json!({"event":"duel_complete","base":base,"candidate":candidate,"subgroup_enabled":g.subgroups()})
    );
    Ok(())
}
pub(super) fn run(g: &TrialDevice, mode: &str, target: bool) -> Result<(), String> {
    let ks = Micro::ALL.map(Direct);
    let extra = [(63, 97, 65), (65, 257, 63), (65, 129, 64), (64, 4095, 65)];
    let n = verify_set(g, &ks, &extra)?;
    println!(
        "{}",
        json!({"event":"verified","full_matrix_checks":n,"subgroup_enabled":g.subgroups(),"new_entries_require_subgroup":false})
    );
    if mode == "verify-reuse" {
        return Ok(());
    }
    let mut all = prior(g);
    all.extend(ks);
    let inp = Inputs::generate(512, 4096, 512);
    let (broad, _) = run_block(g, &inp, &all, 0, None)?;
    let best = |new: bool| {
        broad
            .iter()
            .copied()
            .filter(|(k, _)| {
                if new {
                    matches!(k, Direct(Micro::R8C4 | Micro::R4C8 | Micro::R8C8))
                } else {
                    !matches!(k, Direct(_))
                }
            })
            .min_by(|a, b| a.1.total_cmp(&b.1))
            .unwrap()
    };
    let (win, t) = best(true);
    let (old, t0) = best(false);
    println!(
        "{}",
        json!({"event":"reuse_selection","best_wide":win.entry(),"fastest_prior":old.entry(),"screen_ratio_prior_over_new":t0/t,"reference":SOLO.entry(),"target_4060ti":target})
    );
    series(
        g,
        &inp,
        "winner_vs_solo",
        1,
        [SOLO, win],
        &[false, true, true, false],
        target,
    )?;
    series(
        g,
        &inp,
        "generated_aa",
        5,
        [SOLO, Direct(Micro::R4C4)],
        &[true, false],
        target,
    )?;
    series(
        g,
        &inp,
        "orientation_84_vs_48",
        7,
        [Direct(Micro::R4C8), Direct(Micro::R8C4)],
        &[false, true],
        target,
    )?;
    series(
        g,
        &inp,
        "winner_vs_matched_44",
        9,
        [Direct(Micro::R4C4), win],
        &[true, false],
        target,
    )?;
    if old != SOLO {
        series(
            g,
            &inp,
            "winner_vs_fastest_prior",
            11,
            [old, win],
            &[false, true, true, false],
            target,
        )?
    } else {
        println!(
            "{}",
            json!({"event":"already_measured","id":"winner_vs_fastest_prior","reuse":"winner_vs_solo"})
        );
    }
    println!("{}", json!({"event":"reuse_complete","mode":mode}));
    Ok(())
}
#[cfg(not(target_arch = "wasm32"))]
pub(super) fn ir() -> Result<(), String> {
    use wgpu::naga::{
        self as n, Expression as E, TypeInner as T,
        valid::{Capabilities, ValidationFlags, Validator},
    };
    for k in Micro::ALL {
        let src = k.wgsl();
        let mut m = n::front::wgsl::parse_str(src).map_err(|e| e.emit_to_string(src))?;
        let validate = |m: &n::Module| {
            Validator::new(ValidationFlags::all(), Capabilities::empty())
                .validate(m)
                .map_err(|e| e.to_string())
        };
        validate(&m)?;
        m.entry_points.retain(|e| e.name == k.entry());
        if m.entry_points.len() != 1 {
            return Err("entry missing".into());
        }
        n::compact::compact(&mut m, n::compact::KeepUnused::No);
        validate(&m)?;
        let (r, c) = k.dims();
        let f = &m.entry_points[0].function;
        let mut rails = [0usize; 4];
        let mut acc = 0usize;
        for (_, v) in f
            .local_variables
            .iter()
            .filter(|(_, v)| v.name.as_deref().is_some_and(|s| s.starts_with("acc")))
        {
            if !matches!(m.types[v.ty].inner,T::Vector{size:n::VectorSize::Quad,scalar} if scalar==n::Scalar::I32)
            {
                return Err("expected named vec4i accumulators".into());
            }
            acc += 4;
        }
        for (_, e) in f.expressions.iter() {
            if let E::Load { pointer } = e {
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
        }
        let pops = m
            .functions
            .iter()
            .flat_map(|(_, f)| f.expressions.iter())
            .filter(|(_, e)| {
                matches!(
                    e,
                    E::Math {
                        fun: n::MathFunction::CountOneBits,
                        ..
                    }
                )
            })
            .count();
        if rails != [r, r, c, c]
            || acc != r * c
            || pops != 2
            || m.entry_points[0].workgroup_size != [64, 1, 1]
            || m.global_variables
                .iter()
                .any(|(_, g)| g.space == n::AddressSpace::WorkGroup)
        {
            return Err(format!(
                "{} wrong resources: rails={rails:?} acc={acc} pops={pops}",
                k.entry()
            ));
        }
        let (x, y, z) = k.grid(512, 512);
        println!(
            "{}",
            json!({"event":"reuse_ir","entry":k.entry(),"micro":[r,c],"grid":[x,y,z],"shared_bytes":0,"accumulator_i32_components":acc,"reachable_vec4_popc_sites":pops,"u32_load_sites_per_rail":rails,"target_logical_input_bytes":(512/r)*(512/c)*128*4*(2*r+2*c)})
        );
    }
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn full_and_ragged_tiles_cover_all_outputs() {
        for k in Micro::ALL {
            let (r, c) = k.dims();
            for m in [1usize, 31, 32, 33, 63, 64, 65] {
                for n in [3usize, 31, 32, 33, 63, 64, 65] {
                    let (gx, gy, gz) = k.grid(m as u32, n as u32);
                    assert_eq!(gz, 1);
                    let mut hits = vec![0_u8; m * n];
                    for y in 0..gy as usize {
                        for x in 0..gx as usize {
                            for tid in 0..64 {
                                let r0 = (y * 8 + tid / 8) * r;
                                let c0 = (x * 8 + tid % 8) * c;
                                for i in r0..(r0 + r).min(m) {
                                    for j in c0..(c0 + c).min(n) {
                                        hits[i * n + j] += 1;
                                    }
                                }
                            }
                        }
                    }
                    assert!(hits.iter().all(|&v| v == 1));
                }
            }
        }
    }
    #[cfg(not(target_arch = "wasm32"))]
    #[test]
    fn wgsl_matches_declared_resources() {
        super::ir().unwrap();
    }
}
