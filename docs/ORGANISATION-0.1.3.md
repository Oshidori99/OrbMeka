# Organisation de la série 0.1.3 : Launcher et PC

Le plan de la série, version par version, avec les choix déjà faits. À lire avant chaque version, et à mettre à jour dès qu'un choix change.
Cases : [x] fait, [ ] à faire. Le détail reste dans les issues GitHub.

Mis à jour le 25.12.2026. Dernière version publiée : 0.1.3.3.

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

## 0.1.3.5 : un launcher par instance (#445)

Nouveau chat, après la 0.1.3.4 publiée : il s'appuie sur le retour des mondes à l'ancienne place, et touche les mêmes fichiers. Le jeu principal ne change pas.

Choisi par l'utilisateur (25.12) :

- [ ] Chaque instance a son propre launcher, avec autant de versions du jeu qu'on veut. Celui du jeu principal montre les versions du jeu principal.
- [ ] Dans le dossier de l'instance, un sous-dossier par version du jeu, avec son fichier.
- [ ] La place prise est le choix du joueur : rien n'est interdit. Le launcher prévient seulement à partir de 3 Go (son choix du 25.12 ; avant : 2 Go conseillés).
- [ ] La place prise par tout le jeu se voit (idée de l'utilisateur, 25.12) : « 1,00 sur 3 Go » jusqu'à 3 Go, puis seulement « 5,00 Go ». Les 3 Go sont un avertissement, jamais
      une limite. Où (son choix) : dans les paramètres du bureau (engrenage de l'écran de départ), page « Stockage », comptée sans bloquer l'écran.
- [ ] À confirmer : y choisir aussi quoi supprimer (il n'est pas sûr). Conseillé : la page montre ce qui prend de la place (versions du jeu, instances, mondes, copies de sécurité,
      cache), et un clic ouvre la page qui sait déjà le supprimer, avec ses protections ; seul le cache, qui se refait tout seul, s'efface directement là.
- [ ] Une case dans l'instance, « Autoriser les anciennes versions du jeu », décochée au départ. Ancienne : plus ancienne que la 0.1.3.5, elle ne sait pas dans quelle
      instance elle est.
- [ ] Quand on coche la case, un écran prévient bien :
  - il dit qu'une ancienne version du jeu peut abîmer les mondes de cette instance, et qu'elle se lance toujours avec le launcher, jamais depuis les fichiers ;
  - **gros bouton** : « D'accord, créer une instance à part », avec une copie des mondes choisis (la case y est cochée, celle de départ reste décochée) ;
  - **petit bouton** : « Non, je veux rester dans cette instance » : la case se coche ici.
  - Pas de bouton vers le jeu principal : c'est là que sont tous les vrais mondes, le launcher y dit déjà « Attention, zone dangereuse ».

- [ ] Paramètres : une petite flèche « › » à droite de « Attributs », qui montre tous ses réglages sur une page (« Tout voir »), séparés par de petits traits, comme dans les
      commandes (#446, idée de l'utilisateur, 25.12). Autres fichiers que le launcher (scripts/menus/settings/) : un agent à part. À confirmer : aussi Vidéo, Son et
      Paramètres généraux ?
- [ ] Mes mondes, jeu principal : le bouton « Créer un sous-dossier » n'est qu'un « + » ; y mettre un dossier avec un plus, comme dans les instances (demande de l'utilisateur, 25.12 ;
      image pinceau_dossier_plus, scripts/menus/app.gd : `new_folder_button`). À confirmer : le plus en vert, comme partout ailleurs (conseillé : le bleu est déjà pris par « ouvrir dans
      l'explorateur », juste à côté), ou en bleu partout.
- [ ] Page Instances : un bouton Jouer (triangle vert) sur chaque instance, en plus de la porte (demande de l'utilisateur, 25.12). La porte entre seulement dans l'instance ; Jouer lance
      directement le jeu, dans la dernière version jouée. La porte a déjà une flèche verte dans son dessin : la refaire sans, pour ne pas confondre les deux.
- [ ] Page Instances : à côté, une fusée bleue (idée de l'utilisateur, 25.12) qui ouvre le launcher de l'instance, pour choisir la version du jeu. Elle remplace le bouton
      « Changer de version » (son choix), et devient aussi l'image de « Launcher » sur le bureau.
- [ ] Des sons sur les boutons du bureau, d'Instances et du Launcher (#447, demande de l'utilisateur, 25.12) : cette version ou la suivante.
- [ ] Page Instances, ligne du jeu principal : un bouton « Tout copier dans une nouvelle instance » (accepté par l'utilisateur, 25.12) : crée l'instance, y copie tous les mondes à leur
      place, puis y entre. Les originaux restent ; dire clairement que ce sont des copies, et que jouer d'un côté ne change pas l'autre.

Conseillé, à confirmer :

- [ ] Double-clic bloqué pour les anciennes versions du jeu : leur fichier s'appelle `OrbMeka.jeu` dans l'instance. Sans ça, il ouvrirait les mondes du jeu principal. Essayé
      le 25.12 avec la 0.1.3.2 : un programme peut le lancer, Windows n'a rien pour l'ouvrir. Reste à essayer depuis le launcher, avec d'autres versions.
- [ ] Les versions du jeu à partir de la 0.1.3.5 reconnaissent leur instance à la place de leur fichier : le double-clic y marche.
- [ ] Une instance qui a déjà une ancienne version du jeu a sa case cochée d'office : elle continue de marcher.
- [ ] Les mondes sont communs à toutes les versions du jeu d'une instance : copiés, puis remis à l'ancienne place avant une version plus ancienne ; une seule ouverte à la fois.
- [ ] Une version déjà sur le PC est reprise de là, sans la retélécharger. Le même fichier peut être montré à plusieurs endroits (liens physiques de Windows) sans prendre plus de
      place : essayé avec un petit fichier, à refaire avec le jeu ; sinon, une vraie copie.
- [ ] À confirmer : dans le jeu principal, une version du jeu 0.1.3.2 ou 0.1.3.3 lancée depuis un autre launcher peut se croire « encore ouverte » et ne pas laisser jouer
      (`retour.json`). Corrigé en 0.1.3.4, mais seulement dans les instances.
- À décider : garder `OrbMeka-instances-1` si la 0.1.3.3 et la 0.1.3.4 le supportent sans rien abîmer, sinon un nouveau dossier `OrbMeka-instances-2`.
- Plus tard : un .exe pour ouvrir directement l'application Instances, puis le launcher de l'instance (#237).

**Avant de publier** : pareil que pour la 0.1.3.4 (images, explications simples, son oui).

## 0.1.3.6 : la Poubelle (#444)

- [ ] Une application sur le bureau, sous Rapport de plantage (la colonne de droite est coupée en deux).
- [ ] Dedans : les instances et les mondes supprimés, avec image, nom, date et taille.
- [ ] Remettre à sa place, effacer pour toujours (avec confirmation), tout vider ; la place utilisée est écrite en bas.
- [ ] Au bout de 60 jours, chaque chose s'efface toute seule (choix de l'utilisateur, 25.12) ; le joueur règle le nombre de jours. Conseillé, à confirmer : les jours restants écrits sous chaque chose, et un choix « Jamais ».
- [ ] Elle remplace la corbeille de Windows pour les instances.
- Limites : un monde supprimé dans une ancienne version n'y va pas ; les versions du jeu non plus, on peut les retélécharger.

## 0.1.3.7 : chargement, pinceau et pause

Tous les tests GitHub.

- [ ] Barre de chargement régulière (#408).
- [ ] Pinceau : le clic droit (une partie de #439, petits angles et formes).
- [ ] Menu pause : sauvegarder, sauvegarder et quitter, quitter sans sauvegarder (#196) ; sauvegarde automatique (#197).
- Pas de croix dans le menu pause (choix du 25.12) : on ne quitte le jeu que depuis son accueil, jamais d'un clic pendant une partie.

## Ensuite, dans la série

- [ ] **0.1.3.8 : profils de joueurs** (#271). Peut passer avant la 0.1.3.7 si l'utilisateur préfère. À décider : les mondes sont-ils partagés entre les profils ?
- [ ] **Rapport de plantage** (#313) : la page reste vide tant que l'utilisateur n'a pas décidé son contenu.
- [ ] **Launcher séparé du jeu** (#237), effort extra : un petit programme à part, qui se met à jour tout seul.
  - [ ] **Et les instances avec lui** (demande du 25.12) : ouvrir directement une instance depuis Windows, sans passer par le jeu, naviguer dedans
        (mondes, réglages), puis choisir la version à ouvrir. À décider : un seul programme pour les deux (conseillé), ou deux.
- [ ] **Effets préparés à l'export** (#410) : à revoir, le premier lancement étant corrigé autrement. Seulement quand l'utilisateur n'est pas devant son PC.
- [ ] **Jouer sur téléphone** (#168) : en fin de série.

## Plus tard, hors de la série

- **Mods** (#443) : un dossier `mods` dans chaque instance, directement à côté de `mondes`, `parametres` et `instance.json`. Le jeu doit d'abord savoir les lire, sans danger pour le PC du joueur.
