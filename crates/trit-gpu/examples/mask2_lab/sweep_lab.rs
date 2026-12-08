//! Shape-explicit confirmation for the direct-tile experiments.
//!
//! `confirm-duel` keeps its frozen 512×4096×512 behavior. `confirm-sweep` runs
//! one AB or BA block (five rounds, 20 submits per sample); `confirm-sweep-all`
//! launches it as four fresh processes per shape in AB/BA/BA/AB order.

use std::{fs, path::PathBuf, process::Command};

use serde_json::json;

use super::colmap_lab::{controls, series, verify_set};
use trit_gpu::matmul::{
    Inputs,
    mask2::{
        Kernel::{self, *},
        TrialDevice,
        colmap::Panel,
        reuse::Micro,
    },
};

const SHAPES: [(usize, usize, usize); 4] = [
    (512, 4096, 512),
    (512, 2048, 512),
    (1024, 1024, 1024),
    (256, 4096, 256),
];
const ORDERS: [(&str, bool); 4] = [("ab", false), ("ba", true), ("ba", true), ("ab", false)];
const TARGET: (usize, usize, usize) = (512, 4096, 512);

#[derive(Default)]
struct Opts {
    base: String,
    candidate: String,
    selector: Option<String>,
    vulkan: Option<String>,
    shape: Option<(usize, usize, usize)>,
    order: Option<bool>,
    out: Option<PathBuf>,
}

fn parse(args: &mut impl Iterator<Item = String>, pair: bool) -> Result<Opts, String> {
    let mut o = Opts::default();
    if pair {
        o.base = args.next().ok_or("confirm mode needs BASE NEW")?;
        o.candidate = args.next().ok_or("confirm mode needs BASE NEW")?;
    }
    while let Some(flag) = args.next() {
        match flag.as_str() {
            "--rtx" => {
                if o.selector.replace("--rtx".into()).is_some() {
                    return Err("adapter selector given twice".into());
                }
            }
            "--vulkan" => {
                if o.selector.replace("--vulkan".into()).is_some() {
                    return Err("adapter selector given twice".into());
                }
                o.vulkan = Some(args.next().ok_or("--vulkan needs an adapter substring")?);
            }
            "--shape" => o.shape = Some(shape(&args.next().ok_or("--shape needs MxKxN")?)?),
            "--order" => {
                let v = args.next().ok_or("--order needs ab or ba")?;
                o.order = Some(match v.as_str() {
                    "ab" => false,
                    "ba" => true,
                    _ => return Err("--order must be ab or ba".into()),
                });
            }
            "--out" => o.out = Some(PathBuf::from(args.next().ok_or("--out needs a directory")?)),
            other => return Err(format!("unexpected argument {other}")),
        }
    }
    Ok(o)
}

pub(super) fn shape(text: &str) -> Result<(usize, usize, usize), String> {
    let lower = text.to_ascii_lowercase();
    let parts: Vec<&str> = lower.split('x').collect();
    if parts.len() != 3 {
        return Err(format!("shape {text} is not MxKxN"));
    }
    let side = |s: &str| {
        s.parse::<usize>()
            .map_err(|_| format!("shape {text} has a non-numeric side"))
    };
    let (m, k, n) = (side(parts[0])?, side(parts[1])?, side(parts[2])?);
    if m == 0 || k == 0 || n == 0 {
        return Err(format!("shape {text} has a zero dimension"));
    }
    Ok((m, k, n))
}

fn find(g: &TrialDevice, entry: &str) -> Result<Kernel, String> {
    let mut all = controls(g);
    all.extend(Panel::ALL.map(Col));
    all.extend(Micro::ALL.map(Direct));
    all.extend(Micro::SPLITS.map(Direct));
    all.into_iter()
        .find(|k| k.entry() == entry)
        .ok_or_else(|| format!("unknown or unsupported entry: {entry}"))
}

fn open(o: &Opts) -> Result<(TrialDevice, bool), String> {
    let strict = o.selector.as_deref() == Some("--rtx");
    let name = match o.selector.as_deref() {
        Some("--rtx") => Some("4060 Ti".to_owned()),
        Some("--vulkan") => o.vulkan.clone(),
        _ => None,
    };
    let g = TrialDevice::open_stripe(name.as_deref())?;
    let i = g.info();
    let l = g.limits();
    if strict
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
    Ok((g, strict))
}

pub(super) fn run(mode: &str, args: &mut impl Iterator<Item = String>) -> Result<(), String> {
    let pair_mode = mode != "verify-reuse-split";
    let o = parse(args, pair_mode)?;
    if mode == "verify-reuse-split" {
        if o.shape.is_some() || o.order.is_some() || o.out.is_some() {
            return Err("verify-reuse-split takes no --shape/--order/--out".into());
        }
        let (g, _) = open(&o)?;
        let kinds = Micro::SPLITS.map(Direct);
        let extra = [(512, 2048, 512), (1024, 1024, 1024), (256, 4096, 256)];
        let n = verify_set(&g, &kinds, &extra)?;
        println!(
            "{}",
            json!({"event":"verified","full_matrix_checks":n,"entries":kinds.iter().map(|k|k.entry()).collect::<Vec<_>>(),"subgroup_enabled":g.subgroups()})
        );
        return Ok(());
    }
    if mode == "confirm-sweep-all" {
        if o.shape.is_some() || o.order.is_some() {
            return Err(
                "confirm-sweep-all fixes the shape list; do not pass --shape/--order".into(),
            );
        }
        let out = o
            .out
            .clone()
            .ok_or("confirm-sweep-all requires --out DIR")?;
        let strict = open(&o)?.1;
        fs::create_dir_all(&out).map_err(|e| format!("cannot create {}: {e}", out.display()))?;
        let exe = std::env::current_exe().map_err(|e| e.to_string())?;
        println!(
            "{}",
            json!({"event":"sweep_all_start","base":o.base,"candidate":o.candidate,"shapes":SHAPES.iter().map(|(m,k,n)|json!([m,k,n])).collect::<Vec<_>>(),"orders":ORDERS.iter().map(|(n,_)|*n).collect::<Vec<_>>(),"out":out,"strict_4060ti":strict})
        );
        for &(m, k, n) in &SHAPES {
            let label = format!("{m}x{k}x{n}");
            for (i, &(order, ba)) in ORDERS.iter().enumerate() {
                let file = out.join(format!("{label}-{order}-{}.jsonl", i + 1));
                let mut cmd = Command::new(&exe);
                cmd.arg("confirm-sweep")
                    .arg(&o.base)
                    .arg(&o.candidate)
                    .arg("--shape")
                    .arg(&label)
                    .arg("--order")
                    .arg(order);
                if let Some(selector) = &o.selector {
                    cmd.arg(selector);
                    if selector == "--vulkan" {
                        cmd.arg(o.vulkan.as_ref().ok_or("--vulkan needs a name")?);
                    }
                }
                let output = cmd
                    .output()
                    .map_err(|e| format!("cannot launch {}: {e}", exe.display()))?;
                fs::write(&file, &output.stdout)
                    .map_err(|e| format!("cannot write {}: {e}", file.display()))?;
                if !output.status.success() {
                    let err = file.with_extension("stderr");
                    fs::write(&err, &output.stderr).ok();
                    return Err(format!(
                        "{} failed; stderr in {}: {}",
                        file.display(),
                        err.display(),
                        String::from_utf8_lossy(&output.stderr)
                    ));
                }
                println!(
                    "{}",
                    json!({"event":"sweep_process","shape":[m,k,n],"order":order,"ba":ba,"file":file,"exit":output.status.code()})
                );
            }
        }
        println!(
            "{}",
            json!({"event":"sweep_all_complete","processes":SHAPES.len()*ORDERS.len(),"out":out})
        );
        return Ok(());
    }
    if mode == "confirm-duel" && (o.order.is_some() || o.out.is_some()) {
        return Err("confirm-duel takes at most --shape".into());
    }
    if mode == "confirm-sweep" && o.out.is_some() {
        return Err("confirm-sweep takes no --out".into());
    }
    let dims = if mode == "confirm-sweep" {
        o.shape.ok_or("confirm-sweep requires --shape MxKxN")?
    } else {
        o.shape.unwrap_or(TARGET)
    };
    let schedule: &[bool] = if mode == "confirm-duel" {
        &[true, false, false, true]
    } else if o.order.ok_or("confirm-sweep requires --order ab|ba")? {
        &[true]
    } else {
        &[false]
    };
    let (g, strict) = open(&o)?;
    let pair = [find(&g, &o.base)?, find(&g, &o.candidate)?];
    if pair[0] == pair[1] {
        return Err("distinct kernels required".into());
    }
    let inp = Inputs::generate(dims.0, dims.1, dims.2);
    if mode == "confirm-sweep" {
        println!(
            "{}",
            json!({"event":"process","mode":mode,"pid":std::process::id(),"shape":[dims.0,dims.1,dims.2],"order":if schedule[0]{"ba"}else{"ab"}})
        );
    }
    series(
        &g,
        &inp,
        if mode == "confirm-duel" {
            "frozen_pair_in_fresh_process"
        } else {
            "confirm_sweep"
        },
        1,
        pair,
        schedule,
        strict,
    )?;
    if mode == "confirm-duel" {
        println!(
            "{}",
            json!({"event":"duel_complete","base":o.base,"candidate":o.candidate,"subgroup_enabled":g.subgroups()})
        );
    } else {
        println!(
            "{}",
            json!({"event":"duel_complete","base":o.base,"candidate":o.candidate,"shape":[dims.0,dims.1,dims.2],"order":if schedule[0]{"ba"}else{"ab"},"subgroup_enabled":g.subgroups()})
        );
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::shape;
    #[test]
    fn shape_parser_accepts_lower_and_upper_x() {
        assert_eq!(shape("512x4096x512").unwrap(), (512, 4096, 512));
        assert_eq!(shape("256X2048X256").unwrap(), (256, 2048, 256));
        for bad in ["512x4096", "512xx512", "0x1x1", "axbxc", "512x-1x512"] {
            assert!(shape(bad).is_err(), "{bad}");
        }
    }
    #[test]
    fn sweep_covers_the_four_declared_shapes_in_order() {
        assert_eq!(super::SHAPES.len(), 4);
        assert_eq!(super::ORDERS.map(|(n, _)| n), ["ab", "ba", "ba", "ab"]);
        assert_eq!(super::ORDERS.iter().filter(|(_, ba)| !ba).count(), 2);
    }
}
