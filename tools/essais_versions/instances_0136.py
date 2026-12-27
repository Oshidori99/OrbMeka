# Partie 4 du banc (essais.py --partie 4), 0.1.3.6 : « Mon jeu » (#448), les dossiers « Non » (#449), la Poubelle (#444) et « Réparer » (#450), devant les vraies
# anciennes versions du jeu. Les mondes du dossier OrbMeka ne bougent jamais ; l'organisation reste au numéro 1 : les launchers de la 0.1.3.3, de la 0.1.3.4 et de la
# 0.1.3.5 voient les mêmes instances, et y touchent.
# - « …-vieux » : ce que la 0.1.3.6 écrit, posé à la main d'après sa conception, puis seulement de vraies anciennes versions. Se lance sans son code.
# - les autres (attend) : le code du dépôt, sur son vrai écran de départ (conduite.gd : ecran_…), puis les anciennes versions, puis lui de nouveau.
# « Principal » : le dossier OrbMeka, avec le même registre que les instances (allers_retours.py) : ce que chaque monde doit contenir, partie par partie.
import copy
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager

from allers_retours import COMMUN, VIEUX, Instance, Monde, compte_final, dossier_copies, places_gardees, ranger_en_dossiers, remplir, vivre
from banc import *
from instances_0135 import JEUX, JEUX_ICI, Nouvelle, dans_l_instance, deux_mondes, installer_faux, rejouer

# La Poubelle, à côté d'OrbMeka (trash_bin.gd : folder).
BAC = "OrbMeka-bureau/applications/poubelle/contenu"
NOMS_ICI = ["mj-vieux", "non-vieux", "bac-vieux", "naitre", "amener", "depart", "copier", "revoir", "monter", "non", "bac", "reparer"]
DERNIERE = "0.1.3.6"
# Au-delà de 221 lettres d'adresse (avec la place d'un nom de 48 lettres), un monde copié va directement dans mondes/ (world_folders.gd : too_deep). D'où
# les boîtes au nom très court (essai(…, court=)), et ce sous-dossier de « Versions sécurisées ».
ADRESSE = 221
AVANT = "Avant"
# Le même code sous le numéro d'après : un programme plus récent.
APRES = "{}.{}".format(*(lambda debut, lot: (debut, int(lot) + 1))(*NOUVELLE.rsplit(".", 1)))
MON_JEU = "Mon jeu"
# « Copier tous tes mondes », ou « Copier ton monde » s'il n'en manque qu'un.
TOUT = "Copier to"
# « Mon jeu » en préparation : un nom que personne ne regarde.
BROUILLON = ".mon-jeu-"
# Celles qui ont un launcher et des instances.
LAUNCHERS = ["0.1.3.5", "0.1.3.4", "0.1.3.3"]
# Ce que le launcher garde le droit d'écrire dans OrbMeka : journaux, liens et versions du jeu, effets préparés, et son texte.
A_COTE = ("logs/", "launcher/", "shader_cache/", "vulkan/", "NE PAS SUPPRIMER.txt")
# Où vont les mondes de « remplir » dans de vrais dossiers.
PLACES = {"Accueil": "", "Été à la mer": "Vacances_ été", "Coffre": "Sécurisés", "Ancien": "Versions sécurisées", "Vieux jeu": f"Versions sécurisées/{AVANT}", "Exception": "", "Tout neuf": ""}
# Une clé qu'aucune version ne connaît : elle doit rester partout.
DEMAIN = {"cle_de_demain": {"gardée": True}}


# --- Outils ---

def lu(chemin):
    """Un fichier peut manquer, ou être coupé (programme tué) : {}."""
    try:
        return lire(chemin)
    except (OSError, ValueError):
        return {}


@contextmanager
def part(boite, lettre, quand):
    """Un cas d'un essai, dans sa propre boîte ; ce qui s'y passe revient dans l'essai."""
    ici = Boite(f"{boite.nom}-{lettre}", f"{boite.court}{lettre}" if boite.court else "")
    try:
        yield ici
    finally:
        boite.notes += [f"ok : {quand} · {n[5:]}" if n.startswith("ok : ") else f"{quand} · {n}" for n in ici.notes]
        boite.echecs += [f"{e} [{quand}]" for e in ici.echecs]


class Principal(Instance):
    """Le dossier OrbMeka : trois listes. Une version y est lancée par un launcher, sinon la dernière instance choisie s'ouvrirait à la place."""
    def __init__(self, boite, version):
        super().__init__(boite, version, boite.principal)

    @property
    def dans(self):
        return ""

    def compter(self, quand, vrais, exact):
        pass

    def ailleurs(self, boite):
        shutil.copytree(long(self.place), long(sur(boite.principal)), ignore=lambda place, noms: [n for n in noms if n in ("logs", "launcher", "shader_cache", "vulkan")], dirs_exist_ok=True)
        autre = Principal(boite, self.version)
        autre.mondes, autre.copies, autre.marque = copy.deepcopy(self.mondes), self.copies.copy(), self.marque
        return autre


def coffre(boite):
    return {k: v for k, v in photo(boite.principal).items() if not k.startswith(A_COTE)}


def intact(boite, avant, quand):
    """Dans OrbMeka, pas un monde ni une liste n'a changé, pas un octet ; le reste (réglages) : seulement dit."""
    apres = coffre(boite)
    vu = {quoi: [f for f in liste if f.startswith(("mondes", "worlds"))] for quoi, liste in changes(avant, apres).items()}
    autres = {quoi: [f for f in liste if not f.startswith(("mondes", "worlds"))] for quoi, liste in changes(avant, apres).items()}
    # Un dossier vide que le jeu prépare : rien à dire.
    if any(v for v in autres.values() if v != ["parametres/"]):
        boite.note(f"{quand} : à côté des mondes, dans OrbMeka : { {k: v for k, v in autres.items() if v} }")
    return boite.verifie(not any(vu.values()), f"{quand} : OrbMeka intact, mondes et listes ({len(avant)} fichiers) { {k: v for k, v in vu.items() if v} or ''}".strip())


def racine(boite):
    return boite.instances


def marquees(boite):
    """Les instances marquées « par défaut », où qu'elles soient rangées ; jamais à travers un lien."""
    vues = []
    for place, noms, fichiers in os.walk(racine(boite)):
        if "instance.json" in fichiers:
            noms.clear()
            # Un brouillon laissé par un programme tué : aucune version ne le montre.
            if not Path(place).name.startswith(".") and lu(Path(place) / "instance.json").get("par_defaut") is True:
                vues.append(Path(place))
    return vues


def seule_marquee(boite, quand):
    vues = marquees(boite)
    boite.verifie(len(vues) == 1, f"{quand} : une seule « Mon jeu » {[v.name for v in vues] if len(vues) != 1 else ''}".strip())
    if not vues:
        raise RuntimeError(f"{quand} : pas de « Mon jeu » dans {sorted(d.name for d in racine(boite).iterdir()) if racine(boite).exists() else 'rien'}")
    return vues[0]


def ouvrir(boite, *etapes, version=ACTUEL, **plus):
    """Un double-clic : ce programme s'ouvre tout seul, puis ces étapes sur son écran."""
    return boite.jeu(version, {"faire": "ecran_ouvrir"}, *etapes, **plus)


def repondre(*mots, **plus):
    return {"faire": "ecran_repondre", "mots": list(mots)} | plus


def cliquer(quoi):
    return {"faire": "ecran_cliquer", "quoi": quoi}


def appeler(script, fonction, *avec, lire_aussi=()):
    return {"faire": "appeler", "script": script, "fonction": fonction, "avec": list(avec), "lire": list(lire_aussi)}


def posee(vue):
    """La question sur les anciens mondes est à l'écran."""
    mots = vue.get("question", [])
    return all(any(m.startswith(debut) for m in mots) for debut in (TOUT, "Choisir lesquels", "Plus tard"))


def dedans(boite, vue, mj, quand):
    return boite.verifie(vue["ok"] and vue["choisie"] == vue["ici"] == mj.as_posix() and Path(vue["donnees"]).resolve() == mj.resolve(),
                         f"{quand} : le programme est dans « {mj.name} » {'' if vue.get('ici') == mj.as_posix() else (vue.get('choisie'), vue.get('ici'), vue.get('dit_instances'), vue.get('erreur'))}".strip())


def anciens_mondes(boite, version):
    """Ce qu'un joueur a dans OrbMeka avant la 0.1.3.6 : sept mondes faits et joués par V, dans ses trois listes, avec des sous-dossiers."""
    p = remplir(boite, version, Principal(boite, version), AVANT)
    p.controle(f"OrbMeka, fait en {version}")
    return p


class MonJeu(Instance):
    """« Mon jeu », et ce qu'elle doit contenir : une copie de chaque monde d'OrbMeka."""
    def __init__(self, p, quand):
        super().__init__(p.boite, ACTUEL, seule_marquee(p.boite, quand))
        self.mondes, self.marque = copy.deepcopy(p.mondes), 500
        # Le jeu y passe par son lien.
        lien = self.boite.principal / "launcher" / "liens" / "12345678" / SUITE / "mondes" / max(PLACES.values(), key=len)
        if len(lien.as_posix()) + 49 > ADRESSE:
            raise RuntimeError(f"adresse d'essai trop longue pour garder les places : {len(lien.as_posix()) + 49}")

    def noms_presents(self):
        return [self.mondes[k].nom for k in self.disque()[0] if k in self.mondes]

    def partielle(self, quand):
        """Copie coupée : ce qui y est, y est entier et une seule fois ; le reste manque encore."""
        vivants, _ = self.disque()
        faux = [f"« {self.mondes[k].nom} » : {vivants[k]}" for k in vivants if k in self.mondes and (len(vivants[k]) != 1 or vivants[k][0][2] != self.mondes[k].marques)]
        faux += [f"inconnu : {v}" for k, v in vivants.items() if k not in self.mondes]
        self.boite.verifie(not faux, f"{quand} : {len(vivants)} mondes sur {len(self.mondes)} déjà copiés, tous entiers {faux or ''}".strip())

    def complete(self, p, quand, joues=()):
        """Chaque monde une fois, à sa place, avec les mêmes fichiers et les mêmes réglages (sauf ceux rejoués depuis)."""
        self.controle(quand, "dossiers")
        apres = self.contenu()
        # « attributs » vide ou absent : pareil pour toutes les versions.
        voulu = {k: {c: v for c, v in contenu.items() if (c, v) != ("réglage attributs", {})} for k, contenu in p.contenu().items() if k not in joues}
        faux = self.ecarts(voulu, apres)
        self.boite.verifie(not faux, f"{quand} : mêmes fichiers et mêmes réglages que dans OrbMeka" + "".join(f"\n        - {f}" for f in faux))
        vue = {self.mondes[k].nom: v[1] for k, v in self.montre(ACTUEL)[0].items() if k in self.mondes}
        self.boite.verifie(vue == {n: p_ for n, p_ in PLACES.items()}, f"{quand} : chaque monde à sa place {vue if vue != PLACES else ''}".strip())


def tout_copier(p, *avant):
    """La question, « Copier tous tes mondes », et le contrôle de ce qui est arrivé."""
    *_, faite = ouvrir(p.boite, *avant, repondre(TOUT))
    p.boite.verifie(faite["ok"], f"« Copier tous tes mondes » {faite.get('erreur', '')}".strip())
    mj = MonJeu(p, "copier tous")
    mj.complete(p, "tout copié")
    return mj


def garder_des_cles(boite, place):
    """Des clés inconnues dans les deux fichiers ; rend de quoi vérifier que rien ne se perd (sauf la version, l'instance choisie, et ce que la version ouverte tient à jour)."""
    note, choix = Path(place) / "instance.json", racine(boite) / "derniere-instance-ouverte.json"
    ecrire(note, lire(note) | DEMAIN)
    ecrire(choix, lu(choix) | DEMAIN)
    voulues = {k: lire(note).get(k) for k in ("par_defaut", "anciens_mondes", "creation", *DEMAIN)}

    def verifier(ou, quand):
        la = lu(Path(ou) / "instance.json")
        faux = {k: la.get(k, "partie") for k, v in voulues.items() if la.get(k) != v}
        boite.verifie(not faux and lu(choix).get("cle_de_demain") == DEMAIN["cle_de_demain"], f"{quand} : « par_defaut » et les clés inconnues gardées {faux or ''}".strip())
    return verifier


# --- 1. Posé à la main, puis seulement de vraies anciennes versions ---

class Faite(Nouvelle):
    """« Mon jeu » comme l'écrira la 0.1.3.6 (conception), avec des versions du jeu dedans."""
    def __init__(self, boite, faite):
        super().__init__(faite, MON_JEU, DERNIERE)
        note = self.place / "instance.json"
        ecrire(note, lire(note) | {"version": DERNIERE, "par_defaut": True, "anciens_mondes": "copies"} | DEMAIN)
        self.version = DERNIERE
        self.cles = {k: v for k, v in lire(note).items() if k != "version"}
        self.choix = racine(boite) / "derniere-instance-ouverte.json"
        self.commun = {"mon_jeu": MON_JEU, "vue": DERNIERE, "programme": DERNIERE} | DEMAIN
        ecrire(self.choix, lu(self.choix) | {"choisie": MON_JEU} | self.commun)

    # Le bouton « Changer de version » n'existe que dans les launchers de la 0.1.3.3 et de la 0.1.3.4.
    def demander(self, launcher, action, tuer):
        return Instance.demander(self, launcher, action, tuer) if launcher == "0.1.3.5" else super().demander(launcher, action, tuer)

    def reste(self, quand):
        self.intacte(quand)
        la = lu(self.choix)
        faux = {k: la.get(k, "partie") for k, v in self.commun.items() if k != "programme" and la.get(k) != v}
        self.boite.verifie(not faux and self.boite.principal.exists() and marquees(self.boite) == [self.place], f"{quand} : toujours une seule « par défaut », et ce qui est noté à côté {faux or ''}".strip())


@essai("mj-vieux", LAUNCHERS, court="v")
def mj_vieux(version, boite):
    """« Mon jeu » vue, ouverte, jouée, changée de version, renommée et rangée par un ancien launcher ; OrbMeka s'ouvre comme avant."""
    p = anciens_mondes(boite, version)
    installer_faux(boite, "0.1.2.6", "0.1.3.3", "0.1.3.4", "0.1.3.5")
    i = Faite(boite, deux_mondes(boite, "0.1.3.4"))
    i.chez_elle(version)
    i.controle("au départ")
    avant = coffre(boite)
    seule = ouvrir(boite, version=version)[0]
    boite.note(f"la vraie {version} ouverte d'un double-clic : choisie « {Path(seule['choisie']).name if seule['choisie'] else 'le jeu principal'} », elle lit {'OrbMeka' if not seule['ici'] else 'Mon jeu'}")
    entree, jouer = boite.jeu(version, {"faire": "ecran_entrer", "instance": ""}, cliquer("play"))
    boite.verifie(entree["ok"] and entree["choisie"] == "" and jouer["voulu"] == "home", f"le jeu principal s'ouvre comme avant {'' if jouer['voulu'] == 'home' else jouer}".strip())
    intact(boite, avant, f"ouvert en {version}")
    vue, gardes = p.montre(version)
    boite.verifie(set(vue) | gardes == set(p.mondes), f"et montre ses {len(p.mondes)} mondes ({len(vue)}, {len(gardes)} gardés)")
    p.jeu(version, p.joue("Accueil"))
    p.controle("rejoué")
    i.reste("OrbMeka ouvert")
    page = boite.launcher(version, cliquer("instances"))[0]
    lignes = [v for k, v in page["lignes"].items() if k]
    boite.verifie(len(lignes) == 1 and lignes[0].startswith(MON_JEU) and DERNIERE in lignes[0], f"sur la page Instances : {lignes}")
    i.passe(version, version)
    i.reste(f"passée en {version}")
    if version == "0.1.3.5":
        rejouer(i, version, "T5")
    else:
        i.par_la_porte(version, i.joue("T5"))
    vivre(i, version, False)
    i.reste(f"une séance en {version}")
    i.controle(f"une séance en {version}")
    avant = coffre(boite)
    boite.fait(version, {"faire": "instance_recevoir", "instance": i.place.as_posix(), "monde": "Tout neuf"})
    boite.verifie(any(v[1] == "Tout neuf" for v in mondes_du_disque(i.place).values()), "un monde d'OrbMeka copié dedans par cet ancien launcher")
    intact(boite, avant, "un monde copié depuis OrbMeka")
    i.reste("un monde reçu")
    rangees = boite.fait(version, {"faire": "instance_dossier", "nom": "Rangées"})["chemin"]
    for nom, dans in (("Autre nom", ""), ("Autre nom", rangees), (MON_JEU, "")):
        i.rangee(version, nom, dans)
        i.reste(f"« {nom} »{' dans « Rangées »' if dans else ''}")
    for vers in ("0.1.2.6", "0.1.3.3", "0.1.3.4", "0.1.3.5", version):
        i.passe(version, vers)
        i.reste(f"passée en {vers} par le launcher {version}")


def souvenirs(i, version):
    """Un dossier protégé et ses sous-dossiers, « Versions sécurisées » et le sien ; un monde partout, joué."""
    # Sans numéro de terrain : celui d'aujourd'hui ; un plus vieux irait tout seul dans « Versions sécurisées ».
    creer = lambda nom, ancien: {"faire": "creer", "nom": nom, "graine": 7} | ({"terrain": VIEUX} if ancien else {})
    places = {"Dehors": "", "Gardé": "Souvenirs", "Libre": "Souvenirs/Essais", "Dessous": "Souvenirs/Essais/Plus bas", "Voisin": "Souvenirs/Voisins", "Rangé": "Versions sécurisées", "Resté": "Versions sécurisées/Pas ici"}
    i.jeu(version, {"faire": "proteger", "dossier": "Souvenirs"}, {"faire": "anciens", "dossier": "Versions sécurisées", "valeur": "principale"},
          *[creer(n, "Versions" in d) for n, d in places.items()], *[i.joue(n) for n in places], *[{"faire": "ranger", "monde": n, "sous_dossier": d} for n, d in places.items() if d])
    i.places = places


def dossier(i, adresse):
    return lu(i.place / "mondes" / adresse / "dossier.json")


NON_GARDE = {"protege": False, "exception_dans": "Souvenirs"}
NON_ANCIENS = {"versions_securisees": "non", "exception_dans": "Versions sécurisées"}


def supprimables(i, version):
    """Dans une copie de l'instance : essayer de supprimer chaque monde. Ceux qui sont partis."""
    ici = i.ailleurs(Boite(f"{i.boite.nom}-x"))
    ici.boite.jeu(version, *[{"faire": "supprimer", "monde": k} for k in ici.mondes], instance=ici.place)
    restent = ici.disque()[0]
    i.boite.echecs += ici.boite.echecs
    return sorted(m.nom for k, m in ici.mondes.items() if k not in restent)


def peut_supprimer(i, version, voulus, quand):
    vus = supprimables(i, version)
    return i.boite.verifie(vus == sorted(voulus), f"{quand} : la {numero(version)} laisse supprimer {vus}{'' if vus == sorted(voulus) else f', attendu {sorted(voulus)}'}")


def note_reste(i, adresse, voulue, quand):
    note = dossier(i, adresse)
    return i.boite.verifie(all(note.get(k) == v for k, v in voulue.items()), f"{quand} : le « Non » de « {adresse} » est toujours écrit {note if any(note.get(k) != v for k, v in voulue.items()) else ''}".strip())


def renomme_dossier(i, version, adresse, nom, dans):
    rendu = i.boite.jeu(version, {"faire": "dossier_ranger", "dossier": adresse, "nom": nom, "dans": dans}, instance=i.place)[0]
    voulu = f"{dans}/{nom}" if dans else nom
    i.boite.verifie(rendu["ok"] and rendu["adresse"] == voulu, f"{numero(version)} : dossier « {adresse} » → « {voulu} » {rendu.get('erreur', '')}".strip())


@essai("non-vieux", LAUNCHERS)
def non_vieux(version, boite):
    """Le « Non » d'un sous-dossier, écrit à la main comme dans la conception : les vraies anciennes versions le croient protégé, et le gardent."""
    faite_par = version if version != "0.1.3.3" else "0.1.3.4"
    i = Instance(boite, faite_par)
    souvenirs(i, faite_par)
    for adresse, note in (("Souvenirs/Essais", NON_GARDE), ("Versions sécurisées/Pas ici", NON_ANCIENS)):
        ecrire(i.place / "mondes" / adresse / "dossier.json", dossier(i, adresse) | {"format": 1} | note | DEMAIN)

    def gardes(quand, essais_="Souvenirs/Essais", pas_ici="Versions sécurisées/Pas ici"):
        note_reste(i, essais_, NON_GARDE | DEMAIN, quand)
        note_reste(i, pas_ici, NON_ANCIENS | DEMAIN, quand)
        i.controle(quand)
    gardes("posé")
    if version == "0.1.3.3":
        # Son launcher, sans rien ranger : elle ne voit que ce qui est dans les listes, et ne touche pas aux dossiers.
        i.passe(version, version)
        vue, _ = i.montre(version)
        boite.verifie([i.mondes[k].nom for k in vue] == ["Dehors"], f"la {version} n'y montre que {[i.mondes[k].nom for k in vue]}")
        i.jeu(version, {"faire": "creer", "nom": "Souvenirs", "graine": 3}, i.joue("Souvenirs"), i.joue("Dehors"), {"faire": "supprimer", "monde": "Dehors"})
        gardes("une séance, un monde nommé « Souvenirs »")
        i.passe(version, "0.1.3.5")
        vue = {i.mondes[k].nom: v[1] for k, v in i.montre("0.1.3.5")[0].items()}
        boite.verifie({k: v for k, v in vue.items() if k in i.places} == {k: v for k, v in i.places.items() if k != "Dehors"}, f"de retour en 0.1.3.5, chaque monde à sa place {vue}")
        gardes("de retour en 0.1.3.5")
        peut_supprimer(i, "0.1.3.5", ["Rangé", "Resté", "Souvenirs"], "de retour")
        return
    vue = boite.jeu(version, {"faire": "proteges"}, {"faire": "ranger_anciens"}, instance=i.place)
    proteges = {i.mondes[k].nom for k, v in vue[0]["proteges"].items() if v}
    boite.verifie(proteges == {"Gardé", "Libre", "Dessous", "Voisin"}, f"la {version} croit protégés : {sorted(proteges)}")
    boite.verifie(vue[1]["nombre"] == 0, "aucun ancien monde ne bouge tout seul")
    libres = ["Dehors", "Rangé", "Resté"]
    peut_supprimer(i, version, libres, "« Non » lu comme « rien »")
    gardes("lue")
    # Renommé, son parent renommé, rangé ailleurs, ramené : ce qui est écrit reste.
    renomme_dossier(i, version, "Souvenirs/Essais", "Brouillons", "Souvenirs")
    gardes("exception renommée", "Souvenirs/Brouillons")
    renomme_dossier(i, version, "Souvenirs", "Mémoires", "")
    gardes("dossier au-dessus renommé", "Mémoires/Brouillons")
    renomme_dossier(i, version, "Mémoires", "Souvenirs", "")
    renomme_dossier(i, version, "Souvenirs/Brouillons", "Essais", "Versions sécurisées")
    gardes("exception rangée ailleurs", "Versions sécurisées/Essais")
    renomme_dossier(i, version, "Versions sécurisées/Essais", "Essais", "Souvenirs")
    gardes("exception ramenée")
    # Par les listes d'une version plus ancienne, et retour, avec le launcher de V : « Libre » est protégé pour lui, il reste dans son dossier.
    for vers in ("0.1.3.3", "0.1.2.6"):
        i.passe(version, vers)
        vue, _ = i.montre(vers)
        boite.verifie(sorted(i.mondes[k].nom for k in vue) == sorted(libres), f"la {vers} montre {sorted(i.mondes[k].nom for k in vue)}")
        i.controle(f"passée en {vers}", "listes")
        i.jeu(vers, i.joue("Rangé"), i.joue("Resté"))
        i.passe(version, version)
        gardes(f"de retour de la {vers}")
    vue = {i.mondes[k].nom: v[1] for k, v in i.montre(version)[0].items()}
    boite.verifie(vue == i.places, f"à la fin, chaque monde à sa place {vue if vue != i.places else ''}".strip())
    # « Oui » puis « Non » par cette ancienne version : elle enlève la clé, donc protégé, jamais l'inverse.
    boite.jeu(version, {"faire": "proteger", "dossier": "Souvenirs/Essais", "oui": True}, {"faire": "proteger", "dossier": "Souvenirs/Essais", "oui": False}, instance=i.place)
    boite.verifie("protege" not in dossier(i, "Souvenirs/Essais"), f"« Oui » puis « Non » en {version} : la clé s'en va {dossier(i, 'Souvenirs/Essais')}")
    compte_final(boite)


@essai("bac-vieux", LAUNCHERS)
def bac_vieux(version, boite):
    """Une instance et un monde dans la Poubelle, posés à la main : les vraies anciennes versions n'y voient rien, n'y touchent pas ; remis à la main, tout s'ouvre."""
    p = anciens_mondes(boite, version)
    i = Nouvelle(deux_mondes(boite, version), "Test", version)
    jetee = Nouvelle(deux_mondes(boite, version, "T7", "T8"), "Jetée", version)
    jetee.chez_elle(version)
    # Le lien de l'instance jetée existe déjà : l'ancien launcher l'enlèvera, jamais ce qu'il y a au bout.
    jetee.montre(version)
    bac = boite.principal.parent / BAC
    ici = sur(bac / "1" / "Jetée")
    ici.parent.mkdir(parents=True)
    sur(jetee.place).rename(ici)
    ecrire(bac / "1" / ".poubelle.json", {"genre": "instance", "nom": "Jetée", "etat": "là"})
    t5, adresse = i.id("T5"), next(v[0] for v in i.disque()[0][i.id("T5")])
    (bac / "2").mkdir()
    lignes = lire(i.place / "worlds.json")
    ecrire(i.place / "worlds.json", lignes | {"worlds": [l for l in lignes["worlds"] if l["id"] != t5]})
    (i.place / adresse).rename(bac / "2" / "T5")
    if (dossier_copies(i.place) / "T5").exists():
        (dossier_copies(i.place) / "T5").rename(bac / "2" / ".copies")
    ecrire(bac / "2" / ".poubelle.json", {"genre": "monde", "nom": "T5", "etat": "là"})
    jete = i.mondes.pop(t5)
    i.copies = Counter({k: v for k, v in i.copies.items() if k[0] != t5})
    dans_le_bac, avant = photo(bac), coffre(boite)
    tout, page = boite.launcher(version, {"faire": "instances_tout", "version": version}, cliquer("instances"))
    boite.verifie([l["name"] for l in tout["lignes"]] == ["Test"] and "poubelle" not in json.dumps([tout, page], ensure_ascii=False).lower(), f"le launcher {version} ne montre que {[l['name'] for l in tout['lignes']]}, la Poubelle nulle part")
    installer_faux(boite, "0.1.3.3", "0.1.3.4", "0.1.3.5")
    for vers in ("0.1.3.3", version):
        i.jeu(i.version, i.joue("T6"))
        Instance.demander(i, version, {"faire": "instance_version", "instance": i.place.as_posix(), "version": vers}, None)
        i.place = retrouvee(i.place, i.nom)
        i.version = vers
        i.controle(f"« Test » passée en {vers}")
    vue = boite.jeu(version, {"faire": "lister"}, instance=i.place)[0]
    boite.verifie(not any(vue["supprimes"].values()) and "T5" not in json.dumps(vue["listes"], ensure_ascii=False), "« T5 », jeté, n'est ni montré ni « supprimé »")
    i.jeu(version, {"faire": "creer", "nom": "T5", "graine": 5, "terrain": COMMUN}, i.joue("T5"))
    boite.verifie(photo(bac) == dans_le_bac, f"la Poubelle n'a pas bougé d'un octet ({len(dans_le_bac)} fichiers)")
    intact(boite, avant, "tout ce temps")
    # Remise à la main à sa place : la vraie V l'ouvre, tout y est.
    ici.rename(jetee.place)
    jetee.jeu(version, jetee.joue("T7"), jetee.joue("T8"))
    jetee.intacte("remise à sa place")
    jetee.controle("remise à sa place")
    boite.verifie(mondes_du_disque(bac)["2/T5"][2] == jete.marques, "« T5 » a toujours sa partie, dans la Poubelle")
    p.controle("OrbMeka")


def retrouvee(place, nom):
    """Le dossier de cette instance, dont un ancien launcher a pu changer la fin du nom."""
    return next(d for d in sorted(Path(place).parent.iterdir()) if d.is_dir() and (d.name == nom or d.name.startswith(nom + " - ")))


# --- 2. Avec le code de la 0.1.3.6 ---

@essai("naitre", ["0.1.3.5", "0.1.3.3", "0.1.2.6"], attend=DERNIERE, court="n")
def naitre(version, boite):
    """Des mondes de V dans OrbMeka ; la 0.1.3.6 ouverte toute seule (zip, itch.io), ou lancée par un vrai launcher : « Mon jeu » est faite, la question posée, OrbMeka intact."""
    launcher = version if version != "0.1.2.6" else "0.1.3.5"
    for lettre, quand in (("s", "ouverte toute seule"), ("l", f"lancée par la {launcher}")):
        with part(boite, lettre, quand) as ici:
            p = anciens_mondes(ici, version)
            avant = coffre(ici)
            if lettre == "s":
                vue = ouvrir(ici)[0]
            else:
                rendu, (vue,) = ici.lance(launcher, ACTUEL, {"faire": "ecran_ouvrir"}, dans="")
                if launcher == "0.1.3.5":
                    ici.verifie(rendu["notes"] == ["partie-en-cours.json"], f"la note de la partie : {rendu['notes']}")
            mj = seule_marquee(ici, "à la naissance")
            note = lire(mj / "instance.json")
            ici.verifie((mj.name, note["version"], note["rangement"]) == (MON_JEU, numero(ACTUEL), 1), f"« {mj.name} », version {note['version']}, organisation {note['rangement']}")
            dedans(ici, vue, mj, "à la naissance")
            ici.verifie(posee(vue) and not vue["voulu"], f"la question sur les anciens mondes est posée {'' if posee(vue) else vue}".strip())
            ici.verifie(not mondes_du_disque(mj), "aucun monde n'y est arrivé tout seul")
            ici.verifie(lu(racine(ici) / "derniere-instance-ouverte.json").get("vue") == numero(ACTUEL), "la version la plus récente ouverte est notée")
            intact(ici, avant, "« Mon jeu » faite")
            # Fenêtre fermée sans répondre : redemandé. « Plus tard » : plus jamais tout seul, mais il en reste à prendre.
            ici.verifie(posee(ouvrir(ici)[0]), "fermée sans répondre : redemandé au départ suivant")
            tard = ouvrir(ici, repondre("Plus tard"))[1]
            ici.verifie(tard["ok"] and lire(mj / "instance.json").get("anciens_mondes") == "plus_tard", f"« Plus tard » est noté {tard.get('erreur', '')}".strip())
            vue, reste, jouer, creer, jouee = ouvrir(ici, appeler("instances.gd", "old_worlds_left"), cliquer("play"), {"faire": "creer", "nom": "Né ici", "graine": 3, "si_ouvert": True}, {"faire": "jouer", "monde": "Né ici", "marque": 1, "si_ouvert": True})
            ici.verifie(not posee(vue) and reste["rendu"] is True, f"plus redemandé, et il en reste à reprendre ({reste['rendu']})")
            ici.verifie(jouer["voulu"] == "home" and creer["ok"] and jouee["ok"] and [v[1] for v in mondes_du_disque(mj).values()] == ["Né ici"], f"Jouer ouvre « Mon jeu », un monde s'y crée {creer.get('erreur') or jouer.get('dit', '')}".strip())
            ici.verifie(marquees(ici) == [mj], "toujours la même « Mon jeu »")
            # Le jeu n'ouvre plus jamais les mondes d'OrbMeka, même depuis « Anciennes versions du jeu ».
            entree, jouer, monde = ici.jeu(ACTUEL, {"faire": "ecran_entrer", "instance": ""}, {"faire": "ecran_jouer", "version": numero(ACTUEL)}, {"faire": "creer", "nom": "Au mauvais endroit", "graine": 3, "si_ouvert": True})
            ici.note(f"dans « Anciennes versions du jeu », jouer la {numero(ACTUEL)} : {jouer.get('question') or jouer.get('dit')}")
            ici.verifie(any("se joue dans" in mots for mots in jouer["question"]), f"là, le bureau dit où cette version se joue {jouer['question'][:1]}")
            ici.verifie(entree["ok"] and entree["choisie"] == "" and (not monde["ok"] or monde["id"] in [v[0] for v in mondes_du_disque(mj).values()]), "là, jouer cette version n'ouvre pas les mondes d'OrbMeka")
            intact(ici, avant, "à la fin")
            p.controle("à la fin")
    if version != "0.1.3.5":
        return
    with part(boite, "n", "nouveau joueur") as ici:
        vue, jouer, creer = ouvrir(ici, cliquer("play"), {"faire": "creer", "nom": "Premier", "graine": 3, "si_ouvert": True})
        mj = seule_marquee(ici, "nouveau joueur")
        dedans(ici, vue, mj, "nouveau joueur")
        ici.verifie(not vue["question"] and jouer["voulu"] == "home" and creer["ok"], f"aucune question, le jeu s'ouvre {vue['question'] or creer.get('erreur', '')}".strip())
        ici.verifie(not mondes_du_disque(ici.principal) and not (ici.principal / "worlds.json").exists(), "rien n'est créé dans OrbMeka")


@essai("amener", LAUNCHERS, attend=DERNIERE, court="a")
def amener(version, boite):
    """Les instances de la vraie V viennent dans OrbMeka-bureau/instances (#463) : V encore ouverte dedans, programme tué pendant ce temps, V jouée là-bas ensuite, puis V rouverte toute seule."""
    vieux = lambda ici: ici.principal.parent / "OrbMeka-versions"
    neuf = lambda ici: ici.principal.parent / "OrbMeka-bureau" / "instances"
    ranges = "dossiers" if version != "0.1.3.3" else "listes"
    p = anciens_mondes(boite, version)
    i = Nouvelle(deux_mondes(boite, version), "Test", version)
    autre = Nouvelle(deux_mondes(boite, version, "T7", "T8"), "Autre", version)
    rangees = boite.fait(version, {"faire": "instance_dossier", "nom": "Rangées"})["chemin"]
    autre.rangee(version, "Autre", rangees)

    def venues(ici, une, deux, avant, quand):
        # « .mon-jeu-<numéro> » : le brouillon d'une « Mon jeu » tuée pendant sa préparation ; le jeu l'efface au bout de dix minutes (instances.gd : _clean_drafts).
        ici.verifie(not vieux(ici).exists() and sorted(d.name for d in neuf(ici).iterdir() if d.is_dir() and not d.name.startswith(".mon-jeu-")) == [MON_JEU, "Rangées", "Test"], f"{quand} : toutes dans OrbMeka-bureau, et l'ancien dossier est parti {sorted(d.name for d in neuf(ici).iterdir() if d.is_dir()) if neuf(ici).exists() else 'rien'}")
        for each, (voulu, nom) in zip((une, deux), avant):
            faux = each.ecarts(voulu, each.contenu())
            ici.verifie(not faux, f"{quand} : « {nom} », chaque fichier et chaque réglage pareil {faux or ''}".strip())
            each.controle(f"{quand}, « {nom} »", ranges)

    # 1. Tué pendant le départ, à plusieurs moments : tout là-bas ou tout ici, jamais à moitié ; puis rouvert.
    regles = [lambda ici: {"existe": neuf(ici).parent.as_posix()}, lambda ici: {"existe": neuf(ici).as_posix()}, lambda ici: {"absent": (vieux(ici) / "OrbMeka-instances-1").as_posix()}, lambda ici: {"existe": (neuf(ici) / MON_JEU).as_posix()}, lambda ici: {"apres_us": 15000}]
    for n, regle in enumerate(regles):
        with part(boite, str(n), f"coupure {n + 1}") as ici:
            une, deux = i.ailleurs(ici), autre.ailleurs(ici)
            avant = [(une.contenu(), "Test"), (deux.contenu(), "Autre")]
            fini = ouvrir(ici, depart=regle(ici))
            deja = neuf(ici).exists() and (neuf(ici) / "Test").exists()
            ici.verifie(deja != (vieux(ici) / "OrbMeka-instances-1" / "Test").exists(), f"{'tuée' if fini is None else 'trop tard, ouverte'} : tout est {'ici' if deja else 'là-bas'}, jamais à moitié")
            ouvrir(ici)
            venues(ici, une, deux, avant, "rouverte")

    # 2. V joue dans « Test » pendant que la 0.1.3.6 s'ouvre toute seule.
    signe, fin = boite.place / "dedans.txt", boite.place / "fini.txt"
    joue = i.joue("T5")
    with ThreadPoolExecutor(1) as fils:
        partie = fils.submit(boite.jeu, version, {"faire": "attendre", "signe": signe.as_posix(), "fin": fin.as_posix()}, joue, instance=i.place)
        while not signe.exists() and not partie.done():
            time.sleep(0.05)
        try:
            vue = ouvrir(boite)[0]
            boite.note(f"« Test » jouée en {version} pendant ce temps : {'restées là-bas' if vieux(boite).exists() else 'amenées, V y écrit toujours par son lien'} ; la {numero(ACTUEL)} lit {Path(vue['ici']).name or 'rien'}")
        finally:
            fin.write_text("")
        i.suivre(version, [joue], partie.result()[1:])
    i.controle("jouée pendant ce temps", ranges)
    boite.verifie(not (boite.principal / "launcher" / "liens").exists() or all((lien / SUITE).is_junction() for lien in (boite.principal / "launcher" / "liens").iterdir()), "rien n'est écrit à la place d'un lien")

    # 3. La fois d'après : tout est là, OrbMeka intact.
    avant = [(i.contenu(), "Test"), (autre.contenu(), "Autre")]
    coffre_ = coffre(boite)
    ouvrir(boite)
    venues(boite, i, autre, avant, "la fois d'après")
    intact(boite, coffre_, "amenées")

    # 4. V, lancée par le launcher de la 0.1.3.6 dans une instance qui a changé de place ; puis son propre écran, là.
    boite.fait(ACTUEL, appeler("instances.gd", "allow_old", i.place.as_posix(), True))
    # Un vrai programme à la place du faux (habiller).
    for faux in [*(i.place / JEUX / version).glob("OrbMeka.*"), *(i.place / JEUX_ICI / version).glob("OrbMeka.*")]:
        sur(faux).unlink()
    Nouvelle.lancee(i, ACTUEL, version, i.joue("T5"), {"faire": "creer", "nom": "Né là", "graine": 5, "terrain": COMMUN}, i.joue("Né là"), **dans_l_instance(i, version))
    i.controle(f"jouée en {version} à sa nouvelle place", ranges)
    ouverte, jouer, _ = i.jeu(version, {"faire": "ecran_ouvrir"}, cliquer("play"), i.joue("T6"))
    boite.verifie(jouer["voulu"] == "home", f"l'écran de la {version}, là : Jouer ouvre le jeu {'' if jouer['voulu'] == 'home' else jouer}".strip())
    i.controle(f"l'écran de la {version}, là", ranges)
    boite.verifie(not (vieux(boite) / "OrbMeka-instances-1" / "Test").exists(), "rien n'est refait à l'ancienne place")

    # 5. V ouverte toute seule : le jeu principal comme avant ; elle fait une autre instance à l'ancienne place ; la 0.1.3.6 l'amène.
    ouvrir(boite, version=version)
    vue, gardes = p.montre(version)
    boite.verifie(set(vue) | gardes == set(p.mondes), f"la {version} ouverte toute seule montre les {len(p.mondes)} mondes d'OrbMeka")
    faite = boite.fait(version, {"faire": "instance_creer", "nom": "Plus tard", "version": version})
    boite.maisons[faite["chemin"]] = faite
    tard = Instance(boite, version, faite["chemin"])
    tard.jeu(version, {"faire": "creer", "nom": "T9", "graine": 7, "terrain": COMMUN}, tard.joue("T9"))
    boite.verifie((vieux(boite) / "OrbMeka-instances-1" / tard.place.name).exists(), "elle est à l'ancienne place")
    ouvrir(boite)
    boite.verifie(not vieux(boite).exists() and tard.place.parent == neuf(boite), f"amenée à côté des autres : {sorted(d.name for d in neuf(boite).iterdir() if d.is_dir())}")
    for each, nom in ((tard, "Plus tard"), (i, "Test"), (autre, "Autre")):
        each.controle(f"à la fin, « {nom} »", ranges)
    p.controle("OrbMeka, à la fin")
    compte_final(boite)


@essai("depart", ["0.1.3.5"], attend=DERNIERE, court="d")
def depart(version, boite):
    """La 0.1.3.6 tuée pendant qu'elle fait « Mon jeu », puis rouverte ; et deux programmes ouverts au même moment : une seule « Mon jeu », et jamais les mondes d'OrbMeka."""
    modele = anciens_mondes(boite, version)
    la = lambda ici: (racine(ici) / MON_JEU).as_posix()
    regles = [lambda ici: {"dossiers": racine(ici).as_posix(), "nombre": 1}, lambda ici: {"existe": la(ici)}, lambda ici: {"existe": f"{la(ici)}/instance.json"}, lambda ici: {"existe": f"{la(ici)}/mondes/dossier.json"}, lambda ici: {"existe": f"{la(ici)}/parametres"},
              lambda ici: {"existe": f"{racine(ici).as_posix()}/derniere-instance-ouverte.json"}, lambda ici: {"apres_us": 20000}, lambda ici: {"apres_us": 60000}]
    for n, regle in enumerate(regles):
        with part(boite, str(n), f"coupure {n + 1}") as ici:
            p = modele.ailleurs(ici)
            avant = coffre(ici)
            fini = ouvrir(ici, depart=regle(ici))
            restes = sorted(d.name for d in racine(ici).iterdir()) if racine(ici).exists() else []
            ici.note(f"{'tuée' if fini is None else 'trop tard, ouverte'} ; dans le dossier des instances : {restes}")
            intact(ici, avant, "tuée")
            vue = ouvrir(ici)[0]
            mj = seule_marquee(ici, "rouverte")
            dedans(ici, vue, mj, "rouverte")
            ici.verifie(posee(vue), f"rouverte : la question est posée {'' if posee(vue) else vue}".strip())
            brouillons = [d.name for d in racine(ici).iterdir() if d.name.startswith(BROUILLON)]
            if brouillons:
                ici.note(f"rouverte : reste un brouillon, que personne ne voit : {brouillons}")
            en_trop = [d.name for d in racine(ici).iterdir() if d.is_dir() and d != mj and d.name not in brouillons]
            ici.verifie(not en_trop, f"rouverte : rien d'autre à côté {en_trop or ''}".strip())
            p.controle("rouverte")
            tout_copier(p)
            intact(ici, avant, "à la fin")
    with part(boite, "d", "deux à la fois") as ici:
        p = modele.ailleurs(ici)
        avant = coffre(ici)
        signe = lambda qui, quand: (ici.place / f"{qui}{quand}.txt").as_posix()
        # Chacun attend que l'autre soit ouvert, essaie de jouer, puis attend encore : ils sont vraiment là tous les deux.
        une = lambda moi, autre: ouvrir(ici, {"faire": "attendre", "signe": signe(moi, 1), "fin": signe(autre, 1)}, cliquer("play"), {"faire": "creer", "nom": f"De {moi}", "graine": 3, "si_ouvert": True},
                                        {"faire": "attendre", "signe": signe(moi, 2), "fin": signe(autre, 2)})
        with ThreadPoolExecutor(2) as fils:
            deux = [f.result() for f in [fils.submit(une, "a", "b"), fils.submit(une, "b", "a")]]
        mj = seule_marquee(ici, "ensemble")
        entres = [d[0]["ici"] for d in deux]
        ici.note(f"où ils sont : {[Path(e).name or 'nulle part' for e in entres]} ; ce qu'ils disent : {[d[0].get('dit_instances') or d[0]['question'][:1] for d in deux]}")
        ici.verifie(entres.count(mj.as_posix()) == 1, f"un seul est dans « Mon jeu » ({entres.count(mj.as_posix())})")
        dehors = [d for d in deux if d[0]["ici"] != mj.as_posix()]
        ici.verifie(all(not d[2]["voulu"] and not d[3]["ok"] for d in dehors), "l'autre n'ouvre aucun monde")
        intact(ici, avant, "ensemble")
        p.controle("ensemble")


@essai("copier", ["0.1.3.5", "0.1.3.3", "0.1.2.6"], attend=DERNIERE, court="c")
def copier(version, boite):
    """« Copier tous tes mondes » : chacun à sa place, les mêmes fichiers ; tuée au milieu, puis reprise : aucun double, aucun manque. « Choisir lesquels » : seulement ceux-là."""
    modele = anciens_mondes(boite, version)
    with part(boite, "e", "d'un coup") as ici:
        p = modele.ailleurs(ici)
        avant = coffre(ici)
        mj = tout_copier(p)
        ici.verifie(lire(mj.place / "instance.json").get("anciens_mondes") == "copies", "noté : tout est copié")
        intact(ici, avant, "tout copié")
        vue, reste = ouvrir(ici, appeler("instances.gd", "old_worlds_left"))
        ici.verifie(not posee(vue) and reste["rendu"] is False, "plus de question, plus rien à reprendre")
        mj.complete(p, "rouverte")
        # Le jeu, à son départ : les mondes d'une ancienne génération vont dans « Versions sécurisées », sauf celui que le joueur en avait sorti.
        ici.jeu(ACTUEL, {"faire": "ranger_anciens"}, instance=mj.place)
        places = {mj.mondes[k].nom: v[1] for k, v in mj.montre(ACTUEL)[0].items()}
        ici.verifie(places["Exception"] == "" and places["Accueil"] == "Versions sécurisées", f"l'exception du joueur est venue avec son monde {places if places['Exception'] else ''}".strip())
        mj.controle("anciens rangés", "dossiers")
    regles = [{"dossiers": "mondes", "nombre": 1}, {"dossiers": "mondes", "nombre": 3}, {"existe": "mondes/Sécurisés"}, {"existe": f"mondes/Versions sécurisées/{AVANT}"}, {"existe": "mondes/Vacances_ été/Été à la mer"}]
    for n, regle in enumerate(regles):
        with part(boite, str(n), f"coupure {n + 1}") as ici:
            p = modele.ailleurs(ici)
            avant = coffre(ici)
            ouvrir(ici)
            place = seule_marquee(ici, "avant de copier")
            tuer = {k: f"{place.as_posix()}/{v}" if isinstance(v, str) or k == "dossiers" else v for k, v in regle.items()}
            fini = ouvrir(ici, repondre(TOUT, tuer=tuer), mort=True)
            mj = MonJeu(p, "tuée")
            ici.note("tuée en route" if fini is None else "trop tard : la copie était finie")
            mj.partielle("tuée")
            intact(ici, avant, "tuée")
            joues, presents = set(), mj.noms_presents()
            if n % 2 and presents and fini is None:
                # Le joueur joue d'abord dans un monde déjà arrivé, puis reprend la copie depuis Mes mondes : sa partie reste.
                ouvrir(ici, repondre("Plus tard"))
                partie = mj.joue(presents[0]) | {"si_ouvert": True}
                rendus = ouvrir(ici, cliquer("play"), partie)
                mj.suivre(ACTUEL, [partie], rendus[2:])
                joues = {mj.id(presents[0])}
                rendus = ouvrir(ici, {"faire": "ecran_anciens_mondes"}, repondre(TOUT))
            else:
                rendus = ouvrir(ici, repondre(TOUT, s_il_faut=True)) if fini is None else [{"ok": True}]
            ici.verifie(rendus[-1]["ok"], f"la copie reprend {rendus[-1].get('erreur', '')}".strip())
            mj.complete(p, "reprise", joues)
            ici.verifie(lire(mj.place / "instance.json").get("anciens_mondes") == "copies", "noté : tout est copié")
            intact(ici, avant, "reprise")
    with part(boite, "c", "choisir lesquels") as ici:
        p = modele.ailleurs(ici)
        avant = coffre(ici)
        rendus = ouvrir(ici, repondre("Choisir lesquels"), repondre("Accueil", "Vieux jeu"), repondre("Copier"))
        ici.verifie(all(r["ok"] for r in rendus), f"deux mondes choisis {[r['erreur'] for r in rendus if not r['ok']] or ''}".strip())
        mj = MonJeu(p, "choisir")
        ici.verifie(sorted(mj.noms_presents()) == ["Accueil", "Vieux jeu"] and lire(mj.place / "instance.json").get("anciens_mondes") == "choisis", f"copiés : {mj.noms_presents()}, noté « {lire(mj.place / 'instance.json').get('anciens_mondes')} »")
        # Puis tous : les deux d'avant ne sont pas refaits.
        ouvrir(ici, {"faire": "ecran_anciens_mondes"}, repondre(TOUT))
        mj.complete(p, "puis tous")
        intact(ici, avant, "choisir")
    with part(boite, "l", "liste disparue") as ici:
        # V tuée pendant qu'elle remplaçait worlds.json : ses mondes sont là, leur liste a encore son nom d'à côté. Aucun ne doit être oublié.
        p = modele.ailleurs(ici)
        avant = coffre(ici)
        entre_deux(ici.principal / "worlds.json")
        mj = tout_copier(p)
        # Le jeu finit ce remplacement ; rien d'autre ne change.
        intact(ici, avant, "liste revenue")


@essai("revoir", LAUNCHERS, attend=DERNIERE, court="r")
def retour_mj(version, boite):
    """Retour à la vraie V : OrbMeka s'ouvre comme avant ; « Mon jeu » vue, passée en V et jouée par son launcher ; puis la 0.1.3.6 ouverte toute seule la reprend."""
    p = anciens_mondes(boite, version)
    mj = tout_copier(p)
    cles = garder_des_cles(boite, mj.place)
    for tour in ("premier retour", "deuxième retour"):
        avant = coffre(boite)
        entree, jouer = boite.jeu(version, {"faire": "ecran_entrer", "instance": ""}, cliquer("play"))
        boite.verifie(entree["ok"] and entree["choisie"] == "" and jouer["voulu"] == "home", f"{tour} : en {version}, le jeu principal s'ouvre comme avant {'' if jouer['voulu'] == 'home' else jouer}".strip())
        intact(boite, avant, f"{tour} : ouvert en {version}")
        vue, gardes = p.montre(version)
        boite.verifie(set(vue) | gardes == set(p.mondes), f"{tour} : il montre {len(vue)} mondes, {len(gardes)} gardés")
        p.jeu(version, p.joue("Accueil"))
        p.controle(f"{tour} : OrbMeka rejoué en {version}")
        mj.controle(f"{tour} : « Mon jeu » n'a pas bougé", "dossiers")
        # Sa page Instances ne la montre plus : elle la cherche à l'ancien endroit (OrbMeka-versions). Son code, à qui on donne l'adresse, la range et y joue toujours.
        places = mj.montre(ACTUEL)[0]
        lignes = [v for k, v in boite.launcher(version, cliquer("instances"))[0]["lignes"].items() if k]
        boite.verifie(lignes == [], f"{tour} : la page Instances de la {version} n'en montre aucune {lignes or ''}".strip())
        mj.passe(version, version)
        cles(mj.place, f"{tour} : passée en {version}")
        devient = vivre(mj, version, False)
        mj.controle(f"{tour} : une séance en {version}")
        cles(mj.place, f"{tour} : une séance en {version}")
        seule = ouvrir(boite, version=version)[0]
        boite.note(f"{tour} : la {version} ouverte d'un double-clic lit {'OrbMeka' if not seule['ici'] else 'Mon jeu'}")
        # La 0.1.3.6, d'un double-clic : elle la reprend toute seule, ses mondes copiés avant.
        avant = coffre(boite)
        vue = ouvrir(boite)[0]
        mj.place, mj.version = seule_marquee(boite, f"{tour} : de nouveau en {DERNIERE}"), ACTUEL
        dedans(boite, vue, mj.place, tour)
        boite.verifie(lire(mj.place / "instance.json")["version"] == numero(ACTUEL) and not posee(vue), f"{tour} : reprise en {numero(ACTUEL)}, sans reposer la question")
        copies = {k[0] for k in mj.disque()[1]}
        boite.verifie(set(mj.mondes) <= copies, f"{tour} : chaque monde a été copié avant {[mj.mondes[k].nom for k in mj.mondes if k not in copies] or ''}".strip())
        mj.controle(f"{tour} : reprise", "dossiers")
        places_gardees(mj, places, devient, f"{tour} : reprise")
        cles(mj.place, f"{tour} : reprise")
        intact(boite, avant, f"{tour} : reprise")
    compte_final(boite)


@essai("monter", ["0.1.3.5", "0.1.2.6"], attend=DERNIERE, court="m")
def versions_mj(version, boite):
    """« Mon jeu » passe à une version plus récente, puis revient à la 0.1.3.6, puis à la vraie V, lancée par son launcher ; et de nouveau la 0.1.3.6."""
    p = anciens_mondes(boite, version)
    mj = tout_copier(p)
    cles = garder_des_cles(boite, mj.place)
    avant = coffre(boite)
    note = lambda: lire(mj.place / "instance.json")["version"]

    def jouee(vues, comme, quand):
        """vues : ouvrir, …, cliquer(play), jouer « Accueil »."""
        mj.place = seule_marquee(boite, quand)
        boite.verifie(vues[-2]["voulu"] == "home", f"{quand} : Jouer ouvre le jeu {vues[-2].get('dit') if not vues[-2]['voulu'] else ''}".strip())
        mj.suivre(comme, [partie], vues[-1:])
        mj.controle(quand, "dossiers")
        cles(mj.place, quand)
        intact(boite, avant, quand)
    # Un programme plus récent, ouvert tout seul : elle y passe toute seule.
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, cliquer("play"), partie, comme=APRES)
    jouee(vues, APRES, f"ouverte en {APRES}")
    boite.verifie(note() == APRES and set(mj.mondes) <= {k[0] for k in mj.disque()[1]}, f"elle est en {note()}, chaque monde copié avant")
    # La 0.1.3.6, plus ancienne : elle demande, et rien ne change ni ne s'ouvre avant la réponse.
    fige = {k: v for k, v in photo(mj.place).items() if k.startswith(("mondes", "worlds"))}
    vue, jouer, monde = ouvrir(boite, cliquer("play"), {"faire": "creer", "nom": "Trop tôt", "graine": 3, "si_ouvert": True})
    boite.verifie(any(m.startswith("Passer à la") for m in vue["question"]), f"rouverte en {numero(ACTUEL)} : elle demande laquelle garder {vue['question']}")
    boite.verifie(not monde["ok"] and note() == APRES and {k: v for k, v in photo(mj.place).items() if k.startswith(("mondes", "worlds"))} == fige, f"sans réponse, rien ne s'ouvre et rien ne change ({jouer.get('dit') or jouer.get('dit_instances')})")
    intact(boite, avant, "sans réponse")
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, repondre("Passer à la"), cliquer("play"), partie)
    jouee(vues, ACTUEL, f"revenue en {numero(ACTUEL)}")
    boite.verifie(note() == numero(ACTUEL), f"elle est en {note()}")
    # La vraie V, lancée par le launcher de « Mon jeu ».
    boite.fait(ACTUEL, appeler("instances.gd", "allow_old", mj.place.as_posix(), True))
    places = mj.montre(ACTUEL)[0]
    nom = f"Né en {version}"
    Nouvelle.lancee(mj, ACTUEL, version, mj.joue("Accueil"), {"faire": "creer", "nom": nom, "graine": 5, "terrain": COMMUN}, mj.joue(nom), **dans_l_instance(mj, version))
    mj.controle(f"jouée en {version}", "dossiers" if version == "0.1.3.5" else "listes")
    boite.verifie(note() == version, f"elle est en {note()}")
    cles(mj.place, f"jouée en {version}")
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, cliquer("play"), partie)
    mj.version = ACTUEL
    jouee(vues, ACTUEL, f"de la {version} à la {numero(ACTUEL)}")
    places_gardees(mj, places, {mj.id(nom): ""}, "à la fin")
    p.controle("OrbMeka, à la fin")
    compte_final(boite)


@essai("non", LAUNCHERS, attend=DERNIERE)
def non(version, boite):
    """Un « Non » choisi en 0.1.3.6 ; l'instance passe dans la vraie V, qui renomme et déplace, puis revient : ni monde perdu, ni supprimable par erreur, et le « Non » là où il doit être."""
    faite_par = version if version != "0.1.3.3" else "0.1.3.4"
    i = Instance(boite, faite_par)
    souvenirs(i, faite_par)
    peut_supprimer(i, faite_par, ["Dehors", "Rangé", "Resté"], "avant le « Non »")
    i.passe(ACTUEL, ACTUEL)
    rendus = boite.jeu(ACTUEL, {"faire": "proteger", "dossier": "Souvenirs/Essais", "oui": False}, {"faire": "anciens", "dossier": "Versions sécurisées/Pas ici", "valeur": ""}, instance=i.place)
    boite.verifie(all(r["ok"] for r in rendus), f"« Non » sur deux sous-dossiers {[r['erreur'] for r in rendus if not r['ok']] or ''}".strip())
    essais_, pas_ici = "Souvenirs/Essais", "Versions sécurisées/Pas ici"
    note_reste(i, essais_, NON_GARDE, "choisi")
    note_reste(i, pas_ici, NON_ANCIENS, "choisi")
    # Protégés pour la 0.1.3.6 : seulement ceux du dossier et de ses autres sous-dossiers.
    ouverts, fermes = ["Dehors", "Rangé", "Resté", "Libre", "Dessous"], ["Dehors", "Rangé", "Resté"]
    peut_supprimer(i, ACTUEL, ouverts, "« Non » choisi")

    def en_place(quand):
        vue = {i.mondes[k].nom: v[1] for k, v in i.montre(ACTUEL)[0].items()}
        boite.verifie({k: v for k, v in vue.items() if k in i.places} == i.places, f"{quand} : chaque monde à sa place {vue if vue != i.places else ''}".strip())

    def revient(quand, voulus, rangement="dossiers"):
        i.passe(ACTUEL, ACTUEL)
        i.controle(quand, rangement)
        en_place(quand)
        peut_supprimer(i, ACTUEL, voulus, quand)
    if version == "0.1.3.3":
        # Rangée pour elle par la 0.1.3.6 : les mondes de l'exception ne sont pas protégés, elle les montre ; puis le « Non » revient.
        i.passe(ACTUEL, version)
        i.controle(f"passée en {version}", "listes")
        vue, _ = i.montre(version)
        boite.verifie(sorted(i.mondes[k].nom for k in vue) == sorted(ouverts), f"la {version} montre {sorted(i.mondes[k].nom for k in vue)}")
        i.jeu(version, i.joue("Libre"), i.joue("Resté"), {"faire": "creer", "nom": "Essais", "graine": 5, "terrain": COMMUN}, i.joue("Essais"))
        revient(f"retour de la {version}", ouverts + ["Essais"])
        note_reste(i, essais_, NON_GARDE, f"retour de la {version}")
        note_reste(i, pas_ici, NON_ANCIENS, f"retour de la {version}")
        # Passée par l'un, ramenée par l'autre : le vieux launcher ne range rien, celui de la 0.1.3.5 range sans connaître le « Non ».
        i.passe(version, version)
        i.jeu(version, i.joue("Dehors"))
        revient("aller par le launcher de la 0.1.3.3", ouverts + ["Essais"])
        i.passe(ACTUEL, version)
        i.jeu(version, i.joue("Libre"))
        i.passe("0.1.3.5", "0.1.3.5")
        i.controle("ramenée par le launcher de la 0.1.3.5", "dossiers")
        revient("retour par le launcher de la 0.1.3.5", ouverts + ["Essais"])
        note_reste(i, essais_, NON_GARDE, "à la fin")
        compte_final(boite)
        return
    va = lambda: i.passe(version, version)

    def bouge(adresse, nom, dans):
        renomme_dossier(i, version, adresse, nom, dans)
        voulu = f"{dans}/{nom}" if dans else nom
        i.places = {k: voulu + v.removeprefix(adresse) if v == adresse or v.startswith(adresse + "/") else v for k, v in i.places.items()}
    va()
    peut_supprimer(i, version, fermes, "« Non » lu par une ancienne version")
    i.jeu(version, i.joue("Libre"), i.joue("Gardé"))
    revient(f"retour de la {version}", ouverts)
    va()
    bouge(essais_, "Brouillons", "Souvenirs")
    revient("exception renommée au même endroit : toujours « Non »", ouverts)
    va()
    bouge("Souvenirs", "Mémoires", "")
    revient("dossier au-dessus renommé par l'ancienne version : protégés de nouveau", fermes)
    va()
    bouge("Mémoires", "Souvenirs", "")
    i.jeu(version, {"faire": "proteger", "dossier": "Château"}, {"faire": "creer", "nom": "Du château", "graine": 3, "dans": "Château"}, i.joue("Du château"))
    i.places["Du château"] = "Château"
    bouge("Souvenirs/Brouillons", "Brouillons", "Château")
    revient("exception rangée dans un autre dossier protégé : protégés", fermes)
    va()
    bouge("Château/Brouillons", "Brouillons", "")
    revient("exception rangée tout en haut : plus rien ne la protège", ouverts)
    # Tout l'inverse dans la 0.1.3.6 : le dossier au-dessus renommé garde l'exception.
    i.jeu(ACTUEL, {"faire": "ranger", "monde": "Libre", "sous_dossier": "Souvenirs/Essais"})
    i.places["Libre"] = "Souvenirs/Essais"
    boite.fait(ACTUEL, {"faire": "proteger", "dossier": "Souvenirs/Essais", "oui": False}, instance=i.place)
    renomme_dossier(i, ACTUEL, "Souvenirs", "Mémoires", "")
    i.places = {k: v.replace("Souvenirs", "Mémoires") for k, v in i.places.items()}
    peut_supprimer(i, ACTUEL, ouverts, f"dossier au-dessus renommé en {numero(ACTUEL)} : toujours « Non »")
    note_reste(i, "Mémoires/Essais", {"protege": False, "exception_dans": "Mémoires"}, f"renommé en {numero(ACTUEL)}")
    va()
    i.controle("à la fin, dans l'ancienne version", "dossiers")
    revient("à la fin", ouverts)
    compte_final(boite)


def dans_le_bac(boite):
    """{identifiant: (adresse, nom, marques)} des mondes de la Poubelle, copies de sécurité à part."""
    return {v[0]: (k, *v[1:]) for k, v in mondes_du_disque(boite.principal.parent / BAC).items() if not any(m.startswith(".") for m in Path(k).parts)}


@essai("bac", LAUNCHERS, attend=DERNIERE, court="b")
def bac(version, boite):
    """Des mondes et une instance jetés en 0.1.3.6 ; la vraie V ouverte ensuite ne voit rien et ne casse rien ; tout revient à sa place, avec ses copies."""
    p = anciens_mondes(boite, version)
    i = remplir(boite, "0.1.3.3", avant=AVANT)
    i.passe(ACTUEL, ACTUEL)
    ranger_en_dossiers(i)
    i.controle("avant", "dossiers")
    jetee = Nouvelle(deux_mondes(boite, "0.1.3.4", "T7", "T8"), "Jetée", "0.1.3.4")
    jetee.montre("0.1.3.4")
    places, contenu, principal = i.montre(ACTUEL)[0], i.contenu(), coffre(boite)
    # Protégé : refusé.
    refus = boite.jeu(ACTUEL, {"faire": "jeter", "monde": "Gardé"}, instance=i.place)[0]
    boite.verifie(not refus["ok"] and i.id("Gardé") in i.disque()[0], f"un monde protégé n'y va pas : « {refus['erreur']} »")
    # « Accueil » avec ses copies, « Neuf » (sans), « Vieux jeu » dans son sous-dossier.
    noms_jetes = ["Accueil", "Neuf", "Vieux jeu"]
    jetes = {i.id(n): n for n in noms_jetes}
    rendus = boite.jeu(ACTUEL, *[{"faire": "jeter", "monde": k} for k in jetes], instance=i.place)
    boite.verifie(all(r["ok"] for r in rendus), f"{noms_jetes} à la Poubelle {[r['erreur'] for r in rendus if not r['ok']] or ''}".strip())
    gardes = {k: i.mondes.pop(k) for k in jetes}
    copies = Counter({k: v for k, v in i.copies.items() if k[0] in jetes})
    i.copies -= copies
    i.controle("jetés", "dossiers")
    rendu = boite.launcher(ACTUEL, {"faire": "instance_jeter", "instance": jetee.place.as_posix()})[0]
    boite.verifie(rendu["ok"] and not jetee.place.exists(), f"l'instance « Jetée » à la Poubelle {rendu.get('erreur', '')}".strip())
    bac_ = boite.principal.parent / BAC
    la = dans_le_bac(boite)
    boite.verifie(set(la) == set(gardes) | set(jetee.mondes) and all(la[k][2] == m.marques for k, m in (gardes | jetee.mondes).items() if k in la), f"dedans, avec toutes leurs parties : {sorted(v[1] for v in la.values())}")
    fige = photo(bac_)
    liste = boite.launcher(ACTUEL, appeler("trash_bin.gd", "items"))[0]["rendu"]
    boite.verifie(sorted(l["name"] for l in liste) == sorted([*noms_jetes, "Jetée"]), f"la page montrera : {[(l['kind'], l['name'], l.get('days_left')) for l in liste]}")
    # La vraie V : rien nulle part, et elle vit sa vie, avec un monde du même nom.
    tout, page = boite.launcher(version, {"faire": "instances_tout", "version": version}, cliquer("instances"))
    boite.verifie("Jetée" not in json.dumps([tout, page], ensure_ascii=False) and "poubelle" not in json.dumps([tout, page], ensure_ascii=False).lower(), f"le launcher {version} n'en montre rien")
    i.passe(ACTUEL if version == "0.1.3.3" else version, version)
    vue = boite.jeu(version, {"faire": "lister"}, instance=i.place)[0]
    boite.note(f"en {version}, montrés « supprimés » : {[s['name'] for l in vue['supprimes'].values() for s in l if s.get('name') in noms_jetes] or 'aucun des mondes jetés'}")
    # Dans de vrais dossiers, un nom n'est pris que par un monde du même dossier.
    ou = "" if version == "0.1.3.3" else places[next(k for k, n in jetes.items() if n == "Accueil")][1]
    i.jeu(version, {"faire": "creer", "nom": "Accueil", "graine": 5, "dans": ou} if ou else {"faire": "creer", "nom": "Accueil", "graine": 5}, i.joue("Accueil"))
    jumeau = i.id("Accueil")
    i.controle(f"une séance en {version}")
    boite.verifie(photo(bac_) == fige, f"la Poubelle n'a pas bougé d'un octet ({len(fige)} fichiers)")
    numero_de = {l["name"]: l["id"] for l in liste}

    def remettre(nom, *avec):
        rendu = boite.launcher(ACTUEL, appeler("trash_bin.gd", "restore", numero_de[nom], *avec, lire_aussi=["needs_place"]))[0]
        boite.verifie(bool(rendu.get("rendu")), f"« {nom} » remis : {rendu.get('rendu') or rendu.get('erreur')} {'(demande où)' if rendu.get('variables', {}).get('needs_place') else ''}".strip())
        return rendu

    def revenu(ident, nom):
        """Le monde est de nouveau dans l'instance, sous ce nom ou « nom (2) » si le sien est pris."""
        ici = i.disque()[0].get(ident, [("", "", [])])[0]
        i.mondes[ident] = gardes[ident]
        if nom == "Accueil":
            boite.verifie(ici[1].startswith("Accueil") and ici[1] != "Accueil", f"le nom était pris : il revient en « {ici[1]} »")
            i.mondes[ident].nom = ici[1]
        i.copies += Counter({k: v for k, v in copies.items() if k[0] == ident})
    if version == "0.1.3.3":
        # Remis dans une instance revenue à la 0.1.3.3 : il a sa ligne, et elle l'ouvre.
        for nom in noms_jetes:
            remettre(nom)
            revenu(next(k for k, n in jetes.items() if n == nom), nom)
        i.controle("remis pendant qu'elle est en 0.1.3.3")
        vue, _ = i.montre(version)
        boite.verifie(set(jetes) <= set(vue), f"la 0.1.3.3 les montre : {[i.mondes[k].nom for k in jetes if k in vue]}")
        i.jeu(version, *[i.joue(k) for k in jetes if k in vue])
        i.passe(ACTUEL, ACTUEL)
        i.controle("puis de nouveau en 0.1.3.6", "dossiers")
    else:
        i.passe(ACTUEL, ACTUEL)
        for nom in noms_jetes:
            remettre(nom)
            revenu(next(k for k, n in jetes.items() if n == nom), nom)
        i.controle("remis", "dossiers")
        apres = i.contenu()
        faux = i.ecarts({k: {c: v for c, v in contenu[k].items() if c != "réglage nom"} for k in jetes}, apres)
        boite.verifie(not faux, "les mêmes fichiers qu'avant" + "".join(f"\n        - {f}" for f in faux))
        places_gardees(i, places, {jumeau: ou}, "remis")
        # Puis la vraie V les ouvre.
        i.passe(version, version)
        i.jeu(version, *[i.joue(k) for k in jetes])
        i.controle(f"rejoués en {version}", "dossiers")
    remettre("Jetée")
    boite.verifie(jetee.place.exists(), "l'instance est revenue à sa place")
    jetee.place = jetee.place if jetee.place.exists() else retrouvee(jetee.place, "Jetée")
    jetee.controle("l'instance remise", "dossiers")
    jetee.jeu("0.1.3.4", jetee.joue("T7"), jetee.joue("T8"))
    jetee.controle("l'instance remise, rejouée en 0.1.3.4")
    reste = boite.launcher(ACTUEL, appeler("trash_bin.gd", "items"))[0]["rendu"]
    boite.verifie(not reste and not dans_le_bac(boite), f"la Poubelle est vide {reste or ''}".strip())
    intact(boite, principal, "tout ce temps")
    p.controle("OrbMeka, à la fin")


def a_moitie(fichier):
    """Tuée pendant l'écriture : le fichier d'à côté s'arrête au milieu, l'original est toujours là."""
    contenu = long(fichier).read_bytes()
    long(f"{fichier}.tmp").write_bytes(contenu[:len(contenu) // 2])


def entre_deux(fichier):
    """Tuée pendant le remplacement : sous Windows, le moteur efface l'ancien fichier, puis donne son nom au nouveau. Il ne reste que celui d'à côté."""
    long(fichier).rename(long(f"{fichier}.tmp"))


def morts(place, arbre):
    """{quoi: (ce que fait la vraie V, à quel moment elle est tuée, ce que cette mort laisse, posé à la main si V a été trop rapide)} ; place : le dossier où elle
    joue ; arbre : de vrais dossiers de mondes."""
    a = Path(place).as_posix()
    creer = {"faire": "creer", "nom": "Naissant", "graine": 9, "terrain": COMMUN}
    coffre_ = "mondes/Sécurisés/Coffre" if arbre else "mondes-securises/Coffre"
    faites = {
        "un monde qui se crée": (creer, {"existe": f"{a}/mondes/Naissant"}, None),
        "un monde créé, sa liste pas encore": (creer, {"existe": f"{a}/mondes/Naissant/monde.json"}, None),
        "la liste qui s'écrit": ({"faire": "renommer", "monde": "Accueil", "nom": "Accueil bis"}, {"existe": f"{a}/worlds.json.tmp"}, lambda: a_moitie(f"{a}/worlds.json")),
        "la liste qui se remplace": ({"faire": "renommer", "monde": "Accueil", "nom": "Accueil bis"}, {"absent": f"{a}/worlds.json"}, lambda: entre_deux(f"{a}/worlds.json")),
        "une partie qui s'enregistre": ({"faire": "jouer", "monde": "Coffre", "marque": 77}, {"existe": f"{a}/{coffre_}/joueur.json.tmp"}, lambda: a_moitie(f"{a}/{coffre_}/joueur.json")),
        "une partie, ses objets": ({"faire": "jouer", "monde": "Coffre", "marque": 77}, {"existe": f"{a}/{coffre_}/objets.json.tmp"}, lambda: entre_deux(f"{a}/{coffre_}/objets.json")),
    }
    if not arbre:
        faites |= {
            "un monde qui change de liste": ({"faire": "deplacer", "monde": "Tout neuf", "liste": "versions"}, {"existe": f"{a}/mondes-versions/Tout neuf"}, None),
            "un monde déjà dans l'autre liste": ({"faire": "deplacer", "monde": "Tout neuf", "liste": "versions"}, {"existe": f"{a}/worlds.json.tmp"}, None),
        }
    return faites


def suivre_la_mort(i, action):
    """Tuée au milieu, l'action est faite ou pas : le registre prend ce que dit le disque, seulement pour ce monde-là, et seulement l'un des deux."""
    vivants = i.disque()[0]
    if action["faire"] == "creer":
        for ident, vus in vivants.items():
            if ident not in i.mondes and vus[0][1] == action["nom"]:
                i.mondes[ident] = Monde(action["nom"], vus[0][2])
    elif action["faire"] in ("renommer", "jouer"):
        # Déjà renommé dans le registre : rien de plus à suivre.
        ident = next((k for k, m in i.mondes.items() if m.nom == action["monde"]), None)
        if ident is None:
            return
        nom, marques = vivants.get(ident, [("", "", [])])[0][1:]
        monde = i.mondes[ident]
        if action["faire"] == "renommer" and nom == action["nom"]:
            monde.nom = nom
        elif action["faire"] == "jouer" and marques[:-1] == monde.marques:
            monde.marques = marques


@essai("reparer", ["0.1.3.5", "0.1.3.4", "0.1.3.3", "0.1.2.6"], attend=DERNIERE)
def reparer(version, boite):
    """La vraie V tuée au milieu d'une écriture, dans OrbMeka ou dans une instance ; « Réparer » regarde sans rien toucher, répare, ne trouve plus rien ; puis V relit tout."""
    arbre = not plus_vieille(version, "0.1.3.4")
    modeles = [("p", "OrbMeka", anciens_mondes(boite, version))]
    if version != "0.1.2.6":
        instance = remplir(boite, "0.1.3.3")
        if arbre:
            instance.passe(version, version)
        modeles.append(("i", "instance", instance))
    for lettre, ou, modele in modeles:
        en_arbre = arbre and ou == "instance"
        cas = list(morts("", en_arbre))
        if en_arbre:
            cas.append("un rangement arrêté en route")
        for n, quoi in enumerate(cas):
            with part(boite, f"{lettre}{n}", f"{ou}, {quoi}") as ici:
                i = modele.ailleurs(ici)
                if quoi in morts("", en_arbre):
                    action, regle, reste = morts(i.place, en_arbre)[quoi]
                    fini = ici.jeu(version, action | {"tuer": regle}, instance=i.dans, mort=True)
                    suivre_la_mort(i, action)
                    if fini is not None and reste:
                        reste()
                else:
                    reste = None
                    fini = None if not i.passe(version, "0.1.3.3", tuer={"dossiers": f"{i.place.as_posix()}/mondes-versions", "nombre": 1}) else []
                # Le joueur ne revient pas dans la seconde : un fichier d'à côté n'est plus « en train de s'écrire ». Tout vieillit pareil : « Réparer » compare
                # les dates, et ce qui a été écrit à côté doit rester plus récent que les copies de sécurité faites avant.
                for fichier in [f for f in long(i.place).rglob("*") if f.is_file()]:
                    quand = fichier.stat().st_mtime - 600
                    os.utime(fichier, (quand, quand))
                la = sorted(p.relative_to(long(i.place)).as_posix() for p in long(i.place).rglob("*.tmp"))
                ici.note(f"{'tuée' if fini is None else 'trop rapide, posé à la main' if reste else 'trop rapide, fini'} ; à côté : {la or 'rien'}")
                # Le témoin : ce que V en ferait sans réparer.
                sans = i.ailleurs(Boite(f"{ici.nom}x"))
                vue = sans.boite.jeu(version, {"faire": "lister"}, instance=sans.dans)[0]
                montres = {m["id"]: m for l in vue["listes"].values() for m in l["mondes"]}
                abimes = [i.mondes[k].nom for k in i.mondes if k not in montres or (i.mondes[k].marques and montres[k]["fichiers"] < 3)]
                ici.note(f"sans réparer, la {version} {'montrerait tout' if not abimes else f'perdrait de vue {abimes}'}")
                mondes = {k: max((each[2] for each in v), key=len) for k, v in i.disque()[0].items()}
                rendu = ici.jeu(ACTUEL, {"faire": "reparer"})[0]
                if not ici.verifie(rendu["ok"], f"« Réparer » {rendu.get('erreur') or ''}".strip()):
                    continue
                # Dans le doute, « Réparer » le dit sans rien changer (« can » : faux) : seul ce qu'il disait savoir réparer doit avoir disparu.
                dits = [v["words"] for v in rendu["vu"] + rendu["reste"] if not v["can"]]
                restent = [v["words"] for v in rendu["reste"] if v["can"]]
                ici.note(f"vu : {[(v['where'], v['words'], 'réparé' if v['can'] else 'seulement dit') for v in rendu['vu']] or 'tout va bien'} ; fait : {rendu['fait']}")
                ici.verifie(not rendu["touches"], f"regarder ne touche à rien {rendu['touches'] or ''}".strip())
                ici.verifie(not restent, f"une deuxième fois : plus rien qu'il sache réparer {restent or ''}".strip())
                # Une liste dont il ne reste que le fichier d'à côté revient déjà en ouvrant le bureau, avant « Réparer » : V doit alors tout montrer.
                if abimes and not rendu["vu"]:
                    apres = ici.jeu(version, {"faire": "lister"}, instance=i.dans)[0]
                    la = {m["id"] for l in apres["listes"].values() for m in l["mondes"]}
                    oublies = [i.mondes[k].nom for k in i.mondes if k not in la]
                    ici.verifie(not oublies, f"ce que V perdrait de vue est revenu en ouvrant le bureau {oublies or ''}".strip())

                # Un fichier remis depuis son « .tmp » peut rendre la partie tuée en route : en plus, jamais en moins.
                def rien_de_perdu(quand):
                    la = i.disque()[0]
                    moins = [i.mondes[k].nom if k in i.mondes else k for k, v in mondes.items() if not any(each[2][:len(v)] == v for each in la.get(k, []))]
                    ici.verifie(not moins, f"{quand} : aucun monde n'a perdu une partie ({len(mondes)}) {moins or ''}".strip())
                rien_de_perdu("réparé")
                if quoi in morts("", en_arbre):
                    suivre_la_mort(i, action)
                if dits:
                    # Le joueur est prévenu ; V l'ouvre telle quelle, et rien ne disparaît du disque. Pas rejouée : une ligne sans son dossier y serait recréée vide.
                    vue = ici.jeu(version, {"faire": "lister"}, instance=i.dans)[0]
                    montres = {m["id"] for l in vue["listes"].values() for m in l["mondes"]}
                    ici.note(f"seulement dit : {dits} ; la {version} ne montre pas {[m.nom for k, m in i.mondes.items() if k not in montres] or 'rien de moins'}")
                    rien_de_perdu(f"ouverte par la {version}")
                    continue
                if en_arbre:
                    # Dans de vrais dossiers, V finit elle-même en s'ouvrant : un monde dont il ne manquait que le nom de sa fiche, une ligne d'avant un renommage.
                    i.montre(version)
                    if quoi in morts("", en_arbre):
                        suivre_la_mort(i, action)
                i.controle("réparé")
                vue, gardes = i.montre(version)
                ici.verifie(set(i.mondes) <= set(vue) | gardes, f"la {version} les montre tous {[i.mondes[k].nom for k in i.mondes if k not in vue and k not in gardes] or ''}".strip())
                i.jeu(version, *[i.joue(k) for k in vue if k in i.mondes])
                i.controle(f"rejoués en {version}")
