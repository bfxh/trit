use super::append_registry;

fn scratch(tag: &str) -> std::path::PathBuf {
    let dir = std::env::temp_dir().join(format!("parts-guard-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn registry_appends_regular_and_refuses_hardlink() {
    let dir = scratch("registry");
    let log = dir.join("registry.md");
    append_registry(&Some(log.clone()), "run-1", "ok", "detail");
    let text = std::fs::read_to_string(&log).unwrap();
    assert!(text.contains("run-1") && text.contains("**ok**"), "{text}");

    let victim = dir.join("victim.txt");
    let linked = dir.join("linked.md");
    trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
    std::fs::hard_link(&victim, &linked).unwrap();
    append_registry(&Some(linked), "run-2", "fail", "detail");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = std::fs::remove_dir_all(&dir);
}
