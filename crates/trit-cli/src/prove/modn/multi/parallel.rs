//! 每个模数的展开彼此独立，各开一个线程跑；结果按模数顺序回填，语义与串行一致。

use anyhow::{Result, anyhow};

use super::super::{ModJudged, ModVerdict, judge};

/// 并行判完所有模数，再按顺序扫一遍：`Err` 与「第一个不成立」都取最小索引的那个，这样错误
/// 文案与结论不会随线程完成顺序漂移。`max_terms` 给 `None` 是不设项数上限——复核走这条。
pub(in crate::prove) fn judge_all(
    left: &str,
    right: &str,
    moduli: &[u64],
    max_terms: Option<usize>,
) -> Result<(Vec<ModJudged>, Option<u64>)> {
    let judged = std::thread::scope(|scope| {
        let handles: Vec<_> = moduli
            .iter()
            .map(|&modulus| scope.spawn(move || judge(left, right, modulus, max_terms)))
            .collect();
        handles
            .into_iter()
            .map(|handle| {
                handle
                    .join()
                    .unwrap_or_else(|_| Err(anyhow!("判定线程 panic")))
            })
            .collect::<Vec<_>>()
    });
    let mut proven = Vec::new();
    for (&modulus, judged) in moduli.iter().zip(judged) {
        let judged = judged?;
        if !matches!(&judged.verdict, ModVerdict::Proven) {
            return Ok((proven, Some(modulus)));
        }
        proven.push(judged);
    }
    Ok((proven, None))
}
