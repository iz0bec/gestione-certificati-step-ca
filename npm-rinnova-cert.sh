#!/usr/bin/env bash
# npm-rinnova-cert.sh — rinnova con MyCert (step-ca) i certificati interni usati da
# Nginx Proxy Manager e li ricarica in NPM.
#
# Collega ogni certificato "Custom" di NPM alla cartella di MyCert con lo stesso nome
# (es. NPM "npm.iz0bec.lan" <-> ~/sviluppo/mycert/certs/npm.iz0bec.lan). Per ognuno:
#   1. se il certificato locale scade entro SOGLIA giorni lo rinnova (certificati.sh -R);
#      se è scaduto e non si può rinnovare lo rigenera con gli stessi nomi
#      (rigenera-certificato.sh nella sua cartella);
#   2. se in NPM c'è una versione diversa da quella locale la carica nello STESSO
#      certificato NPM (i proxy host che lo usano non cambiano);
#   3. ricarica nginx nel container di NPM (NPM non lo fa da solo dopo un upload)
#      e verifica, per ogni proxy host, che venga servito il certificato nuovo.
#
# Uso: npm-rinnova-cert.sh [-n] [-f] [-d giorni] [nome ...]
#   -n         prova: mostra cosa farebbe, senza cambiare niente
#   -f         carica in NPM anche se la versione è uguale (e ricarica nginx)
#   -d giorni  soglia di rinnovo (default 30)
#   nome       limita ai certificati indicati (es. wiki.iz0bec.lan)
#
# Credenziali NPM: ~/.config/npm-26.env (NPM_EMAIL, NPM_PASSWORD).
# Compatibile con bash 3.2 (macOS). Creato il 23/11/2026.

set -o pipefail

NPM_ENV="${NPM_ENV:-$HOME/.config/npm-26.env}"
NPM_URL="${NPM_URL:-http://192.168.0.26:81}"
NPM_SSH="${NPM_SSH:-root@192.168.0.26}"        # host Docker di NPM
NPM_CONTAINER="${NPM_CONTAINER:-npm-app-1}"
NPM_IP="${NPM_IP:-192.168.0.26}"               # per verificare il certificato servito
CERTS_DIR="${MYCERT_CERTS_DIR:-$HOME/sviluppo/mycert/certs}"
MYCERT="${MYCERT:-$HOME/sviluppo/mycert/certificati.sh}"
LOG="$CERTS_DIR/npm-rinnova-cert.log"

PROVA="" FORZA="" SOGLIA=30
while getopts "nfd:h" o; do
   case $o in
      n) PROVA=1 ;;
      f) FORZA=1 ;;
      d) SOGLIA=$OPTARG ;;
      *) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
   esac
done
shift $((OPTIND - 1))
FILTRO=" $* "

log()    { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG"; printf '  %s\n' "$*"; }
errore() { log "ERRORE: $*"; ERRORI=$((ERRORI + 1)); }
notifica() {
   command -v osascript >/dev/null 2>&1 || return 0
   osascript -e 'on run argv' -e 'display notification (item 2 of argv) with title (item 1 of argv)' \
      -e 'end run' "NPM - certificati" "$1" >/dev/null 2>&1
}

# scadenza di un certificato PEM come epoch (macOS e Linux)
scadenza() {
   local raw
   raw=$(openssl x509 -in "$1" -noout -enddate 2>/dev/null | cut -d= -f2) || return 1
   LC_ALL=C date -j -u -f "%b %e %H:%M:%S %Y %Z" "$raw" +%s 2>/dev/null ||
      LC_ALL=C date -u -d "$raw" +%s 2>/dev/null
}
giorni() { echo $(( ($(scadenza "$1") - $(date +%s)) / 86400 )); }
impronta() { openssl x509 -in "$1" -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2; }

[ -f "$NPM_ENV" ] || { echo "manca $NPM_ENV"; exit 1; }
# shellcheck disable=SC1090
set -a; . "$NPM_ENV"; set +a
for c in curl python3 openssl step; do command -v $c >/dev/null || { echo "manca $c"; exit 1; }; done

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
ERRORI=0 CARICATI=0

TOKEN=$(curl -sS -m 15 "$NPM_URL/api/tokens" -H 'Content-Type: application/json' \
   -d "$(python3 -c 'import json,os;print(json.dumps({"identity":os.environ["NPM_EMAIL"],"secret":os.environ["NPM_PASSWORD"]}))')" |
   python3 -c 'import sys,json;print(json.load(sys.stdin).get("token",""))')
[ -n "$TOKEN" ] || { echo "login a NPM non riuscito ($NPM_URL)"; exit 1; }
AUTH="Authorization: Bearer $TOKEN"

# certificati custom di NPM: id<TAB>nome<TAB>dominio, e i proxy host che li usano
curl -sS -m 15 "$NPM_URL/api/nginx/certificates" -H "$AUTH" >"$TMP/certs.json" || exit 1
curl -sS -m 15 "$NPM_URL/api/nginx/proxy-hosts" -H "$AUTH" >"$TMP/hosts.json" || exit 1
python3 - "$TMP/certs.json" "$TMP/hosts.json" >"$TMP/elenco.tsv" <<'EOF'
import sys, json
hosts = json.load(open(sys.argv[2]))
for c in json.load(open(sys.argv[1])):
    if c.get("provider") == "other" and c.get("domain_names"):
        usato = ",".join(d for h in hosts if h.get("certificate_id") == c["id"] for d in h["domain_names"])
        print(f'{c["id"]}\t{c.get("nice_name","")}\t{c["domain_names"][0]}\t{usato or "-"}')
EOF

echo "MyCert: $CERTS_DIR — soglia $SOGLIA giorni${PROVA:+ — PROVA, nessuna modifica}"
log "=== inizio${PROVA:+ (prova)}${FORZA:+ (forzato)}"

while IFS=$'\t' read -r CID NOME DOM USATO; do
   [ "$FILTRO" = "  " ] || case "$FILTRO" in *" $DOM "*) ;; *) continue ;; esac
   DIR="$CERTS_DIR/$DOM"
   if [ ! -f "$DIR/cert.pem" ]; then
      [ "$FILTRO" = "  " ] || errore "$DOM: nessuna cartella MyCert in $DIR"
      continue
   fi
   echo
   echo "── $DOM  (NPM n. $CID \"$NOME\", usato da: ${USATO//,/, })"
   # solo i certificati in uso: uno non collegato a nessun proxy host non si tocca
   if [ "$USATO" = "-" ]; then
      log "$DOM: certificato NPM n. $CID non usato da nessun proxy host, saltato"
      continue
   fi

   # 1. rinnovo locale se serve
   G=$(giorni "$DIR/cert.pem")
   if [ "$G" -le "$SOGLIA" ]; then
      if [ -n "$PROVA" ]; then
         log "$DOM: scade tra $G giorni, andrebbe rinnovato"
      elif [ "$G" -ge 0 ] && NO_GUM=1 "$MYCERT" -R "$DOM" </dev/null >>"$LOG" 2>&1; then
         log "$DOM: rinnovato, ora scade tra $(giorni "$DIR/cert.pem") giorni"
      elif [ -x "$DIR/rigenera-certificato.sh" ] && "$DIR/rigenera-certificato.sh" rigenera </dev/null >>"$LOG" 2>&1; then
         log "$DOM: rigenerato (era scaduto o non rinnovabile), scade tra $(giorni "$DIR/cert.pem") giorni"
      else
         errore "$DOM: rinnovo e rigenerazione non riusciti (vedi $LOG)"
         continue
      fi
   else
      log "$DOM: valido ancora $G giorni"
   fi

   # 2. confronto con la versione in NPM (impronta del certificato servito dai file di NPM)
   ssh -n -o BatchMode=yes -o ConnectTimeout=10 "$NPM_SSH" \
      "docker exec $NPM_CONTAINER cat /data/custom_ssl/npm-$CID/fullchain.pem" >"$TMP/npm.pem" 2>/dev/null
   LOCALE=$(impronta "$DIR/cert.pem"); REMOTO=$(impronta "$TMP/npm.pem")
   if [ "$LOCALE" = "$REMOTO" ] && [ -z "$FORZA" ]; then
      log "$DOM: NPM ha già la versione attuale"
      continue
   fi
   if [ -n "$PROVA" ]; then
      log "$DOM: andrebbe caricato in NPM (NPM: ${REMOTO:-nessuno})"
      continue
   fi

   # 3. caricamento: certificato, intermedia e chiave separati
   awk '/BEGIN CERT/{n++} n==1' "$DIR/cert.pem" >"$TMP/leaf.pem"
   awk '/BEGIN CERT/{n++} n>=2' "$DIR/cert.pem" >"$TMP/inter.pem"
   ARGS=(-F "certificate=@$TMP/leaf.pem" -F "certificate_key=@$DIR/key.pem")
   [ -s "$TMP/inter.pem" ] && ARGS+=(-F "intermediate_certificate=@$TMP/inter.pem")
   if curl -sS -m 30 -X POST "$NPM_URL/api/nginx/certificates/$CID/upload" -H "$AUTH" "${ARGS[@]}" |
      python3 -c 'import sys,json;sys.exit(0 if json.load(sys.stdin).get("certificate") else 1)'; then
      log "$DOM: caricato in NPM (certificato n. $CID)"
      CARICATI=$((CARICATI + 1))
      echo "$CID $DOM $LOCALE" >>"$TMP/caricati.txt"
   else
      errore "$DOM: caricamento in NPM non riuscito"
   fi
   rm -f "$TMP/leaf.pem" "$TMP/inter.pem"
done <"$TMP/elenco.tsv"

# 4. ricarica nginx (una volta) e verifica i proxy host dei certificati caricati
if [ "$CARICATI" -gt 0 ]; then
   echo
   if ssh -n -o BatchMode=yes "$NPM_SSH" "docker exec $NPM_CONTAINER sh -c 'nginx -t -q && nginx -s reload'" 2>>"$LOG"; then
      log "nginx di NPM ricaricato"
      sleep 2
      while read -r CID DOM FP; do
         for H in $(python3 -c 'import sys,json;[print(d) for h in json.load(open(sys.argv[1])) if h.get("certificate_id")=='"$CID"' for d in h["domain_names"]]' "$TMP/hosts.json"); do
            SERVITO=$(echo | openssl s_client -connect "$NPM_IP:443" -servername "$H" 2>/dev/null |
               openssl x509 -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2)
            if [ "$SERVITO" = "$FP" ]; then log "$H: servito il certificato nuovo"
            else errore "$H: NPM serve ancora un altro certificato"; fi
         done
      done <"$TMP/caricati.txt"
   else
      errore "test o ricarica di nginx in NPM non riusciti: i file sono aggiornati ma nginx no"
   fi
fi

echo
if [ "$ERRORI" -gt 0 ]; then
   log "=== fine con $ERRORI errori"
   notifica "$ERRORI errori nel rinnovo: vedi $LOG"
   exit 1
fi
log "=== fine, OK ($CARICATI caricati)"
[ "$CARICATI" -gt 0 ] && notifica "$CARICATI certificati aggiornati in NPM"
exit 0
