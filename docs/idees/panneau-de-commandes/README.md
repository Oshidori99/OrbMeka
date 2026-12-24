# Panneau de commandes (#199) : l'arbre complet

Idées rassemblées le 24.12.2026, après lecture du code. Fait : heure et jour, Ouvrir › Menus et Sons (0.1.2.3) ; la base, durée d'une
journée, heure figée, dangers, invincible, temps pour creuser, couper et fabriquer (0.1.2.4) ; temps de chaque outil, récolter, manger, feu et torches,
usure (0.1.2.5). Le reste est à choisir avec l'utilisateur. Détail de chaque réglage (bornes, valeur d'origine, code, difficulté) :
[attributs-du-monde.md](attributs-du-monde.md) · [reglages-du-joueur.md](reglages-du-joueur.md) · [ouvrir.md](ouvrir.md) · [autres-dossiers.md](autres-dossiers.md).
Les lignes de code citées datent du 24.12 : se fier aux noms.

## L'arbre (8 premiers dossiers, chaque sujet à une seule place)
1. **Retrouver** : Chercher, Mes favoris, Derniers utilisés, Ce que j'ai changé (tout remettre d'origine).
2. **Attributs du monde** : Temps, Règles du monde, Nature, Terrain et eau, Ciel et lumière, Feux et torches, Sons du monde.
3. **Réglages du joueur** : Pouvoirs, Se déplacer, Vie et dégâts, Creuser et poser, Bois, Récolter, Fabriquer, Outils et usure, Allumer et cuire,
   Porter, Combattre et lancer.
4. **Animaux** : Faire apparaître, Les trouver, Celui que je vise, Ceux qui sont près, Ceux que j'ai posés, Règles.
5. **Objets** : Se donner (kits, catalogue), Réparer, Vider, Au sol.
6. **Aller à** : Mes repères, Point de départ, Lieux du monde, Un point précis, Revenir.
7. **Essais et mesures** : Belle image, Cacher et montrer, Effets, Mesures.
8. **Ouvrir** : Menus, Carnet de route, Fabrication, Ce que je vise ou tiens, Paramètres, Aide et info, Sons, Musiques, Voix.

Un sujet cité dans deux fichiers : sa place est dans autres-dossiers.md, partie 7.

## Ordre conseillé (1 et 2 faits, 0.1.2.4 et 0.1.2.5)
**La suite (3 à 6) est reportée, sans doute à la 0.2** (choix de l'utilisateur, 24.12).
1. **La base, seule** : une forme de ligne commune (clé, nom, image, bornes, valeur d'origine, lire, écrire), une page qui la dessine, et les valeurs
   gardées par monde, seulement si elles changent. Sans elle : ni recherche, ni favoris, ni « ce que j'ai changé ». Avec #431 (copie d'un monde incomplète).
2. **Le plus utile** : creuser, bois et fabrication (#274, durées), invincible, chutes ; durée d'une journée, heure figée, dégâts par cause.
3. **Aller à** et **Objets**.
4. **Animaux**.
5. **Retrouver**, avant que « Réglages du joueur » soit plein.
6. **Ouvrir** au complet, puis **Essais et mesures**.

## Choix de l'utilisateur (24.12) : oui aux cinq conseils
1. Huit premiers dossiers au plus ? Conseil : oui.
2. En Créatif sans mode développeur, tout est réglable ? Conseil : oui, la même règle partout.
3. Un monde réglé en Créatif puis passé en Survie ? Conseil : les réglages s'endorment, et reviennent en Créatif ou en mode développeur.
   **Changé le même jour** (choix de l'utilisateur, 0.1.2.4) : un monde passé une seule fois en Créatif garde ses réglages actifs, même en Survie ; ses
   statistiques le disent pour toujours, et le jeu prévient avant le premier passage. Vaut aussi pour les pouvoirs (point 5).
4. Réglages gardés par monde ? Conseil : oui, avec un bouton pour les copier vers un autre monde.
5. Pouvoirs (invincible, voler en Survie) ? Conseil : oui, en Survie seulement avec le mode développeur.

Les autres questions, plus petites, sont à la fin de chaque fichier.
