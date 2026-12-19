//! `trit prove --normalize LHS RHS`：两侧分别化为规范有理式，判等价 / 不等价。
//!
//! 等价证书 `kind = "rational-equivalence"` 同时携带两侧规范形和重复字段，`--check`
//! 重算两侧并核对；`different` 还必须携带一个非负整数反例点，供 Rust 与 Lean 独立代入复核。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::{Map, Value, json};
use trit_mdd::{VAR_COUNT, Var};

use super::int::terms_json;
use super::normalize::{NormError, Normalized, compute};
use super::report::{Note, report};
use super::source::parse_source;
use super::{PExpr, ProveArgs, base_json, emit, witness};

struct Counterexample {
    point: [i64; VAR_COUNT],
    lhs: String,
    rhs: String,
}

pub(super) fn run(args: &ProveArgs) -> Result<()> {
    let Some(left_src) = &args.left else {
        bail!("--normalize 需要一到两个表达式");
    };
    let Some(right_src) = &args.right else {
        bail!("内部错误：双表达式模式缺少右侧");
    };
    let left = match compute(left_src, args.limits.max_terms) {
        Ok(value) => value,
        Err(error) => return unknown(args, left_src, right_src, "左侧", &error),
    };
    let right = match compute(right_src, args.limits.max_terms) {
        Ok(value) => value,
        Err(error) => return unknown(args, left_src, right_src, "右侧", &error),
    };
    let equal = left.num == right.num && left.den == right.den;
    let mut text = String::new();
    let _ = writeln!(text, "左侧规范形：{}", left.text);
    let _ = writeln!(text, "右侧规范形：{}", right.text);
    let _ = writeln!(text, "  后端：Z[x,…] 展开 + 本原伪余式 GCD");
    let _ = writeln!(
        text,
        "  约分：左 = {}，右 = {}",
        if left.cancelled {
            "已化简"
        } else {
            "已是互素形式"
        },
        if right.cancelled {
            "已化简"
        } else {
            "已是互素形式"
        }
    );
    let mut json = base_json("normalize", left_src, right_src, None);
    let mut certificate = Map::new();
    certificate.insert("kind".into(), json!("rational-equivalence"));
    certificate.insert("equal".into(), json!(equal));
    for (prefix, value) in [("left", &left), ("right", &right)] {
        let fields = side_map(prefix, value);
        for (key, item) in &fields {
            certificate.insert(key.clone(), item.clone());
            json[key.as_str()] = item.clone();
        }
    }
    json["certificate"] = Value::Object(certificate);
    if equal {
        json["verdict"] = json!("equivalent");
        let _ = writeln!(text, "  判定：等价（两侧规范形一致）");
    } else {
        let (Ok(expression_lhs), Ok(expression_rhs)) =
            (parse_source(left_src), parse_source(right_src))
        else {
            return unknown_detail(
                args,
                left_src,
                right_src,
                "no-counterexample",
                "表达式无法重新解析",
            );
        };
        let Some(cex) = find_counterexample(&expression_lhs, &expression_rhs) else {
            let detail =
                "规范形不同，但有限搜索没找到非负整数反例点；不落无法独立复核的 different 证书";
            return unknown_detail(args, left_src, right_src, "no-counterexample", detail);
        };
        let _ = writeln!(
            text,
            "  判定：不等价（两侧规范形不同；反例 {}：左 = {}，右 = {}）",
            render_point(&cex.point),
            cex.lhs,
            cex.rhs
        );
        json["verdict"] = json!("different");
        json["counterexample"] = json!({
            "kind": "integer-witness",
            "point": point_json(&cex.point),
            "lhs": cex.lhs,
            "rhs": cex.rhs,
        });
    }
    emit(&json, &text, args)?;
    if equal { Ok(()) } else { std::process::exit(2) }
}

fn side_map(prefix: &str, value: &Normalized) -> Map<String, Value> {
    let mut map = Map::new();
    map.insert(format!("{prefix}_vars"), json!(value.vars));
    map.insert(format!("{prefix}_cancelled"), json!(value.cancelled));
    map.insert(format!("{prefix}_text"), json!(value.text));
    map.insert(format!("{prefix}_numerator"), terms_json(&value.num));
    map.insert(format!("{prefix}_denominator"), terms_json(&value.den));
    map
}

fn reason_of(error: &NormError) -> (&'static str, &'static str) {
    match error {
        NormError::Budget { .. } => ("term-budget", "调大 --max-terms，或缩小表达式规模"),
        NormError::Math(trit_mdd::ratfunc::RatError::ZeroDenominator) => {
            ("zero-denominator", "分母恒为零，这个式子没有定义")
        }
        NormError::Math(trit_mdd::ratfunc::RatError::Overflow(_)) => {
            ("overflow", "缩小规模：整数中间系数越过 i128 上限")
        }
        NormError::Math(trit_mdd::ratfunc::RatError::Inexact) => {
            ("inexact", "内部不变量被破坏，未产出结论")
        }
        NormError::Parse(_) => ("parse", "检查表达式语法"),
    }
}

fn unknown(args: &ProveArgs, left: &str, right: &str, side: &str, error: &NormError) -> Result<()> {
    let (kind, hint) = reason_of(error);
    let detail = format!("{side}：{error}");
    emit_unknown(args, left, right, kind, &detail, hint)
}

fn unknown_detail(
    args: &ProveArgs,
    left: &str,
    right: &str,
    kind: &str,
    detail: &str,
) -> Result<()> {
    let hint = match kind {
        "no-counterexample" => "尝试更简单的等价表达式，或先用单表达式 --normalize 查看规范形",
        "parse" => "检查表达式语法",
        _ => "检查输入表达式",
    };
    emit_unknown(args, left, right, kind, detail, hint)
}

fn emit_unknown(
    args: &ProveArgs,
    left: &str,
    right: &str,
    kind: &str,
    detail: &str,
    hint: &str,
) -> Result<()> {
    let mut json = base_json("normalize", left, right, None);
    json["verdict"] = json!("unknown");
    json["reason"] = json!({"kind": kind, "detail": detail});
    let mut text = String::new();
    let _ = writeln!(text, "判不了：{left} ≟ {right}");
    let _ = writeln!(text, "  后端：Z[x,…] 有理式规范形");
    let _ = writeln!(text, "  原因：{detail}");
    let _ = writeln!(text, "  提示：{hint}");
    emit(&json, &text, args)?;
    std::process::exit(1)
}

fn find_counterexample(lhs: &PExpr, rhs: &PExpr) -> Option<Counterexample> {
    let mut used = [false; VAR_COUNT];
    lhs.collect_vars(&mut used);
    rhs.collect_vars(&mut used);
    let axes: Vec<usize> = (0..VAR_COUNT).filter(|&axis| used[axis]).collect();
    let (max, budget) = if axes.len() <= 3 {
        (16, 20_000)
    } else {
        (4, 20_000)
    };
    let mut budget = budget;
    let mut point = [0i64; VAR_COUNT];
    if let Some(found) = search_grid(lhs, rhs, &axes, max, &mut point, &mut budget) {
        return Some(found);
    }
    let mut state: u64 = 0x9e37_79b9_7f4a_7c15;
    for _ in 0..20_000 {
        for axis in &axes {
            state = state
                .wrapping_mul(6364136223846793005)
                .wrapping_add(1442695040888963407);
            point[*axis] = ((state >> 33) % 17) as i64;
        }
        if let Some(found) = check_point(lhs, rhs, &point) {
            return Some(found);
        }
    }
    None
}

fn search_grid(
    lhs: &PExpr,
    rhs: &PExpr,
    axes: &[usize],
    max: i64,
    point: &mut [i64; VAR_COUNT],
    budget: &mut usize,
) -> Option<Counterexample> {
    fn go(
        lhs: &PExpr,
        rhs: &PExpr,
        axes: &[usize],
        max: i64,
        at: usize,
        point: &mut [i64; VAR_COUNT],
        budget: &mut usize,
    ) -> Option<Counterexample> {
        if at == axes.len() {
            if *budget == 0 {
                return None;
            }
            *budget -= 1;
            return check_point(lhs, rhs, point);
        }
        for value in 0..=max {
            point[axes[at]] = value;
            if let Some(found) = go(lhs, rhs, axes, max, at + 1, point, budget) {
                return Some(found);
            }
            if *budget == 0 {
                break;
            }
        }
        None
    }
    go(lhs, rhs, axes, max, 0, point, budget)
}

fn check_point(lhs: &PExpr, rhs: &PExpr, point: &[i64; VAR_COUNT]) -> Option<Counterexample> {
    let left = witness::eval(lhs, point)?;
    let right = witness::eval(rhs, point)?;
    if left.den == 0 || right.den == 0 || left.same(&right) != Some(false) {
        return None;
    }
    Some(Counterexample {
        point: *point,
        lhs: left.to_string(),
        rhs: right.to_string(),
    })
}

fn point_json(point: &[i64; VAR_COUNT]) -> Value {
    let mut map = Map::new();
    for (axis, value) in point.iter().enumerate() {
        if axis < 3 || *value != 0 {
            map.insert(Var(axis as u8).name().to_string(), json!(value));
        }
    }
    Value::Object(map)
}

fn render_point(point: &[i64; VAR_COUNT]) -> String {
    format!("x = {}, y = {}, z = {}", point[0], point[1], point[2])
}

fn parse_point(value: &Value) -> Result<[i64; VAR_COUNT]> {
    let object = value.as_object().context("反例缺少 point 对象")?;
    let mut point = [0i64; VAR_COUNT];
    for (axis, slot) in point.iter_mut().enumerate() {
        let name = Var(axis as u8).name();
        match object.get(name) {
            Some(item) => {
                *slot = item
                    .as_i64()
                    .with_context(|| format!("反例 point.{name} 应为整数"))?;
            }
            None if axis < 3 => bail!("反例缺少 point.{name}"),
            None => {}
        }
    }
    if point.iter().any(|&value| value < 0) {
        bail!("反例点必须是非负整数");
    }
    Ok(point)
}

pub(super) fn check(value: &Value, lhs_src: &str, rhs_src: &str, verdict: &str) -> Result<Note> {
    if verdict != "equivalent" && verdict != "different" {
        bail!("规范形判等证书结论 {verdict:?} 应为 equivalent 或 different");
    }
    let left = compute(lhs_src, usize::MAX).map_err(|error| anyhow::anyhow!("{error}"))?;
    let right = compute(rhs_src, usize::MAX).map_err(|error| anyhow::anyhow!("{error}"))?;
    let equal = left.num == right.num && left.den == right.den;
    if (verdict == "equivalent") != equal {
        bail!("证书结论 {verdict} 与复算的规范形是否一致不符");
    }
    let certificate = &value["certificate"];
    if certificate["kind"] != "rational-equivalence" {
        bail!(
            "未知证书种类 {:?}",
            certificate["kind"].as_str().unwrap_or("未写")
        );
    }
    if certificate["equal"] != json!(equal) {
        bail!("证书里的 equal 与复算结果不一致");
    }
    check_side(value, certificate, "left", &left, "左侧")?;
    check_side(value, certificate, "right", &right, "右侧")?;
    if equal {
        if value.get("counterexample").is_some() {
            bail!("equivalent 证书不应带反例");
        }
    } else {
        check_counterexample(value, lhs_src, rhs_src)?;
    }
    report(
        Ok(if equal { "equivalent" } else { "different" }),
        "normalize",
        None,
    )
}

fn check_side(
    value: &Value,
    certificate: &Value,
    prefix: &str,
    normalized: &Normalized,
    label: &str,
) -> Result<()> {
    let expected_text = json!(normalized.text);
    if !side_eq(certificate, prefix, "text", &expected_text)
        || !side_eq(value, prefix, "text", &expected_text)
    {
        bail!("证书里的{label}规范形文本与复算结果不一致");
    }
    let numerator = terms_json(&normalized.num);
    let denominator = terms_json(&normalized.den);
    if !side_eq(certificate, prefix, "numerator", &numerator)
        || !side_eq(certificate, prefix, "denominator", &denominator)
        || !side_eq(value, prefix, "numerator", &numerator)
        || !side_eq(value, prefix, "denominator", &denominator)
    {
        bail!("证书里的{label}分子/分母项表与复算结果不一致");
    }
    if !side_eq(certificate, prefix, "vars", &json!(normalized.vars))
        || !side_eq(value, prefix, "vars", &json!(normalized.vars))
    {
        bail!("证书里的{label}变量表与复算结果不一致");
    }
    if !side_eq(
        certificate,
        prefix,
        "cancelled",
        &json!(normalized.cancelled),
    ) || !side_eq(value, prefix, "cancelled", &json!(normalized.cancelled))
    {
        bail!("证书里的{label} cancelled 与复算结果不一致");
    }
    Ok(())
}

fn side_eq(value: &Value, prefix: &str, name: &str, expected: &Value) -> bool {
    value.get(format!("{prefix}_{name}").as_str()) == Some(expected)
}

fn check_counterexample(value: &Value, lhs_src: &str, rhs_src: &str) -> Result<()> {
    let counterexample = &value["counterexample"];
    if counterexample["kind"] != "integer-witness" {
        bail!("different 证书缺少 integer-witness 反例");
    }
    let point = parse_point(&counterexample["point"])?;
    let lhs = parse_source(lhs_src)?;
    let rhs = parse_source(rhs_src)?;
    let left = witness::eval(&lhs, &point).context("代入左侧失败（溢出）")?;
    let right = witness::eval(&rhs, &point).context("代入右侧失败（溢出）")?;
    if left.den == 0 || right.den == 0 {
        bail!("反例点落在分母零点上，两侧没有定义");
    }
    if left.same(&right) != Some(false) {
        bail!("证书声称不等价，但反例代入后两侧相等：{left}");
    }
    if counterexample["lhs"].as_str() != Some(&left.to_string())
        || counterexample["rhs"].as_str() != Some(&right.to_string())
    {
        bail!("证书里的反例数值与复算结果不一致：左 = {left}，右 = {right}");
    }
    Ok(())
}
