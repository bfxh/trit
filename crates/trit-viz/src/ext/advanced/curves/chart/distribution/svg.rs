use super::geometry::{self, DistShape};
use super::{BoxSeries, ViolinSeries};
use crate::ext::advanced::export::{SvgElement, SvgScene};

#[derive(Clone, Copy)]
struct Clip {
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
}

impl Clip {
    fn contains(&self, x: f64, y: f64) -> bool {
        x >= self.x0 && x <= self.x1 && y >= self.y0 && y <= self.y1
    }
}

pub(crate) fn draw_box_svg(
    scene: &mut SvgScene,
    clip: (f64, f64, f64, f64),
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
    series: &BoxSeries,
) {
    let clip = Clip::from(clip);
    for shape in geometry::box_shapes(map_x, map_y, series) {
        draw_shape(scene, clip, &shape);
    }
}

pub(crate) fn draw_violin_svg(
    scene: &mut SvgScene,
    clip: (f64, f64, f64, f64),
    map_x: impl Fn(f64) -> Option<f64>,
    map_y: impl Fn(f64) -> Option<f64>,
    series: &ViolinSeries,
) {
    let clip = Clip::from(clip);
    for shape in geometry::violin_shapes(map_x, map_y, series) {
        draw_shape(scene, clip, &shape);
    }
}

impl From<(f64, f64, f64, f64)> for Clip {
    fn from(value: (f64, f64, f64, f64)) -> Self {
        Self {
            x0: value.0,
            y0: value.1,
            x1: value.2,
            y1: value.3,
        }
    }
}

fn draw_shape(scene: &mut SvgScene, clip: Clip, shape: &DistShape) {
    match shape {
        DistShape::Rect {
            x0,
            y0,
            x1,
            y1,
            fill,
            stroke,
            stroke_width,
        } => {
            let left = x0.min(*x1).max(clip.x0);
            let right = x0.max(*x1).min(clip.x1);
            let top = y0.min(*y1).max(clip.y0);
            let bottom = y0.max(*y1).min(clip.y1);
            if right > left && bottom > top {
                scene.push(SvgElement::Rect {
                    x: left,
                    y: top,
                    width: right - left,
                    height: bottom - top,
                    fill: Some(*fill),
                    stroke: Some(*stroke),
                    stroke_width: *stroke_width,
                });
            }
        }
        DistShape::Polygon {
            points,
            fill,
            stroke,
            stroke_width,
        } => {
            let clipped = clip_polygon(points, clip);
            if clipped.len() >= 3 {
                scene.push(SvgElement::Polygon {
                    points: clipped,
                    fill: Some(*fill),
                    stroke: Some(*stroke),
                    stroke_width: *stroke_width,
                });
            }
        }
        DistShape::Line {
            x0,
            y0,
            x1,
            y1,
            color,
            width,
        } => {
            if let Some((ax, ay, bx, by)) = clip_segment(&clip, *x0, *y0, *x1, *y1) {
                scene.push(SvgElement::Line {
                    x1: ax,
                    y1: ay,
                    x2: bx,
                    y2: by,
                    stroke: *color,
                    stroke_width: *width,
                });
            }
        }
        DistShape::Circle {
            cx,
            cy,
            radius,
            color,
        } => {
            if clip.contains(*cx, *cy) {
                scene.push(SvgElement::Circle {
                    cx: *cx,
                    cy: *cy,
                    r: f64::from(*radius),
                    fill: Some(*color),
                    stroke: None,
                    stroke_width: 0.0,
                });
            }
        }
    }
}

fn clip_segment(clip: &Clip, x0: f64, y0: f64, x1: f64, y1: f64) -> Option<(f64, f64, f64, f64)> {
    let dx = x1 - x0;
    let dy = y1 - y0;
    let mut t0 = 0.0_f64;
    let mut t1 = 1.0_f64;
    for (p, q) in [
        (-dx, x0 - clip.x0),
        (dx, clip.x1 - x0),
        (-dy, y0 - clip.y0),
        (dy, clip.y1 - y0),
    ] {
        if p.abs() < f64::EPSILON {
            if q < 0.0 {
                return None;
            }
            continue;
        }
        let r = q / p;
        if p < 0.0 {
            if r > t1 {
                return None;
            }
            t0 = t0.max(r);
        } else {
            if r < t0 {
                return None;
            }
            t1 = t1.min(r);
        }
    }
    (t0 <= t1).then_some((x0 + t0 * dx, y0 + t0 * dy, x0 + t1 * dx, y0 + t1 * dy))
}

fn clip_polygon(points: &[(f64, f64)], clip: Clip) -> Vec<[f64; 2]> {
    let mut output: Vec<(f64, f64)> = points.to_vec();
    for (bound, is_x, is_lower) in [
        (clip.x0, true, true),
        (clip.x1, true, false),
        (clip.y0, false, true),
        (clip.y1, false, false),
    ] {
        let input = std::mem::take(&mut output);
        if input.is_empty() {
            break;
        }
        let inside = |point: (f64, f64)| {
            let value = if is_x { point.0 } else { point.1 };
            if is_lower {
                value >= bound - 1e-9
            } else {
                value <= bound + 1e-9
            }
        };
        let intersect = |a: (f64, f64), b: (f64, f64)| {
            let (va, vb) = if is_x {
                (a.0 - bound, b.0 - bound)
            } else {
                (a.1 - bound, b.1 - bound)
            };
            let t = if (vb - va).abs() < f64::EPSILON {
                0.0
            } else {
                ((0.0 - va) / (vb - va)).clamp(0.0, 1.0)
            };
            (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t)
        };
        let mut previous = *input.last().unwrap();
        let mut previous_inside = inside(previous);
        for &current in &input {
            let current_inside = inside(current);
            if current_inside != previous_inside {
                output.push(intersect(previous, current));
            }
            if current_inside {
                output.push(current);
            }
            previous = current;
            previous_inside = current_inside;
        }
    }
    output.into_iter().map(|point| [point.0, point.1]).collect()
}
