//! 共享策略 + 全候选预筛束搜索基准：检验跨任务共享策略配合 `expand=256`（覆盖全部候选）与
//! 不同束宽时，能否在未见同宽/宽网络上达到零失配，从而不再需要逐任务测试时训练。
//!
//! 运行：`cargo run --release -p trit-wspace --example rl_shared_full_bench -- [heldout_tasks] [episodes] [horizon] [breaks] [seed]`
//!
//! 默认 `8 8000 2 2 7`。共享策略在 8 个 4→8→1 训练任务上训练 `episodes` 回合后，
//! 直接用于 held-out 4→8→1（同宽）与 4→12→1（宽）任务；`expand=256` 覆盖全部候选
//! （同宽 98 个、宽 146 个），即不做预筛截断的束搜索。

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::learned::rl::{RlConfig, RlPolicy};
use trit_wspace::learned::rl_beam::{RlBeamConfig, plan_rl_beam};
use trit_wspace::learned::rl_suite::{RlTask, train_rl_suite};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit};

/// 扫描的 `(beam_width, expand)`：4×16 是 4.2 基线，其余为 `expand=256` 全候选扫描。
const CONFIGS: [(usize, usize); 6] = [(4, 16), (4, 256), (8, 256), (16, 256), (32, 256), (64, 256)];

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
fn evaluate_split(tasks: &[RlTask], policy: &RlPolicy, horizon: usize) -> Value {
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
            .map(|task| plan_rl_beam(&task.net, &task.oracle, policy, &beam).expect("beam"))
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
        "results": results,
    })
}
fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let heldout_tasks = arg(&args, 0, 8);
    let episodes = arg(&args, 1, 8000);
    let horizon = arg(&args, 2, 2);
    let breaks = arg(&args, 3, 2);
    let seed = arg(&args, 4, 7) as u64;
    let started = Instant::now();
    let train = make_tasks("train", 8, 8, 0, breaks);
    let same = make_tasks("heldout-same", heldout_tasks, 8, 100, breaks);
    let wide = make_tasks("heldout-wide", heldout_tasks, 12, 200, breaks);
    let config = RlConfig {
        episodes,
        horizon,
        seed,
        ..RlConfig::default()
    };
    let timer = Instant::now();
    let (shared, _) = train_rl_suite(&train, &config).expect("shared");
    let train_ms = timer.elapsed().as_secs_f64() * 1000.0;
    let output = json!({
        "config": {
            "heldout_tasks": heldout_tasks,
            "episodes": episodes,
            "horizon": horizon,
            "breaks": breaks,
            "seed": seed,
            "beam_configs": CONFIGS,
        },
        "shared_training_ms": train_ms,
        "splits": {
            "heldout_same": evaluate_split(&same, &shared, horizon),
            "heldout_wide": evaluate_split(&wide, &shared, horizon),
        },
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
