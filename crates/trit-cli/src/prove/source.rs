//! `prove` 的输入语法与输出渲染。变量是 `x` / `y` / `z`；只有 `Z[x,y,z]` 后端支持多变量，
//! 有限域后端遇到 `y`/`z` 会拒绝。`GF(3)` 的系数是**平衡三进制**（`2` 归一成 `-1`）。

use anyhow::{Context, Result, bail};
use trit_mdd::{Gf2, Poly, Poly2, Poly2Expr, PolyExpr, Var};

use super::PExpr;

/// 解析 `x`、十进制/十六进制常数、`+ - * ^` 与括号。
pub(super) fn parse_source(src: &str) -> Result<PExpr> {
    let mut parser = SourceParser {
        src: src.as_bytes(),
        pos: 0,
        depth: 0,
    };
    let expr = parser.expr()?;
    parser.skip_ws();
    if parser.pos != parser.src.len() {
        let rest = String::from_utf8_lossy(&parser.src[parser.pos..]);
        bail!("表达式尾部多出 {rest:?}（位置 {}）", parser.pos);
    }
    Ok(expr)
}

struct SourceParser<'a> {
    src: &'a [u8],
    pos: usize,
    depth: usize,
}

const MAX_DEPTH: usize = 256;

impl SourceParser<'_> {
    fn peek(&self) -> Option<u8> {
        self.src.get(self.pos).copied()
    }

    fn skip_ws(&mut self) {
        while matches!(self.peek(), Some(b' ' | b'\t' | b'\n' | b'\r')) {
            self.pos += 1;
        }
    }

    fn eat(&mut self, byte: u8) -> bool {
        self.skip_ws();
        if self.peek() == Some(byte) {
            self.pos += 1;
            true
        } else {
            false
        }
    }

    fn expr(&mut self) -> Result<PExpr> {
        let mut lhs = self.term()?;
        loop {
            if self.eat(b'+') {
                lhs = PExpr::Add(Box::new(lhs), Box::new(self.term()?));
            } else if self.eat(b'-') {
                lhs = PExpr::Sub(Box::new(lhs), Box::new(self.term()?));
            } else {
                return Ok(lhs);
            }
        }
    }

    fn term(&mut self) -> Result<PExpr> {
        let mut lhs = self.unary()?;
        while self.eat(b'*') {
            lhs = PExpr::Mul(Box::new(lhs), Box::new(self.unary()?));
        }
        Ok(lhs)
    }

    /// 一元负号只在这里出现一次，所以 `-x^2` 是 `-(x^2)` 而不是 `(-x)^2`。
    fn unary(&mut self) -> Result<PExpr> {
        if self.eat(b'-') {
            return Ok(PExpr::Neg(Box::new(self.unary()?)));
        }
        self.factor()
    }

    /// `^` 右结合：`2^3^2` = `2^(3^2)`。
    fn factor(&mut self) -> Result<PExpr> {
        let base = self.primary()?;
        if self.eat(b'^') {
            let exponent = self.factor()?;
            let exp = match exponent {
                PExpr::Const(value) if value >= 0 => u32::try_from(value).context("指数过大")?,
                PExpr::Const(value) => bail!("指数必须是非负整数，收到 {value}"),
                _ => bail!("指数必须是字面整数（不支持变量指数）"),
            };
            return Ok(PExpr::Pow(Box::new(base), exp));
        }
        Ok(base)
    }

    fn primary(&mut self) -> Result<PExpr> {
        self.skip_ws();
        match self.peek() {
            Some(b'(') => {
                self.depth += 1;
                if self.depth > MAX_DEPTH {
                    bail!("括号嵌套超过 {MAX_DEPTH} 层");
                }
                self.pos += 1;
                let inner = self.expr()?;
                if !self.eat(b')') {
                    bail!("缺少右括号");
                }
                self.depth -= 1;
                Ok(inner)
            }
            Some(byte) if matches!(byte.to_ascii_lowercase(), b'x' | b'y' | b'z') => {
                self.pos += 1;
                Ok(PExpr::Var(match byte.to_ascii_lowercase() {
                    b'x' => Var::X,
                    b'y' => Var::Y,
                    _ => Var::Z,
                }))
            }
            Some(byte) if byte.is_ascii_digit() => self.number(),
            Some(byte) => bail!("无法识别的字符 {:?}（位置 {}）", byte as char, self.pos),
            None => bail!("表达式意外结束"),
        }
    }

    fn number(&mut self) -> Result<PExpr> {
        let start = self.pos;
        if self.src[self.pos..].starts_with(b"0x") || self.src[self.pos..].starts_with(b"0X") {
            self.pos += 2;
            let digits = self.pos;
            while matches!(self.peek(), Some(b) if b.is_ascii_hexdigit()) {
                self.pos += 1;
            }
            if self.pos == digits {
                bail!("十六进制常数缺少数字（位置 {start}）");
            }
            let text = std::str::from_utf8(&self.src[digits..self.pos])?;
            let value = i64::from_str_radix(text, 16).context("十六进制常数溢出")?;
            return Ok(PExpr::Const(value));
        }
        while matches!(self.peek(), Some(b) if b.is_ascii_digit()) {
            self.pos += 1;
        }
        let text = std::str::from_utf8(&self.src[start..self.pos])?;
        Ok(PExpr::Const(text.parse::<i64>().context("十进制常数溢出")?))
    }
}

// -------------------------------------------------------------- 中间表示转换

pub(super) fn to_poly3(expr: &PExpr) -> Result<PolyExpr> {
    match expr {
        PExpr::Const(value) => Ok(PolyExpr::constant(norm3(*value))),
        PExpr::Var(var) if var.0 == 0 => Ok(PolyExpr::X),
        PExpr::Var(var) => bail!("GF(3) 后端只支持单变量 x，表达式里出现了 {}", var.name()),
        PExpr::Add(a, b) => Ok(PolyExpr::plus(to_poly3(a)?, to_poly3(b)?)),
        PExpr::Sub(a, b) => Ok(PolyExpr::plus(
            to_poly3(a)?,
            PolyExpr::times(PolyExpr::constant(-1), to_poly3(b)?),
        )),
        PExpr::Mul(a, b) => Ok(PolyExpr::times(to_poly3(a)?, to_poly3(b)?)),
        PExpr::Pow(base, exp) => Ok(PolyExpr::pow(to_poly3(base)?, *exp as usize)),
        PExpr::Neg(inner) => Ok(PolyExpr::times(PolyExpr::constant(-1), to_poly3(inner)?)),
    }
}

/// `GF(3)` 常数归一：库里的系数是**平衡三进制** `-1 / 0 / 1`，
/// 所以 `2` 要映成 `-1`，`5` 映成 `-1`，`-4` 映成 `-1`。
fn norm3(value: i64) -> i8 {
    match value.rem_euclid(3) {
        0 => 0,
        1 => 1,
        _ => -1,
    }
}

pub(super) fn to_poly2(expr: &PExpr, field: Gf2) -> Result<Poly2Expr> {
    match expr {
        PExpr::Const(value) => {
            if *value < 0 {
                bail!(
                    "GF(2^{}) 里没有负数常数（{value}）：特征 2 下 `a - b` 就是 `a + b`",
                    field.width()
                );
            }
            let limit = i64::from(field.mask());
            if *value > limit {
                bail!(
                    "常数 {value} 超出 GF(2^{}) 的表示范围 0..={limit}",
                    field.width()
                );
            }
            Ok(Poly2Expr::Const(*value as u8))
        }
        PExpr::Var(var) if var.0 == 0 => Ok(Poly2Expr::X),
        PExpr::Var(var) => bail!("GF(2^k) 后端只支持单变量 x，表达式里出现了 {}", var.name()),
        PExpr::Add(a, b) => Ok(to_poly2(a, field)?.plus(to_poly2(b, field)?)),
        PExpr::Sub(a, b) => Ok(to_poly2(a, field)?.plus(to_poly2(b, field)?)),
        PExpr::Mul(a, b) => Ok(to_poly2(a, field)?.times(to_poly2(b, field)?)),
        PExpr::Pow(base, exp) => Ok(to_poly2(base, field)?.pow(*exp)),
        // 特征 2 下 `-a` 就是 `a`；负数常数的检查在上面 `Const` 分支里
        // 也不会触发（`-1` 是一元负号，不是字面负数），所以这里直接消掉。
        PExpr::Neg(inner) => to_poly2(inner, field),
    }
}

// -------------------------------------------------------------------- 渲染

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

#[cfg(test)]
mod tests {
    use super::*;
    use crate::prove::PExpr;

    #[test]
    fn parses_operator_precedence() {
        let expr = parse_source("x + 2 * x^2").unwrap();
        assert_eq!(
            expr,
            PExpr::Add(
                Box::new(PExpr::Var(Var::X)),
                Box::new(PExpr::Mul(
                    Box::new(PExpr::Const(2)),
                    Box::new(PExpr::Pow(Box::new(PExpr::Var(Var::X)), 2)),
                )),
            )
        );
    }

    #[test]
    fn minus_binds_looser_than_pow() {
        let expr = parse_source("-x^2").unwrap();
        assert_eq!(
            expr,
            PExpr::Neg(Box::new(PExpr::Pow(Box::new(PExpr::Var(Var::X)), 2)))
        );
    }

    #[test]
    fn hex_constants_parse() {
        assert_eq!(parse_source("0x11b").unwrap(), PExpr::Const(0x11b));
    }

    #[test]
    fn trailing_garbage_is_rejected() {
        assert!(parse_source("x +").is_err());
        assert!(parse_source("(x+1").is_err());
    }

    #[test]
    fn gf3_normalizes_constants_to_balanced_ternary() {
        assert_eq!(norm3(2), -1, "2 与 -1 在 GF(3) 里是同一个元素");
        assert_eq!(norm3(5), -1);
        assert_eq!(norm3(-1), -1);
        assert_eq!(norm3(-3), 0);
        assert_eq!(norm3(4), 1);
    }
}
