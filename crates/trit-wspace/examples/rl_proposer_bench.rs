//! 对照基准：监督式贪心 / STE 梯度贪心 / 随机策略 / REINFORCE 多步策略。
//!
//! 运行：`cargo run --release -p trit-wspace --example rl_proposer_bench -- [seeds] [breaks] [horizon] [episodes]`

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::analyze::analyze;
use trit_wspace::learned::rl::{self, RlConfig, RlPlan};
use trit_wspace::learned::{self, Scorer};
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

fn same_coord(left: &Edit, right: &Edit) -> bool {
    match (left, right) {
        (
            Edit::SetTrit {
                layer: l1,
                row: r1,
                col: c1,
                ..
            },
            Edit::SetTrit {
                layer: l2,
                row: r2,
                col: c2,
                ..
            },
        ) => l1 == l2 && r1 == r2 && c1 == c2,
        (
            Edit::SetBias {
                layer: l1, row: r1, ..
            },
            Edit::SetBias {
                layer: l2, row: r2, ..
            },
        ) => l1 == l2 && r1 == r2,
        _ => false,
    }
}

fn break_trits(net: &Net, oracle: &Oracle, rng: &mut Rng, count: usize) -> Net {
    let broken = net.clone();
    let mut used = Vec::new();
    let mut edits = Vec::new();
    loop {
        let layer = (rng.next_u64() as usize) % broken.depth();
        let target = &broken.layers()[layer];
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

fn apply_edit(net: &Net, edit: &Edit) -> Net {
    let mut next = net.clone();
    Patch::new(vec![edit.clone()])
        .apply(&mut next)
        .expect("apply");
    next
}

fn greedy_scorer(net: &Net, oracle: &Oracle, scorer: &Scorer, horizon: usize) -> (usize, usize) {
    let mut current = net.clone();
    let mut used: Vec<Edit> = Vec::new();
    let mut loss = oracle.loss(&current).expect("loss");
    let mut steps = 0usize;
    while steps < horizon && loss > 0 {
        let scored = learned::propose(&current, oracle, scorer, 0).expect("propose");
        let Some(next) = scored
            .into_iter()
            .find(|item| !used.iter().any(|prev| same_coord(prev, &item.edit)))
        else {
            break;
        };
        used.push(next.edit.clone());
        current = apply_edit(&current, &next.edit);
        loss = oracle.loss(&current).expect("loss");
        steps += 1;
    }
    (loss, steps)
}

fn greedy_gradient(net: &Net, oracle: &Oracle, horizon: usize) -> (usize, usize) {
    let mut current = net.clone();
    let mut used: Vec<Edit> = Vec::new();
    let mut loss = oracle.loss(&current).expect("loss");
    let mut steps = 0usize;
    while steps < horizon && loss > 0 {
        let scored = learned::gradient_scores(&current, oracle).expect("gradient");
        let Some(next) = scored
            .into_iter()
            .find(|item| !used.iter().any(|prev| same_coord(prev, &item.edit)))
        else {
            break;
        };
        used.push(next.edit.clone());
        current = apply_edit(&current, &next.edit);
        loss = oracle.loss(&current).expect("loss");
        steps += 1;
    }
    (loss, steps)
}

fn all_candidates(net: &Net, oracle: &Oracle) -> Vec<Edit> {
    let scorer = Scorer {
        weights: vec![0.0; learned::FEATURE_NAMES.len()],
        bias: 0.0,
        samples: 0,
        epochs: 0,
        lr: 0.0,
    };
    learned::propose(net, oracle, &scorer, 0)
        .expect("propose")
        .into_iter()
        .map(|item| item.edit)
        .collect()
}

fn random_trial(net: &Net, oracle: &Oracle, horizon: usize, rng: &mut Rng) -> (usize, usize) {
    let mut current = net.clone();
    let mut used: Vec<Edit> = Vec::new();
    let mut loss = oracle.loss(&current).expect("loss");
    let mut steps = 0usize;
    while steps < horizon && loss > 0 {
        let candidate: Vec<Edit> = all_candidates(&current, oracle)
            .into_iter()
            .filter(|edit| !used.iter().any(|prev| same_coord(prev, edit)))
            .collect();
        if candidate.is_empty() {
            break;
        }
        let pick = (rng.next_u64() as usize) % candidate.len();
        let edit = candidate[pick].clone();
        used.push(edit.clone());
        current = apply_edit(&current, &edit);
        loss = oracle.loss(&current).expect("loss");
        steps += 1;
    }
    (loss, steps)
}

fn summarize_plan(plan: &RlPlan) -> Value {
    json!({
        "fixed": plan.fixed(),
        "after_loss": plan.after_loss,
        "steps": plan.steps.len(),
    })
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let seeds = arg(&args, 0, 8);
    let breaks = arg(&args, 1, 2);
    let horizon = arg(&args, 2, breaks);
    let episodes = arg(&args, 3, 400);
    let mut supervised_fixed = 0usize;
    let mut gradient_fixed = 0usize;
    let mut rl_fixed = 0usize;
    let mut random_fixed = 0usize;
    let mut random_trials = 0usize;
    let mut supervised_loss = 0usize;
    let mut gradient_loss = 0usize;
    let mut rl_loss = 0usize;
    let mut random_loss = 0usize;
    let mut records = Vec::new();
    let mut supervised_ms = 0.0f64;
    let mut gradient_ms = 0.0f64;
    let mut rl_ms = 0.0f64;
    let mut random_ms = 0.0f64;
    let started = Instant::now();
    for seed in 0..seeds as u64 {
        let correct = Net::random(&[4, 8, 1], 100 + seed).expect("net");
        let oracle = Oracle::sampled_behavior(&correct, 4, 64, 0x9e37_79b9 ^ seed).expect("oracle");
        let mut rng = Rng::new(0x5eed ^ seed);
        let broken = break_trits(&correct, &oracle, &mut rng, breaks);
        let initial = oracle.loss(&broken).expect("loss");
        let timer = Instant::now();
        let analysis = analyze(&broken, &oracle, 0).expect("analyze");
        let samples = learned::samples_from_analysis(&broken, &oracle, &analysis).expect("samples");
        let scorer = learned::train(&samples, 200, 0.05, 1e-4);
        let (sup_loss, sup_steps) = greedy_scorer(&broken, &oracle, &scorer, horizon);
        supervised_ms += timer.elapsed().as_secs_f64() * 1000.0;
        let timer = Instant::now();
        let (grad_loss, grad_steps) = greedy_gradient(&broken, &oracle, horizon);
        gradient_ms += timer.elapsed().as_secs_f64() * 1000.0;
        let config = RlConfig {
            episodes,
            horizon,
            seed: 7 + seed,
            ..RlConfig::default()
        };
        let timer = Instant::now();
        let (_, report) = rl::train_rl(&broken, &oracle, &config).expect("train");
        rl_ms += timer.elapsed().as_secs_f64() * 1000.0;
        let rl_final = report.greedy_after.after_loss;
        let rl_steps = report.greedy_after.steps.len();
        let random_runs = 20usize;
        let timer = Instant::now();
        let mut rng_random = Rng::new(0xabcd ^ seed);
        let mut random_sum = 0usize;
        let mut random_fixed_here = 0usize;
        for _ in 0..random_runs {
            let (loss, _) = random_trial(&broken, &oracle, horizon, &mut rng_random);
            random_sum += loss;
            if loss == 0 {
                random_fixed_here += 1;
            }
        }
        random_ms += timer.elapsed().as_secs_f64() * 1000.0;
        random_trials += random_runs;
        random_fixed += random_fixed_here;
        random_loss += random_sum;
        supervised_fixed += usize::from(sup_loss == 0);
        gradient_fixed += usize::from(grad_loss == 0);
        rl_fixed += usize::from(rl_final == 0);
        supervised_loss += sup_loss;
        gradient_loss += grad_loss;
        rl_loss += rl_final;
        records.push(json!({
            "seed": seed,
            "initial_loss": initial,
            "supervised": {"loss": sup_loss, "steps": sup_steps, "fixed": sup_loss == 0},
            "gradient": {"loss": grad_loss, "steps": grad_steps, "fixed": grad_loss == 0},
            "rl": {"loss": rl_final, "steps": rl_steps, "fixed": rl_final == 0, "greedy_before": summarize_plan(&report.greedy_before), "success_episodes": report.success_episodes},
        }));
    }
    let elapsed = started.elapsed().as_secs_f64() * 1000.0;
    let output = json!({
        "config": {"seeds": seeds, "breaks": breaks, "horizon": horizon, "episodes": episodes, "oracle_samples": 64, "arch": [4, 8, 1]},
        "elapsed_ms": elapsed,
        "supervised": {"fixed": supervised_fixed, "mean_loss": supervised_loss as f64 / seeds as f64, "total_ms": supervised_ms},
        "gradient": {"fixed": gradient_fixed, "mean_loss": gradient_loss as f64 / seeds as f64, "total_ms": gradient_ms},
        "rl": {"fixed": rl_fixed, "mean_loss": rl_loss as f64 / seeds as f64, "total_ms": rl_ms},
        "random": {"fixed": random_fixed, "trials": random_trials, "mean_loss": random_loss as f64 / random_trials.max(1) as f64, "total_ms": random_ms},
        "records": records,
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
