//! WSP1 `arch` 维度校验：相邻维乘积必须在分配前受检。

use crate::error::{Error, Result};

/// 单层权重矩阵的上限：16 Mi 个 i8（16 MiB）；`rows×cols` 超过即拒绝。
const MAX_ELEMS: usize = 1 << 24;

pub(super) fn parse(tokens: &[&str], line: usize, max_dim: usize) -> Result<Vec<usize>> {
    let mut sizes = Vec::with_capacity(tokens.len());
    for token in tokens {
        let size = token.parse::<usize>().map_err(|_| Error::Parse {
            line,
            msg: format!("arch 维度 `{token}` 不是 usize"),
        })?;
        if size == 0 {
            return Err(Error::Parse {
                line,
                msg: "arch 维度不能为 0".into(),
            });
        }
        if size > max_dim {
            return Err(Error::Parse {
                line,
                msg: format!("arch 维度 {size} 超过文本长度上限 {max_dim}"),
            });
        }
        sizes.push(size);
    }
    if sizes.len() < 2 {
        return Err(Error::Parse {
            line,
            msg: "arch 至少需要输入维与输出维".into(),
        });
    }
    for pair in sizes.windows(2) {
        let area = pair[0].checked_mul(pair[1]).ok_or_else(|| Error::Parse {
            line,
            msg: format!("arch 相邻维度 {}×{} 溢出", pair[0], pair[1]),
        })?;
        if area > MAX_ELEMS {
            return Err(Error::Parse {
                line,
                msg: format!(
                    "arch 相邻维度 {}×{} = {area} 超过上限 {MAX_ELEMS}",
                    pair[0], pair[1]
                ),
            });
        }
    }
    Ok(sizes)
}

#[cfg(test)]
mod tests {
    use super::parse;

    #[test]
    fn product_overflow_is_rejected() {
        let err = parse(&["9223372036854775808", "4"], 2, usize::MAX).unwrap_err();
        assert!(err.to_string().contains("溢出"), "{err}");
    }

    #[test]
    fn product_over_cap_is_rejected() {
        let err = parse(&["1048577", "16"], 2, usize::MAX).unwrap_err();
        assert!(err.to_string().contains("超过上限"), "{err}");
    }
}
