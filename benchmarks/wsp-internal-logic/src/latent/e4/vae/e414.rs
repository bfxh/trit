//! E4.14：三次特征的数据驱动选择与全三次特征秩亏对照。
//!
//! E4.13 证明了 `CondMlp` 能在缺失三次项时补足条件均值缺口，而显式加入 oracle 三次项
//! `c0c1c2` 后线性 `CondMode` 已足够；但 `Features::Triple` 预先指定了正确单项式，
//! 没有检验“特征选择是否可只凭训练折完成”。本实验在 6 个二次单项式与 4 个三次
//! 单项式组成的字典上，仅用每个 12 条件训练折的 OLS 残差（对 cubic 输出第 0 位逐
//! mode 投影）选择一个单项式，作为 `Selected` 特征集；同时保留 Raw（4 维）、
//! Oracle Triple（`c0c1c2`，5 维）与 AllTriple（raw + 全部 4 个三次项，8 维；每个
//! 训练折算上设计矩阵列数 9、秩 7，列亏 2）作为对照。每特征集只比较 `cp-b1-d1`
//! 与 `cn-b1-d1` 两个配置，4 fold × 4 seed = 16 模型/配置，共 128 模型；训练种子与
//! 评估随机流沿用 E4.10/E4.12/E4.13 `dev` 家族，确保同 fold/seed 可配对。
//!
//! 注意：字典仅包含给定次数（2/3）的单项式，次数本身仍是任务先验；选择使用监督
//! 目标但只用训练折，不接触 held 条件。边界见 `docs/research/WSP-LATENT-SPACE-RESULTS.md`。

use super::data::{FOLDS, MODES, SEEDS, condition, train_conditions};
use super::e412::spec::{PAIR_TERMS, TRIPLE_TERMS, feature_tag};
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, dev_seed, evaluate,
    feature_dim, feature_vec, print_config, print_delta, target_for,
};

pub(super) const CANDIDATE_COUNT: usize = PAIR_TERMS.len() + TRIPLE_TERMS.len();

/// 字典索引 0..6 对应 6 个二次项，6..10 对应 4 个三次项。
pub(super) fn candidate_features(index: usize) -> Features {
    if index < PAIR_TERMS.len() {
        Features::Pair(index)
    } else {
        Features::TripleTerm(index - PAIR_TERMS.len())
    }
}

/// 设计矩阵：截距 + 特征（`feature_vec` 已含 raw 与选择性追加的非线性项）。
pub(super) fn design(features: Features, conditions: &[usize]) -> Vec<Vec<f64>> {
    conditions
        .iter()
        .map(|&ci| {
            let mut row = vec![1.0f64];
            row.extend(
                feature_vec(&condition(ci), features)
                    .into_iter()
                    .map(f64::from),
            );
            row
        })
        .collect()
}

pub(super) fn matrix_rank(rows: &[Vec<f64>]) -> usize {
    let mut m = rows.to_vec();
    let nrows = m.len();
    let ncols = m[0].len();
    let mut r = 0usize;
    for c in 0..ncols {
        let pivot = (r..nrows).find(|&i| m[i][c].abs() > 1e-9);
        let Some(p) = pivot else { continue };
        m.swap(r, p);
        let pv = m[r][c];
        for j in c..ncols {
            m[r][j] /= pv;
        }
        for i in 0..nrows {
            if i == r {
                continue;
            }
            let f = m[i][c];
            if f.abs() > 1e-12 {
                for j in c..ncols {
                    m[i][j] -= f * m[r][j];
                }
            }
        }
        r += 1;
        if r == nrows {
            break;
        }
    }
    r
}

/// y 到矩阵列空间的正交投影残差平方和（修正 Gram-Schmidt，容忍列相关）。
pub(super) fn projection_sse(x: &[Vec<f64>], y: &[f64]) -> f64 {
    let n = x.len();
    let d = x[0].len();
    let mut basis: Vec<Vec<f64>> = Vec::new();
    for j in 0..d {
        let mut v: Vec<f64> = (0..n).map(|i| x[i][j]).collect();
        for b in &basis {
            let coef: f64 = (0..n).map(|i| v[i] * b[i]).sum();
            for i in 0..n {
                v[i] -= coef * b[i];
            }
        }
        let norm = (0..n).map(|i| v[i] * v[i]).sum::<f64>().sqrt();
        if norm > 1e-10 {
            for v_i in &mut v {
                *v_i /= norm;
            }
            basis.push(v);
        }
    }
    let mut r = y.to_vec();
    for b in &basis {
        let coef: f64 = (0..n).map(|i| r[i] * b[i]).sum();
        for i in 0..n {
            r[i] -= coef * b[i];
        }
    }
    (0..n).map(|i| r[i] * r[i]).sum()
}

pub(super) fn candidate_sse(features: Features, train: &[usize]) -> f64 {
    let x = design(features, train);
    let mut total = 0.0;
    for mode in 0..MODES {
        let y: Vec<f64> = train
            .iter()
            .map(|&ci| f64::from(target_for(Task::Cubic, ci, mode)[0]))
            .collect();
        total += projection_sse(&x, &y);
    }
    total
}

/// 返回 (选中索引, 选中 SSE, 次优 (索引, SSE), 选中设计秩)。
pub(super) fn selected_candidate(fold: usize) -> (usize, f64, Option<(usize, f64)>, usize) {
    let train = train_conditions(fold);
    let scored: Vec<(usize, f64)> = (0..CANDIDATE_COUNT)
        .map(|i| (i, candidate_sse(candidate_features(i), &train)))
        .collect();
    let best = scored
        .iter()
        .enumerate()
        .min_by(|a, b| a.1.1.total_cmp(&b.1.1))
        .map(|(i, _)| i)
        .expect("non-empty dictionary");
    let (chosen, sse) = scored[best];
    let runner_up = scored
        .iter()
        .enumerate()
        .filter(|&(i, _)| i != best)
        .min_by(|a, b| a.1.1.total_cmp(&b.1.1))
        .map(|(_, &(idx, value))| (idx, value));
    let rank = matrix_rank(&design(candidate_features(chosen), &train));
    (chosen, sse, runner_up, rank)
}

fn two_candidates(features: Features) -> Vec<Config> {
    let cands: Vec<Config> = candidates_for(Task::Cubic, features)
        .into_iter()
        .filter(|cfg| {
            cfg.denoise == 1.0 && matches!(cfg.prior, PriorKind::CondMode | PriorKind::CondMlp)
        })
        .collect();
    assert_eq!(cands.len(), 2);
    cands
}

fn config_index(cands: &[Config], prior: PriorKind) -> usize {
    cands
        .iter()
        .position(|cfg| cfg.prior == prior && cfg.denoise == 1.0)
        .expect("config exists")
}

fn run_set(cands: &[Config], fold_features: Option<&[Features]>) -> Vec<Vec<Metrics>> {
    let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); cands.len()];
    for (ci, cfg) in cands.iter().enumerate() {
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let held = FOLDS[fold].to_vec();
            for seed in 0..SEEDS {
                let ms = dev_seed(fold, seed);
                let mut fold_cfg = cfg.clone();
                if let Some(fs) = fold_features {
                    fold_cfg.features = fs[fold];
                }
                let mut model = Model::new(fold_cfg, ms);
                model.train(&train, ms ^ 0xE4A9_0F01);
                rows[ci].push(evaluate(&model, &train, &held, fold as u64, ms));
            }
        }
    }
    rows
}

fn print_set(label: &str, dims: usize, cands: &[Config], rows: &[Vec<Metrics>]) {
    println!(
        "E4.14 feature_set={label} ({dims} dims): 4 folds x {SEEDS} seeds = {} models/config",
        SEEDS * FOLDS.len()
    );
    for (ci, cfg) in cands.iter().enumerate() {
        print_config(&cfg.name, &rows[ci]);
    }
}

pub(super) fn run() {
    println!(
        "E4.14 training-only cubic feature selection and all-triple rank-deficiency control: dictionary = 6 quadratic + 4 cubic monomials; selection criterion = OLS SSE of cubic output y0 per mode on each 12-condition train fold; feature sets Raw/Triple/Oracle, Selected, AllTriple; configs cp-b1-d1 and cn-b1-d1; 4 folds x {SEEDS} seeds = 16 models/config"
    );
    let mut selected_features = Vec::new();
    for fold in 0..FOLDS.len() {
        let (chosen, sse, runner_up, rank) = selected_candidate(fold);
        let features = candidate_features(chosen);
        let (runner_idx, runner_sse) = runner_up.expect("runner-up exists");
        println!(
            "  selection fold={fold} train={} selected={} sse={sse:.6e} runner_up={} sse={runner_sse:.6e} design_rank={rank} dim={}",
            train_conditions(fold).len(),
            feature_tag(features),
            feature_tag(candidate_features(runner_idx)),
            feature_dim(features),
        );
        selected_features.push(features);
    }
    let all_ranks: Vec<usize> = (0..FOLDS.len())
        .map(|f| matrix_rank(&design(Features::AllTriple, &train_conditions(f))))
        .collect();
    println!(
        "  AllTriple design: columns={} (4 raw + 4 cubic + intercept), ranks per fold={all_ranks:?}; single-term designs have columns=6 and selected ranks per fold above",
        feature_dim(Features::AllTriple) + 1
    );

    let raw_cands = two_candidates(Features::Raw);
    let raw_rows = run_set(&raw_cands, None);
    print_set("Raw", feature_dim(Features::Raw), &raw_cands, &raw_rows);

    let tri_cands = two_candidates(Features::Triple);
    let tri_rows = run_set(&tri_cands, None);
    print_set(
        "OracleTriple",
        feature_dim(Features::Triple),
        &tri_cands,
        &tri_rows,
    );

    let mut sel_cands = two_candidates(Features::Raw);
    for cfg in &mut sel_cands {
        cfg.name = cfg.name.replace("cubic-raw-", "cubic-sel-");
    }
    let sel_rows = run_set(&sel_cands, Some(&selected_features));
    print_set(
        "Selected",
        feature_dim(Features::Triple),
        &sel_cands,
        &sel_rows,
    );

    let all_cands = two_candidates(Features::AllTriple);
    let all_rows = run_set(&all_cands, None);
    print_set(
        "AllTriple",
        feature_dim(Features::AllTriple),
        &all_cands,
        &all_rows,
    );

    println!("E4.14 within-feature deltas (cn_d1 - cp_d1):");
    print_delta(
        "raw_cn_d1-cp_d1",
        &raw_rows[config_index(&raw_cands, PriorKind::CondMlp)],
        &raw_rows[config_index(&raw_cands, PriorKind::CondMode)],
    );
    print_delta(
        "tri_cn_d1-cp_d1",
        &tri_rows[config_index(&tri_cands, PriorKind::CondMlp)],
        &tri_rows[config_index(&tri_cands, PriorKind::CondMode)],
    );
    print_delta(
        "sel_cn_d1-cp_d1",
        &sel_rows[config_index(&sel_cands, PriorKind::CondMlp)],
        &sel_rows[config_index(&sel_cands, PriorKind::CondMode)],
    );
    print_delta(
        "all_cn_d1-cp_d1",
        &all_rows[config_index(&all_cands, PriorKind::CondMlp)],
        &all_rows[config_index(&all_cands, PriorKind::CondMode)],
    );

    println!("E4.14 cross-feature deltas (same folds/seeds):");
    let pair = |a_cands: &[Config],
                a_rows: &[Vec<Metrics>],
                a: PriorKind,
                b_cands: &[Config],
                b_rows: &[Vec<Metrics>],
                b: PriorKind,
                label: &str| {
        print_delta(
            label,
            &a_rows[config_index(a_cands, a)],
            &b_rows[config_index(b_cands, b)],
        );
    };
    pair(
        &tri_cands,
        &tri_rows,
        PriorKind::CondMode,
        &raw_cands,
        &raw_rows,
        PriorKind::CondMode,
        "tri_cp-raw_cp",
    );
    pair(
        &tri_cands,
        &tri_rows,
        PriorKind::CondMlp,
        &raw_cands,
        &raw_rows,
        PriorKind::CondMlp,
        "tri_cn-raw_cn",
    );
    pair(
        &sel_cands,
        &sel_rows,
        PriorKind::CondMode,
        &raw_cands,
        &raw_rows,
        PriorKind::CondMode,
        "sel_cp-raw_cp",
    );
    pair(
        &sel_cands,
        &sel_rows,
        PriorKind::CondMlp,
        &raw_cands,
        &raw_rows,
        PriorKind::CondMlp,
        "sel_cn-raw_cn",
    );
    pair(
        &all_cands,
        &all_rows,
        PriorKind::CondMode,
        &raw_cands,
        &raw_rows,
        PriorKind::CondMode,
        "all_cp-raw_cp",
    );
    pair(
        &all_cands,
        &all_rows,
        PriorKind::CondMlp,
        &raw_cands,
        &raw_rows,
        PriorKind::CondMlp,
        "all_cn-raw_cn",
    );
    pair(
        &sel_cands,
        &sel_rows,
        PriorKind::CondMode,
        &tri_cands,
        &tri_rows,
        PriorKind::CondMode,
        "sel_cp-tri_cp",
    );
    pair(
        &sel_cands,
        &sel_rows,
        PriorKind::CondMlp,
        &tri_cands,
        &tri_rows,
        PriorKind::CondMlp,
        "sel_cn-tri_cn",
    );
    pair(
        &all_cands,
        &all_rows,
        PriorKind::CondMode,
        &tri_cands,
        &tri_rows,
        PriorKind::CondMode,
        "all_cp-tri_cp",
    );
    pair(
        &all_cands,
        &all_rows,
        PriorKind::CondMlp,
        &tri_cands,
        &tri_rows,
        PriorKind::CondMlp,
        "all_cn-tri_cn",
    );
}

#[cfg(test)]
mod tests;
