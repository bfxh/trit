//! 写端点 PSK 校验：拒绝空 PSK 与重复 Authorization（代理/后端解析歧义）。

use crate::auth::ct_eq;

pub(super) fn verify(psk: &[u8], headers: &[(String, String)]) -> Result<(), (u16, String)> {
    if psk.is_empty() {
        return Err((403, "写端点 PSK 为空（默认禁用写操作）\n".into()));
    }
    let expected = super::to_hex(psk);
    let mut values = headers
        .iter()
        .filter(|(k, _)| k.eq_ignore_ascii_case("authorization"))
        .map(|(_, v)| v.as_str());
    let first = values.next();
    if values.next().is_some() {
        return Err((401, "认证失败：重复的 Authorization 头\n".into()));
    }
    let provided = first.and_then(|v| v.strip_prefix("Bearer ")).map(str::trim);
    match provided {
        Some(tok) if tok.len() == expected.len() && ct_eq(tok.as_bytes(), expected.as_bytes()) => {
            Ok(())
        }
        _ => Err((
            401,
            "认证失败：写端点需要 `Authorization: Bearer <hex(psk)>`\n".into(),
        )),
    }
}

#[cfg(test)]
mod tests {
    use super::verify;
    use crate::server::auth::to_hex;

    #[test]
    fn empty_psk_fails_closed() {
        let empty_bearer = vec![("Authorization".to_string(), "Bearer ".to_string())];
        assert_eq!(verify(b"", &empty_bearer).unwrap_err().0, 403);
        assert_eq!(verify(b"", &[]).unwrap_err().0, 403);
    }

    #[test]
    fn duplicate_authorization_headers_are_rejected() {
        let psk = b"secret";
        let good = format!("Bearer {}", to_hex(psk));
        let headers = vec![
            ("Authorization".to_string(), good.clone()),
            ("Authorization".to_string(), good),
        ];
        assert_eq!(verify(psk, &headers).unwrap_err().0, 401);
        let mixed = vec![
            (
                "Authorization".to_string(),
                format!("Bearer {}", to_hex(psk)),
            ),
            ("authorization".to_string(), "Bearer deadbeef".to_string()),
        ];
        assert_eq!(verify(psk, &mixed).unwrap_err().0, 401);
    }

    #[test]
    fn unique_right_bearer_is_accepted() {
        let psk = b"secret";
        let headers = vec![(
            "Authorization".to_string(),
            format!("Bearer {}", to_hex(psk)),
        )];
        assert!(verify(psk, &headers).is_ok());
    }
}
