//! manifest 的 `pass_index → material` 映射：索引是外部输入，用 BTreeMap 承载，绝不按下标扩容。

use std::collections::BTreeMap;

/// 从 manifest 里抽 `pass_index → material`（手写扫描：manifest 由本仓渲染器产出，字段顺序固定）。
pub(crate) fn materials_by_pass(manifest: &str) -> BTreeMap<usize, Option<String>> {
    let mut out = BTreeMap::new();
    let mut rest = manifest;
    while let Some(i) = rest.find("\"pass_index\":") {
        let after = &rest[i + 13..];
        rest = after;
        let num: String = after
            .trim_start()
            .chars()
            .take_while(|c| c.is_ascii_digit())
            .collect();
        let Ok(idx) = num.parse::<usize>() else {
            continue;
        };
        // 在同一对象内找 material（下一个 pass_index 之前）
        let seg_end = after.find("\"pass_index\":").unwrap_or(after.len());
        let window = &after[..seg_end];
        let mat = window.find("\"material\":").and_then(|j| {
            let tail = &window[j + 11..];
            let q = tail.find('"')? + 1;
            let name: String = tail[q..].chars().take_while(|c| *c != '"').collect();
            if name.is_empty() { None } else { Some(name) }
        });
        out.insert(idx, mat);
    }
    out
}

#[cfg(test)]
mod tests {
    use super::materials_by_pass;

    #[test]
    fn max_pass_index_is_a_single_key() {
        let txt = format!(r#"{{"pass_index":{},"material":"wood"}}"#, usize::MAX);
        let m = materials_by_pass(&txt);
        assert_eq!(m.len(), 1);
        assert_eq!(m.get(&usize::MAX), Some(&Some("wood".to_string())));
    }

    #[test]
    fn huge_pass_index_does_not_allocate_proportionally() {
        let txt = r#"{"pass_index":1000000000,"material":"metal"}"#;
        let m = materials_by_pass(txt);
        assert_eq!(m.len(), 1);
        assert_eq!(m.get(&1_000_000_000), Some(&Some("metal".to_string())));
    }

    #[test]
    fn negative_or_empty_index_is_skipped() {
        let m = materials_by_pass(r#"{"pass_index":-1}{"pass_index":}"#);
        assert!(m.is_empty(), "{m:?}");
    }

    #[test]
    fn duplicate_index_keeps_the_last_material() {
        let txt = r#"{"pass_index":3,"material":"wood"}{"pass_index":3,"material":"metal"}"#;
        let m = materials_by_pass(txt);
        assert_eq!(m.len(), 1);
        assert_eq!(m.get(&3), Some(&Some("metal".to_string())));
    }
}
