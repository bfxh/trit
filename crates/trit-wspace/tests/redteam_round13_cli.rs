//! 第十三轮红队回归 R54 的 CLI 清单查重路径（与 `redteam_round13.rs` 拆开避免抬高既有预算）。

use std::fs;
use std::process::Command;

#[test]
fn r54_cli_manifest_duplicate_name_rejected_before_io() {
    let dir = std::env::temp_dir().join(format!("trit-redteam13-dup-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("临时目录");
    fs::write(
        dir.join("manifest.json"),
        r#"{"tensors":[{"name":"x","file":"missing-a.wsp"},{"name":"x","file":"missing-b.wsp"}]}"#,
    )
    .expect("manifest");
    let out = dir.join("m.wspm");
    let failed = Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args([
            "pack-model",
            dir.to_str().expect("目录"),
            "--out",
            out.to_str().expect("输出"),
        ])
        .output()
        .expect("运行 CLI");
    assert!(!failed.status.success(), "重复清单名必须失败");
    let stderr = String::from_utf8_lossy(&failed.stderr);
    assert!(stderr.contains("manifest 里有重复张量名"), "{stderr}");
    assert!(!out.exists());
    let _ = fs::remove_dir_all(&dir);
}