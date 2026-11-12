# Guida Installazione MyCert

Questa guida ti accompagnerà nell'installazione e configurazione di **MyCert** per la gestione di certificati SSL con Step CA.

## 📋 Requisiti di Sistema

### Sistema Operativo
- **Linux**: Ubuntu 18.04+, CentOS 7+, Debian 9+
- **macOS**: 10.14+ (Mojave)
- **Windows**: WSL2 con distribuzione Linux

### Dipendenze Richieste
- **Bash**: 4.0 o superiore
- **Step CLI**: Client per SmallStep CA
- **gum**: Interfaccia utente nel terminale (https://github.com/charmbracelet/gum)
- **openssl**: lettura di nomi e scadenze dei certificati
- **Git**: Per clonare il repository

## 🚀 Installazione Rapida

### Script di Installazione Automatica

```bash
# Download e esecuzione script di installazione
curl -fsSL https://raw.githubusercontent.com/iz0bec/mycert/main/install.sh | bash
```

### Installazione Manuale

#### 1. Installazione Dipendenze

**macOS (con Homebrew)**
```bash
# Installa Homebrew se non presente
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Installa dipendenze
brew install step gum git
```

**Ubuntu/Debian**
```bash
# Aggiorna repository
sudo apt update

# Installa dipendenze base
sudo apt install -y git curl   # gum: https://github.com/charmbracelet/gum#installation

# Installa Step CLI
wget https://dl.step.sm/gh-release/cli/docs-cli-install/v0.25.0/step-cli_0.25.0_amd64.deb
sudo dpkg -i step-cli_0.25.0_amd64.deb
```

**CentOS/RHEL/Fedora**
```bash
# CentOS/RHEL
sudo yum install -y git curl

# Fedora
sudo dnf install -y git curl

# Installa Step CLI
wget https://dl.step.sm/gh-release/cli/docs-cli-install/v0.25.0/step-cli_0.25.0_amd64.rpm
sudo rpm -i step-cli_0.25.0_amd64.rpm
```

**Arch Linux**
```bash
# Installa da AUR
yay -S step-cli gum git

# O con pacman per dipendenze disponibili
sudo pacman -S gum git
```

#### 2. Clone del Repository

```bash
# Clona il repository
git clone https://github.com/iz0bec/mycert.git
cd mycert

# Rendi eseguibile lo script principale
chmod +x certificati.sh
```

#### 3. Installazione Sistema (Opzionale)

```bash
# Crea link simbolico per accesso globale
sudo ln -s $(pwd)/certificati.sh /usr/local/bin/mycert

# Verifica installazione
mycert -h
```

## ⚙️ Configurazione Step CA

### Configurazione Iniziale

```bash
# Inizializza Step CA (se non già configurato)
step ca init

# Segui il wizard di configurazione:
# 1. Nome della CA
# 2. DNS o IP del server CA
# 3. Indirizzo di ascolto
# 4. Password per la chiave root
# 5. Password per la chiave intermedia
```

### Configurazione Esistente

Se hai già un'istanza Step CA:

```bash
# Configura il client per connettersi alla CA esistente
step ca bootstrap --ca-url https://your-ca-server:443 --fingerprint <fingerprint>

# Verifica connessione
step ca health
```

### Configurazione Avanzata

**File di configurazione personalizzato** (`~/.step/config/defaults.json`):

```json
{
  "ca-url": "https://your-ca-server:443",
  "ca-config": "/path/to/ca.json",
  "fingerprint": "your-ca-fingerprint",
  "root": "/path/to/root_ca.crt"
}
```

## 🔧 Configurazione MyCert

### Variabili di Ambiente

Crea un file di configurazione `~/.mycert/config`:

```bash
# Crea directory di configurazione
mkdir -p ~/.mycert

# Crea file di configurazione
cat > ~/.mycert/config << EOF
# Path per i certificati
PATHCERTIFICATI="$HOME/ssl-certificates"

# Titolo interfaccia
BACKTITLE="My SSL Certificate Manager"

# Giorni di preavviso per scadenza
WARNING_DAYS=30
CRITICAL_DAYS=7

# Notifiche desktop
ENABLE_NOTIFICATIONS=true

# Backup automatico
ENABLE_BACKUP=true
BACKUP_PATH="$HOME/.mycert/backups"
EOF
```

### Permessi e Sicurezza

```bash
# Imposta permessi corretti
chmod 700 ~/.mycert
chmod 600 ~/.mycert/config

# Crea directory certificati con permessi sicuri
mkdir -p "$HOME/ssl-certificates"
chmod 755 "$HOME/ssl-certificates"
```

## 🧪 Test dell'Installazione

### Verifica Dipendenze

```bash
# Script di verifica
#!/bin/bash
echo "Verifica installazione MyCert..."

# Controlla dipendenze
commands=("step" "gum" "openssl" "git")
for cmd in "${commands[@]}"; do
    if command -v "$cmd" >/dev/null 2>&1; then
        echo "✅ $cmd: installato"
    else
        echo "❌ $cmd: NON installato"
    fi
done

# Verifica Step CA
if step ca health >/dev/null 2>&1; then
    echo "✅ Step CA: connesso"
else
    echo "⚠️ Step CA: non configurato o non raggiungibile"
fi

echo "Verifica completata!"
```

### Test Funzionalità Base

```bash
# Test creazione certificato di prova
./certificati.sh -d

# Test verifica certificato
./certificati.sh -V

# Test menu interattivo
./certificati.sh
```

## 🔄 Aggiornamento

### Aggiornamento Automatico

```bash
# Dalla directory del progetto
git pull origin main

# Verifica nuova versione
./certificati.sh -h
```

### Aggiornamento Manuale

```bash
# Backup configurazione esistente
cp ~/.mycert/config ~/.mycert/config.backup

# Download nuova versione
wget https://github.com/iz0bec/mycert/archive/main.zip
unzip main.zip
cd mycert-main

# Sostituisci file esistenti
cp certificati.sh /path/to/old/installation/

# Ripristina configurazione
cp ~/.mycert/config.backup ~/.mycert/config
```

## 🐛 Risoluzione Problemi

### Problemi Comuni

**Errore: "step: command not found"**
```bash
# Verifica PATH
echo $PATH

# Aggiungi al PATH se necessario
export PATH="$PATH:/usr/local/bin"
echo 'export PATH="$PATH:/usr/local/bin"' >> ~/.bashrc
```

**Errore: "gum: command not found"**
```bash
# Installa gum (senza gum lo script funziona con menu testuali)
brew install gum       # macOS
# Linux: https://github.com/charmbracelet/gum#installation
```

**Errore: "Permission denied"**
```bash
# Correggi permessi
chmod +x certificati.sh
sudo chown $USER:$USER certificati.sh
```

**Step CA non raggiungibile**
```bash
# Verifica configurazione
step ca health

# Controlla firewall
sudo ufw status  # Ubuntu
sudo firewall-cmd --list-all  # CentOS/RHEL

# Verifica certificati CA
step certificate inspect ~/.step/certs/root_ca.crt
```

### Log e Debug

```bash
# Abilita debug mode
export MYCERT_DEBUG=1
./certificati.sh

# Controlla log Step CA
step ca logs

# Log sistema
sudo journalctl -u step-ca  # systemd
tail -f /var/log/step-ca.log
```

## 📞 Supporto

Per supporto aggiuntivo:

- **Wiki**: [wiki.iz0bec.info](https://wiki.iz0bec.info)
- **Issues**: [GitHub Issues](https://github.com/iz0bec/mycert/issues)
- **Email**: info@iz0bec.info
- **Community**: [Step Community](https://github.com/smallstep/certificates/discussions)

---

**73 de IZ0BEC** 📡