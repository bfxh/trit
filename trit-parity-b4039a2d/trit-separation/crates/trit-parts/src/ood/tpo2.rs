//! TPO2 闸门模型加载：先对账 hidden 与逐行列数，再分配。

use std::path::Path;

use super::{MlpBank, NIN2};

/// 隐层宽度上限，保证 `NIN2 * hidden` 与评分循环的分配可控。
const MAX_HIDDEN: usize = 256;

pub(super) fn load(path: &Path) -> Result<MlpBank, String> {
    let s = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut it = s.lines();
    if it.next() != Some("TPO2") {
        return Err("不是 TPO2".into());
    }
    let head = it.next().ok_or("缺头")?;
    let v: Vec<&str> = head.split_whitespace().collect();
    let hidden: usize = v.first().and_then(|x| x.parse().ok()).ok_or("缺 hidden")?;
    let b2: f32 = v.get(1).and_then(|x| x.parse().ok()).ok_or("缺 b2")?;
    if hidden == 0 || hidden > MAX_HIDDEN || NIN2.checked_mul(hidden).is_none() {
        return Err(format!("hidden {hidden} 超出上限 {MAX_HIDDEN}"));
    }
    if v.get(2).is_some_and(|n| n.parse::<usize>() != Ok(NIN2)) {
        return Err(format!("输入维度不是 {NIN2}"));
    }
    let mut m = MlpBank::new(hidden);
    m.b2 = b2;
    for i in 0..NIN2 {
        let l = it.next().ok_or("行数不足（标准化）")?;
        let p = row(l, "标准化")?;
        if p.len() < 2 {
            return Err("标准化行列数不足".into());
        }
        m.mu[i] = p[0];
        m.sd[i] = p[1];
    }
    for j in 0..hidden {
        let l = it.next().ok_or("行数不足（隐层）")?;
        let p = row(l, "隐层")?;
        if p.len() < 2 {
            return Err("隐层行列数不足".into());
        }
        m.w2[j] = p[0];
        m.b1[j] = p[1];
    }
    for j in 0..NIN2 {
        let l = it.next().ok_or("行数不足（w1）")?;
        let p = row(l, "w1")?;
        if p.len() < hidden {
            return Err("w1 行列数不足".into());
        }
        for (k, v) in p.iter().enumerate().take(hidden) {
            m.w1[j * hidden + k] = *v;
        }
    }
    Ok(m)
}

fn row(line: &str, what: &str) -> Result<Vec<f32>, String> {
    line.split_whitespace()
        .map(|x| {
            x.parse::<f32>()
                .map_err(|_| format!("{what} 行含非数字 {x:?}"))
        })
        .collect()
}
