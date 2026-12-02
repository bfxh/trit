//! Separate, strict runner; does not change the historical `trit-gpu bench` schedule.
use Kernel::*;
use serde_json::json;
use trit_gpu::matmul::{
    Inputs,
    mask2::{
        Kernel, SLAB_KERNELS, TrialDevice,
        arith::{ARITH_KERNELS, Formula},
    },
};
#[path = "mask2_lab/colmap_lab.rs"]
mod colmap_lab;
#[cfg(not(target_arch = "wasm32"))]
#[path = "mask2_lab/ir_audit.rs"]
mod ir_audit;
#[path = "mask2_lab/lab_core.rs"]
mod lab_core;
#[path = "mask2_lab/reuse_lab.rs"]
mod reuse_lab;
#[path = "mask2_lab/stripe_lab.rs"]
mod stripe_lab;
use lab_core::{
    SHAPES, SLAB_EDGES, SLAB_PATTERNS, measure, measure_shapes, verify, verify_cases, verify_slabs,
};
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
    if mode == "reuse-wgsl" {
        let e = args.next().ok_or("reuse-wgsl needs a named entry")?;
        if args.next().is_some() {
            return Err("unexpected argument".into());
        }
        let k = trit_gpu::matmul::mask2::reuse::Micro::ALL
            .into_iter()
            .find(|k| k.entry() == e)
            .ok_or("unknown reuse entry")?;
        print!("{}", k.wgsl());
        return Ok(());
    }
    if mode == "reuse-ir" {
        if args.next().is_some() {
            return Err("reuse-ir takes no args".into());
        }
        #[cfg(not(target_arch = "wasm32"))]
        {
            return reuse_lab::ir();
        }
        #[cfg(target_arch = "wasm32")]
        {
            return Err("native-only IR".into());
        }
    }
    if mode == "colmap-wgsl" {
        let e = args.next().ok_or("colmap-wgsl needs a named entry")?;
        if args.next().is_some() {
            return Err("unexpected argument".into());
        }
        let p = trit_gpu::matmul::mask2::colmap::Panel::ALL
            .into_iter()
            .find(|p| p.entry() == e)
            .ok_or("unknown panel entry")?;
        print!("{}", p.wgsl());
        return Ok(());
    }
    if mode == "colmap-ir" {
        if args.next().is_some() {
            return Err("colmap-ir takes no arguments".into());
        }
        #[cfg(not(target_arch = "wasm32"))]
        {
            return colmap_lab::ir();
        }
        #[cfg(target_arch = "wasm32")]
        {
            return Err("colmap-ir is native-only".into());
        }
    }
    if mode == "stripe-ir" {
        if args.next().is_some() {
            return Err("stripe-ir takes no args".into());
        }
        #[cfg(not(target_arch = "wasm32"))]
        {
            return stripe_lab::ir();
        }
        #[cfg(target_arch = "wasm32")]
        {
            return Err("stripe-ir is native-only".into());
        }
    }
    if mode == "burst-wgsl" {
        let view = args.next().ok_or("use burst-wgsl vec4 or scalar")?;
        if args.next().is_some() {
            return Err("unexpected argument".into());
        }
        let n = match view.as_str() {
            "vec4" => 4,
            "scalar" => 3,
            _ => return Err("use vec4 or scalar".into()),
        };
        print!(
            "{}",
            trit_gpu::matmul::mask2::stripe::Stripe::BurstFold.wgsl_for(n)
        );
        return Ok(());
    }
    if mode == "stripe-wgsl" {
        let entry = args.next().ok_or("stripe-wgsl needs an entry")?;
        if args.next().is_some() {
            return Err("unexpected argument".into());
        }
        let s = trit_gpu::matmul::mask2::stripe::Stripe::ALL
            .into_iter()
            .find(|s| s.entry() == entry)
            .ok_or("unknown stripe entry")?;
        print!("{}", s.wgsl());
        return Ok(());
    }
    let duel = if mode == "confirm-duel" {
        Some((
            args.next().ok_or("confirm-duel BASE NEW")?,
            args.next().ok_or("confirm-duel BASE NEW")?,
        ))
    } else {
        None
    };
    let selector = args.next();
    if matches!(
        mode.as_str(),
        "qualify-stripe" | "qualify-burst" | "qualify-colmap" | "qualify-reuse"
    ) && selector.as_deref() != Some("--rtx")
    {
        return Err(format!("{mode} requires --rtx"));
    }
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
    let stripe = matches!(
        mode.as_str(),
        "verify-stripe"
            | "verify-stripe-portable"
            | "stripe-all"
            | "stripe-suite"
            | "qualify-stripe"
            | "burst-suite"
            | "verify-burst"
            | "qualify-burst"
    );
    let colmap = matches!(
        mode.as_str(),
        "verify-colmap"
            | "colmap-suite"
            | "qualify-colmap"
            | "colmap-repeat"
            | "colmap-strides"
            | "colmap-repeat2"
            | "colmap-repeat4"
    );
    let reuse = matches!(
        mode.as_str(),
        "reuse-suite" | "qualify-reuse" | "verify-reuse" | "confirm-duel"
    );
    let g = if (stripe && mode != "verify-stripe-portable")
        || (colmap && mode != "verify-colmap")
        || (reuse && mode != "verify-reuse")
    {
        TrialDevice::open_stripe(name.as_deref())?
    } else {
        TrialDevice::open(name.as_deref())?
    };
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
    if let Some((base, new)) = duel {
        return reuse_lab::confirm(&g, &base, &new, selector.as_deref() == Some("--rtx"));
    }
    if reuse {
        return reuse_lab::run(&g, &mode, selector.as_deref() == Some("--rtx"));
    }
    if colmap {
        return colmap_lab::run(&g, &mode, selector.as_deref() == Some("--rtx"));
    }
    if stripe {
        return stripe_lab::run(&g, &mode, selector.as_deref() == Some("--rtx"));
    }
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
    use super::lab_core::SHAPE_SWEEP;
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
