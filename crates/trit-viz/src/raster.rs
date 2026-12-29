use crate::camera::{Camera, Projection};
use crate::error::Error;
use crate::ext::raster_target::Target;
use crate::image::Image;
use crate::math::{Mat4, Vec3};
use crate::scene::{LineBatch, Mesh, PointBatch, Scene3D, Vertex3};

#[derive(Clone, Copy)]
struct ClipVertex {
    x: f64,
    y: f64,
    z: f64,
    w: f64,
    color: [f64; 4],
}

#[derive(Clone, Copy)]
struct ScreenVertex {
    x: f64,
    y: f64,
    z: f64,
    w: f64,
    color: [f64; 4],
}

pub(crate) fn render(scene: &Scene3D, image: &mut Image) -> Result<(), Error> {
    render_with(scene, image, 1, false)
}

pub(crate) fn render_with(
    scene: &Scene3D,
    image: &mut Image,
    scale: usize,
    cull_backfaces: bool,
) -> Result<(), Error> {
    let mut target = Target::new(image)?;
    let aspect = f64::from(scene.width) / f64::from(scene.height);
    let view_projection = scene.camera.view_projection(aspect);
    for batch in &scene.points {
        draw_points(batch, view_projection, &mut target, scale);
    }
    for batch in &scene.lines {
        draw_lines(batch, view_projection, &mut target, scale);
    }
    for mesh in &scene.meshes {
        draw_mesh(
            mesh,
            view_projection,
            &scene.camera,
            &mut target,
            cull_backfaces,
        );
    }
    target.flush();
    Ok(())
}

fn clip_vertex(vertex: &Vertex3, view_projection: Mat4) -> ClipVertex {
    let [x, y, z, w] = view_projection.transform_point(Vec3::from_array(vertex.position));
    let color = vertex.color;
    ClipVertex {
        x,
        y,
        z,
        w,
        color: [
            f64::from(color[0]),
            f64::from(color[1]),
            f64::from(color[2]),
            f64::from(color[3]),
        ],
    }
}

fn plane_value(vertex: ClipVertex, plane: usize) -> f64 {
    match plane {
        0 => vertex.x + vertex.w,
        1 => vertex.w - vertex.x,
        2 => vertex.y + vertex.w,
        3 => vertex.w - vertex.y,
        4 => vertex.z,
        _ => vertex.w - vertex.z,
    }
}

fn clip_inside(vertex: ClipVertex) -> bool {
    vertex.w > 0.0 && (0..6).all(|plane| plane_value(vertex, plane) >= 0.0)
}

fn lerp_clip(a: ClipVertex, b: ClipVertex, t: f64) -> ClipVertex {
    let u = 1.0 - t;
    ClipVertex {
        x: a.x * u + b.x * t,
        y: a.y * u + b.y * t,
        z: a.z * u + b.z * t,
        w: a.w * u + b.w * t,
        color: [
            a.color[0] * u + b.color[0] * t,
            a.color[1] * u + b.color[1] * t,
            a.color[2] * u + b.color[2] * t,
            a.color[3] * u + b.color[3] * t,
        ],
    }
}

fn clip_polygon(mut polygon: Vec<ClipVertex>) -> Vec<ClipVertex> {
    for plane in 0..6 {
        if polygon.is_empty() {
            break;
        }
        let mut out = Vec::with_capacity(polygon.len() + 1);
        let last = polygon.last().copied().unwrap_or(polygon[0]);
        let mut prev = last;
        let mut prev_distance = plane_value(prev, plane);
        let mut prev_inside = prev_distance >= 0.0;
        for &current in &polygon {
            let current_distance = plane_value(current, plane);
            let current_inside = current_distance >= 0.0;
            if current_inside != prev_inside {
                let denominator = prev_distance - current_distance;
                if denominator != 0.0 {
                    let t = (prev_distance / denominator).clamp(0.0, 1.0);
                    out.push(lerp_clip(prev, current, t));
                }
            }
            if current_inside {
                out.push(current);
            }
            prev = current;
            prev_distance = current_distance;
            prev_inside = current_inside;
        }
        polygon = out;
    }
    polygon
}

fn clip_segment(mut a: ClipVertex, mut b: ClipVertex) -> Option<(ClipVertex, ClipVertex)> {
    for plane in 0..6 {
        let da = plane_value(a, plane);
        let db = plane_value(b, plane);
        let a_inside = da >= 0.0;
        let b_inside = db >= 0.0;
        if a_inside && b_inside {
            continue;
        }
        if !a_inside && !b_inside {
            return None;
        }
        let denominator = da - db;
        if denominator == 0.0 {
            return None;
        }
        let t = (da / denominator).clamp(0.0, 1.0);
        let intersection = lerp_clip(a, b, t);
        if a_inside {
            b = intersection;
        } else {
            a = intersection;
        }
    }
    if a.w <= 0.0 || b.w <= 0.0 {
        None
    } else {
        Some((a, b))
    }
}

fn project(vertex: ClipVertex, width: f64, height: f64) -> Option<ScreenVertex> {
    if !vertex.w.is_finite() || vertex.w <= 0.0 {
        return None;
    }
    let inv_w = 1.0 / vertex.w;
    let ndc_x = vertex.x * inv_w;
    let ndc_y = vertex.y * inv_w;
    let z = vertex.z * inv_w;
    if !ndc_x.is_finite() || !ndc_y.is_finite() || !z.is_finite() {
        return None;
    }
    let x = (ndc_x * 0.5 + 0.5) * width;
    let y = (1.0 - (ndc_y * 0.5 + 0.5)) * height;
    if !x.is_finite() || !y.is_finite() {
        return None;
    }
    Some(ScreenVertex {
        x,
        y,
        z,
        w: vertex.w,
        color: vertex.color,
    })
}

fn draw_points(batch: &PointBatch, view_projection: Mat4, target: &mut Target<'_>, scale: usize) {
    if batch.radius == 0 {
        return;
    }
    let radius = f64::from(batch.radius) * scale as f64;
    let width = target.width as f64;
    let height = target.height as f64;
    for vertex in &batch.vertices {
        let clip = clip_vertex(vertex, view_projection);
        if !clip_inside(clip) {
            continue;
        }
        let Some(screen) = project(clip, width, height) else {
            continue;
        };
        draw_point(target, screen, radius);
    }
}

fn draw_point(target: &mut Target<'_>, vertex: ScreenVertex, radius: f64) {
    if radius <= 0.0 {
        return;
    }
    let width = target.width;
    let height = target.height;
    let max_x = width as f64 - 1.0;
    let max_y = height as f64 - 1.0;
    let min_x = (vertex.x - radius).floor().clamp(0.0, max_x) as usize;
    let max_px = (vertex.x + radius).ceil().clamp(0.0, max_x) as usize;
    let min_y = (vertex.y - radius).floor().clamp(0.0, max_y) as usize;
    let max_py = (vertex.y + radius).ceil().clamp(0.0, max_y) as usize;
    let radius_squared = radius * radius;
    for y in min_y..=max_py {
        let py = y as f64 + 0.5;
        for x in min_x..=max_px {
            let px = x as f64 + 0.5;
            let dx = px - vertex.x;
            let dy = py - vertex.y;
            if dx * dx + dy * dy <= radius_squared {
                target.write(y * width + x, vertex.z, vertex.color);
            }
        }
    }
}

fn draw_lines(batch: &LineBatch, view_projection: Mat4, target: &mut Target<'_>, scale: usize) {
    if batch.width == 0 {
        return;
    }
    let width_px = f64::from(batch.width) * scale as f64;
    let width = target.width as f64;
    let height = target.height as f64;
    for pair in batch.indices.as_chunks::<2>().0 {
        let a = clip_vertex(&batch.vertices[pair[0] as usize], view_projection);
        let b = clip_vertex(&batch.vertices[pair[1] as usize], view_projection);
        let Some((a, b)) = clip_segment(a, b) else {
            continue;
        };
        let (Some(a), Some(b)) = (project(a, width, height), project(b, width, height)) else {
            continue;
        };
        draw_line(target, &a, &b, width_px);
    }
}

fn draw_line(target: &mut Target<'_>, a: &ScreenVertex, b: &ScreenVertex, line_width: f64) {
    let half = (line_width * 0.5).max(0.5);
    let dx = b.x - a.x;
    let dy = b.y - a.y;
    let length_squared = dx * dx + dy * dy;
    if !length_squared.is_finite() {
        return;
    }
    if length_squared <= 1e-24 {
        draw_point(target, *a, half);
        return;
    }
    let width = target.width;
    let height = target.height;
    let max_x = width as f64 - 1.0;
    let max_y = height as f64 - 1.0;
    let min_x = (a.x.min(b.x) - half).floor().clamp(0.0, max_x) as usize;
    let max_px = (a.x.max(b.x) + half).ceil().clamp(0.0, max_x) as usize;
    let min_y = (a.y.min(b.y) - half).floor().clamp(0.0, max_y) as usize;
    let max_py = (a.y.max(b.y) + half).ceil().clamp(0.0, max_y) as usize;
    let radius_squared = half * half;
    for y in min_y..=max_py {
        let py = y as f64 + 0.5;
        for x in min_x..=max_px {
            let px = x as f64 + 0.5;
            let t = (((px - a.x) * dx + (py - a.y) * dy) / length_squared).clamp(0.0, 1.0);
            let qx = a.x + dx * t;
            let qy = a.y + dy * t;
            let ex = px - qx;
            let ey = py - qy;
            if ex * ex + ey * ey <= radius_squared {
                let z = a.z + (b.z - a.z) * t;
                let color = line_color(a, b, t);
                target.write(y * width + x, z, color);
            }
        }
    }
}

fn line_color(a: &ScreenVertex, b: &ScreenVertex, t: f64) -> [f64; 4] {
    let wa = (1.0 - t) / a.w;
    let wb = t / b.w;
    let sum = wa + wb;
    if sum <= 0.0 || !sum.is_finite() {
        return a.color;
    }
    let mut color = [0.0; 4];
    for (slot, index) in color.iter_mut().zip(0..4) {
        *slot = (a.color[index] * wa + b.color[index] * wb) / sum;
    }
    color
}

fn draw_mesh(
    mesh: &Mesh,
    view_projection: Mat4,
    camera: &Camera,
    target: &mut Target<'_>,
    cull_backfaces: bool,
) {
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let v0 = &mesh.vertices[triangle[0] as usize];
        let v1 = &mesh.vertices[triangle[1] as usize];
        let v2 = &mesh.vertices[triangle[2] as usize];
        if cull_backfaces {
            let p0 = Vec3::from_array(v0.position);
            let p1 = Vec3::from_array(v1.position);
            let p2 = Vec3::from_array(v2.position);
            let normal = (p1 - p0).cross(p2 - p0);
            let eye = camera.eye();
            let toward_eye = match camera.projection() {
                Projection::Orthographic { .. } => (eye - camera.target())
                    .normalized()
                    .unwrap_or(Vec3::new(0.0, 0.0, 1.0)),
                Projection::Perspective { .. } => eye - (p0 + p1 + p2) / 3.0,
            };
            if normal.dot(toward_eye) <= 0.0 {
                continue;
            }
        }
        let vertices = [
            clip_vertex(v0, view_projection),
            clip_vertex(v1, view_projection),
            clip_vertex(v2, view_projection),
        ];
        let polygon = clip_polygon(vertices.to_vec());
        if polygon.len() < 3 {
            continue;
        }
        let mut screen = Vec::with_capacity(polygon.len());
        for vertex in polygon {
            let Some(projected) = project(vertex, target.width as f64, target.height as f64) else {
                screen.clear();
                break;
            };
            screen.push(projected);
        }
        if screen.len() < 3 {
            continue;
        }
        for index in 1..screen.len() - 1 {
            let (first, second, third) = (screen[0], screen[index], screen[index + 1]);
            draw_triangle(target, &first, &second, &third);
        }
    }
}

fn edge(a: &ScreenVertex, b: &ScreenVertex, px: f64, py: f64) -> f64 {
    (b.x - a.x) * (py - a.y) - (b.y - a.y) * (px - a.x)
}

fn is_top_left(a: &ScreenVertex, b: &ScreenVertex) -> bool {
    let dy = b.y - a.y;
    let dx = b.x - a.x;
    dy > 0.0 || (dy == 0.0 && dx < 0.0)
}

fn edge_inside(value: f64, top_left: bool) -> bool {
    if value.is_nan() {
        return false;
    }
    if value > 0.0 {
        true
    } else if value < 0.0 {
        false
    } else {
        top_left
    }
}

fn draw_triangle(
    target: &mut Target<'_>,
    first: &ScreenVertex,
    second: &ScreenVertex,
    third: &ScreenVertex,
) {
    let a = *first;
    let mut b = *second;
    let mut c = *third;
    let mut area = edge(&a, &b, c.x, c.y);
    if !area.is_finite() || area.abs() <= 1e-12 {
        return;
    }
    if area < 0.0 {
        std::mem::swap(&mut b, &mut c);
        area = -area;
    }
    let top_left_0 = is_top_left(&b, &c);
    let top_left_1 = is_top_left(&c, &a);
    let top_left_2 = is_top_left(&a, &b);
    let width = target.width;
    let height = target.height;
    let max_x = width as f64 - 1.0;
    let max_y = height as f64 - 1.0;
    let min_x = a.x.min(b.x).min(c.x).floor().clamp(0.0, max_x) as usize;
    let max_px = a.x.max(b.x).max(c.x).ceil().clamp(0.0, max_x) as usize;
    let min_y = a.y.min(b.y).min(c.y).floor().clamp(0.0, max_y) as usize;
    let max_py = a.y.max(b.y).max(c.y).ceil().clamp(0.0, max_y) as usize;
    let inverse_area = 1.0 / area;
    for y in min_y..=max_py {
        let py = y as f64 + 0.5;
        for x in min_x..=max_px {
            let px = x as f64 + 0.5;
            let e0 = edge(&b, &c, px, py);
            let e1 = edge(&c, &a, px, py);
            let e2 = edge(&a, &b, px, py);
            if !edge_inside(e0, top_left_0)
                || !edge_inside(e1, top_left_1)
                || !edge_inside(e2, top_left_2)
            {
                continue;
            }
            let w0 = e0 * inverse_area;
            let w1 = e1 * inverse_area;
            let w2 = e2 * inverse_area;
            let z = w0 * a.z + w1 * b.z + w2 * c.z;
            let color = triangle_color(&a, &b, &c, w0, w1, w2);
            target.write(y * width + x, z, color);
        }
    }
}

fn triangle_color(
    a: &ScreenVertex,
    b: &ScreenVertex,
    c: &ScreenVertex,
    w0: f64,
    w1: f64,
    w2: f64,
) -> [f64; 4] {
    let p0 = w0 / a.w;
    let p1 = w1 / b.w;
    let p2 = w2 / c.w;
    let sum = p0 + p1 + p2;
    if sum <= 0.0 || !sum.is_finite() {
        return a.color;
    }
    let mut color = [0.0; 4];
    for (slot, index) in color.iter_mut().zip(0..4) {
        *slot = (a.color[index] * p0 + b.color[index] * p1 + c.color[index] * p2) / sum;
    }
    color
}
