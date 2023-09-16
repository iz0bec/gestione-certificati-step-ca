#!/bin/bash
# -*- coding: utf-8 -*-
#
# certificati.sh
# @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)
# @Link   : https://www.iz0bec.info
# @Date   : 4/9/2023, 08:41:02
# @Descrizione : Utility che manipola i propri certificati con SmallStep CA
# @Dipendenza: Step cli

# Variabili Locali
MESSAGGIO="# -> Gestione locale dei Certificati"
STEP="step ca certificate"
#PATH_CERTIFICATI="$HOME/sviluppo/gestione-certificati/certs"
PATH_CERTIFICATI="./certs"
DEFAULT_STEP="step ca certificate localhost.iz0bec.loc --san localhost --san localhost.local --san 127.0.0.1 cert.pem key.pem" 
CURPWD=$(pwd)
USAGE="

                uso:

                $0 [-h]   [ -v < nome certificato > ]  [-D] [-V]
                
                parametri:
                
                    -h Help
                    -d Genero un Certificato con parametri di default (localhost)
                    -V Verifico il certificato per localhost
                    -v < nome certificato > verifico un certificato completo di suffisso es. localhost.iz0bec.loc

"

# Funzioni Locali

# Discgna l'HEAD
disegnaHead(){
    HEAD="
    # -*- coding: utf-8 -*-
    #
    # certificati.bash
    # @Author : Bartolomeo SANTORO (IZ0BEC) (info@iz0bec.info)
    # @Link   : https://www.iz0bec.info
    # @Date   : 4/9/2023, 08:41:02
    # @Descrizione : Utility che manipola i propri certificati con SmallStep CA
    # @Dipendenza: Step cli
    #
    "
    clear
    if [ "$1" ]; then
        MESSAGGIO=$1
    fi 
    echo -n "$HEAD"
    echo -n "$MESSAGGIO"
    echo
}
dialogSceltaCertificato() {
    certificatoScelto=""
    cmd=(dialog --keep-tite --no-tags --nocancel --backtitle "$0 by IZ0BEC" --menu "Seleziona il certificato:" 22 76 16)
    certificati=( $( find ${PATH_CERTIFICATI} -name cert.pem -print ))
    for i in "${!certificati[@]}"
    do 
        # echo  " ${i} ${certificati[$i]}"
        options+=(${i} ${certificati[$i]}) 
    done

    choices=$("${cmd[@]}" "${options[@]}" 2>&1 >/dev/tty)
    
    for choice in $choices
    do
        certificatoScelto="${certificati[$choice]}"
        echo "$certificatoScelto"
    done 
    # 
}
# Uscita dallo script
esci() {
    # Codici di uscita
    #+ 0  : regolare
    #+ 1  : Errore
    #+ 10 : Certificato Creato e script non creato
    #+ 100 : Certificato e Script Creato
    #local USCITA=0
    if [ "$1" ]; then
        case $1 in
            0)
                cd "$CURPWD" || esci 1
                disegnaHead "uscita REGOLARE "
                exit 0 # Regolare
            ;;
            1)
                cd "$CURPWD" || esci 1
                disegnaHead "uscita con ERRORE " 
                exit 1 # Errore
            ;;
            10)
                cd "$CURPWD" || esci 1
                disegnaHead "->Creato e script non creato "
                exit 10 # Certificato Creato e script non creato
            ;;
            100)
                cd "$CURPWD" || esci 1
                disegnaHead "->Creato e script creato "
                exit 100 # Certificato e Script Creato
            ;;
            *)
            cd "$CURPWD" || esci 1
            exit 1
            ;;
        esac
    
    fi 
}

componiNomiAlternativi(){
    local MESSAGGIO="# -> Acquisizione dei nomi alternativi FQN (Fully Qualified Name)"
    SAN=""
    disegnaHead "$MESSAGGIO"
    select opt in "Il certificato ha nomi alternativi FQN (Fully Qualified Name)" "No"; do
        if [ "$opt" == "No" ]; then
            break
        else
            echo "$SAN"
            read -r -p "digita il nome alternativo FQN (Fully Qualified Name): " NA
            SAN="${SAN} --san $NA"
            echo "
            Il certificato ha nomi alternativi FQN (Fully Qualified Name):
            1) SI
            2) NO"
        fi
    done
}

generaScript(){
    local MESSAGGIO="# -> Genero Script"
    disegnaHead "$MESSAGGIO"

    select opt in "Vuoi che salvo lo script pre ricreare il certificato" "No"
     do
        if [ "$opt" == "No" ]; then
            break
        else
            read -r -p "creo: "
            break
        fi
    done
    read -r -p "           Premi enter per terminare...."
}
generaCertificato() {
    if [ "$1" == "localhost" ]; then
        mkdir -p "$PATH_CERTIFICATI"/localhost || esci 1
        cd "$PATH_CERTIFICATI"/localhost || esci 1
        exec=${DEFAULT_STEP}
    else
        exec="${STEP} $1 cert.pem key.pem"
    fi
    SCRIPT="
    #!/bin/bash
    ${HEAD}
    ${exec}
    "
    ${exec} 
    return 0
}



verificaCertificato() {
    local MESSAGGIO="# -> Verifico Certificato"
    if [ "$1" ]; then
         disegnaHead "$MESSAGGIO"
         exec="step certificate inspect $1"
         ${exec} || esci 1
         read  -r -p "Premi enter per uscire...."
    fi
    return 0
}

nuovoCertificato() {
    disegnaHead "# -> Nuovo Certificato"
    echo ""
    cd "$PATH_CERTIFICATI" || esci 1
    read -r -p "        Inserisci il FQN (Fully Qualified Name) del certificato : " FQN
    mkdir  -p "$FQN" || esci 1
    cd  "$FQN" || esci 1 
    componiNomiAlternativi
    # echo ""
    # read -r -p ".....premi enter "
    if [ "$SAN" ]; then
        echo
        generaCertificato "${FQN} ${SAN}"
        touch genera-certificato.sh
        chmod +x genera-certificato.sh
        echo "$SCRIPT" > genera-certificato.sh || esci 1
    else
        echo ""
        generaCertificato "$FQN"
        echo "$SCRIPT" > genera-certificato.sh || esci 1
        chmod +x genera-certficato.sh || esci 1
    fi 
    echo ""
    # read -r -p "...         Premi enter per terminare...."
    cd "$CURPWD" || esci 1
    return 0
}

informazioni() {
    disegnaHead "# -> INFO"
    echo "$USAGE"
    # read -p "Premi enter per uscire...."
    return 0
}

sceltaFileCertificato() {
    prompt="Per favore scegli il certificato da verificare:"
    options=( $(find -H ${PATH_CERTIFICATI} -name cert.pem | xargs -0) )
    PS3="               $prompt "
    select opt in " ${options[@]}" "Quit" ; do 
        if (( REPLY == 1 + ${#options[@]} )) ; then
            esci 0
        elif (( REPLY > 0 && REPLY <= ${#options[@]} )) ; then
            echo  "$opt"
            break
        else
            echo "Opzione non valida. Provane un'altra."
        fi
    done
    return 0
}

# loop script
loop() {
    ESCI=0
    while [ $ESCI -eq 0 ]
        do
            disegnaHead "# -> Menu:"
            echo "               "
            echo "               1) Nuovo Certificato       "
            echo "               2) Verifica Certificato    "
            echo "               h) help                    "
            echo "               0) Esci                    "
            echo 
            read -rp '              SCEGLI->: ' SCELTA
            case $SCELTA in
                1) # Nuovo Certificat 
                    nuovoCertificato          
                 #   read  -r -p "           Premi enter per terminare...."
                ;;
                2) # Verifica Certificato
                    disegnaHead "# -> indicare il nome del certificato da verificare es. ca.iz0bec.loc"                  
                    echo "              "
                    #SCELTA=$(sceltaFileCertificato)
                    SCELTA=$(dialogSceltaCertificato)
                    verificaCertificato "$SCELTA"
                    #read -r -p "           Premi enter per terminare...."
                ;;
                h) # Help
                    informazioni
                    echo "              "
                    read  -r -p "           Premi enter per terminare...."
                ;;
                0)
                    disegnaHead " 
                                    --> Grazie per l'tilizzo <--
                                            A PRESTO."
                    ESCI=1
                ;;
                *)
                ;;
            esac
        done
        exit "$ESCI"
}

# ----> Inizio script 

# controllo che la directory di storage per i certificati esiste
if [ -d $PATH_CERTIFICATI ]; then
    # echo "$PATH_CERTIFICATI"
    echo
else # la directory esiste
    prompt="Per favore verifica:"
    TXT="            Non è presente la cartella $PATH_CERTIFICATI "
    PS3="$prompt "
    disegnaHead "# -> ATTENZIONE !!!!"
    echo "$TXT"
    select  opt in "Si creo la cartella" "No non sono nella cartella giusta" "Fine"; do
        if [ "$REPLY" -eq 1  ]
        then
            mkdir -p "$PATH_CERTIFICATI" || esci 1
            break
        elif [ "$REPLY" -eq 3 ]
        then
            clear 
            exit 1
        else   
        # elif  [ "$REPLY" -eq 3 ]
        disegnaHead "           non posso  continuare"
        esci 1
        fi 
    done
    read  -r -p "           Premi enter per terminare...."
fi
# Controllo parametri
if [   -n "$1"  ]; then
    case $1 in
        -v) # < nome certificato > verifico un certificato
            disegnaHead "#  -> verifico il certificato $2"
            if [ -d "${PATH_CERTIFICATI}/$2" ]; then
                verificaCertificato  "${PATH_CERTIFICATI}/$2/cert.pem"
            else 
                echo "          non esiste la nessun cerificato per ->$2"
                read  -r -p "          Premi enter per terminare...."    
                esci 1
            fi
            read  -r -p "         Premi enter per terminare...."
            esci 0
        ;;
        -V) # Verifico il certificato per localhost
            verificaCertificato  "${PATH_CERTIFICATI}/localhost/cert.pem"
        ;;
        -d) # Genero un Certificato con parametri di default (localhost)
            generaCertificato "localhost"
            read  -r -p "           Premi enter per terminare...."
        ;;
        -h) #Help
            informazioni
            # read  -r -p "           Premi enter per terminare...."
            exit 0
        ;;
        *)
            loop
        ;;
    esac
else # non ci sono paremeti da processare
    loop
fi

# DEBUG

# fine regolare
cd "$CURPWD" || esci 1
esci 0
