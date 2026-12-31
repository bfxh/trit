use trit_viz::{ColorMapPreset, Surface3D, write_obj, write_ply_binary, write_stl};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let surface = Surface3D::from_fn((-8.0, 8.0), (-8.0, 8.0), 49, 49, |x, y| {
        let r = (x * x + y * y).sqrt();
        if r == 0.0 { 1.0 } else { r.sin() / r }
    })?
    .with_color_map(ColorMapPreset::Turbo.into());
    let mesh = surface.mesh()?;
    println!(
        "{} vertices, {} triangles",
        mesh.vertices.len(),
        mesh.indices.len() / 3
    );
    if let Some(prefix) = std::env::args().nth(1) {
        write_obj(format!("{prefix}.obj"), &mesh)?;
        write_stl(format!("{prefix}.stl"), &mesh)?;
        write_ply_binary(format!("{prefix}.ply"), &mesh)?;
        println!("wrote {prefix}.obj, {prefix}.stl and {prefix}.ply");
    }
    Ok(())
}
