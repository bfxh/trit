//! `Z[x_0..x_7]` 上的有理函数规范形：展开分子分母，约去最大公因子。
//!
//! 判定恒等式只回答「等不等」；这里回答「最简是什么」。输入是一个有理函数
//! `num/den`，输出满足三条：
//!
//! 1. 分子、分母都是 `Z` 上的稀疏展开多项式；
//! 2. 分子与分母的最大公因子（含整数内容）已经约掉，零分子写成 `0/1`；
//! 3. 分母首项系数为正（乘 `-1` 的规范自由度被钉死）。
//!
//! 多变量 GCD 用经典的本原伪余式序列：把多项式看成主变量 `x_k` 上、系数在
//! `Z[其余变量]` 里的多项式，先取内容（系数多项式递归求 GCD），再对主变量做
//! 伪除法并逐轮取本原部分。过程中系数一旦越过 `i128` 就如实报溢出，不猜。
//!
//! 边界：`num/den` 只表示有理函数，不保证分母为零处有定义；`i128` 之外的
//! 中间系数会让本后端报 `Overflow`，与 `MultiPoly` 的整数后端口径一致。

use std::collections::BTreeMap;
use std::collections::btree_map::Entry;
use std::fmt;

use crate::multipoly::{IntOverflow, MultiPoly};
use crate::term::{Term, VAR_COUNT};

type Poly = BTreeMap<Term, i128>;

/// 规范形结果：`num / den`，分母非零且首项系数为正。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RatFunc {
    /// 已经约分的分子。
    pub num: MultiPoly,
    /// 已经约分的分母；恒不为零。
    pub den: MultiPoly,
}

/// 有理函数规范化失败的原因。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RatError {
    /// 中间系数越过 `i128` 或指数越过 `u16`。
    Overflow(IntOverflow),
    /// 分母恒为零，这个有理函数没有定义。
    ZeroDenominator,
    /// 内部本原部分/内容应当整除而没有整除（不变量被破坏）。
    Inexact,
}

impl fmt::Display for RatError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Overflow(reason) => write!(f, "{reason}"),
            Self::ZeroDenominator => f.write_str("分母恒为零，这个式子没有定义"),
            Self::Inexact => f.write_str("多项式约分内部出现不整除"),
        }
    }
}

impl std::error::Error for RatError {}

impl From<IntOverflow> for RatError {
    fn from(reason: IntOverflow) -> Self {
        Self::Overflow(reason)
    }
}

/// 把 `num/den` 化为规范有理式。
pub fn simplify_rat(num: &MultiPoly, den: &MultiPoly) -> Result<RatFunc, RatError> {
    let n = to_map(num);
    let d = to_map(den);
    if d.is_empty() {
        return Err(RatError::ZeroDenominator);
    }
    if n.is_empty() {
        return Ok(RatFunc {
            num: MultiPoly::zero(),
            den: MultiPoly::one(),
        });
    }
    let g = gcd_map(&n, &d)?;
    let mut nq = exact_div_poly(&n, &g)?.ok_or(RatError::Inexact)?;
    let mut dq = exact_div_poly(&d, &g)?.ok_or(RatError::Inexact)?;
    if leading_coeff(&dq).is_some_and(|coeff| coeff < 0) {
        nq = neg_poly(&nq)?;
        dq = neg_poly(&dq)?;
    }
    Ok(RatFunc {
        num: to_multi(&nq),
        den: to_multi(&dq),
    })
}

/// 两个多项式在 `Z[x_0..x_7]` 上的最大公因子（含整数内容，首项为正）。
pub fn gcd_poly(a: &MultiPoly, b: &MultiPoly) -> Result<MultiPoly, RatError> {
    let pa = to_map(a);
    let pb = to_map(b);
    Ok(to_multi(&gcd_map(&pa, &pb)?))
}

fn to_map(poly: &MultiPoly) -> Poly {
    poly.terms().map(|(&term, &coeff)| (term, coeff)).collect()
}

fn to_multi(poly: &Poly) -> MultiPoly {
    let terms: Vec<(Term, i128)> = poly.iter().map(|(&term, &coeff)| (term, coeff)).collect();
    MultiPoly::from_terms(&terms)
}

fn overflow(term: &Term) -> IntOverflow {
    IntOverflow { term: *term }
}

fn leading_coeff(poly: &Poly) -> Option<i128> {
    poly.iter().next_back().map(|(_, &coeff)| coeff)
}

fn insert(out: &mut Poly, term: Term, value: i128) -> Result<(), IntOverflow> {
    if value == 0 {
        return Ok(());
    }
    match out.entry(term) {
        Entry::Vacant(slot) => {
            slot.insert(value);
            Ok(())
        }
        Entry::Occupied(mut slot) => {
            let sum = slot
                .get()
                .checked_add(value)
                .ok_or_else(|| overflow(&term))?;
            if sum == 0 {
                slot.remove();
            } else {
                *slot.get_mut() = sum;
            }
            Ok(())
        }
    }
}

fn neg_poly(poly: &Poly) -> Result<Poly, IntOverflow> {
    let mut out = Poly::new();
    for (&term, &coeff) in poly {
        out.insert(term, coeff.checked_neg().ok_or_else(|| overflow(&term))?);
    }
    Ok(out)
}

fn add_poly(lhs: &Poly, rhs: &Poly) -> Result<Poly, IntOverflow> {
    let mut out = lhs.clone();
    for (&term, &coeff) in rhs {
        insert(&mut out, term, coeff)?;
    }
    Ok(out)
}

fn mul_poly(lhs: &Poly, rhs: &Poly) -> Result<Poly, IntOverflow> {
    let mut out = Poly::new();
    for (&lt, &lc) in lhs {
        for (&rt, &rc) in rhs {
            let mut term = [0u16; VAR_COUNT];
            for axis in 0..VAR_COUNT {
                term[axis] = lt[axis]
                    .checked_add(rt[axis])
                    .ok_or_else(|| overflow(&lt))?;
            }
            let value = lc.checked_mul(rc).ok_or_else(|| overflow(&term))?;
            insert(&mut out, term, value)?;
        }
    }
    Ok(out)
}

fn positive_leading(poly: &mut Poly) -> Result<(), IntOverflow> {
    if leading_coeff(poly).is_some_and(|coeff| coeff < 0) {
        *poly = neg_poly(poly)?;
    }
    Ok(())
}

fn gcd_u128(mut a: u128, mut b: u128) -> u128 {
    while b != 0 {
        let r = a % b;
        a = b;
        b = r;
    }
    a
}

fn exact_div_poly(lhs: &Poly, rhs: &Poly) -> Result<Option<Poly>, IntOverflow> {
    let Some((&leading_rhs_term, &leading_rhs_coeff)) = rhs.iter().next_back() else {
        return Ok(None);
    };
    let mut remainder = lhs.clone();
    let mut quotient = Poly::new();
    while let Some((&leading_term, &leading_coeff)) = remainder.iter().next_back() {
        if leading_coeff % leading_rhs_coeff != 0 {
            return Ok(None);
        }
        let mut q_term = [0u16; VAR_COUNT];
        for axis in 0..VAR_COUNT {
            if leading_term[axis] < leading_rhs_term[axis] {
                return Ok(None);
            }
            q_term[axis] = leading_term[axis] - leading_rhs_term[axis];
        }
        let q_coeff = leading_coeff / leading_rhs_coeff;
        insert(&mut quotient, q_term, q_coeff)?;
        for (&term, &coeff) in rhs {
            let mut product_term = [0u16; VAR_COUNT];
            for axis in 0..VAR_COUNT {
                product_term[axis] = term[axis]
                    .checked_add(q_term[axis])
                    .ok_or_else(|| overflow(&term))?;
            }
            let product = q_coeff
                .checked_mul(coeff)
                .ok_or_else(|| overflow(&product_term))?;
            insert(
                &mut remainder,
                product_term,
                product
                    .checked_neg()
                    .ok_or_else(|| overflow(&product_term))?,
            )?;
        }
    }
    Ok(Some(quotient))
}

fn highest_var(poly: &Poly) -> Option<usize> {
    poly.keys()
        .filter_map(|term| term.iter().rposition(|&exp| exp != 0))
        .max()
}

fn split_by_var(poly: &Poly, axis: usize) -> Result<BTreeMap<u16, Poly>, IntOverflow> {
    let mut out: BTreeMap<u16, Poly> = BTreeMap::new();
    for (&term, &coeff) in poly {
        let degree = term[axis];
        let mut rest = term;
        rest[axis] = 0;
        let slot = out.entry(degree).or_default();
        insert(slot, rest, coeff)?;
    }
    out.retain(|_, coeff| !coeff.is_empty());
    Ok(out)
}

fn join_by_var(parts: &BTreeMap<u16, Poly>, axis: usize) -> Result<Poly, IntOverflow> {
    let mut out = Poly::new();
    for (&degree, coeff) in parts {
        for (&term, &value) in coeff {
            let mut whole = term;
            whole[axis] = whole[axis]
                .checked_add(degree)
                .ok_or_else(|| overflow(&term))?;
            insert(&mut out, whole, value)?;
        }
    }
    Ok(out)
}

/// 把多项式当主变量 `axis` 的一元式，取各系数在低维环上的 GCD（内容）。
fn content_in_var(poly: &Poly, axis: usize) -> Result<Poly, IntOverflow> {
    let parts = split_by_var(poly, axis)?;
    let mut iter = parts.values();
    let Some(first) = iter.next() else {
        return Ok(Poly::new());
    };
    let mut content = first.clone();
    positive_leading(&mut content)?;
    for coeff in iter {
        content = gcd_map(&content, coeff)?;
        if content.len() == 1
            && content
                .get(&[0u16; VAR_COUNT])
                .is_some_and(|&value| value == 1)
        {
            break;
        }
    }
    Ok(content)
}

fn primitive_part_in_var(poly: &Poly, axis: usize) -> Result<Poly, IntOverflow> {
    let content = content_in_var(poly, axis)?;
    let Some(mut part) = exact_div_poly(poly, &content)? else {
        return Err(overflow(poly.keys().next().unwrap()));
    };
    positive_leading(&mut part)?;
    Ok(part)
}

fn degree_in(poly: &Poly, axis: usize) -> u16 {
    poly.keys().map(|term| term[axis]).max().unwrap_or(0)
}

fn pseudo_remainder(lhs: &Poly, rhs: &Poly, axis: usize) -> Result<Poly, IntOverflow> {
    let mut rem = split_by_var(lhs, axis)?;
    let divisor = split_by_var(rhs, axis)?;
    let Some((&divisor_degree, divisor_lc)) = divisor.iter().next_back() else {
        return Err(overflow(lhs.keys().next().unwrap()));
    };
    while let Some((&degree, leading)) = rem.iter().next_back() {
        if degree < divisor_degree {
            break;
        }
        let leading = leading.clone();
        let mut next: BTreeMap<u16, Poly> = BTreeMap::new();
        for (&part_degree, coeff) in &rem {
            let scaled = mul_poly(coeff, divisor_lc)?;
            add_part(&mut next, part_degree, &scaled)?;
        }
        let shift = degree - divisor_degree;
        for (&part_degree, coeff) in &divisor {
            let product = mul_poly(&leading, coeff)?;
            let negated = neg_poly(&product)?;
            add_part(&mut next, part_degree + shift, &negated)?;
        }
        next.retain(|_, coeff| !coeff.is_empty());
        rem = next;
    }
    join_by_var(&rem, axis)
}

fn add_part(parts: &mut BTreeMap<u16, Poly>, degree: u16, coeff: &Poly) -> Result<(), IntOverflow> {
    match parts.entry(degree) {
        Entry::Vacant(slot) => {
            slot.insert(coeff.clone());
        }
        Entry::Occupied(mut slot) => {
            let sum = add_poly(slot.get(), coeff)?;
            if sum.is_empty() {
                slot.remove();
            } else {
                *slot.get_mut() = sum;
            }
        }
    }
    Ok(())
}

/// 两个本原多项式在 `Z[低维变量][x_axis]` 上的最大公因子（本原伪余式序列）。
fn primitive_gcd(lhs: &Poly, rhs: &Poly, axis: usize) -> Result<Poly, IntOverflow> {
    let mut left = primitive_part_in_var(lhs, axis)?;
    let mut right = primitive_part_in_var(rhs, axis)?;
    if degree_in(&left, axis) < degree_in(&right, axis) {
        std::mem::swap(&mut left, &mut right);
    }
    while !right.is_empty() {
        let rem = pseudo_remainder(&left, &right, axis)?;
        if rem.is_empty() {
            return primitive_part_in_var(&right, axis);
        }
        left = right;
        right = primitive_part_in_var(&rem, axis)?;
    }
    primitive_part_in_var(&left, axis)
}

fn gcd_map(lhs: &Poly, rhs: &Poly) -> Result<Poly, IntOverflow> {
    if lhs.is_empty() {
        let mut out = rhs.clone();
        positive_leading(&mut out)?;
        return Ok(out);
    }
    if rhs.is_empty() {
        let mut out = lhs.clone();
        positive_leading(&mut out)?;
        return Ok(out);
    }
    let Some(axis) = highest_var(lhs).into_iter().chain(highest_var(rhs)).max() else {
        let lc = lhs.values().next().copied().unwrap_or(0).unsigned_abs();
        let rc = rhs.values().next().copied().unwrap_or(0).unsigned_abs();
        let content = gcd_u128(lc, rc);
        let value = i128::try_from(content).map_err(|_| overflow(lhs.keys().next().unwrap()))?;
        return Ok(to_map(&MultiPoly::constant(value)));
    };
    let lhs_content = content_in_var(lhs, axis)?;
    let rhs_content = content_in_var(rhs, axis)?;
    let lhs_primitive =
        exact_div_poly(lhs, &lhs_content)?.ok_or_else(|| overflow(lhs.keys().next().unwrap()))?;
    let rhs_primitive =
        exact_div_poly(rhs, &rhs_content)?.ok_or_else(|| overflow(rhs.keys().next().unwrap()))?;
    let common_content = gcd_map(&lhs_content, &rhs_content)?;
    let common_primitive = primitive_gcd(&lhs_primitive, &rhs_primitive, axis)?;
    let mut out = mul_poly(&common_content, &common_primitive)?;
    positive_leading(&mut out)?;
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn poly(terms: &[(Term, i128)]) -> MultiPoly {
        MultiPoly::from_terms(terms)
    }

    fn constant(value: i128) -> MultiPoly {
        MultiPoly::constant(value)
    }

    fn var(axis: usize) -> MultiPoly {
        let mut term = [0u16; VAR_COUNT];
        term[axis] = 1;
        poly(&[(term, 1)])
    }

    fn one() -> MultiPoly {
        MultiPoly::constant(1)
    }

    #[test]
    fn cancels_univariate_factor() {
        // (x^2 - 1)/(x - 1) -> x + 1
        let x = var(0);
        let num = x.pow(2).unwrap().sub(&one()).unwrap();
        let den = x.sub(&one()).unwrap();
        let result = simplify_rat(&num, &den).unwrap();
        assert_eq!(result.den, one());
        assert_eq!(result.num, x.add(&one()).unwrap());
    }

    #[test]
    fn cancels_multivariate_factor() {
        // (x^2 - y^2)/(x - y) -> x + y
        let x = var(0);
        let y = var(1);
        let num = x.pow(2).unwrap().sub(&y.pow(2).unwrap()).unwrap();
        let den = x.sub(&y).unwrap();
        let result = simplify_rat(&num, &den).unwrap();
        assert_eq!(result.den, one());
        assert_eq!(result.num, x.add(&y).unwrap());
    }

    #[test]
    fn cancels_content_and_sign() {
        // (2x + 2)/(4x + 4) -> 1/2
        let x = var(0);
        let num = x.mul(&constant(2)).unwrap().add(&constant(2)).unwrap();
        let den = x.mul(&constant(4)).unwrap().add(&constant(4)).unwrap();
        let result = simplify_rat(&num, &den).unwrap();
        assert_eq!(result.num, one());
        assert_eq!(result.den, constant(2));

        // (x - 1)/(1 - x) -> -1
        let x = var(0);
        let num = x.sub(&one()).unwrap();
        let den = one().sub(&x).unwrap();
        let result = simplify_rat(&num, &den).unwrap();
        assert_eq!(result.num, constant(-1));
        assert_eq!(result.den, one());
    }

    #[test]
    fn keeps_irreducible_and_canonicalizes_zero() {
        let x = var(0);
        let y = var(1);
        let num = x.add(&one()).unwrap();
        let den = y.add(&constant(2)).unwrap();
        let result = simplify_rat(&num, &den).unwrap();
        assert_eq!(result.num, num);
        assert_eq!(result.den, den);

        let result = simplify_rat(&MultiPoly::zero(), &den).unwrap();
        assert_eq!(result.num, MultiPoly::zero());
        assert_eq!(result.den, one());
        assert_eq!(
            simplify_rat(&num, &MultiPoly::zero()),
            Err(RatError::ZeroDenominator)
        );
    }

    #[test]
    fn cancels_monomial_and_three_variable_factors() {
        // (x*y)/(x*z) -> y/z
        let x = var(0);
        let y = var(1);
        let z = var(2);
        let result = simplify_rat(&x.mul(&y).unwrap(), &x.mul(&z).unwrap()).unwrap();
        assert_eq!(result.num, y);
        assert_eq!(result.den, z);

        // (x^2 - y^2)(z + 1) / ((x - y)(z + 1)) -> x + y
        let num = x
            .pow(2)
            .unwrap()
            .sub(&y.pow(2).unwrap())
            .unwrap()
            .mul(&z.add(&one()).unwrap())
            .unwrap();
        let den = x.sub(&y).unwrap().mul(&z.add(&one()).unwrap()).unwrap();
        let result = simplify_rat(&num, &den).unwrap();
        assert_eq!(result.num, x.add(&y).unwrap());
        assert_eq!(result.den, one());
    }

    #[test]
    fn gcd_is_symmetric_and_positive() {
        let x = var(0);
        let y = var(1);
        let common = x.add(&y).unwrap();
        let a = common.pow(2).unwrap().mul(&x).unwrap();
        let b = common.mul(&y).unwrap();
        let g1 = gcd_poly(&a, &b).unwrap();
        let g2 = gcd_poly(&b, &a).unwrap();
        assert_eq!(g1, g2);
        assert_eq!(g1, common);

        // x + y 与 x - y 互素，整数内容也一并计入。
        assert_eq!(
            gcd_poly(&x.add(&y).unwrap(), &x.sub(&y).unwrap()).unwrap(),
            one()
        );
        let content = x.mul(&constant(2)).unwrap().add(&constant(2)).unwrap();
        let scaled = x.mul(&constant(4)).unwrap().add(&constant(4)).unwrap();
        assert_eq!(gcd_poly(&content, &scaled).unwrap(), content);
    }

    #[test]
    fn simplify_is_idempotent() {
        let x = var(0);
        let y = var(1);
        let num = x
            .pow(2)
            .unwrap()
            .sub(&y.pow(2).unwrap())
            .unwrap()
            .mul(&x.add(&constant(3)).unwrap())
            .unwrap();
        let den = x
            .sub(&y)
            .unwrap()
            .mul(&x.add(&constant(3)).unwrap())
            .unwrap()
            .mul(&constant(2))
            .unwrap();
        let once = simplify_rat(&num, &den).unwrap();
        let twice = simplify_rat(&once.num, &once.den).unwrap();
        assert_eq!(once, twice);
        assert_eq!(once.num, x.add(&y).unwrap());
        assert_eq!(once.den, constant(2));
    }
}
