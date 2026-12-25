//! 逐任务测试时训练 + 束搜索基准：对照共享策略束搜索，扫描每任务训练回合数预算。
//!
//! 运行：`cargo run --release -p trit-wspace --example rl_test_time_bench -- [heldout_tasks] [shared_episodes] [horizon] [breaks] [seed]`

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::learned::rl::{RlConfig, RlPolicy, plan_rl};
use trit_wspace::learned::rl_beam::{RlBeamConfig, plan_rl_beam};
use trit_wspace::learned::rl_suite::{RlTask, train_rl_suite};
use trit_wspace::learned::rl_test_time::train_and_plan_rl_beam;
use trit_wspace::{Edit, Net, Oracle, Patch, Trit};

const BUDGETS: [usize; 6] = [25, 50, 100, 200, 500, 2000];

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
fn eval_policy(task: &RlTask, policy: &RlPolicy, beam: &RlBeamConfig) -> Value {
    let greedy = plan_rl(&task.net, &task.oracle, policy, beam.horizon).expect("greedy");
    let plan = plan_rl_beam(&task.net, &task.oracle, policy, beam).expect("beam");
    json!({
        "greedy": greedy.after_loss,
        "greedy_fixed": greedy.fixed(),
        "beam": plan.plan.after_loss,
        "beam_fixed": plan.plan.fixed(),
        "oracle_calls": plan.oracle_calls,
    })
}
fn aggregate(items: &[Value]) -> Value {
    let tasks = items.len().max(1);
    let fixed = |field: &str| {
        items
            .iter()
            .filter(|v| v[field].as_bool().unwrap_or(false))
            .count()
    };
    let mean = |field: &str| {
        items
            .iter()
            .map(|v| v[field].as_f64().unwrap_or(0.0))
            .sum::<f64>()
            / tasks as f64
    };
    json!({
        "greedy_fixed": fixed("greedy_fixed"),
        "beam_fixed": fixed("beam_fixed"),
        "greedy_mean": mean("greedy"),
        "beam_mean": mean("beam"),
    })
}
fn evaluate_split(
    tasks: &[RlTask],
    shared: &RlPolicy,
    config: &RlConfig,
    beam: &RlBeamConfig,
    seed: u64,
) -> Value {
    let mut rows = Vec::new();
    for (index, task) in tasks.iter().enumerate() {
        let shared_eval = eval_policy(task, shared, beam);
        let mut adapts = Vec::new();
        for (budget_index, &episodes) in BUDGETS.iter().enumerate() {
            let started = Instant::now();
            let cfg = RlConfig {
                episodes,
                horizon: config.horizon,
                seed: seed.wrapping_add((budget_index * 131 + index) as u64),
                ..RlConfig::default()
            };
            let (_, report, plan) = train_and_plan_rl_beam(&task.net, &task.oracle, &cfg, beam)
                .expect("test-time beam");
            let plan_ms = started.elapsed().as_secs_f64() * 1000.0;
            adapts.push(json!({
                "greedy": report.greedy_after.after_loss,
                "greedy_fixed": report.greedy_after.fixed(),
                "beam": plan.plan.after_loss,
                "beam_fixed": plan.plan.fixed(),
                "oracle_calls": plan.oracle_calls,
                "episodes": episodes,
                "plan_ms": plan_ms,
            }));
        }
        rows.push(json!({"name": task.name, "shared": shared_eval, "per_task": adapts}));
    }
    let shared_items: Vec<Value> = rows.iter().map(|row| row["shared"].clone()).collect();
    let mut summary = serde_json::Map::new();
    summary.insert("shared".into(), aggregate(&shared_items));
    for (budget_index, &episodes) in BUDGETS.iter().enumerate() {
        let items: Vec<Value> = rows
            .iter()
            .map(|row| row["per_task"][budget_index].clone())
            .collect();
        let mut entry = aggregate(&items).as_object().expect("object").clone();
        entry.insert("episodes".into(), json!(episodes));
        let ms: f64 = items
            .iter()
            .map(|v| v["plan_ms"].as_f64().unwrap_or(0.0))
            .sum();
        entry.insert("mean_plan_ms".into(), json!(ms / rows.len().max(1) as f64));
        summary.insert(format!("per_task_{episodes}"), Value::Object(entry));
    }
    json!({"summary": Value::Object(summary), "tasks": rows})
}
fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let heldout_tasks = arg(&args, 0, 8);
    let shared_episodes = arg(&args, 1, 8000);
    let horizon = arg(&args, 2, 2);
    let breaks = arg(&args, 3, 2);
    let seed = arg(&args, 4, 7) as u64;
    let started = Instant::now();
    let train = make_tasks("train", 8, 8, 0, breaks);
    let heldout_same = make_tasks("heldout-same", heldout_tasks, 8, 100, breaks);
    let heldout_wide = make_tasks("heldout-wide", heldout_tasks, 12, 200, breaks);
    let config = RlConfig {
        episodes: shared_episodes,
        horizon,
        seed,
        ..RlConfig::default()
    };
    let timer = Instant::now();
    let (shared, _) = train_rl_suite(&train, &config).expect("shared");
    let shared_ms = timer.elapsed().as_secs_f64() * 1000.0;
    let beam = RlBeamConfig {
        horizon,
        beam_width: 4,
        expand: 16,
    };
    let same = evaluate_split(&heldout_same, &shared, &config, &beam, seed);
    let wide = evaluate_split(&heldout_wide, &shared, &config, &beam, seed);
    let output = json!({
        "config": {
            "heldout_tasks": heldout_tasks,
            "shared_episodes": shared_episodes,
            "horizon": horizon,
            "breaks": breaks,
            "seed": seed,
            "beam": [beam.beam_width, beam.expand],
            "budgets": BUDGETS,
        },
        "shared_training_ms": shared_ms,
        "splits": {"heldout_same": same, "heldout_wide": wide},
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
