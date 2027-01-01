//! 七字实例流、持久缓冲 UI 管线与 3D 网格管线。
//!
//! [`encode`] / [`decode`] 与 WGSL 不依赖图形设备；开启 `gpu` 特性后，
//! `Renderer` 用持久环形缓冲绘制 UI，`SceneRenderer` 绘制带深度和光照的 3D 网格。
mod codec;
pub use codec::{Error, STRIDE, Stream, decode, encode, encode_into};

/// UI 七字实例流的 WGSL 入口：`vs_main` / `fs_main`。
pub const WGSL: &str = include_str!("ui.wgsl");

/// 3D 网格管线的 WGSL 入口：`vs_main` / `fs_main`。
pub const SCENE_WGSL: &str = include_str!("scene.wgsl");

#[cfg(feature = "gpu")]
mod renderer;
#[cfg(feature = "gpu")]
pub use renderer::{FRAMES_IN_FLIGHT, RenderStats, Renderer};

#[cfg(feature = "gpu")]
mod scene_renderer;
#[cfg(feature = "gpu")]
pub use scene_renderer::{DEPTH_FORMAT, GpuMesh, SceneRenderer, SceneStats};
