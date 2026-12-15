//! 数字相关参数：后缀数字上界与纯数字日期块开关。

/// 前缀数字只影响「词 + 数字」的尾巴长度；`dates` 决定是否铺纯数字生日。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Digits {
    pub max: u32,
    pub dates: bool,
}

/// 掩码与它的显式空间上界绑在一起，避免「有掩码没上限」的半配置状态。
#[derive(Clone, Debug)]
pub struct MaskOpt {
    pub pattern: String,
    pub max_space: u64,
}
