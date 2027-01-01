use super::segment::LayerSegment;
use super::vector::{HeatmapLayer, QuiverLayer, StreamlineLayer};
use super::{Heatmap, contour};
use crate::image::premultiply;
use crate::{Color, Image};

struct PlotArea {
    left: f64,
    top: f64,
    right: f64,
    bottom: f64,
    x_min: f64,
    x_max: f64,
    y_bottom: f64,
    y_top: f64,
    cols: usize,
    rows: usize,
}

impl PlotArea {
    fn map_point(&self, x: f64, y: f64) -> (f64, f64) {
        let px =
            self.left + (x - self.x_min) / (self.x_max - self.x_min) * (self.right - self.left);
        let norm = (y - self.y_bottom) / (self.y_top - self.y_bottom);
        let py = self.top + (1.0 - norm) * (self.bottom - self.top);
        (px, py)
    }

    fn sample(&self, u: &[f64], v: &[f64], px: f64, py: f64) -> Option<(f64, f64)> {
        let w = (self.right - self.left).max(1.0);
        let h = (self.bottom - self.top).max(1.0);
        let col_f = ((px - self.left) / w * self.cols as f64) - 0.5;
        let row_f = ((py - self.top) / h * self.rows as f64) - 0.5;
        let col_f = col_f.clamp(0.0, (self.cols - 1) as f64);
        let row_f = row_f.clamp(0.0, (self.rows - 1) as f64);
        let c0 = col_f.floor() as usize;
        let r0 = row_f.floor() as usize;
        let c1 = (c0 + 1).min(self.cols - 1);
        let r1 = (r0 + 1).min(self.rows - 1);
        let tx = col_f - c0 as f64;
        let ty = row_f - r0 as f64;
        let corners = [
            (r0 * self.cols + c0, (1.0 - tx) * (1.0 - ty)),
            (r0 * self.cols + c1, tx * (1.0 - ty)),
            (r1 * self.cols + c0, (1.0 - tx) * ty),
            (r1 * self.cols + c1, tx * ty),
        ];
        let mut sampled_u = 0.0;
        let mut sampled_v = 0.0;
        for (index, weight) in corners {
            if weight == 0.0 {
                continue;
            }
            let (cu, cv) = (u[index], v[index]);
            if !cu.is_finite() || !cv.is_finite() {
                return None;
            }
            sampled_u += cu * weight;
            sampled_v += cv * weight;
        }
        Some((sampled_u, sampled_v))
    }
}

pub(super) fn collect_layer_segments(
    heatmap: &Heatmap,
    left: i32,
    top: i32,
    plot_w: i32,
    plot_h: i32,
    extent: (f64, f64, f64, f64),
) -> Vec<LayerSegment> {
    let area = PlotArea {
        left: f64::from(left),
        top: f64::from(top),
        right: f64::from(left + plot_w - 1),
        bottom: f64::from(top + plot_h - 1),
        x_min: extent.0,
        x_max: extent.1,
        y_bottom: extent.2,
        y_top: extent.3,
        cols: heatmap.cols,
        rows: heatmap.rows,
    };
    let mut segments = Vec::new();
    for layer in &heatmap.layers {
        match layer {
            HeatmapLayer::Quiver(quiver) => quiver_segments(&area, quiver, &mut segments),
            HeatmapLayer::Streamlines(streamlines) => {
                streamline_segments(&area, streamlines, &mut segments);
            }
            HeatmapLayer::Contours(contours) => segments.extend(contour::segments(
                heatmap, contours, extent, left, top, plot_w, plot_h,
            )),
        }
    }
    segments
}

pub(super) fn draw_layers(
    image: &mut Image,
    heatmap: &Heatmap,
    left: i32,
    top: i32,
    plot_w: i32,
    plot_h: i32,
    extent: (f64, f64, f64, f64),
) {
    if heatmap.layers.is_empty() {
        return;
    }
    let area = PlotArea {
        left: f64::from(left),
        top: f64::from(top),
        right: f64::from(left + plot_w - 1),
        bottom: f64::from(top + plot_h - 1),
        x_min: extent.0,
        x_max: extent.1,
        y_bottom: extent.2,
        y_top: extent.3,
        cols: heatmap.cols,
        rows: heatmap.rows,
    };
    for segment in collect_layer_segments(heatmap, left, top, plot_w, plot_h, extent) {
        draw_line(
            image,
            &area,
            segment.x0,
            segment.y0,
            segment.x1,
            segment.y1,
            segment.color,
            segment.width,
        );
    }
}

fn quiver_segments(area: &PlotArea, layer: &QuiverLayer, out: &mut Vec<LayerSegment>) {
    for row in (0..area.rows).step_by(layer.stride) {
        let fy = (row as f64 + 0.5) / area.rows as f64;
        for col in (0..area.cols).step_by(layer.stride) {
            let index = row * area.cols + col;
            let (u, v) = (layer.u[index], layer.v[index]);
            if !u.is_finite() || !v.is_finite() {
                continue;
            }
            let fx = (col as f64 + 0.5) / area.cols as f64;
            let x = area.x_min + fx * (area.x_max - area.x_min);
            let y = area.y_bottom + (1.0 - fy) * (area.y_top - area.y_bottom);
            let tip_x = x + u * layer.scale;
            let tip_y = y + v * layer.scale;
            let (x0, y0) = area.map_point(x, y);
            let (x1, y1) = area.map_point(tip_x, tip_y);
            let dx = x1 - x0;
            let dy = y1 - y0;
            let length = (dx * dx + dy * dy).sqrt();
            if length < 0.25 {
                continue;
            }
            out.push(LayerSegment {
                x0,
                y0,
                x1,
                y1,
                color: layer.color,
                width: layer.line_width.max(1),
            });
            if length >= 2.0 {
                let head = layer.head_size.min(length * 0.75);
                let ux = dx / length;
                let uy = dy / length;
                let base_x = x1 - ux * head;
                let base_y = y1 - uy * head;
                let wing = head * 0.45;
                out.push(LayerSegment {
                    x0: x1,
                    y0: y1,
                    x1: base_x - uy * wing,
                    y1: base_y + ux * wing,
                    color: layer.color,
                    width: layer.line_width.max(1),
                });
                out.push(LayerSegment {
                    x0: x1,
                    y0: y1,
                    x1: base_x + uy * wing,
                    y1: base_y - ux * wing,
                    color: layer.color,
                    width: layer.line_width.max(1),
                });
            }
        }
    }
}

fn streamline_segments(area: &PlotArea, layer: &StreamlineLayer, out: &mut Vec<LayerSegment>) {
    let scale_x = (area.right - area.left).max(1.0) / (area.x_max - area.x_min);
    let scale_y = -(area.bottom - area.top).max(1.0) / (area.y_top - area.y_bottom);
    for seed in &layer.seeds {
        let (start_x, start_y) = area.map_point(seed[0], seed[1]);
        let mut px = start_x;
        let mut py = start_y;
        let mut previous = (start_x, start_y);
        for _ in 0..layer.max_steps {
            let Some((u, v)) = area.sample(&layer.u, &layer.v, px, py) else {
                break;
            };
            let dx = u * scale_x;
            let dy = v * scale_y;
            let length = (dx * dx + dy * dy).sqrt();
            if !length.is_finite() || length <= 1e-12 {
                break;
            }
            px += dx / length * layer.step;
            py += dy / length * layer.step;
            if px < area.left || px > area.right || py < area.top || py > area.bottom {
                break;
            }
            out.push(LayerSegment {
                x0: previous.0,
                y0: previous.1,
                x1: px,
                y1: py,
                color: layer.color,
                width: layer.line_width.max(1),
            });
            previous = (px, py);
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_line(
    image: &mut Image,
    area: &PlotArea,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
    color: Color,
    width: u16,
) {
    let Some((ax, ay, bx, by)) = clip_segment(area, x0, y0, x1, y1) else {
        return;
    };
    let dx = bx - ax;
    let dy = by - ay;
    let steps = dx.abs().max(dy.abs()).ceil() as i32;
    let size = i32::from(width.max(1));
    let offset = size / 2;
    if steps <= 0 {
        stamp(
            image,
            area,
            ax.round() as i32,
            ay.round() as i32,
            color,
            size,
            offset,
        );
        return;
    }
    for step in 0..=steps {
        let t = f64::from(step) / f64::from(steps);
        stamp(
            image,
            area,
            (ax + dx * t).round() as i32,
            (ay + dy * t).round() as i32,
            color,
            size,
            offset,
        );
    }
}

fn clip_segment(
    area: &PlotArea,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
) -> Option<(f64, f64, f64, f64)> {
    let dx = x1 - x0;
    let dy = y1 - y0;
    let mut t0 = 0.0_f64;
    let mut t1 = 1.0_f64;
    let bounds = [
        (-dx, x0 - area.left),
        (dx, area.right - x0),
        (-dy, y0 - area.top),
        (dy, area.bottom - y0),
    ];
    for (p, q) in bounds {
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
            if r > t0 {
                t0 = r;
            }
        } else {
            if r < t0 {
                return None;
            }
            if r < t1 {
                t1 = r;
            }
        }
    }
    (t0 <= t1).then_some((x0 + t0 * dx, y0 + t0 * dy, x0 + t1 * dx, y0 + t1 * dy))
}

fn stamp(image: &mut Image, area: &PlotArea, x: i32, y: i32, color: Color, size: i32, offset: i32) {
    for dy in -offset..size - offset {
        for dx in -offset..size - offset {
            let px = x + dx;
            let py = y + dy;
            if f64::from(px) < area.left
                || f64::from(px) > area.right
                || f64::from(py) < area.top
                || f64::from(py) > area.bottom
            {
                continue;
            }
            blend_pixel(image, px, py, color);
        }
    }
}

fn blend_pixel(image: &mut Image, x: i32, y: i32, color: Color) {
    if x < 0 || y < 0 || x >= i32::from(image.width) || y >= i32::from(image.height) {
        return;
    }
    let alpha = u32::from(color[3]);
    if alpha == 0 {
        return;
    }
    let source = premultiply(color);
    let keep = 255 - alpha;
    let offset = 4 * (y as usize * usize::from(image.width) + x as usize);
    let pixel = &mut image.rgba[offset..offset + 4];
    for channel in 0..3 {
        let under = (u32::from(pixel[channel]) * keep + 127) / 255;
        pixel[channel] = (u32::from(source[channel]) + under).min(255) as u8;
    }
    let under_alpha = (u32::from(pixel[3]) * keep + 127) / 255;
    pixel[3] = (alpha + under_alpha).min(255) as u8;
}
