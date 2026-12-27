//! 第三十九轮红队回归 R162、R164：验证集评估工作量护栏与恢复游标的继承 oracle 表校验。

use serde_json::Value;
use trit_wspace::{
    AuditLog, Behavior, Edit, Error, Layer, Net, Oracle, Patch, ShardCursor, ShardedLog, Trit,
    eval,
};

#[test]
fn r162_oracle_outputs_rejects_work_amplification() {
    let hidden = Layer::new(200, 30, &[0; 6000], &[0; 200]).expect("hidden");
    let output = Layer::new(1, 200, &[0; 200], &[0]).expect("output");
    let net = Net::new(vec![hidden, output]).expect("net");
    let inputs: Vec<Vec<Trit>> = (0..800)
        .map(|i| {
            (0..30)
                .map(|j| if (i + j) % 2 == 0 { Trit::Pos } else { Trit::Neg })
                .collect()
        })
        .collect();
    let outputs: Vec<Vec<Trit>> = (0..800).map(|_| vec![Trit::Zero]).collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle");
    let error = oracle.outputs_of(&net).expect_err("评估工作量应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    let evaluate_error = eval::evaluate(&net, &oracle).expect_err("evaluate 应继承护栏");
    assert!(matches!(evaluate_error, Error::Wire(_)), "{evaluate_error}");
    let behavior_error = Behavior::of(&net, &oracle).expect_err("Behavior::of 应继承护栏");
    assert!(matches!(behavior_error, Error::Wire(_)), "{behavior_error}");

    let small_net = Net::new(vec![Layer::new(1, 2, &[1, 1], &[0]).expect("small layer")])
        .expect("small net");
    let small = Oracle::new(vec![vec![Trit::Neg, Trit::Pos]], vec![vec![Trit::Zero]])
        .expect("small oracle");
    assert!(eval::evaluate(&small_net, &small).is_ok());
}

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("xor net")
}

fn break_patch() -> Patch {
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Zero,
    }])
}

fn fix_patch() -> Patch {
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Neg,
    }])
}

fn sample_log() -> AuditLog {
    let start = xor_net();
    let mut broken = start.clone();
    break_patch().apply(&mut broken).expect("break");
    let mut fixed = broken.clone();
    fix_patch().apply(&mut fixed).expect("fix");
    let oracle = Oracle::boolean(2, |bits| bits[0] != bits[1]).expect("oracle");
    let mut log = AuditLog::new();
    log.record_with_oracle(
        "break",
        &start,
        &broken,
        break_patch(),
        true,
        false,
        Some(&oracle),
    )
    .expect("record break");
    log.record_with_oracle(
        "fix",
        &broken,
        &fixed,
        fix_patch(),
        true,
        false,
        Some(&oracle),
    )
    .expect("record fix");
    log.record_with_oracle(
        "noop",
        &fixed,
        &fixed,
        fix_patch(),
        false,
        false,
        Some(&oracle),
    )
    .expect("record noop");
    log
}

#[test]
fn r164_shard_cursor_rejects_invalid_inherited_oracles() {
    let texts = sample_log().into_shards(2).expect("split").to_texts();
    let mut first = ShardCursor::new();
    first.push(&texts[0]).expect("first shard");
    let shard = first.shard_count();
    let entries = first.entries();
    let head = first.head();
    let mut invalid = ShardCursor::resume(shard, entries, head, vec![Value::Null]);
    let error = invalid.push(&texts[1]).expect_err("继承 oracle 表须校验");
    assert!(error.to_string().contains("oracle"), "{error}");

    let table: Vec<Value> = ShardedLog::from_texts(&texts)
        .expect("parse")
        .shards()[0]
        .header()
        .oracles
        .iter()
        .map(|value| (**value).clone())
        .collect();
    let mut valid = ShardCursor::resume(shard, entries, head, table);
    valid.push(&texts[1]).expect("合法继承表应可续放");
    assert_eq!(valid.shard_count(), 2);
}