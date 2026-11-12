> **Nota:** documento storico della v2 (interfaccia `dialog`). Per la v3 vedi [readme.md](../readme.md) e [CHANGELOG.md](../CHANGELOG.md).

# Documentazione Tecnica MyCert

Documentazione completa per sviluppatori e utenti avanzati di **MyCert** - Sistema di gestione certificati SSL con Step CA.

## 📚 Indice

- [Architettura del Sistema](#architettura-del-sistema)
- [API e Funzioni](#api-e-funzioni)
- [Configurazione Avanzata](#configurazione-avanzata)
- [Estensioni e Plugin](#estensioni-e-plugin)
- [Sicurezza](#sicurezza)
- [Performance e Ottimizzazione](#performance-e-ottimizzazione)
- [Troubleshooting Avanzato](#troubleshooting-avanzato)
- [Contribuire al Progetto](#contribuire-al-progetto)

## 🏗️ Architettura del Sistema

### Struttura Modulare

```
mycert/
├── certificati.sh              # Script principale
├── lib/                        # Librerie modulari (v2.0.0+)
│   ├── certificate_manager.sh  # Gestione certificati
│   ├── dialog_helpers.sh       # Utility interfaccia
│   ├── validation.sh           # Validazione input
│   ├── notification.sh         # Sistema notifiche
│   ├── backup.sh               # Sistema backup
│   └── config.sh               # Gestione configurazione
├── templates/                  # Template certificati
│   ├── web_server.template
│   ├── api_service.template
│   └── microservice.template
├── hooks/                      # Hook personalizzabili
│   ├── pre_create.sh
│   ├── post_create.sh
│   ├── pre_renew.sh
│   └── post_renew.sh
└── tests/                      # Suite di test
    ├── unit/
    ├── integration/
    └── e2e/
```

### Flusso di Esecuzione

```mermaid
graph TD
    A[Avvio Script] --> B{Controllo Dipendenze}
    B -->|OK| C[Caricamento Configurazione]
    B -->|Errore| Z[Exit con Errore]
    C --> D{Modalità Esecuzione}
    D -->|Interattiva| E[Menu Dialog]
    D -->|CLI| F[Parsing Parametri]
    E --> G[Selezione Operazione]
    F --> G
    G --> H{Tipo Operazione}
    H -->|Nuovo| I[Creazione Certificato]
    H -->|Verifica| J[Ispezione Certificato]
    H -->|Rinnovo| K[Rinnovo Certificato]
    H -->|Elimina| L[Eliminazione Certificato]
    H -->|Scadenze| M[Controllo Scadenze]
    I --> N[Validazione Input]
    N --> O[Generazione Step CA]
    O --> P[Salvataggio Sicuro]
    P --> Q[Hook Post-Creazione]
    Q --> R[Notifica Successo]
```

## 🔧 API e Funzioni

### Funzioni Core

#### `nuovoCertificato()`
Crea un nuovo certificato SSL con supporto SAN multipli.

**Parametri:**
- `nome_certificato` (string): Nome del certificato
- `domini_san` (array): Lista domini alternativi
- `template` (string, opzionale): Template da utilizzare

**Esempio:**
```bash
nuovoCertificato "api.esempio.com" "[\"api.esempio.com\", \"www.api.esempio.com\"]"
```

#### `controllaScadenze()`
Controlla lo stato di scadenza di tutti i certificati.

**Parametri:**
- `warning_days` (int, default: 30): Giorni per warning
- `critical_days` (int, default: 7): Giorni per alert critico
- `format` (string, default: "dialog"): Formato output (dialog|json|text)

**Output JSON:**
```json
{
  "status": "success",
  "certificates": [
    {
      "name": "esempio.com",
      "path": "/path/to/cert.pem",
      "expires_at": "2024-12-31T23:59:59Z",
      "days_until_expiry": 45,
      "status": "valid|warning|critical|expired"
    }
  ],
  "summary": {
    "total": 10,
    "valid": 7,
    "warning": 2,
    "critical": 1,
    "expired": 0
  }
}
```

#### `dashboardCertificati()`
Genera dashboard completa con statistiche.

**Modalità:**
- `interactive`: Dialog con navigazione
- `export`: Esporta in formato CSV/JSON
- `web`: Genera report HTML

### Funzioni di Utilità

#### `validateDomain(domain)`
Valida formato dominio secondo RFC.

```bash
validateDomain "esempio.com"     # true
validateDomain "invalid..com"    # false
validateDomain "192.168.1.1"     # true (IP)
```

#### `backupCertificate(cert_path)`
Crea backup sicuro del certificato.

```bash
backupCertificate "/path/to/cert"
# Output: /backup/path/cert_20241201_143022.tar.gz
```

#### `notifyUser(message, type, channel)`
Invia notifiche multi-canale.

```bash
notifyUser "Certificato scaduto" "critical" "desktop,email,slack"
```

## ⚙️ Configurazione Avanzata

### File di Configurazione

**Posizioni (in ordine di priorità):**
1. `./mycert.conf` (directory corrente)
2. `~/.mycert/config`
3. `/etc/mycert/config`
4. Variabili d'ambiente

**Formato configurazione:**
```bash
# ~/.mycert/config

# === PERCORSI ===
PATHCERTIFICATI="$HOME/ssl-certificates"
BACKUP_PATH="$HOME/.mycert/backups"
TEMPLATE_PATH="$HOME/.mycert/templates"
LOG_PATH="$HOME/.mycert/logs"

# === INTERFACCIA ===
BACKTITLE="MyCert SSL Manager"
THEME="dark"  # dark|light|auto
LANGUAGE="it"  # it|en|es|fr|de

# === SCADENZE ===
WARNING_DAYS=30
CRITICAL_DAYS=7
CHECK_INTERVAL="daily"  # daily|weekly|monthly

# === NOTIFICHE ===
ENABLE_NOTIFICATIONS=true
NOTIFY_CHANNELS="desktop,email"
EMAIL_SMTP_SERVER="smtp.gmail.com:587"
EMAIL_FROM="mycert@esempio.com"
EMAIL_TO="admin@esempio.com"
SLACK_WEBHOOK_URL="https://hooks.slack.com/..."

# === SICUREZZA ===
ENABLE_BACKUP=true
BACKUP_RETENTION_DAYS=90
ENCRYPT_BACKUPS=true
BACKUP_ENCRYPTION_KEY="/path/to/key"
AUDIT_LOG=true

# === STEP CA ===
STEP_CA_URL="https://ca.esempio.com"
STEP_CA_FINGERPRINT="abc123..."
STEP_CA_ROOT="/path/to/root_ca.crt"
DEFAULT_PROVISIONER="admin"
DEFAULT_VALIDITY="8760h"  # 1 anno

# === PERFORMANCE ===
MAX_PARALLEL_OPERATIONS=5
CACHE_ENABLED=true
CACHE_TTL=3600  # secondi
DEBUG_MODE=false
VERBOSE_LOGGING=false
```

### Profili di Configurazione

**Profilo Sviluppo** (`~/.mycert/profiles/dev.conf`):
```bash
PATHCERTIFICATI="$HOME/dev-certs"
DEFAULT_VALIDITY="720h"  # 30 giorni
WARNING_DAYS=7
CRITICAL_DAYS=2
DEBUG_MODE=true
```

**Profilo Produzione** (`~/.mycert/profiles/prod.conf`):
```bash
PATHCERTIFICATI="/etc/ssl/mycert"
DEFAULT_VALIDITY="8760h"  # 1 anno
WARNING_DAYS=30
CRITICAL_DAYS=7
ENABLE_BACKUP=true
AUDIT_LOG=true
ENCRYPT_BACKUPS=true
```

**Utilizzo profili:**
```bash
# Carica profilo specifico
export MYCERT_PROFILE="dev"
./certificati.sh

# O tramite parametro
./certificati.sh --profile prod
```

## 🔌 Estensioni e Plugin

### Sistema di Hook

I hook permettono di eseguire azioni personalizzate durante il ciclo di vita dei certificati.

#### Hook Pre-Creazione
```bash
#!/bin/bash
# hooks/pre_create.sh

CERT_NAME="$1"
SAN_LIST="$2"

# Validazioni personalizzate
if [[ "$CERT_NAME" == *.internal ]]; then
    echo "Certificati .internal non permessi in produzione"
    exit 1
fi

# Notifica team
curl -X POST "$SLACK_WEBHOOK" -d "{
    \"text\": \"Creazione certificato $CERT_NAME in corso...\"
}"
```

#### Hook Post-Creazione
```bash
#!/bin/bash
# hooks/post_create.sh

CERT_NAME="$1"
CERT_PATH="$2"
KEY_PATH="$3"

# Deploy automatico
if [[ "$CERT_NAME" == "api."* ]]; then
    # Copia in directory nginx
    sudo cp "$CERT_PATH" "/etc/nginx/ssl/$CERT_NAME.crt"
    sudo cp "$KEY_PATH" "/etc/nginx/ssl/$CERT_NAME.key"
    
    # Reload nginx
    sudo nginx -t && sudo systemctl reload nginx
fi

# Aggiorna DNS (se necessario)
if command -v certbot >/dev/null; then
    certbot certificates --cert-name "$CERT_NAME"
fi
```

### Plugin di Integrazione

#### Plugin Nginx
```bash
#!/bin/bash
# plugins/nginx.sh

nginx_deploy() {
    local cert_name="$1"
    local cert_path="$2"
    local key_path="$3"
    
    # Genera configurazione nginx
    cat > "/etc/nginx/sites-available/$cert_name" << EOF
server {
    listen 443 ssl http2;
    server_name $cert_name;
    
    ssl_certificate $cert_path;
    ssl_certificate_key $key_path;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-RSA-AES256-GCM-SHA512:DHE-RSA-AES256-GCM-SHA512;
    
    location / {
        proxy_pass http://localhost:8080;
    }
}
EOF
    
    # Abilita sito
    ln -sf "/etc/nginx/sites-available/$cert_name" "/etc/nginx/sites-enabled/"
    nginx -t && systemctl reload nginx
}
```

#### Plugin Docker
```bash
#!/bin/bash
# plugins/docker.sh

docker_deploy() {
    local cert_name="$1"
    local cert_path="$2"
    local key_path="$3"
    
    # Crea volume Docker
    docker volume create "ssl-$cert_name"
    
    # Copia certificati nel volume
    docker run --rm -v "ssl-$cert_name:/ssl" -v "$(dirname $cert_path):/source" alpine \
        sh -c "cp /source/*.pem /ssl/"
    
    # Restart container se in esecuzione
    if docker ps --format "table {{.Names}}" | grep -q "$cert_name"; then
        docker restart "$cert_name"
    fi
}
```

## 🔒 Sicurezza

### Gestione Chiavi Private

```bash
# Permessi sicuri
chmod 600 "$key_path"
chown root:ssl-cert "$key_path"  # Linux
chown root:wheel "$key_path"     # macOS

# Encryption at rest
if [[ "$ENCRYPT_KEYS" == "true" ]]; then
    gpg --cipher-algo AES256 --compress-algo 1 --symmetric \
        --output "$key_path.gpg" "$key_path"
    shred -vfz -n 3 "$key_path"
fi
```

### Audit Logging

```bash
# Formato log audit
audit_log() {
    local action="$1"
    local resource="$2"
    local user="$3"
    local result="$4"
    
    echo "$(date -Iseconds) $user $action $resource $result" >> "$AUDIT_LOG_PATH"
}

# Esempi
audit_log "CREATE_CERT" "esempio.com" "$USER" "SUCCESS"
audit_log "DELETE_CERT" "old.esempio.com" "$USER" "SUCCESS"
audit_log "ACCESS_KEY" "api.esempio.com" "$USER" "DENIED"
```

### Validazione Input

```bash
validate_certificate_name() {
    local name="$1"
    
    # Controlli di sicurezza
    if [[ "$name" =~ \.\.|\/|\\|\$|\`|\;|\||\& ]]; then
        echo "Nome certificato contiene caratteri non sicuri"
        return 1
    fi
    
    # Lunghezza massima
    if [[ ${#name} -gt 253 ]]; then
        echo "Nome certificato troppo lungo (max 253 caratteri)"
        return 1
    fi
    
    # Formato dominio valido
    if ! [[ "$name" =~ ^[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?)*$ ]]; then
        echo "Formato dominio non valido"
        return 1
    fi
    
    return 0
}
```

## 📊 Performance e Ottimizzazione

### Cache Sistema

```bash
# Cache certificati per performance
CACHE_DIR="$HOME/.mycert/cache"
CACHE_TTL=3600  # 1 ora

get_certificate_info() {
    local cert_path="$1"
    local cache_key=$(echo "$cert_path" | md5sum | cut -d' ' -f1)
    local cache_file="$CACHE_DIR/$cache_key"
    
    # Controlla cache
    if [[ -f "$cache_file" ]] && [[ $(($(date +%s) - $(stat -c %Y "$cache_file"))) -lt $CACHE_TTL ]]; then
        cat "$cache_file"
        return 0
    fi
    
    # Genera info e salva in cache
    local info=$(step certificate inspect "$cert_path" --format json)
    echo "$info" > "$cache_file"
    echo "$info"
}
```

### Operazioni Parallele

```bash
# Controllo scadenze parallelo
check_expiry_parallel() {
    local max_jobs=5
    local job_count=0
    
    for cert in "${certificates[@]}"; do
        # Limita job paralleli
        while [[ $job_count -ge $max_jobs ]]; do
            wait -n  # Aspetta completamento di un job
            ((job_count--))
        done
        
        # Avvia controllo in background
        {
            check_single_certificate "$cert"
        } &
        
        ((job_count++))
    done
    
    # Aspetta completamento di tutti i job
    wait
}
```

## 🐛 Troubleshooting Avanzato

### Debug Mode

```bash
# Abilita debug completo
export MYCERT_DEBUG=1
export MYCERT_TRACE=1

# Debug specifico per modulo
export MYCERT_DEBUG_MODULES="certificate,validation,notification"

# Esecuzione con debug
./certificati.sh 2>&1 | tee debug.log
```

### Diagnostica Sistema

```bash
#!/bin/bash
# tools/diagnose.sh

diagnose_system() {
    echo "=== DIAGNOSTICA MYCERT ==="
    
    # Versioni software
    echo "Bash: $(bash --version | head -1)"
    echo "Step CLI: $(step version 2>/dev/null || echo 'NON INSTALLATO')"
    echo "Dialog: $(dialog --version 2>/dev/null || echo 'NON INSTALLATO')"
    echo "JQ: $(jq --version 2>/dev/null || echo 'NON INSTALLATO')"
    
    # Configurazione Step CA
    echo "\n=== STEP CA ==="
    if step ca health >/dev/null 2>&1; then
        echo "✅ Step CA raggiungibile"
        step ca health
    else
        echo "❌ Step CA non raggiungibile"
        echo "Configurazione: $(step path)"
    fi
    
    # Permessi directory
    echo "\n=== PERMESSI ==="
    if [[ -d "$PATHCERTIFICATI" ]]; then
        echo "Directory certificati: $(ls -ld "$PATHCERTIFICATI")"
        echo "Certificati trovati: $(find "$PATHCERTIFICATI" -name '*.pem' | wc -l)"
    else
        echo "❌ Directory certificati non esistente: $PATHCERTIFICATI"
    fi
    
    # Spazio disco
    echo "\n=== SPAZIO DISCO ==="
    df -h "$PATHCERTIFICATI" 2>/dev/null || df -h .
    
    # Processi Step
    echo "\n=== PROCESSI ==="
    ps aux | grep -E '(step|ca)' | grep -v grep || echo "Nessun processo Step CA attivo"
}
```

### Recovery Automatico

```bash
# Ripristino da backup
recover_certificate() {
    local cert_name="$1"
    local backup_date="$2"  # opzionale
    
    local backup_dir="$BACKUP_PATH"
    local latest_backup
    
    if [[ -n "$backup_date" ]]; then
        latest_backup=$(find "$backup_dir" -name "*$cert_name*$backup_date*" | head -1)
    else
        latest_backup=$(find "$backup_dir" -name "*$cert_name*" | sort -r | head -1)
    fi
    
    if [[ -z "$latest_backup" ]]; then
        echo "❌ Nessun backup trovato per $cert_name"
        return 1
    fi
    
    echo "📦 Ripristino da: $latest_backup"
    
    # Estrai backup
    local temp_dir=$(mktemp -d)
    tar -xzf "$latest_backup" -C "$temp_dir"
    
    # Ripristina certificato
    local cert_dir="$PATHCERTIFICATI/$cert_name"
    mkdir -p "$cert_dir"
    cp "$temp_dir"/* "$cert_dir/"
    
    # Imposta permessi
    chmod 644 "$cert_dir/cert.pem"
    chmod 600 "$cert_dir/key.pem"
    
    # Cleanup
    rm -rf "$temp_dir"
    
    echo "✅ Certificato $cert_name ripristinato con successo"
}
```

## 🤝 Contribuire al Progetto

### Setup Ambiente di Sviluppo

```bash
# Clone repository
git clone https://github.com/iz0bec/mycert.git
cd mycert

# Setup hooks di sviluppo
cp tools/git-hooks/* .git/hooks/
chmod +x .git/hooks/*

# Installa dipendenze di sviluppo
./tools/setup-dev.sh

# Esegui test
./tools/run-tests.sh
```

### Standard di Codifica

- **ShellCheck**: Tutti gli script devono passare `shellcheck`
- **Formatting**: Usa `shfmt -i 4 -ci` per formattazione
- **Documentazione**: Commenta funzioni complesse
- **Test**: Aggiungi test per nuove funzionalità

### Processo di Contribuzione

1. **Fork** del repository
2. **Branch** per la feature: `git checkout -b feature/nome-feature`
3. **Sviluppo** con test
4. **Commit** con messaggi descrittivi
5. **Push** e **Pull Request**
6. **Review** del codice
7. **Merge** dopo approvazione

---

**Per domande tecniche**: [GitHub Discussions](https://github.com/iz0bec/mycert/discussions)

**73 de IZ0BEC** 📡