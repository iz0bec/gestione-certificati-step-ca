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
PATHCERTIFICATI=$"$HOME/sviluppo/certs"
BACKTITLE="Step CA Certication autority!"
USAGE="

                uso:

                $0 [-h]   [ -v < nome certificato > ]  [-D] [-V]
                
                parametri:
                
                    -h Help
                    -d Genero un Certificato con parametri di default (localhost)
                    -V Verifico il certificato per localhost
                    -v < nome certificato > verifico un certificato completo di suffisso es. localhost.iz0bec.loc

"


#NOMECERT=""
san=""
#STEPCMD=$(step c "${SAN}" )



# Funzioni Locali 
informazioni() {

   dialog --clear --backtitle "${BACKTITLE}" --msgbox "Informazioni:
      ______________________________________________________________________________
      # myCert.bash                                                                 #
      # @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)                    #
      # @Link   : https://www.iz0bec.info                                           #
      # @Date   : 4/9/2023, 08:41:02                                                #
      # @Descrizione : Utility che manipola i propri certificati con SmallStep CA   #
      # @Dipendenza: Step cli                                                       #
      $USAGE
      ______________________________________________________________________________
         per maggiori informazioni andare su: https://wiki.iz0bec.info
         
         73 de Bartolomeo
   " 0 0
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
      dialog --clear --backtitle "$BACKTITLE" --title "AVVISO" --msgbox "Non ci sono certificati da poter verificare" 0 0 || exit 1 
   fi    
}

nuovoCertificato() {
   san=""
   nuovoCert=$(\
         dialog --title "Nuovo certificato" \
                  --inputbox "Digita il Nome del nuovo certificato compreso del dominio:" 0 0 \
         3>&1 1>&2 2>&3 3>&- \
         )
   if [ -n "$nuovoCert"  ]; then
      dialog --clear --backtitle "$BACKTITLE" --title "Nomi alternativi" \
      --yesno "Il certificato avrà nomi alternativi" 7 60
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
                  dialog --title "Nuovo certificato" \
                              --inputbox "Digita il Nome del nuovo nome alternativo al certificato compreso del dominio:" 0 0 \
                     3>&1 1>&2 2>&3 3>&-)
                  san+="--san $nomeAlternativo " 
                  dialog --clear --backtitle "$BACKTITLE" --title "Nomi alternativi" \
                           --yesno "Il certificato avrà nomi alternativi oltre a $san" 7 60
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
   cmd="step ca certificate $nomeAlternativo  $san  key.pem cert.pem"
   dialog --clear --backtitle "$BACKTITLE" --title "Creo il certificato"\
                  --yesno "creo il certificato con i seguente parametri-> $cmd " 0 0
   creoCertificato=$?
   case $creoCertificato in
      0) 
         dialog --msgbox "$cmd" 0 0 
         sleep 1
      ;;
      1) return 0;;
      255) return 0;;
   esac
   else 
      return 0
   fi
   
   #### DEBUG
   # echo "Nuovo Certificato: $nuovoCertificato "
   # sleep 1

}

verificaCertificato() {
   dialogSceltaCertificato
   #### DEBUG
   #echo "Varifica Certificato"
   #sleep 1
}
rinnovaCertificato() {
   
   #### DEBUG
   echo "Rinnova Certificato"
   sleep 1
}
menu() {
 SCELTA=$(dialog --backtitle "${BACKTITLE}" --menu "Scegli l'oerazione" 0 0 0 \
   1 "Nuovo certificato"\
   2 "Verifica cerificato"\
   3 "rinnova certificato"\
   8 "informazioni"\
   9 "Esci"\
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
      8)
      informazioni
      ;;
      9)
      clear
      echo "arrivederci"
      exit 0
   esac
}

# Controllo parametri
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
            
            read  -r -p "         Premi enter per terminare...."
            exit 0
        ;;
        -V) # Verifico il certificato per localhost

            verificaCertificato  "${PATHCERTIFICATI}/localhost/cert.pem"
        ;;
        -d) # Genero un Certificato con parametri di default (localhost)
            #generaCertificato "localhost"
            read  -r -p "           Premi enter per terminare...."
        ;;
        -h) #Help
            informazioni
            # read  -r -p "           Premi enter per terminare...."
            exit 0
        ;;
        *)
            
        ;;
    esac
else # non ci sono paremeti da processare
   while [  $ESCI ] 
   do
      menu
   done   
fi




