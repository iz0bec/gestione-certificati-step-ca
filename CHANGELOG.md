# Changelog

Tutte le modifiche significative a questo progetto saranno documentate in questo file.

Il formato è basato su [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
e questo progetto aderisce al [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.1] - 2025-08-20 🔄

### ✨ Nuove Funzionalità

#### 🔄 Rigenerazione Automatica Certificati Scaduti
- **Funzione**: `rigeneraCertificatiScaduti()` - Rigenerazione in blocco certificati scaduti
- **Identificazione Automatica**: Scansione e rilevamento certificati scaduti
- **Backup Automatico**: Salvataggio sicuro certificati esistenti con timestamp
- **Rigenerazione Sicura**: Utilizzo Step CA con flag `--force`
- **Gestione Errori**: Continua operazione anche con errori singoli
- **Logging Completo**: Registrazione operazioni e errori in `mycert.log`
- **Conferma Utente**: Richiesta conferma prima della rigenerazione
- **Riepilogo Dettagliato**: Statistiche finali su successi ed errori
- **Parametro CLI**: `-r` per esecuzione da terminale
- **Menu Interattivo**: Opzione 10 nel menu principale

### 📋 Aggiornamenti Documentazione
- Aggiornato help con nuovo parametro `-r`
- Aggiornata documentazione features con sezione rigenerazione
- Esempi d'uso aggiornati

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