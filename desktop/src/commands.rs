//! Comandi esposti all'interfaccia web (window.__TAURI__.core.invoke).
//!
//! Le operazioni che chiamano `step` girano in un thread separato
//! (`spawn_blocking`) per non bloccare la finestra.

use std::sync::Mutex;

use serde::Serialize;
use tauri::State;

use crate::certs::{self, CertInfo, Stato};
use crate::config::{self, Config};
use crate::export;
use crate::ops::{self, Password, Step};
use crate::setup;

/// Codice d'errore che l'interfaccia riconosce per chiedere la password.
const PASSWORD_RICHIESTA: &str = "PASSWORD_RICHIESTA";
/// Codice d'errore: step non ha ancora una CA configurata (manca `step ca bootstrap`).
const CA_NON_CONFIGURATA: &str = "CA_NON_CONFIGURATA";

#[derive(Default)]
pub struct Sessione {
    password: Mutex<Option<String>>,
}

#[derive(Serialize)]
pub struct StatoApp {
    certs: Vec<CertInfo>,
    config: Config,
    config_path: String,
    password_salvata: bool,
    password_sessione: bool,
    step: Option<String>,
    /// CA su cui è configurato step (None = bootstrap mai eseguito).
    ca: Option<config::CaInfo>,
    /// File di configurazione di step atteso.
    step_defaults: String,
    /// Dominio impostato o, se vuoto, ricavato dall'URL della CA.
    dominio_effettivo: String,
    versione: &'static str,
}

#[derive(Serialize)]
pub struct Riepilogo {
    ok: Vec<String>,
    errori: Vec<(String, String)>,
}

async fn in_background<T, F>(f: F) -> Result<T, String>
where
    T: Send + 'static,
    F: FnOnce() -> Result<T, String> + Send + 'static,
{
    tauri::async_runtime::spawn_blocking(f).await.map_err(|e| e.to_string())?
}

fn trova(cfg: &Config, nome: &str) -> Result<CertInfo, String> {
    certs::scansiona(cfg)
        .into_iter()
        .find(|c| c.nome == nome)
        .ok_or_else(|| format!("certificato '{nome}' non trovato"))
}

/// Sceglie la password: inserita ora > file salvato > sessione.
fn password(cfg: &Config, s: &Sessione, inserita: Option<String>, ricorda: bool) -> Result<Password, String> {
    if let Some(p) = inserita.filter(|p| !p.is_empty()) {
        if ricorda {
            *s.password.lock().unwrap() = Some(p.clone());
        }
        return Ok(Password::Testo(p));
    }
    if cfg.password_file.is_file() {
        return Ok(Password::File(cfg.password_file.clone()));
    }
    s.password
        .lock()
        .unwrap()
        .clone()
        .map(Password::Testo)
        .ok_or_else(|| PASSWORD_RICHIESTA.to_string())
}

#[tauri::command]
pub fn stato(sessione: State<'_, Sessione>) -> StatoApp {
    let cfg = Config::load();
    StatoApp {
        certs: certs::scansiona(&cfg),
        password_salvata: cfg.password_file.is_file(),
        password_sessione: sessione.password.lock().unwrap().is_some(),
        step: config::trova_step(&cfg).map(|p| p.display().to_string()),
        config_path: config::config_path().display().to_string(),
        ca: config::ca_info(),
        step_defaults: config::step_defaults().display().to_string(),
        dominio_effettivo: cfg.dominio_effettivo(),
        config: cfg,
        versione: env!("CARGO_PKG_VERSION"),
    }
}

#[tauri::command]
pub async fn ca_health() -> Result<String, String> {
    in_background(|| {
        let step = Step::new(Config::load())?;
        if config::ca_info().is_none() {
            return Err(CA_NON_CONFIGURATA.into());
        }
        step.health()
    })
    .await
}

#[tauri::command]
pub async fn configura_ca(url: String, fingerprint: String) -> Result<String, String> {
    in_background(move || Step::new(Config::load())?.bootstrap(&url, &fingerprint)).await
}

#[tauri::command]
pub async fn dettagli(nome: String) -> Result<String, String> {
    in_background(move || {
        let cfg = Config::load();
        let c = trova(&cfg, &nome)?;
        Step::new(cfg)?.inspect(&c)
    })
    .await
}

#[tauri::command]
pub async fn emetti(
    sessione: State<'_, Sessione>,
    nome: String,
    sans: Vec<String>,
    durata: String,
    password_inserita: Option<String>,
    ricorda: bool,
) -> Result<String, String> {
    let cfg = Config::load();
    let pw = password(&cfg, &sessione, password_inserita, ricorda)?;
    in_background(move || {
        let cn = cfg.normalizza_nome(&nome);
        Step::new(cfg)?.emetti(&cn, &cn, &sans, &durata, &pw)
    })
    .await
}

#[tauri::command]
pub async fn rigenera(
    sessione: State<'_, Sessione>,
    nome: String,
    password_inserita: Option<String>,
    ricorda: bool,
) -> Result<String, String> {
    let cfg = Config::load();
    let pw = password(&cfg, &sessione, password_inserita, ricorda)?;
    in_background(move || {
        let c = trova(&cfg, &nome)?;
        Step::new(cfg)?.rigenera(&c, &pw)
    })
    .await
}

#[tauri::command]
pub async fn rigenera_scaduti(
    sessione: State<'_, Sessione>,
    password_inserita: Option<String>,
    ricorda: bool,
) -> Result<Riepilogo, String> {
    let cfg = Config::load();
    let pw = password(&cfg, &sessione, password_inserita, ricorda)?;
    in_background(move || {
        let scaduti: Vec<CertInfo> =
            certs::scansiona(&cfg).into_iter().filter(|c| c.stato == Stato::Scaduto).collect();
        let step = Step::new(cfg)?;
        let mut r = Riepilogo { ok: vec![], errori: vec![] };
        for c in &scaduti {
            match step.rigenera(c, &pw) {
                Ok(_) => r.ok.push(c.nome.clone()),
                Err(e) => r.errori.push((c.nome.clone(), e)),
            }
        }
        Ok(r)
    })
    .await
}

#[tauri::command]
pub async fn rinnova(nome: String) -> Result<String, String> {
    in_background(move || {
        let cfg = Config::load();
        let c = trova(&cfg, &nome)?;
        Step::new(cfg)?.rinnova(&c)
    })
    .await
}

#[tauri::command]
pub fn elimina(nome: String) -> Result<String, String> {
    let cfg = Config::load();
    let c = trova(&cfg, &nome)?;
    ops::elimina(&cfg, &c)
}

#[tauri::command]
pub async fn backup() -> Result<String, String> {
    in_background(|| {
        let cfg = Config::load();
        let lista = certs::scansiona(&cfg);
        if lista.is_empty() {
            return Err("Nessun certificato da salvare".into());
        }
        ops::backup_completo(&cfg, &lista)
    })
    .await
}

/// Esporta il certificato nei formati più usati (`<cartella>/esportati/`).
#[tauri::command]
pub async fn esporta(nome: String, password_p12: String) -> Result<String, String> {
    in_background(move || {
        let cfg = Config::load();
        let c = trova(&cfg, &nome)?;
        Step::new(cfg)?.esporta(&c, &password_p12)
    })
    .await
}

/// Esporta root e intermedia della CA (`CERTS_DIR/_ca/`).
#[tauri::command]
pub async fn esporta_ca() -> Result<String, String> {
    in_background(|| {
        let cfg = Config::load();
        let lista = certs::scansiona(&cfg);
        export::esporta_ca(&cfg, &lista)
    })
    .await
}

/// Apre una cartella: quella del certificato, una sua sottocartella
/// (`esportati`) o la cartella della CA esportata (`_ca`).
#[tauri::command]
pub fn apri_esportati(nome: Option<String>) -> Result<(), String> {
    let cfg = Config::load();
    let p = match nome {
        Some(n) => trova(&cfg, &n)?.dir.join(export::CARTELLA_ESPORTATI),
        None => cfg.certs_dir.join(export::CARTELLA_CA),
    };
    if !p.is_dir() {
        return Err(format!("{} non esiste ancora: esporta prima", p.display()));
    }
    ops::apri_cartella(&p);
    Ok(())
}

#[tauri::command]
pub fn apri_cartella(nome: Option<String>) -> Result<(), String> {
    let cfg = Config::load();
    let p = match nome {
        Some(n) => trova(&cfg, &n)?.dir,
        None => cfg.certs_dir,
    };
    ops::apri_cartella(&p);
    Ok(())
}

#[tauri::command]
pub fn salva_config(config: Config) -> Result<String, String> {
    if config.soglia_critica < 0 || config.soglia_warning < config.soglia_critica {
        return Err("Le soglie devono essere ≥ 0 e la soglia warning ≥ soglia critica".into());
    }
    let dominio = config.dominio.trim();
    if !dominio.is_empty() && (dominio.starts_with("*.") || !certs::nome_valido(dominio)) {
        return Err(format!("Dominio di default non valido: {dominio}"));
    }
    config.save().map(|p| p.display().to_string()).map_err(|e| e.to_string())
}

#[tauri::command]
pub fn verifica_step(percorso: String) -> Option<String> {
    let cfg = Config { step_bin: percorso, ..Config::load() };
    config::trova_step(&cfg).map(|p| p.display().to_string())
}

#[tauri::command]
pub fn salva_password(password: String) -> Result<String, String> {
    if password.is_empty() {
        return Err("Password vuota".into());
    }
    ops::salva_password(&Config::load(), &password)
}

#[tauri::command]
pub fn dimentica_password(sessione: State<'_, Sessione>) {
    *sessione.password.lock().unwrap() = None;
}

/// Ultime righe di mycert.log (le più recenti per prime).
#[tauri::command]
pub fn registro() -> Vec<String> {
    let cfg = Config::load();
    let testo = std::fs::read_to_string(cfg.log_file()).unwrap_or_default();
    testo.lines().rev().take(300).map(str::to_string).collect()
}

#[tauri::command]
pub fn percorso_log() -> String {
    Config::load().log_file().display().to_string()
}

// ---------------------------------------------------------------- procedura guidata

#[tauri::command]
pub async fn setup_stato() -> Result<setup::StatoSetup, String> {
    in_background(|| Ok(setup::stato(&Config::load()))).await
}

/// `metodo`: "gestore" (Homebrew/winget) o "download" (archivio ufficiale da GitHub).
#[tauri::command]
pub async fn installa_step(metodo: String) -> Result<String, String> {
    in_background(move || setup::installa(&Config::load(), &metodo)).await
}

#[tauri::command]
pub async fn provisioner_jwk() -> Result<Vec<String>, String> {
    in_background(|| Step::new(Config::load())?.nomi_provisioner_jwk()).await
}

/// Verifica la password del provisioner senza emettere certificati; se `salva`, la salva.
/// Password vuota = verifica quella già salvata in PASSWORD_FILE.
#[tauri::command]
pub async fn verifica_password(
    sessione: State<'_, Sessione>,
    provisioner: String,
    password: String,
    salva: bool,
) -> Result<String, String> {
    let cfg = Config::load();
    if password.is_empty() {
        if !cfg.password_file.is_file() {
            return Err("Inserisci la password".into());
        }
        let file = Password::File(cfg.password_file.clone());
        in_background(move || Step::new(cfg)?.verifica_password(&provisioner, &file)).await?;
        return Ok("✅ La password salvata è corretta".into());
    }
    let pw = password.clone();
    in_background(move || Step::new(cfg)?.verifica_password(&provisioner, &Password::Testo(pw))).await?;
    if salva {
        let cfg = Config::load();
        ops::salva_password(&cfg, &password)?;
        Ok(format!("✅ Password corretta, salvata in {}", cfg.password_file.display()))
    } else {
        *sessione.password.lock().unwrap() = Some(password);
        Ok("✅ Password corretta (ricordata fino alla chiusura dell'app)".into())
    }
}

#[tauri::command]
pub async fn installa_root() -> Result<String, String> {
    in_background(|| setup::installa_root(&Step::new(Config::load())?)).await
}
