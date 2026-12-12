//! 证书入口的统一读法：路径写 `-` 就读标准输入，其余照旧读文件。
//!
//! 流水线里「上一段产物直接喂给下一段」是常态，先把这一层收在一处，
//! 免得每个复核入口各写一份 stdin 分支、报错文案还各不相同。

use std::io::Read;
use std::path::Path;

/// 约定俗成的标准输入别名。
fn is_stdin(path: &Path) -> bool {
    path.as_os_str() == "-"
}

/// 读整段文本，返回「展示名 + 正文」；标准输入的展示名是 `<stdin>`。
///
/// 读失败时给出去处明确的文案，调用方直接把它塞进自己的失败出口。
pub(crate) fn read(path: &Path) -> Result<(String, String), String> {
    if is_stdin(path) {
        let mut text = String::new();
        std::io::stdin()
            .read_to_string(&mut text)
            .map_err(|error| format!("读不了标准输入：{error}"))?;
        return Ok(("<stdin>".to_string(), text));
    }
    let text = std::fs::read_to_string(path)
        .map_err(|error| format!("读不了 {}：{error}", path.display()))?;
    Ok((path.display().to_string(), text))
}
