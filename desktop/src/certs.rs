//! Lettura dei certificati presenti in `CERTS_DIR/<nome>/cert.pem`.

use std::fs;
use std::net::IpAddr;
use std::path::{Path, PathBuf};

use x509_parser::extensions::GeneralName;
use x509_parser::pem::parse_x509_pem;

use crate::config::Config;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Stato {
    Scaduto,
    Critico,
    Warning,
    Valido,
    Sconosciuto,
}

impl Stato {
    pub fn da_giorni(giorni: Option<i64>, cfg: &Config) -> Stato {
        match giorni {
            None => Stato::Sconosciuto,
            Some(g) if g < 0 => Stato::Scaduto,
            Some(g) if g <= cfg.soglia_critica => Stato::Critico,
            Some(g) if g <= cfg.soglia_warning => Stato::Warning,
            Some(_) => Stato::Valido,
        }
    }

    pub fn etichetta(self) -> &'static str {
        match self {
            Stato::Scaduto => "SCADUTO",
            Stato::Critico => "CRITICO",
            Stato::Warning => "WARNING",
            Stato::Valido => "VALIDO",
            Stato::Sconosciuto => "?",
        }
    }
}

#[derive(Clone, Debug)]
pub struct CertInfo {
    /// Nome della cartella.
    pub nome: String,
    pub dir: PathBuf,
    pub cn: String,
    pub sans: Vec<String>,
    pub issuer: String,
    /// Scadenza (timestamp Unix).
    pub scadenza: Option<i64>,
    pub giorni: Option<i64>,
    pub stato: Stato,
    pub errore: Option<String>,
}

pub struct Dati {
    pub cn: String,
    pub sans: Vec<String>,
    pub issuer: String,
    pub scadenza: i64,
}

/// Legge CN, SAN, emittente e scadenza da un file PEM.
pub fn leggi_pem(path: &Path) -> Result<Dati, String> {
    let bytes = fs::read(path).map_err(|e| format!("lettura: {e}"))?;
    let (_, pem) = parse_x509_pem(&bytes).map_err(|e| format!("PEM non valido: {e}"))?;
    let cert = pem.parse_x509().map_err(|e| format!("X.509 non valido: {e}"))?;

    let cn = cert
        .subject()
        .iter_common_name()
        .next()
        .and_then(|a| a.as_str().ok())
        .unwrap_or_default()
        .to_string();
    let issuer = cert
        .issuer()
        .iter_common_name()
        .next()
        .and_then(|a| a.as_str().ok())
        .unwrap_or_default()
        .to_string();

    let mut sans = Vec::new();
    if let Ok(Some(ext)) = cert.subject_alternative_name() {
        for gn in &ext.value.general_names {
            match gn {
                GeneralName::DNSName(s) | GeneralName::RFC822Name(s) | GeneralName::URI(s) => {
                    sans.push(s.to_string())
                }
                GeneralName::IPAddress(b) => {
                    let ip = match b.len() {
                        4 => <[u8; 4]>::try_from(*b).ok().map(IpAddr::from),
                        16 => <[u8; 16]>::try_from(*b).ok().map(IpAddr::from),
                        _ => None,
                    };
                    if let Some(ip) = ip {
                        sans.push(ip.to_string());
                    }
                }
                _ => {}
            }
        }
    }

    Ok(Dati {
        cn,
        sans,
        issuer,
        scadenza: cert.validity().not_after.timestamp(),
    })
}

pub fn ora() -> i64 {
    time::OffsetDateTime::now_utc().unix_timestamp()
}

/// Giorni rimanenti, arrotondati come in certificati.sh (divisione intera).
pub fn giorni_da(scadenza: i64) -> i64 {
    (scadenza - ora()) / 86_400
}

fn cartella_ignorata(nome: &str) -> bool {
    nome.starts_with("backup") || nome.starts_with('.') || nome == crate::ops::CARTELLA_ELIMINATI
}

/// Elenca i certificati (una cartella per certificato), ordinati per nome.
pub fn scansiona(cfg: &Config) -> Vec<CertInfo> {
    let mut out = Vec::new();
    let Ok(rd) = fs::read_dir(&cfg.certs_dir) else {
        return out;
    };
    for e in rd.flatten() {
        let dir = e.path();
        let nome = e.file_name().to_string_lossy().to_string();
        let pem = dir.join("cert.pem");
        if !dir.is_dir() || cartella_ignorata(&nome) || !pem.is_file() {
            continue;
        }
        out.push(info(cfg, nome, dir, &pem));
    }
    out.sort_by(|a, b| a.nome.cmp(&b.nome));
    out
}

fn info(cfg: &Config, nome: String, dir: PathBuf, pem: &Path) -> CertInfo {
    match leggi_pem(pem) {
        Ok(d) => {
            let giorni = Some(giorni_da(d.scadenza));
            CertInfo {
                cn: if d.cn.is_empty() { nome.clone() } else { d.cn },
                nome,
                dir,
                sans: d.sans,
                issuer: d.issuer,
                scadenza: Some(d.scadenza),
                giorni,
                stato: Stato::da_giorni(giorni, cfg),
                errore: None,
            }
        }
        Err(e) => CertInfo {
            cn: nome.clone(),
            nome,
            dir,
            sans: vec![],
            issuer: String::new(),
            scadenza: None,
            giorni: None,
            stato: Stato::Sconosciuto,
            errore: Some(e),
        },
    }
}

pub fn formatta_data(ts: i64) -> String {
    let fmt = time::macros::format_description!("[day]/[month]/[year] [hour]:[minute]");
    let dt = time::OffsetDateTime::from_unix_timestamp(ts).unwrap_or(time::OffsetDateTime::UNIX_EPOCH);
    let dt = match time::UtcOffset::current_local_offset() {
        Ok(off) => dt.to_offset(off),
        Err(_) => dt,
    };
    dt.format(&fmt).unwrap_or_default()
}

/// Validazione dei nomi come in certificati.sh.
pub fn nome_valido(n: &str) -> bool {
    let corpo = n.strip_prefix("*.").unwrap_or(n);
    !corpo.is_empty()
        && !n.contains("..")
        && corpo.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-')
        && corpo.chars().next().is_some_and(|c| c.is_ascii_alphanumeric())
        && corpo.chars().last().is_some_and(|c| c.is_ascii_alphanumeric())
}

pub fn san_valido(s: &str) -> bool {
    !s.is_empty() && s.chars().all(|c| c.is_ascii_alphanumeric() || "*.:@_-".contains(c))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validazione_nomi() {
        assert!(nome_valido("app.iz0bec.loc"));
        assert!(nome_valido("*.iz0bec.loc"));
        assert!(nome_valido("localhost"));
        assert!(!nome_valido("../evil"));
        assert!(!nome_valido("a b"));
        assert!(!nome_valido("x;rm"));
        assert!(!nome_valido("-a"));
        assert!(san_valido("10.0.0.5"));
        assert!(san_valido("fe80::1"));
        assert!(!san_valido("a b"));
    }

    #[test]
    fn stati() {
        let c = Config::default();
        assert_eq!(Stato::da_giorni(Some(-1), &c), Stato::Scaduto);
        assert_eq!(Stato::da_giorni(Some(7), &c), Stato::Critico);
        assert_eq!(Stato::da_giorni(Some(30), &c), Stato::Warning);
        assert_eq!(Stato::da_giorni(Some(31), &c), Stato::Valido);
        assert_eq!(Stato::da_giorni(None, &c), Stato::Sconosciuto);
    }
}
