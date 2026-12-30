# OrbMeka™ — prototype 0.1.4

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.1.3](anciennes-versions/0.1.3.md) · [0.1.2](anciennes-versions/0.1.2.md) · [0.1.1](anciennes-versions/0.1.1.md) · [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.1.4 — Sauvegarder quand tu veux, et mettre à jour un monde
(section écrite à la fin du code)

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/start.tscn). En jeu exporté : OrbMeka.exe. L'écran de départ, ou bureau : **Instances** (Windows), **Launcher**, **Jouer** (l'accueil du jeu), **Rapport de plantage**, **Poubelle** (Windows).
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Aide et info**,
   **Historique des versions**, **Aller au launcher**.
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le dupliquer, le supprimer (confirmation demandée ; dans une instance, il va à la Poubelle), et en faire
   des **copies de sécurité**. À droite de son nom : la version du jeu qui l'a ouvert (vert : celle-ci, bleu : plus ancienne, ▲ : plus récente).
   Dans une instance en 0.1.3.4 ou plus : de vrais dossiers, avec leur chemin en haut, à la place des trois onglets.
   Un monde d'une génération plus ancienne : **Mettre à jour ce monde** (0.1.4) en crée un nouveau, avec son inventaire, son carnet et sa fiche des animaux ; l'ancien ne change pas.
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) : Sauvegarder, Sauvegarder et quitter, Quitter sans sauvegarder ; **F1** quitte aussi la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde automatique : pause, fermeture (navigateur compris) et toutes les minutes ; Paramètres → Paramètres généraux
change ce temps (1 à 60 min), l'enlève du menu Échap ou l'éteint. « Quitter sans sauvegarder » revient à une sauvegarde de la partie : celle de l'ouverture ou une des 5 dernières (scripts/world/session_saves.gd).
Un nom : 48 caractères au plus, jamais deux fois le même (dans une instance, l'explorateur de Windows peut en faire deux, dans deux dossiers). Un fichier illisible est gardé, jamais remplacé par du vide.
Les mondes d'une ancienne génération vont dans « Versions sécurisées » : ils s'ouvrent toujours et ne changent jamais.
Copies de sécurité : dans le dossier du monde, copies/<date> <heure> - version <X.Y.Z>/ (scripts/world/world_copies.gd).
Dans une instance (0.1.3.4 ou plus) : de vrais dossiers dans mondes/, autant qu'on veut, et les copies à part, dans copie-des-mondes/<monde>/ (mondes-copies/ en 0.1.3.4 et 0.1.3.5).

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
