//! 组件相关的测试：并查集、换号、分组覆盖。

use super::*;

/// 测试用：按表内容手搓并查集（`residue` 在返回值里带上它，这里复用同一套 union）。
fn connected_parent(table: &Table, k: usize) -> Vec<usize> {
    let mut parent: Vec<usize> = (0..=k).collect();
    for clause in table.iter() {
        let first = clause[0].unsigned_abs() as usize;
        for lit in &clause[1..] {
            union(&mut parent, first, lit.unsigned_abs() as usize);
        }
    }
    parent
}

#[test]
fn renumber_preserves_the_table_invariants() {
    let nested = normalize(&[vec![1, 2], vec![-2], vec![3, 4], vec![-4, 3]], 4);
    let table = Table::from_nested(&nested);
    let parts = decompose(&table, connected_parent(&table, 4)).expect("两个互不相干的组件");
    assert_eq!(parts.len(), 2);
    let mut seen = vec![false; 5];
    let mut map = vec![0i32; 5];
    for indices in &parts {
        let (local, vars) = renumber(&table, indices, &mut seen, &mut map);
        assert_eq!(local.len(), indices.len(), "组件里的子句数不能被改写");
        assert_invariants(&local, "renumber");
        // 发号必须是 1..=vars 的一段连续编号：每个新号都被用到，且没有越界号。
        let mut used: Vec<usize> = local
            .iter()
            .flat_map(|clause| clause.iter().map(|lit| lit.unsigned_abs() as usize))
            .collect();
        used.sort_unstable();
        used.dedup();
        assert_eq!(used, (1..=vars).collect::<Vec<_>>(), "新号必须是 1..=vars");
    }
}

#[test]
fn decompose_groups_are_disjoint_and_cover_every_clause() {
    // 组件按「首文字所在连通块」分组：每条子句必须恰好落进一个组，不能漏也不能重复。
    let nested = normalize(
        &[
            vec![1, 2],
            vec![-1, 3],
            vec![2, -3],
            vec![4, 5],
            vec![5, -6],
        ],
        6,
    );
    let table = Table::from_nested(&nested);
    let parts = decompose(&table, connected_parent(&table, 6)).expect("两个互不相干的组件");
    assert_eq!(parts.len(), 2, "1-2-3 与 4-5-6 是两组");
    let mut all: Vec<usize> = parts.iter().flatten().copied().collect();
    all.sort_unstable();
    assert_eq!(
        all,
        (1..=table.len()).collect::<Vec<_>>(),
        "每个段下标必须恰好出现一次"
    );
}
