use super::Chart;
use super::primitives::ClipRect;
use super::render::{AxisWindow, Layout};
use crate::{Color, Image};

pub(super) fn draw_layers(
    image: &mut Image,
    clip: ClipRect,
    layout: &Layout,
    primary: AxisWindow,
    chart: &Chart,
) {
    super::distribution::draw_distributions(image, clip, layout, primary, chart);
    super::contour::draw_contours(image, clip, layout, primary, chart);
    super::step::draw_error_bands(image, clip, layout, primary, chart);
    super::step::draw_steps(image, clip, layout, primary, chart);
}

pub(super) fn push_legend<'a>(chart: &'a Chart, entries: &mut Vec<(Color, &'a str)>) {
    super::distribution::push_legend(chart, entries);
    super::contour::push_legend(chart, entries);
    super::step::push_legend(chart, entries);
}
