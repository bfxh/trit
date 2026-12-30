#[path = "safe_path/inner.rs"]
pub(crate) mod inner;
pub use inner::resolve_existing;
