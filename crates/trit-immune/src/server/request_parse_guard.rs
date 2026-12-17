//! 请求头重复项守卫：重复 Authorization 会造成代理与后端取头歧义，直接拒绝。

use std::io;

pub(crate) fn check(name: &str, headers: &[(String, String)]) -> io::Result<()> {
    let duplicate = name.eq_ignore_ascii_case("authorization")
        && headers
            .iter()
            .any(|(key, _)| key.eq_ignore_ascii_case("authorization"));
    if duplicate {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "重复的 Authorization",
        ));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::check;

    #[test]
    fn rejects_duplicate_authorization_but_allows_first() {
        let mut headers: Vec<(String, String)> = Vec::new();
        assert!(check("Authorization", &headers).is_ok());
        headers.push(("Authorization".to_string(), "Bearer aa".to_string()));
        assert!(check("X-Other", &headers).is_ok());
        assert!(check("Authorization", &headers).is_err());
        assert!(check("authorization", &headers).is_err());
    }
}
