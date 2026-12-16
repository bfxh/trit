//! `diff_exact` 的充分方向：说"可达"就必须施加后逐位等于目标。
//!
//! 反例来自随机对拍：源层 `bias_f32 = [1.5]`、三值偏置 `Zero → Pos`、目标幅度仍是 `[1.5]`。
//! `diff` 为改偏置发一条 `SetBias`，而 `set_bias` 会清空整层幅度——目标保留幅度就不可达。
//! 旧实现在"位模式相同"分支直接放行，于是返回了一个"施加后幅度变空"的补丁。

use trit_wspace::{Layer, Net, Patch, Trit};

fn net(bias: Trit, mag: Vec<f32>) -> Net {
    let layer = Layer::new(1, 3, &[1, 0, 0], &[bias as i8]).expect("1x3");
    let layer = if mag.is_empty() {
        layer
    } else {
        layer.with_bias_f32(mag).expect("finite")
    };
    Net::new(vec![layer]).expect("single layer")
}

fn bits(net: &Net) -> Vec<u32> {
    net.layer(0)
        .expect("layer 0")
        .bias_f32()
        .iter()
        .map(|v| v.to_bits())
        .collect()
}

#[test]
fn rejects_preserved_mag_when_bias_edit_clears() {
    let from = net(Trit::Zero, vec![1.5]);
    let to = net(Trit::Pos, vec![1.5]);
    let err = Patch::diff_exact(&from, &to).expect_err("偏置要改、幅度又要保住，不可达");
    assert!(
        err.to_string().contains("SetBias"),
        "错误信息应指向那条清空幅度的编辑：{err}"
    );
}

#[test]
fn keeps_mag_when_no_bias_edit() {
    let mut from = net(Trit::Zero, vec![1.5]);
    let to = Layer::new(1, 3, &[-1, 0, 0], &[0]).expect("1x3");
    let to = Net::new(vec![to.with_bias_f32(vec![1.5]).expect("finite")]).expect("single layer");
    let patch = Patch::diff_exact(&from, &to).expect("只有权重变，幅度可保");
    patch.apply(&mut from).expect("apply");
    assert_eq!(bits(&from), vec![1.5f32.to_bits()]);
    assert_eq!(from.layer(0).expect("layer 0").trit(0, 0), Some(Trit::Neg));
}

#[test]
fn clears_mag_when_target_empty() {
    let mut from = net(Trit::Zero, vec![1.5]);
    let to = net(Trit::Pos, Vec::new());
    let patch = Patch::diff_exact(&from, &to).expect("目标为空可达");
    patch.apply(&mut from).expect("apply");
    assert!(bits(&from).is_empty());
    assert_eq!(
        from.layer(0).expect("layer 0").bias_trit(0),
        Some(Trit::Pos)
    );
}
