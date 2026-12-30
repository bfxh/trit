//! OCC1 文本模型的反序列化：先校验维度，再分配。

use super::Mlp;

/// 单个权重矩阵的上限：1 Mi 个 f32（4 MiB）；`nin×nhid` 超过即拒绝。
const MAX_W1: usize = 1 << 20;

fn dims(nin: usize, nhid: usize) -> Result<usize, String> {
    crate::hidden::check(nhid)?;
    if nin == 0 {
        return Err("输入维度 nin 不能为 0".into());
    }
    let n1 = nin
        .checked_mul(nhid)
        .ok_or_else(|| format!("权重矩阵 {nin}×{nhid} 溢出"))?;
    if n1 > MAX_W1 {
        return Err(format!("权重矩阵 {nin}×{nhid} = {n1} 超过上限 {MAX_W1}"));
    }
    Ok(n1)
}

pub(super) fn load(path: &std::path::Path) -> Result<Mlp, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut lines = text.lines();
    let head = lines.next().ok_or("模型文件为空")?;
    let mut it = head.split_whitespace();
    if it.next() != Some("OCC1") {
        return Err("不是 OCC1 模型".into());
    }
    let nin: usize = it
        .next()
        .ok_or("缺 nin")?
        .parse()
        .map_err(|_| "nin 解析失败")?;
    let nhid: usize = it
        .next()
        .ok_or("缺 nhid")?
        .parse()
        .map_err(|_| "nhid 解析失败")?;
    let n1 = dims(nin, nhid)?;
    let mut take = |n: usize, what: &str| -> Result<Vec<f32>, String> {
        let line = lines.next().ok_or(format!("缺 {what}"))?;
        let v: Vec<f32> = line
            .split_whitespace()
            .map(|x| {
                x.parse::<f32>()
                    .map_err(|_| format!("{what} 含非法数字: {x}"))
            })
            .collect::<Result<_, _>>()?;
        if v.len() != n {
            return Err(format!("{what} 长度 {} != {n}", v.len()));
        }
        Ok(v)
    };
    let w1 = take(n1, "w1")?;
    let b1 = take(nhid, "b1")?;
    let w2 = take(nhid, "w2")?;
    let b2: f32 = lines
        .next()
        .ok_or("缺 b2")?
        .trim()
        .parse()
        .map_err(|_| "b2 解析失败")?;
    Ok(Mlp {
        nin,
        nhid,
        w1,
        b1,
        w2,
        b2,
    })
}
