//! `Net::state_key` 的无损键测试，以及 repair 去重路径的回归锚点。

use trit_wspace::{Layer, Net, Trit};

fn layer(rows: usize, cols: usize, trits: &[i8], bias: &[i8]) -> Layer {
    Layer::new(rows, cols, trits, bias).expect("valid layer")
}

#[test]
fn state_key_is_deterministic_and_distinguishes_behavior_fields() {
    let base = Net::new(vec![layer(2, 2, &[1, 0, 0, -1], &[0, 1])]).unwrap();
    let same = base.clone();
    assert_eq!(base.state_key(), same.state_key());

    let changed_weight = Net::new(vec![layer(2, 2, &[0, 0, 0, -1], &[0, 1])]).unwrap();
    let changed_bias = Net::new(vec![layer(2, 2, &[1, 0, 0, -1], &[0, 0])]).unwrap();
    assert_ne!(base.state_key(), changed_weight.state_key());
    assert_ne!(base.state_key(), changed_bias.state_key());

    let residual = Net::new(vec![layer(2, 2, &[1, 0, 0, -1], &[0, 1]).residual()]).unwrap();
    assert_ne!(base.state_key(), residual.state_key());
}

#[test]
fn state_key_ignores_scale_gauge_but_state_hash_covers_resid() {
    let plain = Net::new(vec![layer(1, 1, &[1], &[0])]).unwrap();
    let scaled = Net::new(vec![
        Layer::with_scales(1, 1, &[1], &[0], vec![2.5]).unwrap(),
    ])
    .unwrap();
    assert_eq!(plain.state_key(), scaled.state_key());
    assert_eq!(plain.state_hash(), scaled.state_hash());

    let residual = Net::new(vec![layer(1, 1, &[1], &[0]).residual()]).unwrap();
    assert_ne!(plain.state_key(), residual.state_key());
    assert_ne!(plain.state_hash(), residual.state_hash());
}

#[test]
fn repair_small_bfs_still_returns_exact_patch_after_key_switch() {
    use trit_wspace::Oracle;
    use trit_wspace::repair::{RepairOptions, repair};

    let net = Net::new(vec![layer(1, 2, &[1, 0], &[0])]).unwrap();
    let input = vec![Trit::Pos, Trit::Pos];
    let oracle = Oracle::new(vec![input], vec![vec![Trit::Neg]]).unwrap();
    let options = RepairOptions {
        max_edits: 3,
        exhaustive_states: 1_000_000,
        ..RepairOptions::default()
    };
    let found = repair(&net, &oracle, &options)
        .unwrap()
        .expect("repair hits");
    assert_eq!(found.after_loss, 0);
    assert!(found.evaluated > 0);
    let mut patched = net.clone();
    found.patch.apply(&mut patched).unwrap();
    assert_eq!(oracle.loss(&patched).unwrap(), 0);
}
