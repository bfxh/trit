//! E4.19：四个非线性输出位上的特征选择、联合子集选择与嵌套 LOCO 审计。
//!
//! E4.18 把单非线性输出扩到两个共享二次因子的三次输出位，并留下“非共享/更多非线性
//! 输出、联合/嵌套选择”边界。本实验把前 4 位全部换成非线性项，且 4 项在 F2 指数向量上
//! 线性无关，使每 mode 对 16 条件仍为双射（无线性输出位）：
//! `nonlin4a`: `[flip*c0c1, flip*c1c2, flip*c0c1c2, flip*c0c2c3]`（真字典索引 `[0,3,6,8]`）；
//! `nonlin4b`: `[flip*c0c2, flip*c1c3, flip*c0c1c3, flip*c0c2c3]`（`[1,4,7,8]`）。
//! 两目标都混合二次与三次项且四个单项式没有公共变量；`flip=±1` 由 `mode & 4` 决定，
//! 后 3 位保持 mode 签名。
//!
//! 选择审计三部分：
//! 1. **逐输出独立选择**：字典沿用 6 二次 + 4 三次共 10 个单特征，对 4 个输出分别在
//!    每个 12 条件训练折上按 per-mode OLS SSE 选择（并列 `|ΔSSE|≤1e-18` 按字典早序），
//!    合成 4 项特征 `Features::TermFour`。
//! 2. **联合子集选择**：穷举 10 选 4 共 210 个不同四项子集，以 raw + 子集对 4 个输出的
//!    总 per-mode OLS SSE 为分数，同样按 `1e-18` 并列取字较早序，检查共享特征集合是否
//!    可辨识。
//! 3. **嵌套 LOCO**：每个外层 12 条件训练折再留一条件做 12 个 inner fold，逐输出按
//!    inner 投影 SSE 汇总选择，比较 nested 与 outer 及固定折投票。
//!
//! 模型验证比较 `Raw`、`OracleOne`（仅第一个真项）、`OracleFour`（四个真项）、
//! `SelectedInd4`（逐输出独立选择）、`SelectedJoint4`（联合子集选择）与 `AllTriple`
//! （raw + 4 个三次项）6 特征集 × `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed = 16 模型/配置，
//! fresh 种子家族 `0xE4B3_*`，每目标 6 × 2 × 16 = 192 模型，两目标共 384 模型。
//! 边界见 `docs/research/WSP-LATENT-SPACE-RESULTS.md`。

use super::data::{FOLDS, MODES, SEEDS, train_conditions};
use super::e412::spec::{PAIR_TERMS, TRIPLE_TERMS, task_tag};
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, evaluate, feature_dim,
    print_config, print_delta, target_for,
};
use super::e414::{design, matrix_rank, projection_sse};
use super::e416::train_for;
use super::e417::random_partitions;
use super::e418::{single_term_features, term_tag};

const SSE_TIE_EPS: f64 = 1e-18;
const SEED_FAMILY: u64 = 0xE4B3_0000;
const SHUFFLE_XOR: u64 = 0xE4B3_0F01;
const RANDOM_FOLDS: usize = 128;
pub(super) const TASKS: [Task; 2] = [Task::MultiNonlinA, Task::MultiNonlinB];
pub(super) const TERM_COUNT: usize = PAIR_TERMS.len() + TRIPLE_TERMS.len();
pub(super) const OUTPUT_COUNT: usize = 4;

#[derive(Clone, Copy, Debug)]
pub(super) struct OutputSelection {
    pub(super) chosen: usize,
    pub(super) sse: f64,
    pub(super) runner_up: usize,
    pub(super) runner_sse: f64,
    pub(super) rank: usize,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct FourSelection {
    pub(super) outputs: [OutputSelection; OUTPUT_COUNT],
    pub(super) terms: [usize; OUTPUT_COUNT],
    pub(super) oracle_terms: [usize; OUTPUT_COUNT],
    pub(super) four_rank: usize,
    pub(super) oracle_rank: usize,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct JointSelection {
    pub(super) terms: [usize; OUTPUT_COUNT],
    pub(super) sse: f64,
    pub(super) near_count: usize,
    pub(super) rank: usize,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct NestedOutput {
    pub(super) chosen: usize,
    pub(super) sum_sse: f64,
    pub(super) votes: [usize; TERM_COUNT],
    pub(super) split: bool,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct RandomIndep {
    pub(super) all4: usize,
    pub(super) per_out: [usize; OUTPUT_COUNT],
    pub(super) four_rank9: usize,
    pub(super) oracle_rank9: usize,
    pub(super) raw_rank5: usize,
    pub(super) nested_all4: usize,
    pub(super) nested_eq_outer: usize,
    pub(super) nested_per_out: [usize; OUTPUT_COUNT],
    pub(super) nested_split_calls: usize,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct RandomJoint {
    pub(super) all4: usize,
    pub(super) tie_folds: usize,
    pub(super) near_total: usize,
    pub(super) max_near: usize,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(super) enum FeatureSet {
    Raw,
    OracleOne,
    OracleFour,
    SelectedInd4,
    SelectedJoint4,
    AllTriple,
}

impl FeatureSet {
    pub(super) const ALL: [FeatureSet; 6] = [
        FeatureSet::Raw,
        FeatureSet::OracleOne,
        FeatureSet::OracleFour,
        FeatureSet::SelectedInd4,
        FeatureSet::SelectedJoint4,
        FeatureSet::AllTriple,
    ];

    pub(super) fn label(self) -> &'static str {
        match self {
            FeatureSet::Raw => "Raw",
            FeatureSet::OracleOne => "OracleOne",
            FeatureSet::OracleFour => "OracleFour",
            FeatureSet::SelectedInd4 => "SelectedInd4",
            FeatureSet::SelectedJoint4 => "SelectedJoint4",
            FeatureSet::AllTriple => "AllTriple",
        }
    }

    pub(super) fn features(self, task: Task, fold: usize) -> Features {
        let oracle = task_oracle_terms(task);
        match self {
            FeatureSet::Raw => Features::Raw,
            FeatureSet::OracleOne => single_term_features(oracle[0]),
            FeatureSet::OracleFour => four_features(oracle),
            FeatureSet::SelectedInd4 => {
                let sel = select_four(task, &train_conditions(fold));
                four_features(sel.terms)
            }
            FeatureSet::SelectedJoint4 => {
                let joint = select_joint(task, &train_conditions(fold));
                four_features(joint.terms)
            }
            FeatureSet::AllTriple => Features::AllTriple,
        }
    }
}

pub(super) fn task_oracle_terms(task: Task) -> [usize; OUTPUT_COUNT] {
    match task {
        Task::MultiNonlinA => [0, 3, 6, 8],
        Task::MultiNonlinB => [1, 4, 7, 8],
        _ => panic!("not a multi-nonlinear task"),
    }
}

pub(super) fn four_features(terms: [usize; OUTPUT_COUNT]) -> Features {
    Features::TermFour(terms[0], terms[1], terms[2], terms[3])
}

fn format_terms(terms: &[usize]) -> String {
    terms
        .iter()
        .map(|&t| term_tag(t))
        .collect::<Vec<_>>()
        .join("+")
}

fn output_sse_with_design(task: Task, output: usize, x: &[Vec<f64>], train: &[usize]) -> f64 {
    let mut total = 0.0;
    for mode in 0..MODES {
        let y: Vec<f64> = train
            .iter()
            .map(|&ci| f64::from(target_for(task, ci, mode)[output]))
            .collect();
        total += projection_sse(x, &y);
    }
    total
}

pub(super) fn output_sse_for(
    task: Task,
    output: usize,
    features: Features,
    train: &[usize],
) -> f64 {
    output_sse_with_design(task, output, &design(features, train), train)
}

fn pick_earliest(scores: &[f64]) -> usize {
    let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
    scores
        .iter()
        .position(|&s| s <= min + SSE_TIE_EPS)
        .expect("non-empty scores")
}

pub(super) fn select_output(task: Task, output: usize, train: &[usize]) -> OutputSelection {
    let scores: Vec<f64> = (0..TERM_COUNT)
        .map(|term| output_sse_for(task, output, single_term_features(term), train))
        .collect();
    let chosen = pick_earliest(&scores);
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

pub(super) fn select_four(task: Task, train: &[usize]) -> FourSelection {
    let outputs: [OutputSelection; OUTPUT_COUNT] =
        core::array::from_fn(|o| select_output(task, o, train));
    let terms: [usize; OUTPUT_COUNT] = core::array::from_fn(|o| outputs[o].chosen);
    let oracle_terms = task_oracle_terms(task);
    let four_rank = matrix_rank(&design(four_features(terms), train));
    let oracle_rank = matrix_rank(&design(four_features(oracle_terms), train));
    FourSelection {
        outputs,
        terms,
        oracle_terms,
        four_rank,
        oracle_rank,
    }
}

pub(super) fn joint_sse(task: Task, terms: [usize; OUTPUT_COUNT], train: &[usize]) -> f64 {
    let x = design(four_features(terms), train);
    (0..OUTPUT_COUNT)
        .map(|o| output_sse_with_design(task, o, &x, train))
        .sum()
}

pub(super) fn joint_scores(task: Task, train: &[usize]) -> Vec<([usize; OUTPUT_COUNT], f64)> {
    let mut scores = Vec::with_capacity(210);
    for a in 0..TERM_COUNT - 3 {
        for b in a + 1..TERM_COUNT - 2 {
            for c in b + 1..TERM_COUNT - 1 {
                for d in c + 1..TERM_COUNT {
                    let terms = [a, b, c, d];
                    scores.push((terms, joint_sse(task, terms, train)));
                }
            }
        }
    }
    scores
}

pub(super) fn joint_near(
    task: Task,
    train: &[usize],
) -> (JointSelection, Vec<([usize; OUTPUT_COUNT], f64)>) {
    let scores = joint_scores(task, train);
    let min = scores.iter().map(|&(_, s)| s).fold(f64::INFINITY, f64::min);
    let near: Vec<_> = scores
        .iter()
        .copied()
        .filter(|&(_, s)| s <= min + SSE_TIE_EPS)
        .collect();
    let (terms, sse) = near[0];
    let rank = matrix_rank(&design(four_features(terms), train));
    (
        JointSelection {
            terms,
            sse,
            near_count: near.len(),
            rank,
        },
        near,
    )
}

pub(super) fn select_joint(task: Task, train: &[usize]) -> JointSelection {
    joint_near(task, train).0
}

pub(super) fn nested_output(task: Task, output: usize, outer: &[usize]) -> NestedOutput {
    let mut totals = [0.0f64; TERM_COUNT];
    let mut votes = [0usize; TERM_COUNT];
    for &held_c in outer {
        let inner_train: Vec<usize> = outer.iter().copied().filter(|&c| c != held_c).collect();
        let scores: Vec<f64> = (0..TERM_COUNT)
            .map(|term| output_sse_for(task, output, single_term_features(term), &inner_train))
            .collect();
        for (total, &score) in totals.iter_mut().zip(&scores) {
            *total += score;
        }
        votes[pick_earliest(&scores)] += 1;
    }
    let chosen = pick_earliest(&totals);
    NestedOutput {
        chosen,
        sum_sse: totals[chosen],
        votes,
        split: votes.iter().filter(|&&v| v > 0).count() > 1,
    }
}

fn votes_text(nested: &NestedOutput) -> String {
    (0..TERM_COUNT)
        .filter(|&i| nested.votes[i] > 0)
        .map(|i| format!("{}x{}", term_tag(i), nested.votes[i]))
        .collect::<Vec<_>>()
        .join(",")
}

pub(super) fn print_selection_audit() {
    println!(
        "E4.19 four-nonlinear feature selection audit: dictionary = 6 quadratic + 4 cubic single terms; per-output per-mode OLS SSE on train fold; tie tolerance 1e-18 (dictionary order); nonlin4a=[p01,p12,tri012,tri023], nonlin4b=[p02,p13,tri013,tri023]; joint = exhaustive C(10,4)=210 shared 4-term subsets scored by total SSE over all 4 outputs; nested = 12 leave-one-condition inner folds"
    );
    for task in TASKS {
        let tag = task_tag(task);
        let oracle = task_oracle_terms(task);
        let mut matched = 0usize;
        let mut four_rank_ok = 0usize;
        let mut oracle_rank_ok = 0usize;
        let mut joint_match = 0usize;
        let mut nested_match = 0usize;
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let sel = select_four(task, &train);
            let raw_rank = matrix_rank(&design(Features::Raw, &train));
            let alltri_rank = matrix_rank(&design(Features::AllTriple, &train));
            let matched_fold = sel.terms == sel.oracle_terms;
            matched += usize::from(matched_fold);
            four_rank_ok += usize::from(sel.four_rank == 9);
            oracle_rank_ok += usize::from(sel.oracle_rank == 9);
            println!(
                "  task={tag} fold={fold} train={} sel=[{}] match_oracle={matched_fold} four_rank={} oracle_rank={} raw_rank={raw_rank} alltri_rank={alltri_rank} alltri_cols={}",
                train.len(),
                format_terms(&sel.terms),
                sel.four_rank,
                sel.oracle_rank,
                feature_dim(Features::AllTriple) + 1,
            );
            for (o, out) in sel.outputs.iter().enumerate() {
                println!(
                    "    out={o} sel={} sse={:.6e} runner={} runner_sse={:.6e} rank={}",
                    term_tag(out.chosen),
                    out.sse,
                    term_tag(out.runner_up),
                    out.runner_sse,
                    out.rank,
                );
            }
            let (joint, near) = joint_near(task, &train);
            let near_terms: Vec<String> = near
                .iter()
                .map(|&(terms, _)| format_terms(&terms))
                .collect();
            joint_match += usize::from(joint.terms == oracle);
            println!(
                "    joint terms=[{}] sse={:.6e} rank={} near_count={} near_terms=[{}]",
                format_terms(&joint.terms),
                joint.sse,
                joint.rank,
                joint.near_count,
                near_terms.join("|"),
            );
            let nested: Vec<NestedOutput> = (0..OUTPUT_COUNT)
                .map(|o| nested_output(task, o, &train))
                .collect();
            let nested_terms: Vec<usize> = nested.iter().map(|n| n.chosen).collect();
            let nested_fold = nested_terms == sel.terms.to_vec();
            nested_match += usize::from(nested_fold);
            let nested_text: Vec<String> = nested
                .iter()
                .enumerate()
                .map(|(o, n)| format!("o{o}:{}[{}]", term_tag(n.chosen), votes_text(n)))
                .collect();
            println!(
                "    nested=[{}] match_outer={nested_fold} votes=[{}]",
                format_terms(&nested_terms),
                nested_text.join(" "),
            );
        }
        println!(
            "  task={tag} selection_summary oracle_terms=[{}] match_oracle={matched}/4 four_rank9={four_rank_ok}/4 oracle_rank9={oracle_rank_ok}/4 joint_match_oracle={joint_match}/4 nested_match_outer={nested_match}/4",
            format_terms(&oracle),
        );
    }
}

pub(super) fn random_indep_counts(task: Task) -> RandomIndep {
    let oracle = task_oracle_terms(task);
    let mut c = RandomIndep {
        all4: 0,
        per_out: [0; OUTPUT_COUNT],
        four_rank9: 0,
        oracle_rank9: 0,
        raw_rank5: 0,
        nested_all4: 0,
        nested_eq_outer: 0,
        nested_per_out: [0; OUTPUT_COUNT],
        nested_split_calls: 0,
    };
    for part in random_partitions() {
        for held in &part {
            let train = train_for(held);
            let sel = select_four(task, &train);
            c.all4 += usize::from(sel.terms == oracle);
            for o in 0..OUTPUT_COUNT {
                c.per_out[o] += usize::from(sel.terms[o] == oracle[o]);
            }
            c.four_rank9 += usize::from(sel.four_rank == 9);
            c.oracle_rank9 += usize::from(sel.oracle_rank == 9);
            c.raw_rank5 += usize::from(matrix_rank(&design(Features::Raw, &train)) == 5);
            let nested: Vec<NestedOutput> = (0..OUTPUT_COUNT)
                .map(|o| nested_output(task, o, &train))
                .collect();
            let nested_terms: Vec<usize> = nested.iter().map(|n| n.chosen).collect();
            c.nested_all4 += usize::from(nested_terms == oracle.to_vec());
            c.nested_eq_outer += usize::from(nested_terms == sel.terms.to_vec());
            for o in 0..OUTPUT_COUNT {
                c.nested_per_out[o] += usize::from(nested_terms[o] == oracle[o]);
                c.nested_split_calls += usize::from(nested[o].split);
            }
        }
    }
    c
}

pub(super) fn random_joint_counts(task: Task) -> RandomJoint {
    let oracle = task_oracle_terms(task);
    let mut c = RandomJoint {
        all4: 0,
        tie_folds: 0,
        near_total: 0,
        max_near: 0,
    };
    for part in random_partitions() {
        for held in &part {
            let train = train_for(held);
            let joint = select_joint(task, &train);
            c.all4 += usize::from(joint.terms == oracle);
            c.tie_folds += usize::from(joint.near_count > 1);
            c.near_total += joint.near_count;
            c.max_near = c.max_near.max(joint.near_count);
        }
    }
    c
}

fn print_alias_examples(task: Task) {
    let tag = task_tag(task);
    let oracle = task_oracle_terms(task);
    let parts = random_partitions();
    let mut shown = 0usize;
    for (pi, part) in parts.iter().enumerate() {
        for (fi, held) in part.iter().enumerate() {
            let train = train_for(held);
            let sel = select_four(task, &train);
            if sel.terms == oracle {
                continue;
            }
            let details: Vec<String> = (0..OUTPUT_COUNT)
                .map(|o| {
                    let z = sel.outputs[o];
                    format!(
                        "o{o}:{} sse={:.6e} runner={} runner_sse={:.6e}"
                        , term_tag(z.chosen), z.sse, term_tag(z.runner_up), z.runner_sse
                    )
                })
                .collect();
            println!(
                "  indep_alias task={tag} part={pi} fold={fi} held={held:?} sel=[{}] four_rank={} oracle_rank={} {}",
                format_terms(&sel.terms),
                sel.four_rank,
                sel.oracle_rank,
                details.join(" | "),
            );
            shown += 1;
            if shown >= 5 {
                return;
            }
        }
    }
}

fn print_joint_alias_examples(task: Task) {
    let tag = task_tag(task);
    let oracle = task_oracle_terms(task);
    let parts = random_partitions();
    let mut shown = 0usize;
    for (pi, part) in parts.iter().enumerate() {
        for (fi, held) in part.iter().enumerate() {
            let train = train_for(held);
            let joint = select_joint(task, &train);
            if joint.terms == oracle && joint.near_count == 1 {
                continue;
            }
            println!(
                "  joint_alias task={tag} part={pi} fold={fi} held={held:?} sel=[{}] sse={:.6e} rank={} near_count={}",
                format_terms(&joint.terms),
                joint.sse,
                joint.rank,
                joint.near_count,
            );
            shown += 1;
            if shown >= 4 {
                return;
            }
        }
    }
}

pub(super) fn print_random_audit() {
    println!(
        "E4.19 randomized four-output selection audit: 32 unique LCG/Fisher-Yates balanced 4-fold partitions (seed 0xE417_*), 128 folds/task; outer OLS + 12 inner leave-one-condition nested LOCO; joint = exhaustive C(10,4) subsets per fold"
    );
    for task in TASKS {
        let tag = task_tag(task);
        let c = random_indep_counts(task);
        println!(
            "task={tag} all4_ok={}/128 out0_ok={}/128 out1_ok={}/128 out2_ok={}/128 out3_ok={}/128 four_rank9={}/128 oracle_rank9={}/128 raw_rank5={}/128 nested_all4_ok={}/128 nested_eq_outer={}/128 nested_out0_ok={}/128 nested_out1_ok={}/128 nested_out2_ok={}/128 nested_out3_ok={}/128 nested_split_calls={}/512 alias_folds={}",
            c.all4,
            c.per_out[0],
            c.per_out[1],
            c.per_out[2],
            c.per_out[3],
            c.four_rank9,
            c.oracle_rank9,
            c.raw_rank5,
            c.nested_all4,
            c.nested_eq_outer,
            c.nested_per_out[0],
            c.nested_per_out[1],
            c.nested_per_out[2],
            c.nested_per_out[3],
            c.nested_split_calls,
            RANDOM_FOLDS - c.all4,
        );
        let j = random_joint_counts(task);
        println!(
            "task={tag} joint_all4_ok={}/128 joint_alias_folds={} joint_tie_folds={}/128 joint_near_mean={:.3} joint_near_max={}",
            j.all4,
            RANDOM_FOLDS - j.all4,
            j.tie_folds,
            j.near_total as f64 / RANDOM_FOLDS as f64,
            j.max_near,
        );
        print_alias_examples(task);
        print_joint_alias_examples(task);
    }
}

pub(super) fn task_index(task: Task) -> usize {
    match task {
        Task::MultiNonlinA => 0,
        Task::MultiNonlinB => 1,
        _ => panic!("not a multi-nonlinear task"),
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
        "E4.19 model task={tag} feature_set={} ({dims} dims) fresh-family: 4 folds x {SEEDS} seeds = {} models/config",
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
        "E4.19 model validation task={tag} oracle_terms=[{}]: feature sets Raw(4), OracleOne({}), OracleFour(8), SelectedInd4(fold-selected), SelectedJoint4(fold-joint), AllTriple(8); cp-b1-d1/cn-b1-d1; 4 folds x {SEEDS} seeds = 16 models/config; 6 sets x 2 configs x 16 = 192 models; fresh seeds 0xE4B3_*",
        format_terms(&oracle),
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
    let pairs: [(usize, PriorKind, usize, PriorKind, &str); 14] = [
        (1, PriorKind::CondMode, 0, PriorKind::CondMode, "one_cp-raw_cp"),
        (1, PriorKind::CondMlp, 0, PriorKind::CondMlp, "one_cn-raw_cn"),
        (2, PriorKind::CondMode, 0, PriorKind::CondMode, "oracle4_cp-raw_cp"),
        (2, PriorKind::CondMlp, 0, PriorKind::CondMlp, "oracle4_cn-raw_cn"),
        (2, PriorKind::CondMode, 1, PriorKind::CondMode, "oracle4_cp-one_cp"),
        (2, PriorKind::CondMlp, 1, PriorKind::CondMlp, "oracle4_cn-one_cn"),
        (3, PriorKind::CondMode, 2, PriorKind::CondMode, "selind4_cp-oracle4_cp"),
        (3, PriorKind::CondMlp, 2, PriorKind::CondMlp, "selind4_cn-oracle4_cn"),
        (4, PriorKind::CondMode, 2, PriorKind::CondMode, "seljoint4_cp-oracle4_cp"),
        (4, PriorKind::CondMlp, 2, PriorKind::CondMlp, "seljoint4_cn-oracle4_cn"),
        (5, PriorKind::CondMode, 0, PriorKind::CondMode, "alltri_cp-raw_cp"),
        (5, PriorKind::CondMlp, 0, PriorKind::CondMlp, "alltri_cn-raw_cn"),
        (5, PriorKind::CondMode, 2, PriorKind::CondMode, "alltri_cp-oracle4_cp"),
        (5, PriorKind::CondMlp, 2, PriorKind::CondMlp, "alltri_cn-oracle4_cn"),
    ];
    for &(ai, ap, bi, bp, label) in &pairs {
        let a = config_index(&all[ai].0, ap);
        let b = config_index(&all[bi].0, bp);
        print_delta(&format!("{tag}_{label}"), &all[ai].1[a], &all[bi].1[b]);
    }
}

pub(super) fn run() {
    print_selection_audit();
    print_random_audit();
    run_task_models(Task::MultiNonlinA);
    run_task_models(Task::MultiNonlinB);
}

#[cfg(test)]
mod tests;
