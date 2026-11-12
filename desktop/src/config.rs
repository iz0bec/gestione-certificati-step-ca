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
    /// Dominio aggiunto ai nomi senza punto.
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
            dominio: "iz0bec.loc".into(),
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
            "DOMINIO" if !v.is_empty() => self.dominio = v.to_string(),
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

    /// Aggiunge il dominio di default ai nomi senza punto (tranne localhost).
    pub fn normalizza_nome(&self, nome: &str) -> String {
        let nome = nome.trim();
        if nome.contains('.') || nome == "localhost" {
            nome.to_string()
        } else {
            format!("{nome}.{}", self.dominio)
        }
    }

    pub fn log_file(&self) -> PathBuf {
        self.certs_dir.join("mycert.log")
    }
}

/// Cerca l'eseguibile `step`: impostazione, PATH, percorsi tipici.
/// (Le app avviate dal Finder su macOS non ereditano il PATH della shell.)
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
    candidati.into_iter().find(|p| p.is_file())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalizza() {
        let c = Config::default();
        assert_eq!(c.normalizza_nome("pippo"), "pippo.iz0bec.loc");
        assert_eq!(c.normalizza_nome("a.b.c"), "a.b.c");
        assert_eq!(c.normalizza_nome("localhost"), "localhost");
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
