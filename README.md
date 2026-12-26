# OrbMeka™ 0.1.3.6

Jeu de construction et d'exploration en 3D, fait avec Godot 4.7.2 (GDScript).
Monde au terrain lisse qu'on peut creuser et sculpter, généré à partir d'une graine.

## Jouer
- **Windows** : télécharger le zip de la dernière version dans les [Releases](../../releases), le décompresser en entier, puis lancer OrbMeka.exe
  (garder orbmeka_demarrage.dll à côté : elle évite un arrêt au premier lancement).
- **Navigateur** : [version Web sur itch.io](https://oshidori.itch.io/orbmeka). Il y manque une partie du jeu, voir juste dessous.

## ⚠️ Ce qui n'existe pas sur le Web
Le jeu complet est sur **Windows**. Dans un navigateur, on peut jouer, mais :

| | Windows | Web |
|---|:---:|:---:|
| Jouer, explorer, construire, garder ses mondes | ✅ | ✅ |
| Instances et « Mon jeu » : plusieurs jeux séparés | ✅ | ❌ |
| Poubelle : reprendre un monde supprimé (60 jours par défaut, à choisir : de 7 jours à toujours) | ✅ | ❌ effacé pour toujours |
| « Réparer » les mondes et les instances | ✅ | ❌ |
| Installer et lancer une autre version du jeu | ✅ | ❌ |
| De vrais dossiers de mondes, ouverts dans l'explorateur | ✅ | ❌ |
| Choisir la sortie du son ; son étouffé sous l'eau, écho des grottes | ✅ | ❌ |
| Régler la résolution 3D, essayer sans limite d'images par seconde | ✅ | ❌ |

- **Instances, Poubelle et « Réparer » se regardent quand même** sur le Web : leurs vrais menus, avec des exemples.
- **Tes mondes du Web sont dans le navigateur** : effacer ses données les efface aussi.
- Au départ, le Web voit moins loin et sans ombres, pour rester fluide : à changer dans Paramètres → Vidéo.

## Ce que contient le jeu
- **Monde** de 96 × 96 zones (768 m de côté), découpé en zones de 8 m chargées autour du joueur ;
  même graine = même monde ; calculé sur plusieurs cœurs (PC et Web).
- **Terrain lisse** : creuser, poser, aplanir et lisser, par morceaux de 50 cm ; terre et sable tombent s'ils
  n'ont pas de support.
- **Relief** : plaines, collines, montagnes enneigées, déserts, lacs, rivières, grottes et crevasses.
- **Sous-sol** : terre, pierre, pierre sombre, puis la Roche-mère incassable à 45 m ;
  calcaire, charbon et silex ; cailloux et rochers en surface.
- **Eau** : lacs et rivières ; l'eau coule quand on creuse à côté ; on peut nager.
- **Végétation** : herbe, forêts de pins et de tilleuls, pommiers, noisetiers, orties, lin, herbes longues et lianes.
- **Modes Créatif et Survie** : en Créatif, tout est illimité ; en Survie, deux mains et quatre poches (poids et
  volume), la vie, manger des fruits, et une orbe de retour au point de départ.
- **Récolter** : ramasser cailloux, branches et fruits, couper et abattre les arbres, récolter des fibres et des
  lianes, arracher et replanter les plantes, prendre de la terre, du sable ou une motte de gazon.
- **Fabriquer à la main** (F) : tresser une ficelle, tailler une pierre (tête de hache ou de pioche, éclat
  tranchant), fendre une branche, assembler, ficeler : une hache et une pioche en pierre, qui s'usent ; un sac en
  filet ; chaque outil a sa fiche de fabrication, avec des conseils. Un détecteur (O + D) montre le bon bâton.
- **Feu** : feu de camp allumé à l'archet, torches, cuisson de la viande ; jour et nuit.
- **Armes** : épieu (à durcir au feu, à lancer) et gourdin.
- **Carnet de route** (C) : quatre onglets : ce qu'on fabrique, les commandes, ce qu'on récupère (du plus facile au plus
  difficile, coché au fur et à mesure), et les animaux rencontrés, avec leurs souvenirs.
- **Mains animées** : elles serrent ce qu'elles tiennent, creusent, attrapent, mangent, fabriquent.
- **Personnages** : enfants, adultes et animaux (chats, renard, écureuil, tortue, lapin bleu), trois couleurs de peau.
- **Animaux** : célestes (Nekoshi, petit chat qu'on ne peut pas blesser ; écureuils et pics), neutres (renards, sphères :
  ils ripostent seulement si on les frappe) et hostiles (rats démons, piranhas). Chacun a son caractère et ses souvenirs :
  avec de la patience et ce qu'il aime, on l'apprivoise. Fiche de l'animal visé (O + A), boussoles, jouets.
- **Carte** (O + M) et points de repère (M + R).
- **Déplacements** : marcher, courir (plusieurs vitesses), se baisser, sauter, voler, nager, trois vues.
- **Menus** : mondes enregistrés et sécurisés, de vrais dossiers de mondes dans une instance (Windows), paramètres
  (qualité d'affichage, ombres, son, contrôles modifiables). Un écran de départ avec six applications :
  Instances (Windows), « Réparer » (Windows), Launcher, Jouer, Rapport de plantage (vide pour l'instant) et Poubelle (Windows).

## Suite prévue
- **0.1 — Enfin un jeu (presque)** : d'abord les paramètres (**0.1.1 — Aide et clavier**, **0.1.2 — Menus et réglages**,
  **0.1.3 — Launcher et PC**, **0.1.4 — Sauvegarde et chargement**), puis **0.1.5 — Nekoshi, faim et gestes**, **0.1.6 — Outils et construire**,
  **0.1.7 — Manger, boire et la nuit** ; ensuite le monde : **0.1.8 — Terrain, grottes et forêts**, **0.1.9 — Eau**,
  **0.1.10 — Ciel et climat**.
- Plus tard : métaux, cultures.

Détails et suivi : [GitHub Project](https://github.com/users/Oshidori99/projects/10).

## Historique
Toutes les versions et leurs nouveautés : [historique des versions](docs/HISTORIQUE.txt).
Les mondes sont sauvegardés sur l'appareil du joueur, avec seulement les changements par rapport à la graine.

## Cadre juridique
Objectif : aucun risque juridique, ni en droit suisse ou européen, ni vis-à-vis d'autres jeux ou éditeurs.
- Rien copié d'un autre jeu : ni code, textures, sons, noms, logos, blocs/créatures emblématiques ni interface identique.
- Aucun nom d'autre jeu dans le nom, la description ou la promotion, et pas de comparaison commerciale.
- Assets externes uniquement avec une licence vérifiée et notée ici.
  - Sons d'animaux (0.0.4.13), CC0 1.0 : « Meow » (IgnasD, OpenGameArt), « Little Meow of a Cat #1 »
    n° 494 (Joseph Sardin, BigSoundBank, 0.0.8.100), « Bunny hutch » n° 1376 (Joseph Sardin, BigSoundBank).
    Détails : assets/sounds/CREDITS.txt.
  - Sons du jeu : pas, terrain et coups (0.0.8.69), CC0 1.0 : « Impact Sounds » (Kenney, kenney.nl),
    « Fantozzi's Footsteps (Grass/Sand & Stone) » (Fantozzi, OpenGameArt) et douze enregistrements de
    Joseph Sardin (BigSoundBank), découpés en clips courts (mono, OGG). Liste complète, liens et
    modifications : assets/sounds/CREDITS.txt. Aucun son en licence NC ou SA, aucun son d'un autre jeu.
  - Sons du jeu : arbres, feu et eau (0.0.8.70), CC0 1.0 : « Tree Creaking » (AntumDeluge, OpenGameArt),
    « tree chop fall thud » (kheetor, OpenGameArt), « Impact Sounds » (Kenney) et neuf enregistrements de
    Joseph Sardin (BigSoundBank, dont un avec Axeline T.). Détails : assets/sounds/CREDITS.txt.
  - Sons des gestes et de la fabrication (0.0.8.76), CC0 1.0 : « Impact Sounds » (Kenney) et douze
    enregistrements de Joseph Sardin (BigSoundBank, dont deux avec Axeline T.). Détails : assets/sounds/CREDITS.txt.
  - Sons de la nage, sous l'eau et des grottes (0.0.8.77), CC0 1.0 : « 40 CC0 water / splash / slime SFX »
    (rubberduck, OpenGameArt), « Bubble Sound Effects » (BMacZero, OpenGameArt) et huit enregistrements de
    Joseph Sardin (BigSoundBank, dont trois avec Axeline T.). Détails : assets/sounds/CREDITS.txt.
  - Sons du feuillage et de la récolte (0.0.8.80), CC0 1.0 : six enregistrements de Joseph Sardin (BigSoundBank).
    Détails : assets/sounds/CREDITS.txt.
  - Sons des armes (0.0.8.86), CC0 1.0 : cinq enregistrements de Joseph Sardin (BigSoundBank).
    Détails : assets/sounds/CREDITS.txt.
  - Se faire mal, ortie, outil et sac qui cassent (0.0.8.89), CC0 1.0 : cinq enregistrements de Joseph Sardin
    (BigSoundBank). Détails : assets/sounds/CREDITS.txt.
  - Nature vivante (0.0.9.7 : oiseaux, chouette, rossignol, grillons, cri du rat démon), CC0 1.0 : onze
    enregistrements de Joseph Sardin (BigSoundBank). Détails : assets/sounds/CREDITS.txt.
  - Nekoshi (0.0.9.8 : ronron, grognements), CC0 1.0 : trois enregistrements de Joseph Sardin (BigSoundBank) :
    « Cat Purr » n° 436, « Growling cat » n° 1885 et 1887. Détails : assets/sounds/CREDITS.txt.
  - Musique (0.0.8.71), CC0 1.0, quatre morceaux d'OpenGameArt : « A Small Fire Will Do (Calming Loop) »
    (Trex0n), « Meadow Thoughts » (Écrivain), « Forest Whisper Theme » (Cleyton Kauffman), « Lonely Echoes »
    (Tsorthan Grove) ; convertis en OGG. Détails : assets/sounds/CREDITS.txt.
  - Musiques générées par DeepAI (0.0.8.73, 0.0.8.113, 0.0.9.5 : jour_2, nuit_2, pinède, feuillus, grotte_2) :
    générées par l'outil de musique de DeepAI (https://deepai.org/music) à partir des indications de l'auteur du jeu
    (pas en CC0 : les conditions de DeepAI en permettent l'usage, même commercial, sans crédit exigé ; faites par une
    intelligence artificielle, sans doute sans droit d'auteur ; DeepAI ne garantit pas l'absence de ressemblance avec une
    œuvre existante). Sur itch.io, déclarer l'usage d'IA générative (sons). Détails : assets/sounds/CREDITS.txt.
  - Sons de l'inventaire et du carnet (0.0.8.72), CC0 1.0 : « RPG sounds » (Kenney, pris sur OpenGameArt).
    Détails : assets/sounds/CREDITS.txt.
  - Polices de secours de la version Web (0.0.4.17) : DejaVu Sans (licence Bitstream Vera / Arev,
    libre) et Noto Emoji (SIL Open Font License 1.1) ; textes dans assets/fonts/ et LICENCES.txt.
- Godot Engine (licence MIT) et ses composants : mentions dans Paramètres → Aide et info → Licences et dans
  LICENCES.txt (docs/LICENCES.txt), livré à côté du jeu dans chaque zip et sur itch.io (0.0.4.17).
- Nom « OrbMeka » : aucune marque trouvée dans TMview (UE, Suisse et autres offices, 24.10.2026) ;
  pas un registre officiel, à revérifier avant un lancement public. ™ permis, ® seulement si déposée.
- Licence du dépôt : tous droits réservés (fichier LICENSE) ; lire le code et jouer est permis, pas le
  copier ni le réutiliser. Les idées (menus, mécaniques…) peuvent être refaites autrement, en citant « OrbMeka, de WERLEN Kélian (Oshidori99) ». Les éléments de tiers gardent leur licence.
- Données personnelles : aucune collecte sans nécessité (protection des données suisse / RGPD).
  Le jeu n'envoie aucune donnée ; le launcher Windows lit seulement la liste des versions sur GitHub (adresse IP visible par GitHub, comme toute visite). Sauvegardes : sur l'appareil du joueur.
