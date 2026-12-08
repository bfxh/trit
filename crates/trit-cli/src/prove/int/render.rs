//! `Z[x,y,z]` 展开式的渲染。
//!
//! 从 `int.rs` 拆出来的原因还是行数：判定与证书复核已经把那个文件顶到 249 行的
//! 上限，而「把稀疏多项式印成人能看的式子」与判定流程没有关系。

use trit_mdd::{MultiPoly, Term, VAR_COUNT, fmt_term};

/// `Z[x,y,z]` 的展开式，高次在前，大系数按三位分组。
pub(super) fn fmt_multipoly(poly: &MultiPoly) -> String {
    if poly.is_zero() {
        return "0".to_string();
    }
    let mut out = String::new();
    let ordered: Vec<(&Term, &i128)> = poly.terms().collect();
    for (term, coeff) in ordered.into_iter().rev() {
        let magnitude = coeff.unsigned_abs();
        let body = if *term == [0; VAR_COUNT] {
            group_unsigned(magnitude)
        } else if magnitude == 1 {
            fmt_term(term)
        } else {
            format!("{}*{}", group_unsigned(magnitude), fmt_term(term))
        };
        if out.is_empty() {
            if *coeff < 0 {
                out.push('-');
            }
        } else {
            out.push_str(if *coeff < 0 { " - " } else { " + " });
        }
        out.push_str(&body);
    }
    out
}

/// 带符号的十进制，三位分组。
pub(super) fn group_digits(value: i128) -> String {
    let magnitude = group_unsigned(value.unsigned_abs());
    if value < 0 {
        format!("-{magnitude}")
    } else {
        magnitude
    }
}

fn group_unsigned(value: u128) -> String {
    let digits = value.to_string();
    let mut out = String::with_capacity(digits.len() + digits.len() / 3);
    for (index, ch) in digits.chars().enumerate() {
        if index > 0 && (digits.len() - index).is_multiple_of(3) {
            out.push(',');
        }
        out.push(ch);
    }
    out
}
