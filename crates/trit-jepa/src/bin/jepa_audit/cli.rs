//! `jepa_audit` 命令行参数解析（从主程序拆出，避免主文件行数膨胀）。

use trit_jepa::{System, TrainConfig};

pub(crate) struct Options {
    pub(crate) systems: Vec<System>,
    pub(crate) run_ood: bool,
    pub(crate) rollout_horizon: usize,
    pub(crate) rollout_weight: f32,
    epochs: Option<usize>,
    hidden: Option<usize>,
    latent: Option<usize>,
    seed: Option<u64>,
    var_weight: Option<f32>,
    lr: Option<f32>,
}

impl Options {
    pub(crate) fn parse() -> Self {
        let mut opts = Self {
            systems: vec![System::Sir, System::Oscillator, System::Lorenz],
            run_ood: false,
            rollout_horizon: 1,
            rollout_weight: 4.0,
            epochs: None,
            hidden: None,
            latent: None,
            seed: None,
            var_weight: None,
            lr: None,
        };
        let mut args = std::env::args().skip(1);
        while let Some(arg) = args.next() {
            match arg.as_str() {
                "--system" => {
                    let v = args.next().unwrap_or_default();
                    if v == "all" {
                        opts.systems = vec![System::Sir, System::Oscillator, System::Lorenz];
                    } else if let Some(sys) = System::parse(&v) {
                        opts.systems = vec![sys];
                    } else {
                        fail(&format!(
                            "未知 system: {v}（可选 sir/oscillator/lorenz/all）"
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
                "--ood" => opts.run_ood = true,
                "-h" | "--help" => {
                    println!(
                        "用法: jepa_audit [--system sir|oscillator|lorenz|all] [--epochs N] [--hidden N] [--latent N] [--seed N] [--var-weight F] [--lr F] [--rollout-horizon K] [--rollout-weight F] [--ood]\n  默认一步训练；--rollout-horizon K>1 启用 K 步潜空间 BPTT；推荐 --hidden 48 --latent 16 --rollout-horizon 4（默认权重 4）"
                    );
                    std::process::exit(0);
                }
                other => fail(&format!("未知参数: {other}")),
            }
        }
        opts
    }

    pub(crate) fn config(&self, input_dim: usize) -> TrainConfig {
        let mut cfg = TrainConfig::default_for(input_dim);
        if let Some(v) = self.epochs {
            cfg.epochs = v;
        }
        if let Some(v) = self.hidden {
            cfg.hidden = v;
        }
        if let Some(v) = self.latent {
            cfg.latent = v;
        }
        if let Some(v) = self.seed {
            cfg.seed = v;
        }
        if let Some(v) = self.var_weight {
            cfg.var_weight = v;
        }
        if let Some(v) = self.lr {
            cfg.lr = v;
        }
        cfg
    }

    pub(crate) fn rollout_enabled(&self) -> bool {
        self.rollout_horizon > 1 && self.rollout_weight > 0.0
    }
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
