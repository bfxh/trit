//! `dpll` 的不变量测试：残基表形状、换号、单位子句插拔、组件变量去重与排序。`trit-count` 的
//! 穷举对拍（`tests/cnf_fuzz.rs`）跑得慢，这些断言负责在毫秒内把结构性问题钉住。

use super::*;

/// 表格不变量：第 0 段永远是占位空段、`starts` 末位哨兵等于文字总数、真实段按字典序有序。
///
/// 这条不是装饰：扁平化第一版就是 `sort()` 重建表时少写了一个 0，第一条真实子句被当成
/// 占位丢掉，症状是计数偏大 —— 靠 `cnf_fuzz` 的穷举对拍才发现。把不变量在这里直接钉住，
/// 下次不必等对拍跑完才报红。
fn assert_invariants(table: &Table, context: &str) {
    assert!(
        table.clause(0).is_empty(),
        "{context}：第 0 段必须是占位空段，实际是 {:?}",
        table.clause(0)
    );
    assert_eq!(table.starts[0], 0, "{context}：段表必须从 0 开始");
    assert!(
        table.starts.windows(2).all(|pair| pair[0] <= pair[1]),
        "{context}：段起点必须单调不减，实际 {starts:?}",
        starts = table.starts
    );
    assert_eq!(
        table.starts.last().copied().map(|end| end as usize),
        Some(table.lits.len()),
        "{context}：末位哨兵必须等于文字总数"
    );
    let mut previous: Option<&[i32]> = None;
    for clause in table.iter() {
        if let Some(old) = previous {
            assert!(
                old <= clause,
                "{context}：子句表必须有序，{old:?} 与 {clause:?} 反了"
            );
        }
        previous = Some(clause);
    }
}

#[test]
fn residue_preserves_the_table_invariants() {
    // 一组会触发强制闭包 + 换号 + 重排的子句：[-1,2] 与 [1] 一起把 2 逼成单位传播。
    let nested = normalize(&[vec![-1, 2], vec![1], vec![2, -3], vec![-2, 3, -4]], 4);
    let table = Table::from_nested(&nested);
    assert_invariants(&table, "建表");
    let (numbered, m, assigned) = residue(&table, 4).expect("可满足");
    assert_eq!((m, assigned), (2, 2), "1 与 2 被强制赋值，只剩 3、4");
    assert_invariants(&numbered, "residue");
}
#[test]
fn renumber_preserves_the_table_invariants() {
    let nested = normalize(&[vec![1, 2], vec![-2], vec![3, 4], vec![-4, 3]], 4);
    let table = Table::from_nested(&nested);
    let parts = decompose(&table, 4).expect("两个互不相干的组件");
    assert_eq!(parts.len(), 2);
    for (vars, indices) in &parts {
        let local = renumber(&table, indices, vars);
        assert_eq!(local.len(), indices.len(), "组件里的子句数不能被改写");
        assert_invariants(&local, "renumber");
    }
}
#[test]
fn decompose_vars_are_unique_and_ascending() {
    // 同一组件里两条子句共用变量，收集时必然出现重复；`renumber` 的编号依赖
    // 「变量升序且不重复」这一点，否则同一个变量会拿到两个新号（残基会被悄悄改坏，
    // 计数偏大偏小都有可能）。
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
    let parts = decompose(&table, 6).expect("两个互不相干的组件");
    assert_eq!(parts.len(), 2, "1-2-3 与 4-5-6 是两组");
    for (vars, _) in &parts {
        let mut expected = vars.clone();
        expected.sort_unstable();
        expected.dedup();
        assert_eq!(vars, &expected, "组件变量必须升序且不重复");
    }
}

#[test]
fn insert_unit_and_remove_round_trip_bitwise() {
    let nested = normalize(&[vec![-3, 4], vec![1, 2], vec![2, -1]], 4);
    let mut table = Table::from_nested(&nested);
    let before = (table.lits.clone(), table.starts.clone());
    for lit in [1i32, -1, 4, -4, 2, -2, 3, -3] {
        let at = table.insert_unit(lit);
        assert_eq!(table.clause(at), &[lit], "{lit} 必须落在自己那一段");
        assert_invariants(&table, "插单位子句后");
        table.remove_unit(at);
        assert_eq!(table.lits, before.0, "摘掉 {lit} 之后文字流必须逐位还原");
        assert_eq!(table.starts, before.1, "摘掉 {lit} 之后段表必须逐位还原");
    }
}
#[test]
fn insert_unit_lands_in_sorted_position() {
    // 规范形之后的表序是 [-3,4] < [2] < [3,-4]（切片字典序按首文字的**带符号值**比）。
    let nested = normalize(&[vec![2], vec![3, -4], vec![-3, 4]], 4);
    let mut table = Table::from_nested(&nested);
    let at = table.insert_unit(1);
    assert_eq!(table.clause(at), &[1], "单位子句必须落在它自己那一段");
    assert_eq!(table.clause(at - 1), &[-3, 4], "前一段必须字典序更小");
    assert_eq!(table.clause(at + 1), &[2], "后一段必须字典序更大");
    assert_invariants(&table, "插入 [1] 之后");
    table.remove_unit(at);
    let at = table.insert_unit(-4);
    assert_eq!(table.clause(at), &[-4]);
    assert_invariants(&table, "插入 [-4] 之后");
}
