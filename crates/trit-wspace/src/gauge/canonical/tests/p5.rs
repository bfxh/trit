use super::super::trace::SearchTraceEvent;
use super::*;

#[cfg(feature = "lean-trace")]
#[test]
fn lean_trace_fixture_contains_selected_rules() {
    // 变异门锚点：生成器必须把选中规则和最终网写进 Lean 数据文件；
    // 规则列表名或三值渲染被改坏时，这里逐字比对会失败。
    let fixture = crate::gauge::lean_trace_fixture().unwrap();
    assert!(fixture.contains("def fixtureSelectedRules : List RuleTrace.RuleAtom"));
    assert!(fixture.contains(".swapAdjacentRow 1 1,"));
    assert!(fixture.contains(
        "w := [[.False, .False, .False], [.False, .False, .Unknown], [.Unknown, .Unknown, .False]]"
    ));
}

#[test]
fn trace_events_fold_to_search_stats() {
    // 与 Lean `searchBestStatsCountsLayer` 的单节点折叠对拍：`Visit` / 两个早退
    // / `Leaf` / `Expand` / `Branch` 必须逐节点闭合，且各类事件之和等于最终
    // `SearchStats`。层下界早退节点只记 `LayerPrune`，不得出现 `Expand`。
    let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();

    let mut stats = SearchStats::default();
    stats.trace.enable();
    canonicalize_impl(
        &net,
        &mut stats,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();

    let trace = stats.trace.events();
    let visits = trace
        .iter()
        .filter(|e| matches!(e, SearchTraceEvent::Visit { .. }))
        .count();
    let prefix_prunes = trace
        .iter()
        .filter(|e| matches!(e, SearchTraceEvent::PrefixPrune { .. }))
        .count();
    let layer_prunes = trace
        .iter()
        .filter(|e| matches!(e, SearchTraceEvent::LayerPrune { .. }))
        .count();
    let leaves = trace
        .iter()
        .filter(|e| matches!(e, SearchTraceEvent::Leaf { .. }))
        .count();
    let mut scanned = 0usize;
    let mut filtered = 0usize;
    let mut kept_total = 0usize;
    let mut branches = 0usize;
    let mut deduped = 0usize;
    for event in trace {
        match *event {
            SearchTraceEvent::Expand { all, kept, .. } => {
                scanned += all;
                filtered += all - kept;
                kept_total += kept;
            }
            SearchTraceEvent::Branch { deduped: true, .. } => deduped += 1,
            SearchTraceEvent::Branch { deduped: false, .. } => {}
            _ => {}
        }
        if matches!(event, SearchTraceEvent::Branch { .. }) {
            branches += 1;
        }
    }

    assert_eq!(visits, stats.nodes, "每个节点恰好一条 Visit");
    assert_eq!(prefix_prunes + layer_prunes, stats.pruned, "两类早退之和");
    assert_eq!(layer_prunes, stats.bounded, "层下界早退单独计数");
    assert_eq!(leaves, stats.leaves, "叶节点数");
    assert_eq!(scanned, stats.scanned, "展开节点的 all 之和");
    assert_eq!(filtered, stats.filtered, "all - kept 之和");
    assert_eq!(kept_total, branches, "去重前候选数等于 Branch 数");
    assert_eq!(deduped, stats.deduped, "去重分支数");
    assert!(stats.bounded > 0, "该网必须触发层下界早退");

    // 逐节点树形闭合：Visit 入栈，Prune / Leaf / Close 出栈，Expand 标记当前节点；
    // 非去重 Branch 后必须紧跟下一层 Visit，去重 Branch 不得带子节点。
    let mut open: Vec<(usize, bool)> = Vec::new();
    for (index, event) in trace.iter().enumerate() {
        match *event {
            SearchTraceEvent::Visit { layer } => open.push((layer, false)),
            SearchTraceEvent::PrefixPrune { layer }
            | SearchTraceEvent::LayerPrune { layer }
            | SearchTraceEvent::Leaf { layer, .. } => {
                let Some((top, _)) = open.pop() else {
                    panic!("早退事件缺少对应节点: {event:?}");
                };
                assert_eq!(top, layer, "早退必须在当前节点层: {event:?}");
            }
            SearchTraceEvent::Expand { layer, .. } => {
                let Some((top, expanded)) = open.last_mut() else {
                    panic!("Expand 缺少对应节点");
                };
                assert_eq!(*top, layer, "Expand 必须在当前节点层");
                assert!(!*expanded, "同一节点只能展开一次");
                *expanded = true;
            }
            SearchTraceEvent::Branch { layer, deduped } => {
                let Some((top, expanded)) = open.last() else {
                    panic!("Branch 缺少父节点");
                };
                assert_eq!(*top, layer, "Branch 必须挂在当前展开节点");
                assert!(*expanded, "Branch 之前必须先 Expand");
                if !deduped {
                    let next = trace.get(index + 1).expect("非去重分支必须有子节点");
                    assert!(
                        matches!(next, SearchTraceEvent::Visit { layer: child } if *child == layer + 1),
                        "非去重分支后必须紧跟下一层 Visit: {next:?}"
                    );
                }
            }
            SearchTraceEvent::Close { layer } => {
                let Some((top, expanded)) = open.pop() else {
                    panic!("Close 缺少对应节点");
                };
                assert_eq!(top, layer, "Close 必须在当前节点层");
                assert!(expanded, "只有展开过的节点才需要 Close");
            }
        }
    }
    assert!(open.is_empty(), "所有节点都必须闭合");
}
