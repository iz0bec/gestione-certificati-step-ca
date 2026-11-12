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

Collegamento alla CA:

```bash
step ca bootstrap --ca-url https://ca.iz0bec.loc --fingerprint <fingerprint della CA> --install
step ca health   # deve rispondere: ok
```

## Script da terminale

```bash
./certificati.sh            # menu interattivo
```

| Opzione | Descrizione |
|---|---|
| `-n [nome [san ...]]` | nuovo certificato (senza nome: guidato) |
| `-d` | certificato `localhost` (SAN: localhost, localhost.iz0bec.loc, 127.0.0.1) |
| `-v [nome]` / `-V` | verifica un certificato / localhost |
| `-R <nome>` | rinnova un certificato (se scaduto propone la rigenerazione) |
| `-r` | rigenera tutti i certificati scaduti |
| `-s` | controllo scadenze (senza terminale: testo + notifica, per cron) |
| `-b` | dashboard |
| `-l` | elenco con scadenze (testo) |
| `-h` | aiuto e configurazione attuale |

I nomi senza punto ricevono il dominio di default: `./certificati.sh -n pippo www.pippo.iz0bec.loc 10.0.0.5`
crea `pippo.iz0bec.loc`.

Installazione nel PATH (facoltativa): `ln -s "$PWD/certificati.sh" ~/.bin/certificati.sh`

## Applicazione desktop

Richiede [Rust](https://rustup.rs/) per la compilazione; `step` deve essere installato sul computer.

```bash
cd desktop
cargo run --release              # avvia
cargo build --release            # eseguibile in desktop/target/release/mycert-desktop(.exe)
cargo test                       # test
```

La compilazione va fatta su ciascun sistema operativo (macOS, Linux, Windows).
Su Linux servono le librerie di sviluppo per X11/Wayland, per esempio su Debian/Ubuntu:
`sudo apt install libxkbcommon-dev libgl1-mesa-dev libx11-dev libwayland-dev`.

L'app mostra tutti i certificati con stato e scadenza, permette di emettere, rinnovare, rigenerare,
eliminare e fare il backup. Se la password della CA non è salvata la chiede quando serve
(e può ricordarla fino alla chiusura o salvarla). Se `step` non viene trovato automaticamente
(capita su macOS avviando l'app dal Finder) se ne indica il percorso nelle Impostazioni.

## Configurazione

File condiviso da script e app (`CHIAVE=valore`):

- macOS/Linux: `~/.config/mycert/config`
- Windows: `%APPDATA%\mycert\config`

```ini
CERTS_DIR=~/sviluppo/mycert/certs
PASSWORD_FILE=~/.step/ca-password.txt
# vuoto = primo provisioner JWK della CA
PROVISIONER=
DOMINIO=iz0bec.loc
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
├── app.iz0bec.loc/
│   ├── cert.pem
│   ├── key.pem                  # permessi 600
│   ├── rigenera-certificato.sh  # ./rigenera-certificato.sh [rigenera|info|help]
│   └── backup_AAAAMMGG_HHMMSS/  # copia precedente a ogni sostituzione
├── backup_completo_AAAAMMGG_HHMMSS/
├── _eliminati/
└── mycert.log
```

## Documentazione

- [Changelog](CHANGELOG.md)
- [Guida installazione](docs/install.md)
- [Wiki](https://wiki.iz0bec.info)

📡 73 de IZ0BEC
