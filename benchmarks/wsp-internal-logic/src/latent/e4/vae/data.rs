//! 随机隐空间 toy 的数据定义：16 个条件 × 8 个模式，输出 7 个二值位。
//!
//! 前 4 位是条件向量的循环移位/整体取反，后 3 位是模式签名。签名保证同一
//! 条件下 8 个目标的输出编码互不相同；解码器必须同时使用条件 `c` 与隐变量
//! 编码的模式才能复现目标，因而可用于检验隐变量是否被因果使用。

pub(super) const BITS: usize = 4;
pub(super) const CONDITIONS: usize = 1 << BITS;
pub(super) const MODES: usize = 8;
pub(super) const OUTPUTS: usize = 7;

/// 4 fold 互补留出划分，与 E4.4 规模实验保持一致。
pub(super) const FOLDS: [[usize; 4]; 4] =
    [[0, 15, 1, 14], [2, 13, 3, 12], [4, 11, 5, 10], [6, 9, 7, 8]];
pub(super) const SEEDS: usize = 4;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Variant {
    Cvae,
    CvaeBilinear,
    Ae,
    AeBilinear,
    DeadZ,
}

impl Variant {
    pub(super) fn name(self) -> &'static str {
        match self {
            Self::Cvae => "cvae-concat",
            Self::CvaeBilinear => "cvae-bilinear",
            Self::Ae => "ae-concat",
            Self::AeBilinear => "ae-bilinear",
            Self::DeadZ => "dead-z",
        }
    }

    pub(super) fn uses_encoder(self) -> bool {
        self != Self::DeadZ
    }

    pub(super) fn uses_kl(self) -> bool {
        matches!(self, Self::Cvae | Self::CvaeBilinear)
    }

    pub(super) fn stochastic(self) -> bool {
        matches!(self, Self::Cvae | Self::CvaeBilinear)
    }

    pub(super) fn bilinear(self) -> bool {
        matches!(self, Self::CvaeBilinear | Self::AeBilinear)
    }
}

pub(super) fn condition(index: usize) -> [f32; BITS] {
    let mut out = [0.0f32; BITS];
    for (bit, value) in out.iter_mut().enumerate() {
        *value = if (index >> bit) & 1 == 1 { 1.0 } else { -1.0 };
    }
    out
}

pub(super) fn target(c_index: usize, mode: usize) -> [f32; OUTPUTS] {
    let c = condition(c_index);
    let shift = mode & 3;
    let flip = if mode & 4 == 0 { 1.0 } else { -1.0 };
    let mut out = [0.0f32; OUTPUTS];
    for (k, value) in out[..BITS].iter_mut().enumerate() {
        *value = flip * c[(k + shift) % BITS];
    }
    for (k, value) in out[BITS..].iter_mut().enumerate() {
        *value = if (mode >> k) & 1 == 1 { 1.0 } else { -1.0 };
    }
    out
}

pub(super) fn target_code(c_index: usize, mode: usize) -> usize {
    let y = target(c_index, mode);
    let mut code = 0usize;
    for (k, value) in y.iter().enumerate() {
        if *value > 0.0 {
            code |= 1 << k;
        }
    }
    code
}

pub(super) fn target_codes(c_index: usize) -> Vec<usize> {
    (0..MODES).map(|m| target_code(c_index, m)).collect()
}

pub(super) fn code_of_logits(logits: &[f32]) -> usize {
    let mut code = 0usize;
    for (k, value) in logits.iter().enumerate() {
        if *value > 0.0 {
            code |= 1 << k;
        }
    }
    code
}

pub(super) fn held(&self_: &[usize; 4], c_index: usize) -> bool {
    self_.contains(&c_index)
}

pub(super) fn train_conditions(fold: usize) -> Vec<usize> {
    (0..CONDITIONS)
        .filter(|&c| !held(&FOLDS[fold], c))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashSet;

    #[test]
    fn every_condition_has_eight_distinct_mode_targets() {
        for c in 0..CONDITIONS {
            let codes: HashSet<usize> = target_codes(c).into_iter().collect();
            assert_eq!(codes.len(), MODES, "c={c}");
        }
    }

    #[test]
    fn folds_partition_all_conditions() {
        let mut all = Vec::new();
        for fold in FOLDS {
            all.extend(fold);
        }
        all.sort_unstable();
        assert_eq!(all, (0..CONDITIONS).collect::<Vec<_>>());
    }

    #[test]
    fn mode_permutations_cover_distinct_functions_over_all_conditions() {
        let mut seen = HashSet::new();
        for m in 0..MODES {
            let table: Vec<[f32; OUTPUTS]> = (0..CONDITIONS).map(|c| target(c, m)).collect();
            seen.insert(
                table
                    .into_iter()
                    .map(|y| {
                        y.iter()
                            .map(|v| if *v > 0.0 { 1u8 } else { 0u8 })
                            .collect::<Vec<_>>()
                    })
                    .collect::<Vec<_>>(),
            );
        }
        assert_eq!(seen.len(), MODES);
    }
}
