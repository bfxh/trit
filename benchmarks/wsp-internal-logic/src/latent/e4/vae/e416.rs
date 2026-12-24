//! E4.16：fold 划分敏感性审计——解除 `tri123` 的陪集别名。
//!
//! E4.15 在固定 4 fold（互补对陪集）上发现 `Cubic123` 的 12 条件训练折落入使
//! `c1c2c3` 与 Raw 仿射列空间重合的陪集（fold alias）：outer/nested 都按并列规则
//! 选 `raw`，设计秩保持 5（全 16 条件为 6），给 oracle 特征 held recon 仍仅
//! `0.012–0.018`。本实验只改折划分，不改目标、特征、选择器或模型：
//!
//! 1. 比较 4 种 4-fold 划分：`p0_coset`（E4.15 原划分，互补对陪集）、`p1_highblock`
//!    （按高两位连续分块）、`p2_lowstride`（按低两位跨步分组）与 `p3_mixed`（显式
//!    非陪集混合划分），对四个三次目标审计 outer OLS 与 12 留一条件 nested LOCO
//!    选择、选中/ Raw / Oracle 设计秩与 inner 票数。
//! 2. 对 `Cubic123` 在四种划分下各跑 `Raw` 与 `Oracle`（`Features::TripleTerm(3)`）
//!    × `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed = 16 模型/配置，使用按划分隔离的
//!    新 fresh 种子家族 `0xE4B0_*`；四种划分共 256 模型。
//!
//! 目标不是证明 `tri123` 一般可学，而是检验 E4.15 的失败是否由折划分几何而非
//! 目标或选择器本身造成：若换到训练折设计秩 6 的划分后 oracle 特征 held 指标恢复，
//! 则 fold alias 是可辨识性问题，必须和特征选择一并报告。

use super::data::{CONDITIONS, FOLDS, SEEDS};
use super::e412::spec::task_tag;
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, evaluate, feature_dim,
    print_config, print_delta,
};
use super::e414::{design, matrix_rank};
use super::e415::{
    DICT_LEN, TASKS, dict_tag, nested_selection, select_candidates, task_oracle_features, task_term,
};

pub(super) const PARTITION_TAGS: [&str; 4] =
    ["p0_coset", "p1_highblock", "p2_lowstride", "p3_mixed"];
pub(super) const PARTITIONS: [[[usize; 4]; 4]; 4] = [
    FOLDS,
    [[0, 1, 2, 3], [4, 5, 6, 7], [8, 9, 10, 11], [12, 13, 14, 15]],
    [[0, 4, 8, 12], [1, 5, 9, 13], [2, 6, 10, 14], [3, 7, 11, 15]],
    [[0, 1, 2, 14], [3, 4, 8, 12], [5, 6, 9, 15], [7, 10, 11, 13]],
];

pub(super) fn train_for(held: &[usize; 4]) -> Vec<usize> {
    (0..CONDITIONS).filter(|c| !held.contains(c)).collect()
}

pub(super) fn part_seed(part: usize, fold: usize, seed: usize) -> u64 {
    0xE4B0_0000 ^ (((part * FOLDS.len() + fold) as u64) << 16) ^ ((seed as u64) * 7919 + 101)
}

fn compact_tags(indices: &[usize]) -> String {
    match indices.first() {
        Some(&first) if indices.iter().all(|&i| i == first) => {
            format!("{}x{}", dict_tag(first), indices.len())
        }
        _ => indices
            .iter()
            .map(|&i| dict_tag(i))
            .collect::<Vec<_>>()
            .join("/"),
    }
}

fn compact_ranks(ranks: &[usize]) -> String {
    ranks
        .iter()
        .map(usize::to_string)
        .collect::<Vec<_>>()
        .join("/")
}

fn print_selection_audit() {
    let all: Vec<usize> = (0..CONDITIONS).collect();
    for (pi, folds) in PARTITIONS.iter().enumerate() {
        println!(
            "E4.16 fold partition={} folds={folds:?}",
            PARTITION_TAGS[pi]
        );
        for task in TASKS {
            let oracle = task_oracle_features(task);
            let full16_rank = matrix_rank(&design(oracle, &all));
            let mut outer = Vec::new();
            let mut nested = Vec::new();
            let mut ranks = Vec::new();
            let mut raw_ranks = Vec::new();
            let mut oracle_ranks = Vec::new();
            let mut sse = Vec::new();
            let mut runner = Vec::new();
            let mut votes = [0usize; DICT_LEN];
            for held in folds {
                let train = train_for(held);
                let sel = select_candidates(task, &train);
                let nes = nested_selection(task, &train);
                for (total, votes) in votes.iter_mut().zip(&nes.votes) {
                    *total += votes;
                }
                outer.push(sel.chosen);
                nested.push(nes.chosen);
                ranks.push(sel.rank);
                raw_ranks.push(matrix_rank(&design(Features::Raw, &train)));
                oracle_ranks.push(matrix_rank(&design(oracle, &train)));
                sse.push(sel.sse);
                runner.push(sel.runner_sse);
            }
            let oracle_idx = 7 + task_term(task);
            let outer_oracle = outer.iter().all(|&i| i == oracle_idx);
            let nested_match = nested == outer;
            let sse_max = sse.iter().copied().fold(0.0f64, f64::max);
            let runner_min = runner.iter().copied().fold(f64::INFINITY, f64::min);
            let votes_tags: Vec<String> = (0..DICT_LEN)
                .filter(|&i| votes[i] > 0)
                .map(|i| format!("{}x{}", dict_tag(i), votes[i]))
                .collect();
            println!(
                "  task={} outer={} nested={} ranks={} raw_ranks={} oracle_ranks={} full16_rank={full16_rank} outer_sse_max={sse_max:.3e} runner_sse_min={runner_min:.3e} inner_votes=[{}] outer_match_oracle={outer_oracle} nested_match_outer={nested_match}",
                task_tag(task),
                compact_tags(&outer),
                compact_tags(&nested),
                compact_ranks(&ranks),
                compact_ranks(&raw_ranks),
                compact_ranks(&oracle_ranks),
                votes_tags.join(","),
            );
        }
    }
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

fn run_partition_set(
    part: usize,
    task: Task,
    features: Features,
) -> (Vec<Config>, Vec<Vec<Metrics>>) {
    let cands = two_candidates(task, features);
    let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); cands.len()];
    for (ci, cfg) in cands.iter().enumerate() {
        for (fi, held) in PARTITIONS[part].iter().enumerate() {
            let train = train_for(held);
            for seed in 0..SEEDS {
                let ms = part_seed(part, fi, seed);
                let mut model = Model::new(cfg.clone(), ms);
                model.train(&train, ms ^ 0xE4B0_0F01);
                rows[ci].push(evaluate(
                    &model,
                    &train,
                    held,
                    (part * FOLDS.len() + fi) as u64,
                    ms,
                ));
            }
        }
    }
    (cands, rows)
}

fn print_partition_set(
    part: usize,
    task: Task,
    label: &str,
    features: Features,
    cands: &[Config],
    rows: &[Vec<Metrics>],
) {
    println!(
        "E4.16 partition={} task={} feature_set={label} ({} dims) fresh-family 0xE4B0_*: 4 folds x {SEEDS} seeds = {} models/config",
        PARTITION_TAGS[part],
        task_tag(task),
        feature_dim(features),
        SEEDS * FOLDS.len()
    );
    for (ci, cfg) in cands.iter().enumerate() {
        print_config(&cfg.name, &rows[ci]);
    }
}

pub(super) fn run() {
    println!(
        "E4.16 fold-partition sensitivity of cubic feature identifiability: 4 balanced partitions (p0_coset/p1_highblock/p2_lowstride/p3_mixed) x four cubic targets; outer OLS/nested LOCO selection on 11-candidate dictionary; Cubic123 model comparison Raw vs Oracle(c1c2c3) x cp-b1-d1/cn-b1-d1 x 4 folds x {SEEDS} seeds = 16 models/config, 4 partitions x 2 feature sets x 2 configs = 256 models (fresh seeds 0xE4B0_*)"
    );
    print_selection_audit();
    let task = Task::Cubic123;
    let oracle = task_oracle_features(task);
    for pi in 0..PARTITIONS.len() {
        let (raw_cands, raw_rows) = run_partition_set(pi, task, Features::Raw);
        print_partition_set(pi, task, "Raw", Features::Raw, &raw_cands, &raw_rows);
        let (or_cands, or_rows) = run_partition_set(pi, task, oracle);
        print_partition_set(pi, task, "Oracle", oracle, &or_cands, &or_rows);
        let raw_cn = config_index(&raw_cands, PriorKind::CondMlp);
        let raw_cp = config_index(&raw_cands, PriorKind::CondMode);
        let or_cn = config_index(&or_cands, PriorKind::CondMlp);
        let or_cp = config_index(&or_cands, PriorKind::CondMode);
        let prefix = PARTITION_TAGS[pi];
        print_delta(
            &format!("{prefix}_raw_cn_d1-cp_d1"),
            &raw_rows[raw_cn],
            &raw_rows[raw_cp],
        );
        print_delta(
            &format!("{prefix}_oracle_cn_d1-cp_d1"),
            &or_rows[or_cn],
            &or_rows[or_cp],
        );
        print_delta(
            &format!("{prefix}_oracle_cp-raw_cp"),
            &or_rows[or_cp],
            &raw_rows[raw_cp],
        );
        print_delta(
            &format!("{prefix}_oracle_cn-raw_cn"),
            &or_rows[or_cn],
            &raw_rows[raw_cn],
        );
    }
}

#[cfg(test)]
mod tests;
