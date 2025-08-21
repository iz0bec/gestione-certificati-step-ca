#!/bin/bash
USAGE="Help: 
        -h per informazioni
        -d genera un certificato con i parametri di default: localhost.iz0bec.loc
        -v nomeCertificato \"verifico il certificato (se esiste)\"
        -V verfico il certificato per localhost
        NB: per il corretto funzionamento lo script necessita di step installato
            la guida per l'installazione la trovi al seguente link:
            https://wiki.iz0bec.info/it/step-ca
"
PARAM=""
NOMECERT="localhost"
NOMEDOMINIO="iz0bec.loc"
FILECERT="cert.pem"
FILEKEY="key.pem"
SANS=""
COMANDO="step ca certificate"
NOMESCRIPT="genera-certificato.sh"
#NOMEFILECREACERTIFICATO="Nuovo-certificato.sh"
SCRIPT=""

### funzioni
### DISEGNA l'HEAD
inizio() {
clear
echo -n '
##################################
# Generazione Nuovi certificati
#           CA IZ0BEC
##################################
'
}

#####
# verifico che nel sistema sia installato step
inizio
echo -n "# Vertifico che step sia correttamente installato nel sistema"
inizio
echo "# Inizio"
if [ "$(which step)" ]; then
    echo "Iniziamo"
else    
    echo "
    step non è installato nel sistema
    per installarlo puoi seguire la mia guida che troverai al seguente link
    https://wiki.iz0bec.info/it/step-ca
    "
    exit 1
fi

### RECUPERA UNA SAN
ottieniSan() {
read -r _SAN
if [ "$_SAN" ]; then
    echo "--san $_SAN"
fi
}

#  Genrea il file per ricreare il fertificato nella cartella certs/<nome.certificato>
#+ de non esiste la crea
#+ e se si sceglie crea anche il file di script per poterlo ricreare in seguito
generaFileCertificato() {
    CURPWD=$(pwd)
    inizio
    echo -n "# Generazione nuovo certificato"
    echo ""
    echo -n " 
    hai generato : $PARAM
    Il comando completo sarà: ${COMANDO}  ${PARAM}
    
    vuoi salvare lo scrit (Si/No)?
    "
    read -r SCELTA # Si No
    if [ "$SCELTA" == "S" ] || [ "$SCELTA" == "s" ]; then
        if [ -d certs/"$NOMECERT" ]; then
            echo " la directory esiste già"
        else
            echo "La directory ${NOMECERT} non esiste la creo"
            mkdir -p ./certs/"$NOMECERT"
        fi
        cd ./certs/"$NOMECERT" || exit
        
        inizio
        echo -n "# Generazione nuovo certificato"
        echo "
            genero il File per ricreare il certificato in -> nuovo-certificato.sh
            \"$COMANDO $PARAM\"
        "

        SCRIPT="
            #!/bin/bash
            # Questo File Genera un unovo cerificato per ${NOMECERT} 
            ${EXEC} 
        "
        echo "$SCRIPT" > "$NOMESCRIPT"
        if [ -f "$NOMESCRIPT" ]; then
            inizio
            echo -n "# Generazione nuovo certificato"
            echo -n "# AVVISO"
            echo "il $NOMESCRIPT esiste"
            chmod +x "$NOMESCRIPT"
        else
            inizio
            echo -n "# Generazione nuovo certificato"
            echo -n "# scrivo il file"
            echo "${SCRIPT}"
            chmod +x "$NOMESCRIPT"    
        fi
    
        if [ -f ./cert.pem ]; then
            inizio
            echo -n "# Verifica del nuovo certificato"
            echo "ora verifico il certificato"
            COMANDO="step certificate inspect ./cert.pem"
            ${COMANDO}
        fi
    else
        inizio
        echo -n "# ATTENZIONE"
        echo "non genero nessun certificato"
    fi 
    cd "$CURPWD" || exit
}

# GENERA CERTIFICATO
generaCertificato() {
    CURPWD=$(pwd)
    inizio
    echo -n "# Generazione nuovo certificato"
    echo ""
    # controllo che la cartella sia quella giusta
    echo "Genero il certificato (Si/No)?"
    read -r _SC
    if [ "$_SC" == "s" ] || [ "$_SC"  == "S" ] ; then
        if [ -d ./certs/"$NOMECERT" ]; then
            echo "./certs/${NOMECERT} esiste"
            # mi accerto che voglio generare un nuovo certififato
            if [ -f ./certs/"$NOMECERT"/cert.pem ]; then
                inizio
                echo "# ATTENZIONE"
                echo "./certs/$NOMECERT/cert.pem esiste"
            fi
        else
            echo "./certs/{$NOMECERT} non esiste"
            mkdir -p ./certs/"$NOMECERT"
        fi
        cd ./certs/"$NOMECERT" || exit
        EXEC="${COMANDO} ${PARAM}"
        ${EXEC}
    else
        exit 1
    fi
    cd "$CURPWD" || exit
}

# VERIFICA UN CERTIFICATO
verificaCertificato() {
    if [ -f ./certs/"$NOMECERT"/cert.pem ]; then
        COMANDO="step certificate inspect ./certs/${NOMECERT}/cert.pem"
        ${COMANDO}
    else
        echo "# ATTENZIONE"
        echo
        echo "non esiste nessun file di certificato ->./certs/${NOMECERT}/cert.pem"
        if [ -d ./certs ]; then
            echo "la directory ./certs ontiene le seguenti cartelle:"
           RET="$(ls ./certs/)"
           echo "$RET"
        else
            non "esiste la cartella dei certificati ./certs"
        fi
    fi
}

### FINE FUNZIONI 

# controllo parametri
if [ $# -ge 1 ]; then
    case $1 in
        -h) # ottengo l'help
            inizio
            echo "$USAGE"
            exit 1
        ;;
        --help )
            inizio
            echo "$USAGE"
            exit 1
        ;;
        -d ) # Uso i parametri di default
            inizio
            COMANDO="step ca certificate --san localhost --san localhost.iz0bec.loc localhost.iz0bec.loc cert.pem key.pem"
            generaCertificato
            generaFileCertificato
            verificaCertificato
            exit 0  
        ;;
        -v) #Verifico un certificato
            inizio
            CURPWD=$(pwd)
            shift
            NOMECERT=$1
            verificaCertificato 
            cd "$CURPWD" || exit
            exit
        ;;
        -V) #Verifico un certificato
            inizio
            NOMECERT="localhost"
            verificaCertificato
            NOMECERT="localhost.iz0bec.loc"
            verificaCertificato            
            exit
        ;;
        *) # in tutti gli altri casi
            inizio
            echo -n "# Help"
            echo "$USAGE"
            echo "buon lavoro"  
            exit 1
        ;;
    esac
fi

### genera il certificato
inizio
echo -n "# Generazione nuovo certificato"
echo ""
echo "inserisci il nome del certificato: es. localhost
NB non inserire il dominio premio invio per localhost"
read -r  _NOMECERT
if [ "$_NOMECERT" ]; then
    NOMECERT="$_NOMECERT"
else
    echo "
        se premio invio
        verrà usato localhost
        "
fi

## assumo il dominio
inizio
echo -n "# Generazione nuovo certificato"
echo ""
echo "Inserici il nome del dominio; se premi invio viene usato il dominio di default iz0bec.loc"
read -r _NOMEDOMINIO
if [ "$_NOMEDOMINIO" ]; then
    NOMEDOMINIO="$_NOMEDOMINIO"
else 
    echo "
    viene usato il dominio di default iz0bec.loc
    "
    #NOMEDOMINIO="iz0bec.loc"
fi 

### assumo i nomi alternativi? 
echo "il certificato avra nome alternativi? (Si/No) :"
SN=""
read -r SN
case  "$SN" in   
    s ) # il certificato ha nomi alternativi
        inizio
        echo "Inserici Nome alternativo per intero es. ca.iz0bec.loc "
        SANS=$(ottieniSan)        
        inizio
        echo "Nomi alternativi gia inseriti: $SANS "
        echo "ha altri nomei alternativi? 
        1 ) per nuovo Nuovo nome alternativo ( puoi inserire anche un nuomero ip)
        0 ) per uscire
        "
        read -r SC
        while [ "$SC" -eq 1 ]
        do 
            inizio
            echo "Nomi alternativi gia inseriti: $SANS "
            echo "Inserici Nome alternativo per intero es. ca.iz0bec.loc "
            SANS="$SANS "$(ottieniSan)
            inizio
            echo "Nomi alternativi gia inseriti: $SANS "
            echo "Inserici Nome alternativo per intero es. ca.iz0bec.loc "
            echo "
            0 ) per uscire
            1 ) per nuovo Nuovo nome alternativi ( puoi inserire anche un nuomero ip)
            "
            read -r SC
            if [ "$SC" -ne 1 ] ; then
                SC=0 
            fi
            done        
        ;;

    * ) # tutti gli altri casi
    inizio
    echo -n "# AVVISO"
    echo ""
    echo "Bene OK Abbiamo Scherzato"
    ;;
esac
PARAM="${NOMECERT}.${NOMEDOMINIO} ${SANS} ${FILECERT} ${FILEKEY}"

### genero il gertificato
generaCertificato
### GENERA IL FILE PER RIGENERARE IL CERTIFICATO
# echo $NOMEFILECREACERTIFICATO
generaFileCertificato
cd "$CURPWD" || exit
### Fine script
exit 0

