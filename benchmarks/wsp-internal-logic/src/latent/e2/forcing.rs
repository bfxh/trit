//! E2 规范子集强制干预：把最小状态子集强制成 2^3 模式，并穷举全部 3^9 隐藏向量。

use trit_wspace::net::Net;
use trit_wspace::trit::Trit;

pub(super) fn flip_trit(t: Trit) -> Trit {
    match t {
        Trit::Pos => Trit::Neg,
        Trit::Neg => Trit::Pos,
        Trit::Zero => Trit::Zero,
    }
}

/// 返回 `subset_forcing` 读数字符串：
/// - `patterns`：15 词 × 8 子集模式；其余隐藏坐标保持原值；
/// - `all_hidden`：全部 3^9 个隐藏向量；
/// - `exact` 比较完整 trit，`accept` 只比较「输出是否为 Pos」。
pub(super) fn summary(width: usize, subset: &[usize], hidden: &[Vec<Trit>], tail: &Net) -> String {
    let forced_total = hidden.len() * 8;
    let mut forced_exact = 0usize;
    let mut forced_accept = 0usize;
    for pattern in 0..8usize {
        let predicted_pos = pattern.count_ones() as usize >= 2;
        let predicted = if predicted_pos { Trit::Pos } else { Trit::Neg };
        for h in hidden {
            let mut h2 = h.clone();
            for (bit, &j) in subset.iter().enumerate() {
                h2[j] = if (pattern >> bit) & 1 == 1 {
                    Trit::Pos
                } else {
                    Trit::Neg
                };
            }
            let out = tail.forward(&h2).expect("tail forward")[0];
            if out == predicted {
                forced_exact += 1;
            }
            if (out == Trit::Pos) == predicted_pos {
                forced_accept += 1;
            }
        }
    }

    let all_states = 3usize.pow(width as u32);
    let mut all_exact = 0usize;
    let mut all_accept = 0usize;
    let mut h_all = vec![Trit::Zero; width];
    for code in 0..all_states {
        let mut n = code;
        for slot in &mut h_all {
            *slot = match n % 3 {
                0 => Trit::Neg,
                1 => Trit::Zero,
                _ => Trit::Pos,
            };
            n /= 3;
        }
        let predicted_pos = subset.iter().filter(|j| h_all[**j] == Trit::Pos).count() >= 2;
        let predicted = if predicted_pos { Trit::Pos } else { Trit::Neg };
        let out = tail.forward(&h_all).expect("tail forward")[0];
        if out == predicted {
            all_exact += 1;
        }
        if (out == Trit::Pos) == predicted_pos {
            all_accept += 1;
        }
    }
    format!(
        "patterns={forced_total} exact={forced_exact}/{forced_total} accept={forced_accept}/{forced_total} all_hidden={all_states} exact={all_exact}/{all_states} accept={all_accept}/{all_states}"
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn flip_is_involution() {
        assert_eq!(flip_trit(flip_trit(Trit::Pos)), Trit::Pos);
        assert_eq!(flip_trit(flip_trit(Trit::Neg)), Trit::Neg);
        assert_eq!(flip_trit(Trit::Zero), Trit::Zero);
    }
}
