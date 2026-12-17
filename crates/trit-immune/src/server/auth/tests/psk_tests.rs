//! 写端点 PSK 长度下限与失败关闭回归（`auth::tests` 子模块）。

use super::super::{authorize_write, to_hex};

#[test]
fn empty_or_short_psk_is_rejected_even_with_matching_bearer() {
    for psk in [b"".as_slice(), b"k1".as_slice(), b"secret".as_slice()] {
        let h = vec![(
            "Authorization".to_string(),
            format!("Bearer {}", to_hex(psk)),
        )];
        assert_eq!(
            authorize_write(Some(psk), "POST", "/v1/deltas", &h)
                .unwrap_err()
                .0,
            500,
            "短/空 PSK 必须在授权前拒绝"
        );
    }
}
