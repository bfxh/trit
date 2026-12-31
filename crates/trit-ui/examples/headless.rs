//! 数制查看器。可选的位置参数为新的 PPM 文件路径。
#![forbid(unsafe_code)]

use std::{
    error::Error,
    fs::File,
    io::{BufWriter, Write},
    path::Path,
};
mod inspector;
use inspector::Inspector;
use trit_ui::{
    gpu::{decode, encode},
    number::System::{self, Balanced, Base},
    rasterize,
};

fn ppm(path: &Path, width: u16, height: u16, bytes: &[u8]) -> std::io::Result<()> {
    let mut out = BufWriter::new(File::create_new(path)?);
    writeln!(out, "P6\n{width} {height}\n255")?;
    for pixel in bytes.as_chunks::<4>().0 {
        out.write_all(&pixel[..3])?;
    }
    out.flush()
}

fn main() -> Result<(), Box<dyn Error>> {
    let mut app = Inspector::new();
    for input in app.sequence() {
        let events = app.send(input);
        println!("{input:?} -> {events:?}");
    }
    assert_eq!(app.value, 46);
    for a in app.ui.accessibility() {
        let b = a.bounds;
        let xy = |sys: System<'_>| {
            format!(
                "({},{})",
                sys.format(b.x.into()).unwrap(),
                sys.format(b.y.into()).unwrap()
            )
        };
        println!(
            "{:?} <- {:?} {:?} {:?} {}x{} dec={} bal={} hex={} focusable={} focused={}",
            a.id,
            a.parent,
            a.role,
            a.label,
            b.w,
            b.h,
            xy(Base(10)),
            xy(Balanced),
            xy(Base(16)),
            a.focusable,
            a.focused
        );
    }
    let frame = app.ui.frame();
    let stream = encode(&frame)?;
    let decoded = decode(&stream)?;
    assert_eq!(decoded, frame);
    let rgba = rasterize(&frame)?;
    assert_eq!(rgba, rasterize(&decoded)?);
    let checksum = rgba.iter().fold(0xcbf29ce484222325u64, |h, b| {
        (h ^ u64::from(*b)).wrapping_mul(0x100000001b3)
    });
    println!(
        "value={} quads={} words={} rgba8 fnv1a={checksum:016x}",
        app.value,
        frame.quads.len(),
        stream.words.len()
    );
    if let Some(path) = std::env::args_os().nth(1) {
        ppm(Path::new(&path), frame.width, frame.height, &rgba)?;
    }
    Ok(())
}
