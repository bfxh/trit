//! Pure-Rust Overtone inference library with an Android JNI bridge.

pub mod audio_io;
pub mod fft;
pub mod jni_bridge;
pub mod model;
pub mod par;
pub mod pipeline;
pub mod spectral;

pub const VERSION: &str = env!("CARGO_PKG_VERSION");