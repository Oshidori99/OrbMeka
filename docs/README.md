# OrbMeka™ — prototype 0.1.3.10

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.1.2](anciennes-versions/0.1.2.md) · [0.1.1](anciennes-versions/0.1.1.md) · [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## OrbMeka Bureau 0.3, tout seul (sans nouvelle version du jeu)
Demandes de l'utilisateur (#492, #491, #271, #485, #490, #495, #496, #451, #499, #501, #502, #503). Publié le 29.12.2026, sans nouvelle version du jeu (son choix, 28.12) : ce qui est codé côté jeu (raccourcis dans « Mes mondes », apparence « Automatique ») viendra avec
la prochaine. Aucun fichier du joueur ne change de place ; les numéros d'organisation restent les mêmes. Notes : BUREAU-HISTORIQUE.txt ; détail technique : ORGANISATION.txt, « OrbMeka Bureau 0.3 ».
- **Essais déjà faits, et ce qui ne l'a jamais été** : essais/bureau-0.3.md, à lire avant de relire ou d'essayer OrbMeka Bureau, pour ne rien refaire pour rien. Sa vitesse, mesures et pistes écartées : essais/bureau-0.3-optimisation.md.
- **Contreparties** : les bureaux 0.1 et 0.2 ne savent pas reprendre un monde des « Anciennes versions du jeu » mis à la Poubelle avec la 0.3. Un code protège dans OrbMeka, pas dans Windows. Mémoire (#493) : rien changé, son choix.
- **Limites** : les OrbMeka-Bureau.exe 0.1 et 0.2 déjà téléchargés posent encore leur question. Une ancienne version du jeu lancée à l'instant exact où sa liste de mondes s'enregistre peut la croire vide : les mondes restent, « Réparer »
  remet les lignes. Changer avec un bureau 0.1 ou 0.2 la version d'une instance plus récente que lui peut perdre des valeurs inconnues ; il fait une copie avant.
- **Tests réussis** : 103 tests de ce qui a changé ; le retour aux vraies 0.1 et 0.2 puis à la 0.3 (partie 8) et les mondes des « Anciennes versions du jeu » (partie 9), 0 échec.
- **À tester** : coller un code dans « Joueurs » ; passer Windows de sombre à clair, OrbMeka Bureau ouvert ; « Stockage » sur tes vrais dossiers.
- **Pas vérifié** : un disque vraiment plein, une vraie coupure de courant, le collage d'un code avec un vrai gestionnaire de mots de passe, les raccourcis avec les vrais programmes (avec la prochaine version du jeu).

## 0.1.3.10 — Stockage, rapport de plantage et « Tout voir »
Demandes de l'utilisateur (#458, #483, #313, #484, #446, #447, #443, #487). La génération du terrain et les animaux ne changent pas. Aucun fichier du joueur ne change de place : les numéros de l'organisation des instances
et du bureau restent les mêmes. Détail point par point : HISTORIQUE.txt (le jeu) et BUREAU-HISTORIQUE.txt (OrbMeka Bureau) ; plan de la série : ORGANISATION-0.1.3.md ; détail technique : ORGANISATION.txt.
- **Stockage** (storage.gd, storage_page.gd) : compté dans un fil, sans jamais traverser un lien Windows. Elle ne supprime elle-même que le cache et une sauvegarde choisie ; pour le reste, elle ouvre la page qui a déjà ses protections.
- **« Tout sauvegarder »** (backup.gd, zip_backup.gd) : un zip « … - à garder.zip », que le tri des zips automatiques ne voit pas. Mesuré : 43 % de place en moins qu'un dossier, mais 1,7 fois plus long.
- **Rapport de plantage** : le jeu tient un petit fichier (diagnostic/crash_sign.gd) et l'efface en quittant ; s'il reste, crash_report.gd en fait un rapport.
- **Réglages protégés** : un fichier tenu par un autre programme n'est plus pris pour un fichier absent (user_settings.gd, brush_files.gd) ; rien ne s'écrit avant de l'avoir relu.
- **« Tout voir »** : settings_column.gd. **Sons du bureau** : desk_sounds.gd. **Panneaux d'attention** : version_signs.gd, `LAST_LOT`.
- **Contreparties** : un jeu fermé par le Gestionnaire des tâches donne aussi un rapport. Un réglage changé alors que son fichier est encore occupé en quittant est perdu ; l'ancien reste. La colonne de gauche des Paramètres
  est un peu plus large. OrbMeka Bureau attend la fin du son (0,5 s au plus) avant de se fermer. OrbMeka Bureau 0.1 et les anciens launchers montrent encore un panneau jaune pour cette version du jeu.
- **Limite connue** (déjà là en 0.1.3.9) : OrbMeka Bureau coupé à l'instant exact où il range la note du retour oublie de poser sa question sur les mondes ; ils sont entiers (tests/gardien_test.gd).
- **Revenir à une ancienne version d'OrbMeka Bureau** (demande de l'utilisateur, 27.12), à essayer avant chaque nouvelle version : `py -3.13 tools/exporter_bureau.py`, puis `py -3.13 tools/essais_versions/essais.py --partie 8`
  (bureaux.py). Les vrais programmes 0.1 et 0.2 se passent la place deux fois, sur un bureau de Windows à part : mondes, instances, réglages, Poubelle et sauvegardes pareils, fichier par fichier.
- **Limite** : « Réparer » d'un OrbMeka Bureau plus ancien que la version du jeu d'une instance ne la regarde pas, et n'y touche pas. Vrai pour le 0.1 avec la 0.1.3.10 ; réglé dans OrbMeka Bureau 0.3.
- **Pas vérifié** : une vraie clé USB retirée, un disque endormi, une vraie extinction du PC pendant une partie, la manette dans « Tout voir », un vrai navigateur.
- **Tests réussis** : les 82 essais de ce qui a changé ; trois avaient d'abord échoué : bureau_versions et gardien ont réussi une fois relancés seuls, et launcher_zip, qui attendait un panneau, a été corrigé. Vraies versions du jeu 0.1.3.6 à 0.1.3.9
  face à la 0.1.3.10 (suivre, zip, bureau) : 11 essais, 0 échec. Retour à OrbMeka Bureau 0.1 : 0 échec.
- **À tester** : « Tout voir » avec ta souris ; les sons d'OrbMeka Bureau à l'oreille ; « Stockage » sur tes vrais dossiers.

## 0.1.3.9 — OrbMeka Bureau, un programme à part du jeu
Demandes de l'utilisateur (#237, #476, #452). La génération du terrain et les animaux ne changent pas. Aucun fichier du joueur ne change de place : les numéros de l'organisation des instances et du bureau
restent les mêmes. Détail point par point : HISTORIQUE.txt (le jeu) et BUREAU-HISTORIQUE.txt (OrbMeka Bureau et ses applications) ; plan de la série : ORGANISATION-0.1.3.md ; détail technique : ORGANISATION.txt.
- **Un projet, deux programmes** : le préréglage d'export « Bureau » (option `bureau`, réglages `.bureau` de project.godot, scène scenes/desk.tscn). Il n'emporte que ses fichiers : la liste est écrite par tools/bureau_fichiers.gd, et
  tests/bureau_export_test.gd la vérifie. Un seul .exe, sans DLL, dessiné en gl_compatibility. L'exporter pour un essai : `py -3.13 tools/exporter_bureau.py`.
- **« Suis-je le bureau ? »** : desk.gd (`on`, son numéro `VERSION`, ceux de ses applications `APPS`, et les mots `--gardien`, `--retour`, `--reparer`, `--dossier`, qui ne changent plus jamais).
- **L'écran de départ sert à trois choses** (start_screen.gd) : le Web, comme avant ; OrbMeka Bureau ; et la porte du jeu, qui ne montre que ses questions. L'accueil du jeu qui propose le bureau : game_door.gd et desk_offer.gd.
- **Pendant la partie** : desk_guard.gd, le même programme sans fenêtre. Il ne regarde qu'un fichier par seconde (avant la 0.1.3.4, le jeu n'en a pas : il demande à Windows, de plus en plus rarement) ; à la fin, il remet à leur place les mondes qui n'y sont pas.
- **Fermer** : finish_first.gd (le bureau) et leaving.gd (le jeu) finissent d'abord ce qui est important, fenêtre réduite.
- **Versions d'OrbMeka Bureau** : desk_versions.gd et sa page. Une nouvelle version ne prend la place fixe qu'après s'être ouverte elle-même : celle qui ne s'ouvre pas ne remplace jamais celle qui marche.
- **Raccourcis** (« Réparer OrbMeka », et « OrbMeka Bureau » dans ses paramètres) : shortcut.gd écrit le fichier lui-même, sans autre programme, et seulement après un clic.
- **Contreparties** : le premier téléchargement est celui du bureau, puis le jeu se télécharge dedans. Chaque version d'OrbMeka Bureau gardée sur le PC prend environ 114 Mo, plus autant pour celle de la place fixe. Sans OrbMeka Bureau, un monde mis à la Poubelle ne se reprend pas. Windows dit « Éditeur inconnu » au premier lancement, comme
  pour le jeu. Le gardien prend environ 70 Mo de mémoire pendant la partie (mesuré). Un zip de plus se fait une fois, si le dernier contenait autre chose.
- **Deux programmes sur les mêmes dossiers** : chacun tient l'instance où il travaille ; un seul bureau à la fois, même pendant un changement de version (desk_versions.gd : take_turn). Une version qui s'ouvre a 90 secondes. Un programme abîmé à sa place est réparé en ouvrant le même fichier téléchargé.
- **Vraies anciennes versions du jeu**, avec OrbMeka Bureau sur le PC : `py -3.13 tools/essais_versions/essais.py --partie 7`.
- **Limites** : Windows seulement. Pendant une partie lancée par OrbMeka Bureau, « Réparer » des versions du jeu 0.1.3.6 à 0.1.3.8 croit que le jeu est encore ouvert, et ne répare pas « Anciennes versions du jeu » : attendre la fin de la partie. Le moteur ne sait pas cacher sa fenêtre : elle est réduite. Les versions du jeu jusqu'à la 0.1.3.8 gardent leur bureau à l'intérieur.
- **Pas vérifié** : un vrai antivirus, un disque vraiment plein, une coupure de courant, la mise en veille du PC pendant une partie, une vraie nouvelle version d'OrbMeka Bureau (essayée avec une fausse 0.2), le lien de téléchargement de la page GitHub avant la publication.
- **Tests réussis** : bureau_apart, bureau_ecran, bureau_export, bureau_jouer, bureau_versions, deux_programmes, gardien, jeu_direct et raccourci (nouveaux), et les 69 autres essais du launcher, des instances, de « Réparer », de la Poubelle, des mondes et des menus. Trois relectures
  à froid, dont une pour la vitesse. Banc des vraies anciennes versions (tools/essais_versions, parties 3 à 7), avec la vraie 0.1.3.8. Les deux vrais programmes : le bureau lance le jeu, se ferme, revient à la fin ; 5 mondes pareils, fichier par fichier.
- **À tester** : « Jouer » dans OrbMeka Bureau, puis « Quitter le jeu » : le bureau revient devant ; son icône dans la barre des tâches ; le raccourci « OrbMeka Bureau ».

## 0.1.3.8 — Une sauvegarde de tout, dans un zip, avant une version risquée
Demandes de l'utilisateur (#482, et les petits textes de #237). La génération du terrain et les animaux ne changent pas. Aucun fichier du joueur ne change de place : les numéros du bureau et des
instances restent les mêmes. Détail point par point : HISTORIQUE.txt ; plan de la série : ORGANISATION-0.1.3.md ; détail technique : ORGANISATION.txt.
- **Le zip** : zip_backup.gd. Le même code que « Tout sauvegarder » (backup.gd, `make`, `finish`) copie et relit tout dans un brouillon ; le zip se fait de là, à côté de sa place, puis il est relu en entier
  et comparé ; seulement alors il reçoit son nom. Endroit, nombre à garder, dernier zip et zips faits sur ce PC (les seuls qui s'effacent) : `OrbMeka-bureau/applications/launcher/sauvegardes-zip.json`.
- **Lire et écrire un zip** : zip_files.gd. Écrit pour OrbMeka : dates à la seconde, arrêt possible, plus de 4 Go, noms piégés refusés avant d'écrire quoi que ce soit.
- **Quand** : launcher_page.gd, `_risky` et `_zip_first`, partout où une version du jeu se lance ou où une instance change de version (`_start`, `_copy_and_launch`, `change_version`).
- **« Réparer »** : repair_elsewhere.gd, un zip vaut un dossier (`_open`, `forget`) ; `bring_apart` pose la copie réparée à part. Question : repair_question.gd.
- **Contreparties** : le zip prend un moment (trois passages : copier, compresser, relire) et demande, le temps de se faire, à peu près deux fois la place de tes données. Au premier départ de la 0.1.3.8, OrbMeka demande
  donc où ranger les zips avant d'ouvrir « Mon jeu ». « Déjà sauvegardé » relit tout le dernier zip : plus long sur une clé USB lente. « Réparer » un zip demande, le temps de réparer, deux fois la taille de son contenu.
- **Limites** : Windows seulement. Les 10 zips gardés se règlent dans le fichier ; le bouton viendra avec « Stockage » (#458).
- **Pas vérifié** : une vraie clé USB retirée pendant la copie, un disque du réseau, un vrai antivirus.
- **Tests réussis** : sauvegarde_zip, launcher_zip, reparer_zip et reparer_a_part (nouveaux), et les 43 autres essais du launcher, des instances, de « Réparer », de la Poubelle et des mondes. Deux relectures à froid du code : 22 défauts
  trouvés et corrigés, chacun ou presque avec sa vérification. Banc des vraies anciennes versions (tools/essais_versions) : 92 essais, 0 échec (parties 2 à 6).
- **À tester** : choisir l'endroit des zips dans la fenêtre de Windows, avec une vraie clé USB ; le temps que prend un zip avec de gros mondes ; « Réparer » avec un de ces zips.

## 0.1.3.7 — « Réparer » : un autre dossier, une seule chose, ce qui est mal placé
Demandes de l'utilisateur (#470, #464, #462, #477, #481, #480). La génération du terrain et les animaux ne changent pas. Aucun fichier ne change de place depuis la 0.1.3.6 : les numéros du bureau
et des instances restent les mêmes. Détail point par point : HISTORIQUE.txt ; plan de la série : ORGANISATION-0.1.3.md ; détail technique : ORGANISATION.txt.
- **Règles de rangement** (#464) : file_rules.gd, une liste « ce qui vient des versions X à Y était ici, sa place est maintenant là ». Regarder ne fait que lire ; déplacer passe par le code du départ, jamais une deuxième façon de ranger.
  Une règle de plus à chaque changement d'organisation, avec son essai. Ce qui a été rangé est noté dans `OrbMeka-bureau/applications/reparer/rangements.json` (100 lignes au plus).
- **« Attention »** (#464) : update_page.gd. Seulement si des dossiers du joueur vont changer de place, une fois par version du jeu ; rien ne s'écrit avant sa réponse (instances.gd : `waiting`, `go_on`).
- **« Réparer »** (#481) : trois sortes de lignes, abîmé, mal placé, à mettre à jour (repair.gd, `kind`) ; une ligne, un endroit, ou tout. `needed` ajoute ce qui doit aller avec, pour ne jamais faire une moitié.
- **« Un autre dossier »** (#477) : repair_elsewhere.gd. Lu seulement ; copié dans un brouillon caché, réparé là, puis nommé d'un coup. La version d'origine choisie est une information, la réparation ne s'en sert pas.
- **Une autre version du jeu** (#477) : repair_versions.gd ; refus si un monde y perdrait quelque chose. Question et choix des versions : repair_question.gd.
- **Launcher trop ancien** (#462) : version_signs.gd, `needs` ; un point « (launcher X.Y.Z ou plus) » dans l'historique suffit.
- **Colonnes du launcher** (#480) : launcher_page.gd, `_add_row`.
- **Petits défauts du grand test** (#470) : mondes, Poubelle, sauvegarde complète et instances ; un essai par défaut.
- **Contreparties** : « Tout sauvegarder » attend 2 secondes de plus si quelque chose vient de s'enregistrer. Une grosse sauvegarde remise en place à la main, trop longue à comparer, laisse un double à garder ou à supprimer.
  Une sauvegarde complète ne garde pas les dates des fichiers. Un dossier dont la fiche est abîmée est protégé par prudence, même s'il ne l'était pas.
- **Limites** : Windows seulement. Une vraie 0.1.3.3 ouverte sans launcher dans une instance, pendant qu'on y copie des mondes, peut encore les sortir de sa liste ; ils restent sur le disque, et « Réparer » les y remet.
- **Pas vérifié** : un vrai antivirus, un disque vraiment plein, un très gros dossier, un disque du réseau.
- **Tests réussis** : les 50 fichiers d'essais touchés, et le banc des vraies anciennes versions (de la 0.0.8.115 à la 0.1.3.5 ; nouveau : la vraie 0.1.3.6, dans les deux sens). Un essai de « Mon jeu »
  avait échoué une fois sur un PC très chargé ; jamais revu ensuite (126 répétitions), cause pas trouvée : il dit maintenant quel fichier a changé.
- **À tester** : « Réparer », « Un autre dossier », avec la vraie fenêtre de Windows, sur une copie d'un de tes dossiers.

## 0.1.3.6 — « Mon jeu », la Poubelle et « Réparer »
Demandes de l'utilisateur (#448, #449, #444, #450). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md ;
détail technique : ORGANISATION.txt.
- **« Mon jeu »** : une instance par défaut, pour cette version du jeu et les suivantes. Le dossier `OrbMeka` (« Anciennes versions du jeu » à l'écran) ne change pas, et ce programme n'ouvre plus ses mondes.
  Une version du jeu jamais ouverte sur ce PC commence toujours là, même si une autre instance était choisie. Le launcher des anciennes versions ne lance que la 0.1.3.5 et avant (`not_here`).
  Code : instances.gd (`MINE`), launcher_page.gd (`ask_old_worlds`), launcher_worlds.gd.
- **Sous-dossier « Non »** : dossier.json, `exception_dans` ; world_folders.gd, world_tree.gd, app_folders.gd.
- **Poubelle** : trash_bin.gd, trash_page.gd, trash_options.gd. Elle remplace la corbeille de Windows pour les instances, et garde aussi les mondes supprimés d'une instance.
- **« Réparer »** (#479) : repair.gd et repair_page.gd, une application du bureau, sous « Instances » ; tout s'y voit en direct. Des règles fixes, sans IA : regarder ne change rien, réparer demande un clic et fait d'abord une copie.
- **Panneau d'attention, « Tout sauvegarder » et « Versions installées »** (#461) : version_signs.gd, backup.gd, launcher_page.gd. Jaune, orange ou rouge à droite d'une version du jeu qui range les
  fichiers autrement ; une question avant d'y jouer la première fois. Le launcher de la 0.1.3.5 ne le montre pas : une version publiée ne change plus.
- **Un seul dossier pour le bureau** (#463) : `OrbMeka-bureau/`, à côté d'`OrbMeka`, avec `instances`, `parametres`, `applications` (dont la Poubelle), `sauvegardes` et `organisation.json`
  (instances.gd, `BUREAU`, `FOLDER`, `own_settings`). Les instances de `OrbMeka-versions/OrbMeka-instances-1` y viennent au départ (`_bring`) : un seul nom de dossier change, donc toutes d'un coup, ou aucune si
  un programme s'en sert ; elles restent alors là-bas pour cette fois, et tout y marche pareil. Plus de nouveau dossier à chaque organisation : un numéro, une sauvegarde avant, puis la mise à jour (#464).
  `organisation.json` garde aussi un « historique » : une ligne par organisation, avec sa date et la version du jeu, rien quand seule la version du jeu change (`_note_bureau`). `LISEZ-MOI.txt` (`BUREAU_README_TEXT`) dit à quoi sert chaque dossier : à compléter avec chaque nouveau dossier (tests/instances_test.gd le vérifie).
  Une version du jeu 0.1.3.3 à 0.1.3.5 refait un `OrbMeka-parametres` vide ; la 0.1.3.6 l'enlève à son prochain départ, s'il est toujours vide.
- **Copies de sécurité d'une instance** (#479) : `copie-des-mondes/` (avant : `mondes-copies/`). Le nom change en lisant ses mondes, d'un coup ou pas du tout (world_layout.gd, `name_copies`). Une instance en 0.1.3.4 ou 0.1.3.5
  garde l'ancien nom, comme celle où un nom de monde rendrait l'adresse trop longue pour Windows ; les deux se lisent (world_folders.gd, `copies_root`).
- **Versions du jeu d'une instance** : `<instance>/launcher/versions/` (instances.gd, `VERSIONS` ; `_settle_versions` les y amène au départ, ou en la choisissant). Une version encore ouverte : elles restent à l'ancienne
  place jusqu'à la fois suivante. La 0.1.3.5 devient `OrbMeka.jeu` (launcher.gd, `OPENS_AT_HOME`). Contrepartie : jouée là, elle ne voit pas les versions installées, et peut les remettre à l'ancienne place ; elles reviennent ensuite.
  Celles qu'une version du jeu d'avant les instances a téléchargées directement dans `launcher/` y vont aussi : son launcher à elle ne les voit plus, et les retéléchargerait.
- **Ouvrir un ancien monde** (app.gd, `old_world_confirm`) : avec une copie, sans, ou annuler ; dans un dossier protégé, toujours avec.
- **Web** : les mêmes menus à regarder, avec des exemples (windows_preview.gd).
- **Numéros** (#457) : celui du bureau (`DESK`, 3) remplace celui du launcher (2 en 0.1.3.5), seulement dans `instance.json` : plus rien à l'écran ; l'organisation des instances reste au 1 (`LAYOUT`).
- **Remplacer un fichier** (safe_files.gd, `replace`) : un fichier tenu par un antivirus au mauvais moment ne fait plus disparaître l'ancien ; trouvé par la relecture de « Réparer ».
- **Un monde noté dans deux listes** (déplacement coupé) : « Copier tous tes mondes » prend son vrai dossier, pas celui recommencé vide (world_copies.gd, `entries`).
- **Une reprise de copie coupée, et la note des copies abîmée** (world_copies.gd, `recover_all`) : rien ne bouge en cas de doute (avant : le monde pouvait être coupé en deux dossiers).
- **La fiche de « Mon jeu » abîmée ou tenue** (instances.gd, `_noted_mine`, `_still_mine`, `_remark`) : c'est toujours la même instance, jamais une deuxième, vide. Version du jeu inconnue (`unsure`) : ses mondes sont copiés avant de s'ouvrir.
- **Une sauvegarde de toutes les données remise en place** (instances.gd, `address`, `_set_aside`) : l'explorateur copie ce qu'il y a derrière les liens, et le jeu jouait ensuite dans ce double caché (0.1.3.3 à 0.1.3.5 aussi).
  Le lien est refait ; le double devient l'instance « … (retrouvée) » s'il a quelque chose de plus, sinon il va dans `OrbMeka-bureau/sauvegardes/avant-reparation`.
- **Grand test des données** (#465 à #469, #471 à #475) : cinq agents, de fausses données et de vraies anciennes versions du jeu. Le plus grave, présent aussi dans les versions publiées : un fichier de monde tenu un instant par un
  antivirus était pris pour abîmé, puis écrasé. Corrigé (safe_files.gd, world_zones.gd, water.gd, animals.gd, world_store.gd). Aussi : une instance réservée pendant une copie, un seul « Jouer » à la fois (`reserve`), « Mon jeu » déplacée dans
  l'explorateur (`_tell_moved`), noms réservés par Windows, liens jamais suivis en effaçant.
- **Contreparties** : un fichier tenu ajoute jusqu'à 2,5 s au chargement. Une zone tenue pendant la partie : le message parle encore d'espace disque, elle est enregistrée au tour suivant. Un monde dupliqué dans
  l'explorateur, puis abîmé avant de rouvrir le jeu, est seulement signalé par « Réparer ».
- **Défauts connus, moins graves** : #470, reportés au début de la 0.1.3.7 (choix de l'utilisateur). Et mondes-versions.json coupé pile pendant son remplacement : le launcher de la 0.1.3.3 compte 0 monde, aucun n'est perdu.
- **Vitesse** : retour au bureau deux fois plus rapide avec une Poubelle pleine (130 à 144 ms → 58 à 68 ms), et plus de lecture du disque à chaque image quand une autre version du jeu est choisie.
- **Nouveaux tests** : mon_jeu, bureau_mon_jeu, exception_dossiers, poubelle (avec poubelle_coupures et poubelle_refus), reparer (avec reparer_fichiers, reparer_reprises et reparer_surete), reparer_pannes,
  fichiers_surs, launcher_panneaux, sauvegarde_complete, rangement_bureau.
- **Limites** : instances, Poubelle et « Réparer » sous Windows seulement. Un monde supprimé dans une ancienne version du jeu ne va pas dans la Poubelle. Pendant la copie de tes mondes, une ancienne
  version ouverte d'un double-clic n'est pas vue. Si Windows refuse les liens, le jeu s'ouvre comme avant, sans « Mon jeu », et le dit.
- **Tests réussis** : les 51 fichiers de tests touchés, puis 122 essais avec les vraies anciennes versions du jeu (tools/essais_versions/essais.py) : 0 échec, puis 1 en les refaisant après les derniers changements (le défaut connu de mondes-versions.json, au-dessus ; pas revu en deux relances). Après les huit défauts de la relecture et les deux noms de dossiers : 53 fichiers de tests (4 repris : l'erreur était dans les tests) et 89 essais avec les vraies anciennes versions (2 repris seuls : trop d'essais à la fois, sans doute). Premier départ répété sur une copie de vraies données : instances déplacées, mondes identiques. Un arrêt brutal du moteur, une fois, dans reparer_reprises, pas revu en trois relances : cause pas trouvée.
- **Pas vérifié** : un disque vraiment plein, une vraie coupure de courant, un vrai antivirus, une vraie partie à la souris, l'export Web dans un navigateur ; « Remettre » vers une autre instance, une instance dans un sous-dossier.
- **À tester** : page Instances, toutes les instances sont là avec leurs mondes, maintenant dans `OrbMeka-bureau/instances` ; le bureau (« Réparer » et « Poubelle ») ; le launcher, onglet « Versions installées » et un clic sur un panneau d'attention ; dans l'explorateur, `launcher/versions` et `copie-des-mondes` d'une instance.
- **Suite** : 0.1.3.7, tout le bureau : #470 (défauts moins graves du grand test), #464 (mettre à jour les anciens fichiers, et prévenir avant), #462 (launcher trop ancien), #476, #477 et #481 (« Réparer » : raccourci, versions source et destination, réparer ce qu'on choisit), #480 (boutons du launcher alignés), puis #237 (le bureau à part).

## 0.1.3.5 — Un launcher pour chaque instance
Demandes de l'utilisateur (#445). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md.
- **Jeu principal** : ses mondes et ses fichiers ne bougent pas ; un seul fichier s'ajoute, `launcher/partie-en-cours.json` (la note de la partie, pour une version du jeu 0.1.3.2 ou plus).
- **Versions du jeu d'une instance** : `<instance>/versions-du-jeu/<version>/` (depuis la 0.1.3.6 : `launcher/versions/`). Une version déjà sur le PC y est mise par des liens physiques de Windows (aucune place en plus sur le même disque), sinon copiée,
  sinon téléchargée (launcher.gd : `bring`, `install_with` ; instances.gd : `sources`).
- **Anciennes versions du jeu** (avant la 0.1.3.5) : `OrbMeka.jeu` au lieu d'`OrbMeka.exe`, car un double-clic ouvrirait les mondes du jeu principal. Case « Autoriser les anciennes versions du jeu » et
  écran d'avertissement : launcher_page.gd, launcher_worlds.gd (`ask_old_versions`).
- **Double-clic** à partir de la 0.1.3.5 : le programme reconnaît son instance à son dossier (instances.gd : `home_of_program`).
- **Page Instances** : jouer (triangle vert), entrer (porte), launcher de l'instance (fusée bleue), « Tout copier dans une nouvelle instance » (launcher_instances.gd).
- **Deux programmes à la fois** : on n'entre pas dans une instance ouverte dans une autre fenêtre (instances.gd : `choose`, `held`), rien ne se lance pendant qu'elle est ouverte ou qu'on la range (`launch`),
  et un changement de version du jeu regarde à chaque étape si elle vient d'être ouverte ailleurs (launcher_page.gd : `change_version`). Trouvé par une relecture, chaque cas a son test.
- **Numéros** : le launcher passe au 2 (`LAUNCHER`), l'organisation des instances reste au 1 (`LAYOUT`).
- **Images** : sources_blender/menus/generer_images_launcher.py. Captures : tools/capture_instances.gd.
- **Nouveau test** : versions_instance. **Tests réussis** : versions_instance, instances, launcher, launcher_dossiers, public_launcher, ecran_depart, copies_mondes, menu_copies,
  dossiers_mondes, dossiers_partie, dossiers_menu, rangement_mondes, reglages_ranges, history_resume, telechargement, security_cleanup, prototype, demarrage_windows, outils_ranges, layout_lines, juridiques. Tous les tests GitHub : verts.
- **Banc d'essai** avec le vrai code des anciennes versions du jeu (tools/essais_versions/essais.py) : 80 essais, 3242 vérifications, 0 échec. Une fois, avant les dernières corrections, un arrêt pendant
  l'écriture de mondes-versions.json a fait compter « 0 monde » au launcher de la 0.1.3.3 (aucun monde perdu) ; pas revu ensuite : à regarder au grand test.
- **Essai réel** : le jeu exporté, sans fenêtre, dans un faux dossier de données : posé dans une instance, il ouvre cette instance, même si une autre était choisie ; joué en dernier dans une autre version, il
  n'ouvre aucun monde avant la réponse ; une version qui manque dans une instance y est mise toute seule, par lien physique ; ouvert une deuxième fois dans la même instance, il n'y entre pas.
- **Limites** : instances sous Windows seulement ; sur un autre disque, une version du jeu est copiée et prend sa place.
- **Suite** : 0.1.3.6, l'instance par défaut « Mon jeu » (#448), le sous-dossier en exception (#449), la Poubelle (#444) et « Réparer » (#450), puis un grand test des données avant de la publier.
- **À tester** : bureau → Instances : le triangle vert, puis la fusée d'une instance.

## 0.1.3.4 — De vrais dossiers de mondes dans les instances
Demandes de l'utilisateur (#441). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md.
- **Jeu principal** : rien ne change, ni ses fichiers, ni ses trois listes. Sauf « Créer un monde », tout ce qui suit ne vaut que dans une instance en 0.1.3.4 ou plus (`Folders.on`).
- **Créer un monde**, partout (choix de l'utilisateur) : « Créer » visible sans descendre, juste sous « Par défaut / Mode développeur » ; « Plus de paramètres » déplie les attributs et le monde
  personnalisé (app.gd : `toggle_create_more`) ; flèche de retour et titre au-dessus de ce qui défile (app_base.gd : `menu_head`). Un monde trop récent dit sa version (app_copies.gd : `newer_text`).
- **Dossiers** : `mondes/<dossiers…>/<monde>/` ; un monde est reconnu à son `monde.json`, qui dit maintenant tout de lui. Les propriétés d'un dossier sont dans son `dossier.json`
  (« versions_securisees », « protege »), et valent pour ses sous-dossiers. Copies à part : `mondes-copies/<monde>/` (depuis la 0.1.3.6 : `copie-des-mondes/`). Format : scripts/launcher/world_folders.gd ; détail technique : ORGANISATION.txt.
- **Code** : scripts/world/world_tree.gd (le catalogue d'une instance), tree_shelves.gd (le même accès que les trois listes), world_layout.gd (des listes aux dossiers, et retour) ;
  la page : scripts/menus/app_folders.gd.
- **Autres versions du jeu** : avant d'en lancer une plus ancienne, le launcher copie les mondes de l'instance, puis les remet là où elle les cherche (« Par défaut » ou « Versions sécurisées ») ; au retour, `mondes-places.json` dit où
  était chacun. L'organisation des instances garde le numéro 1.
- **Launcher** : « Tout cocher », la place de chaque monde gardée (world_copies.gd : `send`), une barre pendant la copie, « Réessayer » pour ceux qui n'ont pas pu être copiés ;
  le nombre de mondes d'une instance compte ses dossiers (instances.gd : `worlds_in`).
- **Images** : sources_blender/menus/generer_images_mondes.py. Captures : tools/capture_dossiers.gd, tools/capture_launcher_dossiers.gd.
- **Monde déplacé pendant la partie** : world.gd (`_follow_folder`) le retrouve par son identifiant avant d'enregistrer ; introuvable, rien n'est écrit. Dans les menus,
  world_tree.gd (`away`) lit quel monde est dans le dossier juste avant d'agir.
- **Écrire et effacer** : chaque fichier est relu en taille avant de remplacer l'ancien (disque plein) ; effacer refuse une adresse vide ou trop courte ;
  un fichier tenu par un autre programme est réessayé 0,2 s (scripts/launcher/safe_files.gd, sans rien du jeu : l'écran de départ le lit aussi).
- **Deux fenêtres ouvertes** : chaque programme tient ouvert un petit fichier dans « launcher » de l'instance (`ouverte-<numéro>.txt` : il y est entré ;
  `rangement-<numéro>.txt` : il range ses mondes) ; Windows refuse alors de déplacer ce dossier, et un programme planté libère tout (safe_files.gd : `hold`, `held`).
  Un vrai dossier à la place d'un lien va dans OrbMeka-versions/OrbMeka-a-retrouver/<date>/ (depuis la 0.1.3.6 : OrbMeka-bureau/sauvegardes/avant-reparation/ ; instances.gd : `_set_aside`).
- **Tests** : run_all.ps1 donne un faux dossier de données aux tests ; avant, leurs journaux remplaçaient ceux du joueur dans OrbMeka/logs.
- **Nouveaux tests** : dossiers_mondes, dossiers_mondes_abimes, dossiers_partie, rangement_mondes, rangement_coupures, rangement_ensemble, dossiers_menu, launcher_dossiers. **Tests réussis** en local : 34 fichiers (mondes, copies, launcher, instances, menus, sauvegarde, juridiques). **Essais avec le vrai code d'anciennes versions** (0.0.8.115, 0.1.2.6, 0.1.3.2, 0.1.3.3 ;
  tools/essais_versions/essais.py) : 50 essais réussis, aucun monde ni aucune copie perdus, allers et retours, rangement arrêté et launcher de la 0.1.3.3 compris.
- **Limites** : instances sous Windows seulement ; le launcher de la 0.1.3.3 ne range pas les mondes avant de lancer une version plus ancienne : ceux des dossiers y sont invisibles, mais
  toujours là ; « copies », « zones » et « eau » sont réservés au jeu (`Folders.reserved` ; la 0.1.3.3 prendrait les mondes d'un dossier « copies » pour des copies de sécurité).
- **Suite** : 0.1.3.5, un launcher par instance (#445).
- **À tester** : dans une instance, Mes mondes : créer un dossier, y ranger un monde (le carton) ; ses propriétés → Protégé ; puis renommer le dossier d'un monde dans l'explorateur et revenir dans le jeu.

## 0.1.3.3 — Instances : une version du jeu, avec ses mondes à elle
Demandes de l'utilisateur (#442). La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt. Plan de la série : ORGANISATION-0.1.3.md.
- **Dossiers** : à côté de `OrbMeka` (le jeu principal, jamais déplacé), `OrbMeka-versions/OrbMeka-instances-1/` (depuis la 0.1.3.6 : `OrbMeka-bureau/instances/`) : de vrais dossiers, une instance par dossier
  « nom - version », avec `instance.json`, `worlds.json`, `mondes/`, `parametres/`. Le 1 est l'organisation (`LAYOUT`) : une nouvelle organisation aura son propre dossier.
- **Code** : scripts/launcher/instances.gd (dossiers, choix, lancement) et launcher_instances.gd (la page). Une version, même ancienne, lit une instance par un lien
  Windows (`launcher/liens/`) donné dans APPDATA : elle y trouve les mêmes noms que d'habitude.
- **Réglages** : scripts/menus/settings_files.gd dit où est chaque fichier : un dossier par thème dans une instance en 0.1.3.3 ou plus, les noms d'avant ailleurs ;
  scripts/player/brush_files.gd : un fichier par pinceau. Un nouveau fichier de réglages s'ajoute à `PLACES`.
- **Paramètres du bureau** : un engrenage et une page vide par application (start_screen.gd, `OPTIONS`) ; leurs dossiers, vides aussi : `OrbMeka-versions/OrbMeka-parametres/` (instances.gd, `own_settings` ; depuis la 0.1.3.6 : `OrbMeka-bureau/`).
- **Même version que le programme ouvert** : l'écran de départ se refait dans les données de l'instance ; sinon, « Jouer » lance l'autre version.
- **Premier lancement** : addons/demarrage_windows/ (défaut du moteur) ; 15 arrêts sur 60 sans, 0 sur 60 avec.
- **Images** : sources_blender/menus/generer_images_launcher.py. Captures : tools/capture_instances.gd.
- **Nouveaux tests** : instances, reglages_ranges, demarrage_windows. **Tests réussis** : 32 en local (tout ce qui a changé), captures regardées en sombre et en clair. **Parcours complet** dans le jeu
  exporté, 9 fois sur 9 : créer un monde, une instance avec sa copie, y entrer, jouer, revenir, lancer la 0.1.2.6 dans la sienne ; l'original n'a pas bougé.
- **Fichiers du joueur** : ajoutés à la main dans une instance, ses mondes ou les dossiers, ils ne gênent pas et ne sont jamais effacés (sauf avec leur instance, dans la corbeille). **Essais réels** : les 0.0.2.10, 0.1.2.6, 0.1.3.1 et 0.1.3.2 lancées sans fenêtre dans une instance d'essai, chacune avec ses mondes ;
  la corbeille de Windows.
- **Limites** : instances sous Windows seulement ; une instance ouverte à la main avec une autre version que la sienne n'est pas surveillée ; Web pas essayé dans un navigateur.
- **Suite** : 0.1.3.4, de vrais dossiers de mondes (#441).
- **À tester** : bureau → Instances, créer une instance avec un monde, y entrer par la porte verte, puis Jouer.

## 0.1.3.2 — Tes mondes protégés, et le téléchargement avec une barre
Demandes de l'utilisateur. La génération du terrain et les animaux ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Version d'un monde** (#440) : `version_monde` dans statistiques.json, la plus récente qui l'a ouvert (scripts/world/world_metadata.gd : `world_version`, `compared`).
- **Copies** : scripts/world/world_copies.gd ; dossier copies/ du monde, une note copie.json par copie. Pages et liste : scripts/menus/app_copies.gd et app.gd.
- **Autre version du jeu** : avant de la lancer, launcher_page.gd copie les mondes en danger et note leurs réglages dans `user://launcher/retour.json` ; au retour il les relit,
  puis launcher_worlds.gd demande quoi garder. Tant que l'autre version est ouverte, l'écran de départ n'ouvre pas les mondes (`worlds_taken`).
- **Téléchargement** (#273) : scripts/menus/launcher.gd écrit le zip par morceaux dans `<version>-en-cours`, vérifie son empreinte, le décompresse par morceaux, puis renomme le dossier.
- **Mesures** : la 0.1.3.1 (85,5 Mo) téléchargée et installée en 11 s ; mémoire 81 → 82 Mo ; annulation en 11 ms au plus.
- **Nouveaux tests** : copies_mondes, menu_copies, telechargement. **Tests réussis** : 33 en local (tout ce qui a changé), captures regardées. **Essais réels** : la 0.1.2.6 lancée sans fenêtre sur un monde d'essai,
  monde intact au retour ; aller-retour avec le code de sept anciennes versions, de la 0.0.4.22 à la 0.1.3.1.
- **Reprendre une copie** : tout se prépare à côté, puis change de place ; une reprise coupée au milieu est finie ou annulée à l'ouverture suivante (`recover`).
- **Limites** : supprimer un monde dans une version d'avant la 0.1.3.2 efface aussi ses copies (elles sont dans son dossier) ; une ancienne version ouverte sans passer
  par le launcher n'est pas surveillée ; coupure d'Internet et disque plein pas essayés en vrai ; pas encore tous les tests
  sur GitHub (prochains : 0.1.3.3).
- **Suite** : un seul dossier « mondes » sur le PC (#441), puis le launcher en programme à part (#237).
- **À tester** : Mes mondes (la version se voit-elle bien ?) ; Launcher → la flèche vers le bas ; jouer un monde dans une ancienne version, puis revenir.

## 0.1.3.1 — Trois applications au départ, et le launcher refait
Début de la série 0.1.3 — Paramètres 5 : Launcher et PC. Demandes de l'utilisateur. Les mondes ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Écran de départ** : scenes/start.tscn (scène de lancement) et scripts/launcher/start_screen.gd. Il ne lit aucun fichier du jeu ; au calme, il construit le launcher,
  puis lit scenes/main.tscn sur un autre fil et le construit dessous, caché (`under_start`). Lien avec les menus : scripts/menus/app_launcher.gd (`go_under_start`, `leave_start`, `last_world`).
- **Launcher** (#251, #192) : scripts/launcher/ : launcher_page.gd (page et onglets), launcher_library.gd (ce que le joueur garde : `user://launcher/bibliotheque.json`),
  launcher_notes.gd (le « i »), launcher_theme.gd. Téléchargement et liste : toujours scripts/menus/launcher.gd ; son nettoyage automatique est enlevé.
- **Images** : sources_blender/menus/generer_images_launcher.py. Captures et temps : tools/capture_launcher.gd.
- **Temps** (RTX 4070, économie d'énergie, jeu lancé par Godot) : écran de départ affiché en 0,8 s, launcher prêt à 0,9 s, jeu prêt à 4,2 s. « Jouer » cliqué aussitôt : dans le monde 8 s
  plus tard, sans image figée au clic (avant cette correction : 4 s).
- **Nouveau test** : ecran_depart ; launcher est réécrit. **Tests réussis** : 29 en local (tout ce qui a changé), captures regardées en sombre et en clair ; pas encore tous les tests sur GitHub (prochains : 0.1.3.3).
- **Limites** : Web pas essayé dans un navigateur ; vrai téléchargement pas refait ; la construction du jeu arrête l'écran de départ un court instant, une seule fois.
- **Suite** : 0.1.3.2, le launcher en programme à part (#237), avec la barre de téléchargement (#273).
- **À tester** : au lancement, Jouer (ton dernier monde s'ouvre-t-il ?) ; Launcher → les quatre onglets ; un vrai téléchargement.

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/start.tscn). En jeu exporté : OrbMeka.exe. L'écran de départ, ou bureau : **Instances** (Windows), **Launcher**, **Jouer** (l'accueil du jeu), **Rapport de plantage**, **Poubelle** (Windows).
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Aide et info**,
   **Historique des versions**, **Aller au launcher**.
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le dupliquer, le supprimer (confirmation demandée ; dans une instance, il va à la Poubelle), et en faire
   des **copies de sécurité**. À droite de son nom : la version du jeu qui l'a ouvert (vert : celle-ci, bleu : plus ancienne, ▲ : plus récente).
   Dans une instance en 0.1.3.4 ou plus : de vrais dossiers, avec leur chemin en haut, à la place des trois onglets.
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) ; **F1** ou « Retour aux mondes » quitte la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde : pause, retour aux mondes, fermeture (navigateur compris) et toutes les 45 s.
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
