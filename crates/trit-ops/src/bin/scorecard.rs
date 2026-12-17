//! 成绩单：把 trit-ops 的内核读数连同机器指纹打成一张可复算的 Markdown 页。
//!
//! stdout 只有 Markdown（进度走 stderr），`--out <路径>` 直写文件（走 trit-fsguard）。
//!
//! **为什么连机器指纹一起打**：换机器、换线程数、关掉 AVX2，读数能差几倍；不写清机器，读数就只是故事。

use std::fmt::Write as _;

use trit_ops::bench::{Measurement, measure_rounds};
use trit_ops::pool;
use trit_ops::shape::arg_usize;

#[path = "scorecard/fingerprint.rs"]
mod fingerprint;

use fingerprint::{cpu_name, git_state, toolchain, utc_stamp};

#[cfg(test)]
#[path = "../../tests/support/scorecard_unit.rs"]
mod tests_only;

/// 内存墙形状：≈1.34 亿权重，工作集远超缓存。真实 decode 就在这个区间。
const WALL_ROWS: usize = 131_072;
/// 内存墙形状列数。
const WALL_COLS: usize = 1024;
/// 小形状：SmolLM2-135M 的 q/o 投影，576 维，常驻 L2，测的是计算不是带宽。
const SMALL_ROWS: usize = 576;
/// 小形状列数。
const SMALL_COLS: usize = 576;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let threads = arg_usize(&args, "--threads").unwrap_or(8).max(1);
    let rounds = arg_usize(&args, "--rounds").unwrap_or(9).max(2);
    let wall_iters = arg_usize(&args, "--iters").unwrap_or(3).max(1);
    let small_iters = arg_usize(&args, "--small-iters").unwrap_or(200).max(1);
    let out = arg_value(&args, "--out");

    pool::set_threads(threads);
    let avx2 = trit_ops::simd::avx2();
    eprintln!("线程 = {threads}，AVX2 = {avx2}，{rounds} 轮");

    let (small, small_hist) = timed("小形状", SMALL_ROWS, SMALL_COLS, small_iters, rounds);
    let (wall, wall_hist) = timed("内存墙", WALL_ROWS, WALL_COLS, wall_iters, rounds);

    let best = best_ratio(&wall);
    let mut page = String::new();
    write_head(&mut page, threads, avx2, rounds, best);
    write_wall_table(&mut page, &wall, &wall_hist, wall_iters);
    write_small_table(&mut page, &small, &small_hist, small_iters);
    write_negative(&mut page, &small);
    write_reproduce(&mut page, rounds, wall_iters, small_iters);
    write_scope(&mut page);

    match out {
        Some(path) => {
            let path = std::path::Path::new(&path);
            // 裸 fs::write 会被输出闸门判红：走 trit-fsguard，拒绝符号链接/硬链接/非普通文件。
            trit_fsguard::save::write(path, page.as_bytes(), "成绩单")
                .unwrap_or_else(|err| panic!("写成绩单失败：{err}"));
            eprintln!("已写入 {}", path.display());
        }
        None => print!("{page}"),
    }
}

/// 预热一轮（丢弃）+ 轮转测量。
///
/// 第一轮要替整块权重付缺页和频率爬坡的钱，读数能低到后几轮的三分之一。
/// 把它单独标出来丢掉，不是为了让数字好看，而是让每一轮都落在同一台机器的
/// 同一状态上——留下它反而会让「轮间极差」变成在量冷启动。
fn timed(
    label: &str,
    rows: usize,
    cols: usize,
    iters: usize,
    rounds: usize,
) -> (Vec<Measurement>, Vec<Vec<Measurement>>) {
    eprintln!("{label} {rows}×{cols}：预热一轮（丢弃）…");
    let mut history: Vec<Vec<Measurement>> = Vec::with_capacity(rounds + 1);
    let _ = measure_rounds(rows, cols, iters, rounds + 1, |r, ms| {
        let cells: Vec<String> = ms.iter().map(|m| format!("{:.1}", m.gmac_s)).collect();
        let note = if r == 0 {
            "（预热，不计入）"
        } else {
            ""
        };
        eprintln!(
            "  [轮 {}/{}]{} {}",
            r + 1,
            rounds + 1,
            note,
            cells.join("  ")
        );
        history.push(ms.to_vec());
    });
    let kept = history.split_off(1);
    (median_from(&kept, (rows * cols) as f64), kept)
}

/// 逐内核取「每轮 ns」的中位数，再据此重算 GMAC/s 与带宽。
fn median_from(rounds: &[Vec<Measurement>], macs: f64) -> Vec<Measurement> {
    let Some(first) = rounds.first() else {
        return Vec::new();
    };
    (0..first.len())
        .map(|k| {
            let mut ns: Vec<f64> = rounds.iter().map(|r| r[k].ns).collect();
            ns.sort_by(|a, b| a.partial_cmp(b).expect("有限值"));
            let med = ns[ns.len() / 2];
            Measurement {
                name: first[k].name.clone(),
                ns: med,
                gmac_s: macs / med,
                gbs: macs * first[k].bytes_per_weight / med,
                bytes_per_weight: first[k].bytes_per_weight,
                max_err: rounds.iter().map(|r| r[k].max_err).fold(0.0f32, f32::max),
            }
        })
        .collect()
}

/// 除 f32 基线外最快的那个内核及其倍数。
fn best_ratio(med: &[Measurement]) -> (String, f64) {
    let base = med.first().map(|m| m.gmac_s).unwrap_or(f64::NAN);
    med.iter()
        .skip(1)
        .map(|m| (m.name.clone(), m.gmac_s / base))
        .fold(("—".to_string(), 0.0), |acc, cur| {
            if cur.1 > acc.1 { cur } else { acc }
        })
}

fn write_head(out: &mut String, threads: usize, avx2: bool, rounds: usize, best: (String, f64)) {
    let (release, host) = toolchain();
    let cores = std::thread::available_parallelism()
        .map(|n| n.get().to_string())
        .unwrap_or_else(|_| "未知".to_string());
    let _ = writeln!(out, "# 三值算子成绩单\n");
    let _ = writeln!(
        out,
        "> 读数不靠形容词：同一台机器、同一条命令、{rounds} 轮取中位数，\
         每个形状先跑一轮预热并丢弃。本页由 `cargo run --release -p trit-ops --features bench-tools --bin scorecard` 生成，没有手抄。\n"
    );
    let _ = writeln!(
        out,
        "**一句话**：内存墙形状 {WALL_ROWS}×{WALL_COLS} 下，{} 比 f32 基线快 **{:.2}×**。\n",
        best.0, best.1
    );
    let _ = writeln!(out, "## 机器指纹\n");
    let _ = writeln!(out, "| 项 | 值 |");
    let _ = writeln!(out, "|---|---|");
    let _ = writeln!(out, "| CPU | {} |", cpu_name());
    let _ = writeln!(out, "| 逻辑核数 | {cores} |");
    let _ = writeln!(out, "| 参与线程 | {threads} |");
    let _ = writeln!(out, "| AVX2 | {} |", if avx2 { "启用" } else { "未启用" });
    let _ = writeln!(out, "| 目标三元组 | {host} |");
    let _ = writeln!(out, "| rustc | {release} |");
    let _ = writeln!(
        out,
        "| 平台 | {} / {} |",
        std::env::consts::OS,
        std::env::consts::ARCH
    );
    let _ = writeln!(out, "| 代码版本 | {} |", git_state());
    let _ = writeln!(out, "| 生成时间 | {} |\n", utc_stamp());
}

fn write_wall_table(
    out: &mut String,
    med: &[Measurement],
    history: &[Vec<Measurement>],
    iters: usize,
) {
    let _ = writeln!(
        out,
        "## 主表：内存墙 {WALL_ROWS}×{WALL_COLS}（{} M 权重，每轮 {iters} 遍）\n",
        WALL_ROWS * WALL_COLS / 1_000_000
    );
    let _ = writeln!(
        out,
        "工作集约 {} MB，远超 L3——这一栏测的是「权重从内存搬到核心」的速度，\
         也就是真实模型 decode 天天撞上的那堵墙。\n",
        WALL_ROWS * WALL_COLS * 4 / 1_000_000
    );
    let _ = writeln!(
        out,
        "| 内核 | GMAC/s | 相对 f32 | 有效带宽 GB/s | 字节/权重 | 轮间半 IQR |"
    );
    let _ = writeln!(out, "|---|---:|---:|---:|---:|---:|");
    let base = med.first().map(|m| m.gmac_s).unwrap_or(f64::NAN);
    for (k, m) in med.iter().enumerate() {
        let _ = writeln!(
            out,
            "| {} | {:.2} | {:.2}× | {:.1} | {:.2} | {} |",
            m.name,
            m.gmac_s,
            m.gmac_s / base,
            m.gbs,
            m.bytes_per_weight,
            spread(history, k)
        );
    }
    let _ = writeln!(out);
    let _ = writeln!(
        out,
        "字节/权重 = 每存一个权重摊到的字节数，直接决定带宽压力：\
         f32 4 B、f16 2 B、Q4_0 0.5 B、三值 0.25 B（tryte 打包 0.2 B）。\
         同一个 GMAC/s 下，字节越少越先摸到带宽上限。\n"
    );
}

fn write_small_table(
    out: &mut String,
    med: &[Measurement],
    history: &[Vec<Measurement>],
    iters: usize,
) {
    let _ = writeln!(
        out,
        "## 对照：小形状 {SMALL_ROWS}×{SMALL_COLS}（{iters} 次/内核）\n"
    );
    let _ = writeln!(
        out,
        "这个形状整个塞进 L2，带宽不是瓶颈，比的是纯计算吞吐。\
         这里 f32 往往反超——把这一栏放进来，是因为它对我们不利，\
         而一张只挑有利形状的榜没有说服力。\n"
    );
    let _ = writeln!(
        out,
        "| 内核 | GMAC/s | 相对 f32 | 有效带宽 GB/s | 字节/权重 | 轮间半 IQR |"
    );
    let _ = writeln!(out, "|---|---:|---:|---:|---:|---:|");
    let base = med.first().map(|m| m.gmac_s).unwrap_or(f64::NAN);
    for (k, m) in med.iter().enumerate() {
        let _ = writeln!(
            out,
            "| {} | {:.2} | {:.2}× | {:.1} | {:.2} | {} |",
            m.name,
            m.gmac_s,
            m.gmac_s / base,
            m.gbs,
            m.bytes_per_weight,
            spread(history, k)
        );
    }
    let _ = writeln!(out);
    let _ = writeln!(
        out,
        "小形状的波动通常比内存墙大：单次只有几十微秒，调度和频率都能插一脚。\
         表里给的是「半 IQR 相对中位数」——比 min–max 耐单点毛刺，也别拿它当精度承诺。\n"
    );
}

fn spread(history: &[Vec<Measurement>], k: usize) -> String {
    if history.len() < 3 {
        return "—".to_string();
    }
    let mut v: Vec<f64> = history.iter().map(|r| r[k].gmac_s).collect();
    v.sort_by(|a, b| a.partial_cmp(b).expect("有限值"));
    let n = v.len();
    let med = v[n / 2];
    // 半 IQR 相对中位数：比 min–max 耐单点毛刺，仍能看出「稳不稳」。
    let p25 = v[(n - 1) / 4];
    let p75 = v[3 * (n - 1) / 4];
    format!("±{:.1}%", (p75 - p25) / med * 50.0)
}

fn write_negative(out: &mut String, med: &[Measurement]) {
    let _ = writeln!(out, "## 负结果与成本结构\n");
    let base = med.first().map(|m| m.gmac_s).unwrap_or(f64::NAN);
    match med.iter().find(|m| m.name.contains("标量")) {
        Some(m) => {
            let _ = writeln!(
                out,
                "- **双导轨标量 {:.2}× f32**：负结果，存档。标量路径没有性能优势，\
                 留着只是为了给 SIMD 路径做逐位正确性对照——不藏。",
                m.gmac_s / base
            );
        }
        None => {
            let _ = writeln!(out, "- 本次未测到双导轨标量内核。");
        }
    }
    let _ = writeln!(
        out,
        "- **tryte 拆表**：建表从 243 项降到 36 项，查表走两级索引。具体 ns 用 \
         `bench --split` 现测：那是单次读数，两次跑能差数倍，本页不引用它。"
    );
    let _ = writeln!(
        out,
        "- **误差**：三值权重只有 {{-1,0,+1}}，点积不产生量化误差；\
         `max_err` 只对 f16 / Q4_0 这类有损格式非零。\n"
    );
}

fn write_reproduce(out: &mut String, rounds: usize, wall_iters: usize, small_iters: usize) {
    let _ = writeln!(out, "## 复算\n");
    let _ = writeln!(
        out,
        "在仓库根目录执行（只要 Rust 工具链，无第三方依赖）：\n"
    );
    let _ = writeln!(out, "```text");
    let _ = writeln!(
        out,
        "cargo run --release -p trit-ops --features bench-tools --bin scorecard"
    );
    let _ = writeln!(
        out,
        "cargo run --release -p trit-ops --features bench-tools --bin scorecard -- --rounds {rounds} --iters {wall_iters} --small-iters {small_iters} --out docs/reference/SCORECARD.md"
    );
    let _ = writeln!(out, "```\n");
    let _ = writeln!(
        out,
        "换线程数加 `--threads N`。读数与机器强相关：换机后请重跑，\
         不要引用本页数字去比另一个平台的结果。\n"
    );
}

fn write_scope(out: &mut String) {
    let _ = writeln!(out, "## 口径边界\n");
    let _ = writeln!(
        out,
        "本页只报 `trit-ops` 的算子内核读数，指标是 GMAC/s 与有效带宽，\
         对照组是同一份代码里的 f32 基线——同进程、同线程池、同形状。"
    );
    let _ = writeln!(
        out,
        "它不与脚本语言运行时、也不与多架构代码生成器共用一张表：\
         那些项目的指标是「相对 CPython 的倍数」「接了哪几个后端」，\
         与「一次 gemv 每秒多少乘加」不可相除。跨项目对照请引用各项目自己的基准页。\n"
    );
    let _ = writeln!(
        out,
        "---\n\n本文件由 `cargo run --release -p trit-ops --features bench-tools --bin scorecard` 生成，请勿手改。"
    );
}

/// 取 `--key value` 的 value。
fn arg_value(args: &[String], key: &str) -> Option<String> {
    args.iter()
        .position(|a| a == key)
        .and_then(|i| args.get(i + 1))
        .cloned()
}
