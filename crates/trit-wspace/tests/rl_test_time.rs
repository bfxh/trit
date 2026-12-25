//! 逐任务测试时训练 + 束搜索：与独立 `train_rl` 后接 `plan_rl_beam` 一致、错误路径与不修改网络。

use trit_wspace::learned::rl::{RlConfig, train_rl};
use trit_wspace::learned::rl_beam::{RlBeamConfig, plan_rl_beam};
use trit_wspace::learned::rl_test_time::train_and_plan_rl_beam;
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

fn config() -> RlConfig {
    RlConfig {
        episodes: 40,
        horizon: 2,
        seed: 7,
        ..RlConfig::default()
    }
}

fn beam() -> RlBeamConfig {
    RlBeamConfig {
        horizon: 2,
        beam_width: 4,
        expand: 8,
    }
}

#[test]
fn test_time_plan_equals_train_then_beam() {
    let (net, oracle) = problem(11);
    let before = net.state_hash();
    let (policy, report, plan) =
        train_and_plan_rl_beam(&net, &oracle, &config(), &beam()).expect("test-time");
    let (expected_policy, expected_report) = train_rl(&net, &oracle, &config()).expect("train");
    let expected_plan = plan_rl_beam(&net, &oracle, &expected_policy, &beam()).expect("beam");
    assert_eq!(net.state_hash(), before);
    assert_eq!(policy, expected_policy);
    assert_eq!(report, expected_report);
    assert_eq!(plan, expected_plan);
    assert_eq!(policy.episodes, 40);
    assert_eq!(policy.horizon, 2);
    assert_eq!(plan.beam_width, 4);
    assert_eq!(plan.oracle_calls, plan.expanded + 1);
    assert!(plan.plan.after_loss <= report.greedy_after.after_loss);
}

#[test]
fn test_time_rejects_bad_configs() {
    let (net, oracle) = problem(22);
    let base_beam = beam();
    for broken_beam in [
        RlBeamConfig {
            horizon: 0,
            ..base_beam.clone()
        },
        RlBeamConfig {
            beam_width: 0,
            ..base_beam.clone()
        },
        RlBeamConfig {
            expand: 257,
            ..base_beam.clone()
        },
    ] {
        assert!(train_and_plan_rl_beam(&net, &oracle, &config(), &broken_beam).is_err());
    }
    let mut bad_train = config();
    bad_train.episodes = 0;
    assert!(train_and_plan_rl_beam(&net, &oracle, &bad_train, &base_beam).is_err());
}

#[test]
fn test_time_handles_exact_net_and_short_horizon() {
    let correct = Net::random(&[2, 2, 1], 44).expect("net");
    let exact = Oracle::sampled_behavior(&correct, 2, 16, 0x9e37_79b9).expect("oracle");
    assert!(train_and_plan_rl_beam(&correct, &exact, &config(), &beam()).is_err());

    let (net, oracle) = problem(33);
    let short_beam = RlBeamConfig {
        horizon: 1,
        beam_width: 1,
        expand: 1,
    };
    let (_, report, plan) =
        train_and_plan_rl_beam(&net, &oracle, &config(), &short_beam).expect("short beam");
    assert!(plan.plan.steps.len() <= 1);
    assert!(plan.expanded <= short_beam.beam_width * short_beam.expand);
    assert_eq!(plan.oracle_calls, plan.expanded + 1);
    assert!(plan.plan.after_loss <= report.greedy_before.after_loss);
}
