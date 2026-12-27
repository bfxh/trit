//! 第十轮红队回归 R40–R43：残差跳连标志在置换、前激活、合并与分片中的语义盲区。

use trit_wspace::artifact_shard::{join, split};
use trit_wspace::{Error, Layer, Net, Trit, align, merge_aligned, merge_vote};

fn layer(rows: usize, cols: usize, trits: &[i8], bias: &[i8]) -> Layer {
    Layer::new(rows, cols, trits, bias).expect("测试层合法")
}

#[test]
fn r40_permute_rows_rejects_residual_target_and_next_layer() {
    let target = Net::new(vec![
        layer(2, 2, &[1, -1, 0, 1], &[0, 1]).residual(),
        layer(1, 2, &[1, 1], &[0]),
    ])
    .expect("目标层带跳连");
    let error = target
        .permute_rows(0, &[1, 0])
        .expect_err("目标层带跳连时必须拒绝置换");
    assert!(
        error.to_string().contains("残差跳连层不支持行置换"),
        "{error}"
    );

    let next = Net::new(vec![
        layer(2, 2, &[1, -1, 0, 1], &[0, 1]),
        layer(2, 2, &[1, 0, 0, 1], &[0, 0]).residual(),
    ])
    .expect("下一层带跳连");
    let error = next
        .permute_rows(0, &[1, 0])
        .expect_err("下一层带跳连时必须拒绝置换");
    assert!(
        error.to_string().contains("残差跳连层不支持行置换"),
        "{error}"
    );

    let plain = Net::new(vec![
        layer(2, 2, &[1, -1, 0, 1], &[0, 1]),
        layer(1, 2, &[1, 1], &[0]),
    ])
    .expect("普通网");
    assert!(
        plain.permute_rows(0, &[1, 0]).is_ok(),
        "无跳连的隐藏层仍可置换"
    );
}

#[test]
fn r41_pre_activations_applies_residual_skip_to_downstream_layers() {
    let net = Net::new(vec![
        layer(1, 1, &[0], &[0]).residual(),
        layer(1, 1, &[1], &[0]),
    ])
    .expect("1×1 两层网");
    let input = [Trit::Pos];
    assert_eq!(net.forward(&input).expect("前向"), vec![Trit::Pos]);
    assert_eq!(
        net.pre_activations(&input).expect("前激活"),
        vec![vec![0], vec![1]],
        "第二层看到的是跳连后的激活 +1，不是零激活"
    );

    let invalid = Net::new(vec![
        layer(2, 3, &[0; 6], &[0, 0]).residual(),
        layer(1, 2, &[1, 1], &[0]),
    ])
    .expect("形状错只在跳连执行时报错");
    let error = invalid
        .pre_activations(&[Trit::Pos, Trit::Neg, Trit::Zero])
        .expect_err("残差行列不等应报 Shape");
    assert!(
        matches!(
            error,
            Error::Shape {
                what: "residual",
                expected: 2,
                got: 3
            }
        ),
        "{error}"
    );
}

#[test]
fn r42_merge_vote_preserves_or_rejects_residual_flags() {
    let plain = Net::new(vec![
        layer(2, 2, &[1, 0, -1, 1], &[0, 1]),
        layer(1, 2, &[1, -1], &[0]),
    ])
    .expect("普通网");
    let residual = Net::new(vec![
        layer(2, 2, &[1, 0, -1, 1], &[0, 1]).residual(),
        layer(1, 2, &[1, -1], &[0]),
    ])
    .expect("残差网");
    assert!(
        merge_vote(&plain, &residual).is_err(),
        "residual 不一致必须拒绝投票"
    );
    assert!(
        merge_aligned(&plain, &residual).is_err(),
        "残差网不能走置换对齐"
    );

    let both = Net::new(vec![
        layer(2, 2, &[1, 0, 0, 1], &[0, 0]).residual(),
        layer(2, 2, &[1, -1, 0, 1], &[1, 0]).residual(),
    ])
    .expect("双层残差网");
    let merged = merge_vote(&both, &both).expect("residual 一致时应保留跳连");
    assert!(
        merged.layers().iter().all(Layer::is_residual),
        "投票结果不能丢 resid 标志"
    );
    assert_eq!(
        align(&both, &both)
            .expect_err("对齐必须拒绝跳连置换")
            .to_string(),
        "线格式错误：残差跳连层不支持行置换（层 0）"
    );
}

#[test]
fn r43_artifact_shard_rejects_residual_instead_of_dropping_flag() {
    let residual =
        Net::new(vec![layer(2, 2, &[1, 0, 0, 1], &[0, 0]).residual()]).expect("单层残差网");
    let error = split(&residual, 1).expect_err("WSP1 分片无法表达 resid，必须拒绝而不是静默丢失");
    assert!(error.to_string().contains("residual"), "{error}");

    let plain = Net::new(vec![layer(2, 2, &[1, 0, 0, 1], &[0, 0])]).expect("普通单层网");
    let (manifest, texts) = split(&plain, 1).expect("普通单层网仍可分片");
    let joined = join(&manifest, &texts).expect("普通分片仍可合并");
    assert_eq!(joined, plain);
}
