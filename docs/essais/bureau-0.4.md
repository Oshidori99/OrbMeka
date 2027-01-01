# OrbMeka Bureau 0.4 : ce qui a été essayé

Pour tout ce qui n'a pas changé depuis la 0.3 : [bureau-0.3.md](bureau-0.3.md). Ici, seulement la 0.4 : trier, filtrer et les colonnes (#500), et ce qui était écrit depuis les versions du jeu 0.1.4 et 0.1.4.1
(Poubelle #521, #524 ; « Réparer » #525, #526). Publiée le 01.01.2027 (tag « bureau-0.4 »).

## Sûr

| Sujet | Fichiers | Essais |
|---|---|---|
| Trier, filtrer, colonnes | list_sort, list_bar, list_columns, scripts/menus/version_ranges | tri_bureau 47 (des exemples, sur n'importe quel système) |
| Les trois pages avec elles | launcher_instances, storage_page, trash_page | sur Windows : instances 225, launcher_dossiers 132, stockage_supprimer 103 |
| Poubelle, « Réparer », écrans du bureau | trash_bin, repair, desk… | 24 essais sur Windows, avant la date de création (qui ne les touche pas) |
| Tout le projet | | tous les tests GitHub, avec la date de création |
| Retour à la 0.1, la 0.2 et la 0.3, puis de nouveau la 0.4 | partie 8 du banc, vrais programmes | 15 sur 15 (un essai corrigé, puis refait) : mondes, copies, raccourcis et réglages intacts |
| Anciens mondes à la Poubelle | partie 9 | 25 sur 25, dont `bureau-connait` : le bureau 0.3 remet à l'octet près un monde jeté par la 0.4 |
| Jeu 0.1.4.1 devant le bureau 0.3 | parties 11 et 13 | 2 sur 2 et 3 sur 3 ; pas refait devant la 0.4 |

Banc : avec `ESSAIS_ENSEMBLE=1`, la partie 8 attend pour toujours (un bureau et le jeu qu'il lance, ouverts ensemble) : 2 au moins. Partie 8 : 18 minutes à 2.

## Jamais essayé

- Une vraie souris et un vrai clavier sur les panneaux « Trier » et « Filtrer » : les essais appuient par le code.
- Des centaines d'instances à la fois.

## Limites connues, gardées exprès

- « Dernière partie » d'une instance est la date de ses mondes : une instance jouée sans rien changer à un monde garde l'ancienne date ; les anciennes versions du jeu restent toujours en haut.
- Date de création inconnue (anciennes versions du jeu, fiche abîmée) : à la fin du tri dans les deux sens, et cachée par un filtre sur la création.
- L'instance où l'on est prend souvent toute la ligne : « Tu es ici » lui demande de la place.
