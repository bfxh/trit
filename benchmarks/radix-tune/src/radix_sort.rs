//! LSD 基数排序（u32，每趟 `bits` 位）。只给基准用的最小实现，不追求库级通用性。

/// 对 `work` 原地按 LSD 稳定排序，`scratch` 作为等长第二缓冲区；返回 pass 数。
///
/// 两缓冲区都在调用方复用，`counts` 需至少 `1 << bits` 长（元素为计数/偏移）。
/// 每趟从低到高取 `width = min(bits, 32 - shift)` 位，计数数组截到 `1 << width`。
pub fn sort_u32(
    work: &mut Vec<u32>,
    scratch: &mut Vec<u32>,
    bits: u32,
    counts: &mut [u32],
) -> usize {
    let n = work.len();
    scratch.resize(n, 0);
    let mut src = std::mem::take(work);
    let mut dst = std::mem::take(scratch);
    let mut shift = 0u32;
    let mut passes = 0usize;
    while shift < 32 {
        let width = bits.min(32 - shift);
        let radix = 1usize << width;
        let mask = (radix as u32) - 1;
        let cnt = &mut counts[..radix];
        cnt.fill(0);
        for &key in &src {
            let digit = ((key >> shift) & mask) as usize;
            cnt[digit] += 1;
        }
        let mut sum = 0u32;
        for slot in cnt.iter_mut() {
            let count = *slot;
            *slot = sum;
            sum += count;
        }
        for &key in &src {
            let digit = ((key >> shift) & mask) as usize;
            let pos = cnt[digit] as usize;
            dst[pos] = key;
            cnt[digit] += 1;
        }
        std::mem::swap(&mut src, &mut dst);
        shift += bits;
        passes += 1;
    }
    *work = src;
    *scratch = dst;
    passes
}

/// 一套位宽一共要走多少趟。
pub fn pass_count(bits: u32) -> usize {
    (32usize).div_ceil(bits as usize)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sorted_reference(input: &[u32]) -> Vec<u32> {
        let mut expected = input.to_vec();
        expected.sort_unstable();
        expected
    }

    #[test]
    fn agrees_with_sort_unstable_on_edge_shapes() {
        let cases: Vec<Vec<u32>> = vec![
            vec![],
            vec![0],
            vec![u32::MAX],
            vec![1, 1, 1, 1, 1],
            vec![5, 4, 3, 2, 1],
            vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
            vec![0x8000_0000, 0x7fff_ffff, 0xffff_ffff, 0, 0x0001_0000],
            (0..257).map(|i| (i * 2654435761u32) ^ (i << 17)).collect(),
        ];
        let mut counts = vec![0u32; 1 << 16];
        let mut work = Vec::new();
        let mut scratch = Vec::new();
        for bits in 1..=16u32 {
            for input in &cases {
                work.clear();
                work.extend_from_slice(input);
                let passes = sort_u32(&mut work, &mut scratch, bits, &mut counts);
                assert_eq!(passes, pass_count(bits));
                assert_eq!(work, sorted_reference(input), "bits={bits}");
            }
        }
    }

    #[test]
    fn handles_empty_input_without_touching_scratch() {
        let mut counts = vec![0u32; 1 << 4];
        let mut work: Vec<u32> = Vec::new();
        let mut scratch = vec![7u32; 3];
        let passes = sort_u32(&mut work, &mut scratch, 4, &mut counts);
        assert_eq!(passes, 8);
        assert!(work.is_empty());
        assert!(scratch.is_empty());
    }
}
