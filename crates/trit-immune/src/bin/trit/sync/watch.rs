//! `--watch`：把增量拉取串成常驻循环（边缘机跟着主库走，不用在外面套 `cron`/`while`）。
//!
//! 每轮一条独立连接：拉差集 → 合并 → 打印本轮条数。可重试错误不退出（打一行、等下一轮），
//! 协议/验签错误一次就停（退出码 3）——同一条链路再试一次结果只会一样。

use std::net::SocketAddr;
use std::path::Path;
use std::time::Duration;

use trit_immune::sync::tcp::{self, Mode};
use trit_immune::Journal;

use super::pull::explain;
use super::retry;
use super::CliError;

/// 一轮（或一巡）拉取要用的东西。测试只需要摆这几位。
pub(super) struct Job<'a> {
    pub addr: SocketAddr,
    /// `--retry` 给的额外重试次数。
    pub extra: usize,
    /// `--watch` 的间隔秒数；`None` = 只跑一轮。
    pub interval: Option<u64>,
    /// 跑几轮就收工（测试用）；`None` = 不停。
    pub rounds: Option<u64>,
    pub ledger: &'a Path,
    /// 认证形态的人话描述（`--psk-hex` / `--ring-file` / 明文）。
    pub what: &'a str,
}

impl Job<'_> {
    /// 按 `interval`/`rounds` 跑，返回每轮拿回的条数（给测试断言用）。
    pub(super) fn run(&self, j: &mut Journal, mode: Mode<'_>) -> Result<Vec<usize>, CliError> {
        let mut got = Vec::new();
        let mut round = 0u64;
        loop {
            round += 1;
            match retry::run(self.extra, || tcp::pull_delta(self.addr, j, mode)) {
                Ok(n) => {
                    self.say(round, n);
                    got.push(n);
                }
                Err(e) if !retry::retryable(&e) => {
                    eprintln!("不可重试，停止：{}", explain(&e));
                    std::process::exit(3);
                }
                // 只跑一轮时，重试用尽就是失败（运维要看退出码）；常驻时打一行接着等。
                Err(e) if self.interval.is_none() => {
                    return Err(CliError::Runtime(format!("增量拉取失败：{}", explain(&e))));
                }
                Err(e) => eprintln!("第 {round} 轮失败（可重试）：{}", explain(&e)),
            }
            let done = self.interval.is_none() || self.rounds.is_some_and(|r| round >= r);
            if done {
                return Ok(got);
            }
            std::thread::sleep(Duration::from_secs(self.interval.unwrap_or(0)));
        }
    }

    fn say(&self, round: u64, n: usize) {
        let tail = format!("{}；账本 {}", self.what, self.ledger.display());
        match self.interval {
            None => println!("从 {} 增量拿回 {n} 条（{tail}）", self.addr),
            Some(_) => println!("第 {round} 轮：从 {} 增量拿回 {n} 条（{tail}）", self.addr),
        }
    }
}

/// 剥出 `--watch` / `--interval N`；返回（其余参数，`Some(间隔秒数)` 表示常驻）。
///
/// `--interval` 不给 `--watch` 直接报错：那种组合只会让人以为「已经常驻了」。
pub(super) fn split(args: &[String]) -> Result<(Vec<String>, Option<u64>), String> {
    let mut out = Vec::with_capacity(args.len());
    let mut watch = false;
    let mut saw_interval = false;
    let mut secs = 60u64;
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "--watch" => {
                watch = true;
                i += 1;
            }
            "--interval" => {
                let v = args.get(i + 1).ok_or("--interval 需要跟一个秒数")?;
                secs = v.parse().map_err(|_| "--interval 需要跟一个整数秒")?;
                saw_interval = true;
                i += 2;
            }
            other => {
                out.push(other.to_string());
                i += 1;
            }
        }
    }
    if saw_interval && !watch {
        return Err("--interval 只在 --watch 下有意义".into());
    }
    Ok((out, if watch { Some(secs) } else { None }))
}

#[cfg(test)]
#[path = "watch_tests.rs"]
mod tests;
