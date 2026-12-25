# OrbMeka™ — prototype 0.1.3.5

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.1.2](anciennes-versions/0.1.2.md) · [0.1.1](anciennes-versions/0.1.1.md) · [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.1.3.5 — Un launcher pour chaque instance
Demandes de l'utilisateur (#445). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md.
- **Jeu principal** : ses mondes et ses fichiers ne bougent pas ; un seul fichier s'ajoute, `launcher/partie-en-cours.json` (la note de la partie, pour une version du jeu 0.1.3.2 ou plus).
- **Versions du jeu d'une instance** : `<instance>/versions-du-jeu/<version>/`. Une version déjà sur le PC y est mise par des liens physiques de Windows (aucune place en plus sur le même disque), sinon copiée,
  sinon téléchargée (launcher.gd : `bring`, `install_with` ; instances.gd : `sources`).
- **Anciennes versions du jeu** (avant la 0.1.3.5) : `OrbMeka.jeu` au lieu d'`OrbMeka.exe`, car un double-clic ouvrirait les mondes du jeu principal. Case « Autoriser les anciennes versions du jeu » et
  écran d'avertissement : launcher_page.gd, launcher_worlds.gd (`ask_old_versions`).
- **Double-clic** à partir de la 0.1.3.5 : le programme reconnaît son instance à son dossier (instances.gd : `home_of_program`).
- **Page Instances** : jouer (triangle vert), entrer (porte), launcher de l'instance (fusée bleue), « Tout copier dans une nouvelle instance » (launcher_instances.gd).
- **Deux programmes à la fois** : on n'entre pas dans une instance ouverte dans une autre fenêtre (instances.gd : `choose`, `held`), rien ne se lance pendant qu'elle est ouverte ou qu'on la range (`launch`),
  et un changement de version du jeu regarde à chaque étape si elle vient d'être ouverte ailleurs (launcher_page.gd : `change_version`). Trouvé par une relecture, chaque cas a son test.
- **Numéros** : le launcher passe au 2 (`LAUNCHER`), l'organisation des instances reste au 1 (`LAYOUT`).
- **Images** : sources_blender/menus/generer_images_launcher.py. Captures : tools/capture_instances.gd.
- **Nouveau test** : versions_instance. **Tests réussis** : versions_instance, instances, launcher, launcher_dossiers, public_launcher, ecran_depart, copies_mondes, menu_copies,
  dossiers_mondes, dossiers_partie, dossiers_menu, rangement_mondes, reglages_ranges, history_resume, telechargement, security_cleanup, prototype, demarrage_windows, outils_ranges, layout_lines, juridiques. Tous les tests GitHub : verts.
- **Banc d'essai** avec le vrai code des anciennes versions du jeu (tools/essais_versions/essais.py) : 80 essais, 3242 vérifications, 0 échec. Une fois, avant les dernières corrections, un arrêt pendant
  l'écriture de mondes-versions.json a fait compter « 0 monde » au launcher de la 0.1.3.3 (aucun monde perdu) ; pas revu ensuite : à regarder au grand test.
- **Essai réel** : le jeu exporté, sans fenêtre, dans un faux dossier de données : posé dans une instance, il ouvre cette instance, même si une autre était choisie ; joué en dernier dans une autre version, il
  n'ouvre aucun monde avant la réponse ; une version qui manque dans une instance y est mise toute seule, par lien physique ; ouvert une deuxième fois dans la même instance, il n'y entre pas.
- **Limites** : instances sous Windows seulement ; sur un autre disque, une version du jeu est copiée et prend sa place.
- **Suite** : 0.1.3.6, l'instance par défaut « Mon jeu » (#448), le sous-dossier en exception (#449), la Poubelle (#444) et « Réparer » (#450), puis un grand test des données avant de la publier.
- **À tester** : bureau → Instances : le triangle vert, puis la fusée d'une instance.

## 0.1.3.4 — De vrais dossiers de mondes dans les instances
Demandes de l'utilisateur (#441). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md.
- **Jeu principal** : rien ne change, ni ses fichiers, ni ses trois listes. Sauf « Créer un monde », tout ce qui suit ne vaut que dans une instance en 0.1.3.4 ou plus (`Folders.on`).
- **Créer un monde**, partout (choix de l'utilisateur) : « Créer » visible sans descendre, juste sous « Par défaut / Mode développeur » ; « Plus de paramètres » déplie les attributs et le monde
  personnalisé (app.gd : `toggle_create_more`) ; flèche de retour et titre au-dessus de ce qui défile (app_base.gd : `menu_head`). Un monde trop récent dit sa version (app_copies.gd : `newer_text`).
- **Dossiers** : `mondes/<dossiers…>/<monde>/` ; un monde est reconnu à son `monde.json`, qui dit maintenant tout de lui. Les propriétés d'un dossier sont dans son `dossier.json`
  (« versions_securisees », « protege »), et valent pour ses sous-dossiers. Copies à part : `mondes-copies/<monde>/`. Format : scripts/launcher/world_folders.gd ; détail technique : ORGANISATION.txt.
- **Code** : scripts/world/world_tree.gd (le catalogue d'une instance), tree_shelves.gd (le même accès que les trois listes), world_layout.gd (des listes aux dossiers, et retour) ;
  la page : scripts/menus/app_folders.gd.
- **Autres versions du jeu** : avant d'en lancer une plus ancienne, le launcher copie les mondes de l'instance, puis les remet là où elle les cherche (« Par défaut » ou « Versions sécurisées ») ; au retour, `mondes-places.json` dit où
  était chacun. L'organisation des instances garde le numéro 1.
- **Launcher** : « Tout cocher », la place de chaque monde gardée (world_copies.gd : `send`), une barre pendant la copie, « Réessayer » pour ceux qui n'ont pas pu être copiés ;
  le nombre de mondes d'une instance compte ses dossiers (instances.gd : `worlds_in`).
- **Images** : sources_blender/menus/generer_images_mondes.py. Captures : tools/capture_dossiers.gd, tools/capture_launcher_dossiers.gd.
- **Monde déplacé pendant la partie** : world.gd (`_follow_folder`) le retrouve par son identifiant avant d'enregistrer ; introuvable, rien n'est écrit. Dans les menus,
  world_tree.gd (`away`) lit quel monde est dans le dossier juste avant d'agir.
- **Écrire et effacer** : chaque fichier est relu en taille avant de remplacer l'ancien (disque plein) ; effacer refuse une adresse vide ou trop courte ;
  un fichier tenu par un autre programme est réessayé 0,2 s (scripts/launcher/safe_files.gd, sans rien du jeu : l'écran de départ le lit aussi).
- **Deux fenêtres ouvertes** : chaque programme tient ouvert un petit fichier dans « launcher » de l'instance (`ouverte-<numéro>.txt` : il y est entré ;
  `rangement-<numéro>.txt` : il range ses mondes) ; Windows refuse alors de déplacer ce dossier, et un programme planté libère tout (safe_files.gd : `hold`, `held`).
  Un vrai dossier à la place d'un lien va dans OrbMeka-versions/OrbMeka-a-retrouver/<date>/ (instances.gd : `_set_aside`).
- **Tests** : run_all.ps1 donne un faux dossier de données aux tests ; avant, leurs journaux remplaçaient ceux du joueur dans OrbMeka/logs.
- **Nouveaux tests** : dossiers_mondes, dossiers_mondes_abimes, dossiers_partie, rangement_mondes, rangement_coupures, rangement_ensemble, dossiers_menu, launcher_dossiers. **Tests réussis** en local : 34 fichiers (mondes, copies, launcher, instances, menus, sauvegarde, juridiques). **Essais avec le vrai code d'anciennes versions** (0.0.8.115, 0.1.2.6, 0.1.3.2, 0.1.3.3 ;
  tools/essais_versions/essais.py) : 50 essais réussis, aucun monde ni aucune copie perdus, allers et retours, rangement arrêté et launcher de la 0.1.3.3 compris.
- **Limites** : instances sous Windows seulement ; le launcher de la 0.1.3.3 ne range pas les mondes avant de lancer une version plus ancienne : ceux des dossiers y sont invisibles, mais
  toujours là ; « copies », « zones » et « eau » sont réservés au jeu (`Folders.reserved` ; la 0.1.3.3 prendrait les mondes d'un dossier « copies » pour des copies de sécurité).
- **Suite** : 0.1.3.5, un launcher par instance (#445).
- **À tester** : dans une instance, Mes mondes : créer un dossier, y ranger un monde (le carton) ; ses propriétés → Protégé ; puis renommer le dossier d'un monde dans l'explorateur et revenir dans le jeu.

## 0.1.3.3 — Instances : une version du jeu, avec ses mondes à elle
Demandes de l'utilisateur (#442). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md.
- **Dossiers** : à côté de `OrbMeka` (le jeu principal, jamais déplacé), `OrbMeka-versions/OrbMeka-instances-1/` : de vrais dossiers, une instance par dossier
  « nom - version », avec `instance.json`, `worlds.json`, `mondes/`, `parametres/`. Le 1 est l'organisation (`LAYOUT`) : une nouvelle organisation aura son propre dossier.
- **Code** : scripts/launcher/instances.gd (dossiers, choix, lancement) et launcher_instances.gd (la page). Une version, même ancienne, lit une instance par un lien
  Windows (`launcher/liens/`) donné dans APPDATA : elle y trouve les mêmes noms que d'habitude.
- **Réglages** : scripts/menus/settings_files.gd dit où est chaque fichier : un dossier par thème dans une instance en 0.1.3.3 ou plus, les noms d'avant ailleurs ;
  scripts/player/brush_files.gd : un fichier par pinceau. Un nouveau fichier de réglages s'ajoute à `PLACES`.
- **Paramètres du bureau** : un engrenage et une page vide par application (start_screen.gd, `OPTIONS`) ; leurs dossiers, vides aussi : `OrbMeka-versions/OrbMeka-parametres/` (instances.gd, `own_settings`).
- **Même version que le programme ouvert** : l'écran de départ se refait dans les données de l'instance ; sinon, « Jouer » lance l'autre version.
- **Premier lancement** : addons/demarrage_windows/ (défaut du moteur) ; 15 arrêts sur 60 sans, 0 sur 60 avec.
- **Images** : sources_blender/menus/generer_images_launcher.py. Captures : tools/capture_instances.gd.
- **Nouveaux tests** : instances, reglages_ranges, demarrage_windows. **Tests réussis** : 32 en local (tout ce qui a changé), captures regardées en sombre et en clair. **Parcours complet** dans le jeu
  exporté, 9 fois sur 9 : créer un monde, une instance avec sa copie, y entrer, jouer, revenir, lancer la 0.1.2.6 dans la sienne ; l'original n'a pas bougé.
- **Fichiers du joueur** : ajoutés à la main dans une instance, ses mondes ou les dossiers, ils ne gênent pas et ne sont jamais effacés (sauf avec leur instance, dans la corbeille). **Essais réels** : les 0.0.2.10, 0.1.2.6, 0.1.3.1 et 0.1.3.2 lancées sans fenêtre dans une instance d'essai, chacune avec ses mondes ;
  la corbeille de Windows.
- **Limites** : instances sous Windows seulement ; une instance ouverte à la main avec une autre version que la sienne n'est pas surveillée ; Web pas essayé dans un navigateur.
- **Suite** : 0.1.3.4, de vrais dossiers de mondes (#441).
- **À tester** : bureau → Instances, créer une instance avec un monde, y entrer par la porte verte, puis Jouer.

## 0.1.3.2 — Tes mondes protégés, et le téléchargement avec une barre
Demandes de l'utilisateur. La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Version d'un monde** (#440) : `version_monde` dans statistiques.json, la plus récente qui l'a ouvert (scripts/world/world_metadata.gd : `world_version`, `compared`).
- **Copies** : scripts/world/world_copies.gd ; dossier copies/ du monde, une note copie.json par copie. Pages et liste : scripts/menus/app_copies.gd et app.gd.
- **Autre version du jeu** : avant de la lancer, launcher_page.gd copie les mondes en danger et note leurs réglages dans `user://launcher/retour.json` ; au retour il les relit,
  puis launcher_worlds.gd demande quoi garder. Tant que l'autre version est ouverte, l'écran de départ n'ouvre pas les mondes (`worlds_taken`).
- **Téléchargement** (#273) : scripts/menus/launcher.gd écrit le zip par morceaux dans `<version>-en-cours`, vérifie son empreinte, le décompresse par morceaux, puis renomme le dossier.
- **Mesures** : la 0.1.3.1 (85,5 Mo) téléchargée et installée en 11 s ; mémoire 81 → 82 Mo ; annulation en 11 ms au plus.
- **Nouveaux tests** : copies_mondes, menu_copies, telechargement. **Tests réussis** : 33 en local (tout ce qui a changé), captures regardées. **Essais réels** : la 0.1.2.6 lancée sans fenêtre sur un monde d'essai,
  monde intact au retour ; aller-retour avec le code de sept anciennes versions, de la 0.0.4.22 à la 0.1.3.1.
- **Reprendre une copie** : tout se prépare à côté, puis change de place ; une reprise coupée au milieu est finie ou annulée à l'ouverture suivante (`recover`).
- **Limites** : supprimer un monde dans une version d'avant la 0.1.3.2 efface aussi ses copies (elles sont dans son dossier) ; une ancienne version ouverte sans passer
  par le launcher n'est pas surveillée ; coupure d'Internet et disque plein pas essayés en vrai ; pas encore tous les tests
  sur GitHub (prochains : 0.1.3.3).
- **Suite** : un seul dossier « mondes » sur le PC (#441), puis le launcher en programme à part (#237).
- **À tester** : Mes mondes (la version se voit-elle bien ?) ; Launcher → la flèche vers le bas ; jouer un monde dans une ancienne version, puis revenir.

## 0.1.3.1 — Trois applications au départ, et le launcher refait
Début de la série 0.1.3 — Paramètres 5 : Launcher et PC. Demandes de l'utilisateur. Les mondes ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Écran de départ** : scenes/start.tscn (scène de lancement) et scripts/launcher/start_screen.gd. Il ne lit aucun fichier du jeu ; au calme, il construit le launcher,
  puis lit scenes/main.tscn sur un autre fil et le construit dessous, caché (`under_start`). Lien avec les menus : scripts/menus/app_launcher.gd (`go_under_start`, `leave_start`, `last_world`).
- **Launcher** (#251, #192) : scripts/launcher/ : launcher_page.gd (page et onglets), launcher_library.gd (ce que le joueur garde : `user://launcher/bibliotheque.json`),
  launcher_notes.gd (le « i »), launcher_theme.gd. Téléchargement et liste : toujours scripts/menus/launcher.gd ; son nettoyage automatique est enlevé.
- **Images** : sources_blender/menus/generer_images_launcher.py. Captures et temps : tools/capture_launcher.gd.
- **Temps** (RTX 4070, économie d'énergie, jeu lancé par Godot) : écran de départ affiché en 0,8 s, launcher prêt à 0,9 s, jeu prêt à 4,2 s. « Jouer » cliqué aussitôt : dans le monde 8 s
  plus tard, sans image figée au clic (avant cette correction : 4 s).
- **Nouveau test** : ecran_depart ; launcher est réécrit. **Tests réussis** : 29 en local (tout ce qui a changé), captures regardées en sombre et en clair ; pas encore tous les tests sur GitHub (prochains : 0.1.3.3).
- **Limites** : Web pas essayé dans un navigateur ; vrai téléchargement pas refait ; la construction du jeu arrête l'écran de départ un court instant, une seule fois.
- **Suite** : 0.1.3.2, le launcher en programme à part (#237), avec la barre de téléchargement (#273).
- **À tester** : au lancement, Jouer (ton dernier monde s'ouvre-t-il ?) ; Launcher → les quatre onglets ; un vrai téléchargement.

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/start.tscn). En jeu exporté : OrbMeka.exe. L'écran de départ, ou bureau : **Instances** (Windows), **Launcher**, **Jouer** (l'accueil du jeu), **Rapport de plantage**.
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Aide et info**,
   **Historique des versions**, **Aller au launcher**.
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le dupliquer, le supprimer (confirmation demandée), et en faire
   des **copies de sécurité**. À droite de son nom : la version du jeu qui l'a ouvert (vert : celle-ci, bleu : plus ancienne, ▲ : plus récente).
   Dans une instance en 0.1.3.4 ou plus : de vrais dossiers, avec leur chemin en haut, à la place des trois onglets.
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) ; **F1** ou « Retour aux mondes » quitte la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde : pause, retour aux mondes, fermeture (navigateur compris) et toutes les 45 s.
Un nom : 48 caractères au plus, jamais deux fois le même (dans une instance, l'explorateur de Windows peut en faire deux, dans deux dossiers). Un fichier illisible est gardé, jamais remplacé par du vide.
Les mondes d'une ancienne génération vont dans « Versions sécurisées » : ils s'ouvrent toujours et ne changent jamais.
Copies de sécurité : dans le dossier du monde, copies/<date> <heure> - version <X.Y.Z>/ (scripts/world/world_copies.gd).
Dans une instance (0.1.3.4 ou plus) : de vrais dossiers dans mondes/, autant qu'on veut, et les copies à part, dans mondes-copies/<monde>/.

## Mode du monde
- **Survie** ou **Créatif** : choisi à la création, on peut en changer dans la pause.
- **Options du monde** : « Par défaut », ou « Mode développeur » (les réglages de Paramètres → Attributs s'appliquent). Une fois
  utilisé, la mention reste dans Informations du monde (F3).

## Terrain
Monde de 96 × 96 zones de 8 m (768 m de côté), fait à partir de la graine : même graine, même monde. Terrain lisse, creusé et posé par
morceaux de 50 cm (1/8 de bloc). Sous-sol : 5 m de terre, 20 m de pierre, 20 m de pierre sombre, puis la Roche-mère incassable.
Génération actuelle : 35 (détail : scripts/terrain/world_generation.gd).

## Commandes en partie
Toutes se changent dans Paramètres → Contrôles ; l'aide complète est dans le jeu : **Carnet de route (C)**.
- **Bouger** : Z Q S D ; Espace : sauter ; Ctrl : courir (Maj sur le Web) ; Y : se baisser ; Espace deux fois : voler (Créatif).
- **Agir** : clic gauche : creuser, casser, couper, frapper ; clic droit : poser, manger, utiliser ; Alt + B : le pinceau (quoi faire, forme, taille) ;
  Alt + molette : Auto et les pinceaux favoris ; B + molette : taille du geste ; R : ramasser (maintenu : récolter) ; R + I : prendre une poignée de terre, de sable… ; J : jeter.
- **Ouvrir** : I : inventaire ; F : fabrication ; O + D : détecteur ; O + A : fiche de l'animal visé ; C : carnet ; Alt + C : panneau de commandes ;
  O + M : carte ; M + R : point de repère ; O + V : sac posé au sol.
- **Autres** : molette ou 1 à 0 : barre d'objets ; F1 : mondes ; F2 : changer de vue ; F3 : informations du monde ;
  H : retour au départ (Créatif ; en Survie : l'orbe de retour).

## Organisation
- scenes/start.tscn / scripts/launcher/ : écran de départ et launcher.
- scenes/main.tscn / scripts/menus/app.gd : accueil, navigation, liste, création, retour de partie.
- scripts/world/world_catalog.gd : liste des mondes (worlds.json) ; scripts/world/world_store.gd : dossier de chaque monde ; scripts/world/world_tree.gd : les mondes d'une instance, dans leurs dossiers.
- scenes/world.tscn / scripts/world/ : scène de jeu, en huit parties (détail : ORGANISATION.txt).
- scripts/terrain/terrain_generator.gd : profils et cellules déterministes, séparés de l'affichage.
- scripts/player/player.gd : caméra, déplacements, collisions et commandes.
- scripts/player/action_timing.gd : délais de casse/pose et tolérances de saut.
- tests/ : tests sans fenêtre, sans injection d'entrée système.

Les objets 3D sont construits au lancement : world.tscn semble vide dans l'éditeur.
Pour le parcours complet, F5 lance scenes/start.tscn.
