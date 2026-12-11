//! Esportazione dei certificati e dei certificati della CA nei formati più usati.
//!
//! Stessi file di `esportaCertificato` / `esportaCA` in `certificati.sh`.
//! PEM, DER e PKCS#7 sono prodotti qui; PKCS#12 con `step certificate p12`
//! (password passata con un file temporaneo, mai sulla riga di comando).

use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

use x509_parser::pem::Pem;
use x509_parser::prelude::*;

use crate::certs::CertInfo;
use crate::config::{self, Config};
use crate::ops::{logga, permessi, Step};

/// Sottocartella di un certificato con i file esportati.
pub const CARTELLA_ESPORTATI: &str = "esportati";
/// Cartella (dentro CERTS_DIR) con i certificati della CA.
pub const CARTELLA_CA: &str = "_ca";

// ---------------------------------------------------------------- PEM / DER

/// Blocchi CERTIFICATE di un file PEM, in DER, nell'ordine del file.
pub fn certificati_pem(bytes: &[u8]) -> Vec<Vec<u8>> {
    Pem::iter_from_buffer(bytes)
        .filter_map(Result::ok)
        .filter(|p| p.label == "CERTIFICATE")
        .map(|p| p.contents)
        .collect()
}

fn base64(dati: &[u8]) -> String {
    const T: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut s = String::with_capacity(dati.len().div_ceil(3) * 4);
    for c in dati.chunks(3) {
        let n = (u32::from(c[0]) << 16) | (u32::from(*c.get(1).unwrap_or(&0)) << 8) | u32::from(*c.get(2).unwrap_or(&0));
        for i in 0..4 {
            if i <= c.len() {
                s.push(T[(n >> (18 - 6 * i) & 63) as usize] as char);
            } else {
                s.push('=');
            }
        }
    }
    s
}

pub fn pem(der: &[u8]) -> String {
    let b = base64(der);
    let mut s = String::from("-----BEGIN CERTIFICATE-----\n");
    for riga in b.as_bytes().chunks(64) {
        s.push_str(std::str::from_utf8(riga).unwrap_or_default());
        s.push('\n');
    }
    s.push_str("-----END CERTIFICATE-----\n");
    s
}

fn pem_tutti(ders: &[Vec<u8>]) -> String {
    ders.iter().map(|d| pem(d)).collect()
}

// ---------------------------------------------------------------- PKCS#7

fn der_tlv(tag: u8, contenuto: &[u8]) -> Vec<u8> {
    let mut v = vec![tag];
    let n = contenuto.len();
    if n < 0x80 {
        v.push(n as u8);
    } else {
        let byte: Vec<u8> = n.to_be_bytes().into_iter().skip_while(|b| *b == 0).collect();
        v.push(0x80 | byte.len() as u8);
        v.extend(byte);
    }
    v.extend_from_slice(contenuto);
    v
}

/// PKCS#7 "certs-only" (SignedData senza firme), formato .p7b in DER.
pub fn p7b(ders: &[Vec<u8>]) -> Vec<u8> {
    const OID_DATA: &[u8] = &[0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x01];
    const OID_SIGNED: &[u8] = &[0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02];
    let certs: Vec<u8> = ders.concat();
    let signed = [
        &[0x02, 0x01, 0x01][..],     // version 1
        &[0x31, 0x00],               // digestAlgorithms vuoto
        &der_tlv(0x30, OID_DATA),    // contentInfo senza contenuto
        &der_tlv(0xA0, &certs),      // [0] IMPLICIT certificates
        &[0x31, 0x00],               // signerInfos vuoto
    ]
    .concat();
    der_tlv(0x30, &[OID_SIGNED, &der_tlv(0xA0, &der_tlv(0x30, &signed))].concat())
}

// ---------------------------------------------------------------- scrittura

struct Uscita {
    dir: PathBuf,
    file: Vec<String>,
}

impl Uscita {
    fn new(dir: PathBuf) -> Result<Self, String> {
        fs::create_dir_all(&dir).map_err(|e| format!("creazione {}: {e}", dir.display()))?;
        Ok(Uscita { dir, file: vec![] })
    }

    fn scrivi(&mut self, nome: &str, dati: &[u8], privato: bool, uso: &str) -> Result<(), String> {
        let p = self.dir.join(nome);
        // i file con la chiave nascono già con permessi 600
        let _ = fs::remove_file(&p);
        let mut f = apri_nuovo(&p, privato).map_err(|e| format!("{nome}: {e}"))?;
        f.write_all(dati).map_err(|e| format!("{nome}: {e}"))?;
        self.aggiungi(nome, uso);
        Ok(())
    }

    fn aggiungi(&mut self, nome: &str, uso: &str) {
        self.file.push(format!("{nome:<28} {uso}"));
    }

    fn leggimi(&self, intestazione: &str) -> Result<(), String> {
        let testo = format!("{intestazione}\n\n{}\n", self.file.join("\n"));
        fs::write(self.dir.join("LEGGIMI.txt"), testo).map_err(|e| e.to_string())
    }

    fn riepilogo(&self, titolo: &str, note: &[String]) -> String {
        let mut s = format!("{titolo}\n📁 {}\n\n{}\n", self.dir.display(), self.file.join("\n"));
        for n in note {
            s.push_str(&format!("\n⚠️ {n}"));
        }
        s
    }
}

fn apri_nuovo(p: &Path, privato: bool) -> std::io::Result<fs::File> {
    let mut o = fs::OpenOptions::new();
    o.write(true).create_new(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        o.mode(if privato { 0o600 } else { 0o644 });
    }
    let _ = privato;
    o.open(p)
}

/// Nome di file sicuro anche su Windows (`*.esempio.lan` -> `wildcard.esempio.lan`).
pub fn nome_file(nome: &str) -> String {
    nome.replace('*', "wildcard")
}

/// Root della CA configurata in step (bootstrap), in DER.
fn root_ca() -> Result<Vec<u8>, String> {
    let ca = config::ca_info().ok_or("Nessuna CA configurata per step (manca step ca bootstrap)")?;
    let bytes = fs::read(&ca.root).map_err(|e| format!("root della CA {}: {e}", ca.root))?;
    certificati_pem(&bytes).into_iter().next().ok_or_else(|| format!("{}: nessun certificato", ca.root))
}

// ---------------------------------------------------------------- certificato

impl Step {
    /// Esporta `cert` in `<cartella>/esportati/`. `password_p12` vuota = PKCS#12 senza password.
    pub fn esporta(&self, cert: &CertInfo, password_p12: &str) -> Result<String, String> {
        let bytes = fs::read(cert.dir.join("cert.pem")).map_err(|e| format!("cert.pem: {e}"))?;
        let catena_completa = certificati_pem(&bytes);
        let (foglia, catena) = catena_completa.split_first().ok_or("cert.pem non contiene certificati")?;
        let chiave = fs::read(cert.dir.join("key.pem")).map_err(|e| format!("key.pem: {e}"))?;
        let mut note = vec![];
        let root = match root_ca() {
            Ok(r) if !catena.contains(&r) => Some(r),
            Ok(_) => None,
            Err(e) => {
                note.push(format!("root non inclusa in .p7b/.p12: {e}"));
                None
            }
        };

        let n = nome_file(&cert.nome);
        let mut out = Uscita::new(cert.dir.join(CARTELLA_ESPORTATI))?;
        let fullchain = pem_tutti(&catena_completa);
        let mut con_root = catena_completa.clone();
        con_root.extend(root.clone());

        out.scrivi(&format!("{n}.crt"), pem(foglia).as_bytes(), false, "certificato PEM, senza catena")?;
        out.scrivi(&format!("{n}.cer"), foglia, false, "certificato DER (Windows, Android, Java)")?;
        if !catena.is_empty() {
            out.scrivi(&format!("{n}-chain.pem"), pem_tutti(catena).as_bytes(), false, "catena intermedia PEM (Apache SSLCertificateChainFile)")?;
        }
        out.scrivi(&format!("{n}-fullchain.pem"), fullchain.as_bytes(), false, "certificato + intermedia PEM (nginx, Traefik, Caddy, Apache ≥2.4.8)")?;
        out.scrivi(&format!("{n}.key"), &chiave, true, "chiave privata PEM")?;
        let mut combinato = fullchain.into_bytes();
        if !combinato.ends_with(b"\n") {
            combinato.push(b'\n');
        }
        combinato.extend_from_slice(&chiave);
        out.scrivi(&format!("{n}-combined.pem"), &combinato, true, "certificato + intermedia + chiave (HAProxy, lighttpd, Webmin)")?;
        out.scrivi(&format!("{n}.p7b"), &p7b(&con_root), false, "PKCS#7 con catena e root, senza chiave (Windows, IIS, Java)")?;

        // PKCS#12: step legge certificato e catena da file
        let tmp = tempfile::tempdir().map_err(|e| e.to_string())?;
        let ca_tmp = tmp.path().join("ca.pem");
        fs::write(&ca_tmp, pem_tutti(&con_root[1..])).map_err(|e| e.to_string())?;
        let mut pw_args: Vec<String> = vec![];
        if password_p12.is_empty() {
            pw_args.extend(["--no-password".into(), "--insecure".into()]);
            note.push("PKCS#12 senza password: proteggi i file .p12/.pfx".into());
        } else {
            let p = tmp.path().join("pw");
            fs::write(&p, password_p12).map_err(|e| e.to_string())?;
            pw_args.extend(["--password-file".into(), p.display().to_string()]);
        }
        for (file, legacy, uso) in [
            (format!("{n}.p12"), false, "PKCS#12 moderno, AES (Firefox, Java keytool, OpenSSL 3, Windows Server 2019+)"),
            (format!("{n}.pfx"), true, "PKCS#12 compatibile (Portachiavi macOS, iOS, Android, Windows/IIS)"),
        ] {
            let dest = out.dir.join(&file);
            let _ = fs::remove_file(&dest);
            let mut args: Vec<String> = vec![
                "certificate".into(),
                "p12".into(),
                dest.display().to_string(),
                out.dir.join(format!("{n}.crt")).display().to_string(),
                out.dir.join(format!("{n}.key")).display().to_string(),
                "--force".into(),
            ];
            if con_root.len() > 1 {
                args.extend(["--ca".into(), ca_tmp.display().to_string()]);
            }
            if legacy {
                args.push("--legacy".into());
            }
            args.extend(pw_args.iter().cloned());
            match self.esegui(&args) {
                Ok(_) => {
                    permessi(&dest, 0o600);
                    out.aggiungi(&file, uso);
                }
                Err(e) => note.push(format!("{file} non creato: {}", e.trim())),
            }
        }

        out.leggimi(&format!(
            "Certificato {} esportato da MyCert desktop v{}\nI file .key, -combined.pem, .p12 e .pfx contengono la chiave privata.",
            cert.nome,
            env!("CARGO_PKG_VERSION")
        ))?;
        logga(&self.cfg, &format!("Certificato '{}' esportato in {} [desktop]", cert.nome, out.dir.display()));
        Ok(out.riepilogo(&format!("📤 Certificato '{}' esportato", cert.nome), &note))
    }
}

// ---------------------------------------------------------------- CA

/// Intermedie emesse dalla root, ricavate dalle catene dei certificati
/// (prima la più recente). Non serve contattare la CA.
fn intermedie(root: &[u8], lista: &[CertInfo]) -> Vec<Vec<u8>> {
    let Ok((_, r)) = X509Certificate::from_der(root) else { return vec![] };
    let soggetto_root = r.subject().as_raw().to_vec();
    let mut trovate: Vec<(i64, Vec<u8>)> = vec![];
    for c in lista {
        let Ok(bytes) = fs::read(c.dir.join("cert.pem")) else { continue };
        for der in certificati_pem(&bytes).into_iter().skip(1) {
            if der == root || trovate.iter().any(|(_, d)| *d == der) {
                continue;
            }
            let Ok((_, x)) = X509Certificate::from_der(&der) else { continue };
            if x.issuer().as_raw() == soggetto_root.as_slice() && x.validity().is_valid() {
                trovate.push((x.validity().not_before.timestamp(), der.clone()));
            }
        }
    }
    trovate.sort_by(|a, b| b.0.cmp(&a.0));
    trovate.into_iter().map(|(_, d)| d).collect()
}

/// Esporta root e intermedia della CA in `CERTS_DIR/_ca/`.
pub fn esporta_ca(cfg: &Config, lista: &[CertInfo]) -> Result<String, String> {
    let root = root_ca()?;
    let inter = intermedie(&root, lista);
    let mut out = Uscita::new(cfg.certs_dir.join(CARTELLA_CA))?;
    let mut note = vec![];

    out.scrivi("root_ca.crt", pem(&root).as_bytes(), false, "root PEM (Linux, Firefox, Docker, Proxmox)")?;
    out.scrivi("root_ca.cer", &root, false, "root DER (Windows, Android, Java, macOS)")?;
    if let Some(i) = inter.first() {
        out.scrivi("intermediate_ca.crt", pem(i).as_bytes(), false, "intermedia PEM")?;
        out.scrivi("intermediate_ca.cer", i, false, "intermedia DER")?;
    } else {
        note.push("Intermedia non trovata: emetti almeno un certificato e ripeti l'esportazione".into());
    }
    let mut catena = inter.into_iter().take(1).collect::<Vec<_>>();
    catena.push(root);
    out.scrivi("ca_chain.pem", pem_tutti(&catena).as_bytes(), false, "intermedia + root PEM (bundle per client e proxy)")?;
    out.scrivi("ca_chain.p7b", &p7b(&catena), false, "intermedia + root PKCS#7 (Windows, Java)")?;

    let ca = config::ca_info();
    out.leggimi(&format!(
        "Certificati della CA {} esportati da MyCert desktop v{}\nFingerprint SHA-256 della root: {}\n\
         Per fidarsi della CA basta installare la root (root_ca.crt o root_ca.cer).",
        ca.as_ref().map(|c| c.url.as_str()).unwrap_or("?"),
        env!("CARGO_PKG_VERSION"),
        ca.as_ref().map(|c| c.fingerprint.as_str()).unwrap_or("?"),
    ))?;
    logga(cfg, &format!("Certificati della CA esportati in {} [desktop]", out.dir.display()));
    Ok(out.riepilogo("🏛️ Certificati della CA esportati", &note))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn codifica_base64() {
        assert_eq!(base64(b""), "");
        assert_eq!(base64(b"f"), "Zg==");
        assert_eq!(base64(b"fo"), "Zm8=");
        assert_eq!(base64(b"foo"), "Zm9v");
        assert_eq!(base64(b"foobar"), "Zm9vYmFy");
    }

    #[test]
    fn lunghezze_der() {
        assert_eq!(der_tlv(0x04, &[1, 2]), vec![0x04, 2, 1, 2]);
        assert_eq!(&der_tlv(0x04, &[0; 200])[..3], &[0x04, 0x81, 200]);
        assert_eq!(&der_tlv(0x04, &[0; 300])[..4], &[0x04, 0x82, 0x01, 0x2C]);
    }

    #[test]
    fn nomi_file() {
        assert_eq!(nome_file("*.esempio.lan"), "wildcard.esempio.lan");
        assert_eq!(nome_file("app.esempio.lan"), "app.esempio.lan");
    }

    /// Il .p7b prodotto deve essere letto da openssl con tutti i certificati.
    #[cfg(unix)]
    #[test]
    fn p7b_letto_da_openssl() {
        use std::process::Command;
        let tmp = tempfile::tempdir().unwrap();
        let mut ders = vec![];
        for cn in ["uno", "due"] {
            let crt = tmp.path().join(format!("{cn}.pem"));
            let ok = Command::new("openssl")
                .args(["req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-days", "1"])
                .args(["-subj", &format!("/CN={cn}"), "-keyout", "/dev/null", "-out"])
                .arg(&crt)
                .output()
                .unwrap();
            assert!(ok.status.success());
            let bytes = fs::read(&crt).unwrap();
            let d = certificati_pem(&bytes);
            assert_eq!(pem(&d[0]).trim(), String::from_utf8(bytes).unwrap().trim());
            ders.extend(d);
        }
        let p = tmp.path().join("x.p7b");
        fs::write(&p, p7b(&ders)).unwrap();
        let out = Command::new("openssl").args(["pkcs7", "-inform", "DER", "-print_certs", "-noout", "-in"]).arg(&p).output().unwrap();
        let testo = String::from_utf8_lossy(&out.stdout);
        assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
        assert!(testo.contains("CN=uno") || testo.contains("CN = uno"), "{testo}");
        assert!(testo.contains("CN=due") || testo.contains("CN = due"), "{testo}");
    }
}
