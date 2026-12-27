# Partie 6 du banc (essais.py --partie 6), 0.1.3.8 (#482) : le zip de tout OrbMeka, fait par le code du dépôt devant des données faites et jouées par de vraies versions
# publiées. Puis tout est perdu : sur un PC vide, « Réparer » reprend ce zip, et la vraie version d'avant rejoue dans ce qui revient.
import copy, zipfile
from banc import *
from instances_0136 import *
from instances_0137 import PUBLIEES

NOMS_ICI = ["zip"]
PUBLIEES_ICI = [v for v in PUBLIEES if v != "0.1.3.6"]


@essai("zip", PUBLIEES_ICI, attend="0.1.3.7", court="z")
def zip_(version, boite):
    """Le zip d'un vrai PC de joueur : exact ; les originaux intacts ; puis « Réparer » le reprend sur un PC vide, et à part."""
    p = anciens_mondes(boite, "0.1.3.5")
    *_, faite = ouvrir(boite, repondre(TOUT), version=version)
    boite.verifie(faite["ok"], f"la vraie {version} copie tous les mondes {faite.get('erreur', '')}".strip())
    mj = MonJeu(p, f"faite par la {version}")
    mj.version = version
    vivre(mj, version, False)
    mj.jeu(version, {"faire": "copier", "monde": "Accueil"})
    mj.controle(f"jouée en {version}", "dossiers")

    # Le launcher de la nouvelle version : l'endroit, puis le zip.
    donnees = boite.principal.parent
    ailleurs = sur(boite.place / "U")
    ailleurs.mkdir()
    avant = photo(donnees)
    note = "OrbMeka-bureau/instances/derniere-instance-ouverte.json"
    notee = lire(donnees / note)
    endroit = ailleurs / "Sauvegardes OrbMeka"
    pris, fait = boite.launcher(ACTUEL, appeler("zip_backup.gd", "set_place", ailleurs.as_posix()), appeler("zip_backup.gd", "make"))
    boite.verifie(pris["ok"] and pris.get("rendu") == "", f"l'endroit est retenu {pris.get('rendu') or pris.get('erreur', '')}".strip())
    if not boite.verifie(fait["ok"] and str(fait.get("rendu", "")).endswith(".zip"), f"le zip est fait {fait.get('erreur', '')}".strip()):
        return
    zip = Path(fait["rendu"])
    boite.verifie([f.name for f in endroit.iterdir()] == [zip.name], f"seulement lui à cet endroit : {zip.name}")
    a_part = lambda k: k.startswith(("OrbMeka/launcher/", "OrbMeka/logs", "OrbMeka-bureau/applications/launcher/", "OrbMeka-bureau/sauvegardes/", "OrbMeka-bureau/LISEZ-MOI.txt")) or "/launcher/ouverte-" in k

    def vue_seulement():
        """Une version ouverte pour la première fois note qu'elle l'a été (« vue », instances.gd : _note_seen) : cette ligne-là peut changer, rien d'autre."""
        la = lire(donnees / note)
        return la.get("vue") == numero(ACTUEL) and {**la, "vue": ""} == {**notee, "vue": ""}

    def bouges():
        return {q: [f for f in l if not a_part(f) and not (q == "changes" and f == note and vue_seulement())] for q, l in changes(avant, photo(donnees)).items()}
    bouge = bouges()
    boite.verifie(not any(bouge.values()), f"aucun original n'a changé {({k: v for k, v in bouge.items() if v}) or ''}".strip())
    boite.verifie(lire(mj.place / "instance.json")["version"] == version, f"« Mon jeu » est toujours en {version}")

    # Ce qui ne tenait pas à sa place dans le brouillon (adresses trop longues) est à part, et la liste dit d'où ça vient.
    # Lu par un autre programme : chaque fichier des mondes et des copies, à l'octet près (les dates : tests/sauvegarde_zip_test.gd).
    ici = {"OrbMeka/": "OrbMeka/", "OrbMeka-bureau/instances/": "instances/"}
    voulus = []
    for nom in avant:
        for debut, dedans_ in ici.items():
            reste = nom[len(debut):]
            if nom.startswith(debut) and not nom.endswith("/") and (reste.startswith(("mondes", "worlds")) or "/mondes" in reste or "/copie-des-mondes/" in reste or reste.endswith("instance.json")) and "launcher/" not in reste:
                voulus.append(dedans_ + reste)
    with zipfile.ZipFile(zip) as z:
        boite.verifie(z.testzip() is None, "un autre programme le relit en entier")
        a_leur_place = json.loads(z.read("sauvegarde.json"))["adresses_longues"]

        def dans_le_zip(nom):
            for numero_, vraie in a_leur_place.items():
                if nom.startswith(vraie + "/"):
                    return f"adresses-longues/{numero_}{nom[len(vraie):]}"
            return nom
        la = {i.filename for i in z.infolist()}
        manque = [n for n in voulus if dans_le_zip(n) not in la]
        faux = [n for n in voulus if n not in manque and z.read(dans_le_zip(n)) != long(donnees / (n if n.startswith("OrbMeka/") else "OrbMeka-bureau/" + n)).read_bytes()]
    boite.verifie(len(voulus) > 50 and not manque and not faux, f"les {len(voulus)} fichiers des mondes y sont, pareils {manque[:5] or faux[:5] or ''}".strip())
    encore = boite.launcher(ACTUEL, appeler("zip_backup.gd", "up_to_date"))[0]
    boite.verifie(encore["ok"] and encore["rendu"].get("path") == zip.as_posix(), "rien de changé : pas de nouveau zip")

    # Tout est perdu : un PC vide, et ce zip.
    with part(boite, "p", "PC vide") as neuf:
        sauve = sur(neuf.place / "U") / zip.name
        sauve.parent.mkdir()
        shutil.copyfile(long(zip), long(sauve))
        empreinte = hashlib.md5(sauve.read_bytes()).hexdigest()
        ouvrir(neuf)
        vu = neuf.launcher(ACTUEL, appeler("repair_elsewhere.gd", "examine", sauve.as_posix()))[0]
        neuf.verifie(vu["ok"] and vu["rendu"]["kind"] == "backup" and vu["rendu"]["worlds"] >= len(p.mondes) + len(mj.mondes), f"« Réparer » reconnaît la sauvegarde : {vu.get('rendu', vu)}"[:300])
        fait = neuf.launcher(ACTUEL, appeler("repair_elsewhere.gd", "bring", sauve.as_posix(), "Retrouvé"))[0]
        venues = [Path(c) for c in fait.get("rendu", {}).get("made", [])]
        neuf.verifie(len(venues) == 2 and not fait["rendu"]["left"], f"deux instances : {[v.name for v in venues]} {fait.get('erreur', '')} {fait['rendu'].get('left') or ''}".strip())
        neuf.verifie(hashlib.md5(sauve.read_bytes()).hexdigest() == empreinte, "le zip n'a pas changé")
        for quoi, source in (("OrbMeka", p), ("Mon jeu", mj)):
            la_ = [v for v in venues if v.name.endswith(quoi)]
            if not neuf.verifie(len(la_) == 1, f"« {quoi} » est revenu"):
                continue
            revenue = Instance(neuf, ACTUEL, la_[0])
            revenue.mondes, revenue.copies, revenue.marque = copy.deepcopy(source.mondes), source.copies.copy(), 700
            revenue.controle(f"« {quoi} » revenu", "dossiers")
            revenue.jeu(ACTUEL, revenue.joue("Accueil"))
            revenue.controle(f"« {quoi} » rejoué", "dossiers")

        # À part : la copie réparée à côté, rien dans le jeu.
        combien = photo(neuf.instances)
        fait = neuf.launcher(ACTUEL, appeler("repair_elsewhere.gd", "bring_apart", sauve.as_posix()))[0]
        poses = fait.get("rendu", {}).get("made", [])
        neuf.verifie(len(poses) == 1 and Path(poses[0]).parent == sauve.parent, f"à part, à côté du zip : {poses} {fait.get('erreur', '')}".strip())
        plus = {q: [f for f in l if "/launcher/ouverte-" not in f] for q, l in changes(combien, photo(neuf.instances)).items()}
        neuf.verifie(not any(plus.values()), f"rien de plus dans le jeu {({k: v[:4] for k, v in plus.items() if v}) or ''}".strip())
        if poses:
            mondes = lambda d, debut: {k[len(debut):]: v for k, v in photo(Path(d)).items() if k.startswith(debut) and k.endswith((".bin", "joueur.json", "objets.json")) and "/mondes/" in k}
            for vrai, copie in (("OrbMeka/", "OrbMeka/"), ("OrbMeka-bureau/instances/", "instances/")):
                voulu, vus = mondes(donnees, vrai), mondes(poses[0], copie)
                perdus = [k for k, v in voulu.items() if vus.get(k) != v]
                neuf.verifie(len(voulu) > 5 and not perdus, f"« {copie} » à part : ses {len(voulu)} fichiers de mondes sont les mêmes {perdus[:4] or ''}".strip())
    boite.verifie(not any(bouges().values()), "à la fin, les originaux n'ont toujours pas changé")
