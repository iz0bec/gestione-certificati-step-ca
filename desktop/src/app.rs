//! Interfaccia grafica (egui).

use std::path::PathBuf;
use std::sync::mpsc::{self, Receiver};

use eframe::egui::{self, Color32, RichText};
use egui_extras::{Column, TableBuilder};

use crate::certs::{self, CertInfo, Stato};
use crate::config::{self, Config};
use crate::ops::{self, Password, Step};

const ROSSO: Color32 = Color32::from_rgb(0xd9, 0x3f, 0x3f);
const ARANCIO: Color32 = Color32::from_rgb(0xe8, 0x8a, 0x1a);
const GIALLO: Color32 = Color32::from_rgb(0xd4, 0xb1, 0x06);
const VERDE: Color32 = Color32::from_rgb(0x2e, 0xa0, 0x43);

fn colore(s: Stato) -> Color32 {
    match s {
        Stato::Scaduto => ROSSO,
        Stato::Critico => ARANCIO,
        Stato::Warning => GIALLO,
        Stato::Valido => VERDE,
        Stato::Sconosciuto => Color32::GRAY,
    }
}

/// Operazioni che richiedono step (eseguite in un thread separato).
#[derive(Clone)]
enum Azione {
    Emetti { nome_dir: String, cn: String, sans: Vec<String>, durata: String },
    Rigenera(CertInfo),
    RigeneraScaduti(Vec<CertInfo>),
    Rinnova(CertInfo),
    Elimina(CertInfo),
    Backup(Vec<CertInfo>),
    Dettagli(CertInfo),
}

impl Azione {
    fn serve_password(&self) -> bool {
        matches!(self, Azione::Emetti { .. } | Azione::Rigenera(_) | Azione::RigeneraScaduti(_))
    }
    fn titolo(&self) -> String {
        match self {
            Azione::Emetti { cn, .. } => format!("Emissione {cn}"),
            Azione::Rigenera(c) => format!("Rigenerazione {}", c.nome),
            Azione::RigeneraScaduti(v) => format!("Rigenerazione di {} certificati", v.len()),
            Azione::Rinnova(c) => format!("Rinnovo {}", c.nome),
            Azione::Elimina(c) => format!("Eliminazione {}", c.nome),
            Azione::Backup(_) => "Backup completo".into(),
            Azione::Dettagli(c) => format!("Dettagli {}", c.nome),
        }
    }
}

enum Risultato {
    Ok(String),
    Errore(String),
    Dettagli(String, String),
    /// Rinnovo fallito: proporre la rigenerazione.
    RinnovoFallito(CertInfo, String),
}

struct Lavoro {
    titolo: String,
    rx: Receiver<Risultato>,
}

enum Dialogo {
    Nuovo { nome: String, sans: String, durata: String, errore: String },
    Conferma { testo: String, azione: Azione },
    Password { azione: Azione, pw: String, ricorda: bool, salva: bool },
    Testo { titolo: String, testo: String, errore: bool, proponi: Option<CertInfo> },
    Impostazioni { bozza: Bozza, errore: String },
}

#[derive(Clone)]
struct Bozza {
    certs_dir: String,
    password_file: String,
    provisioner: String,
    dominio: String,
    soglia_critica: String,
    soglia_warning: String,
    step_bin: String,
}

impl Bozza {
    fn da(c: &Config) -> Self {
        Bozza {
            certs_dir: c.certs_dir.display().to_string(),
            password_file: c.password_file.display().to_string(),
            provisioner: c.provisioner.clone(),
            dominio: c.dominio.clone(),
            soglia_critica: c.soglia_critica.to_string(),
            soglia_warning: c.soglia_warning.to_string(),
            step_bin: c.step_bin.clone(),
        }
    }
    fn in_config(&self) -> Result<Config, String> {
        let num = |s: &str, n: &str| s.trim().parse::<i64>().map_err(|_| format!("{n}: numero non valido"));
        Ok(Config {
            certs_dir: PathBuf::from(self.certs_dir.trim()),
            password_file: PathBuf::from(self.password_file.trim()),
            provisioner: self.provisioner.trim().into(),
            dominio: self.dominio.trim().into(),
            soglia_critica: num(&self.soglia_critica, "Soglia critica")?,
            soglia_warning: num(&self.soglia_warning, "Soglia warning")?,
            step_bin: self.step_bin.trim().into(),
        })
    }
}

enum Esito {
    Tieni,
    Chiudi,
}

pub struct MyCertApp {
    cfg: Config,
    certs: Vec<CertInfo>,
    filtro: String,
    log: Vec<(bool, String)>,
    ca: Option<Result<String, String>>,
    ca_rx: Option<Receiver<Result<String, String>>>,
    lavoro: Option<Lavoro>,
    dialogo: Option<Dialogo>,
    password_sessione: Option<String>,
}

impl MyCertApp {
    pub fn new(cc: &eframe::CreationContext<'_>) -> Self {
        let mut app = MyCertApp {
            cfg: Config::load(),
            certs: vec![],
            filtro: String::new(),
            log: vec![],
            ca: None,
            ca_rx: None,
            lavoro: None,
            dialogo: None,
            password_sessione: None,
        };
        app.ricarica();
        app.controlla_ca(&cc.egui_ctx);
        app
    }

    fn ricarica(&mut self) {
        self.certs = certs::scansiona(&self.cfg);
    }

    fn scrivi_log(&mut self, ok: bool, testo: impl Into<String>) {
        self.log.push((ok, testo.into()));
        if self.log.len() > 500 {
            self.log.remove(0);
        }
    }

    fn controlla_ca(&mut self, ctx: &egui::Context) {
        let cfg = self.cfg.clone();
        let (tx, rx) = mpsc::channel();
        let ctx = ctx.clone();
        std::thread::spawn(move || {
            let r = Step::new(cfg).and_then(|s| s.health());
            let _ = tx.send(r);
            ctx.request_repaint();
        });
        self.ca = None;
        self.ca_rx = Some(rx);
    }

    /// Punto d'ingresso delle azioni: chiede la password se serve, poi avvia.
    fn richiedi(&mut self, azione: Azione) {
        if azione.serve_password() && self.password().is_none() {
            self.dialogo = Some(Dialogo::Password { azione, pw: String::new(), ricorda: true, salva: false });
        } else {
            self.avvia(azione);
        }
    }

    fn password(&self) -> Option<Password> {
        if self.cfg.password_file.is_file() {
            Some(Password::File(self.cfg.password_file.clone()))
        } else {
            self.password_sessione.clone().map(Password::Testo)
        }
    }

    fn avvia(&mut self, azione: Azione) {
        let pw = self.password();
        self.avvia_con(azione, pw);
    }

    fn avvia_con(&mut self, azione: Azione, pw: Option<Password>) {
        let cfg = self.cfg.clone();
        let titolo = azione.titolo();
        let (tx, rx) = mpsc::channel();
        std::thread::spawn(move || {
            let r = esegui(cfg, azione, pw);
            let _ = tx.send(r);
        });
        self.scrivi_log(true, format!("▶ {titolo}…"));
        self.lavoro = Some(Lavoro { titolo, rx });
    }

    fn controlla_lavoro(&mut self) {
        if let Some(rx) = &self.ca_rx {
            if let Ok(r) = rx.try_recv() {
                self.ca = Some(r);
                self.ca_rx = None;
            }
        }
        let Some(l) = &self.lavoro else { return };
        let Ok(r) = l.rx.try_recv() else { return };
        let titolo = l.titolo.clone();
        self.lavoro = None;
        match r {
            Risultato::Ok(t) => {
                self.scrivi_log(true, t.trim().to_string());
                self.dialogo = Some(Dialogo::Testo { titolo, testo: t, errore: false, proponi: None });
            }
            Risultato::Errore(t) => {
                self.scrivi_log(false, t.trim().to_string());
                self.dialogo = Some(Dialogo::Testo { titolo, testo: t, errore: true, proponi: None });
            }
            Risultato::Dettagli(t, testo) => {
                self.dialogo = Some(Dialogo::Testo { titolo: t, testo, errore: false, proponi: None });
            }
            Risultato::RinnovoFallito(c, t) => {
                self.scrivi_log(false, t.trim().to_string());
                self.dialogo = Some(Dialogo::Testo {
                    titolo,
                    testo: format!(
                        "Il rinnovo non è riuscito (un certificato scaduto non si può rinnovare).\n\n{t}"
                    ),
                    errore: true,
                    proponi: Some(c),
                });
            }
        }
        self.ricarica();
    }

    // ------------------------------------------------------------ disegno

    fn barra(&mut self, ui: &mut egui::Ui) {
        let occupato = self.lavoro.is_some();
        ui.horizontal_wrapped(|ui| {
            ui.heading(RichText::new("🔐 MyCert").strong());
            ui.separator();
            match &self.ca {
                None => {
                    ui.spinner();
                    ui.label("CA…");
                }
                Some(Ok(_)) => {
                    ui.label(RichText::new("● CA raggiungibile").color(VERDE));
                }
                Some(Err(e)) => {
                    ui.label(RichText::new("● CA non raggiungibile").color(ROSSO))
                        .on_hover_text(e.as_str());
                }
            }
            ui.separator();
            if ui.add_enabled(!occupato, egui::Button::new("➕ Nuovo")).clicked() {
                self.dialogo = Some(Dialogo::Nuovo {
                    nome: String::new(),
                    sans: String::new(),
                    durata: String::new(),
                    errore: String::new(),
                });
            }
            let scaduti: Vec<CertInfo> =
                self.certs.iter().filter(|c| c.stato == Stato::Scaduto).cloned().collect();
            let testo = format!("🔁 Rigenera scaduti ({})", scaduti.len());
            if ui.add_enabled(!occupato && !scaduti.is_empty(), egui::Button::new(testo)).clicked() {
                let elenco: Vec<String> = scaduti.iter().map(|c| format!("• {}", c.nome)).collect();
                self.dialogo = Some(Dialogo::Conferma {
                    testo: format!(
                        "Rigenero {} certificati scaduti con gli stessi nomi?\n\n{}\n\nI precedenti vengono salvati in backup.",
                        scaduti.len(),
                        elenco.join("\n")
                    ),
                    azione: Azione::RigeneraScaduti(scaduti),
                });
            }
            if ui.add_enabled(!occupato && !self.certs.is_empty(), egui::Button::new("💾 Backup")).clicked() {
                self.dialogo = Some(Dialogo::Conferma {
                    testo: format!("Backup completo di {} certificati?", self.certs.len()),
                    azione: Azione::Backup(self.certs.clone()),
                });
            }
            if ui.button("🔄 Aggiorna").clicked() {
                self.ricarica();
                self.controlla_ca(ui.ctx());
            }
            if ui.button("📁 Cartella").clicked() {
                ops::apri_cartella(&self.cfg.certs_dir);
            }
            if ui.button("⚙ Impostazioni").clicked() {
                self.dialogo = Some(Dialogo::Impostazioni { bozza: Bozza::da(&self.cfg), errore: String::new() });
            }
            if let Some(l) = &self.lavoro {
                ui.separator();
                ui.spinner();
                ui.label(&l.titolo);
            }
        });
    }

    fn riepilogo(&mut self, ui: &mut egui::Ui) {
        let conta = |s: Stato| self.certs.iter().filter(|c| c.stato == s).count();
        ui.horizontal_wrapped(|ui| {
            for (s, nome) in [
                (Stato::Scaduto, "Scaduti"),
                (Stato::Critico, "Critici"),
                (Stato::Warning, "In scadenza"),
                (Stato::Valido, "Validi"),
            ] {
                ui.label(RichText::new(format!("● {nome}: {}", conta(s))).color(colore(s)).strong());
                ui.add_space(8.0);
            }
            ui.separator();
            ui.label("🔎");
            ui.add(egui::TextEdit::singleline(&mut self.filtro).hint_text("filtra per nome o SAN").desired_width(220.0));
            ui.separator();
            ui.label(RichText::new(self.cfg.certs_dir.display().to_string()).weak());
        });
    }

    fn tabella(&mut self, ui: &mut egui::Ui) {
        let filtro = self.filtro.to_lowercase();
        let righe: Vec<CertInfo> = self
            .certs
            .iter()
            .filter(|c| {
                filtro.is_empty()
                    || c.nome.to_lowercase().contains(&filtro)
                    || c.sans.iter().any(|s| s.to_lowercase().contains(&filtro))
            })
            .cloned()
            .collect();
        if righe.is_empty() {
            ui.add_space(20.0);
            ui.label(if self.certs.is_empty() {
                format!("Nessun certificato in {}", self.cfg.certs_dir.display())
            } else {
                "Nessun certificato corrisponde al filtro.".into()
            });
            return;
        }
        let occupato = self.lavoro.is_some();
        let mut azione: Option<Azione> = None;
        let mut conferma: Option<(String, Azione)> = None;

        TableBuilder::new(ui)
            .striped(true)
            .resizable(true)
            .cell_layout(egui::Layout::left_to_right(egui::Align::Center))
            .column(Column::auto().at_least(90.0))
            .column(Column::auto().at_least(170.0))
            .column(Column::remainder().at_least(160.0).clip(true))
            .column(Column::auto().at_least(120.0))
            .column(Column::auto().at_least(60.0))
            .column(Column::exact(250.0))
            .header(22.0, |mut h| {
                for t in ["Stato", "Nome", "SAN", "Scadenza", "Giorni", "Azioni"] {
                    h.col(|ui| {
                        ui.strong(t);
                    });
                }
            })
            .body(|mut body| {
                for c in &righe {
                    body.row(26.0, |mut r| {
                        r.col(|ui| {
                            ui.label(RichText::new(c.stato.etichetta()).color(colore(c.stato)).strong());
                        });
                        r.col(|ui| {
                            let l = ui.label(&c.nome);
                            let mut tip = format!("CN: {}\nEmittente: {}", c.cn, c.issuer);
                            if let Some(e) = &c.errore {
                                tip.push_str(&format!("\nErrore: {e}"));
                            }
                            l.on_hover_text(tip);
                        });
                        r.col(|ui| {
                            let s = c.sans.join(", ");
                            ui.label(&s).on_hover_text(c.sans.join("\n"));
                        });
                        r.col(|ui| {
                            ui.label(c.scadenza.map(certs::formatta_data).unwrap_or_else(|| "N/A".into()));
                        });
                        r.col(|ui| {
                            ui.label(c.giorni.map(|g| g.to_string()).unwrap_or_else(|| "?".into()));
                        });
                        r.col(|ui| {
                            ui.add_enabled_ui(!occupato, |ui| {
                                if ui.button("🔍").on_hover_text("Dettagli (step certificate inspect)").clicked() {
                                    azione = Some(Azione::Dettagli(c.clone()));
                                }
                                if ui.button("Rinnova").on_hover_text("Rinnova (step ca renew, non serve password)").clicked() {
                                    azione = Some(Azione::Rinnova(c.clone()));
                                }
                                if ui.button("Rigenera").on_hover_text("Rigenera con gli stessi nomi (serve la password CA)").clicked() {
                                    conferma = Some((
                                        format!("Rigenero '{}' con gli stessi nomi?\n\nCN: {}\nSAN: {}\n\nIl precedente viene salvato in backup.", c.nome, c.cn, c.sans.join(", ")),
                                        Azione::Rigenera(c.clone()),
                                    ));
                                }
                                if ui.button("📁").on_hover_text("Apri cartella").clicked() {
                                    ops::apri_cartella(&c.dir);
                                }
                                if ui.button("🗑").on_hover_text("Elimina (spostato in _eliminati)").clicked() {
                                    conferma = Some((
                                        format!("Elimino '{}'?\n\nLa cartella viene spostata in {}/ (recuperabile).", c.nome, ops::CARTELLA_ELIMINATI),
                                        Azione::Elimina(c.clone()),
                                    ));
                                }
                            });
                        });
                    });
                }
            });

        if let Some(a) = azione {
            self.richiedi(a);
        }
        if let Some((testo, a)) = conferma {
            self.dialogo = Some(Dialogo::Conferma { testo, azione: a });
        }
    }

    fn pannello_log(&mut self, ui: &mut egui::Ui) {
        ui.horizontal(|ui| {
            ui.strong("Registro");
            if ui.small_button("Pulisci").clicked() {
                self.log.clear();
            }
        });
        egui::ScrollArea::vertical().stick_to_bottom(true).auto_shrink([false, false]).show(ui, |ui| {
            for (ok, t) in &self.log {
                let r = RichText::new(t).monospace();
                ui.label(if *ok { r } else { r.color(ROSSO) });
            }
        });
    }

    fn dialoghi(&mut self, ctx: &egui::Context) {
        let Some(mut d) = self.dialogo.take() else { return };
        let esito = match &mut d {
            Dialogo::Nuovo { nome, sans, durata, errore } => self.dlg_nuovo(ctx, nome, sans, durata, errore),
            Dialogo::Conferma { testo, azione } => {
                let (testo, azione) = (testo.clone(), azione.clone());
                self.dlg_conferma(ctx, &testo, azione)
            }
            Dialogo::Password { azione, pw, ricorda, salva } => {
                let azione = azione.clone();
                self.dlg_password(ctx, azione, pw, ricorda, salva)
            }
            Dialogo::Testo { titolo, testo, errore, proponi } => {
                let (titolo, testo, errore, proponi) = (titolo.clone(), testo.clone(), *errore, proponi.clone());
                self.dlg_testo(ctx, &titolo, &testo, errore, proponi)
            }
            Dialogo::Impostazioni { bozza, errore } => self.dlg_impostazioni(ctx, bozza, errore),
        };
        // un dialogo può aprirne un altro (es. conferma → password)
        if matches!(esito, Esito::Tieni) && self.dialogo.is_none() {
            self.dialogo = Some(d);
        }
    }

    fn dlg_nuovo(
        &mut self,
        ctx: &egui::Context,
        nome: &mut String,
        sans: &mut String,
        durata: &mut String,
        errore: &mut String,
    ) -> Esito {
        let mut esito = Esito::Tieni;
        let r = egui::Modal::new(egui::Id::unique("nuovo")).show(ctx, |ui| {
            ui.set_width(460.0);
            ui.heading("➕ Nuovo certificato");
            ui.add_space(6.0);
            ui.label(format!("Nome (FQDN, oppure solo nome per .{}):", self.cfg.dominio));
            ui.add(egui::TextEdit::singleline(nome).hint_text(format!("app.{}", self.cfg.dominio)).desired_width(f32::INFINITY));
            ui.label("Nomi alternativi (SAN) — uno per riga, anche indirizzi IP:");
            ui.add(egui::TextEdit::multiline(sans).desired_rows(4).desired_width(f32::INFINITY));
            ui.label("Durata (es. 720h; vuoto = default della CA):");
            ui.add(egui::TextEdit::singleline(durata).desired_width(120.0));
            let cn = self.cfg.normalizza_nome(nome);
            if !nome.trim().is_empty() {
                ui.label(RichText::new(format!("Certificato: {cn}")).weak());
                if self.cfg.certs_dir.join(&cn).join("cert.pem").is_file() {
                    ui.label(RichText::new("⚠ Esiste già: verrà sostituito (con backup).").color(ARANCIO));
                }
            }
            if !errore.is_empty() {
                ui.label(RichText::new(errore.as_str()).color(ROSSO));
            }
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                if ui.button("Emetti").clicked() {
                    let lista: Vec<String> = sans
                        .split(|c: char| c == '\n' || c == ',' || c.is_whitespace())
                        .map(str::trim)
                        .filter(|s| !s.is_empty())
                        .map(String::from)
                        .collect();
                    if !certs::nome_valido(&cn) {
                        *errore = format!("Nome non valido: {cn}");
                    } else if let Some(s) = lista.iter().find(|s| !certs::san_valido(s)) {
                        *errore = format!("SAN non valido: {s}");
                    } else {
                        self.richiedi(Azione::Emetti { nome_dir: cn.clone(), cn: cn.clone(), sans: lista, durata: durata.trim().into() });
                        esito = Esito::Chiudi;
                    }
                }
                if ui.button("Annulla").clicked() {
                    esito = Esito::Chiudi;
                }
            });
        });
        if r.should_close() { Esito::Chiudi } else { esito }
    }

    fn dlg_conferma(&mut self, ctx: &egui::Context, testo: &str, azione: Azione) -> Esito {
        let mut esito = Esito::Tieni;
        let r = egui::Modal::new(egui::Id::unique("conferma")).show(ctx, |ui| {
            ui.set_max_width(480.0);
            ui.heading("Conferma");
            ui.add_space(6.0);
            ui.label(testo);
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                if ui.button("Sì, procedi").clicked() {
                    esito = Esito::Chiudi;
                    self.richiedi(azione.clone());
                }
                if ui.button("Annulla").clicked() {
                    esito = Esito::Chiudi;
                }
            });
        });
        if r.should_close() { Esito::Chiudi } else { esito }
    }

    fn dlg_password(
        &mut self,
        ctx: &egui::Context,
        azione: Azione,
        pw: &mut String,
        ricorda: &mut bool,
        salva: &mut bool,
    ) -> Esito {
        let mut esito = Esito::Tieni;
        let r = egui::Modal::new(egui::Id::unique("password")).show(ctx, |ui| {
            ui.set_width(420.0);
            ui.heading("🔑 Password della CA");
            ui.label("Password del provisioner JWK, necessaria per emettere il certificato.");
            let campo = ui.add(egui::TextEdit::singleline(pw).password(true).desired_width(f32::INFINITY));
            campo.request_focus();
            ui.checkbox(ricorda, "Ricorda fino alla chiusura dell'app");
            ui.checkbox(salva, format!("Salva in {} (permessi 600)", self.cfg.password_file.display()));
            ui.add_space(8.0);
            let invio = campo.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter));
            ui.horizontal(|ui| {
                if (ui.button("Continua").clicked() || invio) && !pw.is_empty() {
                    if *salva {
                        match ops::salva_password(&self.cfg, pw) {
                            Ok(m) => self.scrivi_log(true, m),
                            Err(e) => self.scrivi_log(false, format!("Password non salvata: {e}")),
                        }
                    }
                    let p = std::mem::take(pw);
                    if *ricorda {
                        self.password_sessione = Some(p.clone());
                    }
                    self.avvia_con(azione.clone(), Some(Password::Testo(p)));
                    esito = Esito::Chiudi;
                }
                if ui.button("Annulla").clicked() {
                    esito = Esito::Chiudi;
                }
            });
        });
        if r.should_close() { Esito::Chiudi } else { esito }
    }

    fn dlg_testo(&mut self, ctx: &egui::Context, titolo: &str, testo: &str, errore: bool, proponi: Option<CertInfo>) -> Esito {
        let mut esito = Esito::Tieni;
        let r = egui::Modal::new(egui::Id::unique("testo")).show(ctx, |ui| {
            ui.set_width(640.0);
            let t = RichText::new(titolo).heading();
            ui.label(if errore { t.color(ROSSO) } else { t });
            ui.add_space(6.0);
            egui::ScrollArea::vertical().max_height(420.0).show(ui, |ui| {
                ui.add(egui::Label::new(RichText::new(testo).monospace()).wrap());
            });
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                if let Some(c) = &proponi {
                    if ui.button("🔁 Rigenera ora").clicked() {
                        esito = Esito::Chiudi;
                        self.richiedi(Azione::Rigenera(c.clone()));
                    }
                }
                if ui.button("Copia").clicked() {
                    ui.ctx().copy_text(testo.to_string());
                }
                if ui.button("Chiudi").clicked() {
                    esito = Esito::Chiudi;
                }
            });
        });
        if r.should_close() { Esito::Chiudi } else { esito }
    }

    fn dlg_impostazioni(&mut self, ctx: &egui::Context, b: &mut Bozza, errore: &mut String) -> Esito {
        let mut esito = Esito::Tieni;
        let r = egui::Modal::new(egui::Id::unique("impostazioni")).show(ctx, |ui| {
            ui.set_width(560.0);
            ui.heading("⚙ Impostazioni");
            ui.label(RichText::new(format!("File: {}", config::config_path().display())).weak());
            ui.label(RichText::new("Condiviso con certificati.sh").weak());
            ui.add_space(6.0);
            egui::Grid::new("imp").num_columns(2).spacing([10.0, 6.0]).show(ui, |ui| {
                let riga = |ui: &mut egui::Ui, etichetta: &str, v: &mut String, hint: &str| {
                    ui.label(etichetta);
                    ui.add(egui::TextEdit::singleline(v).hint_text(hint).desired_width(360.0));
                    ui.end_row();
                };
                riga(ui, "Cartella certificati", &mut b.certs_dir, "");
                riga(ui, "File password CA", &mut b.password_file, "");
                riga(ui, "Provisioner JWK", &mut b.provisioner, "vuoto = automatico");
                riga(ui, "Dominio di default", &mut b.dominio, "iz0bec.loc");
                riga(ui, "Soglia critica (giorni)", &mut b.soglia_critica, "7");
                riga(ui, "Soglia warning (giorni)", &mut b.soglia_warning, "30");
                riga(ui, "Eseguibile step", &mut b.step_bin, "vuoto = ricerca automatica");
            });
            let trovato = config::trova_step(&b.in_config().unwrap_or_else(|_| self.cfg.clone()));
            ui.label(match trovato {
                Some(p) => RichText::new(format!("step: {}", p.display())).weak(),
                None => RichText::new("step non trovato").color(ROSSO),
            });
            if self.password_sessione.is_some() && ui.button("Dimentica la password di sessione").clicked() {
                self.password_sessione = None;
            }
            if !errore.is_empty() {
                ui.label(RichText::new(errore.as_str()).color(ROSSO));
            }
            ui.add_space(8.0);
            ui.horizontal(|ui| {
                if ui.button("Salva").clicked() {
                    match b.in_config() {
                        Ok(c) => match c.save() {
                            Ok(p) => {
                                self.cfg = c;
                                self.scrivi_log(true, format!("⚙ Impostazioni salvate in {}", p.display()));
                                self.ricarica();
                                self.controlla_ca(ui.ctx());
                                esito = Esito::Chiudi;
                            }
                            Err(e) => *errore = format!("Salvataggio non riuscito: {e}"),
                        },
                        Err(e) => *errore = e,
                    }
                }
                if ui.button("Annulla").clicked() {
                    esito = Esito::Chiudi;
                }
            });
        });
        if r.should_close() { Esito::Chiudi } else { esito }
    }
}

/// Eseguito nel thread di lavoro.
fn esegui(cfg: Config, azione: Azione, pw: Option<Password>) -> Risultato {
    let step = || Step::new(cfg.clone());
    let pw_or = |pw: &Option<Password>| pw.clone().ok_or_else(|| "Password della CA mancante".to_string());
    let r: Result<String, String> = match azione {
        Azione::Emetti { nome_dir, cn, sans, durata } => {
            step().and_then(|s| s.emetti(&nome_dir, &cn, &sans, &durata, &pw_or(&pw)?))
        }
        Azione::Rigenera(c) => step().and_then(|s| s.rigenera(&c, &pw_or(&pw)?)),
        Azione::RigeneraScaduti(lista) => step().and_then(|s| {
            let p = pw_or(&pw)?;
            let (mut ok, mut ko, mut testo) = (0, 0, String::new());
            for c in &lista {
                match s.rigenera(c, &p) {
                    Ok(_) => {
                        ok += 1;
                        testo.push_str(&format!("✅ {}\n", c.nome));
                    }
                    Err(e) => {
                        ko += 1;
                        testo.push_str(&format!("❌ {}: {}\n", c.nome, e.lines().last().unwrap_or("")));
                    }
                }
            }
            let riepilogo = format!(
                "Rigenerati: {ok}\nErrori: {ko}\n\n{testo}\n💡 Riavvia i servizi che usano questi certificati."
            );
            if ko == 0 { Ok(riepilogo) } else { Err(riepilogo) }
        }),
        Azione::Rinnova(c) => match step() {
            Err(e) => Err(e),
            Ok(s) => match s.rinnova(&c) {
                Ok(t) => Ok(t),
                Err(t) => return Risultato::RinnovoFallito(c, t),
            },
        },
        Azione::Elimina(c) => ops::elimina(&cfg, &c),
        Azione::Backup(lista) => ops::backup_completo(&cfg, &lista),
        Azione::Dettagli(c) => {
            return match step().and_then(|s| s.inspect(&c)) {
                Ok(t) => Risultato::Dettagli(format!("🔍 {}", c.nome), t),
                Err(e) => Risultato::Errore(e),
            };
        }
    };
    match r {
        Ok(t) => Risultato::Ok(t),
        Err(e) => Risultato::Errore(e),
    }
}

impl eframe::App for MyCertApp {
    fn ui(&mut self, ui: &mut egui::Ui, _frame: &mut eframe::Frame) {
        self.controlla_lavoro();
        if self.lavoro.is_some() || self.ca_rx.is_some() {
            ui.ctx().request_repaint_after(std::time::Duration::from_millis(150));
        }
        let ctx = ui.ctx().clone();

        egui::Panel::top("barra").show(ui, |ui| {
            ui.add_space(4.0);
            self.barra(ui);
            ui.add_space(2.0);
            self.riepilogo(ui);
            ui.add_space(4.0);
        });
        egui::Panel::bottom("log").resizable(true).default_size(130.0).show(ui, |ui| {
            self.pannello_log(ui);
        });
        egui::CentralPanel::default().show(ui, |ui| {
            self.tabella(ui);
        });
        self.dialoghi(&ctx);
    }
}
