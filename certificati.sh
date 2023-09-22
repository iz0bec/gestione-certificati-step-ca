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
PATHCERTIFICATI=$"$HOME /certs"



# Funzioni Locali



# Controllo parametri
if [-d $"$PATHCERTIFICATI"} ]; then 
    clear
 else 
    dialog --clear --title "la directoy ${PATHCERTIFICATI} non esiste" --yesno "la creo"   0 0 && mkdir -p ${PATHCERTIFICATI} || exit 1
    
 fi



# Inizio script
