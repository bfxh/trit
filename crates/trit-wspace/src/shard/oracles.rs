//! 分片 oracle 表辅助：内容键、去重表、摘要与共享表比较。
use serde_json::Value;
use std::collections::{HashMap, HashSet};
use std::sync::Arc;

use crate::audit::{LogEntry, fnv};
/// 单个分片有效 oracle 表最多保留多少项。
pub(crate) const MAX_SHARD_ORACLES: usize = 65_536;
/// 一份分片日志跨所有分片的有效表项累计上限，避免累积表平方级指针放大。
pub(super) const MAX_TOTAL_ORACLE_REFS: usize = 1_000_000;

/// JSON 值的内容键：与 `Value` 相等语义一致（浮点按位、归一化 ±0）。
pub(crate) fn value_key(value: &Value) -> String {
    let mut out = String::new();
    write_key(value, &mut out);
    out
}

fn write_key(value: &Value, out: &mut String) {
    match value {
        Value::Null => out.push('n'),
        Value::Bool(true) => out.push('t'),
        Value::Bool(false) => out.push('f'),
        Value::Number(number) => {
            if number.is_f64() {
                let float = number.as_f64().unwrap_or(0.0);
                if float == 0.0 {
                    out.push_str("d0");
                } else {
                    out.push('d');
                    out.push_str(&float.to_bits().to_string());
                }
            } else {
                out.push('i');
                out.push_str(&number.to_string());
            }
            out.push(';');
        }
        Value::String(text) => {
            out.push('s');
            out.push_str(&text.len().to_string());
            out.push(':');
            out.push_str(text);
            out.push(';');
        }
        Value::Array(items) => {
            out.push('[');
            for item in items {
                write_key(item, out);
            }
            out.push(']');
        }
        Value::Object(map) => {
            out.push('{');
            for (key, item) in map {
                out.push_str(&key.len().to_string());
                out.push(':');
                out.push_str(key);
                write_key(item, out);
            }
            out.push('}');
        }
    }
}

/// 由条目收集去重后的 oracle 表，复用条目已有的 `Arc`。
pub(super) fn oracle_table(entries: &[LogEntry]) -> Vec<Arc<Value>> {
    let mut table = Vec::new();
    let mut seen = HashSet::new();
    for entry in entries {
        if let Some(oracle) = &entry.oracle
            && seen.insert(value_key(oracle.as_ref()))
        {
            table.push(oracle.clone());
        }
    }
    table
}

pub(super) fn oracles_digest(oracles: &[Arc<Value>]) -> u64 {
    let mut bytes = Vec::new();
    for oracle in oracles {
        bytes.extend_from_slice(oracle.to_string().as_bytes());
        bytes.push(b'\n');
    }
    fnv(&bytes)
}

pub(super) fn same_values(values: &[Value], arcs: &[Arc<Value>]) -> bool {
    values.len() == arcs.len()
        && values
            .iter()
            .zip(arcs)
            .all(|(value, arc)| value == arc.as_ref())
}

pub(super) fn clone_values(oracles: &[Arc<Value>]) -> Vec<Value> {
    oracles.iter().map(|value| value.as_ref().clone()).collect()
}

pub(super) fn index_map(oracles: &[Arc<Value>]) -> HashMap<String, usize> {
    oracles
        .iter()
        .enumerate()
        .map(|(index, value)| (value_key(value.as_ref()), index))
        .collect()
}
