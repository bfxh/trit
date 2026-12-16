//! 每文档分析结果缓存：诊断、悬停、补全、符号、跳转都要 `analyze` 一遍全文档，
//! 而同一份文本在一次编辑之后会被连续问好几次（推诊断 → 悬停 → 补全…）。
//!
//! 缓存按 uri 记，编辑/关闭时整条丢弃；只缓存「当前这一版文本」的分析，不做增量。

use std::cell::{Ref, RefCell};
use std::collections::HashMap;

use crate::analysis::{self, Analysis};

/// 文档分析缓存。`get` 未命中时用传入的正文现算并留下。
#[derive(Default)]
pub struct DocCache {
    entries: RefCell<HashMap<String, Analysis>>,
}

impl DocCache {
    /// 取 `uri` 的当前分析；`text` 必须是该 uri 此刻的正文。
    pub fn get<'a>(&'a self, uri: &str, text: &str) -> Ref<'a, Analysis> {
        if !self.entries.borrow().contains_key(uri) {
            let analysis = analysis::analyze(text);
            self.entries.borrow_mut().insert(uri.to_string(), analysis);
        }
        Ref::map(self.entries.borrow(), |entries| {
            entries.get(uri).expect("上面刚插入")
        })
    }

    /// 丢弃 `uri` 的缓存（正文变了或文档关掉）。
    pub fn invalidate(&self, uri: &str) {
        self.entries.borrow_mut().remove(uri);
    }
}
