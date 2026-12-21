//! 第三十六轮红队回归 R152–R154：align 累计工作量、模式集合排序预处理护栏、
//! 检查点状态自洽；R151 的 HTTP 响应写出总期限单测在 `cli/cli_mcp/http/respond.rs` 内。

use serde_json::json;
use trit_wspace::shard::Checkpoint;
use trit_wspace::wire;
use trit_wspace::{
    Error, Layer, Net, TaskVector, UnitPart, UnitPattern, align, scale_task_rows_patterns,
};

#[test]
fn r152_align_rejects_cumulative_hidden_work() {
    let layer = Layer::new(50, 50, &[0; 2500], &[0; 50]).expect("layer");
    let small = Net::new(vec![layer.clone(); 3]).expect("small");
    assert!(align(&small, &small).is_ok());

    let deep = Net::new(vec![layer; 300]).expect("deep");
    let error = align(&deep, &deep).expect_err("深层对齐累计工作量应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    assert!(error.to_string().contains("累计工作量"), "{error}");
}

#[test]
fn r153_pattern_scaling_rejects_setup_sort_work() {
    let base = Net::zeros(&[1, 1]).expect("base");
    let empty = TaskVector::between(&base, &base).expect("empty");
    let long = UnitPattern {
        parts: vec![UnitPart::Any; 10_000],
        lambda: 1.0,
    };
    let patterns = vec![long; 100];
    let error = scale_task_rows_patterns(&empty, &patterns).expect_err("模式集合预处理应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");

    let legal = [UnitPattern {
        parts: vec![UnitPart::Any, UnitPart::Any],
        lambda: 1.0,
    }];
    assert!(scale_task_rows_patterns(&empty, &legal).is_ok());
}

#[test]
fn r154_checkpoint_rejects_inconsistent_shard_state() {
    let base = wire::checkpoint_to_value(&Checkpoint {
        shard: 0,
        entries: 0,
        head: 0,
        net: Net::zeros(&[1, 1]).expect("net"),
        applied: 0,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    });
    let mut shard_zero_oracles = base.clone();
    shard_zero_oracles["oracles"] = json!([{"domain": "boolean", "vars": 1, "table": "00"}]);
    let error = wire::checkpoint_from_value(&shard_zero_oracles).expect_err("shard=0 不应带表");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("shard=0"), "{error}");

    let mut shard_over_entries = base.clone();
    shard_over_entries["shard"] = json!(2);
    shard_over_entries["entries"] = json!(1);
    shard_over_entries["applied"] = json!(1);
    let error =
        wire::checkpoint_from_value(&shard_over_entries).expect_err("shard 不应超过 entries");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过 entries"), "{error}");

    let mut legal = base;
    legal["shard"] = json!(1);
    legal["entries"] = json!(1);
    legal["applied"] = json!(1);
    assert_eq!(
        wire::checkpoint_from_value(&legal).expect("合法检查点").shard,
        1
    );
}