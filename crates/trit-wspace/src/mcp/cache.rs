//! 进程内 LRU 引用缓存：把“每次调用重发整段工件 / oracle 文本、重新 parse”的往返砍掉。
//!
//! 引用由**规范文本**的 64 位 FNV 指纹生成，进程内有效；重启后旧引用失效，
//! 错误码会提示改传文本。缓存只是加速层，不改变无状态语义：任何拿到引用的调用
//! 都能用同样的文本重算，命中与不命中结果一致。

use std::collections::{HashMap, VecDeque};
use std::sync::Arc;

use serde_json::{Value, json};

use crate::net::Net;
use crate::oracle::Oracle;

const DEFAULT_CAPACITY: usize = 32;
const DEFAULT_BYTE_CAPACITY: usize = 64 * 1024 * 1024;

/// 工件与 oracle 共用的容量环境变量；0 表示只做指纹不缓存。
pub(crate) const CAPACITY_ENV: &str = "TRIT_MCP_CACHE";
/// 缓存文本总字节上限；默认 64 MiB，0/未设按默认。
pub(crate) const BYTES_ENV: &str = "TRIT_MCP_CACHE_BYTES";

struct Entry<T> {
    text: Arc<str>,
    value: Arc<T>,
}

/// 有上限的 LRU 缓存，文本指纹带类型前缀（`w:` 工件、`o:` oracle）。
pub(crate) struct LruCache<T> {
    prefix: &'static str,
    capacity: usize,
    byte_capacity: usize,
    bytes: usize,
    entries: HashMap<String, Entry<T>>,
    order: VecDeque<String>,
    hits: u64,
    misses: u64,
}

/// 工件缓存。
pub(crate) type ArtifactCache = LruCache<Net>;
/// oracle 缓存。
pub(crate) type OracleCache = LruCache<Oracle>;

impl<T> LruCache<T> {
    /// 从环境变量读容量。
    pub(crate) fn from_env(prefix: &'static str) -> Self {
        let capacity = std::env::var(CAPACITY_ENV)
            .ok()
            .and_then(|raw| raw.trim().parse::<usize>().ok())
            .unwrap_or(DEFAULT_CAPACITY);
        let byte_capacity = std::env::var(BYTES_ENV)
            .ok()
            .and_then(|raw| raw.trim().parse::<usize>().ok())
            .filter(|value| *value > 0)
            .unwrap_or(DEFAULT_BYTE_CAPACITY);
        Self::with_bytes(prefix, capacity, byte_capacity)
    }

    /// 固定容量；字节上限默认不限，保留给测试/显式构造。
    pub(crate) fn new(prefix: &'static str, capacity: usize) -> Self {
        Self::with_bytes(prefix, capacity, usize::MAX)
    }

    /// 固定条数与字节上限。
    pub(crate) fn with_bytes(prefix: &'static str, capacity: usize, byte_capacity: usize) -> Self {
        Self {
            prefix,
            capacity,
            byte_capacity,
            bytes: 0,
            entries: HashMap::new(),
            order: VecDeque::new(),
            hits: 0,
            misses: 0,
        }
    }

    /// 规范文本的引用：前缀 + 16 位 FNV + 4 位长度（十六进制）。
    #[must_use]
    pub(crate) fn reference_of(&self, text: &str) -> String {
        reference(self.prefix, text)
    }

    /// 放入并返回引用。
    pub(crate) fn put(&mut self, text: String, value: T) -> String {
        let reference = self.reference_of(&text);
        if self.capacity == 0 {
            return reference;
        }
        let entry = Entry {
            text: Arc::from(text),
            value: Arc::new(value),
        };
        let entry_bytes = entry.text.len();
        if let Some(old) = self.entries.insert(reference.clone(), entry) {
            self.bytes = self.bytes.saturating_sub(old.text.len());
            self.touch(&reference);
        } else {
            self.order.push_back(reference.clone());
        }
        self.bytes = self.bytes.saturating_add(entry_bytes);
        while self.order.len() > self.capacity
            || (self.entries.len() > 1 && self.bytes > self.byte_capacity)
        {
            let Some(oldest) = self.order.pop_front() else {
                break;
            };
            if let Some(old) = self.entries.remove(&oldest) {
                self.bytes = self.bytes.saturating_sub(old.text.len());
            }
        }
        reference
    }

    /// 按引用取；命中会刷新 LRU。
    pub(crate) fn get(&mut self, reference: &str) -> Option<Arc<T>> {
        match self.entries.get(reference) {
            Some(entry) => {
                let value = Arc::clone(&entry.value);
                self.touch(reference);
                self.hits += 1;
                Some(value)
            }
            None => {
                self.misses += 1;
                None
            }
        }
    }

    /// 按文本取：只有文本逐字节相同才算命中（指纹碰撞会退化为 miss）。
    pub(crate) fn get_text(&mut self, text: &str) -> Option<Arc<T>> {
        let reference = self.reference_of(text);
        let same = self
            .entries
            .get(&reference)
            .is_some_and(|entry| entry.text.as_ref() == text);
        if !same {
            self.misses += 1;
            return None;
        }
        self.get(&reference)
    }

    /// 引用是否在缓存里（不刷新 LRU、不计命中）。
    #[must_use]
    pub(crate) fn contains(&self, reference: &str) -> bool {
        self.entries.contains_key(reference)
    }

    /// 缓存读数。
    pub(crate) fn stats(&self) -> Value {
        let total = self.hits + self.misses;
        json!({
            "entries": self.entries.len(),
            "capacity": self.capacity,
            "bytes": self.bytes,
            "byte_capacity": if self.byte_capacity == usize::MAX { 0 } else { self.byte_capacity },
            "hits": self.hits,
            "misses": self.misses,
            "hit_rate": if total == 0 { 0.0 } else { self.hits as f64 / total as f64 },
        })
    }

    fn touch(&mut self, reference: &str) {
        if let Some(index) = self.order.iter().position(|item| item == reference) {
            self.order.remove(index);
        }
        self.order.push_back(reference.to_string());
    }
}

/// 规范文本的引用：`prefix` + 16 位 FNV + 4 位长度（十六进制）。
#[must_use]
pub(crate) fn reference(prefix: &str, text: &str) -> String {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in text.as_bytes() {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x100_0000_01b3);
    }
    let len = text.len().min(0xffff);
    format!("{prefix}:{hash:016x}{len:04x}")
}

/// 是否是 `prefix` 的引用形状（前缀 + `:` + 16 位指纹 + 4 位长度）。
#[must_use] #[rustfmt::skip]
pub(crate) fn is_reference(prefix: &str, raw: &str) -> bool {
    raw.as_bytes().strip_prefix(prefix.as_bytes()).is_some_and(|rest| rest.len() == 21 && rest.first() == Some(&b':') && rest[1..].iter().all(|byte| byte.is_ascii_hexdigit()))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{Layer, Net};

    fn net() -> Net {
        Net::new(vec![
            Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
            Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
        ])
        .expect("net")
    }

    #[test]
    fn reference_roundtrips_and_hits() {
        let mut cache = LruCache::<Net>::new("w", 2);
        let text = crate::to_wsp(&net());
        let reference = cache.put(text.clone(), net());
        assert_eq!(reference.len(), 22);
        assert!(cache.get(&reference).is_some());
        assert!(cache.get_text(&text).is_some());
        assert_eq!(cache.stats()["hits"], json!(2));
    }

    #[test]
    fn capacity_evicts_oldest() {
        let mut cache = LruCache::<Net>::new("w", 1);
        let first = crate::to_wsp(&net());
        let first_ref = cache.put(first, net());
        let second = format!("{}\n", crate::to_wsp(&net()));
        let _second_ref = cache.put(second, net());
        assert!(cache.get(&first_ref).is_none());
    }

    #[test]
    fn zero_capacity_never_stores() {
        let mut cache = LruCache::<Net>::new("w", 0);
        let reference = cache.put(crate::to_wsp(&net()), net());
        assert!(cache.get(&reference).is_none());
        assert_eq!(cache.stats()["entries"], json!(0));
    }

    #[test]
    fn byte_budget_evicts_oldest() {
        let mut cache = LruCache::<Net>::with_bytes("w", 2, 1);
        let first = crate::to_wsp(&net());
        let first_ref = cache.put(first, net());
        let second = format!("{}\n", crate::to_wsp(&net()));
        let second_ref = cache.put(second, net());
        assert!(cache.get(&first_ref).is_none());
        assert!(cache.get(&second_ref).is_some());
        assert_eq!(cache.stats()["entries"], json!(1));
    }

    #[test]
    fn prefixes_do_not_collide() {
        let text = "same";
        assert_ne!(reference("w", text), reference("o", text));
        assert!(is_reference("w", &reference("w", text)));
        assert!(!is_reference("w", &reference("o", text)));
    }
}
