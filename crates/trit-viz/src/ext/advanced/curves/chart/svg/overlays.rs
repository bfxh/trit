use super::super::Chart;
use super::super::render::Layout;
use super::{ClipRect, Window, add_line, add_polygon};
use crate::Color;
use crate::ext::advanced::export::SvgElement;

pub(super) fn draw_overlays(
    scene: &mut crate::ext::advanced::export::SvgScene,
    layout: &Layout,
    clip: &ClipRect,
    primary: Window,
    chart: &Chart,
) {
    for series in &chart.contours {
        for (x0, y0, x1, y1) in super::super::contour::pixel_segments(
            series,
            |value| primary.x(layout, value),
            |value| primary.y(layout, value),
        ) {
            add_line(
                scene,
                clip,
                x0,
                y0,
                x1,
                y1,
                series.color,
                f64::from(series.line_width.max(1)),
            );
        }
    }
    for series in &chart.error_bands {
        let geometry = super::super::step::error_band_geometry(
            series,
            |value| primary.x(layout, value),
            |value| primary.y(layout, value),
        );
        for polygon in &geometry.polygons {
            add_polygon(scene, clip, polygon, Some(series.color), None, 0.0);
        }
        let line_color = [series.color[0], series.color[1], series.color[2], 255];
        for line in &geometry.lines {
            for pair in line.windows(2) {
                add_line(
                    scene,
                    clip,
                    pair[0].0,
                    pair[0].1,
                    pair[1].0,
                    pair[1].1,
                    line_color,
                    f64::from(series.line_width.max(1)),
                );
            }
        }
    }
    for series in &chart.steps {
        let geometry = super::super::step::step_geometry(
            series,
            |value| primary.x(layout, value),
            |value| primary.y(layout, value),
        );
        for polyline in &geometry.polylines {
            for pair in polyline.windows(2) {
                add_line(
                    scene,
                    clip,
                    pair[0].0,
                    pair[0].1,
                    pair[1].0,
                    pair[1].1,
                    series.color,
                    f64::from(series.line_width.max(1)),
                );
            }
        }
        let marker_color = [series.color[0], series.color[1], series.color[2], 255];
        for &(x, y, radius) in &geometry.markers {
            if clip.contains(x, y) {
                scene.push(SvgElement::Circle {
                    cx: x,
                    cy: y,
                    r: f64::from(radius),
                    fill: Some(marker_color),
                    stroke: None,
                    stroke_width: 0.0,
                });
            }
        }
    }
}

pub(super) fn push_legend<'a>(chart: &'a Chart, entries: &mut Vec<(Color, &'a str)>) {
    for series in &chart.contours {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
    for series in &chart.error_bands {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
    for series in &chart.steps {
        if !series.label.is_empty() {
            entries.push((series.color, series.label.as_str()));
        }
    }
}
