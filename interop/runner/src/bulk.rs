//! Experimental bulk profile: decode exact wire words, reject malformed input,
//! then read the *production* `TriVec`. No Boolean projection of `Unknown`.
use serde_json::{json, Value};
use trit_core::{Ternary, TriVec};

pub(super) fn symbol(t: Ternary) -> &'static str {
    match t {
        Ternary::False => "F",
        Ternary::Unknown => "U",
        Ternary::True => "T",
    }
}

fn number(v: &Value, key: &str) -> Result<usize, String> {
    v[key]
        .as_u64()
        .and_then(|x| x.try_into().ok())
        .ok_or_else(|| format!("invalid {key}"))
}
fn plane(v: &Value, key: &str, n: usize) -> Result<Vec<u64>, String> {
    let ws = v[key].as_array().ok_or_else(|| format!("invalid {key}"))?;
    if ws.len() != n.div_ceil(64) {
        return Err("bad_word_count".into());
    }
    ws.iter()
        .map(|x| {
            let s = x.as_str().ok_or("bad_word")?;
            if s.len() != 16
                || !s
                    .bytes()
                    .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
            {
                return Err("bad_word".into());
            }
            u64::from_str_radix(s, 16).map_err(|_| "bad_word".into())
        })
        .collect()
}

fn unpack(input: &Value) -> Result<TriVec, String> {
    let n = number(input, "len")?;
    let ones = plane(input, "ones", n)?;
    let us = plane(input, "unknowns", n)?;
    if ones.iter().zip(&us).any(|(&o, &u)| o & u != 0) {
        return Err("invalid_bitplane".into());
    }
    if !n.is_multiple_of(64) && ((ones[ones.len() - 1] | us[us.len() - 1]) >> (n % 64)) != 0 {
        return Err("nonzero_padding".into());
    }
    let mut v = TriVec::try_from_binary(ones, n).map_err(|e| e.to_string())?;
    for (w, mut word) in us.into_iter().enumerate() {
        while word != 0 {
            v.try_set(64 * w + word.trailing_zeros() as usize, Ternary::Unknown)
                .map_err(|e| e.to_string())?;
            word &= word - 1;
        }
    }
    Ok(v)
}

pub(super) fn run(encoding: &str, op: &str, input: &Value) -> Result<Value, String> {
    if encoding != "bitplane" {
        return Err("invalid bulk encoding".into());
    }
    let v = unpack(input)?;
    match op {
        "view" => Ok(json!((0..v.len())
            .map(|i| symbol(v.get(i)))
            .collect::<Vec<_>>())),
        "get" => {
            let i = number(input, "index")?;
            if i < v.len() {
                Ok(json!(symbol(v.get(i))))
            } else {
                match v.try_get(i) {
                    Err(trit_core::TriVecError::IndexOutOfRange { index, len })
                        if index == i && len == v.len() =>
                    {
                        Err("index_out_of_range".into())
                    }
                    other => Err(format!("unexpected bounds result: {other:?}")),
                }
            }
        }
        _ => Err(format!("unknown bulk op {op}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn reject_tail_word_count_and_syntax() {
        for (o, e) in [
            (json!(["8000000000000000"]), "nonzero_padding"),
            (json!([]), "bad_word_count"),
            (json!(["-1"]), "bad_word"),
            (json!([0]), "bad_word"),
        ] {
            let i = json!({"len":1,"ones":o,"unknowns":["0000000000000000"]});
            assert_eq!(run("bitplane", "view", &i).unwrap_err(), e);
        }
    }
    #[test]
    fn invalid_pair_anywhere_rejected_before_access() {
        let i = json!({"len":65,"ones":["0000000000000000","0000000000000001"],"unknowns":["0000000000000000","0000000000000001"],"index":0});
        assert_eq!(run("bitplane", "get", &i).unwrap_err(), "invalid_bitplane");
    }
}
