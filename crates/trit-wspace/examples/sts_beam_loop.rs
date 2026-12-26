//! 真实 MiniLM STS 任务上的共享 RL 策略预筛 + 束搜索闭环。
//!
//! 先在同一批 4→8→1 合成任务上训练共享 16 维线性 RL 策略（8000 回合），再把真实
//! STS 的每个候选单点编辑映射到同一套 16 维特征，用策略打分预筛 top-`expand`
//! 个候选（`--expand 0` 为全候选扫描），对保留候选用真实 STS train 目标（margin
//! 或 misclass）复核，并在 `horizon × beam_width` 内保留最优束；外层每轮提交最优
//! 编辑并重跑真实 `Net::forward` 全量复核与保持集证书。
//! `--guard-keep train|all|val` 默认做保持集硬约束；`--guard-penalty` 或
//! `--guard-margin-penalty` 切到软惩罚，允许束内暂态回归再修复，加 `--guard-terminal-zero`
//! 后仅零回归叶子可当选。`--eval-pairs` 审计外部 STS 数据；`--guard-keep all` 属 oracle。
//! 运行示例：`cargo run --release -p trit-wspace --example sts_beam_loop -- --pairs \
//!   sts_pairs_embeddings.json --safetensors model.safetensors --train-ratio 4 --seed 7`

use std::time::Instant;
#[path = "sts_beam_loop/modules.rs"]
mod modules;
pub(crate) use modules::*;

use cli::parse_args;
use policy::train_shared_policy;

fn main() {
    let args = parse_args();
    let started = Instant::now();
    let policy_started = Instant::now();
    let policy = train_shared_policy(args.policy_seed, args.episodes);
    let policy_ms = policy_started.elapsed().as_secs_f64() * 1000.0;
    let data = data::load(&args);
    let (train, test) = data::split_indices(data.pairs.len(), args.train_ratio, args.seed);
    let report = if args.cv_folds >= 2 {
        cv::run(&data, &args, &policy, policy_ms, &train, &test, started)
    } else {
        single::run(&args, &policy, policy_ms, &data, &train, &test, started)
    };
    data::emit(&report, args.out.as_deref());
}
