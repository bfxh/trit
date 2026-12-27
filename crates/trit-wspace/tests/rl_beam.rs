//! 束搜索 RL 规划器：与贪心退化一致性、重放复核、开销计数与错误路径。

use trit_wspace::learned::rl::{RlConfig, RlPolicy, plan_rl, train_rl};
use trit_wspace::learned::rl_beam::{RlBeamConfig, plan_rl_beam};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit};

struct Rng(u64);

impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed.wrapping_add(0x9E37_79B9_7F4A_7C15) | 1)
    }

    fn next_u64(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
}

fn problem(seed: u64) -> (Net, Oracle) {
    let correct = Net::random(&[2, 2, 1], seed).expect("net");
    let oracle = Oracle::sampled_behavior(&correct, 2, 16, seed ^ 0x9e37_79b9).expect("oracle");
    for attempt in 0..128u64 {
        let mut rng = Rng::new(seed ^ 0x5eed ^ attempt);
        let mut broken = correct.clone();
        let mut coords = Vec::new();
        let mut edits = Vec::new();
        while edits.len() < 2 {
            let layer = (rng.next_u64() as usize) % broken.depth();
            let row = (rng.next_u64() as usize) % broken.layers()[layer].rows();
            let col = (rng.next_u64() as usize) % broken.layers()[layer].cols();
            if coords.contains(&(layer, row, col)) {
                continue;
            }
            coords.push((layer, row, col));
            let current = broken.layers()[layer].trit(row, col).expect("trit");
            let to = if current == Trit::Pos {
                Trit::Neg
            } else {
                Trit::Pos
            };
            edits.push(Edit::SetTrit {
                layer,
                row,
                col,
                to,
            });
        }
        Patch::new(edits).apply(&mut broken).expect("apply");
        if oracle.loss(&broken).expect("loss") > 0 {
            return (broken, oracle);
        }
    }
    panic!("没有找到可观测的两处破坏");
}

fn learned_policy(net: &Net, oracle: &Oracle, seed: u64) -> RlPolicy {
    let config = RlConfig {
        episodes: 80,
        horizon: 2,
        seed,
        ..RlConfig::default()
    };
    train_rl(net, oracle, &config).expect("train").0
}

#[test]
fn beam_one_by_one_matches_greedy() {
    let (net, oracle) = problem(11);
    let policy = learned_policy(&net, &oracle, 7);
    let greedy = plan_rl(&net, &oracle, &policy, 2).expect("greedy");
    let beam = plan_rl_beam(
        &net,
        &oracle,
        &policy,
        &RlBeamConfig {
            horizon: 2,
            beam_width: 1,
            expand: 1,
        },
    )
    .expect("beam");
    assert_eq!(beam.plan, greedy);
    assert_eq!(beam.beam_width, 1);
    assert_eq!(beam.oracle_calls, beam.expanded + 1);
}

#[test]
fn beam_replays_and_never_worse_than_greedy() {
    let (net, oracle) = problem(22);
    let policy = learned_policy(&net, &oracle, 9);
    let before_hash = net.state_hash();
    let greedy = plan_rl(&net, &oracle, &policy, 2).expect("greedy");
    let config = RlBeamConfig {
        horizon: 2,
        beam_width: 4,
        expand: 8,
    };
    let result = plan_rl_beam(&net, &oracle, &policy, &config).expect("beam");
    assert_eq!(net.state_hash(), before_hash);
    assert_eq!(result.beam_width, config.beam_width);
    assert!(result.plan.after_loss <= greedy.after_loss);
    assert!(result.plan.steps.len() <= config.horizon);
    assert!(result.expanded <= config.beam_width * config.expand * config.horizon);
    assert_eq!(result.oracle_calls, result.expanded + 1);
    assert_eq!(result.plan.before_loss, oracle.loss(&net).expect("loss"));

    let mut current = net.clone();
    let mut used = Vec::new();
    for step in &result.plan.steps {
        assert_eq!(step.before_loss, oracle.loss(&current).expect("loss"));
        assert!(!used.contains(&step.edit));
        Patch::new(vec![step.edit.clone()])
            .apply(&mut current)
            .expect("apply");
        assert_eq!(step.after_loss, oracle.loss(&current).expect("loss"));
        used.push(step.edit.clone());
    }
    assert_eq!(result.plan.after_loss, oracle.loss(&current).expect("loss"));
    assert_eq!(result.plan.fixed(), result.plan.after_loss == 0);
}

#[test]
fn beam_rejects_bad_config_and_handles_exact_net() {
    let (net, oracle) = problem(33);
    let policy = learned_policy(&net, &oracle, 5);
    for config in [
        RlBeamConfig {
            horizon: 0,
            beam_width: 1,
            expand: 1,
        },
        RlBeamConfig {
            horizon: 33,
            beam_width: 1,
            expand: 1,
        },
        RlBeamConfig {
            horizon: 2,
            beam_width: 0,
            expand: 1,
        },
        RlBeamConfig {
            horizon: 2,
            beam_width: 65,
            expand: 1,
        },
        RlBeamConfig {
            horizon: 2,
            beam_width: 1,
            expand: 0,
        },
        RlBeamConfig {
            horizon: 2,
            beam_width: 1,
            expand: 257,
        },
    ] {
        assert!(plan_rl_beam(&net, &oracle, &policy, &config).is_err());
    }
    let correct = Net::random(&[2, 2, 1], 44).expect("net");
    let exact = Oracle::sampled_behavior(&correct, 2, 16, 0x9e37_79b9).expect("oracle");
    let result = plan_rl_beam(&correct, &exact, &policy, &RlBeamConfig::default()).expect("beam");
    assert!(result.plan.fixed());
    assert!(result.plan.steps.is_empty());
    assert_eq!(result.expanded, 0);
    assert_eq!(result.oracle_calls, 1);
}
