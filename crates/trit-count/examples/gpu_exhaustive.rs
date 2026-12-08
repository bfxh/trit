//! GPU 三值穷举原型：一个 GPU 线程对应一个三进制赋值。
//!
//! 这不是替代全部测试，而是验证“纯测试向量可以精确地按线程铺到 GPU 上”：
//! - 12 个三值变量，`3^12 = 531_441` 个赋值，一个线程一个赋值；
//! - 表达式编译为 postfix bytecode，WGSL 用固定栈解释；
//! - CPU 端用 `trit_eval::truth_table` 全量求值，逐例 bit-exact 对拍；
//! - 同时用 `trit_count::oracle::count_exhaustive` 校验计数。
//!
//! 运行：
//! `cargo run -p trit-count --features gpu --example gpu_exhaustive --release`

use std::collections::HashSet;
use std::time::Instant;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::bits::TruthTable;
use trit_core::parser::Parser;
use trit_core::value::Ternary;
use trit_count::gpu::evaluate_assignments;
use trit_count::oracle::count_exhaustive;
use trit_eval::truth_table;
use trit_fuzz::SeedRng;
use trit_fuzz::corpus::random_expr;

const MAX_VARS: usize = 12;

fn ternary_code(v: Ternary) -> i32 {
    match v {
        Ternary::False => -1,
        Ternary::Unknown => 0,
        Ternary::True => 1,
    }
}

fn count_value(values: &[i32], target: i32) -> usize {
    values.iter().filter(|v| **v == target).count()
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

fn verify_case(
    label: &str,
    expr: &Expr,
    declared: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
) {
    let used = expr.variables();
    let start_cpu = Instant::now();
    let table = truth_table(expr, alg).expect("truth table");
    assert_eq!(
        table.variables, used,
        "{label}: truth table variable order must match expression variables"
    );
    let n_cases = 3usize.pow(declared.len() as u32);
    assert_eq!(
        table.values.len(),
        3usize.pow(used.len() as u32),
        "{label}: truth table row count"
    );
    let cpu_values = expand_values(&table, declared, n_cases);
    let cpu_ms = start_cpu.elapsed().as_secs_f64() * 1000.0;

    let start_gpu = Instant::now();
    let gpu_values = evaluate_assignments(expr, declared, alg).expect("GPU backend");
    let gpu_ms = start_gpu.elapsed().as_secs_f64() * 1000.0;
    assert_eq!(gpu_values.len(), n_cases, "{label}: GPU row count");

    let mut mismatches = 0usize;
    for (i, (cpu, gpu)) in cpu_values.iter().zip(gpu_values.iter()).enumerate() {
        if cpu != gpu {
            if mismatches < 4 {
                eprintln!("{label}: MISMATCH row={i} cpu={cpu} gpu={gpu}");
            }
            mismatches += 1;
        }
    }

    let start_oracle = Instant::now();
    let cpu_count = count_exhaustive(expr, declared, binary, alg, target);
    let oracle_ms = start_oracle.elapsed().as_secs_f64() * 1000.0;
    let target_code = ternary_code(target);
    let gpu_count = count_value(&gpu_values, target_code) as u128;
    let table_count = count_value(&cpu_values, target_code) as u128;
    assert_eq!(
        cpu_count, table_count,
        "{label}: exhaustive oracle vs truth table count"
    );
    assert_eq!(
        cpu_count, gpu_count,
        "{label}: exhaustive oracle vs GPU count"
    );

    eprintln!(
        "{label}: used_vars={} cases={n_cases} cpu_truth_table={cpu_ms:.2}ms \
         gpu={gpu_ms:.2}ms oracle={oracle_ms:.2}ms value_mismatches={mismatches} \
         count={cpu_count}",
        used.len()
    );
    assert_eq!(
        mismatches, 0,
        "{label}: GPU values must match CPU truth table"
    );
}

fn main() {
    // 12 个变量必须全部出现在表达式里，保证真值表的行数正好是 3^12。
    let text = "((v0 & v1) | (v2 ^ v3)) => ((v4 <=> v5) & !(v6 | v7)) | \
                (v8 & (v9 | (v10 <=> v11)))";
    let expr = Parser::parse(text).expect("parse");
    let vars = expr.variables();
    assert_eq!(
        vars.len(),
        MAX_VARS,
        "expected exactly {MAX_VARS} vars, got {vars:?}"
    );
    let n_cases = 3usize.pow(MAX_VARS as u32);
    eprintln!("vars={vars:?} cases={n_cases}");

    // 先做一次暖机，避免把设备初始化算进第一组读数。
    let _ = evaluate_assignments(&expr, &vars, Algebra::Kleene).expect("GPU warmup");

    let binary = HashSet::new();

    for alg in Algebra::ALL {
        let start_cpu = Instant::now();
        let table = truth_table(&expr, alg).expect("truth table");
        assert_eq!(
            table.variables, vars,
            "truth table variable order must match GPU mapping"
        );
        assert_eq!(table.values.len(), n_cases, "truth table row count");
        let cpu_values: Vec<i32> = table.values.iter().copied().map(ternary_code).collect();
        let cpu_ms = start_cpu.elapsed().as_secs_f64() * 1000.0;

        let start_gpu = Instant::now();
        let gpu_values = evaluate_assignments(&expr, &vars, alg).expect("GPU backend");
        let gpu_ms = start_gpu.elapsed().as_secs_f64() * 1000.0;
        assert_eq!(gpu_values.len(), n_cases, "GPU row count");

        let mut mismatches = 0usize;
        for (i, (cpu, gpu)) in cpu_values.iter().zip(gpu_values.iter()).enumerate() {
            if cpu != gpu {
                if mismatches < 8 {
                    let mut x = i as u32;
                    let mut digits = Vec::new();
                    for _ in 0..MAX_VARS {
                        digits.push((x % 3) as i8 - 1);
                        x /= 3;
                    }
                    eprintln!("MISMATCH alg={alg} row={i} digits={digits:?} cpu={cpu} gpu={gpu}");
                }
                mismatches += 1;
            }
        }

        let mut count_mismatches = 0usize;
        let start_oracle = Instant::now();
        for target in [Ternary::False, Ternary::Unknown, Ternary::True] {
            let target_code = ternary_code(target);
            let cpu_count = count_exhaustive(&expr, &vars, &binary, alg, target);
            let gpu_count = count_value(&gpu_values, target_code) as u128;
            let table_count = count_value(&cpu_values, target_code) as u128;
            if cpu_count != table_count || cpu_count != gpu_count {
                eprintln!(
                    "COUNT MISMATCH alg={alg} target={target:?} oracle={cpu_count} \
                     table={table_count} gpu={gpu_count}"
                );
                count_mismatches += 1;
            }
        }
        let oracle_ms = start_oracle.elapsed().as_secs_f64() * 1000.0;

        eprintln!(
            "alg={alg} cases={n_cases} cpu_truth_table={cpu_ms:.2}ms gpu={gpu_ms:.2}ms \
             oracle_3targets={oracle_ms:.2}ms value_mismatches={mismatches} \
             count_mismatches={count_mismatches} counts(false={}, unknown={}, true={})",
            count_value(&cpu_values, -1),
            count_value(&cpu_values, 0),
            count_value(&cpu_values, 1)
        );
        assert_eq!(mismatches, 0, "GPU values must match CPU truth table");
        assert_eq!(count_mismatches, 0, "GPU/oracle counts must match");
    }

    // 复刻 `random_n_twelve_match_exhaustive` 的 9 组随机表达式：
    // 声明 12 个变量，表达式可能只用到其中一部分；未用变量在 GPU/CPU
    // 两侧都按完整 3^12 域展开，计数与逐例值都必须精确相等。
    let declared: Vec<String> = (0..MAX_VARS).map(|i| format!("v{i}")).collect();
    let mut rng = SeedRng::new(0x1234_5678_9ABC_DEF0);
    for alg in Algebra::ALL {
        for target in [Ternary::False, Ternary::True, Ternary::Unknown] {
            let expr = random_expr(&mut rng, &declared, 4);
            let label = format!("random_n_twelve alg={alg} target={target:?}");
            verify_case(&label, &expr, &declared, &binary, alg, target);
        }
    }

    eprintln!("GPU exhaustive prototype: all algebras + random_n_twelve bit-exact");
}
