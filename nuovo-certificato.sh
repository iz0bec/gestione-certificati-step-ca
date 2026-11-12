#!/usr/bin/env bash
# nuovo-certificato.sh — versione 1.0 sostituita da certificati.sh (v3).
# Rimane per compatibilità: equivale a "certificati.sh -n".
DIR=$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)
echo "  nuovo-certificato.sh è deprecato: uso certificati.sh -n" >&2
exec "$DIR/certificati.sh" -n "$@"
