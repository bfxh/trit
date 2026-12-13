//! CLI 的输出格式：证书的一行摘要与 `--json` 打印。
//!
//! 只挂在二进制上（不进库的公开面）；`verify`、`scan` 与 `self-check` 共用同一套排版，
//! 免得三个子命令对同一张证书给出三种说法。

use trit_tensor::Certificate;

pub fn print(cert: &Certificate, json: bool) {
    if json {
        match serde_json::to_string_pretty(&cert.to_json()) {
            Ok(text) => println!("{text}"),
            Err(error) => eprintln!("输出 JSON 失败：{error}"),
        }
    } else {
        println!("{}", headline(cert));
        if let Some(bad) = &cert.first_bad {
            println!(
                "  坏点：(i={}, j={}, l={}) 得 {}，应为 1",
                bad.i, bad.j, bad.l, bad.got
            );
        }
    }
}

pub fn headline(cert: &Certificate) -> String {
    let state = if cert.ok { "OK" } else { "FAIL" };
    let exponent = match cert.exponent {
        Some(value) => format!("{value:.6}"),
        None => "-".to_owned(),
    };
    format!(
        "{state} {}×{}×{} rank {}（比值 {:.6}，指数 {exponent}）；加 {}（线性 {} + 输出 {}）；系数 ≤{} bit；检查 {}/{} 三元组",
        cert.m,
        cert.n,
        cert.k,
        cert.rank,
        cert.ratio,
        cert.additions,
        cert.linear_adds,
        cert.output_adds,
        cert.max_coeff_bits,
        cert.checked,
        cert.total
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use trit_tensor::{Scheme, certify};

    const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");

    #[test]
    fn headline_marks_failed_certificates() {
        let scheme = Scheme::from_json(STRASSEN).expect("合法");
        let mut cert = certify(&scheme).expect("不溢出");
        assert!(headline(&cert).starts_with("OK 2×2×2 rank 7"));
        assert!(headline(&cert).contains("2.807355"));
        cert.ok = false;
        assert!(headline(&cert).starts_with("FAIL 2×2×2 rank 7"));
    }
}
