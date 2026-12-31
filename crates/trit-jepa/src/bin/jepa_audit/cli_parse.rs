//! 参数解析实现（拆分子模块）。

use super::cli::Options;
use trit_jepa::System;

pub(crate) fn parse() -> Options {
    let mut opts = Options {
        systems: vec![
            System::Sir,
            System::Oscillator,
            System::Lorenz,
            System::Duffing,
        ],
        run_ood: false,
        rollout_horizon: 1,
        rollout_weight: 4.0,
        epochs: None,
        hidden: None,
        latent: None,
        seed: None,
        var_weight: None,
        lr: None,
        cov_weight: None,
        scheduled_sampling: None,
        curriculum: false,
        residual_predictor: false,
        latent_norm: false,
        horizon_decay: None,
        horizon_power: None,
        readout_weight: None,
        fixed_readout_weight: None,
        h16_readout_weight: None,
        jump16_weight: None,
        jump16_readout_weight: None,
        jump16_main_readout_weight: None,
        jump16_residual: false,
        jump32_weight: None,
        jump32_readout_weight: None,
        jump32_main_readout_weight: None,
        jump32_residual: false,
        fixed_readout_h16_scale: None,
        fixed_readout_tail_only: false,
        ema_decay: None,
    };
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--system" => {
                let v = args.next().unwrap_or_default();
                if v == "all" {
                    opts.systems = vec![
                        System::Sir,
                        System::Oscillator,
                        System::Lorenz,
                        System::Duffing,
                    ];
                } else if let Some(sys) = System::parse(&v) {
                    opts.systems = vec![sys];
                } else {
                    fail(&format!(
                        "未知 system: {v}（可选 sir/oscillator/lorenz/duffing/all）"
                    ));
                }
            }
            "--epochs" => opts.epochs = Some(parse_num(&mut args, "--epochs")),
            "--hidden" => opts.hidden = Some(parse_num(&mut args, "--hidden")),
            "--latent" => opts.latent = Some(parse_num(&mut args, "--latent")),
            "--seed" => opts.seed = Some(parse_num(&mut args, "--seed")),
            "--var-weight" => opts.var_weight = Some(parse_num(&mut args, "--var-weight")),
            "--lr" => opts.lr = Some(parse_num(&mut args, "--lr")),
            "--rollout-horizon" => {
                opts.rollout_horizon = parse_num(&mut args, "--rollout-horizon");
            }
            "--rollout-weight" => {
                opts.rollout_weight = parse_num(&mut args, "--rollout-weight");
            }
            "--cov-weight" => opts.cov_weight = Some(parse_num(&mut args, "--cov-weight")),
            "--scheduled-sampling" => {
                opts.scheduled_sampling = Some(parse_num(&mut args, "--scheduled-sampling"));
            }
            "--curriculum" => opts.curriculum = true,
            "--residual-predictor" => opts.residual_predictor = true,
            "--latent-norm" => opts.latent_norm = true,
            "--horizon-decay" => {
                opts.horizon_decay = Some(parse_num(&mut args, "--horizon-decay"));
            }
            "--horizon-power" => {
                opts.horizon_power = Some(parse_num(&mut args, "--horizon-power"));
            }
            "--readout-weight" => {
                opts.readout_weight = Some(parse_num(&mut args, "--readout-weight"));
            }
            "--fixed-readout-weight" => {
                opts.fixed_readout_weight = Some(parse_num(&mut args, "--fixed-readout-weight"));
            }
            "--h16-readout-weight" => {
                opts.h16_readout_weight = Some(parse_num(&mut args, "--h16-readout-weight"));
            }
            "--jump16-weight" => {
                opts.jump16_weight = Some(parse_num(&mut args, "--jump16-weight"));
            }
            "--jump16-readout-weight" => {
                opts.jump16_readout_weight = Some(parse_num(&mut args, "--jump16-readout-weight"));
            }
            "--jump16-main-readout-weight" => {
                opts.jump16_main_readout_weight =
                    Some(parse_num(&mut args, "--jump16-main-readout-weight"));
            }
            "--jump16-residual" => opts.jump16_residual = true,
            "--jump32-weight" => {
                opts.jump32_weight = Some(parse_num(&mut args, "--jump32-weight"));
            }
            "--jump32-readout-weight" => {
                opts.jump32_readout_weight = Some(parse_num(&mut args, "--jump32-readout-weight"));
            }
            "--jump32-main-readout-weight" => {
                opts.jump32_main_readout_weight =
                    Some(parse_num(&mut args, "--jump32-main-readout-weight"));
            }
            "--jump32-residual" => opts.jump32_residual = true,
            "--fixed-readout-h16-scale" => {
                opts.fixed_readout_h16_scale =
                    Some(parse_num(&mut args, "--fixed-readout-h16-scale"));
            }
            "--fixed-readout-tail-boost" => {
                opts.fixed_readout_tail_only = true;
            }
            "--ema-decay" => opts.ema_decay = Some(parse_num(&mut args, "--ema-decay")),
            "--ood" => opts.run_ood = true,
            "-h" | "--help" => {
                println!(
                    "用法: jepa_audit [--system sir|oscillator|lorenz|duffing|all] [--epochs N] [--hidden N] [--latent N] [--seed N] [--var-weight F] [--lr F] [--rollout-horizon K] [--rollout-weight F] [--cov-weight F] [--scheduled-sampling F] [--curriculum] [--ema-decay F] [--residual-predictor] [--latent-norm] [--horizon-decay F] [--horizon-power P] [--readout-weight F] [--fixed-readout-weight F] [--h16-readout-weight F] [--jump16-weight F] [--jump16-readout-weight F] [--jump16-main-readout-weight F] [--jump16-residual] [--jump32-weight F] [--jump32-readout-weight F] [--jump32-main-readout-weight F] [--jump32-residual] [--fixed-readout-h16-scale F] [--fixed-readout-tail-boost] [--ood]\n  默认一步训练；--rollout-horizon K>1 启用 K 步潜空间 BPTT；推荐 --hidden 48 --latent 16 --rollout-horizon 4（默认权重 4）；长 horizon 稳定化：--curriculum（4→8→16 课程）、--scheduled-sampling 0.5、--cov-weight 0.5、--latent-norm（latent L2 归一化）、--horizon-decay F（指数衰减）、--horizon-power P（多项式衰减）、--readout-weight F（逐 horizon 线性读出辅助损失）、--fixed-readout-weight F（共享固定线性读出辅助损失并直接评测）、--h16-readout-weight F（独立 h16 线性读出辅助损失并直接评测）、--jump16-weight F（独立 h16 跳跃预测器，stop-gradient）、--jump16-readout-weight F（跳跃器对齐固定一步读出）、--jump16-main-readout-weight F（跳跃器额外对齐主 rollout 一步读出）、--jump16-residual（跳跃器残差输出 z0+Δ）、--jump32-weight F（独立 h32 跳跃预测器）、--jump32-readout-weight F（h32 跳跃器对齐 target 固定读出）、--jump32-main-readout-weight F（h32 跳跃器对齐主 rollout 读出）、--jump32-residual、--fixed-readout-h16-scale F（h16 读出额外倍数）、--fixed-readout-tail-boost（只在最后 25% epoch 启用 h16 倍数）"
                );
                std::process::exit(0);
            }
            other => fail(&format!("未知参数: {other}")),
        }
    }
    opts
}

fn fail(msg: &str) -> ! {
    eprintln!("{msg}");
    std::process::exit(2);
}

fn parse_num<T: std::str::FromStr>(args: &mut impl Iterator<Item = String>, flag: &str) -> T {
    args.next()
        .unwrap_or_else(|| fail(&format!("{flag} 缺少参数")))
        .parse::<T>()
        .unwrap_or_else(|_| fail(&format!("{flag} 参数无法解析")))
}
