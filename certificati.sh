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

                $0 [-h]   [ -v < nome certificato > ]  [-D] [-V]
                
                parametri:
                
                    -h Help
                    -d Genero un Certificato con parametri di default (localhost)
                    -V Verifico il certificato per localhost
                    -v < nome certificato > verifico un certificato completo di suffisso
                         es. localhost.iz0bec.loc
                    -n Nuovo certificato

"
CURCD=("$PWD")
san=""
#STEPCMD=$(step c "${SAN}" )

# Funzioni Locali 
informazioni() {

   dialog --clear --backtitle "${BACKTITLE}" --msgbox "Informazioni:
      ______________________________________________________________________________
      # myCert.bash                                                                
      # @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)                   
      # @Link   : https://www.iz0bec.info                                          
      # @Date   : 4/9/2023, 08:41:02                                               
      # @Descrizione : Utility che manipola i propri certificati con SmallStep CA  
      # @Dipendenza: Step cli                                                      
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
   
   #### DEBUG
   echo "Rinnova Certificato"
   sleep 1
}

eliminaCertificato() {

   #### DEBUG
   echo "elimina Certificato"
   sleep 1
}
menu() {
 SCELTA=$(dialog --backtitle "${BACKTITLE}" --menu "Scegli l'oerazione" 0 0 0 \
   1 "Nuovo certificato"\
   2 "Verifica cerificato"\
   3 "rinnova certificato"\
   4 "elimina un certificato"\
   8 "informazioni"\
   0 "Esci"\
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
      8)
      informazioni
      ;;
      0)
      clear
      dialog --clear --backtitle "$BACKTITLE" --msgbox "Arrivederci!!!!
                                                         HAPPY CODING" 0 0 
      exit 0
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
                  verificaCertificato  "${PATHCERTIFICATI}/localhost/cert.pem" 
            
            ;;
            
            -V) # Verifico il certificato per localhost
                  if [ -f  "${PATHCERTIFICATI}/localhost/cert.pem" ]; then
                     dialog --clear --backtitle "$BACKTITLE" --title "Informazioni sul certificato localhost " --msgbox "$(step certificate inspect "${PATHCERTIFICATI}/localhost/cert.pem" )" 0 0
                  else
                     dialog --clear --backtitle "$BACKTITLE" --title "info!" --msgbox "Non esiste nessun certificato per localhost" 0 0
                  fi
            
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
            
            -n)
               nuovoCertificato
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
else  # step non è installato 
   dialog --clear --backtitle "$BACKTITLE" --title "AVVISO" --msgbox "Nel sistema non è installato step
                                                                      si consiglia di installarlo seguendo le isturzioni che trovate su:
                                                                      https://wiki.iz0bec.info
                                                                      A Presto" 0 0
   clear                                                                      
fi



