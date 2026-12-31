//! `trit-ir::skeleton` 的代码级锚点：把真实 Rust 节点表规范化结果与
//! `SkeletonSpec` / `SkeletonRefines` 的行渲染、头行解析与边界模型对拍。

use trit_ir::skeleton::skeleton;

#[test]
fn skeleton_rows_refine_model() {
    let doc = "\
# trit-ir-cert 1
algebra k3
nodes 4
 0 var a
1 const 2
2 not 0
3 and 0 1
root 3
truth 012
";
    assert_eq!(
        skeleton(doc).as_deref(),
        Some("var:a;const:2;not:0;and:0,1")
    );

    let extra_ops = "nodes 2\n0 xor 0 1\n1 foo 1 0\n";
    assert_eq!(skeleton(extra_ops).as_deref(), Some("xor:0,1;foo:1,0"));
}

#[test]
fn skeleton_boundaries_match_model() {
    assert_eq!(skeleton("nodes 0\n"), Some(String::new()));
    assert_eq!(skeleton("nodes 1 extra\n0 var a\n"), None);
    assert_eq!(skeleton("nodes 2\n0 var a\n"), None);
    assert_eq!(skeleton("nodes 1\n0 var\n"), None);
    assert_eq!(skeleton("nodes 1\n0 and 0\n"), None);
    assert_eq!(skeleton("nodes 1\n0 not x extra\n"), Some("not:x".into()));
    assert_eq!(skeleton("root 0\nnodes 1\n0 var a\n"), Some("var:a".into()));
    assert_eq!(skeleton("nodes 1\n0 var a\n"), Some("var:a".into()));
    assert_eq!(skeleton("nodes 1\n0 XOR a b\n"), Some("XOR:a,b".into()));
}

#[test]
fn skeleton_lexical_boundaries_match_rust_parser() {
    assert_eq!(skeleton("nodes\t1\n0 var a\n"), None);
    assert_eq!(skeleton("nodes +1\n0 var a\n"), Some("var:a".into()));
    assert_eq!(skeleton("nodes 1\n 0\tvar   a \n"), Some("var:a".into()));
}
