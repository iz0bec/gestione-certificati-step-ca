# Gestione certificati siti web di sviluppo o produzione

***

## installa step

- **mac os**
  `brew install step`
- **linux**
  - debian

    ```bash
        wget https://dl.smallstep.com/gh-release/cli/docs-ca-install/v0.24.2/step-cli_0.24.2_amd64.deb
        sudo dpkg -i step-cli_0.24.2_amd64.deb
    ```

  - ubuntu
    come ***debian***
- **Windows**
  - **Winget package**
    `winget install Smallstep.step-ca`
  - **scoop package**

    ```powershell
        scoop bucket add smallstep https://github.com/smallstep/scoop-bucket.git
        scoop install smallstep/step
        scoop install smallstep/step-ca
    ```

### inizializza step

```bash
step ca bootstrap --ca-url https://ca.iz0bec.info --fingerprint  2bb7c2a8e7dab3cfc22c5f5d7b720914b41ee9a9a2ad5c5ee291c05943bd2a3f
 ```

 se stai usando mac os usa questo comando

 ```bash
step ca bootstrap --ca-url https://ca.iz0bec.loc --fingerprint  2bb7c2a8e7dab3cfc22c5f5d7b720914b41ee9a9a2ad5c5ee291c05943bd2a3f --install
 ```
#### metodo 1

> per firefox importare il file posto in dopo che hai clonato questo repository  `root_cert/root.crt` nello store dei certificati. per trustare la ca.
>
> altrimenti scaricalo dal questo sito e importalo.

#### metodo 2

aprire un terminale

```bash
mkdir temp
cd temp
 step ca roots roots.pem
 step certificate install --all  roots.pem

```


### **verficare la corretta installazione di step**

 ```bash
     step ca health
 ```

 se il comando restituisce:

 `$ ok`

**N.B:**

> *significa che è tutto ok altrimenti qualcosa è andato storto.*
> rivedere i passaggi.
> puoi controllare il [Tutorial on-line di smallstep](https://smallstep.com/docs/step-ca/installation/)

**Nota:**
> I certificati sono gestiti dalla ca:
> raggiungibile
> dall'esterno:
>
>
> [https://ca.iz0bec.info](https://ca.iz0bec.info/health)
>
> dall interno:
>
> [https://ca.iz0bec.loc](https://ca.iz0bec.loc/health)

## clonare questo repository

aprire un nuovo terminale e creare una nuova directori docontenere il clone dello script io ho creato nella mia home una directory che ho chiamato svilupppo

```bash
mkdir sviluppo
```

se direcory esiste salto il passaggio della creazione e ci entro

```bash
cd sviluppo
```

### clono il repository

```bash
git clone http://mygitlab.iz0bec.info/sbart64/gestione-certificati.git
cd gestione-certificati
```

## posso procere con la generazione di nuovi certificati

```bash
./nuovo-certificato.sh
````

esempio:

```bash
$ cd ~/sviluppo/certificati
$ ./nuovo-certificato.sh
come si chiamera il certificato che vuoi creare?: pippo
$ cd certs/pippo.iz0bec.loc
```

adeguare il file `new-cert.sh` alle esigenze seguendo le istruzione entro-contenute

```bash
nano new-cert.sh
```

salvare e lanciare:

```bash
 ./new-cert.sh
```

```bash
✔ Provisioner: info@iz0bec.info (JWK) [kid: mJbBCI3E7qDSgzRCkoC6wQn9OAmvuvwlQxk8Ci8Vchk]
Please enter the password to decrypt the provisioner key:
✔ CA: https://ca.iz0bec.loc
✔ Certificate: cert.pem
✔ Private Key: key.pem
```

## Copiare i certificati sulla destinazione d'uso

 I cerrtificati da copiare sono `cert.pem` e `key.pem`
per verificare la giusta corrispondeza dei certificati usare:

```bash
step certificate inspect cert.pem
```

all'interno della directory del certificato
