//! 束搜索 RL 基准：同一套跨任务共享策略，对照贪心与不同束宽 / 预筛数的
//! held-out 失配、零失配数与 oracle 调用开销。
//!
//! 运行：`cargo run --release -p trit-wspace --example rl_beam_bench -- [train_tasks] [heldout_tasks] [episodes] [horizon] [breaks] [seed]`

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::learned::rl::{RlConfig, RlPolicy};
use trit_wspace::learned::rl_beam::{RlBeamConfig, RlBeamPlan, plan_rl_beam};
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

fn make_tasks(
    prefix: &str,
    count: usize,
    arch: &[usize],
    seed_base: u64,
    breaks: usize,
) -> Vec<RlTask> {
    (0..count)
        .map(|index| {
            let seed = seed_base + index as u64;
            let correct = Net::random(arch, 100 + seed).expect("net");
            let oracle =
                Oracle::sampled_behavior(&correct, 4, 64, 0x9e37_79b9 ^ seed).expect("oracle");
            let mut rng = Rng::new(0x5eed ^ seed);
            let broken = break_trits(&correct, &oracle, &mut rng, breaks);
            RlTask::new(format!("{prefix}-{index}"), broken, oracle)
        })
        .collect()
}

fn greedy_summary(evals: &[RlTaskEval]) -> Value {
    let fixed = evals.iter().filter(|eval| eval.fixed).count();
    let before: usize = evals.iter().map(|eval| eval.initial_loss).sum();
    let after: usize = evals.iter().map(|eval| eval.after_loss).sum();
    let count = evals.len().max(1);
    json!({
        "fixed": fixed,
        "tasks": evals.len(),
        "before_loss": before,
        "after_loss": after,
        "mean_after_loss": after as f64 / count as f64,
    })
}

fn beam_summary(plans: &[RlBeamPlan], beam: &RlBeamConfig, elapsed_ms: f64) -> Value {
    let fixed = plans.iter().filter(|plan| plan.plan.fixed()).count();
    let before: usize = plans.iter().map(|plan| plan.plan.before_loss).sum();
    let after: usize = plans.iter().map(|plan| plan.plan.after_loss).sum();
    let expanded: usize = plans.iter().map(|plan| plan.expanded).sum();
    let oracle_calls: usize = plans.iter().map(|plan| plan.oracle_calls).sum();
    let steps: usize = plans.iter().map(|plan| plan.plan.steps.len()).sum();
    let count = plans.len().max(1);
    json!({
        "beam_width": beam.beam_width,
        "expand": beam.expand,
        "fixed": fixed,
        "tasks": plans.len(),
        "before_loss": before,
        "after_loss": after,
        "mean_after_loss": after as f64 / count as f64,
        "mean_steps": steps as f64 / count as f64,
        "expanded": expanded,
        "oracle_calls": oracle_calls,
        "elapsed_ms": elapsed_ms,
    })
}

fn evaluate_beam(tasks: &[RlTask], policy: &RlPolicy, beam: &RlBeamConfig) -> Value {
    let started = Instant::now();
    let plans: Vec<RlBeamPlan> = tasks
        .iter()
        .map(|task| plan_rl_beam(&task.net, &task.oracle, policy, beam).expect("beam"))
        .collect();
    let elapsed = started.elapsed().as_secs_f64() * 1000.0;
    beam_summary(&plans, beam, elapsed)
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let train_tasks = arg(&args, 0, 8);
    let heldout_tasks = arg(&args, 1, 8);
    let episodes = arg(&args, 2, 8000);
    let horizon = arg(&args, 3, 2);
    let breaks = arg(&args, 4, 2);
    let seed = arg(&args, 5, 7) as u64;
    let started = Instant::now();
    let train = make_tasks("train", train_tasks, &[4, 8, 1], 0, breaks);
    let heldout_same = make_tasks("heldout-same", heldout_tasks, &[4, 8, 1], 100, breaks);
    let heldout_wide = make_tasks("heldout-wide", heldout_tasks, &[4, 12, 1], 200, breaks);
    let config = RlConfig {
        episodes,
        horizon,
        seed,
        ..RlConfig::default()
    };
    let timer = Instant::now();
    let (shared, _) = train_rl_suite(&train, &config).expect("train_rl_suite");
    let shared_ms = timer.elapsed().as_secs_f64() * 1000.0;
    let beams = [
        RlBeamConfig {
            horizon,
            beam_width: 2,
            expand: 4,
        },
        RlBeamConfig {
            horizon,
            beam_width: 4,
            expand: 8,
        },
        RlBeamConfig {
            horizon,
            beam_width: 4,
            expand: 16,
        },
        RlBeamConfig {
            horizon,
            beam_width: 8,
            expand: 8,
        },
    ];
    let mut splits = serde_json::Map::new();
    for (name, tasks) in [
        ("train", &train),
        ("heldout_same", &heldout_same),
        ("heldout_wide", &heldout_wide),
    ] {
        let greedy = evaluate_rl_tasks(tasks, &shared, horizon).expect("greedy");
        let beam_results: Vec<Value> = beams
            .iter()
            .map(|beam| evaluate_beam(tasks, &shared, beam))
            .collect();
        splits.insert(
            name.to_string(),
            json!({
                "greedy": greedy_summary(&greedy),
                "beams": beam_results,
            }),
        );
    }
    let output = json!({
        "config": {
            "train_tasks": train_tasks,
            "heldout_tasks": heldout_tasks,
            "episodes": episodes,
            "horizon": horizon,
            "breaks": breaks,
            "seed": seed,
            "arch_train": [4, 8, 1],
            "arch_heldout": [[4, 8, 1], [4, 12, 1]],
        },
        "shared_training_ms": shared_ms,
        "shared_policy": shared.to_json(),
        "splits": Value::Object(splits),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
