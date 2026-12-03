//! 外部重写器：命令行解析、进程管道与超时。
//!
//! 边界写死在这里：文本走 stdin（UTF-8），结果走 stdout（UTF-8），
//! 退出码非 0 / 超时 / 输出不是 UTF-8 / 空输出一律算失败，调用方据此 fail-closed。


use std::time::Duration;

pub use super::command_run::run_command;
use super::Rewriter;

/// 把命令行拆成 argv：空白分隔，单/双引号内保留空白；引号未闭合直接报错。
pub fn split_command(line: &str) -> Result<Vec<String>, String> {
    let mut out = Vec::new();
    let mut cur = String::new();
    let mut quote: Option<char> = None;
    let mut started = false;
    for c in line.chars() {
        match quote {
            Some(q) if c == q => quote = None,
            Some(_) => cur.push(c),
            None if c == '\'' || c == '"' => {
                quote = Some(c);
                started = true;
            }
            None if c.is_whitespace() => {
                if started {
                    out.push(std::mem::take(&mut cur));
                    started = false;
                }
            }
            None => {
                cur.push(c);
                started = true;
            }
        }
    }
    if quote.is_some() {
        return Err("命令引号未闭合".into());
    }
    if started {
        out.push(cur);
    }
    if out.is_empty() {
        return Err("命令为空".into());
    }
    Ok(out)
}

#[derive(Debug, Clone)]
pub struct CommandRewriter {
    prog: String,
    args: Vec<String>,
    timeout: Duration,
}

impl CommandRewriter {
    pub fn parse(line: &str, timeout: Duration) -> Result<Self, String> {
        if timeout.as_secs() == 0 {
            return Err("--timeout 必须 > 0 秒".into());
        }
        let mut argv = split_command(line)?;
        let prog = argv.remove(0);
        Ok(Self {
            prog,
            args: argv,
            timeout,
        })
    }

    /// 报告里的 `argv` 原件（`[程序, 参数…]`）。
    pub fn argv(&self) -> Vec<String> {
        let mut v = vec![self.prog.clone()];
        v.extend(self.args.iter().cloned());
        v
    }

    pub fn timeout_secs(&self) -> u64 {
        self.timeout.as_secs()
    }
}

impl Rewriter for CommandRewriter {
    fn rewrite(&self, text: &str) -> Result<String, String> {
        run_command(&self.prog, &self.args, text, self.timeout)
    }
}
