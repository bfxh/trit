//! `wsp_task_merge` 的 DARE 参数前置校验：在装载基座/任务工件前判定范围与互斥。

use serde_json::Value;

use super::super::opt_u64;

pub(super) struct Options {
    pub(super) rate: Option<f32>,
    pub(super) per_task: Option<f32>,
    pub(super) seed: u64,
}

fn parse_rate(args: &Value, key: &str) -> Result<Option<f32>, String> {
    match args.get(key) {
        None | Some(Value::Null) => Ok(None),
        Some(value) => {
            let raw = value.as_f64().ok_or_else(|| format!("{key} 需要数字"))?;
            let rate = raw as f32;
            crate::dare::check_rate(rate).map_err(|error| error.to_string())?;
            Ok(Some(rate))
        }
    }
}

pub(super) fn parse(args: &Value) -> Result<Options, String> {
    let rate = parse_rate(args, "dare_rate")?;
    let per_task = parse_rate(args, "dare_per_task")?;
    if rate.is_some() && per_task.is_some() {
        return Err("dare_rate 与 dare_per_task 只能给一个".into());
    }
    Ok(Options {
        rate,
        per_task,
        seed: opt_u64(args, "dare_seed", 0),
    })
}
