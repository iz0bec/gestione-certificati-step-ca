# MyCert - Gestione Certificati SSL con Step CA

[![Version](https://img.shields.io/badge/version-v2.0.0--dev-blue.svg)](https://github.com/iz0bec/mycert)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Shell](https://img.shields.io/badge/shell-bash-orange.svg)](https://www.gnu.org/software/bash/)

**MyCert** è un'utility bash avanzata per la gestione completa di certificati SSL digitali tramite [SmallStep CA](https://smallstep.com/certificates/) con interfaccia utente intuitiva basata su `dialog`.

## 🚀 Caratteristiche Principali

- **Interfaccia Grafica TUI**: Menu interattivi con `dialog`
- **Gestione Completa**: Creazione, verifica, rinnovo ed eliminazione certificati
- **Controllo Scadenze**: Monitoraggio automatico e notifiche
- **Subject Alternative Names**: Supporto per domini multipli
- **Organizzazione Automatica**: Struttura directory ordinata
- **Backup e Sicurezza**: Gestione sicura delle chiavi private

## 📋 Prerequisiti

- **Bash** 4.0+
- **Step CLI** - [Guida installazione](https://smallstep.com/docs/step-cli/installation/)
- **dialog** - Interfaccia utente testuale
- **jq** - Parser JSON (per funzionalità avanzate)

### Installazione Dipendenze

```bash
# macOS
brew install step dialog jq

# Ubuntu/Debian
sudo apt-get install step-cli dialog jq

# CentOS/RHEL
sudo yum install step-cli dialog jq
```

## 🛠️ Installazione

```bash
# Clona il repository
git clone https://github.com/iz0bec/mycert.git
cd mycert

# Rendi eseguibile lo script
chmod +x certificati.sh

# Crea link simbolico (opzionale)
sudo ln -s $(pwd)/certificati.sh /usr/local/bin/mycert
```

## 📖 Utilizzo

### Modalità Interattiva

```bash
./certificati.sh
```

Avvia il menu principale con le seguenti opzioni:

1. **Nuovo certificato** - Crea un nuovo certificato SSL
2. **Verifica certificato** - Ispeziona certificati esistenti
3. **Rinnova certificato** - Rinnova certificati in scadenza
4. **Elimina certificato** - Rimuove certificati non necessari
5. **🕒 Controllo scadenze** - Verifica stato di tutti i certificati
6. **📊 Dashboard certificati** - Panoramica completa
7. **Informazioni** - Guida e documentazione

### Modalità Linea di Comando

```bash
# Aiuto
./certificati.sh -h

# Nuovo certificato interattivo
./certificati.sh -n

# Verifica certificato localhost
./certificati.sh -V

# Verifica certificato specifico
./certificati.sh -v nome.dominio.com

# Genera certificato di default
./certificati.sh -d

# Controllo scadenze automatico
./certificati.sh --check-expiry
```

## 📁 Struttura Directory

```
~/sviluppo/certs/
├── esempio.com/
│   ├── cert.pem              # Certificato pubblico
│   ├── key.pem               # Chiave privata
│   └── generacertificato.sh  # Script di generazione
├── api.esempio.com/
│   ├── cert.pem
│   ├── key.pem
│   └── generacertificato.sh
└── localhost/
    ├── cert.pem
    ├── key.pem
    └── generacertificato.sh
```

## 🔧 Configurazione

### Variabili Personalizzabili

Modifica le variabili in testa al file `certificati.sh`:

```bash
# Path dei certificati (default: $HOME/sviluppo/certs)
PATHCERTIFICATI="$HOME/ssl-certificates"

# Titolo interfaccia
BACKTITLE="My Custom CA Manager"
```

### Configurazione Step CA

Assicurati che Step CA sia configurato:

```bash
# Inizializza Step CA (se necessario)
step ca init

# Verifica configurazione
step ca health
```

## 🕒 Monitoraggio Scadenze

### Controllo Manuale

```bash
# Controllo completo
./certificati.sh --check-expiry

# Dashboard dettagliata
./certificati.sh --dashboard
```

### Automazione con Cron

```bash
# Aggiungi a crontab per controllo giornaliero
crontab -e

# Controllo giornaliero alle 9:00
0 9 * * * /path/to/certificati.sh --check-expiry

# Report settimanale il lunedì
0 9 * * 1 /path/to/certificati.sh --weekly-report
```

## 🔐 Sicurezza

- **Chiavi Private**: Memorizzate con permessi 600
- **Directory**: Accesso limitato all'utente proprietario
- **Backup**: Backup automatico prima di operazioni critiche
- **Audit**: Log delle operazioni sensibili

## 🐛 Risoluzione Problemi

### Errori Comuni

**Step CLI non trovato**
```bash
# Verifica installazione
which step

# Installa se mancante
brew install step  # macOS
```

**Permessi directory**
```bash
# Correggi permessi
chmod 755 ~/sviluppo/certs
chmod 600 ~/sviluppo/certs/*/key.pem
```

**Dialog non disponibile**
```bash
# Installa dialog
sudo apt-get install dialog  # Ubuntu
brew install dialog          # macOS
```

## 📚 Documentazione

- [Guida Installazione](docs/install.md)
- [Documentazione Completa](docs/readme.md)
- [Wiki del Progetto](https://wiki.iz0bec.info)

## 🤝 Contribuire

1. Fork del progetto
2. Crea un branch per la feature (`git checkout -b feature/nuova-funzionalita`)
3. Commit delle modifiche (`git commit -am 'Aggiunge nuova funzionalità'`)
4. Push del branch (`git push origin feature/nuova-funzionalita`)
5. Apri una Pull Request

## 📝 Changelog

### v2.0.0-dev (In Sviluppo)
- ✨ Controllo automatico scadenze certificati
- 📊 Dashboard avanzata con stato certificati
- 🔔 Sistema di notifiche desktop
- 🛡️ Miglioramenti sicurezza e validazione
- 📱 Interfaccia utente migliorata
- 🔄 Sistema di backup automatico

### v1.0.0 (Stabile)
- 🎉 Release iniziale
- ✅ Creazione certificati con SAN
- 🔍 Verifica certificati esistenti
- 📁 Organizzazione automatica directory
- 🖥️ Interfaccia dialog interattiva

## 📄 Licenza

Questo progetto è rilasciato sotto licenza MIT. Vedi il file [LICENSE](LICENSE) per i dettagli.

## 👨‍💻 Autore

**Bartolomeo SANTORO (IZ0BEC)**
- 📧 Email: info@iz0bec.info
- 🌐 Website: [https://www.iz0bec.info](https://www.iz0bec.info)
- 📻 Callsign: IZ0BEC

---

**73 de Bartolomeo** 📡

*Per supporto e documentazione aggiuntiva, visita [wiki.iz0bec.info](https://wiki.iz0bec.info)*