use super::ln2_tok_supported;

#[test]
fn ln2_tok_supported_checks_dimension_boundaries() {
    assert!(ln2_tok_supported(512));
    assert!(ln2_tok_supported(1024));
    assert!(!ln2_tok_supported(1025));
    assert!(!ln2_tok_supported(1022));
}
