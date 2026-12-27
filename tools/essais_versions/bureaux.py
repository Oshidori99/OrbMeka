# Partie 8 du banc (essais.py --partie 8), 0.1.3.10 (choix de l'utilisateur, 27.12) : revenir à une ancienne version d'OrbMeka Bureau, même la première, doit rester sans danger.
# À relancer avant chaque nouvelle version du bureau : chaque version déjà publiée est essayée toute seule (BUREAUX, lus dans les tags).
# - « retour » : le vrai code de l'ancien bureau, et celui du dépôt, chacun son tour sur les mêmes données : jouer, sauvegarder, jeter, remettre, « Réparer ».
# - « vrais-bureaux » : les vrais programmes, l'ancien publié et le nouveau fabriqué ici (tools/exporter_bureau.py), qui se passent la place comme chez un joueur.
#   Ils s'ouvrent sur un bureau de Windows à part, que personne ne voit : ni fenêtre à l'écran, ni souris, ni clavier pris.
import ctypes
from ctypes import wintypes

from banc import *
from instances_0136 import *

NOMS_ICI = ["retour", "vrais-bureaux"]
# La première version du jeu publiée avec lui.
PREMIERE = "0.1.3.9"
FABRIQUE = ESSAIS / "export-fait" / "OrbMeka-Bureau.exe"
PROGRAMME = "OrbMeka-Bureau.exe"


def _numero_du_bureau(texte):
    return re.search(r'(?m)^const VERSION := "([0-9.]+)"', texte).group(1)


ICI = _numero_du_bureau((DEPOT / "scripts/launcher/desk.gd").read_text(encoding="utf-8"))


def _publies():
    """{version du bureau: la dernière version du jeu publiée avec elle}, sans celle du dépôt."""
    git = lambda *mots: subprocess.run(["git", "-C", str(DEPOT), *mots], capture_output=True, check=True).stdout.decode("utf-8")
    vus = {}
    for tag in git("tag", "--list", "v*", "--sort=v:refname").split():
        if re.fullmatch(r"v\d+(\.\d+)+", tag) and not plus_vieille(tag[1:], PREMIERE):
            vus[_numero_du_bureau(git("show", f"{tag}:scripts/launcher/desk.gd"))] = tag[1:]
    vus.pop(ICI, None)
    return vus


BUREAUX = _publies()
JEUX_DES_BUREAUX = list(BUREAUX.values())


@contextmanager
def au_bureau(boite):
    """Ce qui s'ouvre tout seul est OrbMeka Bureau, dans la version demandée ; ce qu'il lance reste un jeu."""
    boite.bureau = True
    try:
        yield
    finally:
        boite.bureau = False


def un_joueur(boite, version):
    """« Mon jeu », faite et jouée par la vraie version du jeu publiée avec cet ancien bureau."""
    p = anciens_mondes(boite, "0.1.3.5")
    *_, faite = ouvrir(boite, repondre(TOUT), version=version)
    boite.verifie(faite["ok"], f"la vraie {version} copie tous les mondes {faite.get('erreur', '')}".strip())
    mj = MonJeu(p, f"faite par la {version}")
    mj.version = version
    vivre(mj, version, False)
    mj.jeu(version, {"faire": "copier", "monde": "Accueil"}, {"faire": "copier", "monde": "Vieux jeu"})
    mj.controle(f"jouée en {version}", "dossiers")
    sur(boite.place / "Utilisateur").mkdir(exist_ok=True)
    return p, mj


# Ce qu'un bureau a le droit de toucher en s'ouvrant : ses propres notes, jamais un monde, une instance, un réglage, la Poubelle ni une sauvegarde.
def a_lui(chemin):
    return chemin.startswith(("OrbMeka/logs", "OrbMeka/launcher/", "OrbMeka-bureau/moteur/", "OrbMeka-bureau/programme/", "OrbMeka-bureau/applications/launcher/")) or "/launcher/ouverte-" in chemin \
        or chemin in ("OrbMeka-bureau/LISEZ-MOI.txt", "OrbMeka-bureau/instances/derniere-instance-ouverte.json")


def tout_vu(boite):
    """Chaque fichier d'OrbMeka. La Poubelle compte la taille de ce qu'elle contient quand on l'ouvre, et la note : cette ligne-là ne compte pas."""
    vue = photo(boite.principal.parent)
    for chemin in vue:
        if chemin.endswith("/.poubelle.json"):
            # Récrite par Godot, 1 devient 1.0 : le même nombre.
            vue[chemin] = {k: v for k, v in lu(boite.principal.parent / chemin).items() if k != "taille"}
    return vue


def pareil(boite, avant, quand):
    """Tout le reste, à l'octet près."""
    vus = {quoi: [f for f in liste if not a_lui(f)] for quoi, liste in changes(avant, tout_vu(boite)).items()}
    return boite.verifie(not any(vus.values()), f"{quand} : {len(avant)} fichiers, rien n'a bougé {({k: v[:4] for k, v in vus.items() if v}) or ''}".strip())


# --- 1. Le vrai code de chacun ---

def signe_d_un_plantage(place, numero_):
    """Ce que laisse un jeu arrêté d'un coup, comme crash_sign.gd l'écrit : son programme n'est plus là."""
    debut = int(time.time()) - 600
    lignes = [{"partie": f"{numero_}-{debut}", "programme": numero_, "debut": debut, "version": NOUVELLE}, {"ouvert": "un monde", "monde": "Accueil", "enregistre": debut + 300, "vu": debut + 320}]
    fichier = sur(place / "launcher" / f"partie-{numero_}.txt")
    fichier.write_text("\n".join(json.dumps(l, ensure_ascii=False) for l in lignes), encoding="utf-8")
    vieux = time.time() - 280
    os.utime(fichier, (vieux, vieux))
    return fichier


@essai("retour", JEUX_DES_BUREAUX, court="rb")
def retour(version, boite):
    """L'ancien bureau, le nouveau, l'ancien de nouveau, puis le nouveau : chacun se sert de tout ce que l'autre a laissé, et rien ne se perd."""
    ancien = next(b for b, j in BUREAUX.items() if j == version)
    p, mj = un_joueur(boite, version)
    avant = coffre(boite)
    cles = garder_des_cles(boite, mj.place)
    chez_lui = racine(boite).parent
    reglages = lambda: lire(chez_lui / "parametres" / "bureau.json")
    zips = lambda: sorted(f.name for f in (boite.place / "Utilisateur" / "Sauvegardes OrbMeka").glob("*"))
    jetes = lambda qui: sorted(l["name"] for l in boite.launcher(qui, appeler("trash_bin.gd", "items"))[0]["rendu"])

    def rend(qui, *actions):
        """Chaque action, et ce qu'elle rend ; une qui rate est un échec."""
        rendus = boite.launcher(qui, *actions)
        for action, rendu in zip(actions, rendus):
            if not rendu["ok"]:
                boite.verifie(False, f"bureau {nom(qui)} : {action.get('fonction', action['faire'])} {rendu.get('erreur', '')}")
        return [r.get("rendu", r) for r in rendus]

    nom = lambda qui: ICI if qui == ACTUEL else ancien

    def tout_sauver(qui):
        """Son bouton « Tout sauvegarder » : un dossier dans OrbMeka Bureau 0.1, un zip « à garder » depuis la 0.2."""
        rendu = boite.launcher(qui, {"faire": "tout_sauvegarder"})[0]
        boite.verifie(rendu["ok"], f"« Tout sauvegarder » du bureau {nom(qui)} : {rendu.get('rendu') or rendu.get('erreur', '')}")
        return rendu["rendu"]

    def ouvert(qui, quand):
        """Il s'ouvre, voit « Mon jeu », et « Réparer » ne trouve rien à redire."""
        vue, liste, regard = boite.launcher(qui, {"faire": "ecran_ouvrir"}, {"faire": "instances"}, {"faire": "regarder"})
        vues = {i["chemin"]: i["mondes"] for i in liste.get("instances", [])}
        boite.verifie(vue["ok"] and vues == {mj.place.as_posix(): len(mj.mondes)} and vue["choisie"] == mj.place.as_posix(), f"{quand} : le bureau {nom(qui)} s'ouvre et voit « {mj.place.name} » et ses {len(mj.mondes)} mondes {vue.get('erreur', '')} {vues if len(vues) != 1 else ''}".strip())
        # Un bureau ne regarde pas une instance passée à une version du jeu plus récente que lui : il le dit, et n'y touche pas.
        plus_jeune = plus_vieille(numero(qui), lire(mj.place / "instance.json")["version"])
        autre = [v for v in regard["vu"] if not (plus_jeune and v["id"].endswith("|version|") and not v["can"])]
        boite.verifie(regard["ok"] and not autre and not regard["touches"], f"{quand} : « Réparer » du bureau {nom(qui)}, rien à dire {autre or regard.get('touches') or ''}".strip())
        if regard["vu"] != autre:
            boite.note(f"LIMITE, {quand} : « Réparer » du bureau {nom(qui)} ne regarde pas « {mj.place.name} » : « {regard['vu'][0]['words']} {regard['vu'][0]['why']} »")

    def jete(monde, qui_joue):
        """Un monde à la Poubelle, avec ses copies ; rend de quoi vérifier son retour."""
        ident = mj.id(monde)
        rendu = boite.jeu(qui_joue, {"faire": "jeter", "monde": ident}, instance=mj.place)[0]
        boite.verifie(rendu["ok"], f"« {monde} » à la Poubelle {rendu.get('erreur', '')}".strip())
        copies = Counter({k: v for k, v in mj.copies.items() if k[0] == ident})
        mj.copies -= copies
        return ident, mj.mondes.pop(ident), copies

    def remis(qui, jete_, monde):
        ligne = next(l for l in rend(qui, appeler("trash_bin.gd", "items"))[0] if l["name"] == monde)
        rend(qui, appeler("trash_bin.gd", "restore", ligne["id"], lire_aussi=["needs_place"]))
        ident, parti, copies = jete_
        mj.mondes[ident] = parti
        mj.copies += copies
        mj.controle(f"« {monde} », remis par le bureau {nom(qui)}", "dossiers")

    with au_bureau(boite):
        # 1. L'ancien, comme chez un joueur : ses réglages, son endroit pour les zips, une sauvegarde dans un dossier, un monde jeté.
        ouvert(version, "au début")
        endroit = (boite.place / "Utilisateur").as_posix()
        rend(version, appeler("desk_options.gd", "write", "revenir_apres_le_jeu", False), appeler("zip_backup.gd", "set_place", endroit), appeler("zip_backup.gd", "set_kept", 2), appeler("zip_backup.gd", "make"))
        sauve_1 = tout_sauver(version)
        jete_1 = jete("Vieux jeu", version)
        depart = tout_vu(boite)

        # 2. Le nouveau s'ouvre dessus, puis se sert de ce qui est nouveau.
        ouvert(ACTUEL, "après l'ancien")
        pareil(boite, depart, f"le bureau {ICI} ouvert sur les données du {ancien}")
        boite.verifie(jetes(ACTUEL) == ["Vieux jeu"], f"le bureau {ICI} voit la Poubelle du {ancien}")
        boite.verifie(rend(ACTUEL, appeler("zip_backup.gd", "kept"))[0] == 2 and reglages().get("revenir_apres_le_jeu") is False, f"le bureau {ICI} garde les réglages du {ancien}")
        rend(ACTUEL, appeler("desk_options.gd", "write", "volume_des_boutons", 35))
        gardees = rend(ACTUEL, appeler("zip_backup.gd", "asked_for"))[0]
        boite.verifie(Path(sauve_1).as_posix() in [Path(g["path"]).as_posix() for g in gardees], f"le bureau {ICI} retrouve la sauvegarde faite par « Tout sauvegarder » du {ancien} : {Path(sauve_1).name}")
        demande = Path(tout_sauver(ACTUEL)).name
        # La nouvelle version du jeu, lancée par le nouveau bureau ; puis une partie arrêtée d'un coup.
        Nouvelle.lancee(mj, ACTUEL, ACTUEL, {"faire": "ecran_ouvrir"}, mj.joue("Accueil") | {"si_ouvert": True}, **dans_l_instance(mj, ACTUEL))
        mj.controle(f"la {NOUVELLE} lancée par le bureau {ICI}", "dossiers")
        signe_d_un_plantage(mj.place, 999999)
        boite.launcher(ACTUEL, {"faire": "ecran_ouvrir"})
        rapports = lambda: sorted(f.name for f in (chez_lui / "applications" / "rapport-de-plantage").glob("*"))
        faits = rapports()
        boite.verifie(any(f.startswith("rapport-") for f in faits), f"le bureau {ICI} fait un rapport de plantage : {faits}")
        libre = next(m.nom for m in mj.mondes.values() if m.nom not in ("Accueil", "Coffre", "Vieux jeu") and not m.nom.startswith("Né en"))
        jete_2 = jete(libre, ACTUEL)
        # Un deuxième signe : l'ancien bureau le trouvera, et ne sait pas ce que c'est.
        signe = signe_d_un_plantage(mj.place, 999998)
        depart = tout_vu(boite)

        # 3. Retour à l'ancien, celui que le joueur vient de choisir.
        for fois in (1, 2):
            ouvert(version, f"retour au {ancien}, fois {fois}")
            pareil(boite, depart, f"le bureau {ancien} ouvert sur les données du {ICI}, fois {fois}")
        boite.verifie(jetes(version) == sorted([libre, "Vieux jeu"]), f"le bureau {ancien} voit toute la Poubelle {jetes(version)}")
        cles(mj.place, f"retour au {ancien}")
        rend(version, appeler("desk_options.gd", "write", "revenir_apres_le_jeu", True))
        boite.verifie(reglages().get("volume_des_boutons") == 35, f"le bureau {ancien} écrit ses réglages : ceux qu'il ne connaît pas restent {reglages()}")
        # Ses zips automatiques : il n'en garde que deux, et n'efface jamais celui que le joueur a demandé au nouveau.
        for _ in range(2):
            fait = rend(version, appeler("zip_backup.gd", "make"))[0]
            boite.verifie(str(fait).endswith(".zip"), f"le bureau {ancien} fait un zip {fait or ''}".strip())
        seuls = [n for n in zips() if "à garder" not in n]
        boite.verifie(demande in zips() and len(seuls) == 2, f"le bureau {ancien} ne garde que ses 2 derniers zips, et laisse celui de « Tout sauvegarder » : {zips()}")
        # Il remet le monde jeté par le nouveau, et lance l'une puis l'autre version du jeu dans la même instance.
        remis(version, jete_2, libre)
        for jeu in (ACTUEL, version, ACTUEL):
            Nouvelle.lancee(mj, version, jeu, mj.joue("Accueil"), **dans_l_instance(mj, jeu))
            mj.controle(f"la {numero(jeu)} lancée par le bureau {ancien}", "dossiers")
        intact(boite, avant, f"après le bureau {ancien}")
        boite.verifie(rapports() == faits and signe.exists(), f"le bureau {ancien} n'a touché ni aux rapports ni au signe de plantage")
        depart = tout_vu(boite)

        # 4. Le nouveau, de nouveau.
        vue = boite.launcher(ACTUEL, {"faire": "ecran_ouvrir"})[0]
        boite.verifie(vue["ok"] and len(rapports()) == len(faits) + 1 and not signe.exists(), f"le bureau {ICI} revenu : le plantage d'avant a son rapport {rapports()}")
        ouvert(ACTUEL, f"de retour au {ICI}")
        boite.verifie(reglages().get("volume_des_boutons") == 35 and reglages().get("revenir_apres_le_jeu") is True, f"les réglages des deux sont là {reglages()}")
        boite.verifie(demande in zips(), "le zip de « Tout sauvegarder » est toujours là")
        remis(ACTUEL, jete_1, "Vieux jeu")
        Nouvelle.lancee(mj, ACTUEL, ACTUEL, {"faire": "ecran_ouvrir"}, mj.joue("Accueil") | {"si_ouvert": True}, **dans_l_instance(mj, ACTUEL))
        mj.controle("à la fin", "dossiers")
    cles(mj.place, "à la fin")
    intact(boite, avant, "à la fin")
    p.controle("OrbMeka, à la fin")


# --- 2. Les vrais programmes, sur un bureau de Windows à part ---

_user, _noyau = ctypes.WinDLL("user32", use_last_error=True), ctypes.WinDLL("kernel32", use_last_error=True)
_user.CreateDesktopW.restype = _user.OpenDesktopW.restype = _noyau.OpenProcess.restype = wintypes.HANDLE
_user.CreateDesktopW.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR, ctypes.c_void_p, wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p]
_user.SetThreadDesktop.argtypes = _user.CloseDesktop.argtypes = _noyau.CloseHandle.argtypes = [wintypes.HANDLE]
_CHAQUE = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
_user.EnumDesktopWindows.argtypes = [wintypes.HANDLE, _CHAQUE, wintypes.LPARAM]
_user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
_user.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
_user.IsWindowVisible.argtypes = [wintypes.HWND]
_user.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
_noyau.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
_noyau.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
_noyau.TerminateProcess.argtypes = [wintypes.HANDLE, wintypes.UINT]
_noyau.QueryFullProcessImageNameW.argtypes = [wintypes.HANDLE, wintypes.DWORD, wintypes.LPWSTR, ctypes.POINTER(wintypes.DWORD)]


class _Depart(ctypes.Structure):
    _fields_ = [("cb", wintypes.DWORD), ("reserve", wintypes.LPWSTR), ("bureau", wintypes.LPWSTR), ("titre", wintypes.LPWSTR)] + [(f"n{i}", wintypes.DWORD) for i in range(8)] \
        + [("montre", wintypes.WORD), ("taille2", wintypes.WORD), ("reserve2", ctypes.c_void_p), ("entree", wintypes.HANDLE), ("sortie", wintypes.HANDLE), ("erreur", wintypes.HANDLE)]


class _Lance(ctypes.Structure):
    _fields_ = [("programme", wintypes.HANDLE), ("fil", wintypes.HANDLE), ("numero", wintypes.DWORD), ("numero_fil", wintypes.DWORD)]


class BureauAPart:
    """Ce qui s'y ouvre, et ce que ces programmes ouvrent à leur tour, n'est jamais à l'écran du joueur."""
    def __enter__(self):
        self.nom = f"orbmeka-essai-{os.getpid()}"
        self.ici = _user.CreateDesktopW(self.nom, None, None, 0, 0x10000000, None)
        if not self.ici:
            raise RuntimeError(f"Windows ne donne pas de bureau à part ({ctypes.get_last_error()})")
        return self

    def __exit__(self, *_):
        _user.CloseDesktop(self.ici)

    def lancer(self, programme, mots, env, dans):
        depart, lance = _Depart(), _Lance()
        depart.cb, depart.bureau = ctypes.sizeof(depart), self.nom
        tout = "".join(f"{k}={v}\0" for k, v in sorted(env.items(), key=lambda each: each[0].upper())) + "\0"
        ligne = ctypes.create_unicode_buffer(subprocess.list2cmdline([str(programme), *mots]))
        if not _noyau.CreateProcessW(str(programme), ligne, None, None, False, 0x400, ctypes.create_unicode_buffer(tout, len(tout)), str(dans), ctypes.byref(depart), ctypes.byref(lance)):
            raise RuntimeError(f"{programme} ne se lance pas ({ctypes.get_last_error()})")
        _noyau.CloseHandle(lance.programme)
        _noyau.CloseHandle(lance.fil)
        return lance.numero

    def fenetres(self, numero_, fermer=False):
        """Les titres de ses fenêtres visibles ; fermer : leur croix. Dans un fil à part : Windows ne laisse parler qu'aux fenêtres de son propre bureau."""
        vues = []

        def chaque(fenetre, _):
            a_qui = wintypes.DWORD()
            _user.GetWindowThreadProcessId(fenetre, ctypes.byref(a_qui))
            if a_qui.value == numero_ and _user.IsWindowVisible(fenetre):
                titre = ctypes.create_unicode_buffer(200)
                _user.GetWindowTextW(fenetre, titre, 200)
                vues.append(titre.value)
                if fermer:
                    _user.PostMessageW(fenetre, 0x10, 0, 0)
            return True

        def la():
            if _user.SetThreadDesktop(self.ici):
                _user.EnumDesktopWindows(self.ici, _CHAQUE(chaque), 0)
        fil = threading.Thread(target=la)
        fil.start()
        fil.join()
        return vues


def en_vie(numero_):
    """L'adresse de ce programme, en minuscules ; "" : il est fini."""
    tenu = _noyau.OpenProcess(0x101000, False, numero_)
    if not tenu:
        return ""
    try:
        if _noyau.WaitForSingleObject(tenu, 0) == 0:
            return ""
        texte, long_ = ctypes.create_unicode_buffer(1000), wintypes.DWORD(1000)
        return texte.value.replace("\\", "/").lower() if _noyau.QueryFullProcessImageNameW(tenu, 0, texte, ctypes.byref(long_)) else "?"
    finally:
        _noyau.CloseHandle(tenu)


def arreter(boite, numero_):
    """Seulement un programme de cette boîte."""
    if en_vie(numero_).startswith(boite.place.as_posix().lower() + "/"):
        tenu = _noyau.OpenProcess(0x1, False, numero_)
        _noyau.TerminateProcess(tenu, 1)
        _noyau.CloseHandle(tenu)


def publie(version):
    """Le vrai programme publié : celui que garde OrbMeka Bureau sur ce PC, seulement lu ; ou .godot/essais/bureaux-publies/<version>/, sorti du zip de sa Release."""
    chez_le_joueur = Path(os.environ["APPDATA"]) / "Godot/app_userdata/OrbMeka-bureau/programme/versions"
    for ou in (chez_le_joueur, ESSAIS / "bureaux-publies"):
        if (ou / version / PROGRAMME).exists():
            return ou / version / PROGRAMME
    raise RuntimeError(f"OrbMeka-Bureau.exe {version} n'est pas sur ce PC : OrbMeka-Bureau-{version}.zip, de sa Release, à ouvrir dans {ESSAIS / 'bureaux-publies' / version}")


@essai("vrais-bureaux", JEUX_DES_BUREAUX, court="rv")
def vrais_bureaux(version, boite):
    """Le vrai programme publié, le nouveau, puis « revenir à cette version », rouvrir, et « la plus récente » : le bon s'ouvre, tient, se ferme, et rien d'autre ne bouge."""
    ancien = next(b for b, j in BUREAUX.items() if j == version)
    if not FABRIQUE.exists():
        raise RuntimeError("fabriquer d'abord le nouveau : py -3.13 tools/exporter_bureau.py")
    p, mj = un_joueur(boite, version)
    chez_lui = racine(boite).parent
    programmes = chez_lui / "programme"
    telecharges = {}
    for numero_, source in ((ancien, publie(ancien)), (ICI, FABRIQUE)):
        telecharges[numero_] = sur(boite.place / "Telechargements" / numero_ / PROGRAMME)
        telecharges[numero_].parent.mkdir(parents=True)
        shutil.copyfile(source, telecharges[numero_])
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("ORBMEKA")}
    ailleurs = {"APPDATA": boite.place, "LOCALAPPDATA": boite.place / "local", "USERPROFILE": boite.place / "Utilisateur"}
    (boite.place / "local").mkdir(exist_ok=True)
    env.update({k: str(v) for k, v in ailleurs.items()})
    avant = tout_vu(boite)
    lus = set()

    def journaux(quand):
        for journal in sorted((chez_lui / "moteur" / "logs").glob("*.log")):
            texte = long(journal).read_text(encoding="utf-8", errors="replace")
            empreinte = hashlib.md5(texte.encode()).hexdigest()
            if empreinte not in lus:
                lus.add(empreinte)
                erreurs = [l.strip() for l in texte.splitlines() if "ERROR" in l]
                boite.verifie(not erreurs, f"{quand} : aucune erreur dans son journal {erreurs[:3] or ''}".strip())

    def ouvre(la, programme, voulu, quand, *mots):
        """Ouvert comme d'un double-clic ; la version voulue prend la place, reste ouverte, puis sa croix la ferme."""
        premier = la.lancer(programme, ["--", "--dossier", boite.place.as_posix(), *mots], env, programme.parent)
        a_nous, debut, numero_, chemin = {premier}, time.time(), 0, ""
        attendu = {(programmes / "versions" / voulu / PROGRAMME).as_posix().lower(), telecharges[voulu].as_posix().lower()}
        while time.time() - debut < 40:
            for signe in programmes.glob("ouvert-*.txt"):
                numero_ = int(signe.stem.split("-")[1])
                a_nous.add(numero_)
            chemin = en_vie(numero_) if numero_ else ""
            # Rangée, et l'essai de l'ouvrir confirmé (desk_versions.gd : settle).
            if chemin and (chemin in attendu or numero_ == premier) and (programmes / "versions" / voulu / PROGRAMME).exists() and (programmes / "place.json").exists() and not (programmes / "essai.json").exists() and la.fenetres(numero_):
                break
            time.sleep(0.2)
        # Le temps qu'il finisse de regarder les instances, et qu'on voie s'il tient.
        time.sleep(4)
        chemin = en_vie(numero_) if numero_ else ""
        titres = la.fenetres(numero_, fermer=True) if chemin else []
        bon = hashlib.md5(Path(chemin).read_bytes()).hexdigest() == hashlib.md5(telecharges[voulu].read_bytes()).hexdigest() if chemin and chemin != "?" else False
        boite.verifie(bon and bool(titres), f"{quand} : c'est le {voulu} qui est ouvert, depuis {chemin[len(boite.place.as_posix()) + 1:] or 'rien'} {titres}")
        attendre_fin = time.time()
        while any(en_vie(n) for n in a_nous) and time.time() - attendre_fin < 20:
            time.sleep(0.1)
        restes = [n for n in a_nous if en_vie(n)]
        boite.verifie(not restes, f"{quand} : fermé par sa croix en {time.time() - attendre_fin:.1f} s")
        for n in restes:
            arreter(boite, n)
        journaux(quand)
        pareil(boite, avant, quand)

    place = programmes / PROGRAMME
    note = lambda nom_: lu(programmes / nom_).get("version")
    with BureauAPart() as la:
        ouvre(la, telecharges[ancien], ancien, f"le {ancien} téléchargé")
        boite.verifie(note("place.json") == ancien, f"le {ancien} se range : {note('place.json')}")
        ouvre(la, telecharges[ICI], ICI, f"le {ICI} téléchargé ensuite")
        boite.verifie(note("place.json") == ICI and (programmes / "versions" / ancien / PROGRAMME).exists(), f"le {ICI} prend la place, le {ancien} reste sur le PC")
        for tour in (1, 2):
            # Le bouton de la page « Versions d'OrbMeka Bureau » (desk_versions.gd : choose), par le vrai code du nouveau.
            with au_bureau(boite):
                choisi = boite.launcher(ACTUEL, appeler("desk_versions.gd", "choose", ancien))[0]
            boite.verifie(choisi.get("rendu") is True and note("choix.json") == ancien, f"tour {tour} : le joueur choisit le {ancien} {choisi.get('erreur', '')}".strip())
            ouvre(la, place, ancien, f"tour {tour} : revenu au {ancien}")
            ouvre(la, place, ancien, f"tour {tour} : le {ancien}, rouvert")
            ouvre(la, place, ICI, f"tour {tour} : la plus récente", "--plus-recente")
            boite.verifie(note("choix.json") is None and note("place.json") == ICI, f"tour {tour} : le {ICI} est de nouveau celui du raccourci")
            ouvre(la, place, ICI, f"tour {tour} : le {ICI}, rouvert")
    # Après tout ça, les deux « Réparer » n'ont rien à dire, et la partie continue.
    with au_bureau(boite):
        for qui in (version, ACTUEL):
            regard = boite.launcher(qui, {"faire": "regarder"})[0]
            boite.verifie(regard["ok"] and not regard["vu"], f"« Réparer » du {ancien if qui == version else ICI} : rien à dire {regard.get('vu') or ''}".strip())
    mj.controle("après tous ces changements", "dossiers")
    mj.jeu(version, mj.joue("Accueil"))
    mj.controle("rejouée", "dossiers")
    p.controle("OrbMeka, à la fin")
