# Organisation des versions

Comment les versions d'OrbMeka sont numérotées, regroupées, testées et publiées, et ce qui a changé depuis le début. Les nouveautés du jeu, elles, sont dans l'historique des versions.

## Au début (0.0.1 à 0.0.3.21)

- **Numéros** : 0.0.1 est le premier prototype. Chaque ajout, même petit, donne une version : 0.0.1.1, 0.0.1.2… Une correction reçoit parfois un chiffre de plus, comme 0.0.2.11.2.
- **Séries** : les versions 0.0.2 et 0.0.3 forment deux séries. L'historique marque seulement leur fin.
- **Publication** : tout est fait à la main, sur une seule branche. Les versions d'avant 0.0.2.6 n'ont pas de téléchargement : elles sont seulement dans l'historique.

## À partir de la 0.0.3.22 : des versions fabriquées toutes seules

- **Deux branches** : le travail en cours est sur « dev » ; « main » ne reçoit que les versions validées.
- **Releases** : pour chaque version validée, GitHub fabrique le jeu pour Windows et pour le Web, et les met à télécharger dans une Release. Les versions depuis 0.0.2.6 ont été refaites de la même façon.
- **Tests** : GitHub lance tous les tests à chaque envoi du travail en cours.

## À partir de la 0.0.4 : une série, un thème

- **Séries** : chaque série a un thème, écrit dans l'historique : menus (0.0.4), monde (0.0.5 et 0.0.6), inventaire (0.0.7), fabrication et survie (0.0.8), animaux (0.0.9).
- **Launcher** : sur Windows, il télécharge et ouvre les versions publiées, même anciennes.

## À partir de la 0.0.4.18 : un projet public

- **Code** : il peut être lu par tout le monde sur GitHub. Tous les droits restent réservés.
- **Launcher** : il télécharge les versions sans compte GitHub.

## À partir de la 0.0.5.36 : deux pages Web

- **Page d'essais** : elle est privée et reçoit le travail en cours.
- **Page du jeu** : elle ne reçoit que les versions publiées.

## À partir de la 0.0.6.2 : une Release pour plusieurs versions

- **Rythme** : une Release toutes les 4 versions environ. Les versions entre deux gardent leur numéro et leurs nouveautés dans l'historique, sans téléchargement.
- **Tests** : pour chaque version, ceux de ce qui a changé ; tous les tests au moment de publier.

## À partir de la 0.0.8.23 : chaque version publiée

- **Rythme** : une Release par version, jusqu'à la 0.1.1.1.
- **Tests** : ceux de ce qui a changé à chaque version, et tous les tests une version sur 5 environ.

## À partir de la 0.1.1.1 : des numéros de série plus longs

- **Numéros** : la 0.1 est une étape, « Enfin un jeu (presque) », faite de plusieurs séries : 0.1.1, 0.1.2, 0.1.3… Dans 0.1.2.1, la série est 0.1.2 et la version est la première de cette série.
- **Séries** : chacune a son thème et sa liste de tâches dans le projet GitHub. Depuis la 0.1.2.1, une série a 20 tâches au plus (avant : 11 à 12) ; au-delà, elle est coupée.

## À partir de la 0.1.1.2 : plus de nouveautés par version

- **Taille** : une version contient en général 5 à 8 points, moins pour de petites corrections.
- **Rythme** : jusqu'à la 0.1.2.2, une Release pour 2 versions.
- **Tests** : ceux de ce qui a changé à chaque version ; tous les tests doivent réussir avant une Release.
- **Notes de version** : un point précis par nouveauté. Le texte d'une Release reprend toutes les versions depuis la précédente.
- **Sans Release** : une version entre deux est dans l'historique, mais pas dans le launcher.

## À partir de la 0.1.2.3 : une Release à chaque version

- **Rythme** : chaque version finie est publiée, donc dans le launcher et sur la page du jeu.
- **Tests** : ceux de ce qui a changé à chaque version ; tous les tests une version sur 3, à la fin d'une série et pour la correction d'un bug grave.

## À partir de la 0.1.2.5 : le launcher avant la sauvegarde

- **Séries** : la 0.1.3 est maintenant « Launcher et PC » et la 0.1.4 « Sauvegarde et chargement » (avant : l'inverse). Les autres séries gardent leur numéro.

## À partir de la 0.1.3.3 : trois numéros

- **Le jeu** : son numéro ne change pas de forme (0.1.3.3).
- **Le launcher** : il a son propre numéro, un simple chiffre, à partir de 1. Il augmente quand le launcher change d'organisation.
- **Les instances** : l'organisation de leurs dossiers a aussi son numéro, à partir de 1. Quand elle change, les nouvelles instances vont dans un nouveau dossier, et les anciennes restent où elles sont.
- **Où les voir** : en bas de la page Instances.

## À partir de la 0.1.3.4 : les mondes d'une instance suivent sa version

- **Le jeu principal** : rien ne change. Ses mondes restent où ils étaient, et ses fichiers gardent leurs noms.
- **Une instance en 0.1.3.4 ou plus** : ses mondes sont dans de vrais dossiers, et ses copies de sécurité à part.
- **Une version du jeu plus ancienne dans une instance** : avant de la lancer, le launcher de la 0.1.3.4 ou plus copie les mondes, puis les remet là où elle les cherche. Au retour, chacun revient dans son dossier. Le launcher de la 0.1.3.3 ne le fait pas.
- **Dossiers protégés** : leurs mondes ne bougent pas. Une version plus ancienne que la 0.1.3.4 ne les voit pas.
- **Numéro** : l'organisation des instances garde le numéro 1. Les instances déjà créées restent dans le même dossier.

## À partir de la 0.1.3.5 : un launcher par instance

- **Le launcher** : il passe au numéro 2. Chaque instance a le sien, avec ses propres versions du jeu ; celui du jeu principal garde les siennes.
- **Une instance n'a plus une seule version du jeu** : elle en a autant qu'on veut, avec les mêmes mondes. Ils sont copiés avant chaque changement de version.
- **Anciennes versions du jeu** : celles d'avant la 0.1.3.5 ne savent pas dans quelle instance elles sont. Dans une instance, elles se lancent seulement avec le launcher, et si le joueur l'autorise.
- **Numéro** : l'organisation des instances garde le numéro 1. Leur dossier ne porte plus la version du jeu dans son nom.
- **Où voir les numéros** : sous le nom de chaque instance, page Instances.

## À partir de la 0.1.3.6 : « Mon jeu »

- **Les nouvelles versions du jeu** jouent dans une instance par défaut, « Mon jeu ». Il n'y en a qu'une : les versions suivantes s'y ajoutent, avec les mêmes mondes, copiés avant chaque changement de version.
- **Le jeu principal** s'appelle maintenant « Anciennes versions du jeu » : ses mondes et ses fichiers ne bougent pas, et les versions du jeu jusqu'à la 0.1.3.5 les ouvrent comme avant. La 0.1.3.6 et les suivantes ne les ouvrent plus : le joueur peut copier ses mondes dans « Mon jeu ».
- **La Poubelle** : les mondes et les instances supprimés y restent 60 jours par défaut ; le joueur peut choisir de 7 jours à toujours. Une ancienne version du jeu ne s'en sert pas.
- **« Réparer »** : une application du bureau, sous « Instances ». Il ne change rien sans un clic, fait une copie avant, et n'efface rien.
- **Un dossier « OrbMeka-bureau »**, à côté d'« OrbMeka » : les instances (avant : dans « OrbMeka-versions »), les sauvegardes, les paramètres du bureau et un dossier par application.
- **Les versions du jeu d'une instance** sont dans son dossier « launcher », puis « versions ».
- **Les copies de sécurité de ses mondes** sont dans « copie-des-mondes » (avant : « mondes-copies »). Une instance en 0.1.3.4 ou 0.1.3.5 garde l'ancien nom.
- **Plus de nouveau dossier à chaque organisation** : les fichiers sont mis à leur nouvelle place, et « organisation.json » garde l'histoire, avec les dates.
- **Numéros** : celui du launcher n'est plus affiché. L'organisation des instances garde le numéro 1.
- **Sur le Web** : il n'y a toujours pas d'instances. Leurs menus s'y ouvrent, seulement à regarder, avec des exemples.

## À partir de la 0.1.3.7 : les anciens fichiers, et un launcher assez récent

- **Mettre à jour les anciens fichiers** : une liste de règles dit où chaque version du jeu rangeait ses fichiers, et où est leur place maintenant. Le jeu les range à son départ, et « Réparer » montre ce qui reste.
- **« Attention »** : avant de changer des dossiers de place, le jeu prévient et propose de tout sauvegarder. Rien ne bouge avant la réponse du joueur.
- **Numéros** : celui de l'organisation augmente seulement quand des fichiers changent vraiment de place. La 0.1.3.7 garde ceux de la 0.1.3.6.
- **Une version du jeu peut demander un launcher assez récent** : son historique le dit, avec « (launcher X.Y.Z ou plus) ». Un launcher plus ancien refuse alors de la télécharger ou de la lancer, et propose de se mettre à jour. Ceux d'avant la 0.1.3.7 ne savent pas refuser.
- **« Réparer » un autre dossier** : le dossier choisi n'est jamais changé. Une copie est réparée, et devient une nouvelle instance.

## À partir de la 0.1.3.8 : une sauvegarde de tout avant une version risquée

- **Un zip de tout OrbMeka** se fait tout seul avant une version du jeu risquée : elle a un panneau d'attention, ou elle est plus ancienne que la dernière jouée à cet endroit.
- **Où** : le joueur choisit, toujours hors des dossiers d'OrbMeka. Les 10 derniers sont gardés.
- **« Réparer »** sait reprendre ce zip, et peut aussi poser une copie réparée à part, sans rien mettre dans le jeu.
- **Numéros** : la 0.1.3.8 garde ceux de l'organisation des fichiers.

## À partir de la 0.1.3.9 : OrbMeka Bureau, un programme à part

- **Deux programmes sur Windows** : le jeu (OrbMeka.exe) et OrbMeka Bureau (OrbMeka-Bureau.exe), avec les instances, le launcher, la Poubelle et « Réparer ». Avant, tout était dans le jeu.
- **Le jeu seul suffit pour jouer** : il s'ouvre sur son accueil, avec les mêmes mondes. OrbMeka Bureau se télécharge à part ; il le faut pour les instances, les autres versions du jeu, la Poubelle et « Réparer ».
- **Deux numéros** : OrbMeka Bureau et chacune de ses applications commencent à 0.1. Leurs notes de mise à jour sont à part de celles du jeu.
- **Changer de version d'OrbMeka Bureau** : vers une plus récente ou une plus ancienne, dans ses paramètres. Une version du bureau vient avec ses applications de ce moment-là.
- **Une Release** contient maintenant le jeu pour Windows, le jeu pour le Web et OrbMeka Bureau.
- **Numéros** : la 0.1.3.9 garde ceux de l'organisation des fichiers. « OrbMeka-bureau » a deux dossiers de plus, « programme » et « moteur ».
- **Sur le Web** : rien ne change.

## À partir de la 0.1.3.10 : un panneau d'attention seulement quand il le faut

- **Panneau d'attention** : une version du jeu n'en a un que si elle range tes fichiers autrement. Avant, toutes celles de la série 0.1.3 en avaient un. OrbMeka Bureau 0.1 et les launchers plus anciens le montrent encore.
- **« Tout sauvegarder »** fait un zip, au même endroit que les zips automatiques. Il ne s'efface jamais tout seul et ne compte pas dans le nombre de zips gardés, qui se choisit maintenant dans « Stockage ».
- **Numéros** : la 0.1.3.10 garde ceux de l'organisation des fichiers. OrbMeka Bureau passe de 0.1 à 0.2, comme ses applications ; « Mods » commence à 0.1.

## À partir d'OrbMeka Bureau 0.3 : il peut sortir seul

- **OrbMeka Bureau** peut avoir une nouvelle version sans nouvelle version du jeu, et l'inverse : le jeu peut changer de version, et OrbMeka Bureau garder la sienne.
- **Où le trouver** : dans la Release de la dernière version du jeu. Le lien de téléchargement ne change pas et donne toujours l'OrbMeka Bureau le plus récent.
- **Un numéro, un seul programme** : un numéro d'OrbMeka Bureau déjà publié n'est jamais refait. La version du jeu suivante reprend le même fichier.
- **Tags** : « v » et un numéro pour le jeu (v0.1.3.10), « bureau- » et un numéro pour OrbMeka Bureau (bureau-0.3).
