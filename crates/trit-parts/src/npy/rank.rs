//! i32 数组只接受二维：seg 形状来自不可信资产。

pub(super) fn two(shape: &[usize]) -> Result<(), String> {
    if shape.len() == 2 {
        return Ok(());
    }
    Err(format!("int32 必须是 2 维，得到 {} 维", shape.len()))
}
