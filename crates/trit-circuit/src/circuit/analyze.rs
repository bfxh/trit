//! 电路分析：3^n 输出域枚举与 stuck-at 故障检测。

use std::collections::{BTreeMap, BTreeSet};

use trit_core::algebra::Algebra;

use super::sim::{detect_faults_bitplan, output_domains};
use super::types::{Circuit, CircuitError, CircuitReport, Fault, FaultReport};
use super::validate::validate;

/// 对电路做一次完整分析。
pub fn analyze(circuit: &Circuit, alg: Algebra) -> Result<CircuitReport, CircuitError> {
    validate(circuit)?;
    // 输出域枚举与故障分析共用同一输入上限：超限时在 3^n 循环之前失败。
    if circuit.input_count() > 16 {
        return Err(CircuitError::TooManyInputs(circuit.input_count()));
    }

    let (unknown_outputs, domains) = output_domains(circuit, alg)?;
    let output_domains: BTreeMap<String, BTreeSet<_>> = circuit
        .outputs
        .iter()
        .zip(domains)
        .map(|(output, domain)| (output.name().to_string(), domain))
        .collect();

    let (redundant, faults) = detect_faults(circuit, alg)?;

    Ok(CircuitReport {
        circuit: circuit.name.clone(),
        algebra: alg,
        input_count: circuit.input_count(),
        output_count: circuit.outputs.len(),
        gate_count: circuit.gates.len(),
        unknown_output_combinations: unknown_outputs,
        redundant_inputs: redundant,
        faults,
        output_domains,
    })
}
/// 检查电路结构合法性。
/// 只做故障分析，不做 `3^n` 输出域枚举（ATPG 用）。
pub fn analyze_faults(circuit: &Circuit, alg: Algebra) -> Result<Vec<Fault>, CircuitError> {
    validate(circuit)?;
    let (_, faults) = detect_faults(circuit, alg)?;
    Ok(faults)
}

fn reachable_signals(circuit: &Circuit) -> BTreeSet<String> {
    let mut reachable: BTreeSet<String> = circuit
        .outputs
        .iter()
        .map(|s| s.name().to_string())
        .collect();
    loop {
        let mut changed = false;
        for gate in &circuit.gates {
            if !reachable.contains(gate.output.name()) {
                continue;
            }
            for input in &gate.inputs {
                if reachable.insert(input.name().to_string()) {
                    changed = true;
                }
            }
        }
        if !changed {
            break;
        }
    }
    reachable
}

fn detect_faults(circuit: &Circuit, alg: Algebra) -> Result<FaultReport, CircuitError> {
    let input_count = circuit.input_count();
    if input_count > 16 {
        return Err(CircuitError::TooManyInputs(input_count));
    }
    let reachable = reachable_signals(circuit);
    detect_faults_bitplan(circuit, alg, &reachable)
}
