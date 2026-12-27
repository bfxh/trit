//! 共享 RL 策略训练与确定性 RNG（供 `sts_beam_loop` 复用，与合成基准同源）。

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
