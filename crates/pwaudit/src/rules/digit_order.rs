//! 数字后缀的层序：取自公开口令频次表（zxcvbn `data/passwords.txt`，训练片前 20000 条，
//! 按口令频次加权统计「词干 + 1–2 位数字」的出现次数）。只改枚举顺序、不增删候选，J7 安全。
//!
//! 复现与读数见 `docs/security/PWAUDIT-READINGS.md` §10.13；号码表本身是常量，
//! 哈希落在这份文档里，改表必须同时改文档与测试。

/// 0–9：按训练片加权次数降序（2026-12-15 统计，首次出现次数 1:77399、2:4354、7:1178）。
const D1: [u32; 10] = [1, 2, 7, 5, 3, 6, 9, 8, 4, 0];

/// 10–99：同上（12:3617、69:1634、23:1128 居前，93–98 在训练片里一次没出现）。
const D2: [u32; 90] = [
    12, 69, 23, 11, 22, 13, 99, 24, 14, 45, 66, 32, 25, 21, 15, 17, 10, 16, 18, 19, 26, 27, 33, 34,
    35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59,
    60, 61, 62, 63, 64, 65, 67, 68, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85,
    86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 20, 28, 29, 30, 31,
];

/// 一个块的枚举顺序：0–9 / 10–99 走统计层序，其余区间（3 位以上数字）仍按升序。
pub(crate) fn iter(lo: u32, hi: u32) -> std::vec::IntoIter<u32> {
    let table: &[u32] = if lo == 0 && hi == 10 {
        &D1
    } else if lo == 10 && hi == 100 {
        &D2
    } else {
        return (lo..hi).collect::<Vec<_>>().into_iter();
    };
    table
        .iter()
        .copied()
        .filter(|n| *n >= lo && *n < hi)
        .collect::<Vec<_>>()
        .into_iter()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tables_are_complete_permutations() {
        let mut a = D1;
        a.sort_unstable();
        assert_eq!(a.to_vec(), (0..10).collect::<Vec<_>>());
        let mut b = D2;
        b.sort_unstable();
        assert_eq!(b.to_vec(), (10..100).collect::<Vec<_>>());
    }

    #[test]
    fn digits_follow_the_frequency_layer() {
        let one_digit: Vec<u32> = iter(0, 10).collect();
        assert_eq!(one_digit[0], 1);
        let two: Vec<u32> = iter(10, 100).collect();
        assert_eq!(two.len(), 90);
        assert!(two.iter().position(|n| *n == 12) < two.iter().position(|n| *n == 20));
        assert!(two.iter().position(|n| *n == 12) < two.iter().position(|n| *n == 98));
        // 3 位以上数字不在表里，退回升序。
        assert_eq!(
            iter(100, 105).collect::<Vec<_>>(),
            vec![100, 101, 102, 103, 104]
        );
    }
}
