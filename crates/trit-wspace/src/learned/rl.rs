//! 强化学习提议器：16 维线性 softmax 策略 + REINFORCE，学习多步单点编辑。
//!
//! 与监督式 [`super::Scorer`] 只给单步编辑打分不同，这里的策略把一次修补看成
//! 有限步马尔可夫决策：状态是当前网络，动作是候选单点编辑（同坐标不重复），
//! 奖励由真实 `oracle.loss` 的下降和“修到零失配”的终局奖励组成。训练只更新
//! 16 维 f32 策略权重，不改三值权重；推理输出可逐条复核的编辑序列。

use serde_json::{Value, json};

use crate::edit::Edit;
use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;
use crate::repair;

use super::FEATURE_NAMES;
use super::features::FeatureTable;
use super::guard;

/// 强化学习模型 JSON 的 magic。
pub const RL_MAGIC: &str = "TRIT-RL-PROPOSER";
/// 强化学习模型 JSON 的版本。
pub const RL_VERSION: u32 = 1;
const MAX_EPISODES: usize = 100_000;
pub(crate) const MAX_HORIZON: usize = 32;
const MAX_GRAD_NORM: f64 = 5.0;
pub(crate) const BASELINE_DECAY: f64 = 0.9;

/// REINFORCE 训练配置。
#[derive(Clone, Debug, PartialEq)]
pub struct RlConfig {
    /// 训练回合数。
    pub episodes: usize,
    /// 每回合最多编辑步数。
    pub horizon: usize,
    /// SGD 学习率。
    pub lr: f32,
    /// 回报折扣因子。
    pub gamma: f32,
    /// softmax 采样温度。
    pub temperature: f32,
    /// 熵正则系数。
    pub entropy: f32,
    /// 每步固定代价。
    pub step_penalty: f32,
    /// 修到零失配时的终局奖励。
    pub success_bonus: f32,
    /// 随机种子。
    pub seed: u64,
}

impl Default for RlConfig {
    fn default() -> Self {
        Self {
            episodes: 2000,
            horizon: 3,
            lr: 0.08,
            gamma: 0.95,
            temperature: 1.0,
            entropy: 0.01,
            step_penalty: 0.02,
            success_bonus: 1.0,
            seed: 7,
        }
    }
}

impl RlConfig {
    pub(crate) fn check(&self) -> Result<()> {
        if self.episodes == 0 || self.episodes > MAX_EPISODES {
            return Err(Error::Wire(format!(
                "RL episodes 必须在 1..={MAX_EPISODES}，得到 {}",
                self.episodes
            )));
        }
        if self.horizon == 0 || self.horizon > MAX_HORIZON {
            return Err(Error::Wire(format!(
                "RL horizon 必须在 1..={MAX_HORIZON}，得到 {}",
                self.horizon
            )));
        }
        let finite_positive = [
            ("lr", self.lr),
            ("temperature", self.temperature),
            ("success_bonus", self.success_bonus),
        ];
        for (name, value) in finite_positive {
            if !value.is_finite() || value <= 0.0 {
                return Err(Error::Wire(format!("RL {name} 必须是有限正数")));
            }
        }
        if !(0.0..=1.0).contains(&self.gamma) || !self.gamma.is_finite() {
            return Err(Error::Wire("RL gamma 必须在 [0,1]".into()));
        }
        for (name, value) in [
            ("entropy", self.entropy),
            ("step_penalty", self.step_penalty),
        ] {
            if !value.is_finite() || value < 0.0 {
                return Err(Error::Wire(format!("RL {name} 必须是非负有限数")));
            }
        }
        Ok(())
    }
}

/// 线性 softmax 策略。
#[derive(Clone, Debug, PartialEq)]
pub struct RlPolicy {
    /// 16 维特征权重。
    pub weights: Vec<f32>,
    /// 打分偏置。
    pub bias: f32,
    /// 训练回合数。
    pub episodes: usize,
    /// 训练时每回合最大步数。
    pub horizon: usize,
    /// 训练学习率。
    pub lr: f32,
    /// 回报折扣因子。
    pub gamma: f32,
    /// 采样温度。
    pub temperature: f32,
    /// 熵正则系数。
    pub entropy: f32,
    /// 训练结束时的回报基线。
    pub baseline: f32,
}

impl RlPolicy {
    pub(crate) fn zeros(config: &RlConfig) -> Self {
        Self {
            weights: vec![0.0; FEATURE_NAMES.len()],
            bias: 0.0,
            episodes: config.episodes,
            horizon: config.horizon,
            lr: config.lr,
            gamma: config.gamma,
            temperature: config.temperature,
            entropy: config.entropy,
            baseline: 0.0,
        }
    }

    /// 当前策略分数（softmax logits 的未缩放任版本）。
    #[must_use]
    pub fn score(&self, features: &[f32]) -> f32 {
        self.weights
            .iter()
            .zip(features)
            .map(|(weight, feature)| weight * feature)
            .sum::<f32>()
            + self.bias
    }

    /// 序列化为 JSON。
    #[must_use]
    pub fn to_json(&self) -> Value {
        json!({
            "magic": RL_MAGIC,
            "version": RL_VERSION,
            "features": FEATURE_NAMES.len(),
            "feature_names": FEATURE_NAMES,
            "weights": &self.weights,
            "bias": self.bias,
            "episodes": self.episodes,
            "horizon": self.horizon,
            "lr": self.lr,
            "gamma": self.gamma,
            "temperature": self.temperature,
            "entropy": self.entropy,
            "baseline": self.baseline,
        })
    }

    /// 从 JSON 解析并校验字段。
    pub fn from_json(value: &Value) -> Result<Self> {
        let magic = value
            .get("magic")
            .and_then(Value::as_str)
            .ok_or_else(|| Error::Wire("RL 模型缺 magic".into()))?;
        if magic != RL_MAGIC {
            return Err(Error::Wire(format!("RL 模型 magic `{magic}` 不符")));
        }
        let version = field_usize(value, "version")?;
        if version != RL_VERSION as usize {
            return Err(Error::Wire(format!("RL 模型版本 {version} 不受支持")));
        }
        let features = field_usize(value, "features")?;
        if features != FEATURE_NAMES.len() {
            return Err(Error::Wire(format!(
                "RL 模型 features={features}，期望 {}",
                FEATURE_NAMES.len()
            )));
        }
        if let Some(names) = value.get("feature_names") {
            let list = names
                .as_array()
                .ok_or_else(|| Error::Wire("RL 模型 feature_names 必须是数组".into()))?;
            let valid = list.len() == FEATURE_NAMES.len()
                && list
                    .iter()
                    .zip(FEATURE_NAMES)
                    .all(|(item, expected)| item.as_str() == Some(expected));
            if !valid {
                return Err(Error::Wire("RL 模型 feature_names 与特征顺序不符".into()));
            }
        }
        let raw = value
            .get("weights")
            .and_then(Value::as_array)
            .ok_or_else(|| Error::Wire("RL 模型缺 weights".into()))?;
        if raw.len() != FEATURE_NAMES.len() {
            return Err(Error::Wire(format!(
                "RL 模型 weights 长度 {}，期望 {}",
                raw.len(),
                FEATURE_NAMES.len()
            )));
        }
        let mut weights = Vec::with_capacity(raw.len());
        for item in raw {
            let number = item
                .as_f64()
                .ok_or_else(|| Error::Wire("RL 模型 weights 必须是数字".into()))?
                as f32;
            if !number.is_finite() {
                return Err(Error::Wire("RL 模型 weights 含非有限值".into()));
            }
            weights.push(number);
        }
        let policy = Self {
            weights,
            bias: field_f32(value, "bias")?,
            episodes: field_usize(value, "episodes")?,
            horizon: field_usize(value, "horizon")?,
            lr: field_f32(value, "lr")?,
            gamma: field_f32(value, "gamma")?,
            temperature: field_f32(value, "temperature")?,
            entropy: field_f32(value, "entropy")?,
            baseline: field_f32(value, "baseline")?,
        };
        let config = RlConfig {
            episodes: policy.episodes,
            horizon: policy.horizon,
            lr: policy.lr,
            gamma: policy.gamma,
            temperature: policy.temperature,
            entropy: policy.entropy,
            step_penalty: 0.0,
            success_bonus: 1.0,
            seed: 1,
        };
        config.check()?;
        Ok(policy)
    }
}

fn field_usize(value: &Value, name: &str) -> Result<usize> {
    value
        .get(name)
        .and_then(Value::as_u64)
        .map(|raw| raw as usize)
        .ok_or_else(|| Error::Wire(format!("RL 模型缺 {name}")))
}

fn field_f32(value: &Value, name: &str) -> Result<f32> {
    let raw = value
        .get(name)
        .and_then(Value::as_f64)
        .ok_or_else(|| Error::Wire(format!("RL 模型缺 {name}")))?;
    let number = raw as f32;
    if !number.is_finite() {
        return Err(Error::Wire(format!("RL 模型 {name} 非有限")));
    }
    Ok(number)
}

/// 多步计划中的一步编辑。
#[derive(Clone, Debug, PartialEq)]
pub struct RlStep {
    /// 被选中的编辑。
    pub edit: Edit,
    /// 该步的策略分数。
    pub score: f32,
    /// 应用前失配数。
    pub before_loss: usize,
    /// 应用后失配数（真实 oracle 读数）。
    pub after_loss: usize,
}

/// 贪心策略展开的多步编辑计划。
#[derive(Clone, Debug, PartialEq)]
pub struct RlPlan {
    /// 计划开始前失配数。
    pub before_loss: usize,
    /// 计划结束失配数。
    pub after_loss: usize,
    /// 按顺序执行的编辑。
    pub steps: Vec<RlStep>,
}

impl RlPlan {
    /// 是否修到零失配。
    #[must_use]
    pub fn fixed(&self) -> bool {
        self.after_loss == 0
    }

    /// 按顺序提取编辑。
    #[must_use]
    pub fn edits(&self) -> Vec<Edit> {
        self.steps.iter().map(|step| step.edit.clone()).collect()
    }
}

/// 训练报告。
#[derive(Clone, Debug, PartialEq)]
pub struct RlReport {
    /// 初始失配数。
    pub initial_loss: usize,
    /// 训练回合数。
    pub episodes: usize,
    /// 每回合最大步数。
    pub horizon: usize,
    /// 修到零失配的回合数。
    pub success_episodes: usize,
    /// 平均回合回报。
    pub mean_return: f32,
    /// 平均实际步数。
    pub mean_steps: f32,
    /// 训练结束时的回报基线。
    pub baseline: f32,
    /// 训练前（零权重贪心）的计划。
    pub greedy_before: RlPlan,
    /// 训练后的贪心计划。
    pub greedy_after: RlPlan,
}

/// 用 REINFORCE + 回报基线训练线性 softmax 策略。
///
/// 训练在同一工件上反复重置环境；每次动作应用后都用真实 `oracle.loss` 计算奖励，
/// 最终返回策略与贪心计划报告。
pub fn train_rl(net: &Net, oracle: &Oracle, config: &RlConfig) -> Result<(RlPolicy, RlReport)> {
    config.check()?;
    guard::check_output(net, oracle, "强化学习提议")?;
    let initial_loss = oracle.loss(net)?;
    if initial_loss == 0 {
        return Err(Error::Wire("初始工件已经精确，不需要 RL 提议".into()));
    }
    let mut policy = RlPolicy::zeros(config);
    let greedy_before = plan_rl(net, oracle, &policy, config.horizon)?;
    let mut rng = RlRng::new(config.seed);
    let mut baseline = 0.0f64;
    let mut total_return = 0.0f64;
    let mut total_steps = 0usize;
    let mut success_episodes = 0usize;
    for _ in 0..config.episodes {
        let rollout = rollout_episode(net, oracle, &policy, config, &mut rng)?;
        if rollout.success {
            success_episodes += 1;
        }
        total_return += f64::from(rollout.return_total);
        total_steps += rollout.steps.len();
        update_policy(&mut policy, &rollout.steps, baseline, config);
        baseline =
            BASELINE_DECAY * baseline + (1.0 - BASELINE_DECAY) * f64::from(rollout.return_total);
    }
    policy.baseline = baseline as f32;
    let greedy_after = plan_rl(net, oracle, &policy, config.horizon)?;
    let report = RlReport {
        initial_loss,
        episodes: config.episodes,
        horizon: config.horizon,
        success_episodes,
        mean_return: (total_return / config.episodes as f64) as f32,
        mean_steps: total_steps as f32 / config.episodes as f32,
        baseline: baseline as f32,
        greedy_before,
        greedy_after,
    };
    Ok((policy, report))
}

/// 按策略贪心展开最多 `horizon` 步，每步用 oracle 实测失配数。
pub fn plan_rl(net: &Net, oracle: &Oracle, policy: &RlPolicy, horizon: usize) -> Result<RlPlan> {
    guard::check_output(net, oracle, "强化学习提议")?;
    if horizon == 0 || horizon > MAX_HORIZON {
        return Err(Error::Wire(format!(
            "RL 计划步数必须在 1..={MAX_HORIZON}，得到 {horizon}"
        )));
    }
    let before_loss = oracle.loss(net)?;
    let mut state = net.clone();
    let mut used: Vec<Edit> = Vec::new();
    let mut loss = before_loss;
    let mut steps = Vec::new();
    for _ in 0..horizon {
        if loss == 0 {
            break;
        }
        let candidates = eligible_candidates(&state, &used);
        if candidates.is_empty() {
            break;
        }
        let table = FeatureTable::new(&state, oracle, candidates.len(), "强化学习提议")?;
        let mut best = 0usize;
        let mut best_score = f32::NEG_INFINITY;
        for (index, edit) in candidates.iter().enumerate() {
            let score = policy.score(&table.extract(edit));
            if score > best_score {
                best_score = score;
                best = index;
            }
        }
        let edit = candidates[best].clone();
        let mut next = state.clone();
        edit.apply_to(&mut next)?;
        let after_loss = oracle.loss(&next)?;
        steps.push(RlStep {
            edit: edit.clone(),
            score: best_score,
            before_loss: loss,
            after_loss,
        });
        used.push(edit);
        state = next;
        loss = after_loss;
    }
    Ok(RlPlan {
        before_loss,
        after_loss: loss,
        steps,
    })
}

pub(crate) fn eligible_candidates(net: &Net, used: &[Edit]) -> Vec<Edit> {
    repair::candidates(net, false)
        .into_iter()
        .filter(|candidate| !used.iter().any(|previous| previous.same_coord(candidate)))
        .collect()
}

pub(crate) struct StepTrace {
    chosen: Vec<f32>,
    expected: Vec<f64>,
    entropy_expected: Vec<f64>,
    reward: f32,
}

pub(crate) struct Rollout {
    pub(crate) steps: Vec<StepTrace>,
    pub(crate) return_total: f32,
    pub(crate) success: bool,
}

pub(crate) fn rollout_episode(
    net: &Net,
    oracle: &Oracle,
    policy: &RlPolicy,
    config: &RlConfig,
    rng: &mut RlRng,
) -> Result<Rollout> {
    let initial_loss = oracle.loss(net)?;
    let mut state = net.clone();
    let mut used: Vec<Edit> = Vec::new();
    let mut loss = initial_loss;
    let mut trace = Vec::new();
    for _ in 0..config.horizon {
        if loss == 0 {
            break;
        }
        let candidates = eligible_candidates(&state, &used);
        if candidates.is_empty() {
            break;
        }
        let table = FeatureTable::new(&state, oracle, candidates.len(), "强化学习提议")?;
        let mut features = Vec::with_capacity(candidates.len());
        let mut logits = Vec::with_capacity(candidates.len());
        for edit in &candidates {
            let feature = table.extract(edit);
            logits.push(f64::from(policy.score(&feature)) / f64::from(policy.temperature));
            features.push(feature);
        }
        let probs = softmax(&logits)?;
        let action = rng.sample(&probs);
        let p_chosen = probs[action];
        if p_chosen.is_nan() || p_chosen <= 0.0 {
            return Err(Error::Wire("RL 采样到零概率动作".into()));
        }
        let entropy = -probs
            .iter()
            .filter(|p| **p > 0.0)
            .map(|p| p * p.ln())
            .sum::<f64>();
        let width = FEATURE_NAMES.len();
        let mut expected = vec![0.0f64; width];
        let mut entropy_expected = vec![0.0f64; width];
        for (p, feature) in probs.iter().zip(&features) {
            let term = if *p > 0.0 {
                p * (p.ln() + entropy)
            } else {
                0.0
            };
            for j in 0..width {
                expected[j] += p * f64::from(feature[j]);
                entropy_expected[j] += term * f64::from(feature[j]);
            }
        }
        let edit = candidates[action].clone();
        let mut next = state.clone();
        edit.apply_to(&mut next)?;
        let after_loss = oracle.loss(&next)?;
        let progress = (loss as f32 - after_loss as f32) / initial_loss.max(1) as f32;
        let reward = progress - config.step_penalty
            + if after_loss == 0 {
                config.success_bonus
            } else {
                0.0
            };
        trace.push(StepTrace {
            chosen: features[action].clone(),
            expected,
            entropy_expected,
            reward,
        });
        used.push(edit);
        state = next;
        loss = after_loss;
    }
    let total = returns(&trace, config.gamma)
        .first()
        .copied()
        .unwrap_or(0.0);
    Ok(Rollout {
        steps: trace,
        return_total: total,
        success: loss == 0,
    })
}

fn returns(trace: &[StepTrace], gamma: f32) -> Vec<f32> {
    let mut out = vec![0.0f32; trace.len()];
    let mut running = 0.0f64;
    for index in (0..trace.len()).rev() {
        running = f64::from(trace[index].reward) + f64::from(gamma) * running;
        out[index] = running as f32;
    }
    out
}

#[rustfmt::skip]
pub(crate) fn update_policy(policy: &mut RlPolicy, trace: &[StepTrace], baseline: f64, config: &RlConfig) {
    if trace.is_empty() {
        return;
    }
    let rets = returns(trace, config.gamma);
    let width = FEATURE_NAMES.len();
    let mut grad_w = vec![0.0f64; width];
    for (step, total) in trace.iter().zip(&rets) {
        let advantage = f64::from(*total) - baseline;
        for j in 0..width {
            grad_w[j] += advantage * (f64::from(step.chosen[j]) - step.expected[j])
                - f64::from(config.entropy) * step.entropy_expected[j];
        }
    }
    let scale = trace.len() as f64;
    for value in &mut grad_w {
        *value /= scale;
    }
    let norm = grad_w.iter().map(|g| g * g).sum::<f64>().sqrt();
    let clip = if norm > MAX_GRAD_NORM {
        MAX_GRAD_NORM / norm
    } else {
        1.0
    };
    let lr = f64::from(config.lr);
    for (weight, gradient) in policy.weights.iter_mut().zip(&grad_w) {
        *weight += (lr * clip * *gradient - lr * 1e-4 * f64::from(*weight)) as f32;
    }
    // 常数 bias 在所有动作的 logit 上同加同减，softmax 与 argmax 都不受影响；
    // 策略梯度对 bias 的导数恒为 0，因此不更新。
}

fn softmax(logits: &[f64]) -> Result<Vec<f64>> {
    if logits.is_empty() {
        return Ok(Vec::new());
    }
    let max = logits.iter().copied().fold(f64::NEG_INFINITY, f64::max);
    let mut sum = 0.0f64;
    let mut out = Vec::with_capacity(logits.len());
    for logit in logits {
        let value = (logit - max).exp();
        if !value.is_finite() {
            return Err(Error::Wire("RL softmax 出现非有限值".into()));
        }
        sum += value;
        out.push(value);
    }
    if !(sum.is_finite() && sum > 0.0) {
        return Err(Error::Wire("RL softmax 归一化失败".into()));
    }
    for value in &mut out {
        *value /= sum;
    }
    Ok(out)
}
pub(crate) struct RlRng(u64);

impl RlRng {
    pub(crate) fn new(seed: u64) -> Self {
        Self(seed.wrapping_add(0x9E37_79B9_7F4A_7C15) | 1)
    }

    fn next_u64(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }

    fn sample(&mut self, probs: &[f64]) -> usize {
        let unit = (self.next_u64() >> 11) as f64 / (1u64 << 53) as f64;
        let mut cumulative = 0.0f64;
        for (index, probability) in probs.iter().enumerate() {
            cumulative += probability;
            if unit < cumulative {
                return index;
            }
        }
        probs.len().saturating_sub(1)
    }
}
