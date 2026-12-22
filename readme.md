# MyCert - Gestione Certificati SSL con Step CA

[![Version](https://img.shields.io/badge/version-v3.0.0-blue.svg)](CHANGELOG.md)
[![License](https://img.shields.io/badge/license-AGPL--3.0-green.svg)](LICENSE)

**MyCert** gestisce i certificati SSL emessi dalla propria [SmallStep CA](https://smallstep.com/certificates/).
È composto da due strumenti che lavorano sulla stessa cartella e sulla stessa configurazione:

- **`certificati.sh`**: interfaccia da terminale basata su [gum](https://github.com/charmbracelet/gum) (macOS, Linux)
- **MyCert desktop** (`desktop/`): applicazione grafica in Rust (macOS, Linux, Windows)

## Funzionalità

- Nuovo certificato con nomi alternativi (SAN, anche IP) e durata facoltativa
- Verifica, rinnovo (`step ca renew`) e rigenerazione con gli stessi nomi
- Controllo scadenze con soglie (critica/warning), dashboard, notifiche desktop
- Rigenerazione in blocco dei certificati scaduti
- Backup automatico prima di ogni sostituzione e backup completo
- Esportazione nei formati più usati: PEM (certificato, catena, fullchain, chiave, combinato), DER `.cer`,
  PKCS#7 `.p7b`, PKCS#12 `.p12`/`.pfx` con password; root e intermedia della CA in PEM, DER e PKCS#7
- Eliminazione recuperabile (la cartella viene spostata in `certs/_eliminati/`)
- Password CA salvata (facoltativa) per la rigenerazione senza intervento
- Script `rigenera-certificato.sh` autonomo in ogni cartella certificato
- Controllo giornaliero via cron

Se l'emissione fallisce (password errata, CA non raggiungibile…) il certificato esistente non viene toccato.

## Prerequisiti

- **step** CLI configurata verso la CA ([installazione](https://smallstep.com/docs/step-cli/installation/))
- **gum** per l'interfaccia del terminale (senza gum lo script usa menu testuali)
- **openssl** (lettura di nomi e scadenze)

```bash
# macOS
brew install step gum

# Debian/Ubuntu: step-cli dal pacchetto Smallstep, gum dal repository Charm
#   https://smallstep.com/docs/step-cli/installation/
#   https://github.com/charmbracelet/gum#installation
```

Collegamento alla CA (una volta sola): `./certificati.sh -c`, oppure dall'app desktop
(Impostazioni › Certificate Authority, proposto in automatico al primo avvio), oppure a mano:

```bash
step ca bootstrap --ca-url https://ca.esempio.lan --fingerprint <fingerprint della root>
step ca health   # deve rispondere: ok
```

Il fingerprint si legge sul server della CA con `step certificate fingerprint $(step path)/certs/root_ca.crt`.
URL e fingerprint restano nella configurazione di step (`~/.step/config/defaults.json`, o `$STEPPATH`,
rispettando `step context`): script e app la leggono da lì, MyCert non ne tiene una copia.

## Script da terminale

```bash
./certificati.sh            # menu interattivo
```

| Opzione | Descrizione |
|---|---|
| `-n [nome [san ...]]` | nuovo certificato (senza nome: guidato) |
| `-d` | certificato `localhost` (SAN: localhost, localhost.iz0bec.lan, 127.0.0.1) |
| `-v [nome]` / `-V` | verifica un certificato / localhost |
| `-R <nome>` | rinnova un certificato (se scaduto propone la rigenerazione) |
| `-r` | rigenera tutti i certificati scaduti |
| `-s` | controllo scadenze (senza terminale: testo + notifica, per cron) |
| `-b` | dashboard |
| `-l` | elenco con scadenze (testo) |
| `-e [nome]` | esporta un certificato in `esportati/` (chiede la password per `.p12`/`.pfx`) |
| `-E` | esporta root e intermedia della CA in `certs/_ca/` |
| `-c` | configura la CA (`step ca bootstrap`) |
| `-h` | aiuto e configurazione attuale |

I nomi senza punto ricevono il dominio di default: `./certificati.sh -n pippo www.pippo.iz0bec.lan 10.0.0.5`
crea `pippo.iz0bec.lan`.

Installazione nel PATH (facoltativa): `ln -s "$PWD/certificati.sh" ~/.bin/certificati.sh`

## Applicazione desktop

Applicazione [Tauri 2](https://tauri.app): backend in Rust, interfaccia HTML/CSS/JS (in `desktop/ui/`, senza npm).

- Elenco con stato, nomi alternativi e barra di validità; schede di riepilogo cliccabili come filtro; ricerca (`/`)
- Pannello di dettaglio: giorni rimanenti, SAN, cartella, dettagli tecnici, Rinnova / Rigenera / Esporta / Elimina
- Esportazione dei certificati della CA dalle Impostazioni (*Esporta certificati CA*)
- Configurazione guidata al primo avvio: installa step (Homebrew/winget o download ufficiale verificato),
  configura la CA, verifica la password del provisioner, installa la root della CA nel sistema
- Nuovo certificato guidato (`n`): anteprima del nome, SAN come etichette con suggerimenti, durate predefinite
- Rigenerazione dei certificati scaduti dall'avviso in alto, backup completo, registro delle operazioni
- Tema chiaro/scuro/automatico; la password della CA viene chiesta solo se serve (e si può ricordare o salvare)

Requisiti: [Rust](https://rustup.rs/) e `step` installato sul computer.

```bash
cd desktop
cargo run                         # avvio in sviluppo
cargo build --release             # eseguibile in desktop/target/release/mycert-desktop(.exe)
cargo test                        # test
```

Pacchetti installabili (`.app`/`.dmg`, `.msi`/`.exe`, `.deb`/`.AppImage`) con la CLI di Tauri,
da eseguire su ciascun sistema operativo:

```bash
cargo install tauri-cli --version "^2" --locked
cd desktop && cargo tauri build
```

Dipendenze di sistema:

- **macOS**: nessuna (usa WebKit di sistema)
- **Windows 10/11**: WebView2 (già presente; altrimenti lo installa il pacchetto)
- **Linux** (Debian/Ubuntu): `sudo apt install libwebkit2gtk-4.1-dev libgtk-3-dev librsvg2-dev libayatana-appindicator3-dev build-essential`

Se `step` non viene trovato automaticamente (capita su macOS avviando l'app dal Finder) se ne indica il
percorso nelle Impostazioni.

## Configurazione

File condiviso da script e app (`CHIAVE=valore`):

- macOS/Linux: `~/.config/mycert/config`
- Windows: `%APPDATA%\mycert\config`

```ini
CERTS_DIR=~/sviluppo/mycert/certs
PASSWORD_FILE=~/.step/ca-password.txt
# vuoto = primo provisioner JWK della CA
PROVISIONER=
# vuoto = ricavato dall'URL della CA (https://ca.esempio.lan -> esempio.lan)
DOMINIO=iz0bec.lan
SOGLIA_CRITICA=7
SOGLIA_WARNING=30
# solo app desktop: percorso di step, vuoto = automatico
STEP_BIN=
```

I commenti vanno su righe separate (`#` a inizio riga).

Ogni chiave si può forzare con la variabile d'ambiente `MYCERT_<CHIAVE>` (es. `MYCERT_CERTS_DIR`).

## Struttura della cartella certificati

```
certs/
├── app.iz0bec.lan/
│   ├── cert.pem
│   ├── key.pem                  # permessi 600
│   ├── rigenera-certificato.sh  # ./rigenera-certificato.sh [rigenera|info|help]
│   ├── esportati/               # .crt .cer -chain.pem -fullchain.pem .key -combined.pem .p7b .p12 .pfx LEGGIMI.txt
│   └── backup_AAAAMMGG_HHMMSS/  # copia precedente a ogni sostituzione
├── backup_completo_AAAAMMGG_HHMMSS/
├── _eliminati/
├── _ca/                         # root_ca.crt/.cer, intermediate_ca.crt/.cer, ca_chain.pem/.p7b, LEGGIMI.txt
└── mycert.log
```

## Documentazione

- [Changelog](CHANGELOG.md)
- [Guida installazione](docs/install.md)
- [Wiki](https://wiki.iz0bec.info)

📡 73 de IZ0BEC
