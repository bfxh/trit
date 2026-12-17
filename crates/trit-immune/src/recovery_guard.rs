//! recovery 快照边界：快照里只认真实目录/普通文件，源路径不跟随符号链接。

use std::fs;
use std::io;
use std::path::{Component, Path, PathBuf};

fn corrupt(message: String) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, message)
}

/// 递归收集目录下的相对路径；符号链接与特殊文件一律判为损坏快照，不跟随。
pub(super) fn collect_rel_paths(dir: &Path) -> io::Result<Vec<PathBuf>> {
    let mut out = Vec::new();
    walk(dir, dir, &mut out)?;
    out.sort();
    Ok(out)
}

fn walk(root: &Path, cur: &Path, out: &mut Vec<PathBuf>) -> io::Result<()> {
    for entry in fs::read_dir(cur)? {
        let entry = entry?;
        let path = entry.path();
        let file_type = entry.file_type()?;
        if file_type.is_symlink() {
            return Err(corrupt(format!("快照含符号链接：{}", path.display())));
        }
        if file_type.is_dir() {
            walk(root, &path, out)?;
        } else if file_type.is_file() {
            out.push(path.strip_prefix(root).unwrap_or(&path).to_path_buf());
        } else {
            return Err(corrupt(format!("快照含非普通文件：{}", path.display())));
        }
    }
    Ok(())
}

/// 快照源判定：祖先目录必须是 `base` 下的真实目录，最终项必须是普通文件；
/// 符号链接/特殊文件跳过，祖先链接直接报错（避免把包外文件读进备份）。
pub(super) fn source_is_regular(base: &Path, rel: &Path) -> io::Result<bool> {
    let mut cur = base.to_path_buf();
    if let Some(parent) = rel.parent() {
        for component in parent.components() {
            let Component::Normal(part) = component else {
                return Ok(false);
            };
            cur.push(part);
            match fs::symlink_metadata(&cur) {
                Ok(meta) if meta.file_type().is_dir() => {}
                Ok(meta) if meta.file_type().is_symlink() => {
                    return Err(corrupt(format!("快照源目录 {} 是符号链接", cur.display())))
                }
                Ok(_) => return Ok(false),
                Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(false),
                Err(error) => return Err(error),
            }
        }
    }
    match fs::symlink_metadata(base.join(rel)) {
        Ok(meta) if meta.file_type().is_file() => Ok(true),
        Ok(_) => Ok(false),
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(false),
        Err(error) => Err(error),
    }
}

pub(super) fn count_files(dir: &Path) -> io::Result<usize> {
    Ok(collect_rel_paths(dir)?.len())
}
