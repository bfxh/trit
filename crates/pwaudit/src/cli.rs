use std::path::PathBuf;
use std::process::exit;

use pwaudit::rules::{Order, Preset};

pub struct Opt {
    pub targets: Option<PathBuf>,
    pub out: Option<PathBuf>,
    pub dict: Option<PathBuf>,
    pub rules: Option<PathBuf>,
    pub preset: Preset,
    pub mask: Option<String>,
    pub mask_max_space: u64,
    pub order: Order,
    pub score: Option<PathBuf>,
    pub freq: Option<PathBuf>,
    pub budget_tries: u64,
    pub time_limit_ms: u64,
    pub max_ram_mb: Option<u64>,
    pub jobs: usize,
    pub auth: Option<String>,
    pub expect_sha: Option<String>,
}

impl Default for Opt {
    fn default() -> Self {
        Opt {
            targets: None,
            out: None,
            dict: None,
            rules: None,
            preset: Preset::Basic,
            mask: None,
            mask_max_space: 1_000_000_000,
            order: Order::Word,
            score: None,
            freq: None,
            budget_tries: 1_000_000,
            time_limit_ms: 0,
            max_ram_mb: None,
            jobs: 1,
            auth: None,
            expect_sha: None,
        }
    }
}

pub fn parse_args() -> Opt {
    let args: Vec<String> = std::env::args().collect();
    if args.len() <= 1 {
        eprintln!(
            "用法：pwaudit --targets <jsonl|tsv> --dict <词表> --out <台账> --i-own-this \"<授权声明>\"\n\
             \x20      [--preset dict|basic|full|wide] [--rules <规则文件>] [--order word|class|rank|score] [--score <权重>] [--freq <词频>]\n\
             \x20      [--mask '?l?l?d?d'] [--mask-max-space N]\n\
             \x20      [--budget-tries N] [--time-limit-ms N] [--max-ram-mb N] [--jobs N] [--expect-sha256 <hex>]"
        );
        exit(2);
    }
    let mut opt = Opt::default();
    let mut i = 1;
    while i < args.len() {
        let key = args[i].as_str();
        let mut val = || -> String {
            i += 1;
            args.get(i).cloned().unwrap_or_else(|| {
                eprintln!("{} 缺少取值", key);
                exit(2);
            })
        };
        match key {
            "--targets" => opt.targets = Some(PathBuf::from(val())),
            "--out" => opt.out = Some(PathBuf::from(val())),
            "--dict" => opt.dict = Some(PathBuf::from(val())),
            "--rules" => opt.rules = Some(PathBuf::from(val())),
            "--i-own-this" => opt.auth = Some(val()),
            "--expect-sha256" => opt.expect_sha = Some(val()),
            "--mask" => opt.mask = Some(val()),
            "--mask-max-space" => {
                let v = val();
                opt.mask_max_space = v.parse().unwrap_or_else(|_| {
                    eprintln!("--mask-max-space 需要非负整数");
                    exit(2);
                })
            }
            "--order" => {
                let v = val();
                opt.order = Order::parse(&v).unwrap_or_else(|| {
                    eprintln!("--order 只接受 word / class / rank / score");
                    exit(2);
                })
            }
            "--score" => opt.score = Some(PathBuf::from(val())),
            "--freq" => opt.freq = Some(PathBuf::from(val())),
            "--budget-tries" => {
                let v = val();
                opt.budget_tries = v.parse().unwrap_or_else(|_| {
                    eprintln!("--budget-tries 需要非负整数");
                    exit(2);
                })
            }
            "--time-limit-ms" => {
                let v = val();
                opt.time_limit_ms = v.parse().unwrap_or_else(|_| {
                    eprintln!("--time-limit-ms 需要非负整数");
                    exit(2);
                })
            }
            "--max-ram-mb" => {
                let v = val();
                let n: u64 = v.parse().unwrap_or_else(|_| {
                    eprintln!("--max-ram-mb 需要非负整数");
                    exit(2);
                });
                opt.max_ram_mb = if n == 0 { None } else { Some(n) };
            }
            "--jobs" => {
                let v = val();
                opt.jobs = v.parse().unwrap_or_else(|_| {
                    eprintln!("--jobs 需要正整数");
                    exit(2);
                });
                if opt.jobs == 0 {
                    eprintln!("--jobs 需要正整数");
                    exit(2);
                }
            }
            "--preset" => {
                let v = val();
                opt.preset = Preset::parse(&v).unwrap_or_else(|| {
                    eprintln!("--preset 只接受 dict / basic / full / wide");
                    exit(2);
                })
            }
            other => {
                eprintln!("未知参数：{}", other);
                exit(2);
            }
        }
        i += 1;
    }
    opt
}
