//! fuzz 差分工具的单元测试与临时写盘硬链接边界。

use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use super::*;

const FIXTURE: &str = "5452423202000209000000514004";

fn fixture() -> Vec<u8> {
    (0..FIXTURE.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&FIXTURE[i..i + 2], 16).unwrap())
        .collect()
}

fn temp_dir(tag: &str) -> PathBuf {
    let mut path = std::env::temp_dir();
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    path.push(format!(
        "trit-redteam-fuzz-{tag}-{}-{nanos}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&path);
    fs::create_dir_all(&path).unwrap();
    path
}

fn hardlink_victim(dir: &std::path::Path, target: &std::path::Path) -> PathBuf {
    let victim = dir.join("victim.bin");
    trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
    fs::hard_link(&victim, target).unwrap();
    victim
}

#[test]
fn mutation_corpus_is_deterministic() {
    let base = fixture();
    let first = mutants(7, &base, 64);
    let again = mutants(7, &base, 64);
    assert_eq!(first, again, "同一种子必须给出同一批用例");
    let other = mutants(8, &base, 64);
    assert_ne!(first, other, "换种子必须换语料");
    assert!(first.iter().any(|case| case != &base), "语料里必须有变异");
}

#[test]
fn comparator_reports_both_kinds_of_disagreement() {
    let cases = vec![vec![1u8], vec![2u8], vec![3u8], vec![4u8]];
    let rust = vec![
        Verdict::Ok { count: 3, hash: 9 },
        Verdict::Err,
        Verdict::Ok { count: 3, hash: 9 },
        Verdict::Ok { count: 3, hash: 9 },
    ];
    let c = vec![
        Verdict::Ok { count: 3, hash: 9 },  // 一致
        Verdict::Err,                       // 一致
        Verdict::Err,                       // Rust 接受、C 拒绝
        Verdict::Ok { count: 3, hash: 10 }, // 都接受但值不同
    ];
    let comparison = compare(&rust, &c, &cases);
    assert_eq!(comparison.cases, 4);
    assert_eq!(comparison.accepted, 2);
    assert_eq!(comparison.rejected, 1);
    assert_eq!(comparison.disagreements.len(), 2);
    assert_eq!(comparison.disagreements[0].index, 2);
    assert_eq!(comparison.disagreements[1].index, 3);
}

#[test]
fn fuzz_finds_no_disagreement_on_a_real_blob() {
    if compiler().is_none() {
        trit_log::warn!("跳过：本机没有 C 编译器");
        return;
    }
    let (report, finding) = run(&fixture(), 200, 1).unwrap();
    assert!(!finding, "出现了分歧：{report}");
    assert_eq!(report["disagreements"], 0);
    assert!(report["cases"].as_u64().unwrap() == 200);
    assert!(
        report["rejected"].as_u64().unwrap() > 0,
        "变异语料里必须真被拒绝的用例：{report}"
    );
}

#[test]
fn build_harness_rejects_hardlinked_source_target() {
    let dir = temp_dir("harness");
    let victim = hardlink_victim(&dir, &dir.join("harness.c"));
    let error =
        build_harness("definitely-not-a-compiler", &dir).expect_err("硬链接源文件目标必须拒绝");
    assert!(format!("{error:#}").contains("硬链接"), "{error:#}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(dir);
}

#[test]
fn run_c_rejects_hardlinked_cases_target() {
    let dir = temp_dir("cases");
    let victim = hardlink_victim(&dir, &dir.join("cases.bin"));
    let error =
        run_c(&dir.join("missing-harness"), &[vec![1, 2, 3]]).expect_err("硬链接用例目标必须拒绝");
    assert!(format!("{error:#}").contains("硬链接"), "{error:#}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(dir);
}
