//! Lean `BelnapMerge` 单元格模型锚点：`merge_cell` 在真序 / 知识序下的
//! `Agreed` / `Conflicted` / `Undetermined` 判定与 `MergeStrategy` 分派。
//!
//! 对应 `lean/TritFormal/BelnapMerge.lean`：
//! `mergeCellTruth_{agreed,conflicted,undetermined}_iff`、
//! `mergeCellKnowledge_agreed_iff`、`mergeCellKnowledge_not_conflicted`、
//! `mergeCellDecision`、`proofTriple_BelnapMerge_negative`。

use trit_clean::{MergeDecision, MergeStrategy, Value, merge_cell};

fn values(obs: &[Option<i64>]) -> Vec<Value> {
    obs.iter()
        .map(|o| match o {
            None => Value::Null,
            Some(v) => Value::Int(*v),
        })
        .collect()
}

fn observations() -> Vec<Vec<Option<i64>>> {
    let mut out = vec![vec![]];
    for a in [None, Some(1), Some(2)] {
        out.push(vec![a]);
    }
    for a in [None, Some(1), Some(2)] {
        for b in [None, Some(1), Some(2)] {
            out.push(vec![a, b]);
        }
    }
    for a in [None, Some(1), Some(2)] {
        for b in [None, Some(1), Some(2)] {
            for c in [None, Some(1), Some(2)] {
                out.push(vec![a, b, c]);
            }
        }
    }
    out
}

#[test]
fn lean_belnap_merge_cell_truth_decision_anchor() {
    for obs in observations() {
        let merged = merge_cell(&values(&obs), MergeStrategy::Truth);
        let distinct: Vec<i64> = obs.iter().flatten().copied().collect();
        let first = distinct.first().copied();
        let unanimous = first.is_some() && distinct.iter().all(|v| Some(*v) == first);
        match (first, unanimous) {
            (None, _) => {
                assert!(
                    obs.iter().all(Option::is_none),
                    "truth undetermined iff all NULL: {obs:?}"
                );
                assert_eq!(merged.decision, MergeDecision::Undetermined);
            }
            (Some(v), true) => {
                assert!(
                    obs.iter().all(|o| o.is_none() || *o == Some(v)),
                    "truth agreed iff all non-null equal v: {obs:?}"
                );
                assert_eq!(merged.decision, MergeDecision::Agreed(Value::Int(v)));
            }
            (Some(_), false) => {
                let mut distinct_sorted = distinct.clone();
                distinct_sorted.sort_unstable();
                distinct_sorted.dedup();
                assert!(
                    distinct_sorted.len() >= 2,
                    "truth conflict needs two values"
                );
                assert_eq!(
                    merged.decision,
                    MergeDecision::Conflicted(
                        distinct_sorted.into_iter().map(Value::Int).collect()
                    )
                );
            }
        }
    }
}

#[test]
fn lean_belnap_merge_cell_knowledge_decision_anchor() {
    for obs in observations() {
        let merged = merge_cell(&values(&obs), MergeStrategy::Knowledge);
        let first = obs.first().copied().flatten();
        let all_same_non_null = first.is_some() && obs.iter().all(|o| *o == Some(first.unwrap()));
        match first {
            Some(v) if all_same_non_null => {
                assert!(
                    obs.iter().all(|o| *o == Some(v)),
                    "knowledge agreed iff all non-null same v: {obs:?}"
                );
                assert_eq!(merged.decision, MergeDecision::Agreed(Value::Int(v)));
            }
            _ => {
                assert!(
                    !all_same_non_null,
                    "knowledge falls back to undetermined: {obs:?}"
                );
                assert_eq!(merged.decision, MergeDecision::Undetermined);
                assert!(
                    merged
                        .candidates
                        .iter()
                        .all(|c| c.state != trit_belnap::B4::B),
                    "knowledge never conflicts: {obs:?}"
                );
            }
        }
        assert!(
            !matches!(merged.decision, MergeDecision::Conflicted(_)),
            "mergeCellKnowledge_not_conflicted: {obs:?}"
        );
    }
}

#[test]
fn lean_belnap_merge_strategy_dispatch_negative_anchor() {
    // 两个来源 1 与 NULL：真序保留 1，知识序退化为未定。
    let mixed = values(&[Some(1), None]);
    assert_eq!(
        merge_cell(&mixed, MergeStrategy::Truth).decision,
        MergeDecision::Agreed(Value::Int(1))
    );
    assert_eq!(
        merge_cell(&mixed, MergeStrategy::Knowledge).decision,
        MergeDecision::Undetermined
    );
    // 两个冲突值：真序 Conflicted，知识序永不为 Conflicted。
    let conflict = values(&[Some(1), Some(2)]);
    assert!(matches!(
        merge_cell(&conflict, MergeStrategy::Truth).decision,
        MergeDecision::Conflicted(_)
    ));
    assert_eq!(
        merge_cell(&conflict, MergeStrategy::Knowledge).decision,
        MergeDecision::Undetermined
    );
}
