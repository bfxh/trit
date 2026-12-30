//! 两个副本**共用同一个写者 id** 时合并仍要正确。
//!
//! 边缘机的账本从主库复制而来，写者 id 天然相同；合并内核若拿写者 id 当命名空间键，两份流会
//! 撞进一个桶，`RECORD` 的本地 id 就改写成错的全局 id（或被判进隔离区）。直接 `anti_entropy` 复现，不碰帧。

use trit_immune::{Journal, NodeId, NodeKind, Trit};

fn temp(name: &str) -> std::path::PathBuf {
    let p = std::env::temp_dir().join(format!(
        "trit-same-writer-{name}-{}.journal",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&p);
    p
}

fn add(j: &mut Journal, name: &str) {
    let n = j.spawn(NodeId(0), NodeKind::Delta, name).unwrap();
    j.record(n, Trit::Hardened, None, "通过").unwrap();
}

#[test]
fn two_replicas_with_the_same_writer_converge() {
    let pa = temp("a");
    let pb = temp("b");
    // 同一个写者 id=1：这是复制账本后的常态，不是异常配置。
    let mut a = Journal::create_as(&pa, "main", 1).unwrap();
    add(&mut a, "登录");
    drop(a);
    std::fs::copy(&pa, &pb).unwrap();

    let mut a = Journal::open_as(&pa, 1).unwrap();
    add(&mut a, "支付");
    // 错开毫秒：同写者 id 的两个**活跃**副本不该并写（HLC 撞同一个戳），这条测的是复制后两条流再合并。
    std::thread::sleep(std::time::Duration::from_millis(5));
    let mut b = Journal::open_as(&pb, 1).unwrap();
    add(&mut b, "审计");

    let (out_a, out_b) = trit_immune::sync::anti_entropy(&mut a, &mut b).expect("对账");
    assert!(
        out_a.deferred.is_empty() && out_b.deferred.is_empty(),
        "共写者的两条流不许被判进隔离区"
    );
    drop((a, b));

    let ta = std::fs::read_to_string(&pa).unwrap();
    let tb = std::fs::read_to_string(&pb).unwrap();
    assert_eq!(ta, tb, "两边要收敛到逐字节相同的日志");
    assert!(ta.contains("支付") && ta.contains("审计"), "两份流都在");
    // 三条 spawn（登录/支付/审计）的 RECORD 必须指向三个不同节点，否则就是撞桶改写错了。
    let ids: Vec<&str> = ta
        .lines()
        .filter(|l| l.contains("\tRECORD\t"))
        .map(|l| l.split('\t').nth(2).unwrap_or(""))
        .collect();
    assert_eq!(ids.len(), 3, "三条 RECORD");
    let n: std::collections::BTreeSet<_> = ids.iter().collect();
    assert_eq!(n.len(), 3, "RECORD 须指向不同节点：{ids:?}");
    let _ = std::fs::remove_file(&pa);
    let _ = std::fs::remove_file(&pb);
}
