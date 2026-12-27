//! Lean `TritBDD` 模型锚点：规范 OBDD 的节点数（`mk` 约简）与布尔函数语义。
//!
//! 对应 `lean/TritFormal/TritBDD.lean` 的 `norm` / `mk` / `apply` / `diffBool`
//! 语义模型；这里用真实 Rust 实现 `boolean_bdd_nodes_from_table` 核对代表性真值表。

use trit_bdd::boolean_bdd_nodes_from_table;

fn vars(names: &[&str]) -> Vec<String> {
    names.iter().map(|s| s.to_string()).collect()
}

#[test]
fn lean_trit_bdd_canonical_obdd_anchor() {
    let two = vars(&["a", "b"]);
    // 常假：无内部节点，只有一根终端指针（Bdd::size 口径）。
    assert_eq!(boolean_bdd_nodes_from_table(&two, &[false; 4]).unwrap(), 1);
    // 单变量 a：只建一层，一个内部节点 + 两根终端。
    assert_eq!(
        boolean_bdd_nodes_from_table(&two, &[false, true, false, true]).unwrap(),
        3
    );
    // a ∧ b：两层串起来，两个内部节点 + 两根终端。
    assert_eq!(
        boolean_bdd_nodes_from_table(&two, &[false, false, false, true]).unwrap(),
        4
    );
    // a ⊕ b：内部分支不复用（a 的两支分别指向 b 和 ¬b），三个内部节点 + 两根终端。
    assert_eq!(
        boolean_bdd_nodes_from_table(&two, &[false, true, true, false]).unwrap(),
        5
    );
}

#[test]
fn lean_trit_bdd_constant_function_skips_all_levels() {
    let names = vars(&["x0", "x1", "x2"]);
    // 与变量无关的常真函数：规范图可以完全跳过三层。
    assert_eq!(boolean_bdd_nodes_from_table(&names, &[true; 8]).unwrap(), 1);
    // 只依赖 x0：三层变量中只有根层保留一个节点。
    let only_x0: Vec<bool> = (0..8).map(|i| i % 2 == 0).collect();
    assert_eq!(boolean_bdd_nodes_from_table(&names, &only_x0).unwrap(), 3);
}
