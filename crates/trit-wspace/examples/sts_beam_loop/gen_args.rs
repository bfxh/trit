pub(crate) struct GenArgs {
    pub(crate) margin_buffer: f32,
    pub(crate) extra_train_pairs: Option<String>,
    pub(crate) all_test: bool,
    pub(crate) structural: crate::args_parse::args_parse_gen::structural_args::StructuralArgs,
}
impl Default for GenArgs {
    fn default() -> Self {
        Self {
            margin_buffer: 0.05,
            extra_train_pairs: None,
            all_test: false,
            structural: Default::default(),
        }
    }
}
