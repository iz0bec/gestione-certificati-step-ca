# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Cos'è il progetto

MyCert gestisce i certificati TLS emessi dalla CA privata **Smallstep** dell'autore (`step-ca`, `https://ca.iz0bec.loc` interna / `https://ca.iz0bec.info` esterna, provisioner JWK `info@iz0bec.info`). UI, messaggi e documentazione sono in italiano. Due front-end condividono la stessa cartella certificati e lo stesso file di configurazione:

- `certificati.sh` — TUI bash con **gum** (fallback su `select`/`read` se gum manca o non c'è un terminale)
- `desktop/` — app grafica Rust (eframe/egui 0.37) per macOS, Linux, Windows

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
cargo check --target x86_64-pc-windows-msvc      # verifica compilazione Windows (target installato)
cargo check --target x86_64-unknown-linux-gnu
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

- **Configurazione**: `~/.config/mycert/config` (Windows `%APPDATA%\mycert\config`), formato `CHIAVE=valore`, commenti solo a inizio riga. Chiavi: `CERTS_DIR`, `PASSWORD_FILE`, `PROVISIONER`, `DOMINIO`, `SOGLIA_CRITICA`, `SOGLIA_WARNING`, `STEP_BIN` (solo app). Precedenza: env `MYCERT_<CHIAVE>` > file > default. Lettura in `leggiConfig` (bash) e `config.rs` (Rust): se si aggiunge una chiave va aggiunta in entrambi.
- **Cartella certificati**: `CERTS_DIR/<nome>/{cert.pem,key.pem,rigenera-certificato.sh,backup_*/}`. Vengono ignorate le cartelle `backup*`, `.*` e `_eliminati` (`elencoNomi` / `certs::scansiona`). `mycert.log` nella radice è il log comune.
- **Emissione sicura** (`emettiCertificato` / `Step::emetti`): step scrive in una cartella temporanea `.nuovo.*` dentro la cartella del certificato; solo se riesce si fa `backup_<data>` del precedente e si spostano i file. Non reintrodurre `rm -rf` prima dell'emissione.
- **Mai `eval` / shell**: gli argomenti di step sono array (bash) o `Command::args` (Rust). Nomi e SAN sono validati (`NOME_RE`/`SAN_RE` in bash, `certs::nome_valido`/`san_valido` in Rust — tenerli allineati).
- Con SAN espliciti step non include il CN: entrambe le implementazioni lo aggiungono in testa alle SAN.
- **Rigenerazione** = nuova emissione con CN e SAN letti dal `cert.pem` esistente (openssl in bash, x509-parser in Rust). **Rinnovo** = `step ca renew --out` (solo certificati non scaduti; la CA ha `allowRenewalAfterExpiry: false`).
- **Password CA**: `PASSWORD_FILE` (permessi 600) passato con `--password-file`. L'app, se il file manca, chiede la password e la scrive in un file temporaneo per la durata del comando. step è lanciato con stdin nullo dall'app: qualunque prompt interattivo di step fa fallire il comando.
- `rigenera-certificato.sh` è generato sia da `creaTemplateScript` (bash) sia da `ops::scrivi_template` (Rust, `CORPO_TEMPLATE`): il corpo dello script è duplicato e va modificato in entrambi.
- `certificati.sh` deve restare compatibile con **bash 3.2** (macOS): niente `mapfile`, array associativi, `${var,,}`. Le funzioni UI (`scegli`, `chiedi`, `conferma`, `messaggio`) scrivono i prompt su stderr e la risposta su stdout. `scegli` accetta opzioni `etichetta<TAB>valore` (gum `--label-delimiter`).
- `-s` senza terminale (cron) stampa testo e invia la notifica (osascript / notify-send) invece di aprire la UI.
- App desktop: le operazioni girano in un thread (`app::esegui`) e tornano via `mpsc`; `step` viene cercato in `STEP_BIN`, `PATH` e percorsi tipici (`config::trova_step`), perché le app avviate dal Finder non ereditano il PATH della shell.

## Note

- `~/.bin/certificati.sh` è una copia installata dello script (non un symlink): va aggiornata a mano.
- `nuovo-certificato.sh` è solo un rimando a `certificati.sh -n`; `new-cert.sh` è un symlink a `certificati.sh`.
- `docs/readme.md` e `docs/features-v2.md` sono documentazione storica della v2 (descrivono anche file che non esistono).
- Remote: GitLab self-hosted `http://mygitlab.iz0bec.info/sbart64/gestione-certificati.git`. Licenza AGPL-3.0.
