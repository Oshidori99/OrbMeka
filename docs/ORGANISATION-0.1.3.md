# Organisation de la série 0.1.3 : Launcher et PC

Le plan de la série, version par version, avec les choix déjà faits. À lire avant chaque version, et à mettre à jour dès qu'un choix change.
Cases : [x] fait, [ ] à faire. Le détail reste dans les issues GitHub.

Mis à jour le 25.12.2026. Dernière version publiée : 0.1.3.5 ; en cours : 0.1.3.6.

## Les mots

- **Bureau** : l'écran de départ, avec les applications (Instances, Launcher, Jouer, Rapport de plantage, plus tard Poubelle). Au survol : « Retour au bureau d'OrbMeka », pour ne pas confondre avec celui de Windows.
- **Jeu principal** : le dossier `OrbMeka`. Ce n'est pas une instance ; il ne change jamais de nom ni de place.
- **Instance** : une version du jeu, avec ses propres mondes et ses propres réglages.
- **Trois numéros à part** : le jeu, le launcher, et l'organisation des instances. Toujours dire de laquelle on parle : « version du jeu », « launcher » ou « instance » (demande du 25.12). Les deux derniers augmentent quand leur organisation change.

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

- [x] Les copies de sécurité hors du dossier de chaque monde : `mondes-copies/<monde>/`. Une version plus ancienne qui supprime un monde n'efface plus ses copies, et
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
| `mondes/<monde>/copies/` | `mondes-copies/<monde>/` |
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
- [x] Dans l'instance : `versions-du-jeu/<version>/`, avec le programme. Une version déjà sur le PC est reprise de là (liens physiques de Windows : aucune place en plus ; sinon une copie), sans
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

Nouveau chat. Pas de code avant son « vas-y ». Découpage accepté par l'utilisateur (25.12) : tout ce qui est risqué ensemble, puis le grand test avant de publier. Huit points : « Mon jeu », la
question sur les anciens mondes, le sous-dossier « Non », la Poubelle, remettre / effacer / tout vider, l'effacement au bout de 60 jours, la corbeille de Windows remplacée, « Réparer ». Si c'est trop gros,
c'est la Poubelle qui en sort, pas « Mon jeu ».

### Une instance par défaut, « Mon jeu » (#448, idée de l'utilisateur, confirmée le 25.12)

- [ ] Les nouvelles versions du jeu jouent dans une instance par défaut, « Mon jeu », où toutes les nouveautés marchent. **Une seule**, où s'ajoutent les versions suivantes :
      une par version recopierait tous les mondes à chaque fois.
- [ ] Le dossier `OrbMeka` ne sert plus qu'aux anciennes versions du jeu (son idée). Rien n'y est effacé ni déplacé, il garde son nom, et le launcher continue d'y ranger ses liens et les effets
      préparés. À confirmer : à l'écran, « Jeu principal » deviendrait « Anciennes versions du jeu ».
- [ ] Nouveau joueur, aucun monde : directement dans « Mon jeu », sans question. S'il y a déjà des mondes : « Copier tous tes mondes », « Choisir lesquels » ou « Plus tard »
      (choix confirmé) ; les originaux restent dans `OrbMeka`.
- [ ] À essayer : un programme ouvert tout seul (zip, itch.io) va dans « Mon jeu » ; une version 0.1.3.5 ou plus ancienne continue comme avant ; disque presque plein pendant la copie. Web : rien ne
      change, il n'y a pas d'instances.

### Un sous-dossier fait exception au dossier au-dessus (#449, demande du 25.12)

- [ ] Dans une instance, choisir « Non » sur un sous-dossier même si le dossier au-dessus est « Protégé » ou « Versions sécurisées » (demande de l'utilisateur). Exemple :
      « Souvenirs » protégé, et dedans « Essais », où l'on supprime librement. Aujourd'hui, « Non » y est grisé.
- [ ] L'image du sous-dossier montre bien qu'il n'est pas protégé.
- [ ] Une confirmation avant d'enlever la protection : ses mondes deviennent supprimables.
- [ ] Une ancienne version du jeu ignore simplement cette ligne de `dossier.json`, sans l'effacer ; de retour dans une version récente, le « Non » est toujours là (choix de l'utilisateur, 25.12).
- [ ] Conseillé, à confirmer : un dossier « Non » rangé ensuite dans un autre dossier protégé redevient protégé. Sinon, ses mondes seraient supprimables sans que le joueur s'y attende.

Lu dans le code de la 0.1.3.4 (à prouver avec le banc d'essai) :

- Un « non » écrit exprès dans `dossier.json` y compte comme rien : elle croit le sous-dossier protégé, sans risque, et garde ce « non ». L'organisation reste au numéro 1.
- Les anciens mondes d'un sous-dossier « Non » restent où ils sont (seuls ceux posés directement dans `mondes/` se rangent tout seuls) et restent visibles.
- La règle « comme le dossier au-dessus » est écrite à deux endroits, à changer ensemble : `_property_of` (scripts/world/world_tree.gd) et `_world_folders` (scripts/launcher/instances.gd, qui compte
  les mondes protégés avant un changement de version).

À bien tester (demande de l'utilisateur, 25.12), toujours dans un faux APPDATA de `.godot/essais/` :

- [ ] « Non » dans un dossier « Protégé » : ses mondes se suppriment ; ceux du dossier au-dessus et des sous-dossiers voisins, non.
- [ ] La confirmation : annuler ne change rien, ni à l'écran, ni dans `dossier.json`.
- [ ] « Non » dans « Versions sécurisées », principale ou non : les anciens mondes restent visibles et ne bougent pas tout seuls, même après avoir relancé le jeu.
- [ ] Plusieurs niveaux : un sous-dossier dans l'exception prend « Non », et peut redevenir « Oui ».
- [ ] Un monde déplacé dans l'exception, puis ressorti ; l'exception elle-même déplacée ou renommée ; le réglage du dossier au-dessus changé ensuite.
- [ ] Les copies de sécurité avant chaque partie suivent la protection de chaque dossier.
- [ ] Le nombre de mondes « Protégés » annoncé avant de passer à une version plus ancienne est juste, et l'aller-retour ne perd ni ces mondes, ni le « Non ».
- [ ] La même instance ouverte ensuite avec la vraie 0.1.3.4 et la vraie 0.1.3.3 (tools/essais_versions/essais.py) : aucun monde perdu, déplacé ou supprimable par erreur.
- [ ] Captures en sombre et en clair : on voit d'un coup d'œil quel sous-dossier n'est pas protégé.

### La Poubelle (#444)

- [ ] Une application sur le bureau, sous Rapport de plantage (la colonne de droite est coupée en deux).
- [ ] Dedans : les instances et les mondes supprimés, avec image, nom, date et taille.
- [ ] Remettre à sa place, effacer pour toujours (avec confirmation), tout vider ; la place utilisée est écrite en bas.
- [ ] Au bout de 60 jours, chaque chose s'efface toute seule (choix de l'utilisateur, 25.12) ; le joueur règle le nombre de jours. Conseillé, à confirmer : les jours restants écrits sous chaque chose, et un choix « Jamais ».
- [ ] Elle remplace la corbeille de Windows pour les instances.
- Limites : un monde supprimé dans une ancienne version n'y va pas ; les versions du jeu non plus, on peut les retélécharger.

### Réparer (#450, idée de l'utilisateur, 25.12)

Dans les paramètres du bureau (engrenage de l'écran de départ, encore vides) : le bureau s'ouvre même si le jeu ne s'ouvre plus. Sans IA, avec des règles fixes (son choix) : une réparation
précise par panne connue, toujours la même. Pas de page sur le Web.

- [ ] Regarder d'abord, sans rien changer, le jeu principal et chaque instance ; dire simplement ce qui ne va pas, ou « Tout va bien ».
- [ ] Réparer seulement après un clic, et après une copie de tout ce qui va bouger. Jamais rien d'effacé : ce qui ne se répare pas est mis de côté, et le jeu dit où.
- [ ] Selon la version du jeu de chaque instance : listes de mondes avant la 0.1.3.4, vrais dossiers à partir d'elle. Une organisation plus récente n'est pas touchée.
- [ ] Un monde dans les dossiers mais absent des listes, une liste abîmée ou coupée pendant son écriture, un rangement arrêté en route, une instance sans `instance.json`, des réglages illisibles.
- [ ] Jeu principal : seulement ajouter ce qui manque ; ses fichiers gardent leurs noms et leurs places.
- [ ] Chaque panne faite exprès, puis réparée : aucun monde perdu ni changé, et une deuxième réparation ne trouve plus rien.

### Le grand test des données (idée de l'utilisateur, 25.12)

Un nouveau chat, Opus en effort max, seulement pour chercher ce qui pourrait perdre ou abîmer un monde. Quand : la 0.1.3.6 codée, avant de la publier (elle copie tous les mondes dans
« Mon jeu »). Il couvre aussi la 0.1.3.5. Budget : environ 1 heure. Il s'arrête quand la liste est finie, pas à l'heure ; sinon, il dit ce qui reste. Toujours de fausses données
(`.godot/essais/`), avec de vrais programmes de plusieurs versions du jeu. Il corrige seulement après un « vas-y ».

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

## 0.1.3.7 : les petites demandes, effort moyen

**Stockage :**

- [ ] La place prise est le choix du joueur : rien n'est interdit. Le launcher prévient seulement à partir de 3 Go (son choix du 25.12 ; avant : 2 Go conseillés).
- [ ] La place prise par tout le jeu se voit (idée de l'utilisateur, 25.12) : « 1,00 sur 3 Go » jusqu'à 3 Go, puis seulement « 5,00 Go ». Les 3 Go sont un avertissement, jamais une limite. Où (son
      choix) : dans les paramètres du bureau (engrenage de l'écran de départ), page « Stockage », comptée sans bloquer l'écran. Un même programme montré à plusieurs endroits (liens physiques)
      ne compte qu'une fois.
- [ ] La page montre ce qui prend de la place (versions du jeu, instances, mondes, copies de sécurité, cache), et un clic ouvre la page qui sait déjà le supprimer, avec ses protections ; seul le
      cache, qui se refait tout seul, s'efface directement là.

**Petites demandes :**

- [ ] Paramètres : une petite flèche « › » à droite d'un dossier, qui montre tous ses réglages sur une page (« Tout voir »), séparés par de petits traits, comme dans les commandes (#446, idée de
      l'utilisateur, 25.12) : Attributs, Vidéo, Son et Paramètres généraux.
- [ ] Mes mondes, jeu principal : le bouton « Créer un sous-dossier » n'est qu'un « + » ; y mettre un dossier avec un plus vert, comme dans les instances (demande de l'utilisateur, 25.12 ; image
      pinceau_dossier_plus, scripts/menus/app.gd : `new_folder_button`).
- [ ] Des sons sur les boutons du bureau, d'Instances et du Launcher (#447, demande de l'utilisateur, 25.12).
- [ ] Barre de chargement régulière (#408).
- [ ] Le nom sélectionné dans une case de texte se lit mal en clair, dans les menus du jeu (scripts/menus/ui_theme.gd : `font_selected_color` manque pour LineEdit ; corrigé dans le launcher en 0.1.3.5).

## 0.1.3.8 : pendant la partie, effort élevé

Tous les tests GitHub.

- [ ] Pinceau : le clic droit (une partie de #439, petits angles et formes).
- [ ] Menu pause : sauvegarder, sauvegarder et quitter, quitter sans sauvegarder (#196) ; sauvegarde automatique (#197).
- Pas de croix dans le menu pause (choix du 25.12) : on ne quitte le jeu que depuis son accueil, jamais d'un clic pendant une partie.
- [ ] Profils de joueurs (#271). À décider : les mondes sont-ils partagés entre les profils ?

## Ensuite, dans la série

- [ ] **Rapport de plantage** (#313) : la page reste vide tant que l'utilisateur n'a pas décidé son contenu.
- [ ] **Launcher séparé du jeu** (#237), effort extra : un petit programme à part, qui se met à jour tout seul.
      Le fermer (idée de l'utilisateur, 25.12, laissée pour ce moment-là) : la croix attend la fin de ce qui touche aux mondes (copies, rangement, changement de version du jeu), le dit à l'écran, puis
      ferme toute seule. Pareil avec des logiciels séparés : c'est le dernier qu'on quitte (le jeu ou Instances) qui finit ce travail avant de se fermer. La croix de Windows ferme aujourd'hui exactement comme celle du bureau : les faire attendre toutes les deux, plutôt que demander de n'utiliser que l'une.
  - [ ] **Et les instances avec lui** (demande du 25.12) : ouvrir directement une instance depuis Windows, sans passer par le jeu, naviguer dedans
        (mondes, réglages), puis choisir la version à ouvrir. À décider : un seul programme pour les deux (conseillé), ou deux.
- [ ] **Effets préparés à l'export** (#410) : à revoir, le premier lancement étant corrigé autrement. Seulement quand l'utilisateur n'est pas devant son PC.
- [ ] **Jouer sur téléphone** (#168) : en fin de série.

## Plus tard, hors de la série

- **Mods** (#443) : un dossier `mods` dans chaque instance, directement à côté de `mondes`, `parametres` et `instance.json`. Le jeu doit d'abord savoir les lire, sans danger pour le PC du joueur.
