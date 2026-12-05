//! `prove` 子命令：多项式恒等式判定与可复核证书。
//!
//! 三个后端共用一套输入语法与同一份证书 schema：
//!
//! - `gf3`：`GF(3)[x]` 多模数残数（[`trit_mdd::residue`] / [`trit_mdd::expr`]）；
//! - `gf2`：`GF(2^k)[x]` 多模数残数（[`trit_mdd::gf2`] / [`trit_mdd::expr2`]）；
//! - `z`：`Z[x,y,z]` 整数展开（[`trit_mdd::multipoly`] / [`trit_mdd::intexpr`]）。
//!
//! 强弱的单向性：`Z[x]` 上成立 ⇒ 每个有限域上都成立，反过来不成立（`(x+1)^128 ≡ x^128+1`
//! 在 `GF(2)` 上是 Frobenius，在 `Z` 上 x^1 系数是 128）。所以域上的「证伪」可采信。
//!
//! # 为什么不是 `equiv --poly`
//!
//! `equiv` 判的是三值逻辑在 `3^n` 个赋值上的等价，输入是布尔表达式，`&` / `|` / `!`
//! 各有语义；这里判的是**多项式环**上的恒等式，`+` / `*` 是域运算。两边的 `+`
//! 根本不是一个东西，共用一个解析器只会让语义互相污染。
//!
//! # 三条不变量
//!
//! 1. 判定一出来就**当场自检**：走独立检查器复算，复算不上就报内部不一致，不打印结论；
//! 2. `--cert` 写出的证书**自包含**（后端、域、表达式原文、模数、余式表），
//!    `--check` 只读这一份文件就能复核，不依赖任何内存状态；
//! 3. 退出码：`0` 证成、`2` 证伪、`1` 判不了或输入有错——与 `equiv` 的 0/2 对齐。

use std::fmt::Write as _;
use std::path::Path;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};
use trit_mdd::{
    Certificate, Gf2, ModulusPlan, Plan2, Poly, Poly2, Refutation, ResidueCert, ResidueCert2, Var,
    Verdict, Verdict2, degree_bound, expr2, prove_poly_identity, prove_poly2_identity,
    verify_identity, verify_residue_cert2,
};

use crate::output::Format;

mod cli;
mod int;
mod source;

pub(crate) use cli::ProveArgs;

use source::{fmt_poly2, fmt_poly3, join_moduli, parse_source, parse_u16, to_poly2, to_poly3};

/// `prove` 的入口。
pub(crate) fn cmd_prove(args: &ProveArgs) -> Result<()> {
    if let Some(path) = &args.check {
        return cmd_check(path, args.format);
    }
    let (Some(left), Some(right)) = (&args.left, &args.right) else {
        bail!("prove 需要两侧表达式；只复核证书用 --check <FILE>");
    };
    if args.int {
        int::run_int(left, right, args)
    } else if args.gf2 {
        run_gf2(left, right, args)
    } else {
        run_gf3(left, right, args)
    }
}

// ---------------------------------------------------------------- GF(3) 后端

fn run_gf3(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let lhs = to_poly3(&parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?)?;
    let rhs = to_poly3(&parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?)?;
    let need = degree_bound(&lhs, &rhs);
    let target = opts.budget.unwrap_or(need);
    let plan = ModulusPlan::default_plan(target)
        .with_context(|| format!("GF(3)[x] 模数方案构造失败（总次数下限 {target}）"))?;
    let verdict = prove_poly_identity(&lhs, &rhs, &plan);

    let mut json = base_json("gf3", left, right, None);
    let mut text = String::new();
    let code = match &verdict {
        Verdict::Proven(cert) => {
            // 产出即复核：证书必须能从头复算，否则宁可报错也不打印结论。
            verify_identity(&verdict, &lhs, &rhs).context("证书自检失败（内部不一致）")?;
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(text, "  后端：GF(3)[x] 多模数残数");
            match cert {
                Certificate::Residue(c) => {
                    let total = plan.total_degree();
                    json["verdict"] = json!("proven");
                    json["total_degree"] = json!(total);
                    json["certificate"] = residue_json(
                        &poly3_json_list(&c.moduli),
                        &poly3_json_list(&c.lhs_res),
                        &poly3_json_list(&c.rhs_res),
                    );
                    let _ = writeln!(
                        text,
                        "  模数：{} 个（{}），总次数 {total} ≥ 次数上界 {need}",
                        c.moduli.len(),
                        join_moduli(&c.moduli.iter().map(fmt_poly3).collect::<Vec<_>>())
                    );
                    let _ = writeln!(text, "  证书：可复核（自检通过）");
                }
                Certificate::Identical(_) => {
                    json["verdict"] = json!("proven");
                    json["certificate"] = json!({"kind": "identical"});
                    let _ = writeln!(text, "  证书：两侧结构相同（无需残数）");
                }
                Certificate::Table(_) => unreachable!("多项式恒等不会产出穷举表证书"),
            }
            0
        }
        Verdict::Refuted(Refutation::ResidueMismatch(mismatch)) => {
            verify_identity(&verdict, &lhs, &rhs).context("反例自检失败（内部不一致）")?;
            let index = plan
                .moduli()
                .iter()
                .position(|m| m == &mismatch.modulus)
                .unwrap_or(0);
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：GF(3)[x] 多模数残数");
            let _ = writeln!(
                text,
                "  反例：模 {} 下左 = {}，右 = {}",
                fmt_poly3(&mismatch.modulus),
                fmt_poly3(&mismatch.lhs),
                fmt_poly3(&mismatch.rhs)
            );
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("refuted");
            json["counterexample"] = json!({
                "kind": "residue-mismatch",
                "index": index,
                "modulus": poly3_to_json(&mismatch.modulus),
                "lhs": poly3_to_json(&mismatch.lhs),
                "rhs": poly3_to_json(&mismatch.rhs),
            });
            json["certificate"] = json!({
                "kind": "refutation",
                "coeff_order": "low-to-high",
            });
            2
        }
        Verdict::Unknown(reason) => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：GF(3)[x] 多模数残数");
            let _ = writeln!(text, "  原因：{reason}");
            json["verdict"] = json!("unknown");
            json["reason"] = unknown_json(&reason.to_string(), need, plan.total_degree());
            1
        }
        Verdict::Refuted(Refutation::Assignment(_)) => {
            unreachable!("多项式恒等不会产出赋值反例")
        }
    };

    emit(&json, &text, opts)?;
    if code == 0 {
        Ok(())
    } else {
        std::process::exit(code)
    }
}

// ------------------------------------------------------------- GF(2^k) 后端

fn run_gf2(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let width = opts.width;
    let field = match opts.modulus.as_deref() {
        Some(text) => {
            let modulus = parse_u16(text).with_context(|| format!("约简多项式 {text:?}"))?;
            Gf2::with_modulus(width, modulus)
                .with_context(|| format!("GF(2^{width}) 的约简多项式 0x{modulus:X} 不合法"))?
        }
        None => Gf2::new(width)?,
    };
    let lhs = to_poly2(
        &parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?,
        field,
    )?;
    let rhs = to_poly2(
        &parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?,
        field,
    )?;
    let need = expr2::degree_bound(&lhs, &rhs);
    let count = opts.budget.unwrap_or(need);
    let plan = Plan2::linear(field, count).with_context(|| {
        format!(
            "GF(2^{})[x] 线性模数方案构造失败（要 {count} 个；该域只有 {} 个点，可增大 --width）",
            field.width(),
            field.points()
        )
    })?;
    let verdict = prove_poly2_identity(field, &lhs, &rhs, &plan)?;

    let mut json = base_json("gf2", left, right, Some(field));
    let mut text = String::new();
    let code = match &verdict {
        Verdict2::Proven {
            total_degree,
            certificate,
        } => {
            verify_residue_cert2(certificate, field, &lhs, &rhs)
                .context("证书自检失败（内部不一致）")?;
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(
                text,
                "  后端：GF(2^{})[x] 多模数残数（约简多项式 0x{:X}）",
                field.width(),
                field.modulus()
            );
            let _ = writeln!(
                text,
                "  模数：{} 个（{}），总次数 {total_degree} ≥ 次数上界 {need}",
                certificate.moduli.len(),
                join_moduli(
                    &certificate
                        .moduli
                        .iter()
                        .map(|p| fmt_poly2(field, p))
                        .collect::<Vec<_>>()
                )
            );
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("proven");
            json["total_degree"] = json!(total_degree);
            json["certificate"] = residue_json(
                &poly2_json_list(&certificate.moduli),
                &poly2_json_list(&certificate.lhs_res),
                &poly2_json_list(&certificate.rhs_res),
            );
            0
        }
        Verdict2::Refuted {
            index,
            modulus,
            lhs: lhs_res,
            rhs: rhs_res,
        } => {
            // 反例自检：两侧余式必须真的算出来是这个值，且真的不等。
            let check_lhs = lhs.eval_mod(field, modulus)?;
            let check_rhs = rhs.eval_mod(field, modulus)?;
            if &check_lhs != lhs_res || &check_rhs != rhs_res || lhs_res == rhs_res {
                bail!("反例自检失败（内部不一致）");
            }
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(
                text,
                "  后端：GF(2^{})[x] 多模数残数（约简多项式 0x{:X}）",
                field.width(),
                field.modulus()
            );
            let _ = writeln!(
                text,
                "  反例：模 {} 下左 = {}，右 = {}",
                fmt_poly2(field, modulus),
                fmt_poly2(field, lhs_res),
                fmt_poly2(field, rhs_res)
            );
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("refuted");
            json["counterexample"] = json!({
                "kind": "residue-mismatch",
                "index": index,
                "modulus": poly2_to_json(modulus),
                "lhs": poly2_to_json(lhs_res),
                "rhs": poly2_to_json(rhs_res),
            });
            json["certificate"] = json!({
                "kind": "refutation",
                "coeff_order": "low-to-high",
            });
            2
        }
        Verdict2::Unknown(reason) => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(
                text,
                "  后端：GF(2^{})[x] 多模数残数（约简多项式 0x{:X}）",
                field.width(),
                field.modulus()
            );
            let detail = match reason {
                trit_mdd::Unknown2::DegreeBound { need, have } => {
                    format!("模数总次数 {have} 不足以覆盖次数上界 {need}（--budget {need} 可提高）")
                }
            };
            let _ = writeln!(text, "  原因：{detail}");
            json["verdict"] = json!("unknown");
            json["reason"] = unknown_json(&detail, need, plan.total_degree());
            1
        }
    };

    emit(&json, &text, opts)?;
    if code == 0 {
        Ok(())
    } else {
        std::process::exit(code)
    }
}

// ------------------------------------------------------------------ 证书复核

/// `--check`：只读一份证书文件，重建后端与方案后复算。
pub(crate) fn cmd_check(path: &Path, format: Format) -> Result<()> {
    let text = std::fs::read_to_string(path)
        .with_context(|| format!("无法读取证书 {}", path.display()))?;
    let value: Value = serde_json::from_str(&text)
        .with_context(|| format!("证书 {} 不是合法 JSON", path.display()))?;
    let backend = value["backend"].as_str().context("证书缺少 backend")?;
    let lhs_src = value["statement"]["lhs"]
        .as_str()
        .context("证书缺少 statement.lhs")?;
    let rhs_src = value["statement"]["rhs"]
        .as_str()
        .context("证书缺少 statement.rhs")?;
    let verdict = value["verdict"].as_str().context("证书缺少 verdict")?;

    match backend {
        "gf3" => check_gf3(&value, lhs_src, rhs_src, verdict, format),
        "gf2" => check_gf2(&value, lhs_src, rhs_src, verdict, format),
        "z" => int::check_z(&value, lhs_src, rhs_src, verdict, format),
        other => bail!("未知后端 {other:?}，可选 gf3 / gf2 / z"),
    }
}

fn check_gf3(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let lhs = to_poly3(&parse_source(lhs_src)?)?;
    let rhs = to_poly3(&parse_source(rhs_src)?)?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            let result = match certificate["kind"].as_str() {
                Some("identical") => {
                    Verdict::Proven(Certificate::Identical(trit_mdd::IdenticalCert {
                        lhs: lhs.clone(),
                        rhs: rhs.clone(),
                    }))
                }
                Some("residue") => {
                    let cert = ResidueCert {
                        lhs: lhs.clone(),
                        rhs: rhs.clone(),
                        moduli: poly3_from_json_list(&certificate["moduli"])?,
                        lhs_res: poly3_from_json_list(&certificate["lhs_res"])?,
                        rhs_res: poly3_from_json_list(&certificate["rhs_res"])?,
                    };
                    Verdict::Proven(Certificate::Residue(cert))
                }
                other => bail!("未知证书种类 {other:?}"),
            };
            verify_identity(&result, &lhs, &rhs)
                .map(|()| "proven")
                .map_err(anyhow::Error::from)
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let result = Verdict::Refuted(Refutation::ResidueMismatch(trit_mdd::ResidueMismatch {
                modulus: poly3_from_json(&counterexample["modulus"])?,
                lhs: poly3_from_json(&counterexample["lhs"])?,
                rhs: poly3_from_json(&counterexample["rhs"])?,
            }));
            verify_identity(&result, &lhs, &rhs)
                .map(|()| "refuted")
                .map_err(anyhow::Error::from)
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "gf3", format)
}

fn check_gf2(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let field = value["field"].as_object().context("证书缺少 field")?;
    let width = field["width"].as_u64().context("证书缺少 field.width")?;
    let width = u8::try_from(width).context("field.width 超出 u8")?;
    let modulus_text = field["modulus"]
        .as_str()
        .context("证书缺少 field.modulus")?;
    let field = Gf2::with_modulus(width, parse_u16(modulus_text)?)?;
    let lhs = to_poly2(&parse_source(lhs_src)?, field)?;
    let rhs = to_poly2(&parse_source(rhs_src)?, field)?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            let cert = ResidueCert2 {
                moduli: poly2_from_json_list(field, &certificate["moduli"])?,
                lhs_res: poly2_from_json_list(field, &certificate["lhs_res"])?,
                rhs_res: poly2_from_json_list(field, &certificate["rhs_res"])?,
            };
            verify_residue_cert2(&cert, field, &lhs, &rhs)
                .map(|()| "proven")
                .map_err(anyhow::Error::from)
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let modulus = poly2_from_json(field, &counterexample["modulus"])?;
            let recorded_lhs = poly2_from_json(field, &counterexample["lhs"])?;
            let recorded_rhs = poly2_from_json(field, &counterexample["rhs"])?;
            let check_lhs = lhs.eval_mod(field, &modulus)?;
            let check_rhs = rhs.eval_mod(field, &modulus)?;
            if check_lhs != recorded_lhs || check_rhs != recorded_rhs {
                bail!("证书里的余式与复算结果不一致");
            }
            if recorded_lhs == recorded_rhs {
                bail!("证书声称的反例两侧余式相等");
            }
            Ok("refuted")
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "gf2", format)
}

fn report(checked: Result<&'static str>, backend: &str, format: Format) -> Result<()> {
    match checked {
        Ok(kind) => {
            if format == Format::Json {
                println!(
                    "{}",
                    serde_json::to_string_pretty(&json!({
                        "checked": true,
                        "backend": backend,
                        "verdict": kind,
                    }))?
                );
            } else {
                println!("复核通过：{backend} / {kind}");
            }
            Ok(())
        }
        Err(error) => {
            eprintln!("复核失败：{error:#}");
            std::process::exit(1)
        }
    }
}

#[derive(Debug, Clone, PartialEq)]
enum PExpr {
    Const(i64),
    Var(Var),
    Add(Box<PExpr>, Box<PExpr>),
    Sub(Box<PExpr>, Box<PExpr>),
    Mul(Box<PExpr>, Box<PExpr>),
    Pow(Box<PExpr>, u32),
    Neg(Box<PExpr>),
}

// -------------------------------------------------------------------- 序列化

fn base_json(backend: &str, left: &str, right: &str, field: Option<Gf2>) -> Value {
    let mut value = json!({
        "schema": 1,
        "backend": backend,
        "statement": {"lhs": left, "rhs": right},
    });
    if let Some(field) = field {
        value["field"] = json!({
            "width": field.width(),
            "modulus": format!("0x{:X}", field.modulus()),
        });
    }
    value
}

fn residue_json(moduli: &Value, lhs_res: &Value, rhs_res: &Value) -> Value {
    json!({
        "kind": "residue",
        "coeff_order": "low-to-high",
        "moduli": moduli,
        "lhs_res": lhs_res,
        "rhs_res": rhs_res,
    })
}

fn unknown_json(detail: &str, need: usize, have: usize) -> Value {
    json!({
        "kind": "degree-bound",
        "detail": detail,
        "need": need,
        "have": have,
    })
}

fn poly3_to_json(poly: &Poly) -> Value {
    json!(poly.coeffs())
}

fn poly3_json_list(polys: &[Poly]) -> Value {
    Value::Array(polys.iter().map(poly3_to_json).collect())
}

fn poly2_to_json(poly: &Poly2) -> Value {
    json!(poly.coeffs())
}

fn poly2_json_list(polys: &[Poly2]) -> Value {
    Value::Array(polys.iter().map(poly2_to_json).collect())
}

fn poly3_from_json(value: &Value) -> Result<Poly> {
    let array = value.as_array().context("多项式系数应为数组")?;
    let mut coeffs = Vec::with_capacity(array.len());
    for item in array {
        let number = item.as_i64().context("系数应为整数")?;
        coeffs.push(i8::try_from(number).context("GF(3) 系数超出 i8")?);
    }
    Poly::from_coeffs(&coeffs).context("GF(3) 多项式系数非法")
}

fn poly3_from_json_list(value: &Value) -> Result<Vec<Poly>> {
    let array = value.as_array().context("模数/余式表应为数组")?;
    array.iter().map(poly3_from_json).collect()
}

fn poly2_from_json(field: Gf2, value: &Value) -> Result<Poly2> {
    let array = value.as_array().context("多项式系数应为数组")?;
    let mut coeffs = Vec::with_capacity(array.len());
    for item in array {
        let number = item.as_i64().context("系数应为整数")?;
        coeffs.push(u8::try_from(number).context("GF(2^k) 系数超出 u8")?);
    }
    Poly2::from_coeffs(field, &coeffs).context("GF(2^k) 多项式系数非法")
}

fn poly2_from_json_list(field: Gf2, value: &Value) -> Result<Vec<Poly2>> {
    let array = value.as_array().context("模数/余式表应为数组")?;
    array
        .iter()
        .map(|item| poly2_from_json(field, item))
        .collect()
}

fn emit(value: &Value, text: &str, opts: &ProveArgs) -> Result<()> {
    let rendered = serde_json::to_string_pretty(value)?;
    if let Some(path) = &opts.cert {
        // 走 fsguard：证书路径可能指到符号链接，裸 `fs::write` 会写穿到包外。
        trit_fsguard::save::write(path, &rendered, "证书文件").map_err(anyhow::Error::msg)?;
    }
    if opts.format == Format::Json {
        println!("{rendered}");
    } else {
        print!("{text}");
    }
    Ok(())
}
