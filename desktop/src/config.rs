//! Configurazione condivisa con `certificati.sh`.
//!
//! File in formato `CHIAVE=valore` (una per riga, `#` per i commenti):
//! - Linux/macOS: `$XDG_CONFIG_HOME/mycert/config` oppure `~/.config/mycert/config`
//! - Windows: `%APPDATA%\mycert\config`
//!
//! Le variabili d'ambiente `MYCERT_<CHIAVE>` hanno la precedenza, come nello script.

use std::fs;
use std::io;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Config {
    pub certs_dir: PathBuf,
    pub password_file: PathBuf,
    /// Provisioner JWK; vuoto = rilevamento automatico.
    pub provisioner: String,
    /// Dominio aggiunto ai nomi senza punto; vuoto = ricavato dall'URL della CA.
    pub dominio: String,
    pub soglia_critica: i64,
    pub soglia_warning: i64,
    /// Percorso dell'eseguibile `step`; vuoto = ricerca automatica.
    pub step_bin: String,
}

fn home() -> PathBuf {
    dirs::home_dir().unwrap_or_else(|| PathBuf::from("."))
}

impl Default for Config {
    fn default() -> Self {
        let certs_dir = if cfg!(windows) {
            home().join("mycert").join("certs")
        } else {
            home().join("sviluppo").join("mycert").join("certs")
        };
        Config {
            certs_dir,
            password_file: home().join(".step").join("ca-password.txt"),
            provisioner: String::new(),
            dominio: String::new(),
            soglia_critica: 7,
            soglia_warning: 30,
            step_bin: String::new(),
        }
    }
}

pub fn config_path() -> PathBuf {
    if let Ok(p) = std::env::var("MYCERT_CONFIG") {
        return PathBuf::from(p);
    }
    let base = if cfg!(windows) {
        dirs::config_dir().unwrap_or_else(home)
    } else {
        std::env::var_os("XDG_CONFIG_HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| home().join(".config"))
    };
    base.join("mycert").join("config")
}

fn espandi(v: &str) -> PathBuf {
    match v.strip_prefix("~/") {
        Some(resto) => home().join(resto),
        None => PathBuf::from(v),
    }
}

impl Config {
    /// Carica default → file → variabili d'ambiente.
    pub fn load() -> Self {
        let mut c = Config::default();
        if let Ok(testo) = fs::read_to_string(config_path()) {
            for riga in testo.lines() {
                let riga = riga.trim();
                if riga.is_empty() || riga.starts_with('#') {
                    continue;
                }
                if let Some((k, v)) = riga.split_once('=') {
                    c.imposta(k.trim(), v.trim().trim_matches('"'));
                }
            }
        }
        for k in [
            "CERTS_DIR",
            "PASSWORD_FILE",
            "PROVISIONER",
            "DOMINIO",
            "SOGLIA_CRITICA",
            "SOGLIA_WARNING",
            "STEP_BIN",
        ] {
            if let Ok(v) = std::env::var(format!("MYCERT_{k}")) {
                c.imposta(k, &v);
            }
        }
        c
    }

    fn imposta(&mut self, k: &str, v: &str) {
        match k {
            "CERTS_DIR" if !v.is_empty() => self.certs_dir = espandi(v),
            "PASSWORD_FILE" if !v.is_empty() => self.password_file = espandi(v),
            "PROVISIONER" => self.provisioner = v.to_string(),
            "DOMINIO" => self.dominio = v.to_string(),
            "SOGLIA_CRITICA" => self.soglia_critica = v.parse().unwrap_or(self.soglia_critica),
            "SOGLIA_WARNING" => self.soglia_warning = v.parse().unwrap_or(self.soglia_warning),
            "STEP_BIN" => self.step_bin = v.to_string(),
            _ => {}
        }
    }

    pub fn save(&self) -> io::Result<PathBuf> {
        let p = config_path();
        if let Some(dir) = p.parent() {
            fs::create_dir_all(dir)?;
        }
        let testo = format!(
            "# Configurazione MyCert (condivisa da certificati.sh e dall'app desktop)\n\
             CERTS_DIR={}\nPASSWORD_FILE={}\nPROVISIONER={}\nDOMINIO={}\n\
             SOGLIA_CRITICA={}\nSOGLIA_WARNING={}\nSTEP_BIN={}\n",
            self.certs_dir.display(),
            self.password_file.display(),
            self.provisioner,
            self.dominio,
            self.soglia_critica,
            self.soglia_warning,
            self.step_bin,
        );
        fs::write(&p, testo)?;
        Ok(p)
    }

    /// Dominio da usare: quello impostato oppure quello ricavato dall'URL della CA.
    pub fn dominio_effettivo(&self) -> String {
        if !self.dominio.trim().is_empty() {
            return self.dominio.trim().to_string();
        }
        ca_info().and_then(|ca| dominio_da_url(&ca.url)).unwrap_or_default()
    }

    /// Aggiunge il dominio di default ai nomi senza punto (tranne localhost).
    pub fn normalizza_nome(&self, nome: &str) -> String {
        normalizza_con(nome, &self.dominio_effettivo())
    }

    pub fn log_file(&self) -> PathBuf {
        self.certs_dir.join("mycert.log")
    }
}

fn normalizza_con(nome: &str, dominio: &str) -> String {
    let nome = nome.trim();
    if nome.contains('.') || nome == "localhost" || dominio.is_empty() {
        nome.to_string()
    } else {
        format!("{nome}.{dominio}")
    }
}

/// CA su cui è configurato `step` (`step ca bootstrap`).
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct CaInfo {
    pub url: String,
    pub fingerprint: String,
    pub root: String,
    /// File da cui sono stati letti i dati.
    pub file: String,
}

/// Cartella di configurazione di step: `$STEPPATH` oppure `~/.step`,
/// tenendo conto del context attivo (`step context`).
pub fn step_path() -> PathBuf {
    let base = std::env::var_os("STEPPATH")
        .map(PathBuf::from)
        .unwrap_or_else(|| home().join(".step"));
    let ctx = fs::read_to_string(base.join("current-context.json"))
        .ok()
        .and_then(|t| serde_json::from_str::<serde_json::Value>(&t).ok())
        .and_then(|v| v["context"].as_str().map(str::to_string))
        .filter(|c| !c.is_empty());
    match ctx {
        Some(c) => base.join("authorities").join(c),
        None => base,
    }
}

pub fn step_defaults() -> PathBuf {
    step_path().join("config").join("defaults.json")
}

/// Legge URL, fingerprint e root della CA dalla configurazione di step.
pub fn ca_info() -> Option<CaInfo> {
    let file = step_defaults();
    let v: serde_json::Value = serde_json::from_str(&fs::read_to_string(&file).ok()?).ok()?;
    let campo = |k: &str| v[k].as_str().unwrap_or_default().to_string();
    let url = campo("ca-url");
    if url.is_empty() {
        return None;
    }
    Some(CaInfo { url, fingerprint: campo("fingerprint"), root: campo("root"), file: file.display().to_string() })
}

/// `https://ca.esempio.lan:9000` → `esempio.lan`. Nessun dominio per IP o nomi senza punto.
pub fn dominio_da_url(url: &str) -> Option<String> {
    let resto = url.split_once("://").map_or(url, |(_, r)| r);
    let host = resto.split(['/', '?', '#']).next()?.rsplit('@').next()?;
    let host = if host.starts_with('[') { return None } else { host.split(':').next()? };
    let host = host.trim_end_matches('.').to_ascii_lowercase();
    if host.parse::<std::net::Ipv4Addr>().is_ok() {
        return None;
    }
    let parti: Vec<&str> = host.split('.').filter(|p| !p.is_empty()).collect();
    match parti.len() {
        0 | 1 => None,
        2 => Some(parti.join(".")),
        _ => Some(parti[1..].join(".")),
    }
}

/// Cerca l'eseguibile `step`: impostazione, PATH, percorsi tipici.
/// (Le app avviate dal Finder su macOS non ereditano il PATH della shell.)
/// Dove la procedura guidata installa step scaricato da GitHub.
pub fn step_locale() -> PathBuf {
    let base = dirs::data_local_dir().unwrap_or_else(|| home().join(".local").join("share"));
    base.join("mycert").join("bin").join(if cfg!(windows) { "step.exe" } else { "step" })
}

pub fn trova_step(cfg: &Config) -> Option<PathBuf> {
    if !cfg.step_bin.is_empty() {
        let p = PathBuf::from(&cfg.step_bin);
        return p.is_file().then_some(p);
    }
    let nome = if cfg!(windows) { "step.exe" } else { "step" };
    if let Some(path) = std::env::var_os("PATH") {
        for dir in std::env::split_paths(&path) {
            let p = dir.join(nome);
            if p.is_file() {
                return Some(p);
            }
        }
    }
    let candidati: Vec<PathBuf> = if cfg!(windows) {
        let mut v = Vec::new();
        for var in ["ProgramFiles", "LOCALAPPDATA"] {
            if let Ok(base) = std::env::var(var) {
                v.push(Path::new(&base).join("Smallstep").join("step.exe"));
                v.push(Path::new(&base).join("Microsoft").join("WinGet").join("Links").join("step.exe"));
            }
        }
        v.push(home().join("scoop").join("shims").join("step.exe"));
        v
    } else {
        vec![
            "/opt/homebrew/bin/step".into(),
            "/usr/local/bin/step".into(),
            "/usr/bin/step".into(),
            "/home/linuxbrew/.linuxbrew/bin/step".into(),
            home().join(".local").join("bin").join("step"),
        ]
    };
    candidati.into_iter().chain(std::iter::once(step_locale())).find(|p| p.is_file())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalizza() {
        assert_eq!(normalizza_con("pippo", "esempio.lan"), "pippo.esempio.lan");
        assert_eq!(normalizza_con("a.b.c", "esempio.lan"), "a.b.c");
        assert_eq!(normalizza_con("localhost", "esempio.lan"), "localhost");
        assert_eq!(normalizza_con("pippo", ""), "pippo");
        let c = Config { dominio: "esempio.lan".into(), ..Config::default() };
        assert_eq!(c.normalizza_nome("pippo"), "pippo.esempio.lan");
    }

    #[test]
    fn dominio_dall_url() {
        assert_eq!(dominio_da_url("https://ca.esempio.lan").as_deref(), Some("esempio.lan"));
        assert_eq!(dominio_da_url("https://ca.esempio.lan:9000/").as_deref(), Some("esempio.lan"));
        assert_eq!(dominio_da_url("https://pki.ca.esempio.it").as_deref(), Some("ca.esempio.it"));
        assert_eq!(dominio_da_url("https://esempio.org").as_deref(), Some("esempio.org"));
        assert_eq!(dominio_da_url("https://192.168.0.25"), None);
        assert_eq!(dominio_da_url("https://[::1]:443"), None);
        assert_eq!(dominio_da_url("https://ca"), None);
    }

    #[test]
    fn salva_e_rilegge() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("config");
        // SAFETY: test single-thread su variabile usata solo qui
        unsafe { std::env::set_var("MYCERT_CONFIG", &file) };
        let mut c = Config::default();
        c.provisioner = "info@example.org".into();
        c.soglia_critica = 3;
        c.save().unwrap();
        let r = Config::load();
        unsafe { std::env::remove_var("MYCERT_CONFIG") };
        assert_eq!(r.provisioner, "info@example.org");
        assert_eq!(r.soglia_critica, 3);
        assert_eq!(r.certs_dir, c.certs_dir);
    }
}
