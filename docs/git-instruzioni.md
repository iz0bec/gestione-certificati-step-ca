# Istruzione GIT

## istruzioni da shell

Puoi anche caricare file esistenti dal tuo computer seguendo le istruzioni riportate di seguito.
Configurazione globale di Git

```bash
 git config --global user.name "Bartolomeo SANTORO"
 git config --global user.email "sbart64@iz0bec.info"
```

## Crea un nuovo archivio

```bash
git clone http://mygitlab.iz0bec.info/sbart64/gestione-certificati.git
cd gestione-certificati
git switch --create main
touch README.md
git add README.md
git commit -m "add README"
git push --set-upstream origin main
```

## Effettua il push di una cartella esistente

```bash
cd existing_folder
git init --initial-branch=main
git remote add origin http://mygitlab.iz0bec.info/sbart64/gestione-certificati.git
git add .
git commit -m "Initial commit"
git push --set-upstream origin main
```

## Effettua il push di un repository Git esistente

```bash
cd existing_repo
git remote rename origin old-origin
git remote add origin http://mygitlab.iz0bec.info/sbart64/gestione-certificati.git
git push --set-upstream origin --all
git push --set-upstream origin --tags
```
