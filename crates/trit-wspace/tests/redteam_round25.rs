//! 第二十五轮红队回归 R104–R108：操作门禁、learned 残差前向/反向、低秩残差 trit 校验、分片游标失败事务性。

use trit_wspace::{
    Analysis, AuditLog, Edit, EditImpact, Error, Layer, Net, Oracle, Patch, ShardCursor, Trit,
    learned, ops, residual::LowRankResidual,
};

#[test]
fn r104_apply_patch_requires_oracle_for_require_flags() {
    let net = Net::new(vec![Layer::new(1, 1, &[0], &[0]).expect("layer")]).expect("net");
    for (before, after) in [(true, false), (false, true), (true, true)] {
        let error = ops::apply_patch(&net, Patch::default(), None, before, after)
            .expect_err("require flag without oracle must be rejected");
        assert!(matches!(error, Error::Audit(_)), "{error}");
    }
    let outcome = ops::apply_patch(&net, Patch::default(), None, false, false).expect("no flags");
    assert!(outcome.applied);
    assert_eq!(outcome.net, net);
}

#[test]
fn r105_learned_features_apply_residual_skip() {
    let net = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[-1, -1])
            .expect("layer0")
            .residual(),
        Layer::new(1, 2, &[1, 0], &[0]).expect("layer1"),
    ])
    .expect("net");
    let oracle =
        Oracle::new(vec![vec![Trit::Pos, Trit::Pos]], vec![vec![Trit::Pos]]).expect("oracle");
    let edit = Edit::SetTrit {
        layer: 1,
        row: 0,
        col: 0,
        to: Trit::Zero,
    };
    let analysis = Analysis {
        before_loss: 0,
        evaluated: 1,
        candidates: vec![EditImpact {
            edit,
            before_loss: 0,
            after_loss: 0,
            gain: 0,
            fixed: 0,
            broken: 0,
            changed: 0,
        }],
    };
    let samples = learned::samples_from_analysis(&net, &oracle, &analysis).expect("samples");
    assert_eq!(samples.len(), 1);
    assert_eq!(samples[0].features[12], 1.0, "col_input_mean 必须看到残差跳连后的 Pos");
    assert_eq!(samples[0].features[13], 1.0, "col_input_nonzero 必须看到残差跳连后的 Pos");
}

#[test]
fn r106_gradient_scores_backpropagate_residual_skip() {
    let net = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("layer0"),
        Layer::new(2, 2, &[0, 0, 0, 0], &[0, 0])
            .expect("layer1")
            .residual(),
        Layer::new(1, 2, &[1, 0], &[0]).expect("layer2"),
    ])
    .expect("net");
    let oracle =
        Oracle::new(vec![vec![Trit::Pos, Trit::Pos]], vec![vec![Trit::Neg]]).expect("oracle");
    let scored = learned::gradient_scores(&net, &oracle).expect("gradient scores");
    let target = scored
        .iter()
        .find(|scored| {
            matches!(
                scored.edit,
                Edit::SetTrit {
                    layer: 0,
                    row: 0,
                    col: 0,
                    to: Trit::Neg
                }
            )
        })
        .expect("layer0 edit present");
    assert_eq!(target.score, 4.0, "残差跳连恒等项必须回传到 layer0 权重梯度");
}

#[test]
fn r107_low_rank_residual_rejects_invalid_trit() {
    let error = LowRankResidual::build(
        &[1.0, 0.0, 0.0, 1.0],
        2,
        2,
        &[2, 0, 0, 1],
        &[1.0, 1.0],
        2,
        1,
    )
    .expect_err("invalid trit must not panic or build a sidecar");
    assert!(matches!(error, Error::InvalidTrit(2)), "{error}");
}

#[test]
fn r108_shard_cursor_push_is_transactional_on_error() {
    let net = Net::new(vec![Layer::new(1, 1, &[0], &[0]).expect("layer")]).expect("net");
    let mut after = net.clone();
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }]);
    patch.apply(&mut after).expect("apply");
    let mut log = AuditLog::new();
    log.record("first", &net, &after, patch, true, false)
        .expect("record first");
    log.record("second", &after, &after, Patch::default(), false, false)
        .expect("record second");
    let shards = log.into_shards(2).expect("into shards");
    let texts = shards.to_texts();
    assert_eq!(texts.len(), 1);
    let mut lines: Vec<String> = texts[0].lines().map(str::to_string).collect();
    assert_eq!(lines.len(), 3, "header + 2 entries");
    let mut second: serde_json::Value = serde_json::from_str(&lines[2]).expect("entry json");
    second["chain"] = serde_json::json!("0000000000000000");
    lines[2] = second.to_string();
    let tampered = lines.join("\n") + "\n";

    let mut cursor = ShardCursor::new();
    let initial_head = cursor.head();
    assert!(cursor.push(&tampered).is_err());
    assert_eq!(cursor.shard_count(), 0, "失败分片不能推进分片计数");
    assert_eq!(cursor.entries(), 0, "首个合法条目不能泄漏进游标状态");
    assert_eq!(cursor.head(), initial_head, "链头必须保持失败前状态");
    cursor
        .push(&texts[0])
        .expect("失败后仍能接收原合法分片");
    assert_eq!(cursor.entries(), 2);
}
