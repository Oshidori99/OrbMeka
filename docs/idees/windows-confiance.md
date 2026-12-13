# Faire accepter OrbMeka.exe par Windows (13.12)

Le programme n'est pas signé : Windows (SmartScreen, Smart App Control) et les antivirus bloquent les programmes
inconnus venus d'internet.

## Fait
- Icône OrbMeka dans le programme (déjà le cas, vérifié sur 0.0.9.21).
- Éditeur « Oshidori99 », description et copyright dans l'export Windows (export_presets.cfg) : vérifiés dans le programme de 0.0.9.22 (clic droit sur OrbMeka.exe → Propriétés → Détails).

## Signaler une version à Microsoft (gratuit, par l'utilisateur, à chaque version)
1. Ouvrir https://www.microsoft.com/en-us/wdsi/filesubmission et se connecter (compte Microsoft).
2. Choisir « Software developer », produit « Microsoft Defender Smartscreen » (et « Microsoft Defender Antivirus »
   si l'antivirus l'a mis en quarantaine).
3. Envoyer le zip Windows de la Release (moins de 500 Mo) et cocher « Incorrectly detected / I believe this file is clean ».
4. Texte à coller :

   > OrbMeka is a free indie building and exploration game I develop myself with the Godot engine (open
   > engine, MIT licence). The executable is built automatically by GitHub Actions from my public repository
   > https://github.com/Oshidori99/OrbMeka and published on its Releases page and on itch.io. It is not signed
   > yet. Friends cannot run it because SmartScreen blocks it. Please review it and remove the block.

Empreintes de 0.0.9.22 (pour vérifier le bon fichier) :
- OrbMeka-0.0.9.22-windows.zip : SHA256 8E12C362E1D5BC534846838B3490F35A66311A8FFDBBAE13C368CE29030CD424
- OrbMeka.exe : SHA256 F3BB85EDD2E76D4898359B98AEEC1A4B84220872AE7A9DB9518A7B03B7A6B970

## Signer (la vraie solution, payante) : vérifié le 13.12
- Service de signature de Microsoft (« Artifact Signing », ex-Trusted Signing, environ 10 $ par mois) :
  **pas pour un particulier en Suisse** (particuliers : seulement États-Unis et Canada ; en Suisse, seulement
  les entreprises).
- Reste : un certificat « OV » d'une autorité classique, à son nom, environ 200 à 400 CHF par an, avec
  vérification d'identité ; il se garde aujourd'hui sur une clé matérielle ou un service en ligne de l'autorité
  (à choisir pour qu'il marche dans l'Action Build). Ensuite : signature automatique de chaque version dans
  build.yml, secret dans GitHub (jamais lu par Claude).
- Gratuit seulement pour les projets à licence libre (SignPath) : non, le dépôt est « tous droits réservés ».
