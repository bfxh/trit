//! Feature-gated exactness gate for the optional GPU exhaustive backend.
//!
//! Runs only with `--features gpu`, and only if a GPU adapter is available.
//! If there is no adapter the backend returns `None` and the test fails
//! loudly rather than silently downgrading the check.

#![cfg(feature = "gpu")]

use std::collections::HashSet;

use trit_core::algebra::Algebra;
use trit_core::bits::TruthTable;
use trit_core::value::Ternary;
use trit_count::gpu::evaluate_assignments;
use trit_count::oracle::count_exhaustive;
use trit_eval::truth_table;
use trit_fuzz::SeedRng;
use trit_fuzz::corpus::random_expr;

const N_VARS: usize = 12;

fn ternary_code(value: Ternary) -> i32 {
    match value {
        Ternary::False => -1,
        Ternary::Unknown => 0,
        Ternary::True => 1,
    }
}

fn expand_values(table: &TruthTable, declared: &[String], n_cases: usize) -> Vec<i32> {
    let used = &table.variables;
    let mut pos_in_used = vec![None; declared.len()];
    for (i, name) in declared.iter().enumerate() {
        pos_in_used[i] = used.iter().position(|used_name| used_name == name);
    }
    let powers: Vec<usize> = (0..used.len()).map(|i| 3usize.pow(i as u32)).collect();
    (0..n_cases)
        .map(|gid| {
            let mut x = gid;
            let mut index = 0usize;
            for used_index in &pos_in_used {
                let digit = x % 3;
                x /= 3;
                if let Some(used_index) = used_index {
                    index += digit * powers[*used_index];
                }
            }
            ternary_code(table.values[index])
        })
        .collect()
}

#[test]
fn gpu_exhaustive_matches_truth_table_n_twelve() {
    let declared: Vec<String> = (0..N_VARS).map(|i| format!("v{i}")).collect();
    let n_cases = 3usize.pow(N_VARS as u32);
    let mut rng = SeedRng::new(0x1234_5678_9ABC_DEF0);
    let binary = HashSet::new();

    for alg in Algebra::ALL {
        for target in [Ternary::False, Ternary::True, Ternary::Unknown] {
            let expr = random_expr(&mut rng, &declared, 4);
            let table = truth_table(&expr, alg).expect("truth table");
            let cpu_values = expand_values(&table, &declared, n_cases);
            let gpu_values = evaluate_assignments(&expr, &declared, alg)
                .expect("GPU backend must be available for the gpu feature gate");
            assert_eq!(gpu_values.len(), n_cases, "GPU row count");
            assert_eq!(
                gpu_values, cpu_values,
                "GPU must match CPU truth table row by row: alg={alg} target={target:?}"
            );

            let cpu_count = count_exhaustive(&expr, &declared, &binary, alg, target);
            let gpu_count = gpu_values
                .iter()
                .filter(|value| **value == ternary_code(target))
                .count() as u128;
            assert_eq!(
                gpu_count, cpu_count,
                "GPU count must match exhaustive oracle: alg={alg} target={target:?}"
            );
        }
    }
}
