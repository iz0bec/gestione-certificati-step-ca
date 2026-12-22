//! Procedura guidata: installazione di step, provisioner, verifica della password
//! e installazione della root della CA tra i certificati attendibili del sistema.
//!
//! step si installa con il gestore di pacchetti (Homebrew, winget) se presente,
//! altrimenti si scarica l'archivio ufficiale da GitHub nella cartella dell'app
//! (`config::step_locale`) verificandone lo SHA-256 con `checksums.txt`.

use std::fs;
use std::io::{Cursor, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use serde::Serialize;
use sha2::{Digest, Sha256};

use crate::config::{self, Config};
use crate::ops::{logga, Password, Step};

/// Release più recente della CLI step.
const RELEASE: &str = "https://github.com/smallstep/cli/releases/latest/download/";
/// Limite per il download dell'archivio (oggi ~20 MB).
const MAX_DOWNLOAD: u64 = 200 * 1024 * 1024;

#[derive(Serialize)]
pub struct StatoSetup {
    /// Eseguibile step trovato.
    pub step: Option<String>,
    /// Prima riga di `step version`.
    pub step_versione: Option<String>,
    /// Gestore di pacchetti disponibile ("Homebrew" o "winget").
    pub gestore: Option<String>,
    /// Dove viene installato step con il download.
    pub destinazione: String,
    pub ca: Option<config::CaInfo>,
    /// Root già attendibile per il sistema (None = non verificabile).
    pub root_attendibile: Option<bool>,
    pub os: &'static str,
}

fn sistema() -> &'static str {
    if cfg!(target_os = "macos") {
        "macos"
    } else if cfg!(windows) {
        "windows"
    } else {
        "linux"
    }
}

pub fn stato(cfg: &Config) -> StatoSetup {
    let step = config::trova_step(cfg);
    let step_versione = step.as_ref().and_then(|p| versione(p).ok());
    let ca = config::ca_info();
    StatoSetup {
        step: step.map(|p| p.display().to_string()),
        step_versione,
        gestore: gestore().map(|g| g.nome.to_string()),
        destinazione: config::step_locale().display().to_string(),
        root_attendibile: ca.as_ref().and_then(|c| root_attendibile(Path::new(&c.root))),
        ca,
        os: sistema(),
    }
}

/// Prima riga di `step version` (verifica anche che l'eseguibile parta).
fn versione(bin: &Path) -> Result<String, String> {
    let out = Command::new(bin)
        .arg("version")
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("impossibile avviare {}: {e}", bin.display()))?;
    let testo = String::from_utf8_lossy(&out.stdout);
    match testo.lines().next() {
        Some(r) if out.status.success() => Ok(r.trim().to_string()),
        _ => Err(format!("{} non funziona: {}", bin.display(), String::from_utf8_lossy(&out.stderr).trim())),
    }
}

// ---------------------------------------------------------------- gestore di pacchetti

struct Gestore {
    nome: &'static str,
    bin: PathBuf,
    args: &'static [&'static str],
}

fn cerca_nel_path(nome: &str) -> Option<PathBuf> {
    std::env::split_paths(&std::env::var_os("PATH")?).map(|d| d.join(nome)).find(|p| p.is_file())
}

fn gestore() -> Option<Gestore> {
    if cfg!(windows) {
        let bin = cerca_nel_path("winget.exe").or_else(|| {
            let p = Path::new(&std::env::var_os("LOCALAPPDATA")?).join("Microsoft").join("WindowsApps").join("winget.exe");
            p.is_file().then_some(p)
        })?;
        return Some(Gestore {
            nome: "winget",
            bin,
            args: &[
                "install", "--id", "Smallstep.step", "--exact", "--silent", "--disable-interactivity",
                "--accept-package-agreements", "--accept-source-agreements",
            ],
        });
    }
    let bin = cerca_nel_path("brew").or_else(|| {
        ["/opt/homebrew/bin/brew", "/usr/local/bin/brew", "/home/linuxbrew/.linuxbrew/bin/brew"]
            .into_iter()
            .map(PathBuf::from)
            .find(|p| p.is_file())
    })?;
    Some(Gestore { nome: "Homebrew", bin, args: &["install", "step"] })
}

fn installa_con_gestore(g: &Gestore) -> Result<String, String> {
    let out = Command::new(&g.bin)
        .args(g.args)
        .env("HOMEBREW_NO_AUTO_UPDATE", "1")
        .env("HOMEBREW_NO_ENV_HINTS", "1")
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("impossibile avviare {}: {e}", g.bin.display()))?;
    let testo = format!("{}{}", String::from_utf8_lossy(&out.stdout), String::from_utf8_lossy(&out.stderr));
    if out.status.success() {
        Ok(testo)
    } else {
        Err(format!("{} non è riuscito a installare step:\n{}", g.nome, testo.trim()))
    }
}

/// Installa step: `metodo` = "gestore" (Homebrew/winget) o "download" (GitHub).
pub fn installa(cfg: &Config, metodo: &str) -> Result<String, String> {
    let (descrizione, dettagli) = match metodo {
        "gestore" => {
            let g = gestore().ok_or("Nessun gestore di pacchetti disponibile")?;
            let out = installa_con_gestore(&g)?;
            (format!("con {}", g.nome), out)
        }
        "download" => {
            let dest = config::step_locale();
            let ver = scarica_step(&dest)?;
            (
                format!("da GitHub ({ver}) in {}", dest.display()),
                format!(
                    "Per usarlo anche da Terminale (certificati.sh) aggiungi la cartella al PATH\n\
                     o crea un collegamento, ad esempio:\n  ln -s \"{}\" ~/.local/bin/step",
                    dest.display()
                ),
            )
        }
        _ => return Err(format!("metodo di installazione sconosciuto: {metodo}")),
    };
    let bin = config::trova_step(cfg).ok_or_else(|| {
        format!("step installato {descrizione}, ma l'app non lo trova: indicane il percorso nelle Impostazioni")
    })?;
    let v = versione(&bin)?;
    logga(cfg, &format!("step installato {descrizione}: {} [desktop]", bin.display()));
    Ok(format!("✅ {v}\n📍 {}\n\n{}", bin.display(), dettagli.trim()))
}

// ---------------------------------------------------------------- download da GitHub

/// Nome dell'archivio per questo sistema: (os, arch, estensione).
fn piattaforma() -> Result<(&'static str, &'static str, &'static str), String> {
    let os = match std::env::consts::OS {
        "macos" => "darwin",
        "linux" => "linux",
        "windows" => "windows",
        o => return Err(format!("sistema non supportato per il download: {o}")),
    };
    let arch = match std::env::consts::ARCH {
        "aarch64" => "arm64",
        "x86_64" => "amd64",
        a => return Err(format!("architettura non supportata per il download: {a}")),
    };
    Ok((os, arch, if os == "windows" { "zip" } else { "tar.gz" }))
}

/// Da `checksums.txt`: (nome archivio, sha256) per os/arch, es. `step_darwin_0.31.1_arm64.tar.gz`.
fn cerca_archivio(checksums: &str, os: &str, arch: &str, ext: &str) -> Option<(String, String)> {
    let prefisso = format!("step_{os}_");
    let suffisso = format!("_{arch}.{ext}");
    checksums.lines().find_map(|riga| {
        let mut parti = riga.split_whitespace();
        let (hash, nome) = (parti.next()?, parti.next()?.trim_start_matches('*'));
        let ver = nome.strip_prefix(&prefisso)?.strip_suffix(&suffisso)?;
        let ok = !ver.is_empty()
            && ver.chars().all(|c| c.is_ascii_digit() || c == '.')
            && hash.len() == 64
            && hash.chars().all(|c| c.is_ascii_hexdigit());
        ok.then(|| (nome.to_string(), hash.to_ascii_lowercase()))
    })
}

fn sha256_hex(dati: &[u8]) -> String {
    Sha256::digest(dati).iter().map(|b| format!("{b:02x}")).collect()
}

fn scarica(url: &str) -> Result<Vec<u8>, String> {
    let mut r = ureq::get(url).call().map_err(|e| format!("download {url}: {e}"))?;
    r.body_mut()
        .with_config()
        .limit(MAX_DOWNLOAD)
        .read_to_vec()
        .map_err(|e| format!("download {url}: {e}"))
}

/// Estrae `bin/step` (o `bin/step.exe`) dall'archivio ufficiale.
fn estrai_step(archivio: &[u8], ext: &str) -> Result<Vec<u8>, String> {
    let nome = if ext == "zip" { "step.exe" } else { "step" };
    let giusto = |p: &Path| {
        p.file_name().is_some_and(|n| n == nome) && p.parent().and_then(Path::file_name).is_some_and(|d| d == "bin")
    };
    let mut dati = Vec::new();
    if ext == "zip" {
        let mut z = zip::ZipArchive::new(Cursor::new(archivio)).map_err(|e| format!("archivio zip: {e}"))?;
        for i in 0..z.len() {
            let mut f = z.by_index(i).map_err(|e| format!("archivio zip: {e}"))?;
            if f.is_file() && f.enclosed_name().is_some_and(|p| giusto(&p)) {
                f.read_to_end(&mut dati).map_err(|e| e.to_string())?;
                return Ok(dati);
            }
        }
    } else {
        let mut t = tar::Archive::new(flate2::read::GzDecoder::new(archivio));
        for e in t.entries().map_err(|e| format!("archivio: {e}"))? {
            let mut e = e.map_err(|e| format!("archivio: {e}"))?;
            if e.header().entry_type().is_file() && e.path().is_ok_and(|p| giusto(&p)) {
                e.read_to_end(&mut dati).map_err(|e| e.to_string())?;
                return Ok(dati);
            }
        }
    }
    Err(format!("bin/{nome} non trovato nell'archivio"))
}

/// Scrive l'eseguibile in `dest` passando da un file temporaneo nella stessa cartella.
fn installa_eseguibile(dati: &[u8], dest: &Path) -> Result<(), String> {
    let dir = dest.parent().ok_or("destinazione non valida")?;
    fs::create_dir_all(dir).map_err(|e| format!("creazione {}: {e}", dir.display()))?;
    let mut tmp = tempfile::NamedTempFile::new_in(dir).map_err(|e| e.to_string())?;
    tmp.write_all(dati).map_err(|e| e.to_string())?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(tmp.path(), fs::Permissions::from_mode(0o755)).map_err(|e| e.to_string())?;
    }
    tmp.persist(dest).map_err(|e| format!("installazione in {}: {e}", dest.display()))?;
    Ok(())
}

/// Scarica la versione più recente, ne verifica lo SHA-256 e la installa in `dest`.
/// Restituisce il nome dell'archivio.
fn scarica_step(dest: &Path) -> Result<String, String> {
    let (os, arch, ext) = piattaforma()?;
    let checksums = String::from_utf8(scarica(&format!("{RELEASE}checksums.txt"))?).map_err(|e| e.to_string())?;
    let (nome, atteso) = cerca_archivio(&checksums, os, arch, ext)
        .ok_or_else(|| format!("nessun archivio di step per {os}/{arch} nell'ultima versione"))?;
    let archivio = scarica(&format!("{RELEASE}{nome}"))?;
    let calcolato = sha256_hex(&archivio);
    if calcolato != atteso {
        return Err(format!("{nome}: SHA-256 non corrisponde (atteso {atteso}, calcolato {calcolato}): installazione annullata"));
    }
    installa_eseguibile(&estrai_step(&archivio, ext)?, dest)?;
    versione(dest)?;
    Ok(nome)
}

// ---------------------------------------------------------------- provisioner e password

impl Step {
    /// Provisioner JWK con la chiave cifrata: (nome, encryptedKey).
    fn provisioner_jwk(&self) -> Result<Vec<(String, String)>, String> {
        let json = self.esegui(&["ca".into(), "provisioner".into(), "list".into()])?;
        let v: serde_json::Value = serde_json::from_str(&json).map_err(|e| format!("elenco provisioner: {e}"))?;
        Ok(v.as_array()
            .map(|a| {
                a.iter()
                    .filter(|p| p["type"] == "JWK")
                    .filter_map(|p| Some((p["name"].as_str()?.to_string(), p["encryptedKey"].as_str()?.to_string())))
                    .collect()
            })
            .unwrap_or_default())
    }

    pub fn nomi_provisioner_jwk(&self) -> Result<Vec<String>, String> {
        let lista: Vec<String> = self.provisioner_jwk()?.into_iter().map(|(n, _)| n).collect();
        if lista.is_empty() {
            return Err("La CA non ha provisioner JWK: MyCert li usa per emettere i certificati".into());
        }
        Ok(lista)
    }

    /// Verifica la password decifrando in locale la chiave del provisioner
    /// (`step crypto jwe decrypt`): non emette certificati. La chiave decifrata
    /// viene scartata.
    pub fn verifica_password(&self, provisioner: &str, password: &Password) -> Result<(), String> {
        let (_, chiave) = self
            .provisioner_jwk()?
            .into_iter()
            .find(|(n, _)| n == provisioner)
            .ok_or_else(|| format!("provisioner '{provisioner}' non trovato"))?;
        let mut _pw_tmp = None;
        let pw_path = match password {
            Password::File(p) => p.clone(),
            Password::Testo(t) => {
                let mut f = tempfile::NamedTempFile::new().map_err(|e| e.to_string())?;
                f.write_all(t.as_bytes()).map_err(|e| e.to_string())?;
                let p = f.path().to_path_buf();
                _pw_tmp = Some(f);
                p
            }
        };
        let mut figlio = Command::new(&self.bin)
            .args(["crypto", "jwe", "decrypt", "--password-file"])
            .arg(&pw_path)
            .stdin(Stdio::piped())
            .stdout(Stdio::null())
            .stderr(Stdio::piped())
            .spawn()
            .map_err(|e| format!("impossibile avviare {}: {e}", self.bin.display()))?;
        figlio
            .stdin
            .take()
            .ok_or("stdin non disponibile")?
            .write_all(chiave.as_bytes())
            .map_err(|e| e.to_string())?;
        let out = figlio.wait_with_output().map_err(|e| e.to_string())?;
        if out.status.success() {
            Ok(())
        } else {
            let err = String::from_utf8_lossy(&out.stderr);
            if err.contains("decrypt") {
                Err("Password errata per il provisioner".into())
            } else {
                Err(err.trim().to_string())
            }
        }
    }
}

// ---------------------------------------------------------------- root nel sistema

/// La root è già attendibile? Verificabile solo su macOS.
fn root_attendibile(root: &Path) -> Option<bool> {
    if !cfg!(target_os = "macos") || !root.is_file() {
        return None;
    }
    let out = Command::new("/usr/bin/security")
        .args(["verify-cert", "-q", "-L", "-p", "ssl", "-c"])
        .arg(root)
        .stdin(Stdio::null())
        .output()
        .ok()?;
    Some(out.status.success())
}

/// Installa la root della CA tra i certificati attendibili.
/// macOS: impostazioni di attendibilità dell'utente (chiede la password con la finestra di sistema).
/// Linux: `pkexec step certificate install` (finestra di polkit). Windows: archivio dell'utente
/// (Windows chiede conferma).
pub fn installa_root(step: &Step) -> Result<String, String> {
    let ca = config::ca_info().ok_or("Nessuna CA configurata")?;
    let root = PathBuf::from(&ca.root);
    if !root.is_file() {
        return Err(format!("root della CA non trovata: {}", root.display()));
    }
    let (cmd, args): (PathBuf, Vec<String>) = if cfg!(target_os = "macos") {
        (
            "/usr/bin/security".into(),
            vec!["add-trusted-cert".into(), "-r".into(), "trustRoot".into(), root.display().to_string()],
        )
    } else if cfg!(windows) {
        (step.bin.clone(), vec!["certificate".into(), "install".into(), root.display().to_string()])
    } else {
        let pkexec = cerca_nel_path("pkexec").ok_or_else(|| {
            format!(
                "pkexec non disponibile: esegui da Terminale\n  sudo {} certificate install {}",
                step.bin.display(),
                root.display()
            )
        })?;
        (
            pkexec,
            vec![step.bin.display().to_string(), "certificate".into(), "install".into(), root.display().to_string()],
        )
    };
    let out = Command::new(&cmd)
        .args(&args)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("impossibile avviare {}: {e}", cmd.display()))?;
    if !out.status.success() {
        let err = format!("{}{}", String::from_utf8_lossy(&out.stdout), String::from_utf8_lossy(&out.stderr));
        return Err(format!("Installazione della root non riuscita (annullata?)\n{}", err.trim()));
    }
    logga(&step.cfg, &format!("Root della CA installata tra i certificati attendibili ({}) [desktop]", root.display()));
    let verifica = match root_attendibile(&root) {
        Some(true) | None => "",
        Some(false) => "\n⚠️ Il sistema non la considera ancora attendibile: controlla in Accesso Portachiavi",
    };
    Ok(format!("✅ Root della CA installata: {}{verifica}", root.display()))
}

#[cfg(test)]
mod tests {
    use super::*;

    const CHECKSUMS: &str = "\
1111111111111111111111111111111111111111111111111111111111111111  step-cli_0.31.1-1_amd64.deb
143f182df2c9ee0912ea67c34fdd1bd003e13492abb7657e0395aafb9a41144f  step_darwin_0.31.1_arm64.tar.gz
2222222222222222222222222222222222222222222222222222222222222222  step_darwin_0.31.1_arm64.tar.gz.sigstore.json
3333333333333333333333333333333333333333333333333333333333333333  step_windows_0.31.1_amd64.zip
4444444444444444444444444444444444444444444444444444444444444444  step_linux_0.31.1_amd64.tar.gz
";

    #[test]
    fn archivio_dai_checksum() {
        let (n, h) = cerca_archivio(CHECKSUMS, "darwin", "arm64", "tar.gz").unwrap();
        assert_eq!(n, "step_darwin_0.31.1_arm64.tar.gz");
        assert!(h.starts_with("143f18"));
        assert_eq!(cerca_archivio(CHECKSUMS, "windows", "amd64", "zip").unwrap().0, "step_windows_0.31.1_amd64.zip");
        assert!(cerca_archivio(CHECKSUMS, "linux", "arm64", "tar.gz").is_none());
        assert!(cerca_archivio(CHECKSUMS, "darwin", "amd64", "tar.gz").is_none());
    }

    #[test]
    fn hash() {
        assert_eq!(sha256_hex(b"abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    }

    /// tar.gz con la stessa struttura dell'archivio ufficiale.
    fn tar_gz(file: &[(&str, &[u8])]) -> Vec<u8> {
        let gz = flate2::write::GzEncoder::new(Vec::new(), flate2::Compression::fast());
        let mut t = tar::Builder::new(gz);
        for (nome, dati) in file {
            let mut h = tar::Header::new_gnu();
            h.set_size(dati.len() as u64);
            h.set_mode(0o755);
            h.set_cksum();
            t.append_data(&mut h, nome, *dati).unwrap();
        }
        t.into_inner().unwrap().finish().unwrap()
    }

    #[test]
    fn estrazione_tar() {
        let a = tar_gz(&[("step_0.31.1/README.md", b"leggimi"), ("step_0.31.1/bin/step", b"ELF")]);
        assert_eq!(estrai_step(&a, "tar.gz").unwrap(), b"ELF");
        let b = tar_gz(&[("step_0.31.1/step", b"no")]);
        assert!(estrai_step(&b, "tar.gz").is_err());
    }

    #[test]
    fn estrazione_zip() {
        let mut buf = Cursor::new(Vec::new());
        let mut z = zip::ZipWriter::new(&mut buf);
        let o = zip::write::SimpleFileOptions::default();
        z.start_file("step_0.31.1/README.md", o).unwrap();
        z.write_all(b"leggimi").unwrap();
        z.start_file("step_0.31.1/bin/step.exe", o).unwrap();
        z.write_all(b"MZ").unwrap();
        z.finish().unwrap();
        assert_eq!(estrai_step(buf.get_ref(), "zip").unwrap(), b"MZ");
    }

    #[cfg(unix)]
    #[test]
    fn installazione_eseguibile() {
        use std::os::unix::fs::PermissionsExt;
        let tmp = tempfile::tempdir().unwrap();
        let dest = tmp.path().join("bin").join("step");
        installa_eseguibile(b"#!/bin/sh\necho 'Smallstep CLI/9.9.9'\n", &dest).unwrap();
        assert_eq!(fs::metadata(&dest).unwrap().permissions().mode() & 0o777, 0o755);
        assert_eq!(versione(&dest).unwrap(), "Smallstep CLI/9.9.9");
    }
}
