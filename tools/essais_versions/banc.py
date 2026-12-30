# Les outils du banc d'essai (essais.py, allers_retours.py, instances_0135.py, instances_0136.py) : sécurité, code de chaque version, boîtes, regard sur le disque.
import ctypes, hashlib, json, os, re, shutil, stat, subprocess, sys, threading, time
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
ANCIENNES = A_LISTES + ["0.1.3.4", "0.1.3.5"]
ACTUEL = "actuel"
SUITE = "Godot/app_userdata/OrbMeka"
MEMOIRE = 80
# Le numéro du jeu dans le dépôt (project.godot), jamais écrit ici : un programme n'ouvre que les mondes d'une instance de sa version, un numéro resté en arrière
# ferait échouer des essais à tort (vu à la 0.1.3.7).
NOUVELLE = re.search(r'config/version="([^"]+)"', (DEPOT / "project.godot").read_text(encoding="utf-8")).group(1)
# Les essais qui attendent le code d'une version (essai(…, attend=)) ne sont lancés qu'une fois ce code écrit : la dernière version prête. En attendant : --a-activer.
CODE_PRET = NOUVELLE
# « --actuel 0.1.3.5 » : le code de ce tag à la place de celui du dépôt (pour essayer le banc lui-même pendant que quelqu'un écrit le jeu).
A_LA_PLACE = ""
ENSEMBLE = int(os.environ.get("ESSAIS_ENSEMBLE", 3))
_programmes = threading.Semaphore(ENSEMBLE)
# Qui en veut deux d'un coup (un launcher et la version qu'il lance) les prend sans que personne ne passe entre les deux.
_entree = threading.Lock()
_ecran = threading.Lock()


def dire(*mots):
    with _ecran:
        print(*mots, flush=True)


# --- Sécurité ---

# Une adresse vide ou incomplète veut dire le dossier courant, donc la racine du projet (le 26.12, un essai y a effacé onze fichiers) : toujours refusée.
# Le banc ne change que ces deux dossiers-là ; les autres de .godot/essais/ sont à d'autres essais.
A_NOUS = (BOITES, CODES)


def dedans(chemin, juste=False):
    """Vrai : une adresse complète, à l'intérieur de A_NOUS, liens suivis compris. juste : l'un des deux lui-même convient aussi."""
    texte = os.fsdecode(chemin).removeprefix("\\\\?\\") if isinstance(chemin, (str, bytes, os.PathLike)) else ""
    if not texte.strip() or not os.path.isabs(texte):
        return False
    pareil = lambda adresse: os.path.normcase(os.path.normpath(os.fspath(adresse).removeprefix("\\\\?\\")))
    for vrai in (pareil(texte), pareil(os.path.realpath(texte))):
        if not any(vrai.startswith(pareil(nous) + os.sep) or (juste and vrai == pareil(nous)) for nous in A_NOUS):
            return False
    return True


def sur(chemin):
    if not dedans(chemin):
        raise SystemExit(f"ARRÊT : hors des essais : « {chemin} »")
    return Path(chemin)


# Le dernier filet : Python annonce lui-même chaque fichier qu'il va écrire, effacer, déplacer ou copier, d'où que vienne l'appel. Quelle adresse regarder dans l'annonce :
CHANGENT = {"os.remove": [0], "os.rmdir": [0], "os.mkdir": [0], "os.rename": [0, 1], "os.link": [1], "os.symlink": [1], "os.truncate": [0], "os.utime": [0], "os.chmod": [0],
            "shutil.rmtree": [0], "shutil.move": [0, 1], "shutil.copyfile": [1], "shutil.copymode": [1], "shutil.copystat": [1], "shutil.copytree": [1], "shutil.unpack_archive": [1],
            "_winapi.CopyFile2": [1], "_winapi.CreateJunction": [1]}
ECRIT = os.O_WRONLY | os.O_RDWR | os.O_CREAT | os.O_TRUNC | os.O_APPEND


def _filet(quoi, avec):
    if quoi == "open":
        chemin, _, comment = avec
        if isinstance(chemin, int) or not (comment or 0) & ECRIT or os.fsdecode(chemin).lower() in ("nul", "\\\\.\\nul"):
            return
        cibles = [chemin]
    elif quoi in CHANGENT:
        cibles = [avec[n] for n in CHANGENT[quoi]]
    else:
        return
    for cible in cibles:
        if not dedans(cible, juste=quoi in ("os.mkdir", "os.rmdir", "shutil.rmtree")):
            raise SystemExit(f"ARRÊT : {quoi} hors des essais : « {cible} »")


sys.dont_write_bytecode = True
sys.addaudithook(_filet)


def manquent():
    """Les fichiers du dépôt qui ne sont plus là (« git ls-files -d ») : aucun, avant comme après."""
    return subprocess.run(["git", "-C", str(DEPOT), "-c", "core.quotepath=off", "ls-files", "-d"], capture_output=True, check=True).stdout.decode("utf-8").split("\n")[:-1]


def long(chemin):
    """La même adresse, sans la limite de 260 lettres de Windows."""
    chemin = str(Path(chemin).absolute())
    return Path(chemin if chemin.startswith("\\\\?\\") else "\\\\?\\" + chemin)


# tout : BOITES ou CODES en entier (--nettoyer).
def effacer(dossier, tout=False):
    if not (tout and dossier in A_NOUS):
        sur(dossier)
    dossier = long(dossier)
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
    """Le code du dépôt au début de l'essai : quelqu'un l'écrit peut-être en ce moment. Avec les boîtes : CODES ne change que pour une version de plus."""
    place = sur(BOITES / ACTUEL)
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


def plus_vieille(une, autre):
    return [int(n) for n in une.split(".")] < [int(n) for n in autre.split(".")]


def attend(nom):
    """Cet essai attend un code que « actuel » n'a pas encore."""
    return nom in A_ACTIVER and plus_vieille(A_LA_PLACE or CODE_PRET, A_ACTIVER[nom])


def numero(version):
    """Le numéro du jeu ; pour « actuel », celui du dépôt, mais jamais avant NOUVELLE ; pour un bureau sorti tout seul (« bureau-0.3 »), celui de son code."""
    if version != ACTUEL and not version.startswith("bureau-"):
        return version
    lu = re.search(r'config/version="([^"]+)"', (preparer(version) / "project.godot").read_text(encoding="utf-8")).group(1)
    return NOUVELLE if version == ACTUEL and plus_vieille(lu, NOUVELLE) else lu


def tag_de(version):
    return version if version.startswith("bureau-") else f"v{version}"


def a_un_bureau(version):
    return (preparer(version) / "scripts" / "launcher" / "desk.gd").exists()


def _sortir(version):
    place = sur(CODES / version)
    git = lambda *mots: subprocess.run(["git", "-C", str(DEPOT), *mots], capture_output=True, check=True).stdout
    commit = git("rev-parse", f"{tag_de(version)}^{{commit}}").decode().strip()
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
    """Tous les vrais mondes sous ce dossier, où qu'ils soient, sans suivre un lien : {adresse: (identifiant, nom, marques des parties jouées)}."""
    vus, dossier = {}, long(dossier)
    # Un fichier coupé au milieu (programme tué) : rien dedans, l'essai le verra.
    def lu_ou_rien(chemin):
        try:
            return json.loads(chemin.read_text(encoding="utf-8")) if chemin.exists() else {}
        except ValueError:
            return {}
    bases = []
    for place, noms, fichiers in os.walk(dossier):
        noms[:] = [n for n in noms if not (Path(place) / n).is_junction()]
        if "monde.json" in fichiers:
            bases.append(Path(place) / "monde.json")
    for base in sorted(bases):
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
    # court : le nom de son dossier, si l'essai a besoin d'adresses courtes (essai(…, court=)).
    def __init__(self, nom, court=""):
        if not nom.strip(" ./\\") or ".." in nom + court:
            raise SystemExit(f"ARRÊT : une boîte sans nom : « {nom} »")
        self.nom, self.court = nom, court
        self.place = sur(BOITES / (court or nom))
        effacer(self.place)
        self.appdata = self.place
        self.principal = self.appdata / SUITE
        self.principal.mkdir(parents=True)
        self.numero = 0
        self.notes = []
        self.echecs = []
        self.maisons = {}
        self.a_compter = []
        self.un_a_un = threading.Lock()
        # Vrai : une version qui a OrbMeka Bureau, un programme à part (0.1.3.9, #237), s'ouvre comme lui. Elle l'est toute seule pour ce que seul le bureau sait faire (AU_BUREAU).
        self.bureau = False

    # Les instances : dans OrbMeka-bureau/instances à partir de la 0.1.3.6 (#463), qui y amène, en s'ouvrant toute seule, celles de l'ancien dossier.
    @property
    def instances(self):
        neuf, vieux = self.principal.parent / "OrbMeka-bureau" / "instances", self.principal.parent / "OrbMeka-versions" / "OrbMeka-instances-1"
        return neuf if neuf.exists() or not vieux.exists() else vieux

    def ou_est(self, adresse, bientot=False):
        """Où est maintenant ce qui était dans l'ancien dossier ; bientot : le programme qui va s'ouvrir l'aura amené avant d'agir."""
        neuf, vieux = self.principal.parent / "OrbMeka-bureau" / "instances", self.principal.parent / "OrbMeka-versions" / "OrbMeka-instances-1"
        texte = Path(adresse).as_posix()
        if not texte.startswith(vieux.as_posix()) or not (bientot or (neuf.exists() and not Path(adresse).exists())):
            return adresse
        return type(adresse)(neuf.as_posix() + texte[len(vieux.as_posix()):])

    def note(self, texte):
        self.notes.append(texte)

    def verifie(self, vrai, texte):
        (self.notes if vrai else self.echecs).append(("ok : " if vrai else "ÉCHEC : ") + texte)
        return vrai

    # Une version du jeu, ouverte toute seule (d'un double-clic), ou dans une instance (son chemin) comme le launcher la lance ; instance "" : lancée par un launcher
    # dans le jeu principal (à partir de la 0.1.3.6, « ouverte toute seule » mène dans « Mon jeu »).
    # mort : ce programme doit être tué en route (« tuer ») ; None s'il l'a été, ses résultats s'il a fini avant.
    # comme : le numéro que prend cette version (celui d'un launcher plus récent). programmes : combien il en fait tourner, lui compris.
    # programme : le fichier à lancer, si son nom ou sa place compte (poser_programme) ; sinon Godot. depart : la règle qui le tue dès son départ (« tuer »).
    def jeu(self, version, *actions, instance=None, mort=False, comme="", programmes=1, programme=GODOT, depart=None):
        if instance:
            instance = self.ou_est(instance)
            sur(instance)
        # Seulement un programme ouvert tout seul les amène ; et jamais un double-clic dans l'une d'elles.
        amene = version == ACTUEL and not instance and not Path(programme).is_relative_to(self.principal.parent / "OrbMeka-versions")
        actions = self.suivies(actions, amene)
        env = {}
        appdata = self.appdata
        if instance == "":
            env = {"ORBMEKA_COMMUN": self.principal.as_posix(), "ORBMEKA_INSTANCE": ""}
        elif instance is not None:
            # Le lien vient du vrai code (Instances.home_of) ; la même adresse pour toutes les versions.
            maison = self.maisons.get(Path(instance).as_posix())
            # Déjà fait par une version : inutile d'en ouvrir une de plus.
            lien = self.principal / "launcher" / "liens" / hashlib.md5(Path(instance).as_posix().encode()).hexdigest()[:8]
            if maison is None and (lien / SUITE / "instance.json").exists():
                maison = {"maison": lien.as_posix(), "commun": self.principal.as_posix()}
            if maison is None or not (Path(maison["maison"]) / SUITE / "instance.json").exists():
                maison = self.jeu("0.1.3.3", {"faire": "instance_maison", "instance": Path(instance).as_posix()})[0]
                if not maison["ok"]:
                    raise RuntimeError(f"{self.nom} : {maison}")
                self.maisons[Path(instance).as_posix()] = maison
            appdata = Path(maison["maison"])
            env = {"ORBMEKA_COMMUN": maison["commun"], "ORBMEKA_INSTANCE": Path(instance).as_posix()}
        return self._conduire(version, actions, appdata, env, mort or depart is not None, comme, programmes, programme, depart)

    def suivies(self, quoi, amene=False):
        if isinstance(quoi, dict):
            return {k: self.suivies(v, amene) for k, v in quoi.items()}
        if isinstance(quoi, (list, tuple)):
            return [self.suivies(v, amene) for v in quoi]
        return self.ou_est(quoi, amene) if isinstance(quoi, str) and "OrbMeka-instances-1" in quoi else quoi

    # Le launcher de cette version : le même programme, dans le jeu principal.
    launcher = jeu

    # Ce qu'un programme doit faire, et où il répond.
    def demande(self, version, actions, comme="", depart=None, bureau=False):
        with self.un_a_un:
            self.numero += 1
            demande = self.place / f"demande-{self.numero:02d}-{version}.json"
        sortie = demande.with_name(demande.name.replace("demande", "reponse"))
        ecrire(demande, {"sortie": sortie.as_posix(), "numero": comme or (numero(version) if version == ACTUEL else ""), "actions": list(actions)} | ({"tuer_au_depart": depart} if depart else {}) | ({"bureau": True} if bureau else {}))
        return demande, sortie

    # Le vrai launcher d'une version (sur son écran, dans le jeu principal ou « dans » une instance) lance pour de vrai une autre version, qui fait ces actions, se
    # ferme, puis le launcher relit les mondes. Rend (ce qu'a vu le launcher, les réponses de la version lancée).
    # note : le nom qu'elle prend pendant la partie (« retour.json » si vide). ou : où est posé le programme. tuer : le launcher est tué en route ; None s'il l'a été.
    # gardien : son programme (OrbMeka-Bureau.exe) ; le launcher est OrbMeka Bureau, qui se ferme pendant la partie ; son gardien relit les mondes à sa place. Sinon, le bureau reste ouvert (réglage du joueur).
    def lance(self, launcher, version, *actions, dans=None, note="", comme="", programme="OrbMeka.exe", ou=None, tuer=None, gardien=None):
        poser_programme(ou or self.principal / "launcher" / numero(version), programme)
        fin = self.place / "partie-finie.txt"
        if gardien:
            fin.unlink(missing_ok=True)
            actions = ({"faire": "attendre", "signe": (self.place / "partie-ouverte.txt").as_posix(), "fin": fin.as_posix()}, *actions)
        demande, sortie = self.demande(version, actions)
        journal = demande.with_suffix(".log")
        etapes = [{"faire": "appeler", "script": "desk_options.gd", "fonction": "write", "avec": ["fermer_quand_le_jeu_s_ouvre", gardien is not None]}] if a_un_bureau(launcher) else []
        etapes += [] if dans is None else [{"faire": "ecran_entrer", "instance": Path(dans).as_posix() if dans else ""}]
        rendus = self.jeu(launcher, *etapes, {"faire": "ecran_lancer", "version": numero(version), "code": preparer(version).as_posix(),
                          "demande": demande.as_posix(), "journal": journal.as_posix(), "note": note} | ({"tuer": tuer} if tuer else {}) | ({"gardien": Path(gardien).as_posix()} if gardien else {}), comme=comme, programmes=2, mort=tuer is not None)
        if rendus is None:
            return None
        if gardien:
            # Le bureau est fermé, le jeu et le gardien tournent encore : la partie finit maintenant.
            fin.write_text("")
            if not self.verifie(rendus[-1].get("ferme") is True, f"le bureau s'est fermé pendant la partie {'' if rendus[-1].get('ferme') else rendus[-1]}".strip()):
                raise RuntimeError(f"{self.nom} : le bureau ne s'est pas fermé")
            self._attendre_gardien(rendus[-1]["programme"], sortie, journal)
        self._relire(version, journal, journal.read_text(encoding="utf-8", errors="replace") if journal.exists() else "")
        if not rendus[-1]["ok"] or not sortie.exists():
            raise RuntimeError(f"{self.nom} : {numero(version)} lancée par le launcher {comme or numero(launcher)} : {rendus[-1]}")
        return rendus[-1], lire(sortie)["resultats"][1 if gardien else 0:]

    def _attendre_gardien(self, programme, sortie, journal):
        note, debut = self.appdata / f"gardien-{programme}.json", time.time()
        fini = lambda: note.exists() and lire(note)["fini"]
        while not (fini() and sortie.exists()) and time.time() - debut < 90:
            time.sleep(0.1)
        self.verifie(fini(), f"son gardien a fini tout seul, {time.time() - debut:.0f} s après la fin de la partie")
        if note.exists() and not fini():
            # Seulement celui-là, lancé ici.
            subprocess.run(["taskkill", "/F", "/PID", str(lire(note)["gardien"])], capture_output=True)
        dit = Path(str(journal) + ".gardien")
        self._relire("bureau, son gardien", dit, dit.read_text(encoding="utf-8", errors="replace") if dit.exists() else "")

    def _relire(self, version, journal, dit):
        erreurs = [l.strip() for l in dit.splitlines() if "SCRIPT ERROR" in l or "ARRET" in l or "Parse Error" in l]
        if erreurs:
            self.echecs.append(f"ÉCHEC : erreur dans la {version} : {erreurs[0]} ({journal.name})")
        return erreurs

    def _conduire(self, version, actions, appdata, env, mort, comme, programmes, programme, depart=None):
        sur(appdata)
        sur(appdata / SUITE)
        # Jamais dans une instance : le bureau n'y entre pas. Ce qu'il lance (lance) reste un jeu : sa demande ne passe pas par ici.
        bureau = a_un_bureau(version) and not env.get("ORBMEKA_INSTANCE") and (self.bureau or any(a["faire"].startswith(AU_BUREAU) or a.get("quoi") in AU_BUREAU for a in actions))
        demande, sortie = self.demande(version, actions, comme, depart, bureau)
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
            # Son dossier courant : la boîte, puis « --path », le code de cette version. Jamais le projet.
            fait = subprocess.run(commande, env=tout, cwd=self.place, capture_output=True, timeout=120, creationflags=subprocess.CREATE_NO_WINDOW)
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


# Depuis la 0.1.3.9, le jeu n'a plus de launcher ni de page Instances : ces actions (le début de leur nom), et ces panneaux, sont ceux d'OrbMeka Bureau.
AU_BUREAU = ("ecran_entrer", "ecran_version", "ecran_jouer", "ecran_lancer", "instance", "launcher", "instances")


ESSAIS_FAITS = {}
# Ceux qui se servent du code d'une version (« actuel »), et laquelle : pas lancés avant qu'il ne soit écrit (CODE_PRET).
A_ACTIVER = {}
# Un monde copié trop profond pour Windows va directement dans mondes/ (world_folders.gd : too_deep) : pour garder les places, une boîte au nom très court.
COURTS = {}


def essai(nom, versions=None, attend="", court=""):
    def garde(fonction):
        # Deux essais du même nom : le second prendrait la place du premier, sans rien dire.
        assert nom not in ESSAIS_FAITS, nom
        ESSAIS_FAITS[nom] = (fonction, versions)
        if attend:
            A_ACTIVER[nom] = attend
        if court:
            COURTS[nom] = court
        return fonction
    return garde


def noms(liste, quoi="default"):
    return [m["nom"] for m in liste["listes"].get(quoi, {"mondes": []})["mondes"]]
