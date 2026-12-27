//! REINFORCE 多步提议器：库接口、序列复核与 CLI 回归。

use std::fs;
use std::path::PathBuf;
use std::process::{Command, Output};

use serde_json::{Value, json};
use trit_wspace::learned::FEATURE_NAMES;
use trit_wspace::learned::rl::{RL_MAGIC, RL_VERSION, RlConfig, RlPolicy, plan_rl, train_rl};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit, from_wsp, to_wsp, wire};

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

fn temp_dir(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-rl-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("temp dir");
    dir
}

fn run(args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args(args)
        .output()
        .expect("run cli")
}

fn stdout_json(output: &Output) -> Value {
    assert!(
        output.status.success(),
        "stderr: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    serde_json::from_slice(&output.stdout).expect("stdout json")
}

fn same_coord(left: &Edit, right: &Edit) -> bool {
    match (left, right) {
        (
            Edit::SetTrit {
                layer: l1,
                row: r1,
                col: c1,
                ..
            },
            Edit::SetTrit {
                layer: l2,
                row: r2,
                col: c2,
                ..
            },
        ) => l1 == l2 && r1 == r2 && c1 == c2,
        (
            Edit::SetBias {
                layer: l1, row: r1, ..
            },
            Edit::SetBias {
                layer: l2, row: r2, ..
            },
        ) => l1 == l2 && r1 == r2,
        _ => false,
    }
}

#[test]
fn trains_and_replays_multistep_plan() {
    let (broken, oracle) = problem(7);
    let before = oracle.loss(&broken).expect("loss");
    assert!(before > 0);
    let config = RlConfig {
        episodes: 1200,
        horizon: 2,
        lr: 0.12,
        seed: 7,
        ..RlConfig::default()
    };
    let (policy, report) = train_rl(&broken, &oracle, &config).expect("train");
    assert_eq!(policy.bias, 0.0);
    assert_eq!(report.initial_loss, before);
    assert_eq!(report.episodes, config.episodes);
    assert!(report.greedy_before.after_loss >= report.greedy_after.after_loss);
    let value = policy.to_json();
    assert_eq!(RlPolicy::from_json(&value).expect("roundtrip"), policy);
    assert_eq!(value["magic"], RL_MAGIC);
    assert_eq!(value["version"], RL_VERSION);

    let plan = plan_rl(&broken, &oracle, &policy, 2).expect("plan");
    assert!(plan.steps.len() <= 2);
    let mut state = broken.clone();
    let mut previous: Vec<Edit> = Vec::new();
    for step in &plan.steps {
        assert_eq!(oracle.loss(&state).expect("loss"), step.before_loss);
        assert!(!previous.iter().any(|edit| same_coord(edit, &step.edit)));
        Patch::new(vec![step.edit.clone()])
            .apply(&mut state)
            .expect("apply");
        assert_eq!(oracle.loss(&state).expect("loss"), step.after_loss);
        previous.push(step.edit.clone());
    }
    assert_eq!(state, {
        let mut expected = broken.clone();
        Patch::new(plan.edits())
            .apply(&mut expected)
            .expect("apply");
        expected
    });
    assert_eq!(plan.after_loss, oracle.loss(&state).expect("loss"));
    assert_eq!(plan.fixed(), plan.after_loss == 0);
}

#[test]
fn rejects_bad_rl_models_and_configs() {
    let policy = RlPolicy {
        weights: vec![0.0; FEATURE_NAMES.len()],
        bias: 0.0,
        episodes: 1,
        horizon: 1,
        lr: 0.1,
        gamma: 0.9,
        temperature: 1.0,
        entropy: 0.0,
        baseline: 0.0,
    };
    let good = policy.to_json();
    assert!(RlPolicy::from_json(&good).is_ok());
    let mut bad = good.clone();
    bad["magic"] = json!("X");
    assert!(RlPolicy::from_json(&bad).is_err());
    let mut bad = good.clone();
    bad["weights"] = json!([0.0]);
    assert!(RlPolicy::from_json(&bad).is_err());
    let mut bad = good.clone();
    bad["bias"] = json!(f32::NAN);
    assert!(RlPolicy::from_json(&bad).is_err());
    let mut bad = good.clone();
    bad["horizon"] = json!(0);
    assert!(RlPolicy::from_json(&bad).is_err());
    let mut bad_config = RlConfig {
        episodes: 0,
        ..RlConfig::default()
    };
    assert!(
        trit_wspace::learned::rl::train_rl(
            &Net::random(&[2, 2, 1], 1).expect("net"),
            &Oracle::boolean(2, |b| b[0] != b[1]).expect("oracle"),
            &bad_config
        )
        .is_err()
    );
    bad_config = RlConfig {
        temperature: 0.0,
        ..RlConfig::default()
    };
    assert!(
        trit_wspace::learned::rl::train_rl(
            &Net::random(&[2, 2, 1], 1).expect("net"),
            &Oracle::boolean(2, |b| b[0] != b[1]).expect("oracle"),
            &bad_config
        )
        .is_err()
    );
}

#[test]
fn cli_train_then_propose_rl() {
    let dir = temp_dir("cli");
    let (broken, oracle) = problem(11);
    let artifact = dir.join("broken.wsp");
    let oracle_path = dir.join("oracle.json");
    let model = dir.join("rl.json");
    let fixed = dir.join("fixed.wsp");
    fs::write(&artifact, to_wsp(&broken)).expect("wsp");
    fs::write(
        &oracle_path,
        serde_json::to_string_pretty(&wire::oracle_to_value(&oracle)).expect("oracle json"),
    )
    .expect("oracle");

    let report = stdout_json(&run(&[
        "train-rl-proposer",
        artifact.to_str().expect("artifact"),
        "--oracle",
        oracle_path.to_str().expect("oracle"),
        "--out",
        model.to_str().expect("model"),
        "--episodes",
        "120",
        "--horizon",
        "2",
        "--seed",
        "7",
    ]));
    assert_eq!(report["report"]["episodes"], 120);
    assert!(model.exists());

    let report = stdout_json(&run(&[
        "propose-rl",
        artifact.to_str().expect("artifact"),
        "--oracle",
        oracle_path.to_str().expect("oracle"),
        "--model",
        model.to_str().expect("model"),
        "--steps",
        "2",
        "--out",
        fixed.to_str().expect("fixed"),
    ]));
    assert_eq!(report["steps"], 2);
    assert!(report["used_steps"].as_u64().expect("used") <= 2);
    assert!(report["after_loss"].as_u64().expect("after") <= 64);
    let edited = from_wsp(&fs::read_to_string(&fixed).expect("fixed wsp")).expect("parse");
    assert_eq!(
        oracle.loss(&edited).expect("loss"),
        report["after_loss"].as_u64().expect("after") as usize
    );
}
