//! 表达式递归深度预算：`~`/`!` 与括号嵌套共用同一计数器。

use anyhow::{Result, bail};

pub(super) const MAX_DEPTH: usize = 256;

pub(super) fn enter(depth: &mut usize) -> Result<()> {
    if *depth >= MAX_DEPTH {
        bail!("表达式嵌套超过 {MAX_DEPTH} 层");
    }
    *depth += 1;
    Ok(())
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;

    use super::super::eval_expr;

    fn env() -> BTreeMap<String, u8> {
        [("a".to_string(), 1u8)].into_iter().collect()
    }

    #[test]
    fn long_not_chain_is_rejected() {
        let expr = format!("{}a", "!".repeat(300));
        assert!(eval_expr(&expr, &env()).is_err());
    }

    #[test]
    fn long_paren_nest_is_rejected() {
        let expr = format!("{}a{}", "(".repeat(300), ")".repeat(300));
        assert!(eval_expr(&expr, &env()).is_err());
    }

    #[test]
    fn moderate_depth_still_parses() {
        let expr = format!("{}a", "!".repeat(200));
        assert_eq!(eval_expr(&expr, &env()).unwrap(), 1);
    }
}
