//! `trit-core::tristate` 的代码级锚点：把 Rust `TriState` / `resolve_all` /
//! `TriStateDriver::output` / `resolve_drivers` / `TriStateBus::resolve` 与
//! `TriStateSpec` / `TriStateRefines` 的模型对拍。

use trit_core::tristate::{
    BusError, LaneConflict, TriState, TriStateBus, TriStateConflict, TriStateDriver,
    resolve_drivers,
};
use trit_core::value::Ternary;

fn model_resolve(a: TriState, b: TriState) -> Result<TriState, TriStateConflict> {
    if a == TriState::HighZ || b == TriState::HighZ {
        return Ok(if a == TriState::HighZ { b } else { a });
    }
    if a == b {
        Ok(a)
    } else {
        Err(TriStateConflict { left: a, right: b })
    }
}

fn model_resolve_all(values: &[TriState]) -> Result<TriState, TriStateConflict> {
    let mut resolved = TriState::HighZ;
    for &value in values {
        resolved = model_resolve(resolved, value)?;
    }
    Ok(resolved)
}

fn all_seqs(len: usize) -> Vec<Vec<TriState>> {
    let mut out = vec![Vec::new()];
    for _ in 0..len {
        let mut next = Vec::with_capacity(out.len() * TriState::ALL.len());
        for prefix in &out {
            for &value in &TriState::ALL {
                let mut seq = prefix.clone();
                seq.push(value);
                next.push(seq);
            }
        }
        out = next;
    }
    out
}

#[test]
fn core_tristate_resolve_and_conversion_refine_model() {
    for a in TriState::ALL {
        for b in TriState::ALL {
            assert_eq!(a.resolve(b), model_resolve(a, b), "{a:?} resolve {b:?}");
        }
        assert_eq!(TriState::from_char(a.as_char()), Some(a));
        assert_eq!(
            TriState::from_ternary(a.to_ternary()),
            if a == TriState::HighZ { None } else { Some(a) }
        );
    }

    for len in 0..=4 {
        for values in all_seqs(len) {
            assert_eq!(
                TriState::resolve_all(values.iter().copied()),
                model_resolve_all(&values),
                "resolve_all {values:?}"
            );
        }
    }

    assert_eq!(TriState::Low.as_char(), '0');
    assert_eq!(TriState::High.as_char(), '1');
    assert_eq!(TriState::HighZ.as_char(), 'Z');
    assert_eq!(TriState::from_char('0'), Some(TriState::Low));
    assert_eq!(TriState::from_char('1'), Some(TriState::High));
    assert_eq!(TriState::from_char('Z'), Some(TriState::HighZ));
    assert_eq!(TriState::from_char('z'), Some(TriState::HighZ));
    assert_eq!(TriState::from_char('x'), None);
    assert_eq!(TriState::Low.to_ternary(), Ternary::False);
    assert_eq!(TriState::High.to_ternary(), Ternary::True);
    assert_eq!(TriState::HighZ.to_ternary(), Ternary::Unknown);
    assert_eq!(TriState::from_ternary(Ternary::False), Some(TriState::Low));
    assert_eq!(TriState::from_ternary(Ternary::True), Some(TriState::High));
    assert_eq!(TriState::from_ternary(Ternary::Unknown), None);
}

fn model_driver_output(driver: TriStateDriver) -> TriState {
    if driver.enable {
        driver.drive
    } else {
        TriState::HighZ
    }
}

fn model_resolve_drivers(
    drivers: &[Vec<TriStateDriver>],
) -> Result<TriStateBus, Vec<LaneConflict>> {
    let mut out = Vec::with_capacity(drivers.len());
    let mut conflicts = Vec::new();
    for (lane, lane_drivers) in drivers.iter().enumerate() {
        let active: Vec<(usize, TriState)> = lane_drivers
            .iter()
            .enumerate()
            .map(|(index, driver)| (index, model_driver_output(*driver)))
            .filter(|(_, value)| *value != TriState::HighZ)
            .collect();
        match active.len() {
            0 => out.push(TriState::HighZ),
            1 => out.push(active[0].1),
            _ => {
                conflicts.push(LaneConflict {
                    lane,
                    drivers: active,
                });
                out.push(TriState::HighZ);
            }
        }
    }
    if conflicts.is_empty() {
        Ok(TriStateBus::new(out))
    } else {
        Err(conflicts)
    }
}

fn all_drivers() -> Vec<TriStateDriver> {
    let mut out = Vec::new();
    for enable in [false, true] {
        for drive in TriState::ALL {
            out.push(TriStateDriver::new(enable, drive));
        }
    }
    out
}

fn all_driver_lanes(max_drivers: usize) -> Vec<Vec<TriStateDriver>> {
    let drivers = all_drivers();
    let mut out = vec![Vec::new()];
    let mut layer = vec![Vec::new()];
    for _ in 0..max_drivers {
        let mut next = Vec::new();
        for prefix in &layer {
            for &driver in &drivers {
                let mut lane = prefix.clone();
                lane.push(driver);
                next.push(lane);
            }
        }
        out.extend(next.iter().cloned());
        layer = next;
    }
    out
}

#[test]
fn core_tristate_drivers_refine_model() {
    for enable in [false, true] {
        for drive in TriState::ALL {
            let driver = TriStateDriver::new(enable, drive);
            assert_eq!(driver.output(), model_driver_output(driver), "{driver:?}");
        }
    }

    let mut cases: Vec<Vec<Vec<TriStateDriver>>> = vec![Vec::new()];
    for lane in all_driver_lanes(3) {
        cases.push(vec![lane]);
    }
    cases.push(vec![vec![
        TriStateDriver::new(true, TriState::Low),
        TriStateDriver::new(true, TriState::Low),
    ]]);
    cases.push(vec![
        vec![TriStateDriver::new(false, TriState::High)],
        vec![
            TriStateDriver::new(true, TriState::High),
            TriStateDriver::new(true, TriState::Low),
        ],
        vec![
            TriStateDriver::new(false, TriState::Low),
            TriStateDriver::new(true, TriState::Low),
            TriStateDriver::new(false, TriState::High),
        ],
    ]);
    cases.push(vec![
        vec![
            TriStateDriver::new(true, TriState::High),
            TriStateDriver::new(true, TriState::High),
        ],
        vec![TriStateDriver::new(true, TriState::Low)],
        vec![TriStateDriver::new(true, TriState::HighZ)],
    ]);
    cases.push(vec![
        vec![],
        vec![TriStateDriver::new(false, TriState::High)],
        vec![
            TriStateDriver::new(false, TriState::Low),
            TriStateDriver::new(true, TriState::High),
        ],
    ]);

    for case in cases {
        assert_eq!(
            resolve_drivers(&case),
            model_resolve_drivers(&case),
            "drivers {case:?}"
        );
    }

    let one = vec![vec![TriStateDriver::new(false, TriState::Low)]];
    assert_eq!(resolve_drivers(&one).unwrap().values, vec![TriState::HighZ]);
}

fn model_bus_resolve(left: &[TriState], right: &[TriState]) -> Result<Vec<TriState>, BusError> {
    if left.len() != right.len() {
        return Err(BusError::WidthMismatch {
            left: left.len(),
            right: right.len(),
        });
    }
    let mut out = Vec::with_capacity(left.len());
    for (lane, (&a, &b)) in left.iter().zip(right).enumerate() {
        match model_resolve(a, b) {
            Ok(value) => out.push(value),
            Err(conflict) => {
                return Err(BusError::Conflict {
                    lane,
                    left: conflict.left,
                    right: conflict.right,
                });
            }
        }
    }
    Ok(out)
}

#[test]
fn core_tristate_bus_resolve_refines_model() {
    for len in 0..=3 {
        let seqs = all_seqs(len);
        for left in &seqs {
            for right in &seqs {
                let got = TriStateBus::new(left.clone())
                    .resolve(&TriStateBus::new(right.clone()))
                    .map(|bus| bus.values);
                assert_eq!(
                    got,
                    model_bus_resolve(left, right),
                    "left={left:?} right={right:?}"
                );
            }
            for other_len in 0..=3 {
                if other_len == len {
                    continue;
                }
                let other = vec![TriState::HighZ; other_len];
                let got = TriStateBus::new(left.clone()).resolve(&TriStateBus::new(other));
                assert_eq!(
                    got,
                    Err(BusError::WidthMismatch {
                        left: len,
                        right: other_len,
                    }),
                    "width left={} right={other_len}",
                    left.len()
                );
            }
        }
    }

    let bus = TriStateBus::new(vec![TriState::Low, TriState::HighZ, TriState::High]);
    assert_eq!(bus.width(), 3);
    assert_eq!(bus.get(0), Some(TriState::Low));
    assert_eq!(bus.get(3), None);
    assert_eq!(
        bus.to_ternary(),
        vec![Ternary::False, Ternary::Unknown, Ternary::True]
    );
    assert_eq!(
        TriStateBus::filled(2, TriState::HighZ).values,
        vec![TriState::HighZ, TriState::HighZ]
    );

    let conflict = TriStateBus::new(vec![TriState::HighZ, TriState::Low, TriState::Low])
        .resolve(&TriStateBus::new(vec![
            TriState::High,
            TriState::High,
            TriState::High,
        ]))
        .unwrap_err();
    assert_eq!(
        conflict,
        BusError::Conflict {
            lane: 1,
            left: TriState::Low,
            right: TriState::High,
        }
    );
}
