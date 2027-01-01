# Partie 9 du banc (essais.py --partie 9), 0.1.3.11 (#492) : un monde des « Anciennes versions du jeu » (dossier OrbMeka) mis à la Poubelle par OrbMeka Bureau, puis repris.
# - « ancien-monde » : les mondes d'une vraie ancienne version. Pendant l'absence, cette version et toutes les suivantes s'ouvrent et jouent : jamais refait vide. Au retour,
#   toutes le revoient entier, à sa place.
# - « ancien-ouvert » : la vraie version est ouverte : refusé, rien ne bouge.
# - « ancien-bureau » : les vrais anciens bureaux devant cette Poubelle : ils ne le remettent pas ailleurs, ne l'effacent pas, même des mois après.
# - « bureau-connait » : les bureaux publiés qui savent le reprendre (à partir du 0.3) le remettent exactement à sa place, même jeté par le nouveau.
# - « poubelle-joueurs » (#271) : un monde jeté par un joueur, sa note en plus, devant les vrais anciens bureaux.
# Règle de l'utilisateur : un seul de ces essais raté, et old_worlds.gd passe à ALLOWED := false.
from banc import *
import bureaux

NOMS_ICI = ["ancien-monde", "ancien-ouvert", "ancien-bureau", "bureau-connait", "poubelle-joueurs"]
# 0.0.5.19 : la dernière qui ne connaît pas « folder ». 0.0.5.20 à 0.1.3.3 : celles qui refont vide un monde listé sans dossier.
JEUX = ["0.0.5.19", "0.0.5.20", "0.0.6", "0.0.8.115", "0.1.2.6", "0.1.3.2", "0.1.3.3", "0.1.3.5"]
# Ceux d'avant OrbMeka Bureau, dans le jeu lui-même : la même Poubelle.
AVEC_POUBELLE = list(dict.fromkeys(["0.1.3.6", "0.1.3.7", "0.1.3.8", "0.1.3.9", "0.1.3.10", *bureaux.JEUX_DES_BUREAUX]))
# Ceux dont le bureau sait reprendre un monde des « Anciennes versions du jeu » (trash_bin.gd : OLD_HOME, à partir du bureau 0.3).
CONNAISSENT = [code for bureau, code in bureaux.BUREAUX.items() if code in AVEC_POUBELLE and not plus_vieille(bureau, "0.3")]
LISTER = {"faire": "lister"}


def avec_listes(version):
    return not plus_vieille(version, "0.0.6")


def avec_copies(version):
    return not plus_vieille(version, "0.1.3.2")


class Dossier:
    """Le faux dossier OrbMeka d'une boîte, et ses mondes."""
    def __init__(self, boite, version):
        self.boite, self.version = boite, version
        self.la = boite.principal
        self.noms = ["Avant", "Milieu", "Après"]
        faire = [{"faire": "creer", "nom": n, "graine": 100 + i} for i, n in enumerate(self.noms)]
        faire += [{"faire": "jouer", "monde": n, "marque": i + 1} for i, n in enumerate(self.noms)]
        if avec_copies(version):
            faire.append({"faire": "copier", "monde": "Milieu"})
        if avec_listes(version):
            self.noms += ["Secret", "Vieux"]
            faire += [{"faire": "creer", "nom": n, "graine": 9} for n in ("Secret", "Vieux")] + [{"faire": "jouer", "monde": n, "marque": 7} for n in ("Secret", "Vieux")]
            faire += [{"faire": "ranger", "monde": "Milieu", "sous_dossier": "Souvenirs"}, {"faire": "deplacer", "monde": "Secret", "liste": "secure"},
                      {"faire": "deplacer", "monde": "Vieux", "liste": "versions"}, {"faire": "ranger", "monde": "Vieux", "sous_dossier": "Première"}]
        rendus = boite.jeu(version, *faire)
        boite.verifie(all(r["ok"] for r in rendus), f"{len(self.noms)} mondes faits et joués par la vraie {version} {[r.get('erreur') for r in rendus if not r['ok']] or ''}".strip())
        # Encore une fois : ce qu'elle range toute seule est fait.
        boite.jeu(version, LISTER)
        self.ids = {v[1]: v[0] for v in mondes_du_disque(self.la).values()}

    def photo(self):
        """Tout le dossier, sauf les journaux, les effets, ce que notent les programmes, et « NE PAS SUPPRIMER.txt », que chaque version récrit à sa façon en s'ouvrant."""
        return {k: v for k, v in photo(self.la).items() if not k.startswith(("logs", "shader_cache", "vulkan", "launcher", "NE PAS SUPPRIMER.txt"))}

    def pareil(self, avant, quand):
        vus = {k: v[:4] for k, v in changes(avant, self.photo()).items() if v}
        return self.boite.verifie(not vus, f"{quand} : {len(avant)} fichiers, à l'octet près {vus or ''}".strip())

    def montre(self, version):
        """{nom: (liste, sous-dossier, empreintes)} que voit cette version, et ce qu'elle dit d'anormal."""
        vue = self.boite.jeu(version, LISTER)[0]
        mondes, dits = {}, []
        for liste, dedans_ in vue["listes"].items():
            dits += [dedans_[k] for k in ("illisible", "repare") if dedans_[k]]
            for m in dedans_["mondes"]:
                mondes[m["nom"]] = (liste, m["sous_dossier"], m["empreintes"])
        return mondes, dits

    # Le code du dépôt, en OrbMeka Bureau.
    def bureau(self, *actions):
        with bureaux.au_bureau(self.boite):
            return self.boite.jeu(ACTUEL, *actions)

    def supprimer(self, nom):
        rendu = self.bureau({"faire": "vieux_supprimer", "monde": nom})[0]
        return self.boite.verifie(rendu["ok"], f"« {nom} » va à la Poubelle {rendu.get('erreur', '')}".strip())

    def remettre(self, nom):
        rendu = self.bureau({"faire": "vieux_remettre", "monde": nom})[0]
        return self.boite.verifie(rendu["ok"] and not rendu["erreur"], f"« {nom} » revient {rendu.get('erreur', '')}".strip())

    def absent(self, nom, quand):
        refait = [k for k, v in mondes_du_disque(self.la).items() if v[0] == self.ids[nom] or v[1] == nom]
        lignes = [f for f in ("worlds.json", "mondes-securises.json", "mondes-versions.json") if (self.la / f).exists() and any(l["id"] == self.ids[nom] for l in lire(self.la / f)["worlds"])]
        return self.boite.verifie(not refait and not lignes, f"{quand} : « {nom} » n'est ni refait vide, ni dans une liste {refait or ''} {lignes or ''}".strip())


# Les fichiers d'un monde qui font le monde ; monde.json et ses à-côtés peuvent être complétés par une version plus récente qui l'ouvre.
def a_lui(empreintes):
    return {k: v for k, v in empreintes.items() if not k.startswith(("monde.json", "statistiques.json"))}


@essai("ancien-monde", JEUX, court="am")
def ancien_monde(version, boite):
    """Chaque monde part et revient ; pendant l'absence de l'un, toutes les versions suivantes s'ouvrent et jouent."""
    d = Dossier(boite, version)
    vu, _ = d.montre(version)
    boite.verifie(set(vu) == set(d.noms), f"la {version} voit {sorted(vu)}")
    avant = d.photo()

    # 1. Un aller et retour chacun, avec seulement cette version au milieu.
    for nom in d.noms:
        d.supprimer(nom)
        d.absent(nom, "parti")
        pendant, dits = d.montre(version)
        boite.verifie(set(pendant) == set(d.noms) - {nom} and not dits, f"la {version} s'ouvre sans « {nom} » : {sorted(pendant)} {dits or ''}".strip())
        d.absent(nom, f"la {version} ouverte")
        d.remettre(nom)
        d.pareil(avant, f"« {nom} » revenu")
    boite.verifie(d.montre(version)[0] == vu, f"la {version} revoit tout, comme avant")

    # 2. Le même part ; cette version et toutes les suivantes s'ouvrent, jouent un autre monde et en font un neuf.
    suivantes = [v for v in JEUX if not plus_vieille(v, version)]
    choisis = ["Milieu"] + (["Vieux"] if avec_listes(version) else [])
    for nom in choisis:
        d.supprimer(nom)
    for v in suivantes:
        # Un monde neuf, seulement par la plus ancienne : elle ne lirait plus une liste avec un terrain d'après elle, Poubelle ou pas.
        neuf = [{"faire": "creer", "nom": "Neuf", "graine": 5}, {"faire": "jouer", "monde": "Neuf", "marque": 3}] if v == version else []
        rendus = boite.jeu(v, LISTER, *neuf, {"faire": "renommer", "monde": "Neuf", "nom": f"Neuf {v}"}, {"faire": "renommer", "monde": f"Neuf {v}", "nom": "Neuf"})
        boite.verifie(all(r["ok"] for r in rendus), f"la {v} joue pendant ce temps {[r.get('erreur') for r in rendus if not r['ok']] or ''}".strip())
        for nom in choisis:
            d.absent(nom, f"la {v} a joué")
    for nom in choisis:
        d.remettre(nom)
    entier = lambda la, nom: la is not None and a_lui(la[2]) == a_lui(vu[nom][2])
    for tour, v in enumerate([version] + suivantes[::-1] + suivantes):
        pendant, dits = d.montre(v)
        if tour and version == "0.0.5.19" == v:
            # La 0.0.5.20 a donné aux dossiers le nom des mondes : la 0.0.5.19 ne les trouve plus, jamais supprimés ou pas. Ni mieux, ni pire pour celui qui revient.
            pareils = [entier(pendant.get(nom), nom) for nom in ("Avant", "Milieu", "Après")]
            boite.verifie(len(set(pareils)) == 1, f"la {v}, après une plus récente : « Milieu » comme les autres, qui n'ont jamais bougé {pareils}")
            boite.note(f"LIMITE d'avant : la {v}, rouverte après une version plus récente, ne retrouve aucun dossier (entiers : {pareils})")
            continue
        for nom in choisis:
            la = pendant.get(nom)
            boite.verifie(entier(la, nom) and (not avec_listes(v) or la[:2] == vu[nom][:2]),
                          f"la {v} revoit « {nom} » entier, à sa place {'' if la is None else la[:2]} {dits or ''}".strip())
    if version == "0.0.5.19":
        return
    for nom in choisis:
        fois = [k for k, v in mondes_du_disque(d.la).items() if v[0] == d.ids[nom] and "/copies/" not in k]
        boite.verifie(len(fois) == 1, f"« {nom} » est sur le disque une seule fois : {fois}")
    partie = boite.jeu(version, {"faire": "jouer", "monde": "Milieu", "marque": 8})[0]
    boite.verifie(partie["ok"] and partie["position_avant"] == 2 and partie["marques"][-1] == f"essai-{version}-8" and len(partie["marques"]) == 2, f"rejoué en {version}, sa partie continue : {partie.get('marques')}")


@essai("ancien-ouvert", JEUX, court="ao")
def ancien_ouvert(version, boite):
    """La vraie version tourne, sous son nom puis sous un autre : rien ne part, rien ne revient."""
    d = Dossier(boite, version)
    d.montre(version)
    avant = d.photo()

    def pendant(programme, faire):
        signe, fin = boite.place / "ouvert.txt", boite.place / "fini.txt"
        for f in (signe, fin):
            f.unlink(missing_ok=True)
        rendus = []
        fil = threading.Thread(target=lambda: rendus.extend(boite.jeu(version, LISTER, {"faire": "attendre", "signe": signe.as_posix(), "fin": fin.as_posix()}, programme=programme)))
        fil.start()
        debut = time.time()
        while not signe.exists() and time.time() - debut < 60:
            time.sleep(0.1)
        try:
            boite.verifie(signe.exists(), f"la {version} est ouverte")
            faire()
        finally:
            fin.write_text("")
            fil.join(70)
        boite.verifie(len(rendus) == 2 and rendus[1]["ok"], "elle se ferme seule")

    def refuse(action, quand):
        rendu = d.bureau(action)[0]
        boite.verifie(not rendu["ok"] and rendu["erreur"] == "Le jeu est ouvert : ferme-le d'abord.", f"{quand} : refusé, « {rendu['erreur']} »")

    def journal_tenu():
        """Sous un autre nom, seul son journal la trahit : Windows doit refuser de le renommer (old_worlds.gd : _log_held). Le programme d'essai ne peut pas le regarder lui-même."""
        journal = sur(d.la / "logs" / "godot.log")
        try:
            os.rename(journal, sur(d.la / "logs" / "essai.log"))
            os.rename(d.la / "logs" / "essai.log", journal)
            tenu = False
        except OSError:
            tenu = True
        boite.verifie(tenu, f"la {version} tient son journal ouvert")

    programme = poser_programme(boite.place / "Jeux", "OrbMeka.exe")
    pendant(programme, lambda: (refuse({"faire": "vieux_supprimer", "monde": "Milieu"}, "supprimer"), journal_tenu()))
    d.pareil(avant, "refusé")
    d.supprimer("Milieu")
    pendant(programme, lambda: refuse({"faire": "vieux_remettre", "monde": "Milieu"}, "reprendre"))
    d.absent("Milieu", "encore à la Poubelle")
    d.remettre("Milieu")
    d.pareil(avant, "revenu")


@essai("ancien-bureau", [v for v in AVEC_POUBELLE if v not in CONNAISSENT], court="ab")
def ancien_bureau(version, boite):
    """La vraie Poubelle d'un ancien bureau : elle montre un dossier inconnu, et n'y touche pas."""
    d = Dossier(boite, "0.1.3.5")
    d.montre("0.1.3.5")
    avant = d.photo()
    d.supprimer("Milieu")
    d.supprimer("Vieux")
    contenu = boite.principal.parent / "OrbMeka-bureau" / "applications" / "poubelle" / "contenu"
    mis = photo(contenu)
    sans = d.photo()
    boite.verifie(len(mondes_du_disque(contenu)) >= 2, f"deux mondes dans la Poubelle : {list(mondes_du_disque(contenu))}")

    def vieux(*actions):
        # Avant la 0.1.3.9, le bureau est dans le jeu.
        if a_un_bureau(version):
            with bureaux.au_bureau(boite):
                return boite.jeu(version, *actions)
        return boite.jeu(version, *actions, instance="")

    def intact(quand):
        vus = {k: v[:4] for k, v in changes(mis, photo(contenu)).items() if v}
        boite.verifie(not vus, f"{quand} : la Poubelle, à l'octet près {vus or ''}".strip())
        d.pareil(sans, quand)

    vue = vieux({"faire": "vieux_poubelle"})[0]["choses"]
    boite.note(f"la {version} montre : {[(c['name'], c['kind'], c['days_left']) for c in vue]}")
    boite.verifie(len(vue) == 2 and all(c["kind"] == "" and c["name"] == "OrbMeka Bureau 0.3 ou plus" for c in vue), "deux dossiers inconnus, qui disent quel bureau il faut")
    intact("regardée")
    for chose in vue:
        rendu = vieux({"faire": "appeler", "script": "trash_bin.gd", "fonction": "restore", "avec": [chose["id"]]})[0]
        boite.verifie(rendu.get("rendu") == "", f"« Reprendre » refusé : « {rendu['erreur']} »")
    page = vieux({"faire": "vieux_page"})[0]["lignes"]
    boite.verifie(len(page) == 2 and not any(l["remettre"] or l["effacer"] for l in page), f"sa vraie page ne propose ni de les remettre, ni de les effacer {page}")
    intact("« Reprendre »")
    vieux({"faire": "vieux_vider"})
    intact("« Vider »")
    for jours in (61, 62, 100, 101, 400, 402):
        vieux({"faire": "vieux_ouverture", "jours": jours})
    intact("ouverte 61 à 402 jours après")
    regard = vieux({"faire": "regarder"})[0]
    boite.verifie(regard["ok"] and not regard["touches"], f"« Réparer » n'y touche pas {regard.get('touches') or ''}".strip())
    boite.note(f"« Réparer » de la {version} dit : {[v['words'] for v in regard['vu']] or 'rien'}")
    if a_un_bureau(version):
        with bureaux.au_bureau(boite):
            boite.jeu(version, {"faire": "ecran_ouvrir"})
        intact("son bureau ouvert")
    d.remettre("Vieux")
    d.remettre("Milieu")
    d.pareil(avant, "tout est revenu")
    boite.verifie(not list(contenu.iterdir()), "la Poubelle est vide")


@essai("bureau-connait", CONNAISSENT, court="bc")
def bureau_connait(version, boite):
    """Un bureau publié qui sait les reprendre, devant deux mondes jetés par le nouveau : il les montre, les garde, et les remet exactement à leur place."""
    d = Dossier(boite, "0.1.3.5")
    d.montre("0.1.3.5")
    avant = d.photo()
    vu = d.montre("0.1.3.5")[0]
    d.supprimer("Milieu")
    d.supprimer("Vieux")
    contenu = boite.principal.parent / "OrbMeka-bureau" / "applications" / "poubelle" / "contenu"
    sans = d.photo()

    def vieux(*actions):
        with bureaux.au_bureau(boite):
            return boite.jeu(version, *actions)

    vue = vieux({"faire": "vieux_poubelle"})[0]["choses"]
    boite.verifie(sorted(c["name"] for c in vue) == ["Milieu", "Vieux"] and not any(c["damaged"] for c in vue), f"la {version} montre les deux, par leur nom {[(c['name'], c['kind']) for c in vue]}")
    page = vieux({"faire": "vieux_page"})[0]["lignes"]
    boite.verifie(len(page) == 2 and all(l["remettre"] for l in page), f"sa vraie page propose de les remettre {page}")
    vieux({"faire": "vieux_ouverture", "jours": 30})
    regard = vieux({"faire": "regarder"})[0]
    boite.verifie(regard["ok"] and not regard["touches"], f"« Réparer » n'y touche pas {regard.get('touches') or ''}".strip())
    boite.verifie(len(mondes_du_disque(contenu)) >= 2, "trente jours après, ils y sont toujours")
    d.pareil(sans, "regardée, ouverte et réparée")
    for nom in ("Vieux", "Milieu"):
        rendu = vieux({"faire": "vieux_remettre", "monde": nom})[0]
        boite.verifie(rendu["ok"] and not rendu["erreur"], f"la {version} remet « {nom} » {rendu.get('erreur', '')}".strip())
    d.pareil(avant, "tout est revenu")
    boite.verifie(not list(contenu.iterdir()), "la Poubelle est vide")
    boite.verifie(d.montre("0.1.3.5")[0] == vu, "la 0.1.3.5 revoit tout, comme avant")
    # Et le nouveau bureau n'y touche à rien.
    regard = d.bureau({"faire": "regarder"})[0]
    boite.verifie(regard["ok"] and not regard["touches"], f"« Réparer » du nouveau n'y touche pas {regard.get('touches') or ''}".strip())


@essai("poubelle-joueurs", [v for v in AVEC_POUBELLE if not plus_vieille(v, "0.1.3.9")], court="pj")
def poubelle_joueurs(version, boite):
    """Deux joueurs ; un monde jeté par le nouveau bureau porte un numéro de joueur : l'ancien bureau le montre, le garde, et le remet."""
    with bureaux.au_bureau(boite):
        faite = boite.fait(ACTUEL, {"faire": "instance_creer", "nom": "Essai", "version": numero(ACTUEL)})
        la = Path(faite["chemin"])
        rendu = boite.jeu(ACTUEL, {"faire": "appeler", "script": "instances.gd", "fonction": "add_player", "avec": ["Léa"]})[0]
        boite.verifie(bool(rendu.get("rendu")), f"deux joueurs {rendu.get('erreur') or ''}".strip())
    for nom, marque in (("Plage", 1), ("Reste", 2)):
        boite.jeu(ACTUEL, {"faire": "creer", "nom": nom, "graine": 4}, {"faire": "jouer", "monde": nom, "marque": marque}, instance=la)
    avant = {k: v for k, v in photo(la / "mondes").items()}
    rendu = boite.jeu(ACTUEL, {"faire": "jeter", "monde": "Plage"}, instance=la)[0]
    boite.verifie(rendu["ok"], f"« Plage » à la Poubelle {rendu.get('erreur', '')}".strip())
    contenu = boite.principal.parent / "OrbMeka-bureau" / "applications" / "poubelle" / "contenu"
    joueur = lambda: [lire(f).get("joueur") for f in contenu.glob("*/.poubelle.json")]
    note = joueur()
    boite.verifie(len(note) == 1 and bool(note[0]), "sa note dit à quel joueur il est")
    with bureaux.au_bureau(boite):
        vue = boite.jeu(version, {"faire": "vieux_poubelle"}, {"faire": "vieux_ouverture"}, {"faire": "vieux_ouverture", "jours": 61})[0]["choses"]
        boite.verifie([(c["name"], c["kind"], c["damaged"]) for c in vue] == [("Plage", "monde", False)], f"la {version} le montre comme avant {[(c['name'], c['kind']) for c in vue]}")
        boite.verifie(joueur() == note, "elle récrit sa note : le joueur y est toujours")
        boite.fait(version, {"faire": "vieux_remettre", "monde": "Plage"})
    apres = photo(la / "mondes")
    vus = {k: v for k, v in changes(avant, apres).items() if v}
    boite.verifie(not vus and not list(contenu.iterdir()), f"remis à sa place, à l'octet près {vus or ''}".strip())
