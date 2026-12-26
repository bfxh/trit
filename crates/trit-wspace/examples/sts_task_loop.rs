//! 真实 STS 任务闭环：MiniLM 真实句向量 + STS 标签 → 三值 `query` 层学生 →
//! 全坐标单步贪心编辑 → `certificate` 保持集证书。
//!
//! 输入 JSON 由 `export_sts_embeddings.py` 生成：每对给 `a`/`b` 两条 384 维真实
//! 句向量与 `label`（STS 人工分 >= 4.0 为 `positive`，否则 `negative`）。
//!
//! `cargo run --release -p trit-wspace --example sts_task_loop -- \
//!   --pairs sts_pairs_embeddings.json --safetensors model.safetensors --out report.json`

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::certify::{Certificate, KeepReport};
use trit_wspace::safetensors::{self, Weights};
use trit_wspace::{Edit, Net, Patch, Trit};

const QUERY: &str = "encoder.layer.0.attention.self.query.weight";

struct Args {
    pairs: String,
    safetensors: String,
    query: String,
    threshold: f32,
    steps: usize,
    train_ratio: usize,
    seed: u64,
    objective: String,
    out: Option<String>,
}

fn parse_args() -> Args {
    let mut args = Args {
        pairs: String::new(),
        safetensors: String::new(),
        query: QUERY.to_string(),
        threshold: 0.5,
        steps: 4,
        train_ratio: 4,
        seed: 7,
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
            "--steps" => args.steps = next().parse().expect("steps"),
            "--train-ratio" => args.train_ratio = next().parse().expect("train-ratio"),
            "--seed" => args.seed = next().parse().expect("seed"),
            "--objective" => args.objective = next(),
            "--out" => args.out = Some(next()),
            other => panic!("未知参数 {other}"),
        }
    }
    assert!(!args.pairs.is_empty() && !args.safetensors.is_empty());
    assert!(
        (2..=9).contains(&args.train_ratio),
        "--train-ratio 是分母，合法范围 2..=9"
    );
    assert!(args.threshold > 0.0 && args.threshold <= 1.0);
    assert!(
        args.objective == "margin" || args.objective == "misclass",
        "--objective 只支持 margin / misclass"
    );
    args
}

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

fn trit_row(values: &[f32]) -> Vec<Trit> {
    let weights = Weights {
        rows: 1,
        cols: values.len(),
        values: values.to_vec(),
    };
    let layer = weights.to_layer().expect("ternarize sentence");
    (0..values.len())
        .map(|col| layer.trit(0, col).expect("trit"))
        .collect()
}

/// 与 `sts_beam_loop` 相同：用整数点积与精确平方阈值判定，避免 f32 开方边界翻转。
fn trit_positive(left: &[Trit], right: &[Trit], threshold_sq: f64) -> bool {
    let (mut dot, mut na, mut nb) = (0i64, 0i64, 0i64);
    for (a, b) in left.iter().zip(right) {
        let (x, y) = (i64::from(a.to_i8()), i64::from(b.to_i8()));
        dot += x * y;
        na += x * x;
        nb += y * y;
    }
    predicted_positive(dot, na, nb, threshold_sq)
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
    let threshold_sq = f64::from(threshold) * f64::from(threshold);
    match item.get("label").and_then(Value::as_str) {
        Some("positive") => true,
        Some("negative") => false,
        _ => trit_positive(&trit_row(a), &trit_row(b), threshold_sq),
    }
}

fn judge(
    net: &Net,
    pairs: &[(usize, usize, bool)],
    sentences: &[Vec<Trit>],
    threshold: f32,
) -> Vec<bool> {
    let threshold_sq = f64::from(threshold) * f64::from(threshold);
    pairs
        .iter()
        .map(|&(a, b, _)| {
            trit_positive(
                &net.forward(&sentences[a]).expect("forward a"),
                &net.forward(&sentences[b]).expect("forward b"),
                threshold_sq,
            )
        })
        .collect()
}

fn sign(value: i32) -> i32 {
    if value > 0 {
        1
    } else if value < 0 {
        -1
    } else {
        0
    }
}

/// `cos >= threshold` 的平方判别（threshold > 0），不调用 sqrt。
fn predicted_positive(dot: i64, na2: i64, nb2: i64, threshold_sq: f64) -> bool {
    dot > 0 && (dot as f64) * (dot as f64) >= threshold_sq * (na2 as f64) * (nb2 as f64)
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

fn apply_weights(net: &mut Net, edit: Edit) {
    Patch::new(vec![edit]).apply(net).expect("apply");
}

fn main() {
    let args = parse_args();
    let started = Instant::now();
    let payload: Value =
        serde_json::from_str(&std::fs::read_to_string(&args.pairs).expect("pairs")).expect("json");
    let items = payload
        .get("pairs")
        .and_then(Value::as_array)
        .expect("pairs 数组");
    let query = safetensors::read_tensor(&args.safetensors, &args.query).expect("query tensor");
    assert!(
        query.rows == query.cols && query.rows > 0,
        "目前只支持方阵 query 层"
    );
    let base_net = Net::new(vec![query.to_layer().expect("ternary query")]).expect("student net");

    let mut sentences = Vec::with_capacity(items.len() * 2);
    let mut pairs = Vec::with_capacity(items.len());
    let mut want = Vec::with_capacity(items.len());
    for item in items {
        let (a, b) = (floats(item, "a"), floats(item, "b"));
        assert_eq!(a.len(), query.cols, "句向量维度与 query 列数不一致");
        assert_eq!(b.len(), query.cols, "b 维度与 query 列数不一致");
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

    let base_pred = judge(&base_net, &pairs, &sentences, args.threshold);
    let mut net = base_net.clone();
    let rows = query.rows;
    let cols = query.cols;
    let width = rows;
    let layer = &net.layers()[0];
    let mut w = Vec::with_capacity(rows * cols);
    for row in 0..rows {
        for col in 0..cols {
            w.push(layer.trit(row, col).expect("trit").to_i8());
        }
    }
    let bias: Vec<i32> = layer
        .bias()
        .iter()
        .map(|value| value.to_i8() as i32)
        .collect();
    let xi: Vec<Vec<i8>> = sentences
        .iter()
        .map(|row| row.iter().map(|trit| trit.to_i8()).collect())
        .collect();
    let nsent = sentences.len();
    let mut pre = vec![0i32; nsent * width];
    for (s, input) in xi.iter().enumerate() {
        for row in 0..rows {
            let mut sum = bias[row];
            let base = row * cols;
            for col in 0..cols {
                sum += i32::from(w[base + col]) * i32::from(input[col]);
            }
            pre[s * width + row] = sum;
        }
    }
    // 只有 train 子集进入候选扫描；test 只做真实全量复核。
    let tr_pairs: Vec<(usize, usize, bool)> = train.iter().map(|&index| pairs[index]).collect();
    let train_want: Vec<bool> = train.iter().map(|&index| want[index]).collect();
    let mut dots = vec![0i64; tr_pairs.len()];
    let mut na2 = vec![0i64; tr_pairs.len()];
    let mut nb2 = vec![0i64; tr_pairs.len()];
    let recompute = |pre: &[i32],
                     tr_pairs: &[(usize, usize, bool)],
                     dots: &mut [i64],
                     na2: &mut [i64],
                     nb2: &mut [i64]| {
        for (k, &(a, b, _)) in tr_pairs.iter().enumerate() {
            let (mut d, mut na, mut nb) = (0i64, 0i64, 0i64);
            for row in 0..width {
                let x = i64::from(sign(pre[a * width + row]));
                let y = i64::from(sign(pre[b * width + row]));
                d += x * y;
                na += x * x;
                nb += y * y;
            }
            dots[k] = d;
            na2[k] = na;
            nb2[k] = nb;
        }
    };
    recompute(&pre, &tr_pairs, &mut dots, &mut na2, &mut nb2);
    let t2 = (args.threshold as f64) * (args.threshold as f64);
    let count_wrong = |dots: &[i64], na2: &[i64], nb2: &[i64]| -> usize {
        let mut wrong = 0usize;
        for index in 0..dots.len() {
            if predicted_positive(dots[index], na2[index], nb2[index], t2) != train_want[index] {
                wrong += 1;
            }
        }
        wrong
    };
    // margin 目标：把每个 train 对的带符号余弦间隔推到 `threshold + target` 之上。
    let margin_target = args.threshold as f64 + 0.05;
    let pair_cost = |k: usize, ndot: i64, nna: i64, nnb: i64| -> f64 {
        let denom = ((nna as f64) * (nnb as f64)).sqrt();
        let signed = if train_want[k] {
            ndot as f64
        } else {
            -(ndot as f64)
        };
        (margin_target - signed / denom).max(0.0)
    };
    let total_cost = |dots: &[i64], na2: &[i64], nb2: &[i64]| -> f64 {
        if args.objective == "misclass" {
            count_wrong(dots, na2, nb2) as f64
        } else {
            (0..dots.len())
                .map(|k| pair_cost(k, dots[k], na2[k], nb2[k]))
                .sum()
        }
    };
    let mut current_wrong = count_wrong(&dots, &na2, &nb2);
    let mut current_cost = total_cost(&dots, &na2, &nb2);
    let mut steps = Vec::new();
    let mut before_step_exact = base_pred.clone();
    for step in 0..args.steps {
        let before_search_wrong = current_wrong;
        let before_search_cost = current_cost;
        let layer = &net.layers()[0];
        let mut best: Option<(usize, usize, i8)> = None;
        let mut best_cost = current_cost;
        for row in 0..rows {
            for col in 0..cols {
                let old = layer.trit(row, col).expect("trit").to_i8();
                for new in [-1i8, 0, 1] {
                    if new == old {
                        continue;
                    }
                    let delta = i32::from(new - old);
                    let mut cost = 0.0f64;
                    for (k, &(a, b, _)) in tr_pairs.iter().enumerate() {
                        let xa = i32::from(xi[a][col]);
                        let xb = i32::from(xi[b][col]);
                        let oa = sign(pre[a * width + row]);
                        let ob = sign(pre[b * width + row]);
                        let na = sign(pre[a * width + row] + delta * xa);
                        let nb = sign(pre[b * width + row] + delta * xb);
                        let ndot = dots[k] - i64::from(oa * ob) + i64::from(na * nb);
                        let nna = na2[k] - i64::from(oa * oa) + i64::from(na * na);
                        let nnb = nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
                        if args.objective == "misclass" {
                            if predicted_positive(ndot, nna, nnb, t2) != train_want[k] {
                                cost += 1.0;
                            }
                        } else {
                            cost += pair_cost(k, ndot, nna, nnb);
                        }
                        if cost >= best_cost {
                            break;
                        }
                    }
                    if cost < best_cost {
                        best_cost = cost;
                        best = Some((row, col, new));
                    }
                }
            }
        }
        let Some((row, col, new)) = best else {
            break;
        };
        let old = net.layers()[0].trit(row, col).expect("trit").to_i8();
        let delta = i32::from(new - old);
        let edit = Edit::SetTrit {
            layer: 0,
            row,
            col,
            to: Trit::from_i8(new).expect("new trit"),
        };
        apply_weights(&mut net, edit);
        for s in 0..nsent {
            pre[s * width + row] += delta * i32::from(xi[s][col]);
        }
        recompute(&pre, &tr_pairs, &mut dots, &mut na2, &mut nb2);
        let fast_wrong = count_wrong(&dots, &na2, &nb2);
        let fast_cost = total_cost(&dots, &na2, &nb2);
        current_wrong = fast_wrong;
        current_cost = fast_cost;
        let after_exact = judge(&net, &pairs, &sentences, args.threshold);
        let train_after = metrics(&after_exact, &want, &train);
        let test_after = metrics(&after_exact, &want, &test);
        let before_train = metrics(&before_step_exact, &want, &train);
        let before_test = metrics(&before_step_exact, &want, &test);
        steps.push(json!({
            "step": step + 1,
            "row": row,
            "col": col,
            "from": old,
            "to": new,
            "search_cost_before_fast": before_search_cost,
            "search_cost_after_fast": fast_cost,
            "search_wrong_before_fast": before_search_wrong,
            "search_wrong_after_fast": fast_wrong,
            "train": train_after,
            "test": test_after,
            "train_wrong_delta": train_after["wrong"].as_u64().unwrap() as i64 - before_train["wrong"].as_u64().unwrap() as i64,
            "test_wrong_delta": test_after["wrong"].as_u64().unwrap() as i64 - before_test["wrong"].as_u64().unwrap() as i64,
        }));
        before_step_exact = after_exact;
    }
    let final_pred = judge(&net, &pairs, &sentences, args.threshold);
    let (keep, edit_report) = reports(&want, &base_pred, &final_pred);
    let certificate = Certificate {
        keep,
        edit: None,
        patch: None,
        allow: 0,
        base_state: base_net.state_hash(),
        edited_state: net.state_hash(),
    };
    let report = json!({
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "threshold": args.threshold,
        "seed": args.seed,
        "objective": args.objective,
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
        "steps_requested": args.steps,
        "steps_taken": steps.len(),
        "steps": steps,
        "certificate": certificate.to_json(),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    let text = serde_json::to_string_pretty(&report).expect("json");
    if let Some(path) = &args.out {
        std::fs::write(path, &text).expect("write report");
    }
    println!("{text}");
}
