//! HDL 真仿真（M2 缺口补齐）：生成自检 testbench，交给 iverilog/vvp 跑。
//!
//! 为什么不在 Rust 里再写一个解释器：M2 的 `design.v` 只被测试内位级解释器验过，
//! 那证明的是"我生成的式子符合我的理解"。这里把同一份 `design.v` 交给独立 HDL 工具，
//! 逐行比对 `expected.mem`（2 bit/行：`{y_p,y_n}`）——工具链不同，错误才有机会暴露。
//!
//! 测试平台用数组存输入轨，循环遍历 0..3^n；不展开 3^n 行，12 变量也能生成。
//! `TRIT_HDL_SAMPLE=N` 只抽稀 HDL 侧检查行数，供交互调试；Rust 真值表仍全量。

mod testbench;

pub use testbench::expected_mem;

use std::env;
use std::fs;
use std::path::Path;
use std::process::Command;

use anyhow::{Context, Result, bail};
use trit_core::value::Ternary;

/// 读取 `TRIT_HDL_SAMPLE` 并换算成逐行步长；未设置时为 1（全量）。
fn stride_for(rows: usize, requested: Option<usize>) -> Result<usize> {
    let Some(requested) = requested else {
        return Ok(1);
    };
    if requested == 0 {
        bail!("TRIT_HDL_SAMPLE 必须是正整数");
    }
    Ok(if requested >= rows {
        1
    } else {
        rows.div_ceil(requested).max(1)
    })
}

/// 生成自检 testbench；`TRIT_HDL_SAMPLE` 控制抽样行数。
pub fn testbench(vars: &[String], values: &[Ternary]) -> Result<String> {
    let requested = env::var_os("TRIT_HDL_SAMPLE")
        .map(|raw| {
            raw.to_string_lossy()
                .trim()
                .parse::<usize>()
                .with_context(|| format!("TRIT_HDL_SAMPLE={raw:?} 不是正整数"))
        })
        .transpose()?;
    let stride = stride_for(values.len(), requested)?;
    Ok(testbench::render(vars, values, stride))
}

/// 跑 iverilog + vvp；返回 vvp 的最后一行（`OK N rows`）。
pub fn verify(out_dir: &Path) -> Result<String> {
    let iverilog = env::var("TRIT_IVERILOG").unwrap_or_else(|_| "iverilog".to_string());
    let vvp = env::var("TRIT_VVP").unwrap_or_else(|_| "vvp".to_string());
    let compile = Command::new(&iverilog)
        .args(["-g2012", "-o", "design.vvp", "design_tb.v", "design.v"])
        .current_dir(out_dir)
        .output()
        .with_context(|| {
            format!("找不到 HDL 仿真器 {iverilog:?}（安装 icarus-verilog，或设置 TRIT_IVERILOG）")
        })?;
    if !compile.status.success() {
        bail!(
            "iverilog 编译 design.v/design_tb.v 失败：\n{}",
            String::from_utf8_lossy(&compile.stderr)
        );
    }
    let run = Command::new(&vvp)
        .arg("design.vvp")
        .current_dir(out_dir)
        .output()
        .context("找不到 vvp（与 iverilog 同目录；可用 TRIT_VVP 指定）")?;
    let stdout = String::from_utf8_lossy(&run.stdout);
    if !run.status.success() {
        bail!(
            "HDL 仿真失败（退出 {}）：\n{}\n{}",
            run.status.code().unwrap_or(-1),
            stdout,
            String::from_utf8_lossy(&run.stderr)
        );
    }
    let ok_line = stdout
        .lines()
        .map(str::trim)
        .find(|line| line.starts_with("OK "))
        .map(str::to_string);
    let Some(ok_line) = ok_line else {
        bail!("HDL 仿真没有给出 OK（输出：{stdout}）");
    };
    fs::remove_file(out_dir.join("design.vvp")).ok();
    Ok(ok_line)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn expected_mem_encodes_rails() {
        assert_eq!(
            expected_mem(&[Ternary::True, Ternary::False, Ternary::Unknown]),
            "2
1
0
"
        );
    }

    #[test]
    fn sample_stride_is_bounded() {
        assert_eq!(stride_for(27, None).unwrap(), 1);
        assert_eq!(stride_for(27, Some(27)).unwrap(), 1);
        assert_eq!(stride_for(27, Some(5)).unwrap(), 6);
        assert_eq!(stride_for(27, Some(1)).unwrap(), 27);
        assert!(stride_for(27, Some(0)).is_err());
    }
}
