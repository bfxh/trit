//! 真实 MiniLM STS 任务上的共享 RL 策略预筛 + 束搜索闭环。
//!
//! 与 `sts_task_loop` 的单步全坐标贪心对照：先在同一批 4→8→1 合成任务上训练
//! 共享 16 维线性 RL 策略（8000 回合，与 `rl_shared_full_bench` 相同），再把真实
//! STS 的每个候选单点编辑映射到同一套 16 维特征，用策略打分预筛 top-`expand`
//! 个候选（`--expand 0` 为全候选扫描），对保留候选用真实 STS train 目标（margin
//! 或 misclass）复核，并在 `horizon × beam_width` 内保留最优束；外层每轮提交最优
//! 编辑并重跑真实 `Net::forward` 全量复核与保持集证书。
//!
//! `--guard-keep train` 只在 train 切分里 baseline 判对的保持集上做硬约束（候选让其中
//! 任一对回归即淘汰，无 test 标签泄漏）；`--guard-keep all` 用全量 baseline 判对保持集
//! （含 test，属 oracle 诊断，不能当泛化读数）；默认 `off` 复现旧行为。
//!
//! `--cv-folds K` 在外层 train 内做 K 折交叉验证：每折用 K-1 折做搜索目标、留 1 折
//! 做 validation，`--guard-keep val` 只保护当前折 baseline 判对的 validation pairs；
//! 外层 test 始终只作最终审计。
//!
//! 运行示例：
//! `cargo run --release -p trit-wspace --example sts_beam_loop -- \
//!   --pairs sts_pairs_embeddings.json --safetensors model.safetensors \
//!   --train-ratio 4 --seed 7 --objective margin --rounds 8 \
//!   --beam-width 4 --horizon 2 --expand 256`

use std::time::Instant;

use serde_json::json;
use trit_wspace::certify::Certificate;

#[path = "sts_beam_loop/cli.rs"]
mod cli;
#[path = "sts_beam_loop/cv.rs"]
mod cv;
#[path = "sts_beam_loop/data.rs"]
mod data;
#[path = "sts_beam_loop/guard.rs"]
mod guard;
#[path = "sts_beam_loop/math.rs"]
mod math;
#[path = "sts_beam_loop/policy.rs"]
mod policy;
#[path = "sts_beam_loop/run.rs"]
mod run;
#[path = "sts_beam_loop/search.rs"]
mod search;
#[path = "sts_beam_loop/validate.rs"]
mod validate;

use cli::parse_args;
use policy::{Ranker, Rng, train_shared_policy};

fn main() {
    let args = parse_args();
    let started = Instant::now();
    let policy_started = Instant::now();
    let policy = train_shared_policy(args.policy_seed, args.episodes);
    let policy_ms = policy_started.elapsed().as_secs_f64() * 1000.0;
    let data = data::load(&args);
    let (train, test) = data::split_indices(data.pairs.len(), args.train_ratio, args.seed);
    if args.cv_folds >= 2 {
        let report = cv::run(&data, &args, &policy, policy_ms, &train, &test, started);
        data::emit(&report, args.out.as_deref());
        return;
    }
    let ranker = if args.ranker == "random" {
        Ranker::Random
    } else {
        Ranker::Policy
    };
    let guard_pairs = data::guard_pairs(&data, &args.guard_keep, &train, &[]);
    let guard_len = guard_pairs.len();
    let mut rng = Rng::new(args.seed ^ 0x5eed_5eed);
    let run = run::run_search(
        &data,
        &args,
        &policy,
        ranker,
        &mut rng,
        &train,
        guard_pairs,
        &[("train", &train), ("test", &test)],
    );
    let all: Vec<usize> = (0..data.pairs.len()).collect();
    let base_pred = &data.base_pred;
    let final_pred = &run.final_pred;
    let (keep, edit_report) = data::reports(&data.want, base_pred, final_pred);
    let edited_state = run.state.net.state_hash();
    let certificate = Certificate {
        keep,
        edit: None,
        patch: None,
        allow: 0,
        base_state: data.base_net.state_hash(),
        edited_state,
    };
    let final_fast_cost = run.state.cost;
    let final_fast_wrong = run.state.wrong;
    let final_guard_regressions = run.state.guard_regressions;
    let steps_taken = run.state.steps.len();
    let steps_json = data::steps_json(&run.state.steps);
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
            "guard_keep": args.guard_keep,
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
            "all": data::metrics(base_pred, &data.want, &all),
            "train": data::metrics(base_pred, &data.want, &train),
            "test": data::metrics(base_pred, &data.want, &test),
        },
        "final": {
            "all": data::metrics(final_pred, &data.want, &all),
            "train": data::metrics(final_pred, &data.want, &train),
            "test": data::metrics(final_pred, &data.want, &test),
        },
        "edit": edit_report.to_json(),
        "search": {
            "baseline_fast_cost": run.base_cost,
            "final_fast_cost": final_fast_cost,
            "baseline_fast_wrong": run.base_wrong,
            "final_fast_wrong": final_fast_wrong,
            "guard_pairs": guard_len,
            "baseline_guard_regressions": run.base_guard_regressions,
            "final_guard_regressions": final_guard_regressions,
            "guard_rejects": run.guard_rejects,
            "oracle_evals": run.oracle_evals,
        },
        "rounds": run.rounds,
        "steps_taken": steps_taken,
        "steps": steps_json,
        "certificate": certificate.to_json(),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    data::emit(&report, args.out.as_deref());
}
