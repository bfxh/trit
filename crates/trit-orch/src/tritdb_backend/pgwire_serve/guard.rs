//! SQLite pgwire 后端的 fail-closed 闸门：配置了认证/TLS 时拒绝静默降级。

use crate::Error;

const SECURITY_ENV: [&str; 3] = ["TRIT_PG_PASSWORD", "TRIT_PG_TLS_CERT", "TRIT_PG_TLS_KEY"];

fn blocked(mut is_set: impl FnMut(&str) -> bool) -> Option<&'static str> {
    SECURITY_ENV.into_iter().find(|key| is_set(key))
}

pub(super) fn check() -> Result<(), Error> {
    let Some(key) = blocked(|key| std::env::var_os(key).is_some()) else {
        return Ok(());
    };
    Err(Error::TraceIo {
        path: key.into(),
        message: "SQLite pgwire 后端不支持认证/TLS；拒绝启动以免静默降级".into(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn password_or_tls_blocks_sqlite_backend() {
        assert_eq!(
            blocked(|key| key == "TRIT_PG_PASSWORD"),
            Some("TRIT_PG_PASSWORD")
        );
        assert_eq!(
            blocked(|key| key == "TRIT_PG_TLS_CERT"),
            Some("TRIT_PG_TLS_CERT")
        );
        assert_eq!(
            blocked(|key| key == "TRIT_PG_TLS_KEY"),
            Some("TRIT_PG_TLS_KEY")
        );
        assert_eq!(blocked(|_| false), None);
    }
}
