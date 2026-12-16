//! 后端入口守卫：`res` 契约与固定 U 形拓扑的层数下界。

/// 后端前向对 `res` 的要求。
///
/// 网络是 U 形三层：`h2 = res / 2`、`h4 = res / 4` 都是**整数除法**，回溯时 `convt` 上采样
/// `×2` 两次才回到 `res`。所以 `res` 必须是 4 的整数倍；`res < 4` 时 `h4` 直接是 0。
pub fn res_is_backend_usable(res: u32) -> bool {
    res >= 4 && res.is_multiple_of(4)
}

/// `RefCpu::forward` 按固定层号取到 `HEAD`，层数不足时必须返回 `Err` 而不是裸索引。
pub(super) fn ensure_layers(n: usize) -> Result<(), String> {
    let need = super::HEAD + 1;
    if n < need {
        return Err(format!("RefCpu 需要至少 {need} 层，模型只有 {n} 层"));
    }
    Ok(())
}
