//! 条件表达式递归预算：`not` / 括号 / for-of 体共用。

const MAX_DEPTH: usize = 256;

pub(super) fn enter(depth: &mut usize) -> Result<(), String> {
    if *depth >= MAX_DEPTH {
        return Err("条件嵌套超过上限".into());
    }
    *depth += 1;
    Ok(())
}
