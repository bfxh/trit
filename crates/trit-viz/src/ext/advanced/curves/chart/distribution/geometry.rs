use super::{BoxSeries, DistributionOrientation, ViolinSeries, opaque, quantile, sorted};
use crate::Color;

pub(super) enum DistShape {
    Rect {
        x0: f64,
        y0: f64,
        x1: f64,
        y1: f64,
        fill: Color,
        stroke: Color,
        stroke_width: f64,
    },
    Polygon {
        points: Vec<(f64, f64)>,
        fill: Color,
        stroke: Color,
        stroke_width: f64,
    },
    Line {
        x0: f64,
        y0: f64,
        x1: f64,
        y1: f64,
        color: Color,
        width: f64,
    },
    Circle {
        cx: f64,
        cy: f64,
        radius: u16,
        color: Color,
    },
}

struct Mapper<'a> {
    map_x: &'a dyn Fn(f64) -> Option<f64>,
    map_y: &'a dyn Fn(f64) -> Option<f64>,
    horizontal: bool,
}

impl Mapper<'_> {
    fn cat(&self, value: f64) -> Option<f64> {
        if self.horizontal {
            (self.map_y)(value)
        } else {
            (self.map_x)(value)
        }
    }

    fn val(&self, value: f64) -> Option<f64> {
        if self.horizontal {
            (self.map_x)(value)
        } else {
            (self.map_y)(value)
        }
    }
}

pub(super) fn box_shapes(
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
    series: &BoxSeries,
) -> Vec<DistShape> {
    let horizontal = series.orientation == DistributionOrientation::Horizontal;
    let mapper = Mapper {
        map_x: &map_x,
        map_y: &map_y,
        horizontal,
    };
    let outline = opaque(series.color);
    let half = series.width * 0.5;
    let mut shapes = Vec::new();
    for (position, group) in series.positions.iter().zip(&series.samples) {
        let (Some(edge_a), Some(edge_b), Some(center)) = (
            mapper.cat(position - half),
            mapper.cat(position + half),
            mapper.cat(*position),
        ) else {
            continue;
        };
        let sorted = sorted(group);
        let q1 = quantile(&sorted, 0.25);
        let median = quantile(&sorted, 0.5);
        let q3 = quantile(&sorted, 0.75);
        let iqr = q3 - q1;
        let lower_fence = q1 - 1.5 * iqr;
        let upper_fence = q3 + 1.5 * iqr;
        let lower_whisker = sorted
            .iter()
            .copied()
            .find(|value| *value >= lower_fence)
            .unwrap_or(q1);
        let upper_whisker = sorted
            .iter()
            .rev()
            .copied()
            .find(|value| *value <= upper_fence)
            .unwrap_or(q3);
        let (Some(v_q1), Some(v_q3), Some(v_med)) =
            (mapper.val(q1), mapper.val(q3), mapper.val(median))
        else {
            continue;
        };
        let cat_min = edge_a.min(edge_b);
        let cat_max = edge_a.max(edge_b);
        let val_min = v_q1.min(v_q3);
        let val_max = v_q1.max(v_q3);
        let (x0, y0, x1, y1) = if horizontal {
            (val_min, cat_min, val_max, cat_max)
        } else {
            (cat_min, val_min, cat_max, val_max)
        };
        shapes.push(DistShape::Rect {
            x0,
            y0,
            x1,
            y1,
            fill: series.color,
            stroke: outline,
            stroke_width: 1.0,
        });
        let (mx0, my0, mx1, my1) = if horizontal {
            (v_med, cat_min, v_med, cat_max)
        } else {
            (cat_min, v_med, cat_max, v_med)
        };
        shapes.push(DistShape::Line {
            x0: mx0,
            y0: my0,
            x1: mx1,
            y1: my1,
            color: outline,
            width: 2.0,
        });
        if let (Some(v_low), Some(v_high)) = (mapper.val(lower_whisker), mapper.val(upper_whisker))
        {
            for (box_end, whisker_end) in [(v_q1, v_low), (v_q3, v_high)] {
                let (wx0, wy0, wx1, wy1) = if horizontal {
                    (box_end, center, whisker_end, center)
                } else {
                    (center, box_end, center, whisker_end)
                };
                shapes.push(DistShape::Line {
                    x0: wx0,
                    y0: wy0,
                    x1: wx1,
                    y1: wy1,
                    color: outline,
                    width: 1.0,
                });
            }
            let cap_half = (cat_max - cat_min).abs() * 0.25;
            for value_px in [v_low, v_high] {
                let (cx0, cy0, cx1, cy1) = if horizontal {
                    (value_px, center - cap_half, value_px, center + cap_half)
                } else {
                    (center - cap_half, value_px, center + cap_half, value_px)
                };
                shapes.push(DistShape::Line {
                    x0: cx0,
                    y0: cy0,
                    x1: cx1,
                    y1: cy1,
                    color: outline,
                    width: 1.0,
                });
            }
        }
        if series.show_outliers {
            for &value in &sorted {
                if (value < lower_whisker || value > upper_whisker)
                    && let Some(py) = mapper.val(value)
                {
                    let (cx, cy) = if horizontal {
                        (py, center)
                    } else {
                        (center, py)
                    };
                    shapes.push(DistShape::Circle {
                        cx,
                        cy,
                        radius: 2,
                        color: outline,
                    });
                }
            }
        }
        if series.show_points {
            shapes.extend(strip_points(
                &mapper,
                &sorted,
                center,
                cat_max - cat_min,
                series.point_radius,
                outline,
            ));
        }
    }
    shapes
}

pub(super) fn violin_shapes(
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
    series: &ViolinSeries,
) -> Vec<DistShape> {
    let horizontal = series.orientation == DistributionOrientation::Horizontal;
    let mapper = Mapper {
        map_x: &map_x,
        map_y: &map_y,
        horizontal,
    };
    let outline = opaque(series.color);
    let half = series.width * 0.5;
    let mut shapes = Vec::new();
    for (position, group) in series.positions.iter().zip(&series.samples) {
        let (Some(center), Some(edge_a), Some(edge_b)) = (
            mapper.cat(*position),
            mapper.cat(position - half),
            mapper.cat(position + half),
        ) else {
            continue;
        };
        let sorted = sorted(group);
        let low = sorted[0];
        let high = *sorted.last().unwrap_or(&low);
        let median = quantile(&sorted, 0.5);
        let cat_min = edge_a.min(edge_b);
        let cat_max = edge_a.max(edge_b);
        let half_px = (edge_b - edge_a).abs() * 0.5;
        if high <= low {
            if let Some(value_px) = mapper.val(low) {
                let (x0, y0, x1, y1) = if horizontal {
                    (value_px, cat_min, value_px, cat_max)
                } else {
                    (cat_min, value_px, cat_max, value_px)
                };
                shapes.push(DistShape::Line {
                    x0,
                    y0,
                    x1,
                    y1,
                    color: outline,
                    width: 2.0,
                });
            }
            if series.show_points {
                shapes.extend(strip_points(
                    &mapper,
                    &sorted,
                    center,
                    cat_max - cat_min,
                    series.point_radius,
                    outline,
                ));
            }
            continue;
        }
        let count = sorted.len() as f64;
        let mean = sorted.iter().sum::<f64>() / count;
        let variance = sorted.iter().map(|v| (v - mean) * (v - mean)).sum::<f64>() / count;
        let std = variance.sqrt();
        let mut bandwidth = 1.06 * std * count.powf(-0.2);
        bandwidth = (bandwidth * series.bandwidth_scale).max((high - low) * 1e-4);
        let mut grid = Vec::with_capacity(series.density_points);
        let mut densities = Vec::with_capacity(series.density_points);
        let mut max_density = 0.0_f64;
        for index in 0..series.density_points {
            let t = index as f64 / (series.density_points - 1) as f64;
            let y = low + (high - low) * t;
            let mut density = 0.0;
            for &sample in &sorted {
                let z = (y - sample) / bandwidth;
                density += (-0.5 * z * z).exp();
            }
            max_density = max_density.max(density);
            grid.push(y);
            densities.push(density);
        }
        if max_density <= 0.0 {
            continue;
        }
        let mut right_points = Vec::with_capacity(series.density_points);
        let mut left_points = Vec::with_capacity(series.density_points);
        for (&y, &density) in grid.iter().zip(&densities) {
            let Some(value_px) = mapper.val(y) else {
                continue;
            };
            let width = half_px * density / max_density;
            let (rax, ray, lax, lay) = if horizontal {
                (value_px, center + width, value_px, center - width)
            } else {
                (center + width, value_px, center - width, value_px)
            };
            right_points.push((rax, ray));
            left_points.push((lax, lay));
        }
        if right_points.len() < 2 {
            continue;
        }
        let mut polygon = right_points.clone();
        polygon.extend(left_points.iter().rev().copied());
        shapes.push(DistShape::Polygon {
            points: polygon,
            fill: series.color,
            stroke: outline,
            stroke_width: 1.0,
        });
        if series.show_median
            && let Some(v_med) = mapper.val(median)
        {
            let extent = half_px * 0.35;
            let (x0, y0, x1, y1) = if horizontal {
                (v_med, center - extent, v_med, center + extent)
            } else {
                (center - extent, v_med, center + extent, v_med)
            };
            shapes.push(DistShape::Line {
                x0,
                y0,
                x1,
                y1,
                color: outline,
                width: 2.0,
            });
        }
        if series.show_points {
            shapes.extend(strip_points(
                &mapper,
                &sorted,
                center,
                cat_max - cat_min,
                series.point_radius,
                outline,
            ));
        }
    }
    shapes
}

fn strip_points(
    mapper: &Mapper<'_>,
    sorted: &[f64],
    center: f64,
    category_span: f64,
    radius: u16,
    color: Color,
) -> Vec<DistShape> {
    let mut shapes = Vec::new();
    let span = category_span.abs() * 0.55;
    for (index, &value) in sorted.iter().enumerate() {
        let Some(value_px) = mapper.val(value) else {
            continue;
        };
        let fraction = (index as f64 * 0.618_033_988_749_895
            - (index as f64 * 0.618_033_988_749_895).floor())
            - 0.5;
        let cat = center + span * fraction;
        let (cx, cy) = if mapper.horizontal {
            (value_px, cat)
        } else {
            (cat, value_px)
        };
        shapes.push(DistShape::Circle {
            cx,
            cy,
            radius: radius.max(1),
            color,
        });
    }
    shapes
}
