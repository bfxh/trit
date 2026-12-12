//! `skeleton::skeleton` 的单元测试：节点表视图要逐行对上，残缺表要说 `None`。

const DOC: &str = "\
# trit-ir-cert 1
algebra k3
vars a b
nodes 3
0 var a
1 const 2
2 and 0 1
root 2
truth 012
";

#[test]
fn skeleton_renders_each_node() {
    assert_eq!(
        trit_ir::skeleton::skeleton(DOC).as_deref(),
        Some("var:a;const:2;and:0,1")
    );
}

#[test]
fn skeleton_rejects_short_table() {
    assert_eq!(
        trit_ir::skeleton::skeleton("nodes 3\n0 var a\n1 var b"),
        None
    );
}
