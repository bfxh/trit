//! 复核清单：每行一份证书路径；`#` 注释与空行跳过，相对路径按清单所在目录解析。

use std::path::{Path, PathBuf};

use anyhow::{Result, bail};
use clap::Args;

/// `trit prove --manifest` 的开关：整块 `#[command(flatten)]` 让 `ProveArgs` 只多一行。
#[derive(Debug, Args)]
pub(crate) struct ManifestArgs {
    /// 按清单复核：每行一份证书路径，相对清单所在目录解析；`#` 开头与空行跳过。
    #[arg(long, value_name = "FILE", conflicts_with_all = ["left", "right", "check", "gf2", "gf3", "int", "mod_n", "witness", "cert"])]
    pub(crate) manifest: Option<PathBuf>,
}

impl ManifestArgs {
    pub(crate) fn path(&self) -> Option<&Path> {
        self.manifest.as_deref()
    }
}

pub(crate) fn read(path: &Path) -> Result<Vec<PathBuf>> {
    if path.as_os_str() == "-" {
        bail!("清单要从文件读：`--manifest -` 没有所在目录，相对路径无从解析");
    }
    let text = std::fs::read_to_string(path)
        .map_err(|error| anyhow::anyhow!("读不了清单 {}：{error}", path.display()))?;
    let base = path.parent().unwrap_or(Path::new("."));
    let mut paths: Vec<PathBuf> = Vec::new();
    for (index, raw) in text.lines().enumerate() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let entry = base.join(line);
        if paths.iter().any(|seen| seen == &entry) {
            bail!("清单第 {} 行与前面重复：{line}", index + 1);
        }
        paths.push(entry);
    }
    if paths.is_empty() {
        bail!(
            "清单 {} 里没有证书：每行一份路径，`#` 开头是注释",
            path.display()
        );
    }
    Ok(paths)
}
