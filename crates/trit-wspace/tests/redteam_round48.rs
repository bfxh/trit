//! 第四十八轮红队 R194–R196：补丁重复目标位图、检查点恢复自洽校验、
//! 行探针均匀抽样不预物化全行坐标。

use trit_wspace::certify::patch_facts;
use trit_wspace::shard::{Checkpoint, ShardReplay};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit, probe};

#[test]
fn r194_patch_facts_large_tile_repeated_uses_bounded_seen() {
    let net = Net::zeros(&[1024, 1024]).expect("1024x1024 net");
    let tile = Edit::FillTile {
        layer: 0,
        row_start: 0,
        rows: 1024,
        cols: 1024,
        col_start: 0,
        to: Trit::Zero,
    };
    let patch = Patch::new(vec![tile.clone(), tile]);
    let facts = patch_facts(&net, &patch);
    assert_eq!(facts.noop, 2, "零网上的全零 FillTile 两次都是空操作");
    assert_eq!(facts.repeated, 1024 * 1024, "第二次整块写入全部计重复");
    assert_eq!(facts.touched, 2 * 1024 * 1024);

    let outside = Patch::new(vec![
        Edit::SetTrit {
            layer: 99,
            row: 5,
            col: 7,
            to: Trit::Pos,
        },
        Edit::SetTrit {
            layer: 99,
            row: 5,
            col: 7,
            to: Trit::Neg,
        },
    ]);
    assert_eq!(
        patch_facts(&net, &outside).repeated,
        1,
        "层外坐标仍按稀疏集合统计重复"
    );
    let out_of_bounds = Patch::new(vec![
        Edit::SetTrit {
            layer: 0,
            row: 5000,
            col: 0,
            to: Trit::Pos,
        },
        Edit::SetTrit {
            layer: 0,
            row: 5000,
            col: 0,
            to: Trit::Neg,
        },
    ]);
    assert_eq!(patch_facts(&net, &out_of_bounds).repeated, 1);
}

#[test]
fn r195_shard_replay_resume_validates_checkpoint_before_finish() {
    let net = Net::zeros(&[1, 1]).expect("net");
    let bad_counts = Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net: net.clone(),
        applied: 2,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    let error = match ShardReplay::resume(&bad_counts) {
        Ok(_) => panic!("计数不一致的检查点不得进入重放"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("检查点计数"), "{error}");

    let bad_oracle = Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net: net.clone(),
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: vec![serde_json::json!({"bad": true})],
    };
    assert!(ShardReplay::resume(&bad_oracle).is_err(), "畸形 oracle 表应被拒绝");

    let legal = Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net: net.clone(),
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    let replay = ShardReplay::resume(&legal).expect("合法检查点应能恢复");
    let (report, restored) = replay.finish();
    assert_eq!(report.entries, 1);
    assert_eq!(report.applied, 1);
    assert_eq!(restored, net);
}

#[test]
fn r196_probe_uniform_selection_does_not_materialize_all_rows() {
    let rows = 100_000usize;
    let net = Net::zeros(&[1, rows]).expect("100k x 1 net");
    let oracle = Oracle::new(vec![vec![Trit::Zero; 1]], vec![vec![Trit::Zero; rows]])
        .expect("oracle");
    let report = probe::probe_rows(&net, &oracle, 1, 1).expect("probe");
    assert_eq!(report.rows, rows);
    assert_eq!(report.probed_rows, 1);
    assert_eq!(report.stride, rows);
    assert!(report.sampled);
    assert_eq!(report.selection, probe::ProbeSelection::Uniform);
    assert_eq!(report.top.len(), 1);
    assert_eq!((report.top[0].layer, report.top[0].row), (0, 0));

    let multi = Net::zeros(&[1, 2, 5]).expect("multi-layer net");
    let multi_oracle = Oracle::new(vec![vec![Trit::Zero; 1]], vec![vec![Trit::Zero; 5]])
        .expect("oracle");
    let report = probe::probe_rows(&multi, &multi_oracle, 3, 0).expect("probe");
    assert_eq!(report.rows, 7);
    assert_eq!(report.probed_rows, 3);
    assert_eq!(report.stride, 3);
    let selected: Vec<(usize, usize)> = report
        .top
        .iter()
        .map(|impact| (impact.layer, impact.row))
        .collect();
    assert_eq!(selected, vec![(0, 0), (1, 1), (1, 4)]);
}