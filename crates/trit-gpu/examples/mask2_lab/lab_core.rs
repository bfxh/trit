//! Shape lists and the strict verify/measure loops for `mask2_lab`.

use Kernel::*;
use serde_json::json;
use trit_gpu::matmul::{
    Inputs,
    mask2::{Kernel, SLAB_KERNELS, TrialDevice, arith::ARITH_KERNELS},
};

pub(super) const SHAPES: [(usize, usize, usize); 5] = [
    (1, 1, 1),
    (17, 33, 31),
    (17, 4095, 31),
    (33, 2049, 35),
    (512, 4096, 512),
];
pub(super) const SHAPE_SWEEP: [(usize, usize, usize); 4] = [
    (512, 4096, 512),
    (256, 4096, 256),
    (512, 2048, 512),
    (1024, 1024, 1024),
];
pub(super) const SLAB_EDGES: [(usize, usize, usize); 7] = [
    (17, 480, 33),
    (17, 511, 33),
    (17, 512, 33),
    (17, 513, 33),
    (17, 992, 33),
    (17, 1024, 33),
    (17, 1025, 33),
];
pub(super) const SLAB_PATTERNS: [&str; 6] = ["++", "--", "00", "+-", "random", "last"];
const PATTERNS: [&str; 5] = ["++", "--", "00", "+-", "random"];

pub(super) fn inputs(m: usize, k: usize, n: usize, pattern: &str) -> Inputs {
    let (a, b) = match pattern {
        "++" => (1, 1),
        "--" => (-1, -1),
        "00" => (0, 0),
        "+-" => (1, -1),
        "random" => return Inputs::generate(m, k, n),
        "col-id" => {
            // Column fingerprint: C[r,c] = (-1)^r * min(k,c+1).
            // Unlike a constant or periodic sign test this detects transposed
            // register components and lanes, not just missing writes.
            let a = (0..m * k)
                .map(|i| if (i / k).is_multiple_of(2) { 1 } else { -1 })
                .collect::<Vec<i32>>();
            let b = (0..k * n)
                .map(|i| i32::from(i / n <= i % n))
                .collect::<Vec<i32>>();
            return Inputs::from_dense(m, k, n, &a, &b);
        }
        "last" => {
            // Only k-1 can contribute, e.g. bit 0 in the one-word spill slab
            // at k=513. Vary signs and zeros across both output coordinates.
            let mut a = vec![0; m * k];
            let mut b = vec![0; k * n];
            for r in 0..m {
                a[r * k + k - 1] = [-1, 0, 1][r % 3];
            }
            for c in 0..n {
                b[(k - 1) * n + c] = [1, -1, 0, 1][c % 4];
            }
            return Inputs::from_dense(m, k, n, &a, &b);
        }
        _ => unreachable!(),
    };
    Inputs::from_dense(m, k, n, &vec![a; m * k], &vec![b; k * n])
}
pub(super) fn median(v: &[f64]) -> f64 {
    let mut v = v.to_vec();
    v.sort_by(f64::total_cmp);
    (v[(v.len() - 1) / 2] + v[v.len() / 2]) / 2.0
}
pub(super) fn verify(device: Option<&TrialDevice>, kinds: &[Kernel]) -> Result<(), String> {
    verify_cases(device, kinds, &SHAPES, &PATTERNS)
}
pub(super) fn verify_slabs(g: &TrialDevice, kinds: &[Kernel]) -> Result<(), String> {
    verify_cases(Some(g), kinds, &SHAPES, &SLAB_PATTERNS)?;
    verify_cases(Some(g), kinds, &SLAB_EDGES, &SLAB_PATTERNS)
}
pub(super) fn verify_cases(
    device: Option<&TrialDevice>,
    kinds: &[Kernel],
    shapes: &[(usize, usize, usize)],
    patterns: &[&str],
) -> Result<(), String> {
    for &(m, k, n) in shapes {
        for &pattern in patterns {
            let inp = inputs(m, k, n, pattern);
            if let Some(g) = device {
                let plan = g.plan(&inp, kinds)?;
                for &v in kinds {
                    let got = plan.run_checked(v)?;
                    let mut log = json!({"event":"exact","entry":v.entry(),"m":m,"k":k,"n":n,"data":pattern,"elements":got.len(),"mismatches":0});
                    if matches!(v,Kernel::KStripe(s) if s.burst()) {
                        log["input_load"] = json!(if inp.words.is_multiple_of(4) {
                            "vec4"
                        } else {
                            "guarded_scalar"
                        });
                    }
                    println!("{}", log);
                }
            } else {
                // The oracle itself is a usable computation, NOT evidence of a GPU pass.
                println!(
                    "{}",
                    json!({"event":"cpu_only","m":m,"k":k,"n":n,"data":pattern,"elements":inp.expected.len(),"first":inp.expected[0]})
                );
            }
        }
    }
    Ok(())
}
pub(super) fn measure_shapes(g: &TrialDevice, mode: &str, strict_rtx: bool) -> Result<(), String> {
    for (block, &(m, k, n)) in SHAPE_SWEEP.iter().enumerate() {
        measure(g, &Inputs::generate(m, k, n), mode, block + 1, strict_rtx)?;
    }
    Ok(())
}
pub(super) fn measure(
    g: &TrialDevice,
    inp: &Inputs,
    mode: &str,
    block: usize,
    strict_rtx: bool,
) -> Result<(), String> {
    let slab = mode == "slab-ab" || mode == "slab-ba";
    let arith = mode == "arith-ab" || mode == "arith-ba";
    let shape = mode == "shape-ab" || mode == "shape-ba";
    let mut v = if arith {
        ARITH_KERNELS.to_vec()
    } else if slab {
        SLAB_KERNELS.to_vec()
    } else if shape {
        vec![Mask2, Mask2K16, O2, Split4]
    } else {
        vec![Reg2, Reg4, O3, O2, Split4, Mask2, Mask2Split2]
    };
    if matches!(mode, "bench-all" | "slab-all" | "arith-all") {
        v.extend([Naive, Tiled]);
    }
    if matches!(mode, "slab-all" | "arith-all") {
        v.extend([Mask2K16, Mask2K16Split2]);
    }
    if mode == "arith-all" {
        v.extend(ARITH_KERNELS);
    }
    let macs = inp.m * inp.n * inp.k;
    let plan = g.plan(inp, &v)?;
    println!(
        "{}",
        json!({"event":"protocol","schedule":mode,"block":block,"entries":v.iter().map(|k|k.entry()).collect::<Vec<_>>(),"m":inp.m,"k":inp.k,"n":inp.n,"macs":macs,"warmups":20,"rounds":5,"submits_per_sample":20,"data":"Inputs::generate","clock":"host submit + blocking device poll"})
    );
    let emit = |r: usize, p: usize, k: Kernel, t: f64| {
        println!(
            "{}",
            json!({"event":"sample","block":block,"round":r+1,"position":p+1,"entry":k.entry(),"m":inp.m,"k":inp.k,"n":inp.n,"ns_per_mac":t,"exact":true})
        )
    };
    let times = if arith {
        plan.benchmark_arithmetic(mode == "arith-ba", emit)?
    } else if slab {
        plan.benchmark_slabs(mode == "slab-ba", emit)?
    } else {
        plan.benchmark_mirrored(mode == "shape-ba", emit)?
    };
    for &(k, t) in &times {
        println!(
            "{}",
            json!({"event":"median","block":block,"entry":k.entry(),"m":inp.m,"k":inp.k,"n":inp.n,"ns_per_mac":t,"ps_per_mac":t*1e3,"us_per_matmul":t*macs as f64/1e3,"shared_bytes":k.shared_bytes()})
        );
    }
    if mode == "arith-all" {
        let fastest = |new: bool| {
            times
                .iter()
                .copied()
                .filter(|(k, _)| matches!(k, Kernel::Calc(_)) == new)
                .min_by(|a, b| a.1.total_cmp(&b.1))
                .expect("broad trial includes both classes")
        };
        let (new, tn) = fastest(true);
        let (old, to) = fastest(false);
        // Deliberately not a record claim. A single five-sample run cannot
        // establish repeatability against the fastest observed control.
        println!(
            "{}",
            json!({"event":"screen","block":block,"candidate":new.entry(),"candidate_ns_per_mac":tn,"fastest_control":old.entry(),"control_ns_per_mac":to,"same_run_ratio_control_over_candidate":to/tn,"target_4060ti_vulkan_strict":strict_rtx,"below_historical_0_129ps":strict_rtx.then_some(tn<0.000129),"candidate_beats_controls_this_run":tn<to})
        );
    }
    Ok(())
}
