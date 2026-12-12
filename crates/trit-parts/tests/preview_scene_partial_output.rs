//! `preview-scene` 多产物同目录的失败语义：任一目标被拒即整体失败，
//! 不得留下自称完整的完成清单（#975 的链路级补充）。
//!
//! 逐视角 PNG → 拼图 → `preview.manifest.json` 是固定顺序，清单是「本次运行完整」
//! 的唯一凭证。因此任一步被闸门拒绝时，进程必须非零退出，且清单不得存在；否则
//! 下游会把缺帧的目录当成完整产物消费。
//!
//! 触发方式用「末级是目录」而不是符号链接：`reject_output` 对非普通文件在
//! Unix/Windows 一致拒绝，用例因此在无符号链接权限的 Windows 会话里同样有效。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

fn splats() -> Vec<trit_parts::splat::Splat> {
    vec![
        trit_parts::splat::Splat {
            pos: [-0.5, 0.0, 0.0],
            scale: 0.1,
            color: [0.8; 3],
            alpha: 0.8,
        },
        trit_parts::splat::Splat {
            pos: [0.5, 0.0, 0.0],
            scale: 0.1,
            color: [0.2; 3],
            alpha: 0.8,
        },
    ]
}

fn setup(name: &str) -> (PathBuf, PathBuf) {
    let root = std::env::temp_dir().join(format!("{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let ply = root.join("input.ply");
    trit_parts::splat::write_ply_3dgs(&ply, &splats()).unwrap();
    (root, ply)
}

fn run(ply: &Path, out: &Path, views: usize) -> Output {
    Command::new(env!("CARGO_BIN_EXE_parts-3d"))
        .args(["preview-scene", "--splat"])
        .arg(ply)
        .arg("--out")
        .arg(out)
        .args(["--views", &views.to_string(), "--res", "16", "--cols", "1"])
        .output()
        .unwrap()
}

fn manifest(out: &Path) -> PathBuf {
    out.join("preview.manifest.json")
}

/// 首帧目标就被拒：一个产物都不该落盘，更不能有清单。
#[test]
fn first_view_refused_writes_nothing() {
    let (root, ply) = setup("trit-partial-first");
    let out = root.join("out");
    fs::create_dir_all(out.join("view-00.png")).unwrap();

    let run_out = run(&ply, &out, 2);
    assert!(
        !run_out.status.success(),
        "首帧被拒必须整体失败: {run_out:?}"
    );
    assert!(out.join("view-00.png").is_dir(), "冲突目标必须保持原状");
    assert!(!out.join("view-01.png").exists(), "被拒后不得继续写后续帧");
    assert!(!out.join("preview.png").exists(), "拼图不该出现");
    assert!(!manifest(&out).exists(), "失败运行不得留下完成清单");
    fs::remove_dir_all(&root).unwrap();
}

/// 所有视角成功后卡在拼图：已写帧可以留下，但清单仍不得出现。
#[test]
fn sheet_refused_leaves_no_manifest() {
    let (root, ply) = setup("trit-partial-sheet");
    let out = root.join("out");
    fs::create_dir_all(out.join("preview.png")).unwrap();

    let run_out = run(&ply, &out, 2);
    assert!(
        !run_out.status.success(),
        "拼图被拒必须整体失败: {run_out:?}"
    );
    assert!(out.join("preview.png").is_dir(), "冲突目标必须保持原状");
    assert!(!manifest(&out).exists(), "缺拼图的运行不得留下完成清单");
    fs::remove_dir_all(&root).unwrap();
}

/// 中途帧是符号链接：立即中止，后续产物与清单都不写，受害者内容不变。
#[cfg(unix)]
#[test]
fn symlinked_mid_view_aborts_run() {
    const VICTIM: &[u8] = b"ORIGINAL-PARTIAL-PREVIEW-975";
    let (root, ply) = setup("trit-partial-link");
    let out = root.join("out");
    fs::create_dir_all(&out).unwrap();
    let victim = root.join("victim.png");
    fs::write(&victim, VICTIM).unwrap();
    std::os::unix::fs::symlink(&victim, out.join("view-01.png")).unwrap();

    let run_out = run(&ply, &out, 3);
    assert!(
        !run_out.status.success(),
        "中途帧链接必须整体失败: {run_out:?}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM, "受害者不得被写");
    assert!(!out.join("view-02.png").exists(), "中止后不得继续写后续帧");
    assert!(!out.join("preview.png").exists(), "拼图不该出现");
    assert!(!manifest(&out).exists(), "失败运行不得留下完成清单");
    fs::remove_dir_all(&root).unwrap();
}
