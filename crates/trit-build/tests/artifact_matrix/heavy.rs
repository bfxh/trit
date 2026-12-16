use super::*;

#[test]
#[ignore = "12 变量矩阵会写约 500 MB，默认门禁不跑；用 --ignored 复算"]
fn matrix_12_vars_all_backends_and_cache_states() {
    run_case(12);
}
