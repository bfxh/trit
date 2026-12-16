use super::*;

#[test]
fn table_backend_remains_the_default() {
    let dir = scratch("default");
    let (_, stderr, code) = build(&dir, "t", "a & b | !c", &["--full"]);
    assert_eq!(code, 0, "{stderr}");
    assert!(dir.join("t-out/lookup.c").exists());
    assert!(!dir.join("t-out/direct.c").exists());
    assert_eq!(manifest(&dir, "t")["options"]["backend"], "table");
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn backend_is_part_of_the_cache_key() {
    let dir = scratch("cache");
    let source = "a & b";
    let (first, _, _) = build(&dir, "cache", source, &[]);
    assert!(first.contains("\"cached\":false"), "{first}");
    let (second, _, _) = build(&dir, "cache", source, &[]);
    assert!(
        second.contains("\"cached\":true"),
        "同参数第二次应命中缓存：{second}"
    );
    let (third, _, _) = build(&dir, "cache", source, &["--backend", "direct"]);
    assert!(
        third.contains("\"cached\":false"),
        "换后端必须重建：{third}"
    );
    let _ = fs::remove_dir_all(&dir);
}
