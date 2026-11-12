> **Nota:** documento storico della v2 (interfaccia `dialog`). Per la v3 vedi [readme.md](../readme.md) e [CHANGELOG.md](../CHANGELOG.md).

# MyCert v2.0.0 - Nuove Funzionalità

## 🎯 Panoramica

La versione 2.0.0 di MyCert introduce funzionalità avanzate per la gestione automatizzata dei certificati SSL, migliorando significativamente l'esperienza utente e l'affidabilità del sistema.

## ✨ Nuove Funzionalità Implementate

### 1. 🔄 Rinnovo Certificati Avanzato

**Funzione:** `rinnovaCertificato()`

- **Selezione Intelligente**: Mostra lo stato di ogni certificato (🔴 SCADUTO, 🟠 CRITICO, 🟡 WARNING, 🟢 VALIDO)
- **Backup Automatico**: Crea backup timestampati prima del rinnovo
- **Recupero Comando**: Legge il comando originale da `generacertificato.sh`
- **Logging**: Registra tutte le operazioni di rinnovo
- **Gestione Errori**: Rollback automatico in caso di fallimento

**Utilizzo:**
```bash
./certificati.sh -n  # Modalità interattiva
# Oppure dal menu principale: opzione 3
```

### 2. 🗑️ Eliminazione Sicura

**Funzione:** `eliminaCertificato()`

- **Conferma Multipla**: Richiede conferma esplicita prima dell'eliminazione
- **Informazioni Dettagliate**: Mostra percorso e dettagli del certificato
- **Operazione Irreversibile**: Avviso chiaro sulla natura definitiva
- **Feedback Utente**: Conferma successo/errore dell'operazione

**Utilizzo:**
```bash
# Dal menu principale: opzione 4
```

### 3. ⏰ Controllo Scadenze Automatico

**Funzione:** `controllaScadenze()`

- **Soglie Configurabili**: 
  - Critica: ≤ 7 giorni (configurabile via `SOGLIA_CRITICA`)
  - Warning: ≤ 30 giorni (configurabile via `SOGLIA_WARNING`)
- **Categorizzazione**: Scaduti, Critici, Warning, Validi
- **Notifiche Desktop**: Supporto macOS (osascript) e Linux (notify-send)
- **Logging**: Registrazione eventi in `mycert.log`

**Utilizzo:**
```bash
./certificati.sh -s  # Controllo da linea di comando
# Oppure dal menu principale: opzione 5
```

### 4. 📊 Dashboard Interattiva

**Funzione:** `dashboardCertificati()`

- **Vista Tabellare**: Elenco certificati con stato, giorni rimanenti, data scadenza
- **Indicatori Visivi**: Emoji per stato immediato (🔴🟠🟡🟢)
- **Dettagli On-Demand**: Ispezione completa certificato selezionato
- **Navigazione Intuitiva**: Interfaccia dialog migliorata

**Utilizzo:**
```bash
./certificati.sh -b  # Dashboard da linea di comando
# Oppure dal menu principale: opzione 6
```

### 5. 🔧 Configurazione Cron Automatica

**Funzione:** `configuraCron()`

- **Setup Guidato**: Configurazione automatica job cron
- **Controllo Giornaliero**: Esecuzione alle 9:00 ogni giorno
- **Gestione Conflitti**: Rimozione job esistenti prima dell'aggiunta
- **Istruzioni Manuali**: Guida per configurazione manuale

**Job Cron Generato:**
```bash
0 9 * * * /path/to/certificati.sh -s >/dev/null 2>&1
```

**Utilizzo:**
```bash
# Dal menu principale: opzione 7
```

### 6. 💾 Sistema di Backup Completo

**Funzione:** `backupCertificati()`

- **Backup Timestampato**: Directory con data/ora di creazione
- **Struttura Preservata**: Mantiene organizzazione originale
- **File Informativo**: `backup_info.txt` con dettagli e istruzioni
- **Prevenzione Ricorsione**: Esclude backup precedenti dalla copia
- **Statistiche**: Conteggio certificati salvati

**Utilizzo:**
```bash
# Dal menu principale: opzione 9
```

### 7. 📱 Sistema di Notifiche

**Funzione:** `inviaNotifica()`

- **Multi-Piattaforma**: 
  - macOS: `osascript` (notifiche native)
  - Linux: `notify-send` (desktop notifications)
- **Messaggi Contestuali**: Informazioni specifiche su scaduti/critici
- **Logging Integrato**: Registrazione in `mycert.log`

### 8. 🔄 Rigenerazione Automatica Certificati Scaduti

**Funzione:** `rigeneraCertificatiScaduti()`

- **Identificazione Automatica**: Scansione di tutti i certificati per trovare quelli scaduti
- **Backup Automatico**: Salvataggio dei certificati esistenti prima della rigenerazione
- **Rigenerazione Sicura**: Utilizzo di `step ca certificate` con flag `--force`
- **Logging Completo**: Registrazione di tutte le operazioni e errori
- **Conferma Utente**: Richiesta di conferma prima di procedere
- **Riepilogo Dettagliato**: Statistiche finali su successi ed errori

**Caratteristiche:**
- **Multi-Certificato**: Gestisce tutti i certificati scaduti in una singola operazione
- **Backup Timestampato**: Ogni certificato viene salvato con timestamp univoco
- **Gestione Errori**: Continua la rigenerazione anche se alcuni certificati falliscono
- **Compatibilità**: Funziona sia da linea di comando che dal menu interattivo

**Utilizzo:**
```bash
./certificati.sh -r  # Da linea di comando
# Oppure dal menu principale: opzione 10
```

**Processo di Rigenerazione:**
1. Scansione directory certificati
2. Identificazione certificati scaduti
3. Richiesta conferma utente
4. Backup automatico certificati esistenti
5. Rigenerazione con Step CA
6. Logging operazioni
7. Riepilogo finale

### 9. 🎨 Interfaccia Utente Migliorata

- **Menu Modernizzato**: Emoji e descrizioni chiare
- **Feedback Visivo**: Indicatori di stato colorati
- **Messaggi Informativi**: Output strutturato e leggibile
- **Navigazione Intuitiva**: Flusso utente ottimizzato

## 🔧 Miglioramenti Tecnici

### Compatibilità
- **Bash 3.x/4.x**: Sostituzione `mapfile` con loop compatibili
- **macOS/Linux**: Gestione differenze nei comandi `date`
- **Gestione Errori**: Controlli robusti e fallback

### Configurazione
```bash
# Variabili configurabili
SOGLIA_CRITICA=7      # Giorni per soglia critica
SOGLIA_WARNING=30     # Giorni per soglia warning
PATHCERTIFICATI="$HOME/sviluppo/certs"  # Directory certificati
```

### Logging
- **File Log**: `$PATHCERTIFICATI/mycert.log`
- **Formato**: `YYYY-MM-DD HH:MM:SS: Messaggio`
- **Eventi Tracciati**: Rinnovi, backup, configurazioni, errori

## 📋 Parametri da Linea di Comando

| Parametro | Descrizione | Esempio |
|-----------|-------------|----------|
| `-s` | Controllo scadenze | `./certificati.sh -s` |
| `-b` | Dashboard certificati | `./certificati.sh -b` |
| `-r` | Rigenera certificati scaduti | `./certificati.sh -r` |
| `-v <nome>` | Verifica certificato specifico | `./certificati.sh -v example.com` |
| `-V` | Verifica localhost | `./certificati.sh -V` |
| `-n` | Nuovo certificato | `./certificati.sh -n` |
| `-h` | Help esteso | `./certificati.sh -h` |

## 🚀 Automazione Consigliata

### Controllo Giornaliero
```bash
# Aggiungi al crontab
0 9 * * * /path/to/certificati.sh -s >/dev/null 2>&1
```

### Backup Settimanale
```bash
# Backup ogni domenica alle 2:00
0 2 * * 0 /path/to/certificati.sh && echo "9" | /path/to/certificati.sh
```

## 🔍 Risoluzione Problemi

### Log Debugging
```bash
# Visualizza log recenti
tail -f ~/sviluppo/certs/mycert.log

# Controllo con output dettagliato
bash -x ./certificati.sh -s
```

### Dipendenze Mancanti
```bash
# Verifica Step CLI
which step || echo "Step CLI non installato"

# Verifica dialog
which dialog || echo "Dialog non installato"
```

## 📈 Metriche e Monitoraggio

- **Certificati Totali**: Conteggio automatico
- **Stati di Salute**: Categorizzazione per urgenza
- **Trend Scadenze**: Identificazione pattern
- **Operazioni**: Tracking rinnovi e backup

## 🔮 Sviluppi Futuri

- **API REST**: Interfaccia web per gestione remota
- **Integrazione CI/CD**: Hook per pipeline automatizzate
- **Template Avanzati**: Configurazioni predefinite per servizi
- **Monitoring Avanzato**: Metriche e alerting estesi
- **Multi-CA Support**: Gestione CA multiple

---

**📡 73 de IZ0BEC - MyCert v2.0.0**