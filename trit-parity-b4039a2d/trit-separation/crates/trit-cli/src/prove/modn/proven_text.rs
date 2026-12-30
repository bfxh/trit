//! 单模证成的文本部分：后端、表规模与系数界，三行说清结论强弱。

use std::fmt::Write as _;

use trit_mdd::ModPoly;

use super::ModJudged;
use super::show::describe;

pub(super) fn body(
    left: &str,
    right: &str,
    backend: &str,
    lhs: &ModPoly,
    judged: &ModJudged,
) -> String {
    let mut text = String::new();
    let _ = writeln!(text, "证成：{left} ≡ {right}");
    let _ = writeln!(text, "  后端：{backend}");
    let label = ["展开", "交叉相乘后"][judged.rational as usize];
    let _ = writeln!(text, "  {label}：{}", describe(lhs));
    let note = match judged.wide {
        Some(bound) => format!(
            "  系数界：{bound} < 模 {}，所以这就是整数恒等",
            judged.modulus
        ),
        None => format!(
            "  注意：模 {} 下相等，不是整数恒等——反例方向才可采信",
            judged.modulus
        ),
    };
    let _ = writeln!(text, "{note}");
    let _ = writeln!(text, "  证书：可复核（kind=modn-expansion）");
    text
}
