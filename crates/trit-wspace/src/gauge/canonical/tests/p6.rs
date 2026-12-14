#[cfg(feature = "lean-trace")]
#[test]
fn lean_trace_fixture_contains_selected_rules() {
    // 变异门锚点：生成器必须把选中规则和最终网写进 Lean 数据文件；
    // 规则列表名或三值渲染被改坏时，这里逐字比对会失败。
    let fixture = crate::gauge::lean_trace_fixture().unwrap();
    assert!(fixture.contains("def fixtureSelectedRules : List RuleTrace.RuleAtom"));
    assert!(fixture.contains(".swapAdjacentRow 1 1,"));
    assert!(fixture.contains(
        "w := [[.False, .False, .False], [.False, .False, .Unknown], [.Unknown, .Unknown, .False]]"
    ));
}
