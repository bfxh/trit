//! 泛化专项参数：对称 margin buffer 与官方 STS-B 训练集外挂。

pub(crate) struct GenArgs {
    pub(crate) margin_buffer: f32,
    pub(crate) extra_train_pairs: Option<String>,
    pub(crate) all_test: bool,
}

impl Default for GenArgs {
    fn default() -> Self {
        Self {
            margin_buffer: 0.05,
            extra_train_pairs: None,
            all_test: false,
        }
    }
}
