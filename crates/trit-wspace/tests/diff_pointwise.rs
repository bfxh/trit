//! `Patch::diff` 只产**逐点编辑**（`SetTrit` / `SetBias` / `SetScale`）。
//!
//! Lean `TritFormal.WSP.DiffExact.Pointwise` / `PointwisePatch` 把这条当作可达性定理的前提：
//! 只有逐点补丁才保证幅度"保留或清空"；换位 / 取反 / 整块写会置换或取反幅度，不在 `diff` 里。
//! 这个测试是那条前提的 Rust 锚点。`diff_exact` 现在会先做一次行级 gauge 对齐（`SwapRows` /
//! `NegateRow`），那是 `DiffExactRowLayer` 覆盖的另一支，不再受 `Pointwise` 约束；这里对它的
//! 要求只剩"施加后确实等于目标"。

use trit_wspace::{Edit, Layer, Net, Patch, Trit};

/// 逐点编辑：只改一个 trit / 一个偏置 / 一行 scale。
fn pointwise(edit: &Edit) -> bool {
    matches!(
        edit,
        Edit::SetTrit { .. } | Edit::SetBias { .. } | Edit::SetScale { .. }
    )
}

/// 确定性 LCG（测试不引随机库）。
fn lcg(state: &mut u64) -> u64 {
    *state = state
        .wrapping_mul(6364136223846793005)
        .wrapping_add(1442695040888963407);
    *state >> 33
}

fn trit(value: u64) -> Trit {
    match value % 3 {
        0 => Trit::Neg,
        1 => Trit::Zero,
        _ => Trit::Pos,
    }
}

fn scale(value: u64) -> f32 {
    match value % 3 {
        0 => 0.5,
        1 => 1.0,
        _ => 2.0,
    }
}

fn net(state: &mut u64, rows: usize, cols: usize) -> Net {
    let trits: Vec<i8> = (0..rows * cols).map(|_| trit(lcg(state)) as i8).collect();
    let bias: Vec<i8> = (0..rows).map(|_| trit(lcg(state)) as i8).collect();
    let scales: Vec<f32> = (0..rows).map(|_| scale(lcg(state))).collect();
    let layer = Layer::with_scales(rows, cols, &trits, &bias, scales).expect("同形状的合法层");
    Net::new(vec![layer]).expect("单层网")
}

#[test]
fn diff_emits_only_pointwise_edits() {
    let mut state = 0x5eed_1234_u64;
    let mut checked = 0;
    for _ in 0..200 {
        let rows = 1 + (lcg(&mut state) % 3) as usize;
        let cols = 1 + (lcg(&mut state) % 3) as usize;
        let from = net(&mut state, rows, cols);
        let to = net(&mut state, rows, cols);

        let patch = Patch::diff(&from, &to).expect("同架构");
        assert!(
            patch.edits().iter().all(pointwise),
            "diff 产出了非逐点编辑：{:?}",
            patch.edits()
        );
        checked += 1;

        if let Ok(exact) = Patch::diff_exact(&from, &to) {
            let mut got = from.clone();
            exact.apply(&mut got).expect("diff_exact 的补丁必须自洽");
            assert_eq!(got, to, "diff_exact 宣称可达就必须真的到达");
            checked += 1;
        }
    }
    assert!(checked >= 200, "样本太少：{checked}");
}
