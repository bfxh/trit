//! `trit_doctor::run` 的集成测试：七个面的顺序与状态。
//! （原本在 `src/lib_tests.rs`，搬出来避免正文件越过 96 行台账上限。）

use std::fs;

use trit_doctor::{Status, run};

#[test]
fn seven_faces_in_the_python_order() {
    let root = std::env::temp_dir().join("trit-doctor-run-test");
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join(".agent")).unwrap();
    fs::create_dir_all(root.join("docs")).unwrap();
    trit_fsguard::save::write(
        &root.join("docs/ERRORS.md"),
        "| L01 | x | y | z | AI30 |\n## D. 欠账\n| L90 | x |\n",
        "测试夹具",
    )
    .unwrap();
    fs::create_dir_all(root.join("tools")).unwrap();
    trit_fsguard::save::write(&root.join("tools/selftest.ps1"), "AI30 L01", "测试夹具").unwrap();
    trit_fsguard::save::write(
        &root.join(".agent/last-selftest.json"),
        r#"{"passed":3,"failed":0,"skipped":0,"at":"2026-11-22T00:00:00Z"}"#,
        "测试夹具",
    )
    .unwrap();
    let report = run(&root, true);
    let names: Vec<&str> = report.faces.iter().map(|face| face.face.as_str()).collect();
    assert_eq!(
        names,
        vec![
            "selftest", "ledger", "registry", "backlog", "git", "gates", "simchain"
        ]
    );
    assert_eq!(report.faces[0].status, Status::Ok);
    assert_eq!(report.faces[1].status, Status::Ok);
    assert_eq!(report.faces[2].status, Status::Unavailable); // 无 registry
    assert_eq!(report.faces[3].status, Status::Warn); // D 节有欠账
    assert_eq!(report.faces[6].status, Status::Unavailable); // 无 simchain
    let _ = fs::remove_dir_all(&root);
}
