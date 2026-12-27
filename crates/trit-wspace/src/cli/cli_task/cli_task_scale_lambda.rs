//! CLI 任务命令的 λ 列表解析：逐项转 f32 并拒绝 NaN / 溢出成 inf 的值。

pub(crate) fn finite(lambda: f32) -> Result<f32, String> {
    if lambda.is_finite() {
        Ok(lambda)
    } else {
        Err(crate::Error::InvalidLambda { lambda }.to_string())
    }
}

pub(crate) fn parse_lambdas(raw: &str) -> Result<Vec<f32>, String> {
    if raw.is_empty() {
        return Err("--lambdas 不能为空".into());
    }
    raw.split(',')
        .map(|part| {
            let value = part
                .trim()
                .parse::<f32>()
                .map_err(|_| format!("--lambdas 需要逗号分隔的数字，得到 `{part}`"))?;
            finite(value)
        })
        .collect()
}
