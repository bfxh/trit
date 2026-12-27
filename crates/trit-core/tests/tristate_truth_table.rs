//! `TriState` / 总线 / 多驱动解析的独立真值表与 witness。
//!
//! 期望值全部逐格手写，不调用被测函数生成期望；`HighZ` 是总线单位元，
//! 但 `resolve_drivers` 对同一车道 ≥2 个非高阻驱动按严格多驱动规则报冲突
//! （即使驱动值相同），与 `TriState::resolve` 的同值兼容规则分开验证。

use trit_core::tristate::{
    LaneConflict, TriState, TriStateBus, TriStateConflict, TriStateDriver, resolve_drivers,
};
use trit_core::value::Ternary;

#[test]
fn tri_state_resolve_truth_table_matches_independent_table() {
    use TriState::{High, HighZ, Low};
    let vals = [Low, High, HighZ];
    // 行 = self，列 = other；None 表示冲突，左右顺序必须原样保留。
    let table: [[Option<TriState>; 3]; 3] = [
        [Some(Low), None, Some(Low)],
        [None, Some(High), Some(High)],
        [Some(Low), Some(High), Some(HighZ)],
    ];
    for (i, &left) in vals.iter().enumerate() {
        for (j, &right) in vals.iter().enumerate() {
            let got = left.resolve(right);
            match table[i][j] {
                Some(expected) => assert_eq!(got, Ok(expected), "resolve({left:?}, {right:?})"),
                None => assert_eq!(
                    got,
                    Err(TriStateConflict { left, right }),
                    "conflict({left:?}, {right:?})"
                ),
            }
        }
    }
}

#[test]
fn tri_state_resolve_all_witnesses_keep_z_identity_and_first_conflict() {
    use TriState::{High, HighZ, Low};
    assert_eq!(TriState::resolve_all(Vec::<TriState>::new()), Ok(HighZ));
    assert_eq!(TriState::resolve_all([HighZ, HighZ, HighZ]), Ok(HighZ));
    assert_eq!(TriState::resolve_all([HighZ, High, HighZ]), Ok(High));
    assert_eq!(TriState::resolve_all([Low, HighZ, Low]), Ok(Low));
    assert_eq!(TriState::resolve_all([High, High, High]), Ok(High));
    assert_eq!(
        TriState::resolve_all([Low, Low, High]),
        Err(TriStateConflict {
            left: Low,
            right: High
        })
    );
    assert_eq!(
        TriState::resolve_all([High, HighZ, Low]),
        Err(TriStateConflict {
            left: High,
            right: Low
        })
    );
}

#[test]
fn tri_state_conversion_tables_keep_z_as_unknown_and_reject_unknown() {
    use TriState::{High, HighZ, Low};
    assert_eq!(Low.to_ternary(), Ternary::False);
    assert_eq!(High.to_ternary(), Ternary::True);
    assert_eq!(HighZ.to_ternary(), Ternary::Unknown);
    assert_eq!(TriState::from_ternary(Ternary::False), Some(Low));
    assert_eq!(TriState::from_ternary(Ternary::True), Some(High));
    assert_eq!(TriState::from_ternary(Ternary::Unknown), None);
}

#[test]
fn tri_state_driver_output_truth_table() {
    use TriState::{High, HighZ, Low};
    for drive in [Low, High, HighZ] {
        assert_eq!(
            TriStateDriver::new(false, drive).output(),
            HighZ,
            "未使能时必须呈高阻：drive={drive:?}"
        );
        assert_eq!(
            TriStateDriver::new(true, drive).output(),
            drive,
            "使能时原样驱动：drive={drive:?}"
        );
    }
}

#[test]
fn resolve_drivers_conflict_rules_match_independent_lane_table() {
    use TriState::{High, HighZ, Low};
    let driver = TriStateDriver::new;

    assert_eq!(resolve_drivers(&[]).unwrap().values, Vec::<TriState>::new());
    assert_eq!(
        resolve_drivers(&[vec![driver(false, Low), driver(false, High)]])
            .unwrap()
            .values,
        vec![HighZ]
    );
    assert_eq!(
        resolve_drivers(&[vec![driver(true, Low), driver(false, High)]])
            .unwrap()
            .values,
        vec![Low]
    );
    assert_eq!(
        resolve_drivers(&[vec![driver(true, HighZ), driver(true, High)]])
            .unwrap()
            .values,
        vec![High]
    );

    // 同一车道两个都使能的 Low 也按严格多驱动规则判冲突，而不是沿用 resolve 的同值兼容。
    assert_eq!(
        resolve_drivers(&[vec![driver(true, Low), driver(true, Low)]]),
        Err(vec![LaneConflict {
            lane: 0,
            drivers: vec![(0, Low), (1, Low)],
        }])
    );

    // 冲突清单保留原始驱动下标，并跳过未使能/高阻驱动。
    assert_eq!(
        resolve_drivers(&[vec![
            driver(false, High),
            driver(true, Low),
            driver(true, High)
        ]]),
        Err(vec![LaneConflict {
            lane: 0,
            drivers: vec![(1, Low), (2, High)],
        }])
    );

    // 一次收集全部冲突车道（升序），而不是首错即停。
    let multi = vec![
        vec![driver(true, High)],
        vec![driver(true, Low), driver(true, High)],
        vec![],
        vec![driver(true, High), driver(true, High)],
    ];
    assert_eq!(
        resolve_drivers(&multi),
        Err(vec![
            LaneConflict {
                lane: 1,
                drivers: vec![(0, Low), (1, High)],
            },
            LaneConflict {
                lane: 3,
                drivers: vec![(0, High), (1, High)],
            },
        ])
    );
}

#[test]
fn tri_state_bus_resolve_checks_width_before_lanes_and_reports_lane_conflict() {
    use TriState::{High, HighZ, Low};
    let resolved = TriStateBus::new(vec![Low, HighZ, High])
        .resolve(&TriStateBus::new(vec![HighZ, High, High]))
        .unwrap();
    assert_eq!(resolved.values, vec![Low, High, High]);
    assert_eq!(
        resolved.to_ternary(),
        vec![Ternary::False, Ternary::True, Ternary::True]
    );

    // 宽度错误先于逐位冲突返回。
    let mismatch = TriStateBus::new(vec![Low, Low])
        .resolve(&TriStateBus::new(vec![High]))
        .unwrap_err();
    assert_eq!(
        mismatch,
        trit_core::tristate::BusError::WidthMismatch { left: 2, right: 1 }
    );

    let conflict = TriStateBus::new(vec![HighZ, Low, HighZ])
        .resolve(&TriStateBus::new(vec![HighZ, High, Low]))
        .unwrap_err();
    assert_eq!(
        conflict,
        trit_core::tristate::BusError::Conflict {
            lane: 1,
            left: Low,
            right: High,
        }
    );
}
