//! E4.20：随机划分别名折上的模型验证。
//!
//! E4.19 在 32 个 LCG/Fisher–Yates 随机平衡 4-fold 划分（128 fold/目标）上审计了逐输出
//! 独立选择与穷举联合 4 项子集选择，但模型只在固定 4 fold（逐输出选择 = oracle）上验证。
//! 本实验补上随机划分上的模型读数：
//! - 预声明 4 个划分 `[0, 8, 15, 18]`：划分 0 为干净对照，划分 8/15/18 覆盖 E4.19
//!   两目标全部逐输出选择别名 fold（nonlin4a: p8f0/p15f1/p18f0；nonlin4b: p8f0/p8f1）。
//! - 对每个划分的 4 个外层 fold、4 个特征集（Raw / OracleFour / SelectedInd4 / SelectedJoint4）、
//!   `cp-b1-d1`/`cn-b1-d1` 两配置、4 seed 训练模型：4 划分 × 4 fold × 4 seed × 2 配置 ×
//!   4 特征集 × 2 目标 = 1024 模型，fresh 种子家族 `0xE4B4_*`。
//! - 按 fold 类型汇总：`ind_alias`（逐输出选择 ≠ oracle）、`joint_alias`（联合选择 ≠ oracle）、
//!   `all`（全部 16 fold），报告配对差值 `SelectedInd4 - OracleFour` 与
//!   `SelectedJoint4 - OracleFour`，把选择审计里的近零别名与 held 重建/先验退化对应起来。
//! 固定 16×8×7 toy、两目标、4 划分、10 候选、2 配置、800 轮不变；模型只在所选随机划分
//! 的固定外层 fold 上评估，不做划分/超参/次数发现，不外推真实 VAE/diffusion/LLM。
//!
//! 边界与读数见 `docs/research/WSP-LATENT-SPACE-RESULTS.md`。

use super::data::SEEDS;
use super::e412::spec::task_tag;
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, evaluate, print_config,
    print_delta,
};
use super::e416::train_for;
use super::e417::random_partitions;
use super::e418::term_tag;
use super::e419::{
    OUTPUT_COUNT, TASKS, four_features, joint_near, select_four, select_joint, task_index,
    task_oracle_terms,
};

const SEED_FAMILY: u64 = 0xE4B4_0000;
const SHUFFLE_XOR: u64 = 0xE4B4_0F01;
/// 预声明随机划分索引（来自 E4.17 的 32 个 LCG/Fisher–Yates 划分）：0 为干净对照，
/// 8/15/18 覆盖 E4.19 全部逐输出选择别名 fold。
pub(super) const PARTITIONS: [usize; 4] = [0, 8, 15, 18];

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(super) enum FeatureChoice {
    Raw,
    OracleFour,
    SelectedInd4,
    SelectedJoint4,
}

impl FeatureChoice {
    pub(super) const ALL: [FeatureChoice; 4] = [
        FeatureChoice::Raw,
        FeatureChoice::OracleFour,
        FeatureChoice::SelectedInd4,
        FeatureChoice::SelectedJoint4,
    ];

    pub(super) fn label(self) -> &'static str {
        match self {
            FeatureChoice::Raw => "Raw",
            FeatureChoice::OracleFour => "OracleFour",
            FeatureChoice::SelectedInd4 => "SelectedInd4",
            FeatureChoice::SelectedJoint4 => "SelectedJoint4",
        }
    }

    pub(super) fn features(self, task: Task, train: &[usize]) -> Features {
        match self {
            FeatureChoice::Raw => Features::Raw,
            FeatureChoice::OracleFour => four_features(task_oracle_terms(task)),
            FeatureChoice::SelectedInd4 => four_features(select_four(task, train).terms),
            FeatureChoice::SelectedJoint4 => four_features(select_joint(task, train).terms),
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub(super) struct FoldSelection {
    pub(super) ind: [usize; OUTPUT_COUNT],
    pub(super) joint: [usize; OUTPUT_COUNT],
    pub(super) ind_match: bool,
    pub(super) joint_match: bool,
    pub(super) ind_rank: usize,
    pub(super) joint_rank: usize,
    pub(super) oracle_rank: usize,
    pub(super) near_count: usize,
}

pub(super) fn fold_selection(task: Task, held: &[usize; 4]) -> FoldSelection {
    let train = train_for(held);
    let ind = select_four(task, &train);
    let (joint, _) = joint_near(task, &train);
    let oracle = task_oracle_terms(task);
    FoldSelection {
        ind: ind.terms,
        joint: joint.terms,
        ind_match: ind.terms == oracle,
        joint_match: joint.terms == oracle,
        ind_rank: ind.four_rank,
        joint_rank: joint.rank,
        oracle_rank: ind.oracle_rank,
        near_count: joint.near_count,
    }
}

fn format_terms(terms: &[usize]) -> String {
    terms
        .iter()
        .map(|&t| term_tag(t))
        .collect::<Vec<_>>()
        .join("+")
}

fn partition_cells(
    parts: &[[[usize; 4]; 4]],
    task: Task,
) -> Vec<(usize, usize, FoldSelection)> {
    let mut cells = Vec::with_capacity(PARTITIONS.len() * 4);
    for &part in &PARTITIONS {
        for fold in 0..4 {
            let held = parts[part][fold];
            cells.push((part, fold, fold_selection(task, &held)));
        }
    }
    cells
}

fn cell_sel(cells: &[(usize, usize, FoldSelection)], part: usize, fold: usize) -> FoldSelection {
    cells
        .iter()
        .find(|&&(p, f, _)| p == part && f == fold)
        .expect("cell exists")
        .2
}

pub(super) fn print_selection_audit(parts: &[[[usize; 4]; 4]]) {
    println!(
        "E4.20 random-partition alias audit: partitions={PARTITIONS:?} from E4.17 32 LCG/Fisher-Yates balanced 4-fold partitions; partition 0 clean control, 8/15/18 cover all E4.19 per-output alias folds; per-output OLS and exhaustive C(10,4) joint selection identical to E4.19"
    );
    for task in TASKS {
        let tag = task_tag(task);
        let oracle = task_oracle_terms(task);
        let cells = partition_cells(parts, task);
        let ind_alias: Vec<String> = cells
            .iter()
            .filter(|&&(_, _, s)| !s.ind_match)
            .map(|&(p, f, _)| format!("p{p:02}f{f}"))
            .collect();
        let joint_alias: Vec<String> = cells
            .iter()
            .filter(|&&(_, _, s)| !s.joint_match)
            .map(|&(p, f, _)| format!("p{p:02}f{f}"))
            .collect();
        let ind_match = cells.iter().filter(|&&(_, _, s)| s.ind_match).count();
        let joint_match = cells.iter().filter(|&&(_, _, s)| s.joint_match).count();
        println!(
            "  task={tag} oracle=[{}] cells=16 ind_match={ind_match}/16 ind_alias_folds=[{}] joint_match={joint_match}/16 joint_alias_folds=[{}]",
            format_terms(&oracle),
            ind_alias.join(","),
            joint_alias.join(","),
        );
        for &(part, fold, sel) in &cells {
            if sel.ind_match && sel.joint_match {
                continue;
            }
            let held = parts[part][fold];
            println!(
                "    alias task={tag} part={part} fold={fold} held={held:?} ind=[{}] ind_match={} ind_rank={} oracle_rank={} joint=[{}] joint_match={} joint_rank={} near_count={}",
                format_terms(&sel.ind),
                sel.ind_match,
                sel.ind_rank,
                sel.oracle_rank,
                format_terms(&sel.joint),
                sel.joint_match,
                sel.joint_rank,
                sel.near_count,
            );
        }
    }
}

#[derive(Clone, Copy)]
struct RunRow {
    task: Task,
    part: usize,
    fold: usize,
    choice: FeatureChoice,
    prior: PriorKind,
    metrics: Metrics,
}

pub(super) fn model_seed(task: Task, part: usize, fold: usize, seed: usize) -> u64 {
    let part_index = PARTITIONS
        .iter()
        .position(|&p| p == part)
        .expect("predeclared partition");
    let index = (task_index(task) * PARTITIONS.len() + part_index) * 4 + fold;
    SEED_FAMILY ^ ((index as u64) << 16) ^ ((seed as u64) * 7919 + 101)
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

fn prior_label(prior: PriorKind) -> &'static str {
    match prior {
        PriorKind::CondMode => "cp-b1-d1",
        PriorKind::CondMlp => "cn-b1-d1",
        PriorKind::Zero => "p0-b1-d1",
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Group {
    IndAlias,
    JointAlias,
    All,
}

impl Group {
    fn label(self) -> &'static str {
        match self {
            Group::IndAlias => "ind_alias",
            Group::JointAlias => "joint_alias",
            Group::All => "all",
        }
    }

    fn matches(self, sel: FoldSelection) -> bool {
        match self {
            Group::IndAlias => !sel.ind_match,
            Group::JointAlias => !sel.joint_match,
            Group::All => true,
        }
    }
}

fn collect(
    rows: &[RunRow],
    cells: &[(usize, usize, FoldSelection)],
    task: Task,
    choice: FeatureChoice,
    prior: PriorKind,
    group: Group,
) -> Vec<Metrics> {
    rows.iter()
        .filter(|r| {
            r.task == task
                && r.choice == choice
                && r.prior == prior
                && group.matches(cell_sel(cells, r.part, r.fold))
        })
        .map(|r| r.metrics)
        .collect()
}

fn print_group(
    rows: &[RunRow],
    cells: &[(usize, usize, FoldSelection)],
    task: Task,
    group: Group,
    choices: &[FeatureChoice],
) {
    let tag = task_tag(task);
    let folds = cells
        .iter()
        .filter(|&&(_, _, s)| group.matches(s))
        .count();
    if folds == 0 {
        return;
    }
    println!(
        "E4.20 model group={} task={tag}: {folds} folds x {SEEDS} seeds = {} models/config; fresh seeds 0xE4B4_*",
        group.label(),
        folds * SEEDS,
    );
    for &choice in choices {
        for prior in [PriorKind::CondMode, PriorKind::CondMlp] {
            let rows_g = collect(rows, cells, task, choice, prior, group);
            print_config(
                &format!(
                    "{tag}_{}_{}_{}",
                    group.label(),
                    choice.label(),
                    prior_label(prior)
                ),
                &rows_g,
            );
        }
    }
    for prior in [PriorKind::CondMode, PriorKind::CondMlp] {
        let oracle = collect(rows, cells, task, FeatureChoice::OracleFour, prior, group);
        if choices.contains(&FeatureChoice::SelectedInd4) {
            let ind = collect(rows, cells, task, FeatureChoice::SelectedInd4, prior, group);
            print_delta(
                &format!(
                    "{tag}_{}_selind4-oracle4_{}",
                    group.label(),
                    prior_label(prior)
                ),
                &ind,
                &oracle,
            );
        }
        if choices.contains(&FeatureChoice::SelectedJoint4) {
            let joint = collect(rows, cells, task, FeatureChoice::SelectedJoint4, prior, group);
            print_delta(
                &format!(
                    "{tag}_{}_seljoint4-oracle4_{}",
                    group.label(),
                    prior_label(prior)
                ),
                &joint,
                &oracle,
            );
        }
    }
}

pub(super) fn run_models(parts: &[[[usize; 4]; 4]]) {
    let mut rows = Vec::new();
    for task in TASKS {
        for &part in &PARTITIONS {
            for fold in 0..4 {
                let held = parts[part][fold];
                let train = train_for(&held);
                for choice in FeatureChoice::ALL {
                    let features = choice.features(task, &train);
                    let cands = two_candidates(task, features);
                    for cfg in &cands {
                        for seed in 0..SEEDS {
                            let ms = model_seed(task, part, fold, seed);
                            let mut model = Model::new(cfg.clone(), ms);
                            model.train(&train, ms ^ SHUFFLE_XOR);
                            let tag = (task_index(task) * 1000 + part * 10 + fold) as u64;
                            let metrics = evaluate(&model, &train, &held, tag, ms);
                            rows.push(RunRow {
                                task,
                                part,
                                fold,
                                choice,
                                prior: cfg.prior,
                                metrics,
                            });
                        }
                    }
                }
            }
        }
    }
    for task in TASKS {
        let cells = partition_cells(parts, task);
        let tag = task_tag(task);
        println!(
            "E4.20 alias-fold model validation task={tag}: partitions={PARTITIONS:?}; feature sets Raw, OracleFour, SelectedInd4, SelectedJoint4; cp-b1-d1/cn-b1-d1; 4 partitions x 4 folds x {SEEDS} seeds = {} models/config; 4 sets x 2 configs x {} = 512 models/task; 2 tasks = 1024 models",
            4 * 4 * SEEDS,
            4 * 4 * SEEDS,
        );
        print_group(
            &rows,
            &cells,
            task,
            Group::IndAlias,
            &FeatureChoice::ALL,
        );
        print_group(
            &rows,
            &cells,
            task,
            Group::JointAlias,
            &[
                FeatureChoice::Raw,
                FeatureChoice::OracleFour,
                FeatureChoice::SelectedJoint4,
            ],
        );
        for prior in [PriorKind::CondMode, PriorKind::CondMlp] {
            let all = |choice| collect(&rows, &cells, task, choice, prior, Group::All);
            print_delta(
                &format!("{tag}_all_selind4-oracle4_{}", prior_label(prior)),
                &all(FeatureChoice::SelectedInd4),
                &all(FeatureChoice::OracleFour),
            );
            print_delta(
                &format!("{tag}_all_seljoint4-oracle4_{}", prior_label(prior)),
                &all(FeatureChoice::SelectedJoint4),
                &all(FeatureChoice::OracleFour),
            );
        }
    }
}

pub(super) fn run() {
    let parts = random_partitions();
    print_selection_audit(&parts);
    run_models(&parts);
}

#[cfg(test)]
mod tests;
