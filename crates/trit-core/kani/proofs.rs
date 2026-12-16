//! Kani 有界模型检查的 harness（只在 `cfg(kani)` 下编译）。
//!
//! 三条都钉在 `trit-core` 的标量算子上，输入是 `u8 % 3` 映射出的三值与三套代数，
//! 没有堆、没有并发：Kani 的 CBMC 后端可以在秒级穷举完。
//!
//! 运行：`cargo kani -p trit-core --harness <名字>`（Linux / macOS；Windows 不支持）。

use crate::{Algebra, Ternary};

/// 任意三值：`u8 % 3` 落在 `[0, 3)`，再交给 `from_index`。
fn any_ternary() -> Ternary {
    Ternary::from_index(usize::from(kani::any::<u8>() % 3))
}

/// 任意代数：Kleene / Łukasiewicz / Bochvar 各一份。
fn any_algebra() -> Algebra {
    match kani::any::<u8>() % 3 {
        0 => Algebra::Kleene,
        1 => Algebra::Lukasiewicz,
        _ => Algebra::Bochvar,
    }
}

/// 否定对合：`¬¬a = a`，三套代数一致。
#[kani::proof]
fn not_involution() {
    let alg = any_algebra();
    let a = any_ternary();
    assert_eq!(alg.not(alg.not(a)), a);
}

/// 与交换：`a ∧ b = b ∧ a`。
#[kani::proof]
fn and_commutes() {
    let alg = any_algebra();
    let a = any_ternary();
    let b = any_ternary();
    assert_eq!(alg.and(a, b), alg.and(b, a));
}

/// 德摩根：`¬(a ∧ b) = ¬a ∨ ¬b`。
#[kani::proof]
fn de_morgan() {
    let alg = any_algebra();
    let a = any_ternary();
    let b = any_ternary();
    assert_eq!(alg.not(alg.and(a, b)), alg.or(alg.not(a), alg.not(b)));
}
