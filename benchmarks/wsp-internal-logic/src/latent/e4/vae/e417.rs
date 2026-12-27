//! E4.17：折划分随机化、inner 并列归因与 `p2_lowstride` epoch 诊断。
//!
//! E4.16 只比较 4 种人工指定划分，且 `p3_mixed` 的 inner 票数有分裂、`p2_lowstride`
//! 上 Oracle `CondMlp` 五项显著低于线性 `CondMode`。本实验：
//! 1. 用固定 LCG + Fisher–Yates 生成 32 个互异平衡 4-fold 划分（`0xE417_*`），对四个
//!    三次目标跑 outer OLS 与 12 留一条件 nested LOCO 选择，统计 outer/nested 命中率、
//!    设计秩、inner 票分裂与 inner 单条件并列，并打印全部 outer 失败 fold 的并列候选。
//! 2. 对 `p3_mixed` 的 48 个 inner fold/任务逐个报告近零并列候选，量化分裂票来源。
//! 3. 模型验证 4 个预声明随机划分（索引 0–3）上 `Cubic123` 的 Raw/Oracle ×
//!    `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed = 256 模型（fresh `0xE4B1_*`），并给出跨
//!    划分 pooled 读数；另在 `p2_lowstride` 的 Oracle 特征上把训练轮数从 800 延到
//!    1600/3200（同 E4.16 种子），检验 Oracle `CondMlp` 掉点是优化不足还是划分交互。

use std::collections::HashSet;

use super::data::{CONDITIONS, FOLDS, SEEDS};
use super::e412::spec::task_tag;
use super::e412::{
    Config, Features, Metrics, Model, PriorKind, Task, candidates_for, evaluate, feature_dim,
    print_config, print_delta,
};
use super::e414::{design, matrix_rank};
use super::e415::{
    DICT_LEN, TASKS, candidate_scores, dict_features, dict_tag, nested_selection,
    pick_earliest_min, select_candidates, task_oracle_features, task_term,
};
use super::e416::{PARTITIONS as E416_PARTITIONS, part_seed, train_for};

pub(super) const RANDOM_PARTITIONS: usize = 32;
pub(super) const MODEL_PARTITIONS: [usize; 4] = [0, 1, 2, 3];
const EPOCH_PROBES: [usize; 3] = [800, 1600, 3200];
const RNG_SEED: u64 = 0xE417_0000_0001;
const SEED_FAMILY: u64 = 0xE4B1_0000;
const SHUFFLE_XOR: u64 = 0xE4B1_0F01;

fn next_u64(state: &mut u64) -> u64 {
    *state = state
        .wrapping_mul(6364136223846793005)
        .wrapping_add(1442695040888963407);
    *state >> 11
}

pub(super) fn random_partitions() -> Vec<[[usize; 4]; 4]> {
    let mut state = RNG_SEED;
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    while out.len() < RANDOM_PARTITIONS {
        let mut order = [0usize; CONDITIONS];
        for (i, v) in order.iter_mut().enumerate() {
            *v = i;
        }
        for i in (1..CONDITIONS).rev() {
            let j = (next_u64(&mut state) % (i + 1) as u64) as usize;
            order.swap(i, j);
        }
        let mut part = [[0usize; 4]; 4];
        for (g, group) in part.iter_mut().enumerate() {
            group.copy_from_slice(&order[g * 4..(g + 1) * 4]);
            group.sort_unstable();
        }
        part.sort_unstable();
        if seen.insert(part) {
            out.push(part);
        }
    }
    out
}

fn model_seed(part: usize, fold: usize, seed: usize) -> u64 {
    SEED_FAMILY ^ (((part * FOLDS.len() + fold) as u64) << 16) ^ ((seed as u64) * 7919 + 101)
}

fn tags_of(indices: &[usize]) -> String {
    indices
        .iter()
        .map(|&i| dict_tag(i))
        .collect::<Vec<_>>()
        .join("+")
}

/// 返回 `[outer_ok, nested_ok, nested_eq_outer, split_vote_outer, near_tie_inner, inner_ok,
/// chosen_rank6, oracle_rank6]`，统计 32 个随机划分 × 4 fold / 12 inner fold。
pub(super) fn audit_counts(task: Task) -> [usize; 8] {
    let oracle = task_oracle_features(task);
    let oracle_idx = 7 + task_term(task);
    let mut c = [0usize; 8];
    for part in random_partitions() {
        for held in &part {
            let train = train_for(held);
            let selection = select_candidates(task, &train);
            let nested = nested_selection(task, &train);
            c[0] += usize::from(selection.chosen == oracle_idx);
            c[1] += usize::from(nested.chosen == oracle_idx);
            c[2] += usize::from(nested.chosen == selection.chosen);
            c[3] += usize::from(nested.votes.iter().filter(|&&v| v > 0).count() > 1);
            for &inner_held in &train {
                let inner_train: Vec<usize> =
                    train.iter().copied().filter(|&x| x != inner_held).collect();
                let scores = candidate_scores(task, &inner_train);
                let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
                let near = scores.iter().filter(|&&v| v <= min + 1e-18).count();
                c[4] += usize::from(near > 1);
                c[5] += usize::from(pick_earliest_min(&scores) == oracle_idx);
            }
            c[6] += usize::from(matrix_rank(&design(dict_features(selection.chosen), &train)) == 6);
            c[7] += usize::from(matrix_rank(&design(oracle, &train)) == 6);
        }
    }
    c
}

pub(super) fn print_random_audit() {
    println!(
        "E4.17 randomized balanced 4-fold partitions: {RANDOM_PARTITIONS} unique LCG/Fisher-Yates partitions (seed 0xE417_*), each task 32*4=128 outer folds and 128*12=1536 inner folds; candidate dictionary/selector unchanged from E4.15"
    );
    for task in TASKS {
        let c = audit_counts(task);
        let alias = 128 - c[0];
        println!(
            "task={} outer_ok={}/128 nested_ok={}/128 nested_eq_outer={}/128 chosen_rank6={}/128 oracle_rank6={}/128 split_vote_outer={}/128 inner_ok={}/1536 near_tie_inner={}/1536 alias_folds={}",
            task_tag(task),
            c[0],
            c[1],
            c[2],
            c[6],
            c[7],
            c[3],
            c[5],
            c[4],
            alias
        );
    }
    let parts = random_partitions();
    for task in TASKS {
        let oracle = task_oracle_features(task);
        let oracle_idx = 7 + task_term(task);
        for (pi, part) in parts.iter().enumerate() {
            for (fi, held) in part.iter().enumerate() {
                let train = train_for(held);
                let selection = select_candidates(task, &train);
                if selection.chosen == oracle_idx {
                    continue;
                }
                let scores = candidate_scores(task, &train);
                let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
                let near: Vec<usize> = (0..DICT_LEN)
                    .filter(|&i| scores[i] <= min + 1e-18)
                    .collect();
                let nested = nested_selection(task, &train);
                println!(
                    "  alias task={} part={pi} fold={fi} held={held:?} picked={} near=[{}] chosen_rank={} raw_rank={} oracle_rank={} nested={} inner_votes=[{}]",
                    task_tag(task),
                    dict_tag(selection.chosen),
                    tags_of(&near),
                    matrix_rank(&design(dict_features(selection.chosen), &train)),
                    matrix_rank(&design(Features::Raw, &train)),
                    matrix_rank(&design(oracle, &train)),
                    dict_tag(nested.chosen),
                    (0..DICT_LEN)
                        .filter(|&i| nested.votes[i] > 0)
                        .map(|i| format!("{}x{}", dict_tag(i), nested.votes[i]))
                        .collect::<Vec<_>>()
                        .join(",")
                );
            }
        }
    }
}

pub(super) fn print_p3_inner_diagnosis() {
    println!(
        "E4.17 p3_mixed inner-fold near-tie diagnosis (48 inner folds/task, tie tolerance 1e-18):"
    );
    for task in TASKS {
        let mut split = 0usize;
        for (fi, held) in E416_PARTITIONS[3].iter().enumerate() {
            let train = train_for(held);
            for &inner_held in &train {
                let inner_train: Vec<usize> =
                    train.iter().copied().filter(|&x| x != inner_held).collect();
                let scores = candidate_scores(task, &inner_train);
                let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
                let near: Vec<usize> = (0..DICT_LEN)
                    .filter(|&i| scores[i] <= min + 1e-18)
                    .collect();
                if near.len() > 1 {
                    split += 1;
                    let near_text = if near.len() == DICT_LEN {
                        "all11".to_string()
                    } else {
                        tags_of(&near)
                    };
                    println!(
                        "  task={} outer={fi} inner_held={inner_held} picked={} near={near_text} near_count={}",
                        task_tag(task),
                        dict_tag(pick_earliest_min(&scores)),
                        near.len()
                    );
                }
            }
        }
        println!("  task={} near_tie_inner_folds={split}/48", task_tag(task));
    }
}

fn two_configs(task: Task, features: Features) -> Vec<Config> {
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

fn run_partition(
    part: usize,
    folds: &[[usize; 4]; 4],
    task: Task,
    features: Features,
) -> (Vec<Config>, Vec<Vec<Metrics>>) {
    let cands = two_configs(task, features);
    let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); cands.len()];
    for (ci, cfg) in cands.iter().enumerate() {
        for (fi, held) in folds.iter().enumerate() {
            let train = train_for(held);
            for seed in 0..SEEDS {
                let ms = model_seed(part, fi, seed);
                let mut model = Model::new(cfg.clone(), ms);
                model.train(&train, ms ^ SHUFFLE_XOR);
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

pub(super) fn run_models() {
    let parts = random_partitions();
    let task = Task::Cubic123;
    let oracle = task_oracle_features(task);
    println!(
        "E4.17 model validation on {} predeclared random partition indices {:?}: task=cubic123, Raw vs Oracle(c1c2c3), cp-b1-d1/cn-b1-d1, 4 folds x {SEEDS} seeds = 16 models/config per partition, {SEEDS}*4*{} = 64 models/config pooled; fresh seeds 0xE4B1_*",
        MODEL_PARTITIONS.len(),
        MODEL_PARTITIONS,
        MODEL_PARTITIONS.len()
    );
    let mut pooled_raw: Vec<Vec<Metrics>> = vec![Vec::new(); 2];
    let mut pooled_or: Vec<Vec<Metrics>> = vec![Vec::new(); 2];
    let mut raw_cands_pooled = Vec::new();
    let mut or_cands_pooled = Vec::new();
    for &part in &MODEL_PARTITIONS {
        let folds = &parts[part];
        let (raw_cands, raw_rows) = run_partition(part, folds, task, Features::Raw);
        println!(
            "E4.17 model part={part:02} folds={folds:?} task=cubic123 feature_set=Raw ({} dims) 4 folds x {SEEDS} seeds = 16 models/config",
            feature_dim(Features::Raw)
        );
        for (ci, cfg) in raw_cands.iter().enumerate() {
            print_config(&format!("p{part:02}_{}", cfg.name), &raw_rows[ci]);
            pooled_raw[ci].extend(raw_rows[ci].iter().copied());
        }
        raw_cands_pooled = raw_cands.clone();
        let (or_cands, or_rows) = run_partition(part, folds, task, oracle);
        println!(
            "E4.17 model part={part:02} task=cubic123 feature_set=Oracle ({} dims) 4 folds x {SEEDS} seeds = 16 models/config",
            feature_dim(oracle)
        );
        for (ci, cfg) in or_cands.iter().enumerate() {
            print_config(&format!("p{part:02}_{}", cfg.name), &or_rows[ci]);
            pooled_or[ci].extend(or_rows[ci].iter().copied());
        }
        or_cands_pooled = or_cands.clone();
        let raw_cp = config_index(&raw_cands, PriorKind::CondMode);
        let raw_cn = config_index(&raw_cands, PriorKind::CondMlp);
        let or_cp = config_index(&or_cands, PriorKind::CondMode);
        let or_cn = config_index(&or_cands, PriorKind::CondMlp);
        let p = format!("p{part:02}");
        print_delta(
            &format!("{p}_raw_cn-cp"),
            &raw_rows[raw_cn],
            &raw_rows[raw_cp],
        );
        print_delta(
            &format!("{p}_oracle_cn-cp"),
            &or_rows[or_cn],
            &or_rows[or_cp],
        );
        print_delta(
            &format!("{p}_oracle_cp-raw_cp"),
            &or_rows[or_cp],
            &raw_rows[raw_cp],
        );
        print_delta(
            &format!("{p}_oracle_cn-raw_cn"),
            &or_rows[or_cn],
            &raw_rows[raw_cn],
        );
    }
    println!(
        "E4.17 pooled across {} random partitions: 4 partitions x 16 models/config = 64 models/config (descriptive t-CI across pooled runs)",
        MODEL_PARTITIONS.len()
    );
    for (ci, cfg) in raw_cands_pooled.iter().enumerate() {
        print_config(&format!("pooled_{}", cfg.name), &pooled_raw[ci]);
    }
    for (ci, cfg) in or_cands_pooled.iter().enumerate() {
        print_config(&format!("pooled_{}", cfg.name), &pooled_or[ci]);
    }
    let raw_cp = config_index(&raw_cands_pooled, PriorKind::CondMode);
    let raw_cn = config_index(&raw_cands_pooled, PriorKind::CondMlp);
    let or_cp = config_index(&or_cands_pooled, PriorKind::CondMode);
    let or_cn = config_index(&or_cands_pooled, PriorKind::CondMlp);
    print_delta("pooled_raw_cn-cp", &pooled_raw[raw_cn], &pooled_raw[raw_cp]);
    print_delta("pooled_oracle_cn-cp", &pooled_or[or_cn], &pooled_or[or_cp]);
    print_delta(
        "pooled_oracle_cp-raw_cp",
        &pooled_or[or_cp],
        &pooled_raw[raw_cp],
    );
    print_delta(
        "pooled_oracle_cn-raw_cn",
        &pooled_or[or_cn],
        &pooled_raw[raw_cn],
    );
}

pub(super) fn run_p2_epoch_probe() {
    let task = Task::Cubic123;
    let oracle = task_oracle_features(task);
    let cands = two_configs(task, oracle);
    assert_eq!(cands[0].prior, PriorKind::CondMode);
    assert_eq!(cands[1].prior, PriorKind::CondMlp);
    println!(
        "E4.17 p2_lowstride epoch diagnostic: task=cubic123 feature_set=Oracle, cp-b1-d1 vs cn-b1-d1, folds={:?}, 4 folds x {SEEDS} seeds = 16 models/config/epoch; training epochs {:?}, E4.16 seeds 0xE4B0_* reused for paired comparison",
        E416_PARTITIONS[2], EPOCH_PROBES
    );
    let folds = &E416_PARTITIONS[2];
    let mut all_rows: Vec<Vec<Vec<Metrics>>> = Vec::new();
    for &epochs in &EPOCH_PROBES {
        println!("E4.17 p2_lowstride epochs={epochs}");
        let mut rows: Vec<Vec<Metrics>> = vec![Vec::new(); 2];
        for (ci, cfg) in cands.iter().enumerate() {
            for (fi, held) in folds.iter().enumerate() {
                let train = train_for(held);
                for seed in 0..SEEDS {
                    let ms = part_seed(2, fi, seed);
                    let mut model = Model::new(cfg.clone(), ms);
                    model.train_epochs(&train, ms ^ 0xE4B0_0F01, epochs);
                    rows[ci].push(evaluate(
                        &model,
                        &train,
                        held,
                        (2 * FOLDS.len() + fi) as u64,
                        ms,
                    ));
                }
            }
        }
        for (ci, cfg) in cands.iter().enumerate() {
            print_config(&format!("p2_e{epochs}_{}", cfg.name), &rows[ci]);
        }
        print_delta(&format!("p2_e{epochs}_cn-cp"), &rows[1], &rows[0]);
        all_rows.push(rows);
    }
    for (ei, &epochs) in EPOCH_PROBES.iter().enumerate().skip(1) {
        print_delta(
            &format!("p2_cp_e{epochs}-e800"),
            &all_rows[ei][0],
            &all_rows[0][0],
        );
        print_delta(
            &format!("p2_cn_e{epochs}-e800"),
            &all_rows[ei][1],
            &all_rows[0][1],
        );
    }
}

pub(super) fn run() {
    print_random_audit();
    print_p3_inner_diagnosis();
    run_models();
    run_p2_epoch_probe();
}

#[cfg(test)]
mod tests;
