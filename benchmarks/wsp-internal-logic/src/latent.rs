//! 隐空间四个最小实验（E1–E4）的复算入口：`--latent`。
//!
//! 对应 `docs/research/WSP-LATENT-SPACE.md` 的 E1–E4：
//! - E1：训练潜变量、boundary margin、翻转敏感度、残差低秩侧车；
//! - E2：激活隐空间 census（隐藏类、预激活参与率、状态确定性、最小坐标子集）；
//! - E3：任务向量支集/重叠/冲突/余弦与合并后目标满足率；
//! - E4：离散码本条件生成 toy 的 `I(Z;Y|C)` 与交换影响，含 `z` 死掉的对照。
//!
//! 这是有界实验读数，不把 E1 的小层、E3 的合成编辑或 E4 的 toy 外推到 f32 大模型。

use std::collections::{BTreeMap, HashMap, HashSet};

use trit_train::layer::TernaryLinear;
use trit_train::quant::{Ste, quantize_with_scale};
use trit_wspace::edit::{Edit, Patch};
use trit_wspace::net::{Layer, Net};
use trit_wspace::residual::LowRankResidual;
use trit_wspace::task::TaskVector;
use trit_wspace::task_merge::merge_tasks;
use trit_wspace::trit::Trit;

use crate::{addition, cases, word};

fn next_unit(seed: &mut u64) -> f64 {
    *seed = seed
        .wrapping_mul(6364136223846793005)
        .wrapping_add(1442695040888963407);
    ((*seed >> 11) as f64) / ((1u64 << 53) as f64)
}

fn uniform(seed: &mut u64) -> f64 {
    next_unit(seed) * 2.0 - 1.0
}

fn dot_f64(a: &[f64], b: &[f64]) -> f64 {
    a.iter().zip(b).map(|(x, y)| x * y).sum()
}

fn dot_f32(a: &[f32], b: &[f32]) -> f64 {
    a.iter()
        .zip(b)
        .map(|(x, y)| f64::from(*x) * f64::from(*y))
        .sum()
}

fn mse(pred: &[f64], target: &[f64]) -> f64 {
    pred.iter()
        .zip(target)
        .map(|(p, t)| (p - t).powi(2))
        .sum::<f64>()
        / pred.len().max(1) as f64
}

fn quantile(sorted: &[f64], p: f64) -> f64 {
    if sorted.is_empty() {
        return 0.0;
    }
    let idx = ((sorted.len() - 1) as f64 * p).round() as usize;
    sorted[idx.min(sorted.len() - 1)]
}

fn pearson(xs: &[f64], ys: &[f64]) -> f64 {
    let n = xs.len() as f64;
    let mx = xs.iter().sum::<f64>() / n;
    let my = ys.iter().sum::<f64>() / n;
    let mut cov = 0.0;
    let mut vx = 0.0;
    let mut vy = 0.0;
    for (x, y) in xs.iter().zip(ys) {
        cov += (x - mx) * (y - my);
        vx += (x - mx).powi(2);
        vy += (y - my).powi(2);
    }
    if vx == 0.0 || vy == 0.0 {
        0.0
    } else {
        cov / (vx * vy).sqrt()
    }
}

/// E1：参数潜空间。训练一个 4×16 QAT 线性层，读 boundary margin、
/// 相邻 trit 翻转的 MSE 变化、残差能量与低秩残差侧车。
fn e1_parameter_latent() {
    const ROWS: usize = 4;
    const COLS: usize = 16;
    const TRAIN: usize = 96;
    const TEST: usize = 96;

    let mut data_seed = 0x51A7_u64;
    let mut x_train = Vec::with_capacity(TRAIN);
    for _ in 0..TRAIN {
        x_train.push(
            (0..COLS)
                .map(|_| uniform(&mut data_seed) as f32)
                .collect::<Vec<_>>(),
        );
    }
    let true_w: Vec<Vec<f64>> = (0..ROWS)
        .map(|r| {
            (0..COLS)
                .map(|c| {
                    ((r as f64 + 1.0) * (c as f64 + 1.0) * 0.37).sin() + 0.25 * ((r + c) % 3) as f64
                        - 0.25
                })
                .collect()
        })
        .collect();
    let target_of = |x: &[f32], noise: f64| -> Vec<f64> {
        let xf: Vec<f64> = x.iter().map(|v| f64::from(*v)).collect();
        (0..ROWS)
            .map(|r| dot_f64(&true_w[r], &xf) + noise)
            .collect()
    };
    let y_train: Vec<Vec<f64>> = x_train
        .iter()
        .map(|x| target_of(x, 0.03 * uniform(&mut data_seed)))
        .collect();

    let mut init_seed = 0xE1EE_u64;
    let mut layer = TernaryLinear::new(
        ROWS,
        COLS,
        |r, c| (0.9 * true_w[r][c] + 0.01 * uniform(&mut init_seed)) as f32,
        Ste::Identity,
        0.0005,
        0.06,
    );
    for _ in 0..25 {
        for (x, y) in x_train.iter().zip(&y_train) {
            let target: Vec<f32> = y.iter().map(|v| *v as f32).collect();
            layer.train_step(x, &target);
        }
    }

    let latent = layer.latent().to_vec();
    let scales = layer.scales().to_vec();
    let mut q_flat = Vec::with_capacity(ROWS * COLS);
    let mut qtrit: Vec<Vec<i8>> = Vec::with_capacity(ROWS);
    for r in 0..ROWS {
        let q = quantize_with_scale(&latent[r * COLS..(r + 1) * COLS], scales[r]);
        q_flat.extend_from_slice(&q);
        qtrit.push(q);
    }

    let mut x_test = Vec::with_capacity(TEST);
    for _ in 0..TEST {
        x_test.push(
            (0..COLS)
                .map(|_| uniform(&mut data_seed) as f32)
                .collect::<Vec<_>>(),
        );
    }
    let y_test: Vec<Vec<f64>> = x_test.iter().map(|x| target_of(x, 0.0)).collect();

    // f32 latent 前向、三值前向、残差能量。
    let mut f32_preds = Vec::with_capacity(TEST);
    let mut tri_preds = Vec::with_capacity(TEST);
    for x in &x_test {
        let mut p32 = Vec::with_capacity(ROWS);
        let mut ptr = Vec::with_capacity(ROWS);
        for r in 0..ROWS {
            let row = &latent[r * COLS..(r + 1) * COLS];
            p32.push(dot_f32(row, x));
            let qrow: Vec<f32> = qtrit[r].iter().map(|v| f32::from(*v)).collect();
            ptr.push(f64::from(scales[r]) * dot_f32(&qrow, x));
        }
        f32_preds.push(p32);
        tri_preds.push(ptr);
    }
    let loss_f32 = mse(
        &f32_preds.iter().flatten().copied().collect::<Vec<_>>(),
        &y_test.iter().flatten().copied().collect::<Vec<_>>(),
    );
    let loss_tri = mse(
        &tri_preds.iter().flatten().copied().collect::<Vec<_>>(),
        &y_test.iter().flatten().copied().collect::<Vec<_>>(),
    );
    let (mut res_sq, mut w_sq) = (0.0f64, 0.0f64);
    for r in 0..ROWS {
        for c in 0..COLS {
            let w = f64::from(latent[r * COLS + c]);
            let approx = f64::from(scales[r]) * f64::from(qtrit[r][c]);
            res_sq += (w - approx).powi(2);
            w_sq += w * w;
        }
    }
    let rho = if w_sq > 0.0 {
        (res_sq / w_sq).sqrt()
    } else {
        0.0
    };

    // Boundary margin 与相邻 trit 翻转的 MSE 变化。
    let mut margins = Vec::with_capacity(ROWS * COLS);
    let mut flip_loss_delta = Vec::with_capacity(ROWS * COLS);
    for r in 0..ROWS {
        for c in 0..COLS {
            let w = f64::from(latent[r * COLS + c]);
            let s = f64::from(scales[r]).max(f64::MIN_POSITIVE);
            let q = i32::from(qtrit[r][c]);
            let z = w / s;
            let margin = 0.5 - (z - f64::from(q)).abs();
            margins.push(margin);
            let flipped = match q {
                1 => 0,
                -1 => 0,
                _ => {
                    if w >= 0.0 {
                        1
                    } else {
                        -1
                    }
                }
            };
            let mut preds = Vec::with_capacity(TEST);
            for x in &x_test {
                let mut p = Vec::with_capacity(ROWS);
                for rr in 0..ROWS {
                    let mut acc = 0.0f64;
                    for cc in 0..COLS {
                        let qi = if rr == r && cc == c {
                            f64::from(flipped)
                        } else {
                            f64::from(qtrit[rr][cc])
                        };
                        acc += qi * f64::from(x[cc]);
                    }
                    p.push(f64::from(scales[rr]) * acc);
                }
                preds.extend(p);
            }
            let flat_y: Vec<f64> = y_test.iter().flatten().copied().collect();
            let loss_flip = mse(&preds, &flat_y);
            flip_loss_delta.push((loss_flip - loss_tri).abs());
        }
    }
    let mut sorted_m = margins.clone();
    sorted_m.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let corr = pearson(&margins, &flip_loss_delta);

    // 低秩残差侧车：rank 扫描（0/1/2/4/8），用现有 LowRankResidual。
    let mut rank_lines = Vec::new();
    for rank in [0usize, 1, 2, 4, 8] {
        let sidecar = if rank == 0 {
            None
        } else {
            LowRankResidual::build(&latent, ROWS, COLS, &q_flat, &scales, COLS, rank)
                .expect("合法小层残差")
        };
        let mut preds = Vec::with_capacity(TEST * ROWS);
        for x in &x_test {
            for r in 0..ROWS {
                let qrow: Vec<f32> = qtrit[r].iter().map(|v| f32::from(*v)).collect();
                let mut y = f64::from(scales[r]) * dot_f32(&qrow, x);
                if let Some(s) = &sidecar {
                    y += s.correction_direct(r, x);
                }
                preds.push(y);
            }
        }
        let flat_y: Vec<f64> = y_test.iter().flatten().copied().collect();
        let loss = mse(&preds, &flat_y);
        let params = sidecar.as_ref().map_or(0, LowRankResidual::params);
        rank_lines.push(format!("rank={rank} mse={loss:.5} sidecar_params={params}"));
    }

    println!("E1 参数潜空间（4x16 QAT 线性层，seed 固定，train={TRAIN} test={TEST}）");
    println!("  f32_latent_mse={loss_f32:.5} ternary_mse={loss_tri:.5} residual_rho={rho:.4}");
    println!(
        "  margin: p10={:.4} p50={:.4} p90={:.4} | pearson(margin, |delta_mse|)={corr:.3}",
        quantile(&sorted_m, 0.10),
        quantile(&sorted_m, 0.50),
        quantile(&sorted_m, 0.90)
    );
    for line in rank_lines {
        println!("  {line}");
    }
}

/// 行矩阵的参与率 `(Σσ²)² / Σσ⁴ = trace(C)² / trace(C²)`（C=AᵀA）。
fn participation_ratio(rows: &[Vec<f64>]) -> f64 {
    if rows.is_empty() {
        return 0.0;
    }
    let w = rows[0].len();
    let mut gram = vec![vec![0.0f64; w]; w];
    for row in rows {
        for i in 0..w {
            for j in 0..w {
                gram[i][j] += row[i] * row[j];
            }
        }
    }
    let trace: f64 = (0..w).map(|i| gram[i][i]).sum();
    let trace_sq: f64 = gram.iter().flatten().map(|v| v * v).sum();
    if trace_sq == 0.0 {
        0.0
    } else {
        trace * trace / trace_sq
    }
}

fn majority_determinism(map: &HashMap<Vec<i8>, HashMap<usize, usize>>) -> (f64, usize) {
    let total: usize = map.values().map(|m| m.values().sum::<usize>()).sum();
    let agree: usize = map
        .values()
        .map(|m| m.values().copied().max().unwrap_or(0))
        .sum();
    let conflicts = map.values().filter(|m| m.len() > 1).count();
    (agree as f64 / total.max(1) as f64, conflicts)
}

/// E2：激活隐空间 census。夹具：`at_least_two_ones`、2-bit XOR、加法器 `D_carry`。
fn e2_activation_census() {
    println!("E2 激活隐空间 census");

    // 2.1 at_least_two_ones：15 串、9 个隐藏单元，状态 = min(#1, 2)。
    let case = cases::at_least_two_ones();
    let words = word::all_words(case.max_len);
    let mut hidden_classes: HashSet<Vec<i8>> = HashSet::new();
    let mut pre_rows = Vec::new();
    let mut hidden_for_word = Vec::new();
    let mut state_for_word = Vec::new();
    for w in &words {
        let input = word::encode(w, case.max_len);
        let pre = case.net.pre_activations(&input).expect("enc");
        let hidden: Vec<i8> = pre[0].iter().map(|v| Trit::sign_of(*v).to_i8()).collect();
        hidden_classes.insert(hidden.clone());
        hidden_for_word.push(hidden);
        state_for_word.push(w.iter().filter(|t| **t == Trit::Pos).count().min(2));
        pre_rows.push(pre[0].iter().map(|v| f64::from(*v)).collect::<Vec<_>>());
    }
    let width = pre_rows[0].len();
    let mut by_hidden: HashMap<Vec<i8>, HashMap<usize, usize>> = HashMap::new();
    for (h, s) in hidden_for_word.iter().zip(&state_for_word) {
        *by_hidden
            .entry(h.clone())
            .or_default()
            .entry(*s)
            .or_default() += 1;
    }
    let (det, conflicts) = majority_determinism(&by_hidden);
    let pr = participation_ratio(&pre_rows);

    // 最小隐藏坐标子集：2^width 穷举，找能唯一决定状态的最小子集。
    let mut best = width + 1;
    let mut best_count = 0usize;
    for mask in 0..(1usize << width) {
        let bits = mask.count_ones() as usize;
        if bits > best {
            continue;
        }
        let mut seen: HashMap<Vec<i8>, HashSet<usize>> = HashMap::new();
        for (h, s) in hidden_for_word.iter().zip(&state_for_word) {
            let key: Vec<i8> = (0..width)
                .filter(|i| (mask >> i) & 1 == 1)
                .map(|i| h[i])
                .collect();
            seen.entry(key).or_default().insert(*s);
        }
        if seen.values().all(|v| v.len() == 1) {
            if bits < best {
                best = bits;
                best_count = 1;
            } else if bits == best {
                best_count += 1;
            }
        }
    }
    println!(
        "  at_least_two_ones: words={} width={} hidden_classes={} state_det={det:.3} conflicts={conflicts} pre_pr={pr:.3} min_state_subset={best} subset_count={best_count}",
        words.len(),
        width,
        hidden_classes.len()
    );

    // 2.2 2-bit XOR：2 个隐藏单元、4 输入。
    let xor = Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).unwrap(),
        Layer::new(1, 2, &[-1, 1], &[-1]).unwrap(),
    ])
    .unwrap();
    let mut xor_hidden = Vec::new();
    let mut xor_state = Vec::new();
    let mut xor_pre = Vec::new();
    for bits in 0..4u8 {
        let b0 = if bits & 1 == 1 { Trit::Pos } else { Trit::Neg };
        let b1 = if bits & 2 == 2 { Trit::Pos } else { Trit::Neg };
        let out = xor.forward(&[b0, b1]).unwrap();
        let pre = xor.pre_activations(&[b0, b1]).unwrap();
        xor_hidden.push(
            pre[0]
                .iter()
                .map(|v| Trit::sign_of(*v).to_i8())
                .collect::<Vec<_>>(),
        );
        xor_state.push(usize::from(out[0] == Trit::Pos));
        xor_pre.push(pre[0].iter().map(|v| f64::from(*v)).collect::<Vec<_>>());
    }
    let mut xor_map: HashMap<Vec<i8>, HashMap<usize, usize>> = HashMap::new();
    for (h, s) in xor_hidden.iter().zip(&xor_state) {
        *xor_map.entry(h.clone()).or_default().entry(*s).or_default() += 1;
    }
    let (xdet, xconf) = majority_determinism(&xor_map);
    println!(
        "  xor2: words=4 width=2 hidden_classes={} state_det={xdet:.3} conflicts={xconf} pre_pr={:.3}",
        xor_map.len(),
        participation_ratio(&xor_pre)
    );

    // 2.3 加法器 D_carry（4096 对）：逐层隐藏类、前激活参与率、进位状态冲突。
    let add = addition::build();
    let domain = addition::carry_domain();
    let mut per_layer_pre: Vec<Vec<Vec<f64>>> = Vec::new();
    let mut per_layer_hidden: Vec<HashSet<Vec<i8>>> = Vec::new();
    let mut per_layer_carry: Vec<HashMap<Vec<i8>, HashSet<usize>>> = Vec::new();
    let widths = add.layers().iter().map(|l| l.rows()).collect::<Vec<_>>();
    for _ in 0..widths.len() {
        per_layer_pre.push(Vec::new());
        per_layer_hidden.push(HashSet::new());
        per_layer_carry.push(HashMap::new());
    }
    for &(a, b) in &domain {
        let input = addition::encode(a, b);
        let pre = add.pre_activations(&input).expect("addition pre");
        let carries = addition::read_carries(&add, &input);
        let carry_idx = carries
            .iter()
            .fold(0usize, |acc, t| (acc << 1) | usize::from(*t == Trit::Pos));
        for l in 0..widths.len() {
            let h: Vec<i8> = pre[l].iter().map(|v| Trit::sign_of(*v).to_i8()).collect();
            per_layer_hidden[l].insert(h.clone());
            per_layer_carry[l].entry(h).or_default().insert(carry_idx);
            per_layer_pre[l].push(pre[l].iter().map(|v| f64::from(*v)).collect());
        }
    }
    println!(
        "  addition D_carry: pairs={} layers={:?}",
        domain.len(),
        widths
    );
    for l in 0..widths.len() {
        let conflicts = per_layer_carry[l]
            .values()
            .filter(|set| set.len() > 1)
            .count();
        let carry_states: HashSet<usize> = per_layer_carry[l]
            .values()
            .flat_map(|s| s.iter().copied())
            .collect();
        println!(
            "    layer{l} width={} hidden_classes={} pre_pr={:.3} carry_conflicts={conflicts} carry_states={}",
            widths[l],
            per_layer_hidden[l].len(),
            participation_ratio(&per_layer_pre[l]),
            carry_states.len()
        );
    }
}

fn trit_diff_vec(base: &Net, tv: &TaskVector) -> Vec<f64> {
    let total: usize = base.layers().iter().map(|l| l.trits().len()).sum();
    let mut v = vec![0.0f64; total];
    for ((layer, row, col), to) in edit_map(tv) {
        let mut offset = 0usize;
        for l in 0..layer {
            offset += base.layers()[l].trits().len();
        }
        let idx = offset + row * base.layers()[layer].cols() + col;
        let from = base.layers()[layer].trit(row, col).unwrap().to_i8();
        v[idx] = f64::from(to - from);
    }
    v
}

fn edit_map(tv: &TaskVector) -> BTreeMap<(usize, usize, usize), i8> {
    let mut map = BTreeMap::new();
    for edit in tv.edits() {
        if let Edit::SetTrit {
            layer,
            row,
            col,
            to,
        } = edit
        {
            map.insert((*layer, *row, *col), to.to_i8());
        }
    }
    map
}

fn two_targets(base: Trit) -> (Trit, Trit) {
    match base {
        Trit::Pos => (Trit::Neg, Trit::Zero),
        Trit::Neg => (Trit::Pos, Trit::Zero),
        Trit::Zero => (Trit::Pos, Trit::Neg),
    }
}

/// E3：任务向量几何（合成编辑夹具，不是训练得到的大模型任务向量）。
fn e3_task_geometry() {
    let base = Net::random(&[4, 6, 6, 2], 0xE3E3).expect("random base");
    let make_task = |edits: &[(usize, usize, usize, usize)]| -> (TaskVector, Net) {
        let mut patch = Vec::new();
        for &(layer, row, col, which) in edits {
            let cur = base.layer(layer).unwrap().trit(row, col).unwrap();
            let (t1, t2) = two_targets(cur);
            let to = if which == 0 { t1 } else { t2 };
            patch.push(Edit::SetTrit {
                layer,
                row,
                col,
                to,
            });
        }
        let mut tuned = base.clone();
        Patch::new(patch).apply(&mut tuned).expect("valid edits");
        let tv = TaskVector::between(&base, &tuned).expect("same arch");
        (tv, tuned)
    };

    let tasks = [
        (
            "A",
            make_task(&[(0, 0, 0, 0), (0, 0, 1, 0), (0, 0, 2, 0)]).0,
        ),
        (
            "B",
            make_task(&[(0, 0, 1, 0), (0, 0, 2, 0), (0, 0, 3, 0)]).0,
        ),
        ("C", make_task(&[(0, 1, 0, 0), (0, 1, 1, 0)]).0),
        ("D", make_task(&[(0, 0, 0, 1), (0, 0, 1, 1)]).0),
        ("E", make_task(&[(1, 2, 0, 0), (1, 2, 1, 0)]).0),
    ];
    let maps: Vec<BTreeMap<(usize, usize, usize), i8>> =
        tasks.iter().map(|(_, tv)| edit_map(tv)).collect();
    let vecs: Vec<Vec<f64>> = tasks
        .iter()
        .map(|(_, tv)| trit_diff_vec(&base, tv))
        .collect();

    println!(
        "E3 任务向量几何（合成编辑夹具，base arch={:?}，5 任务）",
        base.arch()
    );
    for (i, (name, tv)) in tasks.iter().enumerate() {
        let norm = vecs[i].iter().map(|x| x * x).sum::<f64>().sqrt();
        println!(
            "  task {name}: edits={} scales={} norm={norm:.3}",
            tv.edits().len(),
            tv.scales().len()
        );
    }
    let mut pairs = Vec::new();
    for i in 0..tasks.len() {
        for j in (i + 1)..tasks.len() {
            let inter = maps[i].keys().filter(|k| maps[j].contains_key(*k)).count();
            let union = maps[i].len() + maps[j].len() - inter;
            let conflicts = maps[i]
                .iter()
                .filter(|(k, v)| maps[j].get(*k).is_some_and(|v2| v2 != *v))
                .count();
            let dot: f64 = vecs[i].iter().zip(&vecs[j]).map(|(a, b)| a * b).sum();
            let ni = vecs[i].iter().map(|x| x * x).sum::<f64>().sqrt();
            let nj = vecs[j].iter().map(|x| x * x).sum::<f64>().sqrt();
            let cosine = if ni * nj > 0.0 { dot / (ni * nj) } else { 0.0 };
            let overlap = if union > 0 {
                inter as f64 / union as f64
            } else {
                0.0
            };

            let merged =
                merge_tasks(&base, &[tasks[i].1.clone(), tasks[j].1.clone()]).expect("merge pair");
            let merged_edits = TaskVector::between(&base, &merged).expect("same arch");
            let mmap = edit_map(&merged_edits);
            let sat = |map: &BTreeMap<(usize, usize, usize), i8>| -> f64 {
                let total = map.len().max(1);
                let ok = map
                    .iter()
                    .filter(|(k, v)| mmap.get(*k).is_some_and(|m| m == *v))
                    .count();
                ok as f64 / total as f64
            };
            let (si, sj) = (sat(&maps[i]), sat(&maps[j]));
            pairs.push((
                tasks[i].0,
                tasks[j].0,
                inter,
                overlap,
                conflicts,
                cosine,
                si.min(sj),
                merged_edits.edits().len(),
            ));
        }
    }
    println!("  pair overlap jaccard conflicts cosine min_target_satisfied merged_edits");
    for (a, b, inter, overlap, conflicts, cosine, min_sat, merged_edits) in &pairs {
        println!(
            "  {a}-{b} inter={inter} jaccard={overlap:.3} conflicts={conflicts} cosine={cosine:.3} min_sat={min_sat:.3} merged_edits={merged_edits}"
        );
    }
}

fn cond_mutual_info(counts: &[[[usize; 9]; 9]; 4]) -> f64 {
    let total = 4.0 * 9.0;
    let mut mi = 0.0f64;
    for c in 0..4 {
        let c_total: usize = counts[c].iter().flatten().sum();
        if c_total == 0 {
            continue;
        }
        for z in 0..9 {
            let cz: usize = counts[c][z].iter().sum();
            if cz == 0 {
                continue;
            }
            for y in 0..9 {
                let n = counts[c][z][y];
                if n == 0 {
                    continue;
                }
                let py_cz = n as f64 / cz as f64;
                let y_total: usize = (0..9).map(|zz| counts[c][zz][y]).sum();
                let py_c = y_total as f64 / c_total as f64;
                let p_cz = cz as f64 / total;
                mi += p_cz * py_cz * (py_cz / py_c).log2();
            }
        }
    }
    mi
}

fn out_index(out: &[Trit]) -> usize {
    let vals: Vec<i8> = out.iter().map(|t| t.to_i8()).collect();
    let a = (vals[0] + 1) as usize;
    let b = (vals[1] + 1) as usize;
    a * 3 + b
}

fn build_generator(use_z: bool) -> Net {
    let (w0, w1) = if use_z {
        (vec![1, 0, 1, 0, 0], vec![0, 1, 0, 1, 1])
    } else {
        (vec![1, 0, 0, 0, 0], vec![0, 1, 0, 0, 1])
    };
    let mut trits = Vec::new();
    trits.extend_from_slice(&w0);
    trits.extend_from_slice(&w1);
    let layer = Layer::new(2, 5, &trits, &[0, 0]).expect("generator layer");
    Net::new(vec![layer]).expect("generator net")
}

fn e4_generative_toy(label: &str, use_z: bool) {
    let net = build_generator(use_z);
    let cs: Vec<[Trit; 2]> = vec![
        [Trit::Neg, Trit::Neg],
        [Trit::Neg, Trit::Pos],
        [Trit::Pos, Trit::Neg],
        [Trit::Pos, Trit::Pos],
    ];
    let zs: Vec<[Trit; 2]> = (-1..=1)
        .flat_map(|a| (-1..=1).map(move |b| [Trit::from_i8(a).unwrap(), Trit::from_i8(b).unwrap()]))
        .collect();
    let mut counts = [[[0usize; 9]; 9]; 4];
    let mut outputs = vec![vec![0usize; 9]; 4];
    for (ci, c) in cs.iter().enumerate() {
        for (zi, z) in zs.iter().enumerate() {
            let input = [c[0], c[1], z[0], z[1], Trit::Pos];
            let out = net.forward(&input).expect("generator forward");
            let yi = out_index(&out);
            outputs[ci][zi] = yi;
            counts[ci][zi][yi] += 1;
        }
    }
    let cmi = cond_mutual_info(&counts);
    let mut swap_changed = 0usize;
    let mut swap_total = 0usize;
    let mut distinct = HashSet::new();
    for c in 0..4 {
        for z in 0..9 {
            distinct.insert(outputs[c][z]);
            for z2 in (z + 1)..9 {
                swap_total += 1;
                if outputs[c][z] != outputs[c][z2] {
                    swap_changed += 1;
                }
            }
        }
    }
    let codebook_used: HashSet<Vec<usize>> = zs
        .iter()
        .enumerate()
        .map(|(zi, _)| (0..4).map(|ci| outputs[ci][zi]).collect::<Vec<_>>())
        .collect();
    println!(
        "E4 {label}: pairs={} distinct_outputs={} z_codes_used={}/9 swap_changed={}/{} ({:.3}) I(Z;Y|C)={cmi:.3} bits",
        cs.len() * zs.len(),
        distinct.len(),
        codebook_used.len(),
        swap_changed,
        swap_total,
        swap_changed as f64 / swap_total.max(1) as f64
    );
}

/// `--latent`：依次打印 E1–E4 读数。
pub fn demo() {
    e1_parameter_latent();
    e2_activation_census();
    e3_task_geometry();
    e4_generative_toy("live-z", true);
    e4_generative_toy("dead-z(对照)", false);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn participation_ratio_rank_one_is_one() {
        let rows = vec![vec![1.0, 2.0], vec![2.0, 4.0], vec![3.0, 6.0]];
        assert!((participation_ratio(&rows) - 1.0).abs() < 1e-9);
    }

    #[test]
    fn cmi_zero_when_z_ignored() {
        let mut counts = [[[0usize; 9]; 9]; 4];
        for c in 0..4 {
            for z in 0..9 {
                counts[c][z][c] += 1;
            }
        }
        assert!(cond_mutual_info(&counts).abs() < 1e-9);
    }
}
