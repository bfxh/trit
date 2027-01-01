#[path = "plot_pack/scenes.rs"]
mod scenes;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    scenes::run()
}
