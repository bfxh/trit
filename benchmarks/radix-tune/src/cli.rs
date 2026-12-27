//! 命令行入口与 usage。

fn parse_only(arg: Option<&String>) -> Option<usize> {
    arg.and_then(|value| value.parse().ok())
}

pub fn run() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let mode = args.first().map(String::as_str).unwrap_or("all");
    match mode {
        "sort" => crate::sort_bench::run(parse_only(args.get(1))),
        "trie" => crate::trie_bench::run(parse_only(args.get(1))),
        "dist" => {
            let only = parse_only(args.get(1));
            let filter = if only.is_some() {
                args.get(2).map(String::as_str)
            } else {
                args.get(1).map(String::as_str)
            };
            crate::sort_dist_bench::run(only, filter);
        }
        "sparse" => crate::trie_compare::run(parse_only(args.get(1))),
        "all" => {
            crate::sort_bench::run(None);
            crate::trie_bench::run(None);
            crate::sort_dist_bench::run(None, None);
            crate::trie_compare::run(None);
        }
        other => {
            eprintln!(
                "用法: radix-tune [sort|trie|dist|sparse|all] [N] [distribution]，未识别参数: {other}"
            );
            std::process::exit(2);
        }
    }
}
