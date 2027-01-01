use super::Chart;
use crate::ext::DataError;

pub(super) fn validate_chart_layers(chart: &Chart) -> Result<(), DataError> {
    super::distribution::validate_chart_layers(chart)?;
    super::contour::validate_chart_layers(chart)?;
    super::step::validate_chart_layers(chart)?;
    if chart.base.series.is_empty()
        && chart.bars.is_empty()
        && chart.bands.is_empty()
        && chart.boxes.is_empty()
        && chart.violins.is_empty()
        && chart.contours.is_empty()
        && chart.error_bands.is_empty()
        && chart.steps.is_empty()
    {
        return Err(DataError::new(
            "chart needs at least one series, bar set, band, distribution or overlay",
        ));
    }
    Ok(())
}
