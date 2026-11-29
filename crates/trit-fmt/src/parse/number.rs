use super::Parser;
use crate::{FormatError, Value};

/// RFC 8259 数字：整数/小数/指数各段都必须至少一位数字，禁止前导零。
pub(super) fn parse_number(parser: &mut Parser<'_>) -> Result<Value, FormatError> {
    let start = parser.at;
    if parser.peek() == Some(b'-') {
        parser.at += 1;
    }
    match parser.peek() {
        Some(b'0') => {
            parser.at += 1;
            if matches!(parser.peek(), Some(b'0'..=b'9')) {
                return Err(parser.syntax("leading zero"));
            }
        }
        Some(b'1'..=b'9') => {
            while matches!(parser.peek(), Some(b'0'..=b'9')) {
                parser.at += 1;
            }
        }
        _ => return Err(parser.syntax("expected digit")),
    }
    if parser.peek() == Some(b'.') {
        parser.at += 1;
        let digits = parser.at;
        while matches!(parser.peek(), Some(b'0'..=b'9')) {
            parser.at += 1;
        }
        if parser.at == digits {
            return Err(parser.syntax("expected digit after decimal point"));
        }
    }
    if matches!(parser.peek(), Some(b'e' | b'E')) {
        parser.at += 1;
        if matches!(parser.peek(), Some(b'+' | b'-')) {
            parser.at += 1;
        }
        let digits = parser.at;
        while matches!(parser.peek(), Some(b'0'..=b'9')) {
            parser.at += 1;
        }
        if parser.at == digits {
            return Err(parser.syntax("expected digit in exponent"));
        }
    }
    Ok(Value::Number(parser.source[start..parser.at].to_owned()))
}
