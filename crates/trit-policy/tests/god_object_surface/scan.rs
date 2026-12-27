use std::collections::BTreeMap;
use std::path::Path;

const SKIP_DIRS: &[&str] = &["target", ".git", "node_modules", "vendor", "__pycache__"];

/// 关键字后必须是空白、`<` 或 `{`，否则 `implementation` 会被当成 `impl`。
fn keyword_rest<'a>(text: &'a str, keyword: &str) -> Option<&'a str> {
    let rest = text.strip_prefix(keyword)?;
    let boundary = rest.is_empty()
        || rest.starts_with(|ch: char| ch.is_whitespace() || ch == '<' || ch == '{');
    boundary.then_some(rest)
}

/// 从一行头部解析出 `(是否 impl, 类型名)`；不是类型/impl 头则返回 `None`。
fn parse_head(line: &str) -> Option<(bool, String)> {
    let text = line.trim_start();
    let impl_rest = keyword_rest(text, "impl").or_else(|| {
        let after = keyword_rest(text, "unsafe")?.trim_start();
        keyword_rest(after, "impl")
    });
    let (is_impl, rest) = if let Some(rest) = impl_rest {
        (true, rest)
    } else {
        let rest = match text.strip_prefix("pub") {
            Some(after) if after.starts_with('(') => {
                let close = after.find(')')?;
                &after[close + 1..]
            }
            Some(after) => after,
            None => text,
        };
        let rest = rest.trim_start();
        if let Some(rest) = keyword_rest(rest, "struct") {
            (false, rest)
        } else {
            let rest = keyword_rest(rest, "enum")?;
            (false, rest)
        }
    };
    let mut rest = rest.trim_start();
    // `impl<T> Foo`：跳过泛型参数。
    if rest.starts_with('<') {
        let close = rest.find('>')?;
        rest = rest[close + 1..].trim_start();
    }
    // `impl Display for Foo`：取 `for` 之后的类型名。
    if let Some(after) = rest.split_once(" for ").map(|(_, after)| after) {
        rest = after.trim_start();
    }
    let name: String = rest
        .chars()
        .take_while(|ch| ch.is_alphanumeric() || *ch == '_')
        .collect();
    (!name.is_empty()).then_some((is_impl, name))
}

fn push_blank(out: &mut Vec<char>, chars: &[char]) {
    for &ch in chars {
        out.push(if ch == '\n' { '\n' } else { ' ' });
    }
}

/// 把注释、字符串和字符字面量替换成空格，保留换行数。
///
/// 花括号深度必须只看真实代码：旧版本直接数原文，注释/字符串里的 `}` 会把深度提前
/// 归零，导致后面的 `impl` 全部漏扫。这里做最小词法清洗（Rust 嵌套块注释、普通/
/// 原始/字节字符串、字符字面量），不解析宏和语义。
fn sanitize_rust(source: &str) -> String {
    let chars: Vec<char> = source.chars().collect();
    let mut out: Vec<char> = Vec::with_capacity(chars.len());
    let mut i = 0usize;
    while i < chars.len() {
        let ch = chars[i];
        if ch == '/' && chars.get(i + 1) == Some(&'/') {
            while i < chars.len() && chars[i] != '\n' {
                out.push(' ');
                i += 1;
            }
            continue;
        }
        if ch == '/' && chars.get(i + 1) == Some(&'*') {
            let mut depth = 1usize;
            out.push(' ');
            out.push(' ');
            i += 2;
            while i < chars.len() && depth > 0 {
                if chars[i] == '/' && chars.get(i + 1) == Some(&'*') {
                    depth += 1;
                    out.push(' ');
                    out.push(' ');
                    i += 2;
                } else if chars[i] == '*' && chars.get(i + 1) == Some(&'/') {
                    depth -= 1;
                    out.push(' ');
                    out.push(' ');
                    i += 2;
                } else {
                    out.push(if chars[i] == '\n' { '\n' } else { ' ' });
                    i += 1;
                }
            }
            continue;
        }

        // 原始字符串：r"..." / r#"..."# / br#"..."# / cr#"..."#。
        let raw_at = if ch == 'r' {
            Some(i)
        } else if matches!(ch, 'b' | 'c') && chars.get(i + 1) == Some(&'r') {
            Some(i + 1)
        } else {
            None
        };
        if let Some(rpos) = raw_at {
            let mut j = rpos + 1;
            while j < chars.len() && chars[j] == '#' {
                j += 1;
            }
            if j < chars.len() && chars[j] == '"' {
                let hashes = j - (rpos + 1);
                let start = i;
                i = j + 1;
                while i < chars.len() {
                    if chars[i] == '"' {
                        let mut k = i + 1;
                        let mut matched = 0usize;
                        while k < chars.len() && chars[k] == '#' && matched < hashes {
                            matched += 1;
                            k += 1;
                        }
                        if matched == hashes {
                            i = k;
                            break;
                        }
                    }
                    i += 1;
                }
                push_blank(&mut out, &chars[start..i]);
                continue;
            }
        }

        // 普通字符串 / 字节字符串 / C 字符串（覆盖引号本身）。
        let string_at = if ch == '"' {
            Some(i)
        } else if matches!(ch, 'b' | 'c') && chars.get(i + 1) == Some(&'"') {
            Some(i + 1)
        } else {
            None
        };
        if let Some(quote) = string_at {
            let start = i;
            i = quote + 1;
            while i < chars.len() {
                if chars[i] == '\\' {
                    i = (i + 2).min(chars.len());
                    continue;
                }
                if chars[i] == '"' {
                    i += 1;
                    break;
                }
                i += 1;
            }
            push_blank(&mut out, &chars[start..i]);
            continue;
        }

        // 字符字面量（与生命周期区分：必须很快遇到闭合单引号）。
        if ch == '\'' {
            if chars.get(i + 1) == Some(&'\\') {
                let mut j = i + 2;
                while j < chars.len() && j <= i + 10 && chars[j] != '\'' {
                    j += 1;
                }
                if chars.get(j) == Some(&'\'') {
                    push_blank(&mut out, &chars[i..=j]);
                    i = j + 1;
                    continue;
                }
            } else if chars.get(i + 2) == Some(&'\'') {
                push_blank(&mut out, &chars[i..=i + 2]);
                i += 3;
                continue;
            }
        }

        out.push(ch);
        i += 1;
    }
    out.into_iter().collect()
}

fn is_pub_field(text: &str) -> bool {
    let Some(rest) = text.trim_start().strip_prefix("pub") else {
        return false;
    };
    if rest.starts_with('(') {
        return false; // pub(crate) 字段不算对外职责面
    }
    rest.trim_start()
        .split_once(':')
        .is_some_and(|(name, _)| !name.trim().is_empty() && !name.contains(' '))
}

fn is_pub_fn(text: &str) -> bool {
    let Some(rest) = text.trim_start().strip_prefix("pub") else {
        return false;
    };
    let mut rest = rest.trim_start();
    // `pub(crate) fn` 不算对外职责面。
    if rest.starts_with('(') {
        return false;
    }
    // 修饰符不改变"一个公开方法"的计数：`pub const fn` / `pub unsafe fn` /
    // `pub async fn` / `pub extern "C" fn` 都必须是职责面的一部分。
    'qualifiers: loop {
        for qualifier in ["async", "const", "unsafe", "extern"] {
            if let Some(after) = rest.strip_prefix(qualifier)
                && after.starts_with(char::is_whitespace)
            {
                rest = after.trim_start();
                continue 'qualifiers;
            }
        }
        break;
    }
    rest.starts_with("fn ")
}

pub(super) fn scan_file(rel: &str, source: &str, caps: &mut BTreeMap<String, usize>) {
    let cleaned = sanitize_rust(source);
    let lines: Vec<&str> = cleaned.lines().collect();
    let mut index = 0usize;
    while index < lines.len() {
        let Some((is_impl, name)) = parse_head(lines[index]) else {
            index += 1;
            continue;
        };
        let mut depth = 0i32;
        let mut started = false;
        let mut count = 0usize;
        let mut cursor = index;
        while cursor < lines.len() {
            let line = lines[cursor];
            let opens = line.matches('{').count() as i32;
            let closes = line.matches('}').count() as i32;
            if !started {
                if opens > 0 {
                    started = true;
                    depth = opens - closes;
                    cursor += 1;
                    continue;
                }
                // 单元/元组结构体没有花括号（`pub struct Foo;` / `pub struct Foo(u8);`）。
                // 旧版会一路扫到文件末尾找 `{`，从而把后面的 impl 全部漏掉。
                if line.contains(';') {
                    cursor += 1;
                    break;
                }
                cursor += 1;
                continue;
            }
            if depth == 1 {
                if is_impl && is_pub_fn(line) {
                    count += 1;
                }
                if !is_impl && is_pub_field(line) {
                    count += 1;
                }
            }
            depth += opens - closes;
            if depth <= 0 {
                cursor += 1;
                break;
            }
            cursor += 1;
        }
        // 同一个类型可能有多个 impl 块；职责面必须**累加**，不能取每块最大值
        // （否则把 40 个方法拆成两个 impl 块就凭空变成 20，等于绕门）。
        let key = format!("{rel}::{}::{name}", if is_impl { "impl" } else { "type" });
        let slot = caps.entry(key).or_insert(0);
        *slot += count;
        index = cursor.max(index + 1);
    }
}

pub(super) fn scan_surface(root: &Path) -> BTreeMap<String, usize> {
    let mut caps = BTreeMap::new();
    let mut stack = vec![root.to_path_buf()];
    while let Some(dir) = stack.pop() {
        let Ok(entries) = std::fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            let name = entry.file_name().to_string_lossy().to_string();
            if path.is_dir() {
                if !SKIP_DIRS.contains(&name.as_str()) {
                    stack.push(path);
                }
                continue;
            }
            if !name.ends_with(".rs") {
                continue;
            }
            let Ok(source) = std::fs::read_to_string(&path) else {
                continue;
            };
            let rel = path
                .strip_prefix(root)
                .unwrap_or(&path)
                .to_string_lossy()
                .replace('\\', "/");
            scan_file(&rel, &source, &mut caps);
        }
    }
    caps
}
