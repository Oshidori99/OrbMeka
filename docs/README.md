# OrbMeka™ — prototype 0.1.1.3

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.1.1.3 — Clavier vérifié et monde de test
Fin de la série 0.1.1. Demandes de l'utilisateur. Les mondes ne changent pas.
- **Clavier reconnu** (#139) : QWERTZ, QWERTY ou AZERTY, sur PC et sur le Web, automatique ou choisi à la main ; « Adapter mes touches » ne bouge
  jamais une touche choisie par le joueur.
- **Problème clavier** (#286, Paramètres → Aide et info) : clavier de l'ordinateur et clavier du jeu, touche reçue en direct sur un clavier
  dessiné ; sur le Web, la liste des navigateurs essayés.
- **Détecter les problèmes** (#287) : test guidé, liste verte, orange ou rouge avec quoi faire, « Copier le rapport » ; rien n'est envoyé.
- **Tester le clavier et monde de test** (#288) : case d'Aide et info ; quelques touches (« Passer » possible), puis le monde de test.
- **Accueil** (#423) : « Aide et info » à la place d'« Informations » : les mêmes cases que dans Paramètres, avec « Informations du jeu » (tout
  ce que disait l'ancienne page).
- **Monde de test** (#289) : 64 × 64 m, un exemple de chaque arbre, plante, rocher, matière du sol et animal, étang, colline et grotte ; un mur
  invisible que rien ne passe ; tout neuf à chaque entrée, rien n'est enregistré.
- **Mini-carte** : elle s'arrête au bord du monde.
- **Tests réussis** : 46 choisis en local (menus, clavier, commandes, pause, monde de test, arbres, animaux, terrain, sauvegarde…) ; captures
  regardées en rendu PC et Web ; version Web essayée dans Edge, et dans Brave à l'intérieur d'une autre page.
- **À tester** : accueil → Aide et info → « Informations du jeu », puis « Tester le clavier et monde de test » ; dans le monde de test, courir, nager et voler contre le mur, y lancer l'épieu, descendre
  dans la grotte au pied de la colline ; Paramètres → Aide et info → « Problème clavier » et « Détecter les problèmes » → « Copier le rapport » ; sur le
  Web, tenir Z puis cliquer hors du jeu (le personnage doit s'arrêter), dans Brave et surtout dans **Dia, Firefox et Safari** (pas encore essayés).

## 0.1.1.2 — Aide et info, pause au choix, notes de version claires
Demandes de l'utilisateur. Les mondes ne changent pas. Version d'essai : sur `dev` seulement, sans Release (elle n'est pas dans le launcher).
- **Aide et info** (#285) : nouvel onglet des Paramètres, à la place de « Licences » ; la page Licences est dedans, entière. Les outils du
  clavier iront au même endroit en 0.1.1.3.
- **Pause** (#415) : interrupteur « Le jeu continue pendant la pause » dans le menu Échap. Désactivé (par défaut) : le monde s'arrête, aucun dégât. Activé : le
  monde continue derrière le menu, visible et sans flou ; en Survie, on peut être blessé.
- **À bout de forces** : deux boutons de plus, « Revenir à l'accueil » et « Quitter le jeu » (pas sur le Web) ; le monde est enregistré.
- **Notes de version** (#419) : un titre court, puis un point par nouveauté, dès la 0.1.1.1 ; les versions d'avant gardent leur texte.
- **Launcher** (#419) : titres courts, et un « i » qui ouvre tout ce qu'une version a changé (avec les versions non publiées entre deux).
- **Carnet de route** (#418) : la case « Tailler » (avant : « Pierre et bois ») ; trait vers Gourdin tout droit et gris, derrière « Sac en
  filet » ; le trait Cordelette → Sac en filet est continu.
- **Tests réussis** : 41 en local (menus, pause, launcher, carnet, inventaire, licences, mort…) ; captures regardées en rendu PC et Web.
- **À tester** (dans Godot, F5) : Échap → « Le jeu continue pendant la pause », près d'un rat démon en Survie ; un clic à côté du menu ne doit
  rien faire dans le jeu ; à bout de forces : « Revenir à l'accueil », puis rouvrir le monde ; Paramètres → Aide et info → Licences ; O + C →
  Fabrication ; Launcher : le « i » de la 0.1.1.1 et d'une ancienne version.

## 0.1.1.1 — Accueil 0.1, touches simplifiées et carnet en onglets
Début de la série 0.1.1 — Paramètres 3 : Aide et clavier. Demandes de l'utilisateur. Les mondes ne changent pas.
- **Raccourcis** (#369) : **I** : inventaire (avant : O + I) ; **F** : fabrication (avant : O + F) ; **Alt + B** : menu des actions (avant :
  B + T ; T y change toujours de ligne). Les anciens défauts sont changés une seule fois ; une touche déjà choisie par le joueur reste la sienne.
  R tenu, puis I : seulement la poignée, l'inventaire ne s'ouvre pas.
- **Souris** (#139, le reste en 0.1.1.3) : les deux boutons du pouce peuvent être choisis dans Paramètres → Contrôles ; aucun n'est réglé
  d'avance.
- **Carnet de route** (#272) : quatre onglets : Fabrication (d'abord), Commandes, Récupérer, Animaux. Chaque arbre se lit de gauche à droite,
  les à-côtés juste sous leur case (Cordelette, Détresser, Pelote et Balle sous Ficelle) ; textes presque deux fois plus courts.
- **Fabrication** : la balle de fibres est un choix de « Tresser », avec la ficelle (avant : « Assembler »).
- **Refaire le lien** : une seule fois par outil (avant : sans limite) ; un outil défait puis remonté garde son usure (avant : il
  redevenait neuf). Les outils d'avant cette version ont encore droit à une fois.
- **Page Animaux** (#325) : une carte par espèce ; en Survie, une ombre avec « ? » tant qu'on ne l'a pas rencontrée ; en Créatif, toutes.
  Souvenirs par espèce et par monde : repas donnés (quoi, combien), caresses, balles lancées, parties de pelote, coups, pire et meilleure
  confiance, première rencontre. Balles, pelote, détail des repas et confiance comptent à partir de cette version.
- **Accueil** (#417) : un « 0.1 » discret dans le décor derrière le menu, avec une frise d'images des séries. Nekoshi et l'écureuil courent
  devant (avant : sous le bord de l'écran) ; la caméra tourne moins la tête. En grand texte, le menu couvre la frise ; en 4:3, une butte cache
  le bas du nombre.
- **Tests réussis** : 45 en local (accueil, carnet, touches, inventaire, fabrication, outils, animaux, menus, sauvegarde…) ; tous sur GitHub.
- **À tester** : I, F et Alt + B en jeu ; R tenu puis I (la poignée) ; un bouton du pouce de la souris dans Paramètres → Contrôles ;
  O + C : les quatre onglets, puis Animaux après avoir nourri, caressé ou joué avec un animal ; F → Tresser → Balle de fibres ; F → Refaire le lien deux fois sur la même hache (refusé la 2e) ; l'accueil,
  sur PC et sur le Web.

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/main.tscn). En jeu exporté : OrbMeka.exe, ou le launcher.
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Informations**,
   **Historique des versions**, **Launcher** (Windows).
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le copier, le supprimer (confirmation demandée).
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) ; **F1** ou « Retour aux mondes » quitte la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde : pause, retour aux mondes, fermeture (navigateur compris) et toutes les 45 s.
Un nom : 48 caractères au plus, jamais deux fois le même. Un fichier illisible est gardé, jamais remplacé par du vide.
Les mondes d'une ancienne génération vont dans « Versions sécurisées » : ils s'ouvrent toujours et ne changent jamais.

## Mode du monde
- **Survie** ou **Créatif** : choisi à la création, on peut en changer dans la pause.
- **Options du monde** : « Par défaut », ou « Mode développeur » (les réglages de Paramètres → Attributs s'appliquent). Une fois
  utilisé, la mention reste dans Informations du monde (F3).

## Terrain
Monde de 96 × 96 zones de 8 m (768 m de côté), fait à partir de la graine : même graine, même monde. Terrain lisse, creusé et posé par
morceaux de 50 cm (1/8 de bloc). Sous-sol : 5 m de terre, 20 m de pierre, 20 m de pierre sombre, puis la Roche-mère incassable.
Génération actuelle : 35 (détail : scripts/terrain/world_generation.gd).

## Commandes en partie
Toutes se changent dans Paramètres → Contrôles ; l'aide complète est dans le jeu : **Carnet de route (O + C)**.
- **Bouger** : Z Q S D ; Espace : sauter ; Ctrl : courir (Maj sur le Web) ; Y : se baisser ; Espace deux fois : voler (Créatif).
- **Agir** : clic gauche : creuser, casser, couper, frapper ; clic droit : poser, manger, utiliser ; Alt + B : menu des actions ;
  B + molette : taille du geste ; R : ramasser (maintenu : récolter) ; R + I : prendre une poignée de terre, de sable… ; J : jeter.
- **Ouvrir** : I : inventaire ; F : fabrication ; O + D : détecteur ; O + A : fiche de l'animal visé ; O + C : carnet ;
  O + M : carte ; M + R : point de repère ; O + V : sac posé au sol.
- **Autres** : molette ou 1 à 0 : barre d'objets ; F1 : mondes ; F2 : changer de vue ; F3 : informations du monde ;
  H : retour au départ (Créatif ; en Survie : l'orbe de retour).

## Organisation
- scenes/main.tscn / scripts/menus/app.gd : accueil, navigation, liste, création, retour de partie.
- scripts/world/world_catalog.gd : liste des mondes (worlds.json) ; scripts/world/world_store.gd : dossier de chaque monde.
- scenes/world.tscn / scripts/world/ : scène de jeu, en huit parties (détail : ORGANISATION.txt).
- scripts/terrain/terrain_generator.gd : profils et cellules déterministes, séparés de l'affichage.
- scripts/player/player.gd : caméra, déplacements, collisions et commandes.
- scripts/player/action_timing.gd : délais de casse/pose et tolérances de saut.
- tests/ : tests sans fenêtre, sans injection d'entrée système.

Les objets 3D sont construits au lancement : world.tscn semble vide dans l'éditeur.
Pour le parcours complet, F5 lance scenes/main.tscn.
