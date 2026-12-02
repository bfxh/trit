//! 清单 / 语料指纹 / 索引的计数一致性闸门（#1001）。
//!
//! `data.files` / `data.bytes` 是 PNG 语料口径，`pack.index.tsv` 的 `bytes` 是
//! TTX 口径；两者不能直接相加比较。这里只认实际语料指纹的 `fp.files` /
//! `fp.bytes`，并要求索引行数与语料文件数一致、索引名唯一。

use std::collections::BTreeSet;

use trit_texture::pack::{Entry, Fp};

pub fn counts_ok(fp: &Fp, want_files: usize, want_bytes: u64, entries: &[Entry]) -> bool {
    let unique = entries
        .iter()
        .map(|entry| entry.name.as_str())
        .collect::<BTreeSet<_>>()
        .len()
        == entries.len();
    fp.files == want_files
        && fp.bytes == want_bytes
        && entries.len() == want_files
        && entries.len() == fp.files
        && unique
}

#[cfg(test)]
mod tests {
    use super::*;

    fn entry(name: &str) -> Entry {
        Entry {
            name: name.into(),
            bytes: 0,
            bpp: 0.0,
            psnr: None,
            max_err: 0,
            sha256: String::new(),
        }
    }

    fn fp(files: usize, bytes: u64) -> Fp {
        Fp {
            files,
            bytes,
            hash: String::new(),
        }
    }

    #[test]
    fn duplicate_index_names_are_not_ok_even_when_counts_match() {
        let entries = vec![entry("a.png"), entry("a.png")];
        assert!(!counts_ok(&fp(2, 2), 2, 2, &entries));
    }

    #[test]
    fn actual_corpus_counts_must_match_manifest() {
        let entries = vec![entry("a.png"), entry("b.png")];
        assert!(counts_ok(&fp(2, 2), 2, 2, &entries));
        assert!(!counts_ok(&fp(1, 1), 2, 2, &entries));
    }
}
