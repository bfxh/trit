use super::*;

#[test]
fn l2_norm_backward_matches_finite_difference() {
    let x = [0.3f32, -0.7, 0.2];
    let (y, n) = l2_normalize(&x);
    let g = [0.5f32, -0.2, 0.8];
    let dx = l2_norm_backward(&g, n, &y);
    let h = 1e-4;
    for i in 0..3 {
        let mut xp = x;
        let mut xm = x;
        xp[i] += h;
        xm[i] -= h;
        let (yp, _) = l2_normalize(&xp);
        let (ym, _) = l2_normalize(&xm);
        let lp: f32 = g.iter().zip(&yp).map(|(&g, &v)| g * v).sum();
        let lm: f32 = g.iter().zip(&ym).map(|(&g, &v)| g * v).sum();
        let numeric = (lp - lm) / (2.0 * h);
        assert!(
            (dx[i] - numeric).abs() < 1e-3,
            "i={i} dx={} num={numeric}",
            dx[i]
        );
    }
}

#[test]
fn ternary_linear_matches_manual_quantized_forward() {
    let mut rng = SplitMix::new(7);
    let mut next = || rng.unit_f32();
    let mut layer = TernaryLinear::new(2, 3, &mut next);
    layer.scale = vec![1.0, 1.0];
    layer.weight = vec![2.0, -0.2, 0.1, -1.1, 0.9, 0.49];
    layer.refresh_quantized();
    let x = [1.0, 2.0, -1.0];
    let y = layer.forward(&x);
    // row0 q=[-1?] depends on rounding: 2.0->1, -0.2->0, 0.1->0 => dot=1
    assert!((y[0] - 1.0).abs() < 1e-6, "y0={}", y[0]);
    // row1: -1.1->-1, 0.9->1, 0.49->0 => -1+2=1
    assert!((y[1] - 1.0).abs() < 1e-6, "y1={}", y[1]);
}

#[test]
fn ema_moves_target_toward_online() {
    let cfg = TrainConfig::default_for(3);
    let model = Jepa::new(3, &cfg);
    let mut target = model.encoder.clone();
    let mut online = model.encoder.clone();
    online.layers[0].weight[0] += 1.0;
    let before = target.layers[0].weight[0];
    target.ema_from(&online, 0.5);
    let after = target.layers[0].weight[0];
    assert!(after > before && after < online.layers[0].weight[0]);
}

#[test]
fn mlp_backward_shapes_match() {
    let mut rng = SplitMix::new(9);
    let mut next = || rng.unit_f32();
    let mut mlp = Mlp::new(&[3, 5, 2], &mut next);
    let out = mlp.forward(&[0.1, -0.2, 0.3]);
    assert_eq!(out.len(), 2);
    let grad_in = mlp.backward(&[1.0, -1.0]);
    assert_eq!(grad_in.len(), 3);
}
