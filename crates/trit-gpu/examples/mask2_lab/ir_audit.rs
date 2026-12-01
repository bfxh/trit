//! Native diagnostic only. Never submit this IR: execution always uses WGSL.
use serde_json::json;
use trit_gpu::matmul::mask2::arith::Formula;
use wgpu::naga::{
    self as n, AddressSpace, ArraySize, BinaryOperator as B, Expression as E, MathFunction as M,
    TypeInner as T,
};

pub(super) fn run() -> Result<(), String> {
    for f in Formula::ALL {
        let src = f.wgsl();
        let mut module = n::front::wgsl::parse_str(src).map_err(|e| e.emit_to_string(src))?;
        let valid = |m: &n::Module| {
            n::valid::Validator::new(
                n::valid::ValidationFlags::all(),
                n::valid::Capabilities::empty(),
            )
            .validate(m)
            .map_err(|e| e.to_string())
        };
        valid(&module)?;
        // Each module also contains the old entries and their helpers. Counting
        // the whole file would include dead dot products and the atomic path.
        module.entry_points.retain(|ep| ep.name == f.entry());
        if module.entry_points.len() != 1 {
            return Err(format!("missing unique {}", f.entry()));
        }
        n::compact::compact(&mut module, n::compact::KeepUnused::No);
        let info = valid(&module)?;
        let mut pops = 0;
        let mut stage_xor = 0;
        let mut hot_mask_xor = 0;
        let mut owners = vec![];
        for (fh, fun) in module.functions.iter() {
            let name = fun.name.as_deref().unwrap_or("");
            let mut has_pop = false;
            for (eh, e) in fun.expressions.iter() {
                match e {
                    E::Math {
                        fun: M::CountOneBits,
                        ..
                    } => {
                        if !matches!(info[fh][eh].ty.inner_with(&module.types),T::Vector{size:n::VectorSize::Quad,scalar} if *scalar==n::Scalar::U32)
                        {
                            return Err("expected a vec4<u32> POPC site".into());
                        }
                        pops += 1;
                        has_pop = true;
                    }
                    E::Binary {
                        op: B::ExclusiveOr, ..
                    } if name == "arith_plane" => stage_xor += 1,
                    E::Binary {
                        op: B::ExclusiveOr, ..
                    } if name == "arith_dot" => hot_mask_xor += 1,
                    _ => {}
                }
            }
            if has_pop {
                owners.push(name);
            }
        }
        let mut shared = 0;
        for (_, g) in module
            .global_variables
            .iter()
            .filter(|(_, g)| g.space == AddressSpace::WorkGroup)
        {
            match module.types[g.ty].inner {
                T::Array {
                    size: ArraySize::Constant(n),
                    stride,
                    ..
                } => shared += n.get() * stride,
                _ => return Err("unexpected shared type".into()),
            }
        }
        if pops != f.popc_per_word_pair()
            || shared != 12_288
            || module.entry_points[0].workgroup_size != [8, 8, 1]
            || stage_xor != u32::from(f == Formula::Staged2)
            || hot_mask_xor != 2 * u32::from(f == Formula::Hot2)
        {
            return Err(format!(
                "IR mismatch for {}: pop={pops} shared={shared} stage_xor={stage_xor} hot_xor={hot_mask_xor}",
                f.entry()
            ));
        }
        println!(
            "{}",
            json!({"event":"ir_audit","entry":f.entry(),"layer":"validated compacted Naga IR; not device ISA","reachable_vec4_popc_sites":pops,"popc_owners":owners,"per_logical_word_pair":pops,"stage_plane_xor_sites":stage_xor,"hot_validity_xor_sites":hot_mask_xor,"shared_bytes":shared,"workgroup":[8,8,1]})
        );
    }
    Ok(())
}
