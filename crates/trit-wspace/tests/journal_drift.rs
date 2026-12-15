//! `Journal` 的内容守卫：`apply` 之后网被改过，撤销会把旧值盖回去。
//!
//! 上一轮只比了架构，同架构的网（甚至同一张网被别的补丁改过）照样通过。这一轮用
//! `codec::checksum` 把 `apply` 之后的内容也记进日志，撤销前一起比。

use trit_wspace::{Edit, Error, Net, Patch, Trit, codec};

fn net(sizes: &[usize], seed: u64) -> Net {
    Net::random(sizes, seed).expect("合法形状")
}

/// 把某个位置改成与现值不同的值，保证这次编辑真的动了内容。
fn flip(net: &Net, layer: usize, row: usize, col: usize) -> Patch {
    let now = net
        .layer(layer)
        .expect("层存在")
        .trit(row, col)
        .expect("格存在");
    let to = if now == Trit::Pos {
        Trit::Neg
    } else {
        Trit::Pos
    };
    Patch::new(vec![Edit::SetTrit {
        layer,
        row,
        col,
        to,
    }])
}

#[test]
fn drift_since_apply_is_rejected() {
    let mut target = net(&[3, 2], 7);
    let first = flip(&target, 0, 0, 1);
    let journal = first.apply(&mut target).expect("合法补丁");

    // apply 之后又打了一个补丁：这不是日志记录的那个状态。
    let intruder = flip(&target, 0, 1, 0).apply(&mut target).expect("合法补丁");
    let drifted = target.clone();

    let error = journal.clone().try_undo(&mut target).expect_err("内容漂移");
    match error {
        Error::Audit(message) => assert!(message.contains("undo: 网内容"), "{message}"),
        other => panic!("期望 Audit，得到 {other:?}"),
    }
    assert_eq!(target, drifted, "拒绝时不能改网");

    // 先撤掉闯入的那条，网回到 apply 后的状态，日志重新可用。
    intruder.try_undo(&mut target).expect("撤闯入补丁");
    journal.try_undo(&mut target).expect("回滚");
}

#[test]
fn same_arch_twin_net_is_rejected() {
    let mut source = net(&[3, 2], 7);
    let journal = flip(&source, 0, 0, 1).apply(&mut source).expect("合法补丁");

    // 同架构、不同内容：架构守卫放行，内容守卫必须拦。
    let mut twin = net(&[3, 2], 11);
    assert_eq!(twin.arch(), journal.arch());
    assert_ne!(codec::checksum(&twin), journal.after());
    let snapshot = twin.clone();
    assert!(matches!(journal.try_undo(&mut twin), Err(Error::Audit(_))));
    assert_eq!(twin, snapshot);
}

#[test]
fn nested_apply_undo_undo_still_works() {
    let mut target = net(&[3, 2], 7);
    let expected = target.clone();
    let first_patch = flip(&target, 0, 0, 1);
    let first = first_patch.apply(&mut target).expect("合法补丁");
    let second = flip(&target, 0, 1, 0).apply(&mut target).expect("合法补丁");

    second.try_undo(&mut target).expect("先撤后一条");
    first.try_undo(&mut target).expect("再撤前一条");
    assert_eq!(target, expected);
}

#[test]
fn undo_entry_point_keeps_panicking_on_drift() {
    let mut target = net(&[3, 2], 7);
    let journal = flip(&target, 0, 0, 1).apply(&mut target).expect("合法补丁");
    flip(&target, 0, 0, 1).apply(&mut target).expect("合法补丁");

    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        journal.undo(&mut target);
    }));
    assert!(result.is_err(), "undo 应当 panic");
}
