//! `tests/../src/evil.py` 必须被 MCP 拒绝（#763）。

use std::io::Write;
use std::process::{Command, Stdio};

#[test]
fn rejects_parent_dir_traversal() {
    let mut child = Command::new(env!("CARGO_BIN_EXE_trit-tech-stack-mcp"))
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .expect("启动 MCP");
    let request = r#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"validate_path","arguments":{"path":"tests/../src/evil.py"}}}"#;
    child
        .stdin
        .as_mut()
        .expect("stdin")
        .write_all(format!("{request}\n").as_bytes())
        .expect("写请求");
    let out = child.wait_with_output().expect("读响应");
    let line = String::from_utf8_lossy(&out.stdout);
    let response: serde_json::Value = serde_json::from_str(line.trim()).expect("JSON-RPC");
    let text = response["result"]["content"][0]["text"]
        .as_str()
        .expect("text");
    let verdict: serde_json::Value = serde_json::from_str(text).expect("判定 JSON");
    assert_eq!(verdict["allowed"], false, "{verdict}");
    assert_eq!(verdict["rule"], "path-traversal", "{verdict}");
}
