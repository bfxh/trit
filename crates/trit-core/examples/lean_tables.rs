//! 生成 Lean 真值表期望值，用于 `scripts/lean_align.py` 做自动对齐。
//!
//! 输出不是给人读的散文，而是 `lean/TritFormal/GeneratedTables.lean` 的
//! 完整内容：每个三值运算的 3×3 表被写成一条 `example`，由 Lean 内核
//! 逐格 `decide`。Rust 侧改了表而 Lean 侧没跟上（或反过来）时，
//! 生成文件与 Rust 输出不一致，`lean_align.py` 会失败。
//!
//! 运行：
//! `cargo run --quiet -p trit-core --example lean_tables`

use trit_core::{Algebra, Ternary};

/// Lean 构造子名：`Ternary.False` 等，和 `lean/TritFormal/Trit.lean` 对齐。
fn lean(v: Ternary) -> &'static str {
    match v {
        Ternary::False => "Ternary.False",
        Ternary::Unknown => "Ternary.Unknown",
        Ternary::True => "Ternary.True",
    }
}

fn tuple(values: &[Ternary]) -> String {
    values
        .iter()
        .map(|v| lean(*v))
        .collect::<Vec<_>>()
        .join(", ")
}

/// 生成一条 `example`：左边是 Lean 定义对九个输入组合的求值，右边是
/// Rust `trit-core` 的同一张表。两侧都由 `decide` 封闭。
fn table(lean_op: &str, rust_values: &[Ternary]) -> String {
    let mut left = Vec::with_capacity(9);
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            left.push(format!("{lean_op} {} {}", lean(a), lean(b)));
        }
    }
    format!(
        "example :\n    [{}] =\n    [{}] := by decide\n",
        left.join(",\n     "),
        tuple(rust_values)
    )
}

fn unary(lean_op: &str, rust_values: &[Ternary]) -> String {
    let left = Ternary::ALL
        .iter()
        .map(|v| format!("{lean_op} {}", lean(*v)))
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "example : [{left}] = [{}] := by decide\n",
        tuple(rust_values)
    )
}

fn main() {
    println!("/-");
    println!("trit-formal / GeneratedTables.lean");
    println!();
    println!("**自动生成，禁止手改**：由 `scripts/lean_align.py --write` 从");
    println!("`crates/trit-core` 的 `Algebra` 表重新生成；`python3 scripts/lean_align.py`");
    println!("在 CI/本地核对生成文件与当前 Rust 实现逐格一致。");
    println!();
    println!("每个 `example` 的左侧是 Lean 定义，右侧是 Rust 实现的期望值；");
    println!("两侧不一致时 `lake build` 直接失败。");
    println!("-/");
    println!();
    println!("import TritFormal.Trit");
    println!("import TritFormal.K3");
    println!("import TritFormal.L3");
    println!("import TritFormal.B3");
    println!();

    let mut values = Vec::with_capacity(9);
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Kleene.and(a, b));
        }
    }
    println!("{}", table("K3.kand", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Kleene.or(a, b));
        }
    }
    println!("{}", table("K3.kor", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(a ^ b);
        }
    }
    println!("{}", table("K3.kxor", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Kleene.strong_add(a, b));
        }
    }
    println!("{}", table("K3.kstrongAdd", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Kleene.implies(a, b));
        }
    }
    println!("{}", table("K3.kimp", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Kleene.equiv(a, b));
        }
    }
    println!("{}", table("K3.keq", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Lukasiewicz.strong_add(a, b));
        }
    }
    println!("{}", table("L3.strongAdd", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Lukasiewicz.strong_and(a, b));
        }
    }
    println!("{}", table("L3.strongAnd", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Lukasiewicz.implies(a, b));
        }
    }
    println!("{}", table("L3.imp", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Bochvar.and(a, b));
        }
    }
    println!("{}", table("B3.band", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Bochvar.or(a, b));
        }
    }
    println!("{}", table("B3.bor", &values));

    values.clear();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            values.push(Algebra::Bochvar.implies(a, b));
        }
    }
    println!("{}", table("B3.bimp", &values));

    values.clear();
    for a in Ternary::ALL {
        values.push(Algebra::Kleene.not(a));
    }
    println!("{}", unary("Ternary.knot", &values));
}
