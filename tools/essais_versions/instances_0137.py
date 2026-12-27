# Partie 5 du banc (essais.py --partie 5), 0.1.3.7 : la vraie 0.1.3.6 (puis chaque version publiée depuis), celles qu'ont les joueurs, puis le code du dépôt, dans les deux sens. Les autres parties partent
# d'instances d'avant la 0.1.3.6 ; ici, « Mon jeu », sa Poubelle et ses copies sont faites par la 0.1.3.6 elle-même.
from banc import *
# Après banc : son « dedans » (le programme est dans cette instance) est celui des essais.
from instances_0136 import *

NOMS_ICI = ["suivre"]
# Ne fait que des instances dans OrbMeka-bureau : pas pour les essais qui la feraient jouer dans le dossier OrbMeka (banc.py : ANCIENNES).
# La dernière n'a de sens que devant un code plus récent qu'elle.
PUBLIEES = [v for v in ("0.1.3.6", "0.1.3.7", "0.1.3.8", "0.1.3.9") if plus_vieille(v, NOUVELLE)]


@essai("suivre", PUBLIEES, attend="0.1.3.7", court="s")
def suivre(version, boite):
    """« Mon jeu » faite, jouée et vidée d'un monde par la vraie 0.1.3.6 ; prise par la nouvelle version (d'un double-clic, puis par le launcher de la 0.1.3.6) ; et retour."""
    p = anciens_mondes(boite, "0.1.3.5")
    avant = coffre(boite)
    *_, faite = ouvrir(boite, repondre(TOUT), version=version)
    boite.verifie(faite["ok"], f"la vraie {version} copie tous les mondes {faite.get('erreur', '')}".strip())
    mj = MonJeu(p, f"faite par la {version}")
    mj.version = version
    mj.controle(f"faite par la {version}", "dossiers")
    vivre(mj, version, False)
    mj.jeu(version, {"faire": "copier", "monde": "Accueil"}, {"faire": "copier", "monde": "Vieux jeu"})
    mj.controle(f"jouée en {version}", "dossiers")
    cles = garder_des_cles(boite, mj.place)
    # Un monde dans la Poubelle de la 0.1.3.6, avec ses copies.
    jete = mj.id("Vieux jeu")
    rendu = boite.jeu(version, {"faire": "jeter", "monde": jete}, instance=mj.place)[0]
    boite.verifie(rendu["ok"], f"« Vieux jeu » à la Poubelle {rendu.get('erreur', '')}".strip())
    parti = mj.mondes.pop(jete)
    copies = Counter({k: v for k, v in mj.copies.items() if k[0] == jete})
    mj.copies -= copies
    mj.controle(f"un monde jeté en {version}", "dossiers")
    note = lambda: lire(mj.place / "instance.json")["version"]
    choix = racine(boite) / "derniere-instance-ouverte.json"
    ailleurs = lambda: [n for n in ("OrbMeka-versions", "OrbMeka-mis-de-cote") if (boite.principal.parent / n).exists()]
    places = {k: v[1] for k, v in mj.montre(version)[0].items()}

    def en_place(quand):
        vue = {k: v[1] for k, v in mj.montre(mj.version)[0].items()}
        boite.verifie(all(vue.get(k) == places[k] for k in mj.mondes if k in places), f"{quand} : chaque monde à sa place")

    def arrivee(quand, vues):
        mj.place, mj.version = seule_marquee(boite, quand), ACTUEL
        dedans(boite, vues[0], mj.place, quand)
        boite.verifie(note() == numero(ACTUEL), f"{quand} : elle est en {note()}")
        boite.verifie(set(mj.mondes) <= {k[0] for k in mj.disque()[1]}, f"{quand} : chaque monde copié avant")
        mj.controle(quand, "dossiers")
        en_place(quand)
        cles(mj.place, quand)
        intact(boite, avant, quand)

    # 1. D'un double-clic : elle y passe toute seule ; rien ne change de place, donc pas de question « Attention ».
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, cliquer("play"), partie)
    mj.version = ACTUEL
    mj.suivre(ACTUEL, [partie], vues[-1:])
    arrivee(f"la {numero(ACTUEL)} ouverte toute seule", vues)
    boite.verifie(not vues[0]["question"] and "prevenu" not in lu(choix) and not ailleurs(), f"aucune question, rien à ranger {vues[0]['question'] or ailleurs() or ''}".strip())
    vu = boite.jeu(ACTUEL, appeler("file_rules.gd", "pending"), instance=mj.place)[0]
    boite.verifie(vu["ok"] and vu["rendu"] == [], f"rien à une ancienne place {vu.get('rendu') or vu.get('erreur', '')}".strip())

    # 2. La vraie 0.1.3.6, d'un double-clic : elle demande, et rien ne bouge avant la réponse.
    fige = {k: v for k, v in photo(mj.place).items() if k.startswith(("mondes", "worlds"))}
    vue, jouer, monde = ouvrir(boite, cliquer("play"), {"faire": "creer", "nom": "Trop tôt", "graine": 3, "si_ouvert": True}, version=version)
    boite.verifie(any(m.startswith("Passer à la") for m in vue["question"]) and not monde["ok"], f"la vraie {version} demande laquelle garder {vue['question']}")
    boite.verifie(note() == numero(ACTUEL) and {k: v for k, v in photo(mj.place).items() if k.startswith(("mondes", "worlds"))} == fige, "sans réponse, rien ne change")
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    vues = ouvrir(boite, repondre("Passer à la"), cliquer("play"), partie, version=version)
    mj.place, mj.version = seule_marquee(boite, f"revenue en {version}"), version
    mj.suivre(version, [partie], vues[-1:])
    boite.verifie(note() == version, f"revenue en {note()}")
    mj.controle(f"revenue en {version}", "dossiers")
    en_place(f"revenue en {version}")
    cles(mj.place, f"revenue en {version}")

    # 3. Le chemin habituel : le launcher de la vraie 0.1.3.6 lance la nouvelle version dans « Mon jeu ».
    partie = mj.joue("Accueil") | {"si_ouvert": True}
    rendu = Nouvelle.lancee(mj, version, ACTUEL, {"faire": "ecran_ouvrir"}, cliquer("play"), partie, **dans_l_instance(mj, ACTUEL))
    arrivee(f"lancée par le launcher de la {version}", rendu[1])

    # 4. Et l'inverse : le launcher de la nouvelle version lance la vraie 0.1.3.6 ; puis de nouveau la nouvelle, d'un double-clic.
    Nouvelle.lancee(mj, ACTUEL, version, mj.joue("Accueil"), **dans_l_instance(mj, version))
    mj.controle(f"la {version} lancée par le launcher de la {numero(ACTUEL)}", "dossiers")
    en_place(f"la {version} lancée par le launcher de la {numero(ACTUEL)}")
    arrivee(f"de nouveau en {numero(ACTUEL)}", ouvrir(boite))

    # Le zip de tout OrbMeka (0.1.3.8, #482), fait pour de vrai par les deux derniers lancements : le launcher, puis le double-clic.
    zips = sorted((boite.place / "Utilisateur" / "Sauvegardes OrbMeka").glob("*.zip"))
    boite.verifie(len(zips) >= 1 and not list((boite.place / "Utilisateur" / "Sauvegardes OrbMeka").glob(".*")), f"sauvegardé avant : {len(zips)} zip(s)")

    # 5. Le monde jeté par la 0.1.3.6 revient, avec tout ce qui y a été joué et ses copies.
    vus = boite.launcher(ACTUEL, appeler("trash_bin.gd", "items"))[0]["rendu"]
    boite.verifie([l["name"] for l in vus] == ["Vieux jeu"], f"la Poubelle montre : {[l['name'] for l in vus]}")
    if vus:
        rendu = boite.launcher(ACTUEL, appeler("trash_bin.gd", "restore", vus[0]["id"], lire_aussi=["needs_place"]))[0]
        boite.verifie(bool(rendu.get("rendu")), f"« Vieux jeu » remis {rendu.get('erreur', '')}".strip())
        mj.mondes[jete] = parti
        mj.copies += copies
    mj.controle("le monde jeté est revenu", "dossiers")
    intact(boite, avant, "à la fin")
    p.controle("OrbMeka, à la fin")
