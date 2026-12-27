//! 第二十六轮红队回归 R109–R113：Empirical 探针边界、空清单创世头/形状、
//! 对齐比较量护栏、f32 偏置合并查表与分片游标计数溢出。

use serde_json::{Value, json};
use trit_wspace::{
    AcceptancePolicy, AuditLog, CertificateLevel, Layer, LowRankGate, Net, Oracle, Patch,
    ProbeRule, ProgramStep, ShardCursor, ShardManifest, ShardedLog, TaskVector, Trit,
    WeightProgram, align, apply_program, merge_tasks_weighted,
};

fn one_layer() -> Net {
    Net::new(vec![Layer::new(1, 1, &[0], &[0]).expect("layer")]).expect("net")
}

#[test]
fn r109_empirical_program_forces_strict_improvement_over_weaker_probe_rules() {
    let before = one_layer();
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero]]).expect("oracle");
    let program = WeightProgram::new(
        "noop-gate",
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer: 0,
            rows: vec![0],
            cols: vec![0],
            to: Trit::Zero,
        })],
    );
    for rule in [ProbeRule::Equal, ProbeRule::NonRegression] {
        for require in [CertificateLevel::Local, CertificateLevel::Empirical] {
            let policy = AcceptancePolicy {
                require,
                probe: Some(oracle.clone()),
                probe_rule: rule,
            };
            let mut net = before.clone();
            let report = apply_program(&mut net, &program, &policy).expect("report");
            assert!(
                !report.accepted && report.rolled_back && report.certificate.is_none(),
                "{rule:?}/{require:?}: {report:?}"
            );
            assert_eq!(net, before, "拒绝后必须保持原网");
        }
    }
}

#[test]
fn r110_manifest_rejects_empty_chain_head_and_shape_inconsistency() {
    let empty = ShardedLog::new();
    let manifest = ShardManifest::of(&empty);
    manifest
        .verify_texts(&[])
        .expect("合法空清单的创世头必须通过");
    assert_eq!(
        ShardManifest::from_value(&manifest.to_value()).expect("parse empty"),
        manifest
    );

    let mut bad_head = manifest.clone();
    bad_head.head = 0xdead;
    assert!(
        bad_head
            .verify_texts(&[])
            .expect_err("空清单伪造 head 必须拒绝")
            .to_string()
            .contains("创世")
    );
    let forged_json = json!({
        "version": 1,
        "entries": 0,
        "head": "000000000000dead",
        "shards": [],
    });
    assert!(
        ShardManifest::from_value(&forged_json)
            .expect_err("JSON 空清单伪造 head 必须拒绝")
            .to_string()
            .contains("创世")
    );
    let mut bad_version = manifest;
    bad_version.version = 9;
    assert!(
        bad_version
            .verify_texts(&[])
            .expect_err("手工版本号必须校验")
            .to_string()
            .contains("版本")
    );

    let net = one_layer();
    let mut log = AuditLog::new();
    log.record("noop", &net, &net, Patch::default(), false, false)
        .expect("record");
    let shards = log.into_shards(1).expect("split");
    let texts = shards.to_texts();
    let manifest = ShardManifest::of(&shards);
    manifest.verify_texts(&texts).expect("valid manifest");
    let mut value = manifest.to_value();
    value["entries"] = json!(2);
    assert!(
        ShardManifest::from_value(&value)
            .expect_err("总条数不一致必须拒绝")
            .to_string()
            .contains("条数")
    );
    let mut value = manifest.to_value();
    value["shards"][0]["first_seq"] = json!(1);
    assert!(
        ShardManifest::from_value(&value)
            .expect_err("first_seq 不连续必须拒绝")
            .to_string()
            .contains("first_seq")
    );
    let mut value = manifest.to_value();
    value["head"] = json!("000000000000dead");
    assert!(
        ShardManifest::from_value(&value)
            .expect_err("最后一片 head 不一致必须拒绝")
            .to_string()
            .contains("head")
    );
}

#[test]
fn r111_align_rejects_oversized_greedy_comparison_work() {
    let net = Net::zeros(&[100, 1024, 1]).expect("wide net");
    let error = align(&net, &net).expect_err("大形状贪心对齐必须被护栏拒绝");
    assert!(error.to_string().contains("累计工作量"), "{error}");
    let small = Net::zeros(&[4, 8, 2]).expect("small net");
    align(&small, &small).expect("小形状对齐保持可用");
}

fn biased_net(hidden: Vec<f32>, output: Vec<f32>) -> Net {
    let first = Layer::new(3, 2, &[0; 6], &[0; 3])
        .expect("hidden")
        .with_bias_f32(hidden)
        .expect("hidden bias");
    let last = Layer::new(1, 3, &[0; 3], &[0])
        .expect("output")
        .with_bias_f32(output)
        .expect("output bias");
    Net::new(vec![first, last]).expect("net")
}

#[test]
fn r112_task_bias_lookup_keeps_layer_row_indexing_across_tasks() {
    let base = Net::new(vec![
        Layer::new(3, 2, &[0; 6], &[0; 3]).expect("hidden"),
        Layer::new(1, 3, &[0; 3], &[0]).expect("output"),
    ])
    .expect("base");
    let a = biased_net(vec![0.0, 2.0, -4.0], vec![4.0]);
    let b = biased_net(vec![4.0, 6.0, -2.0], vec![8.0]);
    let tasks = vec![
        TaskVector::between(&base, &a).expect("task a"),
        TaskVector::between(&base, &b).expect("task b"),
    ];
    let merged = merge_tasks_weighted(&base, &tasks, &[1.0, 3.0]).expect("merged");
    assert_eq!(merged.layers()[0].bias_f32(), &[3.0, 5.0, -2.5]);
    assert_eq!(merged.layers()[1].bias_f32(), &[7.0]);
}

fn normal_shard() -> (Value, String) {
    let net = one_layer();
    let mut log = AuditLog::new();
    log.record("noop", &net, &net, Patch::default(), false, false)
        .expect("record");
    let text = log
        .into_shards(1)
        .expect("split")
        .to_texts()
        .remove(0);
    let mut lines = text.lines();
    let header: Value = serde_json::from_str(lines.next().expect("header")).expect("header json");
    let entry = lines.next().expect("entry").to_string();
    (header, entry)
}

#[test]
fn r113_shard_cursor_rejects_entry_and_shard_counter_overflow() {
    let (mut header, entry) = normal_shard();
    header["first_seq"] = json!(usize::MAX);
    let mut entry_value: Value = serde_json::from_str(&entry).expect("entry json");
    entry_value["seq"] = json!(usize::MAX);
    let mut forged_log = AuditLog::from_jsonl(&entry_value.to_string()).expect("parse entry");
    forged_log.recompute_chain();
    let entry_text = forged_log.to_jsonl();
    let recomputed: Value = serde_json::from_str(entry_text.trim()).expect("recomputed entry");
    header["shard"] = json!(1);
    header["prev"] = json!("0000000000000000");
    header["head"] = recomputed["chain"].clone();
    let seq_overflow = format!("{header}\n{recomputed}\n");
    let mut cursor = ShardCursor::resume(1, usize::MAX, 0, Vec::new());
    let error = cursor
        .push(&seq_overflow)
        .expect_err("序号递增溢出必须返回错误");
    assert!(error.to_string().contains("序号递增溢出"), "{error}");
    assert_eq!(cursor.entries(), usize::MAX);
    assert_eq!(cursor.shard_count(), 1);

    let (mut header, entry) = normal_shard();
    header["shard"] = json!(usize::MAX);
    let shard_overflow = format!("{header}\n{entry}\n");
    let mut cursor = ShardCursor::resume(usize::MAX, usize::MAX, 0, Vec::new());
    let error = cursor
        .push(&shard_overflow)
        .expect_err("分片计数溢出必须返回错误");
    assert!(error.to_string().contains("分片计数溢出"), "{error}");
    assert_eq!(cursor.shard_count(), usize::MAX);
    assert_eq!(cursor.entries(), usize::MAX);
}