# Partie 13 du banc (essais.py --partie 13), 0.1.4.1 (#460) : « Mes réglages », plusieurs personnes dans une instance, devant les VRAIS programmes : OrbMeka Bureau 0.3, la 0.1.4,
# la 0.1.3.11 et la 0.1.3.10, qui ne les connaissent pas. Fabriquer d'abord les jeux, comme pour la partie 10 (raccourcis.py) : celui du dépôt, 0.1.3.10, 0.1.3.11, et
# fabriquer_jeu.py 0.1.4 --publie <dossier du zip sorti>, ou --de v0.1.4 (refaite depuis son tag)
# - « personnes-bureau » : le bureau 0.3 : Poubelle, Stockage (et son cache vidé), « Réparer » avec un vrai problème, « Tout sauvegarder », puis 61 et 63 jours plus tard.
# - « personnes-versions » : 0.1.4.1 → 0.1.4 → 0.1.4.1 → 0.1.3.11 → 0.1.4.1 → 0.1.3.10 → 0.1.4.1 : les anciennes jouent avec les réglages de la première personne, et y écrivent ; les autres ne
#   changent pas d'un octet ; au retour, la même personne joue.
# - « personnes-coupees » : le programme arrêté d'un coup pendant une création, puis pendant un changement de personne : jamais une personne à moitié, jamais les réglages de
#   l'une chez l'autre.
# À une adresse de 37 lettres au plus pour le projet (une seule lettre, court, dans le nom de leurs dossiers) : au-delà, le jeu refuse, à raison, de créer une personne (people.gd : TOO_DEEP).
import zipfile

import nouveautes_0140
from aller_retour_0140 import Voyage
from banc import *
from nouveautes_0140 import LISEZ, vu
import raccourcis
from raccourcis import JEUX, PUBLIEE, ICI, arreter, chez

NOMS_ICI = ["personnes-bureau", "personnes-versions", "personnes-coupees"]
AVANT = "0.1.4"
# Les vraies versions d'avant, la plus récente d'abord.
ANCIENNES = (AVANT, PUBLIEE, raccourcis.AVANT)
JEU = nouveautes_0140.JEU
COPIES = "OrbMeka-bureau/sauvegardes/avant-mes-reglages/"
# Combien de millisecondes après le premier signe, en arrêtant le programme.
MOMENTS = (0, 3, 8, 15, 30, 60, 120, 400)

PLUS = '''
func _people(action: Dictionary) -> String:
	# Une version d'avant ne l'a pas : elle ne sert alors qu'à « personne_regler ».
	var rules: GDScript = load("res://scripts/menus/people.gd") if ResourceLoader.exists("res://scripts/menus/people.gd") else null
	var game := app()
	match str(action.faire):
		"personnes":
			said = JSON.stringify({"toutes": rules.all("user://parametres"), "ici": rules.who(game.settings.folder()), "personnage": game.settings.values.get("character", "")})
		"personne_regler":
			# Son personnage, comme un clic dans Paramètres : ce qui dit chez qui l'on est.
			game._choose_character(action.personnage, "light")
			await frames(5)
		"personne_creer":
			var wrong := await _to_people()
			if not wrong.is_empty():
				return wrong
			var page: Control = app().people_page
			page.ask_new()
			page.questions.name_field.text = action.nom
			if not press(page.questions, "Ajouter"):
				return "pas de « Ajouter »"
			await frames(3)
			return page.questions.message.text if page.questions.visible else ""
		"personne_choisir", "personne_supprimer":
			var wrong := await _to_people()
			if not wrong.is_empty():
				return wrong
			var page: Control = app().people_page
			var found: Array = rules.all("user://parametres").filter(func(one: Dictionary) -> bool: return one.name == action.nom)
			if found.size() != 1:
				return "%d fois « %s »" % [found.size(), action.nom]
			if action.faire == "personne_supprimer":
				page.tiles[found[0].id].remove.pressed.emit()
				await frames(2)
				if not press(page.questions, "Supprimer"):
					return "pas de question"
			else:
				page.tiles[found[0].id].tile.pressed.emit()
			await frames(3)
			if not await wait_for(at_rest):
				return "le jeu n'est pas revenu"
			await frames(10)
		"pinceau_a_elle":
			# La vraie fonction du jeu, chez qui l'on est.
			var bin: GDScript = load("res://scripts/launcher/trash_bin.gd")
			return "" if bin.put_brush("user://", {"nom": action.nom, "forme": "pave", "tailles": {"pave": {"x": 4, "y": 5, "z": 8}}}, "", rules.who(game.settings.folder())) else bin.last_error
		_:
			return "inconnu : %s" % action.faire
	return ""

# Comme le joueur : l'accueil, puis le bouton avec le nom de qui joue. "" : la page est là.
func _to_people() -> String:
	if app().people_page != null and app().people_page.is_visible_in_tree():
		return ""
	if app().page != "home":
		app().show_page("home")
		await frames(5)
	var wrong: String = await click(app().people_button)
	await frames(5)
	return wrong if not wrong.is_empty() or (app().people_page != null and app().people_page.is_visible_in_tree()) else "la page « Qui joue ? » ne s'ouvre pas"
'''


def piloter(c):
    nouveautes_0140.piloter(c)
    texte = c.pilote.read_text(encoding="utf-8")
    avant = '\t\t_:\n\t\t\treturn "inconnu : %s" % action.faire\n'
    assert texte.count(avant) == 1, avant
    c.pilote.write_text(texte.replace(avant, "\t\t_:\n\t\t\treturn await _people(action)\n") + PLUS, encoding="utf-8", newline="\n")


def quand_ecrite(fichier):
    """Sans l'ouvrir : le jeu est en train de l'écrire."""
    try:
        vu_ = os.stat(fichier)
        return vu_.st_mtime_ns, vu_.st_size, vu_.st_ino
    except OSError:
        return None


class Famille:
    """« Voyage », en 0.1.4.1 : la première personne (le renard), « Léa » (la femme), qui joue, et « Tom », à la Poubelle avec un pinceau de Léa."""
    def __init__(self, c, jetes=True):
        self.c, self.boite = c, c.boite
        for version in ANCIENNES:
            if not (JEUX / version / "OrbMeka.exe").exists():
                raise RuntimeError(f"il manque la vraie {version} : voir en haut de mes_reglages_0141.py")
        piloter(c)
        self.v = Voyage(c)
        self.reglages = self.v.place / "parametres"
        self.jeu, _ = self.v.ouvre(ICI, monde=False)
        self.jeu.demande("creer", nom="Plage", graine=42)
        self.jeu.demande("quitter_monde")
        self.jeu.demande("attendre_repos")
        self.jeu.demande("personne_regler", personnage="fox")
        avant = self.premiere()
        self.jeu.demande("personne_creer", nom="Léa")
        self.boite.verifie(self.premiere() == avant, "créer « Léa » : les fichiers de la première personne sont pareils à l'octet")
        copies = [f.name for f in (c.donnees / COPIES).glob("*.zip")]
        self.boite.verifie(len(copies) == 1, f"ses réglages d'avant, en zip : {copies}")
        self.jeu.demande("personne_choisir", nom="Léa")
        self.jeu.demande("personne_regler", personnage="woman")
        if jetes:
            self.jeu.demande("personne_creer", nom="Tom")
            self.jeu.demande("pinceau_a_elle", nom="Couloir")
            self.jeu.demande("personne_supprimer", nom="Tom")
        self.ici("Léa", "woman", "au début")

    def premiere(self):
        """{fichier: empreinte} de ses réglages à elle, sans la place de la fenêtre, notée à chaque fermeture."""
        return {k: v for k, v in photo(self.reglages).items() if not k.startswith("personnes/") and k != "menus/menus.json"}

    def autres(self):
        ici = (self.reglages / "personnes").relative_to(self.c.donnees).as_posix() + "/"
        return {k: v for k, v in self.c.photo().items() if k.startswith((ici, JEU, COPIES)) or k == LISEZ}

    def ferme(self, quand):
        """La croix, depuis l'accueil ou la page « Qui joue ? » ; le bureau revient."""
        self.jeu.croix(quand)
        self.v.bureau = self.c.retour_au_bureau(quand)
        self.c.lire_journaux(quand)

    def fiches(self):
        """Ce que disent les fiches de la Poubelle du jeu, sauf « taille » : elle la mesure elle-même, une fois au calme (trash_bin.gd : measure)."""
        return {f.relative_to(self.c.donnees).as_posix(): {k: v for k, v in lire(f).items() if k != "taille"} for f in (self.c.donnees / JEU).glob("*/.poubelle.json")}

    def garde(self):
        self.avant, self.dites = self.autres(), self.fiches()
        genres = sorted(lire(f)["genre"] for f in (self.c.donnees / JEU).glob("*/.poubelle.json"))
        self.boite.verifie(genres == ["personne", "pinceau"] and len(self.avant) > 8, f"à la Poubelle du jeu : {genres} ; {len(self.avant)} fichiers à garder pareils")

    def pareil(self, quand):
        vus, fiches = changes(self.avant, self.autres()), self.fiches()
        # Une fiche où seule la taille a changé dit toujours la même chose.
        vus["changes"] = [k for k in vus["changes"] if k not in fiches or fiches[k] != self.dites.get(k)]
        vus = {k: v for k, v in vus.items() if v}
        self.boite.verifie(not vus, f"{quand} : les {len(self.avant)} fichiers des autres personnes sont pareils (à l'octet ; une fiche de la Poubelle : tout, sauf sa taille mesurée) {vus or ''}".strip())

    def personnages(self):
        """{numéro, "" pour la première: son personnage} sur le disque ; un fichier coupé se voit."""
        vus = {}
        for dossier in (self.reglages, *sorted(d for d in (self.reglages / "personnes").iterdir() if d.is_dir() and not d.name.startswith("."))):
            fiche = dossier / "personnage" / "apparence-du-personnage.json"
            vus["" if dossier == self.reglages else dossier.name] = lire(fiche).get("character") if fiche.exists() else None
        return vus

    def ici(self, nom, personnage, quand):
        dit = vu(self.jeu, "personnes")
        joue = next(p["name"] for p in dit["toutes"] if p["now"])
        meme = next(p["id"] for p in dit["toutes"] if p["now"]) == dit["ici"]
        self.boite.verifie(joue == nom and meme and dit["personnage"] == personnage, f"{quand} : « {joue} » joue, avec son personnage ({dit['personnage']})")
        return dit


@essai("personnes-bureau", [ICI], attend="0.1.4.1", court="b")
def personnes_bureau(version, boite):
    """Le vrai OrbMeka Bureau 0.3, partout où il regarde, répare, range ou efface."""
    with chez(boite) as c:
        f = Famille(c)
        f.ferme("tout est fait")
        f.garde()
        bureau = f.v.bureau
        vu(bureau, "menage")
        f.pareil("bureau 0.3 ouvert, son ménage fait")
        dit = vu(bureau, "poubelle")
        boite.verifie(dit["lignes"] == [], f"sa Poubelle ne montre rien d'elles {dit['lignes'] or ''}".strip())
        vu(bureau, "stockage")
        dit = vu(bureau, "cache")
        f.pareil(f"Stockage ouvert, son cache vidé (« {dit['dit']} »)")
        dit = vu(bureau, "reparer")
        boite.verifie(dit["lignes"] == [], f"« Réparer » ne trouve rien à dire {dit['lignes'] or ''}".strip())
        # Un vrai problème à côté, dans un monde : il le répare sans toucher au reste.
        fiche = f.v.monde / "statistiques.json"
        entier = fiche.read_bytes()
        beside = fiche.with_name("statistiques.json.tmp")
        beside.write_bytes(entier)
        fiche.write_bytes(b"\0" * len(entier))
        vieux = time.time() - 3600
        os.utime(beside, (vieux, vieux))
        dit = vu(bureau, "reparer")
        boite.verifie(len(dit["lignes"]) == 1 and dit["lignes"][0][3], f"un fichier abîmé exprès : trouvé, et lui seul {[l[1] for l in dit['lignes']]}")
        vu(bureau, "reparer_tout")
        boite.verifie(fiche.read_bytes() == entier, "« Tout réparer » : il est revenu")
        f.pareil("« Réparer », fait")
        la = boite.place / "zips"
        sur(la).mkdir()
        with zipfile.ZipFile(vu(bureau, "zip", la=la.as_posix())["zip"]) as z:
            dans = set(z.namelist())
        # Dans le zip : instances/ d'un côté, le reste du bureau sous bureau/.
        nom_ = lambda k: k.removeprefix("OrbMeka-bureau/") if k.startswith("OrbMeka-bureau/instances/") else "bureau/" + k.removeprefix("OrbMeka-bureau/")
        manque = [k for k in f.avant if not k.endswith("/") and nom_(k) not in dans]
        # Le zip ne reprend pas les sauvegardes elles-mêmes, comme toujours.
        boite.verifie(not [k for k in manque if not k.startswith(COPIES)], f"« Tout sauvegarder » les a toutes, sauf la copie d'avant, comme les autres sauvegardes {manque or ''}".strip())
        f.pareil("« Tout sauvegarder », fait")
        bureau.croix("le bureau 0.3")
        for jours in (61, 63):
            c.env["ESSAI_JOURS"] = str(jours)
            bureau = c.ouvrir_bureau(f"{jours} jours plus tard")
            boite.verifie(vu(bureau, "menage")["jours"] == jours, f"{jours} jours plus tard, son ménage tourne")
            f.pareil(f"{jours} jours plus tard, bureau 0.3")
            if jours == 61:
                bureau.croix("le bureau, 61 jours plus tard")
        f.jeu = c.jouer(bureau, f.v.place, "de retour dans le jeu")
        f.ici("Léa", "woman", "63 jours plus tard")
        f.pareil(f"63 jours plus tard, à l'accueil de la {ICI}")
        f.ferme("à la fin")
        f.v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("personnes-versions", [ICI], attend="0.1.4.1", court="v")
def personnes_versions(version, boite):
    """La vraie 0.1.4, puis les vraies 0.1.3.11 et 0.1.3.10, dans la même instance : elles ne voient que la première personne, et changent ses réglages."""
    with chez(boite) as c:
        f = Famille(c)
        f.ferme("tout est fait")
        f.garde()
        premier = "fox"
        for ancienne, suivant in zip(ANCIENNES, ("turtle", "rabbit", "man")):
            f.jeu, _ = f.v.ouvre(ancienne, monde=False)
            etat = f.jeu.demande("etat")
            boite.verifie(etat["personnage"] == premier, f"en {ancienne} : les réglages de la première personne ({etat['personnage']})")
            lignes = [l["nom"] for l in f.jeu.demande("mondes")["lignes"]]
            boite.verifie(lignes == ["Plage"], f"en {ancienne} : les mêmes mondes {lignes}")
            f.jeu.demande("personne_regler", personnage=suivant)
            f.ferme(f"joué en {ancienne}")
            f.pareil(f"après la {ancienne}")
            f.jeu, _ = f.v.ouvre(ICI, monde=False)
            f.ici("Léa", "woman", f"de retour en {ICI} après la {ancienne}")
            f.jeu.demande("personne_choisir", nom="Première personne")
            f.ici("Première personne", suivant, "la première personne a gardé ce qui y a été changé")
            f.jeu.demande("personne_choisir", nom="Léa")
            f.ferme(f"de retour en {ICI}, après la {ancienne}")
            f.avant, premier = f.autres(), suivant
        f.v.bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("personnes-coupees", [ICI], attend="0.1.4.1", court="c")
def personnes_coupees(version, boite):
    """Arrêté d'un coup, comme une coupure de courant : pendant une création, puis pendant un changement."""
    with chez(boite) as c:
        f = Famille(c, jetes=False)
        f.ferme("tout est fait")
        f.v.bureau.croix("le bureau")
        personnes = f.reglages / "personnes"

        def coupe(ms, faire, signe, **mots):
            """Demandé, puis arrêté tant de millisecondes après le premier signe sur le disque."""
            avant, debut = signe(), time.time()
            f.jeu.demande(faire, attendre=False, **mots)
            while signe() == avant and f.jeu.vivant() and time.time() - debut < 20:
                pass
            time.sleep(ms / 1000)
            arreter(boite, f.jeu.numero)
            f.jeu.fini(f"arrêté pendant « {faire} », {ms} ms")

        def ouvre(quand):
            f.jeu = c.ouvrir_jeu(f.v.place, ICI, quand)
            return vu(f.jeu, "personnes")
        connues = {p["name"]: p["id"] for p in ouvre("avant les coupures")["toutes"]}
        faites = 0
        for ms in MOMENTS:
            nom = f"N{ms}"
            coupe(ms, "personne_creer", lambda: sorted(p.name for p in personnes.iterdir()), nom=nom)
            dit = ouvre(f"création coupée à {ms} ms")
            nouvelles = {p["name"]: p["id"] for p in dit["toutes"] if p["name"] not in connues}
            entiere = all((personnes / n / "video" / "affichage-et-qualite.json").exists() and (personnes / n / "personne.json").exists() for n in nouvelles.values())
            boite.verifie(set(nouvelles) <= {nom} and entiere, f"création coupée à {ms} ms : {'personne, comme avant' if not nouvelles else 'là, entière'}")
            faites += len(nouvelles)
            connues |= nouvelles
            boite.verifie(next(p["name"] for p in dit["toutes"] if p["now"]) == "Léa", f"et « Léa » joue toujours ({ms} ms)")
        boite.note(f"{len(MOMENTS)} créations coupées, {faites} finies juste avant")
        f.jeu.demande("personne_creer", nom="Après")
        restes = [p.name for p in personnes.iterdir() if p.name.startswith(".")]
        boite.verifie(not restes, f"la création suivante enlève les restes {restes or ''}".strip())
        voulus, qui = f.personnages(), "Léa"
        attendus = {"Léa": "woman", "Première personne": "fox"}
        for ms in MOMENTS:
            vers = "Première personne" if qui == "Léa" else "Léa"
            coupe(ms, "personne_choisir", lambda: quand_ecrite(personnes / "personnes.json"), nom=vers)
            dit = ouvre(f"changement coupé à {ms} ms")
            qui = next(p["name"] for p in dit["toutes"] if p["now"])
            boite.verifie(qui in attendus and dit["personnage"] == attendus[qui], f"changement coupé à {ms} ms : « {qui} » joue, avec son personnage ({dit['personnage']})")
            boite.verifie(f.personnages() == voulus, f"et chacun garde le sien ({ms} ms)")
        f.jeu.croix("à la fin")
        # Le gardien rouvre le bureau : fermé aussi, rien ne reste derrière l'essai.
        c.retour_au_bureau("à la fin").croix("le bureau, à la fin")
        c.erreurs("à la fin")
