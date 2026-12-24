//! E4.15：四个三次单项式的 fold 别名审计与嵌套选择。
//!
//! E4.14 只在 `Task::Cubic`（`y0=flip*c0c1c2`）上检验了 10 候选单项式字典的训练折选择，
//! 四个训练折都选中 `tri012` 且与 oracle Triple 逐位一致；其边界留下“单一固定 Cubic
//! 目标、未做嵌套选择、未测 fresh 种子”三个问题。本实验把目标推广到四个三次单项式
//! `Cubic/Cubic013/Cubic023/Cubic123`（每个 mode 上都是 16 点双射），在 `Raw + 6 个二次
//! 单项式 + 4 个三次单项式` 共 11 个候选中做两类选择审计：
//!
//! 1. **outer 单次选择**：与 E4.14 相同，在 12 条件训练折上按 `y0` 的 per-mode OLS 投影
//!    SSE 选择候选；并列（|ΔSSE|≤1e-18）按字典顺序 `raw` 优先。对照每个候选的设计秩与
//!    raw 基线 SSE，直接暴露 fold 划分造成的训练集别名。
//! 2. **nested LOCO 选择**：每个 outer fold 的 12 个训练条件依次留一作为 inner held，
//!    在 11 条件 inner train 上重新评分全部 11 个候选并选 inner winner；对 12 个 inner
//!    fold 的 SSE 求和（同样 raw 优先容差）得到 nested winner 与 inner 投票数。
//!
//! 模型部分使用全新 `fresh` 种子家族（`0xE4AA_0000 ^ (fold<<16) ^ (seed*7919+101)`，
//! train shuffle `ms ^ 0xE4AA_0F01`），对每个三次目标比较 `Raw` 与匹配的 `Oracle`
//! 特征（`Features::TripleTerm(k)`），配置 `cp-b1-d1` 与 `cn-b1-d1`；4 fold × 4 seed =
//! 16 模型/配置，四目标共 256 模型。outer 选出的 `Selected` 在 k=0..2 与 Oracle 相同、
//! 在 k=3 与 Raw 相同，故复用对应特征模型读数（tests 中断言特征逐点一致）。

use super::data::{CONDITIONS, FOLDS, MODES, SEEDS, train_conditions};
use super::e412::spec::{feature_tag, task_tag};
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, evaluate, feature_dim,
    print_config, print_delta, target_for,
};
use super::e414::{CANDIDATE_COUNT, candidate_features, design, matrix_rank, projection_sse};

const SSE_TIE_EPS: f64 = 1e-18;
pub(super) const DICT_LEN: usize = 1 + CANDIDATE_COUNT;
pub(super) const TASKS: [Task; 4] = [Task::Cubic, Task::Cubic013, Task::Cubic023, Task::Cubic123];

#[derive(Clone, Copy, Debug)]
pub(super) struct Selection {
    pub(super) chosen: usize,
    pub(super) sse: f64,
    pub(super) runner_up: usize,
    pub(super) runner_sse: f64,
    pub(super) rank: usize,
}

pub(super) struct NestedResult {
    pub(super) chosen: usize,
    pub(super) sum_sse: f64,
    pub(super) votes: [usize; DICT_LEN],
    pub(super) inner_folds: usize,
}

/// 候选顺序：0 = Raw 基线（无交互项），1..=6 = 6 个二次单项式，7..=10 = 4 个三次单项式。
pub(super) fn dict_features(index: usize) -> Features {
    if index == 0 {
        Features::Raw
    } else {
        candidate_features(index - 1)
    }
}

pub(super) fn dict_tag(index: usize) -> &'static str {
    feature_tag(dict_features(index))
}

pub(super) fn task_term(task: Task) -> usize {
    match task {
        Task::Cubic => 0,
        Task::Cubic013 => 1,
        Task::Cubic023 => 2,
        Task::Cubic123 => 3,
        Task::Affine | Task::Quadratic => panic!("not a cubic task"),
    }
}

pub(super) fn task_oracle_features(task: Task) -> Features {
    Features::TripleTerm(task_term(task))
}

pub(super) fn candidate_sse(task: Task, features: Features, train: &[usize]) -> f64 {
    let x = design(features, train);
    let mut total = 0.0;
    for mode in 0..MODES {
        let y: Vec<f64> = train
            .iter()
            .map(|&ci| f64::from(target_for(task, ci, mode)[0]))
            .collect();
        total += projection_sse(&x, &y);
    }
    total
}

pub(super) fn candidate_scores(task: Task, train: &[usize]) -> Vec<f64> {
    (0..DICT_LEN)
        .map(|i| candidate_sse(task, dict_features(i), train))
        .collect()
}

pub(super) fn pick_earliest_min(scores: &[f64]) -> usize {
    let min_sse = scores.iter().copied().fold(f64::INFINITY, f64::min);
    scores
        .iter()
        .position(|&s| s <= min_sse + SSE_TIE_EPS)
        .expect("non-empty candidate scores")
}

pub(super) fn select_candidates(task: Task, train: &[usize]) -> Selection {
    let scores = candidate_scores(task, train);
    let chosen = pick_earliest_min(&scores);
    let (runner_up, runner_sse) = scores
        .iter()
        .enumerate()
        .filter(|&(i, _)| i != chosen)
        .min_by(|a, b| a.1.total_cmp(b.1))
        .map(|(i, &s)| (i, s))
        .expect("runner-up exists");
    let rank = matrix_rank(&design(dict_features(chosen), train));
    Selection {
        chosen,
        sse: scores[chosen],
        runner_up,
        runner_sse,
        rank,
    }
}

pub(super) fn nested_selection(task: Task, outer_fold: usize) -> NestedResult {
    let outer = train_conditions(outer_fold);
    let mut totals = [0.0f64; DICT_LEN];
    let mut votes = [0usize; DICT_LEN];
    for &held_c in &outer {
        let inner_train: Vec<usize> = outer.iter().copied().filter(|&c| c != held_c).collect();
        let scores = candidate_scores(task, &inner_train);
        for (total, &score) in totals.iter_mut().zip(&scores) {
            *total += score;
        }
        votes[pick_earliest_min(&scores)] += 1;
    }
    let chosen = pick_earliest_min(&totals);
    NestedResult {
        chosen,
        sum_sse: totals[chosen],
        votes,
        inner_folds: outer.len(),
    }
}

fn fresh_seed(fold: usize, seed: usize) -> u64 {
    0xE4AA_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 7919 + 101)
}

fn two_candidates(task: Task, features: Features) -> Vec<Config> {
    let cands: Vec<Config> = candidates_for(task, features)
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

fn run_set(task: Task, features: Features) -> (Vec<Config>, Vec<Vec<Metrics>>) {
    let cands = two_candidates(task, features);
    let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); cands.len()];
    for (ci, cfg) in cands.iter().enumerate() {
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let held = FOLDS[fold].to_vec();
            for seed in 0..SEEDS {
                let ms = fresh_seed(fold, seed);
                let mut model = Model::new(cfg.clone(), ms);
                model.train(&train, ms ^ 0xE4AA_0F01);
                rows[ci].push(evaluate(&model, &train, &held, fold as u64, ms));
            }
        }
    }
    (cands, rows)
}

fn print_set(task: Task, label: &str, features: Features, cands: &[Config], rows: &[Vec<Metrics>]) {
    println!(
        "E4.15 task={} feature_set={label} ({} dims) fresh-family: 4 folds x {SEEDS} seeds = {} models/config",
        task_tag(task),
        feature_dim(features),
        SEEDS * FOLDS.len()
    );
    for (ci, cfg) in cands.iter().enumerate() {
        print_config(&cfg.name, &rows[ci]);
    }
}

fn print_selection_audit(task: Task) {
    let tag = task_tag(task);
    let oracle = task_oracle_features(task);
    let all_conditions: Vec<usize> = (0..CONDITIONS).collect();
    let full_oracle_rank = matrix_rank(&design(oracle, &all_conditions));
    let mut outer_choices = Vec::new();
    let mut nested_choices = Vec::new();
    for fold in 0..FOLDS.len() {
        let train = train_conditions(fold);
        let selection = select_candidates(task, &train);
        let nested = nested_selection(task, fold);
        let raw_sse = candidate_sse(task, Features::Raw, &train);
        let raw_rank = matrix_rank(&design(Features::Raw, &train));
        let oracle_fold_rank = matrix_rank(&design(oracle, &train));
        let non_zero_votes: Vec<String> = (0..DICT_LEN)
            .filter(|&i| nested.votes[i] > 0)
            .map(|i| format!("{}x{}", dict_tag(i), nested.votes[i]))
            .collect();
        println!(
            "  task={tag} fold={fold} outer={} outer_sse={:.6e} runner_up={} runner_sse={:.6e} chosen_rank={} raw_sse={:.6e} raw_rank={} oracle_rank={} oracle_full16_rank={} nested={} nested_sum_sse={:.6e} inner_votes=[{}]",
            dict_tag(selection.chosen),
            selection.sse,
            dict_tag(selection.runner_up),
            selection.runner_sse,
            selection.rank,
            raw_sse,
            raw_rank,
            oracle_fold_rank,
            full_oracle_rank,
            dict_tag(nested.chosen),
            nested.sum_sse,
            non_zero_votes.join(","),
        );
        outer_choices.push(selection.chosen);
        nested_choices.push(nested.chosen);
    }
    let oracle_idx = 7 + task_term(task);
    let all_outer_oracle = outer_choices.iter().all(|&i| i == oracle_idx);
    let all_outer_raw = outer_choices.iter().all(|&i| i == 0);
    let all_nested_match_outer = nested_choices == outer_choices;
    println!(
        "  task={tag} selection_summary outer_match_raw={all_outer_raw} outer_match_oracle={all_outer_oracle} nested_match_outer={all_nested_match_outer}"
    );
}

pub(super) fn run() {
    println!(
        "E4.15 cubic-monomial fold-alias and nested selection audit: targets = four cubic terms (cubic/cubic013/cubic023/cubic123); dictionary = Raw + 6 quadratic + 4 cubic monomials (11 candidates); selection = per-mode OLS SSE on y0, tie tolerance 1e-18 (Raw earliest); nested = 12 leave-one-condition inner folds on each 12-condition outer train; fresh model seeds (0xE4AA_*), configs cp-b1-d1/cn-b1-d1, 4 folds x {SEEDS} seeds = 16 models/config, 4 targets x 2 feature sets x 2 configs = 256 models"
    );
    for task in TASKS {
        print_selection_audit(task);
    }
    for task in TASKS {
        let tag = task_tag(task);
        let oracle = task_oracle_features(task);
        let (raw_cands, raw_rows) = run_set(task, Features::Raw);
        print_set(task, "Raw", Features::Raw, &raw_cands, &raw_rows);
        let (or_cands, or_rows) = run_set(task, oracle);
        print_set(task, "Oracle", oracle, &or_cands, &or_rows);

        let raw_cn = config_index(&raw_cands, PriorKind::CondMlp);
        let raw_cp = config_index(&raw_cands, PriorKind::CondMode);
        let or_cn = config_index(&or_cands, PriorKind::CondMlp);
        let or_cp = config_index(&or_cands, PriorKind::CondMode);
        print_delta(
            &format!("{tag}_raw_cn_d1-cp_d1"),
            &raw_rows[raw_cn],
            &raw_rows[raw_cp],
        );
        print_delta(
            &format!("{tag}_oracle_cn_d1-cp_d1"),
            &or_rows[or_cn],
            &or_rows[or_cp],
        );
        print_delta(
            &format!("{tag}_oracle_cp-raw_cp"),
            &or_rows[or_cp],
            &raw_rows[raw_cp],
        );
        print_delta(
            &format!("{tag}_oracle_cn-raw_cn"),
            &or_rows[or_cn],
            &raw_rows[raw_cn],
        );
    }
}

#[cfg(test)]
mod tests;
