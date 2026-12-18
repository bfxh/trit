//! 第七轮红队回归 R30：手工深树的 trait、格式化、线格式与运行守卫不得吃栈。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::wire;
use trit_wspace::{Behavior, Layer, Net, Oracle, Patch, Program, Script, Trit};

fn tiny_net() -> Net {
    Net::new(vec![
        Layer::new(1, 1, &[0], &[0]).expect("hidden"),
        Layer::new(1, 1, &[0], &[0]).expect("readout"),
    ])
    .expect("net")
}

fn deep_gauge_rule(depth: usize) -> GaugeRule {
    let mut rule = GaugeRule::Nop;
    for _ in 0..depth {
        rule = GaugeRule::Seq {
            first: Box::new(rule),
            second: Box::new(GaugeRule::Nop),
        };
    }
    rule
}

#[test]
fn r30_manual_deep_gauge_rule_traits_and_drop_do_not_overflow() {
    let rule = deep_gauge_rule(50_000);
    let copy = rule.clone();
    assert_eq!(copy, rule, "迭代 PartialEq 必须判定深树相等");
    let shown = format!("{rule}");
    assert!(shown.starts_with("seq ("), "Display 输出异常");
    let debugged = format!("{rule:?}");
    assert!(debugged.starts_with("Seq { first: "), "Debug 输出异常");
    drop(copy);
    drop(rule);

    let mut different = deep_gauge_rule(1);
    different = GaugeRule::Seq {
        first: Box::new(different),
        second: Box::new(GaugeRule::NegateRow { layer: 0, row: 0 }),
    };
    assert_ne!(different, deep_gauge_rule(1));
    drop(different);
}

#[test]
fn r30_manual_deep_script_traits_run_and_wire_guard() {
    let expected = Behavior::from_outputs(vec![vec![Trit::Pos]]);
    let leaf = Script::step(Program::new("leaf", Patch::new(vec![])));
    let mut script = Script::step(Program::new("leaf", Patch::new(vec![])));
    for _ in 0..2_000 {
        script = Script::when("w", expected.clone(), script, None);
    }
    let copy = script.clone();
    assert_eq!(copy, script, "迭代 PartialEq 必须判定深 Script 相等");
    let debugged = format!("{script:?}");
    assert!(
        debugged.contains("<嵌套超过上限>"),
        "深 Script Debug 必须截断"
    );
    let before = tiny_net();
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero]]).expect("oracle");
    let mut net = before.clone();
    let error = script
        .run(&mut net, &oracle)
        .expect_err("深脚本运行必须被深度守卫拒绝");
    assert!(error.to_string().contains("嵌套超过上限"), "{error}");
    assert_eq!(net, before);
    drop(copy);
    drop(script);

    let mut value_script = leaf.clone();
    for _ in 0..140 {
        value_script = Script::when("w", expected.clone(), value_script, None);
    }
    let value = wire::script_to_value(&value_script);
    let error = wire::script_from_value(&value).expect_err("深 JSON 脚本必须被拒绝");
    assert!(error.to_string().contains("嵌套超过上限"), "{error}");
    let roundtrip = wire::script_from_value(&wire::script_to_value(&leaf)).expect("浅脚本往返");
    assert_eq!(roundtrip, leaf);
    assert_eq!(
        wire::script_to_value(&roundtrip),
        wire::script_to_value(&leaf)
    );
    drop(value_script);
}
