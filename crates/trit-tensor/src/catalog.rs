//! 读 Matrix Multiplication Catalog 的稀疏 JSON（`u_sparse` / `v_sparse` / `w_sparse`），
//! 转成本仓的稠密 [`Scheme`]。
//!
//! 为什么要这一层：目录里的方案是**稀疏**写法——每项只列非零位置，
//! `i` 是摊平下标、`c` 是系数；`w` 还是**列主序**（`l·m + i`）。这两个差异
//! 只要有一个没转对，验证器就会把真方案判成假。这里把转换写成代码、带测试，
//! 而不是每次手搓一遍脚本。
//!
//! 格式（目录方的说明）：
//!
//! ```json
//! {"n":[7,7,7],"m":246,
//!  "u_sparse":{"0":{"i":[13],"c":[1]},"1":{"i":[11,13],"c":[1,1]}, "...":"..."},
//!  "v_sparse":{"0":{"i":[...],"c":[...]}, "...":"..."},
//!  "w_sparse":{"0":{"i":[...],"c":[...]}, "...":"..."}}
//! ```
//!
//! 系数只收整数与 `"a/b"` 字符串（与 [`Scheme::from_json`] 同口径）；小数直接判非法，
//! 避免把 0.3333 当成 1/3 验过去。

use serde_json::Value;

use crate::rat::Rat;
use crate::scheme::{Scheme, TensorError, Term};

/// 自动识别两种格式：带 `u_sparse` 的走稀疏转换，其余按本仓稠密 JSON 读。
pub fn parse(text: &str) -> Result<Scheme, TensorError> {
    let root: Value = serde_json::from_str(text)?;
    if root.get("u_sparse").is_some() {
        from_sparse(&root)
    } else {
        Scheme::from_json(text)
    }
}

fn from_sparse(root: &Value) -> Result<Scheme, TensorError> {
    let shape = root
        .get("n")
        .and_then(Value::as_array)
        .ok_or_else(|| TensorError::Shape("缺少 n:[m,n,k]".to_owned()))?;
    if shape.len() != 3 {
        return Err(TensorError::Shape(format!(
            "n 应当是三个数，实际 {} 个",
            shape.len()
        )));
    }
    let m = dimension(&shape[0], "n[0]")?;
    let n = dimension(&shape[1], "n[1]")?;
    let k = dimension(&shape[2], "n[2]")?;
    let rank = dimension(
        root.get("m")
            .ok_or_else(|| TensorError::Shape("缺少 m（项数）".to_owned()))?,
        "m",
    )?;

    let u_plane = plane(root, "u_sparse")?;
    let v_plane = plane(root, "v_sparse")?;
    let w_plane = plane(root, "w_sparse")?;

    let mut terms = Vec::with_capacity(rank);
    for index in 0..rank {
        let key = index.to_string();
        let mut u = vec![Rat::ZERO; m * n];
        let mut v = vec![Rat::ZERO; n * k];
        let mut w = vec![Rat::ZERO; m * k];
        fill(&mut u, u_plane.get(&key), m * n, "u")?;
        fill(&mut v, v_plane.get(&key), n * k, "v")?;
        fill_column_major(&mut w, w_plane.get(&key), m, k)?;
        terms.push(Term { u, v, w });
    }
    Scheme::new(m, n, k, terms)
}

fn plane<'a>(
    root: &'a Value,
    name: &str,
) -> Result<&'a serde_json::Map<String, Value>, TensorError> {
    root.get(name)
        .and_then(Value::as_object)
        .ok_or_else(|| TensorError::Shape(format!("缺少 {name} 对象")))
}

fn dimension(value: &Value, label: &str) -> Result<usize, TensorError> {
    value
        .as_u64()
        .and_then(|raw| usize::try_from(raw).ok())
        .ok_or_else(|| TensorError::Shape(format!("{label} 不是非负整数：{value}")))
}

/// 行主序平面（`u`、`v`）：`i` 直接就是摊平下标。
fn fill(
    slot: &mut [Rat],
    entry: Option<&Value>,
    expected: usize,
    label: &str,
) -> Result<(), TensorError> {
    let Some(entry) = entry else {
        return Ok(());
    };
    for (index, coefficient) in pairs(entry, label)? {
        if index >= expected {
            return Err(TensorError::Shape(format!(
                "{label} 下标 {index} 越界（长度 {expected}）"
            )));
        }
        slot[index] = coefficient;
    }
    Ok(())
}

/// `w` 在目录里是列主序（`l·m + i`），本仓要行主序（`i·k + l`）。
fn fill_column_major(
    slot: &mut [Rat],
    entry: Option<&Value>,
    m: usize,
    k: usize,
) -> Result<(), TensorError> {
    let Some(entry) = entry else {
        return Ok(());
    };
    for (index, coefficient) in pairs(entry, "w")? {
        if index >= m * k {
            return Err(TensorError::Shape(format!(
                "w 下标 {index} 越界（{m}×{k}）"
            )));
        }
        let row = index % m;
        let col = index / m;
        slot[row * k + col] = coefficient;
    }
    Ok(())
}

fn pairs(entry: &Value, label: &str) -> Result<Vec<(usize, Rat)>, TensorError> {
    let indices = entry
        .get("i")
        .and_then(Value::as_array)
        .ok_or_else(|| TensorError::Shape(format!("{label} 缺 i 数组")))?;
    let coefficients = entry
        .get("c")
        .and_then(Value::as_array)
        .ok_or_else(|| TensorError::Shape(format!("{label} 缺 c 数组")))?;
    if indices.len() != coefficients.len() {
        return Err(TensorError::Shape(format!(
            "{label} 的 i/c 长度不一致：{} vs {}",
            indices.len(),
            coefficients.len()
        )));
    }
    let mut pairs = Vec::with_capacity(indices.len());
    for (index, coefficient) in indices.iter().zip(coefficients) {
        let index = dimension(index, &format!("{label}.i"))?;
        pairs.push((index, coefficient_of(coefficient)?));
    }
    Ok(pairs)
}

fn coefficient_of(value: &Value) -> Result<Rat, TensorError> {
    match value {
        Value::String(text) => Rat::parse(text).map_err(Into::into),
        Value::Number(number) if number.is_i64() || number.is_u64() => {
            Rat::parse(&number.to_string()).map_err(Into::into)
        }
        other => Err(TensorError::Coefficient(format!(
            "只收整数或 a/b 字符串，得到 {other}"
        ))),
    }
}

#[cfg(test)]
mod tests {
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
}
