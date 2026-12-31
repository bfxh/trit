use super::attn_grid;

#[test]
fn attn_grid_tiles_seq_by_16() {
    assert_eq!(attn_grid(1, 3), (3, 1));
    assert_eq!(attn_grid(16, 8), (8, 1));
    assert_eq!(attn_grid(17, 8), (8, 2));
    assert_eq!(attn_grid(128, 8), (8, 8));
}
