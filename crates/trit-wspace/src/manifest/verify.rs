//! 清单逐片核对（从 `manifest.rs` 拆出，控制模块行数）。

use serde_json::Value;

use crate::error::{Error, Result};

use super::{ShardManifest, text_digest};

impl ShardManifest {
    /// 按清单核对分片文本：数量、顺序、条数、逐片头字段、链头与摘要。
    pub fn verify_texts(&self, texts: &[String]) -> Result<()> {
        super::shape::check(self.version, self.entries, self.head, &self.shards)?;
        if self.shards.len() != texts.len() {
            return Err(Error::Audit(format!(
                "manifest 声明 {} 片，实际 {} 片",
                self.shards.len(),
                texts.len()
            )));
        }
        let mut total = 0usize;
        for (index, (item, text)) in self.shards.iter().zip(texts).enumerate() {
            let digest = text_digest(text);
            if digest != item.digest {
                return Err(Error::Audit(format!(
                    "第 {index} 片摘要={digest:016x}，manifest 记录 {:016x}",
                    item.digest
                )));
            }
            total = total
                .checked_add(item.count)
                .ok_or_else(|| Error::Audit("manifest 条数合计溢出".into()))?;
        }
        if total != self.entries {
            return Err(Error::Audit(format!(
                "manifest 条数={}，各片合计 {total}",
                self.entries
            )));
        }
        if let Some(last) = self.shards.last()
            && last.head != self.head
        {
            return Err(Error::Audit(format!(
                "manifest head={:016x}，最后一片 {:016x}",
                self.head, last.head
            )));
        }
        let mut expected = 0usize;
        for (index, (item, text)) in self.shards.iter().zip(texts).enumerate() {
            if item.shard != index {
                return Err(Error::Audit(format!(
                    "manifest 第 {index} 项 shard={}（应连续递增）",
                    item.shard
                )));
            }
            if item.first_seq != expected {
                return Err(Error::Audit(format!(
                    "manifest 第 {index} 片 first_seq={}（应为 {expected}）",
                    item.first_seq
                )));
            }
            expected = expected
                .checked_add(item.count)
                .ok_or_else(|| Error::Audit("manifest 条数合计溢出".into()))?;
            let header = header_fields(text, index)?;
            if header.0 != item.shard
                || header.1 != item.first_seq
                || header.2 != item.count
                || header.3 != item.head
            {
                return Err(Error::Audit(format!(
                    "manifest 第 {index} 片字段与分片文本头不符"
                )));
            }
        }
        Ok(())
    }
}

fn header_fields(text: &str, index: usize) -> Result<(usize, usize, usize, u64)> {
    let line = text
        .lines()
        .find(|line| !line.trim().is_empty())
        .ok_or_else(|| Error::Audit(format!("第 {index} 片文本为空")))?;
    let value: Value = serde_json::from_str(line)
        .map_err(|error| Error::Audit(format!("第 {index} 片 header JSON：{error}")))?;
    let shard = usize_of(&value, "shard", index)?;
    let first_seq = usize_of(&value, "first_seq", index)?;
    let count = usize_of(&value, "count", index)?;
    let head_text = value
        .get("head")
        .and_then(Value::as_str)
        .ok_or_else(|| Error::Audit(format!("第 {index} 片 header 缺 head")))?;
    let head = u64::from_str_radix(head_text, 16)
        .map_err(|_| Error::Audit(format!("第 {index} 片 header head 不是十六进制")))?;
    Ok((shard, first_seq, count, head))
}
fn usize_of(value: &Value, name: &str, index: usize) -> Result<usize> {
    let raw = value
        .get(name)
        .and_then(Value::as_u64)
        .ok_or_else(|| Error::Audit(format!("第 {index} 片 header 缺 {name}")))?;
    usize::try_from(raw)
        .map_err(|_| Error::Audit(format!("第 {index} 片 header {name} 超出 usize")))
}
