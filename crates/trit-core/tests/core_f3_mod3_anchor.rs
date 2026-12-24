//! `trit-core::f3` GF(3) 双位平面接口的代码级锚点：把真实 Rust 路径与
//! `F3Mod3Spec` / `F3Mod3Refines` 的字级 popcount 模型和逐 trit 标量模型对拍。

use trit_core::TriVec;
use trit_core::value::Ternary::{self, False, True, Unknown};

fn scalar_digit(t: Ternary) -> usize {
    match t {
        False => 0,
        True => 1,
        Unknown => 2,
    }
}

fn from_residue(residue: usize) -> Ternary {
    match residue % 3 {
        0 => False,
        1 => True,
        _ => Unknown,
    }
}

fn scalar_sum(values: &[Ternary]) -> Ternary {
    from_residue(values.iter().map(|&t| scalar_digit(t)).sum())
}

fn scalar_dot(xs: &[Ternary], ws: &[Ternary]) -> Ternary {
    from_residue(
        xs.iter()
            .zip(ws)
            .map(|(&x, &w)| scalar_digit(x) * scalar_digit(w))
            .sum(),
    )
}

#[test]
fn core_f3_sum_mod3_refines_model() {
    for len in [0usize, 1, 5, 63, 64, 65, 127, 128, 129] {
        for seed in 0..4usize {
            let values: Vec<Ternary> = (0..len)
                .map(|i| from_residue(i * 7 + seed * 11 + i / 5))
                .collect();
            let tv = TriVec::from_ternary(&values);
            assert_eq!(tv.sum_mod3(), scalar_sum(&values), "len={len} seed={seed}");
        }
    }
}

#[test]
fn core_f3_dot_mod3_refines_model() {
    for len in [0usize, 1, 5, 63, 64, 65, 128, 129, 257] {
        for seed in 0..4usize {
            let xs: Vec<Ternary> = (0..len)
                .map(|i| from_residue(i * 3 + seed * 17 + 1))
                .collect();
            let ws: Vec<Ternary> = (0..len)
                .map(|i| from_residue(i * 5 + seed * 13 + 2))
                .collect();
            let got = TriVec::from_ternary(&xs).dot_mod3(&TriVec::from_ternary(&ws));
            assert_eq!(got, scalar_dot(&xs, &ws), "len={len} seed={seed}");
        }
    }
}

#[test]
fn core_f3_mod3_boundary_cases() {
    let zeros = TriVec::from_ternary(&[False; 70]);
    let ones = TriVec::from_ternary(&[True; 70]);
    let unknowns = TriVec::from_ternary(&[Unknown; 70]);

    assert_eq!(zeros.sum_mod3(), False);
    assert_eq!(ones.sum_mod3(), from_residue(70));
    assert_eq!(unknowns.sum_mod3(), from_residue(2 * 70));
    assert_eq!(zeros.dot_mod3(&ones), False);
    assert_eq!(ones.dot_mod3(&ones), from_residue(70));
    assert_eq!(unknowns.dot_mod3(&ones), from_residue(2 * 70));

    let mixed = TriVec::from_ternary(&[True, Unknown, False, Unknown]);
    assert_eq!(mixed.sum_mod3(), from_residue(5));
    assert_eq!(mixed.dot_mod3(&mixed), from_residue(9));
    assert_eq!(TriVec::from_ternary(&[]).sum_mod3(), False);
    assert_eq!(
        TriVec::from_ternary(&[]).dot_mod3(&TriVec::from_ternary(&[])),
        False
    );
}
