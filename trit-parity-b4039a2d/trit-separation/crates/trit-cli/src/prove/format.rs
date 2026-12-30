//! `prove` 的渲染：多项式的可读形式、模数清单与数值参数。
//!
//! 从 `source.rs` 拆出来：解析与渲染是两件事，而解析那边要接 `/`（除法）。

use anyhow::{Context, Result};
use trit_mdd::{Gf2, Poly, Poly2};

/// 模数清单最多列 4 个；Frobenius 那种 129 个模数的情形不该把终端刷满。
pub(super) fn join_moduli(items: &[String]) -> String {
    const LIMIT: usize = 4;
    if items.len() <= LIMIT {
        items.join(", ")
    } else {
        format!("{}, …", items[..LIMIT].join(", "))
    }
}

pub(super) fn fmt_poly3(poly: &Poly) -> String {
    if poly.is_zero() {
        return "0".to_string();
    }
    let mut out = String::new();
    for (degree, &coeff) in poly.coeffs().iter().enumerate().rev() {
        if coeff == 0 {
            continue;
        }
        let magnitude = coeff.abs();
        let body = match degree {
            0 => magnitude.to_string(),
            1 if magnitude == 1 => "x".to_string(),
            1 => format!("{magnitude}*x"),
            _ if magnitude == 1 => format!("x^{degree}"),
            _ => format!("{magnitude}*x^{degree}"),
        };
        if out.is_empty() {
            if coeff < 0 {
                out.push('-');
            }
        } else {
            out.push_str(if coeff < 0 { " - " } else { " + " });
        }
        out.push_str(&body);
    }
    out
}

pub(super) fn fmt_poly2(field: Gf2, poly: &Poly2) -> String {
    if poly.is_zero() {
        return "0".to_string();
    }
    let width = usize::from(field.width());
    let digits = width.div_ceil(4).max(2);
    let mut out = String::new();
    for (degree, &coeff) in poly.coeffs().iter().enumerate().rev() {
        if coeff == 0 {
            continue;
        }
        let body = match degree {
            0 => format!("0x{coeff:0digits$X}"),
            1 => format!("0x{coeff:0digits$X}*x"),
            _ => format!("0x{coeff:0digits$X}*x^{degree}"),
        };
        if !out.is_empty() {
            out.push_str(" + ");
        }
        out.push_str(&body);
    }
    out
}

pub(super) fn parse_u16(text: &str) -> Result<u16> {
    let trimmed = text.trim();
    let (radix, digits) = match trimmed
        .strip_prefix("0x")
        .or_else(|| trimmed.strip_prefix("0X"))
    {
        Some(rest) => (16, rest),
        None => (10, trimmed),
    };
    u16::from_str_radix(digits, radix).with_context(|| format!("无法解析 {text:?}"))
}
