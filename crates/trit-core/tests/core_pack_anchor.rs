//! `trit-core::pack` 5-trit/byte 线格式的代码级锚点：把真实 Rust 路径与
//! `CorePackSpec` 中的长度、字节范围、尾部 padding 与 `Packed5Vec` 模型对拍。

use trit_core::pack::{
    PackError, Packed5, Packed5Vec, dual_rail_bytes, pack, pack_into, unpack, unpack_canonical,
    unpack_into,
};
use trit_core::value::Ternary::{False, True, Unknown};

#[test]
fn core_pack_wire_contract_refines_model() {
    let ragged = [True, False, Unknown];
    assert_eq!(pack(&ragged), vec![11]);
    assert_eq!(unpack(&[11], 3).unwrap(), ragged);

    let all_true = [True; 5];
    assert_eq!(pack(&all_true), vec![242]);
    assert_eq!(unpack(&[242], 5).unwrap(), all_true);

    assert_eq!(pack(&[True, True]), vec![8]);
    assert_eq!(pack(&[]), Vec::<u8>::new());
    assert_eq!(unpack(&[], 0).unwrap(), Vec::new());

    let mut out = [0u8; 1];
    pack_into(&ragged, &mut out).unwrap();
    assert_eq!(out, [11]);
    assert_eq!(
        pack_into(&all_true, &mut []),
        Err(PackError::WrongByteCount {
            expected: 1,
            actual: 0,
        })
    );

    let mut decoded = [False; 3];
    unpack_into(&[11], 3, &mut decoded).unwrap();
    assert_eq!(decoded, ragged);
    assert_eq!(
        unpack_into(&[11], 6, &mut [False; 6]),
        Err(PackError::Length {
            expected: 6,
            available: 5,
        })
    );
    assert_eq!(
        unpack_into(&[11], 1, &mut []),
        Err(PackError::Length {
            expected: 1,
            available: 0,
        })
    );
    assert_eq!(unpack(&[243], 1), Err(PackError::InvalidByte(243)));

    assert_eq!(dual_rail_bytes(0), 0);
    assert_eq!(dual_rail_bytes(4), 1);
    assert_eq!(dual_rail_bytes(5), 2);
}

#[test]
fn core_pack_canonical_rejects_noncanonical_tail() {
    assert_eq!(unpack_canonical(&[2], 1).unwrap(), vec![True]);
    assert_eq!(
        unpack_canonical(&[3], 1),
        Err(PackError::NonCanonicalPadding(3))
    );
    assert_eq!(
        unpack_canonical(&[2], 6),
        Err(PackError::WrongByteCount {
            expected: 2,
            actual: 1,
        })
    );
    assert_eq!(
        unpack_canonical(&[243], 5),
        Err(PackError::InvalidByte(243))
    );

    assert_eq!(Packed5::try_new(242).unwrap().as_byte(), 242);
    assert_eq!(Packed5::try_new(243), Err(PackError::InvalidByte(243)));
    assert_eq!(
        Packed5::from_digits([True, False, Unknown, False, False]).as_byte(),
        11
    );
    assert_eq!(
        Packed5Vec::try_from_bytes(vec![3], 1),
        Err(PackError::NonCanonicalPadding(3))
    );
}

#[test]
fn core_pack_packed5vec_matches_wire_model() {
    let values = [True, False, Unknown];
    let vec = Packed5Vec::from_trits(&values);
    assert_eq!(vec.len(), 3);
    assert!(!vec.is_empty());
    assert_eq!(vec.as_bytes(), &[11]);
    assert_eq!(vec.get(0), Some(True));
    assert_eq!(vec.get(1), Some(False));
    assert_eq!(vec.get(2), Some(Unknown));
    assert_eq!(vec.get(3), None);
    assert_eq!(vec.unpack(), values);
    assert!(Packed5Vec::from_trits(&[]).is_empty());

    let packed = Packed5::try_new(11).unwrap();
    assert_eq!(packed.unpack(), [True, False, Unknown, False, False]);
    for (i, expected) in [True, False, Unknown, False, False].into_iter().enumerate() {
        assert_eq!(packed.digit(i), expected);
    }
    assert_eq!(Packed5::from_digits([True; 5]).as_byte(), 242);
}
