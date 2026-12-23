use trit_ops::pack::Rail;

#[test]
fn rail_rejects_dirty_empty_plane() {
    assert!(
        Rail::from_planes(vec![1], vec![0], 0).is_none(),
        "ORCH_OPS_RAIL_EMPTY_DIRTY"
    );
    assert!(Rail::from_planes(vec![0], vec![0], 0).is_some());
}
