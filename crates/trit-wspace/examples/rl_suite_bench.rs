//! 跨任务 RL 基准：训练任务集共享一套 REINFORCE 策略，在未见任务与未见网络
//! 宽度上评测，并对照零策略、随机策略和逐任务测试时训练。
//!
//! 运行：`cargo run --release -p trit-wspace --example rl_suite_bench -- [train_tasks] [heldout_tasks] [episodes] [per_task_episodes]`

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::learned::FEATURE_NAMES;
use trit_wspace::learned::rl::{self, RlConfig, RlPolicy};
use trit_wspace::learned::rl_suite::{RlTask, RlTaskEval, evaluate_rl_tasks, train_rl_suite};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit};

struct Rng(u64);

impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed.wrapping_add(0x9E37_79B9_7F4A_7C15) | 1)
    }

    fn next_u64(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
}

fn arg(args: &[String], index: usize, default: usize) -> usize {
    args.get(index)
        .and_then(|raw| raw.parse().ok())
        .unwrap_or(default)
}

fn break_trits(net: &Net, oracle: &Oracle, rng: &mut Rng, count: usize) -> Net {
    let mut used = Vec::new();
    let mut edits = Vec::new();
    loop {
        let layer = (rng.next_u64() as usize) % net.depth();
        let target = &net.layers()[layer];
        let row = (rng.next_u64() as usize) % target.rows();
        let col = (rng.next_u64() as usize) % target.cols();
        let key = (layer, row, col);
        if used.contains(&key) {
            continue;
        }
        used.push(key);
        let current = target.trit(row, col).expect("trit");
        let to = match current {
            Trit::Pos => [Trit::Neg, Trit::Zero][(rng.next_u64() % 2) as usize],
            Trit::Neg => [Trit::Pos, Trit::Zero][(rng.next_u64() % 2) as usize],
            Trit::Zero => [Trit::Pos, Trit::Neg][(rng.next_u64() % 2) as usize],
        };
        edits.push(Edit::SetTrit {
            layer,
            row,
            col,
            to,
        });
        if edits.len() >= count {
            let mut trial = net.clone();
            Patch::new(edits.clone()).apply(&mut trial).expect("apply");
            if oracle.loss(&trial).expect("loss") > 0 {
                return trial;
            }
        }
    }
}

fn make_task(name: String, arch: &[usize], seed: u64, breaks: usize) -> RlTask {
    let correct = Net::random(arch, 100 + seed).expect("net");
    let oracle = Oracle::sampled_behavior(&correct, 4, 64, 0x9e37_79b9 ^ seed).expect("oracle");
    let mut rng = Rng::new(0x5eed ^ seed);
    let broken = break_trits(&correct, &oracle, &mut rng, breaks);
    RlTask::new(name, broken, oracle)
}

fn make_tasks(
    prefix: &str,
    count: usize,
    arch: &[usize],
    seed_base: u64,
    breaks: usize,
) -> Vec<RlTask> {
    (0..count)
        .map(|index| {
            make_task(
                format!("{prefix}-{index}"),
                arch,
                seed_base + index as u64,
                breaks,
            )
        })
        .collect()
}

fn zero_policy(horizon: usize) -> RlPolicy {
    RlPolicy {
        weights: vec![0.0; FEATURE_NAMES.len()],
        bias: 0.0,
        episodes: 0,
        horizon,
        lr: 0.0,
        gamma: 1.0,
        temperature: 1.0,
        entropy: 0.0,
        baseline: 0.0,
    }
}

fn random_policy(horizon: usize, seed: u64) -> RlPolicy {
    let mut rng = Rng::new(seed);
    let weights = (0..FEATURE_NAMES.len())
        .map(|_| ((rng.next_u64() >> 11) as f64 / (1u64 << 53) as f64 * 2.0 - 1.0) as f32)
        .collect();
    RlPolicy {
        weights,
        bias: 0.0,
        episodes: 0,
        horizon,
        lr: 0.0,
        gamma: 1.0,
        temperature: 1.0,
        entropy: 0.0,
        baseline: 0.0,
    }
}

fn summarize(evals: &[RlTaskEval]) -> Value {
    let fixed = evals.iter().filter(|eval| eval.fixed).count();
    let before: usize = evals.iter().map(|eval| eval.initial_loss).sum();
    let after: usize = evals.iter().map(|eval| eval.after_loss).sum();
    let steps: usize = evals.iter().map(|eval| eval.steps).sum();
    let count = evals.len().max(1);
    json!({
        "tasks": evals.len(),
        "fixed": fixed,
        "before_loss": before,
        "after_loss": after,
        "mean_after_loss": after as f64 / count as f64,
        "mean_steps": steps as f64 / count as f64,
    })
}

fn pool_summary(pool: &[Vec<RlTaskEval>]) -> Value {
    let tasks: usize = pool.iter().map(Vec::len).sum();
    let fixed: usize = pool
        .iter()
        .map(|evals| evals.iter().filter(|eval| eval.fixed).count())
        .sum();
    let before: usize = pool
        .iter()
        .flat_map(|evals| evals.iter())
        .map(|eval| eval.initial_loss)
        .sum();
    let after: usize = pool
        .iter()
        .flat_map(|evals| evals.iter())
        .map(|eval| eval.after_loss)
        .sum();
    let count = tasks.max(1);
    json!({
        "tasks": tasks,
        "fixed": fixed,
        "before_loss": before,
        "after_loss": after,
        "mean_after_loss": after as f64 / count as f64,
        "policies": pool.len(),
    })
}

fn per_task_evals(tasks: &[RlTask], episodes: usize, horizon: usize) -> (Vec<RlTaskEval>, f64) {
    let started = Instant::now();
    let mut evals = Vec::with_capacity(tasks.len());
    for (index, task) in tasks.iter().enumerate() {
        let config = RlConfig {
            episodes,
            horizon,
            seed: 7 + index as u64,
            ..RlConfig::default()
        };
        let (_, report) = rl::train_rl(&task.net, &task.oracle, &config).expect("train_rl");
        let plan = report.greedy_after;
        evals.push(RlTaskEval {
            name: task.name.clone(),
            initial_loss: report.initial_loss,
            after_loss: plan.after_loss,
            fixed: plan.fixed(),
            steps: plan.steps.len(),
        });
    }
    (evals, started.elapsed().as_secs_f64() * 1000.0)
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let train_tasks = arg(&args, 0, 8);
    let heldout_tasks = arg(&args, 1, 8);
    let episodes = arg(&args, 2, 8000);
    let per_task_episodes = arg(&args, 3, 2000);
    let horizon = arg(&args, 4, 2);
    let breaks = arg(&args, 5, 2);
    let seed = arg(&args, 6, 7);
    let started = Instant::now();
    let train = make_tasks("train", train_tasks, &[4, 8, 1], 0, breaks);
    let heldout_same = make_tasks("heldout-same", heldout_tasks, &[4, 8, 1], 100, breaks);
    let heldout_wide = make_tasks("heldout-wide", heldout_tasks, &[4, 12, 1], 200, breaks);

    let config = RlConfig {
        episodes,
        horizon,
        seed: seed as u64,
        ..RlConfig::default()
    };
    let timer = Instant::now();
    let (shared, suite_report) = train_rl_suite(&train, &config).expect("train_rl_suite");
    let shared_ms = timer.elapsed().as_secs_f64() * 1000.0;
    let mut splits = Vec::new();
    for (name, tasks) in [
        ("train", &train),
        ("heldout_same", &heldout_same),
        ("heldout_wide", &heldout_wide),
    ] {
        let zero = evaluate_rl_tasks(tasks, &zero_policy(horizon), horizon).expect("zero");
        let mut random_pool = Vec::new();
        for seed in 0..5u64 {
            random_pool.push(
                evaluate_rl_tasks(tasks, &random_policy(horizon, 0xa11ce + seed), horizon)
                    .expect("random"),
            );
        }
        let shared_eval = evaluate_rl_tasks(tasks, &shared, horizon).expect("shared");
        let (per_task, per_task_ms) = if name == "train" {
            (Vec::new(), 0.0)
        } else {
            per_task_evals(tasks, per_task_episodes, horizon)
        };
        let mut split = json!({
            "zero": summarize(&zero),
            "random": pool_summary(&random_pool),
            "shared": summarize(&shared_eval),
            "shared_evals": shared_eval.iter().map(RlTaskEval::to_json).collect::<Vec<_>>(),
        });
        if !per_task.is_empty() {
            split["per_task"] = summarize(&per_task);
            split["per_task_ms"] = json!(per_task_ms);
            split["per_task_evals"] =
                json!(per_task.iter().map(RlTaskEval::to_json).collect::<Vec<_>>());
        }
        splits.push((name, split));
    }
    let mut splits_map = serde_json::Map::new();
    for (name, value) in splits {
        splits_map.insert(name.to_string(), value);
    }
    let output = json!({
        "config": {
            "train_tasks": train_tasks,
            "heldout_tasks": heldout_tasks,
            "episodes": episodes,
            "per_task_episodes": per_task_episodes,
            "horizon": horizon,
            "breaks": breaks,
            "seed": seed,
            "arch_train": [4, 8, 1],
            "arch_heldout": [[4, 8, 1], [4, 12, 1]],
        },
        "shared_training_ms": shared_ms,
        "suite_report": suite_report.to_json(),
        "shared_policy": shared.to_json(),
        "splits": Value::Object(splits_map),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
