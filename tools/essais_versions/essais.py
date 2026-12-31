# 0.1.3.4 (#441) : banc d'essai des mondes entre versions du jeu. Un même dossier de données, lu et écrit par le vrai code d'anciennes versions
# (tags git), pour vérifier qu'aucun monde ne se perd quand une instance change de version.
#
#   py -3.13 tools\essais_versions\essais.py                 tout (environ 6 min ; la première fois, quelques secondes de plus pour sortir les tags)
#   py -3.13 tools\essais_versions\essais.py --partie 1      seulement ce que font les anciennes versions (1 min) ; 2 : les allers et retours avec le code du dépôt (allers_retours.py, 5 min)
#   py -3.13 tools\essais_versions\essais.py --partie 3      0.1.3.5 (#445) : la vraie 0.1.3.3 et la vraie 0.1.3.4 devant une instance rangée comme en 0.1.3.5 (instances_0135.py)
#   py -3.13 tools\essais_versions\essais.py --partie 4      0.1.3.6 (#448, #449, #444, #450) : « Mon jeu », les dossiers « Non », la Poubelle et « Réparer » devant les vraies anciennes versions (instances_0136.py)
#   py -3.13 tools\essais_versions\essais.py --partie 5      0.1.3.7 : la vraie 0.1.3.6, la vraie 0.1.3.7 et le code du dépôt, dans les deux sens (instances_0137.py)
#   py -3.13 tools\essais_versions\essais.py --partie 6      0.1.3.8 (#482) : le zip de tout OrbMeka, puis « Réparer » sur un PC vide (instances_0138.py)
#   py -3.13 tools\essais_versions\essais.py --partie 7      0.1.3.9 (#237) : OrbMeka Bureau, un programme à part, sur un PC où de vraies versions publiées jouent encore (instances_0139.py)
#   py -3.13 tools\essais_versions\essais.py --partie 8      0.1.3.10 : revenir à une ancienne version d'OrbMeka Bureau, même la première, puis à la nouvelle (bureaux.py) : avant chaque nouvelle version du bureau.
#                                                            D'abord py -3.13 tools\exporter_bureau.py : ses vrais programmes, eux aussi, sont essayés
#   py -3.13 tools\essais_versions\essais.py --partie 4 --a-activer      en plus, ceux qui attendent un code pas encore écrit (banc.py : CODE_PRET)
#   py -3.13 tools\essais_versions\essais.py --partie 9      0.1.3.11 (#492) : un monde des « Anciennes versions du jeu » à la Poubelle du bureau, et retour (mondes_anciens.py)
#   py -3.13 tools\essais_versions\essais.py --partie 10     0.1.3.11 (#451, #497) : les raccourcis de mondes avec les vrais programmes, bureau publié et jeux (raccourcis.py). D'abord fabriquer_jeu.py ;
#                                                            jamais lancée avec « tout » : elle joue de vrais mondes en 3D, sur un bureau de Windows caché
#   py -3.13 tools\essais_versions\essais.py --partie 11     0.1.4 (#521, #196, #488) : ce que le bureau 0.3 et la 0.1.3.11 font des nouveautés de la 0.1.4, Poubelle comprise (nouveautes_0140.py) ; vrais programmes, comme la 10
#   py -3.13 tools\essais_versions\essais.py --partie 12     0.1.4 : la vraie 0.1.3.11 et la nouvelle version tour à tour dans une instance (aller_retour_0140.py) ; vrais programmes, comme la 10
#   py -3.13 tools\essais_versions\essais.py --partie 13     0.1.4.1 (#460) : « Mes réglages », plusieurs personnes, devant le bureau 0.3, la 0.1.4, la 0.1.3.11 et la 0.1.3.10 (mes_reglages_0141.py) ; vrais programmes, comme la 10
#   py -3.13 tools\essais_versions\essais.py --actuel 0.1.3.5      le code de ce tag à la place de celui du dépôt : essayer le banc lui-même
#   py -3.13 tools\essais_versions\essais.py --seulement coupe --coupures 8      tuer le rangement à plus de moments
#   py -3.13 tools\essais_versions\essais.py --seulement neuf,copies      les noms : @essai(…)
#   py -3.13 tools\essais_versions\essais.py --sauf reparer      tout, sauf ceux-là
#   py -3.13 tools\essais_versions\essais.py --versions 0.1.3.3 --garder      garde les dossiers d'essai pour les regarder
#   py -3.13 tools\essais_versions\essais.py --nettoyer      efface les dossiers d'essai et le code sorti des tags
#
# - Le code de chaque version : git archive de son tag dans .godot/essais/anciennes/<version>/ (scripts et shaders seulement : rien à importer).
#   « actuel » : le code du dépôt, copié dans .godot/essais/v/actuel/ au début de chaque lancement ; avec son numéro (project.godot ; banc.py : NOUVELLE).
# - Chaque essai a sa boîte : .godot/essais/v/<essai>/, un faux APPDATA (donc un faux « jeu principal », et de fausses instances à côté).
# - conduite.gd fait agir le vrai code ; ici, on regarde le disque sans rien demander au jeu : photo (empreinte de chaque fichier) avant et après.
# - Jamais les vraies données : chaque chemin est vérifié ici et dans conduite.gd. Toujours sans fenêtre, 3 programmes au plus, arrêt au-delà de 80 % de mémoire.
#
# Écrire un essai : une fonction décorée par @essai, qui reçoit une version et une boîte ; boite.jeu(version, {"faire": "creer", …}, …) rend un
# résultat par action (liste des actions : conduite.gd, _do et _launcher) ; boite.note(…) et boite.verifie(…) remplissent le tableau final. Dans une
# instance : boite.jeu(…, instance=chemin). Un seul lancement du banc à la fois : les boîtes ont toujours les mêmes noms.
# Attention : un monde fait par la 0.0.9 ou plus (terrain 35) est « illisible, conservé » dans la 0.0.8.115 : pour l'y jouer, le créer avec elle.
import argparse, shutil, sys, time, traceback
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.dont_write_bytecode = True
from banc import *
import aller_retour_0140, allers_retours, banc, instances_0135, instances_0136, instances_0137, instances_0138, instances_0139, bureaux, mes_reglages_0141, mondes_anciens, nouveautes_0140, raccourcis


# --- Partie 1 : ce que font les anciennes versions, sans le nouveau code ---

@essai("neuf")
def neuf(version, boite):
    """1. Un dossier neuf, deux mondes, relus ; puis chaque action que cette version sait faire."""
    rendus = boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 111}, {"faire": "creer", "nom": "T2", "graine": 222})
    boite.verifie(all(r["ok"] for r in rendus), "deux mondes créés")
    vue = boite.jeu(version, {"faire": "lister"})[0]
    lus = [(m["nom"], m["graine"], m["fichiers"]) for m in vue["listes"]["default"]["mondes"]]
    boite.verifie(lus == [("T1", 111, 2), ("T2", 222, 2)], f"relus dans un autre programme : {lus}")
    un = boite.fait(version, {"faire": "jouer", "monde": "T1", "marque": 1})
    deux = boite.fait(version, {"faire": "jouer", "monde": "T1", "marque": 2})
    boite.verifie(deux["position_avant"] == 1 and deux["marques"] == [f"essai-{numero(version)}-1", f"essai-{numero(version)}-2"] and deux["ouvertures"] == 2 and un["dossier_present"],
                  "la deuxième partie relit la première")
    boite.fait(version, {"faire": "renommer", "monde": "T2", "nom": "Été 2"})
    boite.fait(version, {"faire": "ranger", "monde": "T1", "sous_dossier": "Souvenirs"})
    vue = boite.jeu(version, {"faire": "lister"})[0]
    boite.verifie([m["sous_dossier"] for m in vue["listes"]["default"]["mondes"]] == ["Souvenirs", ""] and noms(vue) == ["T1", "Été 2"], "renommé, rangé dans un sous-dossier")
    boite.fait(version, {"faire": "deplacer", "monde": "T1", "liste": "secure"})
    boite.fait(version, {"faire": "deplacer", "monde": "Été 2", "liste": "versions"})
    vue = boite.jeu(version, {"faire": "lister"})[0]
    boite.verifie((noms(vue), noms(vue, "secure"), noms(vue, "versions")) == ([], ["T1"], ["Été 2"]), "déplacés dans Sécurisés et Versions sécurisées")
    boite.fait(version, {"faire": "deplacer", "monde": "T1", "liste": "default"})
    boite.fait(version, {"faire": "supprimer", "monde": "Été 2"})
    disque = mondes_du_disque(boite.principal)
    boite.verifie(list(disque) == ["mondes/T1"] and disque["mondes/T1"][2] == deux["marques"], f"à la fin, sur le disque : {disque}")


NOMS = ["Souvenirs › T5", "Souvenirs › T6"]


def poser_vrais_dossiers(boite, donnees, seul=False):
    """Ce qu'une instance en 0.1.3.4 laisse à une ancienne version : de vrais mondes (faits et joués par la 0.1.3.3) rangés dans mondes/Souvenirs."""
    source = Boite(boite.nom + "/source")
    source.jeu("0.1.3.3", *[{"faire": "creer", "nom": n, "graine": g} for n, g in (("T5", 555), ("T6", 666))],
               *[{"faire": "jouer", "monde": n, "marque": m} for n, m in (("T5", 5), ("T6", 6))], {"faire": "copier", "monde": "T5"})
    mondes, donnees = source.principal / "mondes", sur(donnees)
    copies = donnees / "mondes-copies" / "T5"
    shutil.copytree(mondes / "T5" / "copies", copies)
    ident = lire(mondes / "T5" / "monde.json")["id"]
    ecrire(copies / "copies.json", {"id": ident, "monde": "T5", "dossier": "Souvenirs/T5"})
    shutil.rmtree(sur(mondes / "T5" / "copies"))
    for nom in ("T5", "T6"):
        shutil.copytree(mondes / nom, donnees / "mondes" / "Souvenirs" / nom)
    ecrire(donnees / "mondes" / "Souvenirs" / "dossier.json", {"format": 1, "protege": False})
    (donnees / "mondes" / "Versions sécurisées").mkdir()
    ecrire(donnees / "mondes-versions.json", {"version": 1, "worlds": NOMS})


def cote_nouveau(donnees):
    """Ce que l'ancienne version ne doit pas toucher."""
    vue = photo(donnees)
    return {k: v for k, v in vue.items() if k.startswith(("mondes/Souvenirs/", "mondes/Versions sécurisées/", "mondes-copies/"))}


def lignes(donnees):
    brut = lire(donnees / "mondes-versions.json")["worlds"]
    return [l for l in brut if isinstance(l, str)], [l["name"] for l in brut if isinstance(l, dict)]


@essai("ignore")
def ignore(version, boite):
    """2. De vrais dossiers de mondes, des copies à part et une liste de noms : ignorés, rien d'effacé, rien de recréé."""
    donnees = boite.principal
    boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 111}, {"faire": "creer", "nom": "T2", "graine": 222}, {"faire": "jouer", "monde": "T1", "marque": 1})
    poser_vrais_dossiers(boite, donnees)
    avant, tout, liste = cote_nouveau(donnees), photo(donnees), (donnees / "mondes-versions.json").read_bytes()

    def regarder(quand):
        boite.verifie(cote_nouveau(donnees) == avant, f"{quand} : vrais dossiers et copies intacts {changes(avant, cote_nouveau(donnees)) if cote_nouveau(donnees) != avant else ''}")
        meme = (donnees / "mondes-versions.json").read_bytes() == liste
        textes, vraies = lignes(donnees)
        boite.verifie(textes == NOMS, f"{quand} : les noms de mondes-versions.json sont toujours là")
        return "pas réécrit" if meme else f"RÉÉCRIT (noms gardés : {textes == NOMS}, vraies lignes : {vraies})"

    vue = boite.jeu(version, {"faire": "lister"}, {"faire": "lister"})[1]
    boite.verifie(noms(vue) == ["T1", "T2"] and noms(vue, "versions") == [] and noms(vue, "secure") == [], f"montre : {noms(vue)}, versions {noms(vue, 'versions')}")
    ferme = changes(tout, photo(donnees))
    ferme = {k: [f for f in v if not f.startswith(("logs", "shader_cache", "vulkan"))] for k, v in ferme.items()}
    boite.verifie(not any(ferme.values()), f"ouvrir Mes mondes ne change aucun fichier {ferme if any(ferme.values()) else ''}")
    for nom, l in vue["listes"].items():
        if l["avis"] or l["illisible"] or l["repare"]:
            boite.note(f"avis de la liste {nom} : « {l['avis'] or l['illisible'] or l['repare']} » ; unreadable_worlds = {l['lignes_illisibles']}")
    if vue["supprimes"]:
        boite.verifie(not any(vue["supprimes"].values()), f"rien montré comme « supprimé » {vue['supprimes'] if any(vue['supprimes'].values()) else ''}")
    boite.note(f"mondes-versions.json après « lister » : {regarder('lister')}")
    # Les mêmes noms qu'un dossier ou qu'un monde qu'elle ne voit pas.
    rendus = boite.jeu(version, *[{"faire": "creer", "nom": n, "graine": 7} for n in ("Souvenirs", "Versions sécurisées", "T5")])
    boite.note(f"créer « Souvenirs », « Versions sécurisées », « T5 » : dossiers {[r.get('dossier') for r in rendus]}")
    regarder("créer des mondes du même nom")
    boite.fait(version, {"faire": "jouer", "monde": "Souvenirs", "marque": 9})
    boite.fait(version, {"faire": "renommer", "monde": "T2", "nom": "souvenirs2"})
    boite.fait(version, {"faire": "supprimer", "monde": "Souvenirs"})
    boite.fait(version, {"faire": "supprimer", "monde": "Versions sécurisées"})
    regarder("jouer, renommer, supprimer")
    boite.fait(version, {"faire": "deplacer", "monde": "T1", "liste": "secure"})
    boite.note(f"mondes-versions.json après un monde mis dans Sécurisés : {regarder('mettre dans Sécurisés')}")
    boite.fait(version, {"faire": "deplacer", "monde": "T1", "liste": "versions"})
    boite.note(f"après un monde mis dans Versions sécurisées : {regarder('mettre dans Versions sécurisées')}")
    boite.fait(version, {"faire": "deplacer", "monde": "T1", "liste": "default"})
    boite.note(f"après son retour : {regarder('ramener')}")
    boite.verifie(mondes_du_disque(donnees)["mondes/T1"][2] == [f"essai-{numero(version)}-1"], "T1 a toujours sa partie")


@essai("compter", ["0.1.3.3"])
def compter(version, boite):
    """3. count_worlds de la 0.1.3.3 dans une instance ; puis son changement de version, aller et retour, avec les vrais dossiers dedans."""
    faite = boite.fait(version, {"faire": "instance_creer", "nom": "Essai", "version": version})
    place = Path(faite["chemin"])
    boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 111}, {"faire": "creer", "nom": "T2", "graine": 222}, {"faire": "jouer", "monde": "T1", "marque": 1}, instance=place)
    compte = lambda: boite.launcher(version, {"faire": "instance_compter", "instance": place.as_posix()})[0]["mondes"]
    boite.verifie(compte() == 2, "2 mondes dans worlds.json : compte 2")
    poser_vrais_dossiers(boite, place)
    vu = compte()
    boite.verifie(vu == 4, f"2 mondes et 2 noms : compte {vu}")
    avant = cote_nouveau(place)
    proposes = boite.launcher(version, {"faire": "instance_mondes", "instance": place.as_posix()})[0]["mondes"]
    boite.note(f"« copier des mondes » propose : {proposes}")
    # « Limite acceptée » : son launcher ne sait pas remettre les vrais dossiers à l'ancienne place ; ils doivent rester là.
    for vers in ("0.1.2.6", "0.0.8.115", version):
        change = boite.fait(version, {"faire": "instance_version", "instance": place.as_posix(), "version": vers})
        place = Path(change["chemin"])
        vue, partie = boite.jeu(vers, {"faire": "lister"}, {"faire": "jouer", "monde": "T1", "marque": 2}, instance=place)
        boite.note(f"en {vers} : montre {noms(vue)}, T1 joué : {partie['ok']} ; avis : « {vue['listes']['default']['avis']} »")
        boite.verifie(cote_nouveau(place) == avant and lignes(place)[0] == NOMS and compte() == 4, f"passée en {vers} et jouée : vrais dossiers intacts, compte {compte()}")
    boite.verifie(mondes_du_disque(place)["mondes/T1"][2] == ["essai-0.1.3.3-1", "essai-0.1.2.6-2", "essai-0.1.3.3-2"], "T1 garde toutes ses parties, dans l'ordre (la 0.0.8.115 le conserve sans l'ouvrir)")
    boite.jeu(version, {"faire": "creer", "nom": "Venu", "graine": 3})
    boite.fait(version, {"faire": "instance_recevoir", "instance": place.as_posix(), "monde": "Venu"})
    boite.verifie(cote_nouveau(place) == avant and compte() == 5, "un monde reçu du jeu principal : vrais dossiers intacts, compte 5")


def _piege(boite, version, note, action, piege="copies"):
    """mondes/Souvenirs avec un dossier « copies » (T5 dedans, et T7 plus bas), et T6 à côté."""
    donnees = boite.principal
    boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 111})
    poser_vrais_dossiers(boite, donnees)
    souvenirs = donnees / "mondes" / "Souvenirs"
    (souvenirs / piege).mkdir(parents=True)
    (souvenirs / "T5").rename(souvenirs / piege / "T5")
    shutil.copytree(souvenirs / "T6", souvenirs / piege / "Été" / "T7")
    if not note:
        (souvenirs / "dossier.json").unlink()
    boite.jeu(version, {"faire": "lister"})
    avant = mondes_du_disque(souvenirs)
    vus = boite.jeu(version, {"faire": "supprimes"})[0]["supprimes"]
    rendu = boite.jeu(version, action)[0] if action else {}
    apres = mondes_du_disque(souvenirs) if souvenirs.exists() else {}
    return vus, rendu, [k for k in avant if k not in apres], apres


@essai("copies")
def copies(version, boite):
    """4. mondes/Souvenirs/copies/T5 : la version prend-elle T5 pour une copie d'un monde supprimé « Souvenirs » ? Et si le joueur clique ?"""
    if version in ("0.0.8.115", "0.1.2.6"):
        vus, _, perdus, _ = _piege(boite, version, True, None)
        boite.note(f"pas de copies dans cette version : montre {vus or 'rien'}, perdus {perdus or 'aucun'}")
        return
    vus, _, perdus, _ = _piege(boite, version, True, None)
    boite.note(f"montré « supprimé » : {vus['default']} ; rien qu'en regardant, perdus : {perdus or 'aucun'}")
    for nom, note, action in (("« Supprimer ses copies », avec dossier.json", True, {"faire": "vider_supprime", "dossier": "Souvenirs"}),
                              ("« Supprimer ses copies », sans dossier.json", False, {"faire": "vider_supprime", "dossier": "Souvenirs"}),
                              ("« Reprendre cette copie » (T5), avec dossier.json", True, {"faire": "reprendre_supprime", "dossier": "Souvenirs", "copie": "T5"})):
        autre = Boite(f"{boite.nom}-{len(boite.notes)}")
        _, rendu, perdus, apres = _piege(autre, version, note, action)
        boite.echecs += autre.echecs
        boite.note(f"{nom} : mondes effacés du disque : {perdus or 'aucun'} ; restent {list(apres) or 'rien'} (rendu : {rendu})")
    for piege in ("Copies", "Été/copies"):
        autre = Boite(f"{boite.nom}-{len(boite.notes)}")
        vus, _, _, _ = _piege(autre, version, True, None, piege)
        boite.echecs += autre.echecs
        boite.note(f"mondes/Souvenirs/{piege}/T5 : montré « supprimé » : {[v['folder'] for v in vus['default']] or 'non'}")


@essai("vide")
def vide(version, boite):
    """5. Un monde encore dans worlds.json, mais dont le dossier a été déplacé : recréé vide ?"""
    donnees = boite.principal
    boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 111}, {"faire": "jouer", "monde": "T1", "marque": 1})
    (donnees / "mondes" / "Souvenirs").mkdir()
    (donnees / "mondes" / "T1").rename(donnees / "mondes" / "Souvenirs" / "T1")
    avant = photo(donnees / "mondes" / "Souvenirs")
    vue = boite.jeu(version, {"faire": "lister"})[0]
    monde = vue["listes"]["default"]["mondes"][0]
    refait = sorted(monde["empreintes"])
    boite.note(f"montré comme si de rien n'était : {monde['nom']}, dossier refait avec {refait or 'rien'} ; avis : « {vue['listes']['default']['repare'] or vue['listes']['default']['avis']} »")
    partie = boite.jeu(version, {"faire": "jouer", "monde": "T1", "marque": 2})[0]
    ids = {k: v[0] for k, v in mondes_du_disque(donnees).items()}
    boite.verifie(photo(donnees / "mondes" / "Souvenirs") == avant, "le vrai monde, dans Souvenirs, est intact")
    boite.note(f"{'RECRÉÉ VIDE' if refait == ['monde.json'] and partie['position_avant'] is None else 'pas recréé vide'} : la partie suivante repart de zéro (marques {partie['marques']}) ; "
               f"deux dossiers au même identifiant : {len(set(ids.values())) == 1 and len(ids) == 2}")


@essai("glisse")
def glisse(version, boite):
    """En plus : T9 glissé dans le dossier de T1 (de la liste). Supprimer T1, ou reprendre une de ses copies, dans une ancienne version."""
    donnees = boite.principal

    def poser():
        boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 1}, {"faire": "creer", "nom": "T9", "graine": 9}, {"faire": "jouer", "monde": "T9", "marque": 9},
                  {"faire": "copier", "monde": "T1"})
        shutil.copytree(donnees / "mondes" / "T9", donnees / "mondes" / "T1" / "T9")
        boite.fait(version, {"faire": "supprimer", "monde": "T9"})
        return boite.jeu(version, {"faire": "copies", "monde": "T1"})[0]["copies"]

    copies_de_t1 = poser()
    if copies_de_t1:
        boite.fait(version, {"faire": "reprendre", "monde": "T1", "copie": copies_de_t1[0]})
        boite.note(f"reprendre une copie de T1 : T9 est maintenant dans {[k for k, v in mondes_du_disque(donnees).items() if v[1] == 'T9'] or 'RIEN : perdu'}")
    boite.fait(version, {"faire": "supprimer", "monde": "T1"})
    boite.note(f"supprimer T1 : T9 {'est toujours là' if any(v[1] == 'T9' for v in mondes_du_disque(donnees).values()) else 'est EFFACÉ avec lui'}")


@essai("orphelin", ["0.1.3.2", "0.1.3.3"])
def orphelin(version, boite):
    """En plus : un dossier dans mondes/, avec ses copies dedans, mais pas (ou pas encore) dans worlds.json : un passage coupé au milieu."""
    donnees = boite.principal
    copie = boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 1}, {"faire": "jouer", "monde": "T1", "marque": 1}, {"faire": "copier", "monde": "T1"},
                      {"faire": "jouer", "monde": "T1", "marque": 2})[2]["copie"]
    ecrire(donnees / "worlds.json", {"version": 1, "worlds": []})
    vus = boite.jeu(version, {"faire": "supprimes"})[0]["supprimes"]["default"]
    boite.note(f"montré « supprimé » : {[v['folder'] for v in vus]}")
    boite.fait(version, {"faire": "reprendre_supprime", "dossier": "T1", "copie": copie})
    disque = mondes_du_disque(donnees)
    boite.note(f"« Reprendre cette copie » : la partie 2, jamais copiée, est {'gardée' if any(len(v[2]) == 2 for v in disque.values()) else 'PERDUE'} ; sur le disque : { {k: v[2] for k, v in disque.items()} }")


# --- Lancer ---

def lancer(nom, version, garder):
    fonction, _ = ESSAIS_FAITS[nom]
    boite = Boite(f"{nom}-{version}", f"{COURTS[nom]}{version.replace('bureau-', 'b').replace('.', '')}" if nom in COURTS else "")
    try:
        fonction(version, boite)
    except Exception as erreur:
        ou = [f"{Path(each.filename).name}:{each.lineno}" for each in traceback.extract_tb(erreur.__traceback__)]
        boite.echecs.append(f"ÉCHEC : {type(erreur).__name__} : {erreur} ({' > '.join(ou)})")
    if not garder and not boite.echecs:
        for place in [*BOITES.glob(f"{boite.nom}*"), *(BOITES.glob(f"{boite.court}*") if boite.court else [])]:
            effacer(place)
    return nom, version, boite


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    lu = argparse.ArgumentParser()
    lu.add_argument("--versions", default=",".join(dict.fromkeys([*ANCIENNES, *instances_0137.PUBLIEES, *bureaux.CODES_DES_BUREAUX, *mondes_anciens.JEUX, *mondes_anciens.AVEC_POUBELLE, raccourcis.ICI])))
    lu.add_argument("--seulement", default="")
    lu.add_argument("--sauf", default="", help="ces essais-là ne sont pas lancés")
    lu.add_argument("--partie", type=int, default=0)
    lu.add_argument("--coupures", type=int, default=3, help="combien de fois couper chaque rangement (essai « coupe »)")
    lu.add_argument("--garder", action="store_true")
    lu.add_argument("--nettoyer", action="store_true")
    lu.add_argument("--a-activer", action="store_true", help="aussi les essais qui attendent le code de la nouvelle version")
    lu.add_argument("--actuel", default="", help="le code de ce tag à la place de celui du dépôt")
    lu.add_argument("--court", action="store_true", help="seulement les notes et les échecs")
    choix = lu.parse_args()
    if choix.nettoyer:
        effacer(BOITES, tout=True)
        effacer(CODES, tout=True)
        return
    debut = time.time()
    partis = manquent()
    if partis:
        raise SystemExit(f"ARRÊT : il manque déjà des fichiers dans le projet : {partis}")
    banc.A_LA_PLACE = choix.actuel
    allers_retours.COUPURES = choix.coupures
    versions = choix.versions.split(",")
    partie = lambda n: 2 if n in allers_retours.NOMS_ICI else 3 if n in instances_0135.NOMS_ICI else 4 if n in instances_0136.NOMS_ICI else 5 if n in instances_0137.NOMS_ICI else 6 if n in instances_0138.NOMS_ICI else 7 if n in instances_0139.NOMS_ICI else 8 if n in bureaux.NOMS_ICI else 9 if n in mondes_anciens.NOMS_ICI else 10 if n in raccourcis.NOMS_ICI else 11 if n in nouveautes_0140.NOMS_ICI else 12 if n in aller_retour_0140.NOMS_ICI else 13 if n in mes_reglages_0141.NOMS_ICI else 1
    VRAIS = (10, 11, 12, 13)
    pas_pret = lambda n: attend(n) and not choix.a_activer
    sautes = choix.sauf.split(",") if choix.sauf else []
    inconnus = [n for n in sautes + (choix.seulement.split(",") if choix.seulement else []) if n not in ESSAIS_FAITS]
    if inconnus:
        raise SystemExit(f"essai inconnu : {', '.join(inconnus)}")
    voulus = [n for n in ESSAIS_FAITS if not pas_pret(n) and n not in sautes and (n in choix.seulement.split(",") if choix.seulement else (choix.partie == partie(n) or (choix.partie == 0 and partie(n) not in VRAIS)))]
    # Le code du dépôt, peut-être à moitié écrit : seulement pour les essais qui s'en servent.
    for version in ANCIENNES + instances_0137.PUBLIEES + bureaux.CODES_DES_BUREAUX + (mondes_anciens.JEUX + mondes_anciens.AVEC_POUBELLE if any(partie(n) == 9 for n in voulus) else []) + ([ACTUEL] if any(partie(n) in (2, 8, 9) or n in A_ACTIVER for n in voulus) else []):
        preparer(version)
    # Le code de chaque version est aussi le dossier courant du jeu lancé : ce qu'une adresse vide abîmerait se voit là, et dans le projet.
    codes = {n: photo(d) for n, d in banc._prets.items()}
    faire = [(n, v) for n in voulus for v in versions if v in (ESSAIS_FAITS[n][1] or ANCIENNES)]
    with ThreadPoolExecutor(ENSEMBLE) as fils:
        rendus = list(fils.map(lambda each: lancer(*each, choix.garder), faire))
    rates = 0
    abimes = {n: {k: v for k, v in changes(avant, photo(banc._prets[n])).items() if v} for n, avant in codes.items()}
    for quoi, vus in (("dans le code des versions", {n: v for n, v in abimes.items() if v}), ("dans le projet", manquent())):
        if vus:
            rates += 1
            dire(f"\nÉCHEC : des fichiers ont changé {quoi} : {vus}")
    for nom, version, boite in rendus:
        rates += len(boite.echecs)
        oks = [n for n in boite.notes if n.startswith("ok : ")]
        dire(f"\n=== {nom} · {version} : {len(oks)} vérifiés, {len(boite.echecs)} échec(s)")
        for ligne in boite.notes + boite.echecs:
            if not (choix.court and ligne.startswith("ok : ")):
                dire("  ", ligne)
    attendent = [n for n in ESSAIS_FAITS if pas_pret(n) and (n in choix.seulement.split(",") if choix.seulement else choix.partie in (0, partie(n)))]
    if attendent:
        dire(f"\nPas lancés, ils attendent le code de la {NOUVELLE} (--a-activer) : {', '.join(attendent)}")
    if sautes:
        dire(f"\nPas lancés (--sauf) : {', '.join(sautes)}")
    dire(f"\nRESULT: {len(rendus)} essais, {rates} échec(s), {time.time() - debut:.0f} s, mémoire {memoire()} %")
    sys.exit(1 if rates else 0)


if __name__ == "__main__":
    main()
