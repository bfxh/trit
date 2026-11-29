//! 单源构建流水线：读取 → 解析/化简 → 等价复核 → 产物/缓存。
//!
//! `main.rs` 保留 CLI 与参数解析，本模块只处理一次构建的实际步骤。

use std::fs;
use std::path::Path;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};

use trit_core::limits::Limits;
use trit_eval::eval::equivalent_within;
use trit_eval::simplify::{SimplifyOptions, simplify_with};

use crate::artifacts;
use crate::cache::cache_hit;
use crate::egraph;
use crate::persist_summary;
use crate::store::ArtifactStore;
use crate::{
    BUILD_VERSION, BuildOptions, MAX_BUILD_VARS, alg_name, bitplan, cache_key, direct, gpu, hash64,
    hdl, hex, is_verilog, parse_expr, parse_source, rail, trb, verilog,
};

/// 构建单个源：`.tri`（表达式）或 `.v`（Verilog 子集，M1）。
pub(crate) fn build_source(
    source: &Path,
    out_dir: &Path,
    options: BuildOptions<'_>,
) -> Result<Value> {
    let algebra = options.algebra;
    let force = options.force;
    let output = options.output;
    let expect = options.expect;
    let emit_verilog = options.emit_verilog;
    let verify_hdl = options.verify_hdl;
    let emit_gpu = options.emit_gpu;
    let backend = options.backend;
    let verify_c = options.verify_c;
    let compact = options.compact;
    let no_cache = options.no_cache;
    let threads = options.threads;
    if compact && (emit_verilog || verify_hdl || emit_gpu || verify_c) {
        bail!("--compact 不能和 --emit-verilog / --verify-hdl / --emit-gpu / --verify-c 同用");
    }
    let source_text =
        fs::read_to_string(source).with_context(|| format!("读 {} 失败", source.display()))?;
    let verilog = is_verilog(source);
    fs::create_dir_all(out_dir)
        .with_context(|| format!("创建输出目录 {} 失败", out_dir.display()))?;
    let cache_dir = out_dir.join(".trit-cache");
    let store = if no_cache {
        ArtifactStore::disabled()
    } else {
        ArtifactStore::for_out(out_dir)
    };
    let key = cache_key(&source_text, verilog, &options);
    let manifest_path = cache_dir.join(format!("{key}.json"));

    if !no_cache
        && !force
        && let Some(manifest) = cache_hit(&manifest_path, out_dir, &store)
    {
        let mut summary = manifest;
        summary["cached"] = json!(true);
        if verify_c {
            let vars = summary["options"]["variables"]
                .as_array()
                .context("缓存清单缺少 options.variables")?
                .iter()
                .filter_map(Value::as_str)
                .map(str::to_owned)
                .collect::<Vec<_>>();
            let rows = summary["options"]["assignments"]
                .as_u64()
                .context("缓存清单缺少 options.assignments")? as usize;
            let result = direct::verify(out_dir, &vars, rows)?;
            let verified = summary
                .get_mut("verified")
                .and_then(Value::as_object_mut)
                .context("缓存清单缺少 verified 对象")?;
            verified.insert(
                "c".to_string(),
                json!({
                    "backend": "direct",
                    "function": "trit_direct",
                    "rows": rows,
                    "result": result,
                }),
            );
            summary["options"]["verifyC"] = json!(true);
            // 命中缓存但补跑了验证：把 verified 结果写回，下一次命中能看到。
            persist_summary(&manifest_path, out_dir, &summary)?;
        }
        if verify_hdl {
            // 缓存只复用 design.v / truth.tritbin；tb 与 expected.mem 按次重建，不参与键。
            let truth = fs::read(out_dir.join("truth.tritbin"))
                .with_context(|| "缓存命中但缺少 truth.tritbin，无法重建 HDL 验证")?;
            let (values, vars, _) = trb::decode(&truth)?;
            let testbench = hdl::testbench(&vars, &values);
            let expected = hdl::expected_mem(&values);
            let tb_hash = artifacts::write_artifact(
                &store,
                &out_dir.join("design_tb.v"),
                testbench.as_bytes(),
            )?;
            let mem_hash = artifacts::write_artifact(
                &store,
                &out_dir.join("expected.mem"),
                expected.as_bytes(),
            )?;
            let outputs = summary
                .get_mut("outputs")
                .and_then(Value::as_object_mut)
                .context("缓存清单缺少 outputs")?;
            outputs.insert(
                "design_tb.v".to_string(),
                artifacts::output_json(&store, testbench.as_bytes(), &tb_hash),
            );
            outputs.insert(
                "expected.mem".to_string(),
                artifacts::output_json(&store, expected.as_bytes(), &mem_hash),
            );
            let result = hdl::verify(out_dir)?;
            let verified = summary
                .get_mut("verified")
                .and_then(Value::as_object_mut)
                .context("缓存清单缺少 verified 对象")?;
            verified.insert(
                "hdl".to_string(),
                json!({
                    "simulator": "iverilog/vvp",
                    "rows": values.len(),
                    "result": result,
                }),
            );
            summary["options"]["verifyHdl"] = json!(true);
            persist_summary(&manifest_path, out_dir, &summary)?;
        }
        return Ok(summary);
    }

    let mut rewritten_expr: Option<trit_core::Expr> = None;
    // Verilog 链路保留原网表，`--backend direct|both` 从这里降 `direct.c`。
    let mut netlist: Option<(trit_circuit::Circuit, String)> = None;
    let (vars, values, header, mut verified) = if verilog {
        let design = verilog::load(source, output, algebra, MAX_BUILD_VARS)?;
        if let Some(expr_text) = expect {
            let expr = parse_expr(expr_text)?;
            verilog::cross_check(&design, &expr, algebra)?;
        }
        let header = format!(
            "# trit-build v{BUILD_VERSION}\n# source: verilog {}\n# module: {}\n# algebra: {}\n# inputs: {}\n# output: {}\n# verified: {}",
            source.display(),
            design.name,
            alg_name(algebra),
            design.inputs.join(","),
            design.output,
            if expect.is_some() {
                "cross-checked against .tri expression"
            } else {
                "exhaustive propagate"
            }
        );
        netlist = Some((design.circuit, design.output));
        (
            design.inputs,
            design.table,
            header,
            json!({"exact": true, "crossCheckedWith": expect}),
        )
    } else {
        let expression_text = parse_source(&source_text, source)?;
        let expr = parse_expr(&expression_text)?;
        trit_core::limits::check_expr(&expr, Limits::default())
            .map_err(|error| anyhow::anyhow!("表达式超出预算：{error}"))?;
        let vars = expr.variables();
        if vars.len() as u32 > MAX_BUILD_VARS {
            bail!(
                "变量数 {} 超过构建穷举上限 {MAX_BUILD_VARS}（3^n 会爆）",
                vars.len()
            );
        }
        // 阶段 1：化简；阶段 2：e-graph 饱和重写（规则已逐条自证）；阶段 3：整链穷举复核。
        let simplified = simplify_with(&expr, algebra, SimplifyOptions::default());
        let egraph::RewriteReport {
            expr: rewritten,
            rules,
            rounds,
            e_nodes,
            saturated,
            cost,
            nodes,
        } = egraph::rewrite_with(&simplified, algebra, options.egraph);
        // 自证只覆盖「单条规则」；整条链是否有实现 bug，仍由穷举复核兜底。
        let equivalent = equivalent_within(&expr, &rewritten, algebra, Limits::default())
            .map_err(|error| anyhow::anyhow!("等价复核超出预算：{error}"))?;
        if !equivalent.equivalent {
            bail!(
                "化简/重写结果与原文不等价（内部错误）：{} -> {}",
                expr.to_infix(),
                rewritten.to_infix()
            );
        }
        let values = bitplan::table(&rewritten, &vars, algebra, threads)?;
        let header = format!(
            "# trit-build v{BUILD_VERSION}\n# algebra: {}\n# variables: {}\n# verified: exact ({})\n# egraph: rounds={rounds} e-nodes={e_nodes} saturated={saturated} cost={} ({cost}, {nodes} nodes)\noriginal: {}\nsimplified: {}\nrewritten: {}\nrules: {}\n",
            alg_name(algebra),
            vars.join(","),
            equivalent.variable_count,
            options.egraph.cost.name(),
            expr.to_infix(),
            simplified.to_infix(),
            rewritten.to_infix(),
            if rules.is_empty() {
                "-".to_string()
            } else {
                rules.join(",")
            }
        );
        rewritten_expr = Some(rewritten);
        (
            vars,
            values,
            header,
            json!({
                "equivalent": true,
                "variables": equivalent.variable_count,
                "rules": rules,
                "egraph": {
                    "rounds": rounds,
                    "eNodes": e_nodes,
                    "saturated": saturated,
                    "costModel": options.egraph.cost.name(),
                    "cost": cost,
                    "nodes": nodes,
                },
            }),
        )
    };

    let rail_text = if emit_verilog || verify_hdl {
        if verilog {
            bail!(
                "--emit-verilog / --verify-hdl 目前只支持 .tri 表达式（Verilog 读入的设计请先转表达式）"
            );
        }
        // 导出用重写后的形态（更小，且已整链复核过等价）。
        let expr = match &rewritten_expr {
            Some(expr) => expr.clone(),
            None => parse_expr(&parse_source(&source_text, source)?)?,
        };
        Some(rail::emit(&expr, &vars, "trit_module", algebra)?)
    } else {
        None
    };
    let direct_source = if let Some((circuit, output)) = &netlist {
        Some(artifacts::DirectSource::Netlist { circuit, output })
    } else {
        rewritten_expr.as_ref().map(artifacts::DirectSource::Expr)
    };
    let mut outputs = artifacts::emit_artifacts(artifacts::EmitRequest {
        out_dir,
        store: &store,
        header: &header,
        vars: &vars,
        values: &values,
        algebra,
        rail: rail_text.as_deref(),
        direct_source,
        backend,
        compact,
    })?;
    if verify_hdl {
        let testbench = hdl::testbench(&vars, &values);
        let expected = hdl::expected_mem(&values);
        let tb_hash =
            artifacts::write_artifact(&store, &out_dir.join("design_tb.v"), testbench.as_bytes())?;
        outputs.insert(
            "design_tb.v".to_string(),
            artifacts::output_json(&store, testbench.as_bytes(), &tb_hash),
        );
        let mem_hash =
            artifacts::write_artifact(&store, &out_dir.join("expected.mem"), expected.as_bytes())?;
        outputs.insert(
            "expected.mem".to_string(),
            artifacts::output_json(&store, expected.as_bytes(), &mem_hash),
        );
        let result = hdl::verify(out_dir)?;
        verified["hdl"] = json!({
            "simulator": "iverilog/vvp",
            "rows": values.len(),
            "result": result,
        });
    }
    if emit_gpu {
        for (name, bytes) in [
            ("truth.wgsl", gpu::KERNEL.as_bytes().to_vec()),
            (
                "truth.gpu.bin",
                gpu::table_bin(&values, vars.len(), algebra),
            ),
            (
                "truth_gpu.json",
                gpu::metadata(values.len(), vars.len(), algebra).into_bytes(),
            ),
        ] {
            let hash = artifacts::write_artifact(&store, &out_dir.join(name), &bytes)?;
            outputs.insert(
                name.to_string(),
                artifacts::output_json(&store, &bytes, &hash),
            );
        }
        verified["gpu"] = json!({
            "kernel": "truth.wgsl",
            "table": "truth.gpu.bin",
            "words": values.len().div_ceil(32),
            "workgroupSize": gpu::WORKGROUP,
        });
    }
    if verify_c {
        let result = direct::verify(out_dir, &vars, values.len())?;
        verified["c"] = json!({
            "backend": "direct",
            "function": "trit_direct",
            "rows": values.len(),
            "result": result,
        });
    }
    let manifest = json!({
        "tool": "trit-build",
        "version": BUILD_VERSION,
        "cached": false,
        "source": {
            "path": source.display().to_string(),
            "kind": if verilog { "verilog" } else { "expr" },
            "hash": hex(hash64(source_text.as_bytes())),
        },
        "options": {
            "algebra": alg_name(algebra),
            "variables": vars,
            "assignments": values.len(),
            "threads": threads,
            "backend": backend.name(),
            "costModel": options.egraph.cost.name(),
            "emitVerilog": emit_verilog,
            "verifyHdl": verify_hdl,
            "emitGpu": emit_gpu,
            "verifyC": verify_c,
        },
        "verified": verified,
        "outputs": outputs,
    });
    if !no_cache {
        fs::create_dir_all(&cache_dir).with_context(|| "创建缓存目录失败")?;
        fs::write(&manifest_path, manifest.to_string()).with_context(|| "写缓存清单失败")?;
    }
    fs::write(out_dir.join("build.json"), manifest.to_string())
        .with_context(|| "写 build.json 失败")?;
    Ok(manifest)
}
