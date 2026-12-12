use super::*;
use crate::verify::certify;
use serde_json::json;

fn expect(coefficient: i64) -> Value {
    json!(coefficient)
}

/// 朴素 2×2×2 的稀疏写法：项按 (i, j, l) 三元组枚举，`w` 用列主序下标。
fn naive_sparse() -> String {
    let (m, n, k) = (2, 2, 2);
    let mut u = serde_json::Map::new();
    let mut v = serde_json::Map::new();
    let mut w = serde_json::Map::new();
    let mut index = 0;
    for i in 0..m {
        for j in 0..n {
            for l in 0..k {
                let key = index.to_string();
                u.insert(key.clone(), json!({"i":[i * n + j], "c":[expect(1)]}));
                v.insert(key.clone(), json!({"i":[j * k + l], "c":[expect(1)]}));
                // 列主序：l·m + i
                w.insert(key.clone(), json!({"i":[l * m + i], "c":[expect(1)]}));
                index += 1;
            }
        }
    }
    json!({"n":[m, n, k], "m": index, "u_sparse": u, "v_sparse": v, "w_sparse": w}).to_string()
}

#[test]
fn sparse_naive_verifies_with_column_major_w() {
    let scheme = parse(&naive_sparse()).expect("稀疏格式合法");
    assert_eq!((scheme.m, scheme.n, scheme.k), (2, 2, 2));
    assert_eq!(scheme.terms.len(), 8);
    let cert = certify(&scheme).expect("不溢出");
    assert!(cert.ok);
    assert_eq!(cert.rank, 8);
    assert_eq!(cert.additions, 4);
}

#[test]
fn dense_input_still_parses() {
    let text = include_str!("../schemes/strassen_2x2x2.json");
    let scheme = parse(text).expect("稠密格式合法");
    assert_eq!(scheme.terms.len(), 7);
}

#[test]
fn float_coefficients_are_refused() {
    let text = json!({
        "n":[1,1,1], "m":1,
        "u_sparse":{"0":{"i":[0],"c":[0.5]}},
        "v_sparse":{"0":{"i":[0],"c":[1]}},
        "w_sparse":{"0":{"i":[0],"c":[1]}}
    })
    .to_string();
    assert!(matches!(parse(&text), Err(TensorError::Coefficient(_))));
}

#[test]
fn out_of_range_index_is_refused() {
    let text = json!({
        "n":[1,1,1], "m":1,
        "u_sparse":{"0":{"i":[1],"c":[1]}},
        "v_sparse":{"0":{"i":[0],"c":[1]}},
        "w_sparse":{"0":{"i":[0],"c":[1]}}
    })
    .to_string();
    assert!(matches!(parse(&text), Err(TensorError::Shape(_))));
}

#[test]
fn huge_rank_is_rejected_before_allocation() {
    let text = json!({
        "n":[1,1,1], "m": 1_000_000_000_000u64,
        "u_sparse":{}, "v_sparse":{}, "w_sparse":{}
    })
    .to_string();
    assert!(matches!(parse(&text), Err(TensorError::TooLarge(_))));
}
