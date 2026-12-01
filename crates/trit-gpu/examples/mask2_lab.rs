//! Separate, strict runner; does not change the historical `trit-gpu bench` schedule.
use Kernel::*;
use serde_json::json;
use trit_gpu::matmul::{
    Inputs,
    inputs::from_dense,
    mask2::{
        Kernel, SLAB_KERNELS, TrialDevice,
        arith::{ARITH_KERNELS, Formula},
    },
};
#[cfg(not(target_arch = "wasm32"))]
#[path = "mask2_lab/ir_audit.rs"]
mod ir_audit;

const SHAPES: [(usize, usize, usize); 5] = [
    (1, 1, 1),
    (17, 33, 31),
    (17, 4095, 31),
    (33, 2049, 35),
    (512, 4096, 512),
];
// Four timing points: the historical target, a shorter K, a smaller M/N, and
// a square 1024^3. All use k as a multiple of 1024, so this is a shape sweep,
// not a tail-case test.
const SHAPE_SWEEP: [(usize, usize, usize); 4] = [
    (512, 4096, 512),
    (256, 4096, 256),
    (512, 2048, 512),
    (1024, 1024, 1024),
];
// Real trit counts around one and two K16 slabs, including 15/16/17 and
// 31/32/33 packed words. Keep the previous runner's case list unchanged.
const SLAB_EDGES: [(usize, usize, usize); 7] = [
    (17, 480, 33),
    (17, 511, 33),
    (17, 512, 33),
    (17, 513, 33),
    (17, 992, 33),
    (17, 1024, 33),
    (17, 1025, 33),
];
const SLAB_PATTERNS: [&str; 6] = ["++", "--", "00", "+-", "random", "last"];
const PATTERNS: [&str; 5] = ["++", "--", "00", "+-", "random"];

fn inputs(m: usize, k: usize, n: usize, pattern: &str) -> Inputs {
    let (a, b) = match pattern {
        "++" => (1, 1),
        "--" => (-1, -1),
        "00" => (0, 0),
        "+-" => (1, -1),
        "random" => return Inputs::generate(m, k, n),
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
            return from_dense(m, k, n, &a, &b);
        }
        _ => unreachable!(),
    };
    from_dense(m, k, n, &vec![a; m * k], &vec![b; k * n])
}
fn verify(device: Option<&TrialDevice>, kinds: &[Kernel]) -> Result<(), String> {
    verify_cases(device, kinds, &SHAPES, &PATTERNS)
}
fn verify_slabs(g: &TrialDevice, kinds: &[Kernel]) -> Result<(), String> {
    verify_cases(Some(g), kinds, &SHAPES, &SLAB_PATTERNS)?;
    verify_cases(Some(g), kinds, &SLAB_EDGES, &SLAB_PATTERNS)
}
fn verify_cases(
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
                    println!(
                        "{}",
                        json!({"event":"exact","entry":v.entry(),"m":m,"k":k,"n":n,"data":pattern,"elements":got.len(),"mismatches":0})
                    );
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
fn measure_shapes(g: &TrialDevice, mode: &str, strict_rtx: bool) -> Result<(), String> {
    for (block, &(m, k, n)) in SHAPE_SWEEP.iter().enumerate() {
        measure(g, &Inputs::generate(m, k, n), mode, block + 1, strict_rtx)?;
    }
    Ok(())
}
fn measure(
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

fn main() -> Result<(), String> {
    let mut args = std::env::args().skip(1);
    let mode = args
        .next()
        .ok_or("use verify/verify-slabs/verify-k16/verify-arith; bench/bench-all/slab-ab/slab-ba/slab-all/arith-ab/arith-ba/arith-all/arith-suite; shape-ab/shape-ba; qualify-arith --rtx; arith-ir; arith-wgsl ENTRY; reg2/cpu; adapter: --rtx or --vulkan NAME")?;
    if mode == "arith-wgsl" {
        let entry = args
            .next()
            .ok_or("arith-wgsl needs a named arithmetic entry")?;
        if args.next().is_some() {
            return Err("unexpected argument".into());
        }
        let f = Formula::ALL
            .into_iter()
            .find(|f| f.entry() == entry)
            .ok_or("unknown arithmetic entry")?;
        print!("{}", f.wgsl());
        return Ok(());
    }
    if mode == "arith-ir" {
        if args.next().is_some() {
            return Err("arith-ir takes no arguments".into());
        }
        #[cfg(not(target_arch = "wasm32"))]
        {
            return ir_audit::run();
        }
        #[cfg(target_arch = "wasm32")]
        {
            return Err("the offline IR audit is native-only".into());
        }
    }
    let selector = args.next();
    if mode == "qualify-arith" && selector.as_deref() != Some("--rtx") {
        return Err("qualify-arith requires --rtx (no fallback); use arith-suite for a non-target experiment".into());
    }
    let name = match selector.as_deref() {
        None => None,
        Some("--rtx") => Some("4060 Ti".to_owned()),
        Some("--vulkan") => Some(
            args.next()
                .ok_or("--vulkan requires an adapter name substring")?,
        ),
        Some(other) => return Err(format!("unknown selector {other}")),
    };
    if args.next().is_some() {
        return Err("unexpected argument".into());
    }
    if mode == "cpu" {
        return verify(None, &[]);
    }
    let g = TrialDevice::open(name.as_deref())?;
    let i = g.info();
    let l = g.limits();
    if selector.as_deref() == Some("--rtx")
        && (i.vendor != 0x10de
            || i.device_type != wgpu::DeviceType::DiscreteGpu
            || i.backend != wgpu::Backend::Vulkan)
    {
        return Err(format!("refusing non-target adapter: {i:?}"));
    }
    println!(
        "{}",
        json!({"event":"device","adapter":i.name,"backend":format!("{:?}",i.backend),"type":format!("{:?}",i.device_type),"vendor":i.vendor,"device":i.device,"pci_bus_id":i.device_pci_bus_id,"driver":i.driver,"driver_info":i.driver_info,"subgroup_range":[i.subgroup_min_size,i.subgroup_max_size],"max_shared_bytes_per_wg":l.max_compute_workgroup_storage_size,"max_invocations_per_wg":l.max_compute_invocations_per_workgroup})
    );
    match &mode[..] {
        "verify" => verify(Some(&g), &[Mask2, Mask2Split2]),
        "reg2" => verify(Some(&g), &[Reg2]),
        "verify-slabs" => verify_slabs(&g, &SLAB_KERNELS),
        "verify-k16" => verify_slabs(&g, &[Mask2K16, Mask2K16Split2]),
        "verify-arith" => verify_slabs(&g, &ARITH_KERNELS),
        "bench" | "bench-all" | "slab-ab" | "slab-ba" | "slab-all" | "arith-ab" | "arith-ba"
        | "arith-all" => measure(
            &g,
            &Inputs::generate(512, 4096, 512),
            &mode,
            1,
            selector.as_deref() == Some("--rtx"),
        ),
        "shape-ab" | "shape-ba" => measure_shapes(&g, &mode, selector.as_deref() == Some("--rtx")),
        "arith-suite" | "qualify-arith" => {
            verify_slabs(&g, &ARITH_KERNELS)?;
            let inp = Inputs::generate(512, 4096, 512);
            for (i, schedule) in ["arith-ab", "arith-ba", "arith-ba", "arith-ab", "arith-all"]
                .into_iter()
                .enumerate()
            {
                measure(
                    &g,
                    &inp,
                    schedule,
                    i + 1,
                    selector.as_deref() == Some("--rtx"),
                )?;
            }
            println!(
                "{}",
                json!({"event":"suite_complete","suite":mode,"full_matrix_checks":(SHAPES.len()+SLAB_EDGES.len())*SLAB_PATTERNS.len()*ARITH_KERNELS.len(),"paired_blocks":4,"broad_blocks":1})
            );
            Ok(())
        }
        _ => Err(format!("unknown mode: {mode}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn shape_sweep_has_target_and_three_more() {
        assert_eq!(SHAPE_SWEEP.len(), 4);
        assert_eq!(SHAPE_SWEEP[0], (512, 4096, 512));
        assert!(SHAPE_SWEEP[1..].iter().all(|&(m, k, n)| m * n * k > 0));
    }
    #[test]
    #[ignore = "explicit adapter test; absence is an error, not a passing check"]
    fn all_arithmetic_cases() {
        verify_slabs(&TrialDevice::open(None).unwrap(), &ARITH_KERNELS).unwrap();
    }
    #[cfg(not(target_arch = "wasm32"))]
    #[test]
    fn four_arithmetic_entry_points_have_the_intended_live_ir() {
        ir_audit::run().unwrap();
    }
    #[test]
    #[ignore = "explicit adapter test; absence is an error, not a passing check"]
    fn all_slab_cases() {
        verify_slabs(&TrialDevice::open(None).unwrap(), &SLAB_KERNELS).unwrap();
    }
    #[test]
    #[ignore = "explicit adapter test; absence is an error, not a passing check"]
    fn all_required_cases() {
        verify(
            Some(&TrialDevice::open(None).unwrap()),
            &[Mask2, Mask2Split2],
        )
        .unwrap();
    }
}
