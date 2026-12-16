//! 含除法语句的交叉相乘边界：分母必须是模 `p` 下的非零多项式，且 `p` 必须是素数。
//!
//! `a/b = c/d` 等价于 `a*d = c*b` 只在 `b`、`d` 可逆时成立；分母取零处原式没有值，
//! 合数模下分母还可能是零因子。生成侧照旧落证书（那是 write 侧的语义），复核侧
//! 必须先过这道前置判定，否则一份 `1/(x+1) = 1/(x+1)` 会被当成「整数恒等」。

#[path = "support/bin.rs"]
mod bin;

use std::path::PathBuf;

use serde_json::{Value, json};

fn path(name: &str) -> PathBuf {
    let path = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    let _ = std::fs::remove_file(&path);
    path
}

/// 生成一份证成证书，再复核，返回 `(生成退出码, 复核退出码, 复核 stderr)`。
fn prove_then_check(name: &str, modulus: &str, lhs: &str, rhs: &str) -> (i32, i32, String) {
    let cert = path(name);
    let cert_text = cert.to_str().unwrap().to_string();
    let (_, _, made) = bin::run(&["prove", "--mod-n", modulus, lhs, rhs, "--cert", &cert_text]);
    let (_, stderr, checked) = bin::run(&["prove", "--check", &cert_text]);
    (made, checked, stderr)
}

#[test]
fn a_division_certificate_needs_a_nonzero_denominator() {
    // 分母恒为零的证书没法由生成侧产出，所以拿一份正常证书把语句换成分母为零的式子。
    let cert = path("prove_den_zero.json");
    let cert_text = cert.to_str().unwrap().to_string();
    let (_, _, made) = bin::run(&[
        "prove", "--mod-n", "5", "1/(x+1)", "1/(x+1)", "--cert", &cert_text,
    ]);
    assert_eq!(made, 0, "先生成一份正常证书");
    let mut value: Value = serde_json::from_str(&std::fs::read_to_string(&cert).unwrap()).unwrap();
    value["statement"]["lhs"] = json!("1/(x-x)");
    value["statement"]["rhs"] = json!("1/(x-x)");
    std::fs::write(&cert, serde_json::to_string_pretty(&value).unwrap()).unwrap();
    let (_, stderr, checked) = bin::run(&["prove", "--check", &cert_text]);
    assert_eq!(checked, 1, "分母恒为零必须被拒：{stderr}");
    assert!(stderr.contains("分母在模 5 下恒为零"), "{stderr}");
}

#[test]
fn a_division_certificate_needs_a_prime_modulus() {
    let (made, checked, stderr) = prove_then_check("prove_den_composite.json", "6", "1/2", "1/2");
    assert_eq!(made, 0, "生成侧照旧落证书：{stderr}");
    assert_eq!(checked, 1, "合数模下的除法必须被拒：{stderr}");
    assert!(stderr.contains("不是素数"), "报错要点名模数素性：{stderr}");
}

#[test]
fn a_constant_denominator_still_passes() {
    let (made, checked, stderr) = prove_then_check(
        "prove_den_const.json",
        "5",
        "1/2*(x+y)^2",
        "1/2*(x^2+2*x*y+y^2)",
    );
    assert_eq!(made, 0, "生成：{stderr}");
    assert_eq!(checked, 0, "常分母应通过：{stderr}");
}
