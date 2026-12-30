# Partie 12 du banc (essais.py --partie 12), 0.1.4 : une instance qui passe de la vraie 0.1.3.11 publiée à la version du dépôt, et retour, plusieurs fois, avec les VRAIS programmes
# (le jeu, et OrbMeka Bureau 0.3 qui la fait changer de version). Fabriquer d'abord le jeu, comme pour la partie 10 (raccourcis.py, qui prête ses outils : pilote.gd, Chez).
# - « heure » (#456) : chacun repart de l'heure et du jour du dernier qui a joué ; une copie de sécurité de plus, une seule.
# - « repris » (#260) : « Mettre à jour ce monde » : l'inventaire suit, une seule fois, même coupé juste avant la première ouverture, même ouvert d'abord par la 0.1.3.11 ;
#   l'ancien monde ne change pas d'un octet. « vient_de » survit à la 0.1.3.11 (jouer, dédoubler, jeter) et au bureau 0.3 (Poubelle, « Réparer »).
# - « qualites » (#488) : une qualité du joueur choisie ; la 0.1.3.11 ouvre, sans rien changer puis en changeant un réglage ; son fichier reste pareil, et les « Personnalisé » aussi.
# - « fenetre-depart » (#507) : la première scène légère : par le bureau, par un double-clic, en réglages légers, après un arrêt brutal ; la fenêtre de cette instance, pas une autre.
# - « tas » (#515) : un gros tas de terre derrière le joueur ; la 0.1.3.11 en ramasse des poignées ; de retour, le compte est juste, à la poignée près.
# - « sable-attend » (#156) : le sable trop loin attend en l'air ; la 0.1.3.11 le garde tel quel ; de retour, il descend quand on s'approche, et rien n'est perdu.
import os
from collections import Counter
from banc import *
from raccourcis import PUBLIEE, ICI, arreter, chez
import nouveautes_0140

NOMS_ICI = ["heure", "sable-attend", "repris", "qualites", "fenetre-depart", "tas"]
POURQUOI = "avant la 0.1.4 (heure du monde à part)"


class Voyage:
    """Une instance, « Voyage », et un monde, « Plage » ; le vrai bureau la fait passer d'une version à l'autre."""
    def __init__(self, c):
        self.c, self.boite = c, c.boite
        self.bureau = c.ouvrir_bureau()
        self.place = c.instances / "Voyage"
        self.bureau.demande("instance_creer", nom="Voyage", version=PUBLIEE)
        # (version, monde, a-t-elle demandé avant de l'ouvrir ?)
        self.demandes = []
        self.monde = self.place / "mondes" / "Plage"

    def ouvre(self, version, monde=True):
        """Le bureau y joue dans cette version (elle y passe s'il le faut) ; le monde ouvert. Rend le jeu et son écran."""
        c, quand = self.c, f"en {version}"
        # Une seule fois : Windows tient encore un peu un programme qui vient de se fermer.
        if not (self.place / "launcher" / "versions" / version / "OrbMeka.exe").exists():
            c.poser_jeu(self.place, version)
        # Même sans changer de version : le bureau 0.3 demande d'abord que faire d'un monde plus récent joué dans la version d'avant.
        jeu = c.passer(self.bureau, self.place, version, quand)[0]
        return (jeu, self.entre(jeu, version)) if monde else (jeu, {})

    def entre(self, jeu, version, nom="Plage"):
        """Ce monde ouvert ; la 0.1.3.11 demande avant, s'il a été joué en 0.1.4. Rend son écran."""
        jeu.demande("ouvrir", nom=nom)
        etat = jeu.demande("attendre_monde", oui="Faire une copie")
        self.demandes.append((version, nom, bool(etat["dit_avant"])))
        return etat["monde"]

    def ferme(self, jeu, quand):
        """Le monde quitté, puis la croix ; le bureau revient."""
        jeu.demande("quitter_monde", bouton=True)
        jeu.demande("attendre_repos")
        jeu.croix(quand)
        self.bureau = self.c.retour_au_bureau(quand)
        self.c.lire_journaux(quand)

    def copies(self):
        """{raison: combien} des copies de sécurité de ce monde."""
        raisons = Counter()
        for fiche in (self.place / "copie-des-mondes").rglob("*.json"):
            lu = lire(fiche)
            if isinstance(lu, dict) and isinstance(lu.get("raison"), str):
                raisons[lu["raison"]] += 1
        return raisons


def minutes(monde):
    return monde["jour"] * 1440 + monde["heure"]


@essai("heure", [ICI], court="ah")
def heure(version, boite):
    """#456 : 0.1.3.11, la nouvelle, 0.1.3.11, la nouvelle… : l'heure et le jour du dernier qui a joué, jamais ceux d'avant ; le monde entier à chaque fois."""
    with chez(boite) as c:
        v = Voyage(c)
        jeu, _ = v.ouvre(PUBLIEE, monde=False)
        jeu.demande("creer", nom="Plage", graine=42, mode="creative")
        reglee, creuses = None, 0
        for tour, (ou, jour, h, m) in enumerate(((PUBLIEE, 3, 14, 20), (ICI, 7, 20, 5), (PUBLIEE, 5, 6, 45), (ICI, 1, 23, 58), (ICI, 12, 9, 0), (PUBLIEE, 12, 9, 30), (ICI, 30, 12, 0))):
            quand = f"tour {tour + 1}, en {ou}"
            if tour:
                jeu, monde = v.ouvre(ou)
                ecart = minutes(monde) - reglee
                boite.verifie(0 <= ecart < 3, f"{quand} : jour {monde['jour']}, {monde['heure'] / 60:.2f} h : celle du dernier qui a joué, {ecart:+.1f} min")
                boite.verifie(monde["graine"] == 42 and monde["creuses"] == creuses, f"{quand} : son terrain est là ({monde['creuses']} points, {creuses} attendus)")
            jeu.demande("changer", x=10 + 6 * tour, z=10)
            jeu.demande("heure", jour=jour, h=h, m=m)
            monde = jeu.demande("etat")["monde"]
            v.ferme(jeu, quand)
            # L'heure tourne encore un peu avant la fermeture.
            joueur = lire(v.monde / "joueur.json")
            reglee, creuses = joueur["jour"] * 1440 + joueur["heure"], monde["creuses"]
            boite.verifie(0 <= reglee - (jour * 1440 + h * 60 + m) < 3, f"{quand} : joueur.json dit jour {joueur['jour']}, {joueur['heure'] / 60:.2f} h")
            if ou == ICI:
                temps = lire(v.monde / "temps.json")
                boite.verifie(joueur.get("temps_du_monde") is True and all(temps[k] == joueur[k] for k in ("heure", "jour", "heure_normale", "jour_normal", "temps_decale")), f"{quand} : temps.json et joueur.json disent la même heure")
            else:
                boite.verifie("temps_du_monde" not in joueur, f"{quand} : la {PUBLIEE} a écrit joueur.json sans la marque")
                boite.verifie((v.monde / "temps.json").exists() == (tour > 0), f"{quand} : temps.json {'reste là, sans compter' if tour else 'n’existe pas encore'}")
        boite.verifie([oui for _, _, oui in v.demandes] == [False, True, False, False, True, False], f"la {PUBLIEE} demande avant d'ouvrir un monde joué en {ICI} ; la {ICI} ne demande rien {v.demandes}")
        copies = v.copies()
        boite.note(f"copies de sécurité : {dict(copies)}")
        boite.verifie(copies[POURQUOI] <= 1, f"une seule copie de plus pour l'heure ({copies[POURQUOI]})")
        boite.verifie(list(mondes_du_disque(v.place / "mondes")) == ["Plage"], f"un seul monde, le même {list(mondes_du_disque(v.place / 'mondes'))}")
        v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("sable-attend", [ICI], court="as")
def sable_attend(version, boite):
    """#156 : du sable posé loin du joueur attend ; la 0.1.3.11 ouvre le monde, y joue et l'enregistre ; la nouvelle le retrouve, il descend quand on vient, sans perdre un grain."""
    with chez(boite) as c:
        v = Voyage(c)
        jeu, _ = v.ouvre(PUBLIEE, monde=False)
        jeu.demande("creer", nom="Plage", graine=42, mode="creative")
        jeu.demande("changer", x=10, z=10)
        v.ferme(jeu, f"fait en {PUBLIEE}")
        jeu, monde = v.ouvre(ICI)
        jeu.demande("aller", x=10, z=10)
        jeu.demande("distance", zones=1)
        jeu.demande("sable", x=60, z=60)
        monde = jeu.demande("etat")["monde"]
        en_l_air = monde["sable"]
        boite.verifie(monde["attend"] > 0 and monde["tombe"] == 0 and en_l_air[0] == 90, f"loin du joueur : {en_l_air[0]} grains en l'air, {monde['attend']} notés")
        attendaient = monde["attend"]
        v.ferme(jeu, f"du sable en l'air, en {ICI}")
        # La vraie 0.1.3.11 : ouvert, joué, enregistré.
        jeu, monde = v.ouvre(PUBLIEE)
        boite.verifie(monde["sable"] == en_l_air, f"la {PUBLIEE} le montre pareil, en l'air {monde['sable']}")
        jeu.demande("changer", x=20, z=10)
        monde = jeu.demande("etat")["monde"]
        boite.verifie(monde["sable"] == en_l_air, f"et n'y touche pas {monde['sable']}")
        v.ferme(jeu, f"joué en {PUBLIEE}")
        boite.note(f"objets.json après la {PUBLIEE} : « sable_en_attente » {'gardé' if 'sable_en_attente' in lire(v.monde / 'objets.json') else 'perdu : le sable reste en l’air jusqu’à ce qu’on y touche'}")
        # De retour : le réglage de départ (20 zones) l'atteint ; il descend.
        jeu, monde = v.ouvre(ICI)
        jeu.demande("aller", x=50, z=60, images=120)
        jeu.demande("sable_pose")
        monde = jeu.demande("etat")["monde"]
        boite.verifie(monde["sable"][0] == en_l_air[0] and monde["sable"][2] < en_l_air[2] and monde["attend"] == 0, f"de retour en {ICI}, il est descendu, sans perdre un grain : {en_l_air} → {monde['sable']} ({attendaient} attendaient, {monde['attend']} encore)")
        v.ferme(jeu, f"descendu, en {ICI}")
        boite.verifie("sable_en_attente" not in lire(v.monde / "objets.json"), "plus rien en attente dans objets.json")
        pose = monde["sable"]
        jeu, monde = v.ouvre(PUBLIEE)
        boite.verifie(monde["sable"] == pose, f"la {PUBLIEE} montre le tas posé {monde['sable']}")
        v.ferme(jeu, f"à la fin, en {PUBLIEE}")
        v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


def au_joueur(monde):
    """{objet: combien} dans son inventaire, sacs portés compris ; un tas compte pour ce qu'il contient."""
    vus = Counter()

    def regarder(quoi):
        if isinstance(quoi, list):
            for un in quoi:
                regarder(un)
        elif isinstance(quoi, dict):
            if isinstance(quoi.get("objet"), str):
                pile = quoi.get("pile")
                vus[quoi["objet"]] += sum(int(un.get("tas", 1)) for un in pile) if isinstance(pile, list) else int(quoi.get("nombre", 1))
            else:
                for un in quoi.values():
                    regarder(un)
    # Un seul inventaire compte, celui du mode de jeu ; « creatif_entree » n'est là que pour comparer.
    regarder({"creative": monde["inventaire"].get("creatif"), "survival": monde["inventaire"].get("survie")}[monde["mode"]])
    return dict(vus)


# En Survie, ses mains et ses poches sont vite pleines.
OBJETS = [{"objet": "caillou", "pile": [{"taille": 2}]}, {"objet": "pomme", "pile": [{"taille": 2}, {"taille": 2}]}, {"objet": "terre", "nombre": 1}]


@essai("repris", [ICI], court="ar")
def repris(version, boite):
    """#260 : un monde de la 0.1.3.11, rendu ancien par sa fiche, mis à jour : l'inventaire suit, une fois ; l'ancien reste pareil ; la 0.1.3.11 ouvre le nouveau."""
    with chez(boite) as c:
        nouveautes_0140.piloter(c)
        v = Voyage(c)
        jeu, _ = v.ouvre(PUBLIEE, monde=False)
        jeu.demande("creer", nom="Plage", graine=42, mode="survival")
        jeu.demande("donner", objets=OBJETS)
        a_lui = Counter(au_joueur(jeu.demande("etat")["monde"]))
        boite.verifie([a_lui[k] for k in ("pomme", "terre", "caillou")] == [2, 1, 1], f"en {PUBLIEE}, il a : {dict(a_lui)}")
        v.ferme(jeu, f"fait en {PUBLIEE}")
        # Ancien : une espèce d'une version d'apparition d'avant, dans sa fiche et dans la liste.
        for ou in (v.monde / "monde.json", *v.place.glob("*worlds.json"), *v.place.glob("mondes-versions.json")):
            lu = lire(ou)
            for fiche in [lu] + [w for w in lu.get("worlds", []) if isinstance(w, dict)]:
                for cle in ("animaux", "animals"):
                    if isinstance(fiche.get(cle), dict) and fiche[cle]:
                        fiche[cle] = {k: max(int(n) - 1, 1) for k, n in fiche[cle].items()}
            ecrire(ou, lu)
        fiche_avant = lire(v.monde / "monde.json")
        avant = photo(v.monde)

        def pareil(quand):
            """À l'octet, sauf sa fiche, réécrite en changeant de liste : elle dit la même chose, sauf où il est rangé."""
            change = {k: x for k, x in changes(avant, photo(v.monde)).items() if x}
            fiche = lire(v.monde / "monde.json")
            cles = {k: (fiche_avant.get(k), fiche.get(k)) for k in fiche_avant | fiche if fiche_avant.get(k) != fiche.get(k)}
            boite.verifie(change in ({}, {"changes": ["monde.json"]}) and set(cles) <= {"liste", "dossier"}, f"{quand} : l'ancien monde est pareil à l'octet ; sa fiche : {cles or 'pareille'} {change or ''}".strip())
        jeu, _ = v.ouvre(ICI, monde=False)

        def tout(monde):
            """Dans ses poches et à ses pieds."""
            sol = Counter(un["objet"]["objet"] for un in monde["au_sol"])
            return Counter(au_joueur(monde)) + sol
        etat = jeu.demande("mettre_a_jour", nom="Plage")
        # Ancien : en ouvrant « Mes mondes », la 0.1.4 l'a rangé dans « Versions sécurisées ».
        v.monde = v.place / "mondes" / "Versions sécurisées" / "Plage"
        boite.verifie(v.monde.exists(), "l'ancien monde est dans « Versions sécurisées »")
        # Un nouveau monde donne aussi ce qu'il donne toujours (l'orbe du retour).
        de_base = tout(etat["monde"]) - a_lui
        boite.verifie(etat["dit_avant"] == "Plage (nouveau)" and not a_lui - tout(etat["monde"]) and set(de_base) <= {"orbe_retour"}, f"mis à jour : « {etat['dit_avant']} », avec {dict(tout(etat['monde']))}")
        a_lui_la = tout(etat["monde"])
        nouveau = v.place / "mondes" / "Plage (nouveau)"
        v.ferme(jeu, "le nouveau monde")
        vient = lire(nouveau / "monde.json").get("autres_reglages", {}).get("vient_de")
        boite.verifie(lire(nouveau / "joueur.json").get("inventaire_repris") is True and not (nouveau / "inventaire-repris.json").exists(), "donné, noté, et plus rien n'attend")
        pareil("mis à jour")
        # Une deuxième fois, coupée avant la première ouverture ; la 0.1.3.11 l'ouvre avant la nouvelle.
        jeu, _ = v.ouvre(ICI, monde=False)
        jeu.demande("mettre_a_jour", nom="Plage", couper=True, attendre=False)
        jeu.fini("coupé juste après la création")
        v.bureau = c.retour_au_bureau("coupé juste après la création")
        coupe = v.place / "mondes" / "Plage (nouveau 2)"
        boite.verifie((coupe / "inventaire-repris.json").exists() and (coupe / "monde.json").exists(), "coupé juste après la création : le monde est là, son inventaire l'attend")
        vient_aussi = lire(coupe / "monde.json").get("autres_reglages", {}).get("vient_de")

        def ouvert(version, nom):
            jeu, _ = v.ouvre(version, monde=False)
            return jeu, tout(v.entre(jeu, version, nom))
        jeu, vus = ouvert(PUBLIEE, "Plage (nouveau 2)")
        boite.verifie(set(vus) <= {"orbe_retour"}, f"la {PUBLIEE} l'ouvre d'abord : les mains vides {dict(vus)}")
        jeu.demande("donner", objets=[{"objet": "sable", "nombre": 1}])
        attendu = a_lui + vus + Counter({"sable": 1})
        v.ferme(jeu, f"ouvert d'abord en {PUBLIEE}")
        boite.verifie((coupe / "inventaire-repris.json").exists(), "elle laisse l'inventaire qui attend")
        for fois in ("la première fois", "la deuxième fois"):
            jeu, vus = ouvert(ICI, "Plage (nouveau 2)")
            boite.verifie(vus == attendu, f"de retour en {ICI}, {fois} : tout, sans rien en double : {dict(vus)}")
            v.ferme(jeu, f"de retour en {ICI}, {fois}")
        jeu, vus = ouvert(PUBLIEE, "Plage (nouveau)")
        boite.verifie(vus == a_lui_la, f"la {PUBLIEE} ouvre l'autre nouveau monde, avec son inventaire : {dict(vus)}")
        v.ferme(jeu, f"l'autre monde, en {PUBLIEE}")

        # « vient_de » : d'où vient ce monde. Gardé par des programmes qui ne le connaissent pas.
        def d_ou(monde):
            return lire(monde / "monde.json").get("autres_reglages", {}).get("vient_de")

        def garde(quand):
            vus = [d_ou(nouveau), d_ou(coupe)]
            boite.verifie(vus == [vient, vient_aussi], f"{quand} : les deux mondes savent encore d'où ils viennent {'' if vus == [vient, vient_aussi] else vus}".strip())
        boite.verifie(isinstance(vient, dict) and vient.get("nom") == "Plage" and vient.get("id") == lire(v.monde / "monde.json")["id"] and isinstance(vient_aussi, dict), f"« vient_de » : {vient}")
        garde(f"ouverts, joués et fermés en {PUBLIEE}")
        # Un double, fait par la 0.1.3.11 ; puis un des deux mondes jeté par elle.
        jeu, _ = v.ouvre(PUBLIEE, monde=False)
        la = {d.name for d in (v.place / "mondes").iterdir() if d.is_dir()}
        jeu.demande("dupliquer", nom="Plage (nouveau)")
        doubles = [d for d in (v.place / "mondes").iterdir() if d.is_dir() and d.name not in la]
        boite.verifie(len(doubles) == 1 and d_ou(doubles[0]) == vient, f"un double fait par la {PUBLIEE} : {[(d.name, d_ou(d) == vient) for d in doubles]}")
        jeu.demande("jeter", nom="Plage (nouveau)")
        boite.verifie(not nouveau.exists(), f"« Plage (nouveau) » jeté par la {PUBLIEE}")
        jeu.croix(f"jeté, en {PUBLIEE}")
        v.bureau = c.retour_au_bureau(f"jeté, en {PUBLIEE}")
        v.bureau.demande("remettre", nom="Plage (nouveau)")
        boite.verifie(nouveau.exists(), "remis par la Poubelle du bureau 0.3")
        garde("après la Poubelle")
        # « Réparer » : rien à dire, rien de changé dans les mondes.
        mondes = photo(v.place / "mondes")
        dit = json.loads(v.bureau.demande("reparer")["dit_avant"])
        v.bureau.demande("reparer_tout")
        parle = [l for l in dit["lignes"] if any("Plage" in str(x) or "inventaire" in str(x) for x in l)]
        boite.verifie(not parle, f"« Réparer » du bureau 0.3 ne dit rien de ces mondes {parle or ''}".strip())
        bouge = {k: x for k, x in changes(mondes, photo(v.place / "mondes")).items() if x}
        boite.verifie(not bouge, f"et n'y change pas un octet {bouge or ''}".strip())
        jeu, vus = ouvert(ICI, "Plage (nouveau)")
        boite.verifie(vus == a_lui_la, f"à la fin, en {ICI}, son inventaire est entier : {dict(vus)}")
        v.ferme(jeu, f"à la fin, en {ICI}")
        garde(f"à la fin, en {ICI}")
        pareil("à la fin")
        v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("qualites", [ICI], court="aq")
def qualites(version, boite):
    """#488 : une qualité du joueur, choisie en 0.1.4 ; ouvert en 0.1.3.11 sans rien changer, puis en changeant un réglage vidéo ; de retour, rien de perdu."""
    with chez(boite) as c:
        v = Voyage(c)
        video = v.place / "parametres" / "video" / "affichage-et-qualite.json"
        dossier = v.place / "parametres" / "video" / "qualites"

        def regle(version, **mots):
            """Ce que disent les réglages, une fois ceci fait."""
            jeu, _ = v.ouvre(version, monde=False)
            dit = json.loads(jeu.demande("reglages", **mots)["dit_avant"])
            jeu.croix(f"en {version}")
            v.bureau = c.retour_au_bureau(f"en {version}")
            c.lire_journaux(f"en {version}")
            return dit

        # Ses « Personnalisé » d'avant, faits en 0.1.3.11.
        perso = regle(PUBLIEE, choix=[["quality", "balanced"], ["shadows", "off"], ["antialiasing", "off"]])
        boite.verifie(perso["qualite"] == "custom" and perso["perso"] == perso["reglages"], f"en {PUBLIEE}, ses « Personnalisé » : {perso['reglages']}")
        # La sienne, faite à partir de Beauté.
        faite = regle(ICI, choix=[["quality", "beauty"], ["antialiasing", "off"]], creer="Nuit claire", dossier="Portable")
        fichier = dossier / "Portable" / "Nuit claire.json"
        boite.verifie(fichier.exists() and faite["choisie"] == "Portable/Nuit claire" and not faite["modifiee"], f"en {ICI}, sa qualité est faite et choisie : {faite['choisie']} {faite['message']}")
        ses = photo(dossier)
        boite.note(f"« Personnalisé » alors : {faite['perso']}")
        # Rien de changé en 0.1.3.11.
        vu = regle(PUBLIEE)
        boite.verifie(vu["reglages"] == faite["reglages"], f"la {PUBLIEE} affiche avec les mêmes réglages")
        boite.verifie(photo(dossier) == ses, f"la {PUBLIEE} ne touche pas au dossier des qualités")
        retour = regle(ICI)
        boite.verifie(retour["choisie"] == "Portable/Nuit claire" and not retour["modifiee"] and retour["reglages"] == faite["reglages"] and retour["perso"] == faite["perso"], f"de retour : encore choisie, mêmes réglages, mêmes « Personnalisé » {[retour['choisie'], retour['modifiee'], retour['perso'] == faite['perso']]}")
        # Un autre réglage du même fichier, qui n'est pas de la qualité.
        autre = regle(PUBLIEE, choix=[["window_mode", "window"]])
        retour = regle(ICI)
        boite.verifie(retour["choisie"] == "Portable/Nuit claire" and retour["perso"] == faite["perso"] and retour["reglages"] == faite["reglages"], f"la {PUBLIEE} enregistre un autre réglage vidéo : encore choisie, mêmes « Personnalisé » {[retour['choisie'], retour['perso'] == faite['perso']]}")
        # Un réglage de qualité changé là-bas : c'est lui qui compte.
        change = regle(PUBLIEE, choix=[["shadows", "off"]])
        retour = regle(ICI)
        boite.verifie(retour["choisie"] == "" and retour["qualite"] == "custom" and retour["reglages"] == change["reglages"], f"la {PUBLIEE} change les ombres : gardé, plus aucune choisie {[retour['choisie'], retour['qualite']]}")
        boite.verifie(photo(dossier) == ses, "et le fichier de sa qualité est pareil à l'octet")
        repris_ = regle(ICI, prendre="Portable/Nuit claire")
        boite.verifie(repris_["choisie"] == "Portable/Nuit claire" and repris_["reglages"] == faite["reglages"], f"choisie de nouveau : ses réglages reviennent {repris_['message']}")
        boite.verifie(lire(video).get("qualite_du_joueur", {}).get("choisie") == "Portable/Nuit claire", "notée dans le fichier vidéo")
        v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("fenetre-depart", [ICI], court="ap")
def depart(version, boite):
    """#507 : la première scène légère ouvre le jeu comme avant, d'où qu'il soit lancé, et la fenêtre à la place notée dans cette instance."""
    with chez(boite) as c:
        v = Voyage(c)
        jeu, _ = v.ouvre(ICI, monde=False)
        etat = jeu.demande("etat")
        boite.verifie("--jouer" in etat["mots"] and os.path.samefile(etat["donnees"], v.place), f"par le bureau : {etat['mots']}, dans l'instance")
        jeu.croix("par le bureau")
        v.bureau = c.retour_au_bureau("par le bureau")
        ici, ailleurs = [220, 150, 1100, 650, 0], [40, 60, 900, 600, 0]
        menus = v.place / "parametres" / "menus" / "menus.json"

        def place(ou, dit):
            ecrire(ou, (lire(ou) if ou.exists() else {}) | {"fenetre": dict(zip(("x", "y", "largeur", "hauteur"), dit)) | {"agrandie": False, "ecran": [0, 0, 1, 1]}})
        place(menus, ici)
        for autre in (boite.principal / "parametres" / "menus.json", c.instances / "Mon jeu" / "parametres" / "menus" / "menus.json"):
            place(autre, ailleurs)
        jeu = c.jouer(v.bureau, v.place, "la fenêtre notée")
        vue = jeu.demande("etat")["fenetre"]
        boite.verifie(vue == ici, f"par le bureau, la fenêtre de cette instance : {vue}")
        jeu.croix("la fenêtre notée")
        c.retour_au_bureau("la fenêtre notée").croix("le bureau")
        jeu = c.ouvrir_jeu(v.place, ICI, "un double-clic")
        etat = jeu.demande("etat")
        boite.verifie(etat["fenetre"] == ici and os.path.samefile(etat["donnees"], v.place) and etat["leger"] is False, f"par un double-clic : {etat['fenetre']}, {etat['mots']}")
        jeu.croix("par un double-clic")
        c.retour_au_bureau("par un double-clic").croix("le bureau, encore")
        exe = v.place / "launcher" / "versions" / ICI / "OrbMeka.exe"
        c.la.lancer(exe, ["--", "--reglages-legers"], c.env, exe.parent)
        jeu = c.attend(False, "en réglages légers")
        etat = jeu.demande("etat")
        boite.verifie(etat["leger"] is True and etat["fenetre"] == ici, f"en réglages légers : {etat['mots']}, {etat['fenetre']}")
        # Arrêté d'un coup, un monde ouvert : le bureau en fait un rapport, et le monde est entier. Lancé d'un double-clic, personne ne rouvre le bureau ; lancé par lui, son gardien.
        dossier = c.donnees / "OrbMeka-bureau" / "applications" / "rapport-de-plantage"

        def coupe(jeu, combien, dit, rouvre):
            signes = list((v.place / "launcher").glob("partie-*.txt"))
            boite.verifie(len(signes) == 1, f"{dit} : le signe d'une partie en cours est là : {[f.name for f in signes]}")
            arreter(boite, jeu.numero)
            jeu.fini(dit)
            bureau = rouvre()
            debut = time.time()
            while time.time() - debut < 20 and (signes[0].exists() or len(list(dossier.glob("*.txt"))) < combien):
                time.sleep(0.2)
            rapports = sorted(f.name for f in dossier.glob("*.txt"))
            boite.verifie(len(rapports) == combien and not signes[0].exists(), f"{dit} : le bureau 0.3 en fait un rapport : {rapports}")
            return bureau
        jeu.demande("creer", nom="Plage", graine=42)
        jeu.demande("changer", x=10, z=10)
        bureau = coupe(jeu, 1, "arrêté d'un coup, après un double-clic", c.ouvrir_bureau)
        jeu = c.jouer(bureau, v.place, "après l'arrêt brutal")
        v.entre(jeu, ICI)
        bureau = coupe(jeu, 2, "arrêté d'un coup, lancé par le bureau", lambda: c.retour_au_bureau("après l'arrêt brutal"))
        jeu = c.jouer(bureau, v.place, "après l'autre arrêt")
        v.entre(jeu, ICI)
        etat = jeu.demande("etat")
        boite.verifie(etat["page"] == "playing" and etat["fenetre"] == ici, f"le jeu se rouvre, et le monde aussi : {etat['fenetre']}")
        v.ferme(jeu, "à la fin")
        v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("tas", [ICI], court="at")
def tas(version, boite):
    """#515 : de gros tas au sol ; la 0.1.3.11 en montre une partie, en ramasse, enregistre ; rien de perdu, rien en double."""
    with chez(boite) as c:
        v = Voyage(c)
        jeu, _ = v.ouvre(ICI, monde=False)
        jeu.demande("creer", nom="Plage", graine=42, mode="survival")
        jeu.demande("aller", x=10, z=10)
        jeu.demande("tas", objet="terre", nombre=5000)
        jeu.demande("aller", x=14, z=10)
        jeu.demande("tas", objet="sable", nombre=300)
        attendu = {"terre": 5000, "sable": 300}

        def compte(jeu, quand):
            """Dans ses poches et au sol, une fois le monde enregistré et fermé."""
            poches = au_joueur(jeu.demande("etat")["monde"])
            v.ferme(jeu, quand)
            objets = lire(v.monde / "objets.json")
            sol = Counter(un["objet"]["objet"] for un in objets.get("objets_au_sol", []))
            for un in objets.get("tas_au_sol", []):
                sol[un["objet"]] += int(un["nombre"])
            vus = {k: poches.get(k, 0) + sol[k] for k in attendu}
            boite.verifie(vus == attendu, f"{quand} : {vus} en tout, dont {({k: poches.get(k, 0) for k in attendu})} dans les poches")
        compte(jeu, f"fait en {ICI}")
        boite.note(f"objets.json : {(v.monde / 'objets.json').stat().st_size // 1024} Ko, {len(lire(v.monde / 'objets.json').get('tas_au_sol', []))} tas à part")
        for tour in (1, 2):
            jeu, monde = v.ouvre(PUBLIEE)
            jeu.demande("aller", x=10, z=11)
            jeu.demande("ramasser", objet="terre", fois=8)
            compte(jeu, f"tour {tour}, 8 poignées ramassées en {PUBLIEE}")
            jeu, monde = v.ouvre(ICI)
            jeu.demande("aller", x=10, z=11)
            jeu.demande("ramasser", objet="terre", fois=1)
            compte(jeu, f"tour {tour}, de retour en {ICI}")
        v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")
