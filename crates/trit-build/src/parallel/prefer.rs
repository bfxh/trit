//! `--prefer` 策略解析。

use anyhow::{Result, bail};

use crate::schedule::Prefer;

pub(crate) fn parse_prefer(name: &str) -> Result<Prefer> {
    match name {
        "ternary" => Ok(Prefer::Ternary),
        "binary" => Ok(Prefer::Binary),
        "balanced" => Ok(Prefer::Balanced),
        other => bail!("未知的 --prefer {other:?}，可选：ternary / binary / balanced"),
    }
}
