# trit-viz

`trit-viz` is an experimental 3D scientific visualization kernel built on `trit-ui` (an L2 algorithm library, `publish = false`). By default it uses only the Rust standard library and forbids unsafe; the first version completes the CPU reference rasterizer and outputs row-major premultiplied RGBA8 in the same format as `trit-ui`, so a 2D HUD can be composited directly on top.

## Minimal example

```rust
use trit_viz::{Camera, PointBatch, Scene3D};

let camera = Camera::orthographic(
    [0.0, 0.0, 5.0],
    [0.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    1.0,
    0.1,
    20.0,
)?;
let mut scene = Scene3D::new(160, 120, camera)?;
scene.add_points(PointBatch::uniform(&[[0.0, 0.0, 0.0]], [255, 0, 0, 255], 1));
let image = scene.render_cpu()?;
assert_eq!(image.pixel(79, 59), Some([255, 0, 0, 255]));
# Ok::<(), Box<dyn std::error::Error>>(())
```

Run from the repository root:

```sh
cargo run -p trit-viz --example headless3d
cargo run -p trit-viz --example headless3d -- viz3d.ppm
cargo test -p trit-viz
cargo clippy -p trit-viz --all-targets -- -D warnings
```

The example draws a set of 3D scatter points, coordinate-axis segments and a parametric-surface triangle mesh, then overlays a `trit-ui` title and color bar; without an output path it only prints dimensions, a pixel checksum and primitive counts. When a PPM path is passed, the file must not already exist.

## Coordinates and camera

- Right-handed coordinate system; the camera is at `eye`, looks at `target`, views along camera-space `-Z`, and uses `up` to disambiguate the up direction.
- The near and far plane parameters `near` and `far` are positive distances along the view direction and must satisfy `0 < near < far`.
- `Projection::Orthographic` uses `half_height` for the viewport half-height; the horizontal extent follows the aspect ratio.
- `Projection::Perspective` uses the vertical field of view `fov_y_deg` in degrees.
- Projected NDC: x and y are in `[-1, 1]`, z is in `[0, 1]`, where 0 is the near plane and 1 is the far plane.
- Transforms, clipping and depth interpolation all use `f64`; screen rasterization samples integer pixel centers, with the pixel origin at the top-left corner.

## Primitives and rendering

`Scene3D` stores width, height, camera, background color and three kinds of batches:

| Type | Contents | Drawing rule |
| --- | --- | --- |
| `PointBatch` | Vertex pool and a uniform radius (pixels) | Screen disc; covered when the distance from a pixel center to the projected point is no greater than the radius |
| `LineBatch` | Vertex pool, paired indices, line width (pixels) | Screen capsule; covered when the distance from a pixel center to the segment is no greater than half the width; depth and color interpolate along the screen parameter |
| `Mesh` | Vertex pool and indices grouped in threes | No back-face culling; homogeneous clipping followed by fan triangulation, z-buffer and barycentric interpolation |

All vertex colors are straight RGBA8; output is premultiplied RGBA8. Before writing a pixel, the depth is compared with the z-buffer and only a smaller depth passes; when updated, the pixel is composited over existing content with source-over. There is no alpha sorting or OIT, so translucent primitives still write depth and can occlude later primitives; scientific plots should use opaque colors by default.

Clipping happens in homogeneous space: each primitive is clipped against the six half-spaces `x ± w`, `y ± w`, `z` and `w - z`; segments use endpoint-interval clipping, and triangles use Sutherland–Hodgman to produce a polygon that is fan-triangulated. A camera or any vertex containing NaN or infinity returns `Error::NonFinite`; out-of-range indices, index counts that are not multiples of the stride, zero dimensions or exceeding `MAX_PIXELS` return the corresponding errors.

## Compositing with a 2D HUD

`Scene3D::render_cpu_with_hud(&mut trit_ui::Ui)` first renders 3D, then obtains `Ui::frame()`, rasterizes it through `trit_ui::rasterize` into a premultiplied layer, and performs per-pixel source-over with `Image::composite_over`. The UI viewport dimensions must match the scene width and height. `Image::composite_over` also accepts any same-size premultiplied RGBA8 layer.

## Boundaries

The current version implements only the CPU reference path: there is no lighting, texturing, volume data, alpha sorting, antialiasing, system-font text or text-annotation API; the optional wgpu 3D pipeline is left to the second phase and must be validated separately against real GPU results. Meshes use a per-triangle CPU loop and target correctness reference and small scientific plots rather than a high-performance engine.