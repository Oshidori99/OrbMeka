# Partie 2 du banc (essais.py --partie 2) : une instance qui passe d'une version du jeu à une autre, avec la 0.1.3.4 (vrais dossiers de mondes, #441).
# Le registre (Instance.mondes) sait ce que chaque monde doit contenir : chaque partie jouée laisse sa marque. Après chaque étape, « controle » relit le disque :
# chaque monde là une seule fois, avec toutes ses parties, aucune copie de sécurité partie, aucune ligne de liste sans son dossier (il serait recréé vide).
import copy
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

from banc import *

NOMS_ICI = ["temoin", "aller", "chaine", "launcher", "coupe", "petite", "pieges", "imbrique"]
COUPURES = 3
LISTES = {"default": ("worlds.json", "mondes"), "secure": ("mondes-securises.json", "mondes-securises"), "versions": ("mondes-versions.json", "mondes-versions")}
# Un terrain que toutes les versions du banc savent ouvrir ; plus vieux encore : un « ancien monde » pour toutes.
COMMUN, VIEUX = 34, 30
AVEC_COPIES = ("0.1.3.2", "0.1.3.3", "0.1.3.4", "0.1.3.5", ACTUEL)


def dossier_copies(place):
    """Les copies de sécurité d'une instance : « copie-des-mondes » depuis la 0.1.3.6, « mondes-copies » avant."""
    return next((place / nom for nom in ("copie-des-mondes", "mondes-copies") if (place / nom).exists()), place / "mondes-copies")


class Monde:
    def __init__(self, nom, marques=()):
        self.nom, self.marques = nom, list(marques)


class Instance:
    def __init__(self, boite, version, faite=None):
        self.boite, self.version = boite, version
        if faite is None:
            faite = boite.fait("0.1.3.3", {"faire": "instance_creer", "nom": "I", "version": version})
            boite.maisons[faite["chemin"]] = faite
            faite = faite["chemin"]
        self.place = Path(faite)
        self.mondes = {}
        self.copies = Counter()
        self.marque = 0

    # Son dossier ; la 0.1.3.6 a pu l'amener ailleurs (Boite.ou_est).
    @property
    def place(self):
        return self.boite.ou_est(self._place)

    @place.setter
    def place(self, chemin):
        self._place = Path(chemin)

    # Où une version s'ouvre pour y jouer (Boite.jeu : instance).
    @property
    def dans(self):
        return self.place

    def ailleurs(self, boite):
        """La même instance, telle qu'elle est, dans une autre boîte."""
        place = boite.principal.parent / self.place.relative_to(self.boite.principal.parent)
        shutil.copytree(long(self.place), long(sur(place)), ignore=shutil.ignore_patterns("logs", "shader_cache"))
        autre = Instance(boite, self.version, place)
        autre.mondes, autre.copies, autre.marque = copy.deepcopy(self.mondes), self.copies.copy(), self.marque
        return autre

    def demander(self, launcher, action, tuer):
        return self.boite.launcher(launcher, action, mort=tuer is not None)

    # Le launcher de cette version fait passer l'instance à une autre version du jeu.
    def passe(self, launcher, version, tuer=None):
        action = {"faire": "instance_version", "instance": self.place.as_posix(), "version": numero(version)}
        if tuer is not None:
            action["tuer"] = tuer
        avant = self.contenu()
        rendu = self.demander(launcher, action, tuer)
        if rendu is None:
            return False
        rendu = rendu[0]
        self.duree = rendu["duree_us"]
        if self.boite.verifie(rendu["ok"], f"launcher {numero(launcher)} : instance en {numero(version)} {rendu.get('erreur', '')}".strip()):
            self.place = Path(rendu["chemin"])
            self.boite.maisons[rendu["chemin"]] = rendu
            self.version = version
            faux = self.ecarts(avant, self.contenu())
            self.boite.verifie(not faux, f"chaque fichier et chaque réglage des {len(avant)} mondes est resté le même" + "".join(f"\n        - {f}" for f in faux))
        return True

    def ecarts(self, avant, apres):
        """Entre deux « contenu ». Un réglage qu'une vieille version ne connaissait pas peut s'ajouter (la 0.1.3.4 l'écrit avec sa valeur habituelle) ; un fichier, jamais."""
        faux = []
        for ident, contenu in avant.items():
            la = apres.get(ident, {})
            changes = [(c, a, la.get(c)) for c, a in contenu.items() if la.get(c) != a] + [("en plus", c) for c in la if c not in contenu and not c.startswith("réglage ")]
            if changes:
                faux.append(f"« {self.mondes[ident].nom if ident in self.mondes else ident} » : {changes[:3]}")
        return faux

    # Le launcher de la 0.1.3.4 juste avant de lancer (Instances.launch).
    def prepare(self, version):
        rendu = self.boite.launcher(ACTUEL, {"faire": "instance_preparer", "instance": self.place.as_posix(), "version": numero(version)})[0]
        self.boite.verifie(rendu["ok"], f"launcher {numero(ACTUEL)} : prêt pour la {numero(version)} {rendu.get('erreur', '')}".strip())

    def jeu(self, version, *actions):
        rendus = self.boite.jeu(version, *actions, instance=self.dans)
        self.suivre(version, actions, rendus)
        return rendus

    # Le registre suit ce que cette version vient de faire.
    def suivre(self, version, actions, rendus):
        for action, rendu in zip(actions, rendus):
            quoi = action["faire"]
            self.boite.verifie(rendu["ok"], f"{numero(version)} : {quoi} {action.get('monde', action.get('nom', ''))} {rendu.get('erreur') or ''}".strip())
            if not rendu.get("ok"):
                continue
            if quoi == "creer":
                self.mondes[rendu["id"]] = Monde(action["nom"])
            elif quoi == "dupliquer":
                self.mondes[rendu["id"]] = Monde(rendu["nom"], self.mondes[self.id(action["monde"])].marques)
            elif quoi == "reprendre":
                self.mondes[self.id(action["monde"])].marques = action["marques"]
            elif quoi in ("jouer", "renommer", "supprimer"):
                ident = self.id(action["monde"])
                monde = self.mondes[ident]
                if quoi == "jouer":
                    monde.marques.append(f"essai-{numero(version)}-{action['marque']}")
                    self.boite.verifie(rendu["marques"] == monde.marques, f"{numero(version)} : « {monde.nom} » s'ouvre avec tout ce qui y a été joué {'' if rendu['marques'] == monde.marques else (rendu['marques'], monde.marques)}")
                elif quoi == "renommer":
                    monde.nom = action["nom"]
                else:
                    del self.mondes[ident]
                    if not action.get("garder_copies"):
                        self.copies = Counter({k: v for k, v in self.copies.items() if k[0] != ident})

    def id(self, monde):
        return monde if monde in self.mondes else next(k for k, v in self.mondes.items() if v.nom == monde)

    def joue(self, monde):
        self.marque += 1
        return {"faire": "jouer", "monde": monde, "marque": self.marque}

    # --- Le disque ---

    def contenu(self):
        """{identifiant: chacun de ses fichiers, et chaque réglage de monde.json} : tout ce qu'un rangement ne doit jamais changer (« animaux » vide ou absent : pareil pour toutes les versions)."""
        tout = {}
        for ident, vus in self.disque()[0].items():
            dossier = long(self.place) / vus[0][0]
            dedans = [Path(v[0]).relative_to(vus[0][0]).as_posix() + "/" for each in self.disque()[0].values() for v in each if v[0].startswith(vus[0][0] + "/")]
            fichiers = {k: v for k, v in photo(dossier).items() if k != "monde.json" and not k.endswith(".tmp") and not k.startswith(("copies/", *dedans))}
            tout[ident] = fichiers | {f"réglage {k}": v for k, v in lire(dossier / "monde.json").items() if k not in ("dossier", "dossier_suivant") and (k, v) != ("animaux", {})}
        return tout

    def disque(self):
        """({identifiant: [(adresse, nom, marques)]}, copies : Counter de (identifiant, empreinte de tout son contenu))"""
        vivants, copies = {}, Counter()
        for adresse, (ident, nom, marques) in mondes_du_disque(self.place).items():
            dossier = long(self.place) / adresse
            if any(part.startswith(".") for part in Path(adresse).parts):
                continue
            # Un monde posé dans un autre est aussi dans ses copies : il fait partie d'elles.
            if any((parent / "copie.json").exists() for parent in list(dossier.parents)[:len(Path(adresse).parts) - 1]):
                continue
            if (dossier / "copie.json").exists():
                copies[(lire(dossier / "copie.json")["monde"].get("id"), hashlib.md5(json.dumps(photo(dossier), sort_keys=True).encode()).hexdigest())] += 1
            else:
                vivants.setdefault(ident, []).append((adresse, nom, marques))
        return vivants, copies

    def lignes(self):
        for liste, (fichier, dossier) in LISTES.items():
            if (self.place / fichier).exists():
                for ligne in lire(self.place / fichier)["worlds"]:
                    yield liste, dossier, ligne

    def controle(self, quand, rangement=None):
        """rangement : « dossiers » (0.1.3.4), « listes » (avant), None : au milieu."""
        vivants, copies = self.disque()
        faux = []
        for ident, monde in self.mondes.items():
            vus = vivants.get(ident, [])
            if not vus:
                faux.append(f"« {monde.nom} » PERDU")
            elif len(vus) > 1:
                faux.append(f"« {monde.nom} » EN DOUBLE : {[(v[0], len(v[2])) for v in vus]}")
            elif vus[0][2] != monde.marques:
                faux.append(f"« {monde.nom} » a {vus[0][2]}, attendu {monde.marques} ({vus[0][0]})")
            elif vus[0][1] != monde.nom:
                faux.append(f"« {monde.nom} » s'appelle maintenant « {vus[0][1]} » ({vus[0][0]})")
        faux += [f"monde INCONNU : {vus}" for ident, vus in vivants.items() if ident not in self.mondes]
        parties = self.copies - copies
        if parties:
            faux.append(f"{sum(parties.values())} copie(s) de sécurité PERDUE(S) : {[self.mondes[k[0]].nom if k[0] in self.mondes else k[0] for k in parties]}")
        self.copies = copies
        nommes = []
        for liste, dossier, ligne in self.lignes():
            if isinstance(ligne, str):
                nommes.append(ligne)
                continue
            place = f"{dossier}/{ligne.get('folder', ligne['id'])}"
            if not any(v[0].lower() == place.lower() for v in vivants.get(ligne["id"], [])):
                faux.append(f"ligne SANS SON DOSSIER, recréé vide par une ancienne version : {liste} « {ligne['name']} » ({place})")
        adresses = {v[0] for vus in vivants.values() for v in vus}
        listes = {f"{dossier}/{ligne.get('folder', ligne['id'])}" for _, dossier, ligne in self.lignes() if isinstance(ligne, dict)}
        dedans = {a for a in adresses if a.startswith("mondes/") and a.count("/") > 1}
        if rangement is not None:
            # Chaque monde se trouve : par une ligne, ou au moins par son nom (celui qu'une ancienne version ne montre pas).
            if (adresses - listes) != dedans or sorted(nommes) != sorted(a.removeprefix("mondes/").replace("/", " › ") for a in dedans):
                faux.append(f"listes et dossiers pas d'accord : sans ligne {sorted(adresses - listes)}, noms {sorted(nommes)}")
        if rangement == "dossiers":
            restes = [n for n in ("mondes-securises", "mondes-securises.json", "mondes-versions", "mondes-dossiers.json", "mondes-places.json") if (self.place / n).exists()]
            restes += [p.relative_to(long(self.place)).as_posix() for p in (long(self.place) / "mondes").rglob("copies") if p.is_dir() and not (p / "monde.json").exists()]
            if restes or any(not a.startswith("mondes/") for a in adresses):
                faux.append(f"restes de l'ancienne organisation : {restes}")
        self.compter(quand, len(adresses), rangement is not None)
        self.boite.verifie(not faux, f"{quand} : {len(self.mondes)} mondes, {sum(copies.values())} copies" + "".join(f"\n        - {f}" for f in faux))
        return not faux

    # 5. count_worlds de la 0.1.3.3 : les listes de ce moment sont mises de côté, comptées toutes ensemble à la fin (un seul programme).
    def compter(self, quand, vrais, exact):
        dossier = self.boite.place / "etats" / str(len(self.boite.a_compter))
        dossier.mkdir(parents=True)
        for nom in ["instance.json"] + [f for f, _ in LISTES.values()]:
            if (self.place / nom).exists():
                shutil.copy(self.place / nom, dossier)
        self.boite.a_compter.append((quand, dossier, vrais, exact))

    # Ce que montre cette version : {identifiant: (liste, sous-dossier)}, identifiants gardés sans être montrés.
    def montre(self, version):
        vue = self.boite.jeu(version, {"faire": "lister"}, instance=self.dans)[0]
        mondes = {m["id"]: (liste, m["sous_dossier"]) for liste, l in vue["listes"].items() for m in l["mondes"]}
        gardes = {l["id"] for each in vue["listes"].values() for l in each["lignes_illisibles"] if isinstance(l, dict)}
        for each in vue["listes"].values():
            if each["repare"]:
                self.boite.verifie(False, f"{numero(version)} : a dû réparer : {each['repare']}")
        if vue["arbre"] and vue["bloques"]:
            self.boite.verifie(False, f"{numero(version)} : bloqués : {vue['bloques']}")
        return mondes, gardes


def compte_final(boite):
    if boite.a_compter:
        rendus = boite.launcher("0.1.3.3", *[{"faire": "instance_compter", "instance": dossier.as_posix()} for _, dossier, _, _ in boite.a_compter])
        vides = [(q, v) for (q, _, v, _), r in zip(boite.a_compter, rendus) if v and not r["mondes"]]
        faux = [f"{q} : {r['mondes']} au lieu de {v}" for (q, _, v, exact), r in zip(boite.a_compter, rendus) if exact and r["mondes"] != v]
        boite.verifie(not vides and not faux, f"launcher 0.1.3.3 : jamais comptée vide en {len(rendus)} moments, compte juste une fois rangée {vides or ''}{faux or ''}".strip())
        milieu = [f"{r['mondes']} pour {v}" for (_, _, v, exact), r in zip(boite.a_compter, rendus) if not exact and r["mondes"] != v]
        if milieu:
            boite.note(f"compte de la 0.1.3.3 au milieu d'un passage : {', '.join(milieu)}")


# --- Des mondes, et ce que le joueur en fait ---

def retrouver(place):
    """Le même dossier d'instance, sous un autre nom : un launcher tué juste après l'avoir renommé. « Mon jeu » (0.1.3.6), faite toute seule à côté, n'est pas elle."""
    if Path(place).exists():
        return Path(place)
    (seule,) = [d for d in Path(place).parent.iterdir() if (d / "instance.json").exists() and not lire(d / "instance.json").get("par_defaut")]
    return seule


def remplir(boite, version, i=None, avant="Avant 2026"):
    """Une instance dans cette version (ou i, le jeu principal) : ses trois listes, des sous-dossiers, une exception, des copies de sécurité."""
    i = i or Instance(boite, version)
    creer = lambda nom, terrain=COMMUN: {"faire": "creer", "nom": nom, "graine": 7, "terrain": terrain}
    i.jeu(version, creer("Accueil"), creer("Été à la mer"), creer("Coffre"), creer("Ancien", VIEUX), creer("Vieux jeu", VIEUX), creer("Exception", VIEUX), creer("Tout neuf"))
    i.jeu(version, *[i.joue(n) for n in ("Accueil", "Été à la mer", "Coffre", "Ancien", "Vieux jeu", "Exception")])
    rendus = i.jeu(version, {"faire": "ranger", "monde": "Été à la mer", "sous_dossier": "Vacances: été"}, {"faire": "deplacer", "monde": "Coffre", "liste": "secure"},
                   *[{"faire": "deplacer", "monde": n, "liste": "versions"} for n in ("Ancien", "Vieux jeu", "Exception")],
                   {"faire": "ranger", "monde": "Vieux jeu", "sous_dossier": avant}, {"faire": "deplacer", "monde": "Exception", "liste": "default"})
    if version in AVEC_COPIES:
        i.jeu(version, {"faire": "copier", "monde": "Accueil"}, i.joue("Accueil"), {"faire": "copier", "monde": "Accueil"}, {"faire": "copier", "monde": "Coffre"},
              creer("Parti"), i.joue("Parti"), {"faire": "copier", "monde": "Parti"}, {"faire": "supprimer", "monde": "Parti", "garder_copies": True})
    i.copies = i.disque()[1]
    return i


def ranger_en_dossiers(i, version=ACTUEL):
    """Le joueur, en 0.1.3.4 : un dossier dans un dossier, un dossier protégé, un nouveau monde dedans, et un dossier de monde copié dans l'explorateur."""
    i.jeu(version, i.joue("Été à la mer"), {"faire": "ranger", "monde": "Accueil", "sous_dossier": "Souvenirs/Été"}, {"faire": "proteger", "dossier": "Château"},
          {"faire": "creer", "nom": "Gardé", "graine": 3, "dans": "Château"}, i.joue("Gardé"), {"faire": "copier", "monde": "Gardé"},
          {"faire": "creer", "nom": "Neuf", "graine": 4}, i.joue("Neuf"), {"faire": "copier", "monde": "Accueil"})
    mer = i.id("Été à la mer")
    source = next(v[0] for v in i.disque()[0][mer])
    shutil.copytree(i.place / source, i.place / "mondes" / "Souvenirs" / Path(source).name)
    vue = i.montre(version)[0]
    jumeau = [k for k in vue if k not in i.mondes]
    if i.boite.verifie(len(jumeau) == 1 and {vue[jumeau[0]][1], vue[mer][1]} == {"Souvenirs", Path(source).parent.relative_to("mondes").as_posix()}, f"un dossier de monde copié dans l'explorateur devient un autre monde ({len(jumeau)})"):
        i.mondes[jumeau[0]] = Monde("Été à la mer", i.mondes[mer].marques)
    return vue


def vivre(i, version, grand=True):
    """Une séance dans cette version : jouer, créer, renommer, supprimer, déplacer, sur ce qu'elle montre. Rend ce que chaque monde touché devient en 0.1.3.4."""
    vue, _ = i.montre(version)
    par = lambda liste: [k for k, v in vue.items() if v[0] == liste]
    nom = f"Né en {numero(version)} {i.marque}"
    devient, actions = {}, []
    libres = par("default") + par("versions")
    if libres:
        actions.append(i.joue(libres[0]))
    if len(libres) > 1:
        actions.append({"faire": "renommer", "monde": libres[1], "nom": f"Autre nom {i.marque}"})
    if grand and len(par("versions")) > 0:
        # Un monde de « Versions sécurisées » ramené dans « Par défaut », et l'inverse.
        actions.append({"faire": "deplacer", "monde": par("versions")[-1], "liste": "default"})
        devient[par("versions")[-1]] = ""
    if grand and len(par("default")) > 3:
        actions.append({"faire": "deplacer", "monde": par("default")[2], "liste": "versions"})
        devient[par("default")[2]] = "Versions sécurisées"
        parti = par("default")[3]
        actions.append({"faire": "supprimer", "monde": parti, **({"garder_copies": True} if version in AVEC_COPIES else {})})
        devient[parti] = None
    actions += [{"faire": "creer", "nom": nom, "graine": 5, "terrain": COMMUN}, i.joue(nom)]
    i.jeu(version, *actions)
    devient[i.id(nom)] = ""
    return devient


def places_gardees(i, avant, devient, quand):
    apres = {k: v[1] for k, v in i.montre(ACTUEL)[0].items()}
    faux = []
    for ident, monde in i.mondes.items():
        voulu = devient.get(ident, avant.get(ident, ("", None))[1])
        if voulu is not None and apres.get(ident) != voulu:
            faux.append(f"« {monde.nom} » dans « {apres.get(ident)} », attendu « {voulu} »")
    i.boite.verifie(not faux, f"{quand} : chaque monde à sa place" + "".join(f"\n        - {f}" for f in faux))
    return {k: ("default", v) for k, v in apres.items()}


def montre_tout(i, version, avant):
    """Revenue à cette version : tous les mondes y sont, sauf ceux des dossiers protégés (et ceux, gardés, d'un terrain trop récent)."""
    vue, gardes = i.montre(version)
    caches = {k for k in i.mondes if avant.get(k, ("", ""))[1].split("/")[0] in ("Château", "Sécurisés")}
    faux = [i.mondes[k].nom for k in set(i.mondes) - set(vue) - gardes - caches]
    i.boite.verifie(not faux and not caches & set(vue), f"{numero(version)} : montre {len(vue)} mondes, garde sans les montrer {len(gardes)} trop récents ou du même nom et {len(caches)} protégés {faux or ''}".strip())


# --- Les essais ---

@essai("temoin", ["0.1.3.3"])
def temoin(version, boite):
    """Le banc lui-même : chaque dégât fait exprès doit être vu par « controle » ou « contenu »."""
    bon = remplir(boite, version)
    bon.passe(ACTUEL, ACTUEL)
    bon.controle("témoin", "dossiers")
    monde = lambda i: long(i.place) / "mondes" / "Accueil"

    def marque(i):
        objets = lire(monde(i) / "objets.json")
        objets["cailloux_casses"].pop()
        (monde(i) / "objets.json").write_text(json.dumps(objets), encoding="utf-8")

    def ligne(i):
        lu = lire(i.place / "worlds.json")
        lu["worlds"].append({"id": "1", "name": "Rien", "folder": "Rien"})
        ecrire(i.place / "worlds.json", lu)
    degats = {"une partie jouée en moins": marque, "un monde effacé": lambda i: effacer(i.place / "mondes" / "Accueil"),
              "un monde en double": lambda i: shutil.copytree(monde(i), monde(i).with_name("Autre")), "une ligne sans dossier": ligne,
              "une copie effacée": lambda i: effacer(next((dossier_copies(i.place) / "Accueil").glob("2*"))),
              "une copie abîmée": lambda i: (next((dossier_copies(long(i.place)) / "Accueil").glob("2*")) / "joueur.json").unlink(),
              "une zone effacée": lambda i: next(monde(i).glob("zones/*")).unlink()}
    for nom, casser in degats.items():
        autre = bon.ailleurs(Boite(f"{boite.nom}-x"))
        avant = autre.contenu()
        casser(autre)
        autre.controle(nom, "dossiers")
        boite.verifie(bool(autre.boite.echecs) or autre.contenu() != avant, f"vu : {nom}")
    compte_final(boite)


@essai("aller", A_LISTES)
def aller(version, boite):
    """1. V → 0.1.3.4 → le joueur range → V : jouer, créer, renommer, supprimer, déplacer → 0.1.3.4 ; puis un aller et retour pour rien."""
    i = remplir(boite, version)
    i.controle(f"faite en {version}")
    i.passe(ACTUEL, ACTUEL)
    i.controle("passée en 0.1.3.4", "dossiers")
    vue = {i.mondes[k].nom: v[1] for k, v in i.montre(ACTUEL)[0].items()}
    boite.verifie(vue == {"Accueil": "", "Été à la mer": "Vacances_ été", "Coffre": "Sécurisés", "Ancien": "Versions sécurisées", "Vieux jeu": "Versions sécurisées/Avant 2026", "Exception": "", "Tout neuf": ""},
                  f"les trois listes sont devenues des dossiers {vue}")
    avant = ranger_en_dossiers(i)
    i.controle("rangée par le joueur", "dossiers")
    i.passe(ACTUEL, version)
    i.controle(f"revenue en {version}", "listes")
    montre_tout(i, version, avant)
    devient = vivre(i, version)
    i.controle(f"une séance en {version}")
    i.passe(ACTUEL, ACTUEL)
    i.controle("de nouveau en 0.1.3.4", "dossiers")
    avant = places_gardees(i, avant, devient, "de nouveau en 0.1.3.4")
    # Pour rien, deux fois : les mêmes places. La première peut encore copier un monde dont la 0.1.3.4 vient de compléter les réglages ; la deuxième, rien.
    for tour in ("un aller et retour pour rien", "un deuxième"):
        copies = i.copies.copy()
        i.passe(ACTUEL, version)
        i.montre(version)
        i.passe(ACTUEL, ACTUEL)
        i.controle(tour, "dossiers")
        places_gardees(i, avant, {}, tour)
        en_plus = i.copies - copies
        texte = f"{tour} : {sum(en_plus.values())} copie(s) de sécurité en plus {', '.join(sorted(i.mondes[k[0]].nom for k in en_plus))}".strip()
        boite.verifie(not en_plus, texte) if tour == "un deuxième" else boite.note(texte)
    rangement = i.jeu(ACTUEL, {"faire": "ranger_anciens"})[0]
    boite.verifie(i.montre(ACTUEL)[0][i.id("Exception")][1] == "" if any(m.nom == "Exception" for m in i.mondes.values()) else True, f"« Exception » n'est jamais rangée toute seule ({rangement['nombre']} anciens rangés)")
    i.controle("anciens mondes rangés tout seuls", "dossiers")
    compte_final(boite)


CHAINES = {"0.1.3.3": ("0.0.8.115", "0.1.2.6"), "0.0.8.115": ("0.1.3.3", "0.1.3.2"), "0.1.2.6": ("0.1.3.2", "0.0.8.115"), "0.1.3.2": ("0.1.2.6", "0.1.3.3")}


@essai("chaine", A_LISTES)
def chaine(version, boite):
    """2. V1 → 0.1.3.4 → V2 → 0.1.3.4 → V3 → 0.1.3.4, puis V2 → V3 sans passer par la 0.1.3.4."""
    i = remplir(boite, version)
    i.passe(ACTUEL, ACTUEL)
    avant = ranger_en_dossiers(i)
    for autre in CHAINES[version]:
        i.passe(ACTUEL, autre)
        i.controle(f"passée en {autre}", "listes")
        montre_tout(i, autre, avant)
        devient = vivre(i, autre)
        i.passe(ACTUEL, ACTUEL)
        i.controle(f"retour de la {autre}", "dossiers")
        avant = places_gardees(i, avant, devient, f"retour de la {autre}")
    un, deux = CHAINES[version]
    i.passe(ACTUEL, un)
    devient = vivre(i, un, False)
    i.passe(ACTUEL, deux)
    i.controle(f"de la {un} à la {deux} directement", "listes")
    montre_tout(i, deux, avant)
    devient |= vivre(i, deux, False)
    i.passe(ACTUEL, ACTUEL)
    i.controle("retour des deux", "dossiers")
    places_gardees(i, avant, devient, "retour des deux")
    compte_final(boite)


@essai("launcher", A_LISTES)
def vieux_launcher(version, boite):
    """3. Le launcher de la 0.1.3.3 change la version sans rien ranger, dans les deux sens ; le launcher ou le jeu 0.1.3.4 reprend."""
    i = remplir(boite, version)
    i.passe("0.1.3.3", NOUVELLE)
    i.controle("mise en 0.1.3.4 par le vieux launcher")
    i.montre(ACTUEL)
    i.controle("le jeu 0.1.3.4 l'ouvre et la range", "dossiers")
    avant = ranger_en_dossiers(i)
    for tour, reprise in enumerate(("launcher", "jeu")):
        i.passe("0.1.3.3", version)
        i.controle(f"remise en {version} par le vieux launcher")
        vue, _ = i.montre(version)
        boite.note(f"la {version} n'y montre que {len(vue)} mondes sur {len(i.mondes)}")
        devient = vivre(i, version, False)
        i.controle(f"une séance en {version} sans rangement")
        if reprise == "launcher":
            i.prepare(version)
            i.controle(f"le launcher 0.1.3.4 la prépare pour la {version}", "listes")
            montre_tout(i, version, avant)
            devient |= vivre(i, version)
            i.passe(ACTUEL, ACTUEL)
        else:
            i.passe("0.1.3.3", NOUVELLE)
            i.montre(ACTUEL)
        i.controle(f"reprise par le {reprise} 0.1.3.4", "dossiers")
        avant = places_gardees(i, avant, devient, f"reprise par le {reprise} 0.1.3.4")
    compte_final(boite)


@essai("coupe", A_LISTES)
def coupe(version, boite):
    """4. Un programme tué au milieu du rangement, dans les deux sens ; la version V ouvre quand même l'instance, puis la 0.1.3.4 la reprend."""
    modele = remplir(boite, version)
    listes = modele.ailleurs(Boite(f"{boite.nom}-l"))
    modele.passe(ACTUEL, ACTUEL)
    avant = ranger_en_dossiers(modele)
    # Le temps d'un rangement entier, pour couper partout, et le nom que prend son dossier.
    places, noms_apres = {}, {}
    for sens, depart, vers in (("vers les listes", modele, version), ("vers les dossiers", listes, ACTUEL)):
        entier = depart.ailleurs(Boite(f"{boite.nom}-t"))
        entier.passe(ACTUEL, vers)
        places[sens], noms_apres[sens] = entier.duree, entier.place.name
        boite.echecs += entier.boite.echecs

    def une(sens, depart, vers, numero_):
        ici = Boite(f"{boite.nom}-{'l' if vers == version else 'd'}{numero_}")
        i = depart.ailleurs(ici)
        # Vers les dossiers, l'instance a déjà son nouveau nom quand ses mondes sont rangés.
        data = i.place.as_posix() if vers == version else i.place.with_name(noms_apres[sens]).as_posix()
        # Des moments précis d'abord, puis n'importe quand.
        precis = [{"existe": f"{data}/mondes-places.json"}, {"dossiers": f"{data}/mondes-versions", "nombre": 2}, {"dossiers": f"{data}/mondes-versions", "nombre": 1}] if vers == version else \
                 [{"dossiers": f"{data}/mondes", "nombre": 8 if version in AVEC_COPIES else 7}, {"existe": f"{data}/mondes/Versions sécurisées/Avant 2026"}, {"existe": f"{data}/mondes/Sécurisés/Coffre"}]
        regle = precis[numero_] if numero_ < len(precis) else {"apres_us": int(places[sens] * (numero_ - len(precis) + 1) / (COUPURES - len(precis) + 1))}
        coupee = not i.passe(ACTUEL, vers, tuer=regle)
        i.place = retrouver(i.place)
        restes = sorted(p.name for p in i.place.iterdir() if p.name.startswith("mondes"))
        quand = f"{sens}, coupure {numero_ + 1}{'' if coupee else ' (trop tard, fini)'}"
        i.controle(quand)
        # Le vieux launcher lance quand même la version V.
        i.passe("0.1.3.3", version)
        devient = vivre(i, version, False)
        i.controle(f"{quand}, puis ouverte en {version}")
        i.passe(ACTUEL, ACTUEL)
        i.controle(f"{quand}, puis reprise en 0.1.3.4", "dossiers")
        if vers == version:
            places_gardees(i, avant, devient, quand)
        compte_final(ici)
        boite.notes += [f"{quand} : {n}" for n in ici.notes if n.startswith("compte")]
        boite.verifie(not ici.echecs, f"{quand} : {json.dumps(regle, ensure_ascii=False).replace(data + '/', '')} ; au milieu : {restes}" + "".join(f"\n      {e}" for e in ici.echecs))

    # Chaque coupure a sa boîte : toutes ensemble (au plus 3 programmes à la fois, comme partout).
    with ThreadPoolExecutor(ENSEMBLE) as fils:
        faites = [fils.submit(une, sens, depart, vers, n) for sens, depart, vers in (("vers les listes", modele, version), ("vers les dossiers", listes, ACTUEL)) for n in range(COUPURES)]
    for faite in faites:
        faite.result()


@essai("petite", ["0.0.8.115", "0.1.3.3"])
def petite(version, boite):
    """5, au pire : une instance dont tous les mondes sont dans les autres listes, tuée juste après leur déplacement ; 0 monde compté, et elle aurait l'air vide."""
    depart = Instance(boite, version)
    depart.jeu(version, *[{"faire": "creer", "nom": n, "graine": 7, "terrain": VIEUX} for n in ("Ancien", "Coffre")], *[depart.joue(n) for n in ("Ancien", "Coffre")],
               {"faire": "deplacer", "monde": "Ancien", "liste": "versions"}, {"faire": "deplacer", "monde": "Coffre", "liste": "secure"})
    loin = depart.ailleurs(Boite(f"{boite.nom}-l"))
    loin.passe(ACTUEL, ACTUEL)

    def une(sens, de, vers, numero_, regle):
        i = de.ailleurs(Boite(f"{boite.nom}-{sens}{numero_}"))
        data = (i.place if vers == version else i.place.with_name(loin.place.name)).as_posix()
        coupee = not i.passe(ACTUEL, vers, tuer={k: f"{data}/{v}" if isinstance(v, str) else v for k, v in regle.items()})
        i.place = retrouver(i.place)
        restes = sorted(p.name for p in i.place.iterdir() if p.name.startswith(("mondes", "worlds")))
        # Le moteur remplace un fichier en l'enlevant d'abord : tué juste entre les deux, son contenu n'est que dans « .tmp », que la 0.1.3.3 ne lit pas.
        entre_deux = "mondes-versions.json" not in restes and "mondes-versions.json.tmp" in restes
        if entre_deux:
            noms_la = lire(i.place / "mondes-versions.json.tmp")["worlds"]
            boite.note(f"{sens} : tuée pendant le remplacement de mondes-versions.json (quelques microsecondes) : le launcher 0.1.3.3 compterait 0 ; tout est dans le .tmp : {noms_la}")
            boite.verifie(len(noms_la) == 2, "le .tmp nomme bien les 2 mondes")
        i.controle(f"{sens}{numero_}")
        if entre_deux:
            i.boite.a_compter[-1] = (*i.boite.a_compter[-1][:2], 0, False)
        i.passe(ACTUEL, ACTUEL)
        i.controle(f"{sens}{numero_} reprise", "dossiers")
        compte_final(i.boite)
        boite.verifie(not i.boite.echecs, f"{sens} : {regle}{'' if coupee else ' (jamais vu, fini)'} ; au milieu : {restes}" + "".join(f"\n      {e}" for e in i.boite.echecs))
    vers_dossiers = [{"existe": "mondes/Versions sécurisées/Ancien"}, {"existe": "mondes/Sécurisés/Coffre"}, {"existe": "mondes/Sécurisés/Coffre", "absent": "mondes-versions.json"}]
    vers_listes = [{"existe": "mondes-places.json"}, {"existe": "mondes-versions/Ancien"}]
    with ThreadPoolExecutor(ENSEMBLE) as fils:
        faites = [fils.submit(une, "d", depart, ACTUEL, n, regle) for n, regle in enumerate(vers_dossiers)] + [fils.submit(une, "l", loin, version, n, regle) for n, regle in enumerate(vers_listes)]
    for faite in faites:
        faite.result()


@essai("pieges", A_LISTES)
def pieges(version, boite):
    """En plus : dans V, le joueur donne à ses mondes le nom de dossiers qu'elle ne montre pas, reprend une copie, range ses anciens mondes, duplique."""
    i = remplir(boite, version)
    i.passe(ACTUEL, ACTUEL)
    avant = ranger_en_dossiers(i)
    i.passe(ACTUEL, version)
    i.controle(f"revenue en {version}", "listes")
    creer = lambda nom: {"faire": "creer", "nom": nom, "graine": 8, "terrain": COMMUN}
    i.jeu(version, creer("Château"), i.joue("Château"), creer("Gardé bis"), {"faire": "renommer", "monde": "Gardé bis", "nom": "Souvenirs"}, i.joue("Souvenirs"),
          {"faire": "renommer", "monde": "Vieux jeu", "nom": "Sécurisés"}, i.joue("Sécurisés"), creer("Copies"), i.joue("Copies"), {"faire": "dupliquer", "monde": "Tout neuf"})
    i.controle("des mondes au nom de dossiers cachés")
    i.jeu(version, {"faire": "supprimer", "monde": "Château"}, creer("Versions sécurisées"), i.joue("Versions sécurisées"))
    i.controle("« Château » supprimé : le dossier protégé reste")
    if version in AVEC_COPIES:
        accueil = i.id("Accueil")
        copies = boite.jeu(version, {"faire": "copies", "monde": accueil}, instance=i.place)[0]["copies"]
        lieu = next(v[0] for v in i.disque()[0][accueil])
        marques = lire(long(i.place) / lieu / "copies" / copies[-1] / "objets.json")["cailloux_casses"]
        boite.verifie(marques != i.mondes[accueil].marques, f"une ancienne copie d'« Accueil » : {len(marques)} partie(s) sur {len(i.mondes[accueil].marques)}")
        i.jeu(version, {"faire": "reprendre", "monde": accueil, "copie": copies[-1], "marques": marques}, i.joue(accueil))
        i.controle("copie reprise")
    i.jeu(version, {"faire": "ranger_anciens"})
    i.controle("anciens mondes rangés tout seuls")
    i.passe(ACTUEL, ACTUEL)
    i.controle("de nouveau en 0.1.3.4", "dossiers")
    vue = i.montre(ACTUEL)[0]
    boite.verifie(vue.get(i.id("Gardé"), ("", "?"))[1] == "Château" and vue.get(i.id("Coffre"), ("", "?"))[1] == "Sécurisés", "« Gardé » et « Coffre » toujours dans leurs dossiers protégés")
    i.jeu(ACTUEL, *[i.joue(k) for k in i.mondes])
    i.controle("chaque monde rejoué en 0.1.3.4", "dossiers")
    compte_final(boite)


@essai("imbrique", A_LISTES)
def imbrique(version, boite):
    """En plus : un monde glissé dans le dossier d'un autre, qu'une ancienne version supprime sans le savoir."""
    i = remplir(boite, version)
    i.passe(ACTUEL, ACTUEL)
    i.jeu(ACTUEL, {"faire": "creer", "nom": "Dedans", "graine": 2}, i.joue("Dedans"))
    (i.place / "mondes" / "Dedans").rename(i.place / "mondes" / "Accueil" / "Dedans")
    i.montre(ACTUEL)
    i.controle("« Dedans » glissé dans « Accueil »", "dossiers")
    i.passe(ACTUEL, version)
    i.controle(f"revenue en {version}", "listes")
    dedans, accueil = i.id("Dedans"), i.id("Accueil")
    sans = i.ailleurs(Boite(f"{boite.nom}-v"))
    vue, _ = i.montre(version)
    i.jeu(version, {"faire": "supprimer", "monde": accueil})
    vivant = dedans in i.disque()[0]
    garde = any(k[0] == dedans for k in i.disque()[1])
    boite.verifie(vivant or garde, f"« Accueil » supprimé en {version} : « Dedans » {'toujours là' if vivant else 'effacé avec lui, mais sa copie de sécurité reste' if garde else 'PERDU, sans copie'}")
    if not vivant:
        del i.mondes[dedans]
    i.passe(ACTUEL, ACTUEL)
    i.controle("de nouveau en 0.1.3.4", "dossiers")
    # Le vieux launcher seul : ses copies ne connaissent pas « Dedans ». Pas un échec : le code de la 0.1.3.3 ne changera plus.
    sans.passe("0.1.3.3", NOUVELLE)
    sans.montre(ACTUEL)
    for copie in list(dossier_copies(sans.place).glob("Dedans*")):
        effacer(copie)
    sans.passe("0.1.3.3", version)
    sans.boite.jeu(version, {"faire": "supprimer", "monde": accueil}, instance=sans.place)
    vivants, copies = sans.disque()
    boite.note(f"passée par le vieux launcher, « Accueil » supprimé en {version} : « Dedans » {'toujours là' if dedans in vivants else 'effacé, sa copie reste' if any(k[0] == dedans for k in copies) else 'perdu, sans copie'}")
    boite.note(f"en 0.1.3.4, mondes supprimés dont les copies restent : {[r['name'] for r in boite.jeu(ACTUEL, {'faire': 'supprimes'}, instance=i.place)[0]['supprimes'].get('default', [])]}")
    compte_final(boite)
