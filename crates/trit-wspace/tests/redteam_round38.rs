//! 第三十八轮红队回归 R159–R161：Layer::from_f32 有限大权重 / 非有限值、
//! ShardReplay::push 直接检查点状态不变量、gptq::absmean 空形状校验。

use trit_wspace::gptq::absmean;
use trit_wspace::shard::{Checkpoint, ShardReplay};
use trit_wspace::{Error, Layer, Net, Trit};

#[test]
fn r159_layer_from_f32_handles_large_finite_and_rejects_nonfinite() {
    let layer = Layer::from_f32(1, 2, &[f32::MAX, f32::MAX], &[0.0])
        .expect("有限大权重不应因 f32 求和行为溢出被拒绝");
    assert_eq!(layer.trit(0, 0), Some(Trit::Pos));
    assert_eq!(layer.trit(0, 1), Some(Trit::Pos));
    assert_eq!(layer.scale(0), Some(f32::MAX));

    let error = Layer::from_f32(1, 2, &[1.0, f32::NAN], &[0.0])
        .expect_err("非有限权重应被前置拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("非有限值不能三值化"), "{error}");
    assert!(error.to_string().contains("第 0 行第 1 列"), "{error}");

    let error = Layer::from_f32(1, 2, &[1.0, 1.0], &[f32::INFINITY])
        .expect_err("非有限 bias 应被前置拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("非有限值不能三值化"), "{error}");
    assert!(error.to_string().contains("bias 第 0 个元素"), "{error}");
}

#[test]
fn r160_shard_replay_rejects_inconsistent_checkpoint_state() {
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
    let error = ShardReplay::resume(&bad_counts)
        .push("{}")
        .expect_err("计数与 entries 不一致的检查点应被拒绝");
    assert!(error.to_string().contains("检查点计数"), "{error}");

    let bad_shard = Checkpoint {
        shard: 2,
        entries: 1,
        head: 0,
        net: net.clone(),
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    let error = ShardReplay::resume(&bad_shard)
        .push("{}")
        .expect_err("分片数超过 entries 的检查点应被拒绝");
    assert!(error.to_string().contains("超过 entries"), "{error}");

    let bad_zero = Checkpoint {
        shard: 0,
        entries: 0,
        head: 0,
        net: net.clone(),
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    let error = ShardReplay::resume(&bad_zero)
        .push("{}")
        .expect_err("shard=0 却带计数的检查点应被拒绝");
    assert!(error.to_string().contains("shard=0"), "{error}");

    let legal = Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net,
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    let error = ShardReplay::resume(&legal)
        .push("{}")
        .expect_err("合法检查点应继续进入分片解析");
    assert!(!error.to_string().contains("检查点"), "{error}");
}

#[test]
fn r161_gptq_absmean_rejects_empty_shape() {
    for (rows, cols) in [(0, 0), (1, 0), (0, 3)] {
        let error = absmean(&[], rows, cols).expect_err("空形状应返回 EmptyLayer");
        assert!(
            matches!(error, Error::EmptyLayer { rows: r, cols: c } if r == rows && c == cols),
            "{error}"
        );
    }
}