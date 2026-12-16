use std::path::PathBuf;
use std::process::exit;

use pwaudit::rules::{Order, Preset};

use crate::opt::Opt;

pub fn parse_args() -> Opt {
    let args: Vec<String> = std::env::args().collect();
    if args.len() <= 1 {
        eprintln!(
            "用法：pwaudit --targets <jsonl|tsv> --dict <词表> --out <台账> --i-own-this \"<授权声明>\"\n\
             \x20      [--preset dict|basic|full|wide] [--rules <规则文件>] [--order word|class|rank|score|feature] [--score <权重>] [--freq <词频>]\n\
             \x20      [--mask '?l?l?d?d'] [--mask-max-space N]\n\
             \x20      [--budget-tries N] [--time-limit-ms N] [--budget-ms N] [--max-ram-mb N] [--max-cost-ms N] [--jobs N] [--expect-sha256 <hex>]"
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
                    eprintln!("--order 只接受 word / class / rank / score / feature");
                    exit(2);
                })
            }
            "--score" => opt.score = Some(PathBuf::from(val())),
            "--freq" => opt.freq = Some(PathBuf::from(val())),
            "--budget-tries" => opt.budget_tries = num(&val(), "--budget-tries 需要非负整数"),
            "--time-limit-ms" => opt.time_limit_ms = num(&val(), "--time-limit-ms 需要非负整数"),
            "--budget-ms" => {
                opt.budget_ms = num(&val(), "--budget-ms 需要非负整数（0 表示不启用毫秒调度）")
            }
            "--max-ram-mb" => {
                let v = val();
                let n: u64 = v.parse().unwrap_or_else(|_| {
                    eprintln!("--max-ram-mb 需要非负整数");
                    exit(2);
                });
                opt.max_ram_mb = if n == 0 { None } else { Some(n) };
            }
            "--max-cost-ms" => {
                opt.max_cost_ms = num(&val(), "--max-cost-ms 需要非负整数（0 表示不设闸门）")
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

fn num(v: &str, msg: &str) -> u64 {
    v.parse().unwrap_or_else(|_| {
        eprintln!("{}", msg);
        exit(2);
    })
}
