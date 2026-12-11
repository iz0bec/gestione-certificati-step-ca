//! Operazioni sui certificati tramite la CLI `step`.
//!
//! Stessa logica di `certificati.sh`: l'emissione avviene in una cartella
//! temporanea e sostituisce il certificato esistente (con backup) solo se riesce.
//! `step` viene sempre lanciato con argomenti separati, mai tramite shell.

use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::certs::{self, CertInfo};
use crate::config::{self, Config};

pub const CARTELLA_ELIMINATI: &str = "_eliminati";
pub const SCRIPT_TEMPLATE_NAME: &str = "rigenera-certificato.sh";

/// Da dove step legge la password del provisioner.
#[derive(Clone)]
pub enum Password {
    /// File salvato (PASSWORD_FILE della configurazione).
    File(PathBuf),
    /// Inserita nell'app: scritta in un file temporaneo per la durata del comando.
    Testo(String),
}

pub struct Step {
    pub bin: PathBuf,
    pub cfg: Config,
}

fn timestamp(fmt: &str) -> String {
    let dt = time::OffsetDateTime::now_utc();
    let dt = match time::UtcOffset::current_local_offset() {
        Ok(off) => dt.to_offset(off),
        Err(_) => dt,
    };
    let f = time::format_description::parse_borrowed::<2>(fmt).expect("formato data");
    dt.format(&f).unwrap_or_default()
}

pub fn logga(cfg: &Config, msg: &str) {
    let _ = fs::create_dir_all(&cfg.certs_dir);
    if let Ok(mut f) = fs::OpenOptions::new().create(true).append(true).open(cfg.log_file()) {
        let _ = writeln!(f, "{}: {msg}", timestamp("[year]-[month]-[day] [hour]:[minute]:[second]"));
    }
}

#[cfg(unix)]
pub(crate) fn permessi(path: &Path, mode: u32) {
    use std::os::unix::fs::PermissionsExt;
    let _ = fs::set_permissions(path, fs::Permissions::from_mode(mode));
}
#[cfg(not(unix))]
pub(crate) fn permessi(_path: &Path, _mode: u32) {}

impl Step {
    pub fn new(cfg: Config) -> Result<Self, String> {
        let bin = config::trova_step(&cfg).ok_or_else(|| {
            "step non trovato. Installalo (https://smallstep.com/docs/step-cli/installation/) \
             o indica il percorso nelle Impostazioni."
                .to_string()
        })?;
        Ok(Step { bin, cfg })
    }

    /// Esegue step senza stdin (nessun prompt possibile) e restituisce l'output.
    pub(crate) fn esegui(&self, args: &[String]) -> Result<String, String> {
        let out = Command::new(&self.bin)
            .args(args)
            .stdin(Stdio::null())
            .output()
            .map_err(|e| format!("impossibile avviare {}: {e}", self.bin.display()))?;
        let mut testo = String::from_utf8_lossy(&out.stdout).to_string();
        let err = String::from_utf8_lossy(&out.stderr);
        if !err.trim().is_empty() {
            if !testo.is_empty() {
                testo.push('\n');
            }
            testo.push_str(err.trim_end());
        }
        if out.status.success() { Ok(testo) } else { Err(testo) }
    }

    pub fn health(&self) -> Result<String, String> {
        self.esegui(&["ca".into(), "health".into()]).map(|s| s.trim().to_string())
    }

    /// `step ca bootstrap --force`: scarica la root (verificandone il fingerprint)
    /// e scrive la configurazione di step. Non installa la root nel sistema.
    pub fn bootstrap(&self, url: &str, fingerprint: &str) -> Result<String, String> {
        let url = url.trim().trim_end_matches('/');
        let fp = fingerprint.trim().to_ascii_lowercase();
        if !url.starts_with("https://") || url.len() <= "https://".len() || url.contains(char::is_whitespace) {
            return Err("L'URL della CA deve iniziare con https://".into());
        }
        if fp.len() != 64 || !fp.chars().all(|c| c.is_ascii_hexdigit()) {
            return Err("Il fingerprint deve essere l'hash SHA-256 della root: 64 caratteri esadecimali".into());
        }
        let out = self.esegui(&[
            "ca".into(),
            "bootstrap".into(),
            "--ca-url".into(),
            url.into(),
            "--fingerprint".into(),
            fp,
            "--force".into(),
        ])?;
        logga(&self.cfg, &format!("CA configurata: {url} [desktop]"));
        Ok(out.trim().to_string())
    }

    pub fn inspect(&self, cert: &CertInfo) -> Result<String, String> {
        self.esegui(&[
            "certificate".into(),
            "inspect".into(),
            cert.dir.join("cert.pem").display().to_string(),
        ])
    }

    /// Provisioner JWK: da configurazione o primo JWK della CA.
    pub fn provisioner(&self) -> Option<String> {
        if !self.cfg.provisioner.is_empty() {
            return Some(self.cfg.provisioner.clone());
        }
        let json = self.esegui(&["ca".into(), "provisioner".into(), "list".into()]).ok()?;
        let v: serde_json::Value = serde_json::from_str(&json).ok()?;
        v.as_array()?
            .iter()
            .find(|p| p["type"] == "JWK")
            .and_then(|p| p["name"].as_str())
            .map(str::to_string)
    }

    /// Emette (o sostituisce) il certificato `certs_dir/<nome_dir>`.
    pub fn emetti(
        &self,
        nome_dir: &str,
        cn: &str,
        sans: &[String],
        durata: &str,
        password: &Password,
    ) -> Result<String, String> {
        if !certs::nome_valido(nome_dir) || !certs::nome_valido(cn) {
            return Err(format!("nome non valido: {cn}"));
        }
        let mut lista: Vec<String> = Vec::new();
        for s in sans.iter().map(|s| s.trim()).filter(|s| !s.is_empty()) {
            if !certs::san_valido(s) {
                return Err(format!("SAN non valido: {s}"));
            }
            if !lista.iter().any(|x| x == s) {
                lista.push(s.to_string());
            }
        }
        // con SAN espliciti step non aggiunge il CN
        if !lista.is_empty() && !lista.iter().any(|x| x == cn) {
            lista.insert(0, cn.to_string());
        }

        let dir = self.cfg.certs_dir.join(nome_dir);
        fs::create_dir_all(&dir).map_err(|e| format!("creazione {}: {e}", dir.display()))?;
        let tmp = tempfile::Builder::new()
            .prefix(".nuovo.")
            .tempdir_in(&dir)
            .map_err(|e| format!("cartella temporanea: {e}"))?;

        // la password temporanea deve vivere finché step non termina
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

        let crt_tmp = tmp.path().join("cert.pem");
        let key_tmp = tmp.path().join("key.pem");
        let mut args: Vec<String> = vec![
            "ca".into(),
            "certificate".into(),
            cn.into(),
            crt_tmp.display().to_string(),
            key_tmp.display().to_string(),
        ];
        for s in &lista {
            args.push("--san".into());
            args.push(s.clone());
        }
        let prov = self.provisioner();
        if let Some(p) = &prov {
            args.push("--provisioner".into());
            args.push(p.clone());
        }
        if !durata.trim().is_empty() {
            args.push("--not-after".into());
            args.push(durata.trim().into());
        }
        args.push("--password-file".into());
        args.push(pw_path.display().to_string());

        match self.esegui(&args) {
            Ok(out) => {
                let backup = backup_pem(&dir)?;
                fs::rename(&crt_tmp, dir.join("cert.pem")).map_err(|e| e.to_string())?;
                fs::rename(&key_tmp, dir.join("key.pem")).map_err(|e| e.to_string())?;
                permessi(&dir.join("key.pem"), 0o600);
                if cfg!(unix) {
                    let _ = scrivi_template(&self.cfg, &dir, cn, &lista, prov.as_deref().unwrap_or(""));
                }
                logga(&self.cfg, &format!("Certificato '{nome_dir}' emesso (CN={cn}) [desktop]"));
                let mut msg = format!("✅ Certificato emesso: {}\n", dir.display());
                if let Some(b) = backup {
                    msg.push_str(&format!("📦 Backup: {}\n", b.display()));
                }
                Ok(msg + &out)
            }
            Err(out) => {
                logga(&self.cfg, &format!("ERRORE emissione certificato '{nome_dir}' [desktop]"));
                Err(format!("Emissione fallita, il certificato esistente non è stato toccato.\n\n{out}"))
            }
        }
    }

    /// Riemette con lo stesso CN e le stesse SAN.
    pub fn rigenera(&self, cert: &CertInfo, password: &Password) -> Result<String, String> {
        self.emetti(&cert.nome, &cert.cn, &cert.sans, "", password)
    }

    /// `step ca renew`: funziona solo se il certificato non è scaduto.
    pub fn rinnova(&self, cert: &CertInfo) -> Result<String, String> {
        let tmp = tempfile::Builder::new()
            .prefix(".rinnovo.")
            .tempdir_in(&cert.dir)
            .map_err(|e| e.to_string())?;
        let out_tmp = tmp.path().join("cert.pem");
        let args = vec![
            "ca".into(),
            "renew".into(),
            "--force".into(),
            "--out".into(),
            out_tmp.display().to_string(),
            cert.dir.join("cert.pem").display().to_string(),
            cert.dir.join("key.pem").display().to_string(),
        ];
        let out = self.esegui(&args)?;
        let backup = backup_pem(&cert.dir)?;
        fs::rename(&out_tmp, cert.dir.join("cert.pem")).map_err(|e| e.to_string())?;
        logga(&self.cfg, &format!("Certificato '{}' rinnovato [desktop]", cert.nome));
        let mut msg = format!("✅ Certificato '{}' rinnovato\n", cert.nome);
        if let Some(b) = backup {
            msg.push_str(&format!("📦 Backup: {}\n", b.display()));
        }
        Ok(msg + &out)
    }
}

/// Copia cert.pem e key.pem in `backup_<data>`; None se non c'era niente da salvare.
fn backup_pem(dir: &Path) -> Result<Option<PathBuf>, String> {
    if !dir.join("cert.pem").is_file() {
        return Ok(None);
    }
    let mut b = dir.join(format!("backup_{}", timestamp("[year][month][day]_[hour][minute][second]")));
    while b.exists() {
        b = PathBuf::from(format!("{}_1", b.display()));
    }
    fs::create_dir_all(&b).map_err(|e| format!("backup: {e}"))?;
    for f in ["cert.pem", "key.pem"] {
        let src = dir.join(f);
        if src.is_file() {
            fs::copy(&src, b.join(f)).map_err(|e| format!("backup {f}: {e}"))?;
        }
    }
    permessi(&b.join("key.pem"), 0o600);
    Ok(Some(b))
}

/// Sposta la cartella in `_eliminati/<nome>_<data>` (recuperabile).
pub fn elimina(cfg: &Config, cert: &CertInfo) -> Result<String, String> {
    let base = cfg.certs_dir.join(CARTELLA_ELIMINATI);
    fs::create_dir_all(&base).map_err(|e| e.to_string())?;
    let dest = base.join(format!("{}_{}", cert.nome, timestamp("[year][month][day]_[hour][minute][second]")));
    fs::rename(&cert.dir, &dest).map_err(|e| format!("spostamento: {e}"))?;
    logga(cfg, &format!("Certificato '{}' eliminato (spostato in {}) [desktop]", cert.nome, dest.display()));
    Ok(format!("🗑️ '{}' spostato in {}", cert.nome, dest.display()))
}

/// Backup completo: copia pem e script di ogni certificato.
pub fn backup_completo(cfg: &Config, lista: &[CertInfo]) -> Result<String, String> {
    let dest = cfg
        .certs_dir
        .join(format!("backup_completo_{}", timestamp("[year][month][day]_[hour][minute][second]")));
    for c in lista {
        let d = dest.join(&c.nome);
        fs::create_dir_all(&d).map_err(|e| e.to_string())?;
        for e in fs::read_dir(&c.dir).map_err(|e| e.to_string())?.flatten() {
            let p = e.path();
            let ext = p.extension().and_then(|x| x.to_str()).unwrap_or("");
            if p.is_file() && (ext == "pem" || ext == "sh") {
                fs::copy(&p, d.join(e.file_name())).map_err(|e| e.to_string())?;
            }
        }
    }
    fs::write(
        dest.join("backup_info.txt"),
        format!(
            "Backup MyCert creato il: {}\nNumero certificati: {}\nDirectory originale: {}\n\
             Versione MyCert desktop: {}\n\nPer ripristinare un certificato copia la sua cartella in {}\n",
            timestamp("[day]/[month]/[year] [hour]:[minute]"),
            lista.len(),
            cfg.certs_dir.display(),
            env!("CARGO_PKG_VERSION"),
            cfg.certs_dir.display()
        ),
    )
    .map_err(|e| e.to_string())?;
    logga(cfg, &format!("Backup completo creato in {} ({} certificati) [desktop]", dest.display(), lista.len()));
    Ok(format!("💾 Backup di {} certificati in {}", lista.len(), dest.display()))
}

pub fn salva_password(cfg: &Config, pw: &str) -> Result<String, String> {
    if let Some(d) = cfg.password_file.parent() {
        fs::create_dir_all(d).map_err(|e| e.to_string())?;
    }
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        let mut f = fs::OpenOptions::new()
            .create(true)
            .write(true)
            .truncate(true)
            .mode(0o600)
            .open(&cfg.password_file)
            .map_err(|e| e.to_string())?;
        writeln!(f, "{pw}").map_err(|e| e.to_string())?;
    }
    #[cfg(not(unix))]
    fs::write(&cfg.password_file, format!("{pw}\n")).map_err(|e| e.to_string())?;
    permessi(&cfg.password_file, 0o600);
    Ok(format!("🔑 Password salvata in {}", cfg.password_file.display()))
}

/// Apre la cartella nel file manager del sistema.
pub fn apri_cartella(p: &Path) {
    let cmd = if cfg!(target_os = "macos") {
        "open"
    } else if cfg!(windows) {
        "explorer"
    } else {
        "xdg-open"
    };
    let _ = Command::new(cmd).arg(p).spawn();
}

// ---------------------------------------------------------------- script di rigenerazione

/// Quoting per la shell (equivalente a printf %q per i casi che ci interessano).
fn sh_quote(s: &str) -> String {
    if !s.is_empty() && s.chars().all(|c| c.is_ascii_alphanumeric() || "@%+=:,./_-".contains(c)) {
        s.to_string()
    } else {
        format!("'{}'", s.replace('\'', r"'\''"))
    }
}

/// Stesso script generato da certificati.sh (creaTemplateScript).
pub fn scrivi_template(cfg: &Config, dir: &Path, cn: &str, sans: &[String], prov: &str) -> std::io::Result<()> {
    let mut testo = format!(
        "#!/usr/bin/env bash\n\
         # {SCRIPT_TEMPLATE_NAME} — generato da MyCert desktop v{} il {}\n\
         # Rigenera il certificato di questa cartella (con backup del precedente).\n\
         # Uso: ./{SCRIPT_TEMPLATE_NAME} [rigenera|info|help] [argomenti extra per step]\n\n\
         CERT_NAME={}\nSANS=(",
        env!("CARGO_PKG_VERSION"),
        timestamp("[day]/[month]/[year] [hour]:[minute]"),
        sh_quote(cn)
    );
    for s in sans {
        testo.push(' ');
        testo.push_str(&sh_quote(s));
    }
    testo.push_str(" )\n");
    testo.push_str(&format!(
        "PASSWORD_FILE=\"${{MYCERT_PASSWORD_FILE:-{}}}\"\nPROVISIONER=\"${{MYCERT_PROVISIONER:-{}}}\"\n",
        cfg.password_file.display(),
        prov
    ));
    testo.push_str(CORPO_TEMPLATE);
    let p = dir.join(SCRIPT_TEMPLATE_NAME);
    fs::write(&p, testo)?;
    permessi(&p, 0o755);
    Ok(())
}

const CORPO_TEMPLATE: &str = r#"
set -o pipefail
cd "$(dirname "$0")" || exit 1

rigenera() {
   local tmp s b
   local args=("$CERT_NAME")
   tmp=$(mktemp -d ./.nuovo.XXXXXX) || return 1
   args+=("$tmp/cert.pem" "$tmp/key.pem")
   for s in "${SANS[@]}"; do args+=(--san "$s"); done
   [ -n "$PROVISIONER" ] && args+=(--provisioner "$PROVISIONER")
   [ -f "$PASSWORD_FILE" ] && args+=(--password-file "$PASSWORD_FILE")
   echo "🔄 Rigenero $CERT_NAME"
   if step ca certificate "${args[@]}" "$@"; then
      if [ -f cert.pem ]; then
         b="backup_$(date +%Y%m%d_%H%M%S)"
         while [ -e "$b" ]; do b="${b}_1"; done
         mkdir -p "$b" && cp -p cert.pem key.pem "$b"/ 2>/dev/null && echo "📦 Backup: $b"
      fi
      mv -f "$tmp/cert.pem" cert.pem && mv -f "$tmp/key.pem" key.pem && chmod 600 key.pem
      rm -rf "$tmp"
      echo "$(date '+%Y-%m-%d %H:%M:%S'): Certificato $CERT_NAME rigenerato" >>../mycert.log
      echo "✅ Fatto"
   else
      rm -rf "$tmp"
      echo "$(date '+%Y-%m-%d %H:%M:%S'): ERRORE rigenerazione $CERT_NAME" >>../mycert.log
      echo "❌ Errore: il certificato esistente non è stato toccato"
      return 1
   fi
}

azione=${1:-rigenera}
[ $# -gt 0 ] && shift
case $azione in
   rigenera) rigenera "$@" ;;
   info)     echo "CN: $CERT_NAME"; echo "SAN: ${SANS[*]}"
             [ -f cert.pem ] && step certificate inspect --short cert.pem ;;
   help|-h)  echo "Uso: $0 [rigenera|info|help] [argomenti extra per step]" ;;
   *)        echo "❌ Parametro non riconosciuto: $azione"; exit 1 ;;
esac
"#;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quoting() {
        assert_eq!(sh_quote("app.iz0bec.lan"), "app.iz0bec.lan");
        assert_eq!(sh_quote("*.x"), "'*.x'");
        assert_eq!(sh_quote("a'b"), r"'a'\''b'");
    }
}

/// Test di integrazione con un finto `step` (script che genera certificati con openssl).
#[cfg(all(test, unix))]
mod integrazione {
    use super::*;
    use std::os::unix::fs::PermissionsExt;

    const STUB: &str = r#"#!/bin/bash
if [ "$1 $2" = "ca provisioner" ]; then echo '[{"type":"ACME","name":"acme"},{"type":"JWK","name":"test@example.org"}]'; exit 0; fi
if [ "$1 $2" = "ca certificate" ]; then
  [ -f "$STUB_FAIL" ] && { echo "errore simulato" >&2; exit 1; }
  cn=$3; crt=$4; key=$5; shift 5; san=""
  while [ $# -gt 0 ]; do
    case $1 in --san) case $2 in *[!0-9.]*) san+="DNS:$2,";; *) san+="IP:$2,";; esac; shift;;
               --password-file) [ -s "$2" ] || { echo "password mancante" >&2; exit 1; }; shift;;
               --provisioner|--not-after) shift;; esac; shift
  done
  [ -n "$san" ] || san="DNS:$cn,"
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=$cn" \
    -addext "subjectAltName=${san%,}" -days 30 -keyout "$key" -out "$crt" 2>/dev/null; exit
fi
if [ "$1 $2" = "ca renew" ]; then
  while [ $# -gt 0 ]; do [ "$1" = --out ] && out=$2; shift; done
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj /CN=rinnovato -days 60 -keyout /dev/null -out "$out" 2>/dev/null; exit
fi
echo "comando non simulato: $*" >&2; exit 1
"#;

    fn ambiente() -> (tempfile::TempDir, Step, PathBuf) {
        let tmp = tempfile::tempdir().unwrap();
        let stub = tmp.path().join("step");
        fs::write(&stub, STUB.replace("$STUB_FAIL", &tmp.path().join("fail").display().to_string())).unwrap();
        fs::set_permissions(&stub, fs::Permissions::from_mode(0o755)).unwrap();
        let cfg = Config {
            certs_dir: tmp.path().join("certs"),
            password_file: tmp.path().join("pw.txt"),
            step_bin: stub.display().to_string(),
            ..Config::default()
        };
        let fail = tmp.path().join("fail");
        (tmp, Step::new(cfg).unwrap(), fail)
    }

    #[test]
    fn ciclo_completo() {
        let (_tmp, step, fail) = ambiente();
        let cfg = step.cfg.clone();
        let pw = Password::Testo("segreta".into());
        let sans = vec!["www.app.test".to_string(), "10.0.0.5".to_string()];

        // emissione: il CN viene aggiunto alle SAN
        step.emetti("app.test", "app.test", &sans, "", &pw).unwrap();
        let lista = certs::scansiona(&cfg);
        assert_eq!(lista.len(), 1);
        let c = &lista[0];
        assert_eq!(c.cn, "app.test");
        assert_eq!(c.sans, vec!["app.test", "www.app.test", "10.0.0.5"]);
        let script = fs::read_to_string(c.dir.join(SCRIPT_TEMPLATE_NAME)).unwrap();
        assert!(script.contains("SANS=( app.test www.app.test 10.0.0.5 )"));
        assert!(script.contains("PROVISIONER=\"${MYCERT_PROVISIONER:-test@example.org}\""));

        // errore di step: il certificato esistente resta identico
        let prima = fs::read(c.dir.join("cert.pem")).unwrap();
        fs::write(&fail, "").unwrap();
        assert!(step.rigenera(c, &pw).is_err());
        assert_eq!(fs::read(c.dir.join("cert.pem")).unwrap(), prima);
        fs::remove_file(&fail).unwrap();

        // rigenerazione: stessi nomi + backup
        step.rigenera(c, &pw).unwrap();
        let c2 = certs::scansiona(&cfg).remove(0);
        assert_eq!(c2.sans, c.sans);
        assert_ne!(fs::read(c2.dir.join("cert.pem")).unwrap(), prima);
        let backup = fs::read_dir(&c2.dir).unwrap().flatten().filter(|e| e.file_name().to_string_lossy().starts_with("backup_")).count();
        assert_eq!(backup, 1);

        // rinnovo
        step.rinnova(&c2).unwrap();
        assert_eq!(certs::scansiona(&cfg)[0].cn, "rinnovato");

        // nomi non validi rifiutati prima di chiamare step
        assert!(step.emetti("../x", "../x", &[], "", &pw).is_err());
        assert!(step.emetti("a.test", "a.test", &["a b".into()], "", &pw).is_err());

        // backup completo ed eliminazione
        let tutti = certs::scansiona(&cfg);
        backup_completo(&cfg, &tutti).unwrap();
        elimina(&cfg, &tutti[0]).unwrap();
        assert!(certs::scansiona(&cfg).is_empty());
        assert!(cfg.certs_dir.join(CARTELLA_ELIMINATI).read_dir().unwrap().next().is_some());
        assert!(fs::read_to_string(cfg.log_file()).unwrap().contains("emesso"));
    }

    #[test]
    fn password_salvata_con_permessi() {
        let (_tmp, step, _) = ambiente();
        salva_password(&step.cfg, "x").unwrap();
        let mode = fs::metadata(&step.cfg.password_file).unwrap().permissions().mode() & 0o777;
        assert_eq!(mode, 0o600);
    }
}
