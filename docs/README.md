# OrbMeka™ — prototype 0.0.9.42

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

## 0.0.9.42 — Le code du monde découpé
Publiée. #392, première moitié. **Rien ne change dans le jeu** : mêmes mondes, mêmes sauvegardes, même génération.
- `scripts/world.gd` (12 976 lignes, 613 fonctions) devient huit fichiers par thème dans `scripts/world/` : base et lumière,
  terrain et eau, rochers et décor, arbres et bois, objets, animaux, survie (vie, feu, armes, sons), partie (écran, viser,
  sauvegarde). Chacun s'appuie sur le précédent, comme les menus (app.gd) ; détail dans ORGANISATION.txt.
- Vérifié par un outil : les 1 314 morceaux de l'ancien fichier (fonctions, constantes, variables) et tous les commentaires y
  sont, mot pour mot ; seuls s'ajoutent 62 « relais » (une partie d'avant qui appelle une partie d'après).
- Vitesse mesurée avant et après (trajet et jeu, PC et réglages Web) : les mêmes (60 images par seconde aux
  deux passages sur la RTX 4070 ; ouverture en réglages Web : 0,99 s de travail avant, 1,01 s après, en moyenne de trois).
- Tests : les 144 tests ; un nouveau (monde_parties) surveille les relais ; trois tests des menus ne se ferment plus pendant
  que le monde se lit en arrière-plan ; le test des animaux ne rate plus par hasard (un écureuil saisi en plein saut).
- À tester : jouer normalement quelques minutes (creuser, couper un arbre, ramasser, animaux, feu, sauvegarder et rouvrir).

## 0.0.9.41 — Ombres au loin
Publiée. #393 (taches noires et floues dans le feuillage, surtout en marchant, avec les ombres « Loin » et « Très loin »).
- **Cause** : l'assombrissement des coins (occlusion à l'écran) prenait les couches de feuilles superposées pour des creux
  profonds et les noircissait ; calculé d'après l'image, il changeait à chaque pas. Les ombres du soleil n'y étaient pour rien.
- **Correction** : il s'efface maintenant de 8 à 25 m (avant : de 50 à 300 m), avec un rayon et une force plus petits. De près,
  les coins, les galeries, le pied des arbres et des rochers restent assombris (comparé : presque pareil).
- Mesuré au même endroit que la capture de l'utilisateur, sur 14 pas : 0,37 % de l'image noircie avant, 0,02 % après
  (tools/capture_feuillages.gd).
- Tests réussis : coins sombres, menus, version.
- À tester : marcher vers une forêt, à la même heure (20h39), en regardant les arbres à gauche et à droite.

## 0.0.9.40 — Boussoles des animaux
Publiée. #391 (boussoles des animaux, aspect « bois et ambre », cercle et aiguille en laiton : choix de l'utilisateur, 22.12).
- **La boussole des animaux** remplace le détecteur (les mondes gardent le leur, il change seulement d'aspect et de nom). En main,
  elle s'affiche en haut de l'écran et montre **tous les animaux en même temps** (demande de l'utilisateur) : une aiguille par
  espèce, vers le plus proche de chacune, sa petite image au bout ; les aiguilles tournent aussi dans la main.
- **Tab : tous (la patte), ou un animal**, pris en compte aussitôt : son image au centre, sa distance dessous. Les autres restent
  visibles ; si deux aiguilles sont au même endroit, celui qu'on a choisi passe devant (tous : le plus proche devant).
  La liste en images se montre 2,5 s, avec les distances ; en gris : absent de ce monde. **Clic droit** : elle reste ouverte,
  molette ou Tab, un clic la ferme. Touche modifiable dans Contrôles ; le choix est gardé avec le monde.
- **Une boussole pour chaque animal** (sept), qui ne montre que lui. Créatif, onglet Animaux : une seule case ; son « + » met
  les sept boussoles à la place des œufs.
- Partout : images, détails, carnet, en main, au sol, à ramasser. Un seul modèle 3D pour les huit (3 000 triangles, fait dans
  Blender : sources_blender/boussole/), seule l'image du centre change. En Survie : plus tard, en laiton (0.1.5).
- Tests réussis : detecteur_animaux (41), inventaire, carnet, contrôles, mains, animaux, menus.
- À tester : Créatif, onglet Animaux, la boussole au bout ; tourner sur soi ; Tab plusieurs fois ; clic droit puis molette ;
  le « + ».

## 0.0.9.39 — Arriver chez Nekoshi
Publiée. #394 (l'œuf de Nekoshi nous déposait trop près), signalé par l'utilisateur le 22.12.
- **L'œuf de Nekoshi** (clic droit, puis clic droit encore) nous dépose à **12 m** de lui, le regard vers lui. Avant : 2 m, alors
  qu'il fuit à 3 m ; sa première rencontre, comptée une seule fois à moins de 10 m, était gâchée (20 % au lieu de 50 %).
- **Une place libre** : ni dans l'eau, ni dans un trou, un rocher, un arbre ou un bloc, ni en pente raide ; de préférence d'où on
  le voit. Sinon un peu plus loin (17 m au plus), jamais plus près. C'est sa vraie place du moment, même s'il était très loin.
- **La Ronronnelle** : il la voit à **7 m** (avant 4,8 m), et vient s'il nous accepte (certains jours, non).
- Les mondes où la rencontre est déjà faite restent tels quels (choix de l'utilisateur).
- Tests réussis : brioche (54, dont l'arrivée, la rencontre et les 7 m), et ceux des animaux.
- À tester : Créatif, œuf de Nekoshi dans un nouveau monde, deux clics droits ; s'accroupir et avancer (O + A : 50 %), puis
  prendre la Ronronnelle et attendre à 6 ou 7 m.

## 0.0.9.38 — Créatif : le clic droit pose un seul objet
Publiée. Signalé par l'utilisateur le 22.12.
- **Un objet pris dans une sorte du « + »** (bois, cailloux, pommes) : le clic droit en posait 99. Il en pose **un seul**, comme les
  autres objets du catalogue ; clic droit directement sur une sorte : un de plus dans l'inventaire (avant : 99).
- **Pas de « 99 »** sur un objet pris dans le catalogue. Il ne s'épuise pas : après des clics droits, un clic gauche pose
  toujours 99. Un tas repris dans une case de l'inventaire montre son nombre, comme avant.
- **Lâché hors de la fenêtre** : un seul tombe au sol (avant : les 99).
- Les anciens objets « illimités » déjà rangés deviennent de vraies piles de 99 à l'ouverture de l'inventaire.
- Tests réussis : inventory_more (de vrais clics sur les cases, catalogue et « + »), inventory, et ceux qui touchent à l'inventaire.
- À tester : Créatif, onglet Bois, « + » d'une branche, prendre une sorte, clics droits puis clic gauche dans la grille.

## 0.0.9.37 — Les écureuils dans leur arbre
Publiée. #371 (écureuils au trou), avec d'autres animations (choix de l'utilisateur du 22.12).
- **Leur trou** (la loge finie d'un pic, ou leur nid de feuilles) : le soir, ils grimpent en tournant autour du tronc
  jusqu'au bon côté et à la bonne hauteur, y entrent et y dorment. Le matin : la tête sort, puis ils redescendent la tête en
  bas et s'étirent. Aucun arbre n'est creusé.
- **En fuite** : dans leur trou s'il est à moins de 11 m ; ils sortent la tête pour regarder, et redescendent quand on
  s'éloigne. Un arbre coupé : ils en tombent, sans mal.
- **Noisettes** : ils grattent la terre, en trouvent une, la portent dans la gueule et la rentrent, ou l'enterrent plus loin.
- **Autres gestes** : toilette du museau, étirement, se poursuivre à deux puis jouer, la queue qui fouette (avec un cri) pour
  prévenir les autres quand on approche. Pour descendre d'un arbre, ils ont toujours la tête en bas.
- Rien de tout cela n'est enregistré ; les mondes et les familles ne changent pas.
- Tests réussis : ecureuils (nouveau, 27, avec six tirages différents), animaux, pics, brioche, brioche_celeste, balle,
  gestes, difficulte, hostiles, detecteur_animaux, modeles_gardes, sons, optimisation, menu, prototype, history_resume,
  public_launcher ; tous les tests sur GitHub (cette version). Images regardées : trou, nid, noisette, gestes.
- À tester : le soir, près d'un arbre à écureuils (nid ou trou de pic) ; le matin au même endroit ; s'approcher vite d'eux
  près de leur arbre ; les regarder de loin le jour (noisettes, poursuites) ; couper leur arbre.

## 0.0.9.36 — Vrais gestes avec les animaux
Publiée. #364 (vraies animations, tous les gestes), choix de l'utilisateur du 21 et du 22.12.
- **Caresser** (clic droit, main vide) : la main se tend, l'animal vient s'y mettre de profil, elle se pose sur sa tête et
  suit vraiment son dos, plusieurs fois ; il ferme les yeux. La vue se baisse un peu, doucement, puis revient ; elle suit
  l'animal, sauf si la souris bouge. Marcher ou regarder ailleurs arrête le geste. Vu de dos : le corps se penche, le bras
  va au même endroit, la vue passe un peu sur le côté.
- **Le renard** : on voit toujours la main essayer. Peu en confiance, il la regarde venir et s'en va ; en très grande
  confiance (70 %), il reste et se laisse caresser (nouvelle animation).
- **Donner à manger** : la nourriture dans la paume, tendue ; il vient la prendre dans la main (avant : elle disparaissait).
- **Agiter la pelote** : le bras l'agite vraiment ; **poser un animal** (Créatif) : les deux mains s'ouvrent, il grandit.
- L'effet (confiance, son, repas) tombe quand la main le touche ; un cadeau de Nekoshi s'ouvre après la caresse. Un animal
  caressé n'est plus dérangé quand un autre de sa famille s'enfuit.
- Première personne : un vrai bras (avant-bras et bras), le poignet plie. Écureuil et renard : de vraies paupières (ils
  clignent des yeux).
- Tests réussis : gestes (nouveau), animations, animaux, armes, balle, bras, brioche, brioche_celeste,
  detecteur_animaux, difficulte, fixes_089, history_resume, hostiles, mains, menu, modeles_gardes, pics, prototype,
  public_launcher, sac, squelette, views.
- À tester : clic droit, main vide, sur Nekoshi, un écureuil, un renard (peu, puis très en confiance), en première personne
  et de dos ; tendre une noisette, une pomme, la Ronronnelle ; agiter la pelote ; poser un animal du Créatif.

## 0.0.9.35 — Nekoshi tout refait
Publiée. #388 (apparence de Nekoshi), piste 1 choisie par l'utilisateur le 22.12 (docs/idees/animaux/nekoshi-3-pistes.png).
- **Son allure** : petit céleste blanc à grosse tête, petites touffes aux joues, grands yeux ambre, étoile d'or au front,
  petit corps rond, vraies pattes courtes avec leurs coussinets, touffes grises au bout des oreilles, bout de queue gris, une
  tache brune et une grise. Environ 46 cm au bout des oreilles.
- **Fourrure** : de vrais poils courts, en quatre couches (85 000 triangles en tout, choix de l'utilisateur : vers 80 000), de
  près seulement (9 m ; Web : 5 m) ; au loin, un modèle simple de 3 500 triangles, couronne comprise.
- **Couronne** : la même, plus large, plus d'or (bandeau plus haut, bords, arceaux et fleurons plus épais). La vraie : #368.
- **15 animations refaites** : couché, assis, debout, marche, course, manger, dormir, se frotter, sursauter, feuler, trois
  caresses (il pétrit le sol, s'étire en bâillant, roule sur le côté), jouer (il se tapit, bondit, tapote la balle, roule :
  tout content, jamais fâché) et le bâton céleste.
- **Personnage jouable** : le même Nekoshi (avant : un vieux modèle couché, sans animation, et un dessin dans le menu) : il
  se tient debout, marche, court en petits bonds, se couche quand on se baisse. Un fichier de moins.
- Mesuré (Radeon 610M, tout près) : 0,35 ms de plus par image avec la fourrure, PC et Web. Web : le blanc est un peu adouci (le
  soleil l'y brûlait).
- Tests réussis : animaux, animations, balle, brioche, brioche_celeste, carnet, character, character_voices, history_resume,
  mains, menu, menu_style, modeles_gardes, optimisation, prototype, squelette.
- À tester : aller voir Nekoshi de près (fourrure, yeux, couronne) ; le caresser trois fois ; lui lancer la balle ; le regarder
  dormir la nuit ; Paramètres → Personnage → Nekoshi, puis vue de dos (marcher, courir, se baisser) ; l'accueil.

## 0.0.9.34 — Balle de fibres
Publiée. #380 (balle de fibres lancée ; écureuils et renard jouent), choix de l'utilisateur du 21 et du 22.12.
- **Fabriquer** : O + F → Assembler → Balle de fibres : 5 fibres du même type et 1 ficelle (Créatif : onglet Équipement ;
  carnet de route : case « Balle », à côté de la pelote).
- **Lancer** : en main, clic droit : un clic court, 5 m ; maintenu, l'anneau se remplit et elle va plus loin, au plus fort en
  6 s (environ 25 m sur du plat). Elle vole, rebondit, roule dans l'herbe et s'arrête ; dans l'eau, elle flotte. R : la
  ramasser ; J : la poser sans la lancer.
- **Nekoshi** court après, l'attrape, joue avec, la pousse et recourt après, ou la rapporte aux pieds de qui il aime bien.
- **Écureuils et renards** jouent aussi, avec la balle et devant la pelote agitée, jamais l'air fâché (nouvelles
  animations). Sans confiance, ils n'osent venir que si la balle est loin du joueur. Un renard très en confiance la
  rapporte aussi. Trois animaux au plus à la fois ; pas les sphères, le pic, ni les hostiles.
- **Cadeau de Nekoshi** (demande de l'utilisateur) : toutes les 12 heures réelles au plus, donc deux par vrai jour (avant :
  un par journée de jeu, toutes les 24 minutes) ; toujours très grande confiance et 50 objets au plus.
- Code : scripts/thrown_ball.gd (vol calculé, un seul objet dessiné), « La balle de fibres » dans animals.gd et world.gd ;
  rien de nouveau dans les sauvegardes (la balle est un objet au sol, même en l'air ou tenue par un animal).
- Tests réussis : balle (nouveau), animaux, animations, armes, brioche, brioche_celeste, carnet, crafting, detecteur,
  detecteur_animaux, difficulte, history_resume, hostiles, inventory, mains, modeles_gardes, pics, prototype, sons, squelette.
- À tester : lancer court puis 6 s ; Nekoshi qui la rapporte ; un écureuil et un renard ; la balle dans l'eau.

## 0.0.9.33 — Sphères plus fortes, chocs plus rares
Publiée. Suite de #383 (sphères), demande de l'utilisateur du 22.12.
- **Dégâts** : 6 points par choc au lieu de 2 (3 en facile, 9 en difficile ; en paix et céleste, elle ne se fâche pas).
- **Moins souvent** : une charge toutes les 3,5 s environ au lieu de 1,8 s. Elle dépasse le joueur de 7 m au lieu de 3
  (moins si l'eau, un trou, un rocher ou une pente l'en empêche) et roule un peu plus vite (7 m/s au lieu de 6).
- **Élan** : frappée de tout près, elle roule d'abord en arrière (6 m du joueur), marque un temps, puis charge.
- Mêmes familles, mêmes mondes : seul le combat change.
- Tests réussis : combat, animaux, detecteur_animaux, prototype, history_resume.
- À tester : Survie, frapper une sphère : elle recule, s'arrête, fonce ; un pas de côté suffit à l'éviter ; touché : 6
  points de vie en moins (difficulté moyenne) et elle continue loin derrière nous avant de revenir.

## 0.0.9.32 — Grandes sphères
Publiée. #383 (sphères bien plus grosses et plus nombreuses). Tous les tests sur GitHub ([tests]).
- **Taille (choix de l'utilisateur)** : 1,5 m de haut (3 fois plus ; les petites à proportion), dans tous les mondes
  (dessin et taille seulement : mêmes familles). Visée, portée de « roule » (comptée depuis son bord), marches, chute et
  fuite suivent la taille.
- **On ne la traverse plus** : calme, une sphère repousse le joueur à son bord (glisse contre les pentes et les murs) ;
  fâchée, sa charge nous roule toujours dessus.
- **Nombre** : environ 2 fois plus de familles (63 au lieu de 30 dans le monde d'essai), plus serrées, seulement dans les nouveaux mondes (sphere version 2) ; les mondes
  existants gardent leurs sphères.
- Tests réussis : combat, animaux, contour_visee, detecteur_animaux, perf_guard, puis tous sur GitHub.
- À tester : nouveau monde (Créatif), onglet Animaux, poser un œuf de sphère : elle fait 1,5 m, lisible et pas effrayante ;
  marcher dedans : on est repoussé ; Survie, la frapper : elle fonce et roule sur nous ; dans un pré, plusieurs sphères.

## 0.0.9.31 — Touches et barres d'Attributs
Publiée. #384 (touches de vitesse et zone rouge), refait à la demande de l'utilisateur (« vraiment lié »).
- **Une seule valeur** : ↑ ↓ + A (ou seules) font bouger toutes les barres de déplacement de Paramètres → Attributs
  (Marche, Courir, Se baisser, Voler) ; + W : Marche et Se baisser ; + Ctrl : Courir et voler vite ; + clic : intervalles
  de casse et de pose (mode développeur). Champ et curseur bougent en direct ; enregistrées avec le monde.
- **Limites** : chaque barre s'arrête net au bord du rouge dans un monde par défaut (Voler n'y bouge pas : pas de partie
  blanche), au bout de la barre en mode développeur. ⌫ + touche : ces barres par défaut ; ⌫ deux fois : toutes.
- Plus de multiplicateurs à part : « Vitesses actuelles », « Vitesse maximale » et « Vitesse minimale » enlevées (anciennes
  valeurs ignorées ; un monde développeur qui avait des vitesses actuelles repart des barres). La nage suit la barre Avancer.
- Tests réussis : speed_change, speed_targets, current_speeds, fly, controls_groups, eye_height, settings_walk,
  attributes, attributs_mondes, web_speed, swim, settings_files, controls.
- À tester : monde par défaut, Échap → Paramètres → Attributs ouvert, puis en jeu ↑ + W tenu : la barre Avancer monte
  et s'arrête net au bord du rouge ; ↓ + Ctrl : Courir descend jusqu'à l'autre bord ; ⌫ deux fois : tout revient.

## 0.0.9.30 — Vitesses et gros bois
Publiée. #384 (touches de vitesse et zone rouge), #390 (grande branche cassée à la main).
- **Vitesses (#384, demande de l'utilisateur)** : les touches de vitesse (↑ ↓ + A, W, Ctrl) sont reliées aux barres de
  Paramètres → Attributs : la vitesse réelle (attribut × réglages des touches) s'arrête au bord du rouge de sa barre
  (±10 % du défaut) hors mode développeur, au bout de la barre en mode développeur. Baissé et en vol : bornés de même
  (en vol, hors mode développeur : la vitesse par défaut). En partie, en mode développeur : plus de rouge sur les barres.
- **Gros bois à mains nues (#390, choix de l'utilisateur)** : en Survie, sans hache, casser un bois de 15 cm ou plus fait
  un peu mal aux mains (1 à 3 points, petit mot), en plus des dégâts d'une chute de bois.
- **Petite branche (#390)** : une branche de moins de 15 cm qu'on coupe se pose à côté du joueur (0,9 m au moins), jamais
  sur lui ; les grosses branches, les arbres entiers et les tiges de noisetier tombent toujours comme avant.
- Tests réussis : speed_targets, speed_change, current_speeds, web_speed, tools, tree_fall, attributes,
  attributs_mondes, controls.
- À tester : monde par défaut, ↑ + A, puis ↑ + W et ↑ + Ctrl tenus longtemps : la vitesse plafonne vite (Paramètres →
  Attributs : jamais au-delà du blanc) ; mode développeur : barres sans rouge, on va beaucoup plus vite. Survie, mains
  vides : couper une branche de 15 à 40 cm (petit mot, un peu de vie en moins) ; une fine branche au-dessus de soi : elle
  tombe à côté.

## 0.0.9.29 — Détecteur d'animaux
Publiée. #377 (détecteur d'animaux).
- **Détecteur (#377, choix de l'utilisateur)** : un orbe ambre au bout de l'onglet Animaux du Créatif, après les œufs
  (même forme que l'orbe de retour). En main : une boussole en haut de l'écran, avec l'image de l'espèce la plus
  proche (nom au survol), une flèche qui suit le regard et la distance en mètres. Clic droit : l'espèce suivante, un
  peu plus loin, autant de fois qu'on veut, puis on revient à la plus proche ; jamais posé (J : le poser).
- Léger : la recherche 4 fois par seconde (animaux déjà simulés à leur vraie place, sinon le centre de leur
  territoire), seule la flèche tourne à chaque image (scripts/animal_detector.gd).
- Aussi : détails de l'objet, case du carnet sous la fiche d'animal, en main et au sol.
- Tests réussis : detecteur_animaux (nouveau), detecteur, animaux, inventory, inventory_more, carnet, mains,
  return_orb, menu_style.
- À tester : Créatif → onglet Animaux → l'orbe ambre au bout ; en main, tourner sur soi (la flèche suit) ; clic droit
  plusieurs fois (image et distance changent) ; le poser (J) et le ramasser.

## 0.0.9.28 — Plus d'animaux
Publiée. #378 (animaux 2 à 3 fois plus nombreux).
- **Nouvelles versions d'apparition** (seulement les nouveaux mondes ; les mondes existants gardent leurs animaux) :
  écureuil 3, pic 2, renard 2, rat démon 2, piranha 2. Version légère : 2,5 fois plus de familles (surface par famille
  ÷ 2,5, bornes par monde × 2,5), écart entre deux familles ÷ 1,6, groupes inchangés (animal_species.gd,
  density_info). Sphères : plus tard, avec leur nouvelle taille (lot élevé) ; Nekoshi : toujours un seul.
- Mesuré sur 3 graines : écureuils × 1,85 à 2,25 (les noisetiers limitent), pics et renards × 2,5, rats démons × 2,5 à
  2,6, piranhas × 1,9 à 2,7 (les lacs limitent). Simulation proche : 0,23 ms par image (10 familles, 31 animaux) ;
  tirage à l'ouverture : 0,16 s ; animaux.bin : environ 46 octets par famille simulée.
- Tests réussis : animaux, pics, combat, brioche, brioche_celeste, difficulte, world_mode, web_save.
- À tester : créer un **nouveau** monde et se promener en forêt, au bord des forêts, dans les pinèdes et près des lacs ;
  un ancien monde : autant d'animaux qu'avant. Images par seconde sur le PC bon marché : à mesurer.

## 0.0.9.27 — Nekoshi, les œufs, le gland et les vitesses
Publiée. #388 (le nom), #389 (gland), #384 (attributs) ; aussi les tests GitHub de 0.0.9.26 corrigés.
- **Nekoshi (#388)** : Brioche s'appelle Nekoshi dans tous les textes du jeu (« Nekoshi céleste » compris). Le nom
  interne `brioche` reste (code, sauvegardes, sons, modèle) : rien ne change dans les mondes. Son apparence : plus tard.
- **Œufs (choix de l'utilisateur, 21.12)** : les animaux de l'onglet Animaux du Créatif s'appellent « Œuf de … »
  (même dessin rond) ; ceux des célestes (écureuil, pic, Nekoshi) ont un anneau et une lueur dorés
  (sources_blender/animaux/portraits.py).
- **Gland (#389)** : vert dessous, cupule brune, dans l'œuf de l'écureuil et sur le personnage Écureuil (jeu et menu).
- **Vitesses (#384)** : hors mode développeur, « Tout plus vite » × « Marche / Course plus vite » reste à 150 % au
  plus (avant : jusqu'à 225 %) ; en quittant le mode développeur, tout revient aussitôt dans 75 à 150 %.
- Test des animaux : chaque espèce comparée à sa propre marche (le renard monte 45 cm) ; il échouait parfois sur GitHub.
- Tests réussis : animaux, speed_targets, current_speeds, speed_change, brioche, brioche_celeste, character,
  inventory, menu_style.
- À tester : Créatif → onglet Animaux (noms « Œuf de … », anneaux dorés, gland vert) ; près de Nekoshi (messages) ;
  ↑ + A puis ↑ + W tenus longtemps : on ne va pas plus vite qu'avant ↑ + W seul.

## 0.0.9.26 — Vrais sons du pic et de la ficelle
Publiée. #376 (sons du pic), #382 (son de fabrication du sac). Sons CC0 de Freesound, téléchargés par l'utilisateur.
- **Pic (#376)** : 3 rafales de tambour (oiseaux du fond et grondement retirés) et 3 cris (grand pic) ; avant : fabriqués
  par le jeu.
- **Ficelle (#382)** : une fine ficelle qu'on noue (« ficelle_1 à 3 ») pour Ficeler, Relier, Nouer et la pelote, à la
  place des grosses cordes (« serrer_lien », gardé pour rien d'autre aujourd'hui).
- Crédits : assets/sounds/CREDITS.txt ; découpe : tools/sons/decouper_sons.py, lot « pic_ficelle ».
- Tests réussis : sons, sons_prets, pics, crafting, brioche_celeste ; tous les tests sur GitHub ([tests]).
- À écouter : près d'un pic (forêt, le jour) ; un pic tapé (son cri) ; O + F → Nouer (sac en filet), Ficeler, la pelote.

## 0.0.9.25 — Mieux voir Brioche de près
Publiée. #367 (mieux voir Brioche).
- **Se baisser encore (#367)** : baissé, Maj + Y + ↓ descend les yeux jusqu'à 75 cm de plus (0,8 m par seconde),
  Maj + Y + ↑ les remonte ; en se relevant, c'est oublié. Deux nouvelles actions dans Paramètres → Contrôles →
  Mouvements (« Baissé : descendre encore », « Baissé : remonter »), Y par lettre comme « Se baisser ».
- Pas encore : le corps vu de dos ne s'assied pas (les animations viendront avec #364).
- Tests réussis : crouch_mode, key_combos, controls, controls_groups, run, crouch, speed_change, views, et les tests qui
  lisent la liste des touches. launcher et layout_lines : tous leurs contrôles passent, mais une erreur de shader
  s'affiche en fermant le test (le monde chargé en arrière-plan coupé à la sortie ; pas lié à cette version).
- À tester : près de Brioche, Y (baissé) puis Maj + Y + ↓ maintenu, puis Maj + Y + ↑ ; relâcher Y : debout.

## 0.0.9.24 — Fiche d'un animal entière à l'écran
Publiée. #372 (fiche O + A coupée).
- **Fiche (#372)** : placée à droite, dans les bords de l'écran (plus jamais dehors), et réduite si elle est plus
  grande que lui (grand texte, petite fenêtre). Mesurée sans fenêtre en 1280 × 720 et en 1280 × 800 (un écran de
  2000 × 1250 donne 1280 × 800 dans le jeu), texte de 1 à 3 fois : toujours entière.
- Pas fait : les sons du pic (#376) et de la ficelle (#382) : aucun son libre (CC0) trouvé sur BigSoundBank ;
  OpenGameArt refuse les robots, Wikimedia surchargé : à chercher autrement.
- Tests réussis : animaux (nouveau contrôle : fiche entière), prototype, history_resume.
- À tester : O + A sur un animal, en plein écran et dans une petite fenêtre : la fiche se voit en entier.

## 0.0.9.23 — Animaux : le temps de manger ; la pelote
Publiée. #381 (temps entre deux bouchées), #380 (1re partie : la pelote), #371 (grignotement en rafales).
- **Nourrir (#381)** : l'animal mange ce qu'on lui donne pendant 3,5 à 5 s (réglable par espèce, « eat_time ») ; un
  clic droit avec sa nourriture pendant ce temps ne donne rien et ne pose rien : « Écureuil mange encore. »
- **Grignoter (#371)** : tous les animaux qui ont un son « mange » (écureuil, Brioche, renard, rat démon) grignotent
  par petites rafales tant qu'ils mangent (les 2 plus proches, à moins de 9 m), plus seulement une fois au début.
- **Pelote (#380)** : en main, un clic droit ne la pose plus jamais (poser : J) ; Brioche est visé largement (devant
  soi, à moins de 3,5 m) ; sans lui : « Agitez la pelote devant Brioche ».
- Tests réussis : animaux, brioche, brioche_celeste, prototype, history_resume.
- À tester : donner une noisette à un écureuil puis cliquer de nouveau tout de suite ; écouter un animal qui mange ;
  pelote en main, clic droit à côté de Brioche ou sur le sol.

## 0.0.9.22 — Windows : nom de l'auteur dans le programme
Publiée. Demande de l'utilisateur (un ami ne pouvait pas lancer le jeu).
- **Programme Windows** : éditeur « Oshidori99 », description et copyright (export_presets.cfg) ; l'icône OrbMeka y
  était déjà. Windows peut encore bloquer le jeu : seule une signature l'évite.
- **Faire accepter le jeu** : docs/idees/windows-confiance.md (signalement gratuit à Microsoft à chaque version ;
  signature Microsoft impossible pour un particulier en Suisse ; certificat classique payant).
- **Web** : le message « Cross-Origin Isolation / SharedArrayBuffer » vient d'une page sans l'option itch.io, d'un
  index.html ouvert sur le PC ou de Safari : jouer sur la page itch.io avec Chrome, Edge ou Firefox.
- Tests réussis : prototype, history_resume, menu, web_fixes.
- À tester : clic droit sur OrbMeka.exe → Propriétés → Détails (« Oshidori99 », copyright).

## 0.0.9.21 — Plus rapide (optimisation, 2e partie) ; fin de la série Animaux
Publiée. #327 (2e partie : D2, F3, F9, F4, S7, F6, F8) ; milestone 0.0.9 fermée.
- **Rouvrir un monde (D2)** : l'état de la graine préparée (montagnes, lacs, rivières, crevasses, grottes) est gardé
  dans un cache à part (user://cache/graines/, 1,7 Mo, 4 au plus, jamais dans le dossier du monde) et relu en 0,2 s au
  lieu de 1,3 s. Radeon : rouvrir 3,52 → 2,04 s. Il ne remplace jamais la graine : même état au bit près, ignoré s'il
  est abîmé ou d'une autre graine (tout recalculé). Reste : l'écran de chargement s'arrête environ 0,3 s en l'écrivant
  ou en le relisant.
- **Création du monde** : les familles d'animaux de tout le monde sont tirées pendant l'écran de chargement, une espèce
  par image (avant : 160 ms d'un coup) : 0,26 → 0,13 s.
- **Fermer un monde juste ouvert** : 0,7 → 0,05 s (la préparation des sons s'arrête au son en cours).
- **En vol** : le gel de 630 ms de la 0.0.9.20 a disparu (40 ms au plus). En marchant : image la plus longue 64 → 53 ms
  (objets reposés 1,5 ms par image au plus, cailloux et arbres plus légers, S7).
- **Petits calculs gardés** (F3, F4, F6, F8, F9) : arbres et rochers d'une zone, hauteurs et « zone plate » par
  colonne, surfaces par colonne, file du lointain, formes des arbres. Gains réels dans docs/idees/optimisation.md
  (F6 et F9 : aucun gain mesurable).
- **Mesures** : l'outil note maintenant chaque image gelée (plus de 150 ms) et les shaders préparés pendant elle
  (« gel_N ») ; docs/mesures/0.0.9.21_radeon-610m_pc_balanced_bilan.txt.
- Corrigé : la barre « Trouver » est aussi chronométrée (mesure_test). Corrigé aussi (tests GitHub) : un écureuil qui grimpe se
  pose au sol au pied du tronc (il redescendait jusqu'à 21 cm au-dessus sur une pente) ; le corps montre le geste de la
  main dès sa première image (0.0.9.20, joueur à l'arrêt).
- Tests réussis (PC, sans fenêtre) : plan_graine (nouveau), loading_screen, workers, surface_job, trees, tree_fall,
  world_consistency, smooth_terrain, forests, carte, fly, gravite, cliff_fall, optimisation, sticks, plants,
  loaded_edge, animaux, settings_files, security_cleanup, world_save, mesure, rock_place, breaking, detecteur, sons,
  sons_prets, musique ; tous les tests sur GitHub ([tests]).
- À tester en jouant : rouvrir un monde déjà ouvert (plus rapide, même monde) ; voler loin (pas d'à-coup) ; fermer
  un monde tout de suite après l'avoir ouvert.

## 0.0.9.20 — Plus rapide (optimisation, 1re partie) ; Ronronnelle et « Casser / Arracher »
Publiée. #327 (1re partie : D1, S5, S8, P2, F7, D3, mesures avec les animaux), #362 (Ronronnelle), #363 (Casser / Arracher).
- **Mesures avec les animaux** (docs/mesures/0.0.9.20_*) : Radeon 610M en Équilibré, comparée au bilan de 0.0.8.99 : en
  jeu 21,7 ips (21,7 avant les animaux), en marchant 28,3 (28,6) : les animaux ne coûtent presque rien (1 à 1,3 ms de
  scripts). Carte rapide : RTX 4070, 60 ips en jeu, en marchant et près des animaux (premier menu 1,52 s). Une image de 250 ms à la 1re ouverture d'un monde (120 ms en 0.0.9.2) : déjà
  là en 0.0.9.19, à regarder en 0.0.9.21.
- **Démarrage (D1)** : le code du monde (1,4 s) est lu en arrière-plan après les premières images de l'accueil ;
  première image 2,85 → 1,51 s sur la Radeon ; la mise en forme des menus faite une fois (deux avant).
- **Fabrication et pause (S5)** : le fond flou fait dans la carte graphique (plus de relecture de l'écran) : ouvrir la
  fabrication, image la plus longue 116 → 50 à 70 ms ; même flou (captures comparées).
- **Sauvegarde automatique (S8)** : 12 → 4 ms. **Carte (F7)** : envoyée seulement si elle change (13 → 4 ms au plus).
  **Joueur à l'arrêt (P2)** : ses squelettes une fois sur deux (même mouvement).
- **Accueil figé (D3)**, en qualité Performance (et Ultra performance) et sur le Web seulement : le petit monde
  derrière les menus est dessiné une fois, puis seule l'interface se redessine (Radeon, Performance : accueil au calme 30 à 40 ips → plus de 500 sans limite, la carte graphique ne fait presque plus rien). Ailleurs, il reste vivant.
- **Ronronnelle (#362)** : en main, Brioche visible tout près mais pas à portée : elle ne se plante plus ; un mot à la
  place (« Brioche a peur : accroupi, doucement, ou J pour la poser par terre »). Loin de lui : elle se plante.
- **« Casser / Arracher » (#363)** : jamais un coup sur un animal (mains nues ou arme) ; le clic arrache l'herbe ou la
  plante du sol visé, même sous lui. Carnet : une ligne.
- Tests réussis (PC, sans fenêtre) : optimisation, menu, menu_style, appearance, pause, pause_settings, crafting,
  carte, web_speed, web_save, world_save, catalog_restart, custom_world_menu, menu_sounds, prototype, fly,
  action_menu, brioche, armes, carnet, animaux ; captures (flou, accueil vivant et figé).
- À tester en jouant : le lancement du jeu (menu plus tôt) ; O + F et Échap (fond flou) ; qualité Performance à
  l'accueil ; la Ronronnelle près de Brioche qui s'éloigne ; mode « Casser / Arracher » sur un animal dans l'herbe.

## 0.0.9.19 — Animaux qu'on voit, qu'on entend, et leur fiche
Publiée. #351 (écureuils, pics, oiseaux, grillons), #354 (fiche d'un animal), #360 (Créatif : animaux comme des objets),
#361 (loupe « Trouver »), #324 fermée ; couronne de Brioche céleste (demande de l'utilisateur).
- **Fiche d'un animal (O + A)** en visant un animal (jusqu'à 25 m) : portrait, nom, céleste / neutre / hostile, jeune
  ou adulte, vie, **confiance** (barre) et **pourquoi** en images : départ, première rencontre, caresses, repas (et
  quoi), jeux, coups, peur, Brioche céleste, avec combien de fois et ce que chaque chose a changé (+ vert, - rouge) ;
  ce qu'il aime ; où il vit (nid, loge, terrier…), à combien de mètres et dans quelle direction. Se ferme seule s'il
  s'en va (30 m). Chaque animal garde ses souvenirs dans animaux.bin (partie « fiches », versionnée ; les anciennes
  sauvegardes s'ouvrent). Carnet : case « Fiche d'animal » sous les cachettes ; Contrôles : O + A.
- **Écureuils qui grimpent** : ils s'arrêtaient au pied du tronc (le tronc comptait comme obstacle) ; maintenant ils y
  montent quand on les poursuit, et parfois d'eux-mêmes, calmes (une fois sur huit environ de leurs choix, près de
  vous). Sonde : poursuivi, montée de 1,5 m ; calme, 3 familles sur 4 grimpent en 90 s.
- **Oiseaux et grillons qu'on entend** : chants plus forts (de -9 à -3 dB) et portés plus loin (14 m sans baisse),
  arbres écoutés jusqu'à 60 m (36 avant : chez vous, les chants venaient de 32 m, trop bas) ; grillons la nuit plus
  forts dans l'herbe.
- Familles d'écureuils et de pics près du joueur : vérifiées dans votre monde (T78, copie) : ils existent, mais les
  écureuils sont rares autour de votre base (le plus proche à 41 m, pic à 20 m). Le sol creusé ou la terre posée :
  les animaux suivent le vrai sol (test animaux) ; le petit monticule d'une cachette est une image, pas du terrain.
- **Créatif, onglet Animaux** comme les objets : clic gauche, l'animal à la souris (un de plus à chaque clic) ;
  clic droit, un de plus dans l'inventaire ; l'inventaire reste ouvert. Onglet Plantes : une fleur de lin bleue.
- **Loupe « Trouver »** : de retour en jeu, un court texte en bas tant que dure la recherche (où le trouver ou comment
  le faire, « O + D : arrêter ») ; O + D l'arrête.
- **Couronne de Brioche céleste** refaite dans Blender : ronde, droite, au milieu de la tête, plus grosse et plus
  haute ; bandeau d'or aux bords roulés, pierres turquoise et rouges, huit fleurons à perles, deux arceaux, globe et
  croix, **coussin de velours rouge**.
- Tests réussis (PC, sans fenêtre) : animaux, nature, pics, inventory, carnet, controls, key_combos, detecteur,
  brioche, brioche_celeste, menu, prototype, history_resume ; captures (fiche, aperçus Blender de la couronne).
- À tester en jouant : O + A sur un animal ; un écureuil poursuivi ; chants le matin, grillons la nuit ; onglet
  Animaux (clics gauche et droit) ; la loupe et O + D ; Brioche céleste (couronne).

## 0.0.9.18 — La queue de Brioche, comme un vrai chat
Publiée. #355 rouverte (« quand elle bouge, elle va sur le côté ; comme un vrai chat, un peu en l'air »).
- La queue du personnage (9 boules reliées par des tubes, enroulée sur le flanc) est **refaite** : remise en ligne,
  **au milieu, derrière**, sortant du bas du dos ; un peu plus courte (elle montait à près d'1 m redressée, 0,65 m
  maintenant pour un chat de 0,56 m) ; un os par boule (9 au lieu de 4) : elle se courbe en douceur.
- Ses mouvements : **de haut en bas**, presque rien de côté (1 cm au plus, contrôlé à chaque image de chaque
  animation dans sources_blender/animaux/brioche.py) ; elle ne suit plus le roulis du corps (il se frotte, se dandine :
  la queue reste droite). Couché, assis, il mange, il dort : **posée derrière**, le bout un peu levé ; il marche ou
  trotte : **levée et courbée vers le haut** ; il se frotte, une caresse, Brioche céleste : **dressée**, le bout
  recourbé ; il sursaute ou feule : dressée et **gonflée** (plus épaisse, pas plus longue) ; il joue : basse, le bout
  qui frétille ; il se roule : elle retombe vers le sol.
- Aperçus Blender (de face, de côté, de derrière, de dessus) et captures dans Godot : vérifiés. Portrait refait.
- Tests réussis (PC, sans fenêtre) : animaux, brioche, brioche_celeste, modeles_gardes, pics, difficulte, prototype,
  history_resume, menu ; tous les tests sur GitHub ([tests]).
- À tester en jouant : Brioche couché, qui marche vers vous, qui se frotte (caresse), qui feule (deux coups).

## 0.0.9.17 — La queue de Brioche
Publiée. #355, remarque de l'utilisateur en jouant (« la queue est mal placée, comme sur le côté »).
- La queue de Brioche (celle du personnage, couchée en arc sur son flanc gauche) part maintenant **derrière, un peu
  levée** : tournée autour de sa base et posée au bas du dos, dans Blender (sources_blender/animaux/brioche.py) ; ses
  mouvements (levée quand il marche, joue, feule) suivent. Aussi pour Brioche céleste et le Brioche vu de loin.
- Son portrait (onglet Animaux, carnet) refait : sans le bâton céleste, qui s'y voyait depuis 0.0.9.10.
- Le personnage Brioche du menu ne change pas.
- Tests réussis (PC, sans fenêtre) : brioche, brioche_celeste, animaux, modeles_gardes ; aperçus Blender (couché,
  marche) avant et après.
- À tester en jouant : Brioche couché, qui marche, qui feule (queue derrière, un peu au-dessus).

## 0.0.9.16 — Animaux en objets
Publiée. #352, demande de l'utilisateur (réponses du 13.12).
- Les animaux de l'onglet Animaux du Créatif sont de **vrais objets** : ils s'**empilent** (chaque clic sur un portrait en
  ajoute un : 1, 2, 3…), pèsent **1 kg** chacun (et 1 L), passent en **Survie** comme tout objet.
- En main, **clic droit sur le sol** : l'animal apparaît ; en Survie, la pile baisse de 1 (en Créatif, elle reste).
  **Jeté** (J, ou hors de l'inventaire) : il est **lâché vivant** à côté de nous, jamais posé comme un objet ; s'il ne
  peut pas vivre là (piranha hors de l'eau…), il revient dans l'inventaire.
- **Brioche** (un seul par monde) : en Survie, son objet **dit où il vit** et propose d'y aller : **clic droit encore
  dans les 6 s** : on y est ; l'objet est utilisé dès qu'on a vu où il vit. En Créatif, comme avant.
- Carnet de route (Brioche) : tout cela, en quelques lignes.
- Tests réussis (PC, sans fenêtre) : animaux, brioche, brioche_celeste, inventory, inventory_more, sac, game_mode,
  hostiles, carnet, prototype, history_resume.
- À tester en jouant : prendre 3 écureuils en Créatif, passer en Survie, les poser un par un ; jeter un renard (J) ;
  l'objet Brioche en Survie (clic droit, puis encore).

## 0.0.9.15 — Détecteur : trouver l'objet qui manque
Publiée. #353, demande de l'utilisateur.
- Dans O + F, sous chaque **objet qui manque** (rien ne convient), une petite **loupe « Trouver »** : un clic ferme la
  fabrication et allume le détecteur **pour cet objet-là seulement** (ex. la longue branche droite de l'épieu : coche
  verte ou croix rouge avec la raison, « trop court : 50 cm, il faut 90 cm »). Le message dit ce qu'il cherche
  (« Détecteur : Épieu : longue branche ») ; choisir une autre fabrication : il juge de nouveau tous ses objets.
- Chaque ligne de O + F dit maintenant **ce qu'il faut, avec les détails** (« Une longue branche droite (2 à 4,5 cm, 90 cm
  à 2,5 m) ») au lieu du seul mot court. Enregistré (joueur.json « detecteur » « role »). Carnet de route : Détecteur.
- Tests réussis (PC, sans fenêtre) : detecteur, crafting, carnet, prototype, history_resume ; capture (fenêtre hors
  écran) : O + F, l'épieu sans rien en main.
- À tester en jouant : O + F → Tailler → Épieu sans branche : la loupe, puis viser des branches et des rejets.

## 0.0.9.14 — Créatif comme la Survie, cadeaux au choix, Brioche qu'on entend
Publiée. Trois demandes de l'utilisateur (#356 à #358).
- **Créatif rangé comme la Survie** (#356) : les mêmes cases qu'en Survie (deux mains, poches, cases des sacs seulement
  avec un sac porté), sans limite de poids ; en plus, une **grille de 5 × 10** toujours visible, juste au-dessus des mains
  et des poches (cases un peu plus petites, le nom au survol). Plus d'onglet « Inventaire » ni de barre de 10 cases ;
  l'équipement du Créatif : seulement les deux places des sacs ; « Jeter » et « Supprimer » côte à côte. En passant en
  Survie, seuls les objets de la grille cherchent une autre place. Mondes d'avant : ce qui était dans les cases 7 à 10 du
  Créatif sans sac passe dans la grille (rien ne se perd).
- **Cadeau de Brioche : combien** (#357) : après l'objet, son image entre − et +, le nombre dessous (50 au départ, de 1 à
  50), une glissière ; ✔ (ou Entrée) le donne, ← revient aux objets ; flèches et − / + du clavier aussi.
- **Sons de Brioche** (#358) : il **grignote** sa Ronronnelle (à l'arrivée, puis toutes les 1,5 s tant qu'il mange près
  de nous, plus fort qu'avant) ; il **ronronne** aussi en mangeant et au repos près de nous quand il a très confiance ;
  ronron plus fort, entendu à 10 m (avant : 7 m).
- Tests réussis (PC, sans fenêtre) : inventory, inventory_more, sac, barre_sacs, game_mode, mains, brioche,
  brioche_celeste, animaux et les autres tests qui utilisent l'inventaire ; captures (fenêtre hors écran, 1280 × 720) :
  inventaire du Créatif, choix du cadeau, combien.
- À tester en jouant : ranger en Créatif (mains, poches, grille), porter un sac en Créatif, passer en Survie ; un cadeau
  de Brioche avec un petit nombre ; l'entendre manger et ronronner (au repos près de vous).

## 0.0.9.13 — Corrections après la 0.0.9.8
Publiée. Lot de corrections notées en jouant (#338 à #350), plus le renard plus grand.
- **Un seul inventaire** (#349, choix de l'utilisateur) : Créatif et Survie partagent le même inventaire (avant : une
  copie par mode, d'où des objets qui disparaissaient ou apparaissaient après avoir jeté et ramassé). Vers la Survie,
  chaque objet reste à sa place si les règles l'y acceptent, sinon il va ailleurs ; seul ce qui ne tient nulle part tombe
  au sol, avec un message. Les mondes enregistrés en plein aller-retour gardent leur retour d'avant, une fois.
- **Sacs en Créatif** (#345) : sous la barre du Créatif, les deux places des sacs (posez-y un sac tenu par la souris) et
  les 4 cases du 2e sac ; le 1er sac : cases 7 à 10. En passant en Survie, on les retrouve portés, pleins.
- **Créatif : chaque clic en ajoute un** (#338) : sacs, outils, armes, torches… ; les objets **neufs** s'empilent ; dès
  qu'un objet a servi (barre d'usure, sac usé ou plein, feu ou torche allumé ou éteint), il prend sa propre case.
- **Feu et torches qui ont servi** (#344) : « Feu de camp éteint », « Torche éteinte », « Torche forte éteinte », avec leur
  image (Blender). Une torche allumée rangée (poche, sac, grille) s'éteint et garde ce qu'il lui reste à brûler ; elle se
  rallume au feu. L'**archet à feu s'use** (20 feux, barre d'usure ; à la fin il casse).
- **Cuire la viande** (#350) : clic droit maintenu sur un feu allumé : elle cuit (avant : elle était mangée, l'action
  « cuire » manquait au clic maintenu) ; feu éteint : « Allumez d'abord le feu pour cuire », rien n'est mangé.
- **Feu de camp en main** (#343) : moitié plus petit (16 cm) et plus bas.
- **Branche cassée** (#347) : quand la visée ne tombait sur aucune pièce précise, tout le bois partait au sol sous le tas
  de feuilles (on ne le voyait plus) : la pièce principale vient maintenant en main ; mains pleines ou trop lourd : elle
  reste au sol avec un message. Carnet (Épieu) : comment avoir la branche, pas à pas.
- **Désherber** (#346) : en « Casser / Arracher » ou « Casser / Récupérer », viser le bas d'une tige de noisetier (sous
  60 cm) arrache l'herbe derrière, la tige ne casse plus ; désherber plus vite (0,35 s) et plus large (80 cm).
- **Plage de sable** (#342) : la petite plage dessinée près de l'apparition (depuis 0.0.5.5) se vise maintenant « Sable »
  (avant : « Motte de gazon ») ; creusée, elle donne du sable. Rien ne change dans la génération (mondes existants justes).
- **Ciel** (#348) : un **soleil rond et net**, blanc et un peu éblouissant le jour, plus chaud bas sur l'horizon, avec un
  halo serré (avant : sa taille suivait le réglage des ombres, souvent sans disque, seulement une grande tache floue) ;
  **ciel plus bleu**. Même réglage sur PC et Web. Le grand ciel reste #269.
- **Renard** un peu plus grand (0,42 → 0,55 m), demande de l'utilisateur.
- **Prendre dans l'inventaire** (signalé en jouant) : poser un objet puis recliquer vite sur la même case faisait un double
  clic (« rassembler ») : rien n'était pris. Juste après une pose, ce clic reprend l'objet.
- **Brioche** (demandes de l'utilisateur) : sa **couronne d'or** toujours sur la tête (or poli, brillant) ; **deux fois
  plus rapide** quand il nous suit ou vient vers la Ronronnelle (sa fuite ne change pas). Créatif : prendre son portrait
  quand il vit déjà ici dit où il est et propose d'y aller : **clic droit encore dans les 6 s** : on y est ; sinon rien.
- Notés pour plus tard : #351 (écureuils et pics qu'on ne voit pas, oiseaux et grillons muets), #352 (animaux en
  objets, aussi en Survie), #353 (bouton « Trouver » du détecteur sous chaque objet manquant), #354 (fiche d'un animal), #355 (queue de Brioche).
- Tests réussis (PC, sans fenêtre) : inventory, inventory_more, sac, barre_sacs, hostiles, feu, mains, fibers, herbe,
  sable_vu, jour_nuit, nourriture_bois, animaux, brioche, brioche_celeste, pics, combat, difficulte, armes, carnet,
  detecteur, crafting, menu, prototype, history_resume, modeles_gardes… ; tous sur GitHub ([tests]).
- À tester en jouant : aller-retour Créatif ↔ Survie avec un sac et des objets ; sacs sous la barre du Créatif ; viande
  sur feu allumé / éteint ; torche rangée ; soleil et ciel (PC et Web) ; couronne de Brioche ; Brioche qui suit ;
  clic droit deux fois avec son portrait.
## 0.0.9.12 — Difficulté du monde
Publiée. #333 difficulté : Céleste, Paix, Facile, Moyen, Difficile.
- **Réglage du monde** : choisi à la création (**Moyen** par défaut, mondes d'avant compris), modifiable dans
  Paramètres → Monde ; gardé avec le monde (monde.json « difficulte »). Bulle d'aide sur chaque bouton.
- **Facile / Moyen / Difficile** : **tous les dégâts reçus** ×0,5 / ×1 / ×1,5 (chute, arbre, ortie, animaux…) ; animaux
  qui mordent en même temps : 2 / 3 / 4 ; éclair de Brioche céleste : 50 puis la mort / 70 puis la mort / la mort tout de suite.
- **Paix** : personne ne vous attaque (les rats démons, piranhas et sphères vous laissent tranquille, un renard frappé ne
  riposte pas) ; vous pouvez toujours attaquer.
- **Céleste** : comme Paix, et **un coup sur un céleste devient une caresse** ; les célestes vous font **toujours
  confiance** (ils ne fuient plus, acceptent toujours la caresse ; cadeau de Brioche une fois par journée de jeu).
- Choix de Claude, à confirmer : en Paix et Céleste, les dégâts restants (chute, arbre, ortie) sont ×0,5 comme en Facile,
  et l'éclair de Brioche céleste tombe à côté. Créatif : rien ne change (aucun dégât).
- Tests réussis : difficulte (20 vérifications : réglage, menus, dégâts, mordeurs, éclair, Paix, Céleste, Créatif) et
  ceux des animaux, de la vie et des mondes.
- À tester en jouant : les boutons à la création et dans Paramètres → Monde ; en Paix, la nuit près des rats démons ; en
  Céleste, frapper Brioche ou un écureuil (caresse) ; en Difficile, une chute (plus de dégâts).

## 0.0.9.11 — Pics et écureuils qui changent le monde
Publiée. #189 animaux qui modifient le monde : pics et écureuils.
- **Le pic** (céleste, nouveau) : environ 10 à 18 couples par monde, dans les forêts de feuillus et les vergers. Petit et
  rond (21 cm), dos noir, ventre crème, **calotte rouge**, grands yeux. Il vit **accroché aux troncs**, **frappe l'écorce**
  par rafales (on entend son tambour de loin) et **vole d'arbre en arbre**. Le joueur tout près, ou une petite tape : il
  s'envole plus loin (la tape compte pour Brioche céleste). Dessiné en série (frappe et ailes par la carte graphique).
  Partout : Créatif (Animaux), portrait (Blender), nom visé.
- **Sa loge** : chaque couple la creuse dans le **plus gros arbre** de son territoire, en **trois jours de jeu** (un trou
  sombre ovale qui grandit sur l'écorce) ; la nuit, ils y dorment (finie : dedans).
- **L'écureuil** fait son **nid de feuilles et de brindilles** dans un arbre près de chez lui (deux jours de jeu), ou
  s'installe dans la **loge finie d'un pic** tout proche ; la nuit, il dort dedans. Il **cache des noisettes** : une
  cachette par jour de jeu (un petit monticule de terre remuée, 2 à 5 noisettes ; dans le tronc s'il vit dans une loge),
  six au plus. **R** sur une cachette : ses noisettes (ce qui ne tient pas tombe au sol).
- Tout avance **même loin du joueur** (le temps de jeu compte) ; un arbre coupé ou abattu : loge ou nid perdu, le travail
  recommence ailleurs. Gardé dans animaux.bin (même format, une clé de plus). Les cachettes ne creusent pas le terrain
  (les petits cubes de 50 cm sont trop gros pour elles) : un monticule dessiné.
- Carnet : case « Cachettes » (sous la pelote). Sons du pic (tambour, petit cri) fabriqués par le jeu, en attendant des
  enregistrements CC0.
- Tests réussis en local : pics (nouveau, 38 vérifications), animaux, brioche, brioche_celeste, carnet, combat,
  hostiles, modeles_gardes, sons, sons_prets, inventory, armes, carte, prototype, history_resume ; juridiques.
- À tester : voir la liste « À tester » de la version.

## 0.0.9.10 — Brioche céleste et pelote
Publiée. #60 Brioche (2e partie) et #329 pelote de fibres.
- **Caresses** (clic droit, main vide) sur **tous les célestes** : Brioche **se dandine**, **s'étire** (il bâille) ou
  **se roule sur le côté** (une autre caresse à chaque fois), et ronronne ; l'écureuil **penche la tête** contre la main,
  la queue qui frémit. Leur confiance monte un peu (une fois par minute). Animations faites dans Blender.
- **Petite tape** (clic gauche) sur un céleste : il n'a jamais mal ; l'écureuil **râle** (il tape du pied), Brioche
  sursaute puis feule. À la **3e tape d'une journée de jeu** (la 4e si Brioche a bien confiance en vous),
  **Brioche céleste** apparaît devant vous : couronne sur la tête, **bâton céleste** à la patte ; il frappe le sol, une
  aura dorée monte autour de vous et **l'éclair** tombe : **70 points** de vie la première fois, **fatal** ensuite dans la
  même journée de jeu ; **rien en Créatif**. Puis il repart dans des lueurs ; le vrai Brioche s'absente un moment et vous
  fait un peu moins confiance. Rien de gore ni d'effrayant. Gardé dans joueur.json (« brioche »).
- **Cadeau de Brioche** : très grande confiance, une fois par journée de jeu, une caresse lui fait offrir un cadeau :
  un écran d'**images de tous les objets** ; on choisit une sorte, on en reçoit **jusqu'à 50** (ce qui tient dans
  l'inventaire, 3 de plus au sol au pire). Échap : pas maintenant (il reste prêt).
- **Pelote de fibres** (#329) : O + F → Assembler → **Pelote de fibres** : un bâton fin (1 à 3 cm, 40 cm à 1,2 m),
  3 fibres du même type et une ficelle. En main, la pelote **pend au bout de sa ficelle et se balance** ; agitée devant
  Brioche (à moins de 3 m) ou clic droit sur lui : **il joue** (tapi, il bondit et donne des coups de patte), sa confiance
  monte (une fois par minute). Partout : Créatif (Équipement), carnet (case sous Brioche), image (Blender), détails, au sol.
- Sons : Brioche céleste (couronne, bâton, aura, éclair, départ) fabriqués par le jeu ; caresses, râler et jouer : en
  attendant les enregistrements CC0 (liste dans assets/sounds/CREDITS.txt), un son proche (les miaous de Brioche, les
  cris de l'écureuil).
- Tests réussis en local : brioche_celeste (nouveau, 42 vérifications), brioche, animaux, combat, crafting, carnet,
  inventory, inventory_more, feu, detecteur, sons, sons_prets, animations, hands_eat, modeles_gardes, prototype,
  history_resume ; juridiques.
- À tester : voir la liste « À tester » de la version.

## 0.0.9.9 — Détecteur d'objets
Publiée. #335 détecteur d'objets, et les infos des bois et des outils mieux faites.
- **Détecteur d'objets** (#335) : **O + D** l'allume ou l'éteint (Contrôles → Inventaire, modifiable). Il juge selon la
  **dernière fabrication choisie dans O + F** (retenue après la fermeture et dans la sauvegarde) ; sans fabrication
  choisie : « Choisissez d'abord une fabrication (O + F) ». En visant un **bâton au sol**, un **rejet de noisetier** ou
  une **branche d'arbre** (le bois qu'on aurait en la cassant là où l'on vise) : une **petite coche verte** ou une
  **croix rouge**, dessinée juste à gauche du nom, et la raison courte de la croix (« trop court : 70 cm, il faut
  90 cm », « tordu : il faut une branche droite », « pourri »…). Il juge aussi les cailloux (pierre à tailler : taille
  3 à 5, ou 2 à 5 pour un éclat) et les fibres (mèche de la torche). Mêmes règles que la fabrication (crafting_rules.gd).
- **Infos de ce qu'on vise** (en haut à droite) : sous le nom d'un bois, sa **longueur, son épaisseur, sa souplesse,
  son âge et son état** (« 120 cm · 4 → 1,2 cm · très souple · adulte · vert »), même sans le détecteur.
- **Détails (D + T)** : un bois dit ce qu'il peut faire (« Bon pour : épieu, torche ») ; l'épieu, le gourdin, la torche,
  l'archet et la navette disent leur bois, sa souplesse et son âge (comme les outils).
- Carnet de route : case « Détecteur » sous la Fabrication.
- Test inventory : un pas de côté si quelque chose cache le sol sous les pieds (échec sur l'Action GitHub de la 0.0.9.8).
- Tests réussis en local : detecteur (nouveau, 30 vérifications), inventory, inventory_more, crafting, controls,
  controls_groups, key_combos, carnet, window_resize, sticks, interface_info ; juridiques. Tous les tests sur GitHub ([tests]).
- À tester : voir la liste « À tester » de la version.
## 0.0.9.8 — Brioche
Publiée. #60 Brioche (1re partie), et les corrections demandées par l'utilisateur en jouant la 0.0.9.7 (#337 à #341).
- **Brioche** (#60) : petit chat céleste, **un seul par monde**, dans son coin à côté de la première touffe de
  Ronronnelle (génération 35 ; les mondes plus anciens n'en ont pas). Modèle Blender avec squelette et 9 animations
  (couché, assis, marche, trot, mange, dort, se frotte, sursaute, feule), version légère au loin, portrait. Il ne mange
  que la Ronronnelle (il va à sa touffe). **C'est lui qui décide** si on peut approcher : sa confiance (la première
  rencontre compte double), son **humeur du jour** (certains jours généreux, d'autres grognons), la Ronronnelle en main
  (clic droit : la lui donner). S'il accepte : il vient **se frotter** à vous et **ronronne** ; clic droit main vide :
  une **caresse** (sa confiance monte un peu) ; très en confiance, il vous **suit** un peu autour de chez lui. Frappé :
  1 coup, il **sursaute** ; 2 coups, il **feule** (dos rond, crocs) tant qu'on reste près ; **jamais blessé** ; il en
  veut un moment (oublié en moins d'une journée). Sa couronne est déjà dans le modèle, cachée (Brioche céleste : 0.0.9.10).
  Créatif : onglet Animaux ; celui du monde ne se déplace ni ne se retire ; dans un monde sans lui, un seul posé.
  Carnet de route : case « Brioche » sous la Ronronnelle. Sons CC0 : ronron et grognements (BigSoundBank).
- **Épieu** (#341) : une branche droite de **90 cm** suffit (au lieu de 1,2 m) ; le carnet dit où la trouver (un rejet
  de noisetier long et épais : environ un noisetier sur deux en a un). Les bâtons des armes sont revenus comme avant la
  0.0.9.7 (épieu : branche droite de 2 à 4,5 cm ; gourdin : 4 à 10 cm, 40 cm à 1 m).
- **Rejets de noisetier** (#340) : un rejet visé tout près du pied est bien celui qui casse (avant : le tronc) ; son
  nom s'affiche au viseur.
- **Feu de camp** (#337) : seulement dans les mains (jamais en poche, dans un sac ni dans la grille du Créatif) ; on le
  voit maintenant à la première personne.
- **Créatif** (#338) : un sac, un outil, une arme, une torche… : un seul par case (un nouveau clic ne s'empile plus).
- **Images** (#339) : torche, torche forte (et allumées, avec leur flamme) et archet à feu : leurs images Blender dans
  l'inventaire, au lieu d'un bâton.
- Tests réussis en local : brioche (nouveau, 35 vérifications), sticks, mains, inventory, nourriture_bois, armes,
  animaux, et les autres touchés ; juridiques. Tous les tests sur GitHub ([tests]).
- À tester : voir la liste « À tester » de la version.
## 0.0.9.7 — Nature vivante
Publiée. #328 Ronronnelle, #249 nature vivante, et des corrections demandées par l'utilisateur en jouant.
- **Ronronnelle** (génération 35, nouveaux mondes seulement) : 30 touffes de 3 à 5 plantes au bord des forêts de
  feuillus, au soleil ; boules dorées et rosées qui frémissent (image Blender). Se cueille entière (R), se replante ;
  Créatif (onglet Plantes), carnet de route. La première touffe marque le coin de Brioche (pour 0.0.9.8). Brioche ne
  mange **que** la Ronronnelle (pas de viande : décision du 13.12, #60).
- **Oiseaux** (modèle Blender, 10 au plus, 6 sur le Web) : le jour près des arbres, surtout le matin ; ils sautillent,
  chantent et s'envolent quand on approche (moins vite si on est accroupi). **Chouette** une nuit sur deux, posée là où
  partent les branches, la tête tournée vers le joueur ; elle s'envole si on vient trop près. **Rossignol** la nuit.
  **Grillons** surtout la nuit dans l'herbe (quelques-uns sautent près de soi), un peu le jour dans les prairies. Rien
  sous terre ni sous l'eau. Sons : vrais enregistrements CC0 (BigSoundBank). L'écureuil râle quand on essaie de le frapper.
- **Bâtons pour les armes plus simples** : épieu : branche ou bûche de 1,5 à 6 cm, 1 m au moins, droite ou tordue ;
  gourdin : 3 à 12 cm, 30 cm au moins. Plus long : le gros bout devient l'arme (2 m, 80 cm), le reste est rendu.
  Un bout de noisetier sans feuilles de moins de 8 cm s'appelle « Bâton de noisetier » (et non plus « Tronc »).
- **Rats démons** : 35 cm au lieu de 55, course 2,8 m/s au lieu de 4 (on les distance en marchant), ils tournent moins
  autour (au pas, puis attendent 1,5 à 3 s), recul de 15 cm par morsure au lieu de 70 ; la nuit, ils s'éloignent bien
  plus de leur nid (3,5 fois leur territoire) : plus faciles à croiser. Dégâts inchangés.
- **Viandes plus grosses** : 20 cm (rat), 22 cm (piranha), au lieu de 13 et 15 ; poids et vie rendue inchangés.
- Tests réussis en local : nature (nouveau, 15 vérifications), plants (16), armes (3 nouvelles), plantes_inventaire,
  custom_generation, workers, animaux, hostiles, combat, crafting, bois, sticks, carnet, inventory, sons, sons_prets,
  feu, jour_nuit, prototype, history_resume ; juridiques.
- À tester : voir la liste « À tester » de la version.
## 0.0.9.6.3 — Premier jour plus long
Publiée. Demande de l'utilisateur (avoir le temps de tout faire le premier jour).
- Un nouveau monde commence à **6 h 30** (avant 8 h), au lever du soleil.
- **Premier jour seulement** : la nuit commence à tomber à **minuit** (coucher 0 h 45, nuit noire vers 1 h 30), puis lever
  normal à 6 h 30 ; les jours suivants, comme d'habitude (21 h 15). Lumière, ciel, lune, musique et animaux suivent.
  Les mondes déjà commencés ne changent pas (« premier_jour_long » dans joueur.json). Après une mort, l'heure ne change pas.
- Tests réussis en local : jour_nuit (5 nouvelles vérifications), musique, animaux, feu, combat, prototype ; juridiques.
- À tester : nouveau monde : horloge à 06h30 ; vers 23 h encore grand jour ; nuit vers 1 h ; jour 2 : nuit vers 21 h 15.

## 0.0.9.6.2 — Contrôles : prévenir avant de retirer une touche
Publiée. Demande de l'utilisateur (des actions « perdaient » leur touche sans qu'on le voie).
- Choisir une touche déjà prise par une autre action ouvre une question : « … sert déjà à … La retirer pour la donner
  à … ? » (Retirer / Annuler). Annuler ne change rien. Courir et Ramasser peuvent toujours partager R sans question.
- Tests réussis en local : controls (2 nouvelles vérifications), key_combos, controls_groups, run, settings_files,
  crouch_mode, speed_change, prototype, history_resume ; juridiques.
- À tester : Paramètres → Contrôles, donner à Sauter la touche W : la question apparaît ; Annuler, puis Retirer.

## 0.0.9.6.1 — Correction des touches
Publiée. Bug signalé par l'utilisateur : avec Courir sur R, R ne ramassait plus rien.
- **Courir et Ramasser peuvent partager une touche** : donner R à Courir ne la retire plus à Ramasser (d'habitude, une
  touche donnée à une action est retirée de celle qui l'avait).
- **Le choix du joueur reste** : la conversion de la 0.0.9.1 (Courir de R vers Ctrl) ne se fait plus qu'une fois ;
  controles.json porte maintenant sa version (« version » : 2).
- Ramasser sans aucune touche reprend R à l'ouverture.
- Tests réussis en local : run (3 nouvelles vérifications), run_mode, controls, controls_groups, key_combos,
  settings_files, crouch_mode, speed_change, fly, inventory ; juridiques.
- À tester : R sur un objet au sol (il se ramasse) ; Contrôles → mettre Courir sur R : Ramasser garde R ; rouvrir le jeu.
## 0.0.9.6 — Premiers hostiles
Publiée. Génération inchangée (version 34), menus version 20 ; animaux : rat démon version 1, piranha 1 (ils apparaissent
aussi dans les mondes existants). Issue #326 (rats démons et piranhas, viandes, cuisson).
- **Rats démons (hostiles)** : environ 20 groupes de 4 à 7 dans les pinèdes, dont un tiers aux abords des entrées de
  grottes. Actifs la nuit ; le jour ils dorment en tas et ne réagissent qu'à 3 m. Ils voient le joueur à 8 m (5 m
  accroupi) : cri, toute la famille se fâche et le poursuit (25 m au plus) ; morsure 1 à 2 toutes les 1,5 s ; **3
  mordeurs au plus à la fois**, les autres tournent autour. 15 de vie ; battus, ils reviennent un par jour. Modèle fait dans
  Blender : une vraie forme de rat, pelage violet lisse (pas de poils), petites cornes, yeux jaunes ; 55 cm de haut
  (au-dessus de l'herbe).
- **Piranhas (hostiles)** : bancs de 8 à 12 dans certains lacs assez grands et profonds ; toujours dans l'eau. Ils
  mordent (2) le joueur qui nage dans leur lac. 10 de vie ; battus, ils se retournent et remontent. Dessinés en série,
  queue qui ondule.
- **Créatif** : les hostiles ignorent le joueur ; frappés, ils le poursuivent sans faire de dégâts.
- **Coups visibles (demande de l'utilisateur)** : tout animal frappé s'éclaire en rouge un instant et recule d'un petit
  bond (un piranha recule dans l'eau) ; l'animal frappé est toujours dessiné en détail.
- **Viandes et cuisson** : un rat battu laisse une « Viande de rat démon », un piranha un « Filet de piranha » qui
  remonte et flotte. Crue : 25 de vie ; cuite : 40 (une pomme : 15). Cuisson : viande en main, clic droit maintenu sur un
  feu allumé, 6 s par morceau. Partout : onglet **Nourriture** du Créatif (ancien onglet Fruits), carnet (Viandes, Cuire
  au feu), images faites dans Blender, au sol, en main, ramassables.
- **Renards ralentis** (demande de l'utilisateur) : trot 3,2 m/s (avant 4,2), fuite 4,5 (avant 6) ; animations moins
  pressées.
- Sons fabriqués par le jeu (aucun fichier) : cri et couinement du rat, morsure et éclaboussure du piranha, viande qui
  grésille. Messages de mort pour chaque hostile. Rats et piranhas dans l'onglet Animaux du Créatif (portraits Blender).
- Tests réussis en local : hostiles (nouveau), combat, animaux, inventory, carnet, workers, gravite et d'autres ;
  juridiques.
- À tester : la nuit dans une pinède ou près d'une grotte, approcher un groupe de rats (cri, poursuite, 3 mordeurs) ;
  le jour, les voir dormir en tas ; nager dans un lac à piranhas ; frapper un animal (éclat rouge, recul) ; ramasser
  une viande, la cuire au feu (6 s), la manger ; écouter les nouveaux sons ; regarder un renard courir (moins vite).
## 0.0.9.5 — Combat et animaux neutres
Publiée. Génération inchangée (version 34), menus version 20 ; animaux : écureuil version 2 (près des noisetiers), renard 1,
sphère 1 (les mondes existants gardent leurs écureuils d'avant). Issues #330 renard, #59 sphères, #150 écureuils
grimpeurs, #318 musiques.
- **Combat** : clic gauche en visant un animal neutre : mains 5, gourdin et épieu 10, épieu durci 15 ; l'épieu lancé touche
  aussi. Un animal frappé se fâche et riposte (le joueur perd de la vie, recul) ; ses vies remontent peu à peu (une toutes
  les 20 s, 8 s après le dernier coup). Mort douce : il se couche et s'éteint en petites lueurs, rien de gore. Les animaux
  battus reviennent, un par jour de jeu. **Célestes** : impossible de les frapper (message) ; en Créatif, un animal fâché
  ne mord pas. Messages de mort selon la cause (« Mordu par un renard. », « Une sphère vous a roulé dessus. »…).
- **Renard (#330), neutre** : environ 8 familles de 2 à 4 au bord des forêts ; actif la nuit, le jour il dort en boule
  devant son terrier (dessiné, le terrain ne change pas) ; il aime les pommes. Frappé, il mord une ou deux fois puis
  s'éloigne ; coincé tout près, il mord une fois ; il ne meurt jamais : à bout de forces, il s'enfuit au terrier. Modèle
  du monde fait dans Blender (sources_blender/animaux/renard.py) : un peu moins mignon que le personnage (tête plus
  petite, museau plus long, oreilles pointues, yeux plus petits), 1948 triangles, et un modèle loin de 508 triangles.
- **Sphères (#59), neutres** : boules lumineuses de 50 cm, couleurs tirées de la graine, qui roulent dans les prairies et
  aux lisières ; frappées, elles foncent et roulent sur le joueur ; elles aiment les noisettes. Dessinées en série (une
  seule passe pour toutes).
- **Écureuils (#150)** : ils vivent près des noisetiers et grimpent aux arbres pour fuir (nouvelle animation « grimpe »),
  puis redescendent d'un saut.
- **Célestes rassurés** : un céleste qui voit un des siens nourri par le joueur a moins peur un moment ; un céleste
  tranquille près du joueur rassure les autres.
- Partout : onglet Animaux du Créatif (portraits du renard et de la sphère faits dans Blender), F3, enregistrement
  (animaux.bin format 3 : vies et animaux battus), rencontres (combattus, battus).
- **Musiques (#318)** : pinède, feuillus, et grotte 2 (en alternance avec la grotte), générées par l'outil de musique de
  DeepAI à partir des indications de l'auteur du jeu (crédits : assets/sounds/CREDITS.txt, README.md, écran des licences).
- Tests réussis en local : combat, animaux, armes, musique, sons, sons_prets, licences, trees, fly,
  modeles_gardes et d'autres ; juridiques.
- À tester : frapper un renard (mains, gourdin, épieu lancé) ; une sphère (elle fonce) ; un écureuil (il grimpe) ; essayer
  un céleste ; regarder un renard dormir de jour devant son terrier ; écouter les musiques en forêt et dans une grotte.
## 0.0.9.4 — Écureuils gourmands
Publiée. Génération inchangée (version 34), menus version 20. Corrections de la 0.0.9.3 demandées par l'utilisateur
(issue #324, animaux : la base, reste ouverte).
- **Animal dans la case** : cliquer sur un portrait de l'onglet Animaux (Créatif) met l'animal dans la case de la main
  (un objet « Écureuil », son portrait comme image) ; ce qu'elle tenait part dans une case libre. En main : clic droit
  sur le sol pour le poser, clic gauche sur un animal pour le retirer ; la main reste vide à l'écran. Une autre case :
  plus d'animal en main. Il ne tombe jamais au sol et ne passe pas en Survie. Le portrait au-dessus de la barre est retiré.
- **Noisettes 1,5 fois plus grandes**, dans l'arbre, en main et au sol (aussi celles déjà ramassées) ; leur diamètre
  enregistré et leur poids ne changent pas.
- **Noisette posée par terre** : un écureuil qui fait assez confiance au joueur (comme pour la prendre dans la main) vient
  la manger : comptée « nourri », sa confiance monte. Recherche légère : une fois toutes les 2 s, seulement près du
  joueur, seulement les objets posés par lui.
- **Sons** : un écureuil qui mange grignote (deux fois, à moins de 9 m) ; nourri par le joueur, il pousse en plus un petit
  cri content. Sons CC0 de BigSoundBank (n° 185 et 672), découpés par tools/sons/decouper_sons.py (lot « ecureuils »).
- Tests réussis en local : animaux (118 vérifications : animal dans la case, noisette au sol, sons, noisette plus
  grande, rien en Survie), inventory, inventory_more, sons, sons_prets, licences, carnet, trees, hands_eat,
  nourriture_bois, game_mode, world_save et d'autres tests de l'inventaire et des personnages ; juridiques.
- À tester : Créatif → onglet Animaux → l'écureuil (il va dans la case, la noisette dans une case libre) ; noisettes au
  sol et en main (taille) ; Survie, poser une noisette devant un écureuil confiant ; écouter le grignotement et le petit
  cri.
## 0.0.9.3 — Caractère des animaux
Publiée. Génération inchangée (version 34), menus version 19. Issue #324 (animaux : la base, suite ; elle reste ouverte).
- **Caractère** : chaque écureuil a sa **confiance** (de départ 0,15 ± 0,1, tirée de sa graine, puis enregistrée) et
  son **humeur** (change au fil du jour et d'un jour à l'autre, différente pour chacun, jamais enregistrée). Il accepte le
  joueur si confiance + humeur + ce qu'il tient (noisette : +0,35) + accroupi (+0,1) − joueur qui lui fonce dessus (−0,15)
  atteint 0,6. La première rencontre compte (accroupi ou noisette en main : +0,15 ; en courant : −0,1).
- **Ce qu'ils aiment** : noisettes (entières ou décortiquées) ; pas de glands pour l'instant. Noisette en main, un écureuil
  qui accepte le joueur vient attendre tout près ; **clic droit** en le visant : il la prend et la mange (confiance +0,15
  la première fois, +0,08 ensuite). Un écureuil méfiant refuse et s'en va.
- **Créatif → onglet Animaux** (portrait de l'écureuil fait dans Blender par script : sources_blender/animaux/portraits.py,
  cadre rond façon orbe, assets/ui/animaux/ecureuil.png) : choisir le portrait (il s'affiche au-dessus de la barre), puis
  **clic droit** sur le sol pour poser un écureuil, **clic gauche** sur un animal pour le retirer (petit nuage ; ce n'est
  pas une attaque). Changer de case de la barre range le portrait. Posés et retirés sont enregistrés (200 posés au plus).
- **Paramètres → Vidéo → Animaux** : Simulation proche (0 à 12 zones ; Web 6) et Simulation lointaine (+0 à +10 ; Web +4),
  barres à deux poignées ; Animation des animaux Peu / Équilibré / Beaucoup (8 / 16 / 24 animés ; Web 6 / 12 / 16).
  Mode développeur seulement : la poignée du début et la Distance d'apparition (3 à 20 zones ; Web 10) : une famille
  jamais vue n'apparaît pas sous le nez du joueur (à l'ouverture d'un monde ou après un saut d'orbe : partout).
- **Rencontres** (joueur.json, « animaux ») : par espèce, premier jour et heure, vus, approchés, nourris ; touchés et
  caressés déjà là (à 0) pour plus tard. Viser un animal montre son portrait.
- **Sauvegarde** : animaux.bin format 2 (2 octets de plus par animal : confiance, rencontré, vu, nourri) ; le format 1
  (0.0.9.2) se relit toujours.
- Tests réussis en local : animaux (110 vérifications, dont 31 nouvelles : caractère, nourrir, Créatif, réglages,
  rencontres, distance d'apparition, sauvegarde format 2), inventory, inventory_more, interface_info, attributes, sliders,
  quality, display_settings, settings_files, pause_settings, hands_eat, carnet, world_save, game_mode, breaking, armes,
  menu, modeles_gardes, web_save et d'autres tests des menus et des réglages ; juridiques.
- À tester : Créatif → onglet Animaux, poser des écureuils (clic droit) et en retirer (clic gauche) ; Survie, noisette en
  main, s'accroupir près d'un écureuil : il vient ; clic droit en le visant ; Paramètres → Vidéo → Animaux (les barres) ;
  aspect du portrait (onglet, au-dessus de la barre, en visant un animal).
## 0.0.9.2 — Écureuils et monde vivant
Publiée. Génération inchangée (version 34). Issues #324 (animaux : la base ; elle reste ouverte pour la suite) et #159
(monde vivant : simulation par niveaux), faites ensemble à la demande de l'utilisateur.
- **Écureuils** : environ 40 familles par monde (3 ou 4 membres, dont des jeunes : environ 140 animaux), tirées de la
  graine, dans les forêts de feuillus et les vergers (monde sans forêt : dans l'herbe), à 16 m au moins les unes des
  autres. Ils mesurent 35 cm (le personnage Écureuil du menu ne change pas). Célestes : on ne peut pas les attaquer.
- **Leur vie** : repos, guet, quelques pas, bonds, manger (un gland brun entre les mains), dormir au nid la nuit, serrés.
  Ils fuient le joueur à 5 m (3 m s'il est accroupi), les autres se dressent ; puis ils reviennent sur leur territoire.
- **Sol réel** : ils marchent sur le terrain sculpté, les rochers bas, les cailloux et les blocs, et évitent l'eau, les
  pentes raides, les grottes, les crevasses, les rochers hauts et les troncs. Sol creusé sous un écureuil : il tombe, puis
  ressort d'un grand bond ; terre posée sur lui : il remonte dessus. Acculé, il reste aux aguets, face au joueur.
- **Monde vivant (#159)**, trois niveaux selon la distance : proche (12 zones ; 6 sur le Web) : chaque image ; lointain
  (+10 zones ; +4 sur le Web) : chaque famille une fois par seconde ; loin : rien ne tourne. Au retour, le temps passé
  est rattrapé : réglage du monde **« Rattraper le temps »** (Oui par défaut), à la création d'un monde et dans
  Paramètres → Monde ; sur Non, la famille est retrouvée telle qu'on l'a quittée. Vaut aussi d'une partie à l'autre.
- **Dessin** : les 16 plus proches animés avec leur squelette (12 sur le Web), les autres en série (2 dessins), jusqu'à
  70 m (40 m sur le Web). Modèles faits dans Blender par script (sources_blender/animaux/ecureuil.py, sans asset externe) :
  1 997 triangles, 10 os, six animations ; modèles du lointain : 512 triangles.
- **Sauvegarde** : animaux.bin dans le dossier du monde (compressé, seulement les familles déjà simulées, 31 octets par
  famille). Version d'apparition de chaque espèce notée dans monde.json (« animaux ») à la création, ou à la première
  ouverture d'un monde d'avant (la liste des mondes est alors enregistrée une fois) ; le terrain ne change pas.
- **Informations** : F3 → ligne « Animaux » (familles, la plus proche, sa distance et sa direction) ; viser un écureuil à
  portée de main affiche son nom (« Écureuil », « Jeune écureuil »).
- **Plusieurs cœurs** : non retenus pour les animaux, après mesure : leur vie coûte 0,2 ms par image en forêt ; l'envoyer
  aux fils de calcul du terrain coûterait plus qu'elle et retarderait le sol. Le travail est étalé : 4 réflexions et 1 choix
  de chemin par image, une naissance lointaine par passage, avance une image sur 2 ou 4 au loin.
- **Mesures** (Radeon 610M, 1920 × 1080, Équilibré : docs/mesures/0.0.9.2_radeon-610m_pc_balanced_animaux.txt) : 20
  écureuils devant le joueur (16 animés, 4 en série) : scripts 0,23 ms par image, dessin 0,52 ms de carte graphique
  (35 dessins, 33 000 triangles) ; en forêt 21,1 images par seconde (21,7 en 0.0.8.99) ; mémoire du jeu
  1,9 Go au plus. Outils : sorte « animaux » du diagnostic (scripts/diagnostic.gd), étape des animaux de
  tools/mesure_tout.gd, captures dans le jeu par tools/capture_ecureuils.gd.
- Tests réussis en local (47) : animaux (nouveau, 77 vérifications : tirage par la graine, sol réel, fuite, gravité,
  nuit, niveaux de simulation, rattrapage du temps, dessin, sauvegarde), menu, menu_style, interface_info, world_info,
  window_resize (leur liste d'essai repart de zéro), world_save, world_management, world_consistency, world_mode,
  world_options, world_stats, world_shelves, game_mode, death, jour_nuit, attributs_mondes, custom_generation,
  custom_world_menu, developer_return, loading_screen, optimisation, modeles_gardes, outils_ranges, gravite, mesure,
  perf_guard, prototype, history_resume et les autres tests des mondes et des réglages ; juridiques.
- À tester : F3 → « Animaux » pour trouver la famille la plus proche ; s'approcher debout (fuite à 5 m), puis accroupi
  (3 m) ; viser un écureuil (son nom) ; creuser sous lui (il ressort d'un bond) ; la nuit : ils dorment au nid ; quitter et
  rouvrir (chacun à sa place) ; « Rattraper le temps » à la création d'un monde et dans Paramètres → Monde ; aspect des
  animations et du gland ; herbe haute (elle les cache en partie) ; sur le Web : fluidité.
- Reste (suite de #324) : caractère, onglet Animaux du Créatif, réglages Vidéo des distances de simulation. À revoir si
  besoin : bras fins de l'écureuil, yeux ouverts quand il dort.

## 0.0.9.1 — Courir avec Ctrl
Publiée. Génération inchangée (version 34). Issue #332 (demande de l'utilisateur). Début de la série 0.0.9 — Animaux
(plan : docs/idees/0.0.9-animaux.md).
- **Courir : Ctrl par défaut** (avant : R) ; **sur le Web : Maj**, car Ctrl + W y ferme l'onglet du navigateur (impossible
  à bloquer). Les réglages de vitesse de course suivent : ↑ + Ctrl, ↓ + Ctrl, ⌫ + Ctrl (Maj sur le Web).
- **Joueurs existants** : si Courir était encore sur R (jamais changé), il passe à Ctrl ; une touche choisie par le
  joueur reste.
- **Ctrl + J** (tout le tas) : en pleine course, Ctrl + J ne jette qu'un objet ; à l'arrêt, tout le tas comme avant.
- R reste pour Ramasser, R + I pour Récupérer une poignée, M + R pour un point de repère. Textes d'aide, carnet et
  Attributs mis à jour.
- Tests réussis en local : run (Ctrl par défaut, Maj sur le Web, ancien R → Ctrl, touche choisie gardée), key_combos,
  speed_targets, run_mode, controls, controls_groups, inventory_more, fly, carte, history_resume ; juridiques.
- À tester : courir avec Ctrl (Maintenir, Basculer) ; ↑ / ↓ + Ctrl : vitesse de course ; Paramètres → Contrôles :
  Courir affiche « Ctrl » ; Ctrl + J à l'arrêt : tout le tas, en courant : un seul objet ; sur le Web : Maj pour courir.

## 0.0.8.115 — Essais des outils rangés
Publiée. Génération inchangée (version 34). Issue #315 (demande de l'utilisateur : « fichiers bien rangés »).
- **Un seul dossier d'essai** : res://.godot/essais/<outil>/ (tools/essais.gd ; ignoré par Git, hors des sauvegardes).
  Avant, les mesures posaient réglages, index et mondes d'essai à la racine de user:// sans les effacer.
- **Mesures** (mesure_gpu, mesure_memoire, mesure_ouverture, mesure_tout) : dossier vidé au départ (restes d'un arrêt sur
  erreur) et effacé à la fin ; tools/mesurer.ps1 efface aussi celui de mesure_tout une fois Godot fermé, même coupé.
- **Captures** lancées sans dossier : res://.godot/essais/captures/ (avant : la racine de user://).
  **Empreintes** (empreinte_modeles, empreinte_poses) : res://.godot/essais/empreintes/ (gardées pour comparer).
- Vraies sauvegardes du joueur jamais touchées (worlds.json, mondes/, parametres/, mondes-securises/…).
- Tests réussis en local : outils_ranges (nouveau : aucun outil ni test n'écrit à la racine de user://, dossier
  d'essai vidé puis effacé, rien hors de son dossier), history_resume ; juridiques ; tous les outils modifiés se
  chargent sans erreur ; mesure_ouverture lancée : racine de user:// inchangée, son dossier effacé.
- À tester : rien en jouant ; après une mesure (tools/mesurer.ps1), le dossier des sauvegardes ne reçoit plus de
  fichier « mesure-… ».

## 0.0.8.114 — Rochers sans carré
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- Un rocher visé n'affiche plus le cube blanc pâle de la visée ; les cailloux et les objets au sol le gardent.
- Tests réussis en local : contour_visee (caillou : cube, rocher : aucun), pioche_recuperer, recuperer_taille,
  history_resume ; juridiques.
- À tester : viser un rocher (Casser, Récupérer avec une pioche) : plus de carré blanc ; un caillou : le cube pâle reste.

## 0.0.8.113 — Deuxième musique de nuit
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- **nuit_2.ogg** (2 min 55), fait par l'utilisateur avec DeepAI (11.12.2026) : la nuit, il alterne avec nuit.ogg, comme
  jour et jour_2 le jour. Même volume que les autres, courts fondus (tools/sons/convertir_musiques.py) ; licence dans
  assets/sounds/CREDITS.txt.
- #318 (musique selon le lieu) fermée : les morceaux de lieu ne seront pas faits ; le code reste (repli sur le jour).
- Tests réussis en local : musique, sons, history_resume ; juridiques.
- À tester : la nuit, attendre deux morceaux (silence de 1 à 2 min entre eux) : le second est le nouveau.

## 0.0.8.112 — Musique selon le lieu
Publiée. Génération inchangée (version 34). Issue #318 (demande de l'utilisateur) ; le code arrive avant les morceaux.
- **Le jour, la musique du lieu** : près de l'eau (rivière à 16 m de sa rive, lac à 16 m), dans une pinède, dans une forêt
  de feuillus (vergers compris), sinon le jour. Priorité : grotte > nuit > eau > forêt > jour. Lieu revu toutes les 2 s
  (quelques lectures par zone, léger aussi sur le Web), et il doit durer 5 s.
- **Pas de coupure** entre deux lieux du jour : le morceau en cours va au bout, le silence aussi ; le nouveau lieu choisit
  seulement le morceau suivant. Nuit et grotte : fondu comme avant.
- **Repli** : un lieu sans morceau (pinede.ogg, feuillus.ogg, eau.ogg) joue la musique du jour. Aucun morceau de lieu
  pour l'instant : le fichier fourni pour la pinède était le même morceau que jour_2.ogg (non ajouté).
- Conversion : tools/sons/convertir_musiques.py accepte une liste de morceaux à refaire (4e argument), pinède prête.
- Tests réussis en local : musique (lieux, priorité, repli, pas de coupure), sons, history_resume, menu ; juridiques.
- À tester : rien d'audible tant que les morceaux de lieu manquent (on entend le jour) ; la nuit et la grotte comme avant.

## 0.0.8.111 — Ultra rapide et ombres du terrain
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (il regrettait les ombres du terrain d'avant 0.0.8.11).
- **Mesuré d'abord** (Radeon 610M, rendu du PC, docs/mesures/0.0.8.110_*ombres*) : le terrain dans les ombres du soleil
  coûte 0,2 à 0,9 ms par image, images par seconde inchangées (Équilibré 29,4 → 29,2 ; Performance 55,0 → 55,7). Les
  17 ms de 0.0.8.11 étaient toutes les ombres, sur le Web, avant les allègements du terrain.
- **« Ombre sous terre »** (Paramètres → Vidéo → Jeu), 4 niveaux, réglé par la qualité, modifiable à part :
  Simple (13 rayons, baisse raide, comme avant 0.0.8.110), Douce (21 rayons, baisse douce, 0.0.8.110), Ombres du terrain
  (Douce, et le terrain fait de nouveau de l'ombre au soleil et à la lune), Ombres douces (en plus, bords d'ombre flous).
  Sans ombres (« Aucune ») et en rendu Web : Douce au plus.
- **Qualités** : **Ultra rapide** (nouveau : herbe très basse sur 2 zones, vue à 5 zones, lointain +7, aucune ombre,
  rendu 3D à 65 % net, arbres simplifiés dès 28 m, sol simple ; Simple), Performance (Douce), Équilibré (Ombres du
  terrain), Beauté (Ombres douces), Magnifique (Ombres douces, ombres **« Très loin »** : 96 m au lieu de 64).
- **Mesures 0.0.8.111** (Radeon 610M, trajet) : Ultra rapide 60,0 images/s (la limite), carte graphique 10,5 à 13,8 ms
  (Performance : 55,0 ; 14,8 à 19,5 ms). Ombres douces : Équilibré 28,8 → 21,3 images/s (trop cher : pas en Équilibré),
  Beauté 12,0 → 11,7.
- **Anciens réglages** : un fichier d'avant qui correspond à une qualité la garde (Magnifique passe à « Très loin »).
- **Outil de mesure** : `-Qualite ultra`, `-OmbreSousTerre <niveau>` (essayer un autre niveau que celui de la qualité).
- Tests réussis en local : quality (Ultra rapide, niveaux par qualité, Web, anciens fichiers), jour_nuit (4 niveaux,
  96 m), feu, web_speed, display_settings, settings_files, settings_walk, menu, pause_settings, coins_sombres,
  pioche_recuperer, perf_guard, loading_screen, mesure, prototype, history_resume ; tous les tests sur GitHub ([tests]).
- À tester : l'aspect des ombres du terrain (collines, bords d'un trou, soleil bas) ; Ultra rapide ; les 4 niveaux dans
  un trou ; sur le Web : rien ne change (Douce au plus).

## 0.0.8.110 — Obscurité plus réaliste sous terre
Publiée. Génération inchangée (version 34). Demande de l'utilisateur : trop sombre dès qu'on entre un peu dans un trou.
- **L'entrée est vue** : 8 rayons presque à l'horizontale en plus des 13 vers le haut (21, toujours 4 fois par seconde) ;
  dehors, jamais plus sombre qu'avant (la plus grande des deux parts est gardée).
- **Baisse plus douce** (la lumière rebondit sur les parois) : un quart du ciel vu ≈ 60 % de lumière, un coin d'entrée
  ≈ un tiers, loin de toute ouverture presque noir comme avant (torche).
- Tests réussis : jour_nuit (paliers de lumière, 21 rayons, vitesse), pioche_recuperer, feu, musique, nourriture_bois,
  sons, prototype, history_resume.
- À tester : trou de 1 à 2 m (un peu sombre), tunnel en s'enfonçant (de plus en plus sombre), loin dedans (noir, torche).

## 0.0.8.109 — Lumière des trous en « Toujours le jour »
Publiée. Génération inchangée (version 34). Bug signalé par l'utilisateur : en « Toujours le jour », pas d'obscurité dans
un trou, puis nuit noire en ressortant en plein jour.
- **Cause** : depuis 0.0.8.99, la lumière n'est recalculée que si l'heure change ; jour figé, elle gardait l'état du dernier
  calcul (parfois fait sous terre). Elle suit maintenant aussi l'ouverture au ciel (trou, grotte) et la lumière de nuit.
- Feux et torches : leur lumière est à part (revue chaque seconde), ils éclairent le trou sombre comme avant.
- Tests réussis : pioche_recuperer (jour figé : sombre dans un trou, clair dehors), jour_nuit, feu, musique,
  nourriture_bois, sons, prototype, history_resume.
- À tester : « Toujours le jour », creuser un trou profond : il fait sombre peu à peu ; ressortir : jour normal en 2 s.

## 0.0.8.108 — Pierre dans le sac
Publiée. Génération inchangée (version 34). Bug signalé par l'utilisateur : la pierre n'allait pas dans le sac en filet.
- **La pierre va dans le sac** : pierre, pierre sombre, calcaire, silex, et les cailloux de taille 4 et plus. Avant, toute
  matière était refusée comme une poignée de terre.
- **Passent entre les mailles** : sable, terre, boue, gravier, argile, fibres, éclats et cailloux de taille 1 à 3
  (message « … passe entre les mailles du sac »).
- Tests réussis : sac (pierres, cailloux par taille, éclats), barre_sacs, inventory, inventory_more, reequilibrage, crafting,
  carnet, armes, pioche_recuperer, sons, animations.
- À tester : mettre de la pierre et un gros caillou dans le sac (cases 7 à 10) ; un petit caillou est refusé.

## 0.0.8.107 — Pioche en Récupérer, bon mode, plus de blocage en ramassant
Publiée. Génération inchangée (version 34). Bugs signalés par l'utilisateur en essayant la 0.0.8.106, et sa demande.
- **Plus de jeu figé en ramassant** : un objet repris juste après l'avoir lâché laissait son corps (effacé à la fin de
  l'image) avec son ancien numéro ; la visée lisait alors un objet hors de la liste (erreur, jeu en pause dans l'éditeur).
  Le corps effacé ne désigne plus rien, et la visée vérifie que le corps est bien encore à sa place.
- **Pioche en Récupérer** : une pioche en main, R + I ou B + T « Récupérer des matériaux » casse la pierre visée (sol,
  rocher, caillou) à la taille du geste, avec la même durée et les mêmes morceaux qu'en Casser, seulement la matière
  visée ; le contour vert montre ce qui sera cassé.
- **Pas le bon mode** : quand le clic gauche ne fait rien, le jeu dit quoi choisir : la pierre sans pioche en Récupérer,
  le sol en « Casser / Récupérer des objets » (clic maintenu) ou « Casser / Arracher », un objet au sol en
  « Creuser / Casser » ou en Récupérer (R), le bois en Récupérer.
- **Toujours le jour sans ciel noir** : la lumière suivait l'heure tout de suite, le ciel seulement toutes les 2 s ; un
  saut d'heure (jour figé, ou qui repart) refait maintenant le ciel dans la même image.

Tests réussis : pioche_recuperer (nouveau : objet repris puis visé dans la même image, pioche en Récupérer taille 4, sans
pioche, messages de mode, ciel), recuperer_taille, contour_visee, breaking, inventory, gravite, armes, feu, prototype,
history_resume…
À tester : lâcher un objet (caillou, bâton) puis le reprendre aussitôt plusieurs fois : plus de blocage ; pioche en main,
B + T « Récupérer des matériaux », taille 4 (B + molette), clic gauche maintenu sur la pierre : elle casse, morceaux dans
l'inventaire, contour vert ; sans pioche : le message ; Paramètres → Monde → « Toujours le jour » la nuit : le ciel bleu
tout de suite en revenant au jeu.
## 0.0.8.106 — Récupérer à la taille du geste
Publiée. Génération inchangée (version 34). Bug signalé par l'utilisateur : Récupérer ne prenait qu'une poignée, quelle que
soit la taille du geste (B + molette).
- **Autant de poignées que la taille** : 1, 2 ou 4 sous-cellules, avec R + I comme avec B + T « Récupérer des matériaux »
  et le clic gauche (le même geste).
- **Seulement la matière visée** (comme creuser depuis 0.0.8.103) : le sable à côté de la terre visée reste.
- **Durée** : 1 s par poignée, avec le bonus des grands gestes (× 0,8 par groupe de 4) : 1 s, 2 s, 3,2 s.
- **Mains et poches pleines** : seulement ce qui rentre quitte le sol (la sous-cellule visée d'abord), rien ne se perd ;
  « Mains et poches pleines : 3 poignées sur 4. »
- **Contour vert** : toutes les sous-cellules prises ; sur l'herbe, toujours une seule motte de gazon.

Tests réussis : recuperer_taille (nouveau : tailles 1, 2, 4, durées, matière mélangée, mains presque pleines),
contour_visee, inventory, inventory_more, recuperer, feu, carnet, geste_terrain, sable_vu, hands_eat, sac, prototype ;
tous les tests sur GitHub ([tests]).
À tester : en Survie, B + molette sur la plus grande taille, R + I maintenus sur la terre ou le sable : 4 poignées en
3,2 s, contour vert sur les 4 ; pareil avec B + T « Récupérer des matériaux » et le clic gauche ; mains presque pleines :
le message, et le sol ne perd que ce qui est pris.
## 0.0.8.105 — Enjamber les petites bosses
Publiée. Génération inchangée (version 34). Bug signalé par l'utilisateur : deux sous-cellules de sable posées l'une sur
l'autre (une bosse d'environ 40 cm, sous les 45 cm qu'on enjambe) bloquaient le joueur.
- **Cause** : une bosse étroite a le dessus arrondi ; le seul appui essayé, 12 cm après le bord, tombait sur son côté,
  trop penché, et le pas était refusé.
- **Correction** : le pas essaie des appuis de plus en plus loin (12, 22, 32 puis 45 cm) et garde le premier où l'on tient
  debout. Hauteur enjambée toujours 45 cm au plus ; un mur de 90 cm bloque toujours. Le sable glisse toujours comme avant.

Tests réussis : step_over (nouveau cas : la bosse de sable, bloquée sans la correction, passée avec), fly, crouch, run,
jump_profile, eye_height, loaded_edge, smooth_terrain, cliff_fall, gravite, squelette… (19).
À tester : poser deux fois du sable au même endroit (sous-cellule), puis avancer dessus sans sauter : on passe par-dessus ;
un mur de 2 sous-cellules de pierre (plus haut) bloque toujours.
## 0.0.8.104 — Fabrication en images
Publiée. Génération inchangée (version 34). Demande de l'utilisateur du 09.12 (« vraiment des images partout, le moins de
texte possible »), restée de côté jusqu'ici.
- **Objets proposés en images** (O + F) : chaque objet que l'on peut prendre est une case avec son image ; dessous, une
  petite indication : « taille 4 » (pierre), « Ø3,5 · 60 cm » (bois : épaisseur et longueur), « × 6 » (fibres,
  ficelles, cailloux…) ; son nom entier au survol. Facultatifs (éclat, navette, écorce de pin) pareils.
- **Rôles en images** : la main gauche ou la main droite en image (gauche : telle quelle, droite : retournée) et
  quelques mots (« Pierre à tailler », « Percuteur », « Mèche ») ; la phrase entière, avec les tailles qui conviennent, au
  survol.
- Images déjà dans le jeu (objets de l'inventaire, main) : pas besoin de Blender.

Tests réussis : crafting, armes, bras, feu, modeles_feu, sac, sons, web_speed ; captures de Tailler, Fendre, Ficeler et
Assembler (torche).
À tester : O + F : chaque action (Tailler, Fendre, Ficeler, Assembler, Écorcer, Feu…) : objets en images, petite
indication dessous, nom au survol ; mains devant chaque rôle ; choisir un objet (il va dans la main) comme avant.
## 0.0.8.103 — Creuser ce qu'on vise
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (#317, #311).
- **Matière visée** (#317) : en Survie, un geste (à la main ou à la pioche, toutes tailles) ne creuse et ne rend que la
  matière visée, celle qui se voit : terre, sable, gravier, argile, boue, neige, aiguilles, pierre, pierre sombre,
  calcaire, silex, charbon… Les autres sous-cellules du geste restent en place. En Créatif : tout, comme avant.
  Plus tard (#317) : un menu pour d'autres formes (escaliers…).
- **Contour de visée sur le sol** (#311) : plus de cube (il flottait dans le vide) ; le sol visé se teinte lui-même,
  seulement sa surface visible (dessus, ou côtés sur un bord), à la taille du geste, toujours affiché : fond très léger
  (orange pour creuser, vert pour récupérer, bleu pour poser) et trait blanc fin ; l'herbe de la zone aussi. Fait dans
  les shaders du sol et de l'herbe (shaders/aim_contour.gdshaderinc, variables globales) : PC et Web (vérifié dans les
  deux rendus). Cailloux, rochers et objets au sol : un cube aux traits très pâles, sans fond.

Tests réussis : contour_visee (matière visée, contour du sol), geste_terrain, sable_vu, gravite, smooth_terrain, tools,
inventory, breaking, rock_place, crafting et les autres tests du creusage ; captures PC et Web du contour.
À tester : en Survie, viser l'herbe et creuser (fond orange pâle, trait blanc, seulement la surface) ; B + molette :
grand geste (la zone grandit) ; creuser à la limite terre / sable : seule la matière visée part ; pioche sur la pierre
près du charbon : seul ce qu'on vise ; terre en main, clic droit : zone bleue là où elle se posera.
## 0.0.8.102 — Barres d'attributs rouge et blanc
Publiée. Génération inchangée (version 34). Correction demandée par l'utilisateur (#314).
- **Barres d'attributs** : rouges aux deux bouts, blanches au centre, à pleine épaisseur ; plus de remplissage orange à
  gauche du curseur (le curseur reste devant). Dans un monde en mode par défaut, on choisit dans le blanc ; dans un monde
  en mode développeur et hors partie (Paramètres de base), toute la barre. Attribut grisé : barre pâlie.
- **Nouveau monde** (option A de l'utilisateur) : il part des attributs des Paramètres de base ; en mode développeur tels
  quels, en mode par défaut ramenés au bord du blanc le plus proche (maximum du rouge → maximum du blanc, minimum du rouge
  → minimum du blanc). Ensuite, chaque monde garde ses propres réglages ; les mondes existants ne changent pas.
  À la création, passer en mode développeur remontre les valeurs telles quelles.

Tests réussis : attributs_mondes, world_mode, pause_settings, settings_walk, sliders, attributes, developer_return,
current_speeds, display_settings, world_options, menu, menu_style, world_management, speed_targets, folds.
À tester : Paramètres → Attributs (menu principal) : barres rouge | blanc | rouge, sans orange ; y mettre Marcher tout à
droite, puis créer un monde par défaut (Marcher au bord droit du blanc) et un monde développeur (tout à droite).
## 0.0.8.101 — Attributs pour tous les mondes
Publiée. Génération inchangée (version 34). Dernière version de la série 0.0.8 ; tous les tests sur GitHub.
- **Attributs pour tous les mondes** (demande de l'utilisateur) : chaque monde garde ses attributs (worlds.json et
  monde.json, seulement ceux qui ne sont pas au défaut) ; un nouveau monde démarre au défaut.
  - Chaque barre d'attribut a du rouge aux deux bouts ; la partie normale va de -10 % à +10 % du défaut (le centre),
    arrondie au pas de la barre (marcher : 5,0 à 6,0 m/s).
  - **Mode par défaut** : marcher, courir, se baisser et la hauteur des yeux se règlent dans la partie normale, jamais dans
    le rouge ; les autres attributs restent au défaut (barre grisée). **Mode développeur** : toute la barre.
  - Repasser en mode par défaut ramène une valeur dans le rouge pile au bord de la partie normale.
  - Mêmes barres à la création d'un monde et dans Paramètres du monde (menu des mondes).
  - Anciens mondes en mode développeur : ils reprennent une fois les valeurs d'attributs.json (rien ne change pour eux).
- **Contour de visée corrigé** (#311) : il ne montre plus de case vide et suit tout de suite après un coup (la sous-cellule
  visée est la vraie matière, même avant que la collision du sol soit refaite) ; plus discret (fond à 10 %, trait à
  moitié transparent) ; plus d'erreur à chaque image après avoir ramassé un caillou (le jeu pouvait se figer).
- Rangée Qualité (Paramètres → Vidéo) : les boutons passent à la ligne avec un texte grand (le panneau dépassait).

Tests réussis : attributs_mondes (nouveau), contour_visee, pause_settings, settings_walk, sliders, attributes,
developer_return, world_mode, current_speeds, speed_targets, display_settings, world_options, menu, death ; tous sur GitHub.
À tester : un monde normal, Échap → Paramètres → Attributs → Courir : le curseur s'arrête au bord du rouge ; le saut est
grisé ; passer en mode développeur, aller dans le rouge, repasser en mode par défaut (la valeur revient au bord) ; créer un
monde (barres au centre) ; Mondes → Paramètres du monde (mêmes barres) ; creuser vite en Survie (le contour suit) ;
ramasser un caillou en mode « casser / récupérer des objets » (le jeu ne se fige plus).
## 0.0.8.100 — Contour de visée et cri de Brioche
Publiée. Génération inchangée (version 34). Contour de visée #311 ; crédits : plus aucun son fait pour un autre jeu.
- **Contour de visée** (#311) : en visant le sol à portée, un contour montre exactement ce que le geste va toucher, à
  la taille choisie (B + molette : 1, 2 ou 4 sous-cellules) : trait blanc fin, fond translucide orange pour creuser,
  vert pour récupérer une poignée, bleu pour poser (matière en main, clic droit « Poser » ; en Survie, ce qu'on tient).
  Sur un caillou, un rocher ou un objet au sol : sa boîte (vert en mode « récupérer des objets »). Vu à travers le sol.
  Version légère : un seul contour réutilisé, refait seulement quand la visée, la taille ou le geste changent.
- **Nouveau miaulement de Brioche** : « Little Meow of a Cat #1 » (n° 494, Joseph Sardin, BigSoundBank, CC0, 17 Ko).
  L'ancien (« Kitten Mew ») avait été fait pour un autre jeu. Crédits, README.md et LICENCES.txt à jour.

Tests réussis : contour_visee (nouveau), character_voices, character, inventory, geste_terrain, sable_vu, prototype,
history_resume, licences.
À tester : creuser (B + molette : le contour grandit), récupérer des matériaux (vert), terre en main (bleu, au-dessus) ;
viser un caillou ; ouvrir un menu (le contour disparaît) ; Personnage → Brioche (nouveau miaulement).
## 0.0.8.99 — Une robe pour la Femme, fin du chantier d'optimisation
Publiée. Génération inchangée (version 34). Robe #309 ; chantier d'optimisation fini (#307, #308).
- **Une robe pour la Femme** (#309, fait dans Blender) : haut et jupe de la même couleur, jambes nues. La jupe suit le
  bassin et, vers le bas, en partie les cuisses : elle accompagne les jambes en marchant au lieu d'être traversée ;
  fermée (on ne voit jamais l'intérieur), aussi vue à la première personne. Aperçu du menu Personnage mis à jour.
- **Carnet de route prêt d'avance** (S4) : fait derrière l'écran de chargement, comme l'inventaire ; sa première
  ouverture (61 ms sur un PC rapide, jusqu'à 106 ms sur un PC bon marché) n'attend plus.
- **Seulement ce qui change** (P1, P3 en partie) : la lumière du jour et l'horloge (jour figé : plus rien à refaire), la
  mini-carte (avant : 10 fois par seconde), les coordonnées ; le conseil de qualité s'arrête une fois donné.
- **Bilan du chantier** (Radeon 610M, le PC bon marché) , qualité Équilibré, même trajet, de 0.0.8.89
  à 0.0.8.99 : en marchant 21 → 28,6 images par seconde ; images de plus de 50 ms (à-coups) 763 → 9 ; scripts 4,2 →
  1,9 ms par image ; en volant 24 → 33 ; en jeu 16,5 → 21,7 ; ouverture d'un monde 3,9 → 3,3 s ; mémoire au plus 2,2 Go.
  (L'anticrénelage Léger d'Équilibré, 0.0.8.97, compte dans ce gain.) Sur un PC rapide, rien ne change à l'écran :
  il est déjà à 60 images par seconde, la limite par défaut.
- Reste pour la passe de fin de 0.0.9 (tableau docs/idees/optimisation.md) : visée, boucles des sons et de la musique,
  nœuds orphelins, et les idées non retenues.

Tests réussis : body, bras, character, squelette (la robe), carnet, loading_screen, inventory, carte, coordinates,
jour_nuit, quality, menu, prototype, history_resume, licences.
À tester : Personnage → Femme (robe), puis marcher, courir, s'accroupir et baisser la tête ; ouvrir le carnet (O) dès
l'arrivée en jeu : il s'ouvre aussitôt ; Paramètres → Interface → taille du texte, puis le carnet (à la bonne taille).

## 0.0.8.98 — Qualité Magnifique, le sable qui se voit
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 3 (#308) ; correction #310.
- **Qualité « Magnifique »** (Paramètres → Vidéo), au-dessus de Beauté, pour un PC rapide, jamais allégée : vue à 24
  zones (192 m) et lointain +40, herbe haute jusqu'à 48 m, ombres Loin en 8192, anticrénelage Fort, arbres détaillés
  jusqu'à 64 m (au lieu de 40). Sur le Web : proposée mais déconseillée (bulle d'aide et message).
- **Mesure** (Radeon 610M, le PC bon marché, même trajet) : 6 images par seconde (carte graphique 165 ms par image,
  2,5 millions de triangles), ouverture d'un monde 78 s, mémoire au plus 4,5 Go (sous la limite de 5,5 Go). Normal :
  elle n'est pas faite pour ce PC (Performance : 56). Non mesurée sur la carte rapide.
- **Le sable qui se voit** (#310, bug signalé) : un petit bout de sable au bord d'un désert (une colonne de 50 cm, que la
  couleur étale sur plus d'un mètre) était visé « Motte de gazon » et rejetait de la terre derrière soi. La visée, la
  poignée (R + I), la durée pour creuser, le son et la matière rejetée prennent maintenant la matière qui se voit (la plus
  présente autour du point visé, comme la couleur). Pareil pour le gravier, la boue, l'argile, la neige et les aiguilles.
  Les matières posées par le joueur et la pierre ne changent pas.
- **Crédits relus** (sons, musiques, polices, modèles) : tout est en ordre (licences CC0 relues sur chaque page, aucun
  fichier sans crédit), sauf le miaulement de Brioche (« Kitten Mew ») : en CC0, mais fait à l'origine pour un autre jeu,
  ce que nos règles interdisent ; à remplacer (choix de l'utilisateur). Texte de la musique DeepAI précisé ; deux titres
  de sons corrigés.

Tests réussis : sable_vu (nouveau), quality (étendu : Magnifique), geste_terrain, inventory, inventory_more, breaking,
gravite, sons, settings_files, display_settings, fibers, prototype, history_resume, licences.
À tester : Vidéo → Magnifique, puis ouvrir un monde (vue très loin, arbres détaillés plus loin) ; trouver un petit bout
de sable au milieu de la terre : la visée dit « Sable », et creusé en Survie, du sable va derrière soi.

## 0.0.8.97 — Anticrénelage à 4 niveaux, rendu net en Performance
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 3 (sacrifices choisis) : idées G3 et G4 (#308).
- **Anticrénelage** : Non, Léger (lissage de l'image finie, presque gratuit), Moyen (l'ancien « Oui »), Fort (2 fois plus
  lisse que Moyen). Équilibré prend Léger (2 à 8 ms de moins par image sur un PC bon marché, mesuré au temps 1).
- **Résolution 3D agrandie** : Lisse (comme avant) ou Nette (moins floue). Performance passe à 75 % agrandi net.
- **Anciens réglages** : un fichier Équilibré ou Performance d'avant passe au nouveau préréglage ; un réglage
  Personnalisé garde son anticrénelage (« Oui » = Moyen).
- **Web** : rendu toujours à 100 % (agrandir y coûte plus qu'il ne gagne).
- **Gain mesuré** (Radeon 610M, Performance, même trajet) : 47 → 56 images par seconde (carte graphique 20,4 → 17 ms
  par image ; image 99 sur 100 : 27,6 → 23,3 ms). Mesure : docs/mesures/0.0.8.97_radeon-610m_pc_performance_reglages.txt.
- Plus tard (#308) : qualité « Magnifique » (Fable, effort élevé, après l'analyse des crédits).

Tests réussis : quality (étendu : 4 niveaux, Performance nette, anciens fichiers), display_settings, settings_files,
settings_walk, pause_settings, interface_info, menu, web_save, mesure, optimisation, prototype, history_resume, licences.
À tester : Paramètres → Vidéo : les 4 boutons d'anticrénelage (regarder les bords des arbres) ; Performance : image
un peu moins nette mais plus fluide ; « Résolution 3D agrandie » Lisse / Nette à 75 %.

## 0.0.8.96 — Sons prêts d'avance, images par seconde sans limite
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 : idée S6 (#307).
- **Sons prêts d'avance** : les 10 sons sans fichier (barre, creuser_gravier, creuser_neige, creuser_sable,
  gratter_terre, poser_sable, ranger, refus, saut, tailler) et les sons en boucle sans fichier sont fabriqués par un fil
  de calcul (un autre cœur) dès l'ouverture d'un monde. Avant, chacun figeait le jeu la première fois qu'il jouait (69 à
  82 ms pour « creuser_sable » sur un PC bon marché) ; maintenant 0,03 ms. Pas encore prêt : fabriqué comme avant.
  Sans fils de calcul : une variante par image (20 ms au plus).
- **Mêmes sons au point près** : tests/sons_prets_test.gd compare chaque son préparé à celui fabriqué à la demande.
- **Images par seconde sans limite** (demande de l'utilisateur) : la réglette « Images par seconde au plus » va jusqu'à
  « ∞ » (on peut aussi écrire « sans limite »). Défaut inchangé : 60.
- Non mesuré avec l'outil sur la Radeon : le changement ne touche que le processeur (temps mesurés par le test).

Tests réussis : sons_prets (nouveau), sons, display_settings, settings_files, quality, pause_settings, fps_creation,
prototype, history_resume, licences.
À tester : ouvrir un monde, sauter et creuser du sable tout de suite (aucun à-coup au premier son) ; Paramètres →
Vidéo : glisser « Images par seconde au plus » tout à droite (« ∞ ») et regarder le compteur d'images par seconde.

## 0.0.8.95 — Grottes calculées à côté du jeu
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 (sans sacrifice) : idée F1 (#306).
- **Les grottes sont calculées par les fils de calcul** (d'autres cœurs du PC), comme le reste du terrain depuis la
  0.0.8.13. Avant, le jeu lui-même y passait 1,5 ms à chaque image tant qu'il restait des grottes à préparer autour du
  joueur (25 colonnes en surface, 81 sous terre), c'est-à-dire presque tout le temps en marchant. Maintenant il envoie
  les zones de grotte d'une colonne à un fil de calcul, reçoit leurs surfaces et ne fait plus que les afficher (une
  zone par image).
- **Mêmes règles que pour les colonnes** : seulement si rien n'a été creusé ni posé dans la colonne ou autour (la copie
  du terrain d'un fil ne connaît que la graine) ; sinon la zone est calculée par le jeu, comme avant. Pareil sans fil
  de calcul (PC à un seul cœur, Web sans fils), si la zone en tête attend plus de 1,5 s, et dans les tests sans
  fenêtre. Sous terre, les grottes passent avant les colonnes dans les fils, comme dans le jeu. Des grottes qui ne
  sont plus voulues (le joueur s'est éloigné) sont retirées des travaux.
- **Coins sombres des grottes un peu plus rapides** : pour chaque boule de grotte, seuls les points de la boule sont
  calculés (avant : tout son cube, presque 2 fois plus) : 2,1 → 1,6 ms par zone pour cette étape (une zone de grotte :
  environ 8,5 → 8 ms). Sert aussi quand on creuse dans une grotte.
- **Rien ne change, prouvé** : tests/workers_test.gd compare les surfaces reçues des fils à celles calculées par le jeu
  (133 zones de grotte de 36 colonnes, tous les tableaux : points, normales, couleurs, coins sombres ; générations 20
  et 28 aussi), puis dans un monde : les grottes viennent des fils (64 zones), leurs morceaux sont les mêmes que
  calculés ici, et une zone de grotte changée par le joueur est faite ici, avec son changement. Coins sombres : même
  empreinte de toutes les surfaces sur 411 zones de grotte, avant et après.
- **Gain mesuré** (Radeon 610M, Performance) : en marchant, grottes 1,5 → 0,07 ms par image (étape la plus longue
  7,7 → 1,5 ms), travail de fond 2,3 → 0,9 ms, tout le temps des scripts 3,0 → 1,6 ms par image ; en volant, grottes
  0,83 → 0,15 ms ; à l'ouverture d'un monde 74 → 22 ms. Carte rapide (Équilibré) : scripts 3,35 → 1,9 ms par image en
  marchant, grottes 1,5 → 0,07 ms. Les grottes autour sont prêtes plus tôt (en fin de trajet : 105 → 53 zones en
  attente). Mémoire : + 5 Mo.
- **Images par seconde inchangées sur la Radeon** (48 → 47, dans la marge d'une mesure à l'autre) : sur ce PC, c'est
  la carte graphique qui limite (20 ms par image), pas les scripts. Le gain se verra là où le processeur limite
  (processeur lent, Web) et laisse de la place aux prochains lots.
- Partie annulée (aucun gain mesuré) : faire calculer les grottes par les fils aussi pendant que le terrain se
  construit (même résultat à la mesure : retiré).
- Non mesuré : Web (même code ; sans fils de calcul, rien ne change), qualité Équilibré sur la Radeon.

Tests réussis : workers (étendu), surface_job, smooth_terrain, terrain_visuals, world_consistency, geste_terrain,
herbe, coins_sombres, gravite, cliff_fall, custom_generation, loading_screen, loaded_edge, zones, world_save, mesure,
optimisation, perf_guard, web_speed, menu_style, prototype, history_resume, licences ; tous les tests sur GitHub
(Action Dev).
À tester : marcher puis descendre dans une grotte ou une crevasse (entrée de grotte, galeries, coins sombres) : tout
doit être là comme avant, sans trou ni morceau manquant ; creuser dans une grotte : comme avant.

## 0.0.8.94 — L'herbe se prépare plus vite
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 (sans sacrifice) : idée F2 (#305).
- **Une dalle d'herbe ne pose plus les questions inutiles.** Pour chacun de ses 256 carrés d'herbe, une dalle de 8 m
  demandait au terrain : sol creusé ? désert ? grotte ouverte ? crevasse ? boue, gravier, rive ? pierre de montagne ?
  neige ? aiguilles de pin ? Le terrain dit maintenant, une fois par dalle, lesquelles de ces questions peuvent avoir
  « oui » pour réponse ici (d'après la distance de la dalle à chaque montagne, lac, tache de boue, pinède, grotte,
  désert) ; seules celles-là sont posées carré par carré. Rien à demander : pas de tri du tout. Une dalle en plein
  désert n'est plus calculée.
- **Petits allègements autour** : la plage de l'apparition n'est triée que dans les dalles qui la touchent ; tri et
  hauteurs sans fonction intermédiaire par carré ; la pierre et la neige sont demandées avant la boue ; le calcul
  « boue / argile / gravier » d'une colonne lit ses listes une fois au lieu de 4 et écarte un lac lointain sans
  calculer son bord déformé (ce calcul sert aussi à dessiner le sol : même résultat, 370 000 colonnes comparées).
- **Rien ne change, prouvé** : tests/herbe_test.gd (nouveau) compare, carré d'herbe par carré d'herbe, les nouvelles
  réponses aux anciennes sur 10 mondes (3 graines de la génération 34, générations 26, 19, 15, 13, 9, 5 et monde sans
  options : 5 900 dalles, 1,5 million de carrés), puis dans un monde : même herbe, aux mêmes places, dans le même
  ordre, sol sculpté, herbe arrachée et mottes posées compris.
- **Gain mesuré** (Radeon 610M, Performance) : herbe en marchant 0,48 → 0,28 ms par image (dalle la plus longue
  7,2 → 4,0 ms) ; en volant 1,32 → 0,74 ms ; à l'ouverture d'un monde 443 → 260 ms. Carte rapide (Équilibré) :
  0,65 → 0,37 ms par image, en volant 1,59 → 0,89 ms, ouverture 837 → 486 ms.
- **Un peu moins que prévu** (1,7 fois moins ; le tableau espérait 2 à 3) : dans ce monde, plus d'une dalle sur deux
  est sur une montagne ou près d'un lac, où la pierre, la neige, le gravier et la boue doivent vraiment être demandés
  colonne par colonne (une telle dalle : 3,0 → 2,1 ms, sans fenêtre). Une dalle sans rien à demander (prairie,
  forêt de feuillus loin des lacs) : 2,9 → 0,6 ms.
- Non fait : garder par dalle la part qui ne dépend que de la graine (ne servirait qu'après un geste, et l'herbe
  n'est plus refaite que si elle change depuis la 0.0.8.93) ; faire ce tri dans les fils de calcul (à voir avec F1).
- Non mesuré : qualité Équilibré sur la Radeon, Web (même code).

Tests réussis : herbe (nouveau), geste_terrain, lawn_ring, quality, smooth_terrain, terrain_visuals, forests,
custom_generation, fibers, plants, plantes_inventaire, trees, world_consistency, workers, surface_job, mesure,
optimisation, perf_guard, web_speed, menu_style, prototype, history_resume, licences.
À tester : se promener et voler dans un monde (prairie, forêt, bord de lac, pied de montagne, désert, entrée de
grotte) : l'herbe doit être exactement où elle était (pas sur le sable, la boue, le gravier, la pierre, la neige, les
aiguilles, ni au bord d'un trou creusé) ; arracher de l'herbe (R), poser une motte : comme avant.

## 0.0.8.93 — Creuser et poser plus légers
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 (sans sacrifice) : idée S3 (#304).
- **Le sol d'une zone creusée ou bâtie n'est recalculé que là où il passe.** Dès qu'un seul point était changé près
  d'une zone, toutes ses sous-cellules étaient examinées, sur toute sa hauteur (jusqu'à 17 × 17 × 17), à chaque geste
  et à chaque chute. Maintenant : la bande où passe le sol de la graine (et les grottes), élargie aux 8 sous-cellules
  autour de chaque point changé. Plus on a creusé profond, plus le gain est grand (zones très creusées : 8,7 → 4,1 ms).
- **L'herbe autour n'est refaite que si elle change.** Elle ne dépend du terrain sculpté que par « cette colonne de
  50 cm a-t-elle été changée ? » : creuser plus profond au même endroit, poser sur un sol déjà changé ou une chute dans
  un trou ne refont plus la même herbe (1 à 4 dalles de 8 m, 1,3 à 1,6 ms par geste).
- **En Survie, un seul passage par geste.** La matière creusée est rejetée derrière soi : les zones et l'herbe étaient
  refaites une fois pour le trou, puis une deuxième fois pour le tas. Elles le sont une seule fois, à la fin du geste.
- **Rien ne change, prouvé** : tests/surface_job_test.gd compare, sur 187 zones creusées et bâties au hasard (surface,
  sous terre, en l'air, grottes, bords de zone), la nouvelle surface à l'examen complet d'avant : identiques au point
  près. tests/geste_terrain_test.gd (nouveau) vérifie qu'après des gestes de toutes sortes, la chute et un geste en
  Survie, chaque pièce de terrain et chaque dalle d'herbe est celle qu'on aurait en refaisant tout. Ancien et nouveau
  code comparés sur 24 gestes suivis de la chute : mêmes points, mêmes 16 pièces de terrain, même herbe.
- **Gain mesuré** (Radeon 610M, Performance ; carte rapide en Équilibré : pareil, c'est du calcul) : creuser
  9,9 → 8,4 ms par geste ; poser 10,1 → 7,5 ms ; l'image la plus chargée par la chute 11 → 8 ms ; herbe refaite en
  posant 11,7 → 1,4 ms pour 8 gestes. Creuser ½ bloc en Survie (sans fenêtre, processeur seul) : 40 → 28 ms par geste,
  61 → 32 ms au plus.
- **Moins que prévu, et pourquoi** : le tableau espérait 8 ms par geste, on en gagne 1,5 à 2,5. Les 6 à 7 ms qui
  restent ne sont pas des calculs en double : un geste refait en moyenne 3 zones entières (celle du point et les
  voisines qui le lisent pour leurs bords et leurs ombres), à 3 à 5 ms chacune. Y gagner, c'est l'idée S9 (ne refaire
  que le morceau touché), non choisie pour l'instant : notée dans docs/idees/optimisation.md.
- **Partie annulée** (sans gain mesuré, comme convenu) : ne calculer le sol de la graine que pour un point jamais
  changé (2,2 → 0,45 µs par lecture, mais rien de mesurable sur un geste ni sur la chute) : code retiré. Non fait :
  les cailloux d'une colonne refaits à chaque geste (0,6 ms).
- Non mesuré : qualité Équilibré sur la Radeon, Web (même code).

Tests réussis : surface_job, geste_terrain (nouveau), smooth_terrain, terrain_visuals, gravite, cliff_fall, workers,
world_consistency, zones, world_save, lawn_ring, breaking, rock_place, pierre_sur_pierre, mesure, optimisation,
perf_guard, menu_style, prototype, history_resume, licences.
À tester : creuser et poser de la terre, du sable et de la pierre (Créatif et Survie : le tas derrière soi) ; creuser
profond au même endroit ; laisser la terre retomber ; reboucher un trou : le sol, ses ombres dans les creux et l'herbe
autour doivent être exactement comme avant, sans trou ni couture au bord des zones.

## 0.0.8.92 — Couper un arbre sans à-coup
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 (sans sacrifice) : idée S2 (#303).
- **Le morceau coupé se pose sans figer le jeu.** Avant, la pose tenait dans une seule image de 136 à 151 ms. Le sol
  sous l'arbre n'est plus mesuré partout d'avance (300 à 1 200 rayons par grille, 2 à 4 grilles par pose) : chaque
  hauteur est mesurée seulement quand elle sert (un arbre lourd ne regarde le sol que sous son tronc). La ligne d'appui
  est trouvée sans comparer toutes les lignes à tous les points. Les branches pliées dans le sol : même calcul, écrit
  sur place, et un point bien au-dessus du sol n'est plus calculé ; le modèle de loin d'un morceau coupé (toujours
  caché) n'est plus plié.
- **La coupe elle-même est plus légère** : le morceau est fabriqué par blocs (ses triangles et ses points qui se
  suivent sont recopiés d'un coup), le partage des triangles entre morceaux fait un appel de moins par triangle.
- **Recouper un tronc couché** : les bois du bout coupé étaient mesurés et fabriqués juste pour être comptés, puis
  jetés (25 à 45 ms la première fois pour chaque modèle d'arbre) : ils sont seulement comptés.
- **Rien ne change, prouvé** : tools/empreinte_poses.gd (nouveau) refait 98 gestes (abattre, couper en hauteur,
  recouper, casser des branches ; 4 espèces, 3 tailles, 3 endroits) et compare la place de chaque morceau, les points
  de son modèle plié, sa collision, ses fruits, ce qui est enregistré et le bois au sol : identiques au point près ;
  les 541 modèles de tools/empreinte_modeles.gd aussi (normales comprises).
- **Gain mesuré** (Radeon 610M, Performance) : la coupe 22 → 14 ms ; l'image la plus longue après la coupe 136 → 27 ms,
  plus aucune image de plus de 33 ms (3 avant) ; poser le morceau 93 → 7 ms, plier ses branches 35 → 7 ms. Carte
  rapide (Équilibré) : la coupe 22 → 15 ms, l'image la plus longue 151 → 18 ms. Première recoupe d'un tronc couché
  (sans fenêtre, processeur seul) : pin 100 → 23 ms, tilleul 90 → 21 ms, pommier 86 → 17 ms ; les recoupes suivantes
  gagnent moins (les 25 à 45 ms du comptage ne se payaient que la première fois par modèle d'arbre).
- Non mesuré : qualité Équilibré sur la Radeon, Web (même code : le gain est du calcul, pas de l'affichage).

Tests réussis : tree_stress (nouvelles gardes : même ligne d'appui que la recherche complète, grille du sol qui ne
mesure rien d'avance, bois comptés = bois donnés), bois, feuilles, gravite, cliff_fall, tree_fall, trees,
modeles_gardes, web_speed, mesure, optimisation, perf_guard, nourriture_bois, sticks, feu, menu_style, prototype,
history_resume, licences.
À tester : couper un arbre en hauteur et regarder le haut tomber (plus d'arrêt quand il touche le sol) ; abattre un
arbre depuis le pied ; recouper le tronc couché plusieurs fois ; casser des branches (R : feuilles puis bois) : tout
doit se poser exactement comme avant.

## 0.0.8.91 — Moins d'à-coups sur un PC bon marché
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 (sans sacrifice) : idée S1 (#302).
- **Le jeu ne relit plus ses modèles dans la carte graphique.** Chaque relecture faisait attendre une image entière (25 à
  60 ms sur une Radeon 610M, 1 ms sur une carte rapide). Les points sont gardés en mémoire (scripts/mesh_arrays.gd) :
  arbres (au chargement), morceaux coupés et pliés dans le sol, rochers (forme de collision), outils (un outil neuf
  faisait 5 relectures, à chaque tour de ficelle), têtes de pierre, feu, torches, armes, icônes faites d'une autre image.
- **Mêmes formes, prouvé** : empreinte de 541 modèles avant et après (tools/empreinte_modeles.gd) : points, triangles,
  images et couleurs identiques ; formes de collision des 49 rochers identiques. Les normales (éclairage) ne passent plus
  par l'arrondi de la carte graphique : écart au plus 0,0002, invisible.
- **Gain mesuré** (Radeon 610M, Performance) : rochers à l'ouverture d'un monde 279 → 52 ms ; premier rocher d'une forme
  en marchant 26 → 4 ms (plus aucun à-coup de plus de 20 ms) ; couper un arbre 55 → 22 ms (le reste coupé 33 → 8 ms, les
  appuis 16 → 2 ms). La pose du morceau au sol (91 ms) ne change pas : c'est le lot suivant (S2, #303).
- **Coût** : environ 35 Mo de mémoire en plus (le jeu reste sous 2 Go).

Tests réussis : modeles_gardes (nouveau), tree_fall, bois, feuilles, gravite, tree_stress, trees, armes, feu, modeles_feu,
crafting, fibers, inventory, carte, plants, smooth_terrain, sons, health, return_orb, hands_eat, nourriture_bois,
plantes_inventaire, fixes_089, web_speed, optimisation, mesure, menu_style, prototype, history_resume, licences.
À tester : couper un arbre et une branche, recouper un tronc couché (rien ne doit avoir changé, moins d'à-coup sur la
Radeon) ; marcher vers des rochers ; ficeler une hache (O + F) ; allumer une torche ; ouvrir l'inventaire.

## 0.0.8.90 — Sol plus léger pour la carte graphique
Publiée. Génération inchangée (version 34). Chantier d'optimisation, temps 2 (sans sacrifice) : idée G1 (#301) du tableau
docs/idees/optimisation.md ; le temps 1 (outil de mesure et tableau, #300) est dans cette version aussi.
- **Sol** (shaders/terrain_surface.gdshader) : on ne calcule plus ce qui ne se voit pas : la terre sous une herbe entière,
  l'herbe sur la terre nue, la terre et l'herbe sous une couche qui les cache entièrement (sable, argile, boue, gravier,
  neige, minerais, aiguilles de pin), les taches de Roche-mère ailleurs que sur elle, le relief fin en qualité Performance.
- **Même image, prouvé** : le sol seul capturé avant et après aux 4 endroits de mesure et devant un tas de chaque matière,
  en Équilibré et en Performance : 10 images identiques au point près (2 millions de points chacune). Rendu du Web : au
  plus 23 points sur 2 millions changent d'un niveau sur 255 (arrondi du calcul, invisible).
- **Gain mesuré** (Radeon 610M, 1920 × 1080, en marchant) : Équilibré de 21,0 à 24,7 images par seconde (carte graphique :
  46,7 → 39,5 ms par image), Performance de 42,0 à 46,3 (22,9 → 20,7 ms). À l'arrêt, en Équilibré : départ − 8,9 ms,
  forêt − 8,8, lac − 13,5, rivière − 1,9 ; en Performance : départ − 4, forêt − 2, lac − 2 à − 4, rivière 0. Carte rapide : déjà 60 images par seconde, rien ne change.
- **Outils** : `.\tools\mesurer.ps1` (une mesure de tout le jeu, rejouable ; résultats dans docs/mesures/), son étape
  `-Etapes preuve` et tools/compare_images.gd (comparer deux séries d'images point par point).

Tests réussis : optimisation, mesure, perf_guard, quality, web_fixes, menu_style, menu, prototype, history_resume,
smooth_terrain, terrain_visuals, licences ; tous les tests sur GitHub ([tests]).
À tester : rien ne doit avoir changé à l'œil (herbe, terre creusée, sable, gravier, neige, pierre) ; sur la Radeon, le
compteur d'images par seconde en marchant.

## 0.0.8.89 — Se faire mal : sons et recul
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (#291 ortie, #292 sons). Dernière version de la série 0.0.8.
- **Se faire mal** : un petit son doux, sans cri (un sac de toile qui tombe) ; l'ortie : une piqûre (récolter, arracher, marcher dedans, tresser ses fibres).
- **Recul** : 30 cm à l'opposé de l'ortie, 60 cm dans le sens d'un arbre ou d'une branche qui tombe ; une chute : aucun. Jamais vers un vide de plus de 80 cm ni à travers le terrain.
- **Outil qui casse** (manche de brindilles qui craque) et **sac en filet qui se déchire** (tissu) : de vrais sons au lieu du choc de tout coup.
- Sons : 14 clips (80 Ko), cinq enregistrements CC0 de Joseph Sardin (BigSoundBank) : n° 576, 629, 1299, 1300, 13 (assets/sounds/CREDITS.txt). Les crédits des sons des armes (0.0.8.86) sont aussi dans le README et l'écran Licences.

Tests réussis : health, sons, fibers, plants, death, return_orb, fixes_089, crafting, licences, menu_style, prototype, history_resume ; tous les tests sur GitHub ([tests]).
À tester : écouter les sons (la piqûre, se faire mal, outil et sac qui cassent) ; le recul dans les orties et sous un arbre.

## 0.0.8.88 — Heure normale et Créatif serré
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (#297 heure, #298 inventaire du Créatif).
- **Heure** : la ligne « normalement : xhxx, jour x » est toujours sous l'heure, même quand le temps tourne (elle donne alors la même heure) ; les coordonnées restent dessous.
- **Inventaire du Créatif** (onglet Inventaire, 5 lignes) : 19 px entre deux lignes au lieu de 51 (÷ 2,7) ; le nom sous la case tient sur une ligne (raccourci par « … »), en entier au survol. Les 5 lignes se voient sans défiler.

Tests réussis : jour_nuit, carte, inventory, inventory_more, layout_lines, plantes_inventaire, menu_style, prototype, history_resume, licences. Capture de l'inventaire du Créatif.
À tester : l'heure en jouant (avec et sans « Toujours le jour ») ; l'inventaire du Créatif avec beaucoup d'objets, en grand écran.

## 0.0.8.87 — Homme et Femme refaits, sac bien plus grand
Publiée. Génération inchangée (version 34). Corrections signalées par l'utilisateur (#295 personnages, #296 sac).
- **Homme et Femme** : refaits dans Blender (sources_blender/personnages/adultes.py, à partir des 14 ans : 1,80 m et 1,72 m, tête un peu plus petite, épaules plus larges), avec le même squelette que les enfants. Avant, c'étaient des volumes simples sans squelette : rien ne tenait dans leurs mains (épieu, gourdin, torche invisibles) et leurs bras ne bougeaient pas. Maintenant ils tiennent les objets, frappent et font les gestes ; leur corps de la première personne aussi. Menu Personnage : en 3D, comme les enfants.
- **Sac en filet** 1,4 fois plus grand (42 cm de haut), porté comme posé au sol ; sur le dos, il suit la taille du personnage (plus petit pour les 9 ans, pour ne pas traîner).
- **Outil rangé dans le sac** (pioche, hache) : debout, à 75 % de sa taille, la tête qui dépasse (avant : couché vers l'arrière, il sortait du sac et semblait toucher le sol).
- Accueil : l'Homme et la Femme courent dans la vitrine.

Tests réussis : armes, squelette (Homme et Femme : 19 os, un objet tenu dans chaque main), character, body, bras, sac, barre_sacs, mains, views, animations, eye_height, character_voices, world_save, menu, menu_style, prototype, history_resume, licences. Captures du vrai jeu (tools/capture_porte.gd, avec la sauvegarde T68) : Homme, Femme, garçon de 9 ans, de dos et de face.
À tester : jouer avec l'Homme et la Femme (F4) : tenir l'épieu, le gourdin, une torche dans chaque main, frapper, fabriquer ; la pioche et la hache dans le sac ; poser un sac au sol et le reprendre.

## 0.0.8.86 — Fabrication regroupée et sons des armes
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- O + F : 11 boutons d'action au lieu de 15. « Tailler » propose, en haut : Éclat, Tête de hache, Tête de pioche, Épieu, Gourdin (l'outil suit : un caillou pour la pierre, un éclat pour le bois). « Assembler » propose : Hache ou pioche, Torche, Archet à feu. Chaque choix a son image sous son nom. « Monter un feu » reste un bouton à part.
- Les armes ont de vrais sons, enregistrés (BigSoundBank, CC0, notés dans assets/sounds/CREDITS.txt) : le souffle d'un bâton (estoc, coup de gourdin), l'épieu lancé, la pointe qui se plante, le bois qui claque sur la pierre. Avant : des sons fabriqués par le jeu.
- Carnet de route : les touches disent « O + F → Tailler → Épieu », « O + F → Assembler → Torche »…

Tests réussis : crafting (76 vérifications), sons (44), armes, carnet, feu, inventory, fibers, tools, recuperer, prototype, history_resume, licences.
À tester : choisir épieu, gourdin, torche, archet dans O + F ; écouter les nouveaux sons (coup, lancer, planté, pierre).

## 0.0.8.85 — Armes visibles et jour figé
Publiée. Génération inchangée (version 34). Corrections signalées par l'utilisateur.
- Vue de dos (F4) : l'épieu et le gourdin tenus se voient, penchés vers l'extérieur du corps (avant : droits devant le corps, cachés par lui). L'épieu est tenu au tiers, le gourdin par sa poignée.
- Un outil rangé dans le sac (pioche, hache) y est debout, la tête qui dépasse en haut (avant : il pendait sous le sac, devant le genou).
- Créatif : clic droit sur un objet du catalogue : il en ajoute UN à l'inventaire, sur une pile pareille (avant : une nouvelle pile de 99 à chaque clic).
- L'heure montre aussi le jour : « 12h10, jour 3 ». « Toujours le jour » : en dessous, l'heure et le jour qu'il serait si le temps avait tourné (« normalement : 16h45, jour 10 ») ; quand le temps repart, il reprend à cette heure-là. Enregistré avec le monde.

Tests réussis : armes (39 vérifications), inventory, jour_nuit, carte, barre_sacs, body, mains, sac, hands_eat, prototype, history_resume, licences ; tous les tests sur GitHub ([tests]).
À tester : épieu et gourdin en main en F4 (chaque main), pioche dans le sac ; « Toujours le jour » puis le remettre (l'heure reprend).

## 0.0.8.84 — Lancer l'épieu
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- L'épieu en main (mode Poser) : clic droit maintenu, le bras prend son élan (l'anneau montre la force, pleine en 1 s) ; relâché, l'épieu part (8 à 22 m/s) et retombe avec la gravité, pointe devant. Un clic court le pose, comme avant.
- Il se plante, penché comme il est arrivé, dans la terre, le sable, l'herbe ou un tronc debout ; sur la pierre, un rocher, ou s'il arrive trop à plat ou trop lentement, il tombe et reste couché. Un épieu planté dans un arbre coupé ou tombé tombe aussi. On le reprend avec R ; il est enregistré avec le monde.
- Chaque lancer l'use d'un usage en Survie (30, 60 durci au feu) ; usé, sa pointe casse : il reste une branche. Sons : le lancer, la pointe qui se plante, le choc sur la pierre. Carnet de route : « Lancer l'épieu ».

Tests réussis : armes (37 vérifications), carnet, crafting, feu, inventory, inventory_more, gravite, world_save, sticks, tree_fall, recuperer, animations, views, mains, menu, prototype, history_resume, licences.
À tester : lancer à pleine force et à petite force, dans la terre, un tronc, sur la pierre ; le reprendre avec R.

## 0.0.8.83 — Épieu et gourdin
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (premières armes, de la préhistoire).
- O + F → « Tailler un épieu » : une branche droite (2 à 4,5 cm, 1,2 à 2,5 m) et un éclat tranchant, clic gauche maintenu 4 s (l'éclat perd 2 usages). O + F → « Faire un gourdin » : une branche épaisse ou une petite bûche (4 à 10 cm, 40 cm à 1 m) et un éclat, 3 s (1 usage) : la poignée est écorcée.
- Durcir au feu : l'épieu en main, viser un feu de camp allumé, clic droit maintenu 5 s : la pointe noircit, il dure deux fois plus.
- En main : l'épieu pointe devant, le gourdin dressé ; clic gauche : un coup d'estoc ou un grand coup par-dessus l'épaule, avec son souffle, un coup à la fois. Il ne casse ni ne creuse rien (pas encore de dégâts : les entités viendront plus tard).
- Modèles et images faits dans Blender (sources_blender/armes) ; Créatif (Outils : épieu, épieu durci, gourdin) ; carnet de route : Épieu, Durcir au feu, Gourdin.

Tests réussis : armes (nouveau, 25 vérifications), crafting, inventory, carnet, feu, inventory_more, fibers, recuperer, animations, views, mains, bras, squelette, tools, sticks, bois, sons, hands_eat, menu, prototype, history_resume, licences.
À tester : tenir et frapper avec l'épieu et le gourdin (vue 1re personne et F4), durcir un épieu au feu.

## 0.0.8.82 — Objets récupérés : la case en main d'abord
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- Ce qu'on ramasse ou récolte va d'abord dans la case choisie de la barre (molette) ; la case choisie avec S + E ne sert que si celle-ci ne le prend pas (autre chose, pleine, trop lourd). Avant : la case S + E passait en premier.
- Pendant S + E (puis la molette), une case avec une croix apparaît tout à gauche de la barre : « automatique » (oublier le choix), entourée en turquoise quand c'est le choix.
- Automatique, ou case S + E pleine : ça va tout seul dans une place libre, n'importe où (poches, sac ; en Créatif la barre puis l'inventaire). Avant : refusé (« case choisie occupée ») si la barre avait encore une case vide. Si rien ne le prend, la vraie raison est dite (trop lourd, trop encombrant, plein).

Tests réussis : recuperer, inventory, barre_sacs, mains, sac, inventory_more, fibers, bois, feuilles, feu, nourriture_bois, plantes_inventaire, tree_fall, crafting, carnet, prototype, history_resume, licences.
À tester : S + E puis la molette (la croix à gauche, sur PC et Web) ; ramasser avec une main vide puis une main prise, avec et sans case S + E.

## 0.0.8.81 — Éclats usés en récoltant
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- En Survie, récolter une plante ou une liane avec un éclat en main l'use d'un usage (avant : il ne s'usait qu'en fabrication). Dans une pile d'éclats, le plus usé s'use d'abord ; usé, il disparaît avec un message. Pas d'usure pour l'herbe du sol ni en Créatif. Le carnet le dit.

Tests réussis : fibers (37 vérifications), carnet, plants, prototype, history_resume, licences.
À tester : récolter des fibres avec un éclat et regarder sa barre d'usure descendre.

## 0.0.8.80 — Nuit noire, sons des feuilles et de la récolte
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Nuit plus noire** : par nouvelle lune, le ciel est noir et rien n'éclaire (avant : un peu de lumière et un ciel bleu sombre). Seule la lune éclaire, selon sa phase : très peu en croissant, un peu aux quartiers, bien à la pleine lune (un peu plus qu'avant), le ciel alors bleu nuit. Ombres de la lune seulement autour de la pleine lune. Rendu Web : la lumière de la lune y est renforcée (mesuré sur captures : il était 5 fois plus sombre que le PC). Le réglage « Luminosité la nuit et sous terre » marche toujours.
- **Feuillage des arbres** : dans la couronne d'un arbre debout, les feuilles froissent quand on bouge (plus vite, plus souvent) ; y tomber ou y sauter : un grand froissement. Un arbre qui tombe : sa couronne s'écrase bien plus fort (avant : trop faible sous le choc).
- **Récolte** (R maintenu, arracher l'herbe et les plantes) : les tiges froissent à chaque petit coup de la main qui tire, puis un arrachement quand ça vient ; une liane : un son plus long.
- 20 sons enregistrés de plus (CC0, Joseph Sardin, BigSoundBank), crédités (assets/sounds/CREDITS.txt, Licences).

Tests réussis : tous les tests sur GitHub ([tests]) ; en local : sons (43 vérifications), jour_nuit (29), licences, fibers, plants, tree_fall, feu, musique, web_fixes, prototype, history_resume.
À tester : une nuit de nouvelle lune et une de pleine lune (PC et Web) ; traverser un arbre en volant, sauter dans un arbre ; faire tomber un arbre ; récolter des fibres, une liane, arracher de l'herbe.

## 0.0.8.79 — Feu plus rapide, nager entre deux eaux, navette et éclats qui s'usent
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Feu** : l'archet à feu allume le feu de camp en 3,5 s en Survie (avant 7 s) ; en Créatif, tout de suite (une torche aussi).
- **Nager entre deux eaux** : la tête bien sous l'eau, on reste à sa profondeur sans rien toucher (avant : on remontait toujours) ; près de la surface, on flotte comme avant. Le regard ne fait monter ou descendre en avançant qu'au-delà de 35° (avant 20°) ; Sauter et Se baisser montent et descendent toujours.
- **Usure de la navette et des éclats** (Survie) : la navette perd un tour à chaque tour de ficelage et se casse après 48 tours ; un éclat tranchant perd un usage à chaque branche fendue, écorce enlevée, fruit épluché ou ficelle tressée avec lui ; usé, il s'émousse (il ne coupe plus). Silex 40 usages, calcaire 20. « Usure » en haut des détails et barre sur l'image, comme la hache et la pioche ; rien ne s'use en Créatif. Le carnet le dit.
- **Grottes** : l'écho ne s'entend plus dans les menus (il est sur les bruits du jeu, plus sur tout le son).

Tests réussis : reequilibrage (18 vérifications), swim (16), sons, nourriture_bois, crafting, carnet, inventory_more, feu, fiche_outil, tools, licences, prototype, history_resume.
À tester : allumer un feu en Créatif et en Survie ; plonger puis s'arrêter sous l'eau ; ficeler 6 outils avec la même navette ; fendre et écorcer jusqu'à émousser un éclat ; ouvrir un menu dans une grotte.

## 0.0.8.78 — Trop lourd, dit précisément
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- Quand un objet est trop lourd pour une case, le message dit son poids, ce qui est de trop et ce que porte l'endroit, avec ce qu'il porte déjà : « Trop lourd (caillou, 5,000 kg) : 1,000 kg de trop. Ce sac porte 5,000 kg au plus (déjà 1,000 kg). » Pareil pour les mains (5 kg à deux, plus lourd : à couper), une seule main (2,5 kg, l'autre étant prise) et les poches (1 kg).
- Dans l'inventaire (O + I, poser ou échanger) et en ramassant (R, clic de la molette) : plus lourd que les deux mains, c'est la règle des mains qui est dite.

Tests réussis : reequilibrage (10 vérifications), sac, barre_sacs, inventory, mains, crafting, crouch, licences, prototype, history_resume.
À tester : glisser un objet lourd sur une case du sac, des mains, des poches ; ramasser une grosse bûche.

## 0.0.8.77 — Sons de la nage et des grottes
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Nager** : une brasse à chaque mouvement (plus souvent en nageant vite). La tête passe sous l'eau : un « bloup » ; elle ressort : une petite éclaboussure. En sortant de l'eau, elle ruisselle.
- **Sous l'eau** : les bruits (effets, ambiance) sont étouffés, la musique et les menus restent nets (choix de l'utilisateur) ; un grondement sourd tout autour et des bulles de temps en temps.
- **Grottes** : de vraies gouttes enregistrées (avant : fabriquées par le jeu) et un souffle sourd tout autour qui monte plus on est enfermé, très bas sous la musique « grotte » (choix de l'utilisateur). L'écho reste.
- **Mains** (« pas parfaitement faites », noté le 25.11) : le caillou tenu repose dans le creux de la main, les doigts autour (avant : centré sur la paume, sa moitié traversait la main et la cachait) ; un caillou allongé ne dépasse plus 15 cm. Image de la main (barre du bas, inventaire) : le pouce monte en biais, au lieu de sortir presque à l'horizontale au ras du poignet (refaite dans Blender).
- **Sons** : 25 fichiers de plus, en CC0 (BigSoundBank ; OpenGameArt : rubberduck, BMacZero) ; crédits dans assets/sounds/CREDITS.txt, README « Cadre juridique » et Paramètres → Licences. Pas de respiration (ce serait une voix de personnage).

Tests réussis : sons (39 vérifications), mains, bras, animations, crafting, smooth_terrain, nourriture_bois, licences, prototype, history_resume.
À tester (à l'oreille, en jouant) : volume des brasses et du fond sous l'eau, l'étouffement, le fond de grotte avec et sans musique. Mains : dire si le « petit problème » noté était bien celui-là (sinon, me montrer ce qui cloche).

Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- **Poser, ramasser** : le son vient au moment où la main touche (geste « poser » ou « ramasser »), selon l'objet : pierre (cailloux, éclats, têtes, outils en pierre), bois (branches, bâtons, torche, archet), fibres et feuilles (bruissement discret), le reste (fruits…) un petit choc sourd. Poser du terrain aussi est calé sur le geste. Cueillir un fruit : la main cueille, les feuilles bruissent.
- **Manger** : chaque bouchée croque. **Prendre, ranger** : un petit frottement quand la main arrive à la poche ou au sac.
- **Fabrication (O + F)** : chaque moment noté a son son, entendu tout près : tailler (choc de pierre, fabriqué par le jeu), fendre (petits coups de bois), écorcer (raclement), décortiquer (coque qui casse), ficeler, refaire le lien et nouer (corde serrée), tresser et détresser (frottement de fibres), assembler, torche, archet, feu et défaire (petit choc de bois). L'ancien « toc » de la taille est remplacé.
- **Sons** : 26 fichiers de plus, tous en CC0 (BigSoundBank, Kenney) ; crédits dans assets/sounds/CREDITS.txt, README « Cadre juridique » et Paramètres → Licences.

Tests réussis : sons (35 vérifications), crafting, animations, licences, prototype, history_resume, carnet, mains.
À tester (à l'oreille) : volume de chaque son par rapport aux autres, surtout croquer, ranger et les sons de fabrication ; le moment du son par rapport au geste.

## 0.0.8.75 — Gestes de fabrication
Publiée, avec tous les tests sur GitHub. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Règle** : ce qu'on fabrique est dans la **main gauche**, et une fois fait il y reste montré (la main le lève un instant) jusqu'au choix suivant.
- **Tailler** : la **pierre passe dans la main gauche**, le percuteur dans la droite (avant : l'inverse). Le percuteur part de haut, frappe, les éclats sautent au moment du choc, la main gauche encaisse ; il reste levé entre deux clics.
- **Fendre** : l'éclat se lève et s'abat à petits coups sur le bout de la branche, un peu plus enfoncé à chaque fois.
- **Écorcer, éplucher** : son propre geste : l'éclat se pose loin sur le bois puis tire vers soi. **Décortiquer** une noisette : le caillou frappe la coque dans la paume.
- **Ficeler, refaire le lien** : la main droite tourne vraiment autour du haut du manche et serre d'un petit coup à la fin de chaque tour.
- **Tresser** : la main droite roule d'avant en arrière. **Nouer** : les mains se rejoignent, puis tirent chacune de son côté pour serrer. **Détresser** : la main droite pince et tire le brin.
- **Assembler, torche, archet, feu, défaire** : la main droite vient sur ce que tient la gauche, puis l'objet fait apparaît dans la main gauche.
- **Pour les sons** : chaque geste annonce son moment (le choc, le tour serré, le nœud tiré…), aussi **prendre et ranger** (la main arrive à la poche ou au sac). Le corps (pour les autres joueurs, plus tard) a les mêmes gestes, faits dans Blender.

Tests réussis : crafting (72 vérifications), animations (60), tools, fibers, sac, feu, fiche_outil, bras, mains, carnet, sons, prototype, history_resume, licences ; puis tous les tests sur GitHub.
À tester (en jouant, O + F) : chaque action, surtout Tailler (pierre à gauche), Ficeler (la main doit tourner autour de la tête de l'outil) et Écorcer ; l'objet fait doit se voir dans la main gauche.
Limites connues : le sac en filet n'a pas de modèle tenu en main (main gauche vide une fois noué) ; les mains restent paume vers le haut (pas de rotation du poignet).

## 0.0.8.74 — Gestes de la main
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (les gestes avant leurs sons).
- **Poser** (clic droit) : un vrai geste : la main ramène l'objet, se tend devant et vers le bas, s'ouvre en touchant, puis revient. Clic maintenu : elle se relève et repose au rythme du jeu.
- **Ramasser** : la main ouverte descend, se ferme sur l'objet, revient. Vu de dos ou de face (F4), le personnage **s'accroupit** et sa main va jusqu'au sol.
- **Manger** : vu de dos ou de face, la main **reste à la bouche** tant qu'on mange et la tête mâche (avant : le bras retombait après une demi-seconde). Chaque bouchée est notée.
- **Le corps vise ce qu'on casse** (F4) : pendant un coup (hache, pioche, mains, poser, ramasser), le buste et les bras se penchent vers ce qu'on regarde, au sol comme en hauteur ; en visant haut, les jambes restent droites. **La tête suit le regard.**
- **Pour les sons** : le moment exact où la main touche (poser, ramasser) et chaque bouchée sont annoncés, comme l'impact des coups ; leurs sons viendront avec les gestes de fabrication.
- Les animations se font toujours dans Blender (sources_blender/personnages/animer_personnages.py) ; le même script tourne aussi sans Blender (travail depuis le cloud) et donne les mêmes animations.

Tests réussis : animations (55 vérifications), bras, mains, squelette, sac, health, inventory, sons, prototype, history_resume, licences.
À tester (en jouant) : poser et ramasser à la première personne (la main doit sembler toucher) ; en vue F4 : ramasser un caillou au sol, cueillir une pomme en hauteur, manger, donner un coup de pioche vers le sol puis vers un mur.
Pas encore fait : prendre et ranger dans une poche ou le sac (gestes gardés tels quels) ; gestes de fabrication (version suivante).

## 0.0.8.73 — Deuxième musique du jour
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- **Un deuxième morceau pour le jour** (2 min 54), fourni par l'utilisateur : il joue en alternance avec la harpe, un morceau puis l'autre, toujours avec une à deux minutes de silence entre deux.
- **Plusieurs morceaux par moment** : il suffit d'ajouter assets/sounds/musique/<moment>_2.ogg, _3.ogg… (accueil, jour, nuit, grotte) : ils se relaient.
- **Origine** : généré par l'utilisateur avec l'outil de musique de DeepAI ; ce n'est pas du CC0. Les conditions de DeepAI (version du 19.09.2025) donnent la propriété et l'usage, même commercial, à celui qui génère, sans crédit exigé, mais sans garantie. Noté dans assets/sounds/CREDITS.txt, README « Cadre juridique » et Paramètres → Licences.
- **Poids** : plus de limite de 4 Mo pour la musique (ce n'était qu'une estimation) ; 6 Mo en tout maintenant.

Tests réussis : musique (23 vérifications), licences, sons, menu_style, prototype, history_resume.
À tester (à l'oreille) : en partie, de jour, le nouveau morceau arrive au deuxième tour de musique (après la harpe et un silence).

## 0.0.8.72 — Sons de l'inventaire et du carnet
Publiée, avec tous les tests sur GitHub. Génération inchangée (version 34). Demande de l'utilisateur (dernier des quatre lots de sons).
- **Inventaire** (O + I) : un froissement quand il s'ouvre et se ferme ; un son quand on prend un objet, quand on le pose dans une case, quand on le jette ; un **refus discret** (petite note grave) quand une case ne convient pas ou qu'un objet ne rentre pas. La fabrication (O + F) s'ouvre et se ferme avec le même froissement.
- **Carnet de route** (O + C) : le livre qui s'ouvre, se ferme, et la page qui tourne quand on choisit une autre case.
- **Barre d'objets** : un tout petit tic quand on change de case (molette, touches 1 à 0) ; le refus quand la case n'existe pas en Survie.
- **Volume** : ces sons suivent « Volume des menus » (Paramètres → Son), pas « Effets » ; ils n'ont pas de position et jouent aussi pendant la pause.
- **D'où viennent les sons** : 18 fichiers de plus, en CC0 : « RPG sounds » de Kenney (pris sur OpenGameArt). Le refus et le tic sont fabriqués par le jeu. Les effets font maintenant 131 fichiers et 1,1 Mo. Détails : assets/sounds/CREDITS.txt.
- Les sons des gestes (ramasser au sol, manger, fabriquer) viendront avec leurs animations.

Tests réussis : tous sur GitHub ([tests]) ; en local : sons (29 vérifications), licences, musique, inventory, inventory_more, carnet, crafting, barre_sacs, menu_style, interface_info, prototype, history_resume.
À tester (à l'oreille) : ouvrir et fermer l'inventaire, prendre et poser des objets, poser dans une case qui refuse, le carnet, la molette sur la barre ; régler « Volume des menus ».

## 0.0.8.71 — Musique
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (troisième de quatre lots de sons ; restent les menus et l'inventaire).
- **Quatre morceaux calmes et acoustiques** : l'accueil (guitare), le jour (harpe), la nuit (flûte et cordes), les grottes (piano et guitare).
- **À l'accueil et dans les menus** : en boucle. **En partie** (choix de l'utilisateur) : un morceau joue, puis une à deux minutes sans musique (on entend le monde), puis il reprend ; le premier arrive quelques secondes après l'entrée dans le monde.
- **Quand le moment change** (le jour tombe, on entre dans une grotte ou on en sort) : le morceau en cours s'éteint en douceur (3 s), celui du moment arrive peu après. Le moment doit durer 5 s pour compter (passer sous un surplomb ne change rien). La musique continue pendant la pause.
- **Volume de la musique** : Paramètres → Son (0 = muet), ajouté en 0.0.8.69.
- **D'où vient la musique** : OpenGameArt, **tout en CC0** : « A Small Fire Will Do (Calming Loop) » (Trex0n), « Meadow Thoughts » (Écrivain), « Forest Whisper Theme » (Cleyton Kauffman), « Lonely Echoes » (Tsorthan Grove). Convertis en OGG (environ 80 kbit/s) : 3,8 Mo en tout, chargés seulement quand ils jouent. Détails : assets/sounds/CREDITS.txt, Paramètres → Licences.

Tests réussis : musique (nouveau, 21 vérifications), licences, sons, menu_style, menu_sounds, settings_files, jour_nuit, prototype, history_resume.
À tester (à l'oreille) : la musique de l'accueil et sa boucle, l'entrée en partie, la tombée de la nuit, une grotte, le silence entre deux morceaux, le volume de la musique ; le Web (la musique démarre après le premier clic).

## 0.0.8.70 — Sons du jeu, deuxième lot
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (deuxième de quatre lots ; suivront la musique, puis les menus et l'inventaire).
- **Arbres** : l'arbre abattu craque en partant, puis s'écrase avec ses feuilles (plus fort pour un grand arbre) ; un morceau coupé craque et tombe ; tronc ou branche qui touche le sol ; feuilles qui bruissent quand on défeuille.
- **Feu** : le feu de camp qui prend, le bois qu'on y jette, le feu ou la torche qui s'éteint (posés ou portés).
- **Sons en boucle** (volume « Ambiance ») : les feux de camp et les torches allumés les plus proches crépitent, aussi la torche portée ; la rivière la plus proche coule (jusqu'à environ 30 m) ; le lac clapote quand on est au bord ou dedans. Chaque boucle monte et s'éteint en douceur ; trois sources au plus par sorte.
- **D'où viennent les sons** : 27 fichiers de plus, **tous en CC0** : « Tree Creaking » et « tree chop fall thud » (OpenGameArt), « Impact Sounds » (Kenney), et neuf enregistrements de Joseph Sardin (BigSoundBank). 113 fichiers et 970 Ko en tout. Détails : assets/sounds/CREDITS.txt.
- Pas encore : nager, sons sous l'eau, ambiance propre aux grottes (les gouttes et l'écho de la 0.0.8.65 restent).

Tests réussis : sons (25 vérifications), licences, tree_fall, feu, bois, trees, feuilles, jour_nuit, animations, inventory, prototype, history_resume.
À tester (à l'oreille) : abattre un arbre, défeuiller, allumer et nourrir un feu, attendre qu'une torche s'éteigne, s'approcher d'un feu, d'une rivière, d'un lac ; régler le volume « Ambiance ».

## 0.0.8.69 — Sons du jeu, premier lot
Publiée. Génération inchangée (version 34). Demande de l'utilisateur : des sons pour tout le jeu (premier de quatre lots ; suivront arbres, feu et eau ; menus et inventaire ; musique).
- **Pas** : un son à chaque pied posé, au rythme des jambes, selon le sol : herbe, terre, sable, pierre, neige, gravier, aiguilles des pinèdes, eau peu profonde ; sur un rocher : pierre. Plus fort en courant.
- **Saut, atterrissage** : petit souffle au saut ; choc sourd à l'arrivée, plus fort de plus haut (rien pour une petite marche) ; plouf dans l'eau.
- **Terrain** : creuser, casser ou poser s'entend selon la matière (terre, sable, gravier, neige, pierre). Un coup donné d'un clic s'entend au moment où l'outil touche.
- **Coups de hache et de pioche** : joués au moment exact de l'impact du geste (0.0.8.67) : hache dans le bois, bois cassé à la main, pioche dans la pierre, main qui frappe la pierre ou gratte la terre.
- **Trois volumes de plus** (Paramètres → Son) : musique, effets, ambiance (0 = muet) ; les volumes des menus et des personnages restent. Le choc de pioche et les gouttes des grottes suivent maintenant « effets » et « ambiance ».
- **D'où viennent les sons** : 86 clips courts (mono, OGG, 517 Ko en tout) découpés dans des enregistrements **tous en CC0** : « Impact Sounds » (Kenney), « Fantozzi's Footsteps » (Fantozzi, OpenGameArt) et douze prises de Joseph Sardin (BigSoundBank). Détails, liens et modifications : assets/sounds/CREDITS.txt, README « Cadre juridique », Paramètres → Licences. Six sons sans bon fichier libre sont fabriqués par le jeu : saut, creuser le sable, le gravier et la neige, poser le sable, gratter la terre.
- Léger : chaque son a 3 à 6 variantes tirées au hasard, 10 voix au plus à la fois, fichiers chargés au premier usage.

Tests réussis : sons (nouveau, 19 vérifications), licences, animations, settings_files, menu_style, menu_sounds, inventory, smooth_terrain, tree_fall, health, bras, mains, squelette, jour_nuit, prototype, history_resume.
À tester (à l'oreille) : marcher sur chaque sol, sauter et tomber, creuser et poser chaque matière, abattre un arbre à la hache, creuser à la pioche ; les trois nouveaux volumes ; le Web (premier son joué).

## 0.0.8.68 — Lien des outils refait
Publiée, avec tous les tests sur GitHub. Génération inchangée (version 34). Demande de l'utilisateur : « on ne dirait pas que les ficelles accrochent la pierre au bâton ».
- **La pierre dans la fente** : le haut du manche dépasse au-dessus de la pierre (3,5 cm), et ses deux moitiés fendues passent de chaque côté d'elle. La pierre est donc un peu plus bas sur le manche qu'avant.
- **Un vrai ficelage** (hache et pioche en pierre, ficelle ou liane) : des tours serrés autour du manche juste sous la pierre et juste au-dessus ; des cordes qui font le tour de la pierre en biais et se croisent en X sur chaque face, posées sur ses facettes ; un petit nœud et ses deux bouts sous la pierre, du côté opposé au tranchant. Avant : quelques anneaux et une croix de bandes plates posée sur la pierre.
- **Tour par tour** pendant le ficelage (O + F) : d'abord sous la pierre, puis au-dessus, puis les cordes en X ; un lien de 6 tours ou plus double ses cordes.
- **Images** : l'icône des outils dans l'inventaire (manche qui dépasse, X sur la pierre) ; « Ficeler » et « Refaire le lien » du menu de fabrication refaites dans Blender avec le nouveau modèle.
- Le modèle reste léger (un seul par sorte d'outil, trois surfaces : bois, pierre, lien ; scripts/tool_models.gd).

Tests réussis : tous sur GitHub ([tests]) ; en local : crafting, fixes_089, tools, fiche_outil, carnet, inventory, mains, bras, animations, squelette, sac, menu_style, prototype, history_resume.
À tester : une hache et une pioche au sol et en main (aspect du lien), le ficelage tour par tour (O + F), un lien de liane, les images « Ficeler » et « Refaire le lien ».

## 0.0.8.67 — Coups de hache et de pioche
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur : des gestes plus réalistes et plus lisibles avant d'ajouter les sons (premier de trois lots ; suivront les gestes de la main, puis ceux de la fabrication).
- **De vrais coups** : hache, pioche (en pierre, et celle de fer du Créatif), creuser à la main, casser du bois à la main. Chaque coup a un **élan** (l'outil monte, le buste se tourne ou se cambre), une **frappe** rapide, un **impact** (petit rebond) et un **retour**. Faits dans Blender (sources_blender/personnages/animer_personnages.py), les mêmes à la première personne et sur le corps (vue F4, ombre).
- **À deux mains, seulement pendant le coup** : la main droite vient serrer le manche de la hache ou de la pioche si elle ne porte rien ; sinon le coup se fait d'une main. Casser du bois à mains nues : les deux mains.
- **Abattre, couper, casser, creuser en Survie se comptent en coups** : la durée reste celle d'avant (le dernier coup tombe au même moment), c'est le rythme des coups qui s'adapte. À la hache : un bois de 10 cm ou moins en 1 coup, 20 cm en 2, 40 cm en 4, 80 cm en 14 environ ; à mains nues, 10 cm en 3 coups. L'anneau avance d'un cran à chaque coup ; des éclats volent à chaque impact.
- **Clic maintenu** (creuser en Créatif) : l'outil se relève entre deux coups et attend, prêt ; clic relâché : il revient.
- **Pour les sons** : chaque coup note le moment exact de son impact (« impacts » dans scripts/character_animations.gd) ; le joueur l'annonce au bon moment (signal gesture_impact), le monde aussi (world.gd, _on_strike).
- Pas de secousse de la caméra (choix de l'utilisateur).

Tests réussis : animations (nouveau, 38 vérifications), bras, mains, squelette, tree_fall, smooth_terrain, inventory, tools, bois, trees, fibers, hands_eat, crafting, menu_style, prototype, history_resume. Captures hors écran : tools/capture_coups.gd.
À tester : abattre un petit arbre et un gros à la hache (rythme des coups, anneau), creuser à la main et à la pioche en Survie, creuser en Créatif en maintenant le clic, la vue F4 pendant un coup, la hache avec un objet dans la main droite.

## 0.0.8.66 — Rééquilibrage
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Sac en filet** : 3 cordelettes pour les mailles + 1 cordelette (ou une liane) pour la bretelle : 4 cordelettes, soit 36 fibres (avant 5 cordelettes, 45 fibres). Une rangée de mailles en 0,6 s (avant 0,8 s).
- **Fibres** : une plante donne 2 fibres (20 %), 3 (65 %) ou 4 (15 %) ; avant 1 à 3. Dans un monde déjà commencé, une même plante peut donner un autre nombre qu'avant (le monde ne change pas).
- **Plus rapide** : tresser 2 s (avant 3 s ; 1 s avec un éclat), récolter des fibres 2 s (1 s avec un éclat ; avant 3 s et 1,5 s), fendre 3 s (avant 4 s), écorcer 2 s (avant 3 s), écorce sur un pin 3 s à la hache (avant 4 s), refaire le lien 3 s (avant 4 s), allumer le feu à l'archet 7 s (avant 10 s).
- **Inventaire** : quand un objet ne va pas (ou pas en entier) dans une case, le message le dit (« 5 restent sous la souris : 15 par poche », trop lourd, case du sac sans sac porté, plus de place : posé au sol).

Tests réussis : reequilibrage (nouveau, 6 vérifications), sac, fibers, crafting, inventory, inventory_more, barre_sacs, mains, recuperer, carnet, feu, plantes_inventaire, fixes_089, nourriture_bois, fiche_outil, tools, prototype, history_resume.
À tester : nouer un sac avec 4 cordelettes, récolter des fibres, glisser des objets dans l'inventaire.

## 0.0.8.65 — Nourriture, bois, feu et grottes
Publiée. Génération inchangée (version 34). Demandes et corrections de l'utilisateur (deuxième des deux versions de la liste du 29.11).
- **Écorcer / Éplucher** (O + F, nouvelle image faite dans Blender : moitié bâton, moitié noisette) : une noisette se décortique avec un caillou dans l'autre main (1 s), une pomme s'épluche avec un éclat tranchant (2 s). Nouveaux objets : noisette décortiquée, pomme épluchée, coquilles de noisette, épluchures de pomme (à jeter ou poser) ; dans le carnet (case « Éplucher ») et l'onglet Fruits du Créatif.
- **Manger** : une noisette avec sa coque fait perdre 2 points de vie (on ne croque pas la suivante sans relâcher), décortiquée elle en rend 4 ; une pomme 15, épluchée 20.
- **Bois écorcé en plusieurs fois** : un bâton (moins de 4 cm) 1 fois, une petite bûche 2, une moyenne (10 à 20 cm) 3, une grosse (20 cm et plus) 5 ; le bois reste choisi pour continuer. Son nom dit « en partie écorcé » ou « écorcé », ses détails « Écorce : 2 sur 3 », une barre brune sur sa case. Le bois écorcé avant reste écorcé. L'écorce, le charbon et les coquilles ne comptent plus comme éclats tranchants.
- **Feu** : un bois ajoute selon son poids (1 h pour 500 g ; mort et sec : un quart de plus ; pourri : moins), le charbon 4 h, l'écorce comme avant ; 24 h au plus (avant 12 h) ; « Au feu » dans les détails.
- **Feuilles** : en défeuillant, les tas tombent à côté du bois (au moins 60 cm de sa ligne) ; un clic sur un tas qui cache encore le bois prend le bois d'abord.
- **Torche plantée** : posée (clic droit) sur la terre, l'herbe, le sable (pas la pierre, sol pas trop penché), elle se plante debout et éclaire ; reprise allumée. Une torche allumée éclaire aussi dans la main qui n'est pas choisie.
- **Créatif** : torche et torche forte allumées à part de celles éteintes (image avec une flamme).
- **Grottes** : l'obscurité vient peu à peu (environ 5,5 s), la lumière revient en 2 s ; plus on est enfermé, plus les sons ont d'écho ; des gouttes d'eau tombent de temps en temps (sons faits dans le jeu).

Tests réussis : nourriture_bois (nouveau, 29 vérifications), feu, carnet, crafting, health, hands_eat, inventory, inventory_more, mains, death, jour_nuit, trees, optimisation, barre_sacs, feuilles, fixes_089, bois, sac, prototype, history_resume.
À tester : éplucher une pomme, décortiquer une noisette, écorcer une grosse bûche, planter une torche (aspect), défeuiller une branche, l'écho et les gouttes dans une grotte.

## 0.0.8.64 — Inventaire et fabrication
Publiée. Génération inchangée (version 34). Demandes et corrections de l'utilisateur (première des deux versions de la liste du 29.11).
- **S + H** (dans l'inventaire, la souris sur le 2e sac) : le 2e sac va dans la barre du bas, à la place des poches (ses objets dans les cases 3 à 6, ceux des poches dans sa ligne) ; S + H de nouveau : les poches reviennent. Les règles suivent (poids, mailles, ce qu'on porte). Le 2e sac enlevé ou cassé : les poches reviennent d'abord. Enregistré.
- **Cadre orange** sur l'image des contenants qui sont dans la barre du bas (dans l'inventaire seulement).
- **Inventaire moins haut** : les poches sur la même ligne que les mains, à droite (fenêtre un peu plus large) ; lignes plus serrées ; l'espace entre l'inventaire et la barre du bas ne change pas ; le sac porté reste dessous.
- **Fabrication** : quand la main tient déjà la même sorte d'objet (et qu'il y tient), rien ne bouge ; ce qui doit quand même tomber au sol est dit (« Pas de place : 13 ficelles de lin posées à vos pieds ») — c'est ce qui était arrivé aux 13 ficelles.
- **Pourquoi un bois ne convient pas** : sous « Rien qui convienne », chaque bois porté dit sa raison (trop épais en moyenne, trop long : le recouper au sol, pourri, fendu…).
- **Épaisseur moyenne** d'une branche (entre le gros bout et le bout fin) pour l'archet, la torche, le manche et la navette ; une longueur jugée au centimètre affiché (40 cm affichés : accepté). La branche de noisetier de 3,3 à 0,9 cm et 40 cm est maintenant bonne pour l'archet.
- **Case des objets récupérés** (turquoise) qui refuse : la vraie raison (« les fibres de lin passent entre les mailles du sac », trop lourd, déjà autre chose…).

Tests réussis : barre_sacs (nouveau, 11 vérifications), inventory, inventory_more, sac, recuperer, crafting, mains, hands_eat, carnet, controls, controls_groups, key_combos, fixes_089, plantes_inventaire, tools, death, game_mode, feu, bois, fiche_outil, prototype, history_resume. Capture hors écran : tools/capture_inventaire.gd.
À tester : S + H avec deux sacs, l'inventaire en Survie, l'archet avec une branche de noisetier.

## 0.0.8.63 — Récolter au clic gauche
Publiée, avec tous les tests sur GitHub. Génération inchangée (version 34). Demande de l'utilisateur.
- **Mode « Casser / Récupérer des objets »** (B + T) : le clic gauche maintenu sur une plante à fibres (ortie, lin, herbes longues) ou une liane récolte les fibres, comme R maintenu (avec un éclat tranchant : 2 fois plus vite ; l'ortie pique à mains nues) ; il ne coupe pas l'arbre de la liane. Le clic court ramasse toujours l'objet visé ; l'herbe du sol s'arrache toujours. Arracher une plante entière : mode « Casser / Arracher ».
- **Retiré** (choix de l'utilisateur) : le 5e mode « Récupérer des objets » de la 0.0.8.62 ; le menu B + T revient à 4 cases. Le choix de la case où vont les objets récupérés (S + E) reste.

Tests réussis : fibers (nouveau : récolte au clic), recuperer, action_menu, carnet, prototype, history_resume ; tous les tests sur GitHub ([tests]).
À tester : B + T « Casser / Récupérer des objets », clic gauche maintenu sur une ortie, du lin, des herbes longues, une liane.

## 0.0.8.62 — Récupérer les objets
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Clic gauche « Récupérer des objets »** (menu B + T, 5e case) : chaque clic ramasse l'objet visé, comme R ; clic maintenu : l'un après l'autre ; rien ne se casse ni ne se creuse, le bois n'est pas coupé.
- **Où vont les objets récupérés** : S + E (« SEction », modifiable dans Contrôles), puis la molette : automatique, une case de la main droite, une poche, une case du sac ; 2 secondes sans molette : le choix reste. Dans l'inventaire (O + I) : S + E sur une case la choisit (de nouveau : automatique). La case est entourée en turquoise (la case en main reste en jaune). Tout ce qu'on récupère y va d'abord : ramasser, récupérer une poignée, récolter, la pierre cassée… Pleine ou trop lourde : rangé ailleurs comme avant, avec un message. Une par mode de jeu, enregistrée avec le monde.
- Attention : S sert aussi à reculer ; en appuyant sur S, on recule un instant avant E (comme D + E).
- Carnet de route : expliqué dans « Inventaire » et « Actions ».

Tests réussis : recuperer (nouveau, 12 vérifications), action_menu, carnet, carte, controls, controls_groups, crafting, fixes_089, hands_eat, inventory, inventory_more, key_combos, plantes_inventaire, sac, settings_files, prototype, history_resume.
À tester : B + T « Récupérer des objets » sur des cailloux et du bois au sol ; S + E puis la molette ; S + E sur une case de l'inventaire.

## 0.0.8.61 — Trois corrections
Publiée. Génération inchangée (version 34). Issues « Pioche : ne casse pas la taille choisie », « Impossible parfois de poser un morceau de pierre sur un autre », « Sac gardé en passant de Survie à Créatif » ; les trois dans une seule version (choix de l'utilisateur).
- **Pioche** : la pierre se casse à la taille choisie (1/8, 1/4, 1/2 bloc), en Survie comme en Créatif ; une poignée par sous-cellule cassée, de chaque sorte de pierre (1, 2 ou 4) ; la durée (et donc l'usure de la pioche) suit le volume. Ce qui ne tient pas dans les mains tombe en éclats, comme avant.
- **Pierre sur pierre** : sur le haut arrondi d'une pile de pierres posées, la pose répondait « Déjà plein ici » (le point visé était encore la dernière sous-cellule pleine) : elle passe maintenant à la sous-cellule suivante, dans la direction visée. Mesuré : 18 poses sur 18 (6 sortes, de dessus et de biais ; avant : 16 sur 18).
- **Survie → Créatif → Survie** (choix de l'utilisateur : pouvoir « se donner » des objets en Créatif) : l'inventaire de Survie est gardé tel quel ; en Créatif, le sac reste porté (visible) sans rien changer à l'inventaire du Créatif ; en revenant, on retrouve exactement son inventaire (sac, son contenu, son usure, mains, poches), plus ce qu'on a pris en Créatif là où il y a la place ; seul ce surplus tombe au sol. Gardé même si l'on quitte le monde entre les deux. Un monde commencé en Créatif : comme avant (0.0.8.25).

Tests réussis : smooth_terrain (pioche 1/2 et 1/4 bloc), pierre_sur_pierre (nouveau), sac (aller-retour, sauvegarde), game_mode, world_mode, inventory, inventory_more, mains, death, carnet, gravite, cliff_fall, fixes_089, tools, prototype, history_resume.
À tester : casser de la pierre à la pioche avec chaque taille ; empiler des pierres différentes ; passer en Créatif avec un sac, prendre des objets, revenir en Survie.

## 0.0.8.60 — Pattes et queue des animaux
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (lot X3 ; issues « Animations des pattes des animaux », « Animations des bras des autres personnages »).
- **Un os par patte, par main et pour la queue** (sources_blender/personnages/equiper_personnages.py) : les pièces de chaque animal sont maintenant rangées par des règles propres à chacun (le rangement automatique prenait la queue du renard pour des bras, la boule de queue du lapin pour une patte, la carapace de la tortue pour une queue). Peluches assises (renard, lapin, écureuil) : une patte par côté (cuisse et pied) ; chat et tortue : quatre pattes ; mains devant le ventre ; tortue : sa tête pivote à la base du cou.
- **La queue en chaîne** (trois os le long de ses tranches) : chaque point suit sa place le long de la queue, les tranches voisines bougent ensemble : elles ne se séparent plus (la raison qui empêchait la queue de bouger en 0.0.8.56).
- **Animations faites dans Blender** (animal_repos, animal_marche, dans scripts/character_animations.gd) : en marchant, il se dandine, sautille, hoche la tête, lève ses pattes l'une après l'autre (en diagonale à quatre pattes), balance ses mains, remue la queue ; à l'arrêt, il tourne la tête, la queue se balance. Aussi les animaux de la vitrine de l'accueil.
- L'avertissement du menu Personnage le dit : pas d'objet tenu ni de sacs avec un animal, et quelques gestes manquent encore.

Tests réussis : squelette (36 vérifications : pattes, queue, mains de chaque animal ; il se dandine, une patte se lève, la queue remue), character, menu, menu_style, body, views, settings_files, character_voices, sac, mains, prototype, history_resume. Captures : Blender (aperçu des 5 animaux), jeu (tools/capture_animaux.gd).
À tester : chaque animal choisi comme personnage, en vue F4, à l'arrêt et en marchant ; la vitrine de l'accueil.

## 0.0.8.59 — Vraies animations des personnages
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (lot X2 ; issues « Animations des bras de son personnage », « Animations des jambes : marcher, courir, enjamber », « Animations : prendre et ranger un objet »).
- **Faites dans Blender** (sources_blender/personnages/animer_personnages.py → scripts/character_animations.gd, 19 animations, 79 Ko) : pour chaque instant, la rotation de chaque os ; vérifiées en images dans Blender puis dans le jeu. Le jeu les mêle par couches (character_rig.gd), sans calcul lourd.
- **Marcher** : genoux qui plient, pieds à plat, bras qui se balancent à l'opposé, bassin qui tourne un peu. **Courir** (touche Courir) : genoux hauts, bras pliés qui battent, buste penché, plus de rebond.
- **Se baisser** : genoux pliés, bassin plus bas (à la taille de chaque personnage), buste un peu penché ; aussi les jambes du corps vu tête baissée.
- **Enjamber** une marche ou un caillou : la jambe monte (une fois la gauche, une fois la droite).
- **Gestes de la main gauche** : frapper, poser, ramasser (il se penche et plie les genoux), manger, prendre dans une poche, dans le sac (l'épaule recule) ou dans la main droite (les mains se rejoignent). **Ranger** : s'il tenait un objet, il le range d'abord à sa place, puis prend le nouveau.
- **Fabrication (O + F) vue de dos** : tailler (la main gauche frappe la pierre tenue par la droite), fendre et écorcer, ficeler et assembler, tresser, nouer.
- Objets tenus : l'avant-bras levé ; un objet lourd : les deux.

Tests réussis : squelette (9 vérifications de plus : se baisser, courir, enjamber, tailler, ranger puis prendre, main gauche, corps de la première personne), mains, body, views, menu, sac, character, bras, crafting, crouch, crouch_mode, eye_height, feu, fly, run, run_mode, settings_walk, speed_change, web_speed, perf_guard, modeles_feu, prototype, history_resume. Captures hors écran : tools/capture_animations.gd (vue de côté), tools/capture_corps.gd.
À tester : en vue F4, marcher, courir, se baisser, enjamber, changer d'objet, fabriquer.

## 0.0.8.58 — Son corps en baissant la tête
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (lot X1 : « en voir le plus possible : ventre, jambes, pieds, mais joli »).
- **Un corps pour la première personne**, fait dans Blender pour chacun des 4 personnages (sources_blender/personnages/corps_premiere_personne.py → assets/characters/<nom>_1p.glb) : sans tête (elle serait devant les yeux) ni bras (les mains du jeu les remplacent). Toutes ses pièces sont fermées : on ne voit plus l'intérieur du tee-shirt (le « disque rouge » de l'essai précédent).
- **Ombrage doux** calculé dans Blender (occlusion ambiante, dans les couleurs des sommets) : le haut à l'ombre du menton et des bras, le pantalon sous l'ourlet, l'intérieur des jambes.
- **Sa place** : juste assez en arrière des yeux pour que, la tête baissée au plus, le haut des épaules reste hors de la vue : on voit le ventre (avec l'orbe du tee-shirt), les jambes et les pieds. Elle suit la hauteur des yeux (réglage, se baisser), le champ de vision et la taille du personnage ; l'ombre du corps et les sacs portés suivent.
- Plus léger qu'avant (environ 2 100 sommets au lieu de 6 000). Les autres vues (F4) et l'ombre gardent le corps entier.

Tests réussis : body (nouveau : corps sans tête, ombrage, épaules hors de la vue), views, character, squelette, menu, settings_files, sac, mains, character_voices, prototype, history_resume. Captures hors écran (tools/capture_corps.gd) : les 4 personnages à 89° et 72°, baissé, de dos.
À tester : baisser la tête en marchant, avec chaque personnage ; un réglage de hauteur des yeux différent.

## 0.0.8.57 — Les deux mains
Publiée. Génération inchangée (version 34). Décisions de l'utilisateur (règles des mains).
- **Main gauche** : l'objet choisi à la molette ou aux touches, où qu'il soit (case « main », poche, sac), est toujours pris dans la main gauche : on ne pose, ne mange ni n'utilise jamais rien sans l'avoir en main. C'est elle qui fait les gestes (creuser, poser, ramasser, manger, récolter), à la première personne, de dos et dans l'ombre. En Créatif aussi.
- **Main droite** : elle porte les deux cases « main » de la barre (2,5 kg chacune) : elle montre celle qui n'est pas choisie. Choisir une de ces cases : la main gauche va y prendre l'objet.
- **Objets lourds** : plus de 2,5 kg, l'objet prend les deux cases ; 5 kg au plus (avant 8 kg) : plus lourd, il faut le couper (bûche recoupée au sol). Choisi, il est tenu à deux mains ; sinon, la main droite le porte.
- **Ralentissement** : 6 % plus lent par kg dans les mains (30 % à 5 kg ; avant, rien jusqu'à 4 kg).
- Barre, inventaire et fabrication (O + F) : inchangés. Le premier sac pend maintenant à la hanche gauche.
- Partie d'avant : ce qui ne tient plus dans les mains est posé aux pieds (message).

Tests réussis : mains (nouveau, 16 vérifications), inventory, sac, squelette, carnet, inventory_more, hands_eat, bras, crafting, tools, fibers, fixes_089, death, health, action_timing, tree_fall, bois, feu, return_orb, feuilles, fiche_outil, settings_files, prototype, history_resume. Captures hors écran (tools/capture_mains.gd).
À tester : les deux mains en jouant (Survie et Créatif), un objet lourd, la vitesse en portant.

## 0.0.8.56 — Animaux animés
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (lot C2 : jambes et pattes ; issue « Animations des pattes des animaux »).
- **Squelette des animaux** (même script Blender que les humains) : le renard, le lapin, l'écureuil et le chat ont un corps et une tête (la tête trouvée par ses yeux : yeux, oreilles et museau la suivent) ; la tortue bouge d'une seule pièce (sa tête est mêlée à sa carapace).
- **En marchant**, un animal se dandine (le corps penche d'un côté puis de l'autre), sautille à chaque pas, et sa tête hoche ; à l'arrêt, il tourne et penche un peu la tête. Ce sont des peluches assises ou debout aux pattes minuscules : un vrai pas à quatre pattes ne leur irait pas.
- **Vitrine de l'accueil** : le renard et le lapin qui courent se dandinent aussi.
- Pas encore : leurs pattes et leur queue (la queue du renard est en plusieurs morceaux qui se sépareraient) ; l'avertissement du menu Personnage le dit.
- Les jambes des humains se balancent en marchant depuis 0.0.8.54.

Tests réussis : squelette (nouveau : les 5 animaux, le renard se dandine), character, body, views, menu, menu_style, settings_files, character_voices, sac, inventory, prototype, history_resume.
À tester : un animal en vue F4 (de dos, de face), en marchant et à l'arrêt ; la vitrine de l'accueil.

## 0.0.8.55 — Sacs et gestes
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (lot C1, partie 3 ; issue « Animations : prendre et ranger un objet »).
- **Le contenu des sacs se voit** à travers les mailles : sac porté (une petite copie de chaque objet, 4 au plus, dans le fond ; un bâton long dépasse un peu) et sac posé au sol plein (les objets couchés dedans).
- **Prendre dans une poche ou dans le sac** : en choisissant une case de poche ou du sac (molette, chiffres), la main y descend et ramène l'objet devant soi, à la première personne comme de dos (le bras va à la hanche).
- **Menu Personnage** : choisir un animal affiche un avertissement en rouge : pas d'animations avec les sacs, et beaucoup d'animations manquent encore (son squelette viendra avec les pattes).

Tests réussis : sac (3 nouveaux : sac porté et sac au sol montrent leur contenu, la main va au sac), character (avertissement), squelette, body, views, inventory, menu, prototype, history_resume.
À tester : un sac porté et un sac posé avec des objets ; prendre un objet dans une poche et dans le sac (première personne, de dos).

## 0.0.8.54 — Personnages animés
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (lot C1, partie 2 ; issues « Objet en main visible en troisième personne », « Animations des bras de son personnage », « … des autres personnages »).
- **Squelette** pour les 4 personnages humains (garçon et fille de 9 et 14 ans), fait par un script Blender (sources_blender/personnages/equiper_personnages.py) : 19 os (bassin, dos, poitrine, cou, tête, épaules, bras, avant-bras, mains, cuisses, jambes, pieds) placés aux jonctions des pièces du modèle (manche/avant-bras : coude…). Mêmes modèles, même aspect.
- **Vu de dos et de face (F4)** : l'objet choisi est dans la main du personnage (un outil ou une torche debout dans le poing, un peu écarté du corps ; une torche allumée avec sa flamme), l'avant-bras levé ; les gestes de la main du jeu sont faits par le corps : frapper ou creuser (le bras monte au-dessus de la tête puis s'abat), poser, ramasser, manger ; en marchant, bras et jambes se balancent.
- **Son ombre** fait les mêmes gestes et tient le même objet, même à la première personne ; le corps vu en regardant vers le bas marche seulement (ses bras ne gênent pas les mains du jeu).
- **Vitrine de l'accueil** : un personnage humain qui y court balance les bras et les jambes (aujourd'hui, ce sont deux animaux : leur squelette viendra avec les pattes).
- Les animaux et les personnages simples (homme, femme) n'ont pas encore de squelette : ils restent comme avant.

Tests réussis : squelette (nouveau : 19 os des 4 personnages, animal sans squelette, objet tenu, geste, marche, le joueur vu de dos et à la première personne, geste relayé), body, character, views, bras, inventory, menu, menu_style, settings_files, fixes_089, fibers, character_voices, modeles_feu, feu, crafting, prototype, history_resume.
À tester : la vue F4 (de dos, de face) avec un outil, une torche ; frapper, poser, ramasser, manger ; marcher.

## 0.0.8.53 — Modèles du feu, des torches et de l'archet ; images de la fabrication
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur (lot C1, partie 1).
- **Feu de camp** (Blender, sources_blender/feu/generer_feu.py) : un lit de cendre, un cercle de 9 pierres irrégulières, des bûches en tipi et du petit bois ; allumé : les bûches noircies, des braises rougeoyantes, et les flammes.
- **Torche** : son bâton (écorce de son arbre) et une botte de fibres serrée par deux liens ; **torche forte** : des lanières d'écorce de pin enroulées, des gouttes de résine, deux liens. Au sol et en main (la tête du côté de la flamme).
- **Archet à feu** : une branche souple courbée (écorce de son arbre), une cordelette tendue, nouée aux deux bouts.
- **Images de la fabrication** (O + F, Blender, dans le style des autres) : plus d'image empruntée. Détresser (une ficelle dont les fibres s'écartent), Défaire (la tête qui sort du manche, la ficelle usée), Refaire le lien (une flèche ronde autour du lien), Écorcer (une branche à moitié écorcée), Faire une torche, Faire un archet, Monter un feu (la torche, l'archet et le feu du jeu).

Tests réussis : modeles_feu (nouveau : modèles trouvés, feu éteint et allumé, torches et archet avec l'écorce de leur arbre, une image pour chaque action), feu, crafting, inventory, menu, sac, sticks, prototype, history_resume ; tous les tests sur GitHub ([tests]).
À tester : le feu, les torches et l'archet posés et en main ; le menu de fabrication.

## 0.0.8.52 — Coins sombres sous terre
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (lot Ombres, partie 2 : de meilleures ombres sous terre, même en Performance).
- **Coins assombris** dans les grottes et là où on a creusé ou posé de la matière : sol contre mur, mur contre plafond, pied d'un pilier, fond d'une galerie. Calculés avec le terrain (part de roche pleine dans 2 m autour de chaque point) : aussi en Performance et sur le Web, sans coût pour la carte graphique. Le sol naturel de la graine reste comme avant.
- **Mesuré** : calculé partout, la construction du terrain prenait 5 fois plus de temps ; seulement près des grottes et des changements : l'ouverture d'un monde prend 0,06 à 0,1 s de plus (+3 %), et refaire une zone après un coup de pelle dans une galerie environ 7 ms de plus.
- **Pas de couture** : deux zones voisines donnent la même valeur à leurs points communs (vérifié par un test).
- **Beauté (ombres « Loin ») sur PC** : en plus, l'occlusion à l'écran : le pied des objets posés, des arbres et des rochers, et chaque coin un peu assombris, aussi à la lumière d'une torche. Pas en Équilibré ni en Performance : 8,5 ms de plus par image sur une petite carte graphique (Radeon 610M). Pas sur le Web (le rendu du Web ne l'a pas).

Tests réussis : coins_sombres (nouveau : sol naturel sans changement, coin d'une salle creusée assombri, même valeur des deux côtés d'une limite de zone, zones relues, occlusion à l'écran en Beauté seulement), smooth_terrain, workers, gravite, cliff_fall, feu, web_speed, quality, menu, display_settings, jour_nuit, prototype, history_resume.
À tester : une galerie creusée et une grotte, avec une torche ; le réglage Beauté sur PC.

## 0.0.8.51 — Ombres des torches et du feu
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (lot Ombres, partie 1 : de vraies ombres, surtout sous terre et la nuit).
- **Torches et feux** : la torche tenue, les feux de camp et les torches posés font de vraies ombres. Leur lumière ne traverse plus la terre, les murs, les rochers ni les arbres (avant : tout était éclairé, même derrière un mur). Le terrain fait des ombres pour eux seulement, pas pour le soleil (aussi léger qu'avant le jour).
- **Lumière renvoyée** : dans l'ombre d'un pilier ou d'un mur, un peu de lumière renvoyée par la roche (jamais noir complet).
- **La lune** fait des ombres du premier au dernier quartier (avant : jamais la nuit).
- **Réglage Ombres** (Vidéo) : Aucune (aucune ombre), Proches (la torche tenue et le feu le plus proche), Moyennes (2 feux), Loin (4 feux). En plein jour dehors, les ombres des torches et des feux ne se voient pas : elles ne sont pas calculées.
- **Correction** : le bois posé dans une grotte ou une galerie était dessiné sur le sol du dessus (et la lumière d'une torche posée aussi) ; il est maintenant au fond.
- Mesuré sur une petite carte graphique (Radeon 610M, 720p, Équilibré) : la nuit avec une torche ou un feu, 3 à 5 ms de plus par image ; nuit de pleine lune : 10 ms de plus ; jamais plus lent que le jour. Web : ombres des torches et des feux aussi (mode cube).

Tests réussis : feu (6 nouveaux : ombres la nuit, pas en plein jour, aucune avec « Aucune », lune, terrain, torche posée sous terre), web_speed, sticks, gravite, sac, tree_fall, cliff_fall, inventory, body, jour_nuit, quality, smooth_terrain, views, display_settings, settings_files, prototype, history_resume.
À tester : une nuit avec un feu entre des arbres ; une galerie avec une torche en main et une torche posée.

## 0.0.8.50 — Pierre à la pioche
Publiée. Génération inchangée (version 34). Demande de l'utilisateur.
- **La pierre du sol cassée à la pioche** (Survie) donne sa matière, comme la terre ou le sable : une poignée par morceau de 50 cm (Pierre, Calcaire, Pierre sombre, Silex), dans la main choisie, à reposer ensuite comme la terre. Avant : seulement deux éclats.
- **Un éclat en plus une fois sur 4** (pour fabriquer). Le charbon donne toujours du charbon. Mains et poches pleines : deux éclats comme avant (rien n'est perdu). Créatif : inchangé.
- Carnet de route (case Pioche) et liste des actions mis à jour.

Tests réussis : inventory (nouveau : calcaire cassé à la pioche), smooth_terrain, tools, carnet, prototype, history_resume.
À tester : casser de la pierre à la pioche, puis reposer la poignée.

## 0.0.8.49 — Arbre couché qui suit le sol creusé
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (restes de la physique).
- **Creuser sous un arbre couché** (abattu, ou un morceau coupé couché) : il se repose sur ses appuis, comme les cailloux, rochers et objets depuis 0.0.8.29. Il ne bouge que s'il a vraiment perdu un appui (posé sur ses deux bouts au-dessus d'un trou, il reste comme un pont) ; jamais en l'air, jamais dans le sol. Sa nouvelle pose est enregistrée avec le monde.
- Mesuré : sol creusé sous le pied d'un pin couché : il descend de 58 cm, son point le plus bas à 3 cm du nouveau sol.

Tests réussis : gravite (nouveau : arbre couché sur sol creusé, pose enregistrée), tree_fall, cliff_fall, sticks, workers, prototype, history_resume.
À tester : creuser sous un arbre abattu.

## 0.0.8.48 — Usure des sacs
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (issue « Usure des sacs selon leur remplissage »).
- **Un sac porté s'use** en Survie, en minutes réelles, selon son remplissage (le plus haut du poids et du volume) : moins de 5 % : aucune usure ; 5 à 55 % : 1 % de sa solidité par minute (environ 100 min) ; plus de 55 % : 2 % par minute (environ 50 min). Posé au sol, il ne s'use pas.
- **Barre d'usure** verte à rouge sur le sac porté (Équipement), comme les outils ; « Solidité : X % » dans ses détails ; enregistrée avec le monde.
- **Usé jusqu'au bout** : il devient un « Sac cassé » (dans l'inventaire, ou au sol s'il n'y a pas de place) ; il ne porte plus rien et son contenu tombe au sol devant soi (rien n'est perdu). Réparer un sac : plus tard.
- **Créatif** : pas d'usure. Carnet de route (case Sac en filet) mis à jour.

Tests réussis : sac (usure, enregistrement, sac cassé, Créatif), carnet, inventory_more, prototype, history_resume ; tous les tests sur GitHub ([tests]).
À tester : la durée de vie d'un sac en jouant (assez longue pour rester agréable ? réglable).

## 0.0.8.47 — Hache : limite à 80 cm
Publiée. Génération inchangée (version 34). Demande de l'utilisateur (issue « Hache : abattre les grands arbres »).
- **Limite de la hache : 80 cm** (avant : 1 m). Les arbres de taille 1 à 3 et les pommiers et pins de taille 4 s'abattent ; les tilleuls de taille 4 et tous les arbres de taille 5 restent trop gros (mesuré au pied : 7 cm à 1,01 m).
- **Plus long pour les gros bois** : au-delà de 40 cm, la durée est encore multipliée par l'épaisseur / 40 cm. À la hache, 80 cm prend environ 13 s (avant : 7 s), plus que le plus gros bois cassé à mains nues (40 cm, 10 s). La hache s'use selon la durée. Même règle pour recasser un gros bois au sol.
- Carnet de route (case Hache) et liste des actions mis à jour.

Tests réussis : tools, sticks, tree_fall, carnet, prototype, history_resume, menu (+ tests juridiques).
À tester : abattre un arbre de 70 cm à la hache (durée, usure) ; un gros tilleul doit rester trop gros.

## 0.0.8.46 — Correction : bois au sol et hache
Publiée. Génération inchangée (version 34).
- **Bois au sol visé**, une hache en main : l'indication « Casser ici » tient compte de la hache (jusqu'à 1 m d'épaisseur au lieu de « trop épais à mains nues » au-delà de 40 cm, et la durée 3 fois plus courte).
- **Hache** : choix de l'utilisateur, elle garde sa limite de 1 m (les arbres vont de 7 cm à 1,01 m : seul le plus gros tilleul reste trop gros).

Tests réussis : tools, sticks, tree_fall, prototype, history_resume, menu (+ tests juridiques).
À tester : viser un gros bois au sol avec une hache.

## 0.0.8.45 — Petites corrections
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Nourrir le feu** (signalé : poser du bois sur le feu ne le nourrissait pas) : un bâton, une bûche ou du charbon en main, un **clic droit** en visant le feu suffit (avant : il fallait maintenir le clic ; un clic court posait le bois à côté).
- **Sac posé au sol** : un **clic droit** sur le sac lui-même l'ouvre aussi (comme O + V) ; ailleurs, le clic droit pose comme avant.
- **Torches en temps réel** : 10 minutes (torche) et 5 minutes (torche forte), quelle que soit la durée de la journée ; les feux aussi (une heure de feu = une minute).
- **Carnet de route** : la case « Feu de camp » explique comment le nourrir ; la suite du feu (Archet à feu, Allumer le feu, Torche) est empilée vers le haut, dans la même colonne.
- **Paramètres par défaut** : « Afficher les coordonnées » et « Dossiers sécurisés » sont activés (seulement si on ne les a jamais changés).

Tests réussis : feu (25), sac, carnet, settings_files, settings_walk, world_shelves, display_settings, coordinates, hands_eat, return_orb, plantes_inventaire, inventory_more, prototype, history_resume (+ tests juridiques).
À tester : nourrir un feu d'un clic droit ; ouvrir un sac au sol d'un clic droit ; le carnet (case Feu de camp).

## 0.0.8.44 — Le feu et les torches (#214, #209)
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur. Modèles simples faits dans le jeu ; les beaux modèles (Blender) et les animations viendront plus tard.
- **Écorce** : Écorcer (O + F) un bâton ou une bûche donne aussi de l'écorce (de pin : **écorce de pin**, résineuse) ; sur un **pin debout**, menu des actions (B + T) → « Récupérer des matériaux », clic gauche maintenu sur le tronc avec une hache (4 s) ou un éclat (8 s) : de l'écorce de pin, l'arbre reste.
- **Monter un feu** (O + F) : 4 cailloux, un bâton ou une bûche, et de l'amadou (3 fibres ou un morceau d'écorce) : un feu de camp, à poser au sol (clic droit). Il a 2 heures de bois.
- **Archet à feu** (O + F → Faire un archet) : une branche souple (1 à 3 cm, 40 cm à 1,2 m) et une cordelette. Archet en main, en visant le feu : **clic droit maintenu 10 s**, le feu prend. Il éclaire autour de lui (14 m : plus qu'une torche simple, moins loin que la torche forte).
- **Nourrir le feu** : en le visant, clic droit maintenu avec un bâton (+1 h), une bûche (+2 h) ou du **charbon** (+3 h), 12 h au plus ; sans rien à brûler, il s'éteint (on le nourrit et on le rallume).
- **Torche** (O + F → Faire une torche) : un bâton (2 à 5 cm, 30 cm à 1,2 m) et 3 fibres du même type ; avec de l'écorce de pin en plus : **torche forte**. Allumée à un feu allumé (en le visant, torche en main, clic droit maintenu 1 s). Torche : **10 heures** de lumière (8 m) ; torche forte : **2 fois plus de lumière et 2 fois plus loin** (16 m), **5 heures**. Elle brûle en main ou posée (flamme au bout, lumière), puis devient un **bâton brûlé**. Son nom dit le temps qui reste (« Torche allumée (8 h 20) »).
- **Catalogue du Créatif** : archet, feu de camp, torches (Équipement), écorces (Objets transformés). **Carnet de route** : Écorce, Feu de camp, Archet à feu, Allumer le feu, Torche.
- Léger : au plus 8 lumières de feux et de torches posés à la fois (les plus proches), éteintes au loin ; une seule pour la torche en main. Images par seconde inchangées sur PC (ouverture 112, marche en forêt 208, vol 287) ; de nuit avec un feu et une torche : plus de 900 images par seconde dans la petite fenêtre.
- Capture de nuit (nouvelle lune) avec un feu allumé et une torche forte en main : tools/capture_feu.gd.

Tests réussis : feu (24, nouveau), crafting, carnet, inventory, inventory_more, sac, tools, trees, tree_fall, bois, web_save, world_save, jour_nuit, hands_eat, return_orb, health, death, fiche_outil, plantes_inventaire, perf_guard, optimisation, prototype, history_resume (+ tests juridiques).
À tester : monter un feu, le poser, l'allumer à l'archet (10 s), le nourrir au charbon ; faire une torche, l'allumer au feu, descendre dans une grotte ; une torche forte (écorce de pin) ; sur le Web (lumières).

## 0.0.8.43 — La nuit et la lune (#214, première partie)
Publiée (avec tous les tests sur GitHub). Génération inchangée (version 34). Demandes de l'utilisateur.
- **Nuit vraiment noire** : par nouvelle lune on ne voit presque rien ; par pleine lune, un peu de lumière bleutée. Le ciel de la nuit est plus sombre.
- **La lune et ses phases**, comme en vrai : un disque dans le ciel la nuit (nouvelle lune, croissants, quartiers, pleine lune) ; pleine lune tous les **28 jours de jeu** (en vrai environ 29,5), ou tous les 8 jours (réglage du monde). Les jours passés sont comptés et enregistrés ; un nouveau monde commence au premier croissant.
- **Sombre sous terre** : plus le ciel est caché autour de soi (13 regards vers le haut, 4 fois par seconde, 0,5 ms : léger), moins il y a de lumière ; au fond d'une grotte, presque noir, même à midi, sans torche (la torche viendra dans la version suivante).
- **Paramètres → Vidéo → Lumière** : « Luminosité la nuit et sous terre », de 0 % (réaliste, par défaut) à 100 % (on voit toujours bien, même la nuit et dans les grottes).
- **Paramètres → Monde** (propre à chaque monde) : **jour et nuit** ou **toujours le jour** ; **durée d'une journée** (12, 24 ou 48 minutes) ; **pleine lune** tous les 28 ou 8 jours.
- Performances inchangées sur PC (ouverture 112 images/s, marche en forêt 212, vol 290) ; la nuit, un peu plus rapide. Captures de la nuit (pleine lune, croissant, nouvelle lune) faites dans la petite fenêtre discrète (tools/capture_nuit.gd).

Tests réussis : jour_nuit (28, dont 15 nouveaux), settings_files, settings_walk, display_settings, menu_style, world_management, world_info, world_options, custom_world_menu, world_save, web_save, world_stats, carte, catalog_restart, pause_settings, quality, web_fixes, perf_guard, optimisation, swim, water, prototype, history_resume ; tous les tests sur GitHub.
À tester : une nuit entière (la lune) ; descendre dans une grotte ou creuser un puits profond (la lumière baisse) ; Paramètres → Vidéo → Lumière ; Paramètres → Monde ; sur le Web.

## 0.0.8.42 — Inventaire plus net
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Sac au sol** (O + V) : sa ligne est séparée du reste de l'inventaire par plus d'espace et une ligne blanche.
- **Lignes de l'inventaire un peu plus serrées** en hauteur (Survie et Créatif).

Tests réussis : sac, inventory, inventory_more, window_resize, carnet, crafting, prototype, history_resume (+ tests juridiques).
À tester : ouvrir l'inventaire (O + I) et un sac au sol (O + V) : l'espacement et la ligne blanche.

## 0.0.8.41 — Le sac posé au sol avec ses objets (#210, première partie)
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Un sac en filet s'enlève même plein** (clic sur sa place dans l'inventaire) : ses objets restent dedans, et il pèse son poids plus celui de son contenu.
- **Posé au sol** (J, ou lâché hors de la fenêtre) avec ses objets.
- **O + V** en le visant : l'inventaire s'ouvre sur ses 4 cases (« Sac au sol », en haut), pour prendre ou ranger des objets.
- **R** le reprend : remis sur l'épaule s'il y a une place libre (il retrouve ses objets), sinon en main.
- Enregistré avec le monde (objets.json).
- Une case « Sac au sol » dans le carnet de route, sous « Sac en filet ».
- Plus tard : le panier tressé (même mécanique, 4 cases, modèle fait dans Blender), puis le coffre en bois avec les planches.

Tests réussis : sac (49, dont 11 nouveaux), carnet, inventory, inventory_more, crafting, death, world_save, web_save, controls, controls_groups, settings_files, key_combos, shortcuts_selection, game_mode, world_mode, return_orb, prototype, history_resume (+ tests juridiques).
À tester : remplir le sac, l'enlever (clic sur sa place), J pour le poser, O + V pour l'ouvrir, R pour le reprendre.

## 0.0.8.40 — Les actions qui manquaient
Publiée. Génération inchangée (version 34). Issues #255 à #259 (actions qui manquaient) ; demandes de l'utilisateur.
- **Détresser** (O + F, clic maintenu 2 s) : une ficelle redonne ses 3 fibres, une cordelette ses 3 ficelles (#256).
- **Défaire un outil** (O + F, un clic) : une hache ou une pioche redonne sa tête, son manche (branche fendue) et une ficelle usée (rien pour une liane) ; les poids se tiennent (#257).
- **Refaire le lien** (O + F, clic maintenu 4 s) : une hache ou une pioche usée, avec 3 ficelles neuves ou une liane, retrouve 60 % de ses coups (#258).
- **Écorcer** (O + F, avec un éclat, clic maintenu 3 s) : un bâton ou une bûche écorcé, 8 % plus léger, « écorcé » dans ses détails (#255). L'écorce comme objet (pour des liens) : plus tard.
- **Tailler un éclat seul** existait déjà (Tailler → « Éclat tranchant », 8 coups) (#259).
- **Carnet de route** : des cases pour Défeuiller, Détresser, Écorcer, Refaire le lien et Défaire un outil ; elles se cochent quand on les fait.
- O + F : les 10 actions sur deux lignes. Les nouvelles actions reprennent pour l'instant une image proche ; leurs vraies images seront faites dans Blender plus tard.
- Tableau des actions à jour : docs/ACTIONS.md.

Tests réussis : crafting (65, dont 10 nouveaux), carnet (35), inventory, inventory_more, tools, fiche_outil, feuilles, bois, sac, web_save, world_save, prototype, history_resume (+ tests juridiques).
À tester : O + F → Détresser une ficelle ; Défaire puis réassembler une hache ; Refaire le lien d'une hache usée ; Écorcer un bâton.

## 0.0.8.39 — Petites corrections
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Échap ferme la grande carte** (retour au jeu, sans pause).
- **Repères** : leur nom est écrit aussi sur la mini-carte, en petit, sous le point ; points un peu plus petits (sur les deux cartes) ; **couleur au choix** (6 couleurs, sur la grande carte, pour le repère choisi).
- **Grande carte** : en bas à droite, un **« + »** pour ajouter un repère, puis à sa droite son **nom**, ses couleurs et « Supprimer ».
- **Inventaire** : la zone **« Jeter » en bleu**, avec une image simple (un caillou qui tombe vers le sol), dessinée dans le jeu (rien d'extérieur) ; « Supprimer » (Créatif) garde le rouge et la croix.

Tests réussis : carte (30), crafting, inventory, inventory_more, window_resize, pause, carnet, prototype, history_resume (+ tests juridiques).
À tester : O + M puis Échap ; poser un repère, changer sa couleur, le voir sur la mini-carte ; la zone « Jeter ».

## 0.0.8.38 — Liste de toutes les actions (#254)
Publiée (avec tous les tests sur GitHub). Génération inchangée (version 34). Issue #254.
- **Tableau de toutes les actions** (objet → actions → résultat) : dans le monde, en main et dans l'inventaire, et la fabrication à la main : **docs/ACTIONS.md**, joint à l'issue #254.
- **« Défeuiller » est déjà couvert** : depuis 0.0.8.30, une petite branche feuillue coupée donne un bâton de sa longueur et ses feuilles à part ; depuis 0.0.8.23, R fait tomber les feuilles d'une branche couchée. Pas de nouvelle action dans O + F.
- **Actions qui manquent**, chacune dans son issue (à venir) : écorcer un bâton (#255), détresser une ficelle (#256), défaire un outil (#257), refaire le lien d'un outil usé (#258), tailler un éclat seul (#259). Torche, feu de camp, cultures et coffre ont déjà leur issue.
- Rien ne change dans le jeu.

Tests réussis : tous, sur GitHub (Action Dev, une version sur cinq) ; en local : prototype, history_resume (+ tests juridiques).

## 0.0.8.37 — Inventaire et Créatif
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Clic droit, la main vide, sur une pile** : tu en prends la moitié (90 → 45 pris, 45 restent ; 91 → 46 pris). En Créatif comme en Survie.
- **Double clic sur une case** : les objets pareils de l'inventaire viennent s'y rassembler, jusqu'à 99 (en Survie : ce que la case peut porter).
- **« Supprimer »** sous « Jeter » (Créatif seulement) : l'objet tenu disparaît ; « Jeter » le pose au sol.
- **Catalogue du Créatif** : l'**orbe de retour** (Équipement) ; un nouvel onglet **« Objets transformés »** (ficelles et cordelettes, plus dans Plantes) ; la **navette** dans Outils ; les **sacs** se prennent un par un ; plus de « 99 » affiché sur les objets du catalogue (seulement une fois pris).
- Le carnet de route (case Inventaire) explique ces nouveaux gestes.
- Correction : un test des contrôles n'avait pas été mis à jour en 0.0.8.35 (M + R) ; c'est fait.

Tests réussis : inventory, inventory_more (63, dont 9 nouveaux), crafting, carnet, sac, tools, hands_eat, plantes_inventaire, return_orb, game_mode, world_mode, fiche_outil, sticks, fibers, prototype, history_resume (+ tests juridiques).
À tester : clic droit main vide sur une pile ; double clic sur une case ; « Supprimer » en Créatif ; les onglets du catalogue.

## 0.0.8.36 — Carnet de route
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Les suites pile en dessous**, dans la même colonne : Éclat → Cordelette → Sac en filet (avant : un cran plus bas et décalées à droite).
- **Une case Navette** sous Fendre (comment la faire, à quoi elle sert) ; elle se coche quand on a une navette sur soi.
- **« Revenir au centre »** en bas du carnet : la case Départ revient au milieu, au même zoom.

Tests réussis : carnet (34, dont 3 nouveaux), prototype, history_resume (+ tests juridiques).
À tester : ouvrir le carnet (O + C), se déplacer loin, « Revenir au centre ».

## 0.0.8.35 — Écran de jeu et points de repère (#252)
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur.
- **Plus de rappels F1 / F3 / F4** en haut à droite pendant le jeu (ils restent dans Paramètres > Contrôles).
- **Plus d'aide à gauche** (clic gauche, clic droit, B + T…) : elle est dans le carnet de route.
- **« O + C : carnet de route »** en bas, bien visible, dans **chaque nouveau monde**, jusqu'à la première ouverture du carnet dans ce monde ; puis plus jamais (enregistré dans le monde). Les mondes déjà commencés ne l'affichent pas.
- **Ce qu'on vise** (« Motte de gazon »…) : en haut à droite, un peu à gauche de la mini-carte, avec à droite du texte une **petite image** de ce que c'est (l'objet qu'on récupérerait : motte, terre, pierre, bâton…).
- **Points de repère** : **M + R** en jeu en pose un là où tu es ; sur la grande carte (O + M), **« Ajouter un repère »**, puis son **nom** à écrire ; un clic sur un repère le choisit (renommer, « Supprimer »). Visibles sur la grande carte (nom et distance) et sur la mini-carte (au bord quand ils sont loin). Enregistrés avec le monde ; 64 au plus.
- Pendant qu'on écrit un nom, les raccourcis du jeu ne réagissent pas.

Tests réussis : carte (28, dont 10 nouveaux), carnet, window_resize, fps_creation, views, menu_style, display_settings, action_menu, terrain_visuals, controls, controls_groups, settings_files, shortcuts_selection, key_combos, world_save, web_save, pause, interface_info, prototype, history_resume (+ tests juridiques).
À tester : un nouveau monde (le rappel en bas, puis O + C) ; viser de la terre, de l'herbe, un caillou (l'image) ; M + R puis renommer sur la grande carte.

## 0.0.8.34 — Gravité du terrain : plus d'effondrement en chaîne
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur : « il ne faut pas que d'un coup toute la crevasse tombe au fond » ; choix « près du geste » ; chute montrée « seulement si c'est causé par le terrain de base et que c'est gros ». Dernière étape de la série sur la physique.
- **Le sol d'origine ne tombe que si tu creuses tout près** (1 m autour de ton geste), et **jamais en chaîne** : une chute ne fait pas tomber ses voisins. Mesuré avant : par carré de 64 m, 6 à 122 points du sol d'origine étaient prêts à tomber, et un seul réveillé (un arbre coupé, de la terre posée à côté) en faisait bouger jusqu'à 2 842. Maintenant : sans creuser, **0** ; en creusant juste dessous, 1 à 24, aucun au-delà de 1 m.
- Ce que tu as posé, et ce qui est déjà tombé, obéit toujours à la gravité.
- **Une chute se fait d'un coup** (avant : un cran de 50 cm toutes les 0,15 s, « lent et lourd ») ; elle n'est montrée peu à peu que si 6 points du sol d'origine ou plus tombent d'abord (environ 1 m³).
- **Sable** (et boue, neige, gravier) : un tas tient à **34°** au plus (2 marches pour 3 pas ; avant 45°).
- **Terre** : pente raide, plus de mur de plus de 1 m (avant : une colonne de terre retombait en bloc aux parois verticales de 3 m, ses morceaux collés à mi-hauteur) ; elle tient toujours en petit plafond de 1 m, la pierre ne tombe jamais.
- Léger : moins de calcul qu'avant (une chute refait les zones une seule fois). Images par seconde inchangées (ouverture 103 → 106, marche en forêt 205 → 201, vol 278 → 268, dans les mêmes conditions).
- Reste, pour plus tard : poutres pour soutenir la terre ; un arbre couché ne suit pas encore le sol creusé dessous.

Tests réussis : cliff_fall (14, dont 9 nouveaux), gravite (40), smooth_terrain, rock_place, workers, water, swim, breaking, tools, web_save, world_save, world_consistency, optimisation, zones, surface_job, loaded_edge, terrain_visuals, lawn_ring, plants, prototype, history_resume (+ tests juridiques) ; perf_guard réussi seul (un échec de temps quand 22 tests tournaient ensemble).
À tester : creuser sous de la terre ou du sable en surplomb (bord de crevasse, plafond de grotte) ; verser du sable en tas ; empiler de la terre.

## 0.0.8.33 — Arbres abattus bien posés
Publiée (avec tous les tests sur GitHub). Génération inchangée (version 34). Demande de l'utilisateur : un arbre abattu, une branche ou une tige coupée se pose de façon réaliste, jamais dans le sol, jamais en l'air sans appui.
- **Le tronc repose sur ses appuis sur toute sa longueur** : avant, le sol n'était mesuré que sous les 60 premiers pour cent du tronc ; la cime d'un grand arbre pouvait passer sous le relief (axe du tronc jusqu'à 1,4 m sous le sol, le modèle aplati pour ne pas dépasser). L'arbre abattu se pose maintenant comme tout morceau couché.
- **Branches jamais dans la pente** : les branches du dessous, écartées sur le côté, pouvaient se retrouver sous la pente (arbre tombé en travers : 9 à 27 % de son bois de 14 à 17 cm dans le sol) ; elles sont remises au-dessus du sol là où elles arrivent. Au bord d'un relief vif (talus, rocher), on prend le point le plus haut (avant : jusqu'à 60 cm dedans).
- **Sur un gros rocher** : une branche ou un arbre tombés dessus se posent sur lui. Avant, le sol était cherché depuis l'origine du morceau (parfois plusieurs mètres sous lui) ou depuis l'intérieur du rocher : une branche de pin finissait jusqu'à 4,2 m dans le rocher.
- **Mesuré** sur 48 arbres abattus (4 espèces, 3 tailles, plat et pente, vers l'aval, l'amont, en travers) : bois à plus de 3 cm dans le sol : 13 → **0** ; aucun en l'air (4 cm au plus), aucun appuyé d'un seul côté.
- **Rouvert** : l'arbre couché retrouve exactement sa pose (enregistrée ; les arbres abattus avant gardent la leur).
- Pas encore : un arbre couché ne suit pas le sol si on creuse dessous après coup.

Tests réussis : gravite (38, dont 7 nouveaux), tree_fall, tree_stress, trees, bois, feuilles, sticks, health, death, world_save, web_save, world_consistency, optimisation, perf_guard, rock_place, breaking, prototype, history_resume (+ tests juridiques) ; tous les tests sur GitHub (Action Dev).
À tester : abattre un grand pin ou un tilleul sur une pente, en travers et vers le haut ; faire tomber une branche sur un gros rocher.

## 0.0.8.32 — Vraies épaisseurs du bois
Publiée. Génération inchangée (version 34). Demande de l'utilisateur : bûches et bâtons à la vraie longueur et aux vraies épaisseurs de leur pièce sur l'arbre.
- **Mesuré** sur 1 142 pièces (4 espèces × 5 tailles) : les **longueurs** étaient déjà justes (0,0 % d'écart médian ; l'alerte sur les pins venait de leurs rameaux de côté, pas de la tige) ; les **troncs** aussi (1 %) ; mais les **branches étaient 17 % trop fines** en moyenne (11 à 28 %).
- **Cause** : l'épaisseur d'une pièce était la largeur la plus petite de sa tranche ; pour une branche à 4 ou 5 côtés, c'est d'un côté à l'autre, bien moins que ce qu'on voit. **Maintenant** : le tour de la tranche divisé par pi (le diamètre rond qui lui ressemble, un bâton étant dessiné rond), en ne gardant que la boucle qui entoure l'axe (les rameaux de côté ne comptent pas), sans dépasser 1,3 fois la largeur la plus petite (branche courbée).
- **Résultat** : écart moyen de −13 % à **+1,5 %** (petites branches : de −17 % à +1 %).
- Conséquences voulues : un bâton pèse un peu plus et se coupe un peu moins vite (durée selon l'épaisseur) ; quelques « branches » de 3,5 à 4 cm deviennent des « bûches fines ».
- Léger : la mesure de toutes les épaisseurs d'un arbre, la première fois, prend 63 ms (médiane) au lieu de 66 (les triangles qui ne touchent pas la tranche sont écartés d'emblée).

Tests réussis : bois (30, dont 4 nouveaux), tree_fall, tree_stress, trees, feuilles, sticks, tools, crafting, health, death, gravite, action_timing, breaking, forests, optimisation, perf_guard, prototype, history_resume (+ tests juridiques).
À tester : couper une branche de pommier ou de noisetier et comparer le bâton au sol à la branche sur l'arbre.

## 0.0.8.31 — Bois au sol bien posé, recoupe qui ne bouge plus
Publiée. Génération inchangée (version 34). Demandes de l'utilisateur : le bois posé jamais dans le sol ni en l'air, et « recouper une branche couchée ne change que le bout coupé ».
- **Bûches et bâtons reposent sur leurs appuis** : le sol est mesuré sous eux tout du long (3 points sous 1 m, 5 sous 3 m, 9 au-delà), à leur vrai rayon (gros bout, petit bout) ; ils se posent comme un objet rigide sur leurs deux appuis les plus hauts. Avant : posés par leur centre seulement. Mesuré sur 500 bois : un bout dans le sol de plus de 5 cm : 68 → **0** (jusqu'à 66 cm avant) ; un bout en l'air de plus de 20 cm : 41 → 1 (un bâton rigide posé sur une bosse peut dépasser un peu).
- **Le bois suit le sol** : si on creuse sous un bout, il se repose (sans entrer dans le sol).
- **Recouper une branche ou une tige couchée** : le reste garde **exactement** sa pose tant qu'il tient encore (il devrait bouger de moins de 5 cm) ; il ne se repose que s'il a vraiment perdu un appui. Mesuré sur 84 recoupes : 95 % ne bougent plus du tout (avant : une sur vingt bougeait de 12 cm ou plus).
- Léger : la pose d'un bois est calculée une fois (gardée pendant la partie, pas enregistrée). Images par seconde inchangées (ouverture 115, marche en forêt 219, vol 304).
- Correction de la note de 0.0.8.30 : les rameaux d'avant, au sol comme dans l'inventaire, deviennent des bâtons à l'ouverture du monde.

Tests réussis : gravite (31), bois, feuilles, tree_fall, tree_stress, sticks, inventory, tools, crafting, fixes_089, world_save, web_save, plantes_inventaire, perf_guard, optimisation, prototype, history_resume (+ tests juridiques).
À tester : poser une longue bûche sur une pente ou une bosse ; recouper le bout d'une tige de noisetier couchée (le reste ne doit pas bouger).

## 0.0.8.30 — Des bâtons au lieu de rameaux feuillus
Publiée. Génération inchangée (version 34). Demande de l'utilisateur, sur le noisetier : « c'est plus possible d'avoir des bâtons : dès qu'on essaie de casser des feuilles, ça nous fait des branches feuillées ».
- **Une petite branche feuillue coupée donne un bâton** comme les autres (avant : un « rameau » feuillu, refusé pour fendre, faire un manche ou une navette). Mesuré sur des noisetiers (tailles 3 et 5, tiges coupées, recoupées et défaites) : avant, 55 bois sur 83 étaient des rameaux ; maintenant 0, et 83 bâtons et bûches.
- **Ses feuilles tombent à part**, en tas (20 feuilles au plus par tas, comme avec R) : aucune ne disparaît (79 tas au lieu de 22 dans la même mesure).
- **Les rameaux d'avant** (mondes déjà commencés), au sol comme dans l'inventaire, deviennent des bâtons à l'ouverture du monde.
- Léger : moins de calcul qu'avant (on ne compte plus les feuilles de chaque pièce).

Tests réussis : feuilles, bois, tree_fall, tree_stress, trees, sticks, inventory, inventory_more, crafting, tools, sac, carnet, web_save, world_save, gravite, prototype, history_resume (+ tests juridiques).
À tester : sur un noisetier, couper une tige puis casser ses petites branches : des bâtons, et des tas de feuilles ; fendre un de ces bâtons.

## 0.0.8.29 — Gravité : rochers et cailloux
Publiée. **Génération 34** (nouveaux mondes seulement ; les mondes existants ne changent pas). Demandes de l'utilisateur : une physique fiable, rien en l'air sans appui. Première étape d'une série (suite : feuilles et bâtons, bois au sol, tailles du bois, arbres abattus, terrain).
- **Un bout de rocher ne reste plus en l'air** : après chaque coup de pioche, ce qui ne touche plus le sol (même par d'autres morceaux) tombe en cailloux (1 à 6, selon sa grosseur). Mesuré avant : 21 rochers sur 21 finissaient avec un bout en l'air (jusqu'à 4 359 litres) ; maintenant 0 sur 21, sur 566 coups.
- **Des cailloux quand on casse un rocher** : chaque coup donne **un petit caillou et un éclat** (avant : deux éclats).
- **Cailloux posés pile sur le sol** près de toi : mesuré avant, 20 cailloux sur 878 étaient en l'air (jusqu'à 23 cm) et 10 à moitié enterrés ; maintenant 0,1 cm au plus, aucun enterré aux trois quarts (495 mesurés).
- **Creuser sous un caillou, un rocher ou un objet posé** : il redescend sur le nouveau sol (avant : il restait de 1,4 à 2,8 m en l'air). Un rocher est rigide : il ne descend que si on a creusé sous tout son appui (un trou plus petit que lui : il fait le pont) ; la terre posée sur lui descend avec lui ; descendu, il se taille toujours là où on le frappe.
- **Plus aucun caillou caché sous un rocher** (génération 34) : 2 % des cailloux y étaient, les deux tiers entièrement dedans.
- **Léger** : rien n'est calculé à chaque image (seulement là où le terrain vient de changer, ou quand une colonne arrive près de toi) et rien n'est enregistré en plus (la place d'un caillou ou d'un rocher se déduit du terrain creusé). Un coup de pioche sur un rocher : 11,8 ms au lieu de 9,7 (médiane). Images par seconde inchangées sur PC (ouverture 117 contre 110, marche en forêt 220 contre 213, vol 294 contre 291).
- Pas encore : les arbres couchés et le bois au sol ne suivent pas encore le sol creusé (étapes suivantes).

Tests réussis : gravite (25, nouveau), smooth_terrain, sticks, breaking, rock_place, custom_generation, workers, world_consistency, world_save, web_save, zones, surface_job, fixes_089, tools, inventory, inventory_more, optimisation, perf_guard, plants, trees, tree_fall, bois, feuilles, water, cliff_fall, game_mode, prototype, history_resume (+ tests juridiques).
À tester : tailler un rocher par-dessous à la pioche (le haut doit tomber en cailloux) ; creuser sous un caillou et sous un petit rocher ; sur le Web (non mesuré : rien n'est ajouté par image).

## 0.0.8.28 — Les cartes : mini-carte et grande carte (#154)
Publiée. Génération inchangée (version 33). Issue #154 et demandes de l'utilisateur.
- **Mini-carte** en haut à droite (à la place des rappels F1 à F3) : en 2D, comme une carte normale : la couleur du sol (herbe, sable, neige…), **l'eau en bleu**, un peu de **relief** (ombré), **les arbres en points verts**, ta **flèche** au centre et le nord marqué. Elle montre les **zones chargées** autour de toi ; elles restent sur la carte une fois vues (sauvegardées avec le monde). **L'heure et les coordonnées** sont juste dessous.
- **Grande carte : O + M** (ou Échap pour fermer) : tout ce que tu as exploré, ta flèche. **« Tout voir »** montre une fois tout le monde (dessiné en arrière-plan, sa part affichée) ; recliquer (« Seulement l'exploré ») revient à ce que tu as vu.
- **Menu « Carte »** dans les Paramètres → Vidéo : mini-carte oui ou non, taille (petite, moyenne, grande), zoom (loin, moyen, près), orientation (nord en haut, ou la carte qui tourne avec le regard).
- **Léger** : la carte est calculée d'après la graine (sans charger le monde), par carrés de 32 m, quelques rangées par image (1,5 ms au plus en jeu, 6 ms la grande carte ouverte) ; chaque carré une seule fois ; l'image envoyée à la carte graphique au plus 2,5 fois par seconde. Mesuré : 25 carrés autour du joueur dessinés en 73 ms au total, 1,7 ms au plus par image.
- Plus tard : les points de repère (issue #252). Les trous et constructions du joueur ne sont pas encore sur la carte (elle montre le terrain de départ).

Tests réussis : carte (19, nouveau), jour_nuit, controls, controls_groups, display_settings, pause_settings, settings_files, settings_walk, menu_style, inventory, carnet, prototype, history_resume (+ tests juridiques). Captures (fenêtre discrète) : mini-carte en jeu ; grande carte, tout le monde.
À tester : la mini-carte en marchant ; O + M, « Tout voir » ; le menu Carte (taille, zoom, orientation) ; sur le Web.

## 0.0.8.27 — Le jour et la nuit (#160)
Publiée. Génération inchangée (version 33). Issue #160 et demandes de l'utilisateur.
- **Une journée de 24 minutes** : 1 seconde = 1 minute du jeu. Un nouveau monde commence à **8 h** ; le soleil se lève à **6 h 30** et se couche à **22 h** (choix de l'utilisateur). L'heure est sauvegardée avec le monde (les anciens mondes reprennent à 8 h).
- **Le soleil** va de l'est à l'ouest et monte jusqu'à 62° ; la lumière baisse quand il est bas. **L'aube et le crépuscule** : horizon orangé, lumière plus chaude. **La nuit** : la lune, d'une lumière faible et bleutée, sans ombres (plus léger) ; sombre mais pas noire.
- Le ciel et la brume lointaine prennent les couleurs de l'heure (recalculés toutes les 2 s, par petits morceaux, pour rester léger).
- **L'heure** s'affiche en haut à droite (sous la mini-carte dès 0.0.8.28).
- Correction : à l'ouverture d'un monde, le mode de jeu est aussi donné aux cases de l'inventaire (barre d'usure, détails).

Tests réussis : jour_nuit (14, nouveau), quality, prototype, swim, optimisation, inventory, history_resume (+ tests juridiques). Captures (fenêtre discrète) : 8 h, 14 h, 22 h, minuit.
À tester : attendre un coucher de soleil (de 21 h 15 à 22 h 45) et une nuit ; sur le Web, la nuit doit rester lisible.

## 0.0.8.26 — Créatif : vraies piles de 99 et onglet Équipement ; bûches fines à fendre ; aides dans toute la barre ; usure visible
Publiée. Génération inchangée (version 33). Demandes et corrections de l'utilisateur.
- **Créatif, vraies piles de 99** : un objet pris dans le catalogue est une vraie pile de 99 (un outil : 1) : glisser au clic gauche la partage entre les cases, le clic droit sur une case vide en pose un à la fois. Quand on s'en sert dans le monde, elle **reste à 99**. Lâchée hors des cases, elle disparaît (comme avant) ; J en fait tomber un, D + E la lâche.
- **Créatif, onglets** : nouvel onglet **Équipement** (sac en filet, navette) ; **éclats** de silex et de pierre dans Outils ; **ficelles et cordelettes** dans Plantes.
- **Fendre** (signalé : les bâtons de noisetier ramassés sont des bûches) : une bûche de 2 à 5 cm est acceptée comme manche (elle devient une branche fendue) ; sans manche possible, le menu dit de recouper au sol un bâton trop long (40 cm à 1 m).
- **Aides de fabrication** (navette pour Ficeler, éclat pour Tresser) : proposées depuis toute la barre (mains, poches, cases du sac), même les deux mains prises par l'outil ; jamais depuis la grille de l'inventaire.
- **Usure d'un outil** : en tête de ses détails (« + » ou D + T), juste sous son nom (elle était tout en bas, coupée). Une pile d'objets tous pareils montre une seule fiche avec leur nombre.
- Pas fait (repoussé à l'effort élevé) : le bout de rocher qui reste en l'air après un coup de pioche.

Tests réussis : crafting, inventory, inventory_more, sac, fiche_outil, tools, carnet, prototype, death, feuilles, fibers, shortcuts_selection, history_resume (+ tests juridiques).
À tester : Créatif : prendre 99, glisser sur 3 cases, clic droit ; l'onglet Équipement ; fendre un bâton de noisetier recoupé ; ficeler avec la navette en poche ; le « + » d'une pioche.

## 0.0.8.25 — Le même inventaire en Survie et en Créatif ; la navette ; ce qu'on regarde (#140) ; fibres 1, 2 ou 3
Publiée. Génération inchangée (version 33). Demandes de l'utilisateur et issue #140.
- **Changer de mode en jouant** (Paramètres → Mode de jeu) garde **le même inventaire** (choix A de l'utilisateur) : tout ce qu'on a passe dans l'autre mode, rangé selon ses règles. Du Créatif vers la Survie, une case du catalogue devient une vraie pile de 99 (un outil : 1) ; ce qui ne tient pas dans les mains, les poches et le sac tombe aux pieds du joueur (un message le dit). De la Survie vers le Créatif, tout suit.
- **Navette** : une branche fine et courte (1 à 2,5 cm, 15 à 40 cm) fendue (O + F → Fendre) devient une « Navette de noisetier » (de pommier…) ; proposée dans Ficeler (« Facultatif : une navette »), elle fait ficeler **deux fois plus vite**. Expliquée dans la case Fendre du carnet de route.
- **Ce qu'on regarde** (#140) : en haut au centre, le nom de ce qu'on vise à portée : arbre (tronc, tige ou branche ; couché, sans feuilles), objet au sol (un tas : « Feuilles de noisetier (20) »), caillou, rocher, plante, matière du sol. Recalculé 7 fois par seconde (léger).
- **Fibres** : 1 fibre 10 % du temps, 2 fibres 60 %, 3 fibres 30 % (avant 1, 2 ou 3 autant chacun) ; même graine, même nombre.

Tests réussis : inventory, inventory_more, sac (38), crafting, carnet, fibers, feuilles, death, prototype, history_resume (+ tests juridiques).
À tester : passer du Créatif à la Survie avec des piles de 99 ; fendre une petite branche (navette) puis ficeler avec ; le nom en haut de l'écran.

## 0.0.8.24 — La pierre cassée va en main ; sac de 5 kg ; Créatif par 99 ; l'éclat proposé pour tresser
Publiée (depuis le 25.11.2026, chaque version est publiée ; tous les tests sur GitHub une version sur 5). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Pierre cassée à la pioche** (signalé : « ça ne me fait pas récupérer la pierre ») : en Survie, ses éclats vont directement dans la main choisie (sinon l'autre main, une poche…), comme une récolte ; seulement ce qui ne tient pas tombe à côté (avant : tout tombait au sol, souvent caché dans l'herbe).
- **Sac en filet** : jusqu'à **5 kg** (lin, 10 rangées, bretelle en cordelette ; le moins bon : 3,45 kg ; avant 2,5 à 3,5 kg).
- **Créatif** : un objet pris dans le catalogue compte **99** et le reste (il ne diminue pas) ; un **outil, un seul** à la fois ; plus de **pioche de base** dans l'onglet Outils (la pioche en pierre la remplace) ; les outils **ne s'usent pas** (ni barre d'usure).
- **Tresser** : l'éclat tranchant n'est plus pris tout seul : il est **proposé** (« Facultatif : un éclat tranchant ») ; choisi, on tresse deux fois plus vite ; sans lui, à la vitesse normale. Recliquer dessus le laisse de côté.

Tests réussis : inventory, inventory_more, sac, crafting, carnet, prototype, shortcuts_selection, tools, fiche_outil, history_resume (+ tests juridiques).
À tester : casser de la pierre (sol, rocher) avec la pioche en pierre en Survie ; Créatif : le 99 dans les cases, un outil ; tresser avec et sans éclat.

## 0.0.8.23 — Enlever soi-même les feuilles : R les fait tomber en tas (20 au plus, à la taille de l'arbre), à ramasser avec R ; plus aucune feuille ne disparaît toute seule
Version locale (2 sur 4 depuis la publication de 0.0.8.21). Génération inchangée (version 33). Demandes de l'utilisateur (« il faut qu'on enlève nous-mêmes les feuilles », « d'abord les feuilles tombent et on peut les récupérer avec R », « elles restent de la même taille », « quand le tas a 20 feuilles, un nouveau tas apparaît », code léger).
- **R sur une branche, une tige ou un arbre couchés qui ont leurs feuilles** : elles tombent au sol, en tas, là où elles étaient ; le morceau reste couché, sans feuilles (elles ne le portent plus). **R encore** : il se défait en bois, comme avant (le bois visé en main). Un arbre abattu aussi (avant : « trop gros »).
- **Tas de feuilles** : 20 feuilles au plus ; des feuilles qui tombent près d'un tas pas plein le complètent d'abord, puis un nouveau tas. Un tas est fait des plaques du feuillage de son arbre, même image et même taille (58 cm pour le noisetier, 70 cm pour le pommier, 62 cm pour le pin, 1,1 m pour le tilleul). Une tige de noisetier : environ 250 feuilles, 13 tas.
- **Objet « Feuilles »** (Feuilles de pommier, de noisetier, de tilleul ; Aiguilles de pin) : R sur un tas les prend toutes (celles qui tiennent). Légères mais encombrantes : 1,5 g et 25 ml la feuille (un tas : 30 g, 0,5 L ; 60 par main, 20 par poche). Icône par arbre ; dans la main, un petit tas. Pas encore d'usage.
- **Plus aucune feuille ne disparaît toute seule** : un morceau couché garde ses feuilles jusqu'à ce qu'on les fasse tomber (avant : peu de feuilles, et il devenait du bois, feuilles disparues). Seul un morceau sans aucune feuille devient tout seul son bois (le pied nu d'un arbre abattu). Un bout feuillu d'une seule pièce qui devient du bois laisse tomber ses feuilles en tas ; un rameau garde les siennes.
- **R vise une branche couchée comme pour la couper**, brindilles comprises (avant : seulement sa pièce principale, et rien sous 6 cm d'épaisseur). La plus proche passe en premier : un bâton sous une branche se ramasse en visant à côté.
- **Léger** : tous les tas d'une même essence et d'une même grandeur sont dessinés ensemble ; ils sont comptés à part (au plus 600 : le plus ancien tas part, jamais un autre objet). Mesuré (petite fenêtre) : 61 morceaux couchés effeuillés, 215 tas : 443 dessins par image au lieu de 497 avec leurs feuilles, aucune image au-delà de 17 ms ; faire tomber les feuilles d'une branche : 6 à 11 ms.
- Sauvegarde : les morceaux sans feuilles (« nus » des coupes) et les tas (objets au sol, avec leur nombre de feuilles) ; les anciens mondes s'ouvrent comme avant.

Tests réussis : feuilles (25, nouveau), bois (25), tree_fall, tree_stress, inventory, inventory_more, trees, sticks, fibers, plantes_inventaire, death, sac, return_orb, prototype, hands_eat, bras, history_resume (+ tests juridiques). Mesure : tools/mesure_coupe.gd (étape 4, feuilles).
À tester : couper une branche, R (les feuilles tombent en tas), R sur un tas (dans la main), R sur la branche nue (bois) ; un arbre abattu ; l'icône et le tas en main ; sur le Web.

## 0.0.8.22 — Bûches et bâtons à la taille qu'ils avaient sur l'arbre ; une branche coupée tombe telle qu'elle est ; le bois d'un morceau, c'est toutes ses pièces
Version locale (1 sur 4 depuis la publication de 0.0.8.21). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Bout « ultra fin » par moments** (signalé sur les tiges de noisetier) : une tige ou un tronc droit était mesuré dans une tranche horizontale de **tout** l'arbre ; selon l'endroit, elle prenait l'anneau d'une tige ou d'une petite branche voisine. Mesuré : une tige de 21 cm donnait une bûche finissant à 3,3 cm (au lieu d'environ 8). Maintenant chaque pièce est mesurée sur ses propres triangles, tous les 10 %, et le bois au sol suit la droite la plus proche de ces mesures (écart de 5 % au plus sur tous les arbres). Le temps de coupe vise la même mesure.
- **Branche coupée** sur un arbre debout : elle tombe telle qu'elle est (ses petites branches, ses feuilles), en tournant pour se coucher, puis se pose et **reste couchée avec ses feuilles, même petite** (demande de l'utilisateur) ; une tige de noisetier aussi, même maigre (avant : en dessous de 10 % des feuilles du buisson, elle devenait du bois en tombant).
- **Recoupée, seul le bout coupé change** (signalé par l'utilisateur : en recoupant un petit bout d'une tige de noisetier couchée, tout le reste perdait ses feuilles et devenait des bâtons à plat). Cause : un morceau couché qui portait moins de 10 % des feuilles de **tout** l'arbre devenait son bois ; une tige en porte à peine 10 % du buisson, une branche moins encore. Maintenant une branche ou une tige garde ses feuilles et sa taille tant qu'il lui reste au moins 10 % des **siennes** ; coupée au milieu, ses deux moitiés aussi ; seul un bout d'une seule pièce (bâton, rameau avec ses feuilles) devient son bois. Une petite branche de côté coupée sur une branche couchée devient son bois tout de suite (un rameau garde ses feuilles).
- **Arbre abattu** : une branche coupée tombe entière elle aussi, avec ses feuilles, comme sur un arbre debout (choix de l'utilisateur ; avant : tout de suite des bâtons posés à plat, ses feuilles disparues). R la défait en bois. Une branche ne blesse que si elle tombe de plus de 30 cm (pleinement dès 1,5 m) : celles d'un arbre abattu, déjà presque au sol, ne font rien.
- **Le bois d'un morceau, c'est toutes ses pièces** : chaque pièce (tronc ou tige, branches, rameaux) devient son propre bois, à sa vraie longueur et à ses vraies épaisseurs, là où elle était, gros bout vers le pied. Avant : seulement la pièce principale (une branche de pommier de 8 pièces, 8 m de bois, devenait un seul bâton de 2,8 m). Les racines restent avec la souche. Les pièces fines (moins de 4 cm) avec des feuilles : des rameaux.
- **R sur une branche couchée** : elle se défait en ses bois au sol, et celui qu'on vise vient en main (s'il n'est pas trop lourd ; sinon il reste au sol). Une tige de noisetier aussi (comme une branche) ; un arbre abattu avec sa couronne : « coupez-le d'abord ».
- **Une branche qui tombe blesse** en Survie celui qui est dessous, comme un arbre, mais une branche fine bien moins (en proportion de son épaisseur sous 10 cm ; une grosse branche de pommier : environ −23).
- **Plus de gels à chaque coupe** (signalé par l'utilisateur : « les perf sont horribles » après 2 arbres ; mesuré : une coupe gelait le jeu de plus en plus longtemps, 42 ms à la 1re puis 0,56 s à la 27e sur le même arbre, et recouper un morceau couché jusqu'à 1,2 s). Cause : la taille de chaque morceau était recomptée sur tous les triangles, pour chaque coupe déjà faite, 4 à 5 fois par coupe. Maintenant (tree_parts.gd : index par modèle, taille de chaque coupe gardée, morceau de chaque triangle lu pièce par pièce), mêmes résultats exactement (vérifié sur 25 000 triangles) : **une coupe 14 à 23 ms, toujours**, recouper 12 à 23 ms. La pose d'un morceau ne mesure plus le sol que sous lui (avant : ± la hauteur de tout l'arbre, jusqu'à 6 000 mesures) : image la plus longue à l'arrivée d'une branche 8 ms (avant 56 ms).
- **Moins de dessins** : petits morceaux couchés sans ombre et dessinés jusqu'à 70 m ; faces coupées et fruits sans ombre (avec 38 morceaux couchés : 460 dessins par image au lieu de 612 ; aucune image au-delà de 17 ms). Outil de mesure : tools/mesure_coupe.gd.
- **Tige couchée sur le sol, jamais dedans** (signalé par l'utilisateur : une tige de noisetier était vraiment dans le sol ; mesuré : son axe jusqu'à 46 cm sous le sol en pente, 11 cm sur le plat, le modèle écrasé contre le sol). Un morceau couché repose maintenant comme un objet rigide sur ses vrais appuis, mesurés sous lui : son bois ne passe jamais sous le sol, quelle que soit la pente ; ses feuilles s'écrasent un peu (12 cm au plus) puis le portent, selon combien il y en a dessous ; ses branches ne le font pencher que de 20° de plus (au-delà, elles plient).
- **Pointes fines** au sol (jusqu'à 5 % du gros bout, avant 20 %).
- Dessin : les bois au sol sont groupés par objet, essence et pointe (plus par « forme », qui ne change rien à un cylindre) : bien moins de séries à dessiner.
- CLAUDE.md : fenêtre ouverte par Claude plus discrète (petite, sans bord, dans le coin en bas à droite, sans clavier ni souris).
- Pas changé : en main, le bois reste montré raccourci (10 cm, 50 cm) ; il serait de toute façon trop lourd au-delà.

Tests réussis : bois (25, nouveau ; dont les mêmes morceaux qu'avant sur 25 000 triangles, la tige couchée sur le sol, et la tige recoupée qui garde ses feuilles et sa taille), tree_fall, tree_stress, sticks, trees, fibers, health, death, inventory, optimisation, menu_style, prototype, history_resume (+ tests juridiques). Captures (fenêtre discrète) : branche de pommier pendant la chute et ses 8 bois au sol ; tige de noisetier couchée puis recoupée.
À tester : couper des tiges de noisetier et des branches (pommier, tilleul), comparer la taille avant / après ; recouper un petit bout d'une tige couchée (le reste garde ses feuilles), puis la couper au milieu ; la ramasser avec R.

## 0.0.8.21 — Sac en filet : cordelette, Nouer, 4 cases de plus sur l'épaule, deuxième sac dans l'inventaire ; tresser plus vite avec un éclat ; corrections (troncs en double, mains blanches sur le Web, noms)
Version locale (1 sur 4 depuis la publication de 0.0.8.20). Génération inchangée (version 33). Issue #207 et demandes de l'utilisateur.
- **Cordelette** (O + F → Tresser) : 3 ficelles du même type tressées ensemble (plus épaisse qu'une ficelle, trop fine seule pour un sac).
- **Nouer** (O + F, nouvelle action) : 4 cordelettes du même type pour les mailles (main gauche), 1 cordelette ou 1 liane pour la bretelle (main droite) ; clic gauche maintenu, une rangée de mailles toutes les 0,8 s, de 6 à 10 rangées (relâcher pour finir). Il faut donc 15 ficelles (45 fibres).
- **Sac porté** : il va tout de suite sur l'épaule ; ses 4 cases sont les **cases 7 à 10** de la barre. On se sert d'un objet du sac comme d'une poche (case choisie), **même la main pleine** (l'animation de la main qui va au sac viendra plus tard, #250). Charge : 2,5 à 3,5 kg selon la fabrication (lin, 10 rangées, bretelle en cordelette : 3,5 kg), 10 L. Les poignées de terre, de sable… et les fibres passent entre les mailles.
- **Deuxième sac** : ses 4 cases sont dans l'inventaire (O + I), sur une ligne au-dessus des mains (dessin du sac à gauche). Les deux places de sac de l'**Équipement** marchent : poser un sac (tenu à la souris) pour le porter, cliquer un sac vide pour l'enlever.
- Le sac se voit sur le personnage (hanche, vue F4) et au sol ; à la mort, il tombe avec ce qu'il contient (sauf si le monde garde les objets). Barre de charge du sac en bas à droite. Sauvegarde : format 4 (les anciens mondes : sans sac).
- **Fiche de fabrication** du sac (cordelettes, rangées, bretelle, conseils) et de la **branche fendue** (essence, bois vivant ou mort, souplesse, mesures : quel manche elle fera).
- **Carnet de route** : Éclat (récolte des fibres deux fois plus rapide, bien expliqué) → Cordelette → Sac en filet ; à mains nues, un conseil pendant la récolte (une fois par minute au plus).
- **Tresser deux fois plus vite** (1,5 s) avec un éclat tranchant sur soi (main, poche ou sac).
- **Après Assembler**, l'outil assemblé reste dans la main gauche et on passe à Ficeler.
- Corrections : un **tronc posé** (porté à deux mains, l'autre main choisie) restait aussi en main (en double) ; **mains trop blanches sur le Web** (rendu Compatibility : peau et objets tenus assombris, mesuré sur captures : avant #ffffff, PC #dcc1a0) ; **noms dans les cases** complets (« Branche fendue de noisetier », « Tête de pioche en silex ») ; **éclats** plus grands en main et au sol.

- **Tailler** : la tête taillée arrive dans la première main, l'éclat dans l'autre (avant : l'éclat était dans la main choisie, son nom s'affichait en bas).

Tests réussis : sac (35, nouveau), crafting, inventory, inventory_more, carnet, fiche_outil, tools, bras, plantes_inventaire, death, hands_eat, sticks, menu_style, prototype, history_resume (+ tests juridiques). Mains sur le Web : captures en rendu Compatibility sur PC (peau #c7b096 au lieu de #ffffff).
À tester : récolter des fibres, tresser ficelles puis cordelettes, Nouer un sac, l'utiliser (cases 7 à 10), en faire un deuxième, l'enlever dans l'Équipement ; vue F4 ; les mains sur le Web.

## 0.0.8.20 — Paramètres du monde : la date de création et sa version, la dernière ouverture, le temps de jeu, le mode de jeu et la version de la génération
Version locale (la publication de 0.0.8.14 à 0.0.8.20 attend l'utilisateur). Génération inchangée (version 33). Demande de l'utilisateur.
- **Paramètres du monde** (liste des mondes, ⚙️) : en plus du nom, du mode, de la graine et de la taille : la date de création et la version qui a créé le monde, la dernière ouverture (date, version) et le nombre d'ouvertures, le temps de jeu, le mode de jeu (Créatif, Survie) et la version de la génération (comme Informations du monde, F3).

Tests réussis : world_mode, developer_return, world_options, world_stats, world_info, prototype, history_resume (+ tests juridiques).
À tester : Mes mondes → ⚙️ sur un monde ancien et un monde récent.

## 0.0.8.19 — Carnet de route en arbre : la case Départ au centre, les commandes à gauche, ce qu'on récupère en haut, ce qu'on fabrique à droite (jusqu'à la hache et la pioche), du plus facile au plus difficile, cases reliées par des lignes, vue qu'on déplace et qu'on rapproche ; clic de la molette en Créatif aussi sur le sol, une plante, un arbre ; « Poche vide » au lieu de « Main vide »
Version locale (la publication de 0.0.8.14 à 0.0.8.19 attend l'utilisateur). Génération inchangée (version 33). Demandes de l'utilisateur (le carnet de 0.0.8.16 ne correspondait pas).
- **Carnet de route en arbre** (scripts/carnet.gd, carnet_ui.gd) : la case **Départ** au centre ; **à gauche** les commandes (se déplacer, inventaire, actions, fabrication, manger, jeter), **en haut** ce qu'on récupère (cailloux, fibres, branche, terre et sable, plantes), **à droite** ce qu'on fabrique (ficelle, éclat, tête taillée, fendre, assembler, puis la hache un peu plus haut et la pioche un peu plus bas). En bas : rien pour l'instant.
- **Du plus facile au plus difficile** : plus une case est avancée, plus elle est loin du centre dans sa branche. Chaque case : une image et deux ou trois mots ; des lignes les relient (vertes une fois faites).
- **Un clic sur une case : ses détails**, à droite (touches, explication, « À faire maintenant » ou « Plus tard : d'abord … »). Les cases faites : bord vert et ✓ ; celles qu'on ne peut pas encore faire : plus pâles.
- **Vue** : on la déplace en glissant avec la souris, la molette rapproche ou éloigne ; à l'ouverture, le Départ au milieu. Réinitialiser, coches enregistrées par monde, O + C et le menu Échap : comme avant.
- **Clic de la molette** (signalé par l'utilisateur : il ne faisait rien) : il prenait seulement un objet posé au sol ; en Créatif, il prend aussi ce qu'on vise dans le monde : la matière du sol (une motte sur l'herbe), une plante, un tronc d'arbre, la pierre d'un rocher, dans la case choisie.
- **Poche vide** : en Survie, une poche vide choisie affiche « Poche vide » (avant : « Main vide »).
- Aspect propre à OrbMeka (bleu-violet, cases arrondies, départ au centre avec ses branches) : pas l'écran d'un autre jeu.

Tests réussis : carnet (31), plantes_inventaire (18), inventory, inventory_more, shortcuts_selection, menu, pause, controls, key_combos, prototype, history_resume (+ tests juridiques).
À tester : O + C, glisser et la molette dans le carnet, cliquer les cases ; en Survie, faire une ficelle et voir la case se cocher et la ligne devenir verte.

## 0.0.8.18 — Fiche de fabrication de chaque outil : chaque étape notée (bien, moyen, à améliorer) avec son effet, et des conseils pour un meilleur outil ; bouton « Fiche de fabrication » sur les détails d'un outil ou d'une tête
Version locale (5 : la publication de 0.0.8.14 à 0.0.8.18 attend l'utilisateur, absent). Génération inchangée (version 33). Issue #246.
- **Fiche de fabrication** (Inventory.tool_report, inventory_ui.gd) : pour une hache ou une pioche (à ficeler ou ficelée) et une tête taillée. Ouverte par le bouton « Fiche de fabrication » des détails (« + » sur la case, ou D + T) ; Fermer ou Échap.
- **Chaque étape** : pierre de la tête (silex bien, calcaire à améliorer), taille de la tête (grande, moyenne, petite), bois du manche (vivant ou mort), souplesse (2 ou 3 : bien), lien (lin bien, ortie moyen, herbe et liane à améliorer), tours de ficelle (8 : bien) ; avec son effet sur la vitesse et le nombre de coups, d'après les vraies règles des outils (0.0.8.10).
- **Résumé** : combien de fois plus vite elle coupe le bois ou casse la pierre, ses coups neuve (300 au mieux) et ceux qui restent.
- **Conseils** : « Pour un meilleur outil : … » (silex, grande pierre, branche vivante, souplesse 2 ou 3, ficelle de lin, 8 tours) ; le meilleur outil : « Rien à améliorer ».

Tests réussis : fiche_outil (11, nouveau), inventory, inventory_more, tools, crafting, prototype, history_resume (+ tests juridiques).
À tester : fabriquer une hache (O + F), puis « + » ou D + T sur elle, « Fiche de fabrication ».

## 0.0.8.17 — Bras et mains animés à la première personne : la main serre ce qu'elle tient, creuse en griffe, s'ouvre pour poser, attrape en ramassant, serre et tire en récoltant, porte le fruit à la bouche ; doigts animés pour tailler, fendre, assembler, tresser et ficeler
Version locale (4 sur 4 : à publier, mais pas avant que l'utilisateur, absent, ait regardé 0.0.8.14 à 0.0.8.17). Génération inchangée (version 33). Issue #224.
- **La main du jeu a des poses** (sources_blender/main/generer_main.py, dans Blender) : prise (serrer), griffe (creuser), ouverte (poser), pince (pouce et index), en formes de mélange du même modèle ; le jeu passe de l'une à l'autre en douceur (scripts/first_person_hand.gd).
- **Au repos, elle serre ce qu'elle tient** : un caillou, un fruit, une tête, une orbe (prise) ; des fibres, une ficelle, une plante (pince) ; un outil, du bois (prise forte) ; une poignée de matière (un peu).
- **Gestes** : creuser ou casser à la main (griffe qui gratte vers soi), poser (main ouverte qui pousse), ramasser (R, molette : elle s'avance ouverte, se ferme, revient), récolter et arracher (elle serre et tire), manger (le fruit monte vers la bouche, petits mouvements).
- **Fabrication (O + F)** : les doigts suivent les gestes : tresser (les deux mains pincent, la droite roule), tailler (la main qui frappe serre son caillou), fendre (les deux mains serrent), assembler (la tête pincée glisse dans la fente), ficeler (la droite pince la ficelle en tournant).
- **Reste à faire** (#224, #225) : les bras des personnages vus de derrière et de devant (F4) et ceux des autres personnages. Leurs modèles n'ont pas encore de squelette : il faut les préparer dans Blender (personnages.blend).
- Plante et motte de gazon tenues en main (0.0.8.15) : maintenant visibles dans la main.

Tests réussis : bras (13, nouveau), crafting, hands_eat, breaking, inventory, inventory_more, fibers, plantes_inventaire, tools, fixes_089, carnet, views, prototype, history_resume (+ tests juridiques).
À tester : regarder ses mains en jouant : tenir un caillou, des fibres, un outil ; creuser à la main, poser, ramasser (R, molette), récolter (R), manger une pomme ; fabriquer (O + F) chaque action.

## 0.0.8.16 — Carnet de route (O + C, ou le menu Échap) : les commandes en cases avec leurs détails, le chemin des premiers outils (de la ficelle à la hache et la pioche), tout se coche quand c'est fait, bouton Réinitialiser ; message la première fois dans un monde ; l'aide de l'inventaire passe dans le carnet
Version locale (3 sur 4). Génération inchangée (version 33). Issue #208, décrite par l'utilisateur.
- **Carnet de route** (scripts/carnet.gd, carnet_ui.gd) : O + C (Contrôles → Inventaire, modifiable) ou le bouton « Carnet de route » du menu Échap ; Échap ou O + C le ferme. Un grand panneau bleu-violet sur le jeu assombri.
- **À gauche, les commandes** en cases (image, nom, touches) : se déplacer, ouvrir l'inventaire, ouvrir la fabrication, changer d'action (B + T), ramasser, récolter des fibres, récupérer des matériaux, planter, manger, jeter. Un clic : **les détails au milieu**. L'aide de l'inventaire y est maintenant (l'inventaire garde une ligne qui y renvoie).
- **À droite, le chemin des premiers outils**, de haut en bas : cailloux → fibres → tresser une ficelle → tailler un éclat → tailler une tête → ramasser une branche → la fendre → assembler → ficeler une hache, puis une pioche.
- **Tout se coche** quand c'est fait : une case quand on a fait la chose (ouvert l'inventaire, mangé…), une étape quand on a l'objet sur soi (Survie). Un petit message à chaque coche. **Réinitialiser** (deux clics, on confirme) efface tout pour recommencer. Enregistré par monde (joueur.json « carnet »).
- **La première fois** qu'on entre dans un monde : « Pour ouvrir le Carnet de route… appuyez sur O + C (aussi dans le menu Échap) ».

Tests réussis : carnet (19, nouveau), inventory, inventory_more, controls, key_combos, controls_groups, menu, pause, pause_settings, crafting, optimisation, hands_eat, plantes_inventaire, world_save, shortcuts_selection, death, prototype, history_resume (+ tests juridiques).
À tester : O + C et le menu Échap, cliquer les cases, faire une ficelle en Survie et voir l'étape se cocher, Réinitialiser ; à plusieurs tailles de texte.

## 0.0.8.15 — Plantes et gazon dans l'inventaire : arracher une plante entière, la replanter (elle repousse après avoir été coupée), motte de gazon (l'herbe repousse où on la pose) ; clic de la molette : prendre l'objet visé en main ; onglet Plantes du Créatif réparé
Version locale (2 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur : issues #239 et #238, onglet Plantes buggé.
- **Onglet Plantes du Créatif** : il montrait la grille de l'inventaire (depuis 0.0.8.4, la grille était encore comptée comme 6e onglet) ; il montre maintenant ses objets, la grille reste le dernier onglet.
- **Plantes entières** (ortie, lin, herbes longues) : clic gauche maintenu 1,2 s sur une plante, en mode « Casser / Arracher » (elle tombe au sol) ou « Casser / Récupérer des objets » (dans la main) ; l'ortie pique à mains nues. R donne toujours les fibres (la plante reste, coupée).
- **Planter** : clic droit « Poser » avec la plante en main, dans la terre ou l'herbe (pas dans le sable, la pierre ou sous l'eau). Une plante plantée, coupée (R), **repousse** après 10 minutes de jeu.
- **Gazon** : « Récupérer des matériaux » (R + I, ou le mode du clic gauche) sur l'herbe donne une **motte de gazon** (450 g ; l'herbe disparaît là, la terre est dessous) ; posée (clic droit) sur la terre, l'herbe repousse autour, même sur un sol creusé.
- **Créatif** : onglet Plantes avec les trois plantes et la motte, à poser où on veut.
- **Clic de la molette** (#238, Contrôles → Inventaire, modifiable) : l'objet visé au sol (ou un caillou, un fruit) va dans la main ; Survie : comme Ramasser (s'il reste de la place) ; Créatif : toujours dans la case choisie, ce qui y était part dans la grille.
- Tout est enregistré dans objets.json (plantes arrachées, plantées, repousse, gazon posé).

Tests réussis : plantes_inventaire (17, nouveau), inventory, inventory_more, fibers, plants, lawn_ring, controls, key_combos, controls_groups, hands_eat, crafting, breaking, world_save, shortcuts_selection, prototype, history_resume (+ tests juridiques).
À tester : en Survie, arracher une ortie (ça pique), la replanter, la couper, attendre 10 minutes de jeu ; prendre une motte sur l'herbe et la poser sur un trou de terre ; la molette sur un objet au sol (Survie et Créatif).

## 0.0.8.14 — Plus fluide sur les petits PC et nouvelles images des menus : feuilles et écorce allégées (mipmaps), détails fins du sol simplifiés au loin, fuite d'objets corrigée, taille de la carte des ombres au choix (512 à 8192 ; Performance 1024), qualité Performance proposée une fois sur un PC lent, console de mesure du Web ; images du menu des actions (B + T) et de la fabrication (O + F) faites dans Blender avec la main du personnage, nouvelles main et poche de l'inventaire
Version locale (1 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur : un rapport d'optimisation (mémoire, processeur, carte graphique, chargement ; les PC bon marché d'abord), rangé hors du dépôt (..\rapport-optimisation-0.0.8.14.md) ; issue #247 (images des menus).
- **Mesuré d'abord** (nouveaux outils tools/mesure_gpu.gd et tools/mesure_memoire.gd ; module scripts/diagnostic.gd : cacher une sorte de choses, couper un effet, essayer un réglage), sur la Radeon 610M (PC bon marché) et la RTX 4070 : c'est la carte graphique qui limite, surtout les feuilles sans mipmaps, la grande carte des ombres, l'anticrénelage et les détails fins du sol.
- **Feuilles et écorce avec mipmaps** : bien plus léger pour les petites cartes graphiques, et plus calme au loin.
- **Détails fins du sol** (grains, miettes, fibres, reflets) remplacés par leur moyenne entre 14 et 24 m : identique de près, à peine différent au loin.
- **Taille de la carte des ombres** : nouveau choix dans Paramètres → Vidéo → Jeu : 512, 1024, 2048, 4096 ou 8192 (rien entre deux) ; Performance 1024, Équilibré 2048, Beauté 4096 ; 4096 au plus sur le Web. Anciens réglages : la taille de leur qualité (elle reste la même).
- **Qualité conseillée** : sur un PC trop lent pour sa qualité (moins de 30 images par seconde en jouant), une seule fois, le jeu se met en pause et propose la qualité Performance, ou de garder la sienne (retenu dans menus.json).
- **Mémoire** : fuite corrigée (une zone vide du terrain gardait un objet jamais libéré : 200 à l'ouverture, 1 500 après un tour du monde en vol) ; les copies du terrain des fils de calcul oublient les colonnes déjà calculées ; relevés du lointain limités à 400. Rien ne grossit sans fin en explorant.
- **Résultat** (Radeon 610M, temps de la carte graphique par image ; départ, forêt, lac, rivière) : Performance 36 → 13, 59 → 18, 23 → 20, 61 → 16 ms ; Équilibré 52 → 25, 92 → 44, 83 → 42, 88 → 32 ms.
- **Console de mesure du Web** (scripts/web_diagnostic.gd) : dans la console de Chrome, window.orbmeka (aller à un endroit, cacher, montrer, mesurer).
- **Images des menus** (#247) : faites dans Blender (sources_blender/menus/generer_images_menus.py) avec les modèles et les couleurs du jeu (sortis par tools/modeles_menus.gd) : les 8 cases du menu des actions (B + T, un peu plus grandes : 54 points, avant 46), les 5 actions de la fabrication (O + F), la main (le pouce à sa place) et la poche de l'inventaire. Même angle, même lumière, contour fin ; la main est celle du jeu, dans la couleur de peau du personnage (3 versions). Images des objets inchangées (choix de l'utilisateur).

Tests réussis : optimisation (23, nouveau), action_menu, hands_eat, inventory, inventory_more, crafting, menu_style, settings_files, display_settings, quality, menu, workers, web_speed, loading_screen, perf_guard, terrain_visuals, smooth_terrain, zones, world_consistency, prototype, history_resume, views, appearance, game_mode, fixes_089, tools (+ tests juridiques).
À tester : sur le PC bon marché, la fluidité en Performance et le message « Le jeu est lent… » (une seule fois, en Équilibré) ; Paramètres → Vidéo → Taille de la carte des ombres ; B + T, O + F et l'inventaire en Survie (main, poche) en petit et en grand texte, avec chaque couleur de peau ; sur le Web, la console window.orbmeka.

## 0.0.8.13 — Plusieurs cœurs : le terrain et le lointain calculés sur d'autres cœurs (PC et Web), monde ouvert et découvert plus vite, exactement le même monde ; version Web avec fils (SharedArrayBuffer)
Version publiée (4 sur 4, avec 0.0.8.10 à 0.0.8.12). Génération inchangée (version 33). Rapports de mesures Web ; demande de l'utilisateur : les PC bon marché aussi.
- **Fils de calcul** (scripts/terrain_workers.gd) : 2 au plus (PC selon ses cœurs, Web 2). Chacun prépare **sa propre copie du terrain** (même graine) et calcule les hauteurs et les surfaces des colonnes, et les relevés du lointain. Le fil principal ne monte plus que les morceaux, l'herbe, les arbres et les objets.
- **Toujours le même monde** : mêmes nombres que le fil principal, vérifiés (hauteurs, surfaces, lointain ; générations 20, 28 et 33). Une colonne changée par le joueur (ou sa voisine) reste calculée par le fil principal, avec ses changements.
- **Corrigé en route** : le tirage des montagnes était partagé par toute la génération (avec plusieurs fils, le monde aurait changé) : un tirage par terrain maintenant.
- **Mesuré (PC)** : ouverture d'un monde 3,3 → 2,5 à 2,8 s (rendu du Web : 4,1 → 3,2 s, puis 3,5 → 2,6 s) ; en marchant en forêt, travail de fond du fil principal 4,1 → 1,7 s, temps du jeu par image 13,9 → 10,0 ms ; monde entièrement construit aussitôt après la traversée (avant 0,7 s d'attente).
- **Pourquoi 2 au plus** : à 3, les fils se gênent entre eux et gênent le fil principal (14,4 ms par image). La graine se prépare un peu plus lentement quand les copies se préparent en même temps (1,3 → 1,6 s), largement rattrapé ensuite.
- **Mémoire** : environ 60 Mo par copie (PC : 310 → 450 Mo).
- **Web** : export avec fils (SharedArrayBuffer obligatoire sur la page itch.io) ; sans l'option, le jeu ne démarre pas. Actions GitHub : modèle Web avec fils installé.
- Tests sans fenêtre : 1 fil de calcul par test (plusieurs tests à la fois sur la même machine).

Tests réussis : workers (20, nouveau), loading_screen, perf_guard, web_speed, zones, smooth_terrain, surface_job, world_consistency, world_save, loaded_edge, fly, terrain_visuals, forests, plants, lawn_ring, cliff_fall, breaking, sticks, trees, tree_fall, tree_stress, water, swim, coordinates, step_over, developer_return, death, custom_generation, world_options, world_management, catalog_restart, web_save, rock_place, reach, folds, quality, views, prototype, history_resume, menu, fibers, return_orb (+ tests juridiques).
À tester : la version Web avec fils (page d'essais) : démarrage, ouverture d'un monde, saccades en marchant et en vol, mémoire (Gestionnaire de tâches de Chrome) ; sur PC, rien ne doit changer à l'œil.

## 0.0.8.12 — La barre de la fabrication (O + F) exactement à la place de la barre du jeu, mêmes cases ; coût des ombres sur le Web mesuré
Version locale (3 sur 4), publiée avec 0.0.8.13. Génération inchangée (version 33). Rapport de mesures Web 0.0.8.11.
- **Fabrication (O + F)** : la barre des mains et des poches (Créatif : la barre d'objets) a les mêmes cases et la même place que la barre du jeu, en bas au centre de l'écran (avant : plus petite, centrée sous la scène, donc décalée). Poussée à droite seulement si elle toucherait le panneau ; la scène s'arrête au-dessus.
- **Ombres sur le Web, mesurées** (PC, rendu Compatibility, au bord du lac) : avec les ombres, environ 50 dessins de plus par image (les arbres, pour la carte des ombres), pas un second dessin de tout. Les 35 ms de plus mesurées sur la Radeon 610M ne viennent donc pas d'un second passage ; rien n'est changé pour l'instant.

Tests réussis : web_speed (13), crafting, fixes_089, tools, fibers (+ tests juridiques).
À tester : O + F en Survie et en Créatif, à plusieurs tailles de fenêtre : la barre ne doit plus bouger en ouvrant la fabrication.

## 0.0.8.11 — Web plus rapide : monde ouvert sans gel (shaders préparés derrière l'écran de chargement, avec et sans ombres), terrain sans ombre projetée, inventaire et fabrication prêts d'avance, retour au départ immédiat, noisetiers solides, plantes nettes au loin, fabrication sans barre en double ni flou en gros pixels
Version locale (2 sur 4). Génération inchangée (version 33). Rapport de mesures Web 0.0.8.9 (Chrome, Radeon 610M) ; demande de l'utilisateur : les PC bon marché (~320 CHF) aussi.
- **Mesuré d'abord** (PC, rendu du Web, nouvel outil tools/mesure_ouverture.gd) : l'ouverture n'a presque pas grossi depuis 0.0.7.25 (4,1 → 4,5 s) ; le temps perdu sur le Web venait du monde dessiné pour rien derrière l'écran de chargement et des shaders préparés tous d'un coup la première fois.
- **Chargement (Web)** : derrière l'écran, la caméra ne dessine que les petites copies du préchauffage ; chaque sorte de modèle est préparée à son tour (4 par image, 1 seule après une image lente), puis un second passage pour tout ce qui a été construit, puis tout encore une fois **ombres du soleil dans l'autre état** ; aussi les mains, outils, orbe, fibres, liane, ficelle, têtes, la lueur des orbes (Survie). 80 ms de travail par image (avant 40), graine 100 ms (avant 60).
- **Inventaire et fabrication** préparés derrière l'écran de chargement (dessinés une fois, invisibles) : plus de saccade à la première ouverture.
- **Ombres** : le terrain, le sol, les cailloux et les petits objets au sol ne projettent plus d'ombre (ils les reçoivent toujours), **sur le Web et sur PC** ; arbres, rochers et personnages en projettent. L'herbe et les plantes n'en projetaient déjà pas.
- **Lueur des orbes** estompée au-delà de 20 à 28 m ; **orties** : plantes de chaque colonne gardées (avant : recalculées pour 9 colonnes toutes les 0,5 s).
- **Résolution 3D** : sur le Web, toujours 100 % (en dessous, c'était plus lent).
- **Bugs** : fabrication (O + F) sans barre d'objets en double (fond pris deux images plus tard), flou doux et lissé, panneau avec une marge ; noisetiers : toutes les tiges solides (12 collisions au plus, tiges d'abord : la caméra n'y entre plus) ; plantes nettes au loin (images avec mipmaps) ; « Revenir au point de départ » : les 3 × 3 colonnes autour construites aussitôt, avec arbres, herbe et plantes.
- **Pas changé** : le plafond de 60 images/s du Web. Le code de Godot ne fait pas d'attente active sur le Web (il saute les appels du navigateur) ; l'enlever ferait dessiner jusqu'à 240 images/s sur un écran 240 Hz.

Tests réussis : web_speed (12, nouveau), loading_screen, trees, fibers, plants, inventory, inventory_more, crafting, death, return_orb, display_settings, quality, web_fixes, perf_guard, sticks, hands_eat, tools (+ tests juridiques). Mesures hors écran en rendu Compatibility : ouverture 4,2 à 5,2 s sur PC, aucune image lente après l'arrivée.
À tester : sur le Web (Chrome, petite carte graphique) : durée d'ouverture d'un monde (1re fois après la mise à jour et ensuite), images par seconde en Équilibré et Beauté (ombres), 1re ouverture de l'inventaire et de O + F ; l'aspect des collines sans ombre projetée et des plantes au loin.

## 0.0.8.10 — Les outils servent : la hache coupe le bois 3 fois plus vite (troncs jusqu'à 1 m), la pioche casse la pierre 4 fois plus vite avec des éclats et creuse la terre 2 fois plus vite ; ils s'usent (50 à 300 coups selon leur fabrication), barre verte à rouge, puis cassent
Version locale (1 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur (#202).
- **Hache en pierre** en main (Survie) : couper, abattre et recasser le bois **3 fois plus vite** ; troncs et branches jusqu'à **1 m** d'épaisseur (40 cm à mains nues).
- **Pioche en pierre** : la **pierre 4 fois plus vite**, avec **2 éclats** de sa pierre par sous-cellule (et les rochers, les cailloux) ; la **terre, le sable, le gravier 2 fois plus vite**.
- **Qualité** (0,8 à 1,25) : grande tête, silex, bois sain, beaucoup de tours : un peu plus rapide.
- **Usure** : 2 coups par seconde de travail accéléré par l'outil ; un outil neuf a de **50** (petite tête de calcaire, bois mort, liane, 4 tours) à **300 coups** (grande tête de silex, bon manche, ficelle de lin, 8 tours). **Barre en haut de la case** : verte (neuf) → jaune → orange → rouge. À 0, l'outil **casse** : sa tête et son manche (branche fendue) tombent à ses pieds, réutilisables.
- **Détails** (D + T, survol) : « Usure : 120 coups restants sur 300 ».

Tests réussis : tools (14, nouveau), crafting, fixes_089, breaking, sticks, tree_fall, trees, rock_place, smooth_terrain, cliff_fall, hands_eat, fibers, health, world_save, inventory, inventory_more (+ tests juridiques). Capture hors écran : barres d'usure.
À tester : abattre un gros arbre à la hache, casser de la pierre à la pioche (éclats), user un outil jusqu'à la casse, les durées (trop lentes ou trop rapides ?).

## 0.0.8.9 — On prend exactement ce qu'on vise ; objets couchés sur les pentes ; arracher l'herbe avec R ou le clic gauche (nouveau mode « Casser / Arracher ») ; ficelage en croix sur la tête et outils bien tenus ; effet de dégât selon sa force ; inventaire, fabrication et menu B + T en bleu-violet
Version publiée (4 sur 4, avec 0.0.8.6 à 0.0.8.8). Génération inchangée (version 33). Corrections et demandes de l'utilisateur (#242).
- **Visée** (bug) : les fibres, l'herbe arrachée, la liane, la ficelle et les outils posés avaient une zone de visée invisible d'un mètre : on prenait souvent eux à la place de ce qu'on visait. Chaque objet a maintenant une zone à sa vraie taille (une boîte le long du manche pour les outils) ; on prend le plus proche au centre du viseur. Un R court qui ramasse n'arrache plus l'herbe derrière.
- **Pentes** (bug) : un objet posé se couche sur la pente (avant : à plat, à moitié dans le sol).
- **Herbe** : R maintenu l'arrache enfin (le sol herbeux d'origine n'était pas reconnu) ; clic gauche maintenu 0,6 s : mode **« Casser / Arracher »** (nouveau, B + T) : l'herbe arrachée reste au sol ; mode « Casser / Récupérer des objets » : elle est ramassée.
- **Ficelage** réaliste : tours serrés sous la tête et **bandes en croix par-dessus la tête**, des deux côtés.
- **Outils en main** (bug : la pioche était de travers) : manche dressé vers l'avant, tête en haut, la main sur le bas du manche.
- **Effet de dégât** proportionné (#242) : une piqûre, à peine ; une grosse chute ou un arbre, rouge marqué, plus long, vraie secousse.
- **Couleurs** : inventaire, fabrication et menu B + T en **bleu-violet** (Paramètres et menu Échap inchangés). Menu B + T : **toutes les cases de la même largeur**, noms longs sur deux lignes.

Tests réussis : fixes_089 (11, nouveau), action_menu, crafting, fibers, hands_eat, health, death, return_orb, inventory_more (seul), inventory (seul), breaking, sticks, rock_place, tree_fall, world_save, web_save, lawn_ring (+ tests juridiques). Captures hors écran : outils en main, menu B + T, inventaire.
À tester : ramasser exactement ce qu'on vise parmi plusieurs objets ; poser sur une pente ; arracher l'herbe (R, et les deux modes du clic gauche) ; l'aspect du ficelage.

## 0.0.8.8 — Les orties piquent (en marchant dedans, en les arrachant, en les tressant) ; un éclat tranchant à tailler soi-même, qui récolte deux fois plus vite (1,5 s au lieu de 3 s) ; arracher l'herbe ; la fabrication en images, avec les vraies mains et ce qui reste à faire ; cases gris bleuté
Version locale (3 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Orties** (Survie) : **marcher dedans** pique tant qu'on y reste (1 point toutes les 0,5 s, effet rouge, « Les orties piquent ! ») ; **arracher** une ortie à mains nues : −10 (coupée avec un éclat en main : −3) ; **tresser** des fibres d'ortie : −1 par seconde.
- **Récolte** : **3 s à la main** (avant 1 s), **1,5 s avec un éclat** dans une main.
- **Arracher l'herbe** du sol : R maintenu **0,6 s** en visant l'herbe : elle disparaît sur environ 45 cm autour (enregistré, « herbe_arrachee ») ; l'**herbe arrachée reste au sol**, ramassable (pas encore d'usage) : pour retrouver ce qui est tombé dans l'herbe.
- **Tailler** : **2,5 fois plus de coups** (13, 15, 20 pour une tête de taille 3, 4, 5) ; 3e forme **« Éclat tranchant »** : **8 coups**, une pierre de taille 2 à 5 qui perd une taille (la 2 est entièrement utilisée).
- **Fabrication** : les **actions en images** (tresser, tailler, fendre, assembler, ficeler), le nom au survol et dessous ; le texte dit **ce qui reste** (« encore 8 coups ») et **combien on en a** (« Vous avez 2 têtes de pioche ») ; en Survie, les objets choisis **vont dans les cases des mains** (1 : gauche, 2 : droite ; ce qu'elles tenaient va à sa place, dans une poche ou au sol) ; **ce qui est fabriqué va dans la première main** (ce qu'elle tenait passe dans la deuxième, sinon une poche, sinon au sol).
- **Cases** de l'inventaire, de la barre et de la fabrication : **fond gris moyen un peu bleuté** (les objets sombres se voient).

Tests réussis : crafting (47), fibers (33), hands_eat, return_orb, death, health, inventory (seul), inventory_more, lawn_ring, plants, forests, world_save, web_save, sticks, interface_info, layout_lines (+ tests juridiques). Capture hors écran : fabrication en images, cases gris bleuté.
À tester : marcher dans des orties, arracher l'herbe et retrouver un objet, tailler un éclat, récolter avec un éclat en main ; les images des actions (assez claires ?).

## 0.0.8.7 — Tout à sa vraie taille : vue à 60° par défaut (mains toujours visibles), têtes et outils plus grands, cailloux 2,5 fois plus lourds et moins enfoncés, poches à 1 kg ; inventaire plus grand aux noms entiers ; poser en continu (manger en visant le vide) ; liane plus grande, récoltée en 3 morceaux
Version locale (2 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur (#243, #244, #245).
- **Vue à 60°** par défaut (avant 75° : environ 106° en largeur, tout paraissait plus petit et plus loin qu'en vrai ; les mesures du monde, elles, étaient justes). Toujours réglable (Vidéo → Jeu, 50 à 110°). **Les mains, les bras et la pioche se placent selon le champ de vision** : toujours visibles.
- **Tailles (#245)** : tête de hache 15, 18, 22 cm (taille 3, 4, 5), tête de pioche 18, 22, 26 cm et plus épaisse ; en main, plus de réduction à 7 cm (15 cm au plus), outils à 70 % de leur taille (avant 45 %), bois jusqu'à 10 cm d'épaisseur et 50 cm de long (20 cm à deux mains). Pommes et noisettes inchangées.
- **Cailloux** 2,5 fois plus lourds (125 g à 5 kg, tailles 1 à 7), **moins enfoncés** dans le sol (on voit leur vraie taille) ; **poches : 1 kg** (avant 500 g).
- **Inventaire** plus grand : cases 58 au lieu de 48 (barre : 52 au lieu de 46), plus espacées ; **noms entiers sur deux lignes** (#244), un peu plus petits ; « + » plus petit.
- **Poser en continu (#243)** : clic droit maintenu en visant une surface : l'objet en main est posé à répétition (intervalle de pose, réglable). Un fruit : visant une surface, il est posé ; visant le vide (le ciel, rien à portée), il est mangé ; mode « Manger » (B + T) : il mange toujours, ne pose jamais.
- **Liane** : plus grande (4 m, boucles d'environ 55 cm) ; un tilleul en donne **3 morceaux** : la liane du tronc raccourcit à chaque récolte et disparaît au dernier (enregistré : « lianes_recoltees »).
- Corrigé : un silex (ou une pierre) posé n'avait pas sa couleur pendant sa petite chute ; le bois paraissait trop petit en main.

Tests réussis : hands_eat (27), fibers (24), crafting (40), inventory (106, seul), inventory_more, return_orb, death, health, settings_files, pause_settings, sliders, display_settings, layout_lines, interface_info, breaking, rock_place, sticks, tree_fall, world_save, views, body, appearance (+ tests juridiques). Captures hors écran : mains à 60°, inventaire du Créatif.
À tester : l'impression de taille à 60° ; les noms dans l'inventaire (Survie, objets longs, plusieurs tailles de fenêtre, Web) ; poser des noisettes en continu et manger en regardant le ciel ; récolter une liane 3 fois.

## 0.0.8.6 — Première hache et première pioche en pierre (O + F) : fendre une branche avec un éclat, y glisser la tête, la ficeler (3 ficelles ou 1 liane, 4 à 8 tours) ; chaque outil garde sa fabrication ; tressage réaliste en spirale entre les mains et vraie liane de 3 m
Version locale (1 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur (#211, #145).
- **Fendre** (O + F) : une **branche** de 2 à 5 cm d'épaisseur et de 40 cm à 1 m (pas pourrie ; morte : acceptée, moins bon outil plus tard) et un **éclat**, **clic gauche maintenu 4 s** : la main droite enfonce l'éclat par petits coups ; la branche devient **« Branche fendue de … »**. L'éclat reste.
- **Assembler** : une branche fendue et une tête, **un clic** : la tête glisse dans la fente : **Hache (ou Pioche) à ficeler**.
- **Ficeler** : l'outil à ficeler et **3 ficelles du même type** ou **1 liane** (lien grossier) ; **clic gauche maintenu** : un tour toutes les 0,6 s, chaque tour se voit sur le manche ; **relâcher pour finir** (4 tours au moins, 8 au plus) : **Hache en pierre** ou **Pioche en pierre**.
- **Détails des outils (#145)**, au survol ou avec D + T : tête (pierre, taille), manche (essence, bois mort, épaisseur × longueur, souplesse, âge), lien et nombre de tours, poids.
- **Modèles faits en code** : manche (écorce de son arbre), tête taillée, tours du lien ; en main (en travers de la paume) et couchés au sol ; icônes. Créatif : hache et pioche en pierre dans l'onglet Outils (et le catalogue dans la fabrication).
- **Tresser** (demande de l'utilisateur : l'ancienne animation n'était pas réaliste) : les 3 brins sont **tendus entre les deux mains** et **s'enroulent en spirale**, de plus en plus serrés, pendant que la main droite roule.
- **Liane** (demande de l'utilisateur : petit anneau parfait, perdu dans l'herbe) : une vraie liane d'environ **3 m**, enroulée en **boucles irrégulières** d'environ 40 cm, avec des **feuilles** ; **300 g, 0,4 L** (dans une main, pas dans les poches).
- Les outils ne coupent ni ne cassent encore plus vite : en 0.0.8.8 (avec leur usure).

Tests réussis : crafting (40), fibers, hands_eat, return_orb, death, inventory, inventory_more, sticks, world_save, web_save, tree_fall, controls_groups (+ tests juridiques). Captures hors écran : liane et pioche au sol, hache en main, tresser, ficeler (4 tours).
À tester : fendre, assembler et ficeler à la souris ; l'aspect des outils en main et au sol ; la liane dans l'herbe ; D + T sur une hache.

## 0.0.8.5 — Fabrication à la main (O + F) : tresser 3 fibres en une ficelle de 33 cm, tailler un silex ou un calcaire (5, 6 ou 8 coups) en tête de hache ou de pioche avec un éclat tranchant, dans une petite scène avec ses deux mains et ses cases ; et la main qui tire la plante en récoltant
Version publiée (4 sur 4, avec 0.0.8.2 à 0.0.8.4). Génération inchangée (version 33). Demandes de l'utilisateur (#211, #213).
- **O + F** (Contrôles → Inventaire, modifiable) ouvre la **fabrication** ; Échap, « Fermer » ou O + F la ferment. Le monde est figé derrière (dernière image floutée, sans l'interface ; la 3D du monde n'est plus dessinée : léger, aussi sur le Web).
- À gauche : l'**action** (Tresser, Tailler ; Fendre, Assembler, Ficeler grisées « bientôt »), puis les **objets possibles** pris dans les mains et les poches (Créatif : aussi le catalogue) : un clic les met dans une main. À droite : une petite scène avec **les deux mains** et ce qu'elles tiennent ; en bas, **les cases habituelles** (mains et poches), à jour en direct.
- **Tresser** : 3 fibres du même type, **clic gauche maintenu 3 s** dans la scène (anneau ; les mains se rapprochent et tournent) : **1 ficelle de 33 cm** de ce type (Ficelle d'ortie, de lin, d'herbe).
- **Tailler** : un caillou **percuteur** (main gauche) et un **silex ou un calcaire** de taille 3, 4 ou 5 (main droite) ; **tête de hache** ou **de pioche** ; **un clic par coup** (5, 6 ou 8 coups) : la main gauche frappe, des éclats sautent (son), la pierre prend forme à facettes. Résultat : la tête (« Tête de hache en silex », taille petite / moyenne / grande : moins bonne à meilleure) et **un éclat tranchant** de la même pierre ; le percuteur reste. Pas de coup raté pour l'instant.
- Ce qui ne tient pas dans les mains et les poches tombe au sol devant soi. Créatif : têtes dans l'onglet Outils.
- **Fibres** : 10 ml chacune (encombrantes).
- **Récolte** (demande de l'utilisateur) : en maintenant R, la main droite s'avance vers la plante (ou la liane), la saisit et tire par petits coups, puis revient.
- Animations faites en code (pas de Blender) : Blender servira plus tard pour faire bouger les doigts.

Tests réussis : crafting (25, nouveau), fibers (21), hands_eat, death, health, return_orb, inventory, inventory_more, controls, controls_groups, key_combos, shortcuts_selection, pause, interface_info, settings_walk (+ tests juridiques). Captures hors écran : tresser, tailler (5 coups sur 8).
À tester : O + F en jeu, tresser et tailler à la souris, Échap, les cases en bas, la main qui tire en récoltant ; sur le Web, la légèreté de l'écran.

## 0.0.8.4 — Récolte : R maintenu 1 s sur une ortie, du lin ou des herbes longues donne 1 à 3 fibres (la plante reste coupée), sur un tilleul à liane une liane ; et chaque arbre a son âge et sa souplesse, gardés par tout son bois
Version locale (3 sur 4), publiée avec 0.0.8.5. Génération inchangée (version 33). Demandes de l'utilisateur (#213, #228).
- **Fibres** : **R maintenu 1 s** (Créatif : 0,3 s, anneau) en visant une **ortie**, du **lin** ou des **herbes longues** (déjà dans le monde) : **1 à 3 fibres** (Fibre d'ortie, de lin, d'herbe ; même graine : même nombre). La plante reste **coupée** (tige basse), enregistrée ; pas encore de repousse.
- **Liane** : R maintenu en visant le tronc d'un **tilleul à liane** : une **liane** (lien grossier) ; elle disparaît du tronc.
- Dans la case choisie, comme ramasser ; ce qui ne tient pas tombe au sol devant soi. Message « 2 fibres d'herbe récoltées ».
- Objets : icônes (botte de brins, rouleau), petite botte et rouleau en main et au sol ; Créatif : nouvel onglet **Plantes** (après Bois).
- **Bois (#228)** : chaque arbre a son **âge** (1 à 5) et sa **souplesse** (1 à 5), toujours les mêmes pour lui ; tous ses bâtons et troncs les gardent (noisetier plus souple, pin plus raide ; avant : tirés au hasard à chaque morceau).
- Corrections : le lin (touffes serrées) se récolte bien : passer d'une plante à l'autre en visant ne remet plus le temps à zéro ; une plante se vise sous tous les angles, même de haut (le regard doit passer près de sa tige) ; le nom de l'objet pris en main ne s'affiche plus deux fois (seulement en bas, au-dessus de la barre). Orties : au bord des forêts de feuillus et près de l'eau (souvent à plus de 70 m du départ).
- Ensuite : tresser les fibres en ficelle (menu de fabrication O + F, 0.0.8.5).

Tests réussis : fibers (17, nouveau), hands_eat, inventory (seul ; avec d'autres en même temps, il échoue parfois à viser le sol avant le terrain prêt, comme en 0.0.7.35), inventory_more, plants, forests, trees, tree_fall, sticks, world_save, web_save, hands_eat, return_orb, action_timing, lawn_ring (+ tests juridiques). Captures hors écran : herbe longue coupée, fibres en main, icônes.
À tester : récolter des orties, du lin et des herbes longues, une liane sur un tilleul (cœur des forêts de feuillus) ; recharger le monde (plantes toujours coupées).

## 0.0.8.3 — Mains et poches : 2 pommes par main et 3 à deux mains, 5 noisettes par main et 15 par poche (les fruits ne comptent plus en litres dans les mains, une noisette compte 4 ml) ; manger plus simple, dans tous les modes du clic droit : noisette en 0,5 s, on continue en restant appuyé, « Manger » dans B + T ; nom de l'objet pris en main au-dessus de la barre (plus sous les cases) ; orbe de retour plus grande, brillante, qui éclaire autour d'elle
Version locale (2 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Mains** : les objets comptés (pommes, noisettes, cailloux, éclats) ne comptent plus en litres, seulement en nombre : **2 pommes par main, 3 pour les deux mains** (une pile tenue à deux mains, ou 2 + 1) ; **5 noisettes par main, 10 à deux mains** (avant : 8 et 16). Cailloux et éclats : inchangés (4 par main, 8).
- **Poches** : poids et volume comme avant, et **15 noisettes au plus par poche**. Une noisette compte comme une vraie (2 cm, environ 4 ml), quelle que soit sa taille dessinée dans l'arbre (avant : jusqu'à plus de 100 ml, 15 ne tenaient pas). Message : « 5 noisettes au plus dans une main, 10 à deux mains, 15 par poche. »
- **Manger** : noisette en **0,5 s**, pomme en 1 s ; en **restant appuyé**, on mange le suivant (relâcher pour s'arrêter ; on ne pose rien en relâchant).
- **Manger dans tous les modes** du clic droit (Poser, Aplanir, Lisser) : maintenu avec un fruit en main, on mange ; un clic court fait l'action du mode. **Menu B + T** : « **Manger** » au bout de la ligne du clic droit (pomme croquée) : le clic droit mange seulement, il ne pose jamais rien par erreur.
- **Barre d'objets** : plus de nom sous les cases (seulement le poids) ; le **nom de l'objet pris en main** s'affiche au milieu, au-dessus de la barre, 2 s.
- **Orbe de retour** : dessinée plus grande (11 cm au lieu de 7, poids et volume inchangés) pour la voir dans l'herbe ; plus brillante (reflets) ; posée au sol, elle **luit et éclaire autour d'elle** (2,5 m), ce qui la rendra visible la nuit (au plus 16 lumières).

Tests réussis : hands_eat (23, nouveau), return_orb (22), health, death, inventory, inventory_more, action_menu, smooth_terrain, breaking, rock_place, action_timing, interface_info, web_fixes, layout_lines (+ tests juridiques). Capture hors écran : orbe qui éclaire le sable, nom « Noisette » au-dessus de la barre.
À tester : prendre 3 pommes, des noisettes en poche, manger en restant appuyé, « Manger » dans B + T, l'orbe dans l'herbe.

## 0.0.8.2 — Orbe de retour en Survie (200 g, 2 dl, clic droit maintenu : retour au point de départ, puis elle disparaît ; une en poche et une au sol près du départ au début), et un arbre qui tombe blesse : de 15 à 80 points selon sa taille, tout pile dessous, très peu en étant frôlé
Version locale (1 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur (#231, #229).
- **Orbe de retour** (Survie) : boule turquoise lumineuse cerclée d'un anneau doré, 200 g, 2 dl. En main, **clic droit maintenu** 1 s (anneau) : retour au point de départ, puis l'orbe disparaît (usage unique). Clic court : elle est posée au sol ; J la jette ; R la reprend, comme tout objet.
- **Au début** (une fois par monde de Survie) : une orbe dans une poche (au sol à ses pieds si les poches sont pleines) et une deuxième posée au sol à côté du point de départ, en réserve. Les mondes de Survie d'avant la reçoivent à leur première ouverture ; un monde ouvert en Créatif n'en reçoit jamais, même passé ensuite en Survie (Créatif : touche H).
- **Arbre qui tombe** (Survie) : à la fin de sa chute, il blesse celui qui est dessous : de 15 points (petit tronc, 10 cm) à 80 (très gros, 45 cm et plus) ; tout pile sous le tronc, de moins en moins sur le côté, quelques points en étant frôlé (70 cm plus loin), la moitié au plus sous les branches. Le haut d'un arbre coupé debout blesse aussi. Même effet rouge que pour une chute ; message « L'arbre vous est tombé dessus : −N ». À mains nues (troncs de 40 cm au plus) : jusqu'à environ 70.

Tests réussis : return_orb (21, nouveau), death, health, inventory, inventory_more, game_mode, tree_fall, trees, tree_stress, sticks, world_save, web_save, action_timing, breaking, appearance (+ tests juridiques). Capture hors écran : orbe en main et au sol, icône.
À tester : utiliser l'orbe (et la poser, la reprendre), un ancien monde de Survie (orbes données), se faire tomber un arbre dessus de face et de côté.

## 0.0.8.1 — À bout de forces en Survie : petit écran puis retour au point de départ, objets tombés sur place et gardés au sol (ou gardés sur soi, au choix du monde, à la création, dans Paramètres → Monde, défaut dans Paramètres → Survie), et en Créatif retour au départ avec H ou depuis la pause
Version publiée (4 sur 4, avec 0.0.7.34, 0.0.7.35 et 0.0.8). Génération inchangée (version 33). Demandes de l'utilisateur (#205, #188).
- **Vie à 0** (Survie) : écran « À bout de forces… » (rien de gore), souris libérée, bouton **Revenir au départ** : point de départ, vie pleine. Échap et l'inventaire ne font rien pendant cet écran. Quitter pendant l'écran : on revient au départ, vie pleine.
- **Objets à la mort**, propre à chaque monde : **Tombent sur place** (par défaut) : tout ce qu'on porte (mains et poches) tombe, éparpillé autour (jusqu'à 1,2 m), et reste au sol (objets.json), à récupérer ; ou **Gardés**. Choisi à la création du monde, modifiable en partie dans Paramètres → Monde ; le choix proposé à la création se règle dans Paramètres généraux → Survie.
- **Créatif** : **Revenir au point de départ** avec la touche **H** (modifiable, Contrôles → Raccourcis) ou le bouton de la pause (Créatif seulement). En Survie : l'orbe de retour viendra en 0.0.8.2 (#231).
- Rappel : au-delà de 3000 objets posés dans un monde, les plus anciens disparaissent (limite d'avant, ground_items.gd).

Tests réussis : death (21, nouveau), health (28), game_mode, inventory_more, controls, controls_groups, key_combos, shortcuts_selection, settings_files, pause, pause_settings, menu, interface_info, world_management, world_save, custom_world_menu, world_mode, folds, mouse_settings (+ tests juridiques). Captures hors écran : écran de mort, page de création.
À tester : mourir d'une vraie chute, ramasser ses objets tombés, la touche H en Créatif, le choix dans Paramètres → Monde.

## 0.0.8 — Vie en Survie : barre de 100 points en bas à gauche, dégâts de chute au-delà de 4 m (moins sur le sable, rien dans l'eau), vie qui revient lentement, pommes et noisettes à manger (clic droit maintenu), et pomme brune vieillie sans feuille
Version locale (3 sur 4), publiée avec 0.0.8.1. Génération inchangée (version 33). Première version de la série 0.0.8 — Fabrication et survie (#171, #204). Demandes de l'utilisateur.
- **Vie** (Survie seulement, rien en Créatif) : 100 points. **Barre** fine en bas à gauche : contour blanc, rouge vif à gauche, plus clair et transparent vers la droite, le nombre écrit en blanc (100, 95…).
- **Chute** : rien jusqu'à 4 m, puis 8 points par mètre (5 m : −8, 8 m : −32, 12 m : −64, vers 16,5 m : tout) ; 75 % sur le sable ; rien en tombant dans l'eau. La première chute après le passage en Survie ne blesse pas.
- **Dégât** : bord de l'écran rouge un court instant, vue qui tremble un peu, barre qui clignote (pas de sang).
- **Vie qui revient** : 1 point toutes les 3 s, après 6 s sans dégât.
- **Manger** : un fruit en main, **clic droit maintenu** 1 s (anneau) : pomme +15, vieille pomme brune +5, noisette +3. Clic court : le fruit est posé, comme avant. Vie pleine : rien n'est mangé.
- À 0 (en attendant l'écran de mort de 0.0.8.1, #205) : retour au point de départ avec toute sa vie.
- **Pomme brune** (vieille) : icône sans feuille, queue sèche, peau tachée et mate.
- Vie enregistrée dans joueur.json (« vie ») ; ancien monde : vie pleine.
- Test interface_info corrigé : 49 réglages depuis 0.0.7.35 (vitesse de la molette).

Tests réussis : health (27, nouveau), action_timing, inventory, inventory_more, game_mode, fly, swim, jump_profile, step_over, loaded_edge, world_save, web_save, sticks, tree_fall, interface_info, prototype, history_resume (+ tests juridiques).
À tester : l'aspect de la barre et de l'effet rouge, une vraie chute (falaise, sable, lac), manger au clic droit maintenu, l'icône de la pomme brune.

## 0.0.7.35 — Souris tout en haut de Contrôles : sensibilité de la vue (avant dans Paramètres généraux) et nouvelle vitesse de défilement de la molette (25 à 300 %)
Version locale (2 sur 4). Génération inchangée (version 33). Demande de l'utilisateur.
- **Souris** tout en haut de Paramètres → Contrôles (avant les touches) : **Sensibilité de la souris** (rotation de la vue en jeu, 10 à 300 %, déplacée depuis Paramètres généraux, valeur gardée) et **Vitesse de défilement** (nouvelle) : distance parcourue à chaque cran de la molette dans les menus, les listes et l'inventaire, de 25 à 300 % (100 % : vitesse d'origine, un huitième de la zone visible par cran).
- Sur une barre réglable, la molette garde son rôle ; une zone en butée laisse défiler la zone autour.

Tests réussis : mouse_settings (6, nouveau), sliders, folds, settings_files, controls, controls_groups, menu, pause_settings, custom_world_menu, menu_sounds, character_voices, inventory, inventory_more (+ tests juridiques). inventory a échoué une fois avec 15 tests en même temps (visée du sol avant le terrain prêt), réussi seul : fragile sous charge, sans lien.
À tester : la molette dans les menus, l'Historique et l'inventaire, à 50 % et à 200 %.
## 0.0.7.34 — Monde ouvert en 4 s au lieu de 7,5 sur PC (montré dès que les 9 × 9 colonnes autour sont prêtes, le reste se construit en jouant), et sur le Web le clic dans le jeu lui donne le clavier (itch.io), avec « Cliquez dans le jeu » et la pause quand la souris est libérée
Version locale (1 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Chargement plus court (PC)** : l'écran de chargement attendait toute la vue (289 colonnes). Maintenant, sur PC, le monde est montré dès que les **9 × 9 colonnes autour** sont faites, avec leurs arbres, leur herbe, l'horizon et les shaders ; le reste de la vue se construit en jouant. Les colonnes proches passent d'abord, puis leurs détails et l'horizon. Deux fois plus de travail par image derrière l'écran (80 ms, graine 100 ms). Mesuré 3 fois sur ce PC : **4,0 s au lieu de 7,5 s**. Le Web garde l'attente de toute la vue (saccades sinon, mesures 0.0.7.25).
- **Clavier sur le Web (itch.io)** : la personne pouvait tourner la tête à la souris, mais aucune touche ne répondait. Le jeu tourne dans un cadre venant d'un autre site, et Godot empêche le clic normal : dans certains navigateurs, le clavier restait à la page itch.io. Maintenant, chaque clic dans le jeu lui donne le clavier (export Web). Pas reproduit dans le navigateur intégré (il donne le clavier de toute façon) : à confirmer avec la personne.
- **« Cliquez dans le jeu pour jouer (souris et touches) »** au centre de l'écran quand la souris n'est pas capturée en jeu (les touches du jeu ne répondent que souris capturée).
- **Web : la souris libérée ouvre la pause** : le navigateur garde la première pression d'Échap pour libérer la souris ; le jeu ne la recevait pas.

Tests réussis : loading_screen (avec 4 vérifications de plus), prototype, menu, smooth_terrain, inventory (+ tests juridiques). Mesures de l'ouverture sur PC (fenêtre hors écran).
À tester : ouvrir un monde sur PC (vue lointaine qui se complète en jouant, fluidité) ; sur le Web (itch.io, Firefox ou Safari si possible) : touches et Échap après un clic.
## 0.0.7.33 — Le sol d'origine ne glisse plus en chaîne au bord d'un précipice (seul ce qui est posé ou déplacé glisse ; sans rien dessous, tout tombe encore), et une chute refait ses zones ensemble, sans ramer
Version publiée (4 sur 4, avec 0.0.7.30 à 0.0.7.32). Génération inchangée (version 33). Signalé par l'utilisateur.
- **Cause** : la règle du talus (le sable glisse dès 1 m de vide à côté, la terre dès 1,5 m) valait aussi pour le sol d'origine, alors que les falaises de la graine sont plus raides : un geste près du bord réveillait un point, qui glissait et réveillait son voisin, en chaîne le long de la falaise. Mesuré : 1 578 glissements pour 40 bords réveillés.
- **Corrigé** : le sol d'origine (jamais changé) ne glisse plus en talus ; il tombe seulement s'il n'a plus rien dessous (le petit plafond de terre d'environ 1 m tient toujours). Ce qui est posé ou a déjà bougé glisse comme avant (un tas de sable s'étale). Mesuré : 0 glissement.
- **Moins de lag pendant une chute** : les zones touchées sont refaites ensemble, au plus toutes les 0,45 s et quand tout est retombé (avant : à chaque cran, toutes les 0,15 s).
- Les mondes existants ne changent pas (rien d'enregistré n'est modifié).

Tests réussis : cliff_fall (5, nouveau), smooth_terrain, rock_place, prototype, web_save, loaded_edge (+ tests juridiques ; tous les autres par l'Action Dev).
À tester : creuser et poser au bord d'une falaise, sur sable et sur terre ; une grande chute (fluidité).
## 0.0.7.32 — Terre posée sur un rocher qui le touche enfin (avant : jusqu'à 1 m de vide dessous), et qui tombe quand elle dépasse du bord
Version locale (3 sur 4). Génération inchangée (version 33). Issue #216, signalée par l'utilisateur (capture).
- **Cause** : la terre prenait la case de 50 cm au-dessus du point visé, et, en geste de 2 ou 4, les cases voisines restaient à la hauteur du centre alors que le rocher descend sur les côtés ; un appui artificiel les tenait en l'air. Mesuré : 20 sous-cellules sur 47 à plus de 10 cm du rocher, jusqu'à 1,06 m.
- **Corrigé** : sur le dessus d'un rocher, d'un caillou ou d'un bloc, chaque sous-cellule du geste se pose sur la surface sous son propre centre ; quand le dessous de la terre resterait plus de 3 cm au-dessus, une sous-cellule de joint (cachée dans le rocher) comble le vide. Mesuré : 3 cm au plus.
- **Bord du rocher** : ce qui dépasse n'a plus d'appui artificiel et tombe au sol.
- **Survie** : les joints comptent (une poignée chacun), jamais plus que ce qu'on tient. Sur le sol lisse et sur les côtés d'un rocher : rien ne change.

Tests réussis : rock_place (7, nouveau), smooth_terrain, prototype, inventory, inventory_more (+ tests juridiques). Captures avant / après.
À tester : poser de la terre sur un rocher (petits et grands gestes, sur le dessus et près du bord).
## 0.0.7.31 — Glisser pour partager un tas (bouton gauche : parts égales, bouton droit : un par case), clic droit qui pose un seul objet et ne vide plus la case, D + E supprime tout le tas (Créatif), D + T : détails de l'objet en main, « + » du Créatif : détails de ce qu'on a, variantes en haut, J avec l'un ou l'autre Ctrl
Version locale (2 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Glisser l'objet tenu** : bouton gauche maintenu sur plusieurs cases (cadre jaune, part affichée « +2 ») : au relâchement, le tas est **réparti à parts égales** ; le reste de la division reste en main. Bouton droit maintenu : **un objet par case**. Une case d'un autre objet est sautée ; en Survie, une case trop lourde ou trop pleine aussi. Pris en appuyant puis glissé sur une case : posé comme un clic.
- **Clic droit** sur une case : avec un objet tenu, en pose **un seul** ; sans rien tenir, **ne fait rien** (avant, en Créatif, il vidait la case). Sur un objet du haut (Créatif) : toujours dans la première case libre.
- **D + E (Créatif)** : supprime **tout le tas** en main (en jeu) ou tenu / sous la souris (inventaire). En Survie, rien n'est supprimé (poubelles plus tard).
- **D + T** : toujours les détails de l'**objet en main** : en jeu, l'inventaire s'ouvre dessus ; dans l'inventaire, l'objet tenu par la souris, sinon la case en main. D + T de nouveau ou Échap : referme.
- **« + » du Créatif** : sur les objets qu'on a (barre, grille), **seulement leurs cartes de détails** ; sur les objets du haut, **seulement les variantes** (et le « + » seulement s'il y en a).
- **J + Ctrl** (gauche ou droit) : tout le tas au sol, en jeu et dans l'inventaire.
- Note juridique : partager un tas en glissant est une mécanique générique (risque faible, accepté par l'utilisateur).

Tests réussis : inventory_more (53), inventory, controls, controls_groups, key_combos, shortcuts_selection, menu (+ tests juridiques).
À tester : le glisser à la souris (gauche et droit, parts « +N », cadre jaune), clic droit avec un tas, D + T en jeu et dans l'inventaire, D + E en Créatif.
## 0.0.7.30 — Détails de chaque objet en Créatif (cartes au « + »), « − » rouge pour refermer, cartes de Survie plus compactes, J pour jeter au sol partout (inventaire et Créatif compris), D + E pour supprimer en Créatif, D + T pour les détails, Ctrl droit pour tout le tas
Version locale (1 sur 4). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Créatif : détails de chaque objet** : le « + » est maintenant sur tous les objets (ceux du haut, de la grille et de la barre). Il ouvre d'abord les **cartes de détails** sur toute une ligne (un tas : une carte par objet, au plus 12, puis « … et N autres »), puis les variantes.
- **« − » pour refermer** : une fois ouvert, le « + » vert devient un « − » blanc gras sur fond rouge.
- **Cartes plus compactes** (Survie et Créatif) : petite image, le nom en haut, puis **deux détails par ligne**, le poids toujours en dernier ; tous les détails, un par ligne, au survol de la carte.
- **J (Jeter, au sol)** : en jeu, en Survie et **en Créatif** ; **dans l'inventaire** aussi : l'objet tenu par la souris, sinon celui de la case sous la souris, sinon rien. Un objet à la fois (le dernier pris). La zone Jeter et le lâcher hors de la fenêtre font aussi tomber l'objet au sol en Créatif. Objet illimité (Créatif) : une copie tombe, il reste.
- **D + E (Supprimer, Créatif seulement)** : en jeu et dans l'inventaire, l'objet disparaît sans rien faire tomber. En Survie, rien n'est supprimé.
- **D + T (Détails)** : ouvre ou ferme les détails de l'objet sous la souris (avant : D seul, qui ne fait plus rien dans l'inventaire).
- **Ctrl droit + J** ou **Ctrl droit + D + E** : tout le tas. Ces touches sont modifiables dans Contrôles → Inventaire.
- Pas fait : erreur passagère « PackedVector3Array » vue dans les tests (sans lien avec ce lot) : à chercher.

Tests réussis : inventory_more (47), inventory, controls, controls_groups, key_combos, shortcuts_selection, menu (+ tests juridiques).
À tester : l'aspect du « − » rouge et des cartes compactes, les cartes du Créatif dans la grille (au-dessus des variantes), J et D + E sous la souris, D + T, Ctrl droit + J / D + E au clavier (en jeu, D fait aussi un petit pas à droite).
## 0.0.7.29 — Mode Survie ou Créatif choisi à la création (Survie par défaut), bouton « + » sur les objets de l'inventaire (toutes les variantes en Créatif, tous les détails en Survie), jeter un objet (zone Jeter, hors de la fenêtre, touche J en Survie)
Version publiée (4 sur 4, avec 0.0.7.26 à 0.0.7.28). Génération inchangée (version 33). Demandes de l'utilisateur.
- **Création d'un monde** : choix Survie / Créatif (Survie par défaut), modifiable ensuite dans les réglages du monde. Les mondes existants ne changent pas.
- **Bouton « + »** en haut à droite des cases de l'inventaire (fond vert, « + » blanc ; jamais sur la barre du jeu) : il ouvre une **ligne complète juste sous la case**, le reste descend ; fermée dès que la souris quitte la case et ses lignes. **D** sur une case : ouvre (reste ouvert) ; **D** ou **Échap** : ferme (Échap ferme d'abord les sous-possibilités, puis l'inventaire).
  - **Créatif** : toutes les variantes : bois de chaque essence en 7 tailles × 5 états (jeune, adulte, vieux, mort, pourri) × 5 souplesses (175), cailloux en 7 tailles, pommes en 3 tailles × 5 couleurs ; à prendre comme les objets du haut. La zone des objets **défile** (barre jaune bien visible), au plus la moitié de l'écran.
  - **Survie** : une carte par objet porté du même genre (tous les bois, tous les cailloux…), mains et poches, avec tous ses détails, un par ligne.
- **Ordre fixe des détails** (accepté) : nom, longueur, épaisseur (gros → petit bout), forme, état (vert, mort, pourri), souplesse, âge, note de manche ; puis taille, couleur, diamètre, coups ; **poids toujours en dernier**.
- **Jeter** : zone « Jeter » avec une croix, sous la barre à droite, et lâcher l'objet **hors de la fenêtre** de l'inventaire. Créatif : il disparaît ; Survie : il tombe au sol devant soi. **Touche J** (Survie, modifiable dans Contrôles → Inventaire) : jette l'objet en main, un à la fois.
- Pas fait : erreur passagère « PackedVector3Array » vue deux fois dans les tests (sans lien avec ce lot) : à chercher.

Tests réussis : inventory_more (23, nouveau), inventory (106), game_mode, controls, menu, custom_world_menu et les tests touchés (18) (+ tests juridiques). Captures : variantes du Créatif avec défilement, cartes de détails en Survie.
À tester : le « + » et la touche D à la souris, jeter en lâchant hors de la fenêtre, J en Survie, création d'un monde en Survie.
## 0.0.7.28 — Herbe et plantes de nouveau sur toute la distance (seulement 9 colonnes depuis 0.0.7.25), pierres deux fois plus rapides à mains nues, rochers et cailloux cassables à mains nues en Survie
Version locale (3 sur 4). Génération inchangée (version 33). Signalé par l'utilisateur.
- **Herbe et plantes** : depuis 0.0.7.25, elles n'apparaissaient que sur les 9 colonnes autour du point d'arrivée (au-delà, la file des détails était vidée juste après la mise en file) ; un trou creusé faisait apparaître l'herbe d'un seul carré. Corrigé : toute la distance de l'herbe est de nouveau remplie, les plus proches d'abord.
- **Pierres deux fois plus rapides** à mains nues (Survie) : pierre et charbon 10 s, calcaire 7,5 s, pierre sombre et silex 15 s par sous-cellule (avant 20, 15 et 30 s).
- **Rochers à mains nues** (Survie) : en maintenant le clic, une sous-cellule du rocher à la fois, avec la durée de sa pierre (10 s, calcaire 7,5 s), sans rien récupérer.
- **Cailloux à mains nues** (Survie) : 5 s en maintenant, sans éclats.
- Toujours avec la pioche (Créatif) : morceaux et éclats comme avant.

Tests réussis : lawn_ring (nouveau), smooth_terrain (171 : pierre 10 s, rocher, caillou), inventory et les tests touchés (14) (+ tests juridiques).
À tester : ouvrir un monde et regarder l'herbe à 4 zones ; en Survie, casser un rocher et un caillou à mains nues.
## 0.0.7.27 — Durées de cassage selon la matière (Survie : creuser en maintenant, la pierre à mains nues en 20 s sans rien récupérer, gestes plus grands plus rapides), Créatif : tout en 0,3 s, pierre et rochers à mains nues
Version locale (2 sur 4). Génération inchangée (version 33). Issue #217.
- **Survie, à mains nues** : on creuse en maintenant le clic ; durée par sous-cellule de 50 cm : neige 0,3 s, sable et aiguilles 0,4, boue 0,5, terre 0,6, gravier 0,8, argile 1 s ; **pierre 20 s**, calcaire 15 s, pierre sombre et silex 30 s, une sous-cellule à la fois et **sans rien récupérer** ; Roche-mère jamais. Changer de cible recommence ; anneau de chargement au-delà de 0,5 s.
- **Gestes plus grands** (demande de l'utilisateur) : la somme des sous-cellules × 0,8 pour chaque groupe de 4 (4 sous-cellules : 80 %, plus tard 8 : 64 %…).
- **Bois** : comme avant (2,5 s par 10 cm d'épaisseur, 40 cm au plus), bois mort, pourri et vert depuis 0.0.7.26.
- **Créatif** : tout au rythme du clic (0,3 s), pierre, cailloux et rochers compris, à mains nues (la pioche reste dans les Outils) ; bois en 0,3 s (avant 1 s).
- Plus tard, avec les outils : pioche ÷ 6 sur la pierre (avec des morceaux), pelle ÷ 3 sur la terre, hache ÷ 4 sur le bois. Cailloux et rochers en Survie : toujours avec une pioche.

Tests réussis : smooth_terrain (pierre 20 s, ordre des matières, gestes × 0,8, Créatif à mains nues), inventory (creuser en maintenant), et les tests du cassage (13) (+ tests juridiques).
À tester : en Survie, creuser terre, sable et pierre en maintenant (anneau), changer de cible ; en Créatif, casser la pierre et un rocher à mains nues.
## 0.0.7.26 — Branches mortes au sol dans les forêts (rares ailleurs), rejets de noisetier à casser en maintenant, qualités du bâton et note de manche, longueurs affichées avant de recasser un bâton
Version locale (1 sur 4). **Génération 33** (nouveaux mondes seulement ; les mondes existants ne changent pas). Issue #212.
- **Branches mortes au sol** : placées selon la graine, beaucoup en forêt (environ une tous les 5 m²), rares ailleurs (une fois sur 4 sous un arbre seul), jamais dans l'eau. Chacune a l'essence de l'arbre le plus proche, 30 à 90 cm de long, 1,5 à 5 cm d'épaisseur, droite ou tordue, saine ou pourrie. Montrées à 3 zones autour du joueur ; ramassées avec R ; seules celles ramassées ou recassées sont enregistrées (objets.json).
- **Rejets de noisetier** : 2 à 5 tiges droites au pied de chaque noisetier (60 à 150 cm, 1,5 à 3 cm) ; cassés en maintenant le clic (2 s, bois vert ; 0,3 s en Créatif), ils tombent au sol (« Rejet de noisetier »).
- **Qualités visibles** dans le détail d'un bâton : longueur, épaisseur, droit ou tordu, sain, mort ou pourri, et la note de manche (excellent, bon, moyen, mauvais : un bon manche est droit, sain, 40 à 70 cm, 2 à 4 cm ; noisetier excellent, pommier bon, pin et tilleul moyens).
- **Recasser un bâton au sol** : en le visant, les deux longueurs qu'il donnerait et le temps (« Casser ici : 32 cm et 41 cm (0,3 s) ») ; bois mort 2,5 fois plus vite, pourri plus vite encore, rejet vert 1,5 fois plus lent. Le repère à la molette viendra en 0.0.8.
- Branches et rejets ajoutés par la file de fond (une colonne à la fois, 2 ms au plus).
- Pas fait : herbe haute qui cache les branches (à voir en jouant), couleur du bois mort (comme l'écorce de son essence).

Tests réussis : sticks (19, nouveau), inventory (105), custom_generation, world_save, prototype, breaking, history_resume et les tests touchés (+ tests juridiques). perf_guard : « le monde suit en courant » échoue aussi sans ces changements (pic d'un arbre à 42 ms, déjà là) : à revoir. Captures : rejets au pied d'un noisetier, branches dans une forêt de pins.
À tester : ramasser des branches mortes avec R, casser un rejet en maintenant, recasser un bâton (longueurs affichées), qualités dans l'inventaire.
## 0.0.7.25 — Terrain creusé et place du joueur enregistrés sur le Web, rouvrir un monde sans image figée (toute la vue prête derrière l'écran de chargement), troncs et grosses branches solides, Résolution 3D à 100 % sur le Web, herbe et plantes après la surface, pause plus légère, modèles d'arbres plus légers à télécharger
Version publiée (4 sur 4). Génération inchangée (version 32). D'après le troisième rapport de mesures Web (Chrome, Radeon 610M).
- **Sauvegarde Web** : le terrain creusé ou posé est enregistré 0,5 s après (oublié avant : un trou perdu même 10 s après), ainsi que la place du joueur dès qu'il a bougé de 8 m.
- **Rouvrir un monde sans image figée** : derrière l'écran de chargement, même la colonne du joueur passe par la file (avant : 1,7 s figées en forêt dans Chrome) ; l'écran reste jusqu'à ce que toute la vue proche soit construite, herbe, plantes, arbres et lointain compris (30 s au plus) : plus de saccades juste après l'arrivée. Rendu Web sur ce PC, monde rouvert en forêt : 6,8 s, pire image 0,08 s, ensuite 15 ms au pire.
- **Troncs et grosses branches solides** : une collision par tige principale et par grosse branche basse (8 au plus par arbre), tirée des branches calculées d'avance : la caméra n'entre plus dans les arbres à plusieurs tiges.
- **Résolution 3D à 100 % sur le Web** (mesures : 75 % y était le plus lent, 60 % ne gagnait presque rien) ; le réglage reste dans Vidéo. Les préréglages Web de 0.0.7.24 sont repris à 100 %.
- **Herbe et plantes après la surface** quand on se déplace : la surface et sa collision d'abord, les détails ensuite (les plus proches d'abord) ; en vol rapide, moins d'arrêts « Chargement du terrain… ».
- **Pause** : le flou calculé une seule fois (image réduite) au lieu de chaque image.
- **Feuilles contre la caméra** : effacées entre 12 et 40 cm (avant 25 et 80 cm : la trame se voyait trop).
- **Sol simplifié** : bord des couches de terre de nouveau irrégulier (sans lui, bandes droites tous les mètres).
- **Téléchargement** : modèles d'arbres importés sans ombres séparées ni éclairage précalculé (inutilisés) : 16,7 → 9,0 Mo ; branches et modèles identiques (vérifié : les arbres coupés des mondes existants sont relus pareil).
- Gardé tel quel (demande de l'utilisateur) : les ombres. Pas fait : anticrénelage et saturation (coût incertain), coupe d'un arbre.

Tests réussis : web_save (10), quality (26), loading_screen, trees (tiges solides, branches enregistrées = calculées) et les tests touchés (43) (+ tests juridiques).
À tester : sur le Web (Claude Code web) : réouverture d'un monde en forêt, vol rapide, sauvegarde après un trou creusé ; sur PC : passer entre des tiges de noisetier et sous des branches basses de pommier (on peut s'y cogner la tête).

## 0.0.7.24 — Plus de vide en vol rapide, ouverture d'un monde sans gel (préparée derrière l'écran de chargement), réglage Résolution 3D, Web : Équilibré et Beauté moins loin, sauvegarde Web 0,5 s après un changement, pause figée, relief au-delà du bord du monde, feuilles effacées contre la caméra
Version locale (3 sur 4). Génération inchangée (version 32). D'après le deuxième rapport de mesures Web (Chrome, Radeon 610M).
- **Plus de vide en vol rapide** : quand une colonne proche attend, le terrain a trois quarts du temps et le lointain le reste (avant : tout pour le terrain ; en vol, le lointain n'avançait plus et le paysage disparaissait).
- **Ouverture d'un monde sans gel** : le monde s'ouvre derrière l'écran de chargement (fond uni, accueil 3D retiré) et y prépare ses 8 colonnes autour, ses arbres et ses shaders (quelques-uns par image) ; il est montré quand tout est prêt (30 s au plus). Rendu Web sur ce PC : 2,6 s en tout, pire image 0,23 s (mesures Web avant : jusqu'à 19 s figées à la première ouverture). Barre 2 fois plus rapide (60 ms par image).
- **Résolution 3D** (Paramètres → Vidéo, demande de l'utilisateur) : 50 à 100 % ; l'interface reste nette. Sur le Web : 60 % en Performance, 75 % en Équilibré et Beauté ; PC : 100 %.
- **Web : Équilibré et Beauté moins loin** (accord de l'utilisateur) : 6 zones et +10, 8 zones et +16 (Beauté à 16 zones y passait sous 9 images par seconde). Les défauts affichés dans Vidéo sont ceux du Web.
- **Anciens réglages Web** (ancienne Performance) repris en nouvelle Performance au lieu de Personnalisé.
- **Sol simplifié et densité de l'herbe** appliqués tout de suite en jeu (avant : à la prochaine ouverture).
- **Travail de fond** : budget calculé sur l'image sans lui (il ne s'emballe plus, 90 à 110 ms par image mesurées), 15 ms au plus sur le Web.
- **Sauvegarde Web** 0,5 s après un changement (avant 2 s) ; un arbre qui tombe ne la retarde plus.
- **Pause figée** : l'image du jeu photographiée une fois et floutée, la 3D plus dessinée pendant la pause (le flou vivant coûtait 24 ms par image sur le Web).
- **Bord du monde** (PC et Web) : le relief simplifié continue au-delà de la limite jusqu'à la brume (avant : vide bleu pâle) ; on reste bloqué à la limite.
- **Feuilles contre la caméra** : sous les branches, les feuilles à moins de 25 cm s'effacent en douceur (entières dès 80 cm). Les troncs : collisions vérifiées, toujours au moins aussi larges que le tronc visible.
- Pas fait : ciel simplifié et saturation sans passe (gain non mesurable sur ce PC, la saturation garde le Web proche du PC), mipmaps du feuillage (feuillage clairsemé au loin à craindre), coupe d'un arbre.

Tests réussis : quality (25), loading_screen (6), web_save, menu_style (pause figée), interface_info (48 champs) et les tests touchés (38) (+ tests juridiques). Captures : pause figée, bord du monde (PC et rendu Web).
À tester : sur le Web (Claude Code web) : vol rapide, première ouverture d'un monde, Résolution 3D ; sur PC : passer sous des branches.

## 0.0.7.23 — Écran de chargement avec barre de progression, Performance plus légère (sol simplifié, ombres « Aucune » et herbe « Très basse » sur le Web), sauvegarde Web peu après chaque changement, voile des menus sans copie d'écran, monde construit plus vite quand le jeu est lent, accueil Web allégé
Version locale (2 sur 4). Génération inchangée (version 32). D'après les mesures de la version Web sur une petite carte graphique (Chrome, Radeon 610M : 7 à 13 images par seconde).
- **Écran de chargement** (demande de l'utilisateur) : ouvrir un monde depuis les menus affiche « Chargement du monde », l'étape (Montagnes, Lacs, Rivières, Crevasses, Grottes) et une barre ; la graine se prépare par étapes, puis le monde s'ouvre (environ 0,2 s sur PC au lieu de 2 s de gel ; sur le Web, 2,6 à 6,9 s de gel avant). Même monde qu'avant, vérifié.
- **Qualité Performance plus légère** (PC bon marché et Web) : sol simplifié (bruit à une seule couche, gravier et relief fin effacés, mêmes couleurs) ; sur le Web, **pas d'ombres** et herbe **très basse**.
- **Nouveaux choix** : Ombres *Aucune*, herbe *Très basse* (40 brins).
- **Sauvegarde Web** : enregistrée 2 s après un changement (arbre coupé, terrain, objet, inventaire), une fois que plus rien ne tombe ; avant, seulement en fermant l'onglet, et le dernier changement pouvait être perdu.
- **Voile des menus** : à l'accueil, posé par transparence (même image) au lieu de recopier l'écran à chaque image ; la recopie reste pour le flou de la pause.
- **Monde construit plus vite quand le jeu est lent** : sous 30 images par seconde, le travail de fond prend un quart de l'image (30 ms au plus) ; à 8 images par seconde, le monde se construisait 6 à 7 fois moins vite.
- **Accueil sur le Web** : moitié moins de pins, lointain jusqu'à environ 130 m, et la même construction plus rapide quand le jeu est lent (60 à 75 s mesurées pour le voir entier).
- Pas encore fait : la coupe d'un arbre (20 à 60 ms sur PC, environ 300 ms sur le Web) ; il faut réécrire le découpage des morceaux.

Tests réussis : loading_screen (nouveau), web_save (nouveau), quality (18 vérifications), perf_guard, menu_style (voile), et les tests touchés (34) (+ tests juridiques). Captures en rendu Web : Beauté, Performance Web, écran de chargement.
À tester sur le Web (Claude Code web, même ordinateur que la première fois) : temps de chargement, images par seconde dans chaque qualité, et la sauvegarde (couper un arbre, attendre 3 s, recharger la page).

## 0.0.7.22 — Arrêt au bord du terrain pas encore construit (sans tomber), colonnes autour du point d'arrivée construites à l'ouverture, calcul du terrain repris où il en était, Beauté à 16 zones et lointain +24
Version locale (1 sur 4). Génération inchangée (version 32).
- **Arrêt au bord** (demande de l'utilisateur) : si le sol devant n'est pas encore construit (PC lent, vol rapide), on s'arrête juste avant (60 cm), à pied, en vol ou à la nage, en glissant le long si un seul côté manque ; au-dessus d'un sol pas prêt, on attend sur place sans tomber. Après un court moment : « Chargement du terrain… ». Cette colonne passe en tête de la file.
- **Ouverture d'un monde** : les 8 colonnes autour du point d'arrivée sont construites tout de suite (on peut marcher dès la première image ; ouverture environ 0,5 s plus longue sur PC).
- **Calcul du terrain repris où il en était** quand une autre colonne passe devant (avant : recommencé).
- **Beauté** (demande de l'utilisateur) : distance d'affichage 16 zones et lointain +24 (avant : 8 et +16, comme Équilibré, qui reste le défaut).
- Retiré : le plus grand budget pour une colonne voisine (0.0.7.21 après publication) : mesuré, des images de 8 ms ralentissaient tout (forêt 300 → 210 images par seconde) ; la colonne voisine garde tout le budget normal de l'image.

Tests réussis : loaded_edge (nouveau : arrêt au bord, file, message, pas de chute, on repart), les tests qui déplacent le joueur (34) et les tests touchés (+ tests juridiques). Mesures : forêt 305 images par seconde, en vol à 15 m/s aucune colonne proche en retard.
À tester manuellement : voler vite loin dans un monde neuf.
Une erreur rare (« Nil » dans une liste de points) est apparue une fois en lançant plusieurs tests ensemble, pas reproduite ensuite.

## 0.0.7.21 — Qualité d'affichage en tête de Vidéo (Performance, Équilibré, Beauté), ombres et anticrénelage réglables, distance lointaine en plus de la distance d'affichage (« +16 »), herbe « Réduite », travail de fond dans un budget par image (300 images par seconde en forêt), arbres intacts dessinés en série, branches des arbres calculées d'avance, garde-fou de vitesse, Jouer du launcher sur plusieurs lignes
Version publiée (sur demande). Génération inchangée (version 32).
- **Qualité d'affichage** (Paramètres → Vidéo, en premier, demande de l'utilisateur) : *Performance* (le plus rapide), *Équilibré* (défaut sur PC), *Beauté* (l'affichage d'avant) ; *Personnalisé* dès qu'on change à la main un de ses réglages. Elle règle d'un coup la densité et la distance de l'herbe, les distances d'affichage, les ombres et l'anticrénelage. Sur le Web : Performance par défaut.
  - Équilibré : ombres jusqu'à 48 m (avant 64), herbe « Réduite » (140 brins au lieu de 200), mêmes distances.
  - Performance : ombres 32 m en un seul niveau, herbe basse sur 24 m, distance 6 zones, lointain 16, sans anticrénelage, arbres simplifiés dès 28 m.
- **Nouveaux réglages** : *Ombres* (Proches, Moyennes, Loin), *Anticrénelage* (Oui, Non), herbe *Réduite*.
- **Distance lointaine** (demande de l'utilisateur) : affichée en plus de la distance d'affichage, de « +0 » à « +48 » (« +16 » par défaut) ; un ancien réglage (au total) est repris tel quel (32 avec une distance de 16 : « +16 »).
- **Travail de fond dans un budget par image** (terrain, arbres, lointain) selon la limite d'images par seconde (avant : jusqu'à 15 ms en tout, ce qui faisait passer sous 100 images par seconde en marchant). Les colonnes proches du joueur passent d'abord. Mesures (PC, sans limite) : forêt 140 → 300 images par seconde, images sous 100 par seconde en marchant 118 → 6 ; en vol à 15 m/s, le sol autour est toujours prêt.
- **Arbres intacts dessinés en série** : par colonne et par modèle, un dessin pour tous ; un arbre reprend ses propres modèles dès qu'on le coupe ou qu'il tombe.
- **Branches des arbres calculées d'avance** (assets/trees/squelettes, tools/squelettes.gd) : plus d'à-coup de 40 à 100 ms à la première coupe de chaque sorte d'arbre.
- **Garde-fou de vitesse** (tests/perf_guard_test.gd) : en traversant une forêt, le travail de fond reste dans son budget, rien ne bloque une image et le monde suit.
- Outil de mesure : temps de calcul et d'affichage séparés, vol rapide, monde entièrement construit.
- **Launcher** : le bouton « Jouer » passe à la ligne quand le nom de la dernière version est long (la flèche ▼ sortait de l'écran).

Tests réussis : quality (nouveau, 13 vérifications), perf_guard (nouveau), trees (arbres en série, squelettes enregistrés = calculés), tree_fall, tree_stress, breaking, run et les tests touchés (+ tests juridiques). Captures hors écran : Beauté, Équilibré, Performance.
À tester manuellement : choisir chaque qualité dans Vidéo ; couper un arbre (il quitte la série sans clignoter) ; voler vite.

## 0.0.7.20 — Plus fluide : terrain calculé en petites étapes (plus d'à-coups en forêt), arbres créés peu à peu avec des ombres simplifiées, accueil deux fois plus rapide (forêt de pins, personnages au sol et chargés à la demande), shaders préparés d'avance sur le Web
Version publiée (4 sur 4). Génération inchangée (version 32) : les mondes restent exactement les mêmes.
- **Terrain en petites étapes** (scripts/surface_job.gd) : la surface d'une zone se calcule en morceaux de 3 ms au plus par image (avant : 27 à 160 ms d'un coup, surtout près des grottes). Résultat identique, vérifié zone par zone.
- **Arbres créés peu à peu** : en se déplaçant, quelques arbres par image (avant : tous ceux d'une colonne d'un coup, jusqu'à 100 ms en forêt). À l'ouverture et autour du joueur, tout de suite.
- **Ombres des arbres simplifiées** : de près, l'ombre vient du modèle simplifié (tronc, grosses branches, quelques grandes plaques de feuillage, environ 7 fois moins de sommets). Un arbre coupé ou couché garde l'ombre de son modèle détaillé.
- **Accueil** : première image en 1,5 s au lieu de 3,4 s ; le petit monde se construit ensuite, sans gel (les montagnes, lacs, rivières, crevasses et grottes de sa graine, environ 2 s d'un coup avant, se calculent en petites étapes, même résultat). **Forêt de pins** en fond (pins du jeu, dessinés en série, simplifiés au loin). Le renard et le lapin restent **au sol** (plus de vol).
- **Personnages à la demande** : à l'accueil, seulement ceux de la vitrine ; les autres se lisent en ouvrant les Paramètres, un par image, celui du joueur d'abord. Les aperçus de la page Personnage se montent quand on la regarde.
- **Accueil calme** (PC) : les modèles d'arbres se préparent d'avance, un par image ; ouvrir un monde arrête tout de suite.
- **Web** (rendu Compatibility) : à l'ouverture d'un monde, chaque sorte de modèle est dessinée une fois, invisible, pour préparer ses shaders (mesuré sur PC en rendu Web : pire image en marchant 263 → 26 ms). Pas sur PC, où Godot les prépare déjà.
- Mesures (PC sur secteur, tools/mesure_perf.gd) : marche en forêt 45–51 → 139 images/s, images de plus de 50 ms 89–115 → 0.

Tests réussis : surface_job (nouveau : zones par étapes = d'un coup ; graine par étapes = d'un coup, deux graines), character (modèles lus à la demande), menu_style (vitrine : pins en série, personnages au sol, sol construit après la première image) et les tests touchés (+ tests juridiques).
À tester manuellement : l'accueil (forêt de pins), marcher en forêt, les ombres des arbres de près ; la version Web (demander à Claude Code web de la mesurer).

## 0.0.7.19 — 4 kg par main et 8 kg à deux, volume (1,5 L et 3 L), nombre au plus par main (8 noisettes…), barres de poids et de volume, refus expliqués
Version locale (3 sur 4). Génération inchangée (version 32).
- **Poids** (demande de l'utilisateur) : 4 kg par main, 8 kg à deux mains ; au-delà de ce que tient une main, l'objet se porte à deux mains et la marche ralentit (jusqu'à 60 % à 8 kg). Poches : 500 g.
- **Volume** : 1,5 L par main, 3 L à deux mains, 0,5 L dans les poches. Une poignée de terre ou de sable : 0,25 L (12 poignées à deux mains). Le bois compte par sa longueur (1 L par mètre) : un bâton de 3,5 m est trop encombrant, une bûche de 15 cm × 60 cm (8 kg) se porte à deux mains.
- **Nombre au plus par main** (petits objets qui tomberaient) : 8 noisettes, 2 pommes, 4 cailloux ou éclats (le double à deux mains).
- **Refus expliqués** : « Trop lourd », « Trop encombrant » ou « 8 noisettes au plus dans une main ».
- **Barres** comme la batterie d'un téléphone, avec le pourcentage dedans : vert, jaune dès 60 %, orange dès 80 %, rouge à 100 %. En jeu (en bas à droite) : la petite image de la main ou de la poche, une barre (la limite la plus proche, kg ou L) et le texte un peu plus petit. Dans l'inventaire : le texte (poids et volume), puis dessous, centrées, deux petites barres côte à côte (poids à gauche, volume à droite).
- Poids des matières inchangés (une poignée réelle) ; une poignée remplit toujours une sous-cellule (règle de jeu).

Tests réussis : inventory (105 vérifications : 12 poignées à deux mains, 8 kg au plus, noisettes 8 et 16, bâton de 3,5 m refusé, bûche de 8 kg à deux mains, textes, barres) et les tests touchés (+ tests juridiques). Captures hors écran : barres en jeu et dans l'inventaire.
À tester manuellement : ramasser jusqu'aux limites en Survie, lire les messages ; marcher chargé.

## 0.0.7.18 — Onglet Bois en Créatif (un tronc et une branche de chaque arbre), bois nommé selon son arbre
Version locale (2 sur 4). Génération inchangée (version 32).
- **Onglet Bois** (Créatif, après Outils, demande de l'utilisateur) : pour le pommier, le noisetier, le pin et le tilleul, un **tronc** (20 cm d'épaisseur, 18 cm au petit bout, 1 m) et une **branche** (4 cm, 1 m), séparés, illimités, toujours les mêmes. Sous chaque case, le nom de l'arbre ; le nom complet au survol.
- **Bois nommé selon son arbre** partout : « Tronc de pin », « Branche de noisetier » (comme les rameaux, « Tige de noisetier »).

Tests réussis : inventory (onglet Bois : 8 objets, tailles, noms, image de l'onglet) et les tests touchés (+ tests juridiques). Capture hors écran : onglet Bois.
À tester manuellement : prendre un tronc de l'onglet Bois, le poser, le recasser.

## 0.0.7.17 — Menu des actions (B + T) : clic gauche Creuser / Casser, Casser / Récupérer des objets, Récupérer des matériaux ; clic droit Poser, Aplanir, Lisser
Version locale (1 sur 4). Génération inchangée (version 32).
- **Menu des actions** (scripts/action_menu.gd, demande de l'utilisateur) : B + T ouvre deux lignes de cases au-dessus de la barre d'objets. En haut, le **clic gauche** : *Creuser / Casser* (creuse le terrain, coupe le bois visé), *Casser / Récupérer des objets* (ne creuse jamais : clic maintenu = casser, clic court = ramasser), *Récupérer des matériaux* (clic maintenu = une poignée de terre, de sable…). En bas, le **clic droit** : *Poser*, *Aplanir*, *Lisser*.
- Chaque case : une petite image et un petit texte, juste assez large pour tout le texte. La ligne active est claire, la case choisie entourée de jaune.
- **Molette** : choisir (aussitôt pris en compte) ; **T** (ou B + T) : l'autre ligne ; **un clic, Échap ou Entrée** ferment le menu (Échap n'ouvre pas la pause), ou **un moment sans rien** (2,5 s). R reste le raccourci pour ramasser, R + I pour une poignée.
- La ligne d'aide en haut à gauche rappelle ce que font les deux clics.

Tests réussis : action_menu (nouveau, 23 vérifications : disposition, molette, T, fermeture, seul Creuser creuse) et 17 autres tests touchés (+ tests juridiques). Captures hors écran : menu ouvert sur chaque ligne.
À tester manuellement : B + T en jouant, molette, T, Échap (sans pause) ; clic court sur un caillou ou un bâton en mode Casser / Récupérer ; clic maintenu sur la terre en mode Récupérer des matériaux (Survie).

## 0.0.7.16 — Petit plafond de terre qui tient (galeries de 2 m), petit bout de tronc entre deux coupes proches enfin à part, anciens arbres réparés à l'ouverture
Version publiée (avec 0.0.7.13 à 0.0.7.15). Génération inchangée (version 32).
- **Petit plafond de terre** (l'utilisateur : le plafond d'une grotte s'est effondré en chaîne) : la terre et l'argile sans rien dessous tiennent si un mur porté est à 1 m au plus sur le côté. Une galerie de 2 m de large garde son plafond ; au milieu d'une grande salle, la terre tombe. Le sable, la boue, la neige et le gravier tombent toujours.
- **Petit bout de tronc** (monde T56, pin coupé deux fois à 15 cm d'écart) : sans triangle ni branche entre les deux coupes, la seconde coupe restait vide et le petit bout collé au haut couché (impossible à ramasser). Départage corrigé (pièce la plus profonde, puis coupe la plus loin) ; vérifié sur tous les arbres, tailles et formes (2 221 essais de coupes à 6 cm).
- **Anciens arbres réparés à l'ouverture** : dans une sauvegarde d'avant, la coupe restée vide est retirée (l'arbre reste tel qu'on le voyait) ; on peut ensuite recouper.
- Vérifié sur une copie du monde T56 (l'original n'est pas touché) : pin réparé, recoupé : bûche de 15 cm au sol, haut à part.

Tests réussis : smooth_terrain (galerie de 1 m qui tient, salle de 4 m dont le milieu tombe, sable en plafond qui tombe), tree_stress (483 vérifications), tree_fall et les tests touchés (+ tests juridiques).
À tester manuellement : creuser une galerie et une grande salle dans la terre ; recouper un petit bout de tronc. En Survie, un tronc épais même court reste trop lourd pour les mains (bûche de 15 cm d'un pin de 33 cm : 9,4 kg).

## 0.0.7.15 — Arbres tombés posés comme en vrai (léger sur ses branches, lourd sur son tronc), bois juste entre deux coupes proches, pas deux coupes au même endroit, test d'endurance
Version locale (3 sur 4). Génération inchangée (version 32).
- **Comme en vrai** (demande de l'utilisateur) : un arbre **léger** (noisetier, taille 1) couché garde son bout lourd (pied ou bout coupé) au sol et ne penche qu'autant que ses branches l'exigent (20° au plus ; au-delà, elles plient). Un arbre **lourd** (tailles 2 à 5) repose sur son tronc : ses branches du dessous s'écartent nettement sur les côtés. Fini le soulèvement d'un bloc qui laissait un bout en l'air.
- **Reposé après chaque coupe** : un morceau couché qui perd les branches qui le portaient se repose (avant : il restait en l'air, de 25 cm à 1 m).
- **Bois juste entre deux coupes proches** (trouvé dans le monde T56 de l'utilisateur, lu sans le modifier) : un tronçon de 23 cm devenait un tronc de 9,5 m. Les bouts de chaque morceau se calculent maintenant d'une coupe à l'autre.
- **Pas deux coupes au même endroit** (moins de 5 cm sur la même pièce) ni tout au bout : plus de morceau vide.
- **Test d'endurance** (tests/tree_stress_test.gd, nouveau) : 12 arbres (4 espèces, tailles 1 à 3) abattus en hauteur, recoupés couchés (coupes proches comprises), branches cassées, bois recassé ; après chaque geste : rien de perdu ni en double, aucun bois plus grand que son arbre, aucun morceau vide, aucun morceau couché en l'air ; noisetier tombé sur un obstacle : penché, un bout porté, l'autre au sol.

Tests réussis : tree_stress (477 vérifications, nouveau), tree_fall (54) et les tests touchés (+ tests juridiques). Captures hors écran : petit pommier couché (pied au sol), gros pommier couché (tronc au sol, branches écartées), pommier coupé couché (bûche à côté, haut au sol).
À tester manuellement : abattre et recouper un noisetier et un petit pommier ; regarder qu'aucun bout ne flotte ; recasser une bûche.

## 0.0.7.14 — Recasser le bois au sol là où on vise, plus de trou en cassant un tronc, de nouveau 40 cm à mains nues
Version locale (2 sur 4). Génération inchangée (version 32).
- **Recasser le bois au sol** : clic gauche maintenu sur un tronc, une branche, un bâton ou un rameau au sol (temps selon l'épaisseur au point visé) : il se coupe en deux là où on vise. Chaque moitié garde sa vraie longueur, ses épaisseurs (gros bout et petit bout), son essence, son âge et sa souplesse ; poids selon son volume. Un rameau garde ses feuilles sur la moitié fine (l'autre devient une branche ou un tronc). Pas à moins de 5 cm d'un bout.
- **Plus de trou en cassant un tronc** (l'utilisateur : « parfois ça creuse ») : viser du bois au sol, ou une branche devant le sol, ne creuse jamais.
- **De nouveau 40 cm au plus à mains nues** (80 cm rendait la future hache inutile), 2,5 s par tranche de 10 cm (40 cm : 10 s).
- CLAUDE.md : prévenir avant d'exécuter une demande incohérente ou moins bonne qu'une autre ; ne jamais commencer avant « vas-y ».

Tests réussis : tree_fall (54 vérifications : bâton et tronc au sol recassés, longueurs, épaisseurs et poids des moitiés, feuilles sur la moitié fine, jamais de trou, 40 cm et 10 s…) et les tests touchés (+ tests juridiques). Capture hors écran : tronc et rameau au sol coupés en deux.
À tester manuellement : recasser un tronc puis une moitié ; viser un tronc posé sur l'herbe sans creuser.

## 0.0.7.13 — Vrai diamètre des branches et du bois coupé, mains nues jusqu'à 80 cm (2,5 s par 10 cm), morceaux tombés qui ne flottent plus
Version locale (1 sur 4). Génération inchangée (version 32).
- **Vrai diamètre** (captures de l'utilisateur : bois au sol plus petit que la souche, faces de coupe trop grandes) : l'épaisseur d'une branche ou d'une tige est mesurée par une vraie tranche de cette seule pièce (largeur la plus petite), plus par la distance moyenne à son axe, qui doublait presque sur une branche courbée. Sert au temps de coupe, aux faces claires, au bois au sol et à sa collision.
- **Bois au sol** : toujours le même modèle de bâton pour tous (dessiné en série, léger), à la vraie longueur et au vrai diamètre du morceau, à sa place.
- **Mains nues jusqu'à 80 cm**, 2,5 s par tranche de 10 cm (80 cm : 20 s).
- **Morceau tombé qui ne flotte plus** : posé sur ses branches d'après 90 % de ses points (une branche dans un rocher ne soulève plus tout), 50 cm au plus.

Tests réussis : tree_fall (45 vérifications : bûche au vrai diamètre du tronc et à sa place, 80 cm et 2,5 s par 10 cm…) et les tests touchés (+ tests juridiques). Captures hors écran : souche, haut tombé à côté, faces de coupe à la taille du tronc, rameau au sol.
À tester manuellement : couper un petit arbre près d'un rocher ; comparer la bûche au sol et la souche.

## 0.0.7.12 — Couper seulement la branche ou la tige visée, souche, une seule tige de noisetier, rameaux avec feuilles, coupe visible, tige tombée posée sur ses branches
Version publiée (avec 0.0.7.11). Génération inchangée (version 32).
- **Couper seulement ce qu'on vise** (scripts/tree_parts.gd) : dans les modèles Blender, chaque tronc, tige et branche est un tube séparé ; on vise la vraie branche (plus seulement le tronc), et seule elle est coupée, à l'endroit visé, avec ses petites branches et ses feuilles. Plus tard, la hache en coupera plusieurs d'un coup.
- **Branche cassée = rameau au sol**, à sa vraie taille : « Tige de noisetier », « Rameau de pommier », de pin, de tilleul ; un même petit feuillage pour tous (icône et au sol). Sans feuilles : un bâton (branche ou tronc).
- **Abattre à la hauteur visée** : près du pied (moins de 50 cm), l'arbre tombe depuis la racine ; plus haut, une souche reste debout (coupe nette, face claire) et le haut tombe depuis la coupe.
- **Noisetier** : une seule tige tombe, celle qu'on vise ; les autres restent debout.
- **Coupe visible** : face de bois clair sur chaque coupe ; arbre couché coupé : le morceau écarté de 40 cm et tourné de 20° (12 cm se cachaient dans les feuilles).
- **Tige ou haut tombé posé sur ses branches** (avant : feuillage écrasé à plat) ; une tige légère (moins de 8 cm) presque sans plier.
- Gardé dans objets.json (« arbres_branches »). Les arbres coupés en 0.0.7.9 à 0.0.7.11 gardent l'ancienne coupe.

Tests réussis : tree_fall (44 vérifications : chute depuis la racine, pied nu = bûche à sa taille, coupe au point visé, écart et tour, branche seule = rameau nommé et dessiné, une tige de noisetier, souche à la hauteur de la coupe, monde rouvert, ramassé avec R, 40 cm au plus) et les tests touchés (+ tests juridiques). Captures hors écran : souche nette, branche cassée, noisetier avant et après, tige couchée sur ses branches.
À tester manuellement : casser une brindille de noisetier et voir le rameau au sol puis dans l'inventaire ; abattre un pommier à hauteur de poitrine ; une tige de noisetier ; rouvrir le monde. Dans la main, le rameau est encore dessiné comme un bâton (sans feuilles).

## 0.0.7.11 — Couper à mains nues jusqu'à 40 cm (5 s par 10 cm), tronc devenu du bois ramassable, bois à sa vraie épaisseur
Version locale (publiée avec 0.0.7.12, à la demande de l'utilisateur). Génération inchangée (version 32).
- **Couper à mains nues jusqu'à 40 cm** (avant 30 cm) ; temps : 5 s par tranche de 10 cm (40 cm : 20 s).
- **Le tronc devient du bois** : les petits arbres ont des rameaux feuillus dès 40 cm, donc le bas du tronc restait entier. Maintenant, un morceau coupé qui porte moins de 10 % des feuilles de l'arbre devient aussitôt un tronc ou une branche au sol, à ramasser avec R.
- **Bois à sa vraie épaisseur** : le gros bout est mesuré à 30 cm du pied au moins (avant, dans l'évasement des racines).

Tests réussis : tree_fall (40 cm et 20 s, tronc avec quelques rameaux = bois, coupe au point visé, morceaux qui se suivent, bois + reste = longueur de l'arbre, épaisseur hors racines), trees, menu, prototype, history_resume (+ tests juridiques).
À tester manuellement : couper un petit pommier couché vers 1 m et ramasser le tronc avec R ; couper un tronc de 30 à 40 cm à mains nues.

## 0.0.7.10 — Main gauche, porter à deux mains (case double), ramasser dans l'autre main, couper jusqu'à 30 cm, nom automatique, statistiques du monde
Version locale (3 sur 4). Génération inchangée (version 32).
- **Main gauche** à la première personne : la main droite en miroir (pouce en haut), sans Blender. En Survie, la case 1 est dans la main gauche, la case 2 dans la main droite ; une poche choisie : son objet sorti dans la main droite si elle est libre. En Créatif : l'objet choisi dans la main droite.
- **Porter à deux mains** : un objet de plus de 1,5 kg prend les deux mains : une seule case double dans la barre et dans l'inventaire (une case de moins), les deux mains glissent vers le centre et tiennent l'objet entre elles.
- **Ramasser (R)** : dans la case choisie ; si elle est pleine, dans l'autre main libre (la droite d'abord), au lieu d'être refusé.
- **Couper à mains nues jusqu'à 30 cm** (avant 15 cm) ; temps : 8 s par tranche de 10 cm (30 cm : 24 s). Mesure toujours au-dessus de l'évasement des racines (vérifiée : même valeur tout autour du tronc).
- **Nom automatique** : un monde créé sans nom prend le suivant de la série T (T56 après T55), montré en gris dans le champ.
- **Statistiques du monde** (statistiques.json, dans son dossier) : version qui l'a créé, dernière ouverture (date, heure, version), nombre d'ouvertures, temps de jeu (pauses non comptées), dans Pause → Infos du monde. Anciens mondes : « inconnue » jusqu'à leur prochaine ouverture.

Tests réussis : world_stats (nouveau, 7 vérifications), inventory (case double, autre main), tree_fall (30 cm, 8 s par 10 cm) et les autres tests touchés (+ tests juridiques). Captures hors écran : deux mains en Survie, objet lourd à deux mains, inventaire avec case double.
À tester manuellement : tenir des objets dans chaque main, ramasser un objet lourd puis le lâcher (mains qui reviennent), couper un tronc de 20 à 30 cm, créer un monde sans nom, statistiques après une partie.

## 0.0.7.9 — Couper en deux là où on vise, temps selon l'épaisseur, arbres posés sur leurs appuis, pas de vol en Survie, terre sur rocher, travois au sol, noms dans l'inventaire Créatif
Version locale (2 sur 4). Génération inchangée (version 32).
- **Couper en deux** un arbre couché, à l'endroit visé (tous les arbres, plus seulement les petits) : chaque morceau garde sa vraie forme et sa taille. Un morceau sans feuilles devient aussitôt un tronc (ou une branche) au sol, à sa longueur et à son épaisseur exactes ; un morceau avec branches et feuilles reste couché et peut être recoupé. Gardé dans objets.json (« arbres_tombes » : coupes et morceaux devenus du bois).
- **Temps de coupe selon l'épaisseur** du bois visé : 8 s pour 10 cm, 8 s × (épaisseur / 10 cm)^2,5 (15 cm : environ 22 s) ; plus de 15 cm : impossible à mains nues (message) ; Créatif : 1 s. L'épaisseur est celle de la tige visée (une touffe de noisetier compte tige par tige).
- **Arbre couché sur ses appuis** : tronc rigide posé sur ses points les plus hauts (bosse, tas de terre, rocher), jamais dans le sol ; branches du dessous écrasées vers les côtés, sans soulever le tronc. Mesure du vrai sol (terrain creusé ou posé, rochers) ; grille du sol corrigée (elle restait parfois vide).
- **Pas de vol en Survie** (le vol s'arrête en passant en Survie).
- **Terre sur un rocher** : elle reste posée (avant : elle tombait à travers et disparaissait).
- **Travois** : icône vue de côté, le bout arrière traîné sur le sol.
- **Inventaire Créatif** : le nom sous chaque objet (onglets et cases).
- **Corrections après essai** : seul le tronc est solide (on s'approche et on entre dans la couronne couchée ; une tige invisible permet encore de viser pour couper) ; fente de 12 cm entre deux morceaux (la coupe se voit) ; bois coupé à sa vraie épaisseur, gros bout et petit bout (mesure par tranche du modèle : l'ancienne donnait environ 18 cm au lieu de 60 pour un pommier moyen) ; mesure du sol de secours exacte.

Tests réussis : tree_fall (26 vérifications : épaisseur, temps, chute, appuis, coupe en deux, approcher la couronne, fente, taille du bois, réouverture, 15 cm au plus), trees, inventory, fly, game_mode, smooth_terrain, breaking, step_over, world_save, forests, plants, interface_info, catalog_restart (+ tests juridiques). Captures hors écran : arbre coupé en deux puis recoupé, inventaires Créatif et Survie, travois.
À tester manuellement : couper en jouant (viser le tronc, puis la couronne), arbre tombé sur une bosse ou un tas, terre sur un rocher, ramasser un long tronc coupé.

## 0.0.7.8 — Abattre et couper les arbres, bâtons, porter lourd, poser partout, anneau de chargement, troncs solides
Version locale (1 sur 4). Génération inchangée (version 32).
- **Abattre** : clic gauche maintenu sur un arbre, 8 s à mains nues (1 s en Créatif) ; il tombe vers le joueur (#229 pour la vie, plus tard).
- **Arbre couché** : branches et feuilles repoussées hors du sol, fruits déplacés avec elles (toujours cueillables) ; glisse sur une pente raide ; reste tombé (objets.json « arbres_tombes »).
- **Couper** un arbre tombé de taille 1 à 3 (8 s) : un tronc et 3 à 7 branches au sol (« arbres_coupes ») ; les gros restent couchés.
- **Bâtons** (tronc, branche) : épaisseur, longueur, essence, âge (1 à 5), souplesse (1 à 5), poids ; effets plus tard (#228). Icône, dans la main, au sol avec l'écorce de l'arbre ; ramassés avec R.
- **Porter lourd** : mains 3 kg ; au-delà de 1,5 kg dans une main, à deux mains (l'autre grisée) ; marche jusqu'à 40 % plus lente ; plus de 3 kg : ne se ramasse pas.
- **Poser partout** : terre et autres matières aussi sur un rocher, un caillou ou un bloc.
- **Anneau de chargement** autour de la croix (abattre, couper, R + I) ; plus de pourcentage écrit.
- **Troncs solides** : la collision des arbres était ignorée (on les traversait) ; corrigé.

Tests réussis : tree_fall (nouveau, 14 vérifications), inventory (100), et 36 autres (déplacement, arbres, terrain, interface) (+ tests juridiques). Captures hors écran : anneau, chute, arbre couché, bâtons.
À tester manuellement : abattre et couper en jouant, glissade sur une vraie pente, porter un tronc (lenteur), poser de la terre sur un rocher.

## 0.0.7.7 — Enjamber, pentes plus lentes, équipement à venir
Version publiée (4 sur 4 : avec 0.0.7.5 et 0.0.7.6). Génération inchangée (version 32).
- **Enjamber** : un obstacle bas devant soi (caillou, marche du terrain), jusqu'à 45 cm, se passe en avançant, sans sauter ; la vue suit en douceur. Plus haut (ou une pente) : on monte en marchant ou on saute.
- **Pentes raides** : en montée, on marche moins vite (jusqu'à moitié moins près de la pente la plus raide qu'on puisse monter) ; en descente et de côté, vitesse normale.
- **Équipement à venir** (écran d'inventaire en Survie, à droite) : 2 cases Sac, 2 Panier, 2 Travois (deux bâtons qu'on traîne), 2 Chariot (à roues), grisées, avec leur silhouette ; leurs cases de contenu apparaîtront en bas à gauche quand on les portera.
- Issues pour plus tard : animations des bras (#224, #225, série 0.0.8) et des jambes et des pattes (#226, #227, série 0.0.9) ; écran de ce qu'on porte (#219) et objet en main en vue de derrière (#201) en 0.0.8.

Tests réussis : step_over (nouveau : pentes, caillou enjambé, mur bloquant), inventory (équipement), et 35 autres (déplacement, contrôles, interface, arbres, terrain) (+ tests juridiques). Capture hors écran : écran de Survie avec l'équipement.
À tester manuellement : enjamber des cailloux et des marches en jouant, monter une pente raide, sur le Web aussi.

## 0.0.7.6 — Une main qui tient l'objet, poids réalistes
Version locale (2 sur 4, correction demandée par l'utilisateur). Génération inchangée (version 32).
- **Main à la première personne** (#201) : main droite en bas à droite, petite, faite dans Blender (sources_blender/main/generer_main.py → assets/hands/main_droite.glb), couleur de peau du personnage ; elle tient l'objet choisi (petit tas de terre ou de sable, caillou, éclat, pomme, noisette) et bouge un peu quand on creuse ou qu'on pose. Pioche : son propre dessin, la main est cachée.
- **Pentes** : on monte un peu plus facilement les petites pentes (jusqu'à 52° au lieu de 45°), et on reste collé au sol en descente.
- **Tout se pose** : le gravier se pose enfin (oublié en 0.0.7.3) ; matières dans le terrain, cailloux, éclats et fruits au sol ; la pioche ne se pose pas.
- **Poids plus réalistes** (une grosse poignée d'environ 0,25 L × la densité) : terre 325 g, sable et boue 400 g, gravier 440 g, argile 450 g, pierre, calcaire et silex 650 g, pierre sombre 750 g. Mains : 1,400 kg en tout ; caillou de taille 6 : 1,100 kg, il se ramasse maintenant.
- **Silex** : l'icône du rognon a l'aspect des rognons du monde (blanchâtre, taches sombres), toujours la même.
- **Fruits reposés identiques** : une pomme ou une noisette cueillie garde sa vraie taille dans l'arbre ; au sol et dans la main, même petit modèle que dans l'arbre (avec le dégradé rouge et jaune).
- **Contrôles → Arrêter de voler au sol** : Exception (par défaut, à gauche) : en volant, descendre jusqu'à toucher le sol arrête le vol ; Toujours : on vole encore au sol.

Tests réussis : inventory (main, gravier, taille 6, diamètre des fruits), fly (Exception et Toujours), trees, forests, smooth_terrain, controls, controls_groups, key_combos, crouch_mode, run_mode, shortcuts_selection, prototype, action_timing, window_resize, fps_creation, display_settings, breaking, reach, game_mode, menu, body, character, jump_profile, crouch, swim, settings_walk, interface_info, pause, pause_settings, history_resume (+ tests juridiques). Captures hors écran : la main avec terre, pomme, silex, sable, main vide.
À tester manuellement : monter les pentes, place et taille de la main en jouant, vol qui s'arrête au sol.

## 0.0.7.5 — Objets uniques, cueillette, pommes de toutes les couleurs
Version locale (1 sur 4, correction demandée par l'utilisateur). Génération inchangée (version 32) ; les mondes gardent les mêmes arbres.
- **Chaque objet garde toutes ses caractéristiques** (taille, forme, orientation, poids, couleur, coups reçus), ramassé, porté, reposé ou sauvegardé : un rognon de silex reposé est le même qu'avant. Des objets du même type mais de tailles différentes vont dans la même case, chacun gardé à part ; le dernier pris est le premier reposé. Cailloux et éclats au sol ont le rendu des cailloux du monde.
- **Ramasser (R) et récupérer (R + I) remplissent la case choisie** de la barre ; si toute la barre est pleine, une case libre de l'inventaire ; si seule la case choisie est prise : message, l'objet reste au sol.
- **Cueillir** (Survie et Créatif) : R en visant vraiment une pomme ou une noisette dans un pommier ou un noisetier (rien à travers le tronc). Le fruit disparaît de cet arbre seulement ; sauvegardé dans objets.json (« fruits_cueillis »).
- **Pommes en trois tailles** (7,5, 10,5 et 13 cm ; la taille 2, la normale, un peu plus grande qu'avant) et **cinq couleurs** : verte, rouge, jaune, brune, moitié rouge moitié jaune. Pommes et noisettes refaites dans le jeu en petits fruits lisses, dessinés en série (un même petit modèle pour tous : léger).
- **Créatif** : onglets en images Matériaux naturels (un seul tas de pierre, terre et sable), Cailloux (pierre, calcaire, silex, taille 4), Fruits (pomme rouge, noisette), Outils, et tout à droite Inventaire (un petit sac) : la grille de 5 lignes n'apparaît que là ; sinon les objets de l'onglet et la barre.
- Anciennes sauvegardes (0.0.7.3, 0.0.7.4) relues : cailloux et éclats deviennent des objets uniques.

Tests réussis : inventory (92 vérifications : caractéristiques gardées, piles, case choisie, cueillette en visant, onglets), trees (modèles sans fruits, fruits retrouvés), forests, smooth_terrain, shortcuts_selection, prototype, action_timing, window_resize, fps_creation, display_settings, breaking, reach, game_mode, menu, plants, world_consistency, terrain_visuals, history_resume (+ tests juridiques). Captures hors écran : onglets, objets au sol, pommier, pomme de près.
À tester manuellement : cueillir en visant (marge de visée), aspect des pommes dans les arbres et sur le Web.

## 0.0.7.4 — Inventaire plus joli, mains et poches plus grandes
Version publiée (4 sur 4, correction demandée par l'utilisateur). Génération inchangée (version 32).
- **Reposer un objet** : caillou ou éclat en main, clic droit : il est posé au sol là où l'on vise.
- **Poids** : 1 kg pour les deux mains ensemble, 500 g pour les quatre poches ensemble ; cailloux de 50 g à 2 kg selon la taille (inchangés) ; les deux plus gros ne se ramassent pas.
- **Icônes** : de petits tas où l'on voit la texture (grains de sable, mottes de terre, argile fendillée, boue luisante, graviers, morceaux de pierre), galets mouchetés, éclats à facettes ; pioche, main et poche en petits dessins de jeu vidéo. Faites dans le jeu, une seule fois (42 ms pour toutes sur PC), sans fichier à télécharger.
- **Créatif** : onglets en images (cinq petits tas : Matériaux naturels ; la pioche : Outils), le nom en bulle d'aide.
- **Survie, écran O + I** : une ligne pour les mains (image de main, deux cases, « 550,0 g / 1,000 kg » à droite), une ligne pour les poches (image de poche, quatre cases, leur poids).
- **Sous chaque case** : le nom de l'objet, puis son poids (barre en jeu et inventaire). En bas à droite en jeu : poids des mains et des poches, 4 pixels plus grand.

Tests réussis : inventory (71 vérifications : limites de 1 kg et 500 g, reposer au sol, icônes, onglets en images, lignes des mains et des poches), shortcuts_selection, prototype, controls, controls_groups, key_combos, smooth_terrain, trees, breaking, reach, game_mode, pause_settings, pause, settings_walk, interface_info, menu, run_mode, fly, history_resume (+ tests juridiques). Captures hors écran : planche des icônes, Survie en jeu et inventaire, Créatif.
À tester manuellement : clic droit pour reposer un caillou, aspect des icônes et des noms sous les cases sur le Web.

## 0.0.7.3 — Mains, poches et objets au sol
Version locale (3 sur 4). Génération inchangée (version 32). Décision de l'utilisateur du 15.11.2026 (issue #40) : presque pas d'inventaire au début.
- **Survie : deux mains et quatre poches**, plus de grille ni de cases grisées. Barre : case 1 main gauche, case 2 main droite (400 g chacune), cases 3 à 6 les poches (150 g en tout) ; plus tard, sacs et paniers ajouteront des cases (10 au plus). Poids sous chaque case (rien sous une case vide) et total des poches en bas à droite. Poids toujours en 4 chiffres, de 1,000 à 999,9 par unité (mg, g, kg, Mg).
- **Piles** : seuls des objets vraiment identiques s'empilent (même objet, même taille, même poids), selon le poids permis.
- **Creuser en Survie** : la terre, le sable, l'argile, la boue ou le gravier ne donnent pas d'objet : ils sont rejetés derrière soi en petit tas ; jamais dans le trou qu'on creuse, jamais assez haut pour boucher un passage (2 m libres au-dessus) ; mur derrière : sur le côté.
- **Récupérer une poignée** (R et I maintenus, Contrôles → Inventaire) : visée sur un tas ou le sol, une poignée après 1 s (plus long que creuser) ; dans les mains, puis les poches. Poids : sable 120 g, terre 100 g, argile 130 g, boue 150 g, gravier 140 g. **Poser** utilise une poignée par sous-cellule.
- **Pierre cassée à la pioche** (aussi en Créatif) : deux petits morceaux de 125 g par sous-cellule tombent à côté du joueur ; cailloux cassés et rochers creusés aussi. **Ramasser** (R, comme Courir : seulement si un objet est visé) : main gauche, sinon main droite, puis poches ; aussi les petits cailloux et silex du monde (jusqu'à 400 g).
- **Objets au sol** : tout petits modèles, chacun visible à sa place, dessinés ensemble par type ; sauvegardés dans objets.json (« objets_au_sol »). Ce qui ne tient plus dans l'inventaire est posé au sol, jamais perdu.
- **Icônes** : rondes pour les matières (demande de l'utilisateur), ovales pour les cailloux, anguleuses pour les éclats ; nombre dans le coin. Gravier ajouté aux Matériaux naturels.
- Pas encore de pioche en Survie ; pas encore de lancer d'objets.

Tests réussis : inventory (68 vérifications : poids, piles, mains, poches, R, R + I, terre rejetée, morceaux au sol, sauvegarde), shortcuts_selection, prototype, controls, controls_groups, key_combos, smooth_terrain, trees, breaking, reach, game_mode, pause_settings, pause, settings_walk, interface_info, menu, run_mode, crouch, fly, swim, water, history_resume (+ tests juridiques). Captures hors écran : Survie en jeu et inventaire, Créatif.
À tester manuellement : R et R + I au clavier (R fait aussi courir), creuser en Survie près d'un mur ou dans un tunnel, aspect des morceaux au sol.

## 0.0.7.2 — Inventaire et barre d'objets
Version locale (2 sur 4). Génération inchangée (version 32).
- **Plus de choix de matière** : le texte « Bloc sélectionné » en haut à gauche, la molette et les touches 1 à 5 qui choisissaient sable, terre, argile, boue ou pioche sont retirés. On pose seulement ce qu'on a en main.
- **Barre d'objets** : 10 cases en bas au centre, la case en main encadrée. Molette ou touches 1 à 9 et 0 pour changer de case ; le nom de l'objet s'affiche au-dessus.
- **Inventaire** (Contrôles → nouvelle partie Inventaire : O et I en même temps ; fermer : O + I ou Échap) : panneau un peu transparent au centre, le monde visible autour ; grille de 5 lignes × 10 colonnes, puis, plus bas et séparée, la barre. Clic gauche : prendre ou poser (échange si la case est occupée) ; clic droit : vider la case.
- **Créatif** : rien de grisé ; onglets en haut, **Matériaux naturels** (sable, terre, argile, boue, pierre, calcaire, pierre sombre, silex) et **Outils** (la pioche). Objets illimités ; clic droit sur un objet d'un onglet : dans la première case libre.
- **Survie** : tout est grisé sauf les 4 cases de droite de la barre (touches 7, 8, 9, 0). Inventaire séparé de celui de Créatif (chacun est gardé). Pas de pioche en Survie pour l'instant ; pas encore de ramassage (prochaine version : poids, 5 kg au plus).
- Pierre, calcaire, pierre sombre et silex se posent à nouveau.
- **Sauvegarde** : inventaires, barre et case en main dans joueur.json (« inventaire ») ; ancien monde : inventaire vide, sans erreur.

Tests réussis : inventory (nouveau, 42 vérifications), shortcuts_selection, prototype, controls, controls_groups, smooth_terrain, trees, breaking, reach, game_mode, pause_settings, pause, settings_walk, interface_info, key_combos, menu, coordinates, fly, history_resume (+ tests juridiques). Captures hors écran : barre en jeu, inventaire en Créatif et en Survie.
À tester manuellement : O + I au clavier, clics dans l'inventaire et objet qui suit la souris, molette, Échap.

## 0.0.7.1 — Mode de jeu : Survie ou Créatif
Version locale (1 sur 4), première de la série 0.0.7 — Gameplay et inventaire. Génération inchangée (version 32).
- **Paramètres → Monde** (nouvel onglet tout en haut, seulement en partie) : **Mode de jeu**, Survie à gauche, Créatif à droite.
- Propre à chaque monde, enregistré aussitôt (worlds.json : « game_mode » ; monde.json : « mode_de_jeu »). Mondes d'avant et nouveaux mondes : Créatif.
- Pour l'instant le choix est seulement enregistré : il ne change rien au jeu.

Tests réussis : game_mode (nouveau), pause_settings, pause, menu, catalog_restart, developer_return, controls, settings_walk, appearance, character, coordinates, crouch_mode, display_settings, folds, interface_info, key_combos, layout_lines, run_mode (+ tests juridiques).
À tester manuellement : aspect de l'onglet Monde en partie.

## 0.0.6.25 — Web plus fluide
Version publiée (demande de l'utilisateur). Génération inchangée (version 32).
- **Web** : ombres du soleil plus légères (carte de 2048 au lieu de 4096, bords sans adoucissement), 4 fois moins de mémoire graphique pour les ombres ; le PC ne change pas.
- Essai : export Web local lancé dans le navigateur, jeu jouable d'après l'utilisateur (la page d'essais en 0.0.6.24 ne l'était pas).
- À tester manuellement : aspect des ombres sur le Web (si trop pixelisées, revenir à 4096).
## 0.0.6.24 — Lacs en cuvette, rivières plus douces
Version locale (1 sur 4). Fichiers d'eau inchangés ; mondes de la génération 31 identiques (vérifié).
- **Lacs (génération 32)** : en cuvette, le sol descend vers l'eau en pente douce (environ 1 pour 3) sur une vingtaine de mètres, on en ressort à pied (avant : un mur autour des lacs abaissés) ; un lac sur deux a une plage de sable ; moitié moins de petits lacs (moins de lacs, en moyenne plus grands) ; quelques cailloux dans l'eau peu profonde (moins de 80 cm).
- **Rivières** : près d'un lac, elles y entrent tout droit (plus de rivière qui longe le lac derrière un petit mur) et ne reviennent jamais longer leur lac de départ ; sortie du lac de montagne par le passage le plus doux ; pente limitée (1 m pour 2 m) : avant une chute, le lit se creuse plus tôt et descend petit à petit ; le lit est creusé un peu dans les lacs au départ et à l'arrivée (sans eau dessinée en double).
- Mesures (3 graines) : 5 à 10 rivières par monde, toutes depuis un lac de montagne ; berges en l'air environ 1 % ; aucun bord de lac de montagne en l'air ; rives de lacs raides : 1,5 % des pas.
- Reste : une petite cascade quand un lac de montagne est perché au bord d'une pente raide.

Tests réussis : smooth_terrain (nouveau contrôle des lacs), water, swim, custom_generation, world_consistency, trees, forests, plants, history_resume, prototype (+ tests juridiques).
À tester manuellement : marcher autour d'un lac et en ressortir, suivre une rivière de son lac jusqu'en bas.

## 0.0.6.23 — Rivières raccordées aux lacs
Version locale (1 sur 4). Fichiers d'eau inchangés ; mondes de la génération 30 identiques (vérifié).
- **Génération version 31** : les rivières passaient par des vallées plus basses que le lac de plaine où elles arrivent (on voyait leur eau sous le lac). Ce lac est maintenant abaissé jusqu'à l'eau la plus basse de la rivière (6 m au plus, sinon la rivière n'est pas faite ; idée de l'utilisateur) : il est un peu en creux. Les rivières qui se jettent dans une autre ne passent jamais plus bas qu'elle.
- **Raccords** : au départ, l'eau sort 2 cm sous la surface du lac de montagne et y reste en traversant la rive ; à l'arrivée, le ruban s'arrête au bord de l'eau du lac (plus de tache sombre de deux eaux l'une sur l'autre).
- Rivières tracées dès la préparation du terrain (les lacs abaissés comptent partout). 4 à 9 rivières par monde ; berges en l'air : moins de 1 %.

Tests réussis : smooth_terrain (rivières jamais sous leur lac), water, swim, custom_generation, world_consistency, trees, forests, plants, history_resume, prototype (+ tests juridiques).
À tester manuellement : arrivée d'une rivière dans un lac abaissé, départ d'un lac de montagne.

## 0.0.6.22 — Rivières qui partent des lacs (#194)
Version locale (2 sur 4). Fichiers d'eau (niveaux des lacs, eau libre) inchangés.
- **Génération version 30** : chaque lac de montagne donne une rivière, par son exutoire (le point le plus bas de sa rive) ; l'eau sort au niveau du lac et y reste en traversant la rive, puis descend jusqu'à un lac de la plaine ou se jette dans une rivière déjà tracée, au même niveau (plus de rivières qui se croisent). 4 à 11 rivières par monde (avant : 1 à 5, nées « du néant »).
- **Eau qui flottait** : berges plus franches (au bord de l'eau, le sol est déjà au-dessus de la surface ; avant, 25 cm dessous) et berges vérifiées des deux côtés, aussi entre les points du tracé ; arrivée jamais plus haute que le lac. Points de berge en l'air : 40 % → moins de 1 % (seulement en traversant la rive d'un lac).
- Les mondes d'avant gardent leurs rivières.

Tests réussis : smooth_terrain (nouveau contrôle des rivières), water, swim, world_consistency, custom_generation, trees, forests, plants, history_resume, prototype (+ tests juridiques).
À tester manuellement : suivre une rivière de son lac jusqu'en bas, nager à l'exutoire.

## 0.0.6.21 — Arbres de trois formes (#177)
Version locale (1 sur 4).
- **Génération version 29** : chaque arbre des nouveaux mondes prend une de trois formes (même graine = même forme) ; les mondes existants gardent la première.
- **Blender** (sources_blender/arbres) : même charpente et mêmes proportions, branches tirées autrement (forme 1 inchangée) ; la forme 3 du pommier, du pin et du tilleul a un trou ovale dans le tronc (haut d'un rayon de tronc, bourrelet d'écorce, fond sombre), futur abri d'écureuil (#150). Versions détaillées des formes 2 et 3 dans arbres_detail.blend (Archives), légères dans assets/trees (_f2, _f3 ; +20 Mo).
- Mesures (graine de T47) : PC 284 i/s immobile, 260 en marche, 130 en vol (comme avant) ; rendu Web 488 / 433 / 237.

Tests réussis : trees, forests, plants, smooth_terrain, world_consistency, custom_generation, world_options, world_info, interface_info, web_fixes, history_resume, prototype (+ tests juridiques).
À tester manuellement : le trou dans le tronc vu en jeu, variété des forêts.

## 0.0.6.20 — Version Web encore allégée
Publié. Seulement le Web (le PC ne change pas). Mesuré par l'utilisateur en 0.0.6.19 : 15 à 25 images par seconde dans le navigateur.
- Image 3D calculée à 75 % de la taille de la page puis agrandie (presque moitié moins de pixels) ; menus et textes restent nets.
- Herbe peu dense par défaut (Basse ; modifiable dans Vidéo).

Tests réussis : settings_files, display_settings, web_fixes, history_resume, prototype, interface_info, custom_world_menu (+ tests juridiques).
À tester manuellement : images par seconde sur la page publique (après Ctrl + F5).

## 0.0.6.19 — Version Web allégée
Version locale. Seulement le Web (rendu Compatibility) ; le PC ne change pas.
- **Optimisé** : la préparation d'avance des modèles d'arbres (0.0.6.18) est coupée sur le Web, où elle prend 50 à 100 ms par modèle ; ils sont lus quand il faut, comme avant.
- **Allégé** (réglages par défaut du Web, modifiables dans Vidéo) : distance d'affichage 5 zones (avant 6), lointain 12 (avant 16), herbe 2 (avant 3) ; ombres sur un seul niveau jusqu'à 40 m ; pas de lissage des bords (MSAA) ; image à la taille de la page sans multiplier les pixels des écrans haute densité.
- Mesure : le navigateur intégré de l'outil freine la page (une image toutes les 2 s, même sans rien à dessiner) : pas de chiffres fiables ici ; le code d'avant 0.0.6.18 y est aussi lent, la lenteur du Web n'est donc pas due à 0.0.6.18.

Tests réussis : web_fixes, trees, display_settings, settings_files, world_consistency, smooth_terrain, history_resume, prototype (+ tests juridiques).
À tester manuellement : la vraie page Web (images par seconde, chargement), netteté du texte sur un écran haute densité.

## 0.0.6.18 — Jeu plus fluide (#175)
Version locale (1 sur 4 avant la prochaine publication). Même monde, même image (captures avant/après identiques sur PC et Web, à l'herbe agitée par le vent près).
- **Terrain** : calcul des zones 40 % plus rapide (sous-cellules examinées au plus juste, matières lues dans des tables, une seule lecture des caches), sommets partagés (6 fois moins à envoyer à la carte graphique) ; résultat vérifié identique sur 2 783 zones (montagnes, grottes, zones creusées).
- **Plus d'à-coups en vol** : les colonnes qui entrent dans la vue sont relevées peu à peu, celles qui sortent retirées peu à peu ; une étape de terrain commence seulement si elle tient dans le temps de l'image ; le lointain ne prend double temps qu'à l'ouverture ; l'ancien système de blocs ne relit plus le disque.
- **Collisions seulement près du joueur** : terrain (2 zones autour) et cailloux (1 zone autour) ; au loin, seulement le dessin.
- **Cailloux** dessinés par carré de 4 × 4 colonnes (aspect pierre, calcaire ou silex porté par chaque caillou) : 1 825 dessins par image → 225.
- **Arbres** : modèles lus d'avance (en arrière-plan sur PC, une image calme à la fois sur le Web) : plus d'à-coup au premier arbre de chaque sorte.
- Corrigé au passage : une erreur possible pour un point solide à plus d'un mètre au-dessus du sol naturel (poches d'argile).

Mesures (graine de T47, réglages par défaut, même PC ; rendu Web = Compatibility sur ce PC) :

| | PC avant | PC après | Web avant | Web après |
|---|---|---|---|---|
| Ouverture | 1,85 s + blocage 3 s | 1,2 s (pire image 160 ms) | 1,5 s + 470 ms | 1,2 s (pire 100 ms) |
| Immobile | 244 i/s | 273 i/s | 370-400 i/s | 494 i/s |
| Marche | 133 i/s, pire image 610 ms | 268 i/s, pire 18 ms | 258 i/s | 343 i/s |
| Vol 20 m/s | 64 i/s, 46 à-coups (> 33 ms) | 126 i/s, 0 à-coup | 70 i/s, 45 à-coups | 139 i/s, 0 à-coup |
| Dessins par image | 1 300-2 700 | 400-1 130 | 1 150-1 650 | 375-685 |
| Nœuds | 7 000-12 000 | 2 000-3 300 | 5 000-8 000 | 1 800-2 300 |
| Mémoire du jeu | 300-357 Mo | 233-316 Mo | 220-265 Mo | 199-246 Mo |
| Mémoire vidéo | 550-640 Mo | 450-545 Mo | ~100 Mo | 70-75 Mo |
| Processus (pic) | — | 807 Mo | — | 611 Mo |

Tests réussis : smooth_terrain, zones, prototype, breaking, swim, trees, web_fixes, water, plants, forests, body, terrain_visuals, world_consistency, fly, custom_world_menu, menu_style, reach, views (+ tests juridiques).
À tester manuellement : vol rapide et retour en arrière (colonnes qui reviennent), coups de pioche sur les cailloux, sculpter loin de l'apparition ; vraie page Web (navigateur).

## 0.0.6.17 — Monde plus grand, version Web corrigée (#183)
Version publiée (avec 0.0.6.16).
- **Génération version 28** : nouveaux mondes de **96 × 96 zones (768 m de côté)** au lieu de 64 × 64 (512 m) ; montagnes, lacs, déserts, forêts et rivières suivent (même densité, plus de place). Les mondes existants gardent leur taille.
- **Version Web corrigée** : les cailloux et les rochers y ressemblaient à de la terre rayée (dans le rendu Web, le canal de la litière d'aiguilles valait 1 sur les objets qui ne l'ont pas) ; seul le sol lit maintenant ce canal, et le sol plat le porte à zéro.
- **Couleurs du Web alignées sur le PC** (mesurées sur captures des deux rendus) : soleil et saturation du rendu Web réduits, feuillage des arbres et plantes, rivière, lacs, sable et terrain lointain un peu moins clairs, boue et litière moins sombres. Écart restant de moins de 10 % sur l'herbe, les arbres, le ciel, le sable et les rochers.
- **Monde d'essai T47** (graine 3463503054) ; la vitrine de l'accueil le montre.

Tests concernés réussis (taille du monde 768 m, estimations, forêts en proportion, grottes, plantes, arbres). Mesures, même graine, monde de 512 m puis 768 m : ouverture 1,3 → 1,9 s sur PC (1,0 → 1,6 s en rendu Web), mémoire +33 Mo, FPS identiques (vol 83 → 75 sur PC, 87 → 108 en rendu Web) ; 2 768 arbres au lieu de 1 089.
À tester manuellement : la page Web sur itch.io (cailloux, couleurs), traverser un monde de 768 m.

## 0.0.6.16 — Plantes à fibres et lianes (#182)
Version locale (publiée avec 0.0.6.17).
- **Plantes modélisées dans Blender** (sources_blender/plantes/generer_plantes.py, fichier plantes.blend rangé dans ../Archives OrbMeka/Blender), puis rendues en images sur fond transparent (assets/plants) : **ortie** (tiges droites, feuilles en cœur dentées, chatons), **lin** (tiges fines, fleurs bleu ciel), **herbes longues** (feuilles arquées, épis plumeux), **liane** (petites feuilles en cœur sur une tige en zigzag).
- Dans le jeu (scripts/plants.gd) : trois plaques croisées par plante (ortie jusqu'à 1,5 m, lin 1 m, herbes 1,5 m), une MultiMesh par sorte et par colonne, visibles jusqu'à 45 m ; on passe au travers. Liane : deux rubans enroulés en hélice autour du tronc.
- **Génération version 27** (nouveaux mondes ; les autres ne changent pas), par petites taches selon les milieux : **orties** en lisière des feuillus et des vergers et au bord de l'eau ; **lin** dans les prairies et clairières ; **herbes longues** dans les prairies, lisières et clairières ; **lianes** sur environ un tiers des tilleuls du cœur des forêts de feuillus. Jamais dans l'eau, le sable, la boue, le gravier, la neige, la pierre ni sur la litière d'aiguilles. Pas de récolte (série 0.0.6).
- **Monde d'essai T46** (graine 1420169977) ; la vitrine de l'accueil le montre.

Tests concernés réussis (nouveau test « plants » : les trois plantes poussent, bons milieux, jamais dans l'eau ni le sable, lin hors des forêts, orties en lisière ou près de l'eau, lianes sur des tilleuls de feuillus, affichage, génération 26 sans plantes). Mesures en lisière d'une forêt de feuillus, génération 26 puis 27, sans limite d'images : PC 218 → 229 FPS, rendu Web 315 → 312 (pas de coût visible).
À tester manuellement : aspect des plantes de près (les orties restent un peu plates), taches de lin, lianes sur les tilleuls.

## 0.0.6.15 — Sol d'aiguilles et vergers sauvages (#181)
Version publiée (avec 0.0.6.14).
- **Génération version 26** (nouveaux mondes ; les autres ne changent pas).
- **Sol d'aiguilles** sous les pinèdes (un peu en dedans de la lisière) : nouvelle matière « litière d'aiguilles », couche de 20 cm sur la terre, brun-orangé avec de fines aiguilles couchées en tous sens et des taches sombres ; pas d'herbe dessus. Visible aussi au loin (terrain simplifié).
- **Verger sauvage** : troisième sorte de forêt, en plaine (environ 1 forêt de plaine sur 4) : pommiers et noisetiers clairsemés dans l'herbe, de toutes tailles.
- **Monde d'essai T45** (graine 1193425969) ; la vitrine de l'accueil le montre.

Tests concernés réussis (test « forests » : vergers sauvages seulement de pommiers et noisetiers, aiguilles seulement sous les pinèdes et en surface, génération 25 inchangée). Mesures au cœur d'une pinède (même graine), génération 25 puis 26, sans limite d'images : PC 215 → 292 FPS, rendu Web 283 → 338 (moins d'herbe à dessiner).
À tester manuellement : marcher dans une pinède (aspect du sol), trouver un verger sauvage.

## 0.0.6.14 — Grandes montagnes douces (#184)
Version locale (publiée avec 0.0.6.15).
- **Génération version 25** (nouveaux mondes ; les autres ne changent pas) : montagnes plus grandes, 24 à 36 m de haut (20 à 32 avant) et 70 à 115 m de rayon (40 à 70 avant), crêtes moins marquées : pentes moyennes de 0,61 au lieu de 0,77 (environ 31° au lieu de 38°), moins de passages trop raides. Chaînes de montagnes plus douces aussi. Les montagnes raides restent, rares.
- Un peu moins de montagnes (environ 10 de terre par monde), mais elles couvrent plus de sol (30 à 40 %, selon la graine).
- **Pins plus haut** : pins et pinèdes montent jusqu'aux trois quarts des pentes ; environ 30 % des forêts naissent sur les pentes des montagnes (pinèdes).
- Rivières toujours présentes (1 à 3 par monde selon la graine).
- **Monde d'essai T44** (graine 4088120467) ; la vitrine de l'accueil le montre.

Tests concernés réussis (montagnes de la génération 25 plus hautes et plus douces ; forêts, arbres, terrain, eau, mondes anciens : les tests d'anciennes versions gardent leurs anciens réglages de montagnes). Mesures dans la même séance (graine de T43), génération 24 puis 25, sans limite d'images : PC à l'arrêt 685 → 398 FPS, en vol 106 → 93 ; rendu Web 702 → 672 et 166 → 139 (plus de terrain visible avec les grandes montagnes ; large marge avec la limite de 60).
À tester manuellement : monter sur une grande montagne, pinèdes sur les pentes, rivières.
Prochaines étapes décidées : finir les forêts (sol d'aiguilles, verger sauvage), plantes à fibres et lianes (#182), puis agrandir les mondes (#183).

## 0.0.6.13 — Forêts (#138)
Version publiée (avec 0.0.6.10 à 0.0.6.12).
- **Génération version 24** (nouveaux mondes ; les autres ne changent pas) : environ 18 forêts de 25 à 40 m de rayon (un quart du sol), bord irrégulier ; réglage « Forêts » des mondes personnalisés.
- **Deux sortes** : **pinède** au pied et sur les pentes basses des montagnes (seulement des pins) ; **forêt de feuillus** en plaine (grands tilleuls au cœur, noisetiers en sous-bois).
- **Lisières** : arbres plus espacés et plus petits vers le bord ; au bord des feuillus, noisetiers, pommiers et petits tilleuls. **Clairières** d'herbe dans les grandes forêts, parfois avec un grand arbre seul au milieu.
- Arbres sur une grille de 5,5 m un peu décalée, serrés au cœur ; jamais dans l'eau, le sable, la boue ni sur les pentes trop raides (des trous dans la forêt là où elle touche un désert ou un lac). Les arbres isolés et petits groupes restent hors des forêts. Environ 1 260 arbres dans un monde de 512 m.
- **Monde d'essai T43** (graine 2114718997) ; la vitrine de l'accueil le montre.

Tests concernés réussis (nouveau test « forests » : nombre, sortes et taille des forêts, part du sol, espèces du cœur et de la lisière, grands arbres au cœur, densité, clairières, arbres isolés dehors, génération 23 sans forêt). Mesures au cœur d'une forêt, sans limite d'images : PC 330 → 216 FPS (feuillus), 462 → 189 (pinède) ; rendu Web 445 → 299 et 414 → 253 (environ 3 ms de plus par image, large marge avec la limite de 60).
À tester manuellement : se promener dans une forêt et en lisière, clairières, fluidité sur un PC plus faible et sur la page Web.

## 0.0.6.12 — Pins et tilleuls (#146)
Version locale (publiée avec 0.0.6.13).
- **Petit sifflement corrigé** : le jeu calculait jusqu'à 240 images par seconde (plus de 500 sans synchronisation), même dans les menus ; la carte graphique pouvait siffler ou grésiller. Nouveau réglage Paramètres → Vidéo → Jeu : **Images par seconde au plus** (60 par défaut, 30 à 240), appliqué aux menus et au jeu.
- **Pin sylvestre** fait dans Blender : tronc droit, écorce orangée ; branches en étages, touffes d'aiguilles bleu-vert, petites pommes de pin. Jeune : conique et garni jusqu'en bas ; adulte : tronc nu sur plus de la moitié de sa hauteur (quelques chicots), cime large et aplatie. Tailles 1 à 5 : 7,6 / 11,6 / 15,8 / 18,9 / 21,9 m.
- **Tilleul** fait dans Blender : tronc droit, écorce grise fissurée, branches qui montent, couronne ovale haute et dense, feuilles en cœur. Tailles 1 à 5 : 6,6 / 10,3 / 14,3 / 17,3 / 20,1 m.
- Version légère dans le jeu (comme les arbres fruitiers) : aiguilles et feuilles en plaques avec une image de grappe (dessinée en code), 2 000 à 9 200 triangles de près, 280 à 1 500 au loin. Versions détaillées de la taille standard dans `arbres_detail.blend` (archives Blender).
- **Génération version 23** (nouveaux mondes ; les autres gardent exactement leurs arbres) : pins et tilleuls seuls ou par 2 à 3, dans une zone sur 16 (nouveau réglage « Pins et tilleuls ») ; trois fois plus souvent au pied et sur les pentes douces des montagnes, où ce sont surtout des pins (pentes un peu plus raides permises), deux fois plus en lisière, où ce sont plutôt des tilleuls ; 7 m au moins entre eux. Environ 280 pins et 140 tilleuls dans un monde de 512 m.
- **Monde d'essai T42** (graine 1755064997) ; la vitrine de l'accueil montre un pin, un tilleul et un pommier.

Tests concernés réussis (limite d'images par seconde ; test « trees » : quatre espèces, pins surtout au pied des montagnes, espacement, génération 22 inchangée, hauteurs ; générations et mondes anciens). Mesures dans la même séance, 0.0.6.11 puis 0.0.6.12 : à l'arrêt et face aux arbres, FPS au plafond de 120 du PC dans les deux cas ; en vol, 55 → 57 sur PC, 60 → 58 en rendu Web (bruit de mesure).
À tester manuellement : le sifflement a-t-il disparu ; aspect des pins et tilleuls de près et de loin ; monde T42.

## 0.0.6.11 — Arbres de cinq tailles (#178, #180)
Version locale (publiée avec 0.0.6.13).
- **Arbres plus réalistes** (taille 3, standard) : pommier de 7,5 m au tronc plus large, tronc dégagé jusqu'aux premières branches vers 2 m, couronne plus large en haut ; noisetier de 5,8 m, tiges plus épaisses, feuillage à partir d'environ 1 m.
- **Cinq tailles par espèce**, chacune son propre modèle (un grand arbre a un tronc plus épais et plus de branches, pas le même arbre agrandi) : 1 petit, 2 plutôt petit, 3 standard, 4 plutôt grand, 5 grand. Pommier 4,0 / 5,5 / 7,4 / 8,7 / 9,7 m ; noisetier 3,0 / 4,3 / 5,8 / 6,5 / 7,5 m. De près : 5 900 à 14 900 triangles (pommier), 3 500 à 11 200 (noisetier) ; au loin : 100 à 1 500.
- **Génération version 22** (nouveaux mondes) : tailles tirées selon la graine (15 % petit, 25 % plutôt petit, 30 % standard, 20 % plutôt grand, 10 % grand) ; arbres d'un groupe à 5 m au moins. Les mondes en génération 21 gardent leurs arbres aux mêmes endroits ; leurs trois variantes deviennent les tailles 3, 4 et 2.
- Blender : le générateur garde la version détaillée de la taille 3 dans `arbres_detail.blend` (rangé dans ../Archives OrbMeka/Blender) et fait les autres tailles « en forme seulement » pour la version légère (`version_jeu.py`).
- **Monde d'essai T41** (graine 1112514211) ; la vitrine de l'accueil le montre.

Tests concernés réussis (test « trees » : cinq tailles, standard la plus courante, groupes espacés, génération 21 inchangée, modèles de plus en plus hauts ; générations et mondes anciens). Mesures dans la même séance, 0.0.6.10 puis 0.0.6.11 : à l'arrêt et face aux arbres, FPS au plafond de 120 dans les deux cas (PC et Web) ; en vol, 58 → 58 sur PC, 60 → 61 en rendu Web.
À tester manuellement : aspect des cinq tailles de près et de loin, forme des grands pommiers (tailles 4 et 5), buter contre un tronc, monde T41.

## 0.0.6.10 — Arbres faits dans Blender (#138)
Version locale (publiée avec 0.0.6.13).
- **Pommier et noisetier refaits dans Blender** (sources_blender/arbres). Pommier : 5,7 m de haut, axe central, trois étages de branches, couronne pleine jusqu'en bas, branches basses presque à plat dont le bout retombe, pommes bien visibles. Noisetier : touffe de tiges, noisettes en grappes de 2 ou 3 avec leur collerette, au bord du feuillage.
- **Deux versions** : la version détaillée (1,3 million de triangles pour le pommier, 450 000 pour le noisetier) reste dans `arbres_detail.blend` (rangé hors du dépôt, dans ../Archives OrbMeka/Blender) ; le jeu lit une **version légère** faite à partir d'elle (`version_jeu.py` → assets/trees) : branches à peu de facettes, feuillage en plaques croisées avec une image de grappe de feuilles (bords découpés), fruits simples. De près : 8 300 triangles (pommier), 5 900 (noisetier) ; au loin (40 à 150 m) : 1 000 et 560.
- Un modèle par espèce : les trois variantes de la génération donnent un arbre normal, grand ou jeune (taille). Placement inchangé : **mêmes mondes**, pas de nouvelle génération.
- **Monde d'essai T40** (graine 1814019520) ; la vitrine de l'accueil le montre.

Tests concernés réussis (test « trees » mis à jour : modèles Blender, feuillage découpé, hauteur du pommier). Mesures dans la même séance, anciens puis nouveaux arbres, face à 3 arbres : 514 → 400 FPS sur PC, 480 → 461 en rendu Web (environ 0,5 ms de plus par image) ; en vol et à l'arrêt, différences dans le bruit de mesure.
À tester manuellement : aspect de près et de loin, passage d'un modèle à l'autre, buter contre un tronc, monde T40.

## 0.0.6.9 — Pommiers et noisetiers (#149, #138)
Version publiée (avec 0.0.6.6 à 0.0.6.8).
- **Génération version 21** (nouveaux mondes ; les anciens ne changent pas) : premiers arbres fruitiers, selon la graine. Dans une zone sur 14 environ (réglage « Arbres fruitiers » des mondes personnalisés), un arbre seul ou un petit groupe de 2 à 3, plus souvent en lisière (près d'un lac, au pied d'une montagne, au bord d'un désert). Environ 400 arbres dans un monde de 512 m.
- Seulement sur l'herbe : jamais dans l'eau ni sur la rive, ni sur le sable, la boue, le gravier, la neige ou la pierre, ni sur une pente raide, ni contre un rocher.
- **Modèles** faits en code (scripts/trees.gd), formes douces : **pommier** (tronc un peu penché, branches, couronne ronde de boules de feuilles, pommes rouges à orangées) et **noisetier** (touffe de tiges droites, feuillage plus clair, noisettes par 2 ou 3). Trois variantes chacun (rond, large, jeune ; touffe moyenne, grande, petite), taille et orientation au hasard.
- **Au loin** : modèle détaillé jusqu'à 40 m, simplifié (tronc + une boule) jusqu'à 150 m, puis rien. Environ 800 à 1 600 sommets par arbre de près, une centaine au loin.
- **Collision** du tronc (ou du pied de la touffe). Pas de récolte ni de coupe : la pioche et la pose ne font rien sur un arbre.
- **Monde d'essai T39** (graine 1820305098, génération 21) ; la vitrine de l'accueil montre trois arbres sur l'herbe.

Tests concernés réussis (nouveau test « trees » : même graine = mêmes arbres, autre graine = autres arbres, pas d'arbre dans l'eau, le sable ou sur une pente raide, génération 20 sans arbre et relief identique, modèles et distances, tronc solide, pas de coupe). Mesures dans la même séance, génération 20 puis 21 : vol rapide 63 → 64 FPS sur PC, 71 → 68 en rendu Web ; à l'arrêt 239 dans les deux cas.
À tester manuellement : aspect des arbres de près et de loin, passage d'un modèle à l'autre, buter contre un tronc, monde T39.

## 0.0.6.8 — Nager
Version locale (publiée avec 0.0.6.9).
- **Nage** (scripts/player.gd) : eau à plus de 1,1 m au-dessus des pieds (lacs, eau libre) : on nage. Sans rien toucher, on remonte et on flotte, les yeux juste hors de l'eau.
  Espace maintenu : monter ; Y maintenu : plonger ; avancer en regardant vers le bas plonge aussi. R : nager vite. Plus lent qu'à pied (2,6 m/s).
  Espace à la surface contre une rive ou sur le fond : on sort de l'eau d'un bond. Eau peu profonde : on marche moins vite. Les rivières emportent doucement vers l'aval.
- **Correction : on voyait à travers les montagnes.** Certaines zones de 8 m en haut des montagnes n'étaient jamais construites (le sommet était mesuré trop grossièrement) : un trou laissait voir le monde derrière. Les zones suivent maintenant la vraie hauteur du sol (0 zone manquante sur tout le monde T37, 20 avant). Les mondes ne changent pas.
- **Monde d'essai T38** (graine 397857267, génération 20) ; la vitrine de l'accueil le montre.

Tests concernés réussis (nouveau test « swim » : flotter les yeux hors de l'eau, plonger, remonter, vitesse, rester à la surface, plonger en regardant en bas, pas de nage au sec, courant vers l'aval, aucune zone de sol oubliée). Captures : sommet complet, vue à la surface d'un lac.
À tester manuellement : nager, plonger, sortir de l'eau sur une rive raide, nager dans une rivière ; dire si l'on voit encore à travers quelque chose (où, et en regardant quoi).

## 0.0.6.7 — Rivières (#124)
Version locale (publiée avec 0.0.6.9).
- **Correction de l'eau qui coule** : l'eau garde un élan d'une case à l'autre (calcul en petits pas) ; un fossé se met au niveau du lac en 10 à 15 s au lieu de garder une longue pente d'eau.
- **Génération version 20** (nouveaux mondes) : **rivières** selon la graine. Sources sur environ une montagne sur deux, descente jusqu'au lac de plaine le plus proche (plus bas que la source), jamais près d'un lac de montagne.
- Lit creusé dans le terrain, fond en **gravier**, sans rochers ; l'eau reste sous les rives et descend toujours.
- **Eau en mouvement** : ruban d'eau animé dans le sens du courant (shaders/river.gdshader), un peu d'écume sur les bords.
- Pour l'eau qui coule, une rivière est une source sans fin et un puits : un fossé creusé depuis une rivière se remplit.
- **Monde d'essai T37** (graine 1019681621, génération 20) ; la vitrine de l'accueil le montre.

Tests concernés réussis (rivières qui descendent jusqu'aux lacs, eau sous les rives, même graine = mêmes rivières, gravier dans le lit, version 19 sans rivière ; eau du fossé au niveau du lac après 30 s). Mesures dans la même séance : FPS identiques entre génération 19 et 20 ; environ 130 ms de plus à la première construction des rivières d'un monde.
À tester manuellement : suivre une rivière depuis sa source jusqu'au lac (aspect, animation), creuser un fossé depuis une rivière. Pas encore de nage.

## 0.0.6.6 — L'eau coule (#124, début)
Version locale (publiée avec 0.0.6.9).
- **Eau qui coule** (scripts/water.gd) : chaque case de 50 cm a un fond (le haut du terrain) et une hauteur d'eau ; l'eau passe vers les cases voisines plus basses, sans jamais se créer ni se perdre. Creuser à côté d'un lac fait couler son eau dans le trou ou le fossé.
- **Lacs-réservoirs** : l'eau qui sort d'un lac le fait baisser (volume ÷ surface) ; un lac peut se vider. Le relief du lac ne change pas.
- **Seulement près du joueur** (32 m) et seulement les cases qui bougent : rien à calculer quand l'eau est calme.
- **Sauvegarde** dans le dossier du monde, seulement si l'eau a bougé : `eau/lacs.json` (niveaux des lacs) et `eau/cases.json` (eau libre). Relue à l'ouverture.
- Sous l'eau : la vue sous-marine suit aussi l'eau libre et les lacs qui ont baissé.
- **Monde d'essai T36** (graine 3460613564) ; la vitrine de l'accueil le montre.

Tests concernés réussis (nouveau test « water » : le fossé se remplit, le lac baisse du même volume à 1 % près, sauvegarde et relecture, aucun fichier si l'eau n'a pas bougé). Mesures : un pas de calcul 0,7 ms avec un fossé en train de se remplir ; FPS identiques à 0.0.6.5 (repos 240, vol rapide environ 74 sur PC).
À tester manuellement : creuser un fossé depuis un lac, regarder l'eau arriver, rouvrir le monde. Pas encore de rivières ni de nage.

## 0.0.6.5 — Sous-sol plus profond, cailloux de calcaire et de silex
- **Génération version 19** (nouveaux mondes) : 5 m de terre, **20 m de pierre** et **20 m de pierre sombre**, puis la Roche-mère à 45 m (avant : 10 m et 10 m, Roche-mère à 25 m). Grottes et crevasses descendent jusqu'à la nouvelle Roche-mère.
- **Cailloux de calcaire** (nouveaux, environ 2 par zone, plus sur les pentes, au bord de l'eau et dans le gravier) et **cailloux de silex** : de toutes les tailles (8 à 60 cm), autant de gros que de petits. Les rochers de calcaire (1 sur 5) restent.
- **Monde d'essai T35** : créé dans la liste des mondes (mode par défaut, génération standard, graine au hasard 3718082877) ; la vitrine de l'accueil montre ce monde. Un monde d'essai par version (T36 à la prochaine).
- Test de casse rendu fiable (le terrain sous le joueur est construit avant de viser).

Tests concernés réussis (couches de la version 19, cailloux de toutes tailles, anciens mondes inchangés). Mesures dans la même séance (PC plus lent qu'au début de la séance) : génération 18 et 19 à peu près pareilles, environ 50 FPS en vol rapide sur PC et en rendu Web.
À tester manuellement : creuser jusqu'à la Roche-mère (45 m), cailloux de calcaire et de silex, monde T35, vitrine.

## 0.0.6.4 — Calcaire, charbon et silex
Version locale (pas encore publiée). Issues #143 et #134.
- **Génération version 18** (nouveaux mondes), dans la pierre, en sous-cellules de 50 cm :
  - **calcaire** : poches ou couches minces de 16 à 48 sous-cellules, seulement dans la pierre claire, environ 8 % (≈ 336 par zone de pierre claire) ; gris très clair à beige, mat, un peu granuleux ;
  - **charbon** : filons allongés de 4 à 12 sous-cellules dans la pierre claire et sombre, environ 1,5 %, jamais dans le calcaire ; noir mat en couches, quelques éclats brillants ;
  - **silex** : rognons de 1 à 3 sous-cellules au cœur du calcaire (3 à 6 par zone, environ 9 sous-cellules, un peu plus de 1 % du calcaire) ; gris foncé à noir, lisse, croûte blanche crayeuse autour.
  Jamais dans la terre ni la Roche-mère. Dans une zone en partie seulement de pierre : en proportion.
- **Surface** : silex parmi les cailloux (environ 3,5 par zone, plus près de l'eau et sur les pentes, jusqu'à 8 dans le gravier) ; environ 1 rocher sur 5 en calcaire, et 1 sur 4 de ceux-là cache un rognon de silex, visible en le creusant.
- **Pioche** : calcaire et charbon en 1 coup par sous-cellule, silex en 2 ; ils ne tombent pas. Pas de récolte.
- **Rendu** : une donnée de plus par sommet du terrain (CUSTOM0), vérifiée sur PC et en rendu Web.

Tests concernés réussis (proportions sur des zones entières : calcaire 8,8 %, poches de 32 sous-cellules en médiane ; charbon 1,6 %, filons de 8 ; silex aux bons endroits ; anciens mondes et terre inchangés). Mesures (vol rapide, 3 essais) : PC environ 74 FPS (80 en 0.0.6.3), rendu Web environ 83 FPS (103 en 0.0.6.3) : le calcul des minerais quand de nouvelles zones apparaissent coûte environ 20 % de plus ; à l'arrêt, rien ne change.
À tester manuellement : creuser dans la pierre pour voir le calcaire et le charbon, casser un rocher de calcaire, silex au bord de l'eau, fluidité dans un navigateur.

## 0.0.6.3 — Cailloux et lacs de montagne
Version locale (publiée avec 0.0.6.5).
- **Génération version 17** (nouveaux mondes) : **cailloux** posés sur le sol, 7 tailles (8 à 60 cm : le plus gros ne dépasse pas le plus petit rocher) et les 7 formes des rochers ; un peu partout, bien plus nombreux sur le gravier, au pied des montagnes et au bord des lacs ; plus de petits que de gros (environ 4,6 par zone de 8 m).
- **Pioche** : les petits cailloux partent en 1 coup, les plus gros en 2 ou 3 (ils rapetissent entre deux coups). Cassés, ils sont gardés dans objets.json (« cailloux_casses ») ; pas de récolte. Les petits ne gênent pas la marche, les deux plus grosses tailles arrêtent le joueur.
- **Lacs de montagne** : jamais collés l'un à l'autre (le replat de l'un écrasait le bord de l'autre : de l'eau restait en l'air, parfois sur tout le bord). Plusieurs lacs par montagne restent possibles. Les mondes déjà créés gardent leurs lacs.
- Tests du menu : le terrain est terminé avant de vérifier l'herbe (depuis 0.0.6.2, seule la colonne du joueur est faite tout de suite).

Tests concernés réussis. Mesures : sur 5 graines, plus aucun lac de montagne avec de l'eau hors du sol (avant : 1 sur 10) ; vol rapide PC environ 80 FPS, rendu Web environ 100 FPS, sans image de plus de 33 ms ou presque.
À tester manuellement : marcher sur le gravier parmi les cailloux, les casser à la pioche, lac de montagne vu de près, fluidité dans un navigateur.

## 0.0.6.2 — Jeu plus fluide
Version locale (publiée avec 0.0.6.5).
- **Herbe** : envoyée d'un coup à la carte graphique (avant : deux appels par touffe, puis une relecture) : environ 0,3 ms par carré de 8 m au lieu de 27 ms. Même herbe.
- **Terrain** : la file construit zone par zone (une colonne de montagne prenait jusqu'à 50 ms d'un coup) ; seule la colonne du joueur est faite tout de suite.
- **Vue** : zones visibles gardées par colonne, morceaux, herbe et objets retrouvés par colonne (pire image de la mise à jour : 21 → 4 ms).
- **Maillage** du terrain lisse : tableaux simples au lieu de dictionnaires (8 % plus rapide, même résultat vérifié sur 160 zones).

Tests concernés réussis. Mesures (3 essais) : ouverture d'un monde 0,91 → 0,60 s ; vol rapide en rendu Web 86 → 113 FPS en moyenne, images de plus de 33 ms 45 → 2 ; sur PC, vol très variable selon l'essai (48 à 83 FPS, contre 46 avant).
À tester manuellement : fluidité en volant et en marchant, sur PC et dans un navigateur.

## 0.0.6.1 — Neige, gravier et pioche
- **Génération version 16** (nouveaux mondes) : neige en haut d'environ 1 montagne sur 4 ; gravier au pied des montagnes et sur la rive d'environ 1 lac sur 3 (#122). Ils glissent comme le sable.
- **Sous l'eau** : brume bleu-vert proche, voile teinté, surface claire vue de dessous. L'eau vue de dessus ne change pas.
- **Pioche** : la pierre se casse une sous-cellule de 50 cm par coup (pierre sombre : 2 coups ; Roche-mère jamais) ; les rochers se creusent morceau par morceau, gardés dans objets.json. Éclats et petit son de choc fait dans le jeu.
- **Lointain** : plus de trou en s'approchant d'une montagne (le relief lointain reste tant que le détail n'est pas affiché).
- **Contrôles** : Échap et un clic ailleurs annulent le choix d'une touche (les touches ne changent plus toutes seules) ; ✕ pour désactiver une touche seule. Creuser sans effet : message.

Tests : tous réussis (59). Mesures : vol rapide sur PC environ 47 FPS (56 avant la génération 16) ; coup de pioche : pierre 25 à 40 ms, plus gros rocher jusqu'à 80 ms.
À tester manuellement : montagne enneigée, gravier, plongée dans un lac, casser en maintenant le clic, gros rocher creusé puis monde rouvert, fluidité dans un navigateur.

## 0.0.6 — Monde plus grand, mondes en sécurité
Début de la série « Monde 2 ».
- **Génération version 15** (nouveaux mondes) : monde de **64 × 64 zones** (512 m, contre 384 m). Les mondes déjà créés gardent 48 × 48 zones (#135).
- **Mes mondes** : « ! » jaune à droite des mondes d'une ancienne génération ; les ouvrir demande une confirmation.
- **Paramètres généraux → Mondes** : cacher les anciens mondes ; **dossiers sécurisés** (onglets Par défaut, Sécurisés, Versions sécurisées), rangés à part et jamais lus par les anciennes versions du jeu ; rangement automatique des anciens mondes, avec exceptions ; sous-dossiers (+) et bouton Déplacer.
- **Informations** : mises à jour du jeu, de la génération et des menus. **Historique** : version de génération et des menus de chaque version.
- **Icône du jeu** : l'orbe au-dessus d'une crevasse.

Tests : tous réussis (59). Mesures (rendu Web simulé sur PC) : à l'arrêt 210 FPS, en vol 63 FPS sur PC et 29 en rendu Web (34 avant) ; ouverture d'un monde 0,95 s (0,83 avant).
À tester manuellement : bord du monde à 256 m, déplacer des mondes et ouvrir un sous-dossier, une ancienne version du jeu ne voit pas les mondes sécurisés, fluidité dans un navigateur.

## 0.0.5.37 — Grottes et crevasses
- **Génération version 14** (nouveaux mondes) : **grottes** (entrées dans environ 6 % des zones, environ 13 % de vide sous terre), certaines jusqu'à la Roche-mère, jamais creusée ; **crevasses en éclair** (environ 8 par monde), peu profondes à un bout, très profondes à l'autre. Curseurs dans le monde personnalisé.
- Plus de retour au départ dans les grottes : seulement sous le monde.
- **Liste des mondes** : un monde illisible est signalé et conservé, sans cacher les autres.
- **Optimisation** : accueil construit petit à petit (menu tout de suite disponible, 1,7 s de calcul contre 5 s), moins de grottes chargées depuis la surface, maillage et calcul plus rapides, même monde (empreintes identiques).
- **Vitrine** : vue en hauteur sur une grande crevasse.

Tests : tous réussis. Mesures PC, rendu PC et Web : images lentes en vol 13 ms, 400 à 600 FPS à vide sur ce PC. À tester manuellement : descendre une crevasse, entrer dans une grotte, fluidité dans un navigateur.

## 0.0.5.36 — Lointain plus net
- **Lointain** : plus de blocs gris (seuls les sommets rocheux restent gris), boue et argile moins sombres, brume seulement tout au bout.
- **Eau** : plus de double couche entre l'eau proche et l'eau lointaine.
- **Web** : distances plus courtes par défaut (affichage 6 zones, lointain 16, herbe 3), réglables dans Vidéo (#128).
- **Publication** : les envois sur `dev` vont sur une page d'essais privée (`ITCH_TARGET_DEV`) ; seules les versions avec un tag vont sur la page principale.

Tests choisis réussis. À tester manuellement : FPS et aspect dans un navigateur, page d'essais.

## 0.0.5.35 — Grands lacs et chaînes de montagnes
- **Génération version 13** (nouveaux mondes) : lacs deux fois plus grands en surface (petits 4 à 6 zones, moyens environ 20, grands environ 32), moins de petits lacs ; les plus grands sont choisis en premier sur tout le monde. Environ 10 % d'eau.
- **Chaînes de montagnes** : 3 à 5 sommets à la suite (curseur dans le monde personnalisé). Environ 18 % du sol en montagnes.
- Les rivières restent à faire.

Mesures sur 10 graines : eau 9,7 %, montagnes 17,7 %, déserts 10,9 %. Tests choisis réussis. À tester manuellement : aspect et fluidité sur le Web.

## 0.0.5.34 — Lacs de montagne
- **Génération version 12** (nouveaux mondes) : petits lacs (1 à 3 par montagne de terre douce) sur des replats, pas à flanc de pente.
- **Plus de lacs** ailleurs (moyens 1 sur 90, grands 1 sur 260) ; **moins de trous** (1 sur 30 et 1 sur 45) et bords moins ronds.

Tests : smooth_terrain, custom_generation ; tests choisis réussis. À tester manuellement : marcher autour d'un lac de montagne.

## 0.0.5.33 — Très grands déserts, montagnes de sable
- **Génération version 11** (nouveaux mondes) : environ 6 déserts par monde, de 40 à 48 zones, environ 10 % du sol en moyenne (de 3 à 17 % selon la graine).
- **Montagnes de sable**, dans les déserts : 10 à 16 m, pente d'environ 30°, sans pierre, 1 à 2 par monde en moyenne (curseur dans le monde personnalisé).
- **Trous** : un sur 3 environ a de la boue au fond. Les trous de boue restent.

Tests : smooth_terrain, custom_generation, custom_world_menu ; tests choisis réussis. Empreinte : anciennes générations inchangées. À tester manuellement : monter sur une montagne de sable.

## 0.0.5.32 — Trous de boue
- **Génération version 10** (nouveaux mondes) : parfois un trou de boue, 2 à 4 m de rayon, 60 cm à 1,2 m de fond, sans eau (1 chance sur 40 par zone, réglable dans le monde personnalisé). Même relief que la version 9 ailleurs.

Tests : smooth_terrain, custom_generation, custom_world_menu ; tests choisis réussis. À tester manuellement : entrer dans un trou et en sortir.

## 0.0.5.31 — Boue et argile glissantes
- **Boue** : un peu glissante, surtout dans les pentes. **Argile** : encore moins. Sur le plat, on ne glisse pas tout seul : le pas réagit juste un peu moins vite.

Tests : smooth_terrain ; tests choisis réussis. À tester manuellement : le ressenti en marchant sur les pentes.

## 0.0.5.30 — Mêmes couleurs sur PC et sur le Web
- **Couleurs** : PC et Web rapprochés, herbe plus sombre que l'ancien PC et plus claire que l'ancien Web : même tonemap, lumière
  réglée pour chacun, saturation un peu baissée sur le Web. Tout change un peu, pas seulement l'herbe.
- **Zones d'herbe** : grandes zones plus claires et plus sombres, les mêmes dans les brins, le sol et le lointain.

Mesures sur captures, herbe proche : PC #97b06b → #6d8452, Web #344f21 → #4a682f. Tests choisis réussis.
À tester manuellement : aspect dans un vrai navigateur (le rendu du navigateur peut différer un peu des captures).

## 0.0.5.29 — Erreur clavier du Web
- **Web** : le jeu ne demande plus la disposition du clavier, que le navigateur ne donne pas (erreur en boucle dans la console).
  Sur le Web, les noms de touches restent ceux d'un clavier QWERTY.

Tests choisis réussis. À tester manuellement : fluidité dans un navigateur, noms des touches sur clavier AZERTY.

## 0.0.5.28 — Licences dans Informations
- **Informations** : bouton **Licences**, qui ouvre la page existante (Retour et Échap reviennent à Informations).
- **Vitrine** : seulement le renard et le lapin.
- Vérification avant publication : mentions, licences, pas de secret ni de donnée personnelle dans le dépôt. Code : « Roche-mère » partout.

Tests : licences, menu_style, tests choisis réussis. À revérifier avant un lancement public : le nom « OrbMeka » (TMview).

## 0.0.5.27 — Roche-mère irrégulière
- **Roche-mère** : plus de fond avec des points : toute la surface en petites taches irrégulières (noir, gris foncé,
  gris clair, bleu et rouge), sans couleur principale. Notre propre motif, sans pixels.

Tests choisis réussis ; captures PC. À tester manuellement : aspect en jeu et sur le Web.

## 0.0.5.26 — Sous-sol plus profond (#130)
- **Génération version 9** (nouveaux mondes) : 5 m de terre, 10 m de pierre, 10 m de **pierre sombre** (un peu noircie,
  à la pioche aussi), puis seulement la **Roche-mère**, à 25 m. Même relief que la version 8 pour une même graine.
  Les mondes déjà créés gardent leurs couches.
- **Roche-mère** : nouvel aspect, fond gris-noir semé de points noirs, gris foncés, gris clairs, bleus et rouges.

Tests : smooth_terrain (couches, pioche, zones profondes), custom_generation ; tests choisis réussis. Empreinte : anciennes
générations inchangées. Captures PC d'un puits. À tester manuellement : creuser jusqu'en bas, aspect sur le Web.

## 0.0.5.25 — Jeu plus fluide, lointain plus rapide (#128)
- **Lointain (niveaux de détail)** : réécrit. Sommets partagés (bien moins de calcul pour la carte graphique), un sommet
  tous les 2 m, 4 m puis 8 m selon la distance ; relevé étalé sur plusieurs images (plus d'à-coup) et gardé
  (repasser au même endroit ne recalcule rien) ; calculé avant le terrain détaillé à l'ouverture.
- **Terrain détaillé** : maillage plus rapide, exactement le même terrain (empreinte vérifiée, génération 0 à 8).
- **Herbe** : complète jusqu'à 16 m, 3 fois moins de brins (plus larges) au-delà. **Ombres** : jusqu'à 64 m, 2 niveaux.
- **Eau des lacs** (version 7 et plus) : suit le contour du lac ; ne déborde plus sur la rive (défaut de 0.0.5.23).
- Tests : limite de mémoire par test à 3 Go (2 avant).

Mesures sur ce PC (vol à 12 m/s) : images lentes (95 %) de 16 à 3-5 ms ; triangles de 1343 k à 735 k.
Tests choisis réussis. À tester manuellement : fluidité sur le Web, aspect de l'herbe à 16 m, petits traits clairs
parfois visibles à la limite du terrain détaillé et du lointain (déjà là avant).

## 0.0.5.24 — Montagnes où l'on peut monter (#121)
- **Génération version 8** (nouveaux mondes ; les anciens ne changent pas) : un peu plus de montagnes (environ
  9 % du sol, 7 % avant). La plupart sont plus larges : on peut monter à pied jusqu'au sommet (toutes les montagnes
  douces mesurées). Quelques-unes (20 à 25 % au plus) sont **trop raides** pour y monter.
- **Monde personnalisé** : deux curseurs, « Montagnes où l'on peut monter » (1 sur 850) et « Montagnes raides »
  (1 sur 2800) ; réglage jusqu'à 1 sur 4000.
- **Vitrine** : nouvelle vraie graine (2171).

Tests : custom_generation, custom_world_menu (16 réglages), smooth_terrain ; tests choisis réussis.
Mesure à pied sur 12 graines (pente de moins de 45°, sans sauter), avant le dernier petit réglage des chances.
À tester manuellement : monter sur une montagne douce, essayer une raide, FPS sur le Web.

## 0.0.5.23 — Montagnes, grands lacs et grands déserts (#121, #124, #128)
- **Génération version 7** (nouveaux mondes ; les anciens mondes ne changent pas).
- **Montagnes** (notre propre forme) : 20 à 32 m de haut, environ 50 zones chacune, environ 7 % du sol (1 chance
  sur 700 par zone) ; pied doux, crêtes, bord irrégulier ; **cœur de pierre** qui monte vers le sommet (sommets
  rocheux) et quelques plaques de pierre sur les pentes. Jamais au départ, pas de lac ni de sable dessus.
  Les petites collines restent. On peut poser et creuser jusqu'à 40 blocs de haut (4 avant).
- **Lacs** : petits de 2 à 3 zones (rares, 1 sur 500), moyens d'environ 10 zones (les plus courants, 1 sur 180),
  grands d'environ 16 zones (rares, 1 sur 450) ; environ 5 % du sol en eau, comme avant ; bords irréguliers.
- **Déserts** : grands de 14 à 20 zones (1 sur 200), environ 9 à 10 % du sol.
- **Lointain plus rapide** : un point tous les 4 m au-delà de 2 carrés (2 m plus près), une seule hauteur par point,
  lacs proches rangés par zone ; une petite jupe cache les fentes. Curseurs des réglages : jusqu'à 1 sur 2000.
- **Vitrine** : vraie graine (719) avec deux montagnes au loin et un lac moyen.

Tests : custom_generation, custom_world_menu (15 réglages), smooth_terrain (tailles de lacs, montagnes à sommet
de pierre, zones hautes dessinées, lointain 2 m / 4 m) ; tests choisis réussis. Mesures sur 3 graines : déserts
9,6 %, eau 4,9 %, montagnes 6,9 %. Captures PC et Web d'une montagne, vitrine.
À tester manuellement : monter sur une montagne, creuser la pierre du sommet, vitesse du lointain sur le Web.

## 0.0.5.22 — Voir loin : niveaux de détail (#128)
- **Niveaux de détail** (notre propre méthode) : au-delà de la distance d'affichage (terrain détaillé), le terrain
  lointain est un relief simplifié par carrés de 4 × 4 zones (32 m), un point tous les 2 m, coloré selon ce
  qu'on y verrait (herbe, sable, argile, boue, eau des lacs) ; ni herbe, ni collision, ni changements du joueur.
  Il passe juste sous le bord du terrain détaillé (pas de fente) et se refait peu à peu en marchant.
- Nouveau réglage **Distance lointaine** (Vidéo → Jeu) : 24 zones par défaut, de 0 (aucune) à 48. La brume va
  jusqu'au bout du relief simplifié.
- **Boue** plus liquide : mate et gorgée d'eau, petites flaques (seules un peu brillantes), coulures lisses.
- **Argile** plus vraie : lisse, un peu humide, fines craquelures.

Tests : smooth_terrain (carrés lointains autour du terrain détaillé, jamais dessous, bord sous le terrain
détaillé, brume, distance 0), interface_info (réglage en plus) ; tests choisis réussis.
Captures PC (vue d'en haut) et Web (au sol, 4 ms par image).
À tester manuellement : marcher et voler loin, Distance lointaine de 0 à 48, FPS sur le Web.

## 0.0.5.21 — Lacs irréguliers, boue et argile grise (#121, #122, #124)
- **Génération version 6** (nouveaux mondes) : plus de lacs d'une zone ; **lacs d'environ 2 zones** (1 chance
  sur 26) et **grands lacs d'environ 4 zones** (1 sur 55), bords irréguliers, jamais l'un sur l'autre.
- **Bandes de 4 à 5 m autour des lacs**, irrégulières, selon le lac : tout argile ; moitié boue, moitié argile ;
  ou un tiers argile, un tiers herbe, un tiers boue. Fond : boue (ou argile).
- **Régions de boue** d'environ 2 zones, de forme irrégulière (1 chance sur 70 par zone).
- **Argile grise** (comme en vrai) au lieu d'orangée.
- **Déserts** : plus de petits ni de moyens, seulement des grands de 7 à 9 zones (1 sur 110), environ 8 % du sol.
- Mesures sur 3 graines : désert 7,8 %, eau 5,1 %, boue 6,3 %, argile en surface 8,7 % ; environ 39 lacs de
  2 zones et 18 grands lacs par monde.
- Les mondes déjà créés gardent leur génération.

Tests : smooth_terrain (lacs 2 et 4 zones, trois sortes de bords, régions de boue), custom_generation et
custom_world_menu (version 6, 13 réglages) ; tests choisis réussis. Captures PC et Web : grand lac et argile.
À tester manuellement : bords des lacs, couleur de l'argile, FPS sur le Web.

## 0.0.5.20 — Grand monde, argile, boue et lacs allongés (#121, #122, #124, #128)
- **Monde de 48 × 48 zones** (384 m, X et Z de −192 à 191 ; construction de −189 à 189), pour préparer les
  niveaux de détail (#128). Seules les zones à portée sont préparées : l'ouverture reste rapide (environ 0,5 s sur PC).
- **Génération version 5** (nouveaux mondes) : **lacs allongés** sur 1 × 2 zones (1 chance sur 48) en plus des
  petits lacs d'une zone (1 sur 24), tous deux réglables dans Monde personnalisé ; **boue** au fond et au bord
  des lacs (1 m), **argile** dessous (jusqu'à 2,5 m) et en **poches** dans la terre (1 chance sur 10 par zone,
  0,5 à 1 m sous l'herbe), réglable aussi.
- **Argile et boue** : nouvelles matières, avec leur aspect (argile orangée à grain fin, boue sombre et mouillée),
  sans herbe ; la boue glisse comme le sable, l'argile tient comme la terre. On peut les poser : molette
  (Sable, Terre, Argile, Boue, Pioche) ou touches 4 (argile) et 5 (boue).
- **Dossiers des mondes au nom du monde** (ex. mondes/Test12) : les mondes existants sont renommés à la prochaine
  ouverture du jeu ; renommer un monde renomme son dossier. Nom nettoyé (caractères interdits remplacés,
  pas de « .. », pas de nom réservé de Windows, « (2) » si déjà pris).

Tests : smooth_terrain (lacs 1 et 1 × 2 zones, boue, argile, poches, boue qui glisse, monde 48 × 48),
world_save (dossiers nommés, renommage, noms sûrs), custom_generation, custom_world_menu, world_consistency,
interface_info, menu, shortcuts_selection ; tests choisis réussis. Capture : lac allongé.
À tester manuellement : argile et boue (aspect, pose), lacs, dossiers renommés, FPS sur le Web.

## 0.0.5.19 — Rochers à miner et petits lacs (#121, #124)
- **Rochers plus gros** : de 60 cm (minuscule) à 5,4 m (énorme). Monde TestTailleRocher mis à jour.
- **Génération version 4** (nouveaux mondes) : rochers au hasard (1 chance sur 2 par zone, parfois deux ;
  bien plus de petits que de gros), et **petits lacs** (1 chance sur 24 par zone) : cuvette de 3,5 à 6 m de rayon,
  petit bord autour, eau calme bleu-vert un peu transparente avec des rides. Pas près de l'apparition ni de la plage.
  Réglables dans Monde personnalisé (Rochers, Petits lacs). Les mondes plus anciens n'en ont pas.
- **Miner un rocher** : pioche en main, clic gauche ; il se fend à chaque coup et casse au bout d'autant de coups
  que sa taille (1 à 7). Sans la pioche, un message. Les rochers cassés sont gardés (objets.json) et ne reviennent pas.
- L'eau ne coule pas encore et on ne nage pas : ce sera l'eau réaliste (#124).
- Ouverture d'un monde : environ 1,2 s sur PC (le reste du terrain arrive peu à peu).

Tests : smooth_terrain (rochers au hasard, plus de petits, minage, sauvegarde, pas de retour, lacs, anciens mondes
sans rochers), custom_generation et custom_world_menu (version 4, 12 réglages) ; tests choisis réussis.
Captures PC et Web : lac et rochers.
À tester manuellement : miner à la pioche, lacs, FPS sur le Web.

## 0.0.5.18 — Monde plus grand, déserts et rochers (#121)
- **Mondes de 20 × 20 zones** (160 m, X et Z de −80 à 79 ; construction de −73 à 73), anciens mondes compris
  (leur terrain d'origine ne change pas, il s'agrandit autour).
- **Génération version 3** (nouveaux mondes) : déserts sur environ 12 % du sol, tailles 1, 3 à 4 et 6 à 7 zones,
  plus de grands que de petits (petits 1 chance sur 133 par zone, moyens 1 sur 100, grands 1 sur 80) ;
  3 ou 4 trous énormes pour 256 zones (1 sur 72), jusque dans la pierre. Curseurs : de 1 sur 1 à 1 sur 400.
- **Roche-mère** : noire, teintée de rouge (au fond d'un puits creusé à la pioche).
- **Rochers (essai)** : une norme de 7 tailles (minuscule 40 cm, petit, plutôt petit, moyen, plutôt grand,
  grand, énorme 4 m) et 7 formes (rond, plat, dressé, anguleux, allongé, bosselé, en coin), faits dans le jeu
  (scripts/rocks.gd). Monde **TestTailleRocher** créé avec les 49 rochers et leurs étiquettes (objets.json).
  Les plus petits rochers restent plus gros qu'un gros caillou (les cailloux viendront à part).
- **Vitrine de l'accueil** : vrai terrain (collines, herbe dessus, brume), graine 20612.

Tests : smooth_terrain (Roche-mère, rochers), custom_generation et custom_world_menu (version 3, 1 sur 400),
world_consistency et interface_info (160 m) ; tests choisis réussis. Captures : rochers, vitrine.
À tester manuellement : TestTailleRocher, trous énormes, FPS du monde plus grand sur le Web.

## 0.0.5.17 — Distance d'affichage et relief version 2 (#121)
- **Distance d'affichage** (Vidéo → Jeu) : 8 zones de 8 m par défaut, de 1 à 32, comptée à l'horizontale.
  Toutes les zones où passe le sol d'une colonne proche sont affichées, même en volant très haut ;
  les plus lointaines arrivent peu à peu, d'abord plates. Brume au bord de la vue. Le monde fait toujours
  16 × 16 zones (128 m) : au-delà d'environ 8, rien de plus à voir pour l'instant.
- **Herbe** : distance réglée en zones (4 par défaut, 1 à 12) au lieu de mètres.
- **Génération version 2**, enregistrée avec chaque nouveau monde : relief moins plat (collines douces
  partout, longues ondulations, bosses ; les trous se creusent dedans), déserts aux bords irréguliers,
  plus rares (environ 1/6 du sol au lieu de 1/3) ; déserts moyens 2 à 4 zones, grands 4 à 6.
  Les mondes déjà créés gardent exactement leur génération (version 1 ou celle de 0.0.5.15).
- **Monde personnalisé** : « zone » au lieu de « chunk » ; chaque réglage dit ce qu'il donne dans le monde
  (nombre de reliefs ou de déserts sur 256 zones, part du sol en désert). Ce sont des chances par zone,
  pas des nombres maximum (cause des nombreux déserts du monde Test12 : 71 zones sur 256).
- **Informations** (accueil, page renommée) et **Informations du monde** (pause) : partie repliable
  « Génération du monde » qui explique comment le monde a été généré (graine, réglages, sous-sol).

Tests : smooth_terrain (distance horizontale, colonnes affichées et retirées, sol sous le joueur en vol,
brume), custom_generation (version 2, tailles, estimations, mondes version 1 inchangés),
custom_world_menu, interface_info, folds et menu mis à jour ; tests choisis réussis.
Captures PC (vue d'en haut) et Web (au sol). Ouverture d'un monde : environ 0,7 s sur PC.
À tester manuellement : marcher et voler loin, distance 1 à 32, FPS sur le Web.

## 0.0.5.16 — Mondes personnalisés
- Créer un monde → Options du monde → Monde personnalisé, sous la note des attributs.
- Catégorie Génération du terrain : dix barres de fréquence, 1/64 à gauche (rare), 1/1 à droite
  (chaque zone), tous les entiers intermédiaires. Une zone mesure 8 × 8 m.
- Sous chaque barre : Valeur par défaut et bouton ↻. Les valeurs connues viennent des mêmes constantes
  que la génération standard : petits déserts 1/8, crêtes et trous lisses 1/9. Les collines standards
  sont un relief continu jusqu’à 3 blocs, sans fréquence distincte pour les deux tailles.
  Catégories nouvelles : indiquées absentes et désactivées ; un interrupteur permet de les activer
  à 1/64. Le curseur actif conserve bien ses bornes 1/64 à 1/1.
- Déserts : petits (1 zone), moyens (4 à 6), grands (8 à 11), en groupes connexes ;
  les groupes peuvent se recouvrir. Les trois fréquences règlent le départ d'un désert par zone.
  Les déserts standards de 3 à 4 zones (1/12) n'ont pas d'équivalent exact dans ces nouvelles tailles.
- Collines : lisses de 1 bloc, lisses de 2 à 3 blocs, abruptes.
- Trous : plutôt lisses, abrupts, bien profonds (près de la pierre), grands trous atteignant
  2 à 3 blocs dans la pierre (fond entre Y −6 et −7). La Roche-mère reste intacte à Y −8.
- Appliquer sans changer les valeurs de référence conserve exactement la génération standard.
  Tant que les deux tailles de collines ne sont pas personnalisées, leur relief continu est conservé.
- Les reliefs peuvent se superposer ; leurs hauteurs ne s'additionnent pas indéfiniment.
  Le départ et la plage restent plats pour les reliefs ; à 1/1, le sable peut couvrir aussi le départ.
- Appliquer garde les choix ainsi que le nom, la graine et le mode. Annuler/Échap garde les choix
  précédemment appliqués. Génération standard retire la personnalisation.
- Les réglages sont enregistrés dans monde.json et l'index, champ generation version 1 : même graine
  et mêmes options donnent le même monde. Renommer, rouvrir et dupliquer conservent les options.
  Les mondes sans ce champ continuent d'utiliser exactement leur génération historique.
- Vidéo → Jeu : Distance d'affichage de l'herbe, de 8 à 96 m, 36 m par défaut (avant : 24 m).
  Appliquée immédiatement et sauvegardée dans les réglages vidéo ; la densité reste séparée.
- FPS : lecture directe de Engine.get_frames_per_second(), actualisée toutes les 0,5 s ;
  apparence conservée à la demande de l'utilisateur.

Validation : 18 suites pertinentes vérifiées sur 58 (31 %), génération, sauvegarde, menus,
paramètres et compatibilité ; les trois suites corrigées ont été revérifiées (dernier lot 5/5
avec les contrôles juridiques). Les valeurs par défaut et leur rétablissement ont ensuite été
revérifiés dans 8 suites (8/8). Deux tests à la fois, pics observés : CPU 31 %, mémoire 73 %.
Runner local : CPU et mémoire du PC surveillés, arrêt de nos seuls tests au-delà de 85 %,
quatre simultanés au maximum et réduction à deux si la charge monte ; pas de deuxième runner.
À tester manuellement : aspect des terrains extrêmes, défilement du menu et coût GPU de l'herbe,
notamment dans le navigateur. Aucun contrôle de la souris ni capture d'écran du PC pendant les tests.

## 0.0.5.15 — Relief varié et déserts (#121)
- Collines jusqu'à 3 m, surtout douces ; petites bosses partout (le sol est moins plat), toujours en gazon.
- Environ 1 zone de 8 m sur 9 : une crête abrupte (ça monte, puis ça tombe d'un coup).
- Environ 1 zone sur 9 : un trou, petit ou gros, jamais jusqu'à la pierre (3,5 m au plus) ; le gazon
  reste dedans (seul ce qu'on creuse soi-même perd son herbe).
- Environ 1 zone sur 8 : un petit désert (une zone) ; 1 sur 12 : le départ d'un grand désert (3 ou 4 zones).
  Sable sur 2 m, puis la terre ; ce sable tombe et glisse comme le sable posé ; pas d'herbe.
- Toujours plat autour de l'apparition et de la plage ; même graine = même monde.

Tests : smooth_terrain (fréquences sur 1600 zones, déserts en sable, trous avant la pierre) ;
tests choisis réussis. Captures PC (vue d'en haut) et Web (désert). Ouverture : environ 0,9 s sur PC.
À tester manuellement : se promener (crêtes, trous, déserts), FPS et ouverture sur le Web.

## 0.0.5.14 — Petites collines (#121)
- La graine crée de petites collines de terre douces (1,6 m au plus, jamais sous Y 0), plates autour
  de l'apparition et de la plage. Même graine = mêmes collines. L'herbe pousse dessus.
- Ouverture rapide : les zones proches sont faites tout de suite, les autres peu à peu pendant le jeu
  (d'abord plates, quelques-unes par image). Calcul d'une zone bien plus rapide (2 à 5 ms sur PC).
- Clic gauche ou droit maintenu : le geste se répète (creuser, poser, aplanir, lisser, pioche),
  au rythme de Attributs → Blocs.
- B + molette haut : geste plus grand ; B + molette bas : plus petit (l'ancien réglage par défaut
  enregistré est mis à jour tout seul).

Tests : smooth_terrain (collines, même graine, herbe sur les collines, faces bien tournées, chargement
peu à peu, B + molette), breaking et action_timing (répétition) ; tests choisis réussis.
Captures PC et Web : collines. Ouverture d'un monde : environ 0,5 s sur PC.
À tester manuellement : marcher sur les collines, clic maintenu, FPS et ouverture sur le Web.

## 0.0.5.13 — La pioche
- La pioche rejoint la sélection existante : molette Sable → Terre → Pioche, ou touches 1, 2, 3.
  Un petit texte en bas dit « Outil : Pioche » quand on la prend.
- Pioche en main (vue à la première personne) : clic gauche casse la terre et aussi la pierre,
  jusqu'à la Roche-mère (toujours incassable). Sans la pioche, la pierre ne casse pas (un message le dit).
- Animation simple : la pioche s'abat et revient (0,25 s), des éclats gris (pierre) ou bruns (terre) volent.
- La pioche ne pose rien ; aplanir et lisser ne touchent pas la pierre.

Tests : smooth_terrain (pioche, pierre, Roche-mère, éclats), prototype et shortcuts_selection mis à jour ;
tests choisis réussis. Capture PC : pioche en main.
À tester manuellement : coup de pioche et éclats, creuser la pierre jusqu'à la Roche-mère.

## 0.0.5.12 — Pierre et Roche-mère (#121)
- Sous le gazon : 4 m de terre (comme avant), puis 4 m de pierre, puis la Roche-mère, à 8 m sous le sol.
- La pierre a son aspect (roche grise, veines sombres), sans herbe ; elle ne tombe jamais.
  Elle ne se casse pas encore (plus tard, avec une animation) : « La pierre ne se casse pas encore. »
- La Roche-mère est incassable et porte tout le monde.
- La terre et le sable tombent plus lentement (0,15 s par 50 cm au lieu de 0,06), pour bien les voir tomber.

Tests : smooth_terrain (couches, pierre incassable, fond de puits en pierre, la pierre ne tombe pas) ;
tests choisis réussis. Capture PC : puits jusqu'à la pierre.
À tester manuellement : creuser jusqu'à la pierre, voir tomber la terre et le sable.

## 0.0.5.11 — Gravité de la terre et du sable
- Un point de terre ou de sable sans rien juste dessous tombe, 50 cm à la fois (on le voit descendre).
- Talus : le sable glisse sur le côté dès qu'il dépasse son voisin de 50 cm (pentes de 45° au plus),
  il s'étale en tas bas ; la terre tient en petites piles (jusqu'à 1 m de haut sur 50 cm de large).
  Le sol de départ se comporte comme la terre : creuser un puits de plus d'1 m fait s'ébouler les bords.
- Un vide plus loin (pas juste dessous ni à côté) ne fait rien tomber.
- Avant d'enregistrer, ce qui tombe encore est posé à sa place.
- Plus de page Comment jouer (ni de touche F2) : la pause garde Paramètres et Informations du monde.

Tests : smooth_terrain (gravité : chute, sable qui s'étale, pile de terre, trou dessous ou plus loin) ;
pause, shortcuts_selection, appearance, world_info, menu_style, controls_groups mis à jour ;
tests choisis réussis. Capture PC : tas de sable et de terre après la chute.
À tester manuellement : voir tomber la terre et le sable, creuser sous une pile, FPS sur le Web.

## 0.0.5.10 — Touches modifiables et corrections des pinceaux
- Paramètres → Contrôles → Blocs : « Pinceau suivant » (B + T), « Geste plus grand » (B + molette bas)
  et « Geste plus petit » (B + molette haut) se changent comme les autres touches.
- Nouvelle partie Raccourcis : Retour aux mondes (F1), Comment jouer (F2), Informations du monde (F3),
  Changer de vue (F4), modifiables. Seule Échap (pause) reste réservée.
- Aplanir et lisser n'ajoutent plus jamais de matière : aplanir coupe les bosses, lisser adoucit ;
  seul Poser ajoute du sable ou de la terre.
- Terre posée sur la plage : elle reste de la terre (avant, la plage la peignait en sable).
- Le terrain est enregistré point par point (gestes « figés » dans la grille) : en revenant dans le
  monde, il est exactement le même.

Tests : controls, controls_groups, views, menu, pause, pause_settings, shortcuts_selection et
smooth_terrain mis à jour ; tests choisis réussis. Capture Web : terre sur la plage.
À tester manuellement : changer ces touches et les utiliser en jeu, aplanir près d'un trou.

## 0.0.5.9 — Pinceaux du terrain (#120)
- Clic droit : pinceau choisi avec **B + T** (Poser → Aplanir → Lisser). Clic gauche : toujours creuser.
- Poser : **sable ou terre** (molette, ou 1 : sable, 2 et 3 : terre) ; plus de pierre pour l'instant.
  Le sable posé a l'aspect de la plage, la terre posée reste nue (sans herbe). Jusqu'à 4 blocs au-dessus du sol.
- Aplanir : le sol prend la hauteur visée sur un disque (bosses coupées, creux remplis avec la matière choisie).
- Lisser : les formes s'adoucissent (chaque point se rapproche de ses voisins).
- **B + molette** : taille du geste, 1/8, 1/4 ou 1/2 bloc (1, 2 ou 4 sous-cellules) ; aplanir et lisser
  agissent alors sur 50 cm, 1 m ou 1,5 m autour.
- Un petit texte en bas dit le choix (matière, pinceau, taille), seulement quand on le change.
- La matière posée est enregistrée avec chaque point (5e nombre dans le fichier de zone).

Tests : smooth_terrain (37 vérifications : matières, tailles, aplanir, lisser, textes, réouverture) ;
shortcuts_selection et prototype mis à jour ; tests choisis réussis. Captures PC vérifiées.
À tester manuellement : B + T et B + molette au clavier, sensation des pinceaux, FPS sur le Web.

## 0.0.5.8 — Terrain lisse, première étape (#120)
- Chaque bloc de 1 m est divisé en 2 × 2 × 2 = 8 sous-cellules de 50 cm (16 par axe dans une zone de 8 m,
  17 points de grille avec les deux bords). Le sol est maintenant ce terrain lisse, une pièce par zone
  (scripts/smooth_terrain.gd) ; sable et herbe restent comme avant.
- Clic gauche : creuser 50 cm ; clic droit : ajouter 50 cm. La surface reste lisse (pentes en terre),
  l'herbe disparaît autour. Jusqu'à 3,5 m sous le sol ; la base indestructible est dessous.
- Sauvegarde : seuls les points changés, dans le fichier de la zone (format 3 ; les anciens restent lisibles).
- Les blocs posés avant restent ; plus de casse ni de pose de blocs pour l'instant.
- Web : soleil et lumière ambiante plus forts (le jeu y paraissait sombre).
- Paramètres → Vidéo : le groupe « Jeu » est en premier.

Tests : nouveau smooth_terrain (25 vérifications : échelle 50 cm, sol plat calculé, creuser, ajouter,
limites, herbe, sauvegarde et réouverture) ; breaking, action_timing, web_fixes et terrain_visuals mis à jour ;
tests choisis réussis. Recalcul d'une zone sculptée : environ 10 ms sur PC.
Captures comparées en rendu PC et Web.
À tester manuellement : creuser et ajouter à la souris, marcher dans les trous, FPS sur le Web.

## 0.0.5.7 — Herbe haute
- Brins d'herbe de 24 à 56 cm (environ 40 cm, 8 fois plus longs), un peu plus larges,
  plus penchés et balancés plus fort par le vent.
- Deux fois plus de brins pour chaque densité (Basse 80, Moyenne 200, Haute 440 par carré de 50 cm).
- Sol vert plus clair, proche des brins : au loin, il paraissait presque noir sur le Web.

Tests : terrain_visuals vérifie la hauteur et le nombre de brins ; tests choisis réussis.
Captures comparées en rendu PC et Web (Compatibility).
À tester manuellement : aspect de l'herbe et FPS, surtout sur le Web (baisser la densité si le jeu ralentit).

## 0.0.5.6 — Vitrine de l'accueil à jour (#126)
- Le fond 3D de l'accueil montre ce qui existe dans le jeu : sol plat, gazon réaliste
  (densité basse pour rester fluide derrière les menus), plage de sable plate, l'orbe
  et les personnages. Plus de collines de terre ni de tour de pierre : la caméra est
  à hauteur des yeux, sur le sol.

Tests : menu_style mis à jour ; tests choisis réussis.
À tester manuellement : aspect et fluidité de l'accueil.

## 0.0.5.5 — Monde plat et plage de sable
- Tous les mondes (anciens et nouveaux) commencent **tout plats**, en herbe : plus de
  collines de terre ni de blocs de démonstration (sable et pierre). Les blocs posés
  et la position restent sauvegardés.
- **Plage de sable** plate d'environ 21 m², au niveau de l'herbe, à une dizaine de
  mètres de l'apparition (X 11, Z 9) : grains fins, teintes chaudes, rides de vent,
  bord irrégulier fondu avec l'herbe. Les blocs de sable ont la même matière.
- Mesure PC : environ 180 images/s.

Tests : monde, zones, sauvegarde, informations et actions mis à jour ; tests choisis réussis.
À tester manuellement : aspect de la plage de près, bord avec l'herbe, FPS sur le Web.

## 0.0.5.4 — Gazon réaliste
- Gazon dense sur le sol et sur la terre : brins fins de 3 à 7 cm (environ 5 cm),
  base sombre, pointe claire, quelques brins secs, balancés par un vent léger.
  Groupés par carrés de 50 cm, affichés jusqu'à 24 m (au-delà, le sol vert suffit).
- **Paramètres → Vidéo → Densité de l'herbe** : Basse (160 brins/m²), Moyenne (400,
  par défaut), Haute (880). Appliquée à la prochaine ouverture d'un monde.
- FPS plus visibles (20 px, blanc, contour épais).
- Mesures PC (RTX 4070 portable, fenêtre 1280 × 720) : 150 à 240 images/s ; ouverture 70 ms.
  Web : à mesurer avec le compteur FPS ; si c'est lent, choisir Basse.

Tests : terrain_visuals, interface_info, settings et tests du monde réussis.
À tester manuellement : aspect du gazon de près et en marchant, FPS sur le Web.

## 0.0.5.3 — FPS et date de création
Un compteur discret affiche les FPS en haut à gauche sous les indications existantes,
avec une mise à jour toutes les 0,5 s. Il disparaît pendant la pause et suit la taille du texte.
Informations du monde (pause ou F3) affiche la date et l'heure de création à tous les niveaux
de synthèse. Lecture de monde.json sans modification : présentation française,
heure locale enregistrée par Godot (les anciennes dates ne contiennent pas de fuseau).
Une date absente ou invalide reste inconnue, y compris après migration d'un ancien monde.
Renommer garde la date ; dupliquer crée un nouveau monde avec sa propre date.
Validation : 8 tests ciblés réussis, puis suite complète 55/55 en 103 s.
Exécution avec deux tests à la fois (-Jobs 2), binaire Godot natif et protections mémoire actives.
fps_creation vérifie le rythme du compteur, la pause, les tailles de texte de 50 à 150 %,
la lecture de la date, le renommage, la duplication et la migration sans date inventée.
Aspect en mouvement et comportement souris restent à vérifier manuellement.

## 0.0.5.2 — Première passe visuelle du terrain (#120)
Herbe et terre utilisent des matières procédurales originales, sans texture externe,
avec des touffes regroupées par section. Le relief et les collisions restent ceux des blocs :
le terrain lisse et les pinceaux sont encore à réaliser. Les zones restent de 8 m,
avec des sous-cellules prévues de 50 cm (16 cellules, 17 sommets par axe).
Casse et pose sont désactivées, même avec une touche réaffectée ou maintenue.
Les anciennes constructions, la position, le regard, l'exploration et la pause sont conservés.
Les anciennes instructions de construction ci-dessous décrivent les versions précédentes.

Aperçu natif hors écran : [terrain](previews/0.0.5.2-terrain.png).
Mesure indicative en Compatibility à 1400 × 900 : 3,769 ms de rendu médian forcé,
chargement chaud 834 ms sur le PC de développement ; ce n'est pas une mesure de FPS en partie.
Performances Web et aspect en mouvement restent à vérifier manuellement.
Validation : suite complète tests/run_all.ps1 réussie (54/54, 81 s) ; terrain_visuals couvre
les matières, les entrées désactivées et l'absence de modifications du monde.

## Lancer et choisir un monde
1. Dans Godot, arrêtez l'ancienne partie si nécessaire, puis appuyez sur **F5**.
2. L'accueil affiche **Jouer**, **Paramètres**, **Informations**, dans cet ordre.
   Jouer ouvre Mes mondes. Paramètres : Paramètres généraux (souris, synthèse), Vidéo (panneaux, zones et boutons, texte, thème, profondeur, FOV), Contrôles, Personnage, Attributs.
   Informations explique la génération des mondes, sans désigner de monde particulier.
3. Choisissez **Créer un monde**, saisissez son nom et, si souhaité, une graine, puis **Créer**.
   La création ouvre directement la partie.
4. Pour un monde existant, sélectionnez son nom puis **Ouvrir**.
   Un double-clic ou Entrée sur la liste permet aussi de l'ouvrir.
   **Renommer** modifie uniquement le nom, en conservant identité et graine.
   **Supprimer** demande confirmation avec le nom du monde ; **Annuler**
   est sélectionné par défaut. Le dossier du monde choisi est supprimé.
5. Le monde se lance avec la souris directement capturée. **Échap** ouvre la pause et la libère.
6. Pour quitter la partie : **F1**, ou Échap puis **Retour aux mondes** dans la pause.
   **F8** arrête une partie lancée par l'éditeur.

Les menus acceptent Tab / Maj+Tab, flèches, Entrée et Espace selon le contrôle
sélectionné. Échap revient du formulaire à la liste, puis de la liste à l'accueil.
La souris reste libre dans les menus ; lancer un monde la capture automatiquement.
Le clic qui capture la souris ne casse ni ne pose de bloc.

## Mondes sauvegardés (dossier par monde, 0.0.5)
Chaque nouveau monde reçoit la graine saisie à la création, ou une graine aléatoire si le champ est vide.
Nom, graine, mode, **blocs posés et cassés, position et regard** sont sauvegardés.
La liste est enregistrée localement dans le dossier de données Godot du jeu,
fichier **user://worlds.json**. La graine est facultative à la création.

## Mode du monde (depuis 0.0.3)
Dans Créer un monde, section **Options du monde** : **Par défaut** (à gauche,
choisi d'office) ou **Mode développeur** (à droite).
- Par défaut : Saut, Blocs et Marche gardent leurs valeurs par défaut dans ce
  monde ; les réglages de Paramètres → Attributs y sont ignorés.
- Mode développeur : le monde utilise les réglages de Paramètres → Attributs.
Mes mondes → ⚙️ Paramètres du monde permet de **passer** en mode développeur,
après une confirmation (Annuler sélectionné), puis d'y **revenir** (0.0.4.10).
La mention « Mode développeur utilisé au moins une fois » reste alors,
**définitive**, dans Informations du monde (F3), où s'affiche aussi le mode. Une copie garde le mode de l'original.
Les mondes créés avant 0.0.3 sont en mode Par défaut.

Réouvrir un monde recalcule le terrain avec sa graine, puis applique les changements enregistrés.
Sauvegarde : pause, retour aux mondes, fermeture (navigateur compris) et toutes les 45 s.
Dossier actuel : user://mondes/<identifiant>/ (monde.json, joueur.json, zones/zone_X_Y_Z.bin).
Depuis 0.0.5.1, les changements sont compressés par zone ; l'ancien zones/modifications.json
est converti puis conservé sous zones/modifications-etape1.json.

Le nom est obligatoire, limité à 48 caractères. Les espaces aux extrémités
sont retirés et un doublon de nom est refusé, sans distinction de majuscules.
Un problème de lecture ou d'enregistrement est affiché ; un fichier de liste
illisible est conservé sans être remplacé par une liste vide.

## Terrain
Chaque graine produit **3 ou 4 petites collines de terre brune**,
jusqu'à **3 blocs de hauteur** (sommet à Y 3), dans une zone finie de 41 × 41 cellules (X et Z de -20 à 20).
Deux mondes aux graines différentes varient par le nombre et le profil des collines.
Le terrain reste reproductible pour une même graine dans cette version.

La base plate de 128 × 128 blocs (1 bloc = 1 m ; X et Z de -64 à 63) est protégée. Les collines sont cassables.
L'aire de départ reste dégagée et les 74 blocs de démonstration en sable et pierre
sont conservés. L'apparition tient compte des blocs présents.

## Plan confirmé — terrain lisse (première version livrée en 0.0.5.8)
Les zones restent de **8 × 8 × 8 mètres**. Chaque bloc de 1 m de côté sera découpé en
**2 divisions sur chaque axe**, donc **2 × 2 × 2 = 8 sous-cellules au total**.
Chaque sous-cellule mesurera **50 cm de côté** et représentera **1/8 du volume**
du bloc. Une zone contiendra **16 subdivisions par axe**, soit **16 × 16 × 16
sous-cellules de 50 cm**. Si la densité est portée par les sommets, les deux
bords inclus demandent **17 sommets par axe** ; ce ne sont pas 16 points.
Depuis 0.0.5.8, le sol est ce terrain lisse (scripts/smooth_terrain.gd) : on y creuse et on y ajoute
50 cm par clic ; depuis 0.0.5.9, aussi aplanir et lisser (B + T), sable ou terre, trois tailles.

## Commandes en partie
- ZQSD / WASD : marcher ; ← → : aller de côté ; souris : regarder.
- Espace : sauter, un appui par saut.
- Y : se baisser ; R : courir. Mode de chaque touche dans Contrôles :
  Maintenir ou Basculer, et pour courir **Maintenir conditionnel** (0.0.3.25).
- ↑ ↓ maintenues : marcher, courir, se baisser plus ou moins vite (0.0.4.3) ;
  ↑ ↓ + A : tout le déplacement (0.0.4.7) ; + W : marche, + R : course,
  + clic : casse ou pose ; ⌫ + touche : par défaut ; ⌫ deux fois : tout.
- Espace deux fois : voler ; en vol, Espace monte, Y descend (0.0.4.5) ;
  R en vol : voler vite (0.0.4.8).
- F4 : changer de vue, première personne, de derrière, de devant (0.0.4.9).
- Contrôles : deuxième touche facultative par action, double appui ou
  en même temps (0.0.3.27).
- Clic gauche : casse immédiate ; maintenir pour répéter selon les paramètres (**300 ms par défaut**).
- Clic droit : pose immédiate ; maintenir pour répéter selon les paramètres (**300 ms par défaut**).
- 1 : sable beige ; 2 : pierre grise ; 3 : terre brune ; molette : parcourir les blocs.
- Échap : ouvrir la pause et libérer la souris ; Reprendre ou Échap depuis la pause rend directement le contrôle du jeu.
- F1 : retourner à la liste des mondes.
- F2 : Comment jouer ; F3 : Informations du monde (ouvrent la pause).

Les répétitions s'arrêtent au relâchement, à Échap, à la pause et à la perte
de focus. Elles ne reprennent pas sans nouvel appui et ne rattrapent pas un
ralentissement par une rafale. Le sable reste immobile sans support.

Saut par défaut : hauteur cible de 2,52 m, vitesse initiale de 8,4 m/s,
gravité de descente de 14 m/s² ; environ 1,217 seconde en l'air à 60 Hz.
Tolérance de 100 ms après un bord et mémoire de 120 ms avant l'atterrissage,
sans double saut ni saut automatique au maintien.

## Limites
Portée de 5 mètres, aucune pose dans le personnage ou dans une cellule occupée.
Stock illimité, maximum 1200 blocs présents, terrain inclus.
**Hauteur maximale : 25 blocs au-dessus du sol plat, collines comprises.**
L'écran Pause → Comment jouer rappelle cette limite.
Pas de textures, plein écran, terrain lisse, biomes, machines, multijoueur
ou génération infinie dans cette version.

## Organisation
- scenes/main.tscn / scripts/app.gd : accueil, navigation, liste, création, retour de partie.
- scripts/world_catalog.gd : liste des mondes (worlds.json) ; scripts/world_store.gd : dossier de chaque monde.
- scenes/world.tscn / scripts/world/ : scène de jeu, en huit parties (détail : ORGANISATION.txt).
- scripts/terrain_generator.gd : profils et cellules déterministes, séparés de l'affichage.
- scripts/player.gd : caméra, déplacements, collisions et commandes.
- scripts/action_timing.gd : délais de casse/pose et tolérances de saut.
- tests/ : tests sans fenêtre, sans injection d'entrée système.

Les objets 3D sont construits au lancement : world.tscn semble vide dans l'éditeur.
Pour le parcours complet, F5 lance scenes/main.tscn.

## Vérifications précédentes — 0.0.2, 19 octobre 2026
Godot 4.7.2, exclusivement sans fenêtre : **190 vérifications réussies** :
- 32 menus/catalogue : accueil à un seul bouton, navigation, focus clavier,
  formulaire à un seul champ, noms invalides et doublons, graines attribuées,
  lecture/écriture de métadonnées, fichier invalide préservé, retour de partie,
  graine identique à la réouverture, constructions réinitialisées et 3/4 collines.
- 71 terrain et interactions : apparition, collisions, matières, casse/pose,
  base protégée, portée, capacité de monter, doublons et hauteur de 25 blocs.
- 48 temporalité de pose et saut : délais, interruptions, tolérances et absence de répétition.
- 33 casse répétée : cadence, interruptions, portée et protection du sol.
- 6 trajectoire de saut : durée, hauteur et montée sur un bloc.

Un test supplémentaire en **deux processus Godot successifs** confirme que
le nom et la graine sont relus après l'arrêt du premier processus.
Les tests utilisent leurs propres fichiers temporaires dans .godot/ et ne
créent ni ne remplacent les mondes personnels.

Aucun contrôle du PC ni capture du pointeur utilisé. L'apparence des menus,
la lisibilité aux différentes tailles et le confort au clavier/souris restent
à essayer manuellement ; les tests déclenchent les signaux des contrôles
et les fonctions de déplacement sans interaction avec le PC.

Exemple de test depuis PowerShell dans le dossier du projet :

    & 'C:\Users\Dev\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --log-file (Join-Path (Get-Location) '.godot/menu-tests.log') --script res://tests/menu_test.gd

Même commande avec prototype_test.gd, action_timing_test.gd, breaking_test.gd
ou jump_profile_test.gd pour les autres suites. catalog_restart_test.gd se lance
d'abord avec les arguments finaux -- --write, puis une seconde fois sans eux.
## Ajustements 0.0.2.1
Pose répétée à 300 ms, comme la casse ; première action immédiate.
Les arrêts au relâchement, à Échap, à la pause et à la perte de focus sont conservés.

Renommer et Supprimer agissent sur la sélection de la liste. Le nom ne peut
être vide, dépasser 48 caractères ou reprendre le nom d'un autre monde.
Le renommage conserve l'identité et la graine. La confirmation de suppression
affiche le nom et reste liée à ce monde même si la sélection change ensuite.
Aucun fichier de terrain ou fichier hors du stockage des mondes n'est supprimé :
seule la liste de métadonnées est réenregistrée.

99 contrôles ciblés réussis sans fenêtre : 17 de gestion des mondes, 1 de
persistance dans un second processus, 48 de délais pose/saut et 33 de casse.
Annulation/confirmation, dernier monde supprimé, noms invalides, identité/graine
et rechargement sont vérifiés avec un catalogue de test distinct des données
personnelles. Les suites générales inchangées n'ont pas été relancées.
Affichage et confort des nouveaux boutons restent à vérifier manuellement.

Test de gestion : tests/world_management_test.gd, puis le même script dans un
second processus avec les arguments finaux -- --verify-restart.
## Informations d'interface — 0.0.2.2
Dans Mes mondes, les détails changent avec la sélection, sans alourdir les lignes :
- Monde : son nom.
- Base plate : largeur 128 × longueur 128 blocs.
- Zone de génération : largeur 41 × longueur 41 blocs.
- Construction : hauteur maximale 25 blocs au-dessus du sol plat.
- Collines : 3 ou 4, hauteur maximale 3 blocs.

Les trois dimensions utiles sont largeur, longueur et hauteur de construction ;
ce ne sont pas trois tailles de monde sélectionnables. La zone de génération
est la zone parcourue par le générateur, pas une surface entièrement remplie de collines.
Un bloc correspond à un mètre dans la scène actuelle.

La liste rappelle la conservation du nom et de la graine, la réinitialisation
des constructions et F1 pour revenir depuis la partie. Le formulaire de création
explique la graine automatique, les collines et le nom de 1 à 48 caractères.
Renommer précise que graine et terrain initial sont conservés.

L'aide en jeu nomme Sable/Pierre/Terre et leurs touches, la molette, la portée
de 5 blocs, la cadence de 0,3 seconde, la base protégée, les 1200 blocs maximum,
la hauteur de 25 blocs collines comprises, Échap, F1 et la réinitialisation.
Aucun nouveau réglage, menu ou changement de gameplay.

14 contrôles ciblés réussis sans fenêtre : paramètres et textes concordants,
détails mis à jour à la sélection, formulaire toujours limité au nom,
chargement sans erreur et panneau de liste contenu dans 1280 × 720
(dimensions calculées : 560 × 614 pixels). Pas de suite exhaustive relancée.
Le confort visuel réel et les autres tailles de fenêtre restent à vérifier
manuellement ; aucun contrôle du PC ni capture de souris.

Test ciblé : tests/interface_info_test.gd, avec la même commande sans fenêtre
que les autres tests et un fichier de journal dans .godot/.
## Pause et aide — 0.0.2.3
Le panneau permanent d'aide et de version a été retiré de la partie.
Le viseur, le bouton de retour existant et les messages ponctuels utiles restent.
Les détails des mondes dans la liste sont conservés.

Échap pendant la partie ouvre la pause et libère la souris. La physique,
les déplacements et les répétitions de casse/pose s'arrêtent complètement.
La pause contient Reprendre, Comment jouer et Retour aux mondes.
La version 0.0.2.3 est visible à l'accueil et dans cette pause.

Comment jouer regroupe commandes, matériaux et sélection, cadence de 300 ms,
portée de 5 blocs, capacité de 1200 blocs, base protégée, hauteur maximale de
25 blocs collines comprises, conservation des noms/graines et réinitialisation.
Il indique aussi le bloc actuellement choisi et le nombre de blocs présents.
L'aide peut défiler et propose Retour à la pause.

Échap dans Comment jouer revient uniquement à la pause.
Reprendre, ou Échap depuis la pause, reprend la même partie sans perdre les
constructions. La souris reste libre jusqu'à un nouveau clic dans le jeu ;
ce clic ne casse ni ne pose, et aucune répétition précédente ne redémarre.
F1 revient à la liste depuis la partie, la pause ou l'aide ; quitter le monde
réinitialise ses constructions comme avant.

39 contrôles ciblés pause/aide réussis sans fenêtre : versions aux deux
endroits, absence de l'ancien panneau, arrêt effectif de la physique et des
minuteries, maintien des blocs de session, reprise sans action résiduelle,
navigation Échap/boutons/F1 et présence des informations déplacées.
La pause tient dans le viewport 1280 × 720 selon les mesures de mise en page.
Aucune suite exhaustive relancée ; aucun contrôle du PC ni capture de pointeur.
Apparence, défilement et confort d'utilisation réels restent à vérifier manuellement.

Test ciblé : tests/pause_test.gd, avec la commande sans fenêtre décrite plus haut.
Précision Échap : l'accès à la pause fonctionne aussi lorsque la souris est déjà
libre. Échap dans la pause reprend ; Échap dans l'aide revient à la pause.
Trois cycles successifs sont vérifiés en envoyant les événements uniquement
au viewport Godot sans fenêtre : une transition par appui, répétition clavier
ignorée et aucune interaction résiduelle. La reprise laisse volontairement
la souris libre jusqu'au prochain clic de capture.
Les 14 contrôles d'informations d'interface passent également avec l'aide déplacée.
## Informations du monde — 0.0.2.4
Pause → Informations du monde ouvre un écran de lecture seule contenant :
- Nom et graine exacte du monde actuellement chargé.
- Nombre de collines réellement générées par cette graine : 3 ou 4.
- Hauteur maximale initiale des collines, mesurée sur les cellules générées.
- Zone de génération : largeur 41 × longueur 41 blocs.
- Base plate : largeur 128 × longueur 128 blocs.
- Hauteur maximale de construction : 25 blocs au-dessus du sol plat.

Ces données proviennent de l'instance du monde actif et de son générateur.
La hauteur initiale ne prétend pas décrire les collines après extraction de blocs.
La graine n'est pas éditable et la génération reste inchangée.

Le jeu et ses interactions restent arrêtés, souris libre, pendant cet écran.
Retour à la pause ou Échap ramène seulement à la pause. Échap depuis la pause
reprend la partie sans relancer une casse ou une pose maintenue.
F1 conserve le retour direct à la liste, y compris depuis les informations.

Comment jouer reste consacré aux commandes, matériaux et limites nécessaires
au jeu ; la règle des 25 blocs, collines comprises, reste dans l'aide.
Les détails des collines et la graine sont dans Informations du monde.
Les dimensions et détails existants de la liste des mondes sont conservés.
Version 0.0.2.4 à l'accueil et dans la pause.

67 contrôles ciblés sans fenêtre réussis : 28 pour le monde actif et 39 pour
la pause/aide/reprise. Cas couverts : graines produisant 3 et 4 collines,
graine entière 4294967295 affichée exactement, nom chargé, hauteur générée,
arrêt de la physique et des interactions, souris libre et navigation.
Pas de suite exhaustive relancée, ni contrôle du PC ou capture du pointeur.
L'apparence réelle de ce nouvel écran reste à confirmer manuellement.

Test ciblé : tests/world_info_test.gd ; régression de pause : tests/pause_test.gd.
## Raccourcis et bloc sélectionné — 0.0.2.5
F2 ouvre Comment jouer ; F3 ouvre Informations du monde. Ces raccourcis
fonctionnent pendant une partie, depuis la pause et entre les deux écrans.
Sans monde chargé, ils sont inactifs. Les répétitions clavier sont ignorées.

Depuis la partie, ils mettent réellement en pause la physique et les
interactions, puis libèrent la souris. Échap depuis un écran revient seulement
à la pause ; Échap depuis la pause reprend. F1 reste le retour à la liste.
Aucune casse/pose maintenue ne redémarre après fermeture d'un écran.

En haut à gauche de la partie, un texte discret affiche
« Bloc sélectionné : Sable », « Bloc sélectionné : Pierre » ou
« Bloc sélectionné : Terre ». Il s'actualise immédiatement après 1/2/3 ou
le cycle de la molette. Aucun panneau d'aide ni numéro de version n'est
réintroduit dans le jeu ; le viseur reste présent.

63 contrôles ciblés sans fenêtre réussis : 24 de raccourcis/sélection et
39 de pause/aide/reprise. Les touches sont envoyées uniquement au viewport
de test ; le cycle appelé par la molette est testé directement, sans entrée
souris système. Pas de suite exhaustive ni contrôle du PC, aucun pointeur capturé.
Lisibilité réelle de l'indicateur et confort des raccourcis restent à confirmer
manuellement. Test ajouté : tests/shortcuts_selection_test.gd.
## Textes — 0.0.2.5.1
Comment jouer ne présente plus les correspondances 1/2/3 avec les matériaux ;
« Molette : changer de bloc » est conservé. Les touches 1/2/3 restent actives.
L'indicateur de bloc sélectionné en jeu est inchangé.

Sous le rappel « Retour aux mondes (F1) », la même zone en haut à droite
affiche discrètement « F2 : Comment jouer » et « F3 : Informations du monde ».
Ces textes n'ajoutent ni bouton ni action et ne capturent pas les clics.
Aucun grand panneau d'aide réintroduit, aucune mécanique modifiée.
## Accueil et génération générale — 0.0.2.6
Accueil : Jouer, Paramètres, Informations.
Paramètres affiche seulement « Aucun paramètre disponible pour le moment »
et Retour. Aucun réglage ni plein écran n'a été ajouté.

Informations ouvre la section Génération des mondes : base plate de
128 × 128 blocs, zone de génération de 41 × 41 blocs, construction jusqu'à
25 blocs au-dessus du sol plat collines comprises, 3 ou 4 collines jusqu'à
3 blocs de hauteur, graine attribuée automatiquement, noms/graines conservés
et constructions non sauvegardées. Ces valeurs viennent des paramètres existants.
Aucun nom ni graine spécifique n'est affiché dans cet écran général.

Ces détails quittent Mes mondes, qui conserve noms, sélection et actions
Ouvrir, Créer un monde, Renommer, Supprimer et Retour, ainsi que les messages
de validation et d'erreur. L'écran Informations du monde en pause/F3 reste
distinct et conserve les données réelles du monde actuellement chargé.

Retour ou Échap depuis Paramètres/Informations ramène à l'accueil.
Ces écrans ne lancent pas de partie et ne capturent pas la souris.

24 contrôles ciblés sans fenêtre réussis : ordre des boutons, absence de
réglages inventés, navigation, valeurs générales, absence de nom/graine privée,
retrait des détails de la liste, maintien des actions et ouverture d'un monde,
informations spécifiques en pause. Écran général contenu dans 1280 × 720
selon les mesures de mise en page. Pas de suite exhaustive relancée.
Aucun contrôle du PC ou capture de pointeur. Apparence et confort réels
restent à confirmer manuellement. Test : tests/interface_info_test.gd.
## Organisation — 0.0.2.7
Les scènes sont regroupées dans scenes/ ; le guide détaillé est dans docs/.
Les scripts restent dans scripts/ et les tests dans tests/. Un README.md
court à la racine indique les documents. HISTORIQUE.txt reste accessible
à la racine. docs/ORGANISATION.txt explique les fichiers techniques.

Tous les chargements et la scène principale utilisent les nouveaux chemins.
Les fichiers .gd.uid sont conservés avec leurs scripts. Les paramètres,
l'icône et son import, le cache et les données user:// ne sont pas déplacés.
Aucun changement de gameplay ou d'interface, hors numéro 0.0.2.7.

Avant réorganisation, l'archive existante Archives/OrbMeka/orb-meka 0.0.2.6
(dans le dossier Godot parent) a été vérifiée : 45 fichiers hors cache identiques
au projet courant. Elle n'a pas été écrasée ou dupliquée.
Vérification de la réorganisation : références res:// contrôlées, import Godot
sans fenêtre réussi et 101 contrôles ciblés réussis (24 navigation/menus,
71 terrain/interactions, 6 trajectoire de saut). Identifiants .uid et fichiers
techniques comparés à l'archive et conservés. Pas de contrôle visuel ni de
capture du pointeur ; l'éditeur peut rescanner les fichiers avant F5.

## Historique et reprise directe — 0.0.2.8
L'accueil propose Historique des versions après Jouer, Paramètres et Informations.
L'écran lit HISTORIQUE.txt à chaque ouverture : aucune copie des notes dans
le code. Les versions vont de la plus récente en haut (0.0.2.8) à la première
en bas (0.0.1). Il défile à la molette ou au clavier après focus sur la zone
(Tab). Retour ou Échap ramène à l'accueil. Il suffit de mettre le fichier à jour
en ajoutant les prochaines versions en haut.

Le petit plugin d'éditeur addons/history_export/ inclut ce fichier texte dans
les exports : il ne modifie pas le jeu. Le jeu exporté lit la copie incluse
dans cet export ; il faut réexporter pour distribuer des notes modifiées.
Aucun accès Internet ou mise à jour distante n'est ajouté.

Reprendre, ou Échap depuis la pause, rend immédiatement le contrôle du jeu
et capture la souris sans clic supplémentaire. Échap pendant le jeu rouvre
toujours la pause et libère la souris. Échap dans l'aide ou les informations
du monde revient uniquement à la pause. Les blocs restent en place pendant
la pause ; les répétitions précédentes sont annulées à la reprise.
Un appui sur Espace pour activer Reprendre ne déclenche pas aussi un saut.
Le premier lancement d'un monde conserve son clic initial de capture.

22 contrôles ciblés réussis sans fenêtre : texte UTF-8 chargé depuis le fichier,
ordre des 14 versions (dont 0.0.2.5.1), relecture et retour en haut à l'ouverture,
défilement, navigation, versions, reprise par bouton/Échap répétée sans action
résiduelle, blocs conservés et protection contre le saut du bouton Reprendre.
Import de l'éditeur avec le plugin d'export réussi, sans erreur.
Aucun exécutable exporté n'a été construit. La capture réelle du pointeur et
le confort de reprise restent à essayer manuellement : le mode sans fenêtre
neutralise volontairement toute capture de souris. Aucun contrôle du PC utilisé.

Test ciblé : tests/history_resume_test.gd.
## Graines et actions des mondes — 0.0.2.9
Créer un monde propose maintenant un nom et une graine facultative.
Le champ vide conserve le fonctionnement aléatoire. Sinon, saisissez un entier
de 0 à 4294967295 ; un texte, une décimale ou une valeur hors limites est refusé
avec un message. La graine choisie est conservée et figure dans F3 en partie.
Deux mondes peuvent partager une graine et régénèrent alors le même terrain.

Le formulaire affiche en dessous le titre Options du monde, actuellement vide.
Aucun autre réglage ni mécanisme de génération n'est ajouté.

Mes mondes propose Dupliquer pour le monde sélectionné. La copie reçoit
la même graine, une identité indépendante et un nom disponible : « (copie) »,
puis « (copie 2) », etc. Elle apparaît sélectionnée dans la liste et ne lance
pas automatiquement la partie. Les noms longs sont ajustés à la limite existante.
Renommer ou supprimer une copie ne modifie pas son original.
Les constructions ne sont toujours pas sauvegardées ni dupliquées.

Paramètres du monde ouvre un écran associé au monde sélectionné, indiquant
qu'aucun paramètre n'est disponible pour le moment. Retour ou Échap revient
à la liste en conservant la sélection. Les boutons sont désactivés si aucun
monde n'est sélectionné. Les paramètres généraux de l'accueil restent inchangés.

58 vérifications ciblées sans fenêtre réussies : 26 graines/duplication/options
et 32 menus/catalogue existants. Vérifiés : bornes et erreurs de graine,
chargement de la graine saisie, persistance, identités distinctes avec même
terrain, copies successives et noms longs, indépendance de l'original,
navigation du nouvel écran et gabarits des formulaires/liste à 1280 × 720.
Les tests utilisent des catalogues temporaires, pas les mondes personnels.
Aucun contrôle du PC ni capture de pointeur. L'aspect réel et le confort
du nouveau formulaire restent à confirmer manuellement.

Test ajouté : tests/world_options_test.gd.
## Entrée directe et attributs — 0.0.2.10
Créer ou ouvrir un monde dans Mes mondes rend maintenant immédiatement
le contrôle du personnage et capture la souris : plus de clic supplémentaire.
Le clic de lancement ne casse ni ne pose. Échap ouvre toujours la pause et
libère la souris ; Reprendre ou Échap depuis la pause retourne directement au jeu.
Perdre le focus arrête les interactions et libère le pointeur.

Accueil → Paramètres ouvre Attributs, avec les sections Saut puis Blocs.
Chaque ligne présente sa valeur active, le défaut et les bornes, un champ
numérique et un bouton ↻ individuel. La virgule française est acceptée.
Un champ vide utilise son défaut lors d'Appliquer. Une valeur invalide donne
un message sans modifier les réglages actifs. ↻ prépare le défaut du seul champ ;
Appliquer enregistre les cinq valeurs. Retour/Échap abandonne les modifications
non appliquées. Les paramètres valent pour tous les mondes et sont conservés
dans user://settings.json, indépendamment de user://worlds.json.
Les données illisibles ou hors bornes sont remplacées par des défauts au chargement.

| Attribut | Défaut | Bornes |
| --- | --- | --- |
| Hauteur du saut | 2,52 m (= blocs) | 1,1 à 8 m |
| Vitesse de montée au départ | 8,4 m/s | 3 à 16 m/s |
| Gravité de descente | 14 m/s² | 4 à 40 m/s² |
| Pose maintenue | 300 ms | 100 à 2000 ms |
| Casse maintenue | 300 ms | 100 à 2000 ms |

La hauteur par défaut vient du saut précédent : 8,4² / (2 × 14) = 2,52 m.
Pour rendre les champs indépendants, la décélération de montée est calculée
à partir de la vitesse initiale et du sommet demandé ; la gravité de descente
ne s'applique qu'à la chute. La trajectoire est intégrée de part et d'autre
du sommet pour limiter l'écart entre hauteur saisie et hauteur obtenue.

Mesures à 60 Hz, avec les collisions réelles :

| Réglages hauteur / vitesse / descente | Sommet mesuré | Montée | Vol total |
| --- | --- | --- | --- |
| Avant 0.0.2.10 : impulsion 8,4, gravité 14 | 2,591 m | 0,600 s | 1,233 s |
| Défauts : 2,52 / 8,4 / 14 | 2,521 m | 0,600 s | 1,217 s |
| Montée plus rapide : 2,52 / 12 / 14 | 2,521 m | 0,417 s | 1,033 s |
| Descente plus rapide : 2,52 / 8,4 / 28 | 2,520 m | 0,600 s | 1,033 s |
| Saut plus haut : 4 / 8,4 / 14 | 4,001 m | 0,950 s | 1,717 s |

Les valeurs par défaut conservent donc le ressenti au plus près, en corrigeant
le petit dépassement de hauteur du calcul précédent. Les tolérances de 100/120 ms,
l'absence de double saut ou de rebond au maintien et la montée sur un bloc
sont conservées. Les répétitions personnalisées respectent les arrêts et ne
rattrapent pas un ralentissement par une rafale. Comment jouer indique désormais
que les délais dépendent des paramètres, sans annoncer une cadence fixe.

97 contrôles ciblés réussis sans fenêtre : 43 attributs/entrée, 48 temporalité
et tolérances, 6 trajectoire et montée sur un bloc. Réglages, monde et fichiers
des tests sont isolés des données personnelles. Le panneau Attributs défile et
tient dans 1280 × 720 selon les mesures de mise en page.
Aucun contrôle du PC ni capture réelle pendant les vérifications : en mode
headless, la capture est neutralisée. Apparence du formulaire, ressenti et
capture automatique sur une vraie fenêtre restent à confirmer manuellement.

Tests : tests/attributes_test.gd, tests/action_timing_test.gd,
tests/jump_profile_test.gd. Aucun test exhaustif supplémentaire effectué.
## Fenêtre redimensionnable — 0.0.2.11
La fenêtre garde ses boutons réduire / agrandir / fermer ; pas de plein écran.
En la redimensionnant ou en l'agrandissant, menus, HUD et vue 3D s'adaptent :
l'interface est mise à l'échelle sans déformation et l'espace en plus est
rempli (fond des menus, champ de vision). Le panneau des menus reste centré,
le viseur reste au centre (il était placé de façon fragile), le bloc choisi
en haut à gauche, Retour aux mondes en haut à droite, l'aide en bas.
Taille minimale de la fenêtre : 800 × 450, pour garder les menus lisibles.

Test ajouté : tests/window_resize_test.gd (34 contrôles, tailles 1280 × 720,
1920 × 1080, 960 × 540, 800 × 900 et 2560 × 1080). Tests liés réussis :
pause, menus, raccourcis, historique, prototype et autres tests de partie.
Échecs anciens, sans lien avec cette version : interface_info_test.gd
(attend encore la version 0.0.2.9) et catalog_restart_test.gd (relance
d'un second processus). À tester manuellement : aspect réel en agrandissant
et en réduisant la fenêtre, notamment écran large et fenêtre étroite.

## Menus élargis — 0.0.2.11.2
Les menus suivent maintenant la forme de la fenêtre. Dans une fenêtre plus
large que 16:9, le panneau s'élargit dans la même proportion (560 de base,
au plus 70 % de la largeur). Dans une fenêtre plus haute, la liste des mondes,
les paramètres, l'historique et Comment jouer gagnent en hauteur.
Dans une fenêtre 16:9 agrandie, tout est simplement mis à l'échelle, comme avant.

Test complété : tests/window_resize_test.gd (59 contrôles : largeur du
panneau, hauteur des zones défilantes, pages Historique, Paramètres et
Mes mondes dans la fenêtre, à 5 tailles). À tester manuellement : aspect
réel en élargissant la fenêtre, en dehors du mode intégré de l'éditeur.

## Tests réparés — 0.0.2.11.3
Les 15 tests passent maintenant en une seule commande chacun.
- catalog_restart_test.gd et world_management_test.gd lancent eux-mêmes
  le second processus qui vérifie la relance, puis effacent leur fichier
  de test ; un reste d'exécution interrompue ne les bloque plus.
- interface_info_test.gd lit la version dans project.godot au lieu
  d'attendre 0.0.2.9.
- Vrai défaut corrigé : quand un champ de saisie avait le focus (Paramètres,
  création, renommage), Échap était gardé par le champ et ne quittait pas
  la page. Échap revient maintenant à la page précédente.

Résultat : 15 tests, 0 échec (dont 24 contrôles d'interface, 18 de gestion
des mondes, 2 de relance). À tester manuellement : Échap dans Paramètres
et dans un champ de nom, dans une vraie fenêtre.

## Menus Orbe violet — 0.0.2.12
Tous les menus partagent un thème commun « Orbe violet » (scripts/ui_theme.gd) :
panneau violet légèrement transparent, boutons en pavés avec contour sable au
survol et au clavier, titres sable, sous-titres turquoise, champs et liste
assortis. Style propre à OrbMeka, couleurs reprises des blocs du jeu.
- Accueil : derrière les menus, un petit monde en blocs généré en code
  (scripts/menu_showcase.gd) : sol, collines, place en sable et pierre, ciel
  de fin de journée, orbe lumineux ; la caméra tourne lentement autour.
  Un bandeau « Nouveau » sous la version résume la dernière nouveauté.
- Pause : le monde reste visible derrière, assombri et flouté
  (scripts/menu_backdrop.gdshader). Le jeu reste bien en pause.

**Changer la vitrine à chaque version** : ouvrir scripts/menu_showcase.gd,
section « VITRINE DE LA VERSION » en haut du fichier. Modifier NEWS_VERSION
et NEWS_TEXT (bandeau de l'accueil), puis _build_news() et _animate_news()
(construction 3D de la nouveauté). Le reste du fichier ne change pas.
Pour 0.0.2.12 : un cadre de fenêtre en blocs qui s'élargit et se resserre
pas à pas (fenêtre redimensionnable), avec un panneau de menu violet.
Le test menu_style_test.gd vérifie que NEWS_VERSION suit la version du projet.

Test ajouté : tests/menu_style_test.gd (50 contrôles : thème commun, titres,
fond 3D et sa caméra, cadre animé, pause floutée, retour du fond, 6 pages à
800 × 450, 1920 × 1080, 2560 × 1080 et 800 × 900). Résultat : 16 tests,
0 échec. À tester manuellement : aspect réel des menus et du fond 3D,
fluidité de la caméra, flou de la pause, survol des boutons à la souris.

## Menus plus larges et icônes — 0.0.2.13
- Panneau des menus plus transparent (on voit mieux le fond), texte avec
  une ombre légère pour rester lisible.
- Pages de contenu (Mes mondes, formulaires, Attributs, Informations,
  Historique, Comment jouer) : panneau à 72 % de la largeur de la fenêtre,
  zones défilantes qui prennent toute la hauteur libre. Phrases plus longues
  sur une ligne, beaucoup moins de défilement. Accueil et pause restent compacts.
- Mes mondes : une seule rangée, ▶ Ouvrir puis des boutons-icônes
  ➕ Créer, ✏️ Renommer, 📋 Dupliquer, ⚙️ Paramètres du monde, 🗑️ Supprimer
  (nom de l'action au survol). Créer, Renommer et Confirmer la suppression
  ont aussi leur icône. Tous les boutons sont un peu moins hauts.
- Fond de l'accueil : seuls des éléments déjà dans le jeu. Le panneau de
  verre violet de la 0.0.2.12 est retiré (le verre n'existe pas encore) ;
  son image est gardée pour plus tard dans docs/idees/vitrine-verre-0.0.2.12.png.
  Le point de vue est celui d'un joueur debout sur une tour de 4 blocs de
  pierre, qui tourne lentement la tête : on ne vole plus.
- Règle ajoutée en tête de scripts/menu_showcase.gd : la vitrine ne montre
  que ce qui existe dans le jeu.

Tests : menu_style_test.gd (59 contrôles : point de vue fixe sur la tour,
pas de verre, boutons-icônes avec infobulle, transparence) et
window_resize_test.gd (74 contrôles : panneau large des pages de contenu,
hauteur libre des zones défilantes). Résultat : 16 tests, 0 échec.
À tester manuellement : lisibilité sur le panneau transparent, icônes
(police emoji de Windows), aspect du fond depuis la tour, fenêtre agrandie.

## Paramètres en onglets et marche réglable — 0.0.2.14
- Historique des versions réparé : le fichier a été rangé dans
  docs/HISTORIQUE.txt, mais le jeu le cherchait encore à la racine (écran
  « indisponible »). Le jeu et le plugin d'export lisent maintenant docs/.
- Accueil → Paramètres : menu latéral à gauche, boutons rectangulaires.
  « Paramètres généraux » (ouvert par défaut, aucun réglage pour le moment)
  et « Attributs » (l'écran des attributs). Changer d'onglet garde les
  saisies ; Retour ou Échap les abandonne toujours.
- Attributs : bouton ↻ par catégorie (Saut, Blocs, Marche) et
  « ↻ Tout réinitialiser ». Comme le ↻ d'un champ, ils remettent les
  défauts dans les champs ; Appliquer enregistre.
- Nouvelle catégorie Marche (en dernier) : Avancer, Avancer de côté, Reculer,
  de 1 à 12 m/s, défaut 5,5 m/s (ancienne vitesse unique). Enregistrées dans
  user://settings.json et utilisées par le joueur. Un ancien fichier de
  réglages se charge sans avertissement, avec les défauts de marche.
- Vitrine de l'accueil : un marcheur en blocs de pierre avance vite sur une
  piste de sable, puis recule plus lentement.

Test ajouté : tests/settings_walk_test.gd (44 contrôles : historique,
menu latéral, réinitialisations, bornes et sauvegarde de la marche, vitesses
réelles du joueur, mise en page de 800 × 450 à 2560 × 1080). Tests mis à jour
pour la nouvelle page et la vitrine. Résultat : 17 tests, 0 échec.
À tester manuellement : aspect du menu latéral et des onglets, sensation de
marche aux différentes vitesses, vitrine animée, écran Historique dans le jeu.

## Raccourcis en texte et ↻ orange — 0.0.2.14.2
- En jeu, le bouton violet « Retour aux mondes (F1) » est retiré. En haut à
  droite, F1 (Retour aux mondes), F2 et F3 sont rappelés en simple texte,
  tous dans le même style. La touche F1 fonctionne comme avant.
- Attributs : un espace plus grand avant chaque catégorie (Saut, Blocs,
  Marche). Les boutons ↻ de catégorie sont orange-jaune, plus grands ;
  ↻ Tout réinitialiser et les ↻ de chaque champ gardent le style violet.

Tests mis à jour : menu_style_test, menu_test, window_resize_test (rappels
en texte en haut à droite) ; settings_walk_test (48 contrôles : couleur
orange, espacement). Résultat : 17 tests, 0 échec.
À tester manuellement : lisibilité des rappels F1-F3 sur le monde, rendu de
l'orange et de l'espacement dans Attributs.

## Mode par défaut et mode développeur — 0.0.3
Première version du thème « Contrôles et Paramètres » ; la série 0.0.2 est terminée.
- Créer un monde, Options du monde : bouton **Par défaut** à gauche (choisi
  d'office) et **Mode développeur** à droite.
- Monde par défaut : attributs (Saut, Blocs, Marche) à leurs valeurs par
  défaut, réglages de Paramètres → Attributs ignorés. Monde développeur :
  réglages de Paramètres → Attributs.
- Paramètres du monde : affiche le mode ; bouton « Passer en mode
  développeur… » seulement pour un monde par défaut, avec confirmation
  claire (choix irréversible, Annuler sélectionné). Aucun retour possible.
- Mode enregistré dans user://worlds.json, conservé par la copie, affiché
  dans Informations du monde (F3). Anciens mondes : Par défaut. Un mode
  inconnu dans le fichier est signalé et le fichier n'est jamais écrasé.
- Vitrine de l'accueil : deux sauteurs, le développeur saute plus haut.

Test ajouté : tests/world_mode_test.gd (création, valeurs appliquées,
confirmation, irréversibilité, copie, rechargement, F3, fichier invalide).
Tests mis à jour : world_options_test, attributes_test, settings_walk_test,
menu_style_test, version. Résultat : 18 tests, 0 échec.
À tester manuellement : aspect des boutons de mode et de la page de
confirmation, vitrine animée.

## Vidéo et sensibilité de la souris — 0.0.3.1
- Paramètres, menu de gauche : **Paramètres généraux**, **Vidéo**, **Attributs**.
- Paramètres généraux → Souris : **Sensibilité de la souris**, de 10 à 300 %
  (100 % par défaut = sensibilité d'avant). Valable dans tous les mondes,
  y compris en mode par défaut.
- Vidéo → Panneaux : **Taille des panneaux**, de 50 à 95 % de la largeur de
  la fenêtre (72 % par défaut, comme avant). Tous les panneaux suivent dans la
  même proportion (accueil, pause, création, listes…), sans jamais dépasser la
  fenêtre. **Largeur du menu de gauche** : 120 à 400 px (190 par défaut), au
  plus 40 % du panneau pour laisser la place au contenu.
- Mêmes boutons qu'Attributs : ↻ par champ, ↻ orange par catégorie.
  Un seul bouton **Appliquer** sous les sections enregistre tout ; Retour annule.
  ↻ Tout réinitialiser (Attributs) ne touche que les attributs.
- Réglages enregistrés dans user://settings.json ; un ancien fichier se charge
  sans avertissement avec les nouveaux défauts.

Test ajouté : tests/display_settings_test.gd (panneaux dans la fenêtre à 50
et 95 % en 800 × 450, 1280 × 720, 2560 × 1080 ; menu de gauche ; bornes ;
réinitialisations ; sauvegarde ; sensibilité en monde par défaut).
Tests mis à jour : attributes, interface_info, settings_walk, window_resize,
version. Résultat : 19 tests, 0 échec.
À tester manuellement : sensation de la souris, aspect des panneaux aux
tailles extrêmes et du menu de gauche élargi.

## Taille du texte et textes copiables — 0.0.3.2
- Vidéo → Texte : **Taille du texte**, de 75 à 150 % (100 % par défaut).
  Tous les textes des menus suivent, ainsi que les textes affichés en jeu.
- Vidéo → Largeur du menu de gauche : **150 px** par défaut (190 avant).
- Textes des menus sélectionnables à la souris et copiables (Ctrl+C ou
  clic droit → Copier) : explications, historique, Comment jouer, infos…
- Paramètres allégés : plus de titre de section qui répète l'onglet, notes
  raccourcies, noms des champs en blanc (plus lisibles).
- Un panneau plus haut que la fenêtre (grand texte, petite fenêtre) défile
  au lieu de sortir de l'écran.

Test étendu : tests/display_settings_test.gd (34 contrôles : tailles du
texte, panneaux dans la fenêtre en largeur et hauteur, textes
sélectionnables, aucun titre répété). Les tests utilisent désormais des
réglages par défaut isolés, jamais ceux du joueur. Résultat : 19 tests, 0 échec.
À tester manuellement : sélection et copie des textes, lisibilité à 75 et
150 %, défilement d'un panneau à 150 % dans une petite fenêtre.

## Texte en px et menu de gauche plus étroit — 0.0.3.3
- Vidéo → Texte : **Taille du texte** en px, de 7 (environ 40 %) à 27 px,
  18 par défaut (taille d'origine). L'ancien réglage en % est ignoré.
- Vidéo → Largeur du menu de gauche : échelle abaissée, **80 à 250 px**,
  120 par défaut.

Test mis à jour : display_settings_test (bornes en px, 7 et 27 px dans les
petites et grandes fenêtres). Résultat : 19 tests, 0 échec.
À tester manuellement : lisibilité à 7 et 27 px, menu de gauche à 80 px.

## Synthèse des textes et thèmes — 0.0.3.4
- Paramètres généraux → Textes : **Synthèse des textes** −, Par défaut, +.
  « + » garde les textes complets d'avant ; « Par défaut » les raccourcit ;
  « − » ne garde que l'essentiel (certaines explications disparaissent).
  Concerne Informations, Comment jouer, Informations du monde, Paramètres,
  création, renommage, suppression, Paramètres du monde. La confirmation du
  mode développeur dit toujours « irréversible ».
- Vidéo → Apparence : **Thème** Sombre, Par défaut (couleurs d'avant) ou Clair.
- Choix en boutons, avec ↻ par réglage et ↻ de catégorie ; Appliquer enregistre.

Test ajouté : tests/appearance_test.gd (choix, thèmes, niveaux de texte,
sauvegarde, pages dans la fenêtre). Tests de contenu passés en « + ».
Résultat : 20 tests, 0 échec.
À tester manuellement : rendu des thèmes sombre et clair, textes en « − ».

## Profondeur des menus — 0.0.3.5
- Vidéo → Apparence : **Profondeur des menus** Oui (par défaut) ou Non.
- Oui : le titre reste sur le panneau ; le contenu est dans un encadré
  creusé, et chaque bloc de réglages dans un encadré encore plus profond.
  Non : menus à plat, comme avant.
- Fonctionne avec les trois thèmes ; les panneaux restent dans la fenêtre.

Tests mis à jour : appearance_test (encadrés, Oui / Non, pages dans la
fenêtre avec et sans profondeur), settings_walk_test, et les tests qui
cherchent des boutons dans les pages. Résultat : 20 tests, 0 échec.
À tester manuellement : effet de profondeur dans les trois thèmes.

## Échelle des menus, FOV et fichiers par menu — 0.0.3.6
- Vidéo → Échelle : **Échelle des menus**, 50 à 150 % (100 % par défaut).
  Zoom de tout l'affichage : panneaux, textes et boutons ensemble (comme un
  dézoom), en plus des réglages de taille des panneaux et du texte.
- Vidéo → Jeu : **Champ de vision (FOV)**, 50 à 110° (75° par défaut,
  vue d'origine), dans tous les mondes.
- Un fichier par menu de Paramètres, nommé d'après lui, dans user://parametres/
  depuis 0.0.4.22 (Windows : %APPDATA%\Godot\app_userdata\OrbMeka\parametres\) :
  parametres-generaux.json, video.json, attributs.json.
  L'ancien settings.json est lu une fois pour reprendre les réglages, sans
  être modifié ni supprimé. Un fichier illisible ne remet à zéro que son menu.

Test ajouté : tests/settings_files_test.gd (noms et contenu des trois
fichiers, reprise de l'ancien fichier, fichier illisible, échelle 50 à
150 % dans les petites et grandes fenêtres, FOV en jeu). Résultat : 21 tests, 0 échec.
À tester manuellement : échelle des menus à 50 et 150 %, sensation du FOV.

## Barres de réglage et interrupteur — 0.0.3.7
- Chaque réglage chiffré a une **barre** entre son nom et son champ :
  la glisser remplit le champ, saisir dans le champ déplace la barre.
  Pas adaptés : 0,1 pour les petites plages, 1 (%, °, px), 10 ms pour les blocs.
  Rien n'est enregistré avant Appliquer ; les ↻ remettent aussi les barres.
- Profondeur des menus : **interrupteur on/off** au lieu de Oui / Non.
  Les choix à trois options (synthèse, thème) gardent leurs boutons.

Test ajouté : tests/sliders_test.gd (barres liées aux champs, bornes, pas,
réinitialisations, interrupteur, place dans les petites fenêtres).
Résultat : 22 tests, 0 échec.
À tester manuellement : prise en main des barres à la souris et au clavier,
aspect de l'interrupteur dans les trois thèmes.

## Enregistrement automatique et menu de gauche en % — 0.0.3.8
- Plus de bouton **Appliquer** : chaque changement (champ, barre, choix,
  interrupteur, ↻) est enregistré et appliqué aussitôt. Retour et Échap
  gardent donc tout. Une valeur invalide affiche un message et n'est pas
  enregistrée ; Entrée dans un champ réaffiche la valeur enregistrée.
- Vidéo → Panneaux : **Largeur du menu de gauche** en % de la largeur du
  panneau, 5 à 40 % (15 % par défaut). L'ancien réglage en px est ignoré.

Tests mis à jour : enregistrement immédiat (barres, interrupteur, ↻,
saisie), plus de bouton Appliquer, menu de gauche en %. Résultat : 22 tests, 0 échec.
À tester manuellement : saisie au clavier dans les champs (pas de saut du
curseur), glisser les barres, menu de gauche à 5 et 40 %.

## Paramètres dans la pause — 0.0.3.9
- Pause : bouton **Paramètres** en 2e position, sous Reprendre. Il ouvre le
  même panneau Paramètres ; Retour et Échap reviennent à la pause, F1 aux mondes.
- En partie, chaque réglage s'applique aussitôt : FOV, souris, taille du
  texte du jeu, thème, échelle… et les attributs dans un monde développeur.
- Monde par défaut : l'onglet Attributs reste dans la colonne de gauche,
  mais explique qu'il faut passer le monde en mode développeur et le propose.
  Confirmation claire : « irréversible », sans retour au mode par défaut
  (Annuler sélectionné). Après confirmation, les attributs deviennent
  modifiables et s'appliquent tout de suite ; le mode est enregistré.

Test ajouté : tests/pause_settings_test.gd (bouton, retour, Échap, F1,
réglages en direct, passage au mode développeur avec confirmation).
Résultat : 23 tests, 0 échec.
À tester manuellement : régler en pause puis reprendre (souris, FOV).

## Taille des zones et boutons, texte à 13 px — 0.0.3.10
- Vidéo → Zones : **Taille des zones et boutons**, 50 à 150 % (100 % par
  défaut). Change la hauteur et la largeur minimales des boutons et des
  zones de saisie, les marges (dont celle entre le bord du menu et le texte)
  et les espaces entre éléments. Ne change ni le texte ni la largeur des
  menus ; le texte reste toujours dans sa zone et occupe toute la largeur
  disponible. Remplace l'« échelle des menus » de 0.0.3.6 (réglage ignoré).
- Taille du texte : **13 px par défaut** (texte courant réellement à 13 px ;
  titres, boutons et notes en proportion). 18 px redonne la taille d'avant.
- Paramètres : la mise en page est refaite aussitôt après chaque réglage.

Test mis à jour : settings_files_test (zones et boutons à 50, 100 et 150 %,
texte inchangé et toujours dans sa zone, largeur des menus inchangée,
textes élargis avec le menu). Résultat : 23 tests, 0 échec.
À tester manuellement : rendu à 50 et 150 %, lisibilité à 13 px, mise à
jour immédiate de la colonne de gauche dans Paramètres.

## Taille des menus appliquée après réglage — 0.0.3.11
- Largeur des menus, menu de gauche, taille des zones et taille du texte :
  enregistrées tout de suite, mais le menu ne change pas pendant qu'on
  glisse la barre (elle ne bouge plus sous la souris). La nouvelle taille
  s'applique en quittant Paramètres, avec le bouton **Appliquer la taille
  des menus** (Vidéo, sous Texte) ou avec Entrée dans un champ.
- Les autres réglages restent appliqués aussitôt.

Tests mis à jour : sliders_test (taille inchangée pendant le réglage, bouton,
sortie de Paramètres), pause_settings_test. Résultat : 23 tests, 0 échec.
À tester manuellement : glisser les barres de Vidéo puis Appliquer.

## Contrôles — 0.0.3.12
- Paramètres → **Contrôles**, entre Vidéo et Attributs, depuis l'accueil et
  depuis la pause : Avancer, Reculer, Aller à gauche, Aller à droite, Sauter,
  Casser, Poser, Bloc précédent, Bloc suivant.
- Cliquer le bouton d'une action, puis appuyer sur la touche ou le bouton de
  souris voulu : clic gauche, clic droit, clic molette, molette haut / bas,
  boutons 4 et 5. **Échap : aucune touche.** F1, F2, F3 et Échap sont réservées.
  Une touche déjà prise est retirée de l'autre action (message).
- ↻ par action et ↻ Tout réinitialiser. Appliqué aussitôt, en partie aussi.
- Par défaut : une touche par direction, à la place de W A S D (Z Q S D sur
  un clavier AZERTY, affichées ainsi), Espace, clic gauche / droit, molette.
  Les flèches restent toujours actives pour marcher.
- Enregistré dans user://controles.json.
- Paramètres : minimum et maximum toujours affichés, même en synthèse « − ».

Test ajouté : tests/controls_test.gd (onglet, choix clavier et souris, Échap,
touches réservées, ↻, fichier, en pause). Résultat : 24 tests, 0 échec.
À tester manuellement : jouer avec des touches changées (clavier et souris).

## Portées de casse et de pose — 0.0.3.13
- Attributs → Blocs : **Portée de casse** et **Portée de pose**, de 1 à
  20 blocs (5 par défaut, comme avant). Distance maximale à laquelle on peut
  casser, et à laquelle on peut poser. La visée va jusqu'à la plus grande.
- Comme les autres attributs : réglables en mode développeur ; un monde par
  défaut garde 5 blocs.

Test ajouté : tests/reach_test.gd (casse et pose refusées au-delà de leur
portée, acceptées en deçà, mondes développeur et par défaut).
Résultat : 25 tests, 0 échec.
À tester manuellement : casser et poser loin avec de grandes portées.

## Coordonnées — 0.0.3.14
- Axes : **X** largeur (est-ouest), **Y** hauteur, **Z** longueur (nord-sud).
  Coordonnées de la case des pieds ; Y = 1 debout sur le sol plat.
- Apparition en **X 0, Y 1, Z 0**, au centre de la base. Les blocs de
  démonstration sont décalés d'une case vers -Z pour libérer ce point.
  Après une chute, on réapparaît au même endroit, sur les blocs posés s'il y en a.
- Vidéo → Jeu : **Afficher les coordonnées** (interrupteur, désactivé par
  défaut) : X · Y · Z en haut à droite, sous les rappels F1 à F3, en direct.
- Informations du monde (F3) : **Votre position actuelle** en tête.

Test ajouté : tests/coordinates_test.gd (apparition, interrupteur, position
en haut à droite, suivi du joueur, réapparition, F3). prototype_test adapté.
Résultat : 26 tests, 0 échec.
À tester manuellement : lecture des coordonnées en marchant et en sautant.

## Se baisser — 0.0.3.15
- Contrôles : **Se baisser**, touche **Y** par défaut (modifiable), à maintenir.
- Baissé : on avance, recule et va de côté bien plus lentement (1,5 m/s par
  défaut), la vue descend un peu, et on est plus lourd : la chute est plus
  rapide (gravité 28 m/s² au lieu de 14).
- Attributs → **Se baisser** (sous Marche) : Avancer baissé, De côté baissé,
  Reculer baissé, Gravité baissé. Mode développeur, comme les autres attributs.

Test ajouté : tests/crouch_test.gd (vitesses, chute plus rapide, réglages,
touche Y, catégorie). Résultat : 27 tests, 0 échec.
À tester manuellement : se baisser en marchant et en tombant.

## Personnage — 0.0.3.16
- Paramètres → **Personnage**, entre Contrôles et Attributs (aussi en pause) :
  **Garçon** et **Fille** (environ 14 ans), **Homme** et **Femme**. Chacun a un
  petit aperçu dessiné en code : tête ronde (une « orbe »), couleurs propres
  à OrbMeka, sans rien reprendre d'autres jeux.
- Le choix est enregistré aussitôt (user://personnage.json) ; on est ce
  personnage en partie (indiqué dans Informations du monde), même si on ne
  peut pas encore se voir. Garçon par défaut.

Test ajouté : tests/character_test.gd (onglet, quatre personnages, choix,
fichier, en partie et en pause, fichier invalide). Résultat : 28 tests, 0 échec.
À tester manuellement : aspect des quatre aperçus dans les trois thèmes.

## Hauteur de la vue — 0.0.3.17
- Attributs → **Vue** (sous Se baisser) : **Hauteur des yeux**, en blocs,
  de 0,3 à 3 (1,62 par défaut, comme avant). 1 = vue à un bloc du sol,
  2 = à deux blocs. Deux décimales possibles (1,9 ; 2,15) ; barre au pas de 0,01.
- Baissé, la vue descend un peu sous cette hauteur. Mode développeur seulement,
  comme les autres attributs ; un monde par défaut garde 1,62.
- Au-delà de 1,8 bloc, la vue passe au-dessus du corps du joueur (taille
  inchangée) : elle peut entrer dans un plafond bas.

Test ajouté : tests/eye_height_test.gd (catégorie, décimales, arrondi à
0,01, bornes, monde développeur et par défaut, se baisser). Résultat : 29 tests, 0 échec.
À tester manuellement : sensation de la vue à 1 et à 2,5 blocs.

## Mode pour se baisser — 0.0.3.18
- Contrôles → catégorie **Se baisser** : **Maintenir** (par défaut : rester
  appuyé) ou **Basculer** (un appui pour se baisser, un autre pour se
  relever). Enregistré dans controles.json ; ↻ et ↻ Tout réinitialiser.
- Correction : la touche par défaut est maintenant la touche **marquée Y**
  sur le clavier du joueur. Sur un clavier suisse ou allemand (QWERTZ), Y et
  Z sont inversés : avant, il fallait appuyer sur Z pour se baisser.
- Rappel : la vue descend un peu quand on est baissé.

Test ajouté : tests/crouch_mode_test.gd (choix, fichier, Maintenir et
Basculer en partie, ↻). Résultat : 30 tests, 0 échec.
À tester manuellement : se baisser avec Y (QWERTZ) dans les deux modes.

## Chat peluche — 0.0.3.19
- Paramètres → Personnage : 5e choix, **Chat**, façon peluche toute mignonne :
  grosse tête ronde, grands yeux brillants, joues roses, oreilles roses,
  rayures douces, petit corps assis, queue relevée et foulard violet.
- Création originale d'OrbMeka, dessinée en code : elle ne copie aucune
  peluche ni aucun personnage existant.
- Comme les autres personnages : on est ce chat en partie (Informations du
  monde), sans pouvoir encore se voir.

Test mis à jour : character_test (cinq personnages, choix du chat, en partie).
Résultat : 30 tests, 0 échec.
À tester manuellement : aspect du chat dans les trois thèmes.

## Brioche, chat mochi — 0.0.3.20
- Paramètres → Personnage : 6e choix, **Brioche**, chat « mochi » blanc
  couché, tout mignon : grosse tête douce, grands yeux noirs brillants,
  joues pêche avec petits traits, nez en cœur, sourire, oreilles lavande,
  petite queue, et une **couronne dorée** à orbes turquoise, inclinée.
- Création originale d'OrbMeka, sans
  reprendre de personnage existant (ni visage, ni couleurs, ni nom).
- Aperçu de référence : docs/idees/brioche-0.0.3.20.png.

Test mis à jour : character_test (six personnages, choix de Brioche).
Résultat : 30 tests, 0 échec.
À tester manuellement : aspect de Brioche dans les trois thèmes.

## Brioche retouché — 0.0.3.21
- Oreilles **arrondies** (plus de pointe), intérieur lavande.
- Dos et queue **bien visibles** : gris très clair et fin contour gris
  autour du chat, lisible sur fond sombre comme sur fond clair.
- La version précédente reste archivée : Archives/orb-meka 0.0.3.20 et
  docs/idees/brioche-0.0.3.20.png. Nouvel aperçu : docs/idees/brioche-0.0.3.21.png.

Tests : 30 tests, 0 échec (dessin seulement).
À tester manuellement : aspect de Brioche dans les trois thèmes.

## Peaux, coordonnées justes et vitrine — 0.0.3.22
- **Coordonnées** : Y = hauteur des pieds au-dessus du sol plat, en blocs
  (1 bloc = 1 m). **Y 0** debout sur le sol plat (avant : Y 1), Y 3 au
  sommet d'une colline de 3 blocs, Y 25 sur le plus haut bloc permis.
  L'écart venait de là : le jeu comptait le sol comme Y 1, alors que les
  écrans d'information comptent les hauteurs à partir du sol.
- Accueil → Informations, F3 et Comment jouer donnent les mêmes repères :
  base X et Z de -64 à 63, génération de -20 à 20, construction de -57 à 57
  (cette limite n'était pas annoncée), sommets en Y.
- **Personnage** : trois couleurs de peau pour Garçon, Fille, Homme, Femme :
  peau claire en haut, brune au milieu, foncée en bas, chats tout en bas.
  Enregistré dans personnage.json (« skin ») ; un ancien fichier reste
  lisible et garde le ton d'avant du personnage.
- **Accueil** : tous les personnages sautent sur la vitrine (12 humains et
  les 2 chats), à la place des blocs sauteurs. Règle : la vitrine fera
  toujours sauter tous les personnages existants.

Test ajouté : tests/world_consistency_test.gd (textes et valeurs réelles :
base, zone générée, collines, hauteur et zone de construction, Y 0).
Tests mis à jour : coordinates, character, menu_style, attributes, history_resume,
pause, prototype, shortcuts_selection (numéro de version).
Résultat : 31 tests, 0 échec.
À tester manuellement : aspect des personnages 3D de la vitrine et des
aperçus de peau (trois thèmes), lecture des coordonnées en grimpant.

## Enfants et nouveaux animaux, en 3D — 0.0.3.23
- **Personnage** : l'ancien Garçon et l'ancienne Fille (≈ 14 ans) sont
  remplacés par quatre enfants : **Garçon 9 ans**, **Fille 9 ans**,
  **Garçon 14 ans**, **Fille 14 ans**, chacun dans les trois couleurs de peau.
  Style OrbMeka : grosse tête ronde, grands yeux brillants, joues roses,
  petite orbe brodée sur le haut. Homme et Femme ne changent pas.
- **Animaux** (rangée du bas) : Chat, Brioche, puis **Écureuil** (gland-orbe
  turquoise), **Renard** (foulard turquoise), **Tortue** (carapace lavande,
  orbe dorée) et **Lapin bleu** (oreilles tombantes, médaillon doré).
  Créations originales : aucune copie d'un personnage connu.
- Les huit nouveaux sont modélisés dans **Blender** (sources_blender/personnages.blend),
  exportés en .glb (assets/characters/) et montrés **en 3D** dans le menu.
  Prototypes de chacun (3 au plus) dans **idee/** (docs/idees/personnages/ depuis 0.0.4.21) ; le meilleur est gardé
  (renard : le 2 ; les autres : le 3).
- Ancien personnage.json : « boy » devient Garçon 14 ans, « girl » Fille 14 ans,
  avec la même peau. Défaut : Garçon 14 ans, peau claire.
- **Accueil** : 30 personnages avec les peaux, c'est trop pour la vitrine.
  Elle n'en fait plus sauter que trois nouveautés : Fille 9 ans, Renard,
  Lapin bleu.

Tests mis à jour : character (12 personnages, 24 cartes, aperçus 3D et
peaux, anciens fichiers), menu_style (vitrine à 3), pause, prototype,
shortcuts_selection, history_resume (numéro de version).
Résultat : 31 tests, 0 échec.
À tester manuellement : aspect des aperçus 3D dans les trois thèmes et dans
la version Web, vitrine de l'accueil.

## Courir — 0.0.3.24
- **Contrôles** : nouvelle action **Courir**, touche **R** par défaut
  (la touche R du clavier du joueur, en QWERTZ comme ailleurs). Maintenir
  pour courir, relâcher pour marcher.
- **Attributs → Courir** (sous Marche) : Avancer, De côté, Reculer en
  courant, **8,5 m/s** par défaut (marche : 5,5 m/s). Comme les autres
  attributs : utilisés dans un monde en mode développeur.
- Se baisser l'emporte sur courir : baissé, on reste lent.
- Vitrine : mêmes sauteurs qu'en 0.0.3.23, nouveau bandeau.

Test ajouté : tests/run_test.gd (touche R, vitesses, se baisser prioritaire,
réglages). Tests mis à jour : crouch, settings_walk (ordre des catégories),
interface_info (24 champs), pause, prototype,
shortcuts_selection, history_resume (numéro de version).
Résultat : 32 tests, 0 échec.
À tester manuellement : courir en jeu avec R, et changer la touche.

## Modes pour courir — 0.0.3.25
- **Contrôles → Courir** : nouvelle catégorie, sous Se baisser, avec trois
  modes dans cet ordre :
  - **Maintenir** (défaut, comme en 0.0.3.24) : courir tant que R est enfoncé.
  - **Maintenir conditionnel** : un appui sur R lance la course, qui continue
    touche relâchée. Elle s'arrête si l'on s'arrête de marcher, saute, se
    baisse, met en pause (Échap), ouvre un menu ou perd le focus ; il faut
    ensuite réappuyer sur R.
  - **Basculer** : un appui pour courir, un autre pour marcher.
- Enregistré dans controles.json (run_mode) ; les anciens fichiers restent
  lisibles (Maintenir).
- Comment jouer : touches Y (se baisser) et R (courir) et leurs modes.
- Vitrine de l'accueil : Fille de 9 ans, renard et lapin bleu courent en
  aller-retour dans l'herbe, devant la place (sans animation des jambes).

Test ajouté : tests/run_mode_test.gd (trois modes, chaque interruption,
réappui nécessaire, anciens fichiers). Tests mis à jour : menu_style
(vitrine qui court), pause, prototype,
shortcuts_selection, history_resume (numéro de version).
Résultat : 33 tests, 0 échec.
À tester manuellement : ressenti des trois modes en jeu, affichage de la
catégorie Courir dans Contrôles (bouton « Maintenir conditionnel »), vitrine
de l'accueil (coureurs visibles selon la taille de la fenêtre).

## Voir son corps — 0.0.3.26
- En jeu (toujours en première personne), le personnage choisi dans
  Paramètres → Personnage est visible, surtout en regardant en bas :
  torse, bras et jambes pour les humains, l'animal entier pour les animaux
  et Brioche. Il tourne avec le joueur et projette son ombre au sol.
- La caméra garde la hauteur des yeux réglée (Attributs → Vue), même pour
  un petit personnage ou un animal : on voit alors l'animal sous soi.
- Humains : la tête, juste sous la caméra, cacherait la vue ; elle est
  cachée à l'œil (coupe au cou), mais l'ombre reste entière.
- Le corps ne gêne ni la visée, ni casser, ni poser (aucune collision).
- Les modèles de la vitrine et du jeu sont fabriqués au même endroit
  (scripts/character_model.gd). Pas encore d'animation des jambes.

Test ajouté : tests/body_test.gd (tous les personnages : corps visible,
hauteur des yeux, pieds au sol, tête cachée, ombre, peau, pas de cible).
Tests mis à jour : pause, prototype, shortcuts_selection, history_resume
(numéro de version). Résultat : 34 tests, 0 échec.
À tester manuellement : aspect du corps en jeu (regard en bas, en marchant,
en se baissant, pour chaque personnage), ombre, vitrine de l'accueil.

## Deux touches et clic sur le personnage — 0.0.3.27
- Paramètres → Personnage : un clic sur l'aperçu (image ou modèle 3D) ou
  sur le cadre choisit le personnage, comme son nom. La carte prend le
  focus : Tab, flèches et Entrée continuent de marcher.
- Paramètres → Contrôles : chaque action a un bouton **2e touche…** et ✕.
  - Une seule touche : comme avant.
  - La même touche deux fois : **double appui** (deux appuis à 300 ms au
    plus) ; l'action dure tant que le second appui est tenu.
  - Deux touches différentes : **en même temps** (par exemple Maj + Z),
    dans n'importe quel ordre.
  - Le nom de l'action indique « double appui » ou « en même temps ».
    ✕ ou Échap pendant le choix de la 2e touche la retire.
  - Même combinaison sur deux actions : retirée de l'autre, avec message.
    Touche seule d'une action incluse dans la combinaison d'une autre :
    avertissement (les deux se déclenchent).
- Enregistré dans user://controles.json (« second » en plus de la touche) ;
  les anciens fichiers à une touche restent lus tels quels.

Tests ajoutés : tests/key_combos_test.gd (double appui, délai, en même
temps dans les deux ordres, pause, interface, conflits, ancien
controles.json) ; tests/character_test.gd (clic sur l'aperçu, flèches,
Entrée). Tests mis à jour : pause, prototype, shortcuts_selection,
history_resume (numéro de version). Résultat : 35 tests, 0 échec.
À tester manuellement : ressenti du double appui et de Maj + Z en jeu,
place des boutons 2e touche et ✕ dans Contrôles, clic sur les cartes
du menu Personnage (curseur main), vitrine de l'accueil.

## Launcher et Quitter — 0.0.4
- Accueil : **Aller au launcher**, puis **Quitter le jeu** tout en bas
  (Quitter est caché dans un navigateur).
- Launcher (version Windows seulement, pour le propriétaire tant que le
  dépôt est privé) : passe par GitHub CLI déjà connecté sur le PC, sans
  jeton gardé par le jeu.
  - **Dernière version** en haut, puis toutes les versions des Releases,
    groupées par 0.0.x et espacées, avec leur nom (docs/HISTORIQUE.txt).
  - « Installer et jouer » télécharge le zip Windows dans
    user://launcher/<version>/ (AppData), puis lance la version ;
    « Jouer » si elle est déjà installée ; « Ouverte » = celle-ci (retour
    à l'accueil).
  - Pendant qu'une autre version tourne, cette fenêtre se réduit ; elle
    revient au launcher dès que l'autre version est fermée. Les anciennes
    versions n'ont donc pas besoin du bouton.
  - Releases disponibles depuis 0.0.2.6 (les plus anciennes n'en ont pas).

Test ajouté : tests/launcher_test.gd (groupes, noms, dossier installé,
boutons de l'accueil, page, Échap). Tests mis à jour : interface_info et
menu (boutons de l'accueil), pause, prototype, shortcuts_selection,
history_resume (numéro de version). Résultat : 36 tests, 0 échec.
Essai réel sur le PC : liste de 40 versions avec noms, téléchargement de
0.0.3.26 dans AppData, lancement, retour au launcher à sa fermeture.
À tester manuellement : boutons en bas de l'accueil (petite fenêtre),
lisibilité de la liste, lancer une ancienne version puis la fermer.

## Launcher à part — 0.0.4.1
- Le launcher ressemble à une application séparée : fond gris uni (le
  monde de l'accueil disparaît), panneau et boutons gris, titre de
  fenêtre « OrbMeka — Launcher ». « Retour au jeu » en haut à gauche.
- En haut : **Dernières versions jouées** (6 au plus, la plus récente en
  bas), enregistrées dans user://launcher/versions-jouees.json. La version
  ouverte compte comme jouée.
- En bas : gros bouton vert **▶ Jouer** (toujours la dernière version, avec
  son nom) et **▼** vert collé à sa droite : il déplie toutes les versions
  en dessous, groupées par 0.0.x, de la plus ancienne à la dernière, tout
  en bas (la liste s'ouvre déjà défilée jusqu'à elle). ▼ à nouveau : replie.

Test mis à jour : tests/launcher_test.gd (écran à part, versions jouées,
6 au plus, ordre, boutons verts, ▼). Tests mis à jour : pause, prototype,
shortcuts_selection, history_resume (numéro de version).
Résultat : 36 tests, 0 échec. Capture réelle vérifiée (1280×720).
À tester manuellement : ressenti « hors du jeu », lancer une ancienne
version depuis les versions jouées et depuis ▼, petite fenêtre.

## Courir plus vite — 0.0.4.2
- **Contrôles** : trois nouvelles actions sous Courir, avec deux touches par
  défaut (par lettre) : **Accélérer** R + T, **Ralentir** R + F, **Vitesse
  normale** R + G. Pas R + D : D (Aller à droite) remettrait la vitesse
  normale en courant de côté. Touches et deuxième touche modifiables.
- Accélérer maintenu : la vitesse monte peu à peu jusqu'au maximum ; elle
  reste ensuite tant qu'on court (R tenu, Basculer, ou même R relâché), et
  même après un saut ou un baissé, y compris en Maintenir conditionnel.
- Ralentir maintenu : redescend, jamais sous la course normale. Vitesse
  normale : retour immédiat à la course normale. Ces touches font aussi courir
  (R + T en mode Basculer ne coupe pas la course).
- Vrai arrêt (aucune touche de déplacement), pause ou fenêtre quittée :
  vitesse normale.
- **Attributs → Courir** : Vitesse maximale (14 m/s, en avançant ; les
  autres directions suivent en proportion), Accélération (3 m/s²),
  Ralentissement (6 m/s²), avec bornes, ↻ et validation.
- Comment jouer et vitrine de l'accueil (le renard accélère) mis à jour.

Test ajouté : tests/run_faster_test.gd (accélération progressive, maximum,
ralentissement, vitesse normale, saut, arrêt, pause, modes, attributs,
anciens controles.json et attributs.json, menus). Tests mis à jour :
interface_info (27 champs), pause, prototype, shortcuts_selection,
history_resume (numéro de version). Résultat : 37 tests, 0 échec.
À tester manuellement : ressenti de l'accélération, R + T / R + F / R + G
en jeu dans les trois modes, vitrine du renard.

## Vitesse aux flèches — 0.0.4.3
Remplace les touches de la 0.0.4.2 (R + T, R + F, R + G retirés, avec leurs
attributs ; les anciens fichiers restent lisibles, sans avertissement).
- **Contrôles** : **Plus vite** (↑) et **Moins vite** (↓), sous Courir,
  modifiables avec deuxième touche facultative. ↑ ↓ ne font plus avancer ni
  reculer ; ← → restent pour aller de côté. Les flèches s'affichent ← ↑ → ↓.
- ↑ maintenue : la marche **et** la course accélèrent peu à peu, ensemble (la
  course reste plus rapide que la marche) ; ↓ maintenue : elles ralentissent.
  Se baisser n'est pas touché. La vitesse choisie reste jusqu'au prochain
  changement (arrêt, saut et pause ne la changent pas).
- **Attributs** : vitesses normales de marche et de course dans Marche et
  Courir (inchangées) ; nouvelle catégorie **Changer de vitesse**, sous Se baisser : vitesse
  maximale (200 %, jusqu'à 500 %), vitesse minimale (50 %, de 10 à 100 %),
  rapidité pour accélérer et pour ralentir (40 %/s chacune, jusqu'à 300 %/s).
- Comment jouer et vitrine de l'accueil (le renard accélère puis ralentit).

Test ajouté : tests/speed_change_test.gd (remplace run_faster_test : touches,
accélération progressive, maximum, minimum, marche et course, baissé, vitesse
gardée, attributs, anciens controles.json et attributs.json, menus). Tests
mis à jour : controls et key_combos (plus de flèche ↑ pour avancer),
interface_info (28 champs), eye_height et settings_walk (ordre des catégories), numéro de version. Résultat : 37 tests, 0 échec.
À tester manuellement : ressenti de ↑ ↓ en marchant et en courant, limites.

## Vitesse par défaut — 0.0.4.4
- **Contrôles** : nouvelle action **Vitesse par défaut**, **R + ↓** ensemble
  par défaut (sous Moins vite) : retour immédiat à 100 %, même si ↓ reste
  tenue. Modifiable comme les autres. En mode Basculer, R + ↓ bascule aussi
  la course (R est dedans).
- ↑ ↓ changent maintenant aussi la vitesse quand on se baisse (même %
  que la marche et la course).
- Comment jouer, aide de Attributs → Changer de vitesse et vitrine mis à jour.

Test mis à jour : tests/speed_change_test.gd (R + ↓ dans Contrôles et par
deux touches, retour à 100 %, rien en pause, baissé suit ↑ ↓) ; numéro de
version (pause, prototype, shortcuts_selection, history_resume).
Résultat : 37 tests, 0 échec.
À tester manuellement : R + ↓ en jeu, ↑ ↓ en étant baissé.

## Voler — 0.0.4.5
- **Contrôles** : nouvelle action **Voler**, **Espace deux fois** par défaut
  (choix de l'utilisateur ; mécanique courante, non protégée). Le premier
  appui fait sauter, le second lance le vol ; Espace deux fois à nouveau :
  on retombe. Modifiable comme les autres.
- En vol : pas de gravité ; **Sauter** (Espace) maintenu monte, **Se
  baisser** (Y) maintenu descend (on ne se baisse pas en vol) ; ZQSD/WASD
  et ← → pour avancer, reculer, aller de côté. Plafond : 60 m.
- **Attributs → Voler** (sous Se baisser) : Avancer, De côté, Reculer en
  volant (10 m/s, un peu plus que courir), Monter et Descendre (7 m/s).
  ↑ ↓ (Plus vite / Moins vite) comptent aussi en vol.
- **Contrôles** : le bouton de deuxième touche affiche « Aucune » (au lieu
  de « 2e touche… ») quand il n'y en a pas.
- **Vitrine** : les trois personnages volent, montent et descendent en
  avançant (pas encore d'animation de vol).
- Comment jouer mis à jour. Issues #39 (Voler) et #45 (Attributs de vol).

Test ajouté : tests/fly_test.gd (touche, double appui, attributs, sans
gravité, vitesses dans chaque direction, monter, descendre, ↑ ↓, plafond,
sol, retour de la gravité, anciens fichiers, menus, « Aucune »). Tests mis à
jour : menu_style (vitrine en vol), key_combos (« Aucune »), interface_info
(33 champs), settings_walk et speed_change (ordre des catégories), numéro de
version. Résultat : 38 tests, 0 échec.
À tester manuellement : ressenti du vol, double appui sur Espace (saut puis
vol), montée et descente, vitrine.

## Chaque vitesse à part — 0.0.4.6
Issue #105. Remplace R + ↓ (0.0.4.4) ; un ancien controles.json garde ses
autres touches, R + ↓ y est ignoré.
- **↑ ou ↓ seule** : tout le déplacement (marche, course, baissé, vol),
  comme avant.
- **↑ / ↓ + W** : la marche seule (et la marche baissée) ; **+ R** : la
  course seule ; **+ clic gauche** : la casse plus ou moins rapide ; **+ clic
  droit** : la pose. Avec une autre touche, la flèche seule ne compte pas ; un
  clic avec ↑, ↓ ou ⌫ ne casse ni ne pose.
- **⌫ + W, R, clic gauche ou clic droit** : cette valeur par défaut ;
  **⌫ deux fois** : tout par défaut.
- **Monde par défaut** : 75 à 150 %, casse et pose fixes. **Mode
  développeur** : limites de Attributs → Changer de vitesse (50 à 200 % par
  défaut, réglables de 10 à 500 %), casse et pose réglables.
- 13 nouvelles actions dans Contrôles, modifiables (⌫ affiché « ⌫ »).
- Comment jouer, aide des Attributs et vitrine mis à jour.

Test ajouté : tests/speed_targets_test.gd (touches, combinaisons, marche,
course, casse, pose, limites des deux modes, ⌫, clic sans casser, ancien
controles.json, menus, Comment jouer). Tests mis à jour : speed_change (⌫
deux fois, monde développeur), numéro de version. Résultat : 39 tests, 0 échec.
Corrigé en passant : « 150 % » dans Comment jouer cassait la mise en forme du
texte.
À tester manuellement : ↑ + W, ↑ + R, ↑ + clic en jeu (sans casser), ⌫,
mode Basculer (↑ + R bascule aussi la course).

## Tout avec ↑ ↓ + A — 0.0.4.7
- **↑ + A / ↓ + A** (Tout plus vite / Tout moins vite) : tout le déplacement
  (marche, course, baissé, vol), à la place de la flèche seule, qui ne fait
  plus rien. **⌫ + A** (Déplacement par défaut) : cette vitesse à 100 %.
- Une touche de déplacement qui sert à un réglage ne fait pas bouger tant
  que ↑, ↓ ou ⌫ est tenue : **A ne va pas à gauche**, et W n'avance pas non
  plus (même règle).
- Ancien controles.json avec ↑ ou ↓ seules (ancien défaut) : relu comme
  ↑ + A / ↓ + A.
- Comment jouer, aide des Attributs et vitrine mis à jour.

Tests mis à jour : speed_targets (↑ + A, ⌫ + A, A sans aller à gauche,
ancien défaut relu), speed_change (touches par défaut), numéro de version.
Résultat : 39 tests, 0 échec.
À tester manuellement : ↑ + A et ↓ + A en jeu, ↑ + W (sans avancer), ⌫ + A.

## Voler vite et Contrôles rangés — 0.0.4.8
- **Courir en volant** : la touche Courir (R, avec son mode) fait voler
  vite. Attributs → Voler : Avancer, De côté, Reculer en volant vite
  (15 m/s ; 10 m/s sans courir). ↑ + R compte aussi. Monter et descendre ne
  changent pas. En vol, Espace (monter) n'arrête pas la course en Maintenir
  conditionnel.
- **Contrôles rangés en 4 parties**, chacune avec son titre : Mouvements
  (marcher, sauter, se baisser, courir, voler), Blocs (casser, poser,
  changer de bloc), Vitesses (toutes les combinaisons ↑ ↓ ⌫), Menus (Échap,
  F1, F2, F3 : affichées, réservées, non modifiables). Blocs à part plutôt
  que 3 parties : casser et poser ne sont ni des mouvements ni des vitesses.

Test ajouté : tests/controls_groups_test.gd (parties, chaque action une
fois, ordre, Menus non modifiables, voler vite, attributs, ancien
attributs.json). Tests mis à jour : interface_info (36 champs), numéro de
version. Résultat : 40 tests, 0 échec.
À tester manuellement : R en vol, lisibilité des parties de Contrôles.

## Trois vues — 0.0.4.9
Issue #85 (Vues du joueur).
- **F4** passe de la **première personne** à la **vue de derrière**, puis à
  la **vue de devant** (on voit son personnage de face), puis revient.
- La visée (casser, poser, portée) reste celle des yeux, quelle que soit la
  vue. Caméra à 4 m, rapprochée si un bloc est entre elle et les yeux.
- Hors première personne, le corps est entier (tête comprise) ; en
  première personne, il reste coupé au cou comme avant.
- F4 est réservée, comme F1 à F3 : affichée dans Contrôles → Menus, dans les
  rappels en haut à droite et dans Comment jouer. La vue revient à la
  première personne en entrant dans un monde.

Test ajouté : tests/views_test.gd (F4, trois vues, positions, visée, corps
entier, bloc derrière, animal, FOV, Contrôles → Menus, rappels, Comment
jouer). Tests mis à jour : controls_groups (F4 dans Menus), numéro de
version. Résultat : 41 tests, 0 échec.
À tester manuellement : F4 en jeu (aspect des vues, corps, ombre), caméra
près des murs, viser et casser en vue de derrière.

## Retour au mode par défaut — 0.0.4.10
- Un monde en mode développeur peut **repasser en mode par défaut** :
  Mes mondes → ⚙️ Paramètres du monde → « Repasser en mode par défaut », ou
  en partie, Paramètres → Attributs → « Repasser ce monde en mode par
  défaut » (attributs par défaut appliqués tout de suite).
- Le monde garde alors la mention définitive **« Mode développeur utilisé au
  moins une fois »**, dans Informations du monde (F3, à chaque niveau de
  détail) et dans Paramètres du monde. Enregistrée dans worlds.json
  (developer_used) ; une copie la garde.
- La confirmation du mode développeur ne dit plus « sans retour » : seule la
  mention est irréversible.
- Ancien worlds.json : les mondes déjà en mode développeur ont la mention,
  les autres non.

Test ajouté : tests/developer_return_test.gd (catalogue, mention gardée et
enregistrée, copie, ancien worlds.json, Paramètres du monde, Informations du
monde, retour en partie). Tests mis à jour : world_mode (retour possible),
menu (developer_used enregistré), numéro de version. Résultat : 42 tests, 0 échec.
À tester manuellement : repasser en mode par défaut depuis Mes mondes et en
pause, lecture des Informations du monde (F3).

## Sons des menus — 0.0.4.11
Issue #96 (milestone Sons).
- Trois petits sons, **fabriqués par le jeu** (ondes simples, aucun fichier
  ni son d'un autre jeu) : un tic au **survol** d'un bouton actif, un bip
  montant au **clic**, un bip descendant pour **Retour** et **Annuler**.
  Interrupteurs Oui / Non compris. Ils jouent aussi en pause.
- **Paramètres généraux → Son** : Volume des menus (60 % par défaut, 0 =
  muet), enregistré dans parametres-generaux.json.
- Les autres sons viendront avec ce qu'ils accompagnent (personnages,
  animaux, monde).

Test ajouté : tests/menu_sounds_test.gd (sons générés, fin sans clic,
survol, clic, retour, volume, muet, ancien fichier). Tests mis à jour :
attributes (0 accepté pour le volume), settings_files (ordre des clés),
interface_info (37 champs), numéro de version. Résultat : 43 tests, 0 échec.
Corrigé avant publication : erreur de type dans menu_sounds.gd (vue dans
l'éditeur).
À tester manuellement : écouter les sons (agréables ? trop forts ?),
volume, muet.

## Voix des personnages — 0.0.4.12
- **Choisir un personnage** (Paramètres → Personnage) le fait parler ou
  crier.
- **Humains** : synthèse vocale de l'ordinateur (voix française du système,
  rien d'enregistré ni de téléchargé), plus aiguë pour les plus jeunes. Des
  phrases propres à chaque âge, qui tournent : 9 ans plus enfantines
  (« Jouons ensemble ! », « On construit une cabane ? »), 14 ans (« Salut !
  On part explorer ? »…), adultes (« Bonjour ! Prêt à construire ? »…). Sans
  voix française sur l'ordinateur : pas de voix.
- **Animaux** : cris fabriqués par le jeu (ondes simples, aucun fichier ni
  son d'un autre jeu) : miaulements des deux chats, petits cris de
  l'écureuil, jappements du renard, grognement doux de la tortue, couinement
  et petit bond du lapin.
- **Paramètres généraux → Son** : Volume des personnages (80 %, 0 = muet).
- Note : sur la version Web, le navigateur choisit la voix ; certaines voix
  de navigateur passent par Internet (seule la phrase du jeu est envoyée,
  aucune donnée du joueur).

Test ajouté : tests/character_voices_test.gd (voix ou cri pour chaque
personnage, phrases par âge, hauteur de voix, cris générés et différents,
choix dans Personnage, muet, réglage). Tests mis à jour : interface_info
(38 champs), numéro de version. Résultat : 44 tests, 0 échec.
À tester manuellement : écouter les voix (Windows : voix française
installée ?) et les cris, volume.

## Vrais sons d'animaux — 0.0.4.13
- Le **chat**, **Brioche** et le **lapin** ont de vrais sons enregistrés,
  sous licence **CC0 1.0** (domaine public, libre même pour un usage
  commercial) : « Meow » (IgnasD, OpenGameArt), « Kitten Mew »
  (AntumDeluge, OpenGameArt), et un bruit de patte extrait de « Bunny
  hutch » n° 1376 (Joseph Sardin, BigSoundBank : 0,45 s vers 32,7 s, mono,
  fondus). Fichiers dans assets/sounds/, origine et licences dans
  assets/sounds/CREDITS.txt et dans le cadre juridique de README.md.
- Renard, écureuil et tortue : pas de son CC0 trouvé sans compte ; ils
  gardent leur cri fabriqué par le jeu.
- Règle du projet assouplie (avec accord) : assets externes seulement sous
  licence vérifiée et notée (CLAUDE.md).

Test mis à jour : tests/character_voices_test.gd (sons enregistrés du chat,
de Brioche et du lapin, durées, crédits). Résultat : 44 tests, 0 échec.
À tester manuellement : écouter les trois sons (volume, propreté).

## Paramètres repliables — 0.0.4.14
- Dans Paramètres, **chaque titre** (catégories des Paramètres généraux, de
  Vidéo et des Attributs, parties de Contrôles, modes Se baisser et Courir)
  se **réduit ou se développe d'un clic** : ▾ développé, ▸ réduit (il ne
  reste que le titre).
- **En haut de Paramètres**, une petite ligne de trois boutons, de gauche à
  droite : **Tout réduire**, **Tout développer**, et le choix à l'ouverture,
  qui change à chaque clic : « comme la dernière fois » (défaut), « tout
  développé », « tout réduit ».
- Titres réduits et choix enregistrés dans user://menus.json (fichier
  abîmé : valeurs par défaut).

Test ajouté : tests/folds_test.gd (titres, clic, contenu caché, trois
boutons, choix à l'ouverture, menus.json, redémarrage, fichier abîmé).
Tests mis à jour : controls_groups (▾ et blocs), appearance (profondeur),
numéro de version. Résultat : 45 tests, 0 échec.
À tester manuellement : cliquer les titres, Tout réduire / Tout développer,
fermer et rouvrir Paramètres dans chaque mode.

## Vitesses actuelles — 0.0.4.15
- Nouvelle catégorie **Attributs → Vitesses actuelles** (sous Changer de
  vitesse) : Déplacement, Marche, Course, Casse et Pose actuels, en % de la
  normale (100 % par défaut), avec leur barre.
- Dans un monde en **mode développeur**, les touches de vitesse (↑ ↓ + A, W,
  R, clic ; ⌫) changent ces valeurs **en direct** : le champ et la barre
  bougent, et c'est enregistré dans attributs.json peu après le dernier
  changement. On peut aussi les régler à la main ; en jeu, elles restent
  dans les limites de Changer de vitesse.
- Monde par défaut : les touches changent la vitesse en jeu seulement
  (75 à 150 %), rien n'est enregistré.

Test ajouté : tests/current_speeds_test.gd (attributs, barres, touches en
direct, maximum, ⌫, réglage à la main, limites, monde par défaut, ancien
fichier). Tests mis à jour : interface_info (43 champs), eye_height et
settings_walk (ordre des catégories), numéro de version.
Résultat : 46 tests, 0 échec.
À tester manuellement : en mode développeur, ouvrir la pause → Attributs
après avoir changé les vitesses, et voir les barres.

## Launcher et menus plus lisibles — 0.0.4.16
- **Launcher** : la page prend toute la hauteur de la fenêtre, **Jouer tout
  en bas**. ▼ ouvre la liste des versions **au-dessus** de Jouer (la plus
  récente tout en bas, les plus anciennes en haut), **6 versions** visibles
  au plus, moins si la place manque ; les versions jouées restent au-dessus
  (repliées seulement si la liste manque vraiment de place). Lignes plus
  basses, marges réduites.
- **Bug corrigé** : en ouvrant la liste ▼, le bas de la page sortait de la
  fenêtre (tout n'était plus visible).
- **Traits fins gris**, discrets, entre les lignes des menus (Paramètres,
  Contrôles, launcher), pour suivre une ligne de gauche à droite.
- **Espacements** : un peu moins entre les lignes, un peu plus entre les
  catégories et les sous-titres.
- **Attributs → Voler** en sous-catégories repliables : Normal, Rapide,
  Monter et descendre.

Test ajouté : tests/layout_lines_test.gd (Jouer en bas, liste au-dessus, 6
versions, ouvrir/fermer plusieurs fois sans rien couper, traits, espacements,
sous-catégories). Tests mis à jour : launcher (nouvel ordre), folds
(sous-titres), numéro de version. Résultat : 47 tests, 0 échec.
À tester manuellement : launcher (ouvrir ▼ plusieurs fois, petite fenêtre),
lisibilité des traits et des espacements.

## Licences et version Web corrigée — 0.0.4.17
- **Paramètres → Licences** (dernier onglet, Windows et Web) : OrbMeka,
  **Godot Engine (licence MIT, texte complet)**, ses composants et leurs
  licences, sons CC0, polices. **LICENCES.txt** (docs/LICENCES.txt : textes
  complets) est mis à côté du jeu dans chaque zip et sur itch.io ; une
  ancienne version reconstruite (Actions → Build → Run workflow) le reçoit
  aussi. Obligatoire pour la licence MIT de Godot.
- **Version Web** :
  - **Couleurs** : le navigateur utilise le rendu « Compatibility », où la
    lumière paraissait trop forte (couleurs délavées) ; soleil × 0,7 et
    lumière ambiante × 0,55 dans ce rendu seulement (Windows inchangé).
    Vérifié en comparant les deux rendus sur le PC.
  - **Souris** : la vue tournait trop vite, car le mouvement était agrandi
    selon la taille de l'affichage (plus petit dans un navigateur) ; le jeu
    prend maintenant le mouvement réel de la souris.
  - **Symboles et emojis** (↻ ▾ ← ⌫ ▼ ✕ ⚙ ✏ ➕ 🗑 📋) : carrés vides dans le
    navigateur, faute de polices du système ; polices de secours DejaVu Sans
    et Noto Emoji (licences libres, texte joint), dans le navigateur
    seulement.
- Point juridique : nom « OrbMeka » absent de TMview ; cadre juridique de
  README.md complété.

Tests ajoutés : tests/licences_test.gd (mentions, LICENCES.txt à jour, zips,
onglet Licences, polices, chaque symbole affichable), tests/web_fixes_test.gd
(lumière du rendu Web, souris). Tests mis à jour : controls et
settings_walk (onglet Licences), numéro de version. Résultat : 49 tests, 0 échec.
À tester manuellement : la version Web sur itch.io (couleurs, sensibilité de
la souris, symboles), l'onglet Licences, LICENCES.txt dans le zip.

## Dépôt public et launcher par Internet — 0.0.4.18
- **Launcher par Internet** : il lit les versions (API GitHub) et télécharge
  les zips Windows directement, sans compte ni jeton, dès que le dépôt est
  public. Tant qu'il est privé (ou sans Internet), GitHub CLI connecté reste
  utilisé en secours, comme avant.
- **Web et Windows séparés** : pas de bouton « Aller au launcher » dans la
  version Web (un navigateur ne lance pas de programme), comme Quitter.
- **Licence** : fichier LICENSE, « tous droits réservés » (lire le code et
  jouer : permis ; copier, modifier, revendre : non, sans accord) ; Godot,
  sons et polices gardent leur licence. Rappel dans Paramètres → Licences.
- **Aucun autre jeu cité** dans le dépôt : règles de CLAUDE.md et cadre
  juridique de README.md reformulés ; un test le vérifie. Vérifié avant
  de rendre le dépôt public : pas d'e-mail personnel ni de clé dans
  l'historique.

Test ajouté : tests/public_launcher_test.gd (API, adresses, https seul,
secours GitHub CLI, Web sans launcher, LICENSE, aucun autre jeu cité).
Essai réel : téléchargement par Internet (redirection comprise) vérifié sur
un fichier public. Tests mis à jour : numéro de version.
Résultat : 50 tests, 0 échec.
À tester manuellement : une fois le dépôt public, launcher sur un PC sans
GitHub CLI (liste, téléchargement, lancement).

## Version Web plus juste — 0.0.4.19
- **Couleurs** : en partie, le sable et la pierre restaient blancs et l'herbe
  très pâle dans le navigateur (rendu « Compatibility »). Réglé en comparant
  des captures des deux rendus sur le PC : conversion des couleurs simple
  (tonemap linéaire), soleil × 0,48, lumière ambiante × 0,38, en partie et
  à l'accueil. Windows inchangé.
- **Souris** : encore trop sensible dans le navigateur ; mouvements × 0,4
  dans la version Web seulement (réglage Sensibilité de la souris en plus).
- Rappel : le launcher est dans la version Windows (Release → zip →
  OrbMeka.exe → Aller au launcher) ; la version Web vient du même code,
  exporté par la GitHub Action.

Tests mis à jour : web_fixes (nouvelles valeurs, souris), numéro de
version. Résultat : 50 tests, 0 échec.
À tester manuellement : version Web sur itch.io (couleurs en partie et à
l'accueil, sensibilité de la souris).

## Touches à la carte — 0.0.4.20
Issue #101 (combinaisons avancées).
- **Bouton +** à droite de ↻ sur chaque action, avec un petit menu :
  - **Nouvelle option** : une autre façon de faire l'action, sur une ligne
    « Avancer (2) » (3 options au plus). Un clic sur « ▾ Avancer » cache ou
    montre les autres options ; ✕ à droite d'une option la retire.
  - **Appuyer en même temps** : une touche de plus à droite, reliée par une
    accolade ︸.
  - **Appuyer après** : une étape de plus, après une flèche → (0,5 s au plus
    entre deux ; la même touche deux fois = double appui).
  - 4 touches au plus par combinaison ; ✕ sur chaque touche ajoutée.
  Remplace la colonne « 2e touche » : les anciens réglages sont convertis
  (double appui = « Espace → Espace », en même temps = « ↑ + A »).
- **Recherche**, trois barres fines qui se combinent : **Partie**
  (Mouvements, Vitesses…), **Nom** (Avancer…), **Touche** (« Espace » ;
  « Z, X » ou « Z - X » = Z puis X ; « ↑ A » ou « ↑ + A » = en même temps ;
  « Clic gauche » en deux mots). Nom et partie : un morceau, ou les
  premières lettres (« tpv » = Tout plus vite, « mar pl » = Marche plus vite).
- **Conflits** (à droite de la barre Partie) : seulement les actions en
  conflit (même combinaison, ou une touche seule dans la combinaison d'une
  autre, sauf quand le jeu l'évite déjà) ; sinon « Aucun conflit. ».
- Nouvelle partie **Vitesses — réinitialiser** (les ⌫), séparée de Vitesses.
- controles.json : nouveau format (options, étapes) ; les anciens fichiers
  restent lus.

Tests : key_combos réécrit (format, conversions, limites, en même temps,
après, options, menu +, accolade, flèche, ✕, recherche, Conflits, jeu).
Tests mis à jour pour le nouveau format : controls, controls_groups,
crouch_mode, fly, folds, layout_lines, speed_change, speed_targets, et
d'autres (comparaisons converties), numéro de version.
À tester manuellement : + et son menu, accolade et flèche à l'écran, les
trois barres, Conflits, une combinaison « après » en jeu.

## Plus sûr et mieux rangé — 0.0.4.21
- **Sécurité du launcher** : chaque zip téléchargé est vérifié avec
  l'empreinte SHA-256 publiée par GitHub ; s'il ne correspond pas, il est
  effacé et jamais ouvert. Seuls des numéros de version simples sont acceptés
  (un nom piégé ne peut pas écrire hors du dossier du launcher), et seuls les
  serveurs de GitHub sont contactés, même après une redirection.
- **AppData** : chaque version installée pèse environ 100 Mo. Seules les
  versions jouées récemment (6) restent installées ; les autres sont retirées
  au lancement d'une version. Bouton **Supprimer** sur chaque version
  installée (réinstallable). L'ancien settings.json (avant 0.0.3.6), déjà
  repris, est effacé.
- **Code** : app.gd (2 374 lignes) découpé en cinq fichiers empilés :
  app_base (constantes, variables, outils), app_controls, app_launcher,
  app_settings, app (pages, mondes, partie). Même jeu.
- **Fichiers** : main.tscn à la racine (doublon inutilisé) et
  project.godot.before-prototype retirés (toujours dans l'historique Git) ;
  idee/ rangé dans docs/idees/personnages/.
- Petit bug corrigé : un ajustement de taille différé pouvait s'exécuter
  après la fermeture des menus.

Test ajouté : tests/security_cleanup_test.gd (versions piégées, serveurs,
empreintes, nettoyage, Supprimer, fichiers rangés). Tous les tests :
51 / 51 en parallèle.
À tester manuellement : launcher (installer, Supprimer, nettoyage après
plusieurs versions jouées).

## Contrôles plus rapides — 0.0.4.22
- **↻ Tout réinitialiser** (Contrôles) : 5,7 s → 0,2 s. Toutes les touches
  sont changées d'un coup : un seul fichier écrit, la page refaite une fois.
- **↻ par partie** à droite des titres Mouvements, Blocs, Vitesses et
  Vitesses — réinitialiser : seules les touches de cette partie reviennent
  par défaut.
- **Une touche changée** : 0,19 s → 0,01 s (seules l'action changée et
  celle qui a perdu la touche sont refaites ; recherche appliquée une fois).
- **Accolade** dessinée sous les touches simultanées, du début de la
  première touche à la fin de la dernière. Le menu + dit
  **Simultanément** (avant : Appuyer en même temps).
- **AppData** : les fichiers de réglages (parametres-generaux, video,
  personnage, attributs, controles, menus) sont rangés dans un dossier
  **parametres/**. Les anciens y sont copiés au premier lancement, sans
  rien écraser, et restent à leur place pour les versions plus anciennes du
  launcher (qui gardent ainsi leurs réglages) ; worlds.json et launcher/ ne
  bougent pas.
- **Choix des Contrôles** (ex. mode pour se baisser) : seuls leurs boutons
  sont mis à jour, plus toute la page.
- **Optimisation générale** (mesurée) : changer de page refaisait tout le
  thème des menus (≈ 2 000 éléments) à chaque fois. Il n'est maintenant refait
  que si la taille du texte, des zones, le thème, la profondeur ou la synthèse
  ont changé. Changer de page : 0,16–0,42 s → moins de 0,01 s ; pause :
  0,3 s → 0,001 s ; retour aux mondes : 0,26 s → 0,002 s. Le reste mesuré
  (ouvrir un monde 0,02 s, image en jeu, démarrage ≈ 1 s) était déjà correct.

Tests mis à jour : controls_groups (↻ par partie, Tout réinitialiser),
key_combos (accolade, Simultanément), settings_files (dossier parametres,
copie sans écraser), character, controls.
À tester manuellement : aspect de l'accolade et des ↻ de partie, rapidité
ressentie, réglages bien retrouvés après la mise à jour.

## Monde 1 : dossier et sauvegarde — 0.0.5
Début de la série « Monde ».
- **Un dossier par monde** : user://mondes/<identifiant>/ (Windows :
  %APPDATA%\Godot\app_userdata\OrbMeka\mondes\).
  - **monde.json** : nom, **graine**, mode, date de création, version du format.
  - **joueur.json** : position et regard (le personnage reste celui de Paramètres).
  - **zones/modifications.json** : blocs posés et cassés, seulement les
    **différences** avec le terrain recalculé par la graine (format 1, prévu
    pour être converti en zones puis en terrain lisse).
- **Sauvegarde** : pause, retour aux mondes, Quitter, fermeture de la
  fenêtre ou de l'onglet, et toutes les 45 s. Rechargement à l'ouverture.
- **worlds.json reste l'index** (le plus simple : liste et anciens mondes
  inchangés). Les mondes existants reçoivent leur dossier au premier lancement.
- **Dupliquer** copie aussi constructions et position ; **Supprimer** efface
  le dossier (après confirmation).
- **Fichier illisible** : renommé « .illisible-<date> » et gardé, avec un
  message ; jamais écrasé. Écriture sûre (fichier temporaire, puis remplacement).
- **Paramètres du monde** affiche la graine et la taille du monde.

Tests : world_save (sauvegarde, redémarrage en deux processus, migration,
duplication, suppression, fichiers illisibles) ; tous les tests réussis.
À tester manuellement : sauvegarde en fermant l'onglet du navigateur,
absence de saccade pendant la sauvegarde régulière.

## Monde 2 : zones — 0.0.5.1
Note de lecture historique : les mentions « 16 possible », « 25 cm possible plus tard »
et « 16 × 16 × 16 points » de l'annonce initiale ci-dessous ne sont pas le plan courant.
Le plan confirmé ci-dessus les remplace : zones de 8 m, sous-cellules de 50 cm,
16 cellules par axe (17 sommets avec les bords). L'annonce ancienne est conservée.

- **Zones de 8 m × 8 m × 8 m**, empilées en hauteur (constante ZONE_SIZE dans
  scripts/world_zones.gd ; 16 possible). Choix : 8 = 2 × 2 × 2, et à
  l'étape 3, 1 m = 8 parties de 50 cm (grille de 16 × 16 × 16 points par
  zone, DENSITY_STEP ; 25 cm possible plus tard).
- **Affichage fusionné** par section de 8 m (une seule forme par section,
  faces cachées retirées) : un bloc posé ou cassé ne recalcule que sa section,
  et la voisine s'il est au bord.
- **Chargement autour du joueur**, les zones proches d'abord, travail étalé
  (3 ms au plus par image, sans thread, compatible Web) ; zones lointaines
  déchargées (enregistrées avant si modifiées). **Paramètres → Vidéo →
  Distance de chargement** : 1 à 8 zones (4 par défaut).
- **Sauvegarde** : un fichier compressé par zone modifiée
  (zones/zone_X_Y_Z.bin, format 2, type « blocs ») ; aucun fichier pour une
  zone jamais touchée ou revenue au terrain de la graine.
- **Migration** : le fichier de l'étape 1 (zones/modifications.json) est
  réparti en zones, puis gardé sous le nom modifications-etape1.json.
- Terrain inchangé : même graine, même monde.
- **F3 (Informations du monde)** affiche en direct les zones chargées, le temps
  de chargement d'une zone, de recalcul et les images/s.

Mesures sur PC (RTX 4070 portable, Forward+) : chargement d'une zone 0,1 ms ;
recalcul après une modification 0,8 ms ; image la plus chargée pendant un
déplacement 3 ms ; 159 images/s ; ouverture du monde entier (distance 8) 0,5 s.
Web (itch.io) : pas mesuré par Claude (page privée). À mesurer avec F3 :
si les images/s sont trop basses, baisser la Distance de chargement.

Tests : zones (découpage, chargement/déchargement étalé, sauvegarde par zone,
migration étape 1, même monde pour une même graine, recalcul limité),
world_save mis à jour ; tous les tests réussis.
À tester manuellement : aspect des blocs fusionnés, fluidité en marchant
loin, mesures F3 dans le navigateur.
