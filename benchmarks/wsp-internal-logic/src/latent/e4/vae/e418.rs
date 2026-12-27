//! E4.18：多非线性项目标上的特征选择。
//!
//! E4.13–E4.17 只研究单个非线性输出位（一个三次单项式）；本实验把目标扩成两个共享
//! 二次因子的三次输出位，并各配两个线性输出位保持每 mode 16 点双射：
//! `cubic2a`: `y0=flip*c0c1c2`, `y1=flip*c0c1c3`, `y2=flip*c0`, `y3=flip*c1`；
//! `cubic2b`: `y0=flip*c0c1c2`, `y1=flip*c0c2c3`, `y2=flip*c0`, `y3=flip*c2`。
//! 候选字典沿用 6 个二次单项式 + 4 个三次单项式共 10 个单特征，逐个输出位在训练折上
//! 按 per-mode OLS 投影 SSE 独立选择（并列 |ΔSSE|≤1e-18 按字典早序），再合并为两特征集。
//!
//! 审计两部分：4 个固定互补对 fold 上报告每个输出位的选中项、SSE、runner-up、设计秩与
//! 合成对秩；32 个固定 LCG 随机平衡划分上统计两个输出位同时命中率与别名 fold。模型验证
//! 比较 Raw、OracleOne（仅第一个三次项）、OraclePair（两个真三次项）、SelectedPair（训练折
//! 选择的两项）与 AllTriple（raw+全部四个三次项，训练折算子亏 2），配置 `cp-b1-d1`/
//! `cn-b1-d1`，fresh 种子家族 `0xE4B2_*`，4 fold × 4 seed = 16 模型/配置，每目标 5 特征集
//! × 2 配置 × 16 = 160 模型，两目标共 320 模型。边界见 `docs/research/WSP-LATENT-SPACE-RESULTS.md`。

use super::data::{FOLDS, MODES, SEEDS, train_conditions};
use super::e412::spec::{PAIR_TERMS, TRIPLE_TERMS, feature_tag, task_tag};
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, evaluate, feature_dim,
    print_config, print_delta, target_for,
};
use super::e414::{design, matrix_rank, projection_sse};
use super::e416::train_for;
use super::e417::random_partitions;

const SSE_TIE_EPS: f64 = 1e-18;
const SEED_FAMILY: u64 = 0xE4B2_0000;
const SHUFFLE_XOR: u64 = 0xE4B2_0F01;
pub(super) const TASKS: [Task; 2] = [Task::MultiCubicA, Task::MultiCubicB];
pub(super) const TERM_COUNT: usize = PAIR_TERMS.len() + TRIPLE_TERMS.len();

#[derive(Clone, Copy, Debug)]
pub(super) struct OutputSelection {
    pub(super) chosen: usize,
    pub(super) sse: f64,
    pub(super) runner_up: usize,
    pub(super) runner_sse: f64,
    pub(super) rank: usize,
}

pub(super) struct PairSelection {
    pub(super) outputs: [OutputSelection; 2],
    pub(super) terms: [usize; 2],
    pub(super) oracle_terms: [usize; 2],
    pub(super) pair_rank: usize,
    pub(super) oracle_rank: usize,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(super) enum FeatureSet {
    Raw,
    OracleOne,
    OraclePair,
    SelectedPair,
    AllTriple,
}

impl FeatureSet {
    pub(super) const ALL: [FeatureSet; 5] = [
        FeatureSet::Raw,
        FeatureSet::OracleOne,
        FeatureSet::OraclePair,
        FeatureSet::SelectedPair,
        FeatureSet::AllTriple,
    ];

    pub(super) fn label(self) -> &'static str {
        match self {
            FeatureSet::Raw => "Raw",
            FeatureSet::OracleOne => "OracleOne",
            FeatureSet::OraclePair => "OraclePair",
            FeatureSet::SelectedPair => "SelectedPair",
            FeatureSet::AllTriple => "AllTriple",
        }
    }

    pub(super) fn features(self, task: Task, fold: usize) -> Features {
        let oracle = task_oracle_terms(task);
        match self {
            FeatureSet::Raw => Features::Raw,
            FeatureSet::OracleOne => single_term_features(oracle[0]),
            FeatureSet::OraclePair => Features::TermPair(oracle[0], oracle[1]),
            FeatureSet::SelectedPair => {
                let sel = select_pair(task, &train_conditions(fold));
                Features::TermPair(sel.terms[0], sel.terms[1])
            }
            FeatureSet::AllTriple => Features::AllTriple,
        }
    }
}

pub(super) fn task_oracle_terms(task: Task) -> [usize; 2] {
    let base = PAIR_TERMS.len();
    match task {
        Task::MultiCubicA => [base, base + 1],
        Task::MultiCubicB => [base, base + 2],
        _ => panic!("not a multi-cubic task"),
    }
}

pub(super) fn single_term_features(term: usize) -> Features {
    if term < PAIR_TERMS.len() {
        Features::Pair(term)
    } else {
        Features::TripleTerm(term - PAIR_TERMS.len())
    }
}

pub(super) fn term_tag(term: usize) -> &'static str {
    feature_tag(single_term_features(term))
}

pub(super) fn output_sse_for(
    task: Task,
    output: usize,
    features: Features,
    train: &[usize],
) -> f64 {
    let x = design(features, train);
    let mut total = 0.0;
    for mode in 0..MODES {
        let y: Vec<f64> = train
            .iter()
            .map(|&ci| f64::from(target_for(task, ci, mode)[output]))
            .collect();
        total += projection_sse(&x, &y);
    }
    total
}

pub(super) fn select_output(task: Task, output: usize, train: &[usize]) -> OutputSelection {
    let scores: Vec<f64> = (0..TERM_COUNT)
        .map(|term| output_sse_for(task, output, single_term_features(term), train))
        .collect();
    let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
    let chosen = scores
        .iter()
        .position(|&s| s <= min + SSE_TIE_EPS)
        .expect("non-empty dictionary");
    let (runner_up, runner_sse) = scores
        .iter()
        .enumerate()
        .filter(|&(i, _)| i != chosen)
        .min_by(|a, b| a.1.total_cmp(b.1))
        .map(|(i, &s)| (i, s))
        .expect("runner-up exists");
    let rank = matrix_rank(&design(single_term_features(chosen), train));
    OutputSelection {
        chosen,
        sse: scores[chosen],
        runner_up,
        runner_sse,
        rank,
    }
}

pub(super) fn select_pair(task: Task, train: &[usize]) -> PairSelection {
    let outputs = [select_output(task, 0, train), select_output(task, 1, train)];
    let terms = [outputs[0].chosen, outputs[1].chosen];
    let oracle_terms = task_oracle_terms(task);
    let pair_rank = matrix_rank(&design(Features::TermPair(terms[0], terms[1]), train));
    let oracle_rank = matrix_rank(&design(
        Features::TermPair(oracle_terms[0], oracle_terms[1]),
        train,
    ));
    PairSelection {
        outputs,
        terms,
        oracle_terms,
        pair_rank,
        oracle_rank,
    }
}

pub(super) fn print_selection_audit() {
    println!(
        "E4.18 multi-cubic feature selection audit: dictionary = 6 quadratic + 4 cubic single terms; per-output per-mode OLS SSE on train fold; tie tolerance 1e-18 (dictionary order); cubic2a=(tri012,tri013)+linear(c0,c1), cubic2b=(tri012,tri023)+linear(c0,c2)"
    );
    for task in TASKS {
        let tag = task_tag(task);
        let oracle = task_oracle_terms(task);
        let mut matched = 0usize;
        let mut pair_rank_ok = 0usize;
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let sel = select_pair(task, &train);
            let raw0 = output_sse_for(task, 0, Features::Raw, &train);
            let raw1 = output_sse_for(task, 1, Features::Raw, &train);
            let raw_rank = matrix_rank(&design(Features::Raw, &train));
            let all_rank = matrix_rank(&design(Features::AllTriple, &train));
            let y0 = sel.outputs[0];
            let y1 = sel.outputs[1];
            let matched_fold = sel.terms == sel.oracle_terms;
            matched += usize::from(matched_fold);
            pair_rank_ok += usize::from(sel.pair_rank == 7);
            println!(
                "  task={tag} fold={fold} train={} sel_y0={} sse_y0={:.6e} runner_y0={} runner_sse_y0={:.6e} rank_y0={} sel_y1={} sse_y1={:.6e} runner_y1={} runner_sse_y1={:.6e} rank_y1={} raw_sse=({raw0:.6e},{raw1:.6e}) raw_rank={raw_rank} pair_rank={} oracle_pair_rank={} alltri_rank={all_rank} alltri_cols={} match_oracle={matched_fold}",
                train.len(),
                term_tag(y0.chosen),
                y0.sse,
                term_tag(y0.runner_up),
                y0.runner_sse,
                y0.rank,
                term_tag(y1.chosen),
                y1.sse,
                term_tag(y1.runner_up),
                y1.runner_sse,
                y1.rank,
                sel.pair_rank,
                sel.oracle_rank,
                feature_dim(Features::AllTriple) + 1,
            );
        }
        println!(
            "  task={tag} selection_summary oracle_terms={}+{} match_oracle={matched}/4 pair_rank7={pair_rank_ok}/4",
            term_tag(oracle[0]),
            term_tag(oracle[1]),
        );
    }
}

/// 返回 `[pair_ok, y0_ok, y1_ok, pair_rank7, oracle_rank7, raw_rank5]`（32 划分 × 4 fold = 128）。
pub(super) fn random_pair_counts(task: Task) -> [usize; 6] {
    let mut c = [0usize; 6];
    for part in random_partitions() {
        for held in &part {
            let train = train_for(held);
            let sel = select_pair(task, &train);
            c[0] += usize::from(sel.terms == sel.oracle_terms);
            c[1] += usize::from(sel.terms[0] == sel.oracle_terms[0]);
            c[2] += usize::from(sel.terms[1] == sel.oracle_terms[1]);
            c[3] += usize::from(sel.pair_rank == 7);
            c[4] += usize::from(sel.oracle_rank == 7);
            c[5] += usize::from(matrix_rank(&design(Features::Raw, &train)) == 5);
        }
    }
    c
}

pub(super) fn print_random_pair_audit() {
    println!(
        "E4.18 randomized multi-cubic selection audit: 32 unique LCG/Fisher-Yates balanced 4-fold partitions (seed 0xE417_*), 128 folds/task; pair terms selected per output on 12-condition train fold"
    );
    for task in TASKS {
        let c = random_pair_counts(task);
        let tag = task_tag(task);
        println!(
            "task={tag} pair_ok={}/128 y0_ok={}/128 y1_ok={}/128 pair_rank7={}/128 oracle_rank7={}/128 raw_rank5={}/128 alias_folds={}",
            c[0],
            c[1],
            c[2],
            c[3],
            c[4],
            c[5],
            128 - c[0],
        );
        for (pi, part) in random_partitions().iter().enumerate() {
            for (fi, held) in part.iter().enumerate() {
                let train = train_for(held);
                let sel = select_pair(task, &train);
                if sel.terms != sel.oracle_terms {
                    let y0 = sel.outputs[0];
                    let y1 = sel.outputs[1];
                    println!(
                        "  alias task={tag} part={pi} fold={fi} held={held:?} sel_y0={} sse_y0={:.6e} runner_y0={} runner_sse_y0={:.6e} sel_y1={} sse_y1={:.6e} runner_y1={} runner_sse_y1={:.6e} pair_rank={} oracle_rank={}",
                        term_tag(y0.chosen),
                        y0.sse,
                        term_tag(y0.runner_up),
                        y0.runner_sse,
                        term_tag(y1.chosen),
                        y1.sse,
                        term_tag(y1.runner_up),
                        y1.runner_sse,
                        sel.pair_rank,
                        sel.oracle_rank,
                    );
                }
            }
        }
    }
}

pub(super) fn task_index(task: Task) -> usize {
    match task {
        Task::MultiCubicA => 0,
        Task::MultiCubicB => 1,
        _ => panic!("not a multi-cubic task"),
    }
}

pub(super) fn model_seed(task: Task, fold: usize, seed: usize) -> u64 {
    SEED_FAMILY
        ^ (((task_index(task) * FOLDS.len() + fold) as u64) << 16)
        ^ ((seed as u64) * 7919 + 101)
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

fn run_set(task: Task, set: FeatureSet) -> (Vec<Config>, Vec<Vec<Metrics>>) {
    let features_by_fold: Vec<Features> = (0..FOLDS.len())
        .map(|fold| set.features(task, fold))
        .collect();
    let cands = two_candidates(task, features_by_fold[0]);
    let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); cands.len()];
    for (ci, cfg) in cands.iter().enumerate() {
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let held = FOLDS[fold].to_vec();
            for seed in 0..SEEDS {
                let ms = model_seed(task, fold, seed);
                let mut fold_cfg = cfg.clone();
                fold_cfg.features = features_by_fold[fold];
                let mut model = Model::new(fold_cfg, ms);
                model.train(&train, ms ^ SHUFFLE_XOR);
                let tag = (task_index(task) * FOLDS.len() + fold) as u64;
                rows[ci].push(evaluate(&model, &train, &held, tag, ms));
            }
        }
    }
    (cands, rows)
}

fn print_set(task: Task, set: FeatureSet, cands: &[Config], rows: &[Vec<Metrics>]) {
    let dims = feature_dim(set.features(task, 0));
    let tag = task_tag(task);
    println!(
        "E4.18 model task={tag} feature_set={} ({dims} dims) fresh-family: 4 folds x {SEEDS} seeds = {} models/config",
        set.label(),
        SEEDS * FOLDS.len(),
    );
    for (ci, cfg) in cands.iter().enumerate() {
        print_config(&format!("{tag}_{}_{}", set.label(), cfg.name), &rows[ci]);
    }
}

pub(super) fn run_task_models(task: Task) {
    let tag = task_tag(task);
    let oracle = task_oracle_terms(task);
    println!(
        "E4.18 model validation task={tag} oracle_terms={}+{}: feature sets Raw(4), OracleOne({}), OraclePair, SelectedPair(fold-selected), AllTriple(8); cp-b1-d1/cn-b1-d1; 4 folds x {SEEDS} seeds = 16 models/config; 5 sets x 2 configs x 16 = 160 models; fresh seeds 0xE4B2_*",
        term_tag(oracle[0]),
        term_tag(oracle[1]),
        term_tag(oracle[0]),
    );
    let mut all: Vec<(Vec<Config>, Vec<Vec<Metrics>>)> = Vec::new();
    for set in FeatureSet::ALL {
        let (cands, rows) = run_set(task, set);
        print_set(task, set, &cands, &rows);
        all.push((cands, rows));
    }
    for (si, set) in FeatureSet::ALL.iter().enumerate() {
        let cp = config_index(&all[si].0, PriorKind::CondMode);
        let cn = config_index(&all[si].0, PriorKind::CondMlp);
        print_delta(
            &format!("{tag}_{}_cn-cp", set.label()),
            &all[si].1[cn],
            &all[si].1[cp],
        );
    }
    let pair = |ai: usize, ap: PriorKind, bi: usize, bp: PriorKind, label: &str| {
        let a = config_index(&all[ai].0, ap);
        let b = config_index(&all[bi].0, bp);
        print_delta(&format!("{tag}_{label}"), &all[ai].1[a], &all[bi].1[b]);
    };
    pair(
        1,
        PriorKind::CondMode,
        0,
        PriorKind::CondMode,
        "one_cp-raw_cp",
    );
    pair(
        1,
        PriorKind::CondMlp,
        0,
        PriorKind::CondMlp,
        "one_cn-raw_cn",
    );
    pair(
        2,
        PriorKind::CondMode,
        0,
        PriorKind::CondMode,
        "oracle2_cp-raw_cp",
    );
    pair(
        2,
        PriorKind::CondMlp,
        0,
        PriorKind::CondMlp,
        "oracle2_cn-raw_cn",
    );
    pair(
        2,
        PriorKind::CondMode,
        1,
        PriorKind::CondMode,
        "oracle2_cp-one_cp",
    );
    pair(
        2,
        PriorKind::CondMlp,
        1,
        PriorKind::CondMlp,
        "oracle2_cn-one_cn",
    );
    pair(
        3,
        PriorKind::CondMode,
        2,
        PriorKind::CondMode,
        "sel2_cp-oracle2_cp",
    );
    pair(
        3,
        PriorKind::CondMlp,
        2,
        PriorKind::CondMlp,
        "sel2_cn-oracle2_cn",
    );
    pair(
        4,
        PriorKind::CondMode,
        0,
        PriorKind::CondMode,
        "alltri_cp-raw_cp",
    );
    pair(
        4,
        PriorKind::CondMlp,
        0,
        PriorKind::CondMlp,
        "alltri_cn-raw_cn",
    );
    pair(
        4,
        PriorKind::CondMode,
        2,
        PriorKind::CondMode,
        "alltri_cp-oracle2_cp",
    );
    pair(
        4,
        PriorKind::CondMlp,
        2,
        PriorKind::CondMlp,
        "alltri_cn-oracle2_cn",
    );
}

pub(super) fn run() {
    print_selection_audit();
    print_random_pair_audit();
    run_task_models(Task::MultiCubicA);
    run_task_models(Task::MultiCubicB);
}

#[cfg(test)]
mod tests;
