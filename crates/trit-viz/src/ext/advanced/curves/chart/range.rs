use super::super::AxisScale;
use super::super::validate_range;
use super::Chart;
use crate::ext::DataError;

pub(super) fn resolve_x_range(chart: &Chart) -> Result<(f64, f64), DataError> {
    if let Some((min, max)) = chart.base.x_range {
        validate_range(min, max)?;
        if chart.base.x_scale == AxisScale::Log10 && min <= 0.0 {
            return Err(DataError::new("logarithmic plot range must be positive"));
        }
        return Ok((min, max));
    }
    let scale = chart.base.x_scale;
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    let mut consider = |value: f64| {
        if !value.is_finite() || (scale == AxisScale::Log10 && value <= 0.0) {
            return;
        }
        low = low.min(value);
        high = high.max(value);
    };
    for series in &chart.base.series {
        for (index, &value) in series.x.iter().enumerate() {
            let error = series.error_x.get(index).copied().unwrap_or(0.0);
            consider(value - error);
            consider(value + error);
        }
    }
    if let Some(secondary) = &chart.secondary {
        for series in &secondary.series {
            for (index, &value) in series.x.iter().enumerate() {
                let error = series.error_x.get(index).copied().unwrap_or(0.0);
                consider(value - error);
                consider(value + error);
            }
        }
    }
    for bars in &chart.bars {
        for &center in &bars.centers {
            consider(center - bars.width * 0.5);
            consider(center + bars.width * 0.5);
        }
    }
    for band in &chart.bands {
        for &value in &band.x {
            consider(value);
        }
    }
    for series in &chart.boxes {
        for &position in &series.positions {
            consider(position - series.width * 0.5);
            consider(position + series.width * 0.5);
        }
    }
    for series in &chart.violins {
        for &position in &series.positions {
            consider(position - series.width * 0.5);
            consider(position + series.width * 0.5);
        }
    }
    if !low.is_finite() || !high.is_finite() {
        return Err(DataError::new(
            "chart has no finite value usable on the x axis",
        ));
    }
    Ok(pad_range(low, high, scale))
}

pub(super) fn resolve_y_range(chart: &Chart) -> Result<(f64, f64), DataError> {
    if let Some((min, max)) = chart.base.y_range {
        validate_range(min, max)?;
        if chart.base.y_scale == AxisScale::Log10 && min <= 0.0 {
            return Err(DataError::new("logarithmic plot range must be positive"));
        }
        return Ok((min, max));
    }
    let scale = chart.base.y_scale;
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    let mut consider = |value: f64| {
        if !value.is_finite() || (scale == AxisScale::Log10 && value <= 0.0) {
            return;
        }
        low = low.min(value);
        high = high.max(value);
    };
    for series in &chart.base.series {
        for (index, &value) in series.y.iter().enumerate() {
            let error = series.error_y.get(index).copied().unwrap_or(0.0);
            consider(value - error);
            consider(value + error);
        }
    }
    for bars in &chart.bars {
        consider(bars.baseline);
        for &height in &bars.heights {
            consider(height);
        }
    }
    for band in &chart.bands {
        for &value in &band.lower {
            consider(value);
        }
        for &value in &band.upper {
            consider(value);
        }
    }
    for series in chart.boxes.iter() {
        for group in &series.samples {
            for &value in group {
                consider(value);
            }
        }
    }
    for series in &chart.violins {
        for group in &series.samples {
            for &value in group {
                consider(value);
            }
        }
    }
    if !low.is_finite() || !high.is_finite() {
        return Err(DataError::new(
            "chart has no finite value usable on the y axis",
        ));
    }
    Ok(pad_range(low, high, scale))
}

fn pad_range(low: f64, high: f64, scale: AxisScale) -> (f64, f64) {
    if scale == AxisScale::Log10 {
        let log_low = low.log10();
        let log_high = high.log10();
        let span = log_high - log_low;
        let pad = if span <= 0.0 { 0.25 } else { span * 0.05 };
        return (10_f64.powf(log_low - pad), 10_f64.powf(log_high + pad));
    }
    if high <= low {
        let pad = if low == 0.0 {
            1.0
        } else {
            (low.abs() * 0.1).max(0.5)
        };
        return (low - pad, high + pad);
    }
    let pad = (high - low) * 0.05;
    (low - pad, high + pad)
}
