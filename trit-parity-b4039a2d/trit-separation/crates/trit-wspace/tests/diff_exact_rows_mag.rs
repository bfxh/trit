//! 行级 gauge 搜索里"只看幅度"的那一半：三值、偏置、scale 全同、仅幅度不同的行。
//!
//! 幅度位模式参与行匹配（Lean `WSPF32Bits` 的位级口径），所以两行只有幅度不同时不是
//! 同一行：目标把幅度对调就必须发 `SwapRows`；反之单个幅度被改写、又不是任何行置换，
//! 仍然只能拒绝。

use trit_wspace::{Edit, Layer, Net, Patch, Trit};

fn net(trits: &[Trit], bias: &[Trit], scales: &[f32], mags: &[f32]) -> Net {
    let layer = Layer::with_scales(
        bias.len(),
        trits.len() / bias.len(),
        &to_i8(trits),
        &to_i8(bias),
        scales.to_vec(),
    )
    .expect("形状一致")
    .with_bias_f32(mags.to_vec())
    .expect("幅度有限");
    Net::new(vec![layer]).expect("单层网")
}

fn to_i8(trits: &[Trit]) -> Vec<i8> {
    trits.iter().map(|t| t.to_i8()).collect()
}

fn base() -> Net {
    net(
        &[
            Trit::Pos,
            Trit::Neg,
            Trit::Zero,
            Trit::Zero,
            Trit::Pos,
            Trit::Pos,
            Trit::Neg,
            Trit::Neg,
            Trit::Zero,
        ],
        &[Trit::Pos, Trit::Neg, Trit::Zero],
        &[1.0, 2.0, 0.5],
        &[1.5, -2.5, 0.5],
    )
}

#[test]
fn magnitude_change_is_still_rejected() {
    let from = base();
    // 只把第 0 行幅度从 1.5 改成 7.5：不是任何行置换 / 取反能造出的目标。
    let layer = Layer::with_scales(
        3,
        3,
        &[1, -1, 0, 0, 1, 1, -1, -1, 0],
        &[1, -1, 0],
        vec![1.0, 2.0, 0.5],
    )
    .expect("形状一致")
    .with_bias_f32(vec![7.5, -2.5, 0.5])
    .expect("幅度有限");
    let to = Net::new(vec![layer]).expect("单层网");
    assert!(Patch::diff_exact(&from, &to).is_err());
}

#[test]
fn rows_differing_only_in_magnitude_still_swap() {
    // 两行三值、偏置、scale 全同，只有幅度不同：整行可见的差别只有幅度位模式。
    // 目标就是把这两行的幅度对调，只有 `SwapRows` 能造出来；行匹配若漏看幅度，
    // 贪心会认为两行都已就位，残余幅度对不上而被拒绝。
    let from = net(
        &[Trit::Pos, Trit::Pos, Trit::Pos, Trit::Pos],
        &[Trit::Pos, Trit::Pos],
        &[1.0, 1.0],
        &[9.0, 5.0],
    );
    let to = net(
        &[Trit::Pos, Trit::Pos, Trit::Pos, Trit::Pos],
        &[Trit::Pos, Trit::Pos],
        &[1.0, 1.0],
        &[5.0, 9.0],
    );
    let patch = Patch::diff_exact(&from, &to).expect("纯幅度换位应可达");
    assert_eq!(
        patch.edits(),
        &[Edit::SwapRows {
            layer: 0,
            a: 0,
            b: 1
        }]
    );
    let mut got = from.clone();
    patch.apply(&mut got).expect("补丁自洽");
    assert_eq!(got, to);
}
