//! `trit lock`：依赖坐标入账（从 `bin/trit.rs` 拆出，那支已顶到行数上限）。
//!
//! 把 `Cargo.lock` 里实际解析到的每个依赖立成 0 态坐标节点，并连一条「消费 → 本仓根」
//! 的边；`--build` 给 feature/构建参数指纹（`Cargo.lock` 不记 feature 集）。

use super::{CliError, DEFAULT_LEDGER};
use std::path::PathBuf;
use trit_immune::{coords, supply, Journal};

/// `trit lock <Cargo.lock> [-f file] [--build X]`：**依赖坐标入账**。
///
/// 外部事实入账，未验证不算安全：库被打穿时，本仓的门禁与有效裁决直接看见。
/// 幂等：同坐标再跑不重复建节点。
pub(super) fn cmd_lock(args: &[String]) -> Result<(), CliError> {
    // 参数惯例与 merge / sync-git 一致：位置参数在前、`-f` 在后也要认。
    // 只走 split_ledger（认首位 `-f`）会把账本静默换成默认名——坐标写进别的文件。
    let mut path = PathBuf::from(DEFAULT_LEDGER);
    let mut build: Option<String> = None;
    let mut lock_arg: Option<String> = None;
    let mut i = 0usize;
    while i < args.len() {
        match args[i].as_str() {
            "-f" => {
                let v = args
                    .get(i + 1)
                    .ok_or_else(|| CliError::Usage("-f 需要跟一个文件".into()))?;
                path = PathBuf::from(v);
                i += 2;
            }
            "--build" => {
                let v = args
                    .get(i + 1)
                    .ok_or_else(|| CliError::Usage("--build 需要跟一个值".into()))?;
                build = Some(v.clone());
                i += 2;
            }
            other if other.starts_with('-') => i += 1,
            other => {
                if lock_arg.is_none() {
                    lock_arg = Some(other.to_string());
                }
                i += 1;
            }
        }
    }
    let lock_arg = lock_arg.ok_or_else(|| CliError::Usage("lock 需要 <Cargo.lock>".into()))?;
    let text = std::fs::read_to_string(&lock_arg)
        .map_err(|e| CliError::Runtime(format!("读 {lock_arg} 失败：{e}")))?;
    let pins = supply::parse_lock(&text);
    let mut j = Journal::open_as(&path, 0)
        .map_err(|e| CliError::Runtime(format!("打开账本 {} 失败：{e}", path.display())))?;
    let report = coords::attach_pins(&mut j, &pins, build.as_deref())
        .map_err(|e| CliError::Runtime(format!("坐标入账失败：{e}")))?;
    println!(
        "坐标入账 {} 条：新建 {}，复用 {}（账本 {}）",
        report.all.len(),
        report.created.len(),
        report.reused,
        path.display()
    );
    for (n, c) in &report.created {
        println!("  #{:02} {}", n.0, c.key());
    }
    drop(j.into_dag().map_err(|e| CliError::Runtime(e.to_string()))?);
    Ok(())
}
