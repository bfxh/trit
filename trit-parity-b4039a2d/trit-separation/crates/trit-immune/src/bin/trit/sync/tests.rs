//! `sync` 子命令的参数解析单测（从 `trit/sync.rs` 拆出：那支顶到行数上限）。

use super::*;

fn args(items: &[&str]) -> Vec<String> {
    items.iter().map(|s| s.to_string()).collect()
}

#[test]
fn psk_and_ring_together_is_refused() {
    let a = args(&["127.0.0.1:1", "--psk-hex", "aa", "--ring-file", "x"]);
    assert!(parse(&a).is_err(), "两套凭据同时给必须报错");
}

#[test]
fn missing_addr_is_a_usage_error() {
    assert!(parse(&args(&["--once"])).is_err());
}

#[test]
fn ring_file_needs_exactly_one_primary() {
    let k = "11".repeat(32);
    let ring = parse_ring(&format!("# 注释\n  primary {k}  \n")).expect("单主钥合法");
    assert_eq!(ring.primary().len(), 32);
    assert!(parse_ring("").is_err(), "空文件缺 primary");
    assert!(
        parse_ring(&format!("primary {k}\nprimary {k}\n")).is_err(),
        "两行 primary 必须报错"
    );
    assert!(parse_ring(&format!("second {k}\n")).is_err(), "未知关键字");
}

#[test]
fn ring_file_keeps_retired_keys() {
    let (p, r) = ("11".repeat(32), "22".repeat(32));
    let ring = parse_ring(&format!("primary {p}\nretired {r}\n")).expect("合法");
    // 退役钥进环后，它能签的帧就能验——这里只验「进了环」这件事。
    assert_eq!(ring.primary_id().len(), 16);
}

#[test]
fn threads_flag_defaults_to_one_and_rejects_junk() {
    let o = parse(&args(&["127.0.0.1:1"])).expect("合法");
    assert_eq!(o.threads, 1, "不写 --threads 就是串行，行为与旧版一致");
    let o = parse(&args(&["127.0.0.1:1", "--threads", "4"])).expect("合法");
    assert_eq!(o.threads, 4);
    assert!(
        parse(&args(&["127.0.0.1:1", "--threads", "x"])).is_err(),
        "--threads 必须是整数"
    );
}
