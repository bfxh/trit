//! `diff_exact` 的行级 gauge 搜索：只差行序 / 行符号的两层用 `SwapRows` / `NegateRow` 对齐。
//!
//! 这是 Lean `TritFormal.WSP.DiffExactRowLayer` 的 Rust 锚点：行级编辑只在自己那层换位 /
//! 翻符号，既不清空幅度也不碰别层，所以"目标幅度空、源非空 ⇒ 必有 `SetBias`"的结论在
//! 行级补丁下仍成立。反例（幅度只改一个值、不是任何行置换）必须继续被拒绝。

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

/// 按行置换 + 取反构造目标网：第 `r` 行取源的第 `perm[r]` 行，`neg[r]` 时整行取反。
fn regauge(from: &Net, perm: &[usize], neg: &[bool]) -> Net {
    let src = from.layer(0).expect("单层");
    let rows = src.rows();
    let cols = src.cols();
    let mut trits = Vec::with_capacity(rows * cols);
    let mut bias = Vec::with_capacity(rows);
    let mut scales = Vec::with_capacity(rows);
    let mut mags = Vec::with_capacity(rows);
    for r in 0..rows {
        let s = perm[r];
        let flip = neg[r];
        for c in 0..cols {
            let t = src.trit(s, c).expect("范围内");
            trits.push(if flip { t.neg() } else { t });
        }
        let b = src.bias_trit(s).expect("范围内");
        bias.push(if flip { b.neg() } else { b });
        scales.push(src.scale(s).expect("范围内"));
        let m = src.bias_f32().get(s).copied().expect("带幅度");
        mags.push(if flip { -m } else { m });
    }
    net(&trits, &bias, &scales, &mags)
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
fn row_gauge_is_reachable_by_row_ops() {
    let from = base();
    let to = regauge(&from, &[2, 1, 0], &[false, true, false]);
    let patch = Patch::diff_exact(&from, &to).expect("行级 gauge 应可达");
    assert!(
        patch
            .edits()
            .iter()
            .all(|e| matches!(e, Edit::SwapRows { .. } | Edit::NegateRow { .. })),
        "行级对齐不该混入逐点编辑：{:?}",
        patch.edits()
    );
    let mut got = from.clone();
    patch.apply(&mut got).expect("补丁自洽");
    assert_eq!(got, to);
}

#[test]
fn scale_only_difference_uses_set_scale() {
    let from = base();
    let layer = Layer::with_scales(
        3,
        3,
        &[1, -1, 0, 0, 1, 1, -1, -1, 0],
        &[1, -1, 0],
        vec![3.0, 2.0, 0.5],
    )
    .expect("形状一致")
    .with_bias_f32(vec![1.5, -2.5, 0.5])
    .expect("幅度有限");
    let to = Net::new(vec![layer]).expect("单层网");
    let patch = Patch::diff_exact(&from, &to).expect("只差 scale 应可达");
    assert!(
        patch
            .edits()
            .iter()
            .all(|e| matches!(e, Edit::SetScale { .. }))
    );
    let mut got = from.clone();
    patch.apply(&mut got).expect("补丁自洽");
    assert_eq!(got, to);
}

#[test]
fn every_permutation_with_signs_round_trips() {
    let from = base();
    let perms = [[0, 1, 2], [1, 0, 2], [2, 1, 0], [1, 2, 0], [2, 0, 1]];
    for perm in perms {
        for mask in 0..8_u8 {
            let neg = [mask & 1 != 0, mask & 2 != 0, mask & 4 != 0];
            let to = regauge(&from, &perm, &neg);
            let patch = Patch::diff_exact(&from, &to)
                .unwrap_or_else(|e| panic!("perm={perm:?} neg={neg:?}: {e}"));
            let mut got = from.clone();
            patch.apply(&mut got).expect("补丁自洽");
            assert_eq!(got, to, "perm={perm:?} neg={neg:?}");
        }
    }
}
