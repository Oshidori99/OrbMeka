# Organisation de la série 0.1.3 : Launcher et PC

Le plan de la série, version par version, avec les choix déjà faits. À lire avant chaque version, et à mettre à jour dès qu'un choix change.
Cases : [x] fait, [ ] à faire. Le détail reste dans les issues GitHub.

Mis à jour le 25.12.2026. Dernière version publiée : 0.1.3.3.

## Les mots

- **Bureau** : l'écran de départ, avec les applications (Instances, Launcher, Jouer, Rapport de plantage, plus tard Poubelle). Au survol : « Retour au bureau d'OrbMeka », pour ne pas confondre avec celui de Windows.
- **Jeu principal** : le dossier `OrbMeka`. Ce n'est pas une instance ; il ne change jamais de nom ni de place.
- **Instance** : une version du jeu, avec ses propres mondes et ses propres réglages.
- **Trois numéros à part** : le jeu, le launcher, et l'organisation des instances. Les deux derniers augmentent quand leur organisation change.

## 0.1.3.1 et 0.1.3.2 : publiées

- [x] Écran de départ, launcher refait (#251, #192).
- [x] Copies des mondes (#440), téléchargement avec une barre (#273).

## 0.1.3.3 : les instances (#442), publiée le 25.12.2026

- [x] Données séparées pour chaque instance ; les versions installées restent communes.
- [x] Page Instances : créer, renommer, ranger, ouvrir le dossier, corbeille de Windows, vrais dossiers et sous-dossiers.
- [x] Dossiers : `OrbMeka-versions/OrbMeka-instances-1/`, à côté de `OrbMeka` ; un nouveau dossier à chaque nouvelle organisation.
- [x] « NE PAS SUPPRIMER.txt » dans `OrbMeka`.
- [x] Copier un monde d'une instance à une autre ; changer la version d'une instance, ses mondes copiés avant.
- [x] « Attention, zone dangereuse » avant une version trop ancienne.
- [x] Mes mondes : version de création → dernière version jouée.
- [x] Bureau : Instances à gauche, Launcher au milieu avec un petit Jouer dessous, Rapport de plantage à droite.
- [x] Jouer ouvre l'accueil du jeu, plus le dernier monde.

Changements demandés le 25.12 :

- [x] **Entrer** : cliquer sur une ligne la met seulement en surbrillance ; un bouton en image (une porte et un triangle vert, « Entrer » au survol) fait passer dans l'instance, sans lancer le jeu et en restant sur la page. « Tu es ici » sur celle où l'on est. Le triangle vert s'en va de cette page : on joue avec Jouer, sur le bureau.
- [x] **Nouvelle instance** : on n'y entre plus tout seul après sa création.
- [x] **Supprimer** : possible, sauf celle où l'on est, avec un message bien visible : « Tu es dans cette instance, tu ne peux pas la supprimer. » Une image de corbeille à la place de la croix rouge. Essayer la vraie corbeille de Windows.
- [x] **Lieu** : une ligne « Dans : Souvenirs » (l'endroit où l'on a cliqué sur le plus) et un bouton « Changer de lieu », au lieu de toute la liste.
- [x] **Mondes à copier** : écrits « version de création → dernière version jouée », toujours les deux, même si c'est la même.
- [x] **D'où viennent les réglages** (demande du 25.12) : à la création, une ligne montre d'où ils sont copiés, avec « Changer » (le jeu principal, une autre instance ou des réglages neufs ; tout du même endroit). Pas d'étape à part avant (son choix).
- [x] **Des noms de fichiers plus clairs, et un dossier par thème** (choix du 25.12 ; prévu en 0.1.3.4, avancé pour que les instances soient bien rangées dès leur première version). Dans `parametres/` des instances en 0.1.3.3 ou plus ; le jeu principal garde les noms d'avant :
  - `personnage/` : `attributs-du-joueur.json` (avant : `attributs.json`) et `apparence-du-personnage.json` (avant : `personnage.json`)
  - `controles/` : `touches-et-souris.json` (avant : `controles.json`)
  - `video/` : `affichage-et-qualite.json` (avant : `video.json`)
  - `generaux/`, `menus/` : `parametres-generaux.json` et `menus.json`, sans changer de nom
  - `pinceaux/` : `pinceau-en-cours.json`, et `pinceaux-enregistres/` : les dossiers du joueur (un seul niveau, comme dans le jeu), un fichier par pinceau
  - une instance d'une version plus ancienne garde les noms d'avant ; changer de version range tout dans le bon sens, sans rien perdre
- [x] **Copier depuis** : choisir d'où viennent les mondes ; le jeu principal par défaut, puis les autres instances. Les mondes cochés le restent quand on change.
- [x] **Mondes rangés pour la version** (demande du 25.12) : vert (joués en dernier dans celle-ci), vert-jaune (créés dans celle-ci, rejoués depuis dans une plus récente : le moins grave après le vert), bleu (plus anciens), puis un trait et orange ▲ (plus récents). Tous restent visibles et peuvent être cochés, avec un avertissement. Code couleur en mots-clés sous la liste, toujours visible. En haut, le choix du dossier de mondes, « Versions sécurisées » comprises. Pareil pour copier d'une instance à une autre : on choisit d'abord où.
- [x] **Dossiers en trop** : plus de `Godot/app_userdata/OrbMeka` dans une instance ; mondes et réglages directement à côté de `instance.json`. Un lien Windows, dans le dossier du launcher, les montre aux anciennes versions. À essayer avec de vraies anciennes versions ; les instances déjà créées sont copiées, puis converties.
- [x] **Croix** : croix blanche sur fond rouge, en haut à droite, dans Instances, dans Launcher et dans les menus du jeu : retour au bureau. Sur le bureau, elle ferme OrbMeka. La flèche à gauche reste : elle revient une page en arrière.
- [x] **Ouvrir le dossier** : un seul bouton en haut, à gauche du dossier avec un plus, pour toutes les instances ; seul le jeu principal garde le sien. Son image : un dossier avec une pastille bleue et un triangle blanc, comme sur une vidéo.
- [x] **Paramètres du bureau et de ses applications** (demande du 25.12) : un engrenage en haut à gauche du bureau, d'Instances, de Launcher et de Rapport de plantage ; une page vide pour l'instant (retour par la flèche, Échap ou la croix). Un dossier vide pour chacun dans `OrbMeka-versions/OrbMeka-parametres/` : `bureau`, `instances`, `launcher`, `rapport-de-plantage`. Ce qu'il y aura dedans : versions futures.
- [x] **Dernière instance ouverte** : retenue dans `derniere-instance-ouverte.json` (avant : `instances.json`, trop proche de `instance.json`).
- [x] **Arrêt au premier lancement** : ajouter la correction faite à part (un petit fichier Windows à côté du jeu ; 0 arrêt sur 60 avec, 15 sur 60 sans). Accord donné le 25.12.
- [x] **Quitter le jeu** (demande du 25.12) : enregistre et ramène au bureau ; la croix rouge du bureau ferme OrbMeka. Pas de bouton en plus.
- [x] Numéro, notes, documentation, tous les tests GitHub, images montrées à l'utilisateur, puis son accord avant de publier.

## 0.1.3.4 : de vrais dossiers de mondes (#441), effort extra

Rappeler à l'utilisateur de passer en « extra » avant de commencer.

Règle du 25.12 (CLAUDE.md, « Sécurité des données du joueur ») : la nouvelle organisation des dossiers va dans les instances (`OrbMeka-versions`) ; le jeu
principal (`OrbMeka`) garde la sienne. Le dossier reste `OrbMeka-instances-1`. À confirmer avec l'utilisateur : ce que le jeu principal montre alors dans Mes mondes.

- [ ] Des dossiers et sous-dossiers dans `mondes/`, visibles dans l'explorateur ; un monde est reconnu à son `monde.json`.
- [ ] Propriétés d'un dossier, gardées dans un `dossier.json`, valables pour ses sous-dossiers :
  - « Versions sécurisées principale » : un seul ; les anciens mondes y vont tout seuls ; on peut en changer.
  - « Versions sécurisées » : autant qu'on veut, remplis à la main.
  - « Protégé » : protège de tout (suppression, autres versions).
- [ ] Un monde rangé dans un sous-dossier ne reste jamais dans `worlds.json` : une ancienne version le recréerait vide.
- [ ] À décider : ranger les copies de sécurité hors du dossier de chaque monde.
- [ ] Des noms plus clairs pour les fichiers des mondes (`worlds.json`, `mondes-versions.json`…) : à proposer avec les vrais dossiers.
- [ ] **Des dossiers où le joueur met ses propres fichiers** (idée du 25.12) : par exemple `personnage/`, pour choisir un personnage qu'il a fait lui-même,
      et de même pour les autres thèmes. La place des dossiers est prête depuis la 0.1.3.3 ; choisir ses propres personnages dans le jeu viendra plus tard (à
      rapprocher des mods, #443).
- [ ] Renommer sans rien perdre : une copie d'abord. Les anciennes versions ne connaissent que les anciens noms : le launcher les leur remet avant de les
      lancer, puis reprend leurs changements au retour. À essayer avec de vraies anciennes versions.

## 0.1.3.5 : la Poubelle (#444)

- [ ] Une application sur le bureau, sous Rapport de plantage (la colonne de droite est coupée en deux).
- [ ] Dedans : les instances et les mondes supprimés, avec image, nom, date et taille.
- [ ] Remettre à sa place, effacer pour toujours (avec confirmation), tout vider ; la place utilisée est écrite en bas.
- [ ] Au bout de 60 jours, chaque chose s'efface toute seule (choix de l'utilisateur, 25.12) ; le joueur règle le nombre de jours. Conseillé, à confirmer : les jours restants écrits sous chaque chose, et un choix « Jamais ».
- [ ] Elle remplace la corbeille de Windows pour les instances.
- Limites : un monde supprimé dans une ancienne version n'y va pas ; les versions du jeu non plus, on peut les retélécharger.

## Après la 0.1.3.4, numéro à fixer : un launcher par instance (#445)

Demande du 25.12. Aujourd'hui, les versions installées sont communes à toutes les instances.

- [ ] Dans une instance, le launcher ne montre que ses versions, avec un bouton pour en ajouter une.
- [ ] Dans son dossier, un sous-dossier par version, avec son OrbMeka.exe.
- [ ] Conseillé, à confirmer : une seule version active à la fois, les mondes copiés avant d'en changer ; le même fichier montré à plusieurs endroits
      (liens de Windows), pour ne pas prendre 150 Mo par version et par instance. À essayer d'abord.
- [ ] Un double-clic sur cet OrbMeka.exe doit ouvrir les mondes de l'instance, pas ceux du jeu principal. À voir avec le launcher séparé (#237).
- [ ] Un numéro de plus pour l'organisation des instances ; celles d'avant sont copiées, puis adaptées.

## 0.1.3.6 : chargement, pinceau et pause

Tous les tests GitHub.

- [ ] Barre de chargement régulière (#408).
- [ ] Pinceau : le clic droit (une partie de #439, petits angles et formes).
- [ ] Menu pause : sauvegarder, sauvegarder et quitter, quitter sans sauvegarder (#196) ; sauvegarde automatique (#197).
- Pas de croix dans le menu pause (choix du 25.12) : on ne quitte le jeu que depuis son accueil, jamais d'un clic pendant une partie.

## Ensuite, dans la série

- [ ] **0.1.3.7 : profils de joueurs** (#271). Peut passer avant la 0.1.3.6 si l'utilisateur préfère. À décider : les mondes sont-ils partagés entre les profils ?
- [ ] **Rapport de plantage** (#313) : la page reste vide tant que l'utilisateur n'a pas décidé son contenu.
- [ ] **Launcher séparé du jeu** (#237), effort extra : un petit programme à part, qui se met à jour tout seul.
  - [ ] **Et les instances avec lui** (demande du 25.12) : ouvrir directement une instance depuis Windows, sans passer par le jeu, naviguer dedans
        (mondes, réglages), puis choisir la version à ouvrir. À décider : un seul programme pour les deux (conseillé), ou deux.
- [ ] **Effets préparés à l'export** (#410) : à revoir, le premier lancement étant corrigé autrement. Seulement quand l'utilisateur n'est pas devant son PC.
- [ ] **Jouer sur téléphone** (#168) : en fin de série.

## Plus tard, hors de la série

- **Mods** (#443) : un dossier `mods` dans chaque instance, directement à côté de `mondes`, `parametres` et `instance.json`. Le jeu doit d'abord savoir les lire, sans danger pour le PC du joueur.
