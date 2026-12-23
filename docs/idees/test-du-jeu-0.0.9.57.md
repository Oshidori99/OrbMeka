# Test du jeu — 0.0.9.57 (23.12.2026)

Demandé par l'utilisateur : d'abord la liste seule, puis « tu peux corriger tout ça ».

**Corrigé en 0.0.9.58** : 1 à 6, 8, 12 à 24, 26 à 28, et 25 (herbe, feuilles et sac cassé nourrissent un peu le feu).
- 6 : l'arbre tombe toujours vers le joueur (choix de l'utilisateur) ; on le voit partir (éclats, feuilles), sans message.
- 8 : la tête peut encore tomber si tout est plein ; c'est redit en fermant la fabrication.
- 18 et 19 : les textes disent maintenant la vérité ; les règles n'ont pas changé.

**Pas changé, choix de l'utilisateur à faire** : 7 (crevasses près du départ), 9 (première hache très rapide), 11 (gourdin et épieu
aux mêmes dégâts). 10 : rien à changer.

**Pour la 0.1.4** : coup de hache donné de côté, avec sa nouvelle animation, et arbre qui tombe du côté de l'entaille (#411).

## Deuxième test (25 minutes de plus, mêmes mondes)

Trouvé et corrigé en 0.0.9.58 :

29. **Un feu de camp allumé, pris avec R, ne brûlait plus en main** : un feu éternel à transporter. Maintenant il s'éteint quand on le
    prend ; sa réserve de bois est gardée.
30. **Au-delà de 3 000 objets posés, le plus ancien disparaissait**, même un sac plein ou un feu (cinq ou six puits de 25 m en Créatif
    suffisent). Maintenant les débris de pierre partent d'abord, ce que le joueur a fabriqué en dernier.
31. **Quitter pendant qu'un animal battu s'éteint le ressuscitait**, et sa viande était perdue.
32. **Œuf jeté là où l'animal ne peut pas vivre** : l'écran disait « jeté au sol » alors qu'il était revenu en main.
33. **Sac en filet plein** : 22 g de trop pour le prendre à deux mains, et repris au sol il affichait « 72 g ». Le carnet disait à la fois
    « s'enlève vide » et « s'enlève même plein ».
34. Une erreur sans effet dans le journal, en creusant sous un rocher.

**Rats et arbres (1)** : la première correction ne suffisait pas (3 combats sur 10 avaient encore un rat coincé). Refaite : le rat
regarde d'abord où le tronc ne le touche pas, et change de côté s'il n'y arrive pas. 24 combats rejoués dans 12 mondes : 23 finissent en
7 à 14 s, vie restante 67 à 100.

Reste, sans gravité :

- Le 24e combat (monde 21) : des rats en bas d'une marche de roche de 1 m n'arrivent pas à la monter. Le joueur ne perd rien ; c'était
  déjà ainsi.
- Une coupe sur 410 a donné un morceau vide (monde 62, arbre déjà couché) : à revoir si ça se voit en jeu.
- 97 points de vie perdus une seule fois contre des sphères : pas reproduit, cause inconnue.

Choix de l'utilisateur (23.12) : 7, 9 et 11 restent ainsi ; 35, 36 et 37 sont changés en 0.0.9.59.

35. **Le feu ne fait pas peur aux rats** : avec ou sans feu, même résultat à la seconde près. À décider : les éloigner un peu ?
36. **Debout dans un feu allumé : aucun dégât.**
37. **Sphères faciles au gourdin** : 17 familles sur 20 battues en moins de 25 s, 19 sans perdre un point de vie (2 coups suffisent ;
    le robot vise mieux qu'un joueur).

Point 7 (crevasses), précisé : elles descendent en pente depuis leur bout étroit, et cette pente se remonte à pied (fond à −11,6 m :
remonté en 32 s ; fond à −44,8 m : remonté jusqu'à −12,4 m, sortie pas prouvée). Les objets perdus au fond sont donc récupérables.

Chiffres utiles : premier feu en 48 s (robot qui connaît la recette) ; un feu neuf dure 2 minutes réelles, une branche ajoute 1 min 53,
du charbon 4 min ; torche forte : 5 minutes ; piranhas : mort en 18 s si on reste immobile dans leur lac, aucune morsure sur la rive.

## La liste d'origine

Du plus grave au moins grave dans chaque partie :

**Comment** : des robots ont joué dans une copie du jeu, sans fenêtre, pendant une demi-heure.
- Au hasard : environ 1 900 actions sur 10 mondes (marcher, creuser, poser, jeter, fabriquer, frapper, changer de mode…),
  et plus de 50 fois « sauvegarder, quitter, rouvrir ».
- Débuts en Survie jusqu'à la hache (3 mondes), 6 arbres abattus, 24 combats contre des familles de rats.
- Textes et objets comparés au code.

**Ce qui va bien** : aucun plantage, aucune erreur, aucun objet perdu ou abîmé en rouvrant un monde.

## Bugs

1. **Un rat reste bloqué derrière un arbre.** S'il y a un tronc entre lui et le joueur, il pousse contre le tronc sans le
   contourner : même endroit pendant plus de 2 minutes. Derrière un arbre, on ne risque plus rien, et le combat ne finit pas.
   Vu dans 7 combats sur 24 (tronc confirmé dans 3 ; un rat trop loin pour nous voir dans 1).
   Où : `scripts/animals/animals.gd:1386` (le chemin ne regarde pas les troncs).
2. **La hache s'use même quand la coupe est refusée.** Message « Trop près d'une coupe ou du bout pour couper là », rien
   n'est coupé, mais la hache perd des coups : 158 sur 197 en 45 secondes, en gardant le clic au même endroit.
   Où : `scripts/world/world_trees.gd:427` (l'usure est comptée avant de savoir si la coupe est possible).
3. **« Trop encombrant » alors que les mains sont juste occupées.** Avec un objet dans chaque main, R sur un bâton répond
   « Trop encombrant (0,83 L) : 1,5 L par main… ». Le bâton tiendrait dans une main vide : il faudrait dire « Mains
   occupées ». Où : `scripts/items/inventory.gd:1505` (`add_to_selected`).
4. **Un bâton de 4 à 4,5 cm est refusé pour l'épieu**, alors que l'écran dit « 2 à 4,5 cm ». Dès 4 cm, le jeu l'appelle
   « bûche ». Où : `scripts/world/world.gd:540` et `scripts/items/crafting_rules.gd:488`.
5. **Rouvrir un monde quitté en plein vol (Créatif) : on tombe.** Le vol n'est pas enregistré. Sans danger. Déduit de la
   sauvegarde et des positions, pas essayé à la main.

## Trop difficile ou surprenant

6. **L'arbre tombe toujours sur celui qui le coupe** : 6 fois sur 6, de −71 à −80 points de vie sur 100. C'était voulu (il
   faut se décaler), mais rien ne prévient avant : ni message, ni carnet.
   Idée : un conseil au premier arbre, ou des dégâts plus faibles la première fois.
7. **Crevasses mortelles près du départ.** Sur 8 mondes, la plus proche est entre 15 et 105 m du départ, et le fond est à
   39 à 45 m de profondeur : la chute tue. Un robot (qui ne regarde pas où il va) y est mort en moins de 2 minutes. Les objets restent
   au fond ; je n'ai pas essayé d'aller les rechercher.
8. **La tête de hache tombe par terre pendant la fabrication** (3 fois sur 3). En choisissant l'éclat pour fendre le
   manche, ce qu'on tient n'a plus de place et tombe. Le message existe, mais « Carnet de route : Fendre ✓ » le remplace
   aussitôt : on peut croire que la tête a disparu.

## Peut-être trop facile

9. **La première hache est très rapide** : 30, 33 et 44 secondes de jeu sur 3 mondes, pour un robot qui connaît la recette.
   Cailloux, fibres et bâtons sont tous près du départ. Un vrai joueur mettra plus longtemps, mais il n'a rien à chercher.
10. **Rats à mains nues** : on gagne en Facile et en Moyen contre 5 à 7 rats. Vie restante sur 100, un seul combat par case :

    | | mains | gourdin | épieu | épieu durci |
    |---|---|---|---|---|
    | Facile, joueur précis | 78 | 85 | 92 | 93 |
    | Moyen, joueur précis | 65 | 78 | 90 | 92 |
    | Moyen, joueur maladroit | 24 | 60 | — | — |
    | Difficile, joueur précis | 64, ou mort en 23 s | 75 | 74 | — |

    À mon avis, l'équilibre est bon, sans changement nécessaire (— : combat bloqué par le point 1, ou rats jamais atteints).
11. **Épieu et gourdin font les mêmes dégâts** (10). Le gourdin a mis plus longtemps à gagner. Son seul avantage : il ne
    s'use jamais.

## Pas cohérent : textes faux

12. **Le carnet dit que les armes ne font « pas encore de dégâts »** (épieu et gourdin). En vrai : mains 5, épieu et
    gourdin 10, épieu durci 15. Il ne dit pas non plus que durcir l'épieu le rend plus fort. `scripts/items/carnet.gd:132` et `:137`
13. **L'orbe de retour n'est expliquée nulle part** : on la reçoit au départ, son image est dans le carnet, mais aucun texte
    ne dit à quoi elle sert ni comment (clic droit maintenu).
14. **« Coupée, elle repousse après 10 minutes »** : vrai seulement pour les plantes replantées par le joueur, jamais pour
    les plantes sauvages. `carnet.gd:48`
15. **« Espace deux fois : voler »** dans la première case du carnet, sans dire « Créatif seulement ». En Survie, rien ne se
    passe. `carnet.gd:24`
16. **Sac en filet : « 4 pour les mailles »** dans O + F, alors qu'il en faut 3. `scripts/items/crafting_rules.gd:719`
17. **Poids du sac** : « environ 3 kg » dans la case Inventaire, « environ 4,3 kg » dans la case Sac.
18. **La fiche du manche donne des notes sans effet** : « excellent » ou « moyen » selon le bois, la longueur et
    l'épaisseur, mais la hache est la même. Et un manche en bois mort, moins solide, y est dit « excellent ».
    `scripts/items/inventory.gd:1902`
19. **Archet : « branche souple »**, mais la souplesse n'est jamais vérifiée.
20. **Attributs → Courir : « R par défaut »**, alors que c'est Ctrl. `scripts/menus/app_base.gd:77`
21. **Page Informations** : elle annonce la génération 35, mais sa liste s'arrête à la 28.
    `scripts/menus/version_news.gd:48`
22. **Fautes d'accord** : « Terre jeté au sol », « Pierre jeté au sol ». `scripts/world/world_items.gd:541`

## Pas cohérent : ce qui manque

23. **Pas dans le carnet** : la grande carte (O + M), les points de repère (M + R), le changement de vue (F4), la sphère qui
    attaque si on la frappe, et où trouver du charbon.
24. **Détails des objets** : la nourriture ne dit pas la vie rendue, les armes ne disent pas leurs dégâts.
25. **Objets sans usage** : herbe arrachée, feuilles, sac cassé. L'herbe pourrait servir à allumer le feu.
26. **Pas dans le Créatif** : charbon, éclat de calcaire, éclat de pierre sombre, herbe arrachée, feuilles, hache et pioche
    à ficeler, sac cassé.

## Guides du dépôt (pas dans le jeu)

27. **README.md** est resté à la 0.0.8.19 : ni feu, ni armes, ni animaux.
28. **docs/README.md**, de « Lancer et choisir un monde » à « Limites », décrit un très vieux jeu (1 200 blocs, R pour
    courir, F2 « Comment jouer »…). `CLAUDE.md` dit aussi génération 34 au lieu de 35.

## Pas testé

Le premier feu, la cuisson, la première nuit, les piranhas, le Web, les sons, l'aspect à l'écran et la souris. Un robot ne
peut pas dire si le jeu est amusant, et il vise mieux qu'un joueur.
