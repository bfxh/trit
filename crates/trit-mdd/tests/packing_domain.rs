//! `Packing` 的全局编号必须尊重二值槽位。
//!
//! 漏洞（2026-12-30 挖出并修复）：`Packing::to_index` / `Packing::from_index`
//! 原先直接走 [`trit_eval::assignment_index`] / [`trit_eval::decode_assignment`]
//! 那套**纯三进制**编号，绕过了 `Level::encode` / `Level::decode` 的二值保护：
//!
//! - `assignment_count()` 无条件返回 `3^n`，二值槽位时真实域是 `2^b · 3^(n-b)`；
//! - `from_index()` 在二值位上会解出 `Unknown`——那是该位**装不进去**的取值。
//!
//! 这不是数值问题而是**证书健全性**问题：`trit-mdd/src/lib.rs` 把
//! `assignment_count()` 直接写进 `TableCert.points`，二值打包下会虚高
//! （`9` vs 真实 `6`），于是「已检查 `points` 个点」的证书声称覆盖了域外赋值。
//!
//! 修复后全局编号改成**层 0 最低位的混合基数**，与 `Level::encode` /
//! `Level::decode` 同一套编码（`Ternary::index`：`False = 0`、`Unknown = 1`、
//! `True = 2`）。
//!
//! Lean 侧对应 `TritFormal.TritMDD` 的混合基数不变量（见本次提交新增的
//! `TritMDD` 段落）。

use trit_core::value::Ternary;
use trit_mdd::domain::Packing;

/// 两个变量：第一个二值、第二个三值。
fn mixed() -> Packing {
    Packing::new(vec!["a".to_string(), "b".to_string()], &[true, false], 1).expect("混合进制打包")
}

#[test]
fn assignment_count_is_product_of_slot_rabases() {
    // 2^b · 3^(n-b) = 2 · 3 = 6，不是 3^2 = 9。
    assert_eq!(mixed().assignment_count(), Some(6));
    // 全三值时仍是 3^n。
    let ternary = Packing::ternary(vec!["a".to_string(), "b".to_string()]).expect("全三值");
    assert_eq!(ternary.assignment_count(), Some(9));
}

#[test]
fn from_index_never_yields_unknown_in_binary_slot() {
    let packing = mixed();
    for index in 0..packing.assignment_count().expect("域大小") {
        let values = packing.from_index(index);
        assert_ne!(
            values[0],
            Ternary::Unknown,
            "二值槽位解出了 Unknown（index = {index}）"
        );
    }
}

#[test]
fn to_index_rejects_unknown_in_binary_slot() {
    assert_eq!(
        mixed().to_index(&[Ternary::Unknown, Ternary::False]),
        None,
        "二值槽位装不进 Unknown，编号应被拒绝"
    );
}

#[test]
fn to_from_index_round_trip_on_mixed_domain() {
    let packing = mixed();
    for index in 0..packing.assignment_count().expect("域大小") {
        let values = packing.from_index(index);
        assert_eq!(
            packing.to_index(&values),
            Some(index),
            "编号往返失败（index = {index}）"
        );
    }
}

#[test]
fn mixed_domain_enumerates_every_legal_assignment_exactly_once() {
    let packing = mixed();
    let count = packing.assignment_count().expect("域大小");
    let mut seen = std::collections::HashSet::new();
    for index in 0..count {
        let values = packing.from_index(index);
        assert!(
            seen.insert(values.clone()),
            "编号 {index} 重复产出 {values:?}"
        );
    }
    assert_eq!(seen.len(), count as usize, "枚举数应等于域大小");
    // 合法赋值共 2 × 3 = 6 种，全部出现。
    assert!(seen.contains(&vec![Ternary::False, Ternary::False]));
    assert!(seen.contains(&vec![Ternary::True, Ternary::True]));
    assert!(seen.contains(&vec![Ternary::False, Ternary::Unknown]));
    assert!(seen.contains(&vec![Ternary::True, Ternary::Unknown]));
}

#[test]
fn ternary_packing_keeps_its_own_encoding() {
    // 全三值时全局编号是「层 0 最低位的混合基数」，槽位用 `Ternary::index`：
    // `False = 0`、`Unknown = 1`、`True = 2`。这与 `trit_eval::assignment_index`
    // （纯三进制、`Unknown = 2`）是**两套编码**，不能混用。
    let packing = Packing::ternary(vec!["a".to_string(), "b".to_string()]).expect("全三值");
    assert_eq!(packing.to_index(&[Ternary::False, Ternary::False]), Some(0));
    assert_eq!(
        packing.to_index(&[Ternary::Unknown, Ternary::False]),
        Some(1)
    );
    assert_eq!(packing.to_index(&[Ternary::True, Ternary::False]), Some(2));
    assert_eq!(
        packing.to_index(&[Ternary::False, Ternary::Unknown]),
        Some(3)
    );
    // 往返仍然成立。
    for index in 0..9u64 {
        let values = packing.from_index(index);
        assert_eq!(packing.to_index(&values), Some(index));
    }
}

#[test]
fn packed_grouping_does_not_change_legal_domain() {
    // 同样的变量，分组方式不同但**全局域大小相同**（全三值 3^n），
    // 编号空间大小一致；每层内部用混合基数展开。
    for group in 1..=3usize {
        let packing = Packing::packed(
            vec!["a".to_string(), "b".to_string(), "c".to_string()],
            group,
        )
        .expect("打包");
        assert_eq!(packing.assignment_count(), Some(27));
        for index in 0..27u64 {
            let values = packing.from_index(index);
            assert_eq!(packing.to_index(&values), Some(index), "group = {group}");
        }
    }
}
