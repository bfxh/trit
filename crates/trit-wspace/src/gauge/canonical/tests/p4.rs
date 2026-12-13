use super::*;

#[test]
fn bounded_pruned_nodes_consume_node_budget() {
    // 与 Lean `searchBestCostCountsLayer_some_used` 对拍的 Rust 锚点：层下界
    // 早退节点只扣 1 个节点、不加扫描，因此 `nodes` 必须把它们算进去。
    // 这里用零首层触发 `bounded > 0`，再以无界搜索实测的 `nodes` 为预算：
    // 恰好够就成功且 `bounded` 一致，少一格就必须报错。
    let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();

    let mut wide = SearchStats::default();
    let unbounded = canonicalize_impl(
        &net,
        &mut wide,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    assert!(wide.bounded > 0, "零首层应触发层下界剪枝");

    let mut tight = SearchStats::default();
    let bounded =
        canonicalize_impl(&net, &mut tight, MAX_CANDIDATES, wide.nodes, wide.scanned).unwrap();
    assert_eq!(bounded.net, unbounded.net, "预算够时结果必须一致");
    assert_eq!(tight.nodes, wide.nodes, "节点数应把层下界早退节点算进去");
    assert_eq!(tight.bounded, wide.bounded, "层下界计数应一致");
    assert_eq!(tight.scanned, wide.scanned, "层下界早退不增加扫描");

    let mut short = SearchStats::default();
    assert!(
        canonicalize_impl(
            &net,
            &mut short,
            MAX_CANDIDATES,
            wide.nodes - 1,
            wide.scanned
        )
        .is_err(),
        "少一个节点预算就必须报错，不能跳过层下界早退节点"
    );
}
