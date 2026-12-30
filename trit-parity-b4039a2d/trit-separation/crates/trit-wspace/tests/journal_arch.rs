//! `Journal` 记住 `apply` 时的架构：撤销前先比对，形状变了就拒绝而不是写错位置。
//!
//! 加这条之前，`undo` 直接 `layer_mut` 下标 + `set_trit(row, col)`：层号越界当场
//! panic，行列对不上则**静默写入错位置**，两种都不该出现在“回滚”这条路径上。

use trit_wspace::{Edit, Error, Net, Patch};

fn net(sizes: &[usize]) -> Net {
    Net::random(sizes, 7).expect("合法形状")
}

fn patch() -> Patch {
    Patch::new(vec![
        Edit::SetTrit {
            layer: 0,
            row: 0,
            col: 1,
            to: trit_wspace::Trit::Pos,
        },
        Edit::SetScale {
            layer: 0,
            row: 0,
            to: 2.0,
        },
    ])
}

#[test]
fn journal_records_apply_arch() {
    let mut before = net(&[3, 2]);
    let journal = patch().apply(&mut before).expect("合法补丁");
    assert_eq!(journal.arch(), &[3, 2]);
}

#[test]
fn try_undo_restores_same_arch() {
    let mut target = net(&[3, 2]);
    let expected = target.clone();
    let journal = patch().apply(&mut target).expect("合法补丁");
    assert_ne!(target, expected, "补丁应该真的改了网");
    journal.try_undo(&mut target).expect("同架构撤销");
    assert_eq!(target, expected);
}

#[test]
#[should_panic(expected = "不是同一个状态")]
fn undo_panics_on_other_arch() {
    let mut source = net(&[3, 2]);
    let journal = patch().apply(&mut source).expect("合法补丁");
    let mut other = net(&[4, 2]);
    journal.undo(&mut other);
}

#[test]
fn try_undo_rejects_other_arch_without_touching() {
    let mut source = net(&[3, 2]);
    let journal = patch().apply(&mut source).expect("合法补丁");

    for sizes in [&[4usize, 2][..], &[3, 4], &[2, 3, 2]] {
        let mut other = net(sizes);
        let snapshot = other.clone();
        assert_eq!(
            journal.clone().try_undo(&mut other),
            Err(Error::ArchMismatch),
            "{sizes:?} 不该被接受"
        );
        assert_eq!(other, snapshot, "拒绝时不能留下半改状态");
    }
}
