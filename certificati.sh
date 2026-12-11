#!/usr/bin/env bash
# -*- coding: utf-8 -*-
#
# certificati.sh — MyCert
# @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)
# @Link   : https://www.iz0bec.info
# @Date   : 22/9/2023 — v3.2.0 11/12/2026
# @Descrizione : gestione certificati SSL con SmallStep CA (interfaccia gum)
# @Dipendenze : step (obbligatoria), gum (interfaccia), openssl
#
# Compatibile con bash 3.2 (macOS). Nessun eval: i comandi step sono
# costruiti come array, i nomi inseriti dall'utente non vengono mai eseguiti.

set -o pipefail

VERSIONE="3.2.0"

# ------------------------------------------------------------------ configurazione
# Precedenza: variabili d'ambiente MYCERT_* > file di configurazione > default.
# Il file è condiviso con l'applicazione desktop (formato CHIAVE=valore).

MYCERT_CONFIG="${MYCERT_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/mycert/config}"

CFG_CERTS_DIR="" CFG_PASSWORD_FILE="" CFG_PROVISIONER="" CFG_DOMINIO=""
CFG_SOGLIA_CRITICA="" CFG_SOGLIA_WARNING=""

leggiConfig() {
   [ -f "$MYCERT_CONFIG" ] || return 0
   local k v
   while IFS='=' read -r k v || [ -n "$k" ]; do
      case $k in ''|\#*) continue ;; esac
      v=${v%$'\r'}; v=${v#\"}; v=${v%\"}
      case $v in \~/*) v="$HOME/${v#\~/}" ;; esac
      case $k in
         CERTS_DIR)      CFG_CERTS_DIR=$v ;;
         PASSWORD_FILE)  CFG_PASSWORD_FILE=$v ;;
         PROVISIONER)    CFG_PROVISIONER=$v ;;
         DOMINIO)        CFG_DOMINIO=$v ;;
         SOGLIA_CRITICA) CFG_SOGLIA_CRITICA=$v ;;
         SOGLIA_WARNING) CFG_SOGLIA_WARNING=$v ;;
      esac
   done <"$MYCERT_CONFIG"
}
leggiConfig

PATHCERTIFICATI="${MYCERT_CERTS_DIR:-${CFG_CERTS_DIR:-$HOME/sviluppo/mycert/certs}}"
CA_PASSWORD_FILE="${MYCERT_PASSWORD_FILE:-${CFG_PASSWORD_FILE:-$HOME/.step/ca-password.txt}}"
PROVISIONER="${MYCERT_PROVISIONER:-$CFG_PROVISIONER}"   # vuoto = rilevamento automatico
# Configurazione di step (scritta da `step ca bootstrap`): $STEPPATH o ~/.step, con il context attivo
stepPath() {
   local base="${STEPPATH:-$HOME/.step}" ctx=""
   if [ -f "$base/current-context.json" ]; then
      ctx=$(sed -n 's/.*"context"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$base/current-context.json" | head -n 1)
   fi
   if [ -n "$ctx" ]; then printf '%s/authorities/%s\n' "$base" "$ctx"; else printf '%s\n' "$base"; fi
}
STEP_DEFAULTS="$(stepPath)/config/defaults.json"
campoStep() {
   [ -f "$STEP_DEFAULTS" ] || return 0
   sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$STEP_DEFAULTS" | head -n 1
}
leggiCA() {
   CA_URL=$(campoStep ca-url)
   CA_FINGERPRINT=$(campoStep fingerprint)
   CA_ROOT=$(campoStep root)
}
leggiCA

# https://ca.esempio.lan:9000 -> esempio.lan (niente per IP o nomi senza punto)
dominioDaUrl() {
   local h=${1#*://} resto
   h=${h%%/*}; h=${h%%\?*}; h=${h##*@}
   case $h in \[*|'') return 0 ;; esac
   h=${h%%:*}; h=${h%.}
   h=$(printf '%s' "$h" | tr '[:upper:]' '[:lower:]')
   case $h in *.*) ;; *) return 0 ;; esac
   [[ $h =~ ^[0-9.]+$ ]] && return 0
   resto=${h#*.}
   case $resto in *.*) printf '%s\n' "$resto" ;; *) printf '%s\n' "$h" ;; esac
}
# DOMINIO vuoto = ricavato dall'URL della CA
DOMINIO_DEFAULT="${MYCERT_DOMINIO:-${CFG_DOMINIO:-$(dominioDaUrl "$CA_URL")}}"
SOGLIA_CRITICA="${MYCERT_SOGLIA_CRITICA:-${CFG_SOGLIA_CRITICA:-7}}"
SOGLIA_WARNING="${MYCERT_SOGLIA_WARNING:-${CFG_SOGLIA_WARNING:-30}}"

SCRIPT_TEMPLATE_NAME="rigenera-certificato.sh"
LOGFILE="$PATHCERTIFICATI/mycert.log"
CARTELLA_ELIMINATI="_eliminati"
CARTELLA_ESPORTATI="esportati"   # dentro la cartella di ogni certificato
CARTELLA_CA="_ca"               # certificati della CA esportati, dentro CERTS_DIR

# Percorso reale dello script (segue i symlink): serve per il job cron
risolviScript() {
   local src="${BASH_SOURCE[0]}" dir
   while [ -L "$src" ]; do
      dir=$(cd -P "$(dirname "$src")" && pwd)
      src=$(readlink "$src")
      case $src in /*) ;; *) src="$dir/$src" ;; esac
   done
   printf '%s/%s\n' "$(cd -P "$(dirname "$src")" && pwd)" "$(basename "$src")"
}
SCRIPT_PATH=$(risolviScript)

if [ -n "${MYCERT_DOMINIO:-}${CFG_DOMINIO}" ]; then
   DOMINIO_HELP=$DOMINIO_DEFAULT
else
   DOMINIO_HELP="(automatico dall'URL della CA: ${DOMINIO_DEFAULT:-nessuno})"
fi
USAGE="
   uso: $(basename "$0") [opzione]

   (nessuna)            menu interattivo
   -n [nome [san ...]]  nuovo certificato (senza nome: guidato)
   -d                   certificato di default per localhost
   -v [nome]            verifica un certificato (senza nome: scelta da elenco)
   -V                   verifica il certificato localhost
   -R <nome>            rinnova un certificato (se scaduto lo rigenera)
   -r                   rigenera tutti i certificati scaduti
   -s                   controllo scadenze (senza terminale: solo testo + notifica, per cron)
   -b                   dashboard certificati
   -l                   elenco certificati con scadenza (testo)
   -e [nome]            esporta un certificato in PEM, DER, PKCS#7 e PKCS#12 (cartella esportati/)
   -E                   esporta root e intermedia della CA (cartella $CARTELLA_CA/)
   -c                   configura la CA (step ca bootstrap)
   -h                   questo aiuto

   CA: ${CA_URL:-(non configurata: usa -c)}
     letta da $STEP_DEFAULTS

   Configurazione: $MYCERT_CONFIG
     CERTS_DIR=$PATHCERTIFICATI
     PASSWORD_FILE=$CA_PASSWORD_FILE
     PROVISIONER=${PROVISIONER:-(automatico)}
     DOMINIO=$DOMINIO_HELP   (aggiunto ai nomi senza punto)
     SOGLIA_CRITICA=$SOGLIA_CRITICA  SOGLIA_WARNING=$SOGLIA_WARNING (giorni)
   Ogni chiave si può forzare con la variabile d'ambiente MYCERT_<CHIAVE>.
"

# ------------------------------------------------------------------ interfaccia (gum)
# I prompt vanno su stderr/tty, lo stdout contiene solo la risposta.
# Senza gum (o senza terminale) si usano i comandi interni di bash.

if [ -z "${NO_GUM:-}" ] && command -v gum >/dev/null 2>&1 && [ -t 0 ] && [ -t 2 ]; then
   USA_GUM=1
else
   USA_GUM=""
fi
INTERATTIVO=""
[ -t 0 ] && INTERATTIVO=1

COLORE=212

titolo() {
   if [ -n "$USA_GUM" ]; then
      clear >&2
      gum style --border rounded --padding "0 2" --border-foreground "$COLORE" --bold \
         "🔐 MyCert v${VERSIONE}" "$1" >&2
   else
      printf '\n═══ 🔐 MyCert v%s — %s ═══\n' "$VERSIONE" "$1" >&2
   fi
}

# messaggio "titolo" "testo (accetta \n)"
messaggio() {
   local testo
   testo=$(printf '%b' "$2")
   if [ -n "$USA_GUM" ]; then
      gum style --border rounded --padding "1 2" --border-foreground "$COLORE" \
         "$(gum style --bold "$1")" "" "$testo" >&2
   else
      printf '\n[%s]\n%s\n' "$1" "$testo" >&2
   fi
   pausa
}

info()   { printf '  %s\n' "$*" >&2; }
errore() { printf '  ❌ %s\n' "$*" >&2; }

pausa() {
   [ -n "$INTERATTIVO" ] || return 0
   read -r -p "  ⏎ premi invio per continuare..." _ </dev/tty
}

# scegli "intestazione" opzione... -> opzione scelta
# Le opzioni possono essere "etichetta<TAB>valore": viene stampato il valore.
scegli() {
   local header=$1; shift
   [ $# -gt 0 ] || return 1
   if [ -n "$USA_GUM" ]; then
      gum choose --height 20 --header "$header" --label-delimiter=$'\t' "$@"
      return
   fi
   local etichette=() o
   for o in "$@"; do etichette+=("${o%%$'\t'*}"); done
   local PS3="  $header "
   select o in "${etichette[@]}"; do
      if [ -n "$o" ]; then
         o=${!REPLY}
         printf '%s\n' "${o#*$'\t'}"
         return 0
      fi
      info "Opzione non valida."
   done
   return 1
}

# chiedi "domanda" ["placeholder"] ["valore iniziale"]
chiedi() {
   if [ -n "$USA_GUM" ]; then
      gum input --header "$1" --placeholder "${2:-}" --value "${3:-}"
      return
   fi
   local r
   read -r -p "  $1 " r || return 1
   printf '%s\n' "${r:-${3:-}}"
}

chiediPassword() {
   if [ -n "$USA_GUM" ]; then
      gum input --password --header "$1"
      return
   fi
   local r
   read -r -s -p "  $1 " r || return 1
   echo >&2
   printf '%s\n' "$r"
}

# conferma "domanda" -> 0 = sì
conferma() {
   if [ -n "$USA_GUM" ]; then
      gum confirm --affirmative "Sì" --negative "No" "$(printf '%b' "$1")"
      return
   fi
   [ -n "$INTERATTIVO" ] || return 1
   local r
   read -r -p "  $(printf '%b' "$1") [s/N] " r || return 1
   case $r in s|S|si|SI|Si|sì|y|Y) return 0 ;; *) return 1 ;; esac
}

# mostra testo da stdin in un pager
mostraTesto() {
   if [ -n "$USA_GUM" ]; then
      gum pager
   else
      cat >&2
      pausa
   fi
}

# ------------------------------------------------------------------ utilità

NOME_RE='^(\*\.)?[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$'
SAN_RE='^[A-Za-z0-9*.:@_-]+$'

logga() {
   mkdir -p "$PATHCERTIFICATI" 2>/dev/null
   printf '%s: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOGFILE"
}

normalizzaNome() {
   case $1 in
      *.*|localhost) printf '%s\n' "$1" ;;
      *) [ -n "$DOMINIO_DEFAULT" ] || { printf '%s\n' "$1"; return 0; }
         printf '%s.%s\n' "$1" "$DOMINIO_DEFAULT" ;;
   esac
}
# Cartella di un certificato: nome così com'è, altrimenti con il dominio di default
risolviNome() {
   if [ -f "$PATHCERTIFICATI/$1/cert.pem" ]; then printf '%s\n' "$1"; else normalizzaNome "$1"; fi
}

nomeValido() {
   [[ $1 =~ $NOME_RE ]] || return 1
   case $1 in *..*) return 1 ;; esac
   return 0
}

# Nomi (cartelle) dei certificati presenti, uno per riga
elencoNomi() {
   local f n
   for f in "$PATHCERTIFICATI"/*/cert.pem; do
      [ -f "$f" ] || continue
      n=$(basename "$(dirname "$f")")
      case $n in backup*|"$CARTELLA_ELIMINATI"|"$CARTELLA_CA") continue ;; esac
      printf '%s\n' "$n"
   done
}

# Common Name del certificato
certCN() {
   openssl x509 -in "$1" -noout -subject -nameopt RFC2253 2>/dev/null |
      sed 's/^subject= *//' | tr ',' '\n' | sed -n 's/^CN=//p' | head -1
}

# SAN del certificato, uno per riga (senza prefissi DNS:/IP Address:)
certSANs() {
   openssl x509 -in "$1" -noout -text 2>/dev/null |
      grep -A1 'Subject Alternative Name' | tail -n +2 | tr ',' '\n' |
      sed 's/^[[:space:]]*//; s/^DNS://; s/^IP Address://; s/^email://; s/^URI://' |
      grep -v '^$'
}

# Scadenza come timestamp Unix (macOS e Linux)
certScadenzaEpoch() {
   local raw
   raw=$(openssl x509 -in "$1" -noout -enddate 2>/dev/null | cut -d= -f2)
   [ -n "$raw" ] || return 1
   LC_ALL=C date -u -d "$raw" +%s 2>/dev/null ||
      LC_ALL=C date -j -u -f "%b %e %H:%M:%S %Y %Z" "$raw" +%s 2>/dev/null ||
      LC_ALL=C date -j -u -f "%b %d %H:%M:%S %Y %Z" "$raw" +%s 2>/dev/null
}

formattaData() {
   date -d "@$1" '+%d/%m/%Y' 2>/dev/null || date -j -f %s "$1" '+%d/%m/%Y' 2>/dev/null
}

# giorniRimanenti <cert.pem>  -> numero (negativo se scaduto)
giorniRimanenti() {
   local fine
   fine=$(certScadenzaEpoch "$1") || return 1
   local diff=$(( fine - $(date +%s) ))
   # arrotonda per difetto: scaduto da poche ore = -1 (non 0)
   if [ "$diff" -lt 0 ]; then echo $(( (diff - 86399) / 86400 )); else echo $(( diff / 86400 )); fi
}

# statoDaGiorni <giorni> -> SCADUTO|CRITICO|WARNING|VALIDO
statoDaGiorni() {
   if [ -z "$1" ]; then echo "SCONOSCIUTO"
   elif [ "$1" -lt 0 ]; then echo "SCADUTO"
   elif [ "$1" -le "$SOGLIA_CRITICA" ]; then echo "CRITICO"
   elif [ "$1" -le "$SOGLIA_WARNING" ]; then echo "WARNING"
   else echo "VALIDO"
   fi
}

iconaStato() {
   case $1 in
      SCADUTO) echo "🔴" ;; CRITICO) echo "🟠" ;; WARNING) echo "🟡" ;; VALIDO) echo "🟢" ;; *) echo "❓" ;;
   esac
}

PROVISIONER_RILEVATO=""
getJWKProvisioner() {
   if [ -n "$PROVISIONER" ]; then echo "$PROVISIONER"; return; fi
   if [ -z "$PROVISIONER_RILEVATO" ]; then
      PROVISIONER_RILEVATO=$(step ca provisioner list 2>/dev/null |
         awk -F'"' '/"type":/ {t=$4} /"name":/ && t=="JWK" {print $4; exit}')
   fi
   echo "$PROVISIONER_RILEVATO"
}

checkPasswordCA() { [ -f "$CA_PASSWORD_FILE" ]; }

backupPem() {
   local dir=$1 b
   [ -f "$dir/cert.pem" ] || return 0
   b="$dir/backup_$(date +%Y%m%d_%H%M%S)"
   while [ -e "$b" ]; do b="${b}_1"; done
   mkdir -p "$b" && cp -p "$dir"/cert.pem "$dir"/key.pem "$b"/ 2>/dev/null
   info "📦 Backup: $b"
}

# ------------------------------------------------------------------ operazioni sui certificati

# emettiCertificato <nomeDir> <cn> <durata|""> [san ...]
# Emette in una cartella temporanea: il certificato esistente viene sostituito
# (con backup) solo se l'emissione riesce.
emettiCertificato() {
   local nomeDir=$1 cn=$2 durata=$3
   shift 3
   local dir="$PATHCERTIFICATI/$nomeDir" tmp prov s
   local args=("$cn") sans=()

   for s in "$@"; do
      [ -n "$s" ] || continue
      case " ${sans[*]} " in *" $s "*) continue ;; esac
      sans+=("$s")
   done
   # con SAN espliciti step non aggiunge il CN: lo aggiungo io
   if [ ${#sans[@]} -gt 0 ]; then
      case " ${sans[*]} " in *" $cn "*) ;; *) sans=("$cn" "${sans[@]}") ;; esac
   fi

   mkdir -p "$dir" || return 1
   tmp=$(mktemp -d "$dir/.nuovo.XXXXXX") || return 1
   args+=("$tmp/cert.pem" "$tmp/key.pem")
   for s in "${sans[@]}"; do args+=(--san "$s"); done
   prov=$(getJWKProvisioner)
   [ -n "$prov" ] && args+=(--provisioner "$prov")
   [ -n "$durata" ] && args+=(--not-after "$durata")
   checkPasswordCA && args+=(--password-file "$CA_PASSWORD_FILE")

   info "🔧 step ca certificate ${args[*]}"
   if step ca certificate "${args[@]}"; then
      backupPem "$dir"
      mv -f "$tmp/cert.pem" "$dir/cert.pem" && mv -f "$tmp/key.pem" "$dir/key.pem" &&
         chmod 600 "$dir/key.pem"
      rm -rf "$tmp"
      if [ ${#sans[@]} -gt 0 ]; then
         creaTemplateScript "$dir" "$cn" "${sans[@]}"
      else
         creaTemplateScript "$dir" "$cn"
      fi
      logga "Certificato '$nomeDir' emesso (CN=$cn)"
      info "✅ Certificato emesso: $dir"
      return 0
   fi
   rm -rf "$tmp"
   logga "ERRORE emissione certificato '$nomeDir'"
   errore "emissione fallita: il certificato esistente non è stato toccato"
   return 1
}

# rigeneraCertificato <nomeDir>: riemette con lo stesso CN e le stesse SAN
rigeneraCertificato() {
   local nomeDir=$1 cert="$PATHCERTIFICATI/$1/cert.pem" cn sans=() s
   [ -f "$cert" ] || { errore "nessun certificato per '$nomeDir'"; return 1; }
   cn=$(certCN "$cert")
   [ -n "$cn" ] || cn=$nomeDir
   while IFS= read -r s; do sans+=("$s"); done < <(certSANs "$cert")
   if [ ${#sans[@]} -gt 0 ]; then
      emettiCertificato "$nomeDir" "$cn" "" "${sans[@]}"
   else
      emettiCertificato "$nomeDir" "$cn" ""
   fi
}

# rinnovaCertificato <nomeDir>: step ca renew; se non possibile (scaduto) propone la rigenerazione
rinnovaCertificato() {
   local nomeDir=$1 dir="$PATHCERTIFICATI/$1" tmp
   [ -f "$dir/cert.pem" ] || { errore "nessun certificato per '$nomeDir'"; return 1; }
   tmp=$(mktemp -d "$dir/.rinnovo.XXXXXX") || return 1
   if step ca renew --force --out "$tmp/cert.pem" "$dir/cert.pem" "$dir/key.pem"; then
      backupPem "$dir"
      mv -f "$tmp/cert.pem" "$dir/cert.pem"
      rm -rf "$tmp"
      logga "Certificato '$nomeDir' rinnovato"
      info "✅ Rinnovato, scade il $(formattaData "$(certScadenzaEpoch "$dir/cert.pem")")"
      return 0
   fi
   rm -rf "$tmp"
   errore "rinnovo non riuscito (un certificato scaduto non si può rinnovare)"
   if conferma "Rigenero '$nomeDir' con gli stessi nomi?"; then
      rigeneraCertificato "$nomeDir"
   else
      return 1
   fi
}

# Script standalone per rigenerare il certificato dalla sua cartella
creaTemplateScript() {
   local certDir=$1 nomeCert=$2
   shift 2
   local scriptPath="$certDir/$SCRIPT_TEMPLATE_NAME" s
   {
      printf '#!/usr/bin/env bash\n'
      printf '# %s — generato da certificati.sh v%s il %s\n' "$SCRIPT_TEMPLATE_NAME" "$VERSIONE" "$(date '+%d/%m/%Y %H:%M')"
      printf '# Rigenera il certificato di questa cartella (con backup del precedente).\n'
      printf '# Uso: ./%s [rigenera|info|help] [argomenti extra per step]\n\n' "$SCRIPT_TEMPLATE_NAME"
      printf 'CERT_NAME=%q\n' "$nomeCert"
      printf 'SANS=('
      for s in "$@"; do printf ' %q' "$s"; done
      printf ' )\n'
      # shellcheck disable=SC2016  # scritto letterale nello script generato
      printf 'PASSWORD_FILE="${MYCERT_PASSWORD_FILE:-%s}"\n' "$CA_PASSWORD_FILE"
      # shellcheck disable=SC2016
      printf 'PROVISIONER="${MYCERT_PROVISIONER:-%s}"\n' "$(getJWKProvisioner)"
      cat <<'CORPO'

set -o pipefail
cd "$(dirname "$0")" || exit 1

rigenera() {
   local tmp s b
   local args=("$CERT_NAME")
   tmp=$(mktemp -d ./.nuovo.XXXXXX) || return 1
   args+=("$tmp/cert.pem" "$tmp/key.pem")
   for s in "${SANS[@]}"; do args+=(--san "$s"); done
   [ -n "$PROVISIONER" ] && args+=(--provisioner "$PROVISIONER")
   [ -f "$PASSWORD_FILE" ] && args+=(--password-file "$PASSWORD_FILE")
   echo "🔄 Rigenero $CERT_NAME"
   if step ca certificate "${args[@]}" "$@"; then
      if [ -f cert.pem ]; then
         b="backup_$(date +%Y%m%d_%H%M%S)"
         while [ -e "$b" ]; do b="${b}_1"; done
         mkdir -p "$b" && cp -p cert.pem key.pem "$b"/ 2>/dev/null && echo "📦 Backup: $b"
      fi
      mv -f "$tmp/cert.pem" cert.pem && mv -f "$tmp/key.pem" key.pem && chmod 600 key.pem
      rm -rf "$tmp"
      echo "$(date '+%Y-%m-%d %H:%M:%S'): Certificato $CERT_NAME rigenerato" >>../mycert.log
      echo "✅ Fatto"
   else
      rm -rf "$tmp"
      echo "$(date '+%Y-%m-%d %H:%M:%S'): ERRORE rigenerazione $CERT_NAME" >>../mycert.log
      echo "❌ Errore: il certificato esistente non è stato toccato"
      return 1
   fi
}

azione=${1:-rigenera}
[ $# -gt 0 ] && shift
case $azione in
   rigenera) rigenera "$@" ;;
   info)     echo "CN: $CERT_NAME"; echo "SAN: ${SANS[*]}"
             [ -f cert.pem ] && step certificate inspect --short cert.pem ;;
   help|-h)  echo "Uso: $0 [rigenera|info|help] [argomenti extra per step]" ;;
   *)        echo "❌ Parametro non riconosciuto: $azione"; exit 1 ;;
esac
CORPO
   } >"$scriptPath" && chmod +x "$scriptPath"
}

# ------------------------------------------------------------------ funzioni del menu

nuovoCertificato() {
   local nome cn san durata sans=()
   if [ -n "${1:-}" ]; then
      cn=$(normalizzaNome "$1"); shift
      sans=("$@")
   else
      titolo "📝 Nuovo certificato"
      if [ -n "$DOMINIO_DEFAULT" ]; then
         nome=$(chiedi "Nome del certificato (FQDN, o solo nome per .$DOMINIO_DEFAULT):" "app.$DOMINIO_DEFAULT") || return 1
      else
         nome=$(chiedi "Nome del certificato (FQDN):" "app.esempio.lan") || return 1
      fi
      [ -n "$nome" ] || return 0
      cn=$(normalizzaNome "$nome")
   fi
   nomeValido "$cn" || { errore "nome non valido: $cn"; pausa; return 1; }
   for san in "${sans[@]}"; do
      [[ $san =~ $SAN_RE ]] || { errore "SAN non valido: $san"; return 1; }
   done

   if [ -z "${nome:-}" ]; then
      titolo "📝 Nuovo certificato: $cn"
      if [ -f "$PATHCERTIFICATI/$cn/cert.pem" ]; then
         conferma "Esiste già un certificato per $cn.\nLo sostituisco? (verrà fatto un backup)" ||
            { errore "certificato esistente, non sostituito"; return 1; }
      fi
   else
      while conferma "Aggiungo un nome alternativo (SAN: nome o IP)?\nGià inseriti: ${sans[*]:-nessuno}"; do
         san=$(chiedi "Nome alternativo:" "www.$cn") || break
         [ -n "$san" ] || continue
         if [[ $san =~ $SAN_RE ]]; then sans+=("$san"); else errore "SAN non valido: $san"; fi
      done
      durata=$(chiedi "Durata (es. 720h, vuoto = default della CA):" "") || durata=""
      if [ -f "$PATHCERTIFICATI/$cn/cert.pem" ]; then
         conferma "Esiste già un certificato per $cn.\nLo sostituisco? (verrà fatto un backup)" || return 0
      fi
   fi

   if [ ${#sans[@]} -gt 0 ]; then
      emettiCertificato "$cn" "$cn" "${durata:-}" "${sans[@]}"
   else
      emettiCertificato "$cn" "$cn" "${durata:-}"
   fi
   local rc=$?
   [ -n "${nome:-}" ] && pausa
   return $rc
}

certificatoLocalhost() {
   titolo "📝 Certificato localhost"
   if [ -n "$DOMINIO_DEFAULT" ]; then
      emettiCertificato "localhost" "localhost" "" localhost "localhost.$DOMINIO_DEFAULT" 127.0.0.1
   else
      emettiCertificato "localhost" "localhost" "" localhost 127.0.0.1
   fi
}

# Elenco per la scelta: "nome  stato<TAB>nome"
opzioniCertificati() {
   local n g st
   while IFS= read -r n; do
      g=$(giorniRimanenti "$PATHCERTIFICATI/$n/cert.pem")
      st=$(statoDaGiorni "$g")
      printf '%s %-34s %s (%s gg)\t%s\n' "$(iconaStato "$st")" "$n" "$st" "${g:-?}" "$n"
   done < <(elencoNomi)
}

scegliCertificato() {
   local opzioni=() o
   while IFS= read -r o; do opzioni+=("$o"); done < <(opzioniCertificati)
   if [ ${#opzioni[@]} -eq 0 ]; then
      messaggio "AVVISO" "Non ci sono certificati in $PATHCERTIFICATI"
      return 1
   fi
   scegli "$1" "${opzioni[@]}"
}

verificaCertificato() {
   local nome=${1:-}
   if [ -z "$nome" ]; then
      titolo "🔍 Verifica certificato"
      nome=$(scegliCertificato "Certificato da verificare:") || return 0
   else
      nome=$(risolviNome "$nome")
   fi
   local cert="$PATHCERTIFICATI/$nome/cert.pem"
   [ -f "$cert" ] || { errore "certificato '$nome' non trovato in $PATHCERTIFICATI"; return 1; }
   if [ -n "$INTERATTIVO" ]; then
      step certificate inspect "$cert" | mostraTesto
   else
      step certificate inspect "$cert"
   fi
}

menuRinnova() {
   titolo "🔄 Rinnova certificato"
   local nome
   nome=$(scegliCertificato "Certificato da rinnovare:") || return 0
   conferma "Rinnovo il certificato '$nome'?\n(il precedente viene salvato in backup)" || return 0
   rinnovaCertificato "$nome"
   pausa
}

eliminaCertificato() {
   titolo "🗑️  Elimina certificato"
   local nome dest
   nome=$(scegliCertificato "Certificato da eliminare:") || return 0
   conferma "Elimino il certificato '$nome'?\n\nLa cartella viene spostata in $CARTELLA_ELIMINATI/ (recuperabile)." || return 0
   dest="$PATHCERTIFICATI/$CARTELLA_ELIMINATI/${nome}_$(date +%Y%m%d_%H%M%S)"
   if mkdir -p "$PATHCERTIFICATI/$CARTELLA_ELIMINATI" && mv "$PATHCERTIFICATI/$nome" "$dest"; then
      logga "Certificato '$nome' eliminato (spostato in $dest)"
      messaggio "ELIMINATO" "'$nome' spostato in:\n$dest"
   else
      messaggio "ERRORE" "Impossibile eliminare '$nome'"
   fi
}

# ------------------------------------------------------------------ esportazione
# Stessi file dell'app desktop (export.rs). PEM/DER/PKCS#7 con openssl,
# PKCS#12 con step (password in un file temporaneo, mai sulla riga di comando).

# pemCert <file> [da [a]]: blocchi CERTIFICATE numerati da 1 (a=0: fino alla fine)
pemCert() {
   awk -v da="${2:-1}" -v a="${3:-0}" '
      /-----BEGIN CERTIFICATE-----/ { n++; d = 1 }
      d && n >= da && (a == 0 || n <= a) { print }
      /-----END CERTIFICATE-----/ { d = 0 }' "$1"
}

ES_DIR="" ES_ELENCO=""
# esScrivi <file> <privato 0|1> <descrizione> <sorgente...>: concatena in $ES_DIR/<file>
# (niente pipe verso esScrivi: girerebbe in una subshell e ES_ELENCO andrebbe perso)
esScrivi() {
   local f="$ES_DIR/$1" privato=$2 descr=$3
   shift 3
   rm -f "$f"
   if [ "$privato" = 1 ]; then (umask 077 && cat "$@" >"$f"); else cat "$@" >"$f"; fi || return 1
   esElenca "$(basename "$f")" "$descr"
}

esElenca() { ES_ELENCO="$ES_ELENCO$(printf '%-28s %s' "$1" "$2")"$'\n'; }

esLeggimi() {
   printf '%b\n\n%s' "$1" "$ES_ELENCO" >"$ES_DIR/LEGGIMI.txt"
}

# esportaCertificato [nome]: <cartella>/esportati/
esportaCertificato() {
   local nome=${1:-}
   if [ -z "$nome" ]; then
      titolo "📤 Esporta certificato"
      nome=$(scegliCertificato "Certificato da esportare:") || return 0
   else
      nome=$(risolviNome "$nome")
   fi
   local dir="$PATHCERTIFICATI/$nome" n tmp pw="" pw2 p12=1 note="" f legacy
   if [ ! -f "$dir/cert.pem" ] || [ ! -f "$dir/key.pem" ]; then
      errore "certificato '$nome' non trovato in $PATHCERTIFICATI"; return 1
   fi
   command -v openssl >/dev/null 2>&1 || { errore "serve openssl"; return 1; }
   n=${nome//\*/wildcard}

   if [ -n "$INTERATTIVO" ]; then
      pw=$(chiediPassword "Password per .p12/.pfx (vuota = senza password):") || return 0
      if [ -n "$pw" ]; then
         pw2=$(chiediPassword "Ripeti la password:") || return 0
         [ "$pw" = "$pw2" ] || { errore "le password non coincidono"; return 1; }
      elif ! conferma "I file .p12/.pfx conterranno la chiave privata senza password.\nLi creo lo stesso?"; then
         p12=""
      fi
   else
      p12=""
      note="${note}⚠️  .p12/.pfx non creati: serve un terminale per la password\n"
   fi

   tmp=$(mktemp -d) || return 1
   ES_DIR="$dir/$CARTELLA_ESPORTATI" ES_ELENCO=""
   mkdir -p "$ES_DIR" || { rm -rf "$tmp"; return 1; }
   pemCert "$dir/cert.pem" 1 1 >"$tmp/foglia.pem"
   pemCert "$dir/cert.pem" 2 >"$tmp/catena.pem"
   cp "$tmp/catena.pem" "$tmp/ca.pem"
   if [ -f "$CA_ROOT" ]; then
      pemCert "$CA_ROOT" 1 1 >"$tmp/root.pem"
      case $(cat "$tmp/catena.pem") in
         *"$(cat "$tmp/root.pem")"*) ;;
         *) cat "$tmp/root.pem" >>"$tmp/ca.pem" ;;
      esac
   else
      note="${note}⚠️  root della CA non trovata: non inclusa in .p7b/.p12\n"
   fi
   cat "$tmp/foglia.pem" "$tmp/ca.pem" >"$tmp/tutti.pem"

   openssl x509 -in "$tmp/foglia.pem" -outform der -out "$tmp/foglia.der"
   openssl crl2pkcs7 -nocrl -certfile "$tmp/tutti.pem" -outform der -out "$tmp/tutti.p7b"
   esScrivi "$n.crt" 0 "certificato PEM, senza catena" "$tmp/foglia.pem"
   esScrivi "$n.cer" 0 "certificato DER (Windows, Android, Java)" "$tmp/foglia.der"
   if [ -s "$tmp/catena.pem" ]; then
      esScrivi "$n-chain.pem" 0 "catena intermedia PEM (Apache SSLCertificateChainFile)" "$tmp/catena.pem"
   fi
   esScrivi "$n-fullchain.pem" 0 "certificato + intermedia PEM (nginx, Traefik, Caddy, Apache ≥2.4.8)" \
      "$tmp/foglia.pem" "$tmp/catena.pem"
   esScrivi "$n.key" 1 "chiave privata PEM" "$dir/key.pem"
   esScrivi "$n-combined.pem" 1 "certificato + intermedia + chiave (HAProxy, lighttpd, Webmin)" \
      "$tmp/foglia.pem" "$tmp/catena.pem" "$dir/key.pem"
   esScrivi "$n.p7b" 0 "PKCS#7 con catena e root, senza chiave (Windows, IIS, Java)" "$tmp/tutti.p7b"

   if [ -n "$p12" ]; then
      local pwargs=(--no-password --insecure) caargs=()
      if [ -n "$pw" ]; then
         (umask 077 && printf '%s' "$pw" >"$tmp/pw")
         pwargs=(--password-file "$tmp/pw")
      else
         note="${note}⚠️  PKCS#12 senza password: proteggi i file .p12/.pfx\n"
      fi
      [ -s "$tmp/ca.pem" ] && caargs=(--ca "$tmp/ca.pem")
      for f in p12 pfx; do
         legacy=()
         [ $f = pfx ] && legacy=(--legacy)
         rm -f "$ES_DIR/$n.$f"
         if step certificate p12 "$ES_DIR/$n.$f" "$ES_DIR/$n.crt" "$ES_DIR/$n.key" \
               "${caargs[@]}" "${legacy[@]}" "${pwargs[@]}" --force >/dev/null 2>"$tmp/err"; then
            chmod 600 "$ES_DIR/$n.$f"
            if [ $f = p12 ]; then
               esElenca "$n.p12" "PKCS#12 moderno, AES (Firefox, Java keytool, OpenSSL 3, Windows Server 2019+)"
            else
               esElenca "$n.pfx" "PKCS#12 compatibile (Portachiavi macOS, iOS, Android, Windows/IIS)"
            fi
         else
            note="${note}⚠️  $n.$f non creato: $(tr '\n' ' ' <"$tmp/err")\n"
         fi
      done
   fi
   rm -rf "$tmp"

   esLeggimi "Certificato $nome esportato da certificati.sh v$VERSIONE\nI file .key, -combined.pem, .p12 e .pfx contengono la chiave privata."
   logga "Certificato '$nome' esportato in $ES_DIR"
   messaggio "📤 Certificato '$nome' esportato" "📁 $ES_DIR\n\n$ES_ELENCO${note:+\n$note}"
}

# esportaCA: root e intermedia in CERTS_DIR/_ca/
esportaCA() {
   [ -n "$INTERATTIVO" ] && titolo "🏛️  Esporta certificati della CA"
   if [ ! -f "$CA_ROOT" ]; then
      errore "root della CA non trovata (${CA_ROOT:-nessuna CA configurata}): esegui $(basename "$0") -c"
      return 1
   fi
   command -v openssl >/dev/null 2>&1 || { errore "serve openssl"; return 1; }
   local tmp soggetto f i n inter="" note="" recenti=()
   tmp=$(mktemp -d) || return 1
   pemCert "$CA_ROOT" 1 1 >"$tmp/root.pem"
   soggetto=$(openssl x509 -in "$tmp/root.pem" -noout -subject -nameopt RFC2253 | sed 's/^subject= *//')

   # intermedia: dalla catena del certificato più recente, se emessa dalla root e valida
   for n in $(elencoNomi); do recenti+=("$PATHCERTIFICATI/$n/cert.pem"); done
   [ ${#recenti[@]} -gt 0 ] && while IFS= read -r f; do
      for i in 2 3 4; do
         pemCert "$f" "$i" "$i" >"$tmp/i.pem"
         [ -s "$tmp/i.pem" ] || break
         if [ "$(openssl x509 -in "$tmp/i.pem" -noout -issuer -nameopt RFC2253 | sed 's/^issuer= *//')" = "$soggetto" ] &&
            openssl x509 -in "$tmp/i.pem" -noout -checkend 0 >/dev/null 2>&1; then
            inter="$tmp/i.pem"
            break 2
         fi
      done
   done < <(ls -t "${recenti[@]}")

   ES_DIR="$PATHCERTIFICATI/$CARTELLA_CA" ES_ELENCO=""
   mkdir -p "$ES_DIR" || { rm -rf "$tmp"; return 1; }
   openssl x509 -in "$tmp/root.pem" -outform der -out "$tmp/root.der"
   esScrivi root_ca.crt 0 "root PEM (Linux, Firefox, Docker, Proxmox)" "$tmp/root.pem"
   esScrivi root_ca.cer 0 "root DER (Windows, Android, Java, macOS)" "$tmp/root.der"
   if [ -n "$inter" ]; then
      openssl x509 -in "$inter" -outform der -out "$tmp/i.der"
      esScrivi intermediate_ca.crt 0 "intermedia PEM" "$inter"
      esScrivi intermediate_ca.cer 0 "intermedia DER" "$tmp/i.der"
      cat "$inter" "$tmp/root.pem" >"$tmp/catena.pem"
   else
      note="⚠️  Intermedia non trovata: emetti almeno un certificato e ripeti l'esportazione\n"
      cp "$tmp/root.pem" "$tmp/catena.pem"
   fi
   openssl crl2pkcs7 -nocrl -certfile "$tmp/catena.pem" -outform der -out "$tmp/catena.p7b"
   esScrivi ca_chain.pem 0 "intermedia + root PEM (bundle per client e proxy)" "$tmp/catena.pem"
   esScrivi ca_chain.p7b 0 "intermedia + root PKCS#7 (Windows, Java)" "$tmp/catena.p7b"
   rm -rf "$tmp"

   esLeggimi "Certificati della CA ${CA_URL:-?} esportati da certificati.sh v$VERSIONE\nFingerprint SHA-256 della root: ${CA_FINGERPRINT:-?}\nPer fidarsi della CA basta installare la root (root_ca.crt o root_ca.cer)."
   logga "Certificati della CA esportati in $ES_DIR"
   if [ -n "$INTERATTIVO" ]; then
      messaggio "🏛️  Certificati della CA esportati" "📁 $ES_DIR\n\n$ES_ELENCO${note:+\n$note}"
   else
      printf '%s\n\n%s' "$ES_DIR" "$ES_ELENCO"
      [ -z "$note" ] || printf '%b' "$note" >&2
   fi
}

# Riepilogo scadenze; senza terminale (cron) stampa testo e invia la notifica
controllaScadenze() {
   local n g st scaduti=0 critici=0 warning=0 validi=0 dettaglio=""
   while IFS= read -r n; do
      g=$(giorniRimanenti "$PATHCERTIFICATI/$n/cert.pem")
      st=$(statoDaGiorni "$g")
      case $st in
         SCADUTO) scaduti=$((scaduti + 1)) ;;
         CRITICO) critici=$((critici + 1)) ;;
         WARNING) warning=$((warning + 1)) ;;
         VALIDO)  validi=$((validi + 1)) ;;
      esac
      [ "$st" != "VALIDO" ] && dettaglio+="$(iconaStato "$st") $n ($st, ${g:-?} giorni)\n"
   done < <(elencoNomi)

   local totale=$((scaduti + critici + warning + validi))
   if [ "$totale" -eq 0 ]; then
      messaggio "CONTROLLO SCADENZE" "Nessun certificato trovato in $PATHCERTIFICATI"
      return 1
   fi
   local testo="🔴 Scaduti: $scaduti\n🟠 Critici (≤$SOGLIA_CRITICA giorni): $critici\n🟡 Warning (≤$SOGLIA_WARNING giorni): $warning\n🟢 Validi: $validi"
   [ -n "$dettaglio" ] && testo+="\n\n$dettaglio"

   if [ -n "$INTERATTIVO" ]; then
      messaggio "⏰ CONTROLLO SCADENZE" "$testo"
   else
      printf '%b\n' "$testo"
   fi
   if [ "$scaduti" -gt 0 ] || [ "$critici" -gt 0 ]; then
      inviaNotifica "$scaduti" "$critici"
   fi
   return 0
}

dashboardCertificati() {
   local opzioni=() o nome
   while IFS= read -r o; do opzioni+=("$o"); done < <(dashboardRighe)
   if [ ${#opzioni[@]} -eq 0 ]; then
      messaggio "DASHBOARD" "Nessun certificato trovato in $PATHCERTIFICATI"
      return 1
   fi
   while true; do
      titolo "📊 Dashboard certificati — invio per i dettagli, esc per uscire"
      nome=$(scegli "Certificato:" "${opzioni[@]}") || return 0
      step certificate inspect "$PATHCERTIFICATI/$nome/cert.pem" | mostraTesto
   done
}

dashboardRighe() {
   local n g st e data
   while IFS= read -r n; do
      g=$(giorniRimanenti "$PATHCERTIFICATI/$n/cert.pem")
      st=$(statoDaGiorni "$g")
      e=$(certScadenzaEpoch "$PATHCERTIFICATI/$n/cert.pem") && data=$(formattaData "$e") || data="N/A"
      printf '%s %-34s %-8s %6s gg  scade %s\t%s\n' "$(iconaStato "$st")" "$n" "$st" "${g:-?}" "$data" "$n"
   done < <(elencoNomi)
}

elencoTesto() {
   local riga
   printf '%-36s %-8s %8s  %s\n' "NOME" "STATO" "GIORNI" "SCADENZA"
   while IFS= read -r riga; do
      printf '%s\n' "${riga%%$'\t'*}"
   done < <(dashboardRighe)
}

inviaNotifica() {
   local msg="MyCert: "
   [ "$1" -gt 0 ] && msg+="$1 certificati scaduti! "
   [ "$2" -gt 0 ] && msg+="$2 certificati in scadenza critica!"
   if command -v osascript >/dev/null 2>&1; then
      osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title "MyCert - Controllo Certificati"' \
         -e 'end run' "$msg" >/dev/null 2>&1
   elif command -v notify-send >/dev/null 2>&1; then
      notify-send "MyCert - Controllo Certificati" "$msg"
   fi
   logga "$msg"
}

configuraCron() {
   titolo "🔧 Controllo automatico (cron)"
   local stepDir pathCron cronJob tmp
   stepDir=$(dirname "$(command -v step)")
   pathCron="$stepDir:/usr/local/bin:/usr/bin:/bin"
   cronJob="0 9 * * * PATH=$pathCron $(printf '%q' "$SCRIPT_PATH") -s >>$(printf '%q' "$LOGFILE") 2>&1"
   if ! conferma "Configuro un controllo giornaliero delle scadenze alle 9:00?\n\n$cronJob"; then
      messaggio "CONFIGURAZIONE MANUALE" "Esegui crontab -e e aggiungi:\n\n$cronJob"
      return 0
   fi
   tmp=$(mktemp) || return 1
   crontab -l 2>/dev/null | grep -v 'certificati.sh -s' >"$tmp"
   echo "$cronJob" >>"$tmp"
   if crontab "$tmp"; then
      logga "Controllo automatico cron configurato"
      messaggio "✅ FATTO" "Controllo configurato ogni giorno alle 9:00.\nPer disabilitarlo: crontab -e"
   else
      messaggio "❌ ERRORE" "Impossibile installare il job cron."
   fi
   rm -f "$tmp"
}

configuraPasswordCA() {
   titolo "🔑 Password CA automatica"
   conferma "Salvo la password della CA per la rigenerazione automatica?\n\nFile: $CA_PASSWORD_FILE (permessi 600)" || return 0
   local pw
   pw=$(chiediPassword "Password della CA (provisioner JWK):") || return 0
   if [ -z "$pw" ]; then
      messaggio "ANNULLATO" "Password non inserita."
      return 0
   fi
   if mkdir -p "$(dirname "$CA_PASSWORD_FILE")" &&
      (umask 077 && printf '%s\n' "$pw" >"$CA_PASSWORD_FILE") && chmod 600 "$CA_PASSWORD_FILE"; then
      messaggio "✅ FATTO" "Password salvata in $CA_PASSWORD_FILE"
   else
      messaggio "❌ ERRORE" "Impossibile salvare la password."
   fi
}

# step ca bootstrap: scarica la root della CA verificandone il fingerprint
configuraCA() {
   titolo "🏛️  Configura la CA"
   if [ -n "$CA_URL" ]; then
      info "CA attuale: $CA_URL"
      info "Fingerprint: ${CA_FINGERPRINT:-?}"
      info "Root: ${CA_ROOT:-?}"
      info "Configurazione: $STEP_DEFAULTS"
   else
      info "Nessuna CA configurata ($STEP_DEFAULTS non esiste)."
   fi
   local url fp
   url=$(chiedi "URL della CA (https://...):" "${CA_URL:-https://ca.esempio.lan}") || return 0
   url=${url%/}
   case $url in https://?*) ;; *) errore "l'URL deve iniziare con https://"; pausa; return 1 ;; esac
   case $url in *[[:space:]]*) errore "URL non valido"; pausa; return 1 ;; esac
   info "Fingerprint SHA-256 della root (sul server: step certificate fingerprint \$(step path)/certs/root_ca.crt)"
   fp=$(chiedi "Fingerprint:" "${CA_FINGERPRINT:-}") || return 0
   fp=$(printf '%s' "$fp" | tr -d ' :' | tr '[:upper:]' '[:lower:]')
   [[ $fp =~ ^[0-9a-f]{64}$ ]] || { errore "il fingerprint deve avere 64 caratteri esadecimali"; pausa; return 1; }
   if [ -n "$CA_URL" ]; then
      conferma "Sostituisco la configurazione di step?\n$CA_URL -> $url\n(vale anche per l'app desktop e per il Terminale)" || return 0
   fi
   if step ca bootstrap --ca-url "$url" --fingerprint "$fp" --force; then
      leggiCA
      [ -n "$CFG_DOMINIO$MYCERT_DOMINIO" ] || DOMINIO_DEFAULT=$(dominioDaUrl "$CA_URL")
      logga "CA configurata: $url"
      messaggio "✅ FATTO" "CA configurata: $url"
   else
      messaggio "❌ ERRORE" "step ca bootstrap non riuscito: controlla URL e fingerprint."
      return 1
   fi
}

rigeneraCertificatiScaduti() {
   titolo "🔄 Rigenera certificati scaduti"
   local n g scaduti=() ok=0 ko=0
   while IFS= read -r n; do
      g=$(giorniRimanenti "$PATHCERTIFICATI/$n/cert.pem") || continue
      if [ "$g" -lt 0 ]; then
         scaduti+=("$n")
         info "🔴 $n (scaduto da $(( -g )) giorni)"
      fi
   done < <(elencoNomi)

   if [ ${#scaduti[@]} -eq 0 ]; then
      messaggio "✅" "Nessun certificato scaduto."
      return 0
   fi
   checkPasswordCA || info "⚠️  Password CA non salvata: step la chiederà per ogni certificato."
   conferma "Rigenero ${#scaduti[@]} certificati scaduti?\n(i precedenti vengono salvati in backup)" || return 0

   for n in "${scaduti[@]}"; do
      echo >&2
      info "🔄 $n"
      if rigeneraCertificato "$n"; then ok=$((ok + 1)); else ko=$((ko + 1)); fi
   done
   messaggio "📊 RIEPILOGO" "✅ Rigenerati: $ok\n❌ Errori: $ko\n\n💡 Riavvia i servizi che usano questi certificati.\nLog: $LOGFILE"
}

backupCertificati() {
   titolo "💾 Backup certificati"
   local nomi=() n dest
   while IFS= read -r n; do nomi+=("$n"); done < <(elencoNomi)
   if [ ${#nomi[@]} -eq 0 ]; then
      messaggio "BACKUP" "Nessun certificato da salvare."
      return 1
   fi
   dest="$PATHCERTIFICATI/backup_completo_$(date +%Y%m%d_%H%M%S)"
   conferma "Backup completo di ${#nomi[@]} certificati?\n\nDestinazione: $dest" || return 0
   mkdir -p "$dest" || return 1
   for n in "${nomi[@]}"; do
      mkdir -p "$dest/$n" &&
         cp -p "$PATHCERTIFICATI/$n"/*.pem "$PATHCERTIFICATI/$n"/*.sh "$dest/$n"/ 2>/dev/null
   done
   cat >"$dest/backup_info.txt" <<EOF
Backup MyCert creato il: $(date)
Numero certificati: ${#nomi[@]}
Directory originale: $PATHCERTIFICATI
Versione MyCert: $VERSIONE

Per ripristinare un certificato copia la sua cartella in $PATHCERTIFICATI
e riavvia i servizi che lo usano.
EOF
   logga "Backup completo creato in $dest (${#nomi[@]} certificati)"
   messaggio "✅ BACKUP COMPLETATO" "$dest\n\nCertificati salvati: ${#nomi[@]}"
}

aggiornaScriptEsistenti() {
   titolo "🔧 Aggiorna script dei certificati"
   local nomi=() n cert cn sans=() s ok=0
   while IFS= read -r n; do nomi+=("$n"); done < <(elencoNomi)
   [ ${#nomi[@]} -gt 0 ] || { messaggio "AVVISO" "Nessun certificato trovato."; return 1; }
   conferma "Rigenero $SCRIPT_TEMPLATE_NAME per ${#nomi[@]} certificati?" || return 0
   for n in "${nomi[@]}"; do
      cert="$PATHCERTIFICATI/$n/cert.pem"
      cn=$(certCN "$cert"); [ -n "$cn" ] || cn=$n
      sans=()
      while IFS= read -r s; do sans+=("$s"); done < <(certSANs "$cert")
      if [ ${#sans[@]} -gt 0 ]; then
         creaTemplateScript "$PATHCERTIFICATI/$n" "$cn" "${sans[@]}"
      else
         creaTemplateScript "$PATHCERTIFICATI/$n" "$cn"
      fi && ok=$((ok + 1)) && info "✅ $n"
   done
   messaggio "📊 RIEPILOGO" "Script aggiornati: $ok / ${#nomi[@]}"
}

informazioni() {
   local pw="❌ non configurata"
   checkPasswordCA && pw="✅ $CA_PASSWORD_FILE"
   messaggio "ℹ️  MyCert v$VERSIONE" "Gestione certificati SSL tramite SmallStep CA.

👨‍💻 Bartolomeo SANTORO (IZ0BEC) — info@iz0bec.info
🌐 https://www.iz0bec.info — 📚 https://wiki.iz0bec.info

🔧 Configurazione ($MYCERT_CONFIG)
• Certificati: $PATHCERTIFICATI
• Password CA: $pw
• Provisioner: ${PROVISIONER:-automatico}
• CA: ${CA_URL:-non configurata} ($STEP_DEFAULTS)
• Dominio di default: ${DOMINIO_DEFAULT:-nessuno}
• Soglie: critica $SOGLIA_CRITICA gg, warning $SOGLIA_WARNING gg

📦 Dipendenze: step, gum, openssl; cron e osascript/notify-send per i controlli automatici.
🖥️  Esiste anche l'app desktop MyCert (cartella desktop/).

📡 73 de IZ0BEC — HAPPY CODING!"
}

menu() {
   local scelta
   while true; do
      titolo "Gestione certificati — $PATHCERTIFICATI"
      scelta=$(scegli "Cosa vuoi fare?" \
         $'📝 Nuovo certificato\tnuovo' \
         $'🔍 Verifica certificato\tverifica' \
         $'🔄 Rinnova certificato\trinnova' \
         $'🗑️  Elimina certificato\telimina' \
         $'📤 Esporta certificato (PEM, DER, P7B, P12)\tesporta' \
         $'🏛️  Esporta certificati della CA\tesportaca' \
         $'⏰ Controllo scadenze\tscadenze' \
         $'📊 Dashboard certificati\tdashboard' \
         $'🔄 Rigenera certificati scaduti\trigenera' \
         $'💾 Backup certificati\tbackup' \
         $'🔧 Controllo automatico (cron)\tcron' \
         $'🏛️  Configura CA (URL e fingerprint)\tca' \
         $'🔑 Configura password CA automatica\tpassword' \
         $'🔧 Aggiorna script certificati esistenti\tscript' \
         $'📝 Certificato localhost\tlocalhost' \
         $'ℹ️  Informazioni\tinfo' \
         $'🚪 Esci\tesci') || scelta=esci
      case $scelta in
         nuovo)     nuovoCertificato ;;
         verifica)  verificaCertificato ;;
         rinnova)   menuRinnova ;;
         elimina)   eliminaCertificato ;;
         esporta)   esportaCertificato ;;
         esportaca) esportaCA ;;
         scadenze)  controllaScadenze ;;
         dashboard) dashboardCertificati ;;
         rigenera)  rigeneraCertificatiScaduti ;;
         backup)    backupCertificati ;;
         cron)      configuraCron ;;
         ca)        configuraCA ;;
         password)  configuraPasswordCA ;;
         script)    aggiornaScriptEsistenti ;;
         localhost) certificatoLocalhost; pausa ;;
         info)      informazioni ;;
         *)         [ -n "$USA_GUM" ] && clear >&2
                    info "🎉 Arrivederci! 📡 73 de IZ0BEC"
                    return 0 ;;
      esac
   done
}

# ------------------------------------------------------------------ main

main() {
   case ${1:-} in -h|--help) printf '%s\n' "$USAGE"; return 0 ;; esac

   if ! command -v step >/dev/null 2>&1; then
      errore "step non è installato: https://smallstep.com/docs/step-cli/installation/ (macOS: brew install step)"
      return 1
   fi
   if [ -n "$INTERATTIVO" ] && [ -z "$USA_GUM" ] && [ -z "${NO_GUM:-}" ]; then
      info "💡 Installa gum per l'interfaccia completa: brew install gum"
   fi
   if [ ! -d "$PATHCERTIFICATI" ]; then
      conferma "La cartella $PATHCERTIFICATI non esiste. La creo?" && mkdir -p "$PATHCERTIFICATI" || return 1
   fi

   if [ -z "$CA_URL" ]; then
      case ${1:-} in
         -c|-l|-b|-e|-E) ;;
         "") if conferma "Nessuna CA configurata per step. La configuro ora?"; then configuraCA; fi ;;
         *)  errore "nessuna CA configurata per step: esegui $(basename "$0") -c" ;;
      esac
   fi

   case ${1:-} in
      "")  menu ;;
      -c)  configuraCA ;;
      -n)  shift; nuovoCertificato "$@" ;;
      -d)  certificatoLocalhost ;;
      -v)  verificaCertificato "${2:-}" ;;
      -V)  verificaCertificato localhost ;;
      -R)  [ -n "${2:-}" ] || { errore "manca il nome del certificato"; return 1; }
           rinnovaCertificato "$(risolviNome "$2")" ;;
      -r)  rigeneraCertificatiScaduti ;;
      -s)  controllaScadenze ;;
      -b)  dashboardCertificati ;;
      -l)  elencoTesto ;;
      -e)  esportaCertificato "${2:-}" ;;
      -E)  esportaCA ;;
      *)   errore "parametro '$1' non riconosciuto"; printf '%s\n' "$USAGE" >&2; return 1 ;;
   esac
}

main "$@"
