# Les outils du banc d'essai (essais.py, allers_retours.py, instances_0135.py) : sécurité, code de chaque version, boîtes, regard sur le disque.
import ctypes, hashlib, json, os, re, shutil, stat, subprocess, threading, time
from pathlib import Path

DEPOT = Path(__file__).resolve().parents[2]
ESSAIS = DEPOT / ".godot" / "essais"
CODES = ESSAIS / "anciennes"
# Un nom court : le moteur ne voit plus rien au-delà de 252 lettres d'adresse, et les vraies données ont une adresse bien plus courte.
BOITES = ESSAIS / "v"
CONDUITE = Path(__file__).resolve().parent / "conduite.gd"
GODOT = Path(r"C:\Users\Dev\Desktop\Godot_v4.7.2-stable_win64.exe")
# Celles qui rangent leurs mondes dans trois listes ; à partir de la 0.1.3.4 : de vrais dossiers, dans une instance.
A_LISTES = ["0.0.8.115", "0.1.2.6", "0.1.3.2", "0.1.3.3"]
ANCIENNES = A_LISTES + ["0.1.3.4"]
ACTUEL = "actuel"
SUITE = "Godot/app_userdata/OrbMeka"
MEMOIRE = 80
# Le numéro que prend le code du dépôt tant que project.godot dit encore celui d'avant.
NOUVELLE = "0.1.3.5"
# Deuxième étape de la 0.1.3.5 : les essais « à activer » (instances_0135.py), une fois son code écrit. En attendant : --a-activer.
CODE_PRET = True
# « --actuel 0.1.3.4 » : le code de ce tag à la place de celui du dépôt (pour essayer le banc lui-même pendant que quelqu'un écrit le jeu).
A_LA_PLACE = ""
ENSEMBLE = 3
_programmes = threading.Semaphore(ENSEMBLE)
# Qui en veut deux d'un coup (un launcher et la version qu'il lance) les prend sans que personne ne passe entre les deux.
_entree = threading.Lock()
_ecran = threading.Lock()


def dire(*mots):
    with _ecran:
        print(*mots, flush=True)


# --- Sécurité ---

def sur(chemin):
    vrai = Path(chemin).resolve()
    if not vrai.is_relative_to(ESSAIS.resolve()) or vrai == ESSAIS.resolve():
        raise SystemExit(f"ARRÊT : hors des essais : {vrai}")
    return Path(chemin)


def long(chemin):
    """La même adresse, sans la limite de 260 lettres de Windows."""
    chemin = str(Path(chemin).absolute())
    return Path(chemin if chemin.startswith("\\\\?\\") else "\\\\?\\" + chemin)


def effacer(dossier):
    dossier = long(sur(dossier))
    if not os.path.lexists(dossier):
        return
    # Un lien (instances, effets) s'enlève seul, d'abord : jamais effacer à travers.
    for place, noms, _ in os.walk(dossier):
        for nom in list(noms):
            chemin = Path(place) / nom
            if chemin.is_junction() or chemin.is_symlink():
                os.rmdir(chemin)
                noms.remove(nom)

    def force(faire, chemin, _erreur):
        os.chmod(chemin, stat.S_IWRITE)
        faire(chemin)
    shutil.rmtree(dossier, onexc=force)


class _Memoire(ctypes.Structure):
    _fields_ = [("taille", ctypes.c_ulong), ("charge", ctypes.c_ulong)] + [(f"n{i}", ctypes.c_ulonglong) for i in range(7)]


def memoire():
    etat = _Memoire()
    etat.taille = ctypes.sizeof(etat)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(etat))
    return etat.charge


# --- Le code de chaque version ---

_prets = {}


def preparer(version):
    if version not in _prets:
        _prets[version] = _photographier() if version == ACTUEL else _sortir(version)
    return _prets[version]


def _photographier():
    """Le code du dépôt au début de l'essai : quelqu'un l'écrit peut-être en ce moment."""
    place = sur(CODES / ACTUEL)
    effacer(place)
    if A_LA_PLACE:
        shutil.copytree(preparer(A_LA_PLACE), place)
        return place
    for nom in ("scripts", "shaders"):
        shutil.copytree(DEPOT / nom, place / nom)
    (place / "scenes").mkdir()
    shutil.copy(DEPOT / "scenes" / "start.tscn", place / "scenes")
    shutil.copy(DEPOT / "project.godot", place)
    return place


def numero(version):
    """Le numéro du jeu ; pour « actuel », celui du dépôt, mais jamais avant NOUVELLE."""
    if version != ACTUEL:
        return version
    lu = re.search(r'config/version="([^"]+)"', (preparer(version) / "project.godot").read_text(encoding="utf-8")).group(1)
    return max(lu, NOUVELLE, key=lambda each: [int(n) for n in each.split(".")])


def _sortir(version):
    place = sur(CODES / version)
    git = lambda *mots: subprocess.run(["git", "-C", str(DEPOT), *mots], capture_output=True, check=True).stdout
    commit = git("rev-parse", f"v{version}^{{commit}}").decode().strip()
    marque = place / "sorti-de.txt"
    quoi = commit + " avec start.tscn"
    if marque.exists() and marque.read_text() == quoi:
        return place
    effacer(place)
    place.mkdir(parents=True)
    paquet = place / "code.zip"
    # L'écran de départ (0.1.3.1 et plus) se refait depuis sa scène, qui ne contient que son script.
    depart = git("ls-tree", "--name-only", commit, "scenes/start.tscn").decode().split()
    git("archive", "--format=zip", "-o", str(paquet), commit, "project.godot", "scripts", "shaders", *depart)
    shutil.unpack_archive(paquet, place)
    paquet.unlink()
    marque.write_text(quoi)
    return place


# --- Un programme du jeu, pour de vrai : son nom compte (tasklist y cherche « orbmeka ») ---

def poser_programme(dossier, nom="OrbMeka.exe"):
    """Godot sous le nom du jeu : le même fichier vu à deux endroits (lien physique), rien n'est copié ni changé ; l'effacer n'enlève que ce nom-là."""
    place = sur(Path(dossier) / nom)
    place.parent.mkdir(parents=True, exist_ok=True)
    if not place.exists():
        try:
            os.link(GODOT, place)
        except OSError:
            shutil.copyfile(GODOT, place)
    return place


# --- Regarder le disque, sans le jeu ---

def photo(dossier):
    """{adresse: empreinte} ; un dossier vide compte aussi (« nom/ »). Un lien n'est jamais suivi."""
    vue, dossier = {}, long(dossier)
    for place, noms, fichiers in os.walk(dossier):
        ici = Path(place).relative_to(dossier).as_posix()
        noms[:] = [n for n in noms if not (Path(place) / n).is_junction()]
        if not noms and not fichiers and ici != ".":
            vue[ici + "/"] = ""
        for nom in fichiers:
            vue[(Path(ici) / nom).as_posix()] = hashlib.md5((Path(place) / nom).read_bytes()).hexdigest()
    return vue


def changes(avant, apres):
    return {"perdus": sorted(k for k in avant if k not in apres), "nouveaux": sorted(k for k in apres if k not in avant),
            "changes": sorted(k for k in avant if k in apres and avant[k] != apres[k])}


def mondes_du_disque(dossier):
    """Tous les vrais mondes sous ce dossier, où qu'ils soient : {adresse: (identifiant, nom, marques des parties jouées)}."""
    vus, dossier = {}, long(dossier)
    # Un fichier coupé au milieu (programme tué) : rien dedans, l'essai le verra.
    def lu_ou_rien(chemin):
        try:
            return json.loads(chemin.read_text(encoding="utf-8")) if chemin.exists() else {}
        except ValueError:
            return {}
    for base in sorted(Path(dossier).rglob("monde.json")):
        lu = lu_ou_rien(base)
        marques = lu_ou_rien(base.with_name("objets.json")).get("cailloux_casses", [])
        vus[base.parent.relative_to(dossier).as_posix()] = (lu.get("id"), lu.get("nom"), marques)
    return vus


def lire(chemin):
    return json.loads(Path(chemin).read_text(encoding="utf-8"))


def ecrire(chemin, donnees):
    chemin = sur(chemin)
    chemin.parent.mkdir(parents=True, exist_ok=True)
    chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent="\t"), encoding="utf-8")


# --- Une boîte : un faux APPDATA ---

class Boite:
    def __init__(self, nom):
        self.nom = nom
        self.place = sur(BOITES / nom)
        effacer(self.place)
        self.appdata = self.place
        self.principal = self.appdata / SUITE
        self.principal.mkdir(parents=True)
        self.numero = 0
        self.notes = []
        self.echecs = []
        self.maisons = {}
        self.a_compter = []

    def note(self, texte):
        self.notes.append(texte)

    def verifie(self, vrai, texte):
        (self.notes if vrai else self.echecs).append(("ok : " if vrai else "ÉCHEC : ") + texte)
        return vrai

    # Une version du jeu, dans le faux jeu principal, ou dans une instance (son chemin) comme le launcher la lance.
    # mort : ce programme doit être tué en route (« tuer ») ; None s'il l'a été, ses résultats s'il a fini avant.
    # comme : le numéro que prend cette version (celui d'un launcher plus récent). programmes : combien il en fait tourner, lui compris.
    # programme : le fichier à lancer, si son nom ou sa place compte (poser_programme) ; sinon Godot.
    def jeu(self, version, *actions, instance=None, mort=False, comme="", programmes=1, programme=GODOT):
        env = {}
        appdata = self.appdata
        if instance is not None:
            # Le lien vient du vrai code (Instances.home_of) ; la même adresse pour toutes les versions.
            maison = self.maisons.get(Path(instance).as_posix())
            if maison is None or not (Path(maison["maison"]) / SUITE / "instance.json").exists():
                maison = self.jeu("0.1.3.3", {"faire": "instance_maison", "instance": Path(instance).as_posix()})[0]
                if not maison["ok"]:
                    raise RuntimeError(f"{self.nom} : {maison}")
                self.maisons[Path(instance).as_posix()] = maison
            appdata = Path(maison["maison"])
            env = {"ORBMEKA_COMMUN": maison["commun"], "ORBMEKA_INSTANCE": Path(instance).as_posix()}
        return self._conduire(version, actions, appdata, env, mort, comme, programmes, programme)

    # Le launcher de cette version : le même programme, dans le jeu principal.
    launcher = jeu

    # Ce qu'un programme doit faire, et où il répond.
    def demande(self, version, actions, comme=""):
        self.numero += 1
        demande = self.place / f"demande-{self.numero:02d}-{version}.json"
        sortie = demande.with_name(demande.name.replace("demande", "reponse"))
        ecrire(demande, {"sortie": sortie.as_posix(), "numero": comme or (numero(version) if version == ACTUEL else ""), "actions": list(actions)})
        return demande, sortie

    # Le vrai launcher d'une version (sur son écran, dans le jeu principal ou « dans » une instance) lance pour de vrai une autre version, qui fait ces actions, se
    # ferme, puis le launcher relit les mondes. Rend (ce qu'a vu le launcher, les réponses de la version lancée).
    # note : le nom qu'elle prend pendant la partie (« retour.json » si vide). ou : où est posé le programme. tuer : le launcher est tué en route ; None s'il l'a été.
    def lance(self, launcher, version, *actions, dans=None, note="", comme="", programme="OrbMeka.exe", ou=None, tuer=None):
        poser_programme(ou or self.principal / "launcher" / numero(version), programme)
        demande, sortie = self.demande(version, actions)
        journal = demande.with_suffix(".log")
        etapes = [] if dans is None else [{"faire": "ecran_entrer", "instance": Path(dans).as_posix()}]
        rendus = self.jeu(launcher, *etapes, {"faire": "ecran_lancer", "version": numero(version), "code": preparer(version).as_posix(),
                          "demande": demande.as_posix(), "journal": journal.as_posix(), "note": note} | ({"tuer": tuer} if tuer else {}), comme=comme, programmes=2, mort=tuer is not None)
        if rendus is None:
            return None
        self._relire(version, journal, journal.read_text(encoding="utf-8", errors="replace") if journal.exists() else "")
        if not rendus[-1]["ok"] or not sortie.exists():
            raise RuntimeError(f"{self.nom} : {numero(version)} lancée par le launcher {comme or numero(launcher)} : {rendus[-1]}")
        return rendus[-1], lire(sortie)["resultats"]

    def _relire(self, version, journal, dit):
        erreurs = [l.strip() for l in dit.splitlines() if "SCRIPT ERROR" in l or "ARRET" in l or "Parse Error" in l]
        if erreurs:
            self.echecs.append(f"ÉCHEC : erreur dans la {version} : {erreurs[0]} ({journal.name})")
        return erreurs

    def _conduire(self, version, actions, appdata, env, mort, comme, programmes, programme):
        sur(appdata)
        sur((appdata / SUITE).resolve())
        demande, sortie = self.demande(version, actions, comme)
        tout = {k: v for k, v in os.environ.items() if not k.upper().startswith("ORBMEKA")}
        local = self.place / "local"
        local.mkdir(exist_ok=True)
        tout.update({"APPDATA": str(appdata), "LOCALAPPDATA": str(local)}, **env)
        commande = [str(programme), "--headless", "--path", str(preparer(version)), "--script", CONDUITE.as_posix(), "--", demande.as_posix()]
        with _entree:
            for _ in range(programmes):
                _programmes.acquire()
        try:
            debut = time.time()
            while memoire() > MEMOIRE:
                if time.time() - debut > 60:
                    raise SystemExit(f"ARRÊT : mémoire du PC à {memoire()} %.")
                time.sleep(2)
            fait = subprocess.run(commande, env=tout, capture_output=True, timeout=120, creationflags=subprocess.CREATE_NO_WINDOW)
        finally:
            for _ in range(programmes):
                _programmes.release()
        dit = (fait.stdout + fait.stderr).decode("utf-8", "replace")
        demande.with_suffix(".log").write_text(dit, encoding="utf-8")
        erreurs = self._relire(version, demande.with_suffix(".log"), dit)
        if not sortie.exists() and mort and not erreurs:
            return None
        if not sortie.exists():
            raise RuntimeError(f"{self.nom} : la {version} n'a rien répondu (code {fait.returncode}) : {dit[-800:]}")
        return lire(sortie)["resultats"]

    # Une action qui doit réussir.
    def fait(self, version, action, instance=None):
        rendu = self.jeu(version, action, instance=instance)[0]
        self.verifie(rendu["ok"], f"{action['faire']} {action.get('monde', action.get('nom', ''))} {rendu.get('erreur', '')}".strip())
        return rendu


ESSAIS_FAITS = {}
# Écrits, mais pas encore lancés : ils attendent le code de la nouvelle version (CODE_PRET).
A_ACTIVER = set()


def essai(nom, versions=None, a_activer=False):
    def garde(fonction):
        ESSAIS_FAITS[nom] = (fonction, versions)
        if a_activer:
            A_ACTIVER.add(nom)
        return fonction
    return garde


def noms(liste, quoi="default"):
    return [m["nom"] for m in liste["listes"].get(quoi, {"mondes": []})["mondes"]]
