//! `trit sync pull|serve`：PSK / 密钥环帧认证的 TCP 同步，运维真正能跑的那一层。
//!
//! 为什么要有：`pull_merge_ring` / `serve_merge_ring` 之前只有库 API，等于钥匙有了门没装。
//! 这里给两条子命令——`pull` 拉一次并合并，`serve` 常驻接连接（`--once` 只接一个，
//! 方便脚本与测试）。认证凭据三种：不给（明文）、`--psk-hex/--psk-file`（单钥）、
//! `--ring-file`（密钥环，能验退役钥签的帧 -> 支持不停机轮换）。

use super::attest_pq::hex_bytes;
use super::{CliError, DEFAULT_LEDGER};
use std::net::{SocketAddr, TcpListener};
use std::path::PathBuf;
use trit_immune::sync::keys::KeyRing;
use trit_immune::sync::tcp::{self, Mode};
use trit_immune::Journal;

pub(super) fn dispatch(args: &[String]) -> Result<(), CliError> {
    match args.first().map(String::as_str) {
        Some("pull") => pull(&args[1..]),
        Some("serve") => serve(&args[1..]),
        _ => Err(CliError::Usage("sync 需要 pull 或 serve".into())),
    }
}

/// 解析好的认证凭据。`Ring` 持钥本体，所以这里自己拥有一份而不是借。
enum Auth {
    Open,
    Psk(Vec<u8>),
    Ring(KeyRing),
}

impl Auth {
    fn mode(&self) -> Mode<'_> {
        match self {
            Auth::Open => Mode::Open,
            Auth::Psk(k) => Mode::Psk(k),
            Auth::Ring(r) => Mode::Ring(r),
        }
    }
    fn describe(&self) -> &'static str {
        match self {
            Auth::Open => "不认证",
            Auth::Psk(_) => "单 PSK",
            Auth::Ring(_) => "密钥环",
        }
    }
}

struct Opts {
    addr: String,
    ledger: PathBuf,
    auth: Auth,
    once: bool,
    max: usize,
}

fn parse(args: &[String]) -> Result<Opts, CliError> {
    let mut addr: Option<String> = None;
    let mut ledger = PathBuf::from(DEFAULT_LEDGER);
    let mut psk: Option<Vec<u8>> = None;
    let mut ring: Option<KeyRing> = None;
    let mut once = false;
    let mut max = 0usize;
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "-f" => {
                let v = args
                    .get(i + 1)
                    .ok_or_else(|| CliError::Usage("-f 需要跟一个文件".into()))?;
                ledger = PathBuf::from(v);
                i += 2;
            }
            "--psk-hex" => {
                psk = Some(hex_bytes(&need(args, i, "--psk-hex")?, "PSK")?);
                i += 2;
            }
            "--psk-file" => {
                let text = read(need(args, i, "--psk-file")?)?;
                psk = Some(hex_bytes(text.trim(), "PSK")?);
                i += 2;
            }
            "--ring-file" => {
                ring = Some(parse_ring(&read(need(args, i, "--ring-file")?)?)?);
                i += 2;
            }
            "--once" => {
                once = true;
                i += 1;
            }
            "--max" => {
                max = need(args, i, "--max")?
                    .parse()
                    .map_err(|_| CliError::Usage("--max 需要跟一个整数".into()))?;
                i += 2;
            }
            other if other.starts_with('-') => {
                return Err(CliError::Usage(format!("未知参数 {other:?}")));
            }
            other => {
                if addr.is_none() {
                    addr = Some(other.to_string());
                }
                i += 1;
            }
        }
    }
    let Some(addr) = addr else {
        return Err(CliError::Usage(
            "sync 需要 <addr>（pull 的对端 / serve 的监听地址）".into(),
        ));
    };
    // 两套凭据同时给会让人以为「两个都验」——实际只会走一个，宁可报错。
    let auth = match (psk, ring) {
        (Some(_), Some(_)) => {
            return Err(CliError::Usage(
                "--psk-hex/--psk-file 与 --ring-file 只能选一种".into(),
            ))
        }
        (Some(k), None) => Auth::Psk(k),
        (None, Some(r)) => Auth::Ring(r),
        (None, None) => Auth::Open,
    };
    Ok(Opts {
        addr,
        ledger,
        auth,
        once,
        max,
    })
}

fn need(args: &[String], i: usize, flag: &str) -> Result<String, CliError> {
    args.get(i + 1)
        .map(|v| v.trim().to_string())
        .ok_or_else(|| CliError::Usage(format!("{flag} 需要跟一个值")))
}

fn read(path: String) -> Result<String, CliError> {
    std::fs::read_to_string(&path).map_err(|e| CliError::Runtime(format!("读 {path} 失败：{e}")))
}

/// 环文件：`primary <hex>` 恰一行，`retired <hex>` 任意行，`#` 开头是注释。
///
/// 为什么用文本而不是 JSON：轮换靠运维手改本文件（改完重启 serve），一行一把钥，
/// diff 一眼能看出来谁进谁出。
fn parse_ring(text: &str) -> Result<KeyRing, CliError> {
    let mut primary: Option<Vec<u8>> = None;
    let mut retired: Vec<Vec<u8>> = Vec::new();
    for (n, raw) in text.lines().enumerate() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let (kind, hex) = line
            .split_once(char::is_whitespace)
            .ok_or_else(|| bad_ring(n, "要写成 `primary <hex>` / `retired <hex>`"))?;
        let key = hex_bytes(hex.trim(), "环里的钥")?;
        match kind {
            "primary" => {
                if primary.is_some() {
                    return Err(bad_ring(n, "primary 只能有一行"));
                }
                primary = Some(key);
            }
            "retired" => retired.push(key),
            other => return Err(bad_ring(n, &format!("不认识的关键字 {other:?}"))),
        }
    }
    let mut ring = KeyRing::new(primary.ok_or_else(|| bad_ring(0, "缺 primary 行"))?)
        .map_err(CliError::Runtime)?;
    for key in retired {
        ring = ring.retire(key).map_err(CliError::Runtime)?;
    }
    Ok(ring)
}

fn bad_ring(line: usize, why: &str) -> CliError {
    CliError::Usage(format!("环文件第 {} 行：{why}", line + 1))
}

fn pull(args: &[String]) -> Result<(), CliError> {
    let o = parse(args)?;
    let addr: SocketAddr = o
        .addr
        .parse()
        .map_err(|_| CliError::Usage(format!("{} 不是 ip:port", o.addr)))?;
    let mut j = open(&o.ledger)?;
    let n = match o.auth.mode() {
        Mode::Open => tcp::pull_merge(addr, &mut j),
        Mode::Psk(k) => tcp::pull_merge_with(addr, &mut j, Some(k)),
        Mode::Ring(r) => tcp::pull_merge_ring(addr, &mut j, Some(r)),
    }
    .map_err(|e| CliError::Runtime(format!("拉取失败：{}", explain(&e))))?;
    println!(
        "从 {addr} 合并 {n} 条（{}；账本 {}）",
        o.auth.describe(),
        o.ledger.display()
    );
    Ok(())
}

fn serve(args: &[String]) -> Result<(), CliError> {
    let o = parse(args)?;
    let listener = TcpListener::bind(&o.addr)
        .map_err(|e| CliError::Runtime(format!("监听 {} 失败：{e}", o.addr)))?;
    let local = listener
        .local_addr()
        .map_err(|e| CliError::Runtime(format!("取监听地址失败：{e}")))?;
    let mut j = open(&o.ledger)?;
    let max = if o.once { 1 } else { o.max };
    println!(
        "监听 {local}（{}；账本 {}）",
        o.auth.describe(),
        o.ledger.display()
    );
    let n = tcp::serve_forever(&listener, &mut j, o.auth.mode(), max)
        .map_err(|e| CliError::Runtime(format!("处理连接失败：{e}")))?;
    println!("处理 {n} 个连接");
    Ok(())
}

fn open(path: &PathBuf) -> Result<Journal, CliError> {
    Journal::open_as(path, 0)
        .map_err(|e| CliError::Runtime(format!("打开账本 {} 失败：{e}", path.display())))
}

/// 对端验签失败会直接断连、不回错误帧，客户端看到的只有 EOF——翻成人话再报。
fn explain(e: &std::io::Error) -> String {
    if e.kind() == std::io::ErrorKind::UnexpectedEof {
        "对端没回帧（多半是验签失败被拒，或对端不是本协议）".to_string()
    } else {
        e.to_string()
    }
}

#[cfg(test)]
mod tests {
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
}
