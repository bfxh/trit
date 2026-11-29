//! Cargo 包名/版本分量校验：拒绝路径分隔符、`..` 与空值，防止 registry 拼接逃逸。

pub fn pair(name: &str, version: &str) -> bool {
    part(name) && part(version)
}

fn part(value: &str) -> bool {
    !value.is_empty()
        && !value.contains("..")
        && value
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '-' | '_' | '.' | '+'))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_path_shaped_components() {
        assert!(!pair("../../victim", ""));
        assert!(!pair("crate", "../1.0"));
        assert!(!pair("crate/name", "1.0"));
        assert!(!pair("", "1.0"));
    }

    #[test]
    fn accepts_normal_cargo_names() {
        assert!(pair("serde", "1.0.219"));
        assert!(pair("trit-core", "0.12.0"));
        assert!(pair("foo_bar", "1.0.0+build.1"));
    }
}
