//! Text-only WGSL emitters. They print one module and exit; no adapter is
//! opened, so they stay usable on hosts without a Vulkan device.

use trit_gpu::matmul::mask2::{arith::Formula, colmap::Panel, reuse::Micro, stripe::Stripe};

fn single(args: &mut impl Iterator<Item = String>, what: &str) -> Result<String, String> {
    let value = args.next().ok_or_else(|| format!("missing {what}"))?;
    if args.next().is_some() {
        return Err("unexpected argument".into());
    }
    Ok(value)
}

pub(super) fn emit(mode: &str, args: &mut impl Iterator<Item = String>) -> Result<bool, String> {
    match mode {
        "arith-wgsl" => {
            let entry = single(args, "named arithmetic entry")?;
            let f = Formula::ALL
                .into_iter()
                .find(|f| f.entry() == entry)
                .ok_or("unknown arithmetic entry")?;
            print!("{}", f.wgsl());
        }
        "reuse-wgsl" => {
            let entry = single(args, "named reuse entry")?;
            let k = Micro::ALL
                .into_iter()
                .chain(Micro::SPLITS)
                .find(|k| k.entry() == entry)
                .ok_or("unknown reuse entry")?;
            print!("{}", k.wgsl());
        }
        "colmap-wgsl" => {
            let entry = single(args, "named panel entry")?;
            let p = Panel::ALL
                .into_iter()
                .find(|p| p.entry() == entry)
                .ok_or("unknown panel entry")?;
            print!("{}", p.wgsl());
        }
        "stripe-wgsl" => {
            let entry = single(args, "named stripe entry")?;
            let s = Stripe::ALL
                .into_iter()
                .find(|s| s.entry() == entry)
                .ok_or("unknown stripe entry")?;
            print!("{}", s.wgsl());
        }
        "burst-wgsl" => {
            let view = single(args, "vec4 or scalar")?;
            let n = match view.as_str() {
                "vec4" => 4,
                "scalar" => 3,
                _ => return Err("use vec4 or scalar".into()),
            };
            print!("{}", Stripe::BurstFold.wgsl_for(n));
        }
        _ => return Ok(false),
    }
    Ok(true)
}
