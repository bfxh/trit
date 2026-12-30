#[test]
fn log_sink_writes_regular_and_refuses_hardlink() {
    use std::io::Write as _;
    let dir = std::env::temp_dir().join(format!("trit-log-sink-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    let normal = dir.join("app.log");
    let mut file = open_sink(&normal).expect("普通日志文件可打开");
    file.write_all(b"line\n").unwrap();
    drop(file);
    assert_eq!(std::fs::read_to_string(&normal).unwrap(), "line\n");

    let victim = dir.join("victim.txt");
    let linked = dir.join("linked.log");
    trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
    std::fs::hard_link(&victim, &linked).unwrap();
    assert!(open_sink(&linked).is_none(), "硬链接日志目标必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = std::fs::remove_dir_all(&dir);
}