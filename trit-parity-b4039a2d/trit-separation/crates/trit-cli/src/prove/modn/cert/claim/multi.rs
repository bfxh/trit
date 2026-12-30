//! 多模的界：小于模数乘积才算整数恒等；顺便当一次复核器，过度声称直接拒。

use anyhow::Result;
use serde_json::Value;

use super::super::super::multi::width::{bound, product};
use super::{recorded, verify};

pub(in crate::prove) fn run(
    left: &str,
    right: &str,
    moduli: &[u64],
    value: &Value,
) -> Result<Option<String>> {
    let expected = match bound(left, right)? {
        Some(total) if product(moduli).is_some_and(|space| total < space) => {
            Some(total.to_string())
        }
        _ => None,
    };
    verify(value, recorded(&value["certificate"])?, expected.clone())?;
    Ok(expected)
}
