use super::*;
use crate::sim::{STEPS, build_dataset};

#[test]
fn ood_dataset_keeps_train_stats_and_has_four_new_groups() {
    for system in [
        System::Sir,
        System::Oscillator,
        System::Lorenz,
        System::Duffing,
    ] {
        let id = build_dataset(system);
        let ood = build_ood_dataset(system);
        assert_eq!(ood.train.len(), id.train.len());
        assert_eq!(ood.val.len(), id.val.len());
        assert_eq!(ood.test.len(), TEST_TRAJ * (STEPS - 2));
        assert_eq!(ood.mean, id.mean);
        assert_eq!(ood.std, id.std);
        let groups: std::collections::BTreeSet<_> = ood.test.iter().map(|s| s.group).collect();
        assert_eq!(groups.len(), TEST_TRAJ);
        assert!(groups.iter().all(|&g| g >= 10_000));
        assert!(
            ood.test
                .iter()
                .all(|s| s.x_norm.iter().all(|v| v.is_finite()))
        );
    }
    let ood_sir = build_ood_dataset(System::Sir);
    assert!(ood_sir.test.iter().take(5).all(|s| s.x[1] > 0.2));
}
