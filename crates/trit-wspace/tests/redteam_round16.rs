//! 第十六轮红队回归 R63–R66：日志验证集预检、检查点 oracle 上限、
//! 分片单表上限与 Patch::cost 溢出。

use std::fmt::Write as _;

use serde_json::{Value, json};
use trit_wspace::shard::Checkpoint;
use trit_wspace::{AuditLog, Edit, Net, Oracle, Patch, Program, Trit, wire};

#[test]
fn r63_logged_oracle_limit_rejects_declared_large_domain_before_parse() {
    let line = json!({
        "v": 1,
        "seq": 0,
        "name": "big",
        "before": "0000000000000000",
        "after": "0000000000000000",
        "applied": false,
        "rolled_back": false,
        "cost": {},
        "patch": {"version": 1, "edits": []},
        "oracle": {"domain": "boolean", "vars": 13, "table": "0"},
        "prev": "0000000000000000",
        "chain": "0000000000000000",
    })
    .to_string();
    let error = AuditLog::from_jsonl(&line).expect_err("超限 domain 应在解析表前被拒绝");
    assert!(error.to_string().contains("超过日志上限"), "{error}");

    let explicit = json!({
        "v": 1,
        "seq": 0,
        "name": "many",
        "before": "0000000000000000",
        "after": "0000000000000000",
        "applied": false,
        "rolled_back": false,
        "cost": {},
        "patch": {"version": 1, "edits": []},
        "oracle": {
            "inputs": vec!["-"; 4097],
            "outputs": vec![Value::Null; 4097],
        },
        "prev": "0000000000000000",
        "chain": "0000000000000000",
    })
    .to_string();
    let error = AuditLog::from_jsonl(&explicit).expect_err("超限显式验证集应在解析行前被拒绝");
    assert!(error.to_string().contains("超过日志上限"), "{error}");
}

#[test]
fn r64_checkpoint_rejects_oversized_and_too_many_oracles() {
    let base = wire::checkpoint_to_value(&Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net: Net::zeros(&[1, 1]).expect("网"),
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    });
    let mut ok = base.clone();
    ok["oracles"] = json!([{"domain": "boolean", "vars": 1, "table": "00"}]);
    let parsed = wire::checkpoint_from_value(&ok).expect("合法检查点");
    assert_eq!(parsed.oracles.len(), 1);

    let mut oversized = base.clone();
    oversized["oracles"] = json!([{
        "domain": "boolean",
        "vars": 13,
        "table": "0".repeat(8192),
    }]);
    let error = wire::checkpoint_from_value(&oversized).expect_err("超限验证集应被拒绝");
    assert!(error.to_string().contains("超过日志上限"), "{error}");

    let mut too_many = base;
    too_many["oracles"] = Value::Array(vec![Value::Null; 65_537]);
    let error = wire::checkpoint_from_value(&too_many).expect_err("超限 oracle 表应被拒绝");
    assert!(error.to_string().contains("checkpoint oracles"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

fn distinct_row(mut value: usize) -> String {
    let mut row = String::with_capacity(11);
    for _ in 0..11 {
        row.push(match value % 3 {
            0 => '-',
            1 => '0',
            _ => '+',
        });
        value /= 3;
    }
    row
}

#[test]
fn r65_into_shards_rejects_per_shard_oracle_table_over_limit() {
    let count = 65_537usize;
    let mut text = String::with_capacity(count * 240);
    for index in 0..count {
        let row = distinct_row(index);
        writeln!(
            text,
            r#"{{"v":1,"seq":{index},"name":"","before":"0000000000000000","after":"0000000000000000","applied":false,"rolled_back":false,"cost":{{}},"patch":{{"version":1,"edits":[]}},"oracle":{{"inputs":["{row}"],"outputs":["-"]}},"prev":"0000000000000000","chain":"0000000000000000"}}"#
        )
        .expect("写日志行");
    }
    let mut log = AuditLog::from_jsonl(&text).expect("解析日志");
    log.recompute_chain();
    let error = log
        .into_shards(usize::MAX)
        .expect_err("单表超过上限应拒绝而不是产出不可解析分片");
    assert!(error.to_string().contains("oracle 表超过上限"), "{error}");
}

#[test]
fn r66_patch_cost_saturates_on_untrusted_tile_sizes() {
    let net = Net::zeros(&[1, 1]).expect("网");
    let oracle = Oracle::boolean(1, |_| false).expect("验证集");
    let huge = || Edit::FillTile {
        layer: 0,
        row_start: 0,
        rows: usize::MAX,
        cols: usize::MAX,
        col_start: 0,
        to: Trit::Zero,
    };
    let patch = Patch::new(vec![huge(), huge()]);
    let cost = patch.cost(&net);
    assert_eq!(cost.touched, usize::MAX);
    let mut target = net.clone();
    let error = Program::new("huge tile", patch)
        .run(&mut target, &oracle)
        .expect_err("越界 tile 应返回错误而不是溢出 panic");
    assert!(error.to_string().contains("越界"), "{error}");
    assert_eq!(target, net);
}