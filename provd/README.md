# Astrea - provd : blocs Yealink pour Astrea Admin Tools

Script d'installation des blocs Astrea (v6) dans les templates personnalisés
des plugins provd `wazo-yealink-*` d'une stack Wazo. Ces blocs appliquent sur
les appareils les réglages faits dans le plugin Portal « Astrea Admin Tools » :

| Template | Contenu du bloc |
|---|---|
| `base.tpl` (postes) | touches ligne et leurs étiquettes (BLF Manager : options provd `astrea_linekeys` / `astrea_linelabels`), affichage adaptatif des contacts, écran non réveillé par les changements d'état des BLF (`features.blf_active_backlight.enable = 0`, depuis v6), paramètres Phone Manager (`astrea_params`) |
| `base-dect.tpl` (bases DECT, plugin v87) | paramètres Phone Manager (`astrea_params`) |

## Utilisation (sur la stack, en root)

```bash
curl -fsSLO https://briceaesir.github.io/astrea-wazo-plugins/provd/astrea-provd.sh
sha256sum astrea-provd.sh     # comparer avec la valeur ci-dessous
less astrea-provd.sh          # relire avant d'exécuter
sudo bash astrea-provd.sh --dry-run
sudo bash astrea-provd.sh
```

SHA-256 de la version publiée : `0aefafddb5d66e82364c32c9f87422d9fa419ab2c80469749108231e83e95b6d`

Options :

| Option | Effet |
|---|---|
| `--dry-run` | Montre les différences, n'écrit rien |
| `--plugin wazo-yealink-v87` | Un seul plugin (sinon tous les `wazo-yealink-*`) |
| `--remove` | Retire les blocs Astrea (retour aux templates sans Astrea) |
| `--no-regen` | N'appelle pas la régénération des fichiers des appareils |
| `--regen-all` | Régénère les fichiers de tous les appareils Yealink, même si aucun template n'a changé |

Comportement :

- contrôle avant écriture : les blocs sont rendus par Jinja (Python de la
  stack) avec un appareil fictif ; en cas d'erreur, rien n'est écrit ;
- idempotent : tout ancien bloc Astrea (v1 à v6) est remplacé ;
- sauvegarde horodatée de chaque template modifié (`<template>.astrea-AAAAMMJJ-HHMMSS`) ;
- sans template personnalisé, copie d'abord celui du plugin (procédure Wazo) ;
- abandonne si la première ligne du fichier change (l'appareil rejetterait sa configuration) ;
- régénère ensuite les fichiers de tous les appareils des plugins modifiés, tous clients de la stack (API provd officielle `POST /pg_mgr/reload`, clé de service `wazo-provd-cli` de la stack, lisible par root seulement ; clé et token passés à curl sans apparaître dans `ps`) ; les appareils prennent leur nouveau fichier à leur prochaine synchronisation ou à leur prochain provisionnement ; en cas d'échec, le script indique la marche à suivre à la main.

Après installation, contrôler un appareil :
`head -n 1 /var/lib/wazo-provd/plugins/<plugin>/var/tftpboot/<mac>.cfg` doit
commencer par `#!version`.

À refaire après l'installation d'un nouveau plugin provd Yealink (les templates
personnalisés ne sont pas recopiés) ; une désinstallation du plugin efface son
dossier, templates compris.

Ancien script `astrea-provd-linekeys.sh` (bloc v4, touches ligne seulement) :
remplacé par celui-ci, qui reprend les touches ligne à l'identique.
