pub(crate) struct GenArgs {
    pub(crate) margin_buffer: f32,
    pub(crate) extra_train_pairs: Option<String>,
    pub(crate) all_test: bool,
    pub(crate) lowrank: crate::args_parse::args_parse_gen::lowrank_args::LowRankArgs,
}
impl Default for GenArgs {
    fn default() -> Self {
        Self {
            margin_buffer: 0.05,
            extra_train_pairs: None,
            all_test: false,
            lowrank: crate::args_parse::args_parse_gen::lowrank_args::LowRankArgs::default(),
        }
    }
}
