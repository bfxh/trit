//! `scan <目录>`：把一棵目录树里的方案全验一遍，按比值（rank ÷ m·n·k）从省到贵排表。
//!
//! 目录仓库（`matmul-explicit-schemes`）一个 `r10/` 就有几百份方案，靠手点不现实；
//! 这里把“读文件 → 识别格式 → 精确验证 → 排序”串成一条命令，失败项单独列在
//! 末尾并让退出码非零——只要有一份验不过，整次扫描就是红的。

use std::path::{Path, PathBuf};
use std::process::ExitCode;

use trit_tensor::{Certificate, catalog, certify};

pub fn run(args: &[String]) -> ExitCode {
    let Some(root) = args.iter().find(|arg| !arg.starts_with("--")) else {
        eprintln!("用法：trit-tensor scan <目录>");
        return ExitCode::from(2);
    };
    let root = Path::new(root);
    let mut paths = Vec::new();
    walk(root, &mut paths);
    if paths.is_empty() {
        eprintln!("{} 里没有 .json 方案", root.display());
        return ExitCode::from(2);
    }
    let mut rows: Vec<Row> = paths.into_iter().map(Row::new).collect();
    rows.sort_by(|a, b| a.ratio().total_cmp(&b.ratio()));
    for row in &rows {
        match &row.outcome {
            Ok(cert) if cert.ok => println!(
                "{:.6}  {}×{}×{} r{}  加 {}  ≤{} bit  指数 {:.6}  {}",
                cert.ratio,
                cert.m,
                cert.n,
                cert.k,
                cert.rank,
                cert.additions,
                cert.max_coeff_bits,
                cert.exponent.unwrap_or(f64::NAN),
                shorten(&row.path, root).display()
            ),
            Ok(cert) => println!(
                "坏点       {}  {}",
                shorten(&row.path, root).display(),
                bad(cert)
            ),
            Err(error) => println!("错误       {}  {error}", shorten(&row.path, root).display()),
        }
    }
    let passed = rows
        .iter()
        .filter(|row| matches!(&row.outcome, Ok(cert) if cert.ok))
        .count();
    println!(
        "扫了 {} 个方案：合格 {passed}，失败 {}",
        rows.len(),
        rows.len() - passed
    );
    if passed == rows.len() {
        ExitCode::SUCCESS
    } else {
        ExitCode::from(1)
    }
}

struct Row {
    path: PathBuf,
    outcome: Result<Certificate, String>,
}

impl Row {
    fn new(path: PathBuf) -> Self {
        let outcome = std::fs::read_to_string(&path)
            .map_err(|error| format!("读取失败：{error}"))
            .and_then(|text| catalog::parse(&text).map_err(|error| error.to_string()))
            .and_then(|scheme| certify(&scheme).map_err(|error| error.to_string()));
        Self { path, outcome }
    }

    fn ratio(&self) -> f64 {
        match &self.outcome {
            Ok(cert) if cert.ok => cert.ratio,
            _ => f64::INFINITY,
        }
    }
}

fn walk(dir: &Path, out: &mut Vec<PathBuf>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            walk(&path, out);
        } else if path.extension().is_some_and(|ext| ext == "json") {
            out.push(path);
        }
    }
}

fn shorten<'a>(path: &'a Path, root: &Path) -> &'a Path {
    path.strip_prefix(root).unwrap_or(path)
}

fn bad(cert: &Certificate) -> String {
    match &cert.first_bad {
        Some(bad) => format!(
            "坏点 (i={}, j={}, l={}) 得 {}，应为 1",
            bad.i, bad.j, bad.l, bad.got
        ),
        None => format!("只验过 {}/{} 三元组", cert.checked, cert.total),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn scratch(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("trit-scan-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(dir.join("嵌套")).expect("建临时目录");
        dir
    }

    #[test]
    fn scan_sees_nested_directories_and_flags_broken_files() {
        let dir = scratch("walk");
        std::fs::write(
            dir.join("strassen.json"),
            include_str!("../schemes/strassen_2x2x2.json"),
        )
        .expect("写方案");
        std::fs::write(
            dir.join("嵌套/naive.json"),
            include_str!("../schemes/naive_2x2x2.json"),
        )
        .expect("写方案");
        std::fs::write(dir.join("broken.json"), "{ 不是 JSON").expect("写坏文件");
        let mut paths = Vec::new();
        walk(&dir, &mut paths);
        assert_eq!(paths.len(), 3, "嵌套目录里的方案也要扫到");
        let mut rows: Vec<Row> = paths.into_iter().map(Row::new).collect();
        rows.sort_by(|a, b| a.ratio().total_cmp(&b.ratio()));
        assert!(rows[0].ratio() < rows[2].ratio(), "按比值从省到贵");
        assert!(
            rows.iter().any(|row| row.outcome.is_err()),
            "坏文件要浮出来"
        );
        let _ = std::fs::remove_dir_all(&dir);
    }
}
