//! 清单/索引路径闸门：只接受单一相对文件名，解析后必须仍在基准目录内。

use std::path::{Component, Path, PathBuf};

pub fn field(txt: &str, key: &str) -> Option<String> {
    let pat = format!("\"{key}\": \"");
    let i = txt.find(&pat)? + pat.len();
    let rest = &txt[i..];
    let end = rest.find('"')?;
    Some(rest[..end].to_string())
}

pub fn number(txt: &str, key: &str) -> Option<f64> {
    let pat = format!("\"{key}\": ");
    let i = txt.find(&pat)? + pat.len();
    let rest = &txt[i..];
    let end = rest
        .find(|c: char| !(c.is_ascii_digit() || c == '.' || c == '-' || c == 'e' || c == '+'))
        .unwrap_or(rest.len());
    rest[..end].parse().ok()
}

pub fn paths(pack: &Path, root: &Path, entry: &str) -> Result<(PathBuf, PathBuf), String> {
    safe_name(entry)?;
    let ttx = pack.join(format!("{}.ttx", entry.trim_end_matches(".png")));
    let png = root.join(entry);
    if !contained(pack, &ttx) {
        return Err(format!("TTX 路径越出产包: {}", ttx.display()));
    }
    if !contained(root, &png) {
        return Err(format!("PNG 路径越出语料目录: {}", png.display()));
    }
    Ok((ttx, png))
}

fn safe_name(name: &str) -> Result<(), String> {
    let path = Path::new(name);
    let mut components = path.components();
    if path.is_absolute()
        || !matches!(components.next(), Some(Component::Normal(_)))
        || components.next().is_some()
    {
        return Err(format!("索引名不是单一相对文件名: {name}"));
    }
    Ok(())
}

pub fn contained(base: &Path, path: &Path) -> bool {
    path.canonicalize()
        .map(|resolved| resolved.starts_with(base))
        .unwrap_or(false)
}
