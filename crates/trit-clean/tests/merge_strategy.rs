//! 多源 Belnap 合并策略与主库 `trit-belnap` / 三支门的联动对拍。

use trit_belnap::{B4, merge_knowledge, merge_truth};
use trit_clean::{
    Candidate, CellMerge, Column, Costs, MergeCounts, MergeDecision, MergeError, MergeReport,
    MergeStrategy, Policy, SampleBudget, Table, Ty, Value, evaluate, gate, merge_cell,
    merge_claims, merge_tables, parse_rules,
};

fn table(rows: Vec<Vec<Value>>) -> Table {
    let mut t = Table::new(vec![
        Column::new("age", Ty::Int),
        Column::new("name", Ty::Text),
    ]);
    for row in rows {
        t.push_row(row).unwrap();
    }
    t
}

/// `merge_claims` 必须逐对等于 `trit_belnap` 的 `merge_truth` / `merge_knowledge`。
#[test]
fn merge_claims_matches_belnap_merge_functions() {
    let all = [B4::N, B4::F, B4::T, B4::B];
    for a in all {
        for b in all {
            assert_eq!(
                merge_claims(&[a, b], MergeStrategy::Truth),
                merge_truth([a, b]),
                "truth {a:?} {b:?}"
            );
            assert_eq!(
                merge_claims(&[a, b], MergeStrategy::Knowledge),
                merge_knowledge([a, b]),
                "knowledge {a:?} {b:?}"
            );
        }
    }
    assert_eq!(merge_claims(&[], MergeStrategy::Truth), B4::N);
    assert_eq!(merge_claims(&[], MergeStrategy::Knowledge), B4::N);
    // B（矛盾）在真序/知识序下与 F 组合的结果不同。
    assert_eq!(merge_claims(&[B4::F, B4::B], MergeStrategy::Truth), B4::B);
    assert_eq!(
        merge_claims(&[B4::F, B4::B], MergeStrategy::Knowledge),
        B4::F
    );
}

#[test]
fn cell_single_and_duplicate_sources_agree() {
    let only = [Value::Int(7)];
    for strategy in [MergeStrategy::Truth, MergeStrategy::Knowledge] {
        let merged = merge_cell(&only, strategy);
        assert_eq!(merged.decision, MergeDecision::Agreed(Value::Int(7)));
        assert_eq!(
            merged.candidates,
            vec![Candidate {
                value: Value::Int(7),
                state: B4::T
            }]
        );
    }
    let duplicates = [Value::Text("a".into()), Value::Text("a".into())];
    for strategy in [MergeStrategy::Truth, MergeStrategy::Knowledge] {
        assert_eq!(
            merge_cell(&duplicates, strategy).decision,
            MergeDecision::Agreed(Value::Text("a".into()))
        );
    }
}

#[test]
fn null_is_unknown_and_strategies_differ() {
    let all_null = [Value::Null, Value::Null];
    for strategy in [MergeStrategy::Truth, MergeStrategy::Knowledge] {
        let merged = merge_cell(&all_null, strategy);
        assert_eq!(merged.decision, MergeDecision::Undetermined);
        assert!(merged.candidates.is_empty());
    }
    // 一个来源给出值、另一个来源 NULL：真序（任一支持）收下；知识序（需一致）未定。
    let mixed = [Value::Int(1), Value::Null];
    let truth = merge_cell(&mixed, MergeStrategy::Truth);
    assert_eq!(truth.decision, MergeDecision::Agreed(Value::Int(1)));
    assert_eq!(truth.candidates[0].state, B4::T);
    let knowledge = merge_cell(&mixed, MergeStrategy::Knowledge);
    assert_eq!(knowledge.decision, MergeDecision::Undetermined);
    assert_eq!(knowledge.candidates[0].state, B4::N);
}

#[test]
fn conflicting_values_truth_is_conflict_and_knowledge_is_undetermined() {
    let values = [Value::Int(1), Value::Int(2)];
    let truth = merge_cell(&values, MergeStrategy::Truth);
    assert_eq!(
        truth.decision,
        MergeDecision::Conflicted(vec![Value::Int(1), Value::Int(2)])
    );
    assert_eq!(
        truth.candidates,
        vec![
            Candidate {
                value: Value::Int(1),
                state: B4::T
            },
            Candidate {
                value: Value::Int(2),
                state: B4::T
            }
        ]
    );

    let knowledge = merge_cell(&values, MergeStrategy::Knowledge);
    assert_eq!(knowledge.decision, MergeDecision::Undetermined);
    assert_eq!(
        knowledge.candidates,
        vec![
            Candidate {
                value: Value::Int(1),
                state: B4::N
            },
            Candidate {
                value: Value::Int(2),
                state: B4::N
            }
        ]
    );
}

#[test]
fn candidates_are_sorted_and_order_independent() {
    let values = [
        Value::Text("b".into()),
        Value::Int(2),
        Value::Int(1),
        Value::Text("a".into()),
    ];
    let reversed: Vec<Value> = values.iter().rev().cloned().collect();
    let forward = merge_cell(&values, MergeStrategy::Truth);
    let backward = merge_cell(&reversed, MergeStrategy::Truth);
    assert_eq!(forward, backward);
    let order: Vec<Value> = forward.candidates.iter().map(|c| c.value.clone()).collect();
    assert_eq!(
        order,
        vec![
            Value::Int(1),
            Value::Int(2),
            Value::Text("a".into()),
            Value::Text("b".into())
        ]
    );
    assert_eq!(forward.decision, MergeDecision::Conflicted(order.clone()));
    assert!(forward.candidates.iter().all(|c| c.state == B4::T));
}

#[test]
fn merge_tables_truth_report_counts_and_table() {
    let left = table(vec![
        vec![Value::Int(1), Value::Text("a".into())],
        vec![Value::Null, Value::Text("b".into())],
    ]);
    let right = table(vec![
        vec![Value::Int(2), Value::Text("a".into())],
        vec![Value::Null, Value::Null],
    ]);
    let report: MergeReport =
        merge_tables(&[left.clone(), right.clone()], MergeStrategy::Truth).unwrap();
    assert_eq!(
        report.counts,
        MergeCounts {
            agreed: 2,
            conflicted: 1,
            undetermined: 1
        }
    );
    assert_eq!(
        report.table.rows,
        vec![
            vec![Value::Null, Value::Text("a".into())],
            vec![Value::Null, Value::Text("b".into())]
        ]
    );
    let conflict: &CellMerge = report.cell(0, 0).unwrap();
    assert_eq!(
        conflict.decision,
        MergeDecision::Conflicted(vec![Value::Int(1), Value::Int(2)])
    );
    assert_eq!(
        report.cell(1, 1).unwrap().decision,
        MergeDecision::Agreed(Value::Text("b".into()))
    );
    assert_eq!(
        report.cell(1, 0).unwrap().decision,
        MergeDecision::Undetermined
    );
    assert!(report.cell(2, 0).is_none());
}

#[test]
fn merge_tables_knowledge_requires_consensus() {
    let left = table(vec![
        vec![Value::Int(1), Value::Text("a".into())],
        vec![Value::Null, Value::Text("b".into())],
    ]);
    let right = table(vec![
        vec![Value::Int(2), Value::Text("a".into())],
        vec![Value::Null, Value::Null],
    ]);
    let report = merge_tables(&[left, right], MergeStrategy::Knowledge).unwrap();
    assert_eq!(
        report.counts,
        MergeCounts {
            agreed: 1,
            conflicted: 0,
            undetermined: 3
        }
    );
    assert_eq!(
        report.table.rows,
        vec![
            vec![Value::Null, Value::Text("a".into())],
            vec![Value::Null, Value::Null]
        ]
    );
    let conflict = report.cell(0, 0).unwrap();
    assert_eq!(conflict.decision, MergeDecision::Undetermined);
    assert_eq!(conflict.candidates.len(), 2);
    assert!(conflict.candidates.iter().all(|c| c.state == B4::N));
}

/// 合并后的冲突格变成 SQL NULL ⇒ `CHECK age >= 0` 得到 UNKNOWN ⇒ 三支门 defer。
#[test]
fn merged_conflict_flows_into_sql_evaluation_and_gate() {
    let left = table(vec![vec![Value::Int(1), Value::Text("a".into())]]);
    let right = table(vec![vec![Value::Int(2), Value::Text("a".into())]]);
    let report = merge_tables(&[left, right], MergeStrategy::Truth).unwrap();
    let rules = parse_rules(&report.table, "CHECK age >= 0").unwrap();
    let evaluation = evaluate(&report.table, &rules);
    assert_eq!(evaluation.counts().unknown, 1);
    assert_eq!(evaluation.counts().no, 0);
    let gate_report = gate(
        &report.table,
        &rules,
        &[],
        &Policy::Loss(Costs::default()),
        SampleBudget::default(),
    )
    .unwrap();
    assert_eq!(gate_report.counts.defer, 1);
    assert_eq!(gate_report.counts.accept, 0);
    assert_eq!(gate_report.counts.reject, 0);
}

#[test]
fn merge_tables_reports_structural_errors() {
    assert!(matches!(
        merge_tables(&[], MergeStrategy::Truth),
        Err(MergeError::NoSources)
    ));
    let base = table(vec![vec![Value::Int(1), Value::Text("a".into())]]);
    let different_name = Table::new(vec![
        Column::new("age", Ty::Int),
        Column::new("title", Ty::Text),
    ]);
    let err = merge_tables(&[base.clone(), different_name], MergeStrategy::Truth).unwrap_err();
    assert!(matches!(
        err,
        MergeError::SchemaMismatch {
            source_index: 1,
            column: 1,
            ..
        }
    ));
    let fewer_rows = table(vec![]);
    let err = merge_tables(&[base.clone(), fewer_rows], MergeStrategy::Truth).unwrap_err();
    assert!(matches!(
        err,
        MergeError::RowCountMismatch {
            source_index: 1,
            expected: 1,
            actual: 0
        }
    ));
    let malformed = Table {
        columns: vec![Column::new("age", Ty::Int)],
        rows: vec![vec![Value::Int(1), Value::Int(2)]],
    };
    let err = merge_tables(&[malformed], MergeStrategy::Truth).unwrap_err();
    assert!(matches!(
        err,
        MergeError::RowWidthMismatch {
            source_index: 0,
            row: 0,
            expected: 1,
            actual: 2
        }
    ));
    let wrong_type = Table {
        columns: vec![Column::new("age", Ty::Int)],
        rows: vec![vec![Value::Text("oops".into())]],
    };
    let err = merge_tables(&[wrong_type], MergeStrategy::Truth).unwrap_err();
    assert!(matches!(err, MergeError::Table(_)));
}
