//! 初始状态一致性断言：真实 judge 与 fast 路径必须给出同一 baseline 错误与零 guard 回归。

use crate::data::Loaded;
use crate::search::State;

pub(crate) fn check_initial(data: &Loaded, state: &State, objective: &[usize]) {
    let exact_wrong = objective
        .iter()
        .filter(|&&index| data.base_pred[index] != data.want[index])
        .count();
    assert_eq!(
        state.wrong, exact_wrong,
        "fast baseline must match exact judge"
    );
    assert_eq!(state.guard_regressions, 0, "guard baseline must be exact");
}
