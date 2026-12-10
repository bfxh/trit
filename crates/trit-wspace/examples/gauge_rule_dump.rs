//! 结构级 gauge 规则差分锚点（Rust 侧）。
//!
//! 输出格式与 `lean/GaugeDump.lean` 完全一致：
//!
//! ```text
//! RULE <rule text>
//! CASE <input> <output>
//! ```
//!
//! 前半段是 XOR 网上的 6 条固定规则；后半段在三层网上枚举合法的
//! `swap-adjacent-row` / `negate-row` / `set-scale` 位置，并加 3 条 `seq`
//! 组合；最后是 `normalize_rule` 和 `canonicalize` 的固定锚点。规则文本都经
//! [`GaugeRule::parse`] 解析，再走 `Patch` 事务应用。

use trit_wspace::gauge::{canonicalize, normalize_rule, GaugeRule};
use trit_wspace::{Layer, Net, Trit};

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).unwrap(),
        Layer::new(1, 2, &[-1, 1], &[-1]).unwrap(),
    ])
    .unwrap()
}

fn three_layer_net() -> Net {
    Net::new(vec![
        Layer::new(3, 3, &[-1, 0, 1, 0, 1, -1, 1, -1, 0], &[0, -1, 1]).unwrap(),
        Layer::new(2, 3, &[1, -1, 0, -1, 0, 1], &[1, 0]).unwrap(),
        Layer::new(1, 2, &[1, -1], &[0]).unwrap(),
    ])
    .unwrap()
}

fn encode(trits: &[Trit]) -> String {
    trits
        .iter()
        .map(|t| match t {
            Trit::Neg => '-',
            Trit::Zero => '0',
            Trit::Pos => '+',
        })
        .collect()
}

fn all_inputs(width: usize) -> Vec<Vec<Trit>> {
    let mut inputs = vec![vec![]];
    for _ in 0..width {
        let mut next = Vec::new();
        for prefix in &inputs {
            for trit in Trit::ALL {
                let mut input = prefix.clone();
                input.push(trit);
                next.push(input);
            }
        }
        inputs = next;
    }
    inputs
}

fn fixed_rules() -> Vec<String> {
    [
        "swap-adjacent 0",
        "swap-adjacent-row 0 0",
        "negate-row 0 0",
        "set-scale 0 0 2.5",
        "seq (swap-adjacent 0) (negate-row 0 0)",
        "seq (seq (swap-adjacent 0) (negate-row 0 0)) (set-scale 0 0 2.5)",
    ]
    .iter()
    .map(|text| (*text).to_string())
    .collect()
}

fn sweep_rules() -> Vec<String> {
    let mut rules = vec!["swap-adjacent 0".to_string()];
    for row in 0..2 {
        rules.push(format!("swap-adjacent-row 0 {row}"));
    }
    for row in 0..3 {
        rules.push(format!("negate-row 0 {row}"));
    }
    for row in 0..3 {
        rules.push(format!("set-scale 0 {row} 2.5"));
    }
    rules.push("swap-adjacent 1".to_string());
    rules.push("swap-adjacent-row 1 0".to_string());
    for row in 0..2 {
        rules.push(format!("negate-row 1 {row}"));
    }
    for row in 0..2 {
        rules.push(format!("set-scale 1 {row} 0.5"));
    }
    rules.push("seq (swap-adjacent-row 0 1) (negate-row 0 2)".to_string());
    rules.push("seq (negate-row 0 0) (set-scale 0 1 0.5)".to_string());
    rules.push("seq (swap-adjacent 1) (negate-row 1 0)".to_string());
    rules
}

fn dump_rule(net: &Net, inputs: &[Vec<Trit>], text: &str, rule: &GaugeRule) {
    println!("RULE {text}");
    let mut net = net.clone();
    rule.apply(&mut net).expect("固定规则应能应用");
    for input in inputs {
        let output = net.forward(input).expect("固定输入应能前向");
        println!("CASE {} {}", encode(input), encode(&output));
    }
}

fn dump_net(net: &Net, inputs: &[Vec<Trit>], text: &str) {
    println!("RULE {text}");
    for input in inputs {
        let output = net.forward(input).expect("固定输入应能前向");
        println!("CASE {} {}", encode(input), encode(&output));
    }
}

fn dump(net: &Net, inputs: &[Vec<Trit>], rules: &[String]) {
    for text in rules {
        let rule = GaugeRule::parse(text).expect("固定规则应能解析");
        dump_rule(net, inputs, text, &rule);
    }
}

fn main() {
    dump(&xor_net(), &all_inputs(2), &fixed_rules());
    dump(&three_layer_net(), &all_inputs(3), &sweep_rules());

    let rule = normalize_rule(&three_layer_net()).expect("规范化规则应能生成");
    dump_rule(
        &three_layer_net(),
        &all_inputs(3),
        &rule.to_string(),
        &rule,
    );

    let canonical = canonicalize(&three_layer_net()).expect("规范形应能生成");
    dump_net(&canonical, &all_inputs(3), "canonical-net");
}
