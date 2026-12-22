//! MyCert desktop — gestione certificati Smallstep CA (macOS, Linux, Windows).
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod certs;
mod commands;
mod config;
mod export;
mod ops;
mod setup;

fn main() {
    tauri::Builder::default()
        .manage(commands::Sessione::default())
        .invoke_handler(tauri::generate_handler![
            commands::stato,
            commands::ca_health,
            commands::configura_ca,
            commands::dettagli,
            commands::emetti,
            commands::rigenera,
            commands::rigenera_scaduti,
            commands::rinnova,
            commands::elimina,
            commands::backup,
            commands::esporta,
            commands::esporta_ca,
            commands::apri_esportati,
            commands::apri_cartella,
            commands::salva_config,
            commands::verifica_step,
            commands::salva_password,
            commands::dimentica_password,
            commands::registro,
            commands::percorso_log,
            commands::setup_stato,
            commands::installa_step,
            commands::provisioner_jwk,
            commands::verifica_password,
            commands::installa_root,
        ])
        .run(tauri::generate_context!())
        .expect("errore all'avvio di MyCert");
}
