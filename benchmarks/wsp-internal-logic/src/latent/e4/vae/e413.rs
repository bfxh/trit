//! E4.13：特征不可线性化时的非线性条件残差先验检验。
//!
//! E4.12 的 `Affine+Raw` 与 `Quadratic+Cycle` 在各自特征下都线性可分，`CondMlp`
//! 无增益可能只是因为线性先验已经足够。本实验换一个在 raw 特征下非线性的三次双射
//! `Task::Cubic`：每 mode 按 `flip` 翻转 4 位条件 c 后输出
//! `(flip*c0c1c2, flip*c1, flip*c2, flip*c3)`，对每个 mode 都是从 16 个条件到
//! 16 个输出的双射，但三次项 `c0c1c2` 不在 raw 仿射张成内。比较同一 5 配置在
//! `Features::Raw`（4 维）与 `Features::Triple`（raw + 一个三次项 `c0c1c2`，5 维）上的表现：
//! Raw 下线性 `CondMode` 无法表示条件残差均值，Triple 下三次项进入特征张成且在
//! 每个 12 条件训练折上设计矩阵列满秩，作为特征线性化对照。其余如 4 维残差、
//! `bits_aux=1.5`、800 轮、4 fold × 4 seed、模型种子与评估随机流均沿用 E4.10/E4.12
//! `dev` 家族，使 Raw/Triple 之间可按同一 fold × seed 配对。

use super::data::{FOLDS, SEEDS, train_conditions};
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, dev_seed, evaluate,
    print_config, print_delta,
};

pub(super) fn print_feature_deltas(cands: &[Config], rows: &[Vec<Metrics>]) {
    let index = |prior: PriorKind, denoise: f32| {
        cands
            .iter()
            .position(|cfg| cfg.prior == prior && cfg.denoise == denoise)
            .expect("config exists")
    };
    let p0_d1 = index(PriorKind::Zero, 1.0);
    let cp_d0 = index(PriorKind::CondMode, 0.0);
    let cp_d1 = index(PriorKind::CondMode, 1.0);
    let cn_d0 = index(PriorKind::CondMlp, 0.0);
    let cn_d1 = index(PriorKind::CondMlp, 1.0);
    print_delta("cn_d1-cp_d1", &rows[cn_d1], &rows[cp_d1]);
    print_delta("cn_d0-cp_d0", &rows[cn_d0], &rows[cp_d0]);
    print_delta("cn_d1-cn_d0", &rows[cn_d1], &rows[cn_d0]);
    print_delta("cp_d1-cp_d0", &rows[cp_d1], &rows[cp_d0]);
    print_delta("cn_d1-p0_d1", &rows[cn_d1], &rows[p0_d1]);
    print_delta("cp_d1-p0_d1", &rows[cp_d1], &rows[p0_d1]);
}

pub(super) fn run() {
    println!(
        "E4.13 cubic conditional residual prior on raw vs triple features: 5 configs (p0-b1-d1, cp-b1-d0/1, cn-b1-d0/1) per feature set, 4 folds x {SEEDS} seeds = 16 models/config; 95% model t-CI; dev seeds reuse E4.10/E4.12"
    );
    let features_list = [Features::Raw, Features::Triple];
    let mut all: Vec<(Features, Vec<Config>, Vec<Vec<Metrics>>)> = Vec::new();
    for features in features_list {
        let cands = candidates_for(Task::Cubic, features);
        let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); cands.len()];
        for (ci, cfg) in cands.iter().enumerate() {
            for fold in 0..FOLDS.len() {
                let train = train_conditions(fold);
                let held = FOLDS[fold].to_vec();
                for seed in 0..SEEDS {
                    let ms = dev_seed(fold, seed);
                    let mut model = Model::new(cfg.clone(), ms);
                    model.train(&train, ms ^ 0xE4A9_0F01);
                    let m = evaluate(&model, &train, &held, fold as u64, ms);
                    rows[ci].push(m);
                }
            }
        }
        println!(
            "task=Cubic features={features:?}: 4 folds x {SEEDS} seeds = {} models/config",
            SEEDS * FOLDS.len()
        );
        for (ci, cfg) in cands.iter().enumerate() {
            print_config(&cfg.name, &rows[ci]);
        }
        print_feature_deltas(&cands, &rows);
        all.push((features, cands, rows));
    }

    let raw = &all[0];
    let triple = &all[1];
    let idx =
        |entry: &(Features, Vec<Config>, Vec<Vec<Metrics>>), prior: PriorKind, denoise: f32| {
            entry
                .1
                .iter()
                .position(|cfg| cfg.prior == prior && cfg.denoise == denoise)
                .expect("config exists")
        };
    println!("cross-feature deltas (triple - raw, same folds/seeds):");
    print_delta(
        "tri_cp_d1-raw_cp_d1",
        &triple.2[idx(triple, PriorKind::CondMode, 1.0)],
        &raw.2[idx(raw, PriorKind::CondMode, 1.0)],
    );
    print_delta(
        "tri_cn_d1-raw_cn_d1",
        &triple.2[idx(triple, PriorKind::CondMlp, 1.0)],
        &raw.2[idx(raw, PriorKind::CondMlp, 1.0)],
    );
    print_delta(
        "tri_cp_d0-raw_cp_d0",
        &triple.2[idx(triple, PriorKind::CondMode, 0.0)],
        &raw.2[idx(raw, PriorKind::CondMode, 0.0)],
    );
}

#[cfg(test)]
mod tests;
