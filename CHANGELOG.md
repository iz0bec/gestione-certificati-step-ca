# Changelog

Tutte le modifiche significative a questo progetto saranno documentate in questo file.

Il formato è basato su [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
e questo progetto aderisce al [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased] - v2.0.0-dev

### 🎯 Pianificato
- Controllo automatico scadenze certificati
- Dashboard avanzata con stato certificati
- Sistema di notifiche desktop e email
- Miglioramenti sicurezza e validazione input
- Interfaccia utente migliorata con colori e icone
- Sistema di backup automatico
- Modularizzazione del codice
- Sistema di hook personalizzabili
- Plugin per integrazione con web server
- Template per certificati predefiniti
- Cache per migliorare le performance
- Operazioni parallele per controlli multipli
- Configurazione avanzata con profili
- Audit logging per operazioni sensibili
- Recovery automatico da backup
- Test suite completa
- Documentazione tecnica estesa

### ✨ Nuove Funzionalità Pianificate
- **Controllo Scadenze**: Monitoraggio automatico con soglie configurabili
- **Dashboard Certificati**: Panoramica completa con statistiche
- **Notifiche Multi-canale**: Desktop, email, Slack, webhook
- **Backup Intelligente**: Backup automatico con encryption
- **Template System**: Template predefiniti per casi d'uso comuni
- **Plugin Architecture**: Sistema estendibile per integrazioni
- **Configurazione Avanzata**: Profili multipli e configurazione centralizzata
- **Performance**: Cache e operazioni parallele
- **Sicurezza**: Validazione avanzata e audit logging
- **Recovery**: Ripristino automatico da backup

### 🔧 Miglioramenti Pianificati
- Refactoring in moduli separati per manutenibilità
- Interfaccia utente più intuitiva con feedback visivo
- Gestione errori robusta con rollback automatico
- Validazione input più rigorosa
- Logging strutturato con livelli
- Documentazione completa per sviluppatori
- Test automatizzati per CI/CD

### 🛡️ Sicurezza Pianificata
- Encryption delle chiavi private a riposo
- Validazione rigorosa dei nomi dominio
- Audit trail delle operazioni critiche
- Permessi file più restrittivi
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