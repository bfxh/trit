//! `jepa_audit`：跑 trit-jepa 的物理轨迹审计并打印可复算表格。

#[path = "jepa_audit/cli.rs"]
mod cli;
#[path = "jepa_audit/cli_config.rs"]
mod cli_config;
#[path = "jepa_audit/cli_parse.rs"]
mod cli_parse;
#[path = "jepa_audit/report.rs"]
mod report;
#[path = "jepa_audit/report_extra.rs"]
mod report_extra;
#[path = "jepa_audit/run.rs"]
mod run;

fn main() {
    run::run();
}
