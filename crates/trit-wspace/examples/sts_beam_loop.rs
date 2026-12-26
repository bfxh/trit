//! 真实 MiniLM STS 任务上的共享 RL 策略预筛 + 束搜索闭环。
//!
//! 与 `sts_task_loop` 的单步全坐标贪心对照：先在同一批 4→8→1 合成任务上训练
//! 共享 16 维线性 RL 策略（8000 回合，与 `rl_shared_full_bench` 相同），再把真实
//! STS 的每个候选单点编辑映射到同一套 16 维特征，用策略打分预筛 top-`expand`
//! 个候选（`--expand 0` 为全候选扫描），对保留候选用真实 STS train 目标（margin
//! 或 misclass）复核，并在 `horizon × beam_width` 内保留最优束；外层每轮提交最优
//! 编辑并重跑真实 `Net::forward` 全量复核与保持集证书。
//!
//! 运行示例：
//! `cargo run --release -p trit-wspace --example sts_beam_loop -- \
//!   --pairs sts_pairs_embeddings.json --safetensors model.safetensors \
//!   --train-ratio 4 --seed 7 --objective margin --rounds 8 \
//!   --beam-width 4 --horizon 2 --expand 256`

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::certify::{Certificate, KeepReport};
use trit_wspace::safetensors::{self, Weights};
use trit_wspace::{Net, Trit};

#[path = "sts_beam_loop/search.rs"]
mod search;
use search::{Ctx, Ranker, Rng, initial_state, plan_round, train_shared_policy};

const QUERY: &str = "encoder.layer.0.attention.self.query.weight";
const DEFAULT_EPISODES: usize = 8000;
const DEFAULT_POLICY_SEED: u64 = 7;
const MAX_EXPAND: usize = 4096;

struct Args {
    pairs: String,
    safetensors: String,
    query: String,
    threshold: f32,
    rounds: usize,
    beam_width: usize,
    horizon: usize,
    expand: usize,
    ranker: String,
    train_ratio: usize,
    seed: u64,
    episodes: usize,
    policy_seed: u64,
    objective: String,
    out: Option<String>,
}

#[allow(clippy::too_many_lines)]
fn parse_args() -> Args {
    let mut args = Args {
        pairs: String::new(),
        safetensors: String::new(),
        query: QUERY.to_string(),
        threshold: 0.5,
        rounds: 8,
        beam_width: 4,
        horizon: 2,
        expand: 256,
        ranker: "policy".to_string(),
        train_ratio: 4,
        seed: 7,
        episodes: DEFAULT_EPISODES,
        policy_seed: DEFAULT_POLICY_SEED,
        objective: "margin".to_string(),
        out: None,
    };
    let mut it = std::env::args().skip(1);
    while let Some(arg) = it.next() {
        let mut next = || it.next().expect("缺少参数值");
        match arg.as_str() {
            "--pairs" => args.pairs = next(),
            "--safetensors" => args.safetensors = next(),
            "--query" => args.query = next(),
            "--threshold" => args.threshold = next().parse().expect("threshold"),
            "--rounds" => args.rounds = next().parse().expect("rounds"),
            "--beam-width" => args.beam_width = next().parse().expect("beam-width"),
            "--horizon" => args.horizon = next().parse().expect("horizon"),
            "--expand" => args.expand = next().parse().expect("expand"),
            "--ranker" => args.ranker = next(),
            "--train-ratio" => args.train_ratio = next().parse().expect("train-ratio"),
            "--seed" => args.seed = next().parse().expect("seed"),
            "--episodes" => args.episodes = next().parse().expect("episodes"),
            "--policy-seed" => args.policy_seed = next().parse().expect("policy-seed"),
            "--objective" => args.objective = next(),
            "--out" => args.out = Some(next()),
            other => panic!("未知参数 {other}"),
        }
    }
    assert!(!args.pairs.is_empty() && !args.safetensors.is_empty());
    assert!((2..=9).contains(&args.train_ratio));
    assert!(args.threshold > 0.0 && args.threshold <= 1.0);
    assert!(args.rounds >= 1 && args.rounds <= 64);
    assert!(args.beam_width >= 1 && args.beam_width <= 64);
    assert!(args.horizon >= 1 && args.horizon <= 32);
    assert!(
        args.expand == 0 || (1..=MAX_EXPAND).contains(&args.expand),
        "--expand 只支持 0（全候选）或 1..={MAX_EXPAND}"
    );
    assert!(args.episodes >= 1 && args.episodes <= 100_000);
    assert!(args.objective == "margin" || args.objective == "misclass");
    assert!(
        args.ranker == "policy" || args.ranker == "random",
        "--ranker 只支持 policy / random"
    );
    args
}

fn trit_row(values: &[f32]) -> Vec<Trit> {
    let layer = Weights {
        rows: 1,
        cols: values.len(),
        values: values.to_vec(),
    }
    .to_layer()
    .expect("ternarize sentence");
    (0..values.len())
        .map(|col| layer.trit(0, col).expect("trit"))
        .collect()
}

fn cos_trit(left: &[Trit], right: &[Trit]) -> f32 {
    let (mut dot, mut na, mut nb) = (0i32, 0i32, 0i32);
    for (a, b) in left.iter().zip(right) {
        let (x, y) = (a.to_i8() as i32, b.to_i8() as i32);
        dot += x * y;
        na += x * x;
        nb += y * y;
    }
    let denom = (na as f32).sqrt() * (nb as f32).sqrt();
    if denom == 0.0 {
        0.0
    } else {
        dot as f32 / denom
    }
}

fn floats(item: &Value, key: &str) -> Vec<f32> {
    item.get(key)
        .and_then(Value::as_array)
        .expect("a/b 必须是数组")
        .iter()
        .map(|value| value.as_f64().expect("浮点数") as f32)
        .collect()
}

fn label_of(item: &Value, a: &[f32], b: &[f32], threshold: f32) -> bool {
    match item.get("label").and_then(Value::as_str) {
        Some("positive") => true,
        Some("negative") => false,
        _ => cos_trit(&trit_row(a), &trit_row(b)) >= threshold,
    }
}

fn judge(
    net: &Net,
    pairs: &[(usize, usize, bool)],
    sentences: &[Vec<Trit>],
    threshold: f32,
) -> Vec<bool> {
    pairs
        .iter()
        .map(|&(a, b, _)| {
            cos_trit(
                &net.forward(&sentences[a]).expect("forward a"),
                &net.forward(&sentences[b]).expect("forward b"),
            ) >= threshold
        })
        .collect()
}

fn reports(want: &[bool], before: &[bool], after: &[bool]) -> (KeepReport, KeepReport) {
    let (mut keep, mut edit) = (Vec::new(), Vec::new());
    for index in 0..want.len() {
        let bucket = if before[index] == want[index] {
            &mut keep
        } else {
            &mut edit
        };
        bucket.push((want[index], before[index], after[index]));
    }
    let build = |items: &[(bool, bool, bool)]| {
        let pick = |f: fn(&(bool, bool, bool)) -> bool| items.iter().map(f).collect::<Vec<_>>();
        KeepReport::from_verdicts(&pick(|i| i.0), &pick(|i| i.1), &pick(|i| i.2), 64)
    };
    (build(&keep), build(&edit))
}

fn metrics(pred: &[bool], want: &[bool], indices: &[usize]) -> Value {
    let mut right = 0usize;
    for &index in indices {
        right += usize::from(pred[index] == want[index]);
    }
    json!({"pairs": indices.len(), "right": right, "wrong": indices.len() - right})
}

fn main() {
    let args = parse_args();
    let started = Instant::now();
    let policy_started = Instant::now();
    let policy = train_shared_policy(args.policy_seed, args.episodes);
    let policy_ms = policy_started.elapsed().as_secs_f64() * 1000.0;

    let payload: Value =
        serde_json::from_str(&std::fs::read_to_string(&args.pairs).expect("pairs")).expect("json");
    let items = payload
        .get("pairs")
        .and_then(Value::as_array)
        .expect("pairs 数组");
    let query = safetensors::read_tensor(&args.safetensors, &args.query).expect("query tensor");
    assert!(query.rows == query.cols && query.rows > 0);
    let base_net = Net::new(vec![query.to_layer().expect("ternary query")]).expect("student net");
    let mut sentences = Vec::with_capacity(items.len() * 2);
    let mut pairs = Vec::with_capacity(items.len());
    let mut want = Vec::with_capacity(items.len());
    for item in items {
        let (a, b) = (floats(item, "a"), floats(item, "b"));
        assert_eq!(a.len(), query.cols);
        assert_eq!(b.len(), query.cols);
        let label = label_of(item, &a, &b, args.threshold);
        sentences.push(trit_row(&a));
        sentences.push(trit_row(&b));
        pairs.push((2 * pairs.len(), 2 * pairs.len() + 1, label));
        want.push(label);
    }
    let n = pairs.len();
    let mut order: Vec<usize> = (0..n).collect();
    let mut rng = Rng::new(args.seed);
    for i in (1..n).rev() {
        let j = (rng.next() as usize) % (i + 1);
        order.swap(i, j);
    }
    let split = n * args.train_ratio / 10;
    let train: Vec<usize> = order[..split].to_vec();
    let test: Vec<usize> = order[split..].to_vec();
    let all: Vec<usize> = (0..n).collect();
    let xi: Vec<Vec<i8>> = sentences
        .iter()
        .map(|row| row.iter().map(|trit| trit.to_i8()).collect())
        .collect();
    let ctx = Ctx::new(
        xi,
        pairs.clone(),
        want.clone(),
        &train,
        query.rows,
        query.cols,
        args.threshold,
        &args.objective,
        &base_net,
    );
    let base_pred = judge(&base_net, &pairs, &sentences, args.threshold);
    let mut state = initial_state(base_net.clone(), &ctx);
    let base_cost = state.cost;
    let base_wrong = state.wrong;
    let mut before_exact = base_pred.clone();
    let mut rounds = Vec::new();
    let mut total_oracle_evals = 0usize;
    let ranker = if args.ranker == "random" {
        Ranker::Random
    } else {
        Ranker::Policy
    };
    let mut search_rng = Rng::new(args.seed ^ 0x5eed_5eed);
    for round in 0..args.rounds {
        let round_started = Instant::now();
        let before_steps = state.steps.len();
        let before_cost = state.cost;
        let (next, evals) = plan_round(
            &state,
            &ctx,
            &policy,
            ranker,
            &mut search_rng,
            args.beam_width,
            args.horizon,
            args.expand,
        );
        total_oracle_evals += evals;
        if next.cost >= before_cost - 1e-12 || next.steps.len() == before_steps {
            break;
        }
        let applied: Vec<Value> = next.steps[before_steps..]
            .iter()
            .map(|step| {
                json!({
                    "row": step.row,
                    "col": step.col,
                    "from": step.from,
                    "to": step.to,
                    "policy_score": step.score,
                })
            })
            .collect();
        state = next;
        let after_exact = judge(&state.net, &pairs, &sentences, args.threshold);
        let train_after = metrics(&after_exact, &want, &train);
        let test_after = metrics(&after_exact, &want, &test);
        let before_train = metrics(&before_exact, &want, &train);
        let before_test = metrics(&before_exact, &want, &test);
        rounds.push(json!({
            "round": round + 1,
            "edits": applied,
            "search_cost_before_fast": before_cost,
            "search_cost_after_fast": state.cost,
            "search_wrong_after_fast": state.wrong,
            "oracle_evals": evals,
            "train": train_after,
            "test": test_after,
            "train_wrong_delta": train_after["wrong"].as_u64().unwrap() as i64
                - before_train["wrong"].as_u64().unwrap() as i64,
            "test_wrong_delta": test_after["wrong"].as_u64().unwrap() as i64
                - before_test["wrong"].as_u64().unwrap() as i64,
            "round_ms": round_started.elapsed().as_secs_f64() * 1000.0,
        }));
        before_exact = after_exact;
    }
    let final_pred = judge(&state.net, &pairs, &sentences, args.threshold);
    let (keep, edit_report) = reports(&want, &base_pred, &final_pred);
    let certificate = Certificate {
        keep,
        edit: None,
        patch: None,
        allow: 0,
        base_state: base_net.state_hash(),
        edited_state: state.net.state_hash(),
    };
    let steps_json: Vec<Value> = state
        .steps
        .iter()
        .enumerate()
        .map(|(index, step)| {
            json!({
                "step": index + 1,
                "row": step.row,
                "col": step.col,
                "from": step.from,
                "to": step.to,
                "policy_score": step.score,
            })
        })
        .collect();
    let report = json!({
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "threshold": args.threshold,
        "seed": args.seed,
        "objective": args.objective,
        "config": {
            "rounds": args.rounds,
            "beam_width": args.beam_width,
            "horizon": args.horizon,
            "expand": args.expand,
            "ranker": args.ranker,
            "train_ratio": args.train_ratio,
            "episodes": args.episodes,
            "policy_seed": args.policy_seed,
        },
        "shared_policy_training_ms": policy_ms,
        "policy": {
            "weights": policy.weights,
            "bias": policy.bias,
        },
        "split": {"train": train.len(), "test": test.len(), "train_ratio": args.train_ratio},
        "baseline": {
            "all": metrics(&base_pred, &want, &all),
            "train": metrics(&base_pred, &want, &train),
            "test": metrics(&base_pred, &want, &test),
        },
        "final": {
            "all": metrics(&final_pred, &want, &all),
            "train": metrics(&final_pred, &want, &train),
            "test": metrics(&final_pred, &want, &test),
        },
        "edit": edit_report.to_json(),
        "search": {
            "baseline_fast_cost": base_cost,
            "final_fast_cost": state.cost,
            "baseline_fast_wrong": base_wrong,
            "final_fast_wrong": state.wrong,
            "oracle_evals": total_oracle_evals,
        },
        "rounds": rounds,
        "steps_taken": state.steps.len(),
        "steps": steps_json,
        "certificate": certificate.to_json(),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    let text = serde_json::to_string_pretty(&report).expect("json");
    if let Some(path) = &args.out {
        std::fs::write(path, &text).expect("write report");
    }
    println!("{text}");
}
