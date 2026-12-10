//! `.tspec` 的 C / Lean 产物：往返复核、禁词扫描、确定性。

use std::process::Command;

use trit_ir::emit::{self, EmitError, Target};

const DEMO: &str = include_str!("../examples/maj3.tspec");

#[test]
fn demo_emits_and_verifies_both_targets() {
    let bundle = emit::build(DEMO).expect("maj3 应当能生成产物");
    assert_eq!(bundle.truth.len(), 27);
    assert_eq!(bundle.c.nodes, 11);
    assert_eq!(bundle.lean.nodes, 11);
    assert!(bundle.c.text.contains("trit maj3(trit a, trit b, trit c)"));
    assert!(bundle.c.text.contains("return t_or(t_or(t_and(a, b)"));
    assert!(bundle.lean.text.contains("def maj3 (a b c : Trit)"));
    assert!(bundle.lean.text.contains("theorem maj3_equiv"));
    assert!(
        bundle
            .lean
            .text
            .contains("cases a <;> cases b <;> cases c <;> decide")
    );
}

#[test]
fn tampered_artifacts_are_rejected() {
    let bundle = emit::build(DEMO).expect("maj3 应当能生成产物");
    let swapped = bundle.c.text.replacen("t_and(a, b)", "t_or(a, b)", 1);
    assert_ne!(swapped, bundle.c.text);
    match emit::check_artifact(DEMO, Target::C, &swapped) {
        Err(EmitError::RoundTrip { .. }) => {}
        other => panic!("改过算子的产物应被拒，实际 {other:?}"),
    }

    let unbalanced = bundle
        .lean
        .text
        .replacen("(Trit.and (b) (c))", "(Trit.and (b))", 1);
    assert_ne!(unbalanced, bundle.lean.text);
    assert!(emit::check_artifact(DEMO, Target::Lean, &unbalanced).is_err());
}

#[test]
fn false_spec_is_not_emitted() {
    let broken = DEMO.replace("(a | b) & (a | c) & (b | c)", "a & b");
    assert!(matches!(emit::build(&broken), Err(EmitError::Spec(_))));
}

#[test]
fn lean_artifact_carries_no_cheats() {
    let bundle = emit::build(DEMO).expect("maj3 应当能生成产物");
    for banned in [
        "sorry",
        "admit",
        "axiom",
        "native_decide",
        "opaque",
        "unsafe",
    ] {
        assert!(
            !bundle.lean.text.contains(banned),
            "Lean 产物里出现了 `{banned}`"
        );
    }
}

#[test]
fn emission_is_deterministic() {
    let first = emit::build(DEMO).expect("maj3 应当能生成产物");
    let second = emit::build(DEMO).expect("maj3 应当能生成产物");
    assert_eq!(first.c.text, second.c.text);
    assert_eq!(first.lean.text, second.lean.text);
    assert_eq!(first.truth, second.truth);
}

#[test]
fn all_algebras_emit() {
    let spec = |algebra: &str| {
        format!(
            "algebra {algebra}\ncircuit f(a, b) -> t {{\n  t = (a => b) & !(a == b)\n}}\nassert equiv f(a, b) = (a => b) & !(a == b)\n"
        )
    };
    for algebra in ["k3", "l3", "b3"] {
        let bundle =
            emit::build(&spec(algebra)).unwrap_or_else(|err| panic!("{algebra} 生成失败：{err}"));
        assert_eq!(bundle.truth.len(), 9);
    }
}

#[test]
fn emitted_c_matches_when_a_compiler_is_available() {
    let Some(cc) = which(&["cc", "gcc", "clang"]) else {
        println!("本机没有 cc/gcc/clang，跳过");
        return;
    };
    let bundle = emit::build(DEMO).expect("maj3 应当能生成产物");
    let dir = std::env::temp_dir().join(format!("trit-emit-{}", std::process::id()));
    std::fs::create_dir_all(&dir).expect("建临时目录");
    let source = dir.join("maj3.c");
    let exe = dir.join(if cfg!(windows) { "maj3.exe" } else { "maj3" });
    std::fs::write(&source, &bundle.c.text).expect("写 C 产物");
    let build = Command::new(&cc)
        .arg("-std=c99")
        .arg("-DTRIT_SELFTEST")
        .arg("-o")
        .arg(&exe)
        .arg(&source)
        .output()
        .expect("调起编译器");
    assert!(
        build.status.success(),
        "编译失败：{}",
        String::from_utf8_lossy(&build.stderr)
    );
    let run = Command::new(&exe).output().expect("跑自测程序");
    let got = String::from_utf8_lossy(&run.stdout).trim().to_string();
    assert_eq!(got, bundle.truth);
    let _ = std::fs::remove_dir_all(&dir);
}

fn which(names: &[&str]) -> Option<String> {
    let path = std::env::var_os("PATH")?;
    for dir in std::env::split_paths(&path) {
        for name in names {
            for suffix in ["", ".exe"] {
                let candidate = dir.join(format!("{name}{suffix}"));
                if candidate.is_file() {
                    return Some(candidate.to_string_lossy().to_string());
                }
            }
        }
    }
    None
}
