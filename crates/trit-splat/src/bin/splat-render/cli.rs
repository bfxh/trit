//! splat-render 的 CLI 辅助：参数取值、SH 裁剪、背景色与 PNG 落盘。

#[path = "cli/args.rs"]
mod args;
#[path = "cli/background.rs"]
mod background;
#[path = "cli/gt.rs"]
mod gt;
#[path = "cli/png.rs"]
mod png;
#[path = "cli/sh.rs"]
mod sh;

pub use args::{flag, value};
pub use background::background;
pub use gt::decode_gt_rgb;
pub use png::write_png;
pub use sh::truncate_sh;
