//! `trit-core` 三值代数的独立真值表锚点：逐格手写 3×3 期望值，穷举全部代数与输入。
//!
//! 期望表不调用被测算子，只按 K3 / Ł3 / B3 的标准定义列表；任何把 `Unknown`
//! 静默压进二值分支的实现都会在这里逐格判红。

use trit_core::algebra::Algebra;
use trit_core::value::Ternary::{self, False as F, True as T, Unknown as X};

type Table = [[Ternary; 3]; 3];

fn assert_binary(
    op: &str,
    alg: Algebra,
    actual: impl Fn(Algebra, Ternary, Ternary) -> Ternary,
    expected: Table,
) {
    for (i, a) in Ternary::ALL.into_iter().enumerate() {
        for (j, b) in Ternary::ALL.into_iter().enumerate() {
            assert_eq!(
                actual(alg, a, b),
                expected[i][j],
                "{op} alg={alg:?} a={a:?} b={b:?}"
            );
        }
    }
}

fn and_table(alg: Algebra) -> Table {
    match alg {
        Algebra::Kleene | Algebra::Lukasiewicz => [[F, F, F], [F, X, X], [F, X, T]],
        Algebra::Bochvar => [[F, X, F], [X, X, X], [F, X, T]],
    }
}

fn or_table(alg: Algebra) -> Table {
    match alg {
        Algebra::Kleene | Algebra::Lukasiewicz => [[F, X, T], [X, X, T], [T, T, T]],
        Algebra::Bochvar => [[F, X, T], [X, X, X], [T, X, T]],
    }
}

fn strong_add_table(alg: Algebra) -> Table {
    match alg {
        Algebra::Kleene | Algebra::Bochvar => [[F, X, F], [X, X, X], [F, X, T]],
        Algebra::Lukasiewicz => [[F, X, T], [X, T, T], [T, T, T]],
    }
}

fn strong_and_table(alg: Algebra) -> Table {
    match alg {
        Algebra::Kleene | Algebra::Bochvar => [[F, X, F], [X, X, X], [F, X, T]],
        Algebra::Lukasiewicz => [[F, F, F], [F, F, X], [F, X, T]],
    }
}

fn implies_table(alg: Algebra) -> Table {
    match alg {
        Algebra::Kleene => [[T, T, T], [X, X, T], [F, X, T]],
        Algebra::Lukasiewicz => [[T, T, T], [X, T, T], [F, X, T]],
        Algebra::Bochvar => [[T, X, T], [X, X, X], [F, X, T]],
    }
}

fn equiv_table(alg: Algebra) -> Table {
    match alg {
        Algebra::Lukasiewicz => [[T, X, F], [X, T, X], [F, X, T]],
        Algebra::Kleene | Algebra::Bochvar => [[T, X, F], [X, X, X], [F, X, T]],
    }
}

#[test]
fn not_truth_table_matches_independent_table() {
    let expected = [T, X, F];
    for alg in Algebra::ALL {
        for (i, a) in Ternary::ALL.into_iter().enumerate() {
            assert_eq!(alg.not(a), expected[i], "not alg={alg:?} a={a:?}");
        }
    }
}

#[test]
fn and_truth_table_matches_independent_tables() {
    for alg in Algebra::ALL {
        assert_binary("and", alg, Algebra::and, and_table(alg));
    }
}

#[test]
fn or_truth_table_matches_independent_tables() {
    for alg in Algebra::ALL {
        assert_binary("or", alg, Algebra::or, or_table(alg));
    }
}

#[test]
fn strong_add_truth_table_matches_independent_tables() {
    for alg in Algebra::ALL {
        assert_binary(
            "strong_add",
            alg,
            Algebra::strong_add,
            strong_add_table(alg),
        );
    }
}

#[test]
fn strong_and_truth_table_matches_independent_tables() {
    for alg in Algebra::ALL {
        assert_binary(
            "strong_and",
            alg,
            Algebra::strong_and,
            strong_and_table(alg),
        );
    }
}

#[test]
fn implies_truth_table_matches_independent_tables() {
    for alg in Algebra::ALL {
        assert_binary("implies", alg, Algebra::implies, implies_table(alg));
    }
}

#[test]
fn equiv_truth_table_matches_independent_tables() {
    for alg in Algebra::ALL {
        assert_binary("equiv", alg, Algebra::equiv, equiv_table(alg));
    }
}
