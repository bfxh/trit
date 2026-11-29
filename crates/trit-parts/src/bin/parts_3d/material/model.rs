//! 手工材质模型的加载与评分：文件由 `material-fit --out` 写成 `mu` / `sd` / `w` 行。

use std::path::Path;

use super::super::features::LOOK_FEATURES;

/// 模型最多 4 类；每行最多「截距 + 22 个特征权重」。
const MAX_CLASSES: usize = 4;
const MAX_ROW: usize = LOOK_FEATURES.len() + 1;

/// 材质模型：`w[k][0]` 是截距，其后是 `LOOK_FEATURES.len()` 个特征权重。
pub(crate) struct MaterialModel {
    mu: Vec<f32>,
    sd: Vec<f32>,
    w: Vec<Vec<f32>>,
}

pub(crate) fn load_material_model(path: &Path) -> Result<MaterialModel, String> {
    let txt = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut mu = Vec::new();
    let mut sd = Vec::new();
    let mut w: Vec<Vec<f32>> = Vec::new();
    for line in txt.lines() {
        let p: Vec<&str> = line.split_whitespace().collect();
        match p.first().copied() {
            Some("mu") if p.len() >= 3 => mu.push(p[2].parse().unwrap_or(0.0)),
            Some("sd") if p.len() >= 3 => sd.push(p[2].parse().unwrap_or(1.0)),
            Some("w") if p.len() >= 4 => {
                let (k, j, v): (usize, usize, f32) = (
                    p[1].parse().unwrap_or(0),
                    p[2].parse().unwrap_or(0),
                    p[3].parse().unwrap_or(0.0),
                );
                if k >= MAX_CLASSES {
                    return Err(format!("模型 w 的 k={k} 越界（上限 {MAX_CLASSES}）"));
                }
                if j >= MAX_ROW {
                    return Err(format!("模型 w[{k}] 的 j={j} 越界（上限 {MAX_ROW}）"));
                }
                while w.len() <= k {
                    w.push(Vec::new());
                }
                if w[k].len() <= j {
                    w[k].resize(j + 1, 0.0);
                }
                w[k][j] = v;
            }
            _ => {}
        }
    }
    if mu.is_empty() || w.is_empty() {
        return Err("模型文件不完整（缺 mu 或 w）".into());
    }
    let dim = LOOK_FEATURES.len();
    if mu.len() != dim {
        return Err(format!("模型 mu 维度 {}，期望 {dim}", mu.len()));
    }
    if sd.len() != dim {
        return Err(format!("模型 sd 维度 {}，期望 {dim}", sd.len()));
    }
    for (k, wk) in w.iter().enumerate() {
        if wk.len() < dim + 1 {
            return Err(format!(
                "模型 w[{k}] 维度 {}，期望至少 {}",
                wk.len(),
                dim + 1
            ));
        }
    }
    Ok(MaterialModel { mu, sd, w })
}

impl MaterialModel {
    pub(crate) fn scores(&self, x: &[f32]) -> Vec<f32> {
        self.w
            .iter()
            .map(|wk| {
                let mut s = wk.first().copied().unwrap_or(0.0);
                for (j, v) in x.iter().enumerate() {
                    let mu = self.mu.get(j).copied().unwrap_or(0.0);
                    let sd = self.sd.get(j).copied().unwrap_or(1.0);
                    let z = (v - mu) / sd.max(1e-6);
                    s += wk.get(j + 1).copied().unwrap_or(0.0) * z;
                }
                s
            })
            .collect()
    }
}

#[cfg(test)]
#[path = "model_tests.rs"]
mod tests;
