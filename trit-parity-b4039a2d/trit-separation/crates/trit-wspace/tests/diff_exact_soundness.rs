//! `diff_exact` 的**充分方向**：只要它返回 `Ok`，施加后必须逐字段等于目标。
//!
//! 这条性质是 `diff_exact` 的全部价值所在——"拒绝"只是保守，说"可达"却到不了就是错。
//! 用确定性 LCG 造同形状的随机网（trits / 三值 bias / scale / `bias_f32` 含 `±0.0`），
//! 只检查 `Ok` 的那些对：`apply` 之后 trits、bias、scale 位模式、`bias_f32` 位模式、
//! `resid` 必须与目标全同。历史上 `#1411` 修的就是这一类反例（`SetBias` 清空幅度）。

use trit_wspace::{Layer, Net, Patch, Trit};

/// 可复现的 64 位 LCG；只用来造样本，不追求统计性质。
struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> u32 {
        self.0 = self
            .0
            .wrapping_mul(6_364_136_223_846_793_005)
            .wrapping_add(1_442_695_040_888_963_407);
        (self.0 >> 33) as u32
    }

    fn below(&mut self, n: usize) -> usize {
        (self.next() as usize) % n
    }

    fn pick<T: Copy>(&mut self, xs: &[T]) -> T {
        xs[self.below(xs.len())]
    }
}

const TRITS: [i8; 3] = [-1, 0, 1];
const SCALES: [f32; 4] = [0.5, 1.0, 2.0, f32::MIN_POSITIVE];
const MAGS: [f32; 5] = [0.0, -0.0, 1.5, -1.5, 3.0];

fn layer(rng: &mut Lcg, rows: usize, cols: usize) -> Layer {
    let trits: Vec<i8> = (0..rows * cols).map(|_| rng.pick(&TRITS)).collect();
    let bias: Vec<i8> = (0..rows).map(|_| rng.pick(&TRITS)).collect();
    let scales: Vec<f32> = (0..rows).map(|_| rng.pick(&SCALES)).collect();
    let layer = Layer::with_scales(rows, cols, &trits, &bias, scales).expect("shape");
    if rng.below(2) == 0 {
        layer
    } else {
        let mags: Vec<f32> = (0..rows).map(|_| rng.pick(&MAGS)).collect();
        layer.with_bias_f32(mags).expect("finite")
    }
}

fn net(rng: &mut Lcg, depth: usize, first: (usize, usize)) -> Net {
    let mut layers = Vec::with_capacity(depth);
    let (rows, cols) = first;
    layers.push(layer(rng, rows, cols));
    let mut prev = rows;
    for _ in 1..depth {
        let (r, c) = (1 + rng.below(3), prev);
        layers.push(layer(rng, r, c));
        prev = r;
    }
    Net::new(layers).expect("chain")
}

fn assert_same_bits(actual: &Net, expected: &Net, round: usize) {
    assert_eq!(actual.arch(), expected.arch(), "第 {round} 轮：形状不同");
    for (index, (a, b)) in actual.layers().iter().zip(expected.layers()).enumerate() {
        assert_eq!(
            a.trits(),
            b.trits(),
            "第 {round} 轮第 {index} 层：trits 不同"
        );
        assert_eq!(a.bias(), b.bias(), "第 {round} 轮第 {index} 层：bias 不同");
        assert_eq!(
            a.is_residual(),
            b.is_residual(),
            "第 {round} 轮第 {index} 层：resid 不同"
        );
        let scale_bits: Vec<u32> = a.scales().iter().map(|v| v.to_bits()).collect();
        let want: Vec<u32> = b.scales().iter().map(|v| v.to_bits()).collect();
        assert_eq!(
            scale_bits, want,
            "第 {round} 轮第 {index} 层：scale 位模式不同"
        );
        let mag_bits: Vec<u32> = a.bias_f32().iter().map(|v| v.to_bits()).collect();
        let want: Vec<u32> = b.bias_f32().iter().map(|v| v.to_bits()).collect();
        assert_eq!(
            mag_bits, want,
            "第 {round} 轮第 {index} 层：bias_f32 位模式不同"
        );
    }
}

#[test]
fn ok_patch_always_lands_on_target() {
    let mut rng = Lcg(0x5EED_1411);
    let mut ok = 0;
    for round in 0..800 {
        let depth = 1 + rng.below(2);
        let shape = (1 + rng.below(3), 1 + rng.below(3));
        let from = net(&mut rng, depth, shape);
        let to = net(&mut rng, depth, shape);
        let Ok(patch) = Patch::diff_exact(&from, &to) else {
            continue;
        };
        let mut applied = from.clone();
        patch.apply(&mut applied).expect("apply");
        assert_same_bits(&applied, &to, round);
        ok += 1;
    }
    assert!(ok >= 150, "`Ok` 样本太少（{ok}），这条性质没被真正压到");
}

/// 只改 trits、幅度位模式相同：必须给出 `Ok`，且幅度一位不动。
#[test]
fn trit_only_edit_keeps_magnitudes() {
    let mut rng = Lcg(0x1411_5EED);
    let mut ok = 0;
    for round in 0..200 {
        let rows = 1 + rng.below(3);
        let cols = 1 + rng.below(3);
        let from = layer(&mut rng, rows, cols);
        if from.bias_f32().is_empty() {
            continue;
        }
        let trits: Vec<i8> = from.trits().iter().map(|t| *t as i8).collect();
        let bias: Vec<i8> = from.bias().iter().map(|t| *t as i8).collect();
        let scales: Vec<f32> = from.scales().to_vec();
        let mut want = Layer::with_scales(rows, cols, &trits, &bias, scales).expect("shape");
        want = want
            .with_bias_f32(from.bias_f32().to_vec())
            .expect("finite");
        let to = Net::new(vec![want.clone()]).expect("single layer");
        let source = Net::new(vec![from]).expect("single layer");
        let patch = Patch::diff_exact(&source, &to).expect("只改 trits 应当可达");
        let mut applied = source.clone();
        patch.apply(&mut applied).expect("apply");
        assert_same_bits(&applied, &to, round);
        ok += 1;
        if ok >= 30 {
            break;
        }
    }
    assert!(ok >= 10, "样本太少（{ok}）");
}

#[test]
fn trit_edit_keeps_positive_and_negative_zero() {
    for mag in [0.0f32, -0.0] {
        let from = Layer::new(1, 2, &[1, 0], &[0]).expect("1x2");
        let from = from.with_bias_f32(vec![mag]).expect("finite");
        let to = Layer::new(1, 2, &[-1, 0], &[0]).expect("1x2");
        let to = to.with_bias_f32(vec![mag]).expect("finite");
        let (src, dst) = (
            Net::new(vec![from]).expect("single"),
            Net::new(vec![to]).expect("single"),
        );
        let patch = Patch::diff_exact(&src, &dst).expect("同层位模式一致，应当可达");
        let mut applied = src.clone();
        patch.apply(&mut applied).expect("apply");
        assert_same_bits(&applied, &dst, 0);
        let layer = applied.layer(0).expect("layer");
        assert_eq!(layer.trit(0, 0), Some(Trit::Neg));
        assert_eq!(layer.bias_trit(0), Some(Trit::Zero));
    }
}
