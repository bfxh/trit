//! Lean fixture 生成器：把一次真实 canonical 搜索的逐节点事件、选中规则
//! 和原网 / 规范网渲染成 `lean/TritFormal/WSPCanonicalTraceData.lean`。
//!
//! 只在 `lean-trace` feature 下编译；生产构建不包含这段代码。生成器本身
//! 不参与搜索语义，所有数字、规则和网络都来自 `canonicalize_impl` 的实跑结果。

use std::fmt::Write as _;

use super::{
    MAX_LAYER_CANDIDATES, MAX_SCAN_WORK, MAX_SEARCH_NODES, SearchStats, canonicalize_impl,
};
use crate::error::Result;
use crate::net::{Layer, Net};
mod lean_trace_render;
use self::lean_trace_render::{flatten_rule, render_event, render_net};

/// 一个固定的小网：零首层 3 行、第二层 3 行单位换位、输出 1 行。
/// 它足够小，生成的 Lean 事件列表可由 `decide` 直接求值；同时零首层会
/// 触发层下界早退，`bounded` 非零。
fn fixture_net() -> Result<Net> {
    let outgoing = [1, 0, 0, 1, 1, 1, 0, 1, 1];
    Net::new(vec![
        Layer::new(3, 2, &[0; 6], &[0; 3])?,
        Layer::new(3, 3, &outgoing, &[0; 3])?,
        Layer::new(1, 3, &[0; 3], &[0; 1])?,
    ])
}

/// 生成完整的 Lean 数据文件内容。
pub fn lean_trace_fixture() -> Result<String> {
    let net = fixture_net()?;
    let mut stats = SearchStats::default();
    stats.trace.enable();
    let canonical = canonicalize_impl(
        &net,
        &mut stats,
        MAX_LAYER_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )?;

    let mut out = String::new();
    out.push_str("import TritFormal.WSPCanonicalTrace\n");
    out.push_str("import TritFormal.WSPCanonicalRuleTrace\n\n");
    out.push_str(
        "namespace TritFormal\nnamespace WSP\nnamespace GaugeSearch\nnamespace TraceCheck\n\n",
    );
    out.push_str("set_option maxRecDepth 8000\n\n");
    out.push_str("/-- 由 `cargo run -p trit-wspace --features lean-trace --example lean_canonical_trace` 生成，勿手改。 -/\n");
    out.push_str("def fixtureTrace : List Event := [\n");
    for event in stats.trace.events() {
        render_event(*event, &mut out);
    }
    out.push_str("]\n\n");
    writeln!(
        out,
        "def fixtureStats : PrunedSearch.SearchStats Unit :=\n  {{ PrunedSearch.mkStatsCounts none {} {} {} {} {} {} with bounded := {} }}",
        stats.nodes, stats.scanned, stats.pruned, stats.leaves, stats.filtered, stats.deduped,
        stats.bounded
    )
    .unwrap();
    out.push_str("\n\n");
    for (theorem, field) in [
        ("fixture_trace_folds_nodes", "nodes"),
        ("fixture_trace_folds_scanned", "scanned"),
        ("fixture_trace_folds_pruned", "pruned"),
        ("fixture_trace_folds_leaves", "leaves"),
        ("fixture_trace_folds_filtered", "filtered"),
        ("fixture_trace_folds_deduped", "deduped"),
        ("fixture_trace_folds_bounded", "bounded"),
    ] {
        writeln!(
            out,
            "theorem {theorem} :\n  (foldTrace fixtureTrace).{field} = fixtureStats.{field} := by decide\n"
        )
        .unwrap();
    }
    writeln!(
        out,
        "theorem fixture_trace_tree_ok :\n  traceTreeOk fixtureTrace [] = true := by decide"
    )
    .unwrap();
    out.push_str("\n\n/-- 原始小网；与 `fixture_net` 逐层同值。 -/\n");
    render_net("fixtureBase", &net, &mut out);
    out.push_str("/-- `canonicalize_impl` 返回的规范网。 -/\n");
    render_net("fixtureFinal", &canonical.net, &mut out);
    let mut atoms = Vec::new();
    flatten_rule(&canonical.rule, &mut atoms)?;
    out.push_str("/-- `canonicalize_impl` 选中规则的原子编码。 -/\n");
    out.push_str("def fixtureSelectedRules : List RuleTrace.RuleAtom := [\n");
    for atom in &atoms {
        writeln!(out, "  {atom},").unwrap();
    }
    out.push_str("]\n\n");
    out.push_str(
        "theorem fixture_selected_rules_apply :\n\
         \x20 RuleTrace.sameLayers\n\
         \x20   (TritFormal.WSP.GaugeSearch.StateSearch.applyRules\n\
         \x20     (RuleTrace.decodeRules fixtureSelectedRules) fixtureBase).layers\n\
         \x20   fixtureFinal.layers = true := by native_decide\n",
    );
    out.push_str("\nend TraceCheck\nend GaugeSearch\nend WSP\nend TritFormal\n");
    Ok(out)
}
