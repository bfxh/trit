use super::{hex_decode, hex_encode};

#[test]
fn hex_roundtrip_matches_old_format_all_bytes() {
    for b in 0..=255u8 {
        let expected = format!("{b:02x}");
        assert_eq!(hex_encode(&[b]), expected);
        assert_eq!(hex_decode(&expected), Some(vec![b]));
        assert_eq!(hex_decode(&expected.to_uppercase()), Some(vec![b]));
    }
    let bytes: Vec<u8> = (0..=255u8).collect();
    let encoded = hex_encode(&bytes);
    assert_eq!(hex_decode(&encoded), Some(bytes));
}

#[test]
fn hex_decode_preserves_loose_from_str_radix_inputs() {
    assert_eq!(hex_decode("+a+1"), Some(vec![0x0a, 0x01]));
    assert_eq!(hex_decode("zz"), None);
    assert_eq!(hex_decode("abc"), None);
    assert_eq!(hex_decode("é"), None);
}
