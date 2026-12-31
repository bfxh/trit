//! rollout 训练损失辅助函数（拆分子模块）。

pub(crate) fn cos_loss_grad(a: &[f32], b: &[f32]) -> (f32, Vec<f32>) {
    let dot: f32 = a.iter().zip(b).map(|(&x, &y)| x * y).sum();
    let na: f32 = a.iter().map(|x| x * x).sum::<f32>().sqrt() + 1e-8;
    let nb: f32 = b.iter().map(|x| x * x).sum::<f32>().sqrt() + 1e-8;
    let cos = dot / (na * nb);
    let grad = a
        .iter()
        .zip(b)
        .map(|(&x, &y)| cos * x / (na * na) - y / (na * nb))
        .collect();
    (cos, grad)
}

pub(crate) fn to_f32(v: &[f64]) -> Vec<f32> {
    v.iter().map(|&x| x as f32).collect()
}
