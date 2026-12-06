//! 自动流水线的规模闸：项数太大就收口，而不是替用户展开几分钟。

use std::io::Read;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

/// 闸一旦失效 `^500` 会真展开十几分钟，所以这里超时即杀：让断言挂掉，而不是把 CI 拖死。
fn run(args: &[&str]) -> (String, String, i32) {
    // `CARGO_BIN_EXE_*` 编译期注入，只能 `env!` 读；运行期 `env::var` 在 MSRV 的 Linux job 上取不到。
    let mut c = Command::new(env!("CARGO_BIN_EXE_trit"));
    c.args(args).stdout(Stdio::piped()).stderr(Stdio::piped());
    let mut c = c.spawn().expect("spawn");
    let deadline = Instant::now() + Duration::from_secs(10);
    while Instant::now() < deadline {
        if let Some(st) = c.try_wait().expect("wait") {
            let mut out = String::new();
            if let Some(mut s) = c.stdout.take() {
                s.read_to_string(&mut out).expect("read");
            }
            return (out, String::new(), st.code().unwrap_or(-1));
        }
        std::thread::sleep(Duration::from_millis(50));
    }
    let _ = c.kill();
    let _ = c.wait();
    (String::new(), "超时 10s：预筛没有收口".into(), -1)
}

#[test]
fn auto_refuses_oversized_pre_screen() {
    // `(x+y+z)^500` 的最终表是 C(502,2)=125751 项，超过 50000 的预筛上界。
    let (stdout, stderr, code) = run(&["prove", "(x+y+z)^500", "(x+y+z)^500"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("超过预筛上界 50000"), "{stdout}");
    assert!(stdout.contains("125751"), "{stdout}");
}

#[test]
fn auto_refusal_json_marks_pre_screen_too_large() {
    let (stdout, stderr, code) = run(&["prove", "-f", "json", "(x+y+z)^500", "(x+y+z)^500"]);
    assert_eq!(code, 1, "stderr={stderr}");
    let v: serde_json::Value = serde_json::from_str(&stdout).expect("stdout 是 JSON");
    assert_eq!(v["verdict"], serde_json::json!("unknown"), "{stdout}");
    assert_eq!(
        v["reason"]["kind"],
        serde_json::json!("pre-screen-too-large"),
        "{stdout}"
    );
}
