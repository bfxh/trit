//! `wsp_dare_drop` 参数前置校验：在装载两份工件前判定丢弃率、块大小与选择器。

use serde_json::Value;

use super::super::{flag, opt_u64};

pub(super) struct Options {
    pub(super) rate: f32,
    pub(super) seed: u64,
    pub(super) by_row: bool,
    pub(super) by_layer: bool,
    pub(super) block: Option<usize>,
}

pub(super) fn parse(args: &Value) -> Result<Options, String> {
    let raw = args
        .get("rate")
        .and_then(Value::as_f64)
        .ok_or("需要 rate（[0, 1) 内的数字）")?;
    let rate = raw as f32;
    crate::dare::check_rate(rate).map_err(|error| error.to_string())?;
    let block = match args.get("block") {
        None | Some(Value::Null) => None,
        Some(value) => {
            let raw = value.as_u64().ok_or("block 需要非负整数")?;
            let block = usize::try_from(raw).map_err(|_| "block 超出 usize 上限".to_string())?;
            crate::dare::check_block(block).map_err(|error| error.to_string())?;
            Some(block)
        }
    };
    let by_row = flag(args, "by_row");
    let by_layer = flag(args, "by_layer");
    if usize::from(by_row) + usize::from(by_layer) + usize::from(block.is_some()) > 1 {
        return Err("by_row / by_layer / block 只能给一个".into());
    }
    Ok(Options {
        rate,
        seed: opt_u64(args, "seed", 0),
        by_row,
        by_layer,
        block,
    })
}
