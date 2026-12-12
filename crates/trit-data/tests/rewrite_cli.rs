//! `trit-data rewrite` 的端到端门：keep / 保真失败 / 超时三支都必须按 fail-closed 落账。
//!
//! 用平台原生 shell 做外部重写器（Unix `sh`、Windows `powershell`），不改产品代码；
//! 断言读 `rewrite.report.json` 与 `rewrite.failed.jsonl`，不依赖 stdout 文案。

#[allow(dead_code)]
#[path = "rewrite_cli/support.rs"]
mod support;

use support::{count, first_failure, rewrite, setup};
use trit_learn::json::Json;

#[test]
fn keep_branch_rewrites_and_passes_fidelity() {
    let (dir, input, prefix) = setup("keep");
    let out = dir.path().join("out");
    rewrite(&input, &out, &prefix, "keep", "30");
    assert_eq!(count(&out, "records"), 1);
    assert_eq!(count(&out, "rewritten"), 1);
    assert_eq!(count(&out, "fidelity_failed"), 0);
    assert_eq!(count(&out, "failed"), 0);
}

#[test]
fn drop_branch_fails_closed_on_fidelity() {
    let (dir, input, prefix) = setup("drop");
    let out = dir.path().join("out");
    rewrite(&input, &out, &prefix, "drop", "30");
    assert_eq!(count(&out, "rewritten"), 0);
    assert_eq!(count(&out, "fidelity_failed"), 1);
    assert_eq!(count(&out, "failed"), 0);
    let failed = first_failure(&out);
    let reason = failed
        .get("rewrite")
        .and_then(|rewrite| rewrite.get("reason"))
        .and_then(Json::as_str);
    assert_eq!(reason, Some("fidelity"));
    let ratio_ok = failed
        .get("rewrite")
        .and_then(|rewrite| rewrite.get("length_ratio_ok"))
        .and_then(Json::as_bool);
    assert_eq!(ratio_ok, Some(false));
}

#[test]
fn timeout_branch_fails_closed_and_keeps_original() {
    let (dir, input, prefix) = setup("timeout");
    let out = dir.path().join("out");
    rewrite(&input, &out, &prefix, "sleep", "1");
    assert_eq!(count(&out, "rewritten"), 0);
    assert_eq!(count(&out, "failed"), 1);
    assert_eq!(count(&out, "fidelity_failed"), 0);
    let failed = first_failure(&out);
    let rewrite = failed.get("rewrite").expect("rewrite 字段");
    assert_eq!(
        rewrite.get("reason").and_then(Json::as_str),
        Some("timeout")
    );
    let detail = rewrite.get("detail").and_then(Json::as_str).unwrap_or("");
    assert!(detail.starts_with("timeout:"), "detail={detail}");
}

/// 重写器吐出非法 UTF-8：必须点名 `not-utf8`，不能再冒充「没有输出」。
///
/// 这条在 Windows 上是唯一红的那支的成因：PowerShell 5.1 经控制台码页转码，
/// 817 字节照样写出来，但 `read_to_string` 报错后 buf 是空的 ⇒ 曾经记成 `empty`。
#[test]
fn non_utf8_stdout_is_not_reported_as_empty() {
    let (dir, input, prefix) = setup("garbage");
    let out = dir.path().join("out");
    rewrite(&input, &out, &prefix, "garbage", "30");
    assert_eq!(count(&out, "rewritten"), 0);
    assert_eq!(count(&out, "fidelity_failed"), 0);
    assert_eq!(count(&out, "failed"), 1);
    let failed = first_failure(&out);
    let detail = failed
        .get("rewrite")
        .and_then(|rewrite| rewrite.get("detail"))
        .and_then(Json::as_str)
        .unwrap_or("");
    assert!(detail.starts_with("not-utf8:"), "detail={detail}");
    let raw = failed.get("raw").and_then(Json::as_str).unwrap_or("");
    assert!(
        raw.contains("重复句子。"),
        "原文没留在失败册里：fail-closed 失效"
    );
}
