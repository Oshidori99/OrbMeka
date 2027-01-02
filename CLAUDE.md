# OrbMeka — règles pour Claude

Jeu de construction et d'exploration, Godot 4.7.2 / GDScript (pas de C# : il empêcherait l'export Web). Dépôt public.
Guide : docs/README.md. Fichiers techniques, un par un : docs/ORGANISATION.txt. Versions : docs/HISTORIQUE.txt (le jeu), docs/BUREAU-HISTORIQUE.txt (OrbMeka Bureau).
Suivi : GitHub Project https://github.com/users/Oshidori99/projects/10 (une milestone par série). gh CLI : "C:\Program Files\GitHub CLI\gh.exe".

## Communication
- Répondre en français, de façon **très synthétique**. **Peu à lire** : des images du jeu et quelques lignes simples. Jamais, sauf s'il le demande, un rapport, la liste des corrections ou le détail des tests
  (ils vont dans HISTORIQUE.txt, docs/ et les issues). **Toujours dire**, en court : une contrepartie, un risque, un échec, ce qui n'est pas vérifié, une décision à prendre.
- Il n'est pas expert Git : expliquer simplement.
- **Ne jamais commencer à coder avant « vas-y »** : d'abord un plan court, puis attendre.
- **Prévenir avant d'exécuter** : si une demande en contredit une autre, ne se suit pas logiquement ou semble une moins bonne idée, le dire d'abord (« attention, je pense que… ») avec l'alternative, puis attendre. Il choisit.
- **Plans** : regroupés **par effort** (un titre par niveau : max, extra, élevé, moyen, faible), avec sous chaque titre ses tâches et ses versions, et à la fin les points à éclaircir. Jamais une liste de versions avec l'effort en note.
  Pensés pour des agents en parallèle : des tâches sur des **fichiers différents**, avec à côté de chacune ses fichiers et son agent. Même fichier = même agent, ou deux versions ; un gros fichier que tout le monde touche : le découper d'abord si ça vaut la peine.
- **Modèle et effort** : Claude conseille les deux pour chaque lot. **Un seul modèle par chat** (en changer = nouveau chat). **Opus** par défaut, jusqu'à Opus max si c'est nécessaire. **Fable** seulement pour un lot vraiment difficile, à un effort
  plus bas (Fable élevé vaut déjà plus qu'Opus max) ; Fable max seulement si c'est vraiment, vraiment pertinent (beaucoup de quota et de temps).
  **Le prévenir à chaque fois qu'il doit changer l'effort** (trop bas, trop élevé, ou un lot qui en demande un autre) : dire lequel mettre, avant de commencer ce travail (sa demande, 29.12).
- **Numéros d'une version du jeu** : **majeure . étape . série . lot**. 0.1.3.7 = « le prochain lot » après la 0.1.3.6 ; 0.1.4 = « la prochaine série » ; 0.2 = « la prochaine étape ». Il les oublie : écrire le numéro à côté, les rappeler s'il demande.
- Toujours dire ce qu'est une issue à côté de son numéro (« #291 vie : ortie et recul »). Toujours préciser « version du jeu », « launcher », « instance » ou « OrbMeka Bureau ».
- **À chaque fin de travail** : en une ligne, la version où l'on est (dernière publiée, et celle en cours), puis **« À tester »** : 1 à 3 points au plus, concrets (touche, objet, où regarder), que lui seul peut juger. Une version pas publiée
  n'est pas dans le launcher : elle se teste dans Godot, F5.

## Issues et GitHub Project
- Décisions et corrections : dans des issues détaillées, titres clairs, avec leur **milestone** (la demander si on ne sait pas) et l'étiquette **`Jeu`** ou **`OrbMeka Bureau`** (les deux si elle touche les deux).
- **Colonnes, à chaque début et fin de code**, sans qu'il le demande :
  - avant de coder (« vas-y » dit) : les issues de ce qu'on commence, et seulement elles, en **« In Progress »** (une tâche sans issue : la créer d'abord) ;
  - à la fin ou dès qu'on s'arrête : codée, tests verts = **« À tester »**, encore ouverte, avec un commentaire (la version qui l'a faite, quoi essayer) ; commencée = **« À continuer »**, avec un commentaire (fait, reste) ; pas commencée = « Todo » ;
  - après son essai (sa demande, 31.12) : il dit que c'est bon = fermée et **« Done »** ; il trouve un défaut = « À continuer ». Jamais fermée avant : elle quitterait « À tester » ;
  - « In Progress » = du code s'y écrit en ce moment : jamais une issue en pause, ne pas déplacer celles d'un autre chat.
  - `gh project item-edit --id <élément> --project-id PVT_kwHOB4-0YM4BnvaC --field-id PVTSSF_lAHOB4-0YM4BnvaCzhmSmj0 --single-select-option-id <colonne>` (élément : `gh project item-list 10 --owner Oshidori99 --limit 2000 --format json`) ;
    colonnes : Todo f75ad846, In Progress 47fc9ee4, À continuer e5fac3ef, À tester 882d4624, Done 98236657.
- Garder l'ordre de ses onglets, par milestone : ne jamais déplacer les éléments ni changer leur tri.
- **Au début de chaque session sur le PC**, sans qu'il le demande : `git pull` (sur `dev`), puis ajouter au Project les issues ouvertes qui n'y sont pas (`gh project item-add 10 --owner Oshidori99 --url <lien>`) et dire lesquelles en une ligne.
- Il ne veut **ni fermer ni fusionner** #42, #139, #157, #94, #165, #176. Toujours ouvertes, comme rappel : #43 (optimisation) et #44 (sécurité).

## Façons de travailler
- Faire les suites évidentes d'une demande dans la même version (un objet qui tombe doit pouvoir se ramasser) ; ne laisser « à faire » que ce qui demande un vrai choix.
- **Code optimisé d'abord** : pour toute mécanique visuelle, proposer d'office la version légère (dessin en série, tas regroupés, sauvegarde légère), chiffrer chaque option et dire laquelle est conseillée.
- Interfaces : **des images partout, le moins de texte possible** (nom au survol, petit chiffre utile dessous). Images manquantes : faites dans Blender, librement ; le dire s'il ne s'ouvre pas.
- **Toujours un aperçu en images** pour tout ce qui se voit : captures dans le chat dès le premier résultat, à chaque étape importante et à la fin. Une image par écran, en grand (1280 × 720 au moins, fenêtre hors écran), sombre et clair à part,
  une ligne de texte par image au plus. Les agents donnent les leurs à Claude, qui les envoie.
- Tout nouvel objet marche partout : catalogue du Créatif (bon onglet), carnet de route (case, comment l'obtenir ; ses à-côtés directement sous elle), icône, détails, en main, au sol, ramassable.
- Tout ce qui s'ajoute au monde (arbre, plante, rocher, matière, animal) s'ajoute aussi au **monde de test** (scripts/terrain/test_terrain.gd), décor de l'accueil (tests/barriere_test.gd).
- **Fichiers bien rangés** : tout fichier créé par Claude, ses outils ou ses tests dans un dossier clair, jamais en vrac à la racine de user:// ni du projet ; essais dans res://.godot/essais/, effacés à la fin.
- La mémoire de Claude n'est pas visible depuis le cloud : ce qui doit servir partout va ici ou dans une issue.
- **Agents : le plus possible, d'office**, jusqu'à 6 en parallèle, un groupe de fichiers chacun, tant que la mémoire du PC reste sous 80 % (la regarder avant). Exceptions, à dire en une ligne : un risque (mémoire, même fichier, données du joueur),
  une petite tâche, des étapes qui dépendent l'une de l'autre. Un agent teste chaque point fini, jamais du code à moitié écrit ; run_all.ps1 ne tourne qu'une fois à la fois.
- **Un agent d'optimisation par version**, code fini, une seule passe, en parallèle des notes : il relit seulement ce qui vient d'être écrit et les fichiers touchés, sans rien changer de visible. Ancien code : seulement une lenteur mesurée et vite
  corrigée ; sinon une ligne dans docs/idees/optimisation.md. Pas pour une petite version.
- **Ne jamais s'arrêter pendant une attente** (tests GitHub, long essai) : faire la suite déjà acceptée, sans push (il arrêterait les tests GitHub) et sans changer les fichiers en train d'être testés.

## Juridique (prioritaire)
- Signaler **immédiatement** tout risque : droit suisse/UE, autres jeux et éditeurs (surtout le jeu de blocs le plus connu), licences, données personnelles. Voir « Cadre juridique » dans README.md.
- Ne rien reprendre d'un autre jeu (code, assets, noms, éléments emblématiques, interface identique) : tout est original, mécaniques et noms compris. Ne jamais citer un autre jeu dans le dépôt.
- Sons et assets externes : CC0 de préférence, licence lue sur la page et notée dans assets/sounds/CREDITS.txt (sons) et README.md ; **jamais un son ou asset fait pour un autre jeu**, même en CC0. Découpe des sons :
  tools/sons/decouper_sons.py (un lot par version, 3e argument pour ne refaire que ce lot).

## Règles du jeu
- Animaux en trois familles : **célestes** (très mignons) : impossible de les attaquer (qui essaie voit Nekoshi céleste apparaître, avec couronne, bâton et éclair, #60) ; **neutres** : ils ripostent, mais n'attaquent jamais les premiers ;
  **hostiles** : ils attaquent et peuvent mourir, rien de gore, pas trop effrayants. Les Meka (robots) ne sont ni forcément méchants, ni forcément gentils.
- **Aucun animal ne mange jamais un céleste** ; les neutres peuvent manger d'autres neutres (rare). Un animal qu'on peut attaquer ne doit pas être trop mignon.
- Le chat céleste s'appelle **Nekoshi**, jamais « Brioche » à l'écran (nom interne `brioche` gardé).
- Qualité d'abord : sur PC, 5 à 5,5 Go de mémoire au plus (environ 3 Go aujourd'hui) ; enlever seulement le gaspillage. Web : réglages plus légers. Mesurer sur PC et sur le Web.

## Structure
- scenes/ : desk.tscn (OrbMeka Bureau, un deuxième programme du même projet, export « Bureau »), first.tscn (lancée en premier sur PC, met la fenêtre à sa place, puis ouvre start.tscn ; #507), start.tscn (écran de départ du jeu, ne lit rien du jeu), main.tscn (menus), world.tscn (partie). tests/ : tests sans fenêtre.
- scripts/ : **un sous-dossier par thème** (launcher, menus, player, animals, items, terrain, nature, world, sounds, diagnostic). Paramètres : un fichier par dossier dans scripts/menus/settings/. Sons : assets/sounds/effets/<thème>/, et leur nom dans
  FOLDERS (scripts/sounds/game_sounds.gd).
- **La partie est en huit fichiers**, scripts/world/ : world_base → world_terrain → world_rocks → world_trees → world_items → world_animals → world_survival → world.gd (chacun s'appuie sur le précédent). Lire seulement la partie utile. Une fonction
  appelée par une partie d'avant a un « relais » à la fin de world_base.gd (mêmes arguments, même type rendu) ; une constante ou variable partagée va dans world_base.gd (tests/monde_parties_test.gd).
- Garder les .gd.uid avec leurs scripts. Ne pas toucher au cache de .godot/. Fichiers Blender (.blend) : hors du dépôt, dans « ..\Blender », sauvegardés par lui-même. Pas d'archive par série : le tag et sa Release suffisent.
- **Données du joueur** : dans user://, jamais dans les sources. Le détail, fichier par fichier : docs/ORGANISATION.txt, « OÙ SONT LES DONNÉES DU JOUEUR » (à lire avant d'y toucher). L'essentiel :
  - `OrbMeka` (« Anciennes versions du jeu » à l'écran) : réglages dans parametres/, mondes dans mondes/<nom>/ avec worlds.json comme liste, versions installées dans launcher/ ;
  - `OrbMeka-bureau` : instances/<nom>/ (dont « Mon jeu », où jouent la 0.1.3.6 et les suivantes ; ses versions du jeu dans launcher/versions/), parametres/, applications/, sauvegardes/, programme/ (OrbMeka Bureau et ses versions) ;
  - dans une instance en 0.1.3.4 ou plus, les mondes sont dans de vrais dossiers (world_folders.gd, world_tree.gd, world_layout.gd) ; adresse des copies : toujours Folders.copies_root ;
  - nouveau fichier de réglages : l'ajouter à PLACES (scripts/menus/settings_files.gd) ; nouveau dossier du bureau : l'expliquer dans LISEZ-MOI.txt (`BUREAU_README_TEXT`) ; cache/ : effaçable, jamais une donnée du monde.

## Sécurité des données du joueur (prioritaire)
Tout est dans %APPDATA%/Godot/app_userdata/. **Aucun monde ne doit jamais être perdu**, dans aucune version.
- **`OrbMeka` = l'ancienne organisation** : jamais déplacé, renommé ni réorganisé ; toutes les versions jusqu'à la 0.1.3.5 le lisent là. Ses fichiers gardent leurs noms et leurs places (une donnée nouvelle s'ajoute à côté).
- **Tout ce qui change l'organisation des fichiers et des dossiers va dans `OrbMeka-bureau`**, jamais dans `OrbMeka`.
- **L'organisation des instances a un numéro** (`LAYOUT`, 1 ; « rangement » dans instance.json), à part de la version du jeu ; celle du bureau a le sien (organisation.json). Un changement = un numéro de plus, une sauvegarde avant (automatique s'il est
  très gros), puis la mise à jour des fichiers (#464) ; jamais un nouveau dossier. Un ajout que la 0.1.3.3 supporte sans rien abîmer garde le numéro. Impossible sans risque : le lui dire avant de coder.
  Le nouveau numéro s'écrit avant de bouger le premier fichier, et un nouvel OrbMeka Bureau sort en même temps : sinon l'ancien abîmerait ce qu'il ne connaît pas.
- **Un raccourci de monde** (<instance>/raccourcis/, world_shortcuts.gd, #451) est une porte : le monde ne s'ouvre que dans son instance ; rien n'est jamais écrit chez lui, ni refait s'il est introuvable ; jamais vers le monde d'un autre joueur.
- **Une copie avant tout changement** : version d'une instance changée, version plus ancienne lancée, copie de sécurité reprise, fichiers renommés. Une conversion ratée remet tout comme avant ; écrire à côté puis remplacer, jamais un fichier à moitié écrit.
- **« Réparer » suit l'organisation des fichiers** : à chaque changement (nouveau fichier, nom, place, format), mettre à jour dans la même version scripts/launcher/repair.gd et ses tests (tests/reparer*_test.gd), et regarder la Poubelle (trash_bin.gd) et
  « Tout sauvegarder » (backup.gd).
- **Un programme n'ouvre jamais les mondes d'une instance d'une autre version** : il lance cette version-là. Ne jamais toucher à ce qui vient d'un numéro plus grand.
- **worlds.json** : un monde dont le dossier a bougé y est recréé **vide** par les versions 0.0.5.20 à 0.1.3.3 : ne jamais y laisser un monde rangé ailleurs. Un monde quitte sa liste **avant** de bouger, et n'entre dans une liste qu'**après** être arrivé.
  Vrai code des anciennes versions : `py -3.13 tools\essais_versions\essais.py`.
- **Une ancienne version du jeu dans une instance** : avant la 0.1.3.5, seulement si sa case est cochée ; avant la 0.1.3.6, seulement par le launcher (OrbMeka.jeu) ; un double-clic ouvrirait les mondes du jeu principal. Ne jamais lui rendre son nom en .exe.
- **Supprimer** : une instance, ou un monde d'une instance, va dans la Poubelle du bureau (60 jours par défaut, annoncé puis effacé un autre jour), sauf les versions du jeu (elles se retéléchargent) ; jamais l'instance où l'on est, ni le jeu principal.
  Exception (son choix, 28.12, à partir d'OrbMeka Bureau 0.3, #492) : un monde des « Anciennes versions du jeu » (dossier `OrbMeka`) peut se supprimer depuis « Stockage », un à la fois, avec une question, jeu fermé, toujours vers la Poubelle ; il quitte les
  listes avant de bouger, et le retour à sa place est essayé avec le vrai code des anciennes versions. Rien d'autre n'y est touché.
- **Liens Windows** (launcher/liens/, shader_cache d'une instance) : enlever le lien seul, jamais effacer en passant à travers. Adresse d'un dossier : au plus 252 lettres, sinon le moteur le croit vide, sans erreur.
- **orbmeka_demarrage.dll** reste à côté d'OrbMeka.exe (arrêt brutal au premier lancement sinon) : vérifier qu'elle est dans le zip Windows de chaque Release.
- **Essais** : jamais sur les vrais mondes ni les vraies instances ; un faux APPDATA dans res://.godot/essais/, effacé à la fin. Avant d'écrire, d'effacer ou de renommer, un essai demande `Essais.dedans(chemin, dossier d'essai)` (tools/essais.gd) :
  une adresse vide veut dire la racine du projet.

## OrbMeka Bureau : versions
- OrbMeka Bureau et chacune de ses applications ont leur propre numéro (scripts/launcher/desk.gd : VERSION, APPS). **Le lui dire à chaque changement** : nom, ancien et nouveau numéro, petite note. Sans consigne, c'est **le chiffre le plus à droite** qui
  augmente de 1 ; **jamais une version majeure** (1.0, 2.0…) sans qu'il l'ait demandée.
- **Son numéro ne suit pas celui du jeu** (son choix, 28.12) : il ne monte que si le bureau change lui-même. Il s'occupe donc d'instances dans une version du jeu plus récente que lui, d'après leur « rangement » (scripts/launcher/known_layout.gd, #495).
- **Il peut sortir seul** (à partir de la 0.3) : tag `bureau-X.Y`, jamais une Release à lui (les launchers 0.0.4 à 0.0.4.20 la prendraient pour le jeu) ; bureau.yml met ses fichiers dans la Release « Latest » du jeu. Une mauvaise version :
  `py -3.13 tools/publier_bureau.py retirer X.Y <dossier d'essai>`, puis un numéro de plus.
- **Chaque version reste disponible** dans « Versions d'OrbMeka Bureau » (engrenage du bureau) : son OrbMeka-Bureau-<version>.zip est dans une Release du jeu ; ne jamais supprimer une Release qui en a un, ni refaire un numéro publié ; le vérifier après
  chaque publication où son numéro change.
- **Essais déjà faits** : docs/essais/bureau-<version>.md, à lire avant de relire ou d'essayer le bureau, et à tenir à jour (fait, jamais essayé, limites gardées) ; un essai vert se refait seulement si un de ses fichiers a changé.
- **Revenir en arrière reste sans danger** : avant de publier une nouvelle version du bureau, essayer avec les vrais programmes le retour à **toutes** les anciennes, même la 0.1, puis de nouveau la nouvelle (`py -3.13 tools/exporter_bureau.py`, puis
  `essais.py --partie 8`) : mondes, instances, réglages, Poubelle et sauvegardes pareils fichier par fichier. Un danger : le corriger, ou le lui dire avant de publier.

## Le monde
- Terrain lisse sculptable (scripts/terrain/smooth_terrain.gd) : zones de 8 × 8 × 8 m (world_zones.gd), sous-cellules de 50 cm. Sauvegarde de l'état des zones modifiées, pas geste par geste : mondes légers, seulement les changements.
- **Même graine = même monde.** Génération numérotée (world_generation.gd, VERSION, aujourd'hui 35) : **une génération qui change = un nouveau numéro** ; un tirage d'espèce qui change = une nouvelle version d'apparition (SPECIES.<espèce>.version, gardée dans
  monde.json). Les mondes existants ne changent jamais.
- **Nouveauté réservée aux nouveaux mondes** (#396) : un numéro gardé par monde et regardé par `is_old` (scripts/world/world_shelves.gd) ; les anciens mondes vont dans « Versions sécurisées ». Un nouveau genre de numéro : l'ajouter à `is_old` et à `old_text`.
- Monde de 96 × 96 zones (768 m) ; 5 m de terre, 20 m de pierre, 20 m de pierre sombre, puis la « Roche-mère » incassable à 45 m (ne pas reprendre le nom anglais courant d'un autre jeu).
- **Dans le code du jeu, pendant une partie** : ne jamais redemander un modèle ou une image à la carte graphique (surface_get_arrays, create_convex_shape, get_faces, get_image : une image entière d'attente sur un PC bon marché). mesh_arrays.gd garde les
  points (tests/modeles_gardes_test.gd).
- **Gravité** (tests/gravite_test.gd, cliff_fall_test.gd) : rien ne reste en l'air sans appui (rochers taillés, cailloux, objets, bois, arbres couchés : posés sur le sol réel, rochers compris) ; le sol d'origine ne tombe que si le joueur creuse à 1 m, jamais en
  chaîne ; sable à 34° au plus, jamais en plafond ; terre en pente raide, petit plafond de 1 m ; la pierre ne tombe pas. Plus tard : poutres pour soutenir la terre.

## Séries
- Finie : 0.1.3 — Paramètres 5 : Launcher et PC (30.12.2026). En cours : 0.1.4 — Paramètres 6 : Sauvegarde et chargement (0.1.4 sortie le 30.12.2026, 0.1.4.1 le 02.01.2027). À venir : 0.1.5 — Gameplay 3 : Animaux, gestes et réglages ; 0.1.6 — Gameplay 4 : Métaux, outils et construire ; 0.1.7 — Gameplay 5 : Nourriture ;
  0.1.8 — Gameplay 6 : Nuit, ruines et exploration ; 0.1.9 — Monde 3 : Terrain, grottes et forêts ; 0.1.10 — Monde 4 : Eau ; 0.1.11 — Monde 5 : Ciel et climat ; puis « 0.2… », à trier avec lui. Le contenu de chacune est dans sa milestone. La 0.1 est un repère, pas une série.
- **Milestones avec deux chiffres** (0.1.04, 0.1.10) : GitHub trie comme du texte. Les versions du jeu gardent leur numéro normal.
- **20 issues au plus par série** : au-delà, la couper. Un thème par série, plusieurs séries si besoin, avec des noms clairs (Gameplay 3, Gameplay 4).
- **0.1.3** : plan et choix dans docs/ORGANISATION-0.1.3.md (à lire avant de toucher au launcher ou aux instances).
- Rappels :
  - #410 (effets préparés à l'export) : **seulement quand il n'est pas devant son PC**, l'éditeur s'ouvre en grand ;
  - #368 (couronne en or de Nekoshi, 0.1.5) : **lui rappeler de régler Opus max** ; sa mère « Mère Neko-chan », déesse, se passe la couronne avec lui ;
  - la touche B seule est gardée pour #385 (tête à l'envers) ; le pinceau est sur Alt + B ;
  - #438 (saut plus réaliste) : valeurs déjà essayées, notées dans l'issue ; #443 (mods, 0.2) : sécurité à décider d'abord ;
  - optimisation : `.\tools\mesurer.ps1` (`-Carte 1` = Radeon 610M, le « PC bon marché » ; résultats dans docs/mesures/), idées dans docs/idees/optimisation.md (pas commencées : partie 8.5) ;
  - navigateurs du clavier : compléter BROWSERS_TRIED (scripts/menus/app_keyboard.gd) après un essai.

## Tests
Depuis PowerShell, à la racine du projet :

    .\tests\run_all.ps1 -Only fly,controls   # chaque version : seulement les tests de ce qui a changé
    .\tests\run_all.ps1                      # tous : seulement sur demande

- Les tests juridiques passent **toujours**, même avec -Only.
- **Sécurité du PC** (il a déjà planté, mémoire à 99 %) : run_all.ps1 lance 6 tests à la fois, 3 au-delà de 75 % de mémoire ou 85 % de processeur, plus aucun au-delà de 85 % de mémoire, et arrête tout au-delà de 90 %. Jamais de tests depuis deux sessions à la
  fois ; -Jobs 2 en économie d'énergie ou avec d'autres gros programmes (Blender, éditeur Godot).
- **Toujours faire attention** au PC, aux vrais mondes, au dépôt et aux données privées (effacer, écraser, arrêter un programme, télécharger, réglages de Windows, Git) ; lancer peu de programmes : un seul script qui fait tout plutôt qu'un par fichier.
- Godot : C:\Users\Dev\Desktop\Godot_v4.7.2-stable_win64.exe (pas le « …_console.exe »). Un seul test :
  `$env:APPDATA="$PWD\.godot\essais\appdata"; & '<Godot>' --headless --path . --script res://tests/<nom>_test.gd | Out-Host` (« | Out-Host » attend la fin et montre la sortie).
- **Toujours un faux APPDATA et une limite de temps**, pour un test, une capture ou une mesure : sinon ses journaux remplacent ceux du joueur.
- Fenêtre ouverte par Claude : **la plus discrète possible** (480 × 270, sans bord, en bas à droite ou hors écran, WINDOW_FLAG_NO_FOCUS), **sans jamais capturer la souris**, fermée aussitôt ; sinon --headless.
  Seul scripts/player/mouse.gd prend la souris, jamais avec --script. Les versions 0.1.3.10 et avant la prennent toujours : les essayer sans fenêtre, ou lui demander d'abord.
- **Même quand il joue** : faire les tests utiles, et une fenêtre seulement si elle apporte quelque chose. Moins de tests à la fois dès 80 % de mémoire, vraiment limité à 85 %.
- Vérifier avec **son** personnage (user://parametres/personnage.json) et sa sauvegarde : tools/capture_porte.gd. Ce qui ne se juge qu'en jouant : « à tester manuellement ».
- Web : ne pas mesurer dans le navigateur intégré de Claude (environ 1 FPS) ni y ouvrir itch.io ; mesurer l'export Web autrement, ou lui demander.

## Rythme de publication
- **Une version = 5 à 8 points** (4 pour de petits bugs ou des points compliqués), et **une Release à chaque version**, une fois réussis les tests de ce qui a changé.
- **Tous les tests GitHub une version sur 3**, et aussi pour la **dernière version d'une série** et la correction d'un **bug grave** : `[tests]` à la fin du titre du commit, push sur `dev`, corriger, publier **une fois vert** (un nouveau push arrête ces tests).
  Derniers : 0.1.4.1 ; prochains : la troisième version après elle.
- **Notes de version** (#419) : « X.Y.Z — titre court », puis un point par nouveauté, **toutes**, en phrases précises : mot-clé, ce qui change, avant et maintenant, la touche ou l'objet. Avant de publier, relire tout le diff et les issues.
- **Notes du jeu et d'OrbMeka Bureau séparées** (28.12) : docs/HISTORIQUE.txt ne parle que du jeu. Tout ce qui est dans OrbMeka Bureau ou ses applications (launcher, Instances, Poubelle, « Réparer », rapport de plantage, Stockage, zips, Mods) va seulement dans
  docs/BUREAU-HISTORIQUE.txt. Exception : les points lus par le launcher (« panneau … », « launcher X.Y.Z ou plus ») restent dans HISTORIQUE.txt.
- **Nettoyage toutes les 7 versions du jeu** (son choix, 28.12) : alléger CLAUDE.md et la mémoire de Claude (et docs/ORGANISATION.txt si besoin). Copie de sécurité d'abord, partir des fichiers tels qu'ils sont sur le PC, comparer l'ancien et le nouveau pour
  qu'aucune règle ni aucun choix ne manque, **lui montrer la liste de ce qui part avant d'enregistrer dans Git**. Entre deux versions, jamais pendant qu'un autre chat code. Le lui proposer quand c'est le moment.
  Dernier : 28.12.2026, après la 0.1.3.10 (compter les versions du jeu publiées depuis, dans docs/HISTORIQUE.txt).
- **Organisation des versions** (#428) : si elle change (numéros, séries, rythme, tests, pages Web), compléter dans la même version docs/ORGANISATION-DES-VERSIONS.md (« À partir de la X.Y.Z : … »). Ce texte est affiché dans le jeu : seulement des faits vérifiés,
  rien de privé, Markdown simple (#, ##, -, **gras**).

## Nouvelle version
`dev` : travail en cours. `main` : seulement les versions validées. Un tag `vX.Y.Z` lance .github/workflows/build.yml : exports Windows, Web et Bureau, Release GitHub, puis itch.io. Reconstruire un ancien tag : Actions > Build > Run workflow, jamais « Re-run ». Un tag `bureau-X.Y` lance bureau.yml : OrbMeka Bureau seul.
Ne jamais lire, afficher ni demander la clé itch.io : il la met lui-même dans les Secrets.
1. Numéro dans project.godot (config/version) et en tête de docs/README.md et README.md. Vitrine de l'accueil : section VITRINE de scripts/menus/menu_showcase.gd (nouvelle série : SERIES_NAME).
2. Entrée en haut de docs/HISTORIQUE.txt.
   - **Panneau d'attention** : une version qui range autrement les fichiers du joueur, et elle seule, a un point « <quoi> (panneau jaune|orange|rouge) : <explication> », lu par le launcher. Couleur : scripts/launcher/version_signs.gd (orange : des fichiers
     bougent ou changent de nom ; rouge : un monde peut perdre quelque chose, ou pas de retour possible).
   - **Launcher trop ancien** (#462) : une version du jeu que les launchers d'avant ne savent pas lancer a un point « <quoi> (launcher X.Y.Z ou plus) : <explication> ».
3. Section dans docs/README.md : ce qui change, tests réussis, ce qui reste à tester. À la fin d'une série, ses sections vont dans docs/anciennes-versions/<série>.md.
   **OrbMeka Bureau** : si un fichier qu'il emporte change, son numéro monte (desk.gd), avec ses points dans docs/BUREAU-HISTORIQUE.txt. Un fichier de plus chargé par le bureau : `tools/bureau_fichiers.gd -- --ecrire` (tests/bureau_export_test.gd).
4. **Publier**, avec son oui : commit et push sur `dev`, Action Dev verte ; `git checkout main`, `git merge dev -m "X.Y.Z"`, `git tag vX.Y.Z` ; `git push origin dev vX.Y.Z` d'abord, puis `git push origin main` une fois la Release faite (sinon le lien
   « Télécharge OrbMeka Bureau » ne mène nulle part) ; revenir sur `dev`.
5. Vérifier l'Action Build et la Release, y mettre les nouveautés de toutes les versions depuis la dernière (`gh release edit vX.Y.Z --notes-file <fichier>`), en gardant en premier la ligne « Windows : télécharge OrbMeka-Bureau.exe ». Ne pas fermer les issues : elles attendent son essai dans « À tester ».
6. Début d'une nouvelle série : lui rappeler de sauvegarder ses fichiers Blender (.blend).

**OrbMeka Bureau seul**, avec son oui : numéro et notes, `dev` verte ; sur `main`, seulement docs/BUREAU-HISTORIQUE.txt, .github/workflows et tools/publier_bureau.py (README.md s'il a changé), jamais le code d'un jeu pas sorti ; push de `main`, puis
`git tag bureau-X.Y` sur `dev` et `git push origin bureau-X.Y` ; ramener `main` dans `dev` ; ajouter ses notes à la Release du jeu.

## Travail depuis le cloud (téléphone)
Rare. Travailler **sur `dev`** (commit + push), jamais en même temps que sur le PC.
- Chaque push sur dev lance .github/workflows/dev.yml : la version Web sur la page d'essais privée, et tous les tests si le commit porte `[tests]` (dans le cloud : toujours). Attendre le résultat et corriger d'abord. La page principale ne reçoit que les versions avec un tag.
- Claude dans le cloud crée les issues avec leur milestone et leur étiquette, mais ne peut pas les ajouter au Project. Il n'a ni Godot, ni Blender, ni les chemins C:\… : images, captures, sons et mesures se font sur le PC.
- Sur téléphone, il ne peut tester que menus et affichage : le lui rappeler pour le gameplay.
- **« Envoie dans main »** (dit par lui, Action Dev verte) : « Nouvelle version », étapes 1 à 5. Ce qui ne peut pas se faire : le noter dans docs/README.md, « À faire sur PC ». De retour sur le PC : `git pull`, rattraper, supprimer la note.
