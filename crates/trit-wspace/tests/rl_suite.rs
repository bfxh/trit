//! 跨任务 RL 提议器：共享策略训练、held-out 评测一致性与错误路径回归。

use trit_wspace::learned::rl::{RlConfig, RlPolicy, plan_rl};
use trit_wspace::learned::rl_suite::{RlTask, evaluate_rl_tasks, train_rl_suite};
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

fn task(name: &str, seed: u64) -> RlTask {
    let (net, oracle) = problem(seed);
    RlTask::new(name, net, oracle)
}

fn config(episodes: usize, seed: u64) -> RlConfig {
    RlConfig {
        episodes,
        horizon: 2,
        seed,
        ..RlConfig::default()
    }
}

#[test]
fn suite_train_is_deterministic_and_evaluates_heldout() {
    let train = vec![task("a", 11), task("b", 22)];
    let heldout = vec![task("held", 33)];
    let cfg = config(120, 7);
    let (left_policy, left_report) = train_rl_suite(&train, &cfg).expect("train left");
    let (right_policy, right_report) = train_rl_suite(&train, &cfg).expect("train right");
    assert_eq!(left_policy, right_policy);
    assert_eq!(left_report, right_report);
    assert_eq!(left_report.tasks, 2);
    assert_eq!(left_report.episodes, 120);
    assert_eq!(left_report.train.len(), 2);
    assert!(left_report.mean_steps <= cfg.horizon as f32);
    let json = left_report.to_json();
    assert_eq!(json["train"]["fixed"], left_report.train_fixed);
    assert!(
        json["success_rate"]
            .as_f64()
            .is_some_and(|rate| (0.0..=1.0).contains(&rate))
    );
    let decoded = RlPolicy::from_json(&left_policy.to_json()).expect("policy roundtrip");
    assert_eq!(decoded, left_policy);

    let before_hash = heldout[0].net.state_hash();
    let evals = evaluate_rl_tasks(&heldout, &left_policy, cfg.horizon).expect("heldout");
    assert_eq!(heldout[0].net.state_hash(), before_hash);
    assert_eq!(evals.len(), 1);
    assert_eq!(evals[0].name, "held");
    let plan = plan_rl(
        &heldout[0].net,
        &heldout[0].oracle,
        &left_policy,
        cfg.horizon,
    )
    .expect("plan");
    assert_eq!(
        evals[0].initial_loss,
        heldout[0].oracle.loss(&heldout[0].net).expect("loss")
    );
    assert_eq!(evals[0].after_loss, plan.after_loss);
    assert_eq!(evals[0].fixed, plan.fixed());
    assert_eq!(evals[0].steps, plan.steps.len());
    assert_eq!(evals[0].to_json()["after_loss"], plan.after_loss);
}

#[test]
fn suite_rejects_bad_inputs() {
    let good = vec![task("a", 11)];
    let cfg = config(10, 7);
    assert!(train_rl_suite(&[], &cfg).is_err());
    assert!(train_rl_suite(&good, &config(0, 7)).is_err());
    let policy = RlPolicy {
        weights: vec![0.0; 16],
        bias: 0.0,
        episodes: 1,
        horizon: 2,
        lr: 0.1,
        gamma: 0.9,
        temperature: 1.0,
        entropy: 0.0,
        baseline: 0.0,
    };
    assert!(evaluate_rl_tasks(&[], &policy, 2).is_err());
    assert!(evaluate_rl_tasks(&good, &policy, 0).is_err());

    let correct = Net::random(&[2, 2, 1], 5).expect("net");
    let oracle = Oracle::sampled_behavior(&correct, 2, 16, 0x9e37_79b9).expect("oracle");
    let exact = vec![RlTask::new("exact", correct, oracle)];
    assert!(train_rl_suite(&exact, &cfg).is_err());
}
