//! 选中规则渲染：原子表、`compose_rules` 的 `Seq` 树，以及 Lean 对拍定理。

use std::fmt::Write as _;

use crate::error::{Error, Result};
use crate::gauge::GaugeRule;
fn atom(rule: &GaugeRule, out: &mut Vec<String>) -> Result<()> {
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
            atom(first, out)?;
            atom(second, out)?;
        }
    }
    Ok(())
}

fn tree(rule: &GaugeRule, out: &mut String) -> Result<()> {
    match rule {
        GaugeRule::Nop => out.push_str("(.nop)"),
        GaugeRule::SwapAdjacent { layer } => write!(out, "(.swapAdjacent {layer})").unwrap(),
        GaugeRule::SwapAdjacentRow { layer, row } => {
            write!(out, "(.swapAdjacentRow {layer} {row})").unwrap();
        }
        GaugeRule::NegateRow { layer, row } => {
            write!(out, "(.negateRow {layer} {row})").unwrap();
        }
        GaugeRule::SetScale { layer, row, value } => {
            if *value != 1.0 {
                return Err(Error::Wire(format!(
                    "fixture 规则含非 1 scale {value}（第 {layer} 层第 {row} 行），Lean 编码不支持"
                )));
            }
            write!(out, "(.setScale {layer} {row} 1)").unwrap();
        }
        GaugeRule::Seq { first, second } => {
            out.push_str("(.seq ");
            tree(first, out)?;
            out.push(' ');
            tree(second, out)?;
            out.push(')');
        }
    }
    Ok(())
}

/// 渲染 `fixtureSelectedRules`、`fixtureComposedRule` 和两条对拍定理。
pub(super) fn render_selected_rules(rule: &GaugeRule, out: &mut String) -> Result<()> {
    let mut atoms = Vec::new();
    atom(rule, &mut atoms)?;
    out.push_str("/-- `canonicalize_impl` 选中规则的原子编码。 -/\n");
    out.push_str("def fixtureSelectedRules : List RuleTrace.RuleAtom := [\n");
    for atom in &atoms {
        writeln!(out, "  {atom},").unwrap();
    }
    out.push_str("]\n\n");
    out.push_str("/-- `rule` 的 `Seq` 树；保持 `compose_rules` 左嵌套。 -/\n");
    out.push_str("def fixtureComposedRule : TritFormal.WSP.GaugeDsl.GaugeRule :=\n  ");
    tree(rule, out)?;
    out.push_str("\n\n");
    out.push_str(
        "theorem fixture_composed_rule_matches_fold :\n\
         \x20 fixtureComposedRule = TritFormal.WSP.GaugeSearch.StateSearch.foldSeqRules\n\
         \x20   (RuleTrace.decodeRules fixtureSelectedRules) := by\n\
         \x20 apply RuleTrace.sameRule_eq_true\n\
         \x20 native_decide\n\n",
    );
    out.push_str(
        "theorem fixture_composed_rule_apply :\n\
         \x20 (fixtureComposedRule.apply fixtureBase).layers = fixtureFinal.layers := by\n\
         \x20 apply RuleTrace.sameLayers_eq_true\n\
         \x20 native_decide\n",
    );
    Ok(())
}
