# Partie 10 du banc (essais.py --partie 10), 0.1.3.11 (#451, #497) : les raccourcis de mondes avec les VRAIS programmes : OrbMeka Bureau 0.3 publié, le jeu 0.1.3.10, qui ne les
# connaît pas, le jeu 0.1.3.11 publié, et celui du dépôt. D'abord, à refaire dès que le jeu change :  py -3.13 tools/essais_versions/fabriquer_jeu.py   ; et une fois :
# fabriquer_jeu.py 0.1.3.10 --de v0.1.3.10   et   fabriquer_jeu.py 0.1.3.11 --publie <dossier du zip sorti>
# Dans tous ces essais, « A » (Aventure) est l'instance du vrai monde, « B » (Famille) celle du raccourci.
# - « porte » : le bureau fait le raccourci dans B en 0.1.3.10, la 0.1.3.10 y joue, B passe à la version du dépôt : on ouvre, on change, on revient ; puis B recule et revient encore.
# - « porte-coupee » : la croix pendant la visite, puis le programme tué à chaque moment du passage A ↔ B.
# - « porte-vrai-monde » : raccourci enlevé ; vrai monde renommé, jeté, repris.
# - « porte-versions » : A et B dans des versions du jeu différentes, dans les deux sens ; A déjà ouverte, B prise pendant la visite.
# OrbMeka-Bureau.exe : celui du zip publié (bureaux.py : publie). Deux choses à la place du joueur ou d'Internet : les versions du jeu sont
# posées dans l'instance au lieu d'être téléchargées, et « 9.9 » n'est qu'un numéro écrit dans une fiche.
# Le reste est vrai : pilote.gd est ajouté aux programmes par un fichier override.cfg posé à côté d'eux, et appuie sur leurs vrais boutons. Bureau de Windows à part : rien à
# l'écran du joueur, ni souris, ni son (override.cfg).
# RACCOURCIS_JEUX (variable de Windows) : un autre dossier de jeux que celui de fabriquer_jeu.py.
import re, shutil, subprocess, time
from contextlib import contextmanager

import banc
from banc import *
import bureaux
from bureaux import BureauAPart, PROGRAMME, arreter, en_vie
from fabriquer_jeu import PROGRAMMES

NOMS_ICI = ["porte", "porte-coupee", "porte-vrai-monde", "porte-versions"]
JEUX = Path(os.environ.get("RACCOURCIS_JEUX") or PROGRAMMES)
# La dernière sans raccourcis ; la dernière publiée ; celle du dépôt.
AVANT, PUBLIEE, ICI = "0.1.3.10", "0.1.3.11", NOUVELLE
PILOTE = Path(__file__).resolve().parent / "pilote.gd"
# Une valeur, avec --garder : « Mes mondes » en images, sombre et clair, dans le dossier pilote/ de la boîte de « porte ».
IMAGES = os.environ.get("RACCOURCIS_IMAGES", "")

VIDE = "ERROR: Parse JSON failed. Error at line 0: Unknown error getting token"


class Vrai:
    """Un vrai programme ouvert dans la boîte, et son pilote."""
    def __init__(self, chez, vu):
        self.chez, self.numero, self.version, self.bureau, self.n = chez, vu["numero"], vu["version"], vu["bureau"], 0

    def vivant(self):
        return bool(en_vie(self.numero))

    def demande(self, faire, attendre=True, **mots):
        """Rend l'état de l'écran ensuite ; attendre faux : le programme va s'arrêter ou se fermer tout seul."""
        self.n += 1
        fichier = self.chez.pilotes / f"{self.numero}-{self.n}.demande"
        ecrire(fichier.with_suffix(".tmp"), {"faire": faire} | mots)
        os.replace(fichier.with_suffix(".tmp"), fichier)
        reponse, debut = fichier.with_suffix(".reponse"), time.time()
        while attendre and time.time() - debut < 120:
            if reponse.exists():
                rendu = lire(reponse)
                if not rendu["ok"]:
                    raise RuntimeError(f"{self.chez.boite.nom} : « {faire} » {mots} : {rendu['erreur']}")
                return rendu["etat"]
            if not self.vivant():
                raise RuntimeError(f"{self.chez.boite.nom} : le programme s'est arrêté pendant « {faire} » {mots}")
            time.sleep(0.05)
        if attendre:
            raise RuntimeError(f"{self.chez.boite.nom} : pas de réponse à « {faire} » {mots}")

    def fini(self, quand, secondes=40):
        debut = time.time()
        while self.vivant() and time.time() - debut < secondes:
            time.sleep(0.1)
        ok = self.chez.boite.verifie(not self.vivant(), f"{quand} : le programme s'est fermé en {time.time() - debut:.0f} s")
        if not ok:
            arreter(self.chez.boite, self.numero)
        return ok

    def croix(self, quand):
        """La croix de Windows."""
        self.chez.la.fenetres(self.numero, fermer=True)
        return self.fini(quand)


class Chez:
    """Un joueur dans sa boîte : le bureau publié à sa place, deux instances, et les jeux."""
    def __init__(self, boite, la):
        BUREAU = bureaux.publie("0.3")
        for source in (BUREAU, *(JEUX / v / "OrbMeka.exe" for v in (AVANT, PUBLIEE, ICI))):
            if not source.exists():
                raise RuntimeError(f"il manque {source} : voir en haut de raccourcis.py")
        self.boite, self.la = boite, la
        self.donnees = boite.principal.parent
        self.pilotes = boite.place / "pilote"
        self.pilotes.mkdir()
        # Le pilote de cette boîte : le script du dépôt peut changer pendant l'essai.
        self.pilote = shutil.copyfile(PILOTE, sur(boite.place / "pilote.gd"))
        self.programme = self.donnees / "OrbMeka-bureau" / "programme"
        for place in (self.programme, self.programme / "versions" / "0.3"):
            self.poser(BUREAU, place / PROGRAMME)
        ecrire(self.programme / "place.json", {"version": "0.3"})
        self.instances = self.donnees / "OrbMeka-bureau" / "instances"
        self.vus = set()
        self.lus = set()
        self.env = {k: v for k, v in os.environ.items() if not k.upper().startswith(("ORBMEKA", "RACCOURCIS"))}
        # Desktop : « Réparer » y cherche son raccourci ; sans lui, le moteur écrit une erreur.
        for nom in ("local", "Utilisateur", "Utilisateur/Desktop"):
            (boite.place / nom).mkdir(exist_ok=True)
        self.env.update({"APPDATA": str(boite.place), "LOCALAPPDATA": str(boite.place / "local"), "USERPROFILE": str(boite.place / "Utilisateur"), "ESSAI_PILOTE": self.pilotes.as_posix()})

    def poser(self, source, la):
        """Une copie du programme, et le fichier qui lui ajoute le pilote."""
        sur(la).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, la)
        la.with_name("override.cfg").write_text(f'[autoload]\nPilote="*{self.pilote.as_posix()}"\n[audio]\ndriver/driver="Dummy"\n', encoding="utf-8")

    def poser_jeu(self, instance, version):
        place = instance / "launcher" / "versions" / version
        for fichier in (JEUX / version).glob("*.*"):
            if fichier.suffix != ".txt":
                self.poser(fichier, place / fichier.name)
        return place / "OrbMeka.exe"

    # --- Ouvrir ---

    def _memoire(self):
        debut = time.time()
        while memoire() > MEMOIRE:
            if time.time() - debut > 120:
                raise SystemExit(f"ARRÊT : mémoire du PC à {memoire()} %.")
            time.sleep(2)

    def nouveaux(self, bureau):
        for fichier in sorted(self.pilotes.glob("*.vu")):
            if fichier.name not in self.vus:
                vu = lire(fichier)
                if vu["gardien"] or not en_vie(vu["numero"]):
                    self.vus.add(fichier.name)
                elif vu["bureau"] == bureau:
                    self.vus.add(fichier.name)
                    return Vrai(self, vu)
        return None

    def attend(self, bureau, quand):
        """Le prochain bureau, ou le prochain jeu, qui s'ouvre ; prêt."""
        debut = time.time()
        while time.time() - debut < 60:
            vrai = self.nouveaux(bureau)
            if vrai:
                vrai.demande("pret")
                return vrai
            time.sleep(0.1)
        raise RuntimeError(f"{self.boite.nom}, {quand} : {'le bureau' if bureau else 'le jeu'} ne s'est pas ouvert")

    def ouvrir_bureau(self, quand="le bureau"):
        """Un double-clic sur OrbMeka Bureau ; ou celui que le gardien vient de rouvrir."""
        self._memoire()
        self.la.lancer(self.programme / PROGRAMME, [], self.env, self.programme)
        return self.attend(True, quand)

    def ouvrir_jeu(self, instance, version, quand="le jeu"):
        """Un double-clic sur OrbMeka.exe, dans le dossier de l'instance."""
        self._memoire()
        programme = instance / "launcher" / "versions" / version / "OrbMeka.exe"
        self.la.lancer(programme, [], self.env, programme.parent)
        return self.attend(False, quand)

    def jouer(self, bureau, instance, quand):
        """« Jouer », sur la ligne de l'instance : le bureau se ferme, le jeu s'ouvre."""
        self._memoire()
        bureau.demande("jouer", instance=instance.as_posix(), attendre=False)
        return self.attend(False, quand)

    def passer(self, bureau, instance, version, quand):
        """Le launcher de l'instance, puis « Jouer » à une autre version : l'instance y passe, le jeu s'ouvre. Rend le jeu, et les questions posées avant."""
        self._memoire()
        bureau.demande("jouer_version", instance=instance.as_posix(), version=version, attendre=False)
        questions, debut, encore = [], time.time(), 0.0
        while time.time() - debut < 120:
            jeu = self.nouveaux(False)
            if jeu:
                jeu.demande("pret")
                return jeu, questions
            try:
                dite = bureau.demande("etat").get("question", []) if bureau.vivant() else []
                # Rien qu'« Arrêter » : un travail en cours (la sauvegarde de tout) ; il se finit tout seul.
                if dite and dite[-1] != "Arrêter":
                    questions.append(dite[0])
                    # Dans l'ordre : où ranger les sauvegardes, un monde joué dans une version plus ancienne, puis jouer.
                    mots = next(m for m in ("L'endroit proposé", "Garder ce que je viens de jouer", "Jouer", "Continuer", "▶") if any(d.startswith(m) for d in dite[1:]))
                    bureau.demande("repondre", mots=mots)
                    # Le choix d'un monde fait, le bureau 0.3 ne va pas plus loin : le joueur appuie encore une fois sur « Jouer ».
                    encore = time.time() + 4 if mots.startswith("Garder") else 0.0
                elif encore and time.time() > encore and bureau.vivant():
                    encore = 0.0
                    bureau.demande("jouer_version", instance=instance.as_posix(), version=version, attendre=False)
            except (RuntimeError, StopIteration) as erreur:
                # Le bureau se ferme dès que le jeu s'ouvre, même au milieu d'une réponse.
                if bureau.vivant():
                    raise RuntimeError(f"{quand} : {erreur!r} {questions}") from None
            time.sleep(0.2)
        raise RuntimeError(f"{quand} : le jeu ne s'est pas ouvert {questions}")

    def retour_au_bureau(self, quand):
        """Le gardien rouvre le bureau quand le jeu se ferme."""
        return self.attend(True, quand)

    def lire_journaux(self, quand):
        """Le moteur ne garde que ses cinq derniers journaux : à relire en route, sans une ligne de plus quand tout va bien."""
        avant = len(self.boite.notes)
        self.erreurs(quand)
        del self.boite.notes[avant:]

    def tout_fermer(self):
        for fichier in self.pilotes.glob("*.vu"):
            arreter(self.boite, lire(fichier)["numero"])

    # --- Regarder ---

    def photo(self):
        """Tout, sauf les programmes, les journaux, les images préparées par la carte graphique, et les signes de vie (ouvert-<numéro>.txt : ils viennent et partent avec un programme)."""
        for encore in range(20):
            try:
                vus = photo(self.donnees)
                break
            except FileNotFoundError:
                # Un programme qui s'ouvre ou se ferme vient d'enlever un petit fichier.
                time.sleep(0.2)
        else:
            raise RuntimeError("la photo n'a pas pu se faire : des fichiers partent sans cesse")
        return {k: v for k, v in vus.items() if not k.endswith((".exe", ".dll", "override.cfg")) and not re.search(r"/logs/|/shader_cache|/vulkan/|/ouverte?-\d+\.txt$", k)}

    def monde(self, instance, vu=None):
        """{fichier: empreinte} des mondes de cette instance, copies comprises."""
        debut = instance.relative_to(self.donnees).as_posix() + "/"
        return {k[len(debut):]: v for k, v in (vu or self.photo()).items() if k.startswith(debut) and k[len(debut):].startswith(("mondes/", "copie-des-mondes/", "worlds.json", "mondes-versions.json"))}

    def erreurs(self, quand):
        for journal in sorted(self.donnees.rglob("logs/*.log")):
            if "/liens/" in journal.as_posix():
                continue
            texte = long(journal).read_text(encoding="utf-8", errors="replace")
            empreinte = hashlib.md5(texte.encode()).hexdigest()
            if empreinte not in self.lus:
                self.lus.add(empreinte)
                vues = [l.strip() for l in texte.splitlines() if "ERROR" in l]
                if "/moteur/logs/" in journal.as_posix() and VIDE in vues:
                    # Le bureau 0.3, déjà publié, lit parfois une petite note pendant que le jeu l'écrit (desk_guard.gd : _noted), puis la relit : sans suite.
                    self.boite.note(f"{quand} : le bureau 0.3 a lu une note vide ({vues.count(VIDE)} fois), puis l'a relue")
                    vues = [l for l in vues if l != VIDE]
                self.boite.verifie(not vues, f"{quand} : aucune erreur dans {journal.relative_to(self.donnees).as_posix()} {vues[:3] or ''}".strip())


@contextmanager
def chez(boite):
    # Un seul de ces essais à la fois : de vrais jeux, avec leur monde en 3D.
    with banc._entree:
        for _ in range(ENSEMBLE):
            banc._programmes.acquire()
    try:
        with BureauAPart() as la:
            ici = Chez(boite, la)
            try:
                yield ici
            finally:
                ici.tout_fermer()
                time.sleep(1)
    finally:
        for _ in range(ENSEMBLE):
            banc._programmes.release()


# --- Les deux instances, et ce qui a le droit de bouger ---

class Deux:
    """A et B, faites par le vrai bureau et jouées par le vrai jeu ; chacune a un monde « Plage », de graines différentes : pris l'un pour l'autre, cela se verrait."""
    def __init__(self, c, version_a=ICI, version_b=ICI):
        self.c, self.boite, self.versions = c, c.boite, {}
        bureau = c.ouvrir_bureau()
        self.A, self.B = c.instances / "Aventure", c.instances / "Famille"
        for place, version, qui in ((self.A, version_a, "cat"), (self.B, version_b, "girl9")):
            bureau.demande("instance_creer", nom=place.name, version=version)
            c.poser_jeu(place, version)
            ecrire(place / "parametres" / "personnage" / "apparence-du-personnage.json", {"character": qui, "skin": "light"})
            self.versions[place] = version
        bureau.croix("le bureau, les instances faites")
        for place, graine, noms_ in ((self.A, 42, ("Plage", "Autre")), (self.B, 7, ("Plage", ))):
            jeu = c.ouvrir_jeu(place, self.versions[place])
            for n, nom_ in enumerate(noms_):
                jeu.demande("creer", nom=nom_, graine=graine + n)
                jeu.demande("changer", x=10, z=10)
                jeu.demande("quitter_monde")
                jeu.demande("attendre_repos")
            self.fermer(jeu, f"{place.name}, ses mondes faits")
        self.graine = 42
        self.ident = lire(self.A / "mondes" / "Plage" / "monde.json")["id"]
        self.la_bas = "mondes/Plage"
        self.nom = "Plage"

    def raccourci(self, monde="Plage"):
        """Fait par le vrai bureau : un petit fichier de plus dans B, et rien d'autre."""
        c = self.c
        bureau = c.ouvrir_bureau()
        avant = c.photo()
        bureau.demande("raccourci", de=self.A.as_posix(), vers=self.B.as_posix(), monde=monde)
        vus = changes(avant, c.photo())
        self.fichier = self.B / "raccourcis" / f"{monde}.raccourci.json"
        self.boite.verifie(vus == {"perdus": [], "changes": [], "nouveaux": [self.fichier.relative_to(c.donnees).as_posix()]}, f"le bureau 0.3 publié fait le raccourci, dans B en {self.versions[self.B]} : un petit fichier, rien d'autre {vus}")
        return bureau

    def fermer(self, jeu, quand):
        """La croix du jeu ; puis celle du bureau, qu'il rouvre en se fermant."""
        jeu.croix(quand)
        self.c.retour_au_bureau(quand).croix(f"{quand}, le bureau revenu")
        self.c.lire_journaux(quand)

    def ligne(self, etat):
        """La ligne du raccourci dans « Mes mondes »."""
        vues = [l for l in etat.get("lignes", []) if l["entree"].startswith("raccourci:")]
        return vues[0] if len(vues) == 1 else {}

    def bouge(self, avant, quand, monde=True):
        """Ce qui a le droit de changer pendant une visite : dans A, le vrai monde, et ses sauvegardes de la partie (0.1.4, #196) ; ailleurs, seulement ce qu'un jeu note en s'ouvrant. Aucun autre monde, aucun monde de B, aucun de plus."""
        c = self.c
        a, b = (each.relative_to(c.donnees).as_posix() for each in (self.A, self.B))
        permis = re.compile("|".join(([re.escape(f"{a}/{self.la_bas}/"), re.escape(f"{a}/sauvegardes-de-partie/{lire(self.A / self.la_bas / 'monde.json')['id']}/")] if monde else []) + [f"({re.escape(a)}|{re.escape(b)})/(cache/|launcher/|parametres/pinceaux/)", f"{re.escape(b)}/instance.json$",
            r"OrbMeka-bureau/(moteur|programme|applications)/", r"OrbMeka/launcher/"]))
        vus = changes(avant, c.photo())
        trop = {k: [f for f in v if not permis.match(f)] for k, v in vus.items()}
        self.boite.verifie(not any(trop.values()), f"{quand} : {'seul « ' + self.nom + ' » de A a changé' if monde else 'rien n’a changé'}, B et les autres mondes sont pareils à l'octet {({k: v for k, v in trop.items() if v}) or ''}".strip())
        note = lire(self.B / "instance.json")
        self.boite.verifie(set(note) - {"raccourci_explique"} == {"anciennes_versions", "creation", "launcher", "rangement", "version"} and note["version"] == self.versions[self.B], f"{quand} : la fiche de B dit toujours {note['version']}")
        choisie = lire(c.instances / "derniere-instance-ouverte.json").get("choisie")
        self.boite.verifie(choisie == "Famille", f"{quand} : la prochaine fois, c'est B qui s'ouvre ({choisie})")

    def joueur(self):
        return lire(self.A / self.la_bas / "joueur.json")["position"]

    def entier(self, quand, a=None, b=None):
        """Chaque monde est là, une seule fois, avec sa graine : rien de perdu, de vidé ni de doublé. a, b : les mondes attendus, si ce ne sont pas ceux du début."""
        for place, voulus in ((self.A, {self.la_bas: 42, "mondes/Autre": 43} if a is None else a), (self.B, {"mondes/Plage": 7} if b is None else b)):
            vus = {}
            for base in sorted((place / "mondes").rglob("monde.json")):
                zones = list((base.parent / "zones").glob("*.bin")) if (base.parent / "zones").exists() else []
                vus[base.parent.relative_to(place).as_posix()] = int(lire(base)["graine"]) if zones and lire(base.with_name("joueur.json")).get("position") else "VIDE"
            self.boite.verifie(vus == voulus, f"{quand} : les mondes de {place.name} sont là, avec leur terrain creusé {vus if vus != voulus else ''}".strip())

    def aller(self, jeu, quand, premiere=False):
        """« Ouvrir » sur le raccourci ; rend l'écran une fois le vrai monde ouvert."""
        etat = jeu.demande("ouvrir_raccourci", nom=self.nom)
        if premiere:
            self.boite.verifie(any("avec ses réglages et son personnage" in m for m in etat["question"]), f"{quand} : la première fois, une phrase {etat['question'][:1]}")
            jeu.demande("repondre", mots="▶ Ouvrir", attendre=True)
        etat = jeu.demande("attendre_monde")
        monde = etat["monde"]
        self.boite.verifie(etat["ici"] == self.A.as_posix() and monde["graine"] == 42 and monde["personnage"] == "cat" and etat["personnage"] == "cat", f"{quand} : le vrai monde de A, avec le personnage de A ({monde['nom']}, {monde['graine']}, {monde['personnage']})")
        return etat

    def revenir(self, jeu, quand):
        jeu.demande("quitter_monde")
        etat = jeu.demande("attendre_repos")
        self.boite.verifie(etat["ici"] == self.B.as_posix() and etat["page"] == "worlds" and self.ligne(etat).get("choisie") is True and etat["personnage"] == "girl9" and not etat["message"].count("pas"), f"{quand} : revenu dans B, sur la ligne du raccourci, avec le personnage de B {etat['message']}")
        return etat

    def visite(self, jeu, x, quand, premiere=False):
        """Aller, creuser, revenir : le changement est dans A, et nulle part ailleurs."""
        avant = self.c.photo()
        creuses = self.aller(jeu, quand, premiere)["monde"]["creuses"]
        apres = jeu.demande("changer", x=x, z=30)["monde"]["creuses"]
        self.revenir(jeu, quand)
        self.boite.verifie(apres > creuses and abs(self.joueur()[0] - (x + 2)) < 2, f"{quand} : creusé et enregistré dans A ({creuses} puis {apres} points, joueur à {self.joueur()[0]:.0f})")
        self.bouge(avant, quand)


@essai("porte", [ICI], court="ra")
def porte(version, boite):
    """1, 2 et 6 : fait par le bureau publié, porté par une 0.1.3.10, ouvert par la version du dépôt : aller, changer, revenir, deux fois ; puis B recule en 0.1.3.10 et revient."""
    with chez(boite) as c:
        d = Deux(c, ICI, AVANT)
        bureau = d.raccourci()
        mis = d.fichier.read_bytes()
        # La vraie 0.1.3.10, dans B.
        avant = c.photo()
        jeu = c.jouer(bureau, d.B, "B en 0.1.3.10")
        etat = jeu.demande("mondes")
        boite.verifie(etat["version"] == AVANT and [l["nom"] for l in etat["lignes"]] == ["Plage"] and not d.ligne(etat), f"la {AVANT} montre son monde, et rien d'étrange {[l['nom'] for l in etat['lignes']]}")
        jeu.croix("B en 0.1.3.10")
        d.bouge(avant, "la 0.1.3.10 dans B", monde=False)
        boite.verifie(d.fichier.read_bytes() == mis, "le raccourci est toujours là, à l'octet près")
        # B change de version, par le bureau.
        bureau = c.retour_au_bureau("après la 0.1.3.10")

        def passe(bureau, vers):
            c.poser_jeu(d.B, vers)
            mondes = [c.monde(d.A), {k: v for k, v in c.monde(d.B).items() if k.startswith("mondes/")}]
            jeu, questions = c.passer(bureau, d.B, vers, f"B passe en {vers}")
            d.versions[d.B] = vers
            boite.verifie(lire(d.B / "instance.json")["version"] == vers and mondes == [c.monde(d.A), {k: v for k, v in c.monde(d.B).items() if k.startswith("mondes/")}] and d.fichier.exists(),
                          f"par le launcher de B, « Jouer » à la {vers} : ses mondes, ceux de A et le raccourci n'ont pas changé {questions or ''}".strip())
            return jeu
        jeu = passe(bureau, ICI)
        etat = jeu.demande("mondes")
        boite.verifie(d.ligne(etat).get("nom") == "Plage" and d.ligne(etat).get("instance") == "Aventure" and d.ligne(etat)["a_droite"] == ICI and len(etat["lignes"]) == 2, f"en {ICI}, le raccourci apparaît dans « Mes mondes » {d.ligne(etat)}")
        if IMAGES:
            jeu.demande("choisir_raccourci", nom="Plage")
            for mode, nom in (("light", "clair"), ("dark", "sombre")):
                jeu.demande("apparence", mode=mode)
                jeu.demande("capture", fichier=f"raccourci-{nom}.png")
                dire("IMAGE", c.pilotes / f"raccourci-{nom}.png")
        d.visite(jeu, 30, "première visite", premiere=True)
        d.visite(jeu, 50, "deuxième visite")
        d.visite(jeu, 70, "troisième visite")
        jeu.croix("B, après les visites")
        d.entier("après trois visites")
        # Retour en arrière, puis de nouveau en avant.
        bureau = c.retour_au_bureau("après les visites")
        jeu = passe(bureau, AVANT)
        etat = jeu.demande("mondes")
        boite.verifie(etat["version"] == AVANT and not d.ligne(etat) and len(etat["lignes"]) == 1, f"B de retour en {AVANT} : son monde seul, sans le raccourci")
        jeu.demande("ouvrir", nom="Plage")
        etat = jeu.demande("attendre_monde")
        boite.verifie(etat["monde"]["graine"] == 7, "et son propre « Plage » s'ouvre")
        jeu.croix("B, fermé pendant sa partie")
        bureau = c.retour_au_bureau("après la 0.1.3.10, deuxième fois")
        jeu = passe(bureau, ICI)
        boite.verifie(d.ligne(jeu.demande("mondes")).get("instance") == "Aventure", f"B de nouveau en {ICI} : le raccourci est revenu")
        d.visite(jeu, 90, "dernière visite")
        d.fermer(jeu, "à la fin")
        d.entier("à la fin")
        c.erreurs("à la fin")


COUPURES = ["aller : le jeu de B s'efface", "aller : juste entré dans A", "aller : le monde se charge", "aller : le monde vient de s'ouvrir", "pendant la visite", "retour : le jeu de A s'efface", "retour : juste revenu dans B"]


@essai("porte-coupee", [ICI], court="rc")
def porte_coupee(version, boite):
    """3 : la croix pendant la visite ; puis le programme tué à chaque moment du passage. Après chaque arrêt, tout se rouvre dans B, et rien n'est perdu."""
    with chez(boite) as c:
        d = Deux(c)
        d.raccourci().croix("le bureau, le raccourci fait")
        jeu = c.ouvrir_jeu(d.B, version)
        d.visite(jeu, 30, "une visite normale", premiere=True)
        avant = c.photo()
        d.aller(jeu, "avant la croix")
        jeu.demande("changer", x=50, z=30)
        d.fermer(jeu, "la croix pendant la visite")
        boite.verifie(abs(d.joueur()[0] - 52) < 2, f"la croix pendant la visite : enregistré dans A (joueur à {d.joueur()[0]:.0f})")
        d.bouge(avant, "la croix pendant la visite")

        def rouvert(quand):
            jeu = c.ouvrir_jeu(d.B, version, quand)
            etat = jeu.demande("mondes")
            boite.verifie(etat["ici"] == d.B.as_posix() and d.ligne(etat).get("instance") == "Aventure" and etat["personnage"] == "girl9" and len(etat["lignes"]) == 2, f"{quand} : le jeu se rouvre dans B, le raccourci est là")
            return jeu
        jeu = rouvert("après la croix")
        for n, moment in enumerate(COUPURES):
            quand = f"tué, {moment}"
            avant, ou = c.photo(), d.joueur()[0]
            if moment.startswith("retour"):
                d.aller(jeu, quand)
                jeu.demande("changer", x=60 + 5 * n, z=30)
                jeu.demande("tuer_quand", quoi=moment)
                jeu.demande("quitter_monde", attendre=False)
                ou = 62 + 5 * n
            else:
                jeu.demande("tuer_quand", quoi=moment)
                jeu.demande("ouvrir_raccourci", nom="Plage", attendre=False)
            jeu.fini(quand, 90)
            tue = c.pilotes / f"{jeu.numero}.tue"
            boite.verifie(tue.exists() and lire(tue)["quand"] == moment, f"{quand} : au bon moment, dans {Path(lire(tue)['ici']).name if tue.exists() else '?'}")
            boite.verifie(abs(d.joueur()[0] - ou) < 2, f"{quand} : la position enregistrée est la bonne ({d.joueur()[0]:.0f})")
            d.bouge(avant, quand)
            d.entier(quand)
            c.lire_journaux(quand)
            jeu = rouvert(quand)
        d.visite(jeu, 120, "après tous ces arrêts")
        d.fermer(jeu, "à la fin")
        c.erreurs("à la fin")


def refuse(d, jeu, marque, phrase, quand):
    """Le raccourci dit pourquoi il ne s'ouvre pas, et rien ne bouge, nulle part."""
    avant = d.c.photo()
    etat = jeu.demande("mondes")
    ligne = d.ligne(etat)
    d.boite.verifie(ligne.get("a_droite") == marque, f"{quand} : sa ligne dit « {marque} » {ligne if ligne.get('a_droite') != marque else ''}".strip())
    etat = jeu.demande("double_clic", nom=d.nom)
    d.boite.verifie(etat["ici"] == d.B.as_posix() and "monde" not in etat and phrase in etat["message"], f"{quand} : « {etat['message']} »")
    d.bouge(avant, quand, monde=False)


@essai("porte-vrai-monde", [ICI], court="rm")
def porte_vrai_monde(version, boite):
    """4 : le vrai monde renommé, jeté, repris, emporté ailleurs ; puis le raccourci enlevé. Il le dit à chaque fois, et ne refait jamais un monde vide."""
    with chez(boite) as c:
        d = Deux(c)
        d.raccourci().croix("le bureau, le raccourci fait")

        def dans_a(faire, quand, **mots):
            jeu = c.ouvrir_jeu(d.A, version, quand)
            etat = jeu.demande(faire, **mots)
            d.fermer(jeu, quand)
            return etat

        # Renommé, là-bas.
        dans_a("renommer", "renommé dans A", nom="Plage", vers="Grande plage")
        d.nom = "Grande plage"
        d.la_bas = next(p.parent.relative_to(d.A).as_posix() for p in (d.A / "mondes").rglob("monde.json") if lire(p)["id"] == d.ident)
        jeu = c.ouvrir_jeu(d.B, version)
        etat = jeu.demande("mondes")
        boite.verifie(d.ligne(etat).get("nom") == "Grande plage" and d.ligne(etat)["a_droite"] == ICI, f"renommé dans A (dossier {d.la_bas}) : le raccourci porte son nouveau nom")
        d.visite(jeu, 30, "renommé", premiere=True)
        d.fermer(jeu, "B, après la visite")
        d.entier("renommé")

        # Jeté : le jeu de A prévient ; celui de B le dit.
        mondes = c.monde(d.A)
        dit = dans_a("jeter", "jeté dans A", nom=d.nom)["dit_avant"]
        boite.verifie("Des raccourcis y mènent" in dit and "Famille" in dit, f"avant de le jeter, le jeu prévient : « {dit.splitlines()[-1]} »")
        reste = {"mondes/Autre": 43}
        d.entier("jeté", a=reste)
        jeu = c.ouvrir_jeu(d.B, version)
        refuse(d, jeu, "dans la Poubelle", "repris là-bas", "jeté")
        d.fermer(jeu, "B, le monde jeté")
        d.entier("jeté, après B", a=reste)

        # Repris, par le bouton de la Poubelle du bureau.
        bureau = c.ouvrir_bureau()
        bureau.demande("reprendre", nom=d.nom)
        bureau.croix("le bureau, le monde repris")
        repris = c.monde(d.A)
        du_monde = lambda vus: {k: v for k, v in vus.items() if k.startswith(d.la_bas + "/")}
        boite.verifie(du_monde(repris) == du_monde(mondes) and du_monde(mondes), f"repris : ses {len(du_monde(mondes))} fichiers sont revenus à sa place, à l'octet près")
        jeu = c.ouvrir_jeu(d.B, version)
        d.visite(jeu, 50, "repris")
        # Enlevé, depuis le jeu.
        avant = c.photo()
        jeu.demande("enlever_raccourci", nom=d.nom)
        vus, fichier = changes(avant, c.photo()), d.fichier.relative_to(c.donnees).as_posix()
        boite.verifie(vus == {"perdus": [fichier], "nouveaux": [], "changes": []} and not d.fichier.parent.exists(), f"enlevé depuis le jeu : seul son petit fichier est parti {vus}")
        boite.verifie(not d.ligne(jeu.demande("mondes")), "enlevé : plus de ligne")
        d.fermer(jeu, "B, le raccourci enlevé")
        d.entier("enlevé")

        # Un autre, vers « Autre », que l'on emporte dans l'explorateur ; puis remis.
        d.raccourci("Autre").croix("le bureau, le deuxième raccourci")
        d.nom, ailleurs = "Autre", sur(boite.place / "ailleurs")
        os.rename(d.A / "mondes" / "Autre", ailleurs)
        jeu = c.ouvrir_jeu(d.B, version)
        refuse(d, jeu, "introuvable", "déplacé dans l'explorateur", "emporté ailleurs")
        d.fermer(jeu, "B, le monde emporté")
        d.entier("emporté ailleurs", a={d.la_bas: 42})
        os.rename(ailleurs, d.A / "mondes" / "Autre")
        jeu = c.ouvrir_jeu(d.B, version)
        boite.verifie(d.ligne(jeu.demande("mondes")).get("a_droite") == ICI, "remis : le raccourci le retrouve tout seul")
        d.fermer(jeu, "à la fin")
        d.entier("à la fin")
        c.erreurs("à la fin")


@essai("porte-versions", [ICI], court="rv")
def porte_versions(version, boite):
    """5 : A dans la dernière version publiée et B dans celle du dépôt (l'autre sens : « porte »), A plus récente ; puis A déjà ouverte par un autre programme, et B prise pendant la visite."""
    with chez(boite) as c:
        d = Deux(c, PUBLIEE, ICI)
        d.raccourci().croix("le bureau, le raccourci fait")
        jeu = c.ouvrir_jeu(d.B, version)
        d.ligne(jeu.demande("mondes"))

        # A plus ancienne : jamais ouverte avec une autre version ; une copie, ou OrbMeka Bureau.
        avant = c.photo()
        etat = jeu.demande("double_clic", nom="Plage")
        boite.verifie(PUBLIEE in etat["question"][0] and ICI in etat["question"][0] and "Le copier ici" in etat["question"] and etat["ici"] == d.B.as_posix(), f"A en {PUBLIEE} : il ne s'ouvre pas, une question {etat['question']}")
        d.bouge(avant, f"A en {PUBLIEE}, la question", monde=False)
        jeu.demande("repondre", mots="Ouvrir OrbMeka Bureau")
        c.attend(True, "ouvert depuis la question").croix("OrbMeka Bureau, ouvert depuis la question")
        d.bouge(avant, "OrbMeka Bureau ouvert depuis la question", monde=False)
        de_a, de_b = c.monde(d.A), c.monde(d.B)
        jeu.demande("double_clic", nom="Plage")
        etat = jeu.demande("repondre", mots="Le copier ici")
        vus = changes(de_b, c.monde(d.B))
        copie = next((l["nom"] for l in etat["lignes"] if not l["entree"].startswith("raccourci:") and l["nom"] != "Plage"), "")
        ou = next((k.rsplit("/", 1)[0] for k in vus["nouveaux"] if k.endswith("monde.json")), "")
        boite.verifie(c.monde(d.A) == de_a and not vus["perdus"] and all(k.startswith(("worlds.json", "mondes-versions.json")) for k in vus["changes"]) and ou, f"copié ici : A pareille à l'octet, B a un monde de plus, « {copie} » ({ou}) : « {etat['message']} »")
        d.entier("copié ici", b={"mondes/Plage": 7, ou: 42})
        d.fermer(jeu, "B, la copie faite")

        # A plus récente que le jeu de B : seule sa fiche est changée, à la main.
        fiche = d.A / "instance.json"
        garde = fiche.read_bytes()
        ecrire(fiche, lire(fiche) | {"version": "9.9"})
        jeu = c.ouvrir_jeu(d.B, version)
        jeu.demande("mondes")
        avant = c.photo()
        etat = jeu.demande("double_clic", nom="Plage")
        boite.verifie("9.9" in etat["question"][0] and "Le copier ici" not in etat["question"] and etat["ici"] == d.B.as_posix(), f"A en 9.9 : ni ouvert, ni copié {etat['question']}")
        d.bouge(avant, "A en 9.9", monde=False)
        d.fermer(jeu, "B, A plus récente")
        fiche.write_bytes(garde)

        # A y passe aussi, par le bureau ; puis elle est ouverte ailleurs.
        bureau = c.ouvrir_bureau()
        c.poser_jeu(d.A, ICI)
        d.fermer(c.passer(bureau, d.A, ICI, f"A passe en {ICI}")[0], f"A en {ICI}")
        d.versions[d.A] = ICI
        autre = c.ouvrir_jeu(d.A, ICI, "A, ouverte par un autre programme")
        autre.demande("ouvrir", nom="Plage")
        autre.demande("attendre_monde")
        jeu = c.ouvrir_jeu(d.B, version, "B, pendant que A est ouverte")
        jeu.demande("mondes")
        avant = c.photo()
        etat = jeu.demande("double_clic", nom="Plage")
        boite.verifie(etat["ici"] == d.B.as_posix() and "monde" not in etat and "Aventure" in etat["message"], f"A déjà ouverte : B reste chez elle, « {etat['message']} »")
        d.bouge(avant, "A déjà ouverte", monde=False)
        autre.demande("quitter_monde")
        autre.demande("attendre_repos")
        autre.croix("A, l'autre programme")
        d.visite(jeu, 30, "A libre de nouveau", premiere=True)

        # Pendant la visite : A ne s'ouvre pas une deuxième fois ; B, elle, est libre, et quelqu'un l'ouvre.
        avant = c.photo()
        d.aller(jeu, "avant que B soit prise")
        jeu.demande("changer", x=50, z=30)
        deuxieme = c.ouvrir_jeu(d.B, version, "B, ouverte pendant la visite")
        boite.verifie(deuxieme.demande("mondes")["ici"] == d.B.as_posix(), "B, libre pendant la visite, s'ouvre dans un autre programme")
        jeu.demande("quitter_monde")
        etat = jeu.demande("attendre_repos")
        boite.verifie(etat["ici"] == d.A.as_posix() and "Tu es dans « Aventure »" in etat["message"], f"B prise : le premier reste dans A, et le dit : « {etat['message']} »")
        boite.verifie(abs(d.joueur()[0] - 52) < 2, "et la visite est enregistrée dans A")
        etat = deuxieme.demande("double_clic", nom="Plage")
        boite.verifie(etat["ici"] == d.B.as_posix() and "Aventure" in etat["message"], f"et le deuxième ne peut pas y entrer : « {etat['message']} »")
        jeu.croix("le premier, resté dans A")
        deuxieme.croix("le deuxième, dans B")
        d.entier("à la fin", b={"mondes/Plage": 7, ou: 42})
        c.erreurs("à la fin")
