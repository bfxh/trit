//! 发布级 2D/3D 科学绘图扩展：TrueType 字体与排版、光照、裁剪、交互、
//! 更多数据格式、导出、色图、等值线、向量场、CSV、基准与跨平台像素回归。

mod clip;
mod csv;
mod export;
mod feature_gate;
mod fields;
mod interaction;
mod labels;
mod palettes;
mod ply_binary;
mod shading;
mod stl;
mod text;
mod ttf;

pub use clip::{ClipPlane, clip_scene};
pub use csv::{parse_csv_matrix, read_csv_matrix};
pub use export::{encode_bmp, encode_png, write_bmp, write_png};
pub use feature_gate::FeatureGate;
pub use fields::{ContourSegment, contour_line_batch, contour_segments, quiver, streamlines};
pub use interaction::{CameraController, Modifiers, ViewPreset, controller_clip};
pub use labels::{PlacedLabel, axes_labels, draw_axes_labels, draw_colorbar, draw_legend};
pub use palettes::{ColorMapPreset, color_map_from_name};
pub use ply_binary::{parse_ply_binary, read_ply_binary};
pub use shading::{Lighting, VolumeShading, face_normals, shade_mesh, vertex_normals};
pub use stl::{parse_stl, read_stl};
pub use text::{TextAlign, TextMetrics, TextStyle, draw_text, measure_text, wrap_text};
pub use ttf::{Font, GlyphBitmap};
