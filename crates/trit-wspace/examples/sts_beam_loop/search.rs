//! `sts_beam_loop` 的策略训练、特征映射、候选预筛与束搜索实现。

use std::cmp::Ordering;
use std::collections::BinaryHeap;

use trit_wspace::learned::rl::{RlConfig, RlPolicy};
use trit_wspace::learned::rl_suite::{RlTask, train_rl_suite};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit};

#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum Ranker {
    Policy,
    Random,
}

pub(crate) struct Rng(pub(crate) u64);

impl Rng {
    pub(crate) fn new(seed: u64) -> Self {
        Self(seed.wrapping_add(0x9E37_79B9_7F4A_7C15) | 1)
    }
    pub(crate) fn next(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
}

fn sign(value: i32) -> i32 {
    if value > 0 {
        1
    } else if value < 0 {
        -1
    } else {
        0
    }
}

fn predicted_positive(dot: i64, na2: i64, nb2: i64, threshold_sq: f64) -> bool {
    dot > 0 && (dot as f64) * (dot as f64) >= threshold_sq * (na2 as f64) * (nb2 as f64)
}

fn apply_weights(net: &mut Net, edit: Edit) {
    Patch::new(vec![edit]).apply(net).expect("apply");
}

/// 与 `rl_shared_full_bench` 相同的 8 个 4→8→1 合成训练任务，训练共享 RL 策略。
fn break_trits(net: &Net, oracle: &Oracle, rng: &mut Rng, count: usize) -> Net {
    let mut used = Vec::new();
    let mut edits = Vec::new();
    loop {
        let layer = (rng.next() as usize) % net.depth();
        let target = &net.layers()[layer];
        let row = (rng.next() as usize) % target.rows();
        let col = (rng.next() as usize) % target.cols();
        let key = (layer, row, col);
        if used.contains(&key) {
            continue;
        }
        used.push(key);
        let current = target.trit(row, col).expect("trit");
        let to = match current {
            Trit::Pos => [Trit::Neg, Trit::Zero][(rng.next() % 2) as usize],
            Trit::Neg => [Trit::Pos, Trit::Zero][(rng.next() % 2) as usize],
            Trit::Zero => [Trit::Pos, Trit::Neg][(rng.next() % 2) as usize],
        };
        edits.push(Edit::SetTrit {
            layer,
            row,
            col,
            to,
        });
        if edits.len() >= count {
            let mut trial = net.clone();
            Patch::new(edits.clone()).apply(&mut trial).expect("apply");
            if oracle.loss(&trial).expect("loss") > 0 {
                return trial;
            }
        }
    }
}

pub(crate) fn train_shared_policy(seed: u64, episodes: usize) -> RlPolicy {
    let tasks: Vec<RlTask> = (0..8)
        .map(|index| {
            let task_seed = index as u64;
            let correct = Net::random(&[4, 8, 1], 100 + task_seed).expect("net");
            let oracle =
                Oracle::sampled_behavior(&correct, 4, 64, 0x9e37_79b9 ^ task_seed).expect("oracle");
            let mut rng = Rng::new(0x5eed ^ task_seed);
            RlTask::new(
                format!("train-{index}"),
                break_trits(&correct, &oracle, &mut rng, 2),
                oracle,
            )
        })
        .collect();
    let config = RlConfig {
        episodes,
        horizon: 2,
        seed,
        ..RlConfig::default()
    };
    train_rl_suite(&tasks, &config).expect("shared policy").0
}

pub(crate) struct Ctx {
    xi: Vec<Vec<i8>>,
    tr_pairs: Vec<(usize, usize, bool)>,
    train_want: Vec<bool>,
    nsent: usize,
    rows: usize,
    cols: usize,
    width: usize,
    threshold_sq: f64,
    margin_target: f64,
    misclass: bool,
    feat_sents: Vec<usize>,
    col_mean: Vec<f32>,
    col_nonzero: Vec<f32>,
    bias: Vec<i8>,
    row_scale: Vec<f32>,
}

impl Ctx {
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn new(
        xi: Vec<Vec<i8>>,
        pairs: Vec<(usize, usize, bool)>,
        want: Vec<bool>,
        train: &[usize],
        rows: usize,
        cols: usize,
        threshold: f32,
        objective: &str,
        base_net: &Net,
    ) -> Self {
        let tr_pairs: Vec<_> = train.iter().map(|&index| pairs[index]).collect();
        let train_want: Vec<_> = train.iter().map(|&index| want[index]).collect();
        let mut feat_sents: Vec<usize> = tr_pairs.iter().flat_map(|&(a, b, _)| [a, b]).collect();
        feat_sents.sort_unstable();
        feat_sents.dedup();
        let nsent = xi.len();
        let layer = &base_net.layers()[0];
        let bias: Vec<i8> = (0..rows)
            .map(|row| layer.bias_trit(row).expect("bias").to_i8())
            .collect();
        let scales: Vec<f32> = (0..rows)
            .map(|row| layer.scale(row).expect("scale"))
            .collect();
        let mean = scales.iter().sum::<f32>() / scales.len().max(1) as f32;
        let global = if mean.is_finite() && mean > 0.0 {
            mean
        } else {
            1.0
        };
        let row_scale: Vec<f32> = scales.iter().map(|scale| scale / global).collect();
        let mut sum = vec![0i64; cols];
        let mut nonzero = vec![0usize; cols];
        for &s in &feat_sents {
            for (col, value) in xi[s].iter().enumerate() {
                sum[col] += i64::from(*value);
                nonzero[col] += usize::from(*value != 0);
            }
        }
        let n = feat_sents.len().max(1) as f64;
        let col_mean: Vec<f32> = sum.iter().map(|raw| (*raw as f64 / n) as f32).collect();
        let col_nonzero: Vec<f32> = nonzero
            .iter()
            .map(|count| *count as f32 / n as f32)
            .collect();
        let t2 = f64::from(threshold) * f64::from(threshold);
        Self {
            xi,
            tr_pairs,
            train_want,
            nsent,
            rows,
            cols,
            width: rows,
            threshold_sq: t2,
            margin_target: f64::from(threshold) + 0.05,
            misclass: objective == "misclass",
            feat_sents,
            col_mean,
            col_nonzero,
            bias,
            row_scale,
        }
    }

    fn pair_cost(&self, k: usize, ndot: i64, nna: i64, nnb: i64) -> f64 {
        let denom = ((nna as f64) * (nnb as f64)).sqrt();
        let signed = if self.train_want[k] {
            ndot as f64
        } else {
            -(ndot as f64)
        };
        (self.margin_target - signed / denom).max(0.0)
    }

    fn count_wrong(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> usize {
        let mut wrong = 0usize;
        for k in 0..dots.len() {
            if predicted_positive(dots[k], na2[k], nb2[k], self.threshold_sq) != self.train_want[k]
            {
                wrong += 1;
            }
        }
        wrong
    }

    fn total_cost(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> f64 {
        if self.misclass {
            self.count_wrong(dots, na2, nb2) as f64
        } else {
            (0..dots.len())
                .map(|k| self.pair_cost(k, dots[k], na2[k], nb2[k]))
                .sum()
        }
    }
}

#[derive(Clone)]
pub(crate) struct Step {
    pub(crate) row: usize,
    pub(crate) col: usize,
    pub(crate) from: i8,
    pub(crate) to: i8,
    pub(crate) score: f32,
}

#[derive(Clone)]
pub(crate) struct State {
    pub(crate) net: Net,
    pub(crate) pre: Vec<i32>,
    pub(crate) dots: Vec<i64>,
    pub(crate) na2: Vec<i64>,
    pub(crate) nb2: Vec<i64>,
    pub(crate) cost: f64,
    pub(crate) wrong: usize,
    pub(crate) steps: Vec<Step>,
    pub(crate) policy_sum: f32,
}

pub(crate) fn initial_state(net: Net, ctx: &Ctx) -> State {
    let width = ctx.width;
    let layer = &net.layers()[0];
    let mut pre = vec![0i32; ctx.nsent * width];
    for (s, input) in ctx.xi.iter().enumerate() {
        for row in 0..ctx.rows {
            let mut sum = i32::from(ctx.bias[row]);
            for (col, value) in input.iter().enumerate().take(ctx.cols) {
                sum += i32::from(*value) * i32::from(layer.trit(row, col).expect("trit").to_i8());
            }
            pre[s * width + row] = sum;
        }
    }
    let mut dots = vec![0i64; ctx.tr_pairs.len()];
    let mut na2 = vec![0i64; ctx.tr_pairs.len()];
    let mut nb2 = vec![0i64; ctx.tr_pairs.len()];
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let (mut d, mut na, mut nb) = (0i64, 0i64, 0i64);
        for row in 0..width {
            let x = i64::from(sign(pre[a * width + row]));
            let y = i64::from(sign(pre[b * width + row]));
            d += x * y;
            na += x * x;
            nb += y * y;
        }
        dots[k] = d;
        na2[k] = na;
        nb2[k] = nb;
    }
    let wrong = ctx.count_wrong(&dots, &na2, &nb2);
    let cost = ctx.total_cost(&dots, &na2, &nb2);
    State {
        net,
        pre,
        dots,
        na2,
        nb2,
        cost,
        wrong,
        steps: Vec::new(),
        policy_sum: 0.0,
    }
}

#[derive(Clone)]
struct Parts {
    row_part: Vec<f32>,
    col_part: Vec<f32>,
    base: f32,
    w3: f32,
    w4: f32,
    w14: f32,
}

fn feature_parts(state: &State, ctx: &Ctx, policy: &RlPolicy) -> Parts {
    let w = &policy.weights;
    let layer = &state.net.layers()[0];
    let rows_f = ctx.rows.saturating_sub(1).max(1) as f32;
    let cols_f = ctx.cols.saturating_sub(1).max(1) as f32;
    let cols_den = ctx.cols.max(1) as f32;
    let n = ctx.feat_sents.len().max(1) as f64;
    let mut row_part = vec![0.0f32; ctx.rows];
    for row in 0..ctx.rows {
        let trits = layer.row(row).expect("row");
        let nonzero = trits.iter().filter(|trit| **trit != Trit::Zero).count() as f32;
        let abs_sum = trits
            .iter()
            .map(|trit| f32::from(trit.to_i8().abs()))
            .sum::<f32>();
        let mut abs_pre = 0.0f64;
        let mut active = 0usize;
        for &s in &ctx.feat_sents {
            let value = state.pre[s * ctx.width + row];
            abs_pre += f64::from(value.abs()) / ctx.cols.max(1) as f64;
            active += usize::from(value != 0);
        }
        let act_mean = (abs_pre / n) as f32;
        let act_active = active as f32 / n as f32;
        row_part[row] = w[1] * (row as f32 / rows_f)
            + w[6] * (nonzero / cols_den)
            + w[7] * (abs_sum / cols_den)
            + w[8] * ctx.row_scale[row]
            + w[9] * f32::from(ctx.bias[row])
            + w[10] * act_mean
            + w[11] * act_active;
    }
    let col_part: Vec<f32> = (0..ctx.cols)
        .map(|col| {
            w[2] * (col as f32 / cols_f) + w[12] * ctx.col_mean[col] + w[13] * ctx.col_nonzero[col]
        })
        .collect();
    Parts {
        row_part,
        col_part,
        base: policy.bias + w[15],
        w3: w[3],
        w4: w[4],
        w14: w[14],
    }
}

fn candidate_score(parts: &Parts, ctx: &Ctx, row: usize, col: usize, old: i8, new: i8) -> f32 {
    parts.base
        + parts.row_part[row]
        + parts.col_part[col]
        + parts.w3 * f32::from(new)
        + parts.w4 * f32::from(old)
        + if new == ctx.bias[row] { parts.w14 } else { 0.0 }
}

#[derive(Clone, Copy)]
struct Scored {
    score: f32,
    row: usize,
    col: usize,
    new: i8,
}

fn scored_key_cmp(a: &Scored, b: &Scored) -> Ordering {
    a.score
        .total_cmp(&b.score)
        .then_with(|| a.row.cmp(&b.row))
        .then_with(|| a.col.cmp(&b.col))
        .then_with(|| a.new.cmp(&b.new))
}

#[derive(Clone, Copy)]
struct MinScored(Scored);

impl PartialEq for MinScored {
    fn eq(&self, other: &Self) -> bool {
        scored_key_cmp(&self.0, &other.0) == Ordering::Equal
    }
}
impl Eq for MinScored {}
impl Ord for MinScored {
    fn cmp(&self, other: &Self) -> Ordering {
        scored_key_cmp(&other.0, &self.0)
    }
}
impl PartialOrd for MinScored {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

fn top_candidates(
    state: &State,
    ctx: &Ctx,
    policy: &RlPolicy,
    ranker: Ranker,
    rng: &mut Rng,
    expand: usize,
) -> Vec<Scored> {
    let parts = feature_parts(state, ctx, policy);
    let layer = &state.net.layers()[0];
    let mut score_of = |row: usize, col: usize, old: i8, new: i8| -> f32 {
        if ranker == Ranker::Random {
            (rng.next() >> 11) as f32 / ((1u64 << 53) as f32)
        } else {
            candidate_score(&parts, ctx, row, col, old, new)
        }
    };
    if expand == 0 {
        let mut out = Vec::with_capacity(ctx.rows * ctx.cols * 2);
        for row in 0..ctx.rows {
            for col in 0..ctx.cols {
                let old = layer.trit(row, col).expect("trit").to_i8();
                for new in [-1i8, 0, 1] {
                    if new != old {
                        let score = score_of(row, col, old, new);
                        out.push(Scored {
                            score,
                            row,
                            col,
                            new,
                        });
                    }
                }
            }
        }
        return out;
    }
    let mut heap: BinaryHeap<MinScored> = BinaryHeap::with_capacity(expand + 1);
    for row in 0..ctx.rows {
        for col in 0..ctx.cols {
            let old = layer.trit(row, col).expect("trit").to_i8();
            for new in [-1i8, 0, 1] {
                if new == old {
                    continue;
                }
                let item = Scored {
                    score: score_of(row, col, old, new),
                    row,
                    col,
                    new,
                };
                if heap.len() < expand {
                    heap.push(MinScored(item));
                } else if let Some(worst) = heap.peek()
                    && scored_key_cmp(&item, &worst.0) == Ordering::Greater
                {
                    heap.pop();
                    heap.push(MinScored(item));
                }
            }
        }
    }
    let mut out: Vec<Scored> = heap.into_iter().map(|item| item.0).collect();
    out.sort_by(|a, b| scored_key_cmp(b, a));
    out
}

fn eval_candidate(state: &State, ctx: &Ctx, row: usize, col: usize, new: i8, cutoff: f64) -> f64 {
    let old = state.net.layers()[0].trit(row, col).expect("trit").to_i8();
    let delta = i32::from(new - old);
    let mut cost = 0.0f64;
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let xa = i32::from(ctx.xi[a][col]);
        let xb = i32::from(ctx.xi[b][col]);
        let pa = state.pre[a * ctx.width + row];
        let pb = state.pre[b * ctx.width + row];
        let oa = sign(pa);
        let ob = sign(pb);
        let na = sign(pa + delta * xa);
        let nb = sign(pb + delta * xb);
        let ndot = state.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        let nna = state.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        let nnb = state.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
        if ctx.misclass {
            if predicted_positive(ndot, nna, nnb, ctx.threshold_sq) != ctx.train_want[k] {
                cost += 1.0;
            }
        } else {
            cost += ctx.pair_cost(k, ndot, nna, nnb);
        }
        if cost > cutoff {
            return cost;
        }
    }
    cost
}

#[derive(Clone)]
struct Child {
    parent: usize,
    row: usize,
    col: usize,
    new: i8,
    score: f32,
    pub(crate) policy_sum: f32,
    pub(crate) cost: f64,
    steps: usize,
}

fn child_better(a: &Child, b: &Child) -> bool {
    match a.cost.total_cmp(&b.cost) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    match b.policy_sum.total_cmp(&a.policy_sum) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    match a.steps.cmp(&b.steps) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    (a.parent, a.row, a.col, a.new) < (b.parent, b.row, b.col, b.new)
}

fn child_cmp(a: &Child, b: &Child) -> Ordering {
    if child_better(a, b) {
        Ordering::Less
    } else if child_better(b, a) {
        Ordering::Greater
    } else {
        Ordering::Equal
    }
}

struct WorstChild(Child);

impl PartialEq for WorstChild {
    fn eq(&self, other: &Self) -> bool {
        child_cmp(&self.0, &other.0) == Ordering::Equal
    }
}
impl Eq for WorstChild {}
impl Ord for WorstChild {
    fn cmp(&self, other: &Self) -> Ordering {
        child_cmp(&other.0, &self.0)
    }
}
impl PartialOrd for WorstChild {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

fn apply_child(parent: &State, child: &Child, ctx: &Ctx) -> State {
    let mut out = parent.clone();
    let old = out.net.layers()[0]
        .trit(child.row, child.col)
        .expect("trit")
        .to_i8();
    let delta = i32::from(child.new - old);
    apply_weights(
        &mut out.net,
        Edit::SetTrit {
            layer: 0,
            row: child.row,
            col: child.col,
            to: Trit::from_i8(child.new).expect("new trit"),
        },
    );
    let width = ctx.width;
    for s in 0..ctx.nsent {
        out.pre[s * width + child.row] += delta * i32::from(ctx.xi[s][child.col]);
    }
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let oa = sign(parent.pre[a * width + child.row]);
        let ob = sign(parent.pre[b * width + child.row]);
        let na = sign(out.pre[a * width + child.row]);
        let nb = sign(out.pre[b * width + child.row]);
        out.dots[k] = parent.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        out.na2[k] = parent.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        out.nb2[k] = parent.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
    }
    out.wrong = ctx.count_wrong(&out.dots, &out.na2, &out.nb2);
    out.cost = ctx.total_cost(&out.dots, &out.na2, &out.nb2);
    out.steps.push(Step {
        row: child.row,
        col: child.col,
        from: old,
        to: child.new,
        score: child.score,
    });
    out.policy_sum = parent.policy_sum + child.score;
    out
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn plan_round(
    start: &State,
    ctx: &Ctx,
    policy: &RlPolicy,
    ranker: Ranker,
    rng: &mut Rng,
    beam_width: usize,
    horizon: usize,
    expand: usize,
) -> (State, usize) {
    let mut frontier = vec![start.clone()];
    let mut best = start.clone();
    let mut oracle_evals = 0usize;
    let mut depth = 0usize;
    while depth < horizon && best.cost > 1e-12 {
        let mut heap: BinaryHeap<WorstChild> = BinaryHeap::with_capacity(beam_width + 1);
        let mut seen = false;
        for (parent_index, state) in frontier.iter().enumerate() {
            let candidates = top_candidates(state, ctx, policy, ranker, rng, expand);
            for cand in candidates {
                let score = cand.score;
                let cutoff = if heap.len() < beam_width {
                    f64::INFINITY
                } else {
                    heap.peek().map_or(f64::INFINITY, |worst| worst.0.cost)
                };
                let cost = eval_candidate(state, ctx, cand.row, cand.col, cand.new, cutoff);
                oracle_evals += 1;
                if cost > cutoff {
                    continue;
                }
                let child = Child {
                    parent: parent_index,
                    row: cand.row,
                    col: cand.col,
                    new: cand.new,
                    score,
                    policy_sum: state.policy_sum + score,
                    cost,
                    steps: state.steps.len() + 1,
                };
                seen = true;
                if heap.len() < beam_width {
                    heap.push(WorstChild(child));
                } else if let Some(worst) = heap.peek()
                    && child_better(&child, &worst.0)
                {
                    heap.pop();
                    heap.push(WorstChild(child));
                }
            }
        }
        if !seen || heap.is_empty() {
            break;
        }
        let mut children: Vec<Child> = heap.into_iter().map(|item| item.0).collect();
        children.sort_by(child_cmp);
        let mut next = Vec::with_capacity(children.len());
        for child in &children {
            let state = apply_child(&frontier[child.parent], child, ctx);
            if child_better_state(&state, &best) {
                best = state.clone();
            }
            next.push(state);
        }
        frontier = next;
        depth += 1;
    }
    (best, oracle_evals)
}

fn child_better_state(a: &State, b: &State) -> bool {
    match a.cost.total_cmp(&b.cost) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    match b.policy_sum.total_cmp(&a.policy_sum) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    a.steps.len() < b.steps.len()
}
