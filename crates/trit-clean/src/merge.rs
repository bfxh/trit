//! 多源四值合并（Belnap）：把同一张表的多个来源按策略合并成一张可审计的表。
//!
//! 每个单元格的每个候选值 `v` 都看成一条命题“该格取值 = v”：一个来源给出 `v`
//! 投 `T`，给出其它非空值投 `F`，给出 `NULL`（未知）投 `N`。然后按策略折叠：
//! - [`MergeStrategy::Truth`]：真序 join（[`trit_belnap::merge_truth`]），任一来源支持
//!   就保留；`NULL` 不压掉已有支持；多个候选同时保留 ⇒ 冲突。
//! - [`MergeStrategy::Knowledge`]：知识序 meet（[`trit_belnap::merge_knowledge`]），
//!   只有全部来源一致支持才保留；冲突或缺失都退化成未定。
//!
//! 合并后的表把冲突/未定格写成 SQL `NULL`（UNKNOWN），可直接交给 [`crate::evaluate`]
//! 与 [`crate::gate()`] 继续判定；逐格四值状态保留在 [`MergeReport::cells`] 里供审计，
//! 不会静默丢掉冲突。

use std::cmp::Ordering;

use trit_belnap::{B4, merge_knowledge, merge_truth};

use crate::value::{Column, Table, TableError, Value};

/// 多源合并策略。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MergeStrategy {
    /// 真序 join（`∨_t`）：任一来源支持该候选值即保留，`NULL` 不覆盖已支持的值。
    Truth,
    /// 知识序 meet（共识 `⊗`）：全部来源一致支持才保留，冲突/缺失退化为未定 `N`。
    Knowledge,
}

impl MergeStrategy {
    fn merge(self, claims: &[B4]) -> B4 {
        match self {
            Self::Truth => merge_truth(claims.iter().copied()),
            Self::Knowledge => merge_knowledge(claims.iter().copied()),
        }
    }
}

/// 按给定策略合并一组四值声明（空集合按 `trit-belnap` 口径得到 `N`）。
///
/// 这是面向“每个来源对一个命题给出 T/F/B/N”的入口；单元格值合并是它在
/// “格 = 候选值”命题上的特化。
#[must_use]
pub fn merge_claims(claims: &[B4], strategy: MergeStrategy) -> B4 {
    strategy.merge(claims)
}

/// 一个候选值及其四值合并状态。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Candidate {
    /// 候选取值（非 `NULL`）。
    pub value: Value,
    /// 合并后的四值状态：`T` 保留、`F` 排除、`B` 矛盾、`N` 未知。
    pub state: B4,
}

/// 单元格合并结论。
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum MergeDecision {
    /// 恰有一个候选值被保留（状态 `T`，且没有 `B` 候选）。
    Agreed(Value),
    /// 多个候选被保留，或出现状态为 `B` 的候选；列出所有被保留/矛盾的候选值。
    Conflicted(Vec<Value>),
    /// 没有确定候选（全 `NULL`、知识序下不一致或缺失导致 `N`）。
    Undetermined,
}

/// 单元格的四值合并结果。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CellMerge {
    /// 结论。
    pub decision: MergeDecision,
    /// 按值排序的候选值及其四值状态。
    pub candidates: Vec<Candidate>,
}

fn value_order(a: &Value, b: &Value) -> Ordering {
    match (a, b) {
        (Value::Int(x), Value::Int(y)) => x.cmp(y),
        (Value::Text(x), Value::Text(y)) => x.cmp(y),
        (Value::Int(_), Value::Text(_)) => Ordering::Less,
        (Value::Text(_), Value::Int(_)) => Ordering::Greater,
        (Value::Null, Value::Null) => Ordering::Equal,
        (Value::Null, _) => Ordering::Less,
        (_, Value::Null) => Ordering::Greater,
    }
}

/// 合并一个单元格的多个来源观测值。
///
/// `NULL` 视为该来源没有提供信息（`N`）；候选值按 `(Int 升序, Text 字典序)` 排序，
/// 结果与来源顺序无关。候选状态为 `T`/`B` 时进入结论；否则为未定。
#[must_use]
pub fn merge_cell(values: &[Value], strategy: MergeStrategy) -> CellMerge {
    let mut distinct: Vec<Value> = Vec::new();
    for value in values {
        if !value.is_null() && !distinct.contains(value) {
            distinct.push(value.clone());
        }
    }
    distinct.sort_by(value_order);

    let mut candidates = Vec::with_capacity(distinct.len());
    for candidate in &distinct {
        let claims: Vec<B4> = values
            .iter()
            .map(|observed| {
                if observed.is_null() {
                    B4::N
                } else if observed == candidate {
                    B4::T
                } else {
                    B4::F
                }
            })
            .collect();
        candidates.push(Candidate {
            value: candidate.clone(),
            state: merge_claims(&claims, strategy),
        });
    }

    let has_both = candidates.iter().any(|c| c.state == B4::B);
    let mut kept: Vec<Value> = candidates
        .iter()
        .filter(|c| c.state == B4::T || c.state == B4::B)
        .map(|c| c.value.clone())
        .collect();
    let decision = if kept.len() == 1 && !has_both {
        MergeDecision::Agreed(kept.remove(0))
    } else if !kept.is_empty() || has_both {
        let mut conflict = kept;
        for candidate in &candidates {
            if candidate.state == B4::B && !conflict.contains(&candidate.value) {
                conflict.push(candidate.value.clone());
            }
        }
        conflict.sort_by(value_order);
        MergeDecision::Conflicted(conflict)
    } else {
        MergeDecision::Undetermined
    };

    CellMerge {
        decision,
        candidates,
    }
}

/// 合并后的逐类计数。
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct MergeCounts {
    /// 一致确定（`Agreed`）的格数。
    pub agreed: usize,
    /// 冲突（`Conflicted`）的格数。
    pub conflicted: usize,
    /// 未定（`Undetermined`）的格数。
    pub undetermined: usize,
}

/// 多源合并报告。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MergeReport {
    /// 合并后的表：冲突/未定格写 `NULL`，可直接送 [`crate::evaluate`] / [`crate::gate()`]。
    pub table: Table,
    /// 逐格合并结果，按 `[行][列]` 存放。
    pub cells: Vec<Vec<CellMerge>>,
    /// 逐类计数。
    pub counts: MergeCounts,
}

impl MergeReport {
    /// 取某格的合并结果；越界返回 `None`。
    #[must_use]
    pub fn cell(&self, row: usize, col: usize) -> Option<&CellMerge> {
        self.cells.get(row)?.get(col)
    }
}

/// 多源合并的结构化错误。
#[derive(Debug, thiserror::Error)]
pub enum MergeError {
    /// 没有来源。
    #[error("多源合并至少需要一个来源")]
    NoSources,
    /// 列结构不一致。
    #[error("来源 {source_index} 的第 {column} 列与基准不一致：期望 {expected}，实际 {actual}")]
    SchemaMismatch {
        /// 来源下标。
        source_index: usize,
        /// 列下标。
        column: usize,
        /// 基准列描述。
        expected: String,
        /// 当前来源列描述。
        actual: String,
    },
    /// 行数不一致。
    #[error("来源 {source_index} 行数不一致：期望 {expected}，实际 {actual}")]
    RowCountMismatch {
        /// 来源下标。
        source_index: usize,
        /// 基准行数。
        expected: usize,
        /// 当前来源行数。
        actual: usize,
    },
    /// 某行宽度与列数不符（直接构造 `Table` 时可能出现）。
    #[error("来源 {source_index} 第 {row} 行列数不符：期望 {expected}，实际 {actual}")]
    RowWidthMismatch {
        /// 来源下标。
        source_index: usize,
        /// 行下标。
        row: usize,
        /// 期望列数。
        expected: usize,
        /// 实际列数。
        actual: usize,
    },
    /// 合并后的表构造失败（源表本身带非法类型时）。
    #[error(transparent)]
    Table(#[from] TableError),
}

fn describe_column(column: &Column) -> String {
    format!("{}:{:?}", column.name, column.ty)
}

/// 合并多张同构表（按行下标对齐）。
///
/// 所有来源必须列名/列类型一致且行数一致；逐格调用 [`merge_cell`]。合并后的表
/// 只保留 `Agreed` 的值，`Conflicted`/`Undetermined` 一律写 `Value::Null`，并在
/// [`MergeReport::cells`] 中保留四值证据。
pub fn merge_tables(sources: &[Table], strategy: MergeStrategy) -> Result<MergeReport, MergeError> {
    let Some(first) = sources.first() else {
        return Err(MergeError::NoSources);
    };
    for (source_idx, source) in sources.iter().enumerate().skip(1) {
        if source.columns.len() != first.columns.len() {
            return Err(MergeError::SchemaMismatch {
                source_index: source_idx,
                column: first.columns.len(),
                expected: format!("{} 列", first.columns.len()),
                actual: format!("{} 列", source.columns.len()),
            });
        }
        for (column_idx, (expected, actual)) in
            first.columns.iter().zip(&source.columns).enumerate()
        {
            if expected != actual {
                return Err(MergeError::SchemaMismatch {
                    source_index: source_idx,
                    column: column_idx,
                    expected: describe_column(expected),
                    actual: describe_column(actual),
                });
            }
        }
        if source.rows.len() != first.rows.len() {
            return Err(MergeError::RowCountMismatch {
                source_index: source_idx,
                expected: first.rows.len(),
                actual: source.rows.len(),
            });
        }
    }
    for (source_idx, source) in sources.iter().enumerate() {
        for (row_idx, row) in source.rows.iter().enumerate() {
            if row.len() != first.columns.len() {
                return Err(MergeError::RowWidthMismatch {
                    source_index: source_idx,
                    row: row_idx,
                    expected: first.columns.len(),
                    actual: row.len(),
                });
            }
        }
    }

    let mut table = Table::new(first.columns.clone());
    let mut cells = Vec::with_capacity(first.rows.len());
    let mut counts = MergeCounts::default();
    for row in 0..first.rows.len() {
        let mut merged_row = Vec::with_capacity(first.columns.len());
        let mut row_cells = Vec::with_capacity(first.columns.len());
        for col in 0..first.columns.len() {
            let observations: Vec<Value> = sources
                .iter()
                .map(|source| source.rows[row][col].clone())
                .collect();
            let cell = merge_cell(&observations, strategy);
            match &cell.decision {
                MergeDecision::Agreed(value) => {
                    counts.agreed += 1;
                    merged_row.push(value.clone());
                }
                MergeDecision::Conflicted(_) => {
                    counts.conflicted += 1;
                    merged_row.push(Value::Null);
                }
                MergeDecision::Undetermined => {
                    counts.undetermined += 1;
                    merged_row.push(Value::Null);
                }
            }
            row_cells.push(cell);
        }
        table.push_row(merged_row)?;
        cells.push(row_cells);
    }
    Ok(MergeReport {
        table,
        cells,
        counts,
    })
}
