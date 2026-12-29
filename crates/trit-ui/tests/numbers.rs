use trit_ui::{
    Q16,
    number::{Digits, Error, System::*, pack_word, unpack_into, unpack_word},
};

#[test]
fn known_numerals() {
    for (system, value, text) in [
        (Base(16), -255, "-FF"),
        (Base(36), 1295, "ZZ"),
        (Balanced, 8, "+0-"),
        (Balanced, -2, "-+"),
        (Negative(-2), -13, "110111"),
        (Negative(-3), -5, "21"),
        (Negative(-37), 38, "1:36:1"),
        (Mixed(&[24, 60, 60]), 3661, "01:01:01"),
        (Mixed(&[24, 60, 60]), 86400, "01:00:00:00"),
        (Factoradic, 463, "341010"),
        (Zeckendorf, 100, "1000010100"),
        (Bijective(3), 12, "33"),
        (Bijective(3), 13, "111"),
    ] {
        assert_eq!(system.format(value).unwrap(), text);
        assert_eq!(system.parse(text), Ok(value));
    }
    assert_eq!(
        Balanced.digits(-2).unwrap(),
        Digits {
            negative: false,
            values: vec![-1, 1]
        }
    );
    assert_eq!(Base(16).parse("bad"), Ok(2989));
}

#[test]
fn exact_round_trip_all_signs_and_extremes() {
    let mut systems = vec![
        Balanced,
        Factoradic,
        Zeckendorf,
        Mixed(&[24, 60, 60]),
        Mixed(&[u32::MAX, 3, 17]),
        Negative(i32::MIN),
        Negative(-65537),
        Negative(-37),
    ];
    systems.extend((2..=36).map(Base));
    systems.extend((2..=36).map(|b| Negative(-b)));
    systems.extend((2..=35).map(Bijective));
    let mut seed = 0x5b22_964b_e53e_6a31_35c8_e763_4d2a_9911u128;
    let random = (0..192).map(|_| {
        seed ^= seed << 23;
        seed ^= seed >> 17;
        seed ^= seed << 26;
        seed as i128
    });
    for n in [i128::MIN, i128::MIN + 1, i128::MAX - 1, i128::MAX, -1, 0, 1]
        .into_iter()
        .chain(random)
    {
        for &system in &systems {
            let ds = system.digits(n).unwrap();
            assert_eq!(system.from_digits(&ds), Ok(n), "{system:?} {ds:?}");
            let text = system.format(n).unwrap();
            assert_eq!(system.parse(&text), Ok(n), "{system:?} {text}");
        }
    }
}

#[test]
fn malformed_and_out_of_range() {
    for s in [
        Negative(-1),
        Base(1),
        Base(37),
        Bijective(36),
        Mixed(&[]),
        Mixed(&[1, 3]),
    ] {
        assert_eq!(s.format(1), Err(Error::Radix));
        assert_eq!(s.parse("0"), Err(Error::Radix));
    }
    for (sys, text) in [
        (Negative(-2), "-1"),
        (Base(2), "12"),
        (Base(10), "--1"),
        (Balanced, "1"),
        (Factoradic, "11"),
        (Zeckendorf, "110"),
        (Bijective(3), "10"),
        (Mixed(&[24, 60, 60]), "24:00:00"),
        (Mixed(&[60, 60]), "3:60"),
        (Negative(-99), "3::1"),
        (Negative(-99), "1:99"),
    ] {
        assert_eq!(sys.parse(text), Err(Error::Digit));
    }
    assert_eq!(
        Balanced.from_digits(&Digits {
            negative: true,
            values: vec![1]
        }),
        Err(Error::Sign)
    );
    assert_eq!(Base(10).parse(""), Err(Error::Empty));
    assert_eq!(
        Base(10).parse("170141183460469231731687303715884105728"),
        Err(Error::Overflow)
    );
    assert_eq!(
        Base(10).parse("-170141183460469231731687303715884105729"),
        Err(Error::Overflow)
    );
    for sys in [
        Balanced,
        Negative(-2),
        Factoradic,
        Zeckendorf,
        Bijective(6),
        Mixed(&[12, 3]),
    ] {
        let mut ds = sys.digits(i128::MAX).unwrap();
        ds.values.extend([0; 4]);
        if sys == Bijective(6) {
            ds.values.fill(6);
        }
        assert_eq!(sys.from_digits(&ds), Err(Error::Overflow), "{sys:?}");
    }
}

#[test]
fn fixed_rounding_and_carry() {
    assert_eq!(Q16(98304).format(2, 4).unwrap(), "1.1000");
    assert_eq!(Q16(-32768).format(3, 3).unwrap(), "-0.112");
    assert_eq!(Q16(-32768).format(10, 0).unwrap(), "-1");
    assert_eq!(Q16(65535).format(10, 3).unwrap(), "1.000");
    assert_eq!(Q16(-1).format(10, 2).unwrap(), "0.00");
    assert_eq!(Q16::parse(10, "-0.00000762939453125"), Ok(Q16(-1)));
    assert_eq!(
        Q16::parse(10, "0.00000762939453124999999999999999999999999"),
        Ok(Q16(0))
    );
    assert_eq!(Q16::parse(2, "0.00000000000000001"), Ok(Q16(1)));
    assert_eq!(Q16::parse(16, "7FFF.FFFF"), Ok(Q16(i32::MAX)));
    assert_eq!(Q16::parse(16, "-8000.0000"), Ok(Q16(i32::MIN)));
    assert_eq!(Q16::parse(10, "32768"), Err(Error::Overflow));
    assert_eq!(Q16::parse(10, "-32768.1"), Err(Error::Overflow));
    for bad in ["", "1.", ".5", "-", "--1", "1.2.3", "0.x"] {
        assert!(Q16::parse(10, bad).is_err());
    }
    assert_eq!(Q16(0).format(37, 3), Err(Error::Radix));
    assert_eq!(Q16(0).format(3, usize::MAX), Err(Error::Overflow));
}

#[test]
fn fixed_error_bound_against_exact_rationals() {
    for base in 2..=36 {
        for raw in [
            i32::MIN,
            -135797,
            -1023,
            0,
            1,
            2,
            32768,
            65535,
            4837521,
            i32::MAX,
        ] {
            let q = Q16(raw);
            assert_eq!(Q16::parse(base, &q.format(base, 17).unwrap()), Ok(q));
            for places in 0..=9 {
                let denom = i128::from(base).pow(places);
                let text = q.format(base, places as usize).unwrap();
                let numerator = Base(base).parse(&text.replace('.', "")).unwrap();
                let delta = numerator * 65536 - i128::from(raw) * denom;
                assert!(delta.abs() * 2 <= 65536);
                match Q16::parse(base, &text) {
                    Ok(round) => {
                        let err = i128::from(round.0) * denom - numerator * 65536;
                        assert!(err.abs() * 2 <= denom);
                    }
                    Err(e) => {
                        assert_eq!(e, Error::Overflow);
                        assert_eq!(raw, i32::MAX);
                    }
                }
            }
        }
    }
}

#[test]
fn fixed_resolution_threshold() {
    // 对应 UiFixed.insufficient_places 与 fixed_roundtrip。
    let short = Q16(1).format(2, 14).unwrap();
    assert_eq!(Q16::parse(2, &short), Ok(Q16(0)));
    for raw in -32768..32768 {
        for (base, places) in [(2, 16), (16, 4), (3, 11)] {
            let text = Q16(raw).format(base, places).unwrap();
            assert_eq!(Q16::parse(base, &text), Ok(Q16(raw)), "{base} {text}");
        }
    }
    let long = Q16(i32::MAX).format(3, 4096).unwrap();
    assert_eq!(Q16::parse(3, &long), Ok(Q16(i32::MAX)));
    assert_eq!(Q16(0).format(3, 4097), Err(Error::Overflow));
}

#[test]
fn mixed_word_capacity_and_residue() {
    assert_eq!(pack_word(&[255; 4], &[256; 4]), Ok(u32::MAX));
    assert_eq!(unpack_word(u32::MAX, [65536; 2]), Ok([65535; 2]));
    assert_eq!(pack_word(&[59, 59, 23], &[60, 60, 24]), Ok(86399));
    for n in 0..86400 {
        let ds = unpack_word(n, [60, 60, 24]).unwrap();
        assert_eq!(ds, [n % 60, n / 60 % 60, n / 3600]);
        assert_eq!(pack_word(&ds, &[60, 60, 24]), Ok(n));
    }
    assert_eq!(pack_word(&[3, 2], &[3, 4]), Err(Error::Digit));
    assert_eq!(pack_word(&[0; 3], &[65536, 65536, 2]), Err(Error::Overflow));
    assert_eq!(pack_word(&[1], &[2, 2]), Err(Error::Shape));
    assert_eq!(unpack_word(0, [1]), Err(Error::Radix));
    let mut buf = [8; 3];
    assert_eq!(
        unpack_into(86400, &[60, 60, 24], &mut buf),
        Err(Error::Shape)
    );
    assert_eq!(buf, [8; 3]);
}
