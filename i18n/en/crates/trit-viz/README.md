# trit-viz

`trit-viz` is an experimental 3D scientific visualization kernel built on `trit-ui` (an L2 algorithm library, `publish = false`). By default it pulls in no third-party rendering/parsing dependencies, routes file output through the workspace `trit-fsguard` output gate and forbids unsafe; the CPU reference rasterizer outputs row-major premultiplied RGBA8 in the same format as `trit-ui`, so a 2D HUD can be composited directly on top, and it also provides scientific plotting, rendering quality options and volume/mesh-file capabilities.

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
cargo run -p trit-viz --example plot3d
cargo run -p trit-viz --example plot3d -- plot3d.ppm
cargo run -p trit-viz --example publication
cargo run -p trit-viz --example font_sheet
cargo run -p trit-viz --example curves -- curves.png curves-log.png
cargo run -p trit-viz --example chart -- chart.png histogram.png
cargo run -p trit-viz --example heatmap -- heatmap.png figure.png
cargo run -p trit-viz --example figure_layout -- figure_layout.png
cargo run -p trit-viz --example plot_pack
cargo run -p trit-viz --example volume -- volume.png
cargo run -p trit-viz --example surface3d -- surface3d.png
cargo run -p trit-viz --example slices -- slices.png
cargo run -p trit-viz --example slice_plane -- slice_plane.png
cargo run -p trit-viz --example mesh_export -- mesh
cargo run -p trit-viz --example gif_animation -- animation.gif
cargo run -p trit-viz --example bench_viz
cargo test -p trit-viz
cargo clippy -p trit-viz --all-targets -- -D warnings
```

`headless3d` draws 3D scatter points, hand-built axis segments and a parametric surface; `plot3d` demonstrates axis grids, a scalar color map, a color bar, a legend and 2×2 supersampled anti-aliasing. Without an output path both examples only print dimensions, a pixel checksum and primitive counts; when a PPM path is passed, the file must not already exist. `publication` renders a 640×480 surface with real-font annotations, normals and lighting, a plasma color map, a color bar and a legend and writes PNG/BMP; `font_sheet` writes a font sheet covering Latin, accents, Greek, CJK, wrapping and alignment; `curves` demonstrates `Plot1D` multi-series lines, scatter error bars, legends and a logarithmic axis and writes PNG files; `chart` demonstrates a `Chart` band, right-hand secondary axis, minor ticks and text/arrow annotations plus a `BarSeries::histogram` and writes PNG files; `heatmap` demonstrates `Heatmap` color fields, a color bar and `Figure` multi-panel layout and writes PNG files; `figure_layout` demonstrates `FigureCell` row/column spans and unequal row/column weights and writes PNG; `volume` demonstrates `Plot3D` direct volume rendering, isosurface overlay, volume gradient lighting, a color bar, a legend and true-type 3D axes and writes PNG; `surface3d` demonstrates a `Surface3D` regular-grid surface, automatic axes, lighting, a color bar and a legend and writes PNG; `slices` demonstrates orthogonal volume slices, automatic axes, lighting, a color bar and a legend and writes PNG; `slice_plane` demonstrates an arbitrary-direction oblique slice, bounds-box clipping, automatic axes, lighting, a color bar and a legend and writes PNG; `mesh_export` builds a sinc surface mesh with `Surface3D` and, given a path prefix, writes `.obj`, `.stl` and little-endian binary `.ply`; `gif_animation` uses `Heatmap` to render a 24-frame traveling wave heatmap and demonstrates `encode_gif`/`write_gif` GIF89a animation export (420×320, 6 centiseconds per frame, infinite loop) by writing a GIF; `plot_pack` demonstrates `Heatmap` layers with `ContourLayer` / `QuiverLayer` / `StreamlineLayer`, horizontal `BoxSeries` / `ViolinSeries` distributions with overlaid points, vector export with `Plot1D`/`Chart`/`Heatmap`/`Figure`, and `ContourSeries` / `ErrorBandSeries` / `StepSeries` overlay layers, writing PNG and SVG files; `bench_viz` prints build and render timings for a large mesh, 2× supersampling and a 128³ isosurface.

## Coordinates and camera

- Right-handed coordinate system; the camera is at `eye`, looks at `target`, views along camera-space `-Z`, and uses `up` to disambiguate the up direction.
- The near and far plane parameters `near` and `far` are positive distances along the view direction and must satisfy `0 < near < far`.
- `Projection::Orthographic` uses `half_height` for the viewport half-height; the horizontal extent follows the aspect ratio.
- `Projection::Perspective` uses the vertical field of view `fov_y_deg` in degrees.
- Projected NDC: x and y are in `[-1, 1]`, z is in `[0, 1]`, where 0 is the near plane and 1 is the far plane.
- Transforms, clipping and depth interpolation all use `f64`; screen rasterization samples integer pixel centers, with the pixel origin at the top-left corner.
- `CameraRig` provides orbit interaction: `orbit` adds yaw/pitch, `zoom` changes the orthographic half-height or perspective distance, and `pan` moves the target in the screen plane; pitch is limited to `(-90°, 90°)`.

## Primitives and rendering

`Scene3D` stores width, height, camera, background color and three kinds of batches:

| Type | Contents | Drawing rule |
| --- | --- | --- |
| `PointBatch` | Vertex pool and a uniform radius (pixels) | Screen disc; covered when the distance from a pixel center to the projected point is no greater than the radius |
| `LineBatch` | Vertex pool, paired indices, line width (pixels) | Screen capsule; covered when the distance from a pixel center to the segment is no greater than half the width; depth and color interpolate along the screen parameter |
| `Mesh` | Vertex pool and indices grouped in threes | No back-face culling; homogeneous clipping followed by fan triangulation, z-buffer and barycentric interpolation |

All vertex colors are straight RGBA8; output is premultiplied RGBA8. Opaque primitives write the z-buffer directly; translucent primitives are first collected as per-pixel fragments, then grouped by pixel, sorted from far to near by depth and composited, so transparent object order is independent of draw order and never occludes opaque objects. Translucent fragments do not write the z-buffer; each fragment occupies one record, so very large transparent meshes should be limited in size.

`Scene3D::render_cpu` keeps default behavior: single sampling and no back-face culling. Use `RenderOptions` when quality options are needed:

```rust
use trit_viz::{Antialias, RenderOptions};
# use trit_viz::{Camera, Scene3D};
# let camera = Camera::orthographic(
#     [0.0, 0.0, 5.0], [0.0, 0.0, 0.0], [0.0, 1.0, 0.0], 1.0, 0.1, 20.0,
# )?;
# let scene = Scene3D::new(160, 120, camera)?;
let options = RenderOptions::new()
    .with_antialias(Antialias::Supersample2)
    .with_backface_culling(true);
let image = options.render(&scene)?;
# Ok::<(), Box<dyn std::error::Error>>(())
```

`Antialias::Supersample2` renders with 2×2 supersampling and box-downsamples premultiplied RGBA8; back-face culling uses counter-clockwise vertex winding, with the view direction for orthographic cameras and the fragment-to-eye direction for perspective cameras. `RenderOptions::render_with_frame` can then composite a same-size `trit_ui::Frame` onto the image.

Clipping happens in homogeneous space: each primitive is clipped against the six half-spaces `x ± w`, `y ± w`, `z` and `w - z`; segments use endpoint-interval clipping, and triangles use Sutherland–Hodgman to produce a polygon that is fan-triangulated. A camera or any vertex containing NaN or infinity returns `Error::NonFinite`; out-of-range indices, index counts that are not multiples of the stride, zero dimensions or exceeding `MAX_PIXELS` return the corresponding errors.

## Scientific plotting

- `ColorMap` provides `viridis`, `coolwarm`, `grayscale` and custom color stops; `sample(t)` clamps `t` to `[0, 1]` and interpolates linearly between stops.
- `Axes3D` builds three axes, a box frame, three background grid planes and tick marks from a bounding box; `tick_values` returns linear ticks and `lines` builds a `LineBatch`.
- `Axes3D::overlay` projects tick values and axis titles into a 3×5 ASCII text layer on a `trit_ui::Frame`, skipping points outside the viewport.
- `paint_colorbar` draws a vertical color bar with three tick labels, `paint_legend` draws a legend background, swatches and labels, and `paint_text` draws arbitrary ASCII annotation text.
- `composite_frame` rasterizes a display list and source-over composites it onto an existing `Image`; `RenderOptions::render_with_frame` combines rendering and overlay in one step.

## Volume data and mesh files

A `Volume` stores a regular-grid scalar field (`dims`, `values`, `origin`, `spacing`):

- `slice(axis, index, &map)` extracts a triangle mesh of the slice perpendicular to the X/Y/Z axis, with vertex colors mapped from scalar values through the color map; `slice_at(axis, position, &map)` extracts a world-coordinate slice with linear interpolation along the normal axis, `slice_at_range` accepts an explicit range, and `world_bounds` returns the world bounding box.
- `isosurface(level, &map)` extracts an isosurface with marching tetrahedra; each cube is split into 6 tetrahedra to avoid ambiguous Marching Cubes faces, and vertices are deduplicated by grid edge.

Mesh file interfaces support reading and export:

- `parse_obj` / `read_obj` / `encode_obj` / `write_obj`: read `v` and `f`, supporting polygonal fan triangulation, negative indices, `v/vt/vn` index syntax and optional vertex colors, and ignoring material, normal and texture statements; export writes `f64` vertex coordinates, normalized RGB vertex colors and triangular `f` faces.
- `parse_ply` / `read_ply`: read ASCII PLY `x/y/z`, optional `red/green/blue` colors and polygonal faces; binary PLY and unsupported elements are rejected.
- `parse_ply_binary` / `read_ply_binary` / `encode_ply_binary` / `write_ply_binary`: read and write little-endian binary PLY (`float x/y/z`, `uchar red/green/blue` and triangle index lists).
- `parse_stl` / `read_stl` / `encode_stl_binary` / `write_stl` / `encode_stl_ascii` / `write_stl_ascii`: parse ASCII/binary STL; export binary STL (with geometric face normals) or ASCII STL; STL does not store vertex colors.

Data parsing, volume and plotting parameter errors use `DataError`; inputs must be finite, a `Volume` needs at least 2 samples per axis, and an `Axes3D` tick interval count must be from 1 to 32.

## Publication extensions

`trit_viz::ext::advanced` provides publication-oriented capabilities for papers and reports while pulling in no external rendering/parsing dependencies by default (file output goes through the `trit-fsguard` gate):

- **TrueType text and layout**: `Font::parse` reads zero-dependency TrueType (`glyf` simple/composite glyphs, `cmap` formats 4/12) and rejects OTTO/CFF/TTC; `TextStyle`, `measure_text`, `wrap_text` and `draw_text` support UTF-8, 4×4 subpixel coverage, wrapping and left/center/right alignment; `axes_labels`, `draw_axes_labels`, `draw_colorbar` and `draw_legend` lay out titles, collision-avoided ticks, color bars and legends.
- **Normals and lighting**: `Lighting` provides directional light, ambient light, diffuse shading and two-sided lighting; `vertex_normals`, `face_normals` and `shade_mesh` support smooth or flat shading, and `VolumeShading::shaded_isosurface` lights volume isosurfaces.
- **Clipping and interaction**: `ClipPlane` and `clip_scene` clip points, segments and triangles; `CameraController` maps pointer drags, scroll, preset views (`ViewPreset`), keyboard input and orthographic/perspective toggling onto `CameraRig`; `FeatureGate` combines camera, render options, clip plane and axis labels as a publication-level rendering entry point.
- **Data and export**: `ColorMapPreset` adds `plasma`, `inferno`, `magma` and `turbo` (seven presets together with `viridis`, `coolwarm` and `grayscale`), and `color_map_from_name` looks maps up by name; `contour_segments`, `contour_line_batch`, `quiver` and `streamlines` generate contour lines, vector rods and streamlines; `parse_csv_matrix` reads numeric CSV; `parse_npy` / `read_npy` read `.npy` 1.0/2.0/3.0 with zero dependencies (`f4/f8`, `i1/i2/i4/i8`, `u1/u2/u4/u8`, `b1`, both byte orders, Fortran-to-C conversion); `parse_ply_binary` and `parse_stl` support little-endian binary PLY and ASCII/binary STL; `encode_obj` / `write_obj`, `encode_ply_binary` / `write_ply_binary` and `encode_stl_binary` / `encode_stl_ascii` / `write_stl` / `write_stl_ascii` export OBJ, little-endian binary PLY and ASCII/binary STL meshes; `encode_png` / `write_png` write zero-dependency RGBA8 PNG (stored deflate), and `encode_bmp` / `write_bmp` write 24-bit BMP; `encode_gif` / `write_gif` write infinite-loop GIF89a animations with per-frame `delay_cs` delays, `alpha < 128` transparency, a global median-cut palette built from an exact-color histogram (up to 255 opaque colors) and 8-bit LZW compression; `SvgScene` / `SvgElement` provide an independent vector scene representation, and `encode_svg` / `write_svg` write zero-dependency SVG with text converted to TrueType outline paths.
- **1D curve plots**: `CurveSeries` and `Plot1D` render multi-series lines and scatter points, symmetric x/y error bars, automatic or explicit ranges, linear and Log10 axes, automatic ticks, grids, titles/axis labels, legends and NaN/Inf line breaks into a premultiplied RGBA8 `Image`.
- **Publication 1D/2D charts**: `Chart` extends `Plot1D` with `BarSeries` vertical bars and equal-width frequency histograms (`BarSeries::histogram`, with configurable baseline and translucent fills), `BandSeries` `fill_between` shaded bands (broken at NaN/Inf), a `SecondaryAxis` right-hand dual axis (linear/Log10 and explicit range), minor ticks (`with_minor_ticks`) and `ChartAnnotation` text/arrow callouts; bars, bands, primary curves and secondary curves composite in layer order, the automatic legend covers every labeled layer, and validation checks non-finite values, bar width/baseline, positive logarithmic ranges and band ordering; `BoxSeries` and `ViolinSeries` (`with_box` / `with_violin`) add Tukey box plots and Gaussian-KDE violins with `DistributionOrientation` horizontal layouts, logarithmic value/category axes and deterministic `with_points` scatter overlays; `ContourSeries` (`with_contour`), `ErrorBandSeries` (`with_error_band`) and `StepSeries` / `StepStyle` (`with_step`) add contour, error-band and step-line layers, and `Chart::to_svg` exports a vector SVG scene containing all layers.
- **2D heatmaps and subplots**: `Heatmap` renders matrix or 2D `.npy` data as a pseudocolor field with automatic or explicit value ranges, matrix-index or physical `extent` coordinates, automatic ticks, seven color maps, a right-hand color bar, titles/axis labels and background-colored non-finite cells; `Figure` / `FigurePanel` arrange `Plot1D` and `Heatmap` panels into a subplot grid with a figure title, gaps and `(a)`/`(b)` panel tags; `FigureCell` places a panel at an explicit row/column position with optional spans, unplaced panels auto-fill the first free cell, and `with_col_weights` / `with_row_weights` set positive finite relative column widths and row heights; `QuiverLayer` and `StreamlineLayer` (`with_quiver` / `with_streamlines`) overlay strided arrows and bilinear-interpolated streamlines on a heatmap, `ContourLayer` (`with_contour` / `with_contours`) overlays marching-squares contours, and `HeatmapLayer` unifies the layer types; `Plot1D::to_svg`, `Heatmap::to_svg` and `Figure::to_svg` provide vector export (heatmap cells become rectangles, the color bar is sampled into segments, layers become line segments, and text becomes outline paths; `Figure` panels support curves and heatmaps and return an error for `Plot3D` panels).
- **3D surfaces and data series**: `Surface3D` builds a regular-grid surface from `x`/`y` coordinate vectors and a row-major height matrix, mapping coordinates to world X/Z and height to world Y; `from_fn` samples a closure over a rectangular domain, and `from_npy` reads a 2D `.npy` height matrix; `with_color_map`/`with_range` control height coloring, `bounds` returns the world bounding box, and `mesh` builds an upward-facing colormapped triangle mesh. `Plot3D::with_surface` adds a surface and synchronizes the color map/color-bar range, `with_points` and `with_curve` add 3D points and polylines, and `with_auto_axes` builds an `Axes3D` from the union of geometry and volume bounds with a 5% margin.
- **Direct volume rendering and high-level 3D plots**: `Volume::from_npy` / `from_npy_file` load 3D `.npy` arrays, and `parse_nrrd` / `read_nrrd` load 3D NRRD (`raw`/`ascii`, `uchar/int8/ushort/short/uint/int/float/double`, both byte orders, `origin`, `spacings` and axis-aligned `space directions`); `TransferFunction` / `TransferPoint` define piecewise-linear color and opacity, while `VolumeRenderOptions` combines `VolumeRenderMode::Composite` (front-to-back opacity integration normalized by step size for stable opacity) or `MaxIntensity` (MIP), value range, step size, `Lighting` volume-gradient shading, `IsosurfaceOverlay` surface overlay (12 bisection refinements) and `ClipPlane`; `Volume::render_dvr` ray-marches the volume and respects the camera near/far planes; `Plot3D` unifies camera, `Axes3D`, volume rendering, color map/color bar, legend, lighting, clipping and TrueType layout, `Axes3D::draw_labels` provides real-font 3D tick/axis labels, and `Figure` / `FigurePanel::plot3d` support 3D panels.
- **Volume slices and orthogonal slices**: `Volume::world_bounds` returns the world bounding box, and `Volume::slice_at` / `slice_at_range` extract an axial slice at any world coordinate with linear interpolation between samples and an optional explicit range; `VolumeSlice` describes the slice axis and world position and provides `mesh` to build the slice mesh, `Plot3D::with_slice` / `with_orthoslices` add slice meshes to the scene using the color map and range active at call time and enable the color bar automatically, and `with_volume_rendering(false)` uses `VolumeRenderMode::Disabled` to turn off volume rendering so only slices are shown while the volume still drives automatic axes.
- **Arbitrary oblique slices**: `SlicePlane` defines any world plane (`origin` plus a normalized `normal`); `SlicePlane::mesh` computes the intersection polygon of the plane and the volume bounding box and builds a clipped, color-mapped mesh by trilinear sampling, with high-level entry points `Volume::slice_plane` / `slice_plane_range` and `Plot3D::with_slice_plane`; planes that only touch an edge/corner or miss the volume entirely return an error.

## Compositing with a 2D HUD

`Scene3D::render_cpu_with_hud(&mut trit_ui::Ui)` first renders 3D, then obtains `Ui::frame()`, rasterizes it through `trit_ui::rasterize` into a premultiplied layer, and performs per-pixel source-over with `Image::composite_over`. The UI viewport dimensions must match the scene width and height. `Image::composite_over` also accepts any same-size premultiplied RGBA8 layer; `composite_frame` does the same for an independent `Frame`.

## Boundaries

The current version still implements only the CPU reference path: there is no texturing, shadows or native GPU backend; the optional wgpu 3D pipeline is left to scenarios with a native GPU backend and must be validated separately against real GPU results. TrueType supports simple/composite glyphs with `glyf` outlines and does not support CFF/OTTO/TTC, color fonts or bitmap fonts; lighting is Lambert diffuse plus ambient with no PBR materials or hemisphere light. The legacy 3×5 ASCII text layer remains available, while the new layout API uses real font bitmaps; transparency still uses a per-fragment list, suitable for correctness reference and small scientific plots rather than a high-performance transparency engine; isosurfaces use marching tetrahedra rather than classic Marching Cubes lookup tables; PLY supports ASCII and little-endian binary vertex colors, and OBJ does not import materials or textures; mesh export narrows STL and binary PLY coordinates to `f32`, STL stores no vertex colors, and OBJ/PLY omit the alpha channel. Meshes use a per-triangle CPU loop and target correctness reference and small scientific plots rather than a high-performance engine; `.npy` supports numeric scalar dtypes only (no complex, string, structured/object dtypes or compressed `.npz`), and 1D curve plots are static CPU images with symmetric error bars only and no interactive zoom or pan; `Chart` is likewise a static CPU image, bars are vertical only, minor ticks subdivide existing linear/logarithmic major ticks without separate labels, bands support neither stacking nor automatic curve intersections, box/violin plots require all samples to be positive on a logarithmic value axis and the whisker range to be positive on a logarithmic category axis, violins use a fixed Gaussian KDE without drawn tails, and scatter swarms use deterministic golden-ratio jitter; 2D heatmaps are static CPU images, non-finite values are drawn as missing background and excluded from automatic ranges, vector layers must match the heatmap grid shape and streamline seeds must lie inside `extent`, and contour layers skip grid cells containing NaN/Inf; `Chart::to_svg`, `Plot1D::to_svg`, `Heatmap::to_svg` and `Figure::to_svg` are pure vector exports (text converted to outline paths with no embedded raster), and `Figure::to_svg` supports only curve and heatmap panels and returns an error for `Plot3D` panels; `Figure` uses one uniform gap and grid tracks with optional spans and relative row/column weights, without nested subfigures or per-panel spacing; explicit cells must stay inside the grid and must not overlap. GIF export uses one global palette (up to 255 opaque colors) without dithering or local palettes, maps pixels with `alpha < 128` to transparency, expresses frame delays in centiseconds and always loops forever; it emits static GIF animation only, with no APNG or per-frame delta transparency compositing. NRRD supports only 3D scalars, `raw`/`ascii` encoding and axis-aligned `space directions`, not `gzip`/blocks, 4D data or non-aligned directions; direct volume rendering is a single-threaded CPU ray-marching reference implementation for small-to-medium volumes and scientific figures rather than a real-time engine; the legacy 3×5 ASCII `Axes3D::overlay` remains available, while `Plot3D` and `Axes3D::draw_labels` use TrueType fonts; `Surface3D` supports regular tensor-grid surfaces only (strictly increasing coordinates), not unstructured triangle meshes or adaptive refinement, and `Plot3D::with_auto_axes` adds a uniform margin around the current geometry/volume union bounds; axial volume slices support axis-aligned planes only and positions outside the volume extent return an error; oblique slices clip sampling to the intersection polygon with the volume bounding box, render a single plane, and do not generate capping surfaces or contour lines.
