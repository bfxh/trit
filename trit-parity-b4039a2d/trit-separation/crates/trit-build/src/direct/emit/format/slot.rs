//! 变量槽位 0 的短写：`*v`；其余保持 `v[slot]`。

pub(crate) fn var(slot: usize) -> String {
    if slot == 0 {
        "*v".into()
    } else {
        format!("v[{slot}]")
    }
}
