#[cfg(feature = "lean-trace")]
#[test]
fn lean_trace_fixture_contains_selected_rules() {
    let fixture = crate::gauge::lean_trace_fixture().unwrap();
    assert!(fixture.contains("def fixtureComposedRule"));
    assert!(fixture.contains("theorem fixture_composed_rule_matches_fold"));
    assert!(fixture.contains("def fixtureSelectedRules : List RuleTrace.RuleAtom"));
    assert!(fixture.contains(".swapAdjacentRow 1 1,"));
    assert!(fixture.contains(
        "w := [[.False, .False, .False], [.False, .False, .Unknown], [.Unknown, .Unknown, .False]]"
    ));
}
