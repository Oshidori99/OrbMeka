# Partie 7 du banc (essais.py --partie 7), 0.1.3.9 (#237) : OrbMeka Bureau, un programme à part, sur un PC où de vraies versions publiées jouent encore. Il range et lance
# sans jamais entrer dans une instance ; elles ne se plaignent pas de ses dossiers, n'y touchent pas, et retrouvent chaque monde.
from contextlib import contextmanager
from banc import *
from instances_0136 import *
from instances_0137 import PUBLIEES

NOMS_ICI = ["bureau"]
PUBLIEES_ICI = PUBLIEES


@contextmanager
def le_bureau(boite):
    """Le code du dépôt se croit OrbMeka Bureau (desk.gd : forced) ; ce qu'il lance reste un jeu."""
    boite.bureau = True
    try:
        yield
    finally:
        boite.bureau = False


def encore_ouverts(boite):
    """Les programmes lancés depuis cette boîte, et toujours là."""
    dit = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", "Get-Process *orbmeka* | ForEach-Object { $_.Path }"], capture_output=True).stdout.decode("utf-8", "replace")
    return [l for l in dit.splitlines() if l.lower().replace("\\", "/").startswith(boite.place.as_posix().lower() + "/")]


def attendre(vrai, secondes):
    fin = time.time() + secondes
    while not vrai() and time.time() < fin:
        time.sleep(0.1)


@essai("bureau", PUBLIEES_ICI, attend="0.1.3.9", court="b")
def bureau(version, boite):
    """« Mon jeu » d'une vraie version publiée ; OrbMeka Bureau y lance cette version, copie, renomme, sauvegarde ; elle revient seule ; puis la nouvelle version du jeu."""
    p = anciens_mondes(boite, "0.1.3.5")
    *_, faite = ouvrir(boite, repondre(TOUT), version=version)
    boite.verifie(faite["ok"], f"la vraie {version} copie tous les mondes {faite.get('erreur', '')}".strip())
    mj = MonJeu(p, f"faite par la {version}")
    mj.version = version
    vivre(mj, version, False)
    mj.controle(f"jouée en {version}", "dossiers")
    cles = garder_des_cles(boite, mj.place)
    avant = coffre(boite)

    # Ce que laisse OrbMeka Bureau : lui-même, une autre de ses versions, ses notes et ses journaux.
    chez_lui = racine(boite).parent
    for ou in ("programme", "programme/versions/0.1", "programme/versions/0.2"):
        poser_programme(chez_lui / ou, "OrbMeka-Bureau.exe")
    ecrire(chez_lui / "programme" / "choix.json", {"version": "0.1"})
    ecrire(chez_lui / "programme" / "place.json", {"version": "0.2"})
    ecrire(chez_lui / "moteur" / "logs" / "essai.json", {})
    dossiers = lambda: {k: v for k, v in photo(chez_lui).items() if k.startswith(("programme/", "moteur/"))}
    laisse = dossiers()

    # Il s'ouvre, regarde, écrit ses réglages, sauvegarde tout : il n'est jamais dans l'instance.
    sur(boite.place / "Utilisateur").mkdir(exist_ok=True)
    with le_bureau(boite):
        vue, reglage, regard, zip_ = boite.launcher(ACTUEL, {"faire": "ecran_ouvrir"}, appeler("desk_options.gd", "write", "revenir_apres_le_jeu", False), {"faire": "regarder"},
                                                    appeler("zip_backup.gd", "set_place", (boite.place / "Utilisateur").as_posix()))
        boite.verifie(vue["ok"] and vue["ici"] == "" and vue["choisie"] == mj.place.as_posix(), f"le bureau voit « Mon jeu » sans y entrer {vue.get('ici')} {vue.get('erreur', '')}".strip())
        boite.verifie(reglage.get("rendu") is True and lire(chez_lui / "parametres" / "bureau.json").get("revenir_apres_le_jeu") is False, "il garde son réglage")
        boite.verifie(regard["ok"] and not regard["vu"] and not regard["touches"], f"« Réparer » du bureau : rien à dire {regard.get('vu') or regard.get('touches') or ''}".strip())
        boite.verifie(zip_.get("rendu") == "", f"l'endroit des zips est retenu {zip_.get('rendu') or zip_.get('erreur', '')}".strip())
        boite.verifie(lire(mj.place / "instance.json")["version"] == version, "il ne change pas sa version du jeu tout seul")
        # Il lance la vraie version publiée dans « Mon jeu », et lit son retour.
        Nouvelle.lancee(mj, ACTUEL, version, mj.joue("Accueil"), **dans_l_instance(mj, version))
        mj.controle(f"la {version} lancée par le bureau", "dossiers")
        # Réglages du départ : il se ferme pendant la partie, et son gardien, un vrai programme, relit les mondes ; puis il rouvre le bureau, si le joueur le veut.
        rouvert = boite.place / "bureau-rouvert.json"
        for revient in (False, True):
            quand = f"la {version} lancée, bureau fermé{', qui revient' if revient else ''}"
            boite.fait(ACTUEL, appeler("desk_options.gd", "write", "revenir_apres_le_jeu", revient))
            rendu, (_, regard, sauve) = Nouvelle.lancee(mj, ACTUEL, version, mj.joue("Accueil"), {"faire": "regarder"}, appeler("backup.gd", "make"), gardien=chez_lui / "programme" / "OrbMeka-Bureau.exe", **dans_l_instance(mj, version))
            # Ces versions-là prennent tout programme nommé « orbmeka » pour un jeu ouvert : pendant la partie, elles ne réparent pas le dossier OrbMeka. Elles ne se corrigent plus.
            fenetre = [v for v in regard["vu"] if v["id"] == "|open|"]
            boite.verifie(regard["vu"] == fenetre and not regard["touches"], f"{quand} : « Réparer » de la {version}, gardien ouvert : rien d'autre à dire {[v for v in regard['vu'] if v not in fenetre] or ''}".strip())
            if fenetre:
                boite.note(f"LIMITE, {quand} : « Réparer » de la {version} prend le gardien pour un jeu ouvert : « {fenetre[0]['where']} : {fenetre[0]['words']} {fenetre[0]['why']} »")
            boite.verifie(sauve["ok"] and bool(sauve.get("rendu")), f"{quand} : « Tout sauvegarder » de la {version}, gardien ouvert {sauve.get('erreur', '')}".strip())
            boite.verifie(rendu["notes"] == ["retour-en-cours.json"], f"{quand} : la note de la partie {rendu['notes']}")
            mj.controle(quand, "dossiers")
            restes = [n for n in ("retour.json", "retour-en-cours.json", "partie-en-cours.json") if (mj.place / "launcher" / n).exists()]
            boite.verifie(not restes, f"{quand} : la note du retour est relue {restes or ''}".strip())
            # Sans question à poser : seulement de quoi rester dans cette version du bureau (#496).
            attendre(lambda: rouvert.exists(), 15 if revient else 3)
            boite.verifie(rouvert.exists() == revient and (not revient or lire(rouvert)["mots"] == ["--apres-partie"]), f"{quand} : le bureau {'se rouvre, sans question' if revient else 'ne se rouvre pas'} {lire(rouvert) if rouvert.exists() else ''}".strip())
        rendu = boite.fait(ACTUEL, {"faire": "instance_ranger", "instance": mj.place.as_posix(), "nom": "Mon jeu à moi", "dans": ""})
        mj.place = Path(rendu["chemin"])
    mj.controle("renommée par le bureau", "dossiers")
    cles(mj.place, "après le bureau")
    intact(boite, avant, "après le bureau")

    # La vraie version publiée, d'un double-clic : ses mondes sont là, et ce qu'elle ne connaît pas ne la gêne pas.
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, cliquer("play"), partie, version=version)
    dedans(boite, vues[0], mj.place, f"la {version}, ensuite")
    mj.suivre(version, [partie], vues[-1:])
    mj.controle(f"la {version} revenue seule", "dossiers")
    regard = boite.launcher(version, {"faire": "regarder"})[0]
    boite.verifie(regard["ok"] and not regard["vu"], f"« Réparer » de la {version} : rien à dire {regard.get('vu') or ''}".strip())
    sauve = boite.launcher(version, appeler("backup.gd", "make"))[0]
    boite.verifie(sauve["ok"] and bool(sauve.get("rendu")), f"« Tout sauvegarder » de la {version} marche avec le bureau sur le PC {sauve.get('erreur', '')}".strip())
    boite.verifie(dossiers() == laisse, f"elle n'a pas touché aux dossiers du bureau {({k: v[:3] for k, v in changes(laisse, dossiers()).items() if v}) or ''}".strip())

    # La nouvelle version du jeu, d'un double-clic, puis lancée par le bureau.
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, partie)
    mj.place, mj.version = seule_marquee(boite, "la nouvelle version du jeu"), ACTUEL
    mj.suivre(ACTUEL, [partie], vues[-1:])
    mj.controle("la nouvelle version du jeu, seule", "dossiers")
    with le_bureau(boite):
        Nouvelle.lancee(mj, ACTUEL, ACTUEL, {"faire": "ecran_ouvrir"}, mj.joue("Accueil") | {"si_ouvert": True}, **dans_l_instance(mj, ACTUEL))
        _, (_, _, regard) = Nouvelle.lancee(mj, ACTUEL, ACTUEL, {"faire": "ecran_ouvrir"}, mj.joue("Accueil") | {"si_ouvert": True}, {"faire": "regarder"},
                                            gardien=chez_lui / "programme" / "OrbMeka-Bureau.exe", **dans_l_instance(mj, ACTUEL))
        boite.verifie(not regard["vu"], f"« Réparer » de la nouvelle version du jeu, gardien ouvert : rien à dire {regard['vu'] or ''}".strip())
    mj.controle("la nouvelle version du jeu, lancée par le bureau", "dossiers")
    cles(mj.place, "à la fin")
    intact(boite, avant, "à la fin")
    boite.verifie(dossiers() == laisse, f"les dossiers du bureau n'ont pas changé {({k: v[:3] for k, v in changes(laisse, dossiers()).items() if v}) or ''}".strip())
    p.controle("OrbMeka, à la fin")
    attendre(lambda: not encore_ouverts(boite), 10)
    boite.verifie(not encore_ouverts(boite), f"aucun programme n'est resté ouvert {encore_ouverts(boite) or ''}".strip())
