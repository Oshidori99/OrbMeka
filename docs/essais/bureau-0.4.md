# OrbMeka Bureau 0.4 : ce qui a été essayé

Pour tout ce qui n'a pas changé depuis la 0.3 : [bureau-0.3.md](bureau-0.3.md). Ici, seulement la 0.4 : trier, filtrer et les colonnes (#500), et ce qui était écrit depuis les versions du jeu 0.1.4 et 0.1.4.1
(Poubelle #521, #524 ; « Réparer » #525, #526). Pas encore publiée.

## Sûr

| Sujet | Fichiers | Essais |
|---|---|---|
| Trier, filtrer, colonnes | list_sort, list_bar, list_columns, scripts/menus/version_ranges | tri_bureau 47 (des exemples, sur n'importe quel système) |
| Les trois pages avec elles | launcher_instances, storage_page, trash_page | instances 168 et ecran_depart 75, sous Linux |

## À faire avant de publier, sur Windows

- Premier passage sur Windows (26 essais) : 24 réussis. Corrigés depuis, à refaire : stockage_supprimer (erreur avec les mondes des « Anciennes versions du jeu ») et launcher_dossiers (le test attendait le texte entier).
- Le banc : parties 8 (retour à la 0.1, la 0.2 et la 0.3, puis de nouveau la 0.4), 9, 11 et 13, avec le programme fabriqué.

## Jamais essayé

- Une vraie souris et un vrai clavier sur les panneaux « Trier » et « Filtrer » : les essais appuient par le code.
- Des centaines d'instances à la fois.

## Limites connues, gardées exprès

- « Dernière partie » d'une instance est la date de ses mondes : une instance jouée sans rien changer à un monde garde l'ancienne date ; les anciennes versions du jeu restent toujours en haut.
- Date de création inconnue (anciennes versions du jeu, fiche abîmée) : à la fin du tri dans les deux sens, et cachée par un filtre sur la création.
- L'instance où l'on est prend souvent toute la ligne : « Tu es ici » lui demande de la place.
