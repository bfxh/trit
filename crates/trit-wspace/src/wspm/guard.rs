//! WSPM 打包/解包的共享守卫与标签映射。

use crate::error::{Error, Result};
use crate::net::Net;

pub(super) fn method_id(format: &str) -> Result<u8> {
    match format {
        "wsp2" => Ok(0),
        "wsp3" => Ok(1),
        "wsp4" => Ok(2),
        other => Err(Error::Wire(format!("未知打包格式 `{other}`"))),
    }
}

pub(super) fn method_name(method: u8) -> &'static str {
    match method {
        1 => "wsp3",
        2 => "wsp4",
        _ => "wsp2",
    }
}

pub(super) fn single_layer(net: &Net, vector: bool, name: &str) -> Result<()> {
    let layers = net.layers().len();
    if layers != 1 {
        return Err(Error::Wire(format!("`{name}` 不是单层网络（{layers} 层）")));
    }
    vector_shape(net.layers()[0].rows(), vector, name)
}

pub(super) fn vector_shape(rows: usize, vector: bool, name: &str) -> Result<()> {
    if vector && rows != 1 {
        return Err(Error::Wire(format!(
            "`{name}` 标记为 vector 但行数为 {rows}（应为 1）"
        )));
    }
    Ok(())
}

pub(super) fn usize_field(value: u64, name: &str, field: &str) -> Result<usize> {
    usize::try_from(value).map_err(|_| Error::Wire(format!("`{name}` 的 {field} 超出 usize")))
}
