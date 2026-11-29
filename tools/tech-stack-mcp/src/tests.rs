use super::*;

#[test]
fn python_is_test_only() {
    for path in [
        "tests/test_math.py",
        "tests/sub/test_x.py",
        "pkg/conftest.py",
        "pkg/test_api.py",
        "pkg/api_test.py",
        "spec/test_flow.py",
        "tests\\test_win.py",
    ] {
        assert_eq!(validate(path)["allowed"], true, "{path}");
    }
    for path in [
        "src/evil.py",
        "pkg/main.py",
        "app/scripts/run.py",
        "src\\main.py",
    ] {
        let value = validate(path);
        assert_eq!(value["allowed"], false, "{path}");
        assert_eq!(value["rule"], "python-test-only", "{path}");
    }
    for path in ["src/lib.rs", "docs/readme.md", "src/app.ts", "cmd/main.go"] {
        assert_eq!(validate(path)["allowed"], true, "{path}");
    }
    assert_eq!(validate("src/evil.py.")["allowed"], false);
    assert_eq!(validate("src/evil.py ")["allowed"], false);
}

#[test]
fn policy_exposes_the_rule() {
    let value = policy();
    assert_eq!(value["schema"], "trit.tech-stack-policy/v1");
    assert_eq!(value["test_only_extensions"][0], "py");
    assert!(value["test_paths"]
        .as_array()
        .is_some_and(|paths| !paths.is_empty()));
    assert!(value["grandfather"]
        .as_str()
        .is_some_and(|text| text.contains("not scanned")));
}
