//! MyCert desktop — gestione certificati Smallstep CA (macOS, Linux, Windows).
#![cfg_attr(all(windows, not(debug_assertions)), windows_subsystem = "windows")]

mod app;
mod certs;
mod config;
mod ops;

fn main() -> eframe::Result {
    let options = eframe::NativeOptions {
        viewport: eframe::egui::ViewportBuilder::default()
            .with_title("MyCert")
            .with_inner_size([1180.0, 720.0])
            .with_min_inner_size([820.0, 480.0]),
        ..Default::default()
    };
    eframe::run_native("MyCert", options, Box::new(|cc| Ok(Box::new(app::MyCertApp::new(cc)))))
}
