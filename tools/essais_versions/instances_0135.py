# Partie 3 du banc (essais.py --partie 3), 0.1.3.5 (#445) : chaque instance a ses propres versions du jeu (versions-du-jeu/), un dossier à son nom seul (« Test »),
# et deux clés de plus dans instance.json (« launcher », « anciennes_versions »). Elle reste dans OrbMeka-instances-1 : la vraie 0.1.3.3 et la vraie 0.1.3.4 la
# voient, et y touchent. Ces essais montrent ce qu'elles en font.
# - L'instance est faite par le vrai code (mondes, copies de sécurité, dossiers), puis mise au nouveau rangement à la main (habiller) : de faux petits fichiers à la
#   place des versions du jeu, que personne ne lance.
# - Le launcher de chaque version est le vrai : son écran de départ, ses pages, ses boutons (conduite.gd : ecran_…).
# - « encore » : un vrai launcher lance pour de vrai une vraie version, dont le programme s'appelle vraiment OrbMeka.exe (banc.py : poser_programme).
# - Les essais « attend » se servent du code du dépôt (la 0.1.3.5, ou une version plus récente) : jamais lancés avant lui (banc.py : CODE_PRET, ou --a-activer).
from concurrent.futures import ThreadPoolExecutor

from allers_retours import COMMUN, Instance, compte_final, ranger_en_dossiers, remplir, vivre
from banc import *

NOMS_ICI = ["voit", "joue", "change", "copie", "nom", "ouverte", "encore", "retour-0135", "coupe-0135", "vieux-0135", "encore-0135"]
VIEUX_LAUNCHERS = ["0.1.3.3", "0.1.3.4"]
JEUX = "versions-du-jeu"
# Chez son launcher à partir de la 0.1.3.6 ; la 0.1.3.5 n'y reconnaît pas son instance : son programme y a aussi l'autre fin de nom.
JEUX_ICI = "launcher/versions"
OUVRE_CHEZ_ELLE = "0.1.3.6"
# Fin du nom du programme : « jeu », Windows ne sait pas l'ouvrir d'un double-clic (avant la 0.1.3.5).
PROGRAMMES = {"0.1.3.5": "exe", "0.1.3.4": "jeu", "0.1.3.3": "jeu", "0.1.2.6": "jeu"}
SAIT_OU_ELLE_EST = "0.1.3.5"
# Le code de la 0.1.3.4 qui se présente avec ce numéro : un launcher plus récent, avant que le vrai ne soit écrit.
PLUS_RECENT = "0.1.3.5"


def habiller(place, nom, version, dans=None):
    """Une instance faite par le vrai code, mise au rangement de la 0.1.3.5. Son nouveau chemin."""
    neuve = sur(Path(dans or Path(place).parent) / nom)
    neuve.parent.mkdir(parents=True, exist_ok=True)
    sur(place).rename(neuve)
    ecrire(neuve / "instance.json", lire(neuve / "instance.json") | {"version": numero(version), "rangement": 1, "launcher": 2, "anciennes_versions": True, "essai": f"signe de {nom}"})
    for jeu, fin in PROGRAMMES.items():
        dossier = neuve / JEUX / jeu
        dossier.mkdir(parents=True)
        (dossier / f"OrbMeka.{fin}").write_bytes(f"faux programme {jeu} ".encode() * 20)
        (dossier / "LICENCES.txt").write_text(f"licences de la {jeu}", encoding="utf-8")
        if jeu != "0.1.2.6":
            (dossier / "orbmeka_demarrage.dll").write_bytes(f"fausse dll {jeu} ".encode() * 20)
    ecrire(neuve / "launcher" / "bibliotheque.json", {"version": 1, "jouees": ["0.1.2.6", numero(version)], "enregistrees": {"0.1.2.6": "Vieilles"}, "dossiers": ["Vieilles"]})
    ecrire(neuve / "launcher" / "versions-jouees.json", ["0.1.2.6", numero(version)])
    return neuve


def installer_faux(boite, *versions):
    """Dans le jeu principal, comme déjà téléchargées : un ancien launcher ne propose que celles-là sans Internet. Personne ne les lance."""
    for jeu in versions:
        dossier = sur(boite.principal / "launcher" / jeu)
        dossier.mkdir(parents=True, exist_ok=True)
        # Jamais écrire à travers un lien physique : au bout, ce serait le vrai Godot (banc.py).
        (dossier / "OrbMeka.exe").unlink(missing_ok=True)
        (dossier / "OrbMeka.exe").write_bytes(f"faux programme {jeu} ".encode() * 20)


class Nouvelle(Instance):
    """Une instance au rangement de la 0.1.3.5 ; tout ce que les anciennes versions ne connaissent pas doit rester tel quel (intacte)."""
    # Ce que garde son launcher : aucun autre n'y touche. La 0.1.3.5 et les suivantes sont ce launcher (chez_elle).
    notes_a_elle = ("bibliotheque.json", "versions-jouees.json")

    def __init__(self, faite, nom, version, dans=None):
        super().__init__(faite.boite, version, habiller(faite.place, nom, version, dans))
        self.mondes, self.copies, self.marque, self.nom = faite.mondes, faite.copies, faite.marque, nom
        self.a_elle = self.regarder()
        self.cles = {k: v for k, v in lire(self.place / "instance.json").items() if k != "version"}

    def regarder(self):
        """versions-du-jeu, et ce que garde son launcher."""
        vue = photo(self.place / JEUX)
        if (self.place / JEUX_ICI).exists():
            exposes = [d.name for d in (self.place / JEUX_ICI).iterdir() if plus_vieille(d.name, OUVRE_CHEZ_ELLE) and (d / "OrbMeka.exe").exists()]
            self.boite.verifie(not exposes, f"chez son launcher, aucune ancienne version ne s'ouvre d'un double-clic {exposes or ''}".strip())
            vue |= photo(self.place / JEUX_ICI)
        # La même version, à l'une ou l'autre place, sous l'un ou l'autre nom.
        vue = {k.replace("0.1.3.5/OrbMeka.exe", "0.1.3.5/OrbMeka.jeu"): v for k, v in vue.items()}
        return vue | {f"launcher/{n}": photo(self.place / "launcher").get(n) for n in self.notes_a_elle}

    def chez_elle(self, launcher):
        """Ce launcher est le sien : il a le droit d'écrire ses propres notes."""
        if not plus_vieille(numero(launcher), SAIT_OU_ELLE_EST):
            self.notes_a_elle = ()
        self.a_elle = self.regarder()

    def intacte(self, quand):
        note = lire(self.place / "instance.json")
        faux = [f"{k} : {v}" for k, v in changes(self.a_elle, self.regarder()).items() if v]
        faux += [f"« {k} » : {note.get(k, 'partie')} au lieu de {v}" for k, v in self.cles.items() if note.get(k) != v]
        faux += [f"clé en plus : {k}" for k in note if k not in self.cles and k != "version"]
        if note.get("version") != numero(self.version):
            faux.append(f"version {note.get('version')} au lieu de {numero(self.version)}")
        return self.boite.verifie(not faux, f"{quand} : ses versions du jeu et son launcher intacts ({len(self.a_elle)} fichiers), clés d'instance.json gardées" + "".join(f"\n        - {f}" for f in faux))

    # Sur l'écran de ce launcher : « Changer de version », le choix, et la question s'il la pose.
    def demander(self, launcher, action, tuer):
        rendus = self.boite.launcher(launcher, action | {"faire": "ecran_version"}, mort=tuer is not None)
        if rendus and rendus[0]["ok"]:
            self.boite.verifie(rendus[0]["nom"] == self.nom, f"launcher {numero(launcher)} : montrée « {rendus[0]['nom']} », dossier « {Path(rendus[0]['chemin']).name} »")
        return rendus

    # Entrer par la porte de ce launcher, puis jouer, sans relancer de programme.
    def par_la_porte(self, version, *actions):
        rendus = self.boite.jeu(version, {"faire": "ecran_entrer", "instance": self.place.as_posix()}, *actions, {"faire": "ecran_cliquer", "quoi": "play"})
        entree, fin = rendus[0], rendus[-1]
        self.boite.verifie(entree["ok"] and entree["ici"] == self.place.as_posix() and Path(entree["donnees"]).resolve() == self.place.resolve(),
                           f"{version} : la porte fait entrer dans « {self.nom} » {entree.get('erreur', '')}".strip())
        self.boite.verifie(fin["voulu"] == "home", f"{version} : là, Jouer ouvre le jeu {'' if fin['voulu'] == 'home' else fin}".strip())
        self.suivre(version, actions, rendus[1:-1])

    # Le vrai launcher y lance pour de vrai cette version (dans « ou », ou parmi celles du jeu principal).
    def lancee(self, launcher, version, *actions, **plus):
        rendu = self.boite.lance(launcher, version, *actions, dans=self.place, **plus)
        if rendu is not None:
            # Un launcher peut avoir renommé son dossier avant de la lancer.
            self.place, self.version = Path(rendu[0]["choisie"]), version
            self.suivre(version, [a for a in actions if not a["faire"].startswith("ecran")], [r for a, r in zip(actions, rendu[1]) if not a["faire"].startswith("ecran")])
        return rendu

    def rangee(self, launcher, nom, dans=""):
        """Renommer ou ranger dans un dossier, par ce launcher."""
        rendu = self.boite.fait(launcher, {"faire": "instance_ranger", "instance": self.place.as_posix(), "nom": nom, "dans": Path(dans).as_posix() if dans else ""})
        if rendu["ok"]:
            self.place, self.nom = Path(rendu["chemin"]), nom
            self.boite.verifie(rendu["nom"] == nom and rendu["version"] == numero(self.version), f"launcher {launcher} : « {nom} », dossier « {self.place.name} », version {rendu['version']}")


def deux_mondes(boite, version, un="T5", deux="T6"):
    """Une instance de cette version, faite et jouée par elle."""
    i = Instance(boite, version)
    creer = lambda nom: {"faire": "creer", "nom": nom, "graine": 7, "terrain": COMMUN}
    i.jeu(version, creer(un), creer(deux))
    i.jeu(version, i.joue(un), i.joue(deux), {"faire": "copier", "monde": un})
    i.copies = i.disque()[1]
    return i


def du_principal(boite, version):
    boite.jeu(version, {"faire": "creer", "nom": "T1", "graine": 111, "terrain": COMMUN}, {"faire": "creer", "nom": "T2", "graine": 222, "terrain": COMMUN}, {"faire": "jouer", "monde": "T1", "marque": 1})
    return photo(boite.principal / "mondes")


# --- La vraie 0.1.3.3 et la vraie 0.1.3.4 devant une instance de la 0.1.3.5 ---

@essai("voit", VIEUX_LAUNCHERS)
def voit(version, boite):
    """a. Ce que montre un ancien launcher : l'instance une seule fois, son nom, sa version, ses mondes ; versions-du-jeu n'est jamais une instance, un dossier ou un monde."""
    du_principal(boite, version)
    i = Nouvelle(deux_mondes(boite, version), "Test", version)
    rangees = Path(boite.fait(version, {"faire": "instance_dossier", "nom": "Rangées"})["chemin"])
    recente = Nouvelle(deux_mondes(boite, "0.1.3.4", "T7", "T8"), "Plus récente", PLUS_RECENT, rangees)
    disque = lambda place: {k: v for k, v in photo(place).items() if not k.startswith(("logs", "shader_cache", "vulkan", "launcher/ouverte"))}
    avant = disque(i.place), disque(recente.place)
    tout, un, deux, page = boite.launcher(version, {"faire": "instances_tout", "version": version}, {"faire": "instance_compter", "instance": i.place.as_posix()},
                                          {"faire": "instance_compter", "instance": recente.place.as_posix()}, {"faire": "ecran_cliquer", "quoi": "instances"})
    vues = [(l["name"], l["version"], l["path"]) for l in tout["lignes"] if not l["folder"]]
    boite.verifie(sorted(vues) == sorted([("Test", version, i.place.as_posix()), ("Plus récente", PLUS_RECENT, recente.place.as_posix())]), f"les instances, une fois chacune : {[v[:2] for v in vues]}")
    boite.verifie([l["name"] for l in tout["lignes"] if l["folder"]] == ["Rangées"] and [d["name"] for d in tout["dossiers"]] == ["Rangées"], "le seul dossier est « Rangées »")
    boite.verifie(JEUX not in json.dumps([tout, page], ensure_ascii=False), "versions-du-jeu n'apparaît nulle part (lignes, dossiers où ranger, réglages à copier, page Instances)")
    boite.verifie(tout["dans_la_version"] == [i.place.as_posix()], f"« Jouer dans… » propose Test pour la {version}")
    boite.verifie((un["mondes"], deux["mondes"]) == (2, 2), f"2 mondes comptés dans chacune ({un['mondes']}, {deux['mondes']})")
    ecran = page.get("lignes", {})
    boite.verifie(sorted(ecran) == sorted(["", *(p.as_posix() for p in (rangees, i.place, recente.place))]),
                  f"la page Instances, une ligne chacune : {[v for k, v in ecran.items() if k] or page}")
    boite.verifie(ecran.get(i.place.as_posix(), "").startswith(f"Test, Instance · version {version}") and ecran[i.place.as_posix()].endswith("2 mondes"), "sa ligne : « Test », sa version, 2 mondes")
    boite.verifie((disque(i.place), disque(recente.place)) == avant, "regarder ne change aucun fichier des instances")
    # Choisie par la 0.1.3.5 avant : l'ancien launcher repart dedans.
    choix = i.place.parent / "derniere-instance-ouverte.json"
    ecrire(choix, lire(choix) | {"choisie": "Test"} if choix.exists() else {"choisie": "Test"})
    ici, vue = boite.jeu(version, {"faire": "instances_tout", "version": version}, {"faire": "lister"})
    boite.verifie(ici["ici"] == i.place.as_posix() and Path(ici["donnees"]).resolve() == i.place.resolve(), "dernière instance ouverte : il repart dans « Test »")
    boite.verifie(sorted(n for l in vue["listes"].values() for n in [m["nom"] for m in l["mondes"]]) == ["T5", "T6"] and not any(vue["supprimes"].values()) and JEUX not in json.dumps(vue, ensure_ascii=False),
                  "Mes mondes : T5 et T6, rien de « supprimé », versions-du-jeu ni monde ni sous-dossier")
    if version == "0.1.3.4":
        boite.verifie(not vue["bloques"], f"aucun dossier « bloqué » {vue['bloques'] or ''}".strip())
    for each, quand in ((i, "Test"), (recente, "Plus récente")):
        each.intacte(quand)
        each.controle(quand)
    # Le témoin : chaque dégât fait exprès doit être vu par « intacte ».
    exe, note = i.place / JEUX / "0.1.3.5" / "OrbMeka.exe", i.place / "instance.json"
    degats = {"un programme changé": (exe, b"autre"), "un programme vidé": (exe, b""), "une clé perdue": (note, json.dumps({k: v for k, v in lire(note).items() if k != "anciennes_versions"}).encode()),
              "une clé changée": (note, json.dumps(lire(note) | {"launcher": 1}).encode()), "sa bibliothèque changée": (i.place / "launcher" / "bibliotheque.json", b"{}")}
    for quoi, (fichier, contenu) in degats.items():
        bon = fichier.read_bytes()
        fichier.write_bytes(contenu)
        i.boite = Boite(f"{boite.nom}-x")
        vu = not i.intacte(quoi)
        i.boite = boite
        fichier.write_bytes(bon)
        boite.verifie(vu, f"témoin, dégât vu : {quoi}")


@essai("joue", VIEUX_LAUNCHERS)
def joue(version, boite):
    """b. Entrer, créer, jouer, renommer, supprimer un monde : par la porte, lancée là comme le fait un launcher, puis une 0.1.2.6 que cet ancien launcher y lance vraiment."""
    principal = du_principal(boite, version)
    i = Nouvelle(deux_mondes(boite, version), "Test", version)
    i.par_la_porte(version, {"faire": "creer", "nom": "Né ici", "graine": 3, "terrain": COMMUN}, i.joue("Né ici"), i.joue("T5"), {"faire": "renommer", "monde": "T6", "nom": "Été 6"})
    i.intacte("entrée par la porte")
    i.controle("entrée par la porte", "dossiers" if version == "0.1.3.4" else "listes")
    i.jeu(version, {"faire": "creer", "nom": "Versions-du-jeu", "graine": 4, "terrain": COMMUN}, i.joue("Versions-du-jeu"), {"faire": "supprimer", "monde": "Né ici"})
    i.intacte("lancée dans l'instance, un monde nommé « Versions-du-jeu »")
    i.controle("lancée dans l'instance")
    installer_faux(boite, "0.1.2.6")
    i.passe(version, "0.1.2.6")
    i.intacte("passée en 0.1.2.6")
    effacer(boite.principal / "launcher" / "0.1.2.6")
    rendu, _ = i.lancee(version, "0.1.2.6", i.joue("Versions-du-jeu"), {"faire": "creer", "nom": "Né en 0.1.2.6", "graine": 5, "terrain": COMMUN}, i.joue("Né en 0.1.2.6"))
    boite.note(f"la note du retour pendant cette partie : {rendu['notes'] or 'aucune'} ; mondes à choisir au retour : {rendu['choix']}")
    i.intacte(f"une vraie 0.1.2.6 lancée là par le launcher {version}")
    i.controle(f"une vraie 0.1.2.6 lancée là par le launcher {version}")
    boite.verifie(photo(boite.principal / "mondes") == principal, "les mondes du jeu principal n'ont pas changé")


@essai("change", VIEUX_LAUNCHERS)
def change(version, boite):
    """c. Changer sa version avec cet ancien launcher, dans les deux sens, la renommer, la ranger dans un dossier ; sept mondes, trois listes, des dossiers, des copies."""
    faite = remplir(boite, "0.1.3.3")
    faite.passe("0.1.3.4", "0.1.3.4")
    ranger_en_dossiers(faite, "0.1.3.4")
    installer_faux(boite, "0.1.2.6", "0.1.3.3", "0.1.3.4", "0.1.3.5")
    i = Nouvelle(faite, "Test", PLUS_RECENT)
    i.controle("au rangement de la 0.1.3.5", "dossiers")
    # Le launcher de la 0.1.3.3 ne sait pas remettre les mondes des vrais dossiers dans les listes (limite acceptée en 0.1.3.4) : ils restent là, sans être montrés.
    listes = "listes" if version == "0.1.3.4" else None
    for vers in ("0.1.2.6", "0.1.3.3", "0.1.3.4", PLUS_RECENT):
        i.passe(version, vers)
        quand = f"passée en {vers} par le launcher {version}"
        i.intacte(quand)
        i.controle(quand, listes if vers in A_LISTES else "dossiers" if version == "0.1.3.4" else None)
        if vers != PLUS_RECENT:
            vue, gardes = i.montre(vers)
            boite.note(f"la {vers} y montre {len(vue)} mondes sur {len(i.mondes)}, {len(gardes)} gardés sans être montrés")
            vivre(i, vers, False)
            quand = f"une séance en {vers}"
            i.intacte(quand)
            i.controle(quand, "dossiers" if vers == "0.1.3.4" else None)
    vue, _ = i.montre("0.1.3.4")
    boite.verifie(set(vue) == set(i.mondes), f"à la fin, chaque monde se voit ({len(vue)} sur {len(i.mondes)})")
    # Renommer, ranger ; un nom que les commandes de Windows pourraient mal lire.
    rangees = boite.fait(version, {"faire": "instance_dossier", "nom": "Rangées"})["chemin"]
    for nom, dans in (("Essai é & Cie !", ""), ("Essai é & Cie !", rangees), ("Test", rangees)):
        i.rangee(version, nom, dans)
        i.intacte(f"« {nom} » {'dans « Rangées »' if dans else 'renommée'}")
    i.passe(version, "0.1.3.3")
    i.intacte("changée de version dans « Rangées »")
    i.rangee(version, "Test")
    i.jeu("0.1.3.3", i.joue(next(iter(i.montre("0.1.3.3")[0]))))
    i.intacte("remontée, puis jouée")
    i.controle("remontée, puis jouée")
    compte_final(boite)


@essai("copie", VIEUX_LAUNCHERS)
def copie(version, boite):
    """d. Copier un monde vers elle et depuis elle, les compter ; et ses versions du jeu sont les mêmes fichiers que celles du jeu principal (liens physiques), que cet ancien launcher supprime."""
    du_principal(boite, version)
    i = Nouvelle(deux_mondes(boite, version), "Test", version)
    autre = Nouvelle(deux_mondes(boite, "0.1.3.4", "T7", "T8"), "Plus récente", PLUS_RECENT)
    chez = lambda place: {v[1]: v[2] for k, v in mondes_du_disque(place).items() if not k.startswith(("mondes-copies", "copie-des-mondes", "launcher")) and "/copies/" not in k}
    compte = lambda place: boite.launcher(version, {"faire": "instance_compter", "instance": place.as_posix()})[0]["mondes"]
    for depuis, vers, monde, quoi in ((None, i, "T1", "du jeu principal vers Test"), (i, None, "T5", "de Test vers le jeu principal"), (i, autre, "T6", "de Test vers une instance en 0.1.3.5"),
                                      (autre, i, "T7", "d'une instance en 0.1.3.5 vers Test")):
        la, ici = [each.place if each else boite.principal for each in (depuis, vers)]
        source, avant = photo(la / "mondes"), chez(ici)
        rendu = boite.fait(version, {"faire": "instance_recevoir", "depuis": la.as_posix() if depuis else "", "instance": ici.as_posix() if vers else "", "monde": monde})
        apres = chez(ici)
        boite.verifie(apres == avant | {rendu["nom"]: chez(la)[monde]} and len(apres) == len(avant) + 1 and photo(la / "mondes") == source, f"« {monde} » copié {quoi}, avec ses parties ; l'original n'a pas bougé")
        for each in (depuis, vers):
            if each:
                each.intacte(quoi)
                boite.verifie(compte(each.place) == len(chez(each.place)), f"{quoi} : {len(chez(each.place))} mondes comptés dans « {each.nom} »")
    # Le même fichier au jeu principal et dans l'instance : l'effacer d'un côté le laisse entier de l'autre.
    installer_faux(boite, "0.1.2.6")
    commune, a_elle = boite.principal / "launcher" / "0.1.2.6" / "OrbMeka.exe", i.place / JEUX / "0.1.2.6" / "OrbMeka.jeu"
    a_elle.unlink()
    os.link(commune, a_elle)
    boite.verifie(os.path.samefile(commune, a_elle), "un lien physique : le même fichier aux deux endroits")
    rendu = boite.fait(version, {"faire": "appeler", "script": "launcher.gd", "fonction": "remove_version", "avec": ["0.1.2.6"]})
    boite.verifie(rendu["rendu"] and not commune.exists(), f"le launcher {version} supprime la 0.1.2.6 du jeu principal")
    i.intacte("sa 0.1.2.6 supprimée du jeu principal")


@essai("nom", VIEUX_LAUNCHERS)
def nom(version, boite):
    """e. Son dossier s'appelle de nouveau « Test - 0.1.3.3 » ; à côté d'un autre du même nom ; et un nom choisi par le joueur qui finit comme un numéro."""
    installer_faux(boite, "0.1.2.6", "0.1.3.3", "0.1.3.4", "0.1.3.5")
    i = Nouvelle(deux_mondes(boite, "0.1.3.4"), "Test", PLUS_RECENT)
    vue = lambda: [(l["name"], l["version"], Path(l["path"]).name) for l in boite.launcher(version, {"faire": "instances_tout", "version": version})[0]["lignes"]]
    # instance.json dit la vraie version, quoi que dise le nom.
    ancien = i.place.with_name("Test - 0.1.3.3")
    i.place.rename(ancien)
    i.place = ancien
    boite.verifie(vue() == [("Test", PLUS_RECENT, "Test - 0.1.3.3")], f"« Test - 0.1.3.3 » notée en 0.1.3.5 : {vue()}")
    i.passe(version, "0.1.3.3")
    i.intacte("passée en 0.1.3.3")
    boite.verifie(i.place.name == "Test - 0.1.3.3", f"son dossier : « {i.place.name} »")
    i.controle("passée en 0.1.3.3")
    # Une autre « Test », au nouveau nom, à côté ; puis chacune veut le nom de l'autre.
    autre = Nouvelle(deux_mondes(boite, "0.1.3.4", "T7", "T8"), "Test", PLUS_RECENT)
    boite.verifie(sorted(vue()) == [("Test", "0.1.3.3", "Test - 0.1.3.3"), ("Test", PLUS_RECENT, "Test")], f"les deux « Test » se distinguent par leur version : {vue()}")
    autre.passe(version, "0.1.3.3")
    boite.note(f"« Test » passée aussi en 0.1.3.3, le nom étant pris : son dossier reste « {autre.place.name} »")
    for each, quand in ((i, "la première"), (autre, "la deuxième")):
        each.intacte(f"deux « Test », {quand}")
        each.controle(f"deux « Test », {quand}")
    # Un nom donné par le joueur dans la 0.1.3.5, sans version à la fin de son dossier.
    piege = Nouvelle(deux_mondes(boite, "0.1.3.4", "T3", "T4"), "Bac - 2.0", PLUS_RECENT)
    montree = next(l for l in vue() if l[2] == "Bac - 2.0")
    boite.verifie(montree[1] == PLUS_RECENT, f"« Bac - 2.0 » : bonne version ({montree[1]})")
    piege.nom = montree[0]
    piege.passe(version, "0.1.2.6")
    piege.intacte("« Bac - 2.0 » changée de version")
    piege.controle("« Bac - 2.0 » changée de version")
    boite.note(f"« Bac - 2.0 » est montrée « {montree[0]} » ; après un changement de version, son dossier est « {piege.place.name} » : le nom choisi par le joueur est "
               + ("gardé" if piege.place.name.startswith("Bac - 2.0") else "RACCOURCI"))


@essai("ouverte", VIEUX_LAUNCHERS)
def ouverte(version, boite):
    """En plus : une partie y est en cours, lancée depuis son propre dossier versions-du-jeu ; cet ancien launcher essaie de la renommer, puis de changer sa version."""
    installer_faux(boite, "0.1.3.3")
    i = Nouvelle(deux_mondes(boite, "0.1.3.4"), "Test", PLUS_RECENT)
    a_elle = i.place / JEUX / PLUS_RECENT
    (a_elle / "OrbMeka.exe").unlink()
    programme = poser_programme(a_elle)
    i.a_elle = i.regarder()
    # Le lien de l'instance est prêt avant : les deux programmes partent ensemble.
    i.controle("avant", "dossiers")
    i.montre("0.1.3.4")
    signe, fin = boite.place / "ouverte.txt", boite.place / "fermer.txt"
    with ThreadPoolExecutor(1) as fils:
        partie = fils.submit(boite.jeu, "0.1.3.4", {"faire": "attendre", "signe": signe.as_posix(), "fin": fin.as_posix()}, i.joue("T5"), instance=i.place, comme=PLUS_RECENT, programme=programme)
        try:
            debut = time.time()
            while not signe.exists() and not partie.done() and time.time() - debut < 60:
                time.sleep(0.05)
            renomme = boite.launcher(version, {"faire": "instance_ranger", "instance": i.place.as_posix(), "nom": "Autre", "dans": ""})[0]
            passe = boite.launcher(version, {"faire": "ecran_version", "instance": i.place.as_posix(), "version": "0.1.3.3"})[0]
        finally:
            fin.write_text("")
        jouee = partie.result()[1]
    boite.verifie(not renomme["ok"] and i.place.exists(), f"renommer pendant la partie est refusé : « {renomme['erreur']} »")
    note = lire(i.place / "instance.json")["version"] if i.place.exists() else "partie"
    boite.note(f"changer sa version pendant la partie : {'fait' if passe['ok'] else 'refusé'} ; « {passe['erreur']} » ; instance.json dit {note}, dossier « {i.place.name} »")
    i.version = note
    boite.verifie(jouee["ok"], "la partie en cours s'enregistre")
    i.mondes[i.id("T5")].marques.append(f"essai-{PLUS_RECENT}-{i.marque}")
    i.intacte("après la partie")
    i.controle("après la partie")


# --- f. « Une autre version du jeu est encore ouverte », dans le jeu principal ---

ENCORE = "Une autre version du jeu est encore ouverte : la fermer d'abord."


def partie_lancee(ici, version, launcher, comme, **plus):
    """Deux mondes du jeu principal, joués dans la version récente ; son launcher lance cette ancienne version ; le joueur clique sur Jouer, puis sur Mondes."""
    # À partir de la 0.1.3.6, le jeu n'ouvre plus ces mondes-là : la 0.1.3.5 les fait, et ce launcher va d'abord dans « Anciennes versions du jeu ».
    faite_par = "0.1.3.5" if launcher == ACTUEL else launcher
    ici.jeu(faite_par, {"faire": "creer", "nom": "T1", "graine": 111, "terrain": COMMUN}, {"faire": "creer", "nom": "T2", "graine": 222, "terrain": COMMUN}, {"faire": "jouer", "monde": "T1", "marque": 1}, comme=comme)
    if launcher == ACTUEL:
        plus["dans"] = ""
    actions = [{"faire": "ecran_ouvrir"}, {"faire": "ecran_cliquer", "quoi": "play"}, {"faire": "ecran_demander", "quoi": "worlds"}, {"faire": "jouer", "monde": "T1", "marque": 2, "si_ouvert": True},
               # Son propre launcher lance à son tour une plus ancienne : il écrit puis relit sa note à lui.
               {"faire": "partie_avant", "version": "0.1.2.6", "si_ouvert": True}, {"faire": "partie_apres", "si_ouvert": True}]
    rendu, (_, jouer, mondes, partie, avant, apres) = ici.lance(launcher, version, *actions, comme=comme, **plus)
    ici.verifie(not partie["ok"] or (avant["ok"] and apres["ok"]), f"son launcher copie et relit les mondes pour une plus ancienne {avant.get('erreur', '')}".strip())
    joue = bool(jouer["voulu"]) and mondes["voulu"] == "worlds" and partie["ok"]
    refuse = not jouer["voulu"] and not mondes["voulu"] and jouer["dit"] == mondes["dit"] == ENCORE and not partie["ok"]
    return rendu, "joue" if joue else "refuse" if refuse else f"ni l'un ni l'autre : {jouer}, {mondes}, {partie}"


@essai("encore", ["0.1.3.2", "0.1.3.3", "0.1.3.4"])
def encore(version, boite):
    """f. Lancée dans le jeu principal par un launcher plus récent : la note du retour, sous trois noms. Elle y lit son propre numéro de programme."""
    attendus = {"retour.json": "refuse", "retour-en-cours.json": "refuse" if version == "0.1.3.4" else "joue", "partie-en-cours.json": "joue"}
    for numero_, (note, attendu) in enumerate(attendus.items()):
        ici = Boite(f"{boite.nom}-{numero_}")
        rendu, vu = partie_lancee(ici, version, "0.1.3.4", PLUS_RECENT, note=note)
        ecrite = json.loads(rendu["note_ecrite"] or "{}")
        boite.verifie(rendu["notes"] == [note] and "lignes" in ecrite and ecrite.get("programme") == rendu["programme"], f"{note} : la note nomme bien le programme lancé et les mondes")
        boite.verifie(vu == attendu, f"{note} : la {version} {vu} (attendu : {attendu})")
        boite.verifie(rendu["note_a_la_fin"] == rendu["note_ecrite"], f"{note} : la {version} ne touche pas à ce fichier")
        marques = mondes_du_disque(ici.principal)["mondes/T1"][2]
        boite.verifie(marques == ["essai-0.1.3.5-1"] + ([f"essai-{version}-2"] if attendu == "joue" else []), f"{note} : T1 a {len(marques)} partie(s) sur le disque")
        boite.echecs += ici.echecs
    # Le témoin : le même programme sous un autre nom que celui du jeu n'est pas reconnu, la note est lue et la partie s'ouvre.
    temoin = Boite(f"{boite.nom}-t")
    rendu, vu = partie_lancee(temoin, version, "0.1.3.4", PLUS_RECENT, note="retour.json", programme="Autre.exe")
    boite.verifie(vu == "joue", f"témoin, programme nommé Autre.exe : la {version} {vu} ; c'est bien le nom OrbMeka.exe qui la fait refuser")
    boite.echecs += temoin.echecs
    # Dans une instance (rangement de la 0.1.3.5), la note de la 0.1.3.4 s'appelle déjà autrement.
    ici = Boite(f"{boite.nom}-i")
    i = Nouvelle(deux_mondes(ici, version), "Test", version)
    rendu, vus = i.lancee("0.1.3.4", version, {"faire": "ecran_ouvrir"}, {"faire": "ecran_cliquer", "quoi": "play"}, i.joue("T5"), comme=PLUS_RECENT)
    boite.verifie(bool(vus[1]["voulu"]), f"dans une instance, lancée par le même launcher ({rendu['notes']}) : la {version} {'joue' if vus[1]['voulu'] else 'refuse : ' + vus[1]['dit']}")
    i.intacte("lancée dans l'instance")
    i.controle("lancée dans l'instance")
    boite.echecs += ici.echecs


# --- Avec le code du dépôt (« actuel »), à partir de la 0.1.3.5 ---

def dans_l_instance(i, version):
    """Où son launcher cherche cette version, et sous quel nom (contrat de la 0.1.3.5) ; un code qui ne connaît pas encore versions-du-jeu : parmi celles du jeu principal."""
    if JEUX not in (preparer(ACTUEL) / "scripts" / "launcher" / "instances.gd").read_text(encoding="utf-8"):
        return {}
    return {"ou": i.place / JEUX_ICI / numero(version), "programme": f"OrbMeka.{'jeu' if plus_vieille(numero(version), OUVRE_CHEZ_ELLE) else 'exe'}"}


def instance_actuelle(boite):
    """Une instance pleine, passée en 0.1.3.5 par son vrai launcher, rangée par le joueur, anciennes versions autorisées ; ses versions du jeu sont encore posées par le banc."""
    i = remplir(boite, "0.1.3.3")
    i.passe(ACTUEL, ACTUEL)
    ranger_en_dossiers(i)
    boite.fait(ACTUEL, {"faire": "appeler", "script": "instances.gd", "fonction": "allow_old", "avec": [i.place.as_posix(), True]})
    i.controle("en 0.1.3.5", "dossiers")
    return i


def rejouer(i, version=ACTUEL, monde="Accueil"):
    """Le joueur revient à cette version (0.1.3.5 ou plus) : dans l'instance, page Launcher, « Jouer » ; elle range les mondes et s'ouvre."""
    partie = i.joue(monde) | {"si_ouvert": True}
    if version == ACTUEL:
        # Depuis la 0.1.3.9, le launcher est OrbMeka Bureau : il lance le jeu, pour de vrai, dans un autre programme.
        _, (vue, jouee) = Nouvelle.lancee(i, ACTUEL, ACTUEL, {"faire": "ecran_ouvrir"}, partie, **dans_l_instance(i, ACTUEL))
        i.boite.verifie(vue["voulu"] == "home" and jouee["ok"], f"de nouveau en {numero(ACTUEL)} : {vue['voulu'] or vue}")
        return
    entree, jouer, jouee = i.boite.jeu(version, {"faire": "ecran_entrer", "instance": i.place.as_posix()}, {"faire": "ecran_jouer", "version": numero(version)}, partie)
    i.boite.verifie(jouer.get("voulu") == "home" and jouee["ok"], f"de nouveau en {numero(version)} : {jouer.get('voulu') or jouer.get('dit') or entree}")
    if jouer.get("choisie"):
        i.place, i.version = Path(jouer["choisie"]), version
    i.suivre(version, [partie], [jouee])


def seance(i, version):
    """Ce que le joueur fait dans l'ancienne version que le launcher vient de lancer : sur les mondes qu'elle montre (jamais ceux d'un dossier protégé)."""
    nom_ = f"Né en {version} {i.marque}"
    return [i.joue("Accueil"), {"faire": "creer", "nom": nom_, "graine": 5, "terrain": COMMUN}, i.joue(nom_), {"faire": "renommer", "monde": "Tout neuf", "nom": f"Tout neuf {i.marque}"}]


@essai("retour-0135", ["0.1.3.5", "0.1.3.4", "0.1.3.3", "0.1.2.6"], attend="0.1.3.5")
def retour(version, boite):
    """La nouvelle version → V → la nouvelle, dans la même instance, deux fois : le launcher de l'instance lance vraiment V, puis de nouveau la nouvelle."""
    i = instance_actuelle(boite)
    avant = {k: v[1] for k, v in i.montre(ACTUEL)[0].items()}
    for tour in ("un aller et retour", "un deuxième"):
        actions = seance(i, version)
        actions[-1]["monde"] = next(k for k, m in i.mondes.items() if m.nom.startswith("Tout neuf"))
        Nouvelle.lancee(i, ACTUEL, version, *actions, **dans_l_instance(i, version))
        i.controle(f"{tour} : jouée en {version}")
        boite.verifie(lire(i.place / "instance.json")["version"] == version, f"{tour} : la dernière version jouée est la {version}")
        rejouer(i)
        i.controle(f"{tour} : de nouveau en 0.1.3.5", "dossiers")
        apres = {k: v[1] for k, v in i.montre(ACTUEL)[0].items()}
        bouges = [i.mondes[k].nom for k in avant if k in i.mondes and apres.get(k) != avant[k]]
        boite.verifie(not bouges and set(apres) == set(i.mondes), f"{tour} : chaque monde revenu à sa place {bouges or ''}".strip())
        avant = apres
    compte_final(boite)


@essai("coupe-0135", ["0.1.3.3", "0.1.2.6"], attend="0.1.3.5")
def coupe_0135(version, boite):
    """Le launcher de l'instance tué pendant qu'il range les mondes pour V ; relancé, il reprend, et rien ne manque."""
    regles = [{"existe": "mondes-places.json"}, {"dossiers": "mondes-versions", "nombre": 1}, {"dossiers": "mondes-versions", "nombre": 2}]
    for numero_, regle in enumerate(regles):
        ici = Boite(f"{boite.nom}-{numero_}")
        i = instance_actuelle(ici)
        tuer = {k: (i.place / v).as_posix() if isinstance(v, str) else v for k, v in regle.items()}
        coupee = ici.lance(ACTUEL, version, dans=i.place, tuer=tuer, **dans_l_instance(i, version)) is None
        quand = f"coupure {numero_ + 1}{'' if coupee else ' (trop tard, fini)'}"
        i.controle(quand)
        Nouvelle.lancee(i, ACTUEL, version, *seance(i, version)[:3], **dans_l_instance(i, version))
        i.controle(f"{quand}, relancée en {version}")
        rejouer(i)
        i.controle(f"{quand}, puis la 0.1.3.5", "dossiers")
        compte_final(ici)
        boite.verifie(not ici.echecs, f"{quand} : {regle}" + "".join(f"\n      {e}" for e in ici.echecs))


@essai("vieux-0135", VIEUX_LAUNCHERS + ["0.1.3.5"], attend="0.1.3.5")
def vieux_0135(version, boite):
    """Un ancien launcher lance la nouvelle version dans une instance à elle (avant la 0.1.3.5, son programme est celui du jeu principal) : elle joue, et y reste.
    L'instance est encore dans l'ancien dossier, le seul que ce launcher connaisse ; la 0.1.3.6 ouverte toute seule l'amène ensuite dans le nouveau."""
    faite = instance_actuelle(boite)
    neuf = boite.instances
    vieux = boite.principal.parent / "OrbMeka-versions" / "OrbMeka-instances-1"
    if neuf != vieux:
        reste = faite.place.relative_to(neuf)
        vieux.parent.mkdir(exist_ok=True)
        sur(neuf).rename(vieux)
        faite.place = vieux / reste
    i = Nouvelle(faite, "Test", ACTUEL)
    if version == "0.1.3.5":
        # Son launcher cherche dans l'instance : le faux programme de cette version-là y laisse la place au vrai.
        effacer(i.place / JEUX / numero(ACTUEL))
        poser_programme(i.place / JEUX / numero(ACTUEL))
        i.chez_elle(version)
    _, vus = i.lancee(version, ACTUEL, {"faire": "ecran_ouvrir"}, i.joue("Accueil"), **({"ou": i.place / JEUX / numero(ACTUEL)} if version == "0.1.3.5" else {}))
    boite.verifie(Path(vus[0]["donnees"]).resolve() == i.place.resolve() and bool(vus[0]["voulu"]), f"la {numero(ACTUEL)} s'ouvre dans « Test » : {vus[0]['dit'] or vus[0]['voulu']}")
    boite.verifie(i.place == vieux / "Test", f"elle n'a pas bougé pendant qu'on y joue : {i.place.relative_to(boite.principal.parent)}")
    i.intacte(f"lancée par le launcher {version}")
    i.controle(f"lancée par le launcher {version}", "dossiers")
    boite.jeu(ACTUEL, {"faire": "ecran_ouvrir"})
    boite.verifie(i.place == boite.principal.parent / "OrbMeka-bureau" / "instances" / "Test" and not vieux.exists(), f"ouverte toute seule, la {numero(ACTUEL)} l'amène : {i.place.relative_to(boite.principal.parent)}")
    i.controle("amenée", "dossiers")


@essai("encore-0135", ["0.1.3.2", "0.1.3.3", "0.1.3.4", "0.1.3.5"], attend="0.1.3.5")
def encore_0135(version, boite):
    """f, avec le launcher de la nouvelle version : lancée dans le jeu principal, l'ancienne version joue ; à sa fermeture, la note est lue et s'en va."""
    rendu, vu = partie_lancee(boite, version, ACTUEL, "")
    boite.verifie(vu == "joue", f"la {version} {vu} ; note pendant la partie : {rendu['notes']}")
    restes = [n for n in ("retour.json", "retour-en-cours.json", "partie-en-cours.json") if (boite.principal / "launcher" / n).exists() and "lignes" in lire(boite.principal / "launcher" / n)]
    boite.verifie(not restes, f"au retour, les mondes sont relus {restes or ''}".strip())
