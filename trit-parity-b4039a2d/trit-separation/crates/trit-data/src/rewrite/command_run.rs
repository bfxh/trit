//! `run_command`：一次外部重写器调用的进程管道。
//!
//! 三个线程并行推 stdin、收 stdout、收 stderr，主线程轮询截止时间；
//! stdout 按字节收上来再判 UTF-8；stderr 同样按字节收，但只用于失败信息（摘要见 `command_err`），不参与成功判定。

use std::io::{BufReader, Read, Write};
use std::process::Stdio;
use std::time::{Duration, Instant};

/// 跑一次外部命令：stdin 送文本，stdout 当重写结果；stderr 只用于失败信息。
pub fn run_command(
    prog: &str,
    args: &[String],
    text: &str,
    timeout: Duration,
) -> Result<String, String> {
    let mut child = super::kill::command(prog, args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| format!("spawn: {e}"))?;
    let mut stdin = child.stdin.take().ok_or("stdin: 无管道")?;
    let payload = text.to_string();
    let writer = std::thread::spawn(move || {
        let _ = stdin.write_all(payload.as_bytes());
    });
    let reader = child.stdout.take().ok_or("stdout: 无管道")?;
    let out_reader = std::thread::spawn(move || {
        let mut buf = Vec::new();
        let _ = BufReader::new(reader).read_to_end(&mut buf);
        buf
    });
    let err_reader = child.stderr.take().ok_or("stderr: 无管道")?;
    let err_thread = std::thread::spawn(move || {
        let mut buf = Vec::new();
        let _ = BufReader::new(err_reader).read_to_end(&mut buf);
        buf
    });
    let deadline = Instant::now() + timeout;
    let status = loop {
        match child.try_wait() {
            Ok(Some(s)) => break s,
            Ok(None) => {}
            Err(e) => return Err(format!("wait: {e}")),
        }
        if Instant::now() >= deadline {
            super::kill::tree(&mut child);
            return Err(format!("timeout: 超过 {}s", timeout.as_secs()));
        }
        std::thread::sleep(Duration::from_millis(10));
    };
    let _ = writer.join();
    let bytes = out_reader.join().unwrap_or_default();
    let err = err_thread.join().unwrap_or_default();
    if status.code() != Some(0) {
        let code = status
            .code()
            .map(|c| c.to_string())
            .unwrap_or_else(|| "signal".into());
        return Err(format!("exit: {code} {}", super::command_err::stderr_text(&err)));
    }
    let out = match String::from_utf8(bytes) {
        Ok(text) => text,
        Err(e) => {
            let valid = e.utf8_error().valid_up_to();
            let total = e.into_bytes().len();
            return Err(format!(
                "not-utf8: stdout 有 {total} 字节，但只有前 {valid} 字节是 UTF-8 \
                 （重写器须按 UTF-8 写 stdout；Windows PowerShell 默认按控制台码页转码）"
            ));
        }
    };
    let out = out.trim_end_matches(['\n', '\r']).to_string();
    if out.trim().is_empty() {
        return Err("empty: 重写器没有输出".into());
    }
    Ok(out)
}
