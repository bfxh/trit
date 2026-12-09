//! 结构级 gauge 规则差分锚点（Rust 侧）。
//!
//! 输出格式与 `lean/GaugeDump.lean` 完全一致：
//!
//! ```text
//! RULE <rule text>
//! CASE <input> <output>
//! ```
//!
//! 规则文本经 [`GaugeRule::parse`] 解析，再走 `Patch` 事务应用；不是把
//! Lean 的结论手抄一遍。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::{Layer, Net, Trit};

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).unwrap(),
        Layer::new(1, 2, &[-1, 1], &[-1]).unwrap(),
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

fn all_inputs2() -> Vec<Vec<Trit>> {
    let mut inputs = Vec::new();
    for a in Trit::ALL {
        for b in Trit::ALL {
            inputs.push(vec![a, b]);
        }
    }
    inputs
}

fn main() {
    let rules = [
        "swap-adjacent 0",
        "swap-adjacent-row 0 0",
        "negate-row 0 0",
        "set-scale 0 0 2.5",
        "seq (swap-adjacent 0) (negate-row 0 0)",
        "seq (seq (swap-adjacent 0) (negate-row 0 0)) (set-scale 0 0 2.5)",
    ];
    for text in rules {
        println!("RULE {text}");
        let mut net = xor_net();
        let rule = GaugeRule::parse(text).expect("固定规则应能解析");
        rule.apply(&mut net).expect("固定规则应能应用");
        for input in all_inputs2() {
            let output = net.forward(&input).expect("固定输入应能前向");
            println!("CASE {} {}", encode(&input), encode(&output));
        }
    }
}
