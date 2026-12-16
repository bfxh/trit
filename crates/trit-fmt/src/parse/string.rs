use super::Parser;
use crate::FormatError;

/// 字符串保留原始字面量（含两侧引号），只做合法性校验。
pub(super) fn parse_string(parser: &mut Parser<'_>) -> Result<String, FormatError> {
    let start = parser.at;
    parser.expect(b'"')?;
    loop {
        match parser.peek() {
            None => return Err(parser.syntax("unterminated string")),
            Some(b'"') => {
                parser.at += 1;
                return Ok(parser.source[start..parser.at].to_owned());
            }
            Some(b'\\') => {
                parser.at += 1;
                match parser.peek() {
                    Some(b'"' | b'\\' | b'/' | b'b' | b'f' | b'n' | b'r' | b't') => {
                        parser.at += 1;
                    }
                    Some(b'u') => {
                        parser.at += 1;
                        for _ in 0..4 {
                            match parser.peek() {
                                Some(byte) if byte.is_ascii_hexdigit() => parser.at += 1,
                                _ => return Err(parser.syntax("bad \\u escape")),
                            }
                        }
                    }
                    _ => return Err(parser.syntax("bad escape")),
                }
            }
            Some(byte) if byte < 0x20 => return Err(parser.syntax("control byte in string")),
            Some(_) => parser.at += 1,
        }
    }
}
