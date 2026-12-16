//! 清单 `digits` 子串解析：括号顺序、数字范围与非法 token 都在这里 fail-closed。
//!
//! 输入是 manifest 文本，属于不可信输入；不使用裸范围索引，避免 `]` 在 `[` 前时 panic。

pub(super) fn parse(after: &str) -> Result<Vec<u8>, String> {
    let open = after.find('[').ok_or("digits 缺 [")?;
    let close = after.find(']').ok_or("digits 缺 ]")?;
    if close <= open + 1 {
        return Err("digits 的 ] 在 [ 之前或区间为空".into());
    }
    let raw = after
        .get(open + 1..close)
        .ok_or("digits 区间不是合法文本")?;
    raw.split(',')
        .map(|token| {
            let digit: u8 = token
                .trim()
                .parse()
                .map_err(|_| "digits 含非数字 token".to_string())?;
            if digit > 2 {
                return Err(format!("digits 含 {digit}，只允许 0/1/2"));
            }
            Ok(digit)
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_inverted_or_empty_brackets() {
        for text in ["] [0]}]}", "[ ]"] {
            assert!(parse(text).is_err(), "{text:?}");
        }
    }

    #[test]
    fn rejects_non_ternary_and_malformed_tokens() {
        for text in ["[0,3]", "[0,x]", "[0,,1]"] {
            assert!(parse(text).is_err(), "{text:?}");
        }
    }

    #[test]
    fn parses_valid_digits() {
        assert_eq!(parse("[0,1,2]").unwrap(), vec![0, 1, 2]);
    }

    #[test]
    fn part_list_rejects_bad_digits_before_decode() {
        for body in [
            r#"{"k":1,"parts":[{"id":1,"digits":] [0]}]}"#,
            r#"{"k":1,"parts":[{"id":1,"digits":[3]}]}"#,
            r#"{"k":1,"parts":[{"id":1,"digits":[0,,0]}]}"#,
        ] {
            assert!(
                super::super::PartList::parse(body).is_err(),
                "必须拒绝：{body}"
            );
        }
    }
}
