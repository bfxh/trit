//! 审计日志 / 分片解析时的验证集大小护栏（与记录侧 `MAX_LOGGED_ORACLE` 同口径）。

mod preflight;

pub(crate) use preflight::check_logged_oracle;
