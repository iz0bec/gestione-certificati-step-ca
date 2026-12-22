# Changelog

Tutte le modifiche significative a questo progetto saranno documentate in questo file.

Il formato è basato su [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
e questo progetto aderisce al [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Non rilasciato]

## [3.3.0] - 2026-12-22 🧭

### ✨ Novità

- **Configurazione guidata** nell'app desktop, aperta al primo avvio se mancano step o la CA e richiamabile
  dalle Impostazioni (*Configurazione guidata…*) o dall'avviso "step non trovato":
  1. installa **step** con Homebrew/winget se presenti, altrimenti scarica l'archivio ufficiale da GitHub
     (verificato con lo SHA-256 di `checksums.txt`) nella cartella dati dell'app
  2. configura la CA (`step ca bootstrap`) e ne verifica la raggiungibilità, con l'indicazione per il
     permesso *Rete locale* su macOS
  3. sceglie il provisioner JWK e **verifica la password** decifrandone la chiave in locale (nessun
     certificato emesso), con salvataggio facoltativo
  4. installa la **root della CA tra i certificati attendibili** (macOS: Portachiavi dell'utente;
     Linux: `pkexec`; Windows: archivio dell'utente)
  5. imposta cartella dei certificati, dominio e soglie di scadenza

## [3.2.0] - 2026-12-11 📤

### ✨ Novità

- **Esportazione dei certificati** nei formati più usati, nella cartella `esportati/` del certificato:
  PEM (`.crt`, `-chain.pem`, `-fullchain.pem`, `.key`, `-combined.pem` per HAProxy), DER `.cer`,
  PKCS#7 `.p7b` e PKCS#12 con password: `.p12` moderno (AES) e `.pfx` compatibile (Portachiavi macOS,
  Android, Windows); `LEGGIMI.txt` con l'uso di ogni file. App: pulsante **Esporta** nel pannello;
  script: `-e [nome]` e voce di menu
- **Esportazione dei certificati della CA** in `certs/_ca/`: root e intermedia in PEM e DER, catena
  in PEM e PKCS#7 (l'intermedia è presa dalla catena dei certificati emessi). App: *Esporta certificati
  CA* nelle Impostazioni; script: `-E` e voce di menu
- Configurazione della CA da MyCert: sezione *Certificate Authority* nelle impostazioni dell'app (URL,
  fingerprint e root letti dalla configurazione di step) con **Configura/Cambia CA…**, proposta in
  automatico al primo avvio se step non è collegato a nessuna CA; nello script `-c` e voce di menu
- Il dominio di default può restare vuoto: viene ricavato dall'URL della CA; nessun valore predefinito
  legato a una CA specifica
- App desktop: intestazione, riepilogo e colonne restano visibili mentre l'elenco scorre

### 🐛 Correzioni

- App desktop su macOS: bundle firmato (ad hoc) con `NSLocalNetworkUsageDescription`, necessario perché
  il permesso *Rete locale* valga anche per `step`; senza, la CA in LAN risultava irraggiungibile
  (`no route to host`)

## [3.1.0] - 2026-11-12 🎨

### ✨ Novità

- **Nuova interfaccia desktop** basata su Tauri 2 (sostituisce egui): barra laterale, schede di riepilogo
  usate come filtri, elenco con barra di validità, pannello di dettaglio, creazione guidata con SAN come
  etichette e suggerimenti, notifiche, registro operazioni, impostazioni, tema chiaro/scuro/automatico,
  scorciatoie `/` (cerca), `n` (nuovo), `Esc`
- Icona dell'applicazione

### 🐛 Correzioni

- Un certificato scaduto da meno di un giorno risultava "critico" con 0 giorni: i giorni rimanenti
  ora sono arrotondati per difetto (script e app)

## [3.0.0] - 2026-11-12 🖥️

### ✨ Novità

- **Interfaccia gum** al posto di `dialog` in `certificati.sh` (con menu testuali di riserva se gum manca)
- **Applicazione desktop in Rust** (`desktop/`, egui) per macOS, Linux e Windows: elenco con stato e
  scadenze, nuovo, rinnovo, rigenerazione, rigenerazione scaduti, eliminazione, backup, impostazioni
- **File di configurazione condiviso** `~/.config/mycert/config` (`%APPDATA%\mycert\config` su Windows),
  con override tramite variabili `MYCERT_*`
- Nuove opzioni: `-R <nome>` (rinnovo con `step ca renew`), `-l` (elenco testuale), `-d` (localhost) ora implementato,
  `-n nome san...` non interattivo
- Eliminazione recuperabile in `certs/_eliminati/`

### 🐛 Correzioni

- Ricreare un certificato esistente cancellava cartella, certificato e chiave **prima** dell'emissione:
  se step falliva si perdeva tutto. Ora si emette in una cartella temporanea e si sostituisce (con backup) solo a buon fine
- Eliminato `eval` sui comandi costruiti con i nomi inseriti dall'utente; nomi e SAN vengono validati
- Un nome alternativo lasciato vuoto produceva `--san cert.pem` rompendo il comando
- Voce di menu "Controllo automatico (cron)" non funzionante (`configuraCron` vs `configuracron`)
- La rigenerazione dei certificati scaduti senza script perdeva le SAN e usava il nome della cartella come CN
- Lo script modificava se stesso (`sed -i ... "$0"`) creando `certificati.sh.bak`
- `local` fuori da una funzione nello script `rigenera-certificato.sh` generato
- Il job cron usava `$PWD/certificati.sh` e apriva una finestra `dialog` senza terminale; ora usa il percorso reale e,
  senza terminale, stampa il riepilogo e invia la notifica
- Date di scadenza lette male con locale non inglese (`LC_ALL=C`)
- Conteggio errato degli array (`${#array}`) e nomi con spazi spezzati da `find` non quotato
- Due backup nello stesso secondo finivano nella stessa cartella

## [2.1.0] - 2024-12-19 🚀 {a }

### ✨ Nuove Funzionalità

#### 🔧 Configurazione Astratta e Portabilità Cross-Ambiente

- **Rilevamento Automatico Provisioner JWK**: Funzione `getJWKProvisioner()` per rilevamento automatico provisioner disponibili
- **Rilevamento Automatico Password CA**: Controllo automatico percorsi standard per password CA
- **Esclusione Directory Backup**: I controlli ricorsivi escludono automaticamente le directory `*/backup*`
- **Template Script Unificato**: Tutti i certificati utilizzano lo stesso template portabile
- **Portabilità Completa**: Script funziona su qualsiasi ambiente Step CA configurato senza modifiche manuali
- **Eliminazione Hardcoding**: Rimossi tutti i riferimenti hardcoded a configurazioni specifiche

#### 🎯 Miglioramenti Dashboard e Interfaccia

- **Dashboard Migliorata**: Interfaccia più pulita e informativa
- **Controlli Scadenze Ottimizzati**: Esclusione automatica backup dai controlli ricorsivi
- **Gestione Errori Avanzata**: Migliore handling degli errori di configurazione

### 🔧 Modifiche Tecniche

- **Aggiornamento 22 Script**: Tutti gli script `rigenera-certificato.sh` aggiornati con template unificato
- **Funzioni Dinamiche**: `nuovoCertificato`, `rigeneraCertificatiScaduti`, `rigenera_certificato` ora utilizzano configurazione dinamica
- **Compatibilità Retroattiva**: Mantenimento compatibilità con configurazioni esistenti

## [2.0.1] - 2024-12-19 🔑

### ✨ Nuove Funzionalità

#### 🔑 Password CA Automatica

- **Funzione**: `configuaPasswordCA()` - Configurazione password CA per automazione
- **Sicurezza**: Salvataggio password in file protetto con chmod 600
- **Automazione**: Eliminazione richiesta password interattiva
- **Integrazione**: Supporto automatico in tutte le funzioni Step CA
- **Verifica**: Controllo stato configurazione password
- **Menu**: Opzione 11 per configurazione password CA

#### 🔧 Template Script Unificato

- **Funzione**: `creaTemplateScript()` - Generazione script standardizzato
- **Nome Standard**: `cert-manager.sh` per tutti i certificati
- **Funzionalità Complete**: Rigenerazione, backup, verifica, info
- **Password Automatica**: Integrazione con sistema password CA
- **Estrazione SAN**: Rilevamento automatico parametri esistenti
- **Logging**: Registrazione operazioni nel template
- **Compatibilità**: Mantenimento script legacy `generacertificato.sh`

#### 🔄 Aggiornamento Script Esistenti

- **Funzione**: `aggiornaScriptEsistenti()` - Aggiornamento certificati esistenti
- **Scansione Automatica**: Rilevamento tutti i certificati presenti
- **Estrazione SAN**: Recupero parametri da certificati esistenti
- **Aggiornamento Batch**: Creazione template per tutti i certificati
- **Conferma Utente**: Richiesta conferma prima dell'aggiornamento
- **Riepilogo**: Statistiche aggiornamenti completati
- **Menu**: Opzione 12 per aggiornamento script

#### 🔄 Rigenerazione Automatica Migliorata

- **Password Automatica**: Integrazione con sistema password CA
- **Template Aggiornato**: Creazione script unificato dopo rigenerazione
- **Estrazione SAN**: Recupero automatico parametri da certificati esistenti
- **Backup Sicuro**: Mantenimento backup con timestamp
- **Logging Avanzato**: Registrazione dettagliata operazioni

### 🔧 Miglioramenti

- **Menu Aggiornato**: Nuove opzioni 11 e 12 per gestione avanzata
- **Versione**: Aggiornamento a v2.0.1 in tutto il sistema
- **Informazioni**: Stato configurazione password CA in sezione info
- **Integrazione**: Supporto password automatica in `nuovoCertificato()`
- **Sicurezza**: Gestione sicura password CA con permessi 600

### 📋 Aggiornamenti Documentazione

- Aggiornata sezione informazioni con nuove funzionalità v2.0.1
- Documentazione configurazione password CA automatica
- Istruzioni utilizzo template script unificato
- Esempi aggiornamento script esistenti

---

## [2.0.0] - 2024-12-19 ✅ COMPLETATO

### 🚀 Nuove Funzionalità Implementate

#### 🔄 Controllo Automatico Scadenze

- ✅ Verifica automatica date di scadenza certificati
- ✅ Soglie configurabili (critica: 7 giorni, warning: 30 giorni)
- ✅ Notifiche desktop per certificati in scadenza (macOS/Linux)
- ✅ Logging dettagliato delle verifiche in `mycert.log`
- ✅ Integrazione con sistema cron per controlli automatici
- ✅ Parametro `-s` per controllo da linea di comando

#### 📊 Dashboard Avanzata

- ✅ Vista tabellare di tutti i certificati con dialog
- ✅ Indicatori visivi di stato (🔴 scaduto, 🟠 critico, 🟡 warning, 🟢 valido)
- ✅ Informazioni dettagliate per ogni certificato selezionato
- ✅ Calcolo automatico giorni rimanenti
- ✅ Parametro `-b` per dashboard da linea di comando

#### 🔄 Rinnovo Certificati Avanzato

- ✅ Selezione intelligente con indicatori di stato
- ✅ Backup automatico prima del rinnovo
- ✅ Recupero comando originale da `generacertificato.sh`
- ✅ Gestione errori con rollback automatico
- ✅ Logging completo delle operazioni

#### 🗑️ Eliminazione Sicura

- ✅ Conferma multipla prima dell'eliminazione
- ✅ Visualizzazione dettagli certificato
- ✅ Avvisi chiari sull'irreversibilità
- ✅ Feedback operazioni

#### 🔔 Sistema di Notifiche

- ✅ Notifiche desktop native (macOS con osascript, Linux con notify-send)
- ✅ Messaggi contestuali per certificati scaduti/critici
- ✅ Integrazione con logging system
- ✅ Configurazione soglie personalizzate

#### 🔧 Configurazione Cron Automatica

- ✅ Setup guidato job cron per controlli giornalieri
- ✅ Gestione conflitti con job esistenti
- ✅ Istruzioni per configurazione manuale
- ✅ Esecuzione automatica alle 9:00 ogni giorno

#### 💾 Sistema di Backup Completo

- ✅ Backup timestampato di tutti i certificati
- ✅ Preservazione struttura directory originale
- ✅ File informativo con istruzioni di restore
- ✅ Prevenzione ricorsione backup
- ✅ Statistiche certificati salvati

#### 🎨 Interfaccia Utente Migliorata

- ✅ Menu modernizzato con emoji e descrizioni
- ✅ Feedback visivo con indicatori colorati
- ✅ Output strutturato e leggibile
- ✅ Navigazione intuitiva ottimizzata

#### 🔧 Miglioramenti Tecnici

- ✅ Compatibilità Bash 3.x/4.x (sostituzione mapfile)
- ✅ Supporto multi-piattaforma (macOS/Linux)
- ✅ Gestione errori robusta con fallback
- ✅ Logging centralizzato in `mycert.log`

### 📋 Nuovi Parametri da Linea di Comando

- ✅ `-s`: Controllo scadenze certificati
- ✅ `-b`: Dashboard certificati interattiva
- ✅ `-v <nome>`: Verifica certificato specifico
- ✅ `-h`: Help esteso con esempi

### 📁 Nuovi File

- ✅ `docs/features-v2.md`: Documentazione completa nuove funzionalità
- ✅ `mycert.log`: File di log per operazioni e eventi

### 🔄 Funzioni Aggiornate

- ✅ `rinnovaCertificato()`: Implementazione completa con backup
- ✅ `eliminaCertificato()`: Implementazione sicura con conferme
- ✅ `menu()`: Aggiornato con nuove opzioni
- ✅ `informazioni()`: Aggiornato per v2.0.0

### 🆕 Nuove Funzioni

- ✅ `controllaScadenze()`: Controllo automatico scadenze
- ✅ `mostraRisultatiScadenze()`: Visualizzazione risultati
- ✅ `dashboardCertificati()`: Dashboard interattiva
- ✅ `inviaNotifica()`: Sistema notifiche desktop
- ✅ `configuraCron()`: Setup automatico cron
- ✅ `backupCertificati()`: Sistema backup completo

## [Unreleased] - v3.0.0-dev

### 🎯 Pianificato per v3.0.0

- Template per certificati predefiniti
- Cache per migliorare le performance
- Operazioni parallele per controlli multipli
- Configurazione avanzata con profili
- Recovery automatico da backup
- Test suite completa
- Documentazione tecnica estesa
- Plugin per integrazione con web server
- Sistema di hook personalizzabili
- Email alerts per amministratori
- Webhook per integrazioni esterne
- API REST per integrazioni
- Encryption delle chiavi private a riposo
- Controllo accesso basato su ruoli

## [1.0.0] - 2023-09-22

### ✨ Funzionalità Iniziali

- **Creazione Certificati**: Generazione certificati SSL tramite Step CA
- **Subject Alternative Names**: Supporto per domini multipli
- **Interfaccia Dialog**: Menu interattivi user-friendly
- **Verifica Certificati**: Ispezione certificati esistenti
- **Organizzazione Directory**: Struttura automatica per certificati
- **Modalità CLI**: Parametri da linea di comando
- **Gestione Step CA**: Integrazione completa con SmallStep CA

### 📁 Struttura Progetto

- Script principale `certificati.sh`
- Directory organizzata per certificati
- Script di generazione personalizzati
- Documentazione base

### 🎯 Funzionalità Core v1.0.0

- ✅ Nuovo certificato con SAN multipli
- ✅ Verifica certificati esistenti
- ✅ Menu interattivo con dialog
- ✅ Parametri da linea di comando
- ✅ Organizzazione automatica directory
- ✅ Integrazione Step CA
- ✅ Generazione script personalizzati
- ✅ Controllo dipendenze
- ✅ Help e informazioni

### 🔧 Caratteristiche Tecniche v1.0.0

- **Linguaggio**: Bash 4.0+
- **Dipendenze**: Step CLI, dialog
- **Compatibilità**: Linux, macOS
- **Interfaccia**: TUI con dialog
- **Configurazione**: Variabili in-script

### 📋 Limitazioni v1.0.0

- ⚠️ Funzioni rinnovo e eliminazione non implementate
- ⚠️ Nessun controllo scadenze automatico
- ⚠️ Configurazione limitata
- ⚠️ Nessun sistema di backup
- ⚠️ Gestione errori basilare
- ⚠️ Nessun logging strutturato

## [0.9.0] - 2023-09-04 (Pre-release)

### 🚧 Sviluppo Iniziale

- Prototipo base per gestione certificati
- Integrazione iniziale con Step CA
- Interfaccia dialog sperimentale
- Test funzionalità core

---

## [1.0.0] - 2023-08-26 🎉

### ✨ Release Iniziale

- **Prima Versione**: Prima versione funzionante dello script `nuovo-certificato.sh`
- **Funzionalità Base**: Creazione e gestione certificati Step CA
- **Script Fondamentali**: Implementazione script base per gestione certificati
- **Struttura Progetto**: Definizione struttura iniziale del progetto

---

## 🏷️ Convenzioni Versioning

### Semantic Versioning

- **MAJOR** (X.0.0): Cambiamenti incompatibili
- **MINOR** (0.X.0): Nuove funzionalità compatibili
- **PATCH** (0.0.X): Bug fix compatibili

### Etichette Sviluppo

- **alpha**: Versione molto instabile, solo per test interni
- **beta**: Versione instabile, per test pubblici
- **rc**: Release candidate, quasi pronta per produzione
- **dev**: Versione di sviluppo attiva

### Branch Strategy

- **main**: Versione stabile di produzione
- **develop-vX.X.X**: Sviluppo nuove versioni
- **feature/nome**: Sviluppo singole funzionalità
- **hotfix/nome**: Fix urgenti per produzione
- **release/vX.X.X**: Preparazione release

---

## 📞 Supporto e Contributi

- **Issues**: [GitHub Issues](https://github.com/iz0bec/mycert/issues)
- **Discussions**: [GitHub Discussions](https://github.com/iz0bec/mycert/discussions)
- **Wiki**: [wiki.iz0bec.info](https://wiki.iz0bec.info)
- **Email**: info@iz0bec.info

**73 de IZ0BEC** 📡
