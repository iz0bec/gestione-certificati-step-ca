#!/bin/bash
# -*- coding: utf-8 -*-
#
# certificati.sh.bash
# @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)
# @Link   : https://www.iz0bec.info
# @Date   : 22/9/2023, 08:56:41
# @Descrizione : gestione certificati
# 

# Variabili Locali
INTESTAZIONE="
#!/bin/bash
# -*- coding: utf-8 -*-
#
# certificati.sh.bash
# @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)
# @Link   : https://www.iz0bec.info
# @Date   : 22/9/2023, 08:56:41
# @Descrizione : gestione certificati
# 
"
PATHCERTIFICATI=$"$HOME/sviluppo/certs"
BACKTITLE="Step CA Certication autority!"
USAGE="

                uso:

                $0 [-h]   [ -v < nome certificato > ]  [-D] [-V] [-s] [-b] [-r]
                
                parametri:
                
                    -h Help
                    -d Genero un Certificato con parametri di default (localhost)
                    -V Verifico il certificato per localhost
                    -v < nome certificato > verifico un certificato completo di suffisso
                         es. localhost.iz0bec.loc
                    -n Nuovo certificato
                    -s Controllo scadenze certificati
                    -b Dashboard certificati
                    -r Rigenera automaticamente tutti i certificati scaduti

"
CURCD=("$PWD")
san=""

# Configurazione controllo scadenze (giorni)
SOGLIA_CRITICA=7
SOGLIA_WARNING=30

# Colori per output
ROSSO='\033[0;31m'
GIALLO='\033[1;33m'
VERDE='\033[0;32m'
BLU='\033[0;34m'
NC='\033[0m' # No Color

#STEPCMD=$(step c "${SAN}" )

# Funzioni Locali 
informazioni() {
   dialog --clear --backtitle "${BACKTITLE}" --msgbox "🔐 MyCert v2.0.0 - Informazioni
   ═══════════════════════════════════════════════════════════════════════════════
   
   📋 DESCRIZIONE:
   Utility avanzata per la gestione di certificati SSL tramite SmallStep CA
   con interfaccia TUI moderna e funzionalità automatizzate.
   
   👨‍💻 AUTORE: Bartolomeo SANTORO (IZ0BEC)
   📧 EMAIL: info@iz0bec.info
   🌐 SITO: https://www.iz0bec.info
   📚 WIKI: https://wiki.iz0bec.info
   📅 VERSIONE: 2.0.0 ($(date +%d/%m/%Y))
   
   ✨ NUOVE FUNZIONALITÀ v2.0.0:
   • ⏰ Controllo automatico scadenze con notifiche
   • 📊 Dashboard interattiva con stato certificati
   • 🔄 Rinnovo certificati con backup automatico
   • 🗑️ Eliminazione sicura con conferma
   • 💾 Sistema di backup completo
   • 🔧 Configurazione cron per controlli automatici
   • 📱 Notifiche desktop (macOS/Linux)
   • 📝 Logging avanzato delle operazioni
   
   🔧 DIPENDENZE:
   • Step CLI (SmallStep CA)
   • dialog (interfaccia TUI)
   • cron (controlli automatici)
   • osascript/notify-send (notifiche)
   
   📡 73 de IZ0BEC - HAPPY CODING!
   ═══════════════════════════════════════════════════════════════════════════════" 0 0
}

dialogSceltaCertificato() {
    certificatoScelto=""
    certificati=""
    options=()
    cmd=(dialog --keep-tite --no-tags --nocancel --backtitle "$0 by IZ0BEC" --menu "Seleziona il certificato:" 0 0 16)
    certificati=($(find "$PATHCERTIFICATI" -name cert.pem -print )) || exit 1
    if [ ${#certificati} -gt 0  ]; then
      for i in "${!certificati[@]}"
      do 
         options+=("${i}" "${certificati[$i]}") 
      done
      choices=$("${cmd[@]}" "${options[@]}" 2>&1 >/dev/tty)    
      for choice in $choices
      do
         certificatoScelto="${certificati[$choice]}"
         echo "$certificatoScelto"
         step certificate inspect "$certificatoScelto"
         echo " "
         read -rp "- PREMI ENTER PER CONTINUARE -"
      done
   else
      dialog --clear --backtitle "$BACKTITLE" --title "AVVISO!!!!" --msgbox "Non ci sono certificati da poter verificare" 0 0 || exit 1 
   fi    
}

nuovoCertificato() {
   
   nuovoCert=$(\
         dialog --title "Nuovo certificato" \
                  --inputbox "Digita il Nome del nuovo certificato compreso del dominio:" 0 0 \
         3>&1 1>&2 2>&3 3>&- \
         )
   san=" --san ${nuovoCert} "
   if [ -n "$nuovoCert"  ]; then
      dialog --clear --backtitle "$BACKTITLE" --title "$nuovoCert avrà Nomi alternativi?" \
      --yesno "Il certificato oltre che a $san avrà nomi alternativi" 7 60
      # Get exit status
      # 0 means user hit [yes] button.
      # 1 means user hit [no] button.
      # 255 means user hit [Esc] key.
      response=$?
      # echo $response
      case $response in
         0) 
            loop=true
            nomeAlternativo=""
            while ($loop)
               do
                  nomeAlternativo=$(\
                  dialog --clear --backtitle "$BACKTITLE" --title "Nuovo certificato per $nuovoCert " \
                              --inputbox "Digita il Nome del nuovo nome alternativo al certificato compreso del dominio oltre
                                           a ${san}:" 0 0 \
                     3>&1 1>&2 2>&3 3>&-)
                  san+="--san $nomeAlternativo " 
                  dialog --clear --backtitle "$BACKTITLE" --title "Nomi alternativi per $nomeCertificato" \
                           --yesno "Il certificato avrà nomi alternativi oltre a:
                                     ${san}" 7 60
                  ancora=$?
                  case $ancora in
                     0) ;;
                     1) 
                        loop=false 
                     ;;
                     255) 
                        loop=false
                     ;;
                  esac
            done
         ;;
         1) 
         ;;
         255);;
      esac
   cmd="step ca certificate $nuovoCert  $san  cert.pem key.pem"
   dialog --clear --backtitle "$BACKTITLE" --title "Creo il certificato"\
                  --yesno "creo il certificato con i seguente parametri-> $cmd " 0 0
   creoCertificato=$?
   case $creoCertificato in
      0) 
         if [ -d "$PATHCERTIFICATI/$nuovoCert" ]; then
            dialog --clear --backtitle "$BACKTITLE"  --title "Controllao che la directory per $nuovoCert estista" --yesno "La directory esiste già vuoi ricrearlo?" 0 0
            res=$?
            case $res in
               0) 
                rm -fr "$PATHCERTIFICATI/$nuovoCert" || exit 1
                dirCert="$PATHCERTIFICATI/$nuovoCert"
                     mkdir -p "$dirCert" || exit 1
                     cd "$dirCert" || exit 1
                     touch generacertificato.sh || exit 1
                     chmod +x generacertificato.sh || exit 1
                     echo "${INTESTAZIONE}"> generacertificato.sh || exit 1
                     echo "${cmd}" >> generacertificato.sh || exit 1                    
                     ./generacertificato.sh || exit 1
                     sleep 2
                     cd "$CURCD" || exit 1
               ;;
               1) ;;
               255) ;;
            esac
         else
            dialog --clear --backtitle "$BACKTITLE" --title " Controllao che la directory per $nuovoCert estista" --yesno "non esiste la cartella per il certificato di:
             $nuovoCert la creo?" 0 0
             res=$?
             case $res in
                  0) 
                     dirCert="$PATHCERTIFICATI/$nuovoCert"
                     mkdir -p "$dirCert" || exit 1
                     cd "$dirCert" || exit 1
                     touch generacertificato.sh || exit 1
                     chmod +x generacertificato.sh || exit 1
                     echo "${INTESTAZIONE}"> generacertificato.sh || exit 1
                     echo "${cmd}" >> generacertificato.sh || exit 1                    
                     ./generacertificato.sh || exit 1
                     sleep 2
                     cd "$CURCD" || exit 1
                  ;;
                  1) ;;
                  255) ;;
             esac
            sleep 1  
         fi
         
      ;;
      1) return 0;;
      255) return 0;;
   esac
   else 
      return 0
   fi
}

verificaCertificato() {
   dialogSceltaCertificato
   #### DEBUG
   #echo "Varifica Certificato"
   #sleep 1
}
rinnovaCertificato() {
   certificatoScelto=""
   certificati=""
   options=()
   cmd=(dialog --keep-tite --no-tags --nocancel --backtitle "$0 by IZ0BEC" --menu "Seleziona il certificato da rinnovare:" 0 0 16)
   certificati=($(find "$PATHCERTIFICATI" -name cert.pem -print )) || exit 1
   
   if [ ${#certificati} -gt 0  ]; then
      for i in "${!certificati[@]}"
      do 
         local certPath="${certificati[$i]}"
         local nomeCert=$(basename "$(dirname "$certPath")")
         local dataScadenza
         local stato=""
         
         # Verifica stato certificato
         dataScadenza=$(step certificate inspect "$certPath" --format json 2>/dev/null | \
                       grep '"not_after"' | cut -d'"' -f4 | head -1)
         
         if [ -n "$dataScadenza" ]; then
            local oggi=$(date +%s)
            local timestampScadenza
            timestampScadenza=$(date -j -f "%Y-%m-%dT%H:%M:%SZ" "$dataScadenza" "+%s" 2>/dev/null || \
                               date -d "$dataScadenza" "+%s" 2>/dev/null)
            
            if [ -n "$timestampScadenza" ]; then
               local giorniRimanenti=$(( (timestampScadenza - oggi) / 86400 ))
               
               if [ $giorniRimanenti -lt 0 ]; then
                  stato="🔴 SCADUTO ($giorniRimanenti giorni)"
               elif [ $giorniRimanenti -le $SOGLIA_CRITICA ]; then
                  stato="🟠 CRITICO ($giorniRimanenti giorni)"
               elif [ $giorniRimanenti -le $SOGLIA_WARNING ]; then
                  stato="🟡 WARNING ($giorniRimanenti giorni)"
               else
                  stato="🟢 VALIDO ($giorniRimanenti giorni)"
               fi
            fi
         fi
         
         options+=("${i}" "$nomeCert - $stato") 
      done
      
      choices=$("${cmd[@]}" "${options[@]}" 2>&1 >/dev/tty)    
      for choice in $choices
      do
         certificatoScelto="${certificati[$choice]}"
         dirCertificato=$(dirname "$certificatoScelto")
         nomeCertificato=$(basename "$dirCertificato")
         
         dialog --clear --backtitle "$BACKTITLE" --title "CONFERMA RINNOVO" \
                --yesno "Sei sicuro di voler rinnovare il certificato '$nomeCertificato'?\n\nDirectory: $dirCertificato\n\nIl certificato esistente verrà sostituito." 0 0
         
         conferma=$?
         case $conferma in
            0) 
               # Backup del certificato esistente
               local backupDir="$dirCertificato/backup_$(date +%Y%m%d_%H%M%S)"
               mkdir -p "$backupDir"
               cp "$dirCertificato/cert.pem" "$backupDir/" 2>/dev/null
               cp "$dirCertificato/key.pem" "$backupDir/" 2>/dev/null
               
               # Leggi il comando originale dal file generacertificato.sh
               local cmdOriginale
               if [ -f "$dirCertificato/generacertificato.sh" ]; then
                  cmdOriginale=$(grep "^step ca certificate" "$dirCertificato/generacertificato.sh" | head -1)
               fi
               
               if [ -n "$cmdOriginale" ]; then
                  cd "$dirCertificato" || exit 1
                  
                  # Esegui il rinnovo
                  if eval "$cmdOriginale"; then
                     dialog --clear --backtitle "$BACKTITLE" --msgbox "Certificato '$nomeCertificato' rinnovato con successo!\n\nBackup salvato in: $backupDir" 0 0
                     
                     # Log del rinnovo
                     echo "$(date): Certificato '$nomeCertificato' rinnovato con successo" >> "$PATHCERTIFICATI/mycert.log"
                  else
                     dialog --clear --backtitle "$BACKTITLE" --msgbox "Errore durante il rinnovo del certificato '$nomeCertificato'!\n\nIl backup è disponibile in: $backupDir" 0 0
                  fi
                  
                  cd "$CURCD" || exit 1
               else
                  dialog --clear --backtitle "$BACKTITLE" --msgbox "Impossibile trovare il comando originale per il rinnovo.\n\nFile generacertificato.sh non trovato o corrotto." 0 0
               fi
            ;;
            1|255) 
               dialog --clear --backtitle "$BACKTITLE" --msgbox "Operazione annullata." 0 0
            ;;
         esac
      done
   else
      dialog --clear --backtitle "$BACKTITLE" --title "AVVISO!!!" --msgbox "Non ci sono certificati da rinnovare" 0 0 || exit 1 
   fi    
}

eliminaCertificato() {
   certificatoScelto=""
   certificati=""
   options=()
   cmd=(dialog --keep-tite --no-tags --nocancel --backtitle "$0 by IZ0BEC" --menu "Seleziona il certificato da eliminare:" 0 0 16)
   certificati=($(find "$PATHCERTIFICATI" -name cert.pem -print )) || exit 1
   if [ ${#certificati} -gt 0  ]; then
      for i in "${!certificati[@]}"
      do 
         options+=("${i}" "${certificati[$i]}") 
      done
      choices=$("${cmd[@]}" "${options[@]}" 2>&1 >/dev/tty)    
      for choice in $choices
      do
         certificatoScelto="${certificati[$choice]}"
         dirCertificato=$(dirname "$certificatoScelto")
         nomeCertificato=$(basename "$dirCertificato")
         
         dialog --clear --backtitle "$BACKTITLE" --title "CONFERMA ELIMINAZIONE" \
                --yesno "Sei sicuro di voler eliminare il certificato '$nomeCertificato'?\n\nDirectory: $dirCertificato\n\nQuesta operazione è irreversibile!" 0 0
         
         conferma=$?
         case $conferma in
            0) 
               rm -rf "$dirCertificato" && \
               dialog --clear --backtitle "$BACKTITLE" --msgbox "Certificato '$nomeCertificato' eliminato con successo!" 0 0 || \
               dialog --clear --backtitle "$BACKTITLE" --msgbox "Errore durante l'eliminazione del certificato '$nomeCertificato'!" 0 0
            ;;
            1|255) 
               dialog --clear --backtitle "$BACKTITLE" --msgbox "Operazione annullata." 0 0
            ;;
         esac
      done
   else
      dialog --clear --backtitle "$BACKTITLE" --title "AVVISO!!!" --msgbox "Non ci sono certificati da eliminare" 0 0 || exit 1 
   fi    
}

# Nuove funzioni v2.0.0
controllaScadenze() {
   local certificati=()
   local scaduti=()
   local critici=()
   local warning=()
   local validi=()
   
   # Trova tutti i certificati (compatibile con bash 3.x)
   while IFS= read -r -d '' cert; do
      certificati+=("$cert")
   done < <(find "$PATHCERTIFICATI" -name "cert.pem" -type f -print0 2>/dev/null)
   
   if [ ${#certificati[@]} -eq 0 ]; then
      dialog --clear --backtitle "$BACKTITLE" --title "CONTROLLO SCADENZE" \
             --msgbox "Nessun certificato trovato in $PATHCERTIFICATI" 0 0
      return 1
   fi
   
   local oggi=$(date +%s)
   
   for cert in "${certificati[@]}"; do
      if [ -f "$cert" ]; then
         local nomeCert=$(basename "$(dirname "$cert")")
         local dataScadenza
         
         # Estrai data di scadenza usando openssl
          local endDateRaw
          endDateRaw=$(openssl x509 -in "$cert" -noout -enddate 2>/dev/null | cut -d= -f2)
          
          if [ -n "$endDateRaw" ]; then
             # Converti direttamente in timestamp Unix per macOS/Linux
             local timestampScadenza
             if [[ "$OSTYPE" == "darwin"* ]]; then
                # macOS: usa gdate se disponibile, altrimenti parsing manuale
                if command -v gdate >/dev/null 2>&1; then
                   timestampScadenza=$(gdate -d "$endDateRaw" "+%s" 2>/dev/null)
                else
                   # Parsing manuale per macOS
                   timestampScadenza=$(date -j -f "%b %d %H:%M:%S %Y %Z" "$endDateRaw" "+%s" 2>/dev/null)
                fi
             else
                # Linux
                timestampScadenza=$(date -d "$endDateRaw" "+%s" 2>/dev/null)
             fi
             
             if [ -n "$timestampScadenza" ]; then
                # Usa il timestamp direttamente per i calcoli
                dataScadenza="$timestampScadenza"
             fi
          fi
         
         if [ -n "$dataScadenza" ]; then
            # dataScadenza è già un timestamp Unix
            local timestampScadenza="$dataScadenza"
            local giorniRimanenti=$(( (timestampScadenza - oggi) / 86400 ))
            
            # Converti timestamp in data leggibile per il display
            local dataLeggibile
            if [[ "$OSTYPE" == "darwin"* ]]; then
               dataLeggibile=$(date -j -f "%s" "$timestampScadenza" "+%d/%m/%Y" 2>/dev/null || echo "N/A")
            else
               dataLeggibile=$(date -d "@$timestampScadenza" "+%d/%m/%Y" 2>/dev/null || echo "N/A")
            fi
            
            if [ $giorniRimanenti -lt 0 ]; then
               scaduti+=("$nomeCert:$giorniRimanenti:$dataLeggibile")
            elif [ $giorniRimanenti -le $SOGLIA_CRITICA ]; then
               critici+=("$nomeCert:$giorniRimanenti:$dataLeggibile")
            elif [ $giorniRimanenti -le $SOGLIA_WARNING ]; then
               warning+=("$nomeCert:$giorniRimanenti:$dataLeggibile")
            else
               validi+=("$nomeCert:$giorniRimanenti:$dataLeggibile")
            fi
         fi
      fi
   done
   
   mostraRisultatiScadenze "${scaduti[@]}" "${critici[@]}" "${warning[@]}" "${validi[@]}"
}

mostraRisultatiScadenze() {
   local scaduti=("$@")
   local critici
   local warning
   local validi
   local messaggio="CONTROLLO SCADENZE CERTIFICATI\n\n"
   
   # Separa gli array (questo è un approccio semplificato)
   # In una implementazione più robusta, si potrebbero usare array associativi
   
   local totaleScaduti=0
   local totaleCritici=0
   local totaleWarning=0
   local totaleValidi=0
   
   # Conta e categorizza (implementazione semplificata)
   for item in "${scaduti[@]}"; do
      if [[ "$item" == *":"* ]]; then
         local nome=$(echo "$item" | cut -d':' -f1)
         local giorni=$(echo "$item" | cut -d':' -f2)
         
         if [ "$giorni" -lt 0 ]; then
            ((totaleScaduti++))
         elif [ "$giorni" -le $SOGLIA_CRITICA ]; then
            ((totaleCritici++))
         elif [ "$giorni" -le $SOGLIA_WARNING ]; then
            ((totaleWarning++))
         else
            ((totaleValidi++))
         fi
      fi
   done
   
   messaggio+="📊 RIEPILOGO:\n"
   messaggio+="🔴 Scaduti: $totaleScaduti\n"
   messaggio+="🟠 Critici (≤$SOGLIA_CRITICA giorni): $totaleCritici\n"
   messaggio+="🟡 Warning (≤$SOGLIA_WARNING giorni): $totaleWarning\n"
   messaggio+="🟢 Validi: $totaleValidi\n\n"
   
   if [ $totaleScaduti -gt 0 ] || [ $totaleCritici -gt 0 ]; then
      messaggio+="⚠️  ATTENZIONE: Alcuni certificati richiedono attenzione immediata!\n"
   fi
   
   dialog --clear --backtitle "$BACKTITLE" --title "CONTROLLO SCADENZE" \
          --msgbox "$messaggio" 0 0
   
   # Invia notifica se ci sono problemi
   if [ $totaleScaduti -gt 0 ] || [ $totaleCritici -gt 0 ]; then
      inviaNotifica "$totaleScaduti" "$totaleCritici"
   fi
}

dashboardCertificati() {
   local certificati=()
   local options=()
   
   # Trova tutti i certificati (compatibile con bash 3.x)
   while IFS= read -r -d '' cert; do
      certificati+=("$cert")
   done < <(find "$PATHCERTIFICATI" -name "cert.pem" -type f -print0 2>/dev/null)
   
   if [ ${#certificati[@]} -eq 0 ]; then
      dialog --clear --backtitle "$BACKTITLE" --title "DASHBOARD CERTIFICATI" \
             --msgbox "Nessun certificato trovato in $PATHCERTIFICATI" 0 0
      return 1
   fi
   
   local oggi=$(date +%s)
   
   for cert in "${certificati[@]}"; do
      if [ -f "$cert" ]; then
         local nomeCert=$(basename "$(dirname "$cert")")
         local dataScadenza
         local stato="❓"
         local giorniRimanenti="N/A"
         
         # Estrai data di scadenza usando openssl
          local endDateRaw
          endDateRaw=$(openssl x509 -in "$cert" -noout -enddate 2>/dev/null | cut -d= -f2)
          
          if [ -n "$endDateRaw" ]; then
             # Converti direttamente in timestamp Unix per macOS/Linux
             local timestampScadenza
             if [[ "$OSTYPE" == "darwin"* ]]; then
                # macOS: usa gdate se disponibile, altrimenti parsing manuale
                if command -v gdate >/dev/null 2>&1; then
                   timestampScadenza=$(gdate -d "$endDateRaw" "+%s" 2>/dev/null)
                else
                   # Parsing manuale per macOS
                   timestampScadenza=$(date -j -f "%b %d %H:%M:%S %Y %Z" "$endDateRaw" "+%s" 2>/dev/null)
                fi
             else
                # Linux
                timestampScadenza=$(date -d "$endDateRaw" "+%s" 2>/dev/null)
             fi
             
             if [ -n "$timestampScadenza" ]; then
                # Usa il timestamp direttamente
                dataScadenza="$timestampScadenza"
             fi
          fi
         
         if [ -n "$dataScadenza" ]; then
            # dataScadenza è già un timestamp Unix
            local timestampScadenza="$dataScadenza"
            giorniRimanenti=$(( (timestampScadenza - oggi) / 86400 ))
            
            if [ $giorniRimanenti -lt 0 ]; then
               stato="🔴 SCADUTO"
            elif [ $giorniRimanenti -le $SOGLIA_CRITICA ]; then
               stato="🟠 CRITICO"
            elif [ $giorniRimanenti -le $SOGLIA_WARNING ]; then
               stato="🟡 WARNING"
            else
               stato="🟢 VALIDO"
            fi
         fi
         
         local dataFormattata
         if [ -n "$dataScadenza" ]; then
            if [[ "$OSTYPE" == "darwin"* ]]; then
               dataFormattata=$(date -j -f "%s" "$dataScadenza" "+%d/%m/%Y" 2>/dev/null || echo "N/A")
            else
               dataFormattata=$(date -d "@$dataScadenza" "+%d/%m/%Y" 2>/dev/null || echo "N/A")
            fi
         else
            dataFormattata="N/A"
         fi
         
         options+=("$nomeCert" "$stato | $giorniRimanenti giorni | Scade: $dataFormattata")
      fi
   done
   
   if [ ${#options[@]} -gt 0 ]; then
      cmd=(dialog --keep-tite --no-tags --ok-label "Dettagli" --cancel-label "Chiudi" \
                  --backtitle "$BACKTITLE" --menu "DASHBOARD CERTIFICATI" 0 0 16)
      
      scelta=$("${cmd[@]}" "${options[@]}" 2>&1 >/dev/tty)
      
      if [ $? -eq 0 ] && [ -n "$scelta" ]; then
         # Mostra dettagli del certificato selezionato
         local certPath="$PATHCERTIFICATI/$scelta/cert.pem"
         if [ -f "$certPath" ]; then
            local dettagli
            dettagli=$(step certificate inspect "$certPath" 2>/dev/null)
            dialog --clear --backtitle "$BACKTITLE" --title "DETTAGLI: $scelta" \
                   --msgbox "$dettagli" 0 0
         fi
      fi
   fi
}

inviaNotifica() {
   local scaduti=$1
   local critici=$2
   local messaggio="MyCert Alert: "
   
   if [ "$scaduti" -gt 0 ]; then
      messaggio+="$scaduti certificati scaduti! "
   fi
   
   if [ "$critici" -gt 0 ]; then
      messaggio+="$critici certificati in scadenza critica!"
   fi
   
   # Notifica desktop per macOS
   if command -v osascript >/dev/null 2>&1; then
      osascript -e "display notification \"$messaggio\" with title \"MyCert - Controllo Certificati\""
   # Notifica desktop per Linux
   elif command -v notify-send >/dev/null 2>&1; then
      notify-send "MyCert - Controllo Certificati" "$messaggio"
   fi
   
   # Log del messaggio
   echo "$(date): $messaggio" >> "$PATHCERTIFICATI/mycert.log"
}

configuracron() {
   local cronJob="0 9 * * * $PWD/certificati.sh -s >/dev/null 2>&1"
   local cronFile="/tmp/mycert_cron.tmp"
   
   dialog --clear --backtitle "$BACKTITLE" --title "CONFIGURAZIONE CONTROLLO AUTOMATICO" \
          --yesno "Vuoi configurare un controllo automatico giornaliero delle scadenze?\n\nIl controllo verrà eseguito ogni giorno alle 9:00\ncon notifiche desktop per certificati in scadenza.\n\nJob cron: $cronJob" 0 0
   
   risposta=$?
   case $risposta in
      0)
         # Aggiungi job cron
         crontab -l 2>/dev/null > "$cronFile"
         
         # Rimuovi eventuali job esistenti per mycert
         grep -v "certificati.sh" "$cronFile" > "${cronFile}.clean" 2>/dev/null
         mv "${cronFile}.clean" "$cronFile" 2>/dev/null
         
         # Aggiungi nuovo job
         echo "$cronJob" >> "$cronFile"
         
         if crontab "$cronFile" 2>/dev/null; then
            dialog --clear --backtitle "$BACKTITLE" --msgbox "✅ Controllo automatico configurato con successo!\n\nIl sistema controllerà le scadenze ogni giorno alle 9:00\ne invierà notifiche per certificati in scadenza.\n\nPer disabilitare: crontab -e" 0 0
            
            # Log della configurazione
            echo "$(date): Controllo automatico cron configurato" >> "$PATHCERTIFICATI/mycert.log"
         else
            dialog --clear --backtitle "$BACKTITLE" --msgbox "❌ Errore durante la configurazione del cron job.\n\nVerifica i permessi e riprova." 0 0
         fi
         
         rm -f "$cronFile" 2>/dev/null
      ;;
      1|255)
         # Mostra come configurare manualmente
         dialog --clear --backtitle "$BACKTITLE" --title "CONFIGURAZIONE MANUALE" \
                --msgbox "Per configurare manualmente il controllo automatico:\n\n1. Esegui: crontab -e\n\n2. Aggiungi questa riga:\n   $cronJob\n\n3. Salva e esci\n\nAlternativamente puoi eseguire manualmente:\n   $PWD/certificati.sh -s" 0 0
      ;;
   esac
}

rigeneraCertificatiScaduti() {
   local oggi=$(date +%s)
   local scaduti=()
   local rigenerati=0
   local errori=0
   
   echo "🔄 Ricerca certificati scaduti..."
   echo "═══════════════════════════════════════"
   
   # Trova tutti i certificati (compatibile con bash 3.x)
   while IFS= read -r -d '' cert; do
      if [ -f "$cert" ]; then
         local nomeCert
         nomeCert=$(basename "$(dirname "$cert")")
         
         # Estrai data di scadenza usando openssl
         local endDateRaw
         endDateRaw=$(openssl x509 -in "$cert" -noout -enddate 2>/dev/null | cut -d= -f2)
         
         if [ -n "$endDateRaw" ]; then
            # Converti direttamente in timestamp Unix per macOS/Linux
            local timestampScadenza
            if [[ "$OSTYPE" == "darwin"* ]]; then
               # macOS: usa gdate se disponibile, altrimenti parsing manuale
               if command -v gdate >/dev/null 2>&1; then
                  timestampScadenza=$(gdate -d "$endDateRaw" "+%s" 2>/dev/null)
               else
                  # Parsing manuale per macOS
                  timestampScadenza=$(date -j -f "%b %d %H:%M:%S %Y %Z" "$endDateRaw" "+%s" 2>/dev/null)
               fi
            else
               # Linux
               timestampScadenza=$(date -d "$endDateRaw" "+%s" 2>/dev/null)
            fi
            
            if [ -n "$timestampScadenza" ]; then
               local giorniRimanenti=$(( (timestampScadenza - oggi) / 86400 ))
               
               if [ $giorniRimanenti -lt 0 ]; then
                  scaduti+=("$nomeCert")
                  echo "🔴 SCADUTO: $nomeCert ($giorniRimanenti giorni)"
               fi
            fi
         fi
      fi
   done < <(find "$PATHCERTIFICATI" -name "cert.pem" -type f -print0 2>/dev/null)
   
   if [ ${#scaduti[@]} -eq 0 ]; then
      echo "✅ Nessun certificato scaduto trovato!"
      return 0
   fi
   
   echo ""
   echo "📋 Trovati ${#scaduti[@]} certificati scaduti"
   echo "═══════════════════════════════════════"
   
   # Chiedi conferma per la rigenerazione
   echo "⚠️  ATTENZIONE: Questa operazione rigenererà TUTTI i certificati scaduti."
   echo "📁 I certificati esistenti verranno sostituiti."
   echo ""
   read -p "🤔 Vuoi procedere con la rigenerazione? (s/N): " conferma
   
   if [[ "$conferma" != "s" && "$conferma" != "S" ]]; then
      echo "❌ Operazione annullata dall'utente"
      return 1
   fi
   
   echo ""
   echo "🚀 Avvio rigenerazione certificati..."
   echo "═══════════════════════════════════════"
   
   # Rigenera ogni certificato scaduto
   for nomeCert in "${scaduti[@]}"; do
      echo "🔄 Rigenerando: $nomeCert"
      
      # Backup del certificato esistente
      local certDir="$PATHCERTIFICATI/$nomeCert"
      local backupDir="$certDir/backup_$(date +%Y%m%d_%H%M%S)"
      
      if [ -d "$certDir" ]; then
         mkdir -p "$backupDir"
         cp "$certDir"/*.pem "$backupDir/" 2>/dev/null
         echo "  📦 Backup salvato in: $backupDir"
      fi
      
      # Rigenera il certificato usando step
      if step ca certificate "$nomeCert" "$certDir/cert.pem" "$certDir/key.pem" --force 2>/dev/null; then
         echo "  ✅ $nomeCert rigenerato con successo"
         ((rigenerati++))
         
         # Log dell'operazione
         echo "$(date '+%Y-%m-%d %H:%M:%S'): Certificato $nomeCert rigenerato automaticamente" >> "$PATHCERTIFICATI/mycert.log"
      else
         echo "  ❌ Errore nella rigenerazione di $nomeCert"
         ((errori++))
         
         # Log dell'errore
         echo "$(date '+%Y-%m-%d %H:%M:%S'): ERRORE rigenerazione certificato $nomeCert" >> "$PATHCERTIFICATI/mycert.log"
      fi
      
      echo ""
   done
   
   echo "📊 RIEPILOGO RIGENERAZIONE"
   echo "═══════════════════════════════════════"
   echo "✅ Certificati rigenerati: $rigenerati"
   echo "❌ Errori: $errori"
   echo "📁 Log salvato in: $PATHCERTIFICATI/mycert.log"
   
   if [ $rigenerati -gt 0 ]; then
      echo ""
      echo "🎉 Rigenerazione completata!"
      echo "💡 Ricorda di riavviare i servizi che utilizzano questi certificati"
   fi
}

backupCertificati() {
   local backupDir="$PATHCERTIFICATI/backup_completo_$(date +%Y%m%d_%H%M%S)"
   local certificati=()
   
   # Trova tutti i certificati (compatibile con bash 3.x)
   while IFS= read -r -d '' cert; do
      certificati+=("$cert")
   done < <(find "$PATHCERTIFICATI" -name "cert.pem" -type f -print0 2>/dev/null)
   
   if [ ${#certificati[@]} -eq 0 ]; then
      dialog --clear --backtitle "$BACKTITLE" --title "BACKUP CERTIFICATI" \
             --msgbox "Nessun certificato trovato da salvare." 0 0
      return 1
   fi
   
   dialog --clear --backtitle "$BACKTITLE" --title "CONFERMA BACKUP" \
          --yesno "Creare un backup completo di tutti i certificati?\n\nDestinazione: $backupDir\n\nCertificati trovati: ${#certificati[@]}" 0 0
   
   if [ $? -eq 0 ]; then
      mkdir -p "$backupDir"
      
      # Copia tutti i certificati mantenendo la struttura
      if cp -r "$PATHCERTIFICATI"/* "$backupDir/" 2>/dev/null; then
         # Rimuovi il backup dalla copia per evitare ricorsione
         rm -rf "$backupDir"/backup_* 2>/dev/null
         
         # Crea un file di informazioni
         cat > "$backupDir/backup_info.txt" << EOF
Backup MyCert creato il: $(date)
Numero certificati: ${#certificati[@]}
Directory originale: $PATHCERTIFICATI
Versione MyCert: 2.0.0

Per ripristinare:
1. Ferma tutti i servizi che usano i certificati
2. Copia il contenuto di questo backup in $PATHCERTIFICATI
3. Riavvia i servizi

EOF
         
         dialog --clear --backtitle "$BACKTITLE" --msgbox "✅ Backup completato con successo!\n\nPercorso: $backupDir\n\nCertificati salvati: ${#certificati[@]}\n\nConsulta backup_info.txt per istruzioni di ripristino." 0 0
         
         # Log del backup
         echo "$(date): Backup completo creato in $backupDir (${#certificati[@]} certificati)" >> "$PATHCERTIFICATI/mycert.log"
      else
         dialog --clear --backtitle "$BACKTITLE" --msgbox "❌ Errore durante la creazione del backup!" 0 0
      fi
   fi
}
menu() {
 SCELTA=$(dialog --backtitle "${BACKTITLE}" --menu "🔐 MyCert v2.0.0 - Gestione Certificati SSL" 0 0 0 \
   1 "📝 Nuovo certificato"\
   2 "🔍 Verifica certificato"\
   3 "🔄 Rinnova certificato"\
   4 "🗑️  Elimina certificato"\
   5 "⏰ Controllo scadenze"\
   6 "📊 Dashboard certificati"\
   7 "🔧 Controllo automatico (cron)"\
   10 "🔄 Rigenera certificati scaduti"\
   9 "💾 Backup certificati"\
   8 "ℹ️  Informazioni"\
   0 "🚪 Esci"\
   3>&1 1>&2 2>&3 3>&-); clear
   case $SCELTA in
      1)
         nuovoCertificato
      ;;
      2)
         verificaCertificato
      ;;
      3)
         rinnovaCertificato
      ;;
      4)
         eliminaCertificato
      ;;
      5)
         controllaScadenze
      ;;
      6)
         dashboardCertificati
      ;;
      7)
          configuraCron
       ;;
       10)
          rigeneraCertificatiScaduti
       ;;
       9)
          backupCertificati
       ;;
       8)
          informazioni
       ;;
       0)
          clear
          dialog --clear --backtitle "$BACKTITLE" --msgbox "🎉 Arrivederci!\n\n📡 73 de IZ0BEC\n💻 HAPPY CODING!" 0 0 
          exit 0
       ;;
   esac
}
# Controllo parametri
if [ $(which step) ]; then
      if [ -d $"$PATHCERTIFICATI" ]; then 
         clear
         echo "OK"
      else 
         dialog --clear --title "la directoy ${PATHCERTIFICATI} non esiste" --yesno "la creo"   0 0 && mkdir -p "${PATHCERTIFICATI}" || exit 1
      fi
      # Inizio script
      ESCI=0
      # Controllo parametri
      if [   -n "$1"  ]; then
         case $1 in
            
            -v) # < nome certificato > verifico un certificato
                  if [ -n "$2" ]; then
                     certPath="${PATHCERTIFICATI}/$2/cert.pem"
                     if [ -f "$certPath" ]; then
                        echo "📋 Dettagli certificato: $2"
                        echo "═══════════════════════════════════════"
                        step certificate inspect "$certPath"
                     else
                        echo "❌ Certificato '$2' non trovato in $PATHCERTIFICATI"
                        exit 1
                     fi
                  else
                     verificaCertificato
                  fi
            ;;
            
            -V) # Verifico il certificato per localhost
                  if [ -f  "${PATHCERTIFICATI}/localhost/cert.pem" ]; then
                     echo "📋 Certificato localhost:"
                     echo "═══════════════════════════════════════"
                     step certificate inspect "${PATHCERTIFICATI}/localhost/cert.pem"
                  else
                     echo "❌ Non esiste nessun certificato per localhost"
                     exit 1
                  fi
            ;;
            
            -s) # Controllo scadenze
                  echo "⏰ Controllo scadenze certificati..."
                  echo "═══════════════════════════════════════"
                  controllaScadenze
            ;;
            
            -b) # Dashboard certificati
                  echo "📊 Dashboard certificati:"
                  echo "═══════════════════════════════════════"
                  dashboardCertificati
            ;;
            
            -r) # Rigenera certificati scaduti
                  echo "🔄 Rigenerazione certificati scaduti..."
                  echo "═══════════════════════════════════════"
                  rigeneraCertificatiScaduti
            ;;
            
            -d) # Genero un Certificato con parametri di default (localhost)
                  echo "🚧 Funzionalità in sviluppo..."
                  echo "Usa l'opzione -n per creare un nuovo certificato"
            ;;
            
            -h) #Help
                  echo "🔐 MyCert v2.0.0 - Gestione Certificati SSL"
                  echo "═══════════════════════════════════════════════"
                  echo "$USAGE"
                  echo ""
                  echo "📋 Esempi d'uso:"
                  echo "  $0 -n                    # Nuovo certificato (interattivo)"
                  echo "  $0 -s                    # Controllo scadenze"
                  echo "  $0 -b                    # Dashboard certificati"
                  echo "  $0 -r                    # Rigenera certificati scaduti"
                  echo "  $0 -v example.com        # Verifica certificato specifico"
                  echo "  $0 -V                    # Verifica certificato localhost"
                  echo ""
                  echo "📡 73 de IZ0BEC - https://wiki.iz0bec.info"
                  exit 0
            ;;
            
            -n) # Nuovo certificato
               nuovoCertificato
            ;;

            *) # Parametro non riconosciuto
               echo "❌ Parametro '$1' non riconosciuto"
               echo "💡 Usa '$0 -h' per vedere l'aiuto"
               exit 1
            ;;
         esac
      else # non ci sono paremeti da processare
         while [  $ESCI ] 
         do
            menu
         done   
      fi
else  # step non è installato 
   dialog --clear --backtitle "$BACKTITLE" --title "AVVISO" --msgbox "Nel sistema non è installato step
                                                                      si consiglia di installarlo seguendo le isturzioni che trovate su:
                                                                      https://wiki.iz0bec.info
                                                                      A Presto" 0 0
   clear                                                                      
fi



