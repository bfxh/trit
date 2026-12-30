//! 第六轮红队回归：原子脚本在步骤返回 `Err` 时必须回滚已执行步骤。

use trit_wspace::{Edit, Layer, Net, Oracle, Patch, Program, Script, Trit};

fn tiny_net() -> Net {
    Net::new(vec![
        Layer::new(1, 1, &[0], &[0]).expect("hidden"),
        Layer::new(1, 1, &[0], &[0]).expect("readout"),
    ])
    .expect("net")
}

#[test]
fn r29_atomic_script_rolls_back_when_step_returns_err() {
    let before = tiny_net();
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero]]).expect("oracle");
    let first = Program::new(
        "first",
        Patch::new(vec![Edit::SetBias {
            layer: 0,
            row: 0,
            to: Trit::Pos,
        }]),
    );
    let second = Program::new(
        "second-out-of-bounds",
        Patch::new(vec![Edit::SetTrit {
            layer: 0,
            row: 0,
            col: 7,
            to: Trit::Pos,
        }]),
    );
    let script = Script::sequence("atomic", vec![Script::step(first), Script::step(second)]);
    let mut net = before.clone();
    let error = script
        .run(&mut net, &oracle)
        .expect_err("第二步越界必须返回错误");
    assert!(
        error.to_string().contains("越界") || error.to_string().contains("out"),
        "{error}"
    );
    assert_eq!(net, before, "原子序列返回 Err 时也必须恢复原网络");
}
