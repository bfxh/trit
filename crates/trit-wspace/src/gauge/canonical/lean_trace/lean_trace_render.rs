//! `lean_trace` 的渲染子模块：事件、网络、规则原子的 Lean 字面量。

use std::fmt::Write as _;

use crate::error::{Error, Result};
use crate::gauge::GaugeRule;
use crate::net::{Layer, Net};
use crate::trit::Trit;

use super::super::trace::SearchTraceEvent;

pub(super) fn render_event(event: SearchTraceEvent, out: &mut String) {
    match event {
        SearchTraceEvent::Visit { layer } => writeln!(out, "  .visit {layer},").unwrap(),
        SearchTraceEvent::PrefixPrune { layer } => {
            writeln!(out, "  .prefixPrune {layer},").unwrap()
        }
        SearchTraceEvent::LayerPrune { layer } => writeln!(out, "  .layerPrune {layer},").unwrap(),
        SearchTraceEvent::Leaf { layer, improved } => {
            writeln!(out, "  .leaf {layer} {improved},").unwrap()
        }
        SearchTraceEvent::Expand { layer, all, kept } => {
            writeln!(out, "  .expand {layer} {all} {kept},").unwrap()
        }
        SearchTraceEvent::Branch { layer, deduped } => {
            writeln!(out, "  .branch {layer} {deduped},").unwrap()
        }
        SearchTraceEvent::Close { layer } => writeln!(out, "  .close {layer},").unwrap(),
    }
}

fn render_trit(trit: Trit) -> &'static str {
    match trit {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

fn render_trit_list(trits: &[Trit], out: &mut String) {
    out.push('[');
    for (i, trit) in trits.iter().enumerate() {
        if i > 0 {
            out.push_str(", ");
        }
        out.push_str(render_trit(*trit));
    }
    out.push(']');
}

fn render_layer(layer: &Layer, out: &mut String) {
    writeln!(
        out,
        "    {{ rows := {}, cols := {},",
        layer.rows(),
        layer.cols()
    )
    .unwrap();
    out.push_str("      w := [");
    for row in 0..layer.rows() {
        if row > 0 {
            out.push_str(", ");
        }
        render_trit_list(
            &layer.trits()[row * layer.cols()..(row + 1) * layer.cols()],
            out,
        );
    }
    out.push_str("],\n      b := ");
    render_trit_list(layer.bias(), out);
    out.push_str(",\n      s := ");
    out.push('[');
    for row in 0..layer.rows() {
        if row > 0 {
            out.push_str(", ");
        }
        out.push('1');
    }
    out.push_str("] },");
    out.push('\n');
}

pub(super) fn render_net(name: &str, net: &Net, out: &mut String) {
    writeln!(out, "def {name} : Net where").unwrap();
    out.push_str("  layers := [\n");
    for layer in net.layers() {
        render_layer(layer, out);
    }
    out.push_str("  ]\n\n");
}

pub(super) fn flatten_rule(rule: &GaugeRule, out: &mut Vec<String>) -> Result<()> {
    match rule {
        GaugeRule::Nop => {}
        GaugeRule::SwapAdjacent { layer } => out.push(format!(".swapAdjacent {layer}")),
        GaugeRule::SwapAdjacentRow { layer, row } => {
            out.push(format!(".swapAdjacentRow {layer} {row}"));
        }
        GaugeRule::NegateRow { layer, row } => out.push(format!(".negateRow {layer} {row}")),
        GaugeRule::SetScale { layer, row, value } => {
            if *value != 1.0 {
                return Err(Error::Wire(format!(
                    "fixture 规则含非 1 scale {value}（第 {layer} 层第 {row} 行），Lean 编码不支持"
                )));
            }
            out.push(format!(".setScaleOne {layer} {row}"));
        }
        GaugeRule::Seq { first, second } => {
            flatten_rule(first, out)?;
            flatten_rule(second, out)?;
        }
    }
    Ok(())
}
