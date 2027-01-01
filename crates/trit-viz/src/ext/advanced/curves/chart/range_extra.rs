use super::{Chart, DistributionOrientation};

pub(super) fn extend_x(chart: &Chart, consider: &mut impl FnMut(f64)) {
    for series in &chart.contours {
        for &value in &series.x {
            consider(value);
        }
    }
    for series in &chart.error_bands {
        for &value in &series.x {
            consider(value);
        }
    }
    for series in &chart.steps {
        for &value in &series.x {
            consider(value);
        }
    }
    for series in &chart.boxes {
        if series.orientation == DistributionOrientation::Horizontal {
            for group in &series.samples {
                for &value in group {
                    consider(value);
                }
            }
        } else {
            for &position in &series.positions {
                consider(position - series.width * 0.5);
                consider(position + series.width * 0.5);
            }
        }
    }
    for series in &chart.violins {
        if series.orientation == DistributionOrientation::Horizontal {
            for group in &series.samples {
                for &value in group {
                    consider(value);
                }
            }
        } else {
            for &position in &series.positions {
                consider(position - series.width * 0.5);
                consider(position + series.width * 0.5);
            }
        }
    }
}

pub(super) fn extend_y(chart: &Chart, consider: &mut impl FnMut(f64)) {
    for series in &chart.contours {
        for &value in &series.y {
            consider(value);
        }
    }
    for series in &chart.error_bands {
        for index in 0..series.y.len() {
            let error = series.error[index];
            if error.is_finite() && error >= 0.0 {
                consider(series.y[index] - error);
                consider(series.y[index] + error);
            }
        }
    }
    for series in &chart.steps {
        for &value in &series.y {
            consider(value);
        }
    }
    for series in chart.boxes.iter() {
        if series.orientation == DistributionOrientation::Horizontal {
            for &position in &series.positions {
                consider(position - series.width * 0.5);
                consider(position + series.width * 0.5);
            }
        } else {
            for group in &series.samples {
                for &value in group {
                    consider(value);
                }
            }
        }
    }
    for series in &chart.violins {
        if series.orientation == DistributionOrientation::Horizontal {
            for &position in &series.positions {
                consider(position - series.width * 0.5);
                consider(position + series.width * 0.5);
            }
        } else {
            for group in &series.samples {
                for &value in group {
                    consider(value);
                }
            }
        }
    }
}
