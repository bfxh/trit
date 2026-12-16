//! 中位数与中位绝对偏差（MAD）。

use crate::NumError;
use crate::sums::sum_neumaier;

/// 中位数（偶数个取中间两数的平均；用补偿求和求平均）。
pub fn median(values: &[f64]) -> Result<f64, NumError> {
    if values.is_empty() {
        return Err(NumError::Empty);
    }
    for (row, &value) in values.iter().enumerate() {
        if !value.is_finite() {
            return Err(NumError::NonFinite { row, col: 0, value });
        }
    }
    let mut sorted = values.to_vec();
    sorted.sort_by(f64::total_cmp);
    let n = sorted.len();
    if n % 2 == 1 {
        return Ok(sorted[n / 2]);
    }
    let (lo, hi) = (sorted[n / 2 - 1], sorted[n / 2]);
    let sum = sum_neumaier(&[lo, hi]);
    Ok(if sum.is_finite() {
        sum / 2.0
    } else {
        lo / 2.0 + hi / 2.0
    })
}

/// 中位绝对偏差：`median(|x − median(x)|)`（未乘 1.4826）。
pub fn mad(values: &[f64]) -> Result<f64, NumError> {
    let center = median(values)?;
    let devs: Vec<f64> = values.iter().map(|v| (v - center).abs()).collect();
    median(&devs)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn median_matches_sorted_reference() {
        assert_eq!(median(&[3.0, 1.0, 2.0]).unwrap(), 2.0);
        assert_eq!(median(&[4.0, 1.0, 3.0, 2.0]).unwrap(), 2.5);
        assert_eq!(median(&[5.0]).unwrap(), 5.0);
        assert!(matches!(median(&[]), Err(NumError::Empty)));
        assert!(matches!(
            median(&[1.0, f64::INFINITY]),
            Err(NumError::NonFinite { .. })
        ));
    }

    #[test]
    fn mad_is_median_absolute_deviation() {
        assert_eq!(mad(&[1.0, 2.0, 3.0, 4.0, 5.0]).unwrap(), 1.0);
        assert_eq!(mad(&[1.0, 2.0, 3.0, 4.0]).unwrap(), 1.0);
        assert!(mad(&[]).is_err());
    }
}
