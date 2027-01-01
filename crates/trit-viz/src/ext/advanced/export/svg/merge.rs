use super::{SvgElement, SvgScene};

impl SvgScene {
    pub(crate) fn append_scene_translated(&mut self, other: &SvgScene, dx: f64, dy: f64) {
        append_scene_translated(self, other, dx, dy);
    }
}

pub(super) fn append_scene_translated(dst: &mut SvgScene, src: &SvgScene, dx: f64, dy: f64) {
    if src.background[3] > 0 {
        dst.push(SvgElement::Rect {
            x: dx,
            y: dy,
            width: f64::from(src.width),
            height: f64::from(src.height),
            fill: Some(src.background),
            stroke: None,
            stroke_width: 0.0,
        });
    }
    for element in &src.elements {
        dst.push(translate_element(element, dx, dy));
    }
}

fn translate_element(element: &SvgElement, dx: f64, dy: f64) -> SvgElement {
    match element {
        SvgElement::Rect {
            x,
            y,
            width,
            height,
            fill,
            stroke,
            stroke_width,
        } => SvgElement::Rect {
            x: x + dx,
            y: y + dy,
            width: *width,
            height: *height,
            fill: *fill,
            stroke: *stroke,
            stroke_width: *stroke_width,
        },
        SvgElement::Line {
            x1,
            y1,
            x2,
            y2,
            stroke,
            stroke_width,
        } => SvgElement::Line {
            x1: x1 + dx,
            y1: y1 + dy,
            x2: x2 + dx,
            y2: y2 + dy,
            stroke: *stroke,
            stroke_width: *stroke_width,
        },
        SvgElement::Polyline {
            points,
            stroke,
            stroke_width,
        } => SvgElement::Polyline {
            points: translate_points(points, dx, dy),
            stroke: *stroke,
            stroke_width: *stroke_width,
        },
        SvgElement::Polygon {
            points,
            fill,
            stroke,
            stroke_width,
        } => SvgElement::Polygon {
            points: translate_points(points, dx, dy),
            fill: *fill,
            stroke: *stroke,
            stroke_width: *stroke_width,
        },
        SvgElement::Circle {
            cx,
            cy,
            r,
            fill,
            stroke,
            stroke_width,
        } => SvgElement::Circle {
            cx: cx + dx,
            cy: cy + dy,
            r: *r,
            fill: *fill,
            stroke: *stroke,
            stroke_width: *stroke_width,
        },
        SvgElement::Path {
            subpaths,
            fill,
            stroke,
            stroke_width,
        } => SvgElement::Path {
            subpaths: subpaths
                .iter()
                .map(|path| translate_points(path, dx, dy))
                .collect(),
            fill: *fill,
            stroke: *stroke,
            stroke_width: *stroke_width,
        },
    }
}

fn translate_points(points: &[[f64; 2]], dx: f64, dy: f64) -> Vec<[f64; 2]> {
    points
        .iter()
        .map(|point| [point[0] + dx, point[1] + dy])
        .collect()
}
