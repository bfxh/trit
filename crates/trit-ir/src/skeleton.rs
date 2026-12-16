//! 证书节点表的规范化视图，供跨实现比对用（`scripts/ir_align.py` 逐字比对两侧）。

/// 把节点表压成一行：`var:a;const:2;and:0,1`；读不出来返回 `None`。
pub fn skeleton(text: &str) -> Option<String> {
    let lines: Vec<&str> = text
        .lines()
        .map(str::trim)
        .filter(|l| !l.is_empty())
        .collect();
    let head = lines.iter().position(|l| l.starts_with("nodes "))?;
    let count: usize = lines[head].strip_prefix("nodes ")?.trim().parse().ok()?;
    let rows = lines.get(head + 1..head + 1 + count)?;
    rows.iter()
        .map(|row| {
            let t: Vec<&str> = row.split_whitespace().collect();
            Some(match *t.get(1)? {
                "var" => format!("var:{}", t.get(2)?),
                "const" => format!("const:{}", t.get(2)?),
                "not" => format!("not:{}", t.get(2)?),
                op => format!("{op}:{},{}", t.get(2)?, t.get(3)?),
            })
        })
        .collect::<Option<Vec<_>>>()
        .map(|rows| rows.join(";"))
}
