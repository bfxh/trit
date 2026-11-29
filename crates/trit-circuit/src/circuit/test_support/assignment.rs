//! SAT 测试的赋值求值辅助。

use std::collections::BTreeMap;

use trit_core::algebra::Algebra;
use trit_core::value::Ternary;

use super::super::graph::topological_order;
use super::super::types::Circuit;
use super::evaluate_with_fault;

/// 测试辅助：用给定赋值求值，可选注入门引脚故障。
#[cfg(feature = "sat")]
pub(crate) fn simulate_assignment(
    circuit: &Circuit,
    inputs: &BTreeMap<String, Ternary>,
    alg: Algebra,
    fault: Option<(usize, usize, Ternary)>,
) -> BTreeMap<String, Ternary> {
    let order = topological_order(circuit).expect("测试电路应能拓扑排序");
    evaluate_with_fault(circuit, inputs.clone(), alg, fault, &order)
}
