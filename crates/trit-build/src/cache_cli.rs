//! `--cache stats|gc|prune|top` 的 CLI 分发；只做参数校验与调用 store。

use std::path::Path;

use anyhow::{Result, bail};

use crate::store;

pub(crate) fn cmd_cache(
    action: &str,
    out_dir: &Path,
    keep: usize,
    top: usize,
    max_bytes: Option<u64>,
) -> Result<()> {
    if max_bytes.is_some() && action != "prune" {
        bail!("--cache-max-bytes 只用于 --cache prune");
    }
    match action {
        "stats" => {
            println!("{}", store::stats(out_dir)?);
            Ok(())
        }
        "gc" => {
            println!("{}", store::gc(out_dir)?);
            Ok(())
        }
        "prune" => {
            println!("{}", store::prune(out_dir, keep, max_bytes)?);
            Ok(())
        }
        "top" => {
            println!("{}", store::top(out_dir, top)?);
            Ok(())
        }
        other => bail!("未知缓存动作 {other:?}，可选：stats / gc / prune / top"),
    }
}
