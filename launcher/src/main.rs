#![windows_subsystem = "windows"]

use eframe::{
    NativeOptions,
    egui::{IconData, ViewportBuilder},
};
use noita_ew_launcher::app::App;

fn main() -> eframe::Result {
    let icon = image::load_from_memory(include_bytes!("../../noita_proxy/assets/icon.png"))
        .expect("the icon is a valid image")
        .to_rgba8();
    let icon = IconData {
        width: icon.width(),
        height: icon.height(),
        rgba: icon.into_vec(),
    };
    eframe::run_native(
        "Noita Entangled Worlds Launcher",
        NativeOptions {
            viewport: ViewportBuilder::default()
                .with_inner_size([600.0, 520.0])
                .with_min_inner_size([460.0, 380.0])
                .with_icon(icon),
            centered: true,
            ..Default::default()
        },
        Box::new(|cc| Ok(Box::new(App::new(&cc.egui_ctx)))),
    )
}
