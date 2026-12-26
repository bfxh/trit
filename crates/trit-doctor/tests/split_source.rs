use std::fs;

use trit_doctor::{Status, run};

#[test]
fn ledger_reads_split_selftest_parts() {
    let root = std::env::temp_dir().join("trit-doctor-split-source-test");
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("docs")).unwrap();
    fs::create_dir_all(root.join("tools/selftest")).unwrap();
    trit_fsguard::save::write(
        &root.join("docs/ERRORS.md"),
        "## A. fixture\n| L01 | x | y | z | AI30 |\n",
        "测试夹具",
    )
    .unwrap();
    trit_fsguard::save::write(&root.join("tools/selftest.ps1"), "L01", "测试夹具").unwrap();
    trit_fsguard::save::write(&root.join("tools/selftest/part.ps1"), "AI30", "测试夹具").unwrap();
    let report = run(&root, true);
    assert_eq!(report.faces[1].status, Status::Ok);
    let _ = fs::remove_dir_all(&root);
}
