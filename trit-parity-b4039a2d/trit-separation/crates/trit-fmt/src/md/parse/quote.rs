use super::Block;
use crate::FormatError;

pub(super) fn collect_quote(
    lines: &[String],
    start: usize,
    depth: usize,
) -> Result<(Vec<Block>, usize), FormatError> {
    let mut inner: Vec<String> = Vec::new();
    let mut i = start;
    while i < lines.len() {
        if let Some(body) = super::quote_body(&lines[i]) {
            inner.push(body);
            i += 1;
            continue;
        }
        break;
    }
    Ok((super::parse_blocks(&inner, depth + 1)?, i))
}
