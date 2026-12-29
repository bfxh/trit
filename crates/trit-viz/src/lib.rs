#![doc = include_str!("../README.md")]
#![forbid(unsafe_code)]
#![deny(missing_docs)]
mod camera;
mod error;
mod ext;
mod image;
mod math;
mod raster;
mod scene;
pub use camera::{Camera, Projection};
pub use error::{Error, MAX_PIXELS};
pub use ext::*;
pub use image::Image;
pub use math::{Mat4, Vec3};
pub use scene::{LineBatch, Mesh, PointBatch, Scene3D, Vertex3};
pub use trit_ui::Color;
