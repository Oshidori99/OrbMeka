# Partie 8 du banc (essais.py --partie 8), 0.1.3.10 (choix de l'utilisateur, 27.12) : revenir à une ancienne version d'OrbMeka Bureau, même la première, doit rester sans danger.
# À relancer avant chaque nouvelle version du bureau : chaque version déjà publiée est essayée toute seule (BUREAUX, lus dans les tags « v… » et « bureau-… »).
# - « retour » : le vrai code de l'ancien bureau, et celui du dépôt, chacun son tour sur les mêmes données : jouer, sauvegarder, jeter, remettre, « Réparer ».
# - « vrais-bureaux » : les vrais programmes, l'ancien publié et le nouveau fabriqué ici (tools/exporter_bureau.py), qui se passent la place comme chez un joueur.
#   Ils s'ouvrent sur un bureau de Windows à part, que personne ne voit : ni fenêtre à l'écran, ni souris, ni clavier pris.
# - « vrais-derniere », « vrais-ratee », « vrais-partie » (0.1.3.11, #496) : pareil, avec le réglage « La dernière utilisée » ; une version qui ne s'ouvre pas, et deux
#   doubles-clics ensemble ; puis après une partie, quand c'est le gardien qui rouvre le bureau.
# BUREAU_ESSAI et BUREAU_ESSAI_NUMERO (variables de Windows) : un autre programme que celui d'export-fait/, et son numéro, avant que celui du dépôt ne monte.
import ctypes, itertools
from ctypes import wintypes

import banc
from banc import *
from instances_0136 import *

NOMS_ICI = ["retour", "vrais-bureaux", "vrais-derniere", "vrais-ratee", "vrais-partie"]
# La première version du jeu publiée avec lui.
PREMIERE = "0.1.3.9"
FABRIQUE = Path(os.environ.get("BUREAU_ESSAI") or ESSAIS / "export-fait" / "OrbMeka-Bureau.exe")
PROGRAMME = "OrbMeka-Bureau.exe"


def _numero_du_bureau(texte):
    return re.search(r'(?m)^const VERSION := "([0-9.]+)"', texte).group(1)


ICI = os.environ.get("BUREAU_ESSAI_NUMERO") or _numero_du_bureau((DEPOT / "scripts/launcher/desk.gd").read_text(encoding="utf-8"))


_git = lambda *mots: subprocess.run(["git", "-C", str(DEPOT), *mots], capture_output=True, check=True).stdout.decode("utf-8")


def _publies():
    """{version du bureau: son code}, sans celle du dépôt. Son code : la dernière version du jeu publiée avec elle, ou « bureau-0.3 », son propre tag, si elle est sortie toute seule (bureau.yml)."""
    vus = {tag[len("bureau-"):]: tag for tag in _git("tag", "--list", "bureau-*", "--sort=v:refname").split() if re.fullmatch(r"bureau-\d+(\.\d+)+", tag)}
    for tag in _git("tag", "--list", "v*", "--sort=v:refname").split():
        if re.fullmatch(r"v\d+(\.\d+)+", tag) and not plus_vieille(tag[1:], PREMIERE):
            vus[_numero_du_bureau(_git("show", f"{tag}:scripts/launcher/desk.gd"))] = tag[1:]
    vus.pop(ICI, None)
    return vus


BUREAUX = _publies()
CODES_DES_BUREAUX = list(BUREAUX.values())
# Seulement des versions du jeu.
JEUX_DES_BUREAUX = [code for code in CODES_DES_BUREAUX if not code.startswith("bureau-")]


def _ancien_bureau(code):
    """Son numéro, et la version du jeu publiée qu'a le joueur : la sienne, ou la dernière sortie avant un bureau tout seul."""
    jeu = code
    if code.startswith("bureau-"):
        jeu = _git("describe", "--tags", "--abbrev=0", "--match", "v*", tag_de(code)).strip()[1:]
    return next(b for b, c in BUREAUX.items() if c == code), jeu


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


def poser_raccourcis(boite, mj, version):
    """Une deuxième instance, « Raccourcis », sans monde à elle : deux raccourcis de mondes (0.1.3.11, #451), un vers un monde de « Mon jeu », un vers un monde introuvable.
    Un ancien bureau ne sait pas ce que c'est. Rend son dossier, et de quoi vérifier que rien n'y a bougé."""
    with au_bureau(boite):
        la = Path(boite.fait(version, {"faire": "instance_creer", "nom": "Raccourcis", "version": mj.version})["chemin"])
    vise = mj.id("Accueil")
    place = next(k for k, v in mondes_du_disque(mj.place / "mondes").items() if v[0] == vise)
    chez = Path(mj.place).relative_to(boite.instances).as_posix()
    for nom_, note in (("Accueil", {"monde": vise, "instance": lire(mj.place / "instance.json")["creation"], "instance_nom": mj.place.name, "vient_de": chez, "place": place}),
                       ("Perdu", {"monde": "123456789", "instance": "2020-01-01T00:00:00", "instance_nom": "Disparue", "vient_de": "Disparue", "place": "Perdu"})):
        ecrire(la / "raccourcis" / f"{nom_}.raccourci.json", {"format": 1, "nom": nom_, "dossier": ""} | note)
    mis = photo(la / "raccourcis")

    def controle(quand):
        vus = {k: v for k, v in changes(mis, photo(la / "raccourcis")).items() if v}
        boite.verifie(len(mis) == 2 and not vus, f"{quand} : les 2 raccourcis, à l'octet près {vus or ''}".strip())
        en_trop = list(mondes_du_disque(la))
        boite.verifie(not en_trop, f"{quand} : aucun monde fait dans leur instance {en_trop or ''}".strip())
    controle("posés")
    return la, controle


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


@essai("retour", CODES_DES_BUREAUX, court="rb")
def retour(version, boite):
    """L'ancien bureau, le nouveau, l'ancien de nouveau, puis le nouveau : chacun se sert de tout ce que l'autre a laissé, et rien ne se perd."""
    ancien, publiee = _ancien_bureau(version)
    p, mj = un_joueur(boite, publiee)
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
    portes, raccourcis = poser_raccourcis(boite, mj, version)

    def tout_sauver(qui):
        """Son bouton « Tout sauvegarder » : un dossier dans OrbMeka Bureau 0.1, un zip « à garder » depuis la 0.2."""
        rendu = boite.launcher(qui, {"faire": "tout_sauvegarder"})[0]
        boite.verifie(rendu["ok"], f"« Tout sauvegarder » du bureau {nom(qui)} : {rendu.get('rendu') or rendu.get('erreur', '')}")
        return rendu["rendu"]

    def ouvert(qui, quand):
        """Il s'ouvre, voit « Mon jeu », et « Réparer » ne trouve rien à redire."""
        vue, liste, regard = boite.launcher(qui, {"faire": "ecran_ouvrir"}, {"faire": "instances"}, {"faire": "regarder"})
        vues = {i["chemin"]: i["mondes"] for i in liste.get("instances", [])}
        boite.verifie(vue["ok"] and vues == {mj.place.as_posix(): len(mj.mondes), portes.as_posix(): 0} and vue["choisie"] == mj.place.as_posix(), f"{quand} : le bureau {nom(qui)} s'ouvre et voit « {mj.place.name} » et ses {len(mj.mondes)} mondes {vue.get('erreur', '')} {vues if len(vues) != 1 else ''}".strip())
        # Un bureau ne regarde pas une instance passée à une version du jeu plus récente que lui : il le dit, et n'y touche pas.
        plus_jeune = plus_vieille(numero(qui), lire(mj.place / "instance.json")["version"])
        autre = [v for v in regard["vu"] if not (plus_jeune and v["id"].endswith("|version|") and not v["can"])]
        boite.verifie(regard["ok"] and not autre and not regard["touches"], f"{quand} : « Réparer » du bureau {nom(qui)}, rien à dire {autre or regard.get('touches') or ''}".strip())
        if regard["vu"] != autre:
            boite.note(f"LIMITE, {quand} : « Réparer » du bureau {nom(qui)} ne regarde pas « {mj.place.name} » : « {regard['vu'][0]['words']} {regard['vu'][0]['why']} »")

        raccourcis(f"{quand}, bureau {nom(qui)}")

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
        jete_1 = jete("Vieux jeu", publiee)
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
        # Un deuxième signe : le bureau 0.1 le trouvera, et ne sait pas ce que c'est ; à partir de la 0.2, l'ancien en fait le rapport, à côté de ceux du nouveau.
        signe = signe_d_un_plantage(mj.place, 999998)
        connait = (preparer(version) / "scripts" / "launcher" / "crash_report.gd").exists()
        if connait:
            boite.launcher(version, {"faire": "ecran_ouvrir"})
            boite.verifie(len(rapports()) == len(faits) + 1 and set(faits) <= set(rapports()) and not signe.exists(), f"le bureau {ancien} fait le rapport de ce plantage, et garde celui du {ICI} {rapports()}")
            faits = rapports()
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
        for jeu in (ACTUEL, publiee, ACTUEL):
            Nouvelle.lancee(mj, version, jeu, mj.joue("Accueil"), **dans_l_instance(mj, jeu))
            mj.controle(f"la {numero(jeu)} lancée par le bureau {ancien}", "dossiers")
        intact(boite, avant, f"après le bureau {ancien}")
        boite.verifie(rapports() == faits and signe.exists() != connait, f"le bureau {ancien} n'a touché ni aux rapports ni au signe de plantage")
        depart = tout_vu(boite)

        # 4. Le nouveau, de nouveau.
        vue = boite.launcher(ACTUEL, {"faire": "ecran_ouvrir"})[0]
        boite.verifie(vue["ok"] and len(rapports()) == len(faits) + (not connait) and not signe.exists(), f"le bureau {ICI} revenu : le plantage d'avant a son rapport {rapports()}")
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
    _numeros = itertools.count(1)

    def __enter__(self):
        self.nom = f"orbmeka-essai-{os.getpid()}-{next(self._numeros)}"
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
                # Sans titre : une fenêtre de la carte graphique, pas la sienne.
                if fermer and titre.value:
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
    """Le vrai programme publié : .godot/essais/bureaux-publies/<version>/, sorti du zip de sa Release ; ou celui que garde OrbMeka Bureau sur ce PC, seulement lu."""
    chez_le_joueur = Path(os.environ["APPDATA"]) / "Godot/app_userdata/OrbMeka-bureau/programme/versions"
    for ou in (ESSAIS / "bureaux-publies", chez_le_joueur):
        if (ou / version / PROGRAMME).exists():
            return ou / version / PROGRAMME
    raise RuntimeError(f"OrbMeka-Bureau.exe {version} n'est pas sur ce PC : OrbMeka-Bureau-{version}.zip, de sa Release, à ouvrir dans {ESSAIS / 'bureaux-publies' / version}")


class Programmes:
    """Les vrais programmes chez un joueur, dans sa boîte : l'ancien publié et le nouveau, dans Téléchargements ; de quoi les ouvrir, voir lequel tient, et les fermer."""
    def __init__(self, boite, ancien, la, sans_bouger):
        if not FABRIQUE.exists():
            raise RuntimeError("fabriquer d'abord le nouveau : py -3.13 tools/exporter_bureau.py")
        self.boite, self.ancien, self.la, self.sans_bouger = boite, ancien, la, sans_bouger
        self.dossier = racine(boite).parent / "programme"
        self.place = self.dossier / PROGRAMME
        self.telecharges, self.lus, self.permis = {}, set(), ()
        for numero_, source in ((ancien, publie(ancien)), (ICI, FABRIQUE)):
            self.telecharges[numero_] = self._copie(source, boite.place / "Telechargements" / numero_ / PROGRAMME)
        self.env = {k: v for k, v in os.environ.items() if not k.upper().startswith("ORBMEKA")}
        (boite.place / "local").mkdir(exist_ok=True)
        self.env.update({k: str(v) for k, v in {"APPDATA": boite.place, "LOCALAPPDATA": boite.place / "local", "USERPROFILE": boite.place / "Utilisateur"}.items()})

    @staticmethod
    def _copie(source, la):
        sur(la).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, la)
        return la

    def de(self, numero_):
        return self.dossier / "versions" / numero_ / PROGRAMME

    def ranger(self):
        """Comme après avoir ouvert l'ancien, puis le nouveau : chacun chez lui, le nouveau à la place fixe."""
        for numero_, source in self.telecharges.items():
            self._copie(source, self.de(numero_))
        self._copie(self.telecharges[ICI], self.place)
        ecrire(self.dossier / "place.json", {"version": ICI})

    def note(self, nom_, cle="version"):
        return lu(self.dossier / nom_).get(cle)

    def choisir(self, quand):
        """Le bouton de la page « Versions d'OrbMeka Bureau » (desk_versions.gd : choose), par le vrai code du nouveau."""
        with au_bureau(self.boite):
            choisi = self.boite.launcher(ACTUEL, appeler("desk_versions.gd", "choose", self.ancien))[0]
        self.boite.verifie(choisi.get("rendu") is True and self.note("choix.json") == self.ancien, f"{quand} : le joueur choisit le {self.ancien} {choisi.get('erreur', '')}".strip())

    def journaux(self, quand):
        for journal in sorted((self.dossier.parent / "moteur" / "logs").glob("*.log")):
            texte = long(journal).read_text(encoding="utf-8", errors="replace")
            empreinte = hashlib.md5(texte.encode()).hexdigest()
            if empreinte not in self.lus:
                self.lus.add(empreinte)
                erreurs = [l.strip() for l in texte.splitlines() if "ERROR" in l and not any(p in l for p in self.permis)]
                self.boite.verifie(not erreurs, f"{quand} : aucune erreur dans son journal {erreurs[:3] or ''}".strip())

    @contextmanager
    def tenir(self, combien=1):
        """Au plus ENSEMBLE programmes ouverts par tout le banc, et jamais quand la mémoire du PC est déjà prise."""
        with banc._entree:
            for _ in range(combien):
                banc._programmes.acquire()
        try:
            debut = time.time()
            while memoire() > MEMOIRE:
                if time.time() - debut > 60:
                    raise SystemExit(f"ARRÊT : mémoire du PC à {memoire()} %.")
                time.sleep(2)
            yield
        finally:
            for _ in range(combien):
                banc._programmes.release()

    def lancer(self, programme, *mots, moteur=()):
        return self.la.lancer(programme, [*moteur, "--", "--dossier", self.boite.place.as_posix(), *mots], self.env, programme.parent)

    def signes(self):
        """Les programmes qui tiennent le signe du bureau."""
        return [n for n in (int(signe.stem.split("-")[1]) for signe in self.dossier.glob("ouvert-*.txt")) if en_vie(n)]

    def range_(self):
        """Le dernier ouvert s'est rangé, et l'essai de l'ouvrir est confirmé (desk_versions.gd : settle)."""
        return (self.dossier / "place.json").exists() and not self.note("essai.json")

    def finis(self, a_nous, quand):
        debut = time.time()
        while any(en_vie(n) for n in a_nous) and time.time() - debut < 20:
            time.sleep(0.1)
        restes = [n for n in a_nous if en_vie(n)]
        self.boite.verifie(not restes, f"{quand} : fermé par sa croix en {time.time() - debut:.1f} s")
        for n in restes:
            arreter(self.boite, n)

    def suit(self, voulu, quand, a_nous=()):
        """La version voulue a pris la place, reste ouverte, puis sa croix la ferme. a_nous : les programmes lancés ici ; celui qui ouvre l'autre doit s'en aller."""
        a_nous, debut, numero_, chemin = set(a_nous), time.time(), 0, ""
        premiers = set(a_nous)
        attendu = {self.de(voulu).as_posix().lower(), self.telecharges[voulu].as_posix().lower()}
        while time.time() - debut < 40:
            numero_ = next(iter(self.signes()), 0)
            a_nous |= {numero_} - {0}
            chemin = en_vie(numero_) if numero_ else ""
            if chemin and (chemin in attendu or numero_ in premiers or chemin == self.place.as_posix().lower()) and self.de(voulu).exists() and self.range_() and self.la.fenetres(numero_):
                break
            time.sleep(0.2)
        # Le temps qu'il finisse de regarder les instances, qu'on voie s'il tient, et si un deuxième arrive.
        time.sleep(4)
        chemin = en_vie(numero_) if numero_ else ""
        self.boite.verifie(self.signes() == [numero_], f"{quand} : un seul OrbMeka Bureau")
        titres = self.la.fenetres(numero_, fermer=True) if chemin else []
        bon = hashlib.md5(Path(chemin).read_bytes()).hexdigest() == hashlib.md5(self.telecharges[voulu].read_bytes()).hexdigest() if chemin and chemin != "?" else False
        self.boite.verifie(bon and bool(titres), f"{quand} : c'est le {voulu} qui est ouvert, depuis {chemin[len(self.boite.place.as_posix()) + 1:] or 'rien'} {titres}")
        self.finis(a_nous, quand)
        self.journaux(quand)
        self.sans_bouger(quand)

    def ouvre(self, programme, voulu, quand, *mots):
        """Ouvert comme d'un double-clic."""
        with self.tenir():
            self.suit(voulu, quand, [self.lancer(programme, *mots)])


@essai("vrais-bureaux", CODES_DES_BUREAUX, court="rv")
def vrais_bureaux(version, boite):
    """Le vrai programme publié, le nouveau, puis une ancienne version choisie : elle revient après une partie, et la plus récente au départ suivant. Rien d'autre ne bouge."""
    ancien, publiee = _ancien_bureau(version)
    p, mj = un_joueur(boite, publiee)
    _, raccourcis = poser_raccourcis(boite, mj, version)
    avant = tout_vu(boite)

    def sans_bouger(quand):
        pareil(boite, avant, quand)
        raccourcis(quand)
    with BureauAPart() as la:
        tous = Programmes(boite, ancien, la, sans_bouger)
        place, note, ouvre = tous.place, tous.note, tous.ouvre
        ouvre(tous.telecharges[ancien], ancien, f"le {ancien} téléchargé")
        boite.verifie(note("place.json") == ancien, f"le {ancien} se range : {note('place.json')}")
        ouvre(tous.telecharges[ICI], ICI, f"le {ICI} téléchargé ensuite")
        boite.verifie(note("place.json") == ICI and tous.de(ancien).exists(), f"le {ICI} prend la place, le {ancien} reste sur le PC")
        for tour in (1, 2):
            tous.choisir(f"tour {tour}")
            ouvre(place, ancien, f"tour {tour} : une partie finie, avec une question, le {ancien} revient", "--retour")
            # À partir du 0.3, un départ sans rien dire ouvre le plus récent (#496) : une partie finie le dit donc (desk_guard.gd).
            ouvre(tous.de(ancien), ancien, f"tour {tour} : une partie finie, le {ancien} revient", *([] if ancien in ("0.1", "0.2") else ["--apres-partie"]))
            boite.verifie(note("choix.json") == ancien, f"tour {tour} : il est encore choisi")
            # Au deuxième tour, par le raccourci « Réparer OrbMeka ».
            ouvre(place, ICI, f"tour {tour} : un départ normal, la plus récente", *(["--reparer"] if tour == 2 else []))
            boite.verifie(note("choix.json") is None and note("place.json") == ICI, f"tour {tour} : l'ancien choix est oublié")
    # Après tout ça, les deux « Réparer » n'ont rien à dire, et la partie continue.
    with au_bureau(boite):
        for qui in (version, ACTUEL):
            regard = boite.launcher(qui, {"faire": "regarder"})[0]
            boite.verifie(regard["ok"] and not regard["vu"], f"« Réparer » du {ancien if qui == version else ICI} : rien à dire {regard.get('vu') or ''}".strip())
    mj.controle("après tous ces changements", "dossiers")
    mj.jeu(publiee, mj.joue("Accueil"))
    mj.controle("rejouée", "dossiers")
    p.controle("OrbMeka, à la fin")


@essai("vrais-derniere", CODES_DES_BUREAUX, court="rd")
def vrais_derniere(version, boite):
    """« La dernière utilisée » : l'ancienne choisie s'ouvre de partout, jusqu'à ce que le joueur revienne à la plus récente. L'ancienne garde ce réglage, qu'elle ne connaît pas."""
    ancien, publiee = _ancien_bureau(version)
    p, mj = un_joueur(boite, publiee)
    reglages = racine(boite).parent / "parametres" / "bureau.json"
    vue = {}
    with BureauAPart() as la:
        tous = Programmes(boite, ancien, la, lambda quand: pareil(boite, vue, quand))
        tous.ranger()
        with au_bureau(boite):
            boite.fait(ACTUEL, appeler("desk_options.gd", "write", "version_a_l_ouverture", "derniere_utilisee"))
            tous.choisir("avec « La dernière utilisée »")
            boite.fait(version, appeler("desk_options.gd", "write", "revenir_apres_le_jeu", False))
        garde = lire(reglages)
        boite.verifie(garde.get("version_a_l_ouverture") == "derniere_utilisee" and garde.get("revenir_apres_le_jeu") is False, f"le {ancien} écrit ses réglages : celui-là reste {garde}")
        vue.update(tout_vu(boite))
        for fois in (1, 2):
            tous.ouvre(tous.place, ancien, f"fois {fois} : la place fixe")
            tous.ouvre(tous.telecharges[ICI], ancien, f"fois {fois} : le {ICI} téléchargé")
        boite.verifie(tous.note("choix.json") == ancien and tous.note("place.json") == ICI, f"le {ancien} reste choisi, le {ICI} à la place fixe")
        tous.ouvre(tous.place, ICI, "la plus récente, demandée", "--plus-recente")
        boite.verifie(tous.note("choix.json") is None, "l'ancien choix est oublié")
        tous.ouvre(tous.telecharges[ICI], ICI, f"puis le {ICI}, dernier utilisé")
    mj.controle("à la fin", "dossiers")
    p.controle("OrbMeka, à la fin")


@essai("vrais-ratee", CODES_DES_BUREAUX, court="rr")
def vrais_ratee(version, boite):
    """Une version plus récente, abîmée : le nouveau s'ouvre quand même, et ne la réessaie pas à chaque fois. Puis deux doubles-clics ensemble : un seul bureau."""
    ancien, abimee = _ancien_bureau(version)[0], "99.0"
    vue = {}
    with BureauAPart() as la:
        tous = Programmes(boite, ancien, la, lambda quand: pareil(boite, vue, quand) if vue else None)
        tous.ranger()
        tous.ouvre(tous.place, ICI, f"le {ICI}")
        vue.update(tout_vu(boite))
        sur(tous.de(abimee)).parent.mkdir(parents=True)
        tous.de(abimee).write_bytes(b"abime" * 1000)
        # Windows la refuse, et Godot l'écrit dans son journal.
        tous.permis = ("Could not create child process",)
        tous.ouvre(tous.place, ICI, f"le {abimee} est abîmé, la place fixe")
        ratees = tous.note("essai.json", "ratees") or {}
        boite.verifie(list(ratees) == [abimee], f"c'est retenu : {ratees}")
        tous.permis = ()
        tous.ouvre(tous.telecharges[ICI], ICI, f"le {ICI} téléchargé, sans la réessayer")
        tous.ouvre(tous.place, ICI, "la place fixe, sans la réessayer")
        boite.verifie((tous.note("essai.json", "ratees") or {}) == ratees, "elle n'a pas été réessayée")
        sur(tous.de(abimee)).unlink()

        # Deux doubles-clics ensemble : l'un attend l'autre, puis dit qu'un bureau est déjà là.
        for quand, un, deux in (("deux fois la place fixe", tous.place, tous.place), (f"le {ancien} rangé et le {ICI} téléchargé", tous.place, tous.telecharges[ICI])):
            with tous.tenir(2):
                a_nous = {tous.lancer(un), tous.lancer(deux)}
                debut, plus = time.time(), 0
                while time.time() - debut < 40 and not (tous.signes() and tous.range_() and all(la.fenetres(n) for n in a_nous)):
                    plus = max(plus, len(tous.signes()))
                    time.sleep(0.1)
                for _ in range(40):
                    plus = max(plus, len(tous.signes()))
                    time.sleep(0.1)
                boite.verifie(plus == 1 and len(tous.signes()) == 1 and all(en_vie(n) for n in a_nous), f"{quand}, ensemble : un seul OrbMeka Bureau, l'autre le dit")
                for n in a_nous:
                    la.fenetres(n, fermer=True)
                tous.finis(a_nous, quand)
            tous.journaux(quand)
            pareil(boite, vue, quand)


@essai("vrais-partie", CODES_DES_BUREAUX, court="rp")
def vrais_partie(version, boite):
    """Une partie, bureau fermé : le vrai gardien de l'ancien rouvre l'ancien, celui du nouveau rouvre le nouveau ; puis la plus récente revient."""
    ancien, publiee = _ancien_bureau(version)
    p, mj = un_joueur(boite, publiee)
    with BureauAPart() as la:
        tous = Programmes(boite, ancien, la, lambda quand: mj.controle(quand, "dossiers"))
        tous.ranger()
        tous.choisir("avant la partie")
        for tour, (qui, programme) in enumerate(((ancien, tous.de(ancien)), (ICI, tous.place))):
            quand = f"une partie lancée du {qui}"
            signe, fin = boite.place / f"partie-ouverte-{tour}.txt", boite.place / f"partie-finie-{tour}.txt"
            rendus = []
            # Le vrai code du jeu, ouvert dans l'instance comme par le launcher ; il joue une fois le bureau fermé.
            jeu = threading.Thread(target=lambda: rendus.append(mj.jeu(publiee, {"faire": "attendre", "signe": signe.as_posix(), "fin": fin.as_posix()}, mj.joue("Accueil"))))
            jeu.start()
            try:
                debut = time.time()
                while not signe.exists() and time.time() - debut < 40:
                    time.sleep(0.1)
                joueurs = [int(f.stem.split("-")[1]) for f in (mj.place / "launcher").glob("ouverte-*.txt")]
                joueurs = [n for n in joueurs if en_vie(n)]
                if not boite.verifie(len(joueurs) == 1, f"{quand} : le jeu est ouvert {joueurs}"):
                    return
                with tous.tenir():
                    # Ce que fait le bureau en se fermant (desk_guard.gd : start).
                    gardien = tous.lancer(programme, "--gardien", str(joueurs[0]), moteur=["--headless"])
                    time.sleep(3)
                    boite.verifie(bool(en_vie(gardien)) and not tous.signes(), f"{quand} : son gardien attend, sans bureau")
                    fin.write_text("")
                    jeu.join(60)
                    tous.suit(qui, f"{quand}, finie", [gardien])
            finally:
                if not fin.exists():
                    fin.write_text("")
                jeu.join(60)
            boite.verifie(tous.note("choix.json") == (ancien if qui == ancien else None), f"{quand} : le choix {'reste' if qui == ancien else 'est toujours oublié'}")
            tous.ouvre(tous.place, ICI, f"{quand} : au départ suivant, la plus récente")
    p.controle("OrbMeka, à la fin")
