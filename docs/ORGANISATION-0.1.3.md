# Organisation de la série 0.1.3 : Launcher et PC

Le plan de la série, version par version, avec les choix déjà faits. À lire avant chaque version, et à mettre à jour dès qu'un choix change.
Cases : [x] fait, [ ] à faire. Le détail reste dans les issues GitHub.

Mis à jour le 30.12.2026. Série finie : la 0.1.3.11, sa dernière version du jeu, est publiée depuis le 30.12. OrbMeka Bureau 0.3 est sorti seul le 29.12, sans nouvelle version du jeu (son choix, 28.12).

## Les mots

- **Bureau** : l'écran de départ, avec les applications (Instances, Launcher, Jouer, Rapport de plantage, Poubelle). Au survol : « Retour au bureau d'OrbMeka », pour ne pas confondre avec celui de Windows.
- **Jeu principal** : le dossier `OrbMeka`, « Anciennes versions du jeu » à l'écran depuis la 0.1.3.6. Ce n'est pas une instance ; il ne change jamais de nom ni de place.
- **« Mon jeu »** : l'instance par défaut, où jouent la 0.1.3.6 et les suivantes.
- **Instance** : une version du jeu, avec ses propres mondes et ses propres réglages.
- **Trois numéros à part** : le jeu, le bureau avec ses applications (#457, 26.12 : il remplace celui du launcher et continue son compte, 3 en 0.1.3.6 ; seulement dans les fichiers, jamais à l'écran), et l'organisation des instances. Toujours dire de laquelle on parle : « version du jeu », « launcher » ou « instance » (demande du 25.12). Les deux derniers augmentent quand leur organisation change.

## 0.1.3.1 et 0.1.3.2 : publiées

- [x] Écran de départ, launcher refait (#251, #192).
- [x] Copies des mondes (#440), téléchargement avec une barre (#273).

## 0.1.3.3 : les instances (#442), publiée le 25.12.2026

- [x] Données séparées pour chaque instance ; les versions installées restent communes.
- [x] Page Instances : créer, renommer, ranger, ouvrir le dossier, corbeille de Windows, vrais dossiers et sous-dossiers.
- [x] Dossiers : `OrbMeka-versions/OrbMeka-instances-1/`, à côté de `OrbMeka` ; un nouveau dossier à chaque nouvelle organisation (changé en 0.1.3.6 : `OrbMeka-bureau/instances`, un numéro suffit).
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
- [x] **Paramètres du bureau et de ses applications** (demande du 25.12) : un engrenage en haut à gauche du bureau, d'Instances, de Launcher et de Rapport de plantage ; une page vide pour l'instant (retour par la flèche, Échap ou la croix). Un dossier vide pour chacun dans `OrbMeka-versions/OrbMeka-parametres/` : `bureau`, `instances`, `launcher`, `rapport-de-plantage`. Ce qu'il y aura dedans : versions futures. Depuis la 0.1.3.6 : dans `OrbMeka-bureau/` (#463).
- [x] **Dernière instance ouverte** : retenue dans `derniere-instance-ouverte.json` (avant : `instances.json`, trop proche de `instance.json`).
- [x] **Arrêt au premier lancement** : ajouter la correction faite à part (un petit fichier Windows à côté du jeu ; 0 arrêt sur 60 avec, 15 sur 60 sans). Accord donné le 25.12.
- [x] **Quitter le jeu** (demande du 25.12) : enregistre et ramène au bureau ; la croix rouge du bureau ferme OrbMeka. Pas de bouton en plus.
- [x] Numéro, notes, documentation, tous les tests GitHub, images montrées à l'utilisateur, puis son accord avant de publier.

## 0.1.3.4 : de vrais dossiers de mondes, dans les instances (#441), effort extra

Nouveau chat, Opus. Rappeler à l'utilisateur de passer en « extra » avant de commencer. Pas de code avant son « vas-y ».

Choisi par l'utilisateur (25.12) :

- [x] **Le jeu principal (`OrbMeka`) reste exactement comme avant** : ses mondes ne bougent pas, Mes mondes y garde ses trois listes, les anciennes versions du jeu
      continuent de tout y voir. Les vrais dossiers n'existent que dans les instances, toujours dans `OrbMeka-instances-1` (CLAUDE.md, « Sécurité des données du joueur »).
- [x] La 0.1.3.3 n'est ni refaite, ni retirée de GitHub.
- [x] Des dossiers et sous-dossiers dans `mondes/`, visibles dans l'explorateur ; un monde est reconnu à son `monde.json`.
- [x] Propriétés d'un dossier, gardées dans un `dossier.json`, valables pour ses sous-dossiers :
  - « Versions sécurisées principale » : un seul ; les anciens mondes y vont tout seuls ; on peut en changer.
  - « Versions sécurisées » : autant qu'on veut, remplis à la main.
  - « Protégé » : suppression refusée dans le jeu, copie avant chaque partie, jamais modifié par une autre version que la sienne (on y joue sur une copie).

Confirmé par l'utilisateur (25.12, « vas-y ») :

- [x] Les copies de sécurité hors du dossier de chaque monde : `mondes-copies/<monde>/` (depuis la 0.1.3.6 : `copie-des-mondes/<monde>/`). Une version plus ancienne qui supprime un monde n'efface plus ses copies, et
      leur adresse reste courte.
- [x] Rangement automatique : seulement les anciens mondes posés directement dans `mondes/` ; un monde rangé par le joueur ne bouge jamais tout seul.
- [x] « Versions sécurisées » non principale : une image d'horloge, ses mondes jamais cachés, et elle peut devenir la principale.
- [x] Renommer le dossier d'un monde dans l'explorateur renomme le monde.
- [x] Copier depuis le jeu principal : un bouton « Tout cocher », et chaque monde garde sa place (« Versions sécurisées »…).
- [x] Tous les tests GitHub dès cette version : elle touche tous les mondes d'une instance.
- [x] `mondes-versions.json` reste, avec seulement les noms des mondes rangés dans des dossiers (jamais une vraie ligne de monde) : le launcher de la 0.1.3.3 compte alors
      juste. Sans lui, il écrirait « aucun monde » pour une instance pleine, qu'on pourrait mettre à la corbeille en la croyant vide. Grâce à lui, l'organisation reste au numéro 1.
- [x] Un dossier ne peut pas s'appeler « copies » : la 0.1.3.3 prendrait ses mondes pour des copies et proposerait de les supprimer. Fait dans l'explorateur, il est montré et le
      jeu propose de le renommer.
- [x] « copies », « zones » et « eau » refusés comme nom d'un monde ou d'un dossier, dans une instance (idée de l'utilisateur, 25.12) ; le message propose « copies- ».
- [x] « Protégé » : la copie avant chaque partie se fait sans question, et toutes sont gardées.
- [x] Dans une instance, « Dossiers sécurisés » et « Ranger les anciens mondes » (Paramètres généraux) disparaissent : les propriétés des dossiers les remplacent.

Noms des fichiers, dans une instance (liste montrée le 25.12) :

| Avant | En 0.1.3.4 |
|---|---|
| `mondes-versions/` | `mondes/Versions sécurisées/` |
| `mondes-versions.json` | gardé, seulement des noms, pour le launcher de la 0.1.3.3 |
| `mondes-securises.json` et `mondes-securises/` | `mondes/Sécurisés/`, « Protégé » (seulement s'il contient des mondes) |
| `mondes-dossiers.json` | disparaît : de vrais dossiers, leurs propriétés dans `dossier.json` |
| `mondes/<monde>/copies/` | `mondes-copies/<monde>/` (depuis la 0.1.3.6 : `copie-des-mondes/<monde>/`) |
| `worlds.json` | gardé, seulement pour les mondes directement dans `mondes/` : les autres versions du jeu ne cherchent que ce nom |
| dans un monde : `monde.json`, `joueur.json`, `objets.json`, `zones/`… | inchangés : une autre version ouvrirait sinon le monde sans ses objets |

Dangers connus, à essayer :

- [x] Un monde rangé dans un sous-dossier ne reste jamais dans `worlds.json` (ni dans `mondes-versions.json`) : une ancienne version le recréerait vide. L'enlever de la
      liste **avant** de déplacer son dossier.
- [x] Une instance déjà faite : tout copier d'abord, déplacer les mondes un par un, reprendre là où ça s'est arrêté après une coupure.
- [x] Une instance qui revient à une version du jeu plus ancienne : le launcher copie ses mondes, puis les remet à l'ancienne place ; au retour, l'inverse. Les
      « Protégés » restent où ils sont, sans être vus.
- Limite acceptée : ce même retour fait avec le launcher de la 0.1.3.3 ne sait pas le faire. Les mondes rangés dans des dossiers y sont invisibles, mais toujours là.
- [x] Trop de dossiers l'un dans l'autre (252 lettres) : le monde est montré, mais bloqué, jamais ouvert vide.
- [x] Deux mondes avec le même identifiant (dossier copié dans l'explorateur) : montrer les deux, ne rien effacer.
- [x] Un monde glissé dans le dossier d'un autre monde (explorateur) : montré, et supprimer ou reprendre l'autre est refusé tant qu'il est dedans.
- [x] Un monde de la liste dont le dossier est introuvable : montré « introuvable », jamais recréé vide.
- [x] `monde.json` garde aussi les réglages qu'une version ne connaît pas (aujourd'hui, seul `worlds.json` les garde).
- [x] Essayer avec de vraies anciennes versions du jeu (0.0.8.115, 0.1.2.6, 0.1.3.2, 0.1.3.3), un faux APPDATA et des mondes inventés.

Pas dans cette version : les dossiers où le joueur met ses propres fichiers (idée du 25.12, par exemple son personnage) ; à rapprocher des mods (#443).

**Avant de publier** (demande du 25.12) : montrer des images de tout, expliquer simplement chaque nouveauté et ce qui arrive aux mondes, vérifier que l'utilisateur a bien
compris, puis attendre son oui.

## 0.1.3.5 : un launcher par instance (#445), publiée le 25.12.2026

Le jeu principal ne change pas. Découpage et choix acceptés par l'utilisateur (25.12, « vas-y ») ; les petites demandes sont passées en 0.1.3.6. L'organisation des instances garde le
numéro 1 ; le launcher passe au numéro 2.

- [x] **Chaque instance a son launcher**, avec autant de versions du jeu qu'on veut, et sa bibliothèque (jouées, signets, dossiers). Celui du jeu principal montre celles du jeu principal.
- [x] Dans l'instance : `versions-du-jeu/<version>/` (depuis la 0.1.3.6 : `launcher/versions/<version>/`), avec le programme. Une version déjà sur le PC est reprise de là (liens physiques de Windows : aucune place en plus ; sinon une copie), sans
      téléchargement. La version de l'instance y est mise toute seule.
- [x] **Anciennes versions du jeu** (avant la 0.1.3.5) : leur programme s'appelle `OrbMeka.jeu` dans l'instance, le double-clic ne l'ouvre pas ; le launcher, si.
- [x] Case « Autoriser les anciennes versions du jeu », décochée au départ, cochée d'office dans une instance qui en a déjà une. Avant de la cocher, d'ajouter ou de lancer une ancienne
      version, un écran prévient : gros bouton « D'accord, créer une instance à part » (avec une copie des mondes choisis), petit bouton « Non, je veux rester dans cette instance », « Annuler ».
      Pas de bouton vers le jeu principal.
- [x] **Double-clic sur une version du jeu 0.1.3.5 ou plus**, dans une instance : elle reconnaît son instance. Si l'on y a joué en dernier dans une autre version, elle demande laquelle garder.
- [x] Les mondes sont communs à toutes les versions du jeu d'une instance : copiés avant chaque changement, puis rangés pour celle qui s'ouvre ; une seule ouverte à la fois.
- [x] Jeu principal : une version du jeu 0.1.3.2 à 0.1.3.4 lancée depuis un autre launcher ne se croit plus « encore ouverte ». La note de la partie y porte un troisième nom,
      `partie-en-cours.json`.
- [x] Page Instances : triangle vert (jouer dans la dernière version du jeu jouée), porte sans flèche verte (entrer), fusée bleue (le launcher de l'instance ; elle remplace « Changer de version »,
      et devient l'image de Launcher sur le bureau).
- [x] Page Instances, jeu principal : « Tout copier dans une nouvelle instance ». Les originaux restent.
- [x] Dossier d'une instance sans numéro de version (« Test » ; avant : « Test - 0.1.3.4 »). Un ancien nom reste jusqu'au prochain changement de version. Sur sa ligne : la dernière version du jeu
      jouée, le numéro de l'instance et celui du launcher.
- [x] Supprimer une instance : ses mondes et ses réglages vont dans la corbeille de Windows ; ses versions du jeu sont effacées directement (sinon, une corbeille trop petite effacerait aussi les
      mondes).
- Plus tard : un .exe pour ouvrir directement l'application Instances, puis le launcher de l'instance (#237).

**Avant de publier** : pareil que pour la 0.1.3.4 (images, explications simples, son oui). Tous les tests GitHub dès cette version : elle touche toutes les instances.

## 0.1.3.6 : tout ce qui touche aux mondes, effort extra

« Vas-y » de l'utilisateur le 26.12, avec oui aux points à confirmer. Découpage accepté par l'utilisateur (25.12) : tout ce qui est risqué ensemble, puis le grand test avant de publier. Huit points : « Mon jeu », la
question sur les anciens mondes, le sous-dossier « Non », la Poubelle, remettre / effacer / tout vider, l'effacement au bout de 60 jours, la corbeille de Windows remplacée, « Réparer ». Si c'est trop gros,
c'est la Poubelle qui en sort, pas « Mon jeu ». Les raccourcis de mondes (le même monde dans plusieurs instances, son idée du 26.12) sont passés dans la série 0.1.4 (#451) : trop risqués en même temps que le reste.

### Une instance par défaut, « Mon jeu » (#448, idée de l'utilisateur, confirmée le 25.12)

- [x] Les nouvelles versions du jeu jouent dans une instance par défaut, « Mon jeu », où toutes les nouveautés marchent. **Une seule**, où s'ajoutent les versions suivantes :
      une par version recopierait tous les mondes à chaque fois.
- [x] Le dossier `OrbMeka` ne sert plus qu'aux anciennes versions du jeu (son idée). Rien n'y est effacé ni déplacé, il garde son nom, et le launcher continue d'y ranger ses liens et les effets
      préparés. À l'écran, « Jeu principal » devient « Anciennes versions du jeu » (oui de l'utilisateur, 26.12).
- [x] À partir de la 0.1.3.6, le jeu n'ouvre plus les mondes du dossier `OrbMeka` : ils ne se jouent là qu'avec une version du jeu 0.1.3.5 ou plus ancienne (oui, 26.12).
      Seule exception : si Windows refuse de préparer « Mon jeu » (disque sans liens), le jeu s'ouvre comme avant, et le dit ; sinon il ne s'ouvrirait plus du tout.
- [x] Un programme plus récent s'ouvre : « Mon jeu » passe à sa version tout seul, ses mondes copiés avant. Un programme plus ancien demande d'abord.
- [x] Nouveau joueur, aucun monde : directement dans « Mon jeu », sans question. S'il y a déjà des mondes : « Copier tous tes mondes », « Choisir lesquels » ou « Plus tard »
      (choix confirmé) ; les originaux restent dans `OrbMeka`. Après « Plus tard », la question ne revient pas à chaque fois : un bouton reste dans Mes mondes (oui, 26.12).
- [x] À essayer : un programme ouvert tout seul (zip, itch.io) va dans « Mon jeu » ; une version 0.1.3.5 ou plus ancienne continue comme avant ; disque presque plein pendant la copie. Web : pas d'instances.
- [x] Web (demande de l'utilisateur, 26.12) : Instances, Poubelle, jours de la Poubelle et « Réparer » s'y ouvrent à regarder seulement, avec les vrais menus remplis d'exemples et un
      bandeau « seulement sur Windows » (scripts/launcher/windows_preview.gd). La liste de ce qui n'existe pas sur le Web est en haut de README.md : à compléter à chaque version.

### Un sous-dossier fait exception au dossier au-dessus (#449, demande du 25.12)

- [x] Dans une instance, choisir « Non » sur un sous-dossier même si le dossier au-dessus est « Protégé » ou « Versions sécurisées » (demande de l'utilisateur). Exemple :
      « Souvenirs » protégé, et dedans « Essais », où l'on supprime librement. Aujourd'hui, « Non » y est grisé.
- [x] L'image du sous-dossier montre bien qu'il n'est pas protégé.
- [x] Une confirmation avant d'enlever la protection : ses mondes deviennent supprimables.
- [x] Une ancienne version du jeu ignore simplement cette ligne de `dossier.json`, sans l'effacer ; de retour dans une version récente, le « Non » est toujours là (choix de l'utilisateur, 25.12).
- [x] Un dossier « Non » rangé ensuite dans un autre dossier protégé redevient protégé (oui, 26.12). Sinon, ses mondes seraient supprimables sans que le joueur s'y attende.

Lu dans le code de la 0.1.3.4 (à prouver avec le banc d'essai) :

- Un « non » écrit exprès dans `dossier.json` y compte comme rien : elle croit le sous-dossier protégé, sans risque, et garde ce « non ». L'organisation reste au numéro 1.
- Les anciens mondes d'un sous-dossier « Non » restent où ils sont (seuls ceux posés directement dans `mondes/` se rangent tout seuls) et restent visibles.
- La règle « comme le dossier au-dessus » est écrite à deux endroits, à changer ensemble : `_property_of` (scripts/world/world_tree.gd) et `_world_folders` (scripts/launcher/instances.gd, qui compte
  les mondes protégés avant un changement de version).

À bien tester (demande de l'utilisateur, 25.12), toujours dans un faux APPDATA de `.godot/essais/` :

- [x] « Non » dans un dossier « Protégé » : ses mondes se suppriment ; ceux du dossier au-dessus et des sous-dossiers voisins, non.
- [x] La confirmation : annuler ne change rien, ni à l'écran, ni dans `dossier.json`.
- [x] « Non » dans « Versions sécurisées », principale ou non : les anciens mondes restent visibles et ne bougent pas tout seuls, même après avoir relancé le jeu.
- [x] Plusieurs niveaux : un sous-dossier dans l'exception prend « Non », et peut redevenir « Oui ».
- [x] Un monde déplacé dans l'exception, puis ressorti ; l'exception elle-même déplacée ou renommée ; le réglage du dossier au-dessus changé ensuite.
- [x] Les copies de sécurité avant chaque partie suivent la protection de chaque dossier.
- [x] Le nombre de mondes « Protégés » annoncé avant de passer à une version plus ancienne est juste, et l'aller-retour ne perd ni ces mondes, ni le « Non ».
- [x] La même instance ouverte ensuite avec la vraie 0.1.3.4 et la vraie 0.1.3.3 (tools/essais_versions/essais.py) : aucun monde perdu, déplacé ou supprimable par erreur.
- [x] Captures en sombre et en clair : on voit d'un coup d'œil quel sous-dossier n'est pas protégé.

### La Poubelle (#444)

- [x] Une application sur le bureau, sous Rapport de plantage (la colonne de droite est coupée en deux).
- [x] Dedans : les instances et les mondes supprimés, avec image, nom, date et taille.
- [x] Remettre à sa place, effacer pour toujours (avec confirmation), tout vider ; la place utilisée est écrite en bas.
- [x] Au bout de 60 jours, chaque chose s'efface toute seule (choix de l'utilisateur, 25.12) ; le joueur règle le nombre de jours. Les jours restants sont écrits sous chaque chose, avec un choix « Jamais » (oui, 26.12).
- [x] Rien ne s'efface le jour où c'est annoncé, seulement une autre fois, un autre jour : une horloge du PC mal réglée ne vide jamais la Poubelle d'un coup.
- [x] Elle remplace la corbeille de Windows pour les instances.
- Limites : un monde supprimé dans une ancienne version n'y va pas ; les versions du jeu non plus, on peut les retélécharger.

### Réparer (#450, idée de l'utilisateur, 25.12)

Une application du bureau, sous « Instances » (#479 ; avant : dans ses paramètres), en direct : le bureau s'ouvre même si le jeu ne s'ouvre plus. Sans IA, avec des règles fixes (son choix) : une réparation
précise par panne connue, toujours la même. Sur le Web : la page à regarder, avec des exemples. Codé par un sous-agent à part, en effort max (demande de l'utilisateur, 26.12) ; le reste de la version en extra.

- [x] Regarder d'abord, sans rien changer, le jeu principal et chaque instance ; dire simplement ce qui ne va pas, ou « Tout va bien ».
- [x] Réparer seulement après un clic, et après une copie de tout ce qui va bouger. Jamais rien d'effacé : les fichiers d'avant sont dans `OrbMeka-bureau/sauvegardes/avant-reparation` (« Voir les copies ») ; ce qui ne se répare pas reste à sa place, et c'est dit.
- [x] Selon la version du jeu de chaque instance : listes de mondes avant la 0.1.3.4, vrais dossiers à partir d'elle. Une organisation plus récente n'est pas touchée.
- [x] Un monde dans les dossiers mais absent des listes, une liste abîmée ou coupée pendant son écriture, un rangement arrêté en route, une instance sans `instance.json`, des réglages illisibles.
- [x] Jeu principal : seulement ajouter ce qui manque ; ses fichiers gardent leurs noms et leurs places.
- [x] Chaque panne faite exprès, puis réparée : aucun monde perdu ni changé, et une deuxième réparation ne trouve plus rien.

### Panneaux d'attention et « Tout sauvegarder » (#461, demande de l'utilisateur, 26.12)

- [x] À droite d'une version du jeu, dans toutes les listes du launcher : jaune (de nouveaux dossiers), orange (fichiers rangés autrement), rouge (risquée pour les mondes d'ici). Un clic dit pourquoi.
- [x] Toute la série 0.1.3 en a un. Avant la première partie dans une de ces versions : « Tout sauvegarder, puis jouer », « Jouer sans tout sauvegarder » ou « Plus tard ».
- [x] « Tout sauvegarder » : mondes, instances et réglages dans `OrbMeka-bureau/sauvegardes/completes/<date>`. Remis en place à la main (LISEZ-MOI.txt dedans).
- [x] « Versions installées » : un onglet du launcher.
- Limite : le launcher de la 0.1.3.5 et des versions d'avant ne montre pas ces panneaux.

### Demandes pendant son essai (26.12)

- [x] `organisation.json` garde un historique : une ligne par nouvelle organisation, avec sa date et la version du jeu (#463).
- [x] Le dossier `sauvegardes` est là dès le départ, même vide, avec `completes` et `avant-reparation` (#463).
- [x] `OrbMeka-bureau/LISEZ-MOI.txt` : à quoi sert chaque dossier, ce qu'il ne faut pas supprimer (#463).
- [x] Les versions du jeu d'une instance sont chez son launcher : `launcher/versions/` (#463, #479). La 0.1.3.5 n'y reconnaît pas son instance : `OrbMeka.jeu`, comme les plus anciennes.
- [x] Dans chaque instance, `copie-des-mondes/` au lieu de `mondes-copies/` (#479). Une instance en 0.1.3.4 ou 0.1.3.5 garde l'ancien nom, comme un monde au nom très long.
- [x] Ouvrir un monde d'une ancienne version : « Ouvrir en faisant une sauvegarde », « Ouvrir sans faire de sauvegarde » ou « Annuler ».

### Un numéro pour le bureau (#457, idée de l'utilisateur, 26.12)

- [x] Le numéro du launcher devient celui du bureau (3), seulement dans `instance.json` (clé « launcher »). Il monte quand une application du bureau s'ajoute ou change vraiment, et ne redescend jamais.
- [x] Rien à l'écran, ni « Bureau 3 », ni « Launcher 2 » (choix de l'utilisateur, 26.12) : en 0.1.3.7, le bureau et chaque application auront leur propre version affichée, à partir de 0.1 (#237).

### Le grand test des données (idée de l'utilisateur, 25.12)

**Fini le 26.12** : #465 à #469 et #471 à #475 corrigées dans la 0.1.3.6 ; les défauts moins graves sont dans #470 (0.1.3.7). Pas vérifié : un disque vraiment plein, un vrai antivirus.

Un nouveau chat, Opus en effort max, seulement pour chercher ce qui pourrait perdre ou abîmer un monde. Quand : la 0.1.3.6 codée, avant de la publier (elle copie tous les mondes dans
« Mon jeu »). Il couvre aussi la 0.1.3.5. Objectif : environ 30 minutes, le plus dangereux d'abord ; il dit ce qui reste (choix de l'utilisateur, 26.12). Toujours de fausses données
(`.godot/essais/`), avec de vrais programmes de plusieurs versions du jeu. Il corrige seulement après un « vas-y ».

**Cinq agents en même temps** (demande de l'utilisateur, 26.12, pour aller plus vite qu'en 1 heure), chacun son dossier d'essais `.godot/essais/grand-test-<n>/`. Ils cherchent et prouvent, sans rien
corriger ; le chat principal relit chaque preuve, puis demande le « vas-y ». Mémoire du PC sous 80 %.

1. Compatibilité entre les versions du jeu, avec le banc (tools/essais_versions/essais.py) : lui seul le lance, un à la fois.
2. Arrêts brutaux, et deux programmes ouverts en même temps.
3. Disque plein, fichiers tenus, abîmés, vides ou manquants, listes dont il ne reste que le `.tmp`.
4. Dossiers changés à la main, noms, double-clic, zip, liens de Windows, supprimer.
5. « Réparer », Poubelle, grandes quantités.

- [ ] Compatibilité : passer d'une version du jeu à l'autre, dans les deux sens, plusieurs fois, dans le jeu principal et dans une instance ; chaque monde comparé avant et après.
- [ ] Arrêts brutaux : programme tué pendant une copie, un rangement, une sauvegarde, une conversion, un changement de version du jeu.
- [ ] Disque plein, fichier tenu par un autre programme, fichier abîmé, vide ou manquant.
- [ ] Deux programmes ouverts en même temps, même version du jeu ou non. Trou connu : deux fenêtres dans le jeu principal, sur le même monde (rien ne les en empêche, depuis toujours).
- [ ] Dossiers changés à la main dans l'explorateur ; noms longs, accents, noms presque pareils.
- [ ] Double-clic, zip décompressé ailleurs, itch.io : quels mondes s'ouvrent.
- [ ] Supprimer : rien ne part en dehors de ce qui est demandé (liens de Windows compris).
- [ ] Grandes quantités : beaucoup de mondes, d'instances et de versions du jeu.
- [ ] « Réparer » : abîmer exprès de faux mondes et de fausses instances, puis vérifier qu'il les remet bien.
- [ ] Vu une fois en préparant la 0.1.3.5, pas revu : le launcher de la 0.1.3.3 compte « 0 monde » s'il est tué pendant l'écriture de mondes-versions.json (aucun monde perdu).
- [ ] Liste du jeu principal dont il ne reste que le fichier d'à côté (`.tmp`), après un arrêt brutal.

Regroupé le 26.12 (demande de l'utilisateur : moins de versions) : trois versions après la 0.1.3.6, puis la série est finie. Recoupées le même jour, avec son accord, car la première était trop
grosse : 0.1.3.7 les fichiers et « Réparer », 0.1.3.8 le bureau à part, 0.1.3.9 joueurs et finitions.

## 0.1.3.7 : les fichiers et « Réparer », publiée le 27.12.2026

- [x] Les défauts moins graves du grand test (#470) ; aucun ne perd un monde.
- [x] **Mettre à jour les anciens fichiers, et prévenir avant** (#464, demande de l'utilisateur, 26.12) : une liste de règles, sans IA (scripts/launcher/file_rules.gd). Une version plus récente
      reconnaît un ancien rangement à son départ et met les fichiers à leur nouvelle place ; « Réparer » montre ce qui reste. Avant : « Attention », avec « Tout sauvegarder, puis continuer ».
      Le numéro d'`organisation.json` monte seulement quand des fichiers changent vraiment de place (son choix, 26.12) ; `lisible_des` laisse continuer une version plus ancienne quand c'est sans danger.
- [x] « Réparer » montre aussi ce qui est mal placé, pas seulement ce qui est abîmé (#464, son essai de la 0.1.3.6).
- [x] « Réparer » : version source et version de destination, devinées et dites avant (#477). Réparer un autre dossier : il est copié d'abord, le résultat arrive dans une nouvelle instance ; refus si un
      monde perdait quelque chose dans une version plus ancienne (son choix, 26.12).
- [x] « Tout réparer », une seule ligne, ou toute une instance depuis son titre (#481 ; son choix, 26.12).
- [x] **Launcher trop ancien** (#462) : un point de l'historique d'une version du jeu, « (launcher X.Y.Z ou plus) », et un launcher plus ancien refuse de la lancer. Le launcher est celui de la version du jeu
      ouverte ; ceux d'avant la 0.1.3.7 ne refuseront jamais.
- [x] Launcher : chaque bouton d'une version toujours à la même place sur la ligne (#480).

## 0.1.3.8 : le zip de sauvegarde et « Réparer », effort extra

Coupée en deux le 27.12, avec son accord : le zip d'abord (il protège les mondes), le bureau à part juste après (0.1.3.9), les deux enchaînées sans attendre.

- [x] **Avant une version du jeu risquée, un zip de tout OrbMeka** (#482, demande de l'utilisateur, 27.12), fait tout seul, sans les versions du jeu (scripts/launcher/zip_backup.gd, zip_files.gd). Risquée : elle a un
      panneau d'attention, ou elle est plus ancienne que la dernière jouée à cet endroit. Pas de nouveau zip si rien n'a changé depuis le dernier.
- [x] La première fois, OrbMeka demande où ranger les zips ; proposé : « Sauvegardes OrbMeka », dans le dossier de l'utilisateur, hors d'AppData. Jamais dans les dossiers d'OrbMeka. Clé USB retirée : dit, et redemandé.
- [x] Un message : c'est sauvegardé, où, et un bouton pour le voir. Pas pu se faire : rien ne se lance sans l'accord du joueur.
- [x] **10 zips gardés par défaut, réglable par le joueur**, « tous » compris (son choix, 27.12) : déjà lu dans le réglage ; le bouton viendra avec la page « Stockage » (#458, 0.1.3.10). Un zip renommé, ou fait sur un autre PC, n'est jamais effacé.
- [x] « Réparer », « Un autre dossier » : accepte aussi un zip, celui d'OrbMeka ou un autre.
- [x] « Réparer » : au choix, mettre le résultat dans le jeu (une nouvelle instance), ou **à part** : une copie réparée à côté, l'original jamais touché (son accord, 27.12).
- [x] Dans le bureau et le launcher, deux lignes claires : « Version du jeu : 0.0.2.10 » (celle de l'instance) et « Launcher : 0.1.3.7 », au lieu de « Programme ouvert » et « version ouverte » (son accord, 27.12).

## 0.1.3.9 : OrbMeka Bureau, le bureau à part, effort extra

Tous les tests GitHub, et le grand test des données. Reprise le 27.12.2026. Publiée seulement avec son oui.

- [x] La croix du bureau dit « Fermer OrbMeka Bureau » au survol, plus « Fermer OrbMeka » (demande de l'utilisateur, 26.12).
- [x] Un raccourci « Réparer OrbMeka », sur le bureau de Windows et dans le menu Démarrer (#476 ; son choix, 26.12).
- [x] `OrbMeka-Bureau.exe` : un fichier à part dans la Release, avec la page GitHub (#452) en même temps (son choix, 26.12).
- [x] **Instances et launcher séparés du jeu** (#237), effort extra : un deuxième logiciel, qui se met à jour tout seul et lance le jeu.
      Le fermer (idée de l'utilisateur, 25.12, laissée pour ce moment-là) : la croix attend la fin de ce qui touche aux mondes (copies, rangement, changement de version du jeu), le dit à l'écran, puis
      ferme toute seule. Pareil avec des logiciels séparés : c'est le dernier qu'on quitte (le jeu ou Instances) qui finit ce travail avant de se fermer. La croix de Windows ferme aujourd'hui exactement comme celle du bureau : les faire attendre toutes les deux, plutôt que demander de n'utiliser que l'une.
  - [x] **Un seul logiciel pour les deux** (décidé par l'utilisateur, 26.12) : les instances sont aussi le launcher. On l'ouvre directement depuis Windows, sans passer par le jeu : on entre dans une
        instance (mondes, réglages), puis on choisit la version du jeu à ouvrir.
  - [x] **Une seule page de paramètres** pour Instances et Launcher (26.12), avec un réglage : « Fermer Instances / Launcher quand le jeu s'ouvre ? », Oui ou Non.
  - [x] **Oui** (26.12) : sa fenêtre se ferme, mais il reste en arrière-plan. Quand on quitte le jeu, il finit ce qui est important (copies, rangement des mondes), puis s'arrête tout seul.
        Mesuré : environ 70 Mo pendant la partie.
  - [x] **Il lance toutes les versions du jeu**, même les plus anciennes (demande de l'utilisateur, 26.12), avec leur panneau d'attention et une copie des mondes avant.
  - [x] (sauf le compteur) **Sa version** : à partir de 0.1, comme ses applications (confirmé par l'utilisateur, 26.12). Avec un compteur du nombre total de versions : « 0.2 _ 2 » = la 0.2, deuxième version en tout.
        Affiché à l'écran (son choix, 26.12), pour le bureau et pour chaque application, avec un petit bouton « Notes de mise à jour ».
        À chaque changement, Claude le lui dit : nom, ancien et nouveau numéro, petite note. S'il ne dit rien, le chiffre le plus à droite monte de 1 ; jamais de version majeure sans sa demande (27.12).
  - [x] **Le jeu propose OrbMeka Bureau** (demande de l'utilisateur, 26.12) : une seule fois par PC, à l'accueil d'`OrbMeka.exe`, « Télécharger » ou « Plus tard ». Refuser n'enlève rien.
  - [x] **Un dossier à lui** : fait dès la 0.1.3.6 (#463), `OrbMeka-bureau/`, à côté d'`OrbMeka`, instances comprises (choix de l'utilisateur, 26.12). Plus de nouveau dossier à chaque organisation : un numéro
        (`organisation.json`, et « rangement » dans `instance.json`), une sauvegarde avant (automatique pour un très gros changement), puis la mise à jour des fichiers.
  - [x] **Choisir la version du bureau et de ses applications, dès la toute première version (0.1)** (idée de l'utilisateur, 26.12 ; **voulu pour de bon, 27.12**) : un menu avec toutes les versions, anciennes
        et récentes. Depuis n'importe laquelle, même la première, on peut toujours aller dans une plus récente : la 0.1 doit donc déjà savoir trouver, télécharger et ouvrir des versions qui n'existent pas
        encore. Toujours aussi un bouton « Revenir à la plus récente ». Un vieux bureau ne touche pas aux rangements qu'il ne connaît pas, et le dit.
        À essayer avant de publier : une fausse version 0.2, aller dedans, revenir dans la 0.1, puis retourner dans la 0.2, avec et sans Internet.
        **Un seul choix** (son accord, 27.12) : une version du bureau vient avec ses applications de ce moment-là. À côté de chaque version, ses **notes de mise à jour** (sa demande, 27.12) : ce qui a changé
        dans le bureau et dans chacune de ses applications, avec leurs numéros ; à lire avant de choisir, aussi pour les versions plus récentes que celle ouverte.
  - [x] (le mot `--dossier` ; pas encore de bouton) **Bac à sable pour un ancien bureau** (idée de l'utilisateur, 26.12) : il s'ouvre dans un dossier à lui, avec une copie, et ne touche jamais aux vraies instances. Donc, dès la première version à
        part, le bureau accepte qu'on lui dise quel dossier utiliser. Le nom du projet Godot ne doit pas être « OrbMeka-bureau » : le moteur mettrait ses journaux dans ce dossier.
  - [ ] **Réparer d'anciens dossiers du jeu avec un bureau tout neuf** (idée de l'utilisateur, 26.12, pour une prochaine version) : son dossier est complètement abîmé, il réinstalle OrbMeka, et
        « Réparer » s'occupe aussi des anciens dossiers (celui d'OrbMeka, d'anciennes instances, une sauvegarde), avec une copie avant d'y toucher.
  - [x] **« Réparer » reste dans le bureau** (décidé par l'utilisateur, 26.12), avec un raccourci Windows « Réparer OrbMeka » qui ouvre seulement cette page ; pas de troisième logiciel. Le bureau étant
        toujours à jour, il répare aussi les fichiers d'une version du jeu plus récente que celle jouée.
  - [x] (il se met à jour quand le joueur le veut, pas tout seul) **Panneaux d'attention** (0.1.3.6) : ses panneaux se voient quelle que soit la version du jeu jouée. Dans l'historique, un point « (panneau jaune) »,
        « (panneau orange) » ou « (panneau rouge) » à chaque version qui range les fichiers autrement ; toute la série 0.1.3 en a un d'office (scripts/launcher/version_signs.gd). Pour la 0.1.4 et
        après : seulement si le rangement change encore, pour qu'on les regarde toujours.
- [x] « Revenir à OrbMeka Bureau quand je quitte le jeu », Oui ou Non, Oui au départ (sa demande, 27.12) ; et ce qui est important finit en arrière-plan quand on ferme (sa demande, 27.12).
- [x] Une icône à lui, un écran (son choix, 27.12).
- [ ] Avant de publier : refaire la partie du grand test des données qui touche aux copies, au rangement et au lancement (ce n'est plus le même programme qui les fait).

**Étude faite avant le code (27.12, essais avec un vrai export, faux dossiers).** Conseils de Claude, pris par défaut ; ceux marqués « à lui dire » changent quelque chose pour le joueur :
- **Un seul projet, deux exports** : le bureau est le même code, avec l'option « bureau » (project.godot, réglages `.bureau`). Il n'emporte que ce qui lui sert : 112 Mo, au lieu de 160 Mo pour le jeu. Un test compare la liste
  de ce qu'il emporte à ce que son code demande. Ses journaux vont dans `OrbMeka-bureau/moteur`.
- **Un seul fichier .exe** (à lui dire : 112 Mo à télécharger) : sûr s'il dessine en gl_compatibility (0 arrêt brutal sur 154 premiers départs, contre 14 sur 44 avec le rendu du jeu sans sa DLL).
- **Pendant la partie** : le moteur ne sait pas cacher sa fenêtre, et la réduire ne rend pas de mémoire. Un gardien sans fenêtre attend la fin du jeu et fait le travail important : 70 à 110 Mo (à lui dire).
- **Une place fixe** : `OrbMeka-bureau/programme/OrbMeka-Bureau.exe`, toujours la plus récente, visée par les raccourcis ; les autres dans `programme/versions/<version>/`. Au premier départ, il s'y copie (à lui dire). Une nouvelle
  version ne prend la place fixe qu'une fois ouverte : si elle ne s'ouvre pas, celle qui marche reste.
- **Publication** : dans la Release de chaque version du jeu, `OrbMeka-Bureau.exe` et `OrbMeka-Bureau-0.1.zip` (pour les mises à jour). Jamais un nom qui finit par `windows.zip`, ni le bureau dans le zip du jeu : les anciens launchers
  le prendraient pour le jeu. La 0.1 cherche ce zip dans toutes les Releases, quel que soit leur nom.
- **`OrbMeka.exe` ouvre directement le jeu**, en gardant ses questions (anciens mondes, passage à la nouvelle version, « Attention »), qui ne se montrent que s'il le faut. « Quitter le jeu » le ferme alors (à lui dire : avant,
  retour au bureau). Rien ne change sur le Web.
- **Danger trouvé pour les mondes** : un bureau lancé par le jeu prendrait « Mon jeu » pour le dossier OrbMeka. Le jeu lui rend le vrai dossier, et le bureau vérifie avant d'écrire quoi que ce soit.

## 0.1.3.10 : stockage, plantage et finitions, publiée le 28.12.2026

Coupée en deux le 27.12, avec son accord : « Joueurs », le seul qui touche aux instances, va dans la 0.1.3.11, avec les fichiers d'essais rangés et tous les tests GitHub. Ses choix du 27.12 :

- [x] **Pas de panneau d'attention** (#487) : aucun fichier ne change de place. La règle « toute la série en a un » s'arrête à la 0.1.3.9 ; ensuite, seulement si l'historique de la version le dit. Donc pas de zip automatique avant
      d'y jouer ; les mondes d'une instance restent copiés avant son changement de version. OrbMeka Bureau 0.1 et les anciens launchers montrent encore le jaune. Pour la 0.1.3.11 : à décider avec lui.
- [x] « Tout sauvegarder » fait un zip (#483) : au même endroit que les zips automatiques, mais jamais effacé tout seul, et pas compté dans les 10.
- [x] Un fichier de réglages occupé un instant ne les remet plus à zéro (#484).
- Stockage : un clic sur « Mondes » ou « Copies » ouvre l'instance concernée.
- « Mods » sur le bureau : un petit panneau à droite, sous la Poubelle (son choix sur image, 27.12).

**Stockage :**

- [x] Combien de zips de sauvegarde garder : 10 par défaut, un autre nombre, ou tous (son choix, 27.12 ; zip_backup.gd : kept, set_kept).
- [x] La place prise est le choix du joueur : rien n'est interdit. Le launcher prévient seulement à partir de 3 Go (son choix du 25.12 ; avant : 2 Go conseillés).
- [x] La place prise par tout le jeu se voit (idée de l'utilisateur, 25.12) : « 1,00 sur 3 Go » jusqu'à 3 Go, puis seulement « 5,00 Go ». Les 3 Go sont un avertissement, jamais une limite. Où (son
      choix) : dans les paramètres du bureau (engrenage de l'écran de départ), page « Stockage », comptée sans bloquer l'écran. Un même programme montré à plusieurs endroits (liens physiques)
      ne compte qu'une fois.
- [x] Les sauvegardes de « Tout sauvegarder » y sont bien visibles (demande de l'utilisateur, 26.12) : date, version du jeu, taille, ouvrir, supprimer.
- [x] La page montre ce qui prend de la place (versions du jeu, instances, mondes, copies de sécurité, sauvegardes, cache), et un clic ouvre la page qui sait déjà le supprimer, avec ses protections ; seul le
      cache, qui se refait tout seul, s'efface directement là.

**Bureau :**

- [x] Des sons sur les boutons du bureau et de toutes ses applications (#447, demande de l'utilisateur, 25.12), avec un volume à lui, muet compris.
- [x] **Une application « Mods » qui annonce la 0.2** (#443 ; son dernier choix, 26.12) : une image de dossier et « Peut-être disponible à partir de la version du jeu 0.2 », en rouge (ses mots, 27.12). Aucun dossier `mods` n'est créé, rien n'est lu.

**Finitions :**

- [x] **Rapport de plantage** (#313) : contenu décidé avec l'utilisateur (26.12), dans l'issue. À l'ouverture, le texte du rapport s'affiche tout de suite, et un bouton ouvre l'explorateur sur son fichier.
- Pinceau, le clic droit : dans la 0.1.3.11 (#504, sa demande du 29.12). Les petits angles et les pentes sont abandonnés (#439, son choix du 30.12) ; nouvelles formes, murs et cube vide : 0.1.6 (#517).
- Croix dans la pause : refusée le 25.12, puis voulue par lui (28 et 29.12), en plein écran seulement ; voir la 0.1.3.11.
- [x] Paramètres : une petite flèche « › » à droite d'un dossier, qui montre tous ses réglages sur une page (« Tout voir »), séparés par de petits traits, comme dans les commandes (#446, idée de
      l'utilisateur, 25.12) : Attributs, Vidéo, Son et Paramètres généraux.
- [x] Mes mondes, jeu principal : le bouton « Créer un sous-dossier » n'est qu'un « + » ; y mettre un dossier avec un plus vert, comme dans les instances (demande de l'utilisateur, 25.12 ; image
      pinceau_dossier_plus, scripts/menus/app.gd : `new_folder_button`).
- Barre de chargement régulière (#408) : passée en 0.1.4, comme dans son issue.
- [x] Le nom sélectionné dans une case de texte se lit mal en clair, dans les menus du jeu (scripts/menus/ui_theme.gd : `font_selected_color` manque pour LineEdit ; corrigé dans le launcher en 0.1.3.5).

## OrbMeka Bureau 0.3, seul (ses choix du 28.12)

Publié le 29.12.2026 (tag bureau-0.3, dans la Release de la 0.1.3.10). Notes : BUREAU-HISTORIQUE.txt ; détail technique : ORGANISATION.txt, « OrbMeka Bureau 0.3 ».

- **Numéro à part** : il ne monte pas quand une version du jeu sort, seulement quand il change lui-même. Il s'occupe d'une instance d'après son « rangement », pas d'après la version du jeu (#495).
- **Joueurs** (#271) : code facultatif, de 4 à 128 signes, à taper ou à coller ; celui du premier joueur ouvre tout, et une fois entré il va chez les autres sans leur code. « Réparer », par son raccourci, s'ouvre sans code, et lui seul. Des niveaux (administrateur…) : bureau 1.0 (#498). Supprimer un joueur : ses instances vont au premier (conseillé), ou dans la Poubelle.
- **Stockage** (#491, #492) : une application à part, seulement à l'accueil du bureau ; tout s'y supprime. Trois corbeilles : grise (d'ici seulement), rouge (la vraie chose), rouge avec un globe (un vrai monde).
- **Un seul .exe** (#496) : n'importe lequel ouvre la version la plus récente, sans question ; un réglage permet « La dernière utilisée ».
- **Apparence** (#485) : « Automatique » au départ dans le bureau ; dans le jeu, « Par défaut » reste le départ.
- **Raccourcis de mondes** (#451) : une porte vers le vrai monde, jamais vers celui d'un autre joueur ; versions du jeu différentes : une copie est proposée. Fait et enlevé par le bureau, vers une instance de n'importe quelle version du jeu ; « Stockage » les montre (corbeille grise : le raccourci ; rouge : l'original et tous ses raccourcis), « Instances » non (#502). Dans « Mes mondes » (0.1.3.11, #497), les deux versions du vrai monde, et l'instance à leur gauche.
- **Mémoire** (#493) : arrêtée à sa demande, aucun sacrifice ; ne plus la proposer.

## 0.1.3.11 : fin de la série, publiée le 30.12.2026

Tous les tests GitHub. Pas de panneau d'attention : rien ne change de place (son choix, 29.12 ; ne plus le demander). OrbMeka Bureau reste en 0.3.

- [x] **Côté jeu, déjà codé, à écrire dans ses notes** : raccourcis dans « Mes mondes » (#451) ; apparence « Automatique » (#485) ; un message si l'enregistrement rate en quittant un monde pour un autre.
- [x] **Vidéo** (#489) : retrouver ses réglages « Personnalisé » après avoir essayé une autre qualité (son choix, 28.12).
- [x] **Plein écran** (#505, ses choix, 29.12), Windows seulement : une page « Écran », tout en haut de Vidéo. « Fenêtre » ou « Plein écran » est enregistré ; « Basculer », F11 et Échap changent seulement maintenant. Échap : un appui court à l'accueil, tenu une seconde ailleurs (un appui court ouvre la pause, comme avant).
- [x] **Quitter** (#494) : plus de « Quitter le jeu » dans la pause ni à bout de forces. En plein écran seulement, une croix rouge quand la souris monte tout en haut ; elle enregistre avant de fermer.
- [x] **Escaliers, souris et limites** (#504, ses demandes, 29.12) : escaliers tournés, placés, marches réglées, aussi à la souris ; « Placer à la souris » pour toutes les formes ; onglet droit fait comme le gauche ; 2048 sous-cellules par geste en Créatif ;
      40 000 points sculptés par monde. Presque plus de limites : #508, en 0.1.5.
- [x] **Pinceau, clic droit** (#504, sa demande, 29.12) : tout ce qu'a le clic gauche, sauf ses actions. « Matières différentes » : la case choisie, puis celles à sa droite, en boucle, un seul tour.
- [x] **Pinceau, la suite** (#504, ses demandes, 30.12) : « Inverser », « Figer », « Par défaut », « Survie », copier / coller, pinceaux temporaires, noms automatiques, ligne du haut avec une partie fixe, dossiers sélectionnés. Les pinceaux supprimés dans la Poubelle : #521, en 0.1.4.
- [x] **Gros tas de sable ou de gravier** (#518, trouvé par lui, 30.12) : le jeu ne se fige plus.
- [x] **Raccourcis de mondes avec les vrais programmes** (#497) : ouvrir, quitter, revenir, enlever, avec OrbMeka Bureau 0.3 publié.
- Passés en 0.1.4 (29.12) : qualités vidéo avec un nom (#488), fenêtre retenue (#507), « Dernière sauvegarde : il y a 4 min » (partie de #196).
- [x] **Dossier `.godot` rangé** (#506, demande de l'utilisateur, 26.12) : des chemins de dossiers clairs, plus rien en vrac. Déjà fait : les images par version du jeu
      (`.godot/essais/captures/<version>/<sujet>/`), 10 360 restes de tests par test (`.godot/essais/tests/vieux-restes/`, ancienne place dans `liste.txt`). Fait en 0.1.3.11 : chaque test
      écrit dans `res://.godot/essais/tests/<test>/`, vidé à chaque lancement (tools/essais.gd, `du_test`), et tests/outils_ranges_test.gd le vérifie.

## Plus tard, hors de la série

- **Sauvegarder depuis la pause** (#196) et **sauvegarde automatique** (#197) : en 0.1.4, dont c'est le thème (choix de l'utilisateur, 26.12).
- **Effets préparés à l'export** (#410) : sortis de la série pour ne pas la bloquer (son choix, 26.12) ; seulement quand il n'est pas devant son PC.
- **Jouer sur téléphone** (#168) : dans « À venir », sans date (choix de l'utilisateur, 26.12 : personne n'y joue pour l'instant).
- **Mods** (#443) : un dossier `mods` dans chaque instance, directement à côté de `mondes`, `parametres` et `instance.json`. Le jeu doit d'abord savoir les lire, sans danger pour le PC du joueur. Dans la 0.2 (choix de
  l'utilisateur, 26.12) ; à décider avec lui avant : la sécurité (conseil : des mods sans code, données et images seulement).
