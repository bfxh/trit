use super::{SHAPES, SLAB_EDGES, SLAB_PATTERNS, verify_cases, verify_slabs};
use Kernel::*;
use serde_json::json;
use trit_gpu::matmul::{
    Inputs,
    mask2::{Kernel, TrialDevice, arith::ARITH_KERNELS, stripe::Stripe},
};
const EDGES: [(usize, usize, usize); 6] = [
    (3, 31, 5),
    (7, 223, 15),
    (8, 256, 16),
    (9, 257, 17),
    (31, 993, 32),
    (32, 1057, 33),
];
fn choices(g: &TrialDevice) -> Vec<Kernel> {
    Stripe::ALL
        .into_iter()
        .filter(|s| !s.subgroup() || g.subgroups())
        .map(KStripe)
        .collect()
}
fn verify(g: &TrialDevice, k: &[Kernel]) -> Result<(), String> {
    verify_slabs(g, k)?;
    verify_cases(Some(g), k, &EDGES, &SLAB_PATTERNS)
}
pub(super) type PairTimes = (Vec<(Kernel, f64)>, Vec<f64>);
pub(super) fn run_block(
    g: &TrialDevice,
    inp: &Inputs,
    v: &[Kernel],
    block: usize,
    mirror: Option<bool>,
) -> Result<PairTimes, String> {
    let plan = g.plan(inp, v)?;
    let mut cells = [[None, None]; 5];
    let schedule = match mirror {
        None => "screen",
        Some(false) => "holdout-ab",
        Some(true) => "holdout-ba",
    };
    println!(
        "{}",
        json!({"event":"protocol","schedule":schedule,"block":block,"entries":v.iter().map(|k|k.entry()).collect::<Vec<_>>(),"m":inp.m,"k":inp.k,"n":inp.n,"macs":inp.m*inp.k*inp.n,"warmups":20,"rounds":5,"submits_per_sample":20,"clock":"host submit + blocking device poll","data":"Inputs::generate"})
    );
    let emit = |r: usize, pos: usize, k: Kernel, t: f64| {
        println!(
            "{}",
            json!({"event":"sample","block":block,"round":r+1,"position":pos+1,"entry":k.entry(),"ns_per_mac":t,"exact":true})
        );
        if mirror.is_some() {
            cells[r][usize::from(k == v[1])] = Some(t);
        }
    };
    let times = if let Some(rev) = mirror {
        plan.benchmark_pair(rev, emit)?
    } else {
        plan.benchmark(emit)?
    };
    for &(k, t) in &times {
        println!(
            "{}",
            json!({"event":"median","block":block,"entry":k.entry(),"ns_per_mac":t,"us_per_matmul":t*(inp.m*inp.n*inp.k) as f64/1000.0,"shared_bytes":k.shared_bytes()})
        );
    }
    let ds = if mirror.is_some() {
        cells
            .iter()
            .map(|v| 100. * (v[1].unwrap() / v[0].unwrap() - 1.))
            .collect()
    } else {
        vec![]
    };
    Ok((times, ds))
}
pub(super) fn run(g: &TrialDevice, mode: &str, target: bool) -> Result<(), String> {
    let burst = matches!(mode, "burst-suite" | "verify-burst" | "qualify-burst");
    let new = if burst {
        Stripe::BURSTS.into_iter().map(KStripe).collect()
    } else {
        choices(g)
    };
    let quad_edges = [(5, 97, 7), (5, 128, 9), (5, 129, 7), (31, 385, 35)];
    println!(
        "{}",
        json!({"event":"stripe_features","subgroup_enabled":g.subgroups(),"entries":new.iter().map(|k|k.entry()).collect::<Vec<_>>(),"portable_entries":[Stripe::Solo.entry(),Stripe::Lds8.entry()]})
    );
    if mode != "stripe-all" {
        verify(g, &new)?;
        if burst {
            verify_cases(Some(g), &new, &quad_edges, &SLAB_PATTERNS)?;
        }
    }
    if matches!(
        mode,
        "verify-stripe" | "verify-stripe-portable" | "verify-burst"
    ) {
        return Ok(());
    }
    let mut kernels = vec![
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
    kernels.extend(ARITH_KERNELS);
    if burst {
        kernels.extend(choices(g));
    }
    kernels.extend(&new);
    let inp = Inputs::generate(512, 4096, 512);
    let (broad, _) = run_block(g, &inp, &kernels, 0, None)?;
    let best = |test: bool| {
        broad
            .iter()
            .copied()
            .filter(|(k, _)| new.contains(k) == test)
            .min_by(|a, b| a.1.total_cmp(&b.1))
            .unwrap()
    };
    let (old, to) = best(false);
    let (alt, ta) = best(true);
    println!(
        "{}",
        json!({"event":"screen","base":old.entry(),"candidate":alt.entry(),"base_ns_per_mac":to,"candidate_ns_per_mac":ta,"same_run_speedup":to/ta,"target_4060ti":target})
    );
    if mode == "stripe-all" {
        return Ok(());
    }
    // Freeze both winners before collecting any independent timing samples.
    let mut ds = vec![];
    let mut ts = vec![];
    for (i, mirror) in [false, true, true, false].into_iter().enumerate() {
        let (t, delta) = run_block(g, &inp, &[old, alt], i + 1, Some(mirror))?;
        ds.extend(delta);
        ts.push(t[1].1);
    }
    println!(
        "{}",
        json!({"event":if burst{"burst_complete"}else{"stripe_complete"},"full_matrix_checks":(SHAPES.len()+SLAB_EDGES.len()+EDGES.len()+if burst{quad_edges.len()}else{0})*SLAB_PATTERNS.len()*new.len(),"base":old.entry(),"candidate":alt.entry(),"pairs":ds.len(),"paired_median_time_change_percent":super::lab_core::median(&ds),"candidate_faster":ds.iter().filter(|x|**x<0.0).count(),"target_4060ti":target,"all_4_candidate_block_medians_below_0_129ps":target.then(||ts.iter().all(|x|*x<0.000129))})
    );
    Ok(())
}
#[cfg(not(target_arch = "wasm32"))]
pub(super) fn ir() -> Result<(), String> {
    use wgpu::naga::{
        self as n, Statement as St,
        valid::{Capabilities, ValidationFlags, Validator},
    };
    fn count(block: &n::Block, counts: &mut [u32; 3]) {
        for st in block.iter() {
            match st {
                St::ControlBarrier(_) => counts[0] += 1,
                St::SubgroupGather { .. } => counts[1] += 1,
                St::SubgroupCollectiveOperation { .. } => counts[2] += 1,
                St::Block(b) => count(b, counts),
                St::If { accept, reject, .. } => {
                    count(accept, counts);
                    count(reject, counts);
                }
                St::Loop {
                    body, continuing, ..
                } => {
                    count(body, counts);
                    count(continuing, counts);
                }
                St::Switch { cases, .. } => {
                    for c in cases {
                        count(&c.body, counts);
                    }
                }
                _ => {}
            }
        }
    }
    for (k, words) in Stripe::ALL
        .into_iter()
        .map(|s| (s, 128))
        .chain(Stripe::BURSTS.into_iter().flat_map(|s| [(s, 128), (s, 3)]))
    {
        let src = k.wgsl_for(words);
        let mut m = n::front::wgsl::parse_str(src).map_err(|e| e.emit_to_string(src))?;
        let caps = if k.subgroup() {
            Capabilities::SUBGROUP
        } else {
            Capabilities::empty()
        };
        Validator::new(ValidationFlags::all(), caps)
            .validate(&m)
            .map_err(|e| e.to_string())?;
        m.entry_points.retain(|ep| ep.name == k.entry());
        if m.entry_points.len() != 1 {
            return Err("missing requested entry".into());
        }
        n::compact::compact(&mut m, n::compact::KeepUnused::No);
        Validator::new(ValidationFlags::all(), caps)
            .validate(&m)
            .map_err(|e| e.to_string())?;
        let mut shared = 0;
        let mut counts = [0; 3];
        let mut input_strides = vec![];
        for (_, g) in m.global_variables.iter() {
            if g.binding
                .as_ref()
                .is_some_and(|b| b.group == 0 && b.binding < 4)
            {
                match m.types[g.ty].inner {
                    n::TypeInner::Array { stride, .. } => input_strides.push(stride),
                    _ => return Err("unexpected storage type".into()),
                }
            }
        }
        let expected_stride = if k.burst() && words % 4 == 0 { 16 } else { 4 };
        if input_strides != vec![expected_stride; 4] {
            return Err(format!("{}: wrong packed input binding stride", k.entry()));
        }
        for (_, g) in m
            .global_variables
            .iter()
            .filter(|(_, g)| g.space == n::AddressSpace::WorkGroup)
        {
            match m.types[g.ty].inner {
                n::TypeInner::Array {
                    size: n::ArraySize::Constant(len),
                    stride,
                    ..
                } => shared += len.get() * stride,
                _ => return Err("non-array workgroup storage".into()),
            }
        }
        for (_, f) in m.functions.iter() {
            count(&f.body, &mut counts);
        }
        count(&m.entry_points[0].function.body, &mut counts);
        if m.entry_points[0].workgroup_size != [64, 1, 1]
            || shared != k.shared()
            || counts[0] != u32::from(k == Stripe::Lds8)
            || (counts[1] > 0) != (k == Stripe::Shuffle8)
            || (counts[2] > 0) != k.subgroup()
        {
            return Err(format!(
                "{}: resource/IR mismatch {:?} shared={shared}",
                k.entry(),
                counts
            ));
        }
        println!(
            "{}",
            json!({"event":"stripe_ir","entry":k.entry(),"input_binding_stride_bytes":expected_stride,"workgroup":[64,1,1],"shared_bytes":shared,"workgroup_barrier_sites":counts[0],"subgroup_gather_sites":counts[1],"subgroup_collective_sites_including_fallback":counts[2]})
        );
    }
    Ok(())
}
#[cfg(test)]
mod tests {
    #[test]
    fn shuffle_transpose_and_sum() {
        // Distinct (lane,output) values track both routing and inclusion.
        let mut data = std::array::from_fn::<_, 8, _>(|l| {
            std::array::from_fn::<_, 16, _>(|j| (l as i32 + 1) * (j as i32 + 3) - 27)
        });
        let orig = data;
        for mask in [4, 2, 1] {
            let prev = data;
            for l in 0..8 {
                for j in 0..16 {
                    let complete = (j & mask) == (l & mask);
                    if complete {
                        data[l][j] = prev[l][j] + prev[l ^ mask][j];
                    }
                }
            }
        }
        for (l, v) in data.iter().enumerate() {
            for j in [l, l + 8] {
                assert_eq!(v[j], orig.iter().map(|r| r[j]).sum::<i32>());
            }
        }
    }
    #[test]
    fn macrotiles_assigned_once_even_with_mixed_subgroup_sizes() {
        for widths in [
            vec![8; 8],
            vec![16; 4],
            vec![32; 2],
            vec![64],
            vec![4; 16],
            vec![26, 12, 9, 17],
        ] {
            let groups = widths.len();
            let mut seen = [0; 8];
            for (sg, active) in widths.into_iter().enumerate() {
                let cohorts = if [8, 16, 32, 64].contains(&active) {
                    active / 8
                } else {
                    1
                };
                let mut first = sg;
                while first < 8 {
                    for cluster in 0..cohorts {
                        let t = first + cluster * groups;
                        if t < 8 {
                            seen[t] += 1;
                        }
                    }
                    first += cohorts * groups;
                }
            }
            assert_eq!(seen, [1; 8]);
        }
    }
    #[cfg(not(target_arch = "wasm32"))]
    #[test]
    fn preflight_matches_live_ir() {
        super::ir().unwrap();
    }
    #[test]
    fn scratch_addresses_unique_and_per_scalar_instruction_bank_permutation() {
        let addr = |j: usize, t: usize| j * 64 + (t ^ (j & 7));
        let mut seen = [0u8; 1024];
        for warp in 0..2 {
            for j in 0..16 {
                let mut banks = [0; 32];
                for t in 32 * warp..32 * warp + 32 {
                    let a = addr(j, t);
                    banks[a % 32] += 1;
                    seen[a] += 1;
                }
                assert_eq!(banks, [1; 32]);
            }
            for q in 0..8 {
                for offset in [0, 8] {
                    let mut banks = [0; 32];
                    for t in 32 * warp..32 * warp + 32 {
                        let a = addr(offset + (t & 7), (t & !7) + q);
                        banks[a % 32] += 1;
                    }
                    assert_eq!(banks, [1; 32]);
                }
            }
        }
        assert_eq!(seen, [1; 1024]);
    }
}
