//! `diff_exact` 的幅度门两侧对齐：`Ok` ⇔ 每一层都可行。
//!
//! 可行判据与 `TritFormal.WSP.DiffExact.feasible` 同形：目标幅度为空，或位模式与源相同
//! 且补丁里没有同层 `SetBias`（它会清空整层）。这一条同时挡住两类错误：
//!
//! * `Ok` 却有一层不可行——#1411 修的就是这种（说可达、施加后到不了）；
//! * `Err` 却所有层都可行——过度拒绝，把能到的目标判成不可达。

use trit_wspace::{Edit, Layer, Net, Patch, Trit};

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
    if value.is_multiple_of(2) { 1.0 } else { 2.0 }
}

/// 每行的幅度：空层、`±0.0`、`±1.5` 与整层留空轮流出现。
fn mags(state: &mut u64, rows: usize) -> Vec<f32> {
    match lcg(state) % 4 {
        0 => Vec::new(),
        1 => vec![0.0; rows],
        2 => vec![-0.0; rows],
        _ => (0..rows)
            .map(|_| {
                if lcg(state).is_multiple_of(2) {
                    1.5
                } else {
                    -1.5
                }
            })
            .collect(),
    }
}

fn net(state: &mut u64, rows: usize, cols: usize) -> Net {
    let trits: Vec<i8> = (0..rows * cols).map(|_| trit(lcg(state)) as i8).collect();
    let bias: Vec<i8> = (0..rows).map(|_| trit(lcg(state)) as i8).collect();
    let scales: Vec<f32> = (0..rows).map(|_| scale(lcg(state))).collect();
    let layer = Layer::with_scales(rows, cols, &trits, &bias, scales)
        .expect("同形状的合法层")
        .with_bias_f32(mags(state, rows))
        .expect("有限幅度");
    Net::new(vec![layer]).expect("单层网")
}

fn bits(values: &[f32]) -> Vec<u32> {
    values.iter().map(|v| v.to_bits()).collect()
}

fn has_setbias(patch: &Patch, layer: usize) -> bool {
    patch
        .edits()
        .iter()
        .any(|e| matches!(e, Edit::SetBias { layer: l, .. } if *l == layer))
}

/// 与 `WSPDiffExact.feasible` 同形的判据（`diff` 的补丁当作候选）。
fn feasible(from: &Net, to: &Net, patch: &Patch, layer: usize) -> bool {
    let source = bits(from.layer(layer).expect("层存在").bias_f32());
    let target = bits(to.layer(layer).expect("层存在").bias_f32());
    target.is_empty() || (target == source && !has_setbias(patch, layer))
}

#[test]
fn ok_iff_every_layer_feasible() {
    let mut state = 0xfeed_2024_u64;
    let mut accepted = 0;
    let mut rejected = 0;
    for _ in 0..300 {
        let rows = 1 + (lcg(&mut state) % 3) as usize;
        let cols = 1 + (lcg(&mut state) % 3) as usize;
        let from = net(&mut state, rows, cols);
        let to = net(&mut state, rows, cols);
        let patch = Patch::diff(&from, &to).expect("同架构");

        let all_feasible = (0..from.layers().len()).all(|l| feasible(&from, &to, &patch, l));
        match Patch::diff_exact(&from, &to) {
            Ok(_) => {
                assert!(all_feasible, "Ok 但存在不可行层");
                accepted += 1;
            }
            Err(error) => {
                let message = format!("{error}");
                assert!(
                    message.contains("bias_f32") || message.contains("SetBias"),
                    "非幅度门的错误：{message}"
                );
                assert!(!all_feasible, "Err 但所有层都可行：{message}");
                rejected += 1;
            }
        }
    }
    assert!(accepted >= 40, "接受样本太少：{accepted}");
    assert!(rejected >= 40, "拒绝样本太少：{rejected}");
}
