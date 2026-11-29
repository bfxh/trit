//! 时序 AIGER 头部计数预算：任何 `Vec::with_capacity` 之前先对账文本行数。

use super::SequentialError;

/// 头部声明的元件总数上限，保证后续 `u32` 转换与 `2 * m` 不溢出。
const MAX_ELEMS: usize = 1 << 24;

pub(super) fn check(
    m: usize,
    i: usize,
    l: usize,
    o: usize,
    a: usize,
    lines: usize,
) -> Result<(), SequentialError> {
    let bad = || SequentialError::Line {
        line: 1,
        message: "头部计数超出预算（I/L/O/A 总数或行数不足）".into(),
    };
    if m > MAX_ELEMS {
        return Err(bad());
    }
    let total = i
        .checked_add(l)
        .and_then(|n| n.checked_add(o))
        .and_then(|n| n.checked_add(a))
        .ok_or_else(bad)?;
    if total > MAX_ELEMS {
        return Err(bad());
    }
    // 还要读 L 条锁存器 next 行。
    let need = total.checked_add(l).ok_or_else(bad)?;
    if need > lines.saturating_sub(1) {
        return Err(bad());
    }
    Ok(())
}
