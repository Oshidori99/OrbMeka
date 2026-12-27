# OrbMeka — règles pour Claude

Jeu de construction et d'exploration, Godot 4.7.2 / GDScript (pas de C# : il empêcherait l'export Web).
Personnages, arbres et plantes 3D faits dans Blender (assets/), sons en partie CC0 ; assets externes seulement sous licence vérifiée, notée dans README.md.
Guide complet : docs/README.md. Fichiers techniques : docs/ORGANISATION.txt. Historique de toutes les versions : docs/HISTORIQUE.txt.
Suivi du travail : GitHub Project https://github.com/users/Oshidori99/projects/10 (une milestone par série, issues détaillées).

## Communication
- Répondre en français, de façon **très synthétique**.
- **Peu à lire** (choix de l'utilisateur, 26.12) : seulement ce qui se comprend très vite : des images du jeu et quelques lignes simples. Jamais, sauf s'il le
  demande, un rapport, la liste des corrections ou le détail des tests (ils vont dans HISTORIQUE.txt, docs/ et les issues). **Toujours dire**, en court :
  une contrepartie ou un point pas top d'une correction, un risque, un échec, ce qui n'est pas vérifié, une décision à prendre.
- L'utilisateur n'est pas expert Git : expliquer les étapes simplement.
- **Prévenir avant d'exécuter** : si une demande contredit une demande précédente, ne se suit pas logiquement, ou semble
  une moins bonne idée qu'une autre, le dire d'abord (« attention, je pense que… ») avec l'alternative, puis attendre.
  Le choix final revient toujours à l'utilisateur.
- **Ne jamais commencer le travail avant « vas-y »** : d'abord un plan court, puis attendre que l'utilisateur dise « vas-y ».
- **Colonnes du GitHub Project, à chaque début et fin de code** (choix de l'utilisateur, 26.12), sans attendre qu'il le demande :
  - **avant d'écrire du code** (plan fait, « vas-y » dit) : toutes les issues de ce qu'on commence passent en **« In Progress »**, et seulement celles-là
    (une tâche du plan sans issue : la créer d'abord, avec sa milestone) ;
  - **à la fin, ou dès qu'on s'arrête** : finie = fermée et **« Done »** ; commencée, pas finie, à reprendre plus tard = **« À continuer »**, avec un
    commentaire dans l'issue (ce qui est fait, ce qui reste) ; pas commencée = retour en « Todo » ;
  - « In Progress » = du code s'y écrit en ce moment, dans un chat ou un autre : ne jamais y laisser une issue en pause, ni déplacer celles d'un autre chat qui code.
    Une issue « À continuer » qu'on reprend repasse en « In Progress ».
  - Commande : `gh project item-edit --id <élément> --project-id PVT_kwHOB4-0YM4BnvaC --field-id PVTSSF_lAHOB4-0YM4BnvaCzhmSmj0 --single-select-option-id <colonne>`
    (l'élément : `gh project item-list 10 --owner Oshidori99 --limit 2000 --format json`) ; colonnes : Todo f75ad846, In Progress 47fc9ee4, À continuer e5fac3ef, Done 98236657.
- **Format des plans** : regroupés **par effort**, un titre par niveau (Effort max, Effort extra, Effort élevé, Effort moyen,
  Effort faible), et sous chaque titre ses tâches et ses versions ; les points à éclaircir à la fin. Jamais une simple
  liste de versions avec l'effort en note : l'utilisateur règle l'effort de Claude avant chaque lot et enchaîne les tâches
  du même effort.
- **Plans pensés pour les agents en parallèle** (choix de l'utilisateur, 24.12) : dans chaque version, choisir des tâches qui touchent des
  **fichiers différents**, et écrire à côté de chacune ses fichiers et son agent. Deux tâches sur le même fichier : le même agent, l'une après
  l'autre, ou deux versions différentes. Un gros fichier que tout le monde touche (ex. scripts/menus/app.gd) : le découper d'abord, si ça en vaut la peine.
- **Noms des quatre chiffres d'une version du jeu** (choix de l'utilisateur, 26.12) : **majeure . étape . série . lot**. La 0.1.3.6 = majeure 0, étape 1, série 3, lot 6 :
  « le lot 6 de la série 3 » ; la 0.1.3.7 = « le prochain lot » ; la 0.1.4 = « la prochaine série » ; la 0.2 = « la prochaine étape ». Il dit qu'il va les oublier :
  les lui rappeler dès qu'il le demande, et écrire quand même le numéro à côté.
- **Versions d'OrbMeka Bureau et de ses applications** (choix de l'utilisateur, 27.12 ; elles ont leur propre numéro, à part de celui du jeu, dès que le bureau est séparé, 0.1.3.9) :
  - **le lui dire à chaque fois** que l'une d'elles change de version, sans attendre qu'il le demande : son nom, l'ancien et le nouveau numéro, et sa petite note de mise à jour ;
  - s'il ne dit rien, c'est **le chiffre le plus à droite** qui augmente de 1 ;
  - **jamais une version majeure** (1.0, 2.0, 3.0…) sans qu'il l'ait demandée ;
  - **chaque version d'OrbMeka Bureau reste disponible** (son choix, 27.12) dans sa page « Versions d'OrbMeka Bureau » (engrenage du bureau), pour pouvoir y revenir, avec ses applications de ce
    moment-là : chaque Release garde OrbMeka-Bureau-<version>.zip (la page le télécharge là), et on ne supprime jamais une Release qui en a un ; le vérifier après chaque publication où son numéro change ;
  - **revenir en arrière doit rester sans danger** (son choix, 27.12) : à chaque nouvelle version d'OrbMeka Bureau, avant de la publier, essayer avec les vrais programmes le retour à **toutes** les anciennes,
    même la première (0.1), puis de nouveau la nouvelle : elles s'ouvrent, mondes, instances, réglages, Poubelle et sauvegardes sont pareils fichier par fichier. Un danger : le corriger, ou le lui dire avant de publier.
- Toujours dire ce qu'est une issue à côté de son numéro (ex. « #291 vie : ortie et recul »), jamais le numéro seul.
- **Modèle et effort** (12.12, revu le 13.12) : l'utilisateur ne peut pas changer de modèle en cours de route (ça arrête tout) :
  **un seul modèle par chat** ; changer de modèle = **nouveau chat**. Claude **conseille** le modèle et l'effort de chaque
  lot (l'utilisateur suit le conseil). **Opus** par défaut (moyen, élevé, extra, et **Opus max** quand c'est nécessaire) ;
  **Fable** seulement pour un lot vraiment difficile, et alors avec **un effort plus bas** (Fable élevé ou extra vaut déjà
  plus qu'Opus max). **Ne jamais proposer Fable en effort max** (trop de quota et de temps). Dans un plan, regrouper les
  lots par effort et dire où changer de chat.
- **À chaque fin de travail** : rappeler en une ligne la version où l'on est (dernière publiée, et celle en cours), puis **« À tester »** : 1 à 3 points
  au plus, que lui seul peut juger, concrets (touche, objet, où regarder ou écouter).

## Façons de travailler (choix de l'utilisateur)
- Faire les suites évidentes d'une demande dans la même version (ex. un objet qui tombe doit pouvoir se ramasser), au lieu
  de les laisser en « pas fait » ; ne garder « à faire » que ce qui demande un vrai choix de l'utilisateur.
- Code optimisé d'abord : pour toute mécanique visuelle (objets nombreux, morceaux 3D, effets), proposer d'office la version
  légère (dessin en série, tas regroupés, sauvegarde légère), chiffrer chaque option et dire laquelle est conseillée.
- Interfaces : **des images partout, le moins de texte possible** (objets proposés en image, nom au survol, petit chiffre
  utile dessous). Images manquantes : faites dans Blender (sur le PC).
- **Blender** (choix de l'utilisateur, 23.12) : s'en servir librement ; si on en a besoin et qu'il ne s'ouvre pas, le lui dire.
- **Toujours un aperçu en images** (choix de l'utilisateur, 25.12) : pour tout ce qui se voit (menu, écran, objet, modèle, effet), lui envoyer des
  captures dans le chat **pendant** le travail, dès le premier résultat même pas fini, puis à chaque étape importante et à la fin ; il dit alors ce
  qui ne lui plaît pas. Une ligne de texte par image au plus. Une image par écran, en grand (1280 × 720 au moins, fenêtre hors écran), sombre et clair à part. Les agents aussi : ils
  donnent leurs captures à Claude, qui les envoie.
- Tout nouvel objet marche partout : catalogue du Créatif (bon onglet), carnet de route (case, comment l'obtenir), icône,
  détails, en main, au sol, ramassable.
- **Fichiers bien rangés** (demande de l'utilisateur, 10.12) : tout fichier créé par Claude, ses outils ou ses tests va dans
  un dossier clair (jamais en vrac à la racine de user:// ni du projet) ; fichiers d'essai dans res://.godot/ ou un dossier
  d'essais, effacés à la fin.
- Décisions et corrections en cours : dans les issues GitHub (détaillées, titres clairs). La mémoire de Claude sur le PC
  n'est pas visible depuis le cloud : ce qui doit servir partout va ici ou dans une issue.
- **Issues et GitHub Project** : Claude dans le cloud (téléphone, appel vocal) crée les issues **avec leur milestone**,
  mais ne peut pas les ajouter au Project (accès bloqué depuis le cloud). Donc **au début de chaque session sur le PC**,
  sans attendre qu'on le demande : d'abord `git pull` (sur `dev`), puis ajouter au Project (https://github.com/users/Oshidori99/projects/10) toutes les issues
  ouvertes qui n'y sont pas encore (`gh project item-add 10 --owner Oshidori99 --url <lien de l'issue>`), puis dire en
  une ligne lesquelles (numéro + titre). Si une issue n'a pas de milestone, demander laquelle.

## Juridique (prioritaire)
- Signaler **immédiatement** tout risque à l'utilisateur : droit suisse/UE, autres jeux et éditeurs (surtout le jeu de blocs le plus connu), licences, données personnelles.
- Ne rien reprendre d'un autre jeu (code, assets, noms, éléments emblématiques, interface identique) ; proposer une alternative originale. Ne jamais citer un autre jeu dans le dépôt (il est public).
- Sons et assets externes : CC0 de préférence (BigSoundBank, Kenney, OpenGameArt…), licence lue sur la page et notée dans
  assets/sounds/CREDITS.txt ; **jamais un son ou asset fait pour un autre jeu**, même en CC0. Découpe des sons :
  tools/sons/decouper_sons.py (un lot par version, 3e argument pour ne refaire que ce lot).
- Voir « Cadre juridique » dans README.md.

## Règles de l'utilisateur pour le jeu
- Animaux en trois familles (choix de l'utilisateur, 11 et 12.12) : **célestes** (très mignons) : impossible de les attaquer
  (qui essaie voit Nekoshi céleste apparaître, avec couronne, bâton et éclair, #60) ; **neutres** : on peut les attaquer,
  ils ripostent, mais n'attaquent jamais si on ne les attaque pas ; **hostiles** : ils attaquent, on peut les attaquer et
  ils peuvent mourir, mais rien de gore et ils ne font pas trop peur. Les Meka (robots) ne sont ni forcément méchants, ni forcément gentils.
- Qui mange qui (choix de l'utilisateur, 12.12) : **aucun animal ne mange jamais un céleste** ; les neutres peuvent manger
  d'autres neutres (rare). Un animal qu'on peut attaquer ne doit pas être trop mignon (le renard neutre : modèle du monde
  un peu moins mignon que le personnage, 12.12).
- Le chat céleste s'appelle **Nekoshi** (depuis 0.0.9.27, plus jamais « Brioche » à l'écran ; nom interne `brioche` gardé).
  Les animaux de l'onglet Animaux du Créatif s'appellent **« œufs »** (dessin rond gardé ; dorés pour les célestes).
- Tout doit rester original : mécaniques, interface et noms propres à OrbMeka.
- Qualité d'abord : sur PC, 5 à 5,5 Go de mémoire au plus (environ 3 Go aujourd'hui, acceptable) ; enlever seulement le gaspillage. Sur le Web, réglages plus légers.

## Structure
- scenes/ : desk.tscn (OrbMeka Bureau, 0.1.3.9 : un deuxième programme du même projet, export « Bureau » ; docs/ORGANISATION.txt), start.tscn (écran de départ, lancé en premier ; scripts/launcher/, il ne lit rien du jeu), main.tscn (menus), world.tscn (partie). tests/ : tests sans fenêtre. scripts/ : code, **un sous-dossier par
  thème** (0.0.9.43) : launcher, menus, player, animals, items, terrain, nature, world, sounds, diagnostic ; un nouveau script va dans le
  sien. Paramètres : un fichier par dossier dans scripts/menus/settings/. Sons : assets/sounds/effets/<thème>/, et leur nom dans FOLDERS de scripts/sounds/game_sounds.gd.
- **La partie est en huit fichiers** (0.0.9.42, #392) : scripts/world/ : world_base → world_terrain → world_rocks → world_trees →
  world_items → world_animals → world_survival → world.gd (chacun s'appuie sur le précédent ; thèmes : docs/ORGANISATION.txt).
  Lire seulement la partie utile. Une fonction appelée par une partie d'avant a un « relais » à la fin de world_base.gd
  (mêmes arguments, même type rendu), une constante ou une variable partagée va dans world_base.gd (tests/monde_parties_test.gd).
- Garder les .gd.uid avec leurs scripts. Ne pas toucher à .godot/ (cache). L'ancien dossier « Archives OrbMeka » est devenu « ..\Blender » (11.12).
  Plus de nouvelle archive par série : chaque tag et sa Release gardent la version (code source et exports). Les fichiers Blender (.blend, hors du dépôt, dans « ..\Blender » : personnages, arbres_detail, plantes et animaux) sont sauvegardés par
  l'utilisateur lui-même.
- Données joueur dans user://, jamais dans les sources :
  - réglages dans user://parametres/ : parametres-generaux.json, video.json, controles.json, personnage.json, attributs.json, menus.json, pinceaux.json ;
    dans une instance en 0.1.3.3 ou plus, un dossier par thème et des noms plus clairs (scripts/menus/settings_files.gd, PLACES : y ajouter tout nouveau fichier) ;
  - mondes : worlds.json (index) et un dossier par monde mondes/<nom du monde>/ : monde.json (nom, **graine**, mode, génération, réglages du temps dont « rattraper_le_temps », versions d'apparition des « animaux », « regles » : les réglages changés dans le panneau de commandes),
    objets.json (rochers, cailloux cassés, objets au sol, fruits cueillis, arbres tombés et coupés, branches et tiges coupées), joueur.json (position, regard, inventaire, heure du jour, carrés de la carte explorés), statistiques.json (version de création, ouvertures, temps de jeu), zones/zone_X_Y_Z.bin (seulement les changements, format versionné),
    eau/ (lacs.json et cases.json, seulement si l'eau a bougé), animaux.bin (seulement les familles d'animaux déjà simulées),
    copies/ (0.1.3.2 : copies de sécurité, une par sous-dossier « <date> <heure> - version <X.Y.Z> » ; jamais comptées dans la taille du monde) ;
  - mondes en sécurité (scripts/world/world_shelves.gd) : mondes-securises.json + mondes-securises/, mondes-versions.json
    + mondes-versions/ (jamais lus par les anciennes versions) ; sous-dossiers et exceptions dans mondes-dossiers.json ;
  - launcher : launcher/ (versions installées ; bibliotheque.json : versions jouées, enregistrées et dossiers ; retour.json : mondes à relire après une autre version ;
    partie-en-cours.json (0.1.3.5) : pareil, pendant qu'une version du jeu 0.1.3.2 ou plus joue dans le jeu principal ;
    dans une instance, partie-<numéro>.txt (0.1.3.10, #313) : le signe d'une partie ouverte, effacé en quittant ; resté là = plantage).
  - instances (0.1.3.3, #442, Windows ; scripts/launcher/instances.gd) : à côté du dossier OrbMeka (« Jeu principal », à l'écran « Anciennes versions du jeu » depuis la 0.1.3.6 ; jamais déplacé ni renommé ; la 0.1.3.6 et les suivantes jouent dans l'instance « Mon jeu », #448),
    OrbMeka-bureau/instances/ (#463 ; avant la 0.1.3.6 : OrbMeka-versions/OrbMeka-instances-1/, amenées au premier départ, `_bring`) : de vrais dossiers, une instance = « <nom> » (avant la 0.1.3.5 : « <nom> - <version> ») avec instance.json et les mêmes données que
    ci-dessus. **Un launcher par instance (0.1.3.5, #445)** : ses versions du jeu dans launcher/versions/<version>/ (avant la 0.1.3.6 : versions-du-jeu/ ; liens physiques vers celles déjà sur le PC ;
    OrbMeka.jeu, sans double-clic, avant la 0.1.3.6), sa bibliothèque dans launcher/. Données lues par un lien Windows (launcher/liens/) et APPDATA. **En 0.1.3.4 ou plus (#441), ses mondes sont dans de vrais dossiers** (format :
    scripts/launcher/world_folders.gd ; catalogue : scripts/world/world_tree.gd ; passage des trois listes aux dossiers et retour : world_layout.gd) : mondes/<dossiers…>/<monde>/, propriétés
    d'un dossier dans dossier.json (« versions_securisees », « protege », « exception_dans » pour un sous-dossier « Non »), copies à part dans copie-des-mondes/<monde>/ (mondes-copies/ dans une instance en 0.1.3.4 ou 0.1.3.5 : toujours passer par Folders.copies_root) ; worlds.json = seulement les mondes posés directement dans mondes/,
    mondes-versions.json = seulement des noms (pour le launcher de la 0.1.3.3). Trois numéros à part : le jeu, `DESK` (le bureau et ses applications ; avant la 0.1.3.6 : le launcher), `LAYOUT`. Le « bureau » = l'écran de départ.
    OrbMeka-bureau/ a aussi parametres/ (ceux du bureau), applications/<app>/ (Instances.own_settings ; dont la Poubelle), sauvegardes/ (completes, avant-reparation), programme/ (0.1.3.9 : OrbMeka-Bureau.exe et ses versions), moteur/ (ses journaux), organisation.json (son numéro) et LISEZ-MOI.txt (à quoi sert chaque dossier : le compléter avec chaque nouveau dossier, `BUREAU_README_TEXT`).
  - cache : cache/graines/ (0.0.9.21, plan de la graine, au plus 4 fichiers, effaçable : jamais une donnée du monde).

## Sécurité des données du joueur (prioritaire ; choix de l'utilisateur, 25.12)
Tout est dans %APPDATA%/Godot/app_userdata/. **Aucun monde ne doit jamais être perdu**, dans aucune version.
- **`OrbMeka` = le jeu principal, l'ancienne organisation** : jamais déplacé, renommé ni réorganisé ; toutes les versions jusqu'à la 0.1.3.5 le
  lisent là. Ses fichiers gardent leurs noms et leurs places (une donnée nouvelle s'ajoute à côté, elle ne remplace rien).
- **Tout ce qui change l'organisation des fichiers et des dossiers va dans `OrbMeka-bureau`**, jamais dans `OrbMeka` (ex. les réglages rangés par thème :
  seulement dans les instances).
- **L'organisation des instances a un numéro** (`LAYOUT`, 1 ; dans instance.json : « rangement »), pas la version du jeu ; celle du bureau a le sien (organisation.json). **Plus de nouveau dossier à chaque organisation**
  (choix de l'utilisateur, 26.12) : un numéro de plus, une sauvegarde avant (automatique pour un très gros changement), puis la mise à jour des fichiers (#464). Un ajout que la 0.1.3.3 supporte sans rien abîmer
  garde le numéro. Si ce n'est pas possible sans risque, le lui dire avant de coder.
- **Une copie avant tout changement** : version d'une instance changée, version plus ancienne lancée, copie de sécurité reprise, fichiers renommés. Une
  conversion ratée remet tout comme avant ; écrire à côté puis remplacer, jamais un fichier à moitié écrit.
- **« Réparer » suit l'organisation des fichiers** (choix de l'utilisateur, 26.12) : à chaque changement de l'organisation des fichiers ou des dossiers (nouveau fichier, nom, place, format),
  mettre à jour dans la même version scripts/launcher/repair.gd et ses tests (tests/reparer*_test.gd), et regarder aussi la Poubelle (trash_bin.gd) et « Tout sauvegarder » (backup.gd).
- **Un programme n'ouvre jamais les mondes d'une instance d'une autre version** : il lance cette version-là. Ne jamais toucher à ce qui vient d'un numéro plus grand.
- **worlds.json** : un monde dont le dossier a bougé y est recréé **vide** par les versions 0.0.5.20 à 0.1.3.3 : ne jamais y laisser un monde rangé ailleurs. Un monde quitte sa
  liste **avant** de bouger, et n'entre dans une liste qu'**après** être arrivé (world_layout.gd). Vrai code des anciennes versions : `py -3.13 tools\essais_versions\essais.py`.
- **Une ancienne version du jeu dans une instance** : avant la 0.1.3.5, seulement si sa case est cochée ; avant la 0.1.3.6, seulement par le launcher (OrbMeka.jeu) ; un double-clic
  ouvrirait les mondes du jeu principal. Ne jamais lui rendre son nom en .exe.
- **Supprimer** : une instance, ou un monde d'une instance, va dans la Poubelle du bureau (0.1.3.6 ; 60 jours par défaut, annoncé puis effacé un autre jour), sauf les versions du jeu (elles se retéléchargent) ; jamais celle où l'on est,
  ni le jeu principal.
- **Liens Windows** (launcher/liens/, shader_cache d'une instance) : enlever le lien seul, jamais effacer en passant à travers. Adresse d'un dossier : au plus 252
  lettres, sinon le moteur le croit vide, sans erreur.
- **orbmeka_demarrage.dll** reste à côté d'OrbMeka.exe (arrêt brutal au premier lancement sinon) : vérifier qu'elle est dans le zip Windows de chaque Release.
- **Essais** : jamais sur les vrais mondes ni les vraies instances ; un faux APPDATA dans res://.godot/essais/, effacé à la fin. Avant d'écrire, d'effacer ou de renommer, un essai demande `Essais.dedans(chemin, dossier d'essai)`
  (tools/essais.gd) : une adresse vide veut dire la racine du projet (onze fichiers effacés ainsi le 26.12, tous remis).

## Le monde aujourd'hui
- Terrain lisse sculptable (scripts/terrain/smooth_terrain.gd) : zones de 8 × 8 × 8 m (scripts/terrain/world_zones.gd) ; chaque bloc de 1 m est
  divisé en 2 × 2 × 2 = 8 sous-cellules de 50 cm (1/8 du bloc) ; une zone = 16 × 16 × 16 sous-cellules. Sauvegarde de l'état
  des zones modifiées point par point (pas geste par geste).
- Génération par graine, numérotée (scripts/terrain/world_generation.gd, VERSION, aujourd'hui 35). **Une génération qui change = un nouveau
  numéro** : les mondes existants ne changent jamais. Le détail de chaque version est dans docs/HISTORIQUE.txt et en commentaire dans le code.
- Monde de 96 × 96 zones (768 m, Generation.half_zones) ; sous-sol : 5 m de terre, 20 m de pierre, 20 m de pierre sombre, puis la
  « Roche-mère » incassable à 45 m (ne pas reprendre le nom anglais courant d'un autre jeu).
- Animaux (0.0.9.2) : espèces et familles tirées de la graine (scripts/animals/animal_species.gd), leur vie en trois niveaux de
  simulation, proche, lointaine, loin avec rattrapage du temps (scripts/animals/animals.gd), leur dessin (scripts/animals/animal_view.gd).
  **Un tirage d'espèce qui change = une nouvelle version d'apparition** (SPECIES.<espèce>.version, gardée par monde dans
  monde.json) : les familles des mondes existants ne changent jamais.
- **Nouveauté réservée aux nouveaux mondes** (règle de l'utilisateur, 22.12, #396) : toujours un numéro gardé par monde et regardé par
  `is_old` (scripts/world/world_shelves.gd : génération du terrain, versions des animaux) ; les anciens mondes vont alors dans
  « Versions sécurisées ». Un nouveau genre de numéro : l'ajouter à `is_old` et à `old_text`.
- Lointain simplifié (scripts/terrain/far_terrain.gd), eau qui coule (scripts/terrain/water.gd), arbres (scripts/nature/trees.gd), plantes (scripts/nature/plants.gd),
  rochers et cailloux (scripts/nature/rocks.gd).
- Règles : même graine = même monde ; mondes légers (seulement les changements, compressés) ; mesurer les performances sur PC et sur le Web.
- Ne jamais relire un modèle ou une image dans la carte graphique pendant le jeu (surface_get_arrays, create_convex_shape,
  get_faces, get_image : une image entière d'attente sur un PC bon marché) : scripts/terrain/mesh_arrays.gd garde les points
  (tests/modeles_gardes_test.gd le vérifie).
- Gravité (tests/gravite_test.gd et cliff_fall_test.gd) : rien ne reste en l'air sans appui (rochers taillés,
  cailloux, objets, bois, arbres couchés : posés sur le sol réel, rochers compris) ; le sol d'origine ne tombe que si le joueur
  creuse à 1 m, jamais en chaîne ; sable à 34° au plus, jamais en plafond ; terre en pente raide, petit plafond de 1 m ; la
  pierre ne tombe pas. Pour plus tard : poutres pour soutenir la terre (un arbre couché suit déjà le sol creusé).

## Ordre des séries
0.0.7 — Inventaire (porter, ramasser, modes Créatif et Survie), 0.0.8 — Fabrication et survie (bâtons, fibres,
fabrication à la main, outils, vie, nuit), chantier d'optimisation (0.0.8.90 à 0.0.8.99, fini), 0.0.9 — Animaux (puis une nouvelle passe d'optimisation à sa fin), 0.1 — Enfin un jeu (presque), puis 0.1.1 — Paramètres 3 : Aide et clavier, 0.1.2 — Paramètres 4 : Menus et réglages,
0.1.3 — Paramètres 5 : Launcher et PC, 0.1.4 — Paramètres 6 : Sauvegarde et chargement (échangées le 24.12, choix de l'utilisateur) ; ensuite 0.1.5 — Gameplay 3 : Nekoshi, faim et gestes, 0.1.6 — Gameplay 4 : Outils et construire, 0.1.7 — Gameplay 5 : Manger, boire et la nuit,
0.1.8 — Monde 3 : Terrain, grottes et forêts (avec le terrain au loin, #191), 0.1.9 — Monde 4 : Eau, 0.1.10 — Monde 5 : Ciel et climat.
Le contenu de chaque série est dans sa milestone GitHub. **Noms des milestones avec deux chiffres** (0.1.01, 0.1.02… 0.1.10 ; 24.12) : GitHub
trie comme du texte, sinon 0.1.10 passe avant 0.1.2. Les versions du jeu gardent leur numéro normal (0.1.2.1). En général, une série par thème dans une 0.x ; plusieurs si une
série devient trop grosse ou mélange les sujets, avec des noms clairs (ex. Gameplay 3, Gameplay 4).
**Une série (0.1.2, 0.1.3…) = 20 issues au plus** (choix de l'utilisateur, 24.12 ; avant : 11 à 12) : au-delà, la couper en plusieurs séries.
Découpage de toutes les séries revu avec l'utilisateur le 12.12 (avant 0.0.9), le 23.12 (trois séries de gameplay)
et le 24.12 (0.1.2 coupée en deux : les séries suivantes avancent d'un numéro, jusqu'à 0.1.10).

## Tests
Depuis PowerShell, à la racine du projet, en parallèle (6 à la fois, moins si le PC est chargé) :

    .\tests\run_all.ps1 -Only fly,controls   # chaque version : seulement les tests de ce qui a changé
    .\tests\run_all.ps1                      # tous : seulement sur demande (à chaque Release, l'Action Dev les lance sur GitHub)

Les tests juridiques (licences, aucun autre jeu cité) passent **toujours**, même avec -Only.
**Sécurité du PC** (il a déjà planté, mémoire à 99 %) : run_all.ps1 ne lance plus de test au-delà de 85 % de mémoire,
arrête tout au-delà de 90 % et coupe un test qui dépasse 2 Go. 6 tests à la fois par défaut, réduits à 3 au-delà
de 75 % de mémoire ou de 85 % de processeur (jamais d'arrêt à cause du processeur). Ne jamais lancer de tests depuis deux sessions à la fois ;
utiliser -Jobs 2 si le PC est en mode économie d'énergie ou si d'autres gros programmes tournent (Blender, éditeur Godot).
**Sécurité de ce que fait Claude** (choix de l'utilisateur, 25.12) : toujours bien faire attention au PC, aux vrais mondes, au dépôt et aux données privées (effacer, écraser, arrêter un programme,
télécharger, réglages de Windows, Git) ; un peu au pool non paginé de Windows : lancer peu de programmes, un seul script qui fait tout plutôt qu'un programme par fichier.
Godot : C:\Users\Dev\Desktop\Godot_v4.7.2-stable_win64.exe (le même que run_all.ps1 et tools\mesurer.ps1). Le
« …_console.exe » ne marche que posé à côté de lui : il est dans ..\ (Desktop\OrbMeka) depuis le 12.12, donc inutilisable là.
Un seul test : `$env:APPDATA="$PWD\.godot\essais\appdata"; & '<Godot>' --headless --path . --script res://tests/<nom>_test.gd | Out-Host`
(le « | Out-Host » fait attendre la fin du test et affiche sa sortie). **Toujours un faux APPDATA**, pour un test, une capture ou une mesure : sinon ses
journaux remplacent ceux du joueur dans OrbMeka/logs (trouvé le 25.12 ; run_all.ps1 le fait tout seul). Une limite de temps à chaque lancement.
Ce qui ne peut être vérifié qu'en jouant (aspect, souris) est signalé comme « à tester manuellement ».
Fenêtre du jeu ouverte par Claude (captures, mesures) : **la plus discrète possible** : petite (480 × 270), sans bord,
tout dans le coin en bas à droite de l'écran (ou hors écran), sans prendre le clavier (WINDOW_FLAG_NO_FOCUS) et
**sans jamais capturer la souris** de l'utilisateur ; fermée dès la capture faite. Sinon, tester sans fenêtre (--headless).
**Même quand l'utilisateur joue** (choix de l'utilisateur, 13.12) : toujours faire les tests utiles, et ouvrir une fenêtre
du jeu (captures) quand c'est pertinent pour un test important ; pas de fenêtre si elle n'apporte rien. Se limiter
seulement selon la mémoire : dès 80 % moins de tests à la fois, à 85 % vraiment limité (comme run_all.ps1) ; en dessous,
aller vite. Toujours vérifier avec **son** personnage
(user://parametres/personnage.json) et sa sauvegarde : tools/capture_porte.gd.
Web : ne pas mesurer dans le navigateur intégré de Claude (environ 1 FPS) ni y ouvrir itch.io (vérification anti-robot impossible) ; mesurer l'export Web autrement ou demander à l'utilisateur.

## Rythme de publication
**Règle de l'utilisateur** (24.12, précisée le même jour : « une sur 3 », ce sont les **tests**, pas les Releases).
- **Une version = 5 à 8 points** ; 4 seulement pour de petits bugs ou des points compliqués.
- **Une Release à chaque version** : « Nouvelle version » étapes 0 à 5 (`dev`, puis `main`, tag, Release, itch.io), une fois réussis en local les
  tests de ce qui a changé.
- **Tous les tests GitHub une version sur 3** : `[tests]` à la fin du titre du commit (l'Action Dev les lance alors ; aussi à la main), push sur
  `dev`, attendre son résultat et corriger (un nouveau push arrête ces tests : préparer la suite sans rien envoyer) ; publier **une fois verte**.
- **Ne jamais s'arrêter pendant une attente** (choix de l'utilisateur, 26.12) : pendant des tests GitHub, ou tout autre long essai, faire en même temps la suite déjà prévue et acceptée, pour gagner du temps ; avec un
  sous-agent si besoin. Toujours sans push (il arrêterait les tests GitHub), et sans changer les fichiers en train d'être testés sur le PC.
- **Aussi avec tous les tests**, sans attendre la 3e : la **dernière version d'une série**, et la correction d'un **bug grave**.
  Compteur dans la mémoire (publish-every-third.md) ; derniers tests complets : 0.1.3.9 (OrbMeka Bureau), les prochains : la dernière de la série.
- **Toujours le plus d'agents possible, d'office** (choix de l'utilisateur, 25.12) : dès qu'un travail se découpe, lancer autant de sous-agents que c'est
  utile et sûr, sans attendre qu'il le demande ; s'il le demande, c'est oui d'avance. Seule exception : un risque (mémoire, même fichier, données du
  joueur) ou une contre-indication de Claude (petite tâche, étapes qui dépendent l'une de l'autre) : le dire alors en une ligne. Limites juste dessous.
- **Jusqu'à 6 agents en parallèle** (choix de l'utilisateur, 24.12 ; avant : 3 ou 4) tant que le travail reste léger et que la mémoire du PC
  ne dépasse pas 80 % (la regarder avant d'en lancer d'autres), un groupe de fichiers chacun (jamais deux sur le même fichier) ; un agent peut tester chaque point dès
  qu'il est fini, jamais du code à moitié écrit ; sous 80 % de mémoire, plusieurs agents peuvent tester en même temps (choix du 24.12),
  mais run_all.ps1 (jusqu'à 6 tests ensemble, il surveille la mémoire) ne tourne qu'une fois à la fois ; Claude répond à l'utilisateur pendant ce temps.
- **Un agent d'optimisation par version, sans perdre de temps** (choix de l'utilisateur, 24.12) : code fini, une seule passe, en parallèle
  des notes et de la documentation (on ne l'attend pas pour autre chose que les derniers tests). Il relit seulement ce qui vient d'être
  écrit et les fichiers touchés, simplifie et accélère sans rien changer de visible. Ancien code : seulement une lenteur mesurée et vite
  corrigée ; sinon une ligne dans docs/idees/optimisation.md. Pas d'agent pour une petite version (petits bugs, textes).
- **Notes de version** (#419) : première ligne « X.Y.Z — titre court » ; puis un point par nouveauté, **toutes**, en phrases précises :
  mot-clé, ce qui change, avant et maintenant, la touche ou l'objet. Rien de générique : l'utilisateur doit comprendre sans demander. Modèle : la 0.1.1.1, en commentaire de #419 ; avant de publier, relire tout le diff
  et les issues : chaque changement visible a son point.
- **Organisation des versions** (#428) : à chaque changement d'organisation (numéros, séries, rythme des Releases, tests, pages Web), compléter
  docs/ORGANISATION-DES-VERSIONS.md dans la même version, avec une partie « À partir de la X.Y.Z : … ». Ce texte est public et affiché dans le jeu
  (Aide et info) : seulement des faits vérifiés, rien de privé ; Markdown simple (#, ##, -, **gras**).
- Tant qu'une version n'est pas publiée, elle n'est pas dans le launcher : le dire dans « À tester » (elle se teste dans Godot, F5).

Toujours fermer les issues terminées (avec la version qui les a faites) et les passer en Done dans le Project ;
celles commencées mais pas finies vont dans « À continuer » (voir « Communication »).

## Branches et builds
- `dev` : travail en cours. `main` : seulement les versions validées.
- Un tag `vX.Y.Z` lance .github/workflows/build.yml : exports Windows et Web (export_presets.cfg),
  Release GitHub (OrbMeka-X.Y.Z-windows.zip, OrbMeka-X.Y.Z-web.zip), puis itch.io si les secrets
  BUTLER_API_KEY et ITCH_TARGET existent. Reconstruire un ancien tag : Actions > Build > Run workflow.
- Ne jamais lire, afficher ni demander la clé itch.io : l'utilisateur la met lui-même dans les Secrets.

## Travail depuis le cloud (téléphone)
L'utilisateur peut lancer Claude Code dans le cloud depuis son téléphone, sur le dépôt GitHub Oshidori99/OrbMeka.
- Travailler **sur `dev`** (commit + push). Chaque push sur dev lance .github/workflows/dev.yml : la version Web sur la
  page d'essais privée (secret ITCH_TARGET_DEV), et tous les tests Godot sans fenêtre si le commit porte `[tests]`
  (dans le cloud, sans Godot local : toujours `[tests]`). La page principale (ITCH_TARGET) ne reçoit que les versions avec un tag.
- Après chaque push avec tests : attendre le résultat de l'Action « Dev ». Si les tests échouent, corriger avant toute autre chose.
- Sur téléphone, l'utilisateur ne peut tester que menus et affichage (pas de commandes tactiles) : le rappeler pour le gameplay.
- **« Envoie dans main »** (dit explicitement par l'utilisateur, Action Dev verte) : suivre « Nouvelle version » étapes 1 à 5.
  Le Project (étape 4) se fait si possible, sinon le noter dans docs/README.md « À faire sur PC ».
- Godot local, Blender, les archives et les chemins C:\… n'existent pas dans le cloud : images Blender, captures, sons à
  écouter et mesures (mémoire, images par seconde, Web) se font sur le PC.
- Ne jamais travailler en même temps dans le cloud et sur le PC sur `dev`. De retour sur le PC : `git pull`,
  rattraper ce qui est noté « À faire sur PC », puis supprimer la note.

## À faire
- **Optimisation** : chantiers finis (0.0.8.90 à 0.0.8.99, puis 0.0.9.20 et 0.0.9.21 avec les animaux). Outil
  `.\tools\mesurer.ps1` (`-Carte 1` = Radeon 610M, le « PC bon marché » ; résultats dans docs/mesures/ ; il note les
  images gelées et les shaders préparés, « gel_N ») et tableau docs/idees/optimisation.md (idées restantes et non
  retenues comprises ; S9 en 0.1.8 ; pistes pas commencées : partie 8.5).
- **0.0.9 — Animaux** : finie (0.0.9.57), puis 0.0.9.58 (corrections du grand test), 0.0.9.59 (feu et sphères), 0.0.9.60 (feu et torche
  bien tenus, #412), 0.0.9.61 (F2 change de vue, #416 ; torches qui brûlent). Détail de chaque version : docs/HISTORIQUE.txt. Pistes d'optimisation : docs/idees/optimisation.md, parties 7 et 8.5.
- **Rangé dans les séries** (relecture de toutes les issues avec l'utilisateur, 23.12 ; il ne veut **ni fermer ni fusionner** #42, #139, #157,
  #94, #165, #176) :
  - 0.1.1 : #415 (option : le jeu continue pendant la pause) ; #369 : le pinceau passe à Alt + B, B seul est gardé pour #385 (tête à l'envers).
  - 0.1.2 : #424 (paramètres refaits, sous-menus dans la colonne de gauche) **en premier**, puis #290 (son), #199 (panneau de commandes) **avant**
    #274 (durées, dans « Réglages du joueur ») ; finie avec la 0.1.2.6 (pinceau #370, petites images des Contrôles #275) ;
    #425 : la frise d'images de l'accueil est enlevée (choix de l'utilisateur, 0.1.2.4), le « 0.1 » en pierre et ses deux lignes restent.
  - 0.1.3 : **plan et choix de l'utilisateur dans docs/ORGANISATION-0.1.3.md** (le lire d'abord, le tenir à jour). 0.1.3.3 : instances (#442) ; 0.1.3.4 (effort extra) : vrais
    dossiers de mondes, dans les instances (#441) ; 0.1.3.5 : un launcher par instance (#445) ; 0.1.3.6 : instance par défaut « Mon jeu » (#448), Poubelle
    (#444), « Réparer » (#450), sous-dossier en exception (#449) ; recoupée le 26.12 : 0.1.3.7 : les fichiers et « Réparer » (#470, #464, #462, #477, #481, #480) ;
    0.1.3.8 : le zip de tout OrbMeka avant une version risquée, et « Réparer » avec un zip ou à part (#482) ; 0.1.3.9 : OrbMeka Bureau, le bureau à part, dont Instances et launcher séparés du jeu (#237, #476) ;
    0.1.3.10 : Stockage (#458), « Tout sauvegarder » en zip (#483), rapport de plantage (#313), réglages protégés (#484), sons du bureau (#447), application « Mods » (#443, elle annonce la 0.2), « Tout voir » (#446) ;
    0.1.3.11, fin de série : « Joueurs » (#271), dossier .godot rangé, tous les tests GitHub. Hors de la série : #410 (effets préparés à l'export : **seulement quand l'utilisateur n'est pas devant son PC**, l'éditeur s'ouvre en grand).
  - 0.1.4 : #196 et #197 (sauvegarder depuis la pause, sauvegarde automatique) ; #373 (barre de chargement) ; #129 et #156 (distances) avec un texte dans Paramètres ; #453 (application « Notifications »).
  - 0.1.5 : #368 (vraie couronne en or : **rappeler à l'utilisateur de régler Opus max** ; mère de Nekoshi « Mère Neko-chan », déesse, qui se
    passe la couronne avec lui) avec #374 (arrivée de Nekoshi), #366 (barre « Amour » et petits), #399 (fibres), #240 (faim), #312 (torche plus
    solide), #187 (herbes et fleurs), #414 (petites suites des animaux).
  - 0.1.6 : #199 et #436 (suite du panneau de commandes), #336 (détecteur gratuit les premiers jours), #439 (pinceau : petits angles, pentes, poser avec les formes : à confirmer). 0.1.8 : #359 (terrain). 0.1.9 : #195 (cascades, avec l'eau réaliste #124).
  - 0.1.5 aussi : #438 (saut plus réaliste : valeurs déjà essayées, notées dans l'issue).
  - Milestone « 0.2… » (26.12) : tout ce qui ira dans la 0.2, pas encore rangé ; à trier avec l'utilisateur quand on y sera : #334 (célestes enfermés), #454 (vrai écran d'accueil),
    #443 (mods : sécurité à décider d'abord). Le téléphone (#168) est dans « À venir ».
  - Toujours garder ouvertes, comme rappel : #43 (optimisation) et #44 (sécurité). La 0.1 est un repère, pas une série.
- **0.1.1 — Paramètres 3** : finie avec la 0.1.1.3 (clavier #139, #286, #287, #288 et monde de test #289). Accueil de la
  série suivante : SERIES_NAME (scripts/menus/menu_showcase.gd). Carnet : les à-côtés d'une case directement sous elle.
- **Monde de test** : tout ce qui s'ajoute au jeu (arbre, plante, rocher, matière, animal) s'ajoute aussi à scripts/terrain/test_terrain.gd,
  et se voit alors à l'accueil, dont c'est le décor (0.1.2.4)
  (tests/barriere_test.gd le signale). Navigateurs du clavier : compléter BROWSERS_TRIED (scripts/menus/app_keyboard.gd) après un essai.

## Nouvelle version
0. Travailler et committer sur `dev`.
1. Numéro dans project.godot (config/version) et en tête de docs/README.md et README.md.
   Mettre à jour la vitrine de l'accueil (section VITRINE de scripts/menus/menu_showcase.gd).
2. Entrée en haut de docs/HISTORIQUE.txt : « X.Y.Z — Titre court », puis un point par nouveauté (« Rythme de publication »).
   **Panneau d'attention** (choix de l'utilisateur, 26.12) : une version qui range autrement les fichiers du joueur a toujours un point « <quoi> (panneau jaune|orange|rouge) : <explication> », lu par le launcher ;
   depuis la 0.1.3.10 (son choix, 27.12), seulement alors : aucune série n'en a plus d'office ;
   Claude choisit la couleur, d'après scripts/launcher/version_signs.gd (orange : des fichiers bougent ou changent de nom ; rouge : un monde peut perdre quelque chose, ou pas de retour possible).
   **Launcher trop ancien** (0.1.3.7, #462) : une version du jeu que les launchers d'avant ne savent pas lancer a un point « <quoi> (launcher X.Y.Z ou plus) : <explication> » ; ils la refusent alors.
3. Section dans docs/README.md : ce qui change, tests réussis, ce qui reste à tester. À la fin d'une série, ses sections vont
   dans docs/anciennes-versions/<série>.md (docs/README.md garde la série en cours et le guide).
   **OrbMeka Bureau** (0.1.3.9) : si un fichier qu'il emporte change, son numéro monte (scripts/launcher/desk.gd, VERSION, et APPS pour l'application touchée), avec ses points dans docs/BUREAU-HISTORIQUE.txt ; le dire à
   l'utilisateur. Un fichier de plus chargé par le bureau : `tools/bureau_fichiers.gd -- --ecrire` (tests/bureau_export_test.gd le vérifie).
4. Items dans le GitHub Project : « In Progress » avant de coder, puis « Done », ou « À continuer » si ce n'est pas fini.
5. **Publier, à chaque version** (voir « Rythme de publication ») :
   commit sur `dev`, Action Dev verte, puis fusionner dans `main` (`git checkout main`, `git merge dev -m "X.Y.Z"`),
   créer le tag (`git tag vX.Y.Z`), pousser d'abord `git push origin dev vX.Y.Z`, puis `git push origin main` une fois la Release faite
   (sinon le lien « Télécharge OrbMeka Bureau » de la page GitHub ne mène nulle part pendant ce temps), revenir sur `dev`.
   Vérifier que l'Action Build est verte et que la Release existe, puis y mettre les nouveautés de toutes les versions depuis la
   dernière Release, prises dans HISTORIQUE.txt (`gh release edit vX.Y.Z --notes-file <fichier>`) ; garder en premier la ligne « Windows : télécharge OrbMeka-Bureau.exe » écrite par build.yml.
6. Au début d'une nouvelle série, rappeler à l'utilisateur de sauvegarder lui-même les fichiers Blender (.blend).

gh CLI : "C:\Program Files\GitHub CLI\gh.exe" (connecté en Oshidori99).
