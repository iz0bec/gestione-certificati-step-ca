# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Cos'è il progetto

MyCert gestisce i certificati TLS emessi dalla CA privata **Smallstep** dell'autore (`step-ca`, `https://ca.iz0bec.lan` interna (prima `ca.iz0bec.loc`) / `https://ca.iz0bec.info` esterna, provisioner JWK `info@iz0bec.info`). UI, messaggi e documentazione sono in italiano. Due front-end condividono la stessa cartella certificati e lo stesso file di configurazione:

- `certificati.sh` — TUI bash con **gum** (fallback su `select`/`read` se gum manca o non c'è un terminale)
- `desktop/` — app desktop **Tauri 2** per macOS, Linux, Windows: backend Rust (`src/`), interfaccia HTML/CSS/JS vanilla in `desktop/ui/` (nessun npm/bundler, `withGlobalTauri`)

Entrambi invocano la CLI `step` come processo esterno: nessuna libreria Smallstep.

## Comandi

```bash
shellcheck certificati.sh nuovo-certificato.sh   # deve passare pulito
./certificati.sh -h                              # aiuto + configurazione effettiva
./certificati.sh -l                              # elenco (sola lettura)

cd desktop
cargo build --release
cargo test                                       # unit + integrazione con finto step (unix)
cargo test ciclo_completo                        # un singolo test
cargo tauri build                                # pacchetti (richiede `cargo install tauri-cli --version "^2"`)
```

Clippy non è installato nella toolchain (`rustup component add clippy` se serve).

### Testare senza toccare la CA reale

L'emissione vera chiede/usa la password della CA e crea certificati reali: per i test usare
`MYCERT_CERTS_DIR` (o `CERTS_DIR` nel config), `MYCERT_PASSWORD_FILE`, `MYCERT_CONFIG` puntati a una cartella
temporanea e un finto `step` nel `PATH` (o `STEP_BIN` per l'app) che per `ca certificate`/`ca renew` generi un
certificato con openssl. Il modulo `ops::integrazione` in `desktop/src/ops.rs` contiene uno stub già pronto.
I flussi interattivi dello script si provano con `NO_GUM=1` e un pty (stdin da pipe non è considerato interattivo:
`conferma` risponde no).

## Architettura e invarianti

- **Configurazione**: `~/.config/mycert/config` (Windows `%APPDATA%\mycert\config`), formato `CHIAVE=valore`, commenti solo a inizio riga. Chiavi: `CERTS_DIR`, `PASSWORD_FILE`, `PROVISIONER`, `DOMINIO`, `SOGLIA_CRITICA`, `SOGLIA_WARNING`, `STEP_BIN` (solo app). Precedenza: env `MYCERT_<CHIAVE>` > file > default. Lettura in `leggiConfig` (bash) e `config.rs` (Rust): se si aggiunge una chiave va aggiunta in entrambi. `DOMINIO` vuoto = ricavato dall'URL della CA (`dominioDaUrl` / `config::dominio_da_url`, stesse regole).
- **CA**: MyCert non memorizza l'URL della CA. Lo legge dalla configurazione di step (`$STEPPATH` o `~/.step`, con il context di `current-context.json`, file `config/defaults.json`) in `stepPath`/`leggiCA` (bash) e `config::ca_info` (Rust). Per cambiarla: `step ca bootstrap --force` (`configuraCA` / `Step::bootstrap`, comando Tauri `configura_ca`). Se manca, `ca_health` fallisce con `CA_NON_CONFIGURATA` e l'interfaccia apre la configurazione guidata.
- **Cartella certificati**: `CERTS_DIR/<nome>/{cert.pem,key.pem,rigenera-certificato.sh,backup_*/}`. Vengono ignorate le cartelle `backup*`, `.*`, `_eliminati` e `_ca` (`elencoNomi` / `certs::scansiona`). `mycert.log` nella radice è il log comune.
- **Esportazione** (`esportaCertificato`/`esportaCA` in bash, `desktop/src/export.rs` in Rust): `<cert>/esportati/` e `CERTS_DIR/_ca/` (`_ca` è ignorata dalla scansione). PEM/DER/PKCS#7 con openssl in bash e codificati a mano in Rust (nessuna dipendenza openssl): i file delle due implementazioni sono identici byte per byte, tenerli così (stessi nomi, descrizioni e contenuti). PKCS#12 con `step certificate p12` (password via file temporaneo): `.p12` moderno, `.pfx` con `--legacy` (il Portachiavi macOS non importa il `.p12` AES). L'intermedia della CA si ricava dalle catene dei `cert.pem` (nessuna chiamata alla CA). In bash non passare dati a `esScrivi` con una pipe: girerebbe in una subshell e perderebbe `ES_ELENCO`.
- **Configurazione guidata** (solo app: `desktop/src/setup.rs`, `procedura()` in `ui/app.js`): installa step con Homebrew/winget (`Smallstep.step`) se presenti, altrimenti scarica `releases/latest/download/checksums.txt` e l'archivio `step_<os>_<ver>_<arch>` da GitHub, verifica lo SHA-256 ed estrae `bin/step` in `config::step_locale()` (cartella dati dell'app, già tra i candidati di `trova_step`). La password si verifica con `step crypto jwe decrypt` sull'`encryptedKey` del provisioner (stdout scartato: contiene la chiave privata). Root nel sistema: macOS `security add-trusted-cert -r trustRoot` (attendibilità utente: `step certificate install` usa sudo e da un'app grafica fallisce), Linux `pkexec step certificate install`, Windows `step certificate install`. Non provare `installa_root` o `brew install` sulla macchina reale senza chiedere.
- **Emissione sicura** (`emettiCertificato` / `Step::emetti`): step scrive in una cartella temporanea `.nuovo.*` dentro la cartella del certificato; solo se riesce si fa `backup_<data>` del precedente e si spostano i file. Non reintrodurre `rm -rf` prima dell'emissione.
- **Mai `eval` / shell**: gli argomenti di step sono array (bash) o `Command::args` (Rust). Nomi e SAN sono validati (`NOME_RE`/`SAN_RE` in bash, `certs::nome_valido`/`san_valido` in Rust — tenerli allineati).
- Con SAN espliciti step non include il CN: entrambe le implementazioni lo aggiungono in testa alle SAN.
- **Rigenerazione** = nuova emissione con CN e SAN letti dal `cert.pem` esistente (openssl in bash, x509-parser in Rust). **Rinnovo** = `step ca renew --out` (solo certificati non scaduti; la CA ha `allowRenewalAfterExpiry: false`).
- **Password CA**: `PASSWORD_FILE` (permessi 600) passato con `--password-file`. L'app, se il file manca, chiede la password e la scrive in un file temporaneo per la durata del comando. step è lanciato con stdin nullo dall'app: qualunque prompt interattivo di step fa fallire il comando.
- `rigenera-certificato.sh` è generato sia da `creaTemplateScript` (bash) sia da `ops::scrivi_template` (Rust, `CORPO_TEMPLATE`): il corpo dello script è duplicato e va modificato in entrambi.
- `certificati.sh` deve restare compatibile con **bash 3.2** (macOS): niente `mapfile`, array associativi, `${var,,}`. Le funzioni UI (`scegli`, `chiedi`, `conferma`, `messaggio`) scrivono i prompt su stderr e la risposta su stdout. `scegli` accetta opzioni `etichetta<TAB>valore` (gum `--label-delimiter`).
- `-s` senza terminale (cron) stampa testo e invia la notifica (osascript / notify-send) invece di aprire la UI.
- App desktop: `src/commands.rs` espone i comandi Tauri (registrati in `main.rs` con `generate_handler!`); quelli che chiamano `step` usano `spawn_blocking`. In JS si invocano con argomenti camelCase (`passwordInserita` → `password_inserita`). Se serve la password e non c'è né file né password di sessione, il comando fallisce con la stringa `PASSWORD_RICHIESTA` e `conPassword()` in `ui/app.js` apre il dialogo e riprova.
- `step` viene cercato in `STEP_BIN`, `PATH` e percorsi tipici (`config::trova_step`), perché le app avviate dal Finder non ereditano il PATH della shell.
- L'interfaccia si può provare in un browser con un finto `window.__TAURI__.core.invoke` (nessuna chiamata reale): utile per screenshot con Chrome headless.
- macOS: l'app (e `step` come figlio) richiede il permesso **Rete locale** per raggiungere la CA in LAN, altrimenti `no route to host`. Il permesso funziona solo se il bundle è firmato con identificativo `info.iz0bec.mycert` (`bundle.macOS.signingIdentity: "-"` in `tauri.conf.json`; la sola firma del linker non lega l'Info.plist). `desktop/Info.plist` aggiunge `NSLocalNetworkUsageDescription`.
- La compilazione incrociata verso Windows da macOS si ferma in `tauri-winres` (serve `llvm-rc`); Linux richiede le librerie WebKitGTK del target.

## Note

- `~/.bin/certificati.sh` è un symlink a `certificati.sh` del progetto: non va aggiornato.
- `nuovo-certificato.sh` è solo un rimando a `certificati.sh -n`; `new-cert.sh` è un symlink a `certificati.sh`.
- `docs/readme.md` e `docs/features-v2.md` sono documentazione storica della v2 (descrivono anche file che non esistono).
- Remote: `origin` = GitLab self-hosted `https://mygitlab.iz0bec.info/sbart64/gestione-certificati.git`; `github` = repository **pubblico** `https://github.com/iz0bec/gestione-certificati-step-ca` (`main` traccia `github/main`: per GitLab `git push origin main`). Pubblicare su entrambi. Licenza AGPL-3.0.
