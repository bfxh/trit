//! 逐任务 500 回合策略上的束搜索缩放基准：扫描 `(beam_width, expand)` 对同宽与宽网络
//! held-out 零失配率的影响。
//!
//! 运行：`cargo run --release -p trit-wspace --example rl_beam_scale_bench -- [heldout_tasks] [episodes] [horizon] [breaks] [seed]`
//!
//! 默认 `8 500 2 2 7`。`expand=256` 覆盖全部候选（同宽 98 个、宽 146 个），
//! 即不做预筛截断的束搜索；每任务训练 seed 与 `rl_test_time_bench` 的 500 回合预算 下标一致。

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::learned::rl::{RlConfig, RlPolicy, train_rl};
use trit_wspace::learned::rl_beam::{RlBeamConfig, plan_rl_beam};
use trit_wspace::learned::rl_suite::RlTask;
use trit_wspace::{Edit, Net, Oracle, Patch, Trit};

/// `rl_test_time_bench` 里 500 回合预算的下标（BUDGETS[4] = 500）。
const BUDGET_INDEX: usize = 4;
/// 扫描的 `(beam_width, expand)`：4×16 是 4.3 的基线，其余为 expand=256 全候选扫描。
const CONFIGS: [(usize, usize); 5] = [(4, 16), (4, 256), (8, 256), (16, 256), (32, 256)];

struct Rng(u64);
impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed.wrapping_add(0x9E37_79B9_7F4A_7C15) | 1)
    }
    fn next(&mut self) -> u64 {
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
        let layer = (rng.next() as usize) % net.depth();
        let target = &net.layers()[layer];
        let row = (rng.next() as usize) % target.rows();
        let col = (rng.next() as usize) % target.cols();
        let key = (layer, row, col);
        if used.contains(&key) {
            continue;
        }
        used.push(key);
        let current = target.trit(row, col).expect("trit");
        let to = match current {
            Trit::Pos => [Trit::Neg, Trit::Zero][(rng.next() % 2) as usize],
            Trit::Neg => [Trit::Pos, Trit::Zero][(rng.next() % 2) as usize],
            Trit::Zero => [Trit::Pos, Trit::Neg][(rng.next() % 2) as usize],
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
fn make_tasks(
    prefix: &str,
    count: usize,
    hidden: usize,
    seed_base: u64,
    breaks: usize,
) -> Vec<RlTask> {
    (0..count)
        .map(|index| {
            let seed = seed_base + index as u64;
            let correct = Net::random(&[4, hidden, 1], 100 + seed).expect("net");
            let oracle =
                Oracle::sampled_behavior(&correct, 4, 64, 0x9e37_79b9 ^ seed).expect("oracle");
            let mut rng = Rng::new(0x5eed ^ seed);
            RlTask::new(
                format!("{prefix}-{index}"),
                break_trits(&correct, &oracle, &mut rng, breaks),
                oracle,
            )
        })
        .collect()
}
fn evaluate_split(tasks: &[RlTask], episodes: usize, horizon: usize, seed: u64) -> Value {
    let mut policies: Vec<RlPolicy> = Vec::new();
    let mut train_ms = 0.0;
    for (index, task) in tasks.iter().enumerate() {
        let config = RlConfig {
            episodes,
            horizon,
            seed: seed.wrapping_add((BUDGET_INDEX * 131 + index) as u64),
            ..RlConfig::default()
        };
        let started = Instant::now();
        let (policy, _) = train_rl(&task.net, &task.oracle, &config).expect("train");
        train_ms += started.elapsed().as_secs_f64() * 1000.0;
        policies.push(policy);
    }
    let initial: Vec<usize> = tasks
        .iter()
        .map(|task| task.oracle.loss(&task.net).expect("initial"))
        .collect();
    let mut results = Vec::new();
    for &(beam_width, expand) in &CONFIGS {
        let beam = RlBeamConfig {
            horizon,
            beam_width,
            expand,
        };
        let started = Instant::now();
        let plans: Vec<_> = tasks
            .iter()
            .zip(&policies)
            .map(|(task, policy)| {
                plan_rl_beam(&task.net, &task.oracle, policy, &beam).expect("beam")
            })
            .collect();
        let plan_ms = started.elapsed().as_secs_f64() * 1000.0;
        let after: Vec<usize> = plans.iter().map(|plan| plan.plan.after_loss).collect();
        let fixed = after.iter().filter(|&&loss| loss == 0).count();
        let calls: usize = plans.iter().map(|plan| plan.oracle_calls).sum();
        results.push(json!({
            "beam_width": beam_width,
            "expand": expand,
            "fixed": fixed,
            "mean_after_loss": after.iter().sum::<usize>() as f64 / tasks.len().max(1) as f64,
            "oracle_calls": calls,
            "plan_ms": plan_ms,
            "per_task_after_loss": after,
        }));
    }
    json!({
        "initial_mean": initial.iter().sum::<usize>() as f64 / tasks.len().max(1) as f64,
        "train_ms_total": train_ms,
        "mean_train_ms": train_ms / tasks.len().max(1) as f64,
        "results": results,
    })
}
fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let heldout_tasks = arg(&args, 0, 8);
    let episodes = arg(&args, 1, 500);
    let horizon = arg(&args, 2, 2);
    let breaks = arg(&args, 3, 2);
    let seed = arg(&args, 4, 7) as u64;
    let started = Instant::now();
    let same = make_tasks("heldout-same", heldout_tasks, 8, 100, breaks);
    let wide = make_tasks("heldout-wide", heldout_tasks, 12, 200, breaks);
    let same_eval = evaluate_split(&same, episodes, horizon, seed);
    let wide_eval = evaluate_split(&wide, episodes, horizon, seed);
    let output = json!({
        "config": {
            "heldout_tasks": heldout_tasks,
            "episodes": episodes,
            "horizon": horizon,
            "breaks": breaks,
            "seed": seed,
            "budget_index": BUDGET_INDEX,
            "beam_configs": CONFIGS,
        },
        "splits": {"heldout_same": same_eval, "heldout_wide": wide_eval},
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
