# Partie 11 du banc (essais.py --partie 11), 0.1.4 : ce que la 0.1.4 ajoute chez le joueur, devant les VRAIS programmes déjà publiés, qui ne le connaissent pas : OrbMeka Bureau 0.3 et
# la 0.1.3.11. Rien n'est montré, remis, changé ni effacé. Fabriquer d'abord le jeu, comme pour la partie 10 (raccourcis.py, qui prête ses outils : pilote.gd, Chez).
# Le nouveau : dans la Poubelle, « contenu-du-jeu » (pinceau, sauvegarde de partie, qualité vidéo : #521, #196, #488) ; dans l'instance, sauvegardes-de-partie/ et parametres/video/qualites/ ;
# dans un monde, temps.json (#456), inventaire-repris.json et objets-inconnus.json (#260) ; LISEZ-MOI.txt, texte n° 7.
# - « bureau-ignore » : le bureau 0.3 : Poubelle, Stockage (et son cache vidé), « Réparer », « Tout sauvegarder » ; puis 61 et 63 jours plus tard.
# - « menage-ignore » : l'instance passe en 0.1.3.11, 61 et 63 jours plus tard : son ménage à l'accueil ; la Poubelle vidée par le bureau 0.3 ; puis le retour en 0.1.4.
# Preuve que le ménage tourne vraiment : à chaque fois, un monde ordinaire est annoncé, puis effacé. L'horloge avancée (ESSAI_JOURS) : le « clock » de trash_bin.gd, fait pour les essais.
import zipfile

from banc import *
from raccourcis import PUBLIEE, ICI, chez

NOMS_ICI = ["bureau-ignore", "menage-ignore"]
JEU = "OrbMeka-bureau/applications/poubelle/contenu-du-jeu/"
BAC = "OrbMeka-bureau/applications/poubelle/contenu/"
LISEZ = "OrbMeka-bureau/LISEZ-MOI.txt"
# Ce qu'un joueur verrait à l'écran si l'un d'eux y était. La sauvegarde a le nom de son monde.
NOMS_JETES = ("Couloir", "Nuit bleue")

# Des demandes de plus pour pilote.gd ; ce qu'elles ont vu est dans « dit_avant ».
PLUS = '''
func _more(action: Dictionary) -> String:
	var bin: GDScript = load("res://scripts/launcher/trash_bin.gd")
	match str(action.faire):
		"menage":
			var start: GDScript = load("res://scripts/launcher/start_screen.gd")
			if not await wait_for(func() -> bool: return start._tidied, 30000):
				return "le ménage n'a pas tourné"
			said = JSON.stringify({"jours": bin.clock / bin.DAY})
		"poubelle":
			var page := await _bin_page()
			said = JSON.stringify({"lignes": page.rows.values().map(func(row: Dictionary) -> Array: return [row.item.kind, row.item.name]), "mots": words(page)})
		"vider":
			var page := await _bin_page()
			page.ask_empty()
			await frames(2)
			if not press(page.questions, "Tout effacer"):
				return "pas de question : %s" % [words(page.questions)]
			await wait_for(func() -> bool: return not page.busy)
			await frames(5)
			said = JSON.stringify({"lignes": page.rows.size(), "mots": words(page)})
			return page.wrong
		"stockage", "cache":
			screen().open("storage")
			var page: Control = screen().storage_page
			await wait_for(func() -> bool: return not page.found.is_empty() and page._worker == null)
			if action.faire == "cache":
				page.ask_cache()
				await frames(2)
				if not press(page.questions, "Vider le cache"):
					return "pas de question : %s" % [words(page.questions)]
				await wait_for(func() -> bool: return not page.busy and page._worker == null)
			var seen := {}
			for part: String in load("res://scripts/launcher/storage.gd").PARTS:
				if not page.tiles.has(part):
					continue
				page.choose(part)
				for box: Button in page.lists.find_children("*", "Button", true, false):
					if box.toggle_mode:
						box.button_pressed = true
				await frames(2)
				seen[part] = words(page.lists)
			said = JSON.stringify({"tailles": page.found.parts, "listes": seen, "dit": page.status.text})
		"reparer", "reparer_tout":
			screen().open_options("repair")
			var page: Control = screen().option_pages.repair
			if action.faire == "reparer":
				page.look()
			else:
				page.fix()
			await frames(2)
			if not await wait_for(func() -> bool: return not page.working):
				return "Réparer n'a pas fini"
			await frames(5)
			said = JSON.stringify({"lignes": page.shown.map(func(each: Dictionary) -> Array: return [each.where, each.words, each.why, each.can, each.get("done")]), "mots": words(page)})
		"zip":
			var zips: GDScript = load("res://scripts/launcher/zip_backup.gd")
			var wrong: String = zips.set_place(action.la)
			var made: String = zips.make() if wrong.is_empty() else ""
			said = JSON.stringify({"zip": made})
			return wrong if not wrong.is_empty() else zips.last_error
		"jeter_du_jeu":
			# Les vraies fonctions du jeu, dans son instance ; le bouton du menu des pinceaux : tests/pinceau_menu_test.gd.
			var data := "user://"
			var wrong := []
			if not bin.put_brush(data, {"nom": "Couloir", "forme": "pave", "tailles": {"pave": {"x": 4, "y": 5, "z": 8}}}, "Mines"):
				wrong.append("pinceau : " + bin.last_error)
			if not bin.put_quality(data, data.path_join("parametres/video/qualites/Portable/Nuit bleue.json"), {"nom": "Nuit bleue", "dossier": "Portable"}):
				wrong.append("qualité : " + bin.last_error)
			if not bin.put_save(data, data.path_join(action.sauvegarde), {"monde": "Plage", "id": action.id, "version": state().version}):
				wrong.append("sauvegarde : " + bin.last_error)
			return ", ".join(wrong)
		_:
			return "inconnu : %s" % action.faire
	return ""

func _bin_page() -> Control:
	screen().open("trash")
	var page: Control = screen().trash_page
	await frames(5)
	await wait_for(func() -> bool: return not page.busy and not page._measuring)
	return page
'''


def piloter(c):
    """Le pilote de la partie 10, avec les demandes d'ici, et l'horloge."""
    texte = c.pilote.read_text(encoding="utf-8")
    for avant, apres in (('\t\t_:\n\t\t\treturn "inconnu : %s" % action.faire\n', "\t\t_:\n\t\t\treturn await _more(action)\n"),
                         ("func _ready() -> void:\n", 'func _ready() -> void:\n\tif OS.has_environment("ESSAI_JOURS"):\n\t\tload("res://scripts/launcher/trash_bin.gd").clock = int(OS.get_environment("ESSAI_JOURS")) * 86400\n')):
        assert texte.count(avant) == 1, avant
        texte = texte.replace(avant, apres)
    c.pilote.write_text(texte + PLUS, encoding="utf-8", newline="\n")


def vu(vrai, faire, **mots):
    return json.loads(vrai.demande(faire, **mots)["dit_avant"] or "{}")


class Joueur:
    """Une instance en 0.1.4, faite par le bureau 0.3 et jouée par le vrai jeu : trois mondes, dont un à la Poubelle, et tout ce que la 0.1.4 ajoute."""
    def __init__(self, c, jetes=("Autre", )):
        self.c, self.boite = c, c.boite
        piloter(c)
        # « Réparer » cherche son raccourci sur le Bureau de Windows ; sans ces dossiers dans le faux compte, le moteur écrit une erreur que personne n'aurait chez lui.
        for nom in ("Desktop", "Documents", "Downloads"):
            sur(c.boite.place / "Utilisateur" / nom).mkdir(exist_ok=True)
        self.place = c.instances / "Nouvelle"
        bureau = c.ouvrir_bureau()
        bureau.demande("instance_creer", nom="Nouvelle", version=ICI)
        c.poser_jeu(self.place, ICI)
        bureau.croix("le bureau, l'instance faite")
        jeu = c.ouvrir_jeu(self.place, ICI)
        for n, nom in enumerate(("Plage", *jetes)):
            jeu.demande("creer", nom=nom, graine=42 + n)
            jeu.demande("changer", x=10, z=10)
            jeu.demande("quitter_monde")
            jeu.demande("attendre_repos")
        self.monde = self.place / "mondes" / "Plage"
        self.id = lire(self.monde / "monde.json")["id"]
        # Une sauvegarde de partie refaite en entier, comme juste avant la Poubelle ; une autre qui reste, avec ses morceaux.
        saves = f"sauvegardes-de-partie/{self.id}"
        shutil.copytree(self.monde, sur(self.place / saves / "7"))
        ecrire(self.place / saves / "7" / "sauvegarde.json", {"format": 1, "fichiers": {"monde.json": "abc"}})
        ecrire(self.place / saves / "8" / "sauvegarde.json", {"format": 1, "fichiers": {"monde.json": "abc"}})
        ecrire(self.place / saves / "contenu" / "abc", lire(self.monde / "monde.json"))
        for nom in ("Portable/Nuit bleue", "Portable/Soir"):
            ecrire(self.place / "parametres" / "video" / "qualites" / f"{nom}.json", {"version": 1, "nom": nom.split("/")[1], "reglages": {}})
        jeu.demande("jeter_du_jeu", sauvegarde=f"{saves}/7", id=self.id)
        for nom in jetes:
            jeu.demande("jeter", nom=nom)
        jeu.croix("le jeu")
        c.retour_au_bureau("le jeu fermé").croix("le bureau revenu")
        c.lire_journaux("tout est fait")
        ecrire(self.monde / "inventaire-repris.json", {"format": 1, "inventaire": [{"objet": "baton", "nombre": 3}]})
        ecrire(self.monde / "objets-inconnus.json", {"format": 1, "objets": [{"objet": "aimant", "nombre": 1}]})
        ici = c.donnees / LISEZ
        texte = ici.read_text(encoding="utf-8")
        # Le n° 7 est celui de la 0.1.4 ; une version d'après en a un plus grand.
        if "(texte n° 6)" not in texte:
            self.boite.verifie("contenu-du-jeu" in texte and "sauvegardes-de-partie" in texte, f"LISEZ-MOI.txt, {texte.strip().splitlines()[-1]}, écrit par la {ICI} elle-même")
        else:
            # Un jeu fabriqué avant ce texte : le numéro à la main.
            sur(ici).write_text(texte.replace("(texte n° 6)", "(texte n° 7)"), encoding="utf-8", newline="\n")
            self.boite.note("LISEZ-MOI.txt : le numéro 7 mis à la main, le jeu fabriqué est d'avant ce texte")
        self.avant = self.nouveau()
        self.heure = ici.stat().st_mtime_ns
        genres = sorted(lire(f)["genre"] for f in (c.donnees / JEU).rglob(".poubelle.json"))
        self.boite.verifie(genres == ["pinceau", "qualite", "sauvegarde"] and (self.monde / "temps.json").exists() and len(self.avant) > 15, f"la {ICI} a mis dans la Poubelle : {genres} ; {len(self.avant)} fichiers nouveaux suivis")
        self.boite.verifie(self.jetes() == sorted(jetes), f"et des mondes ordinaires, à leur place d'avant {self.jetes()}")

    def nouveau(self):
        """{fichier: empreinte} de tout ce que la 0.1.4 ajoute ; dans les mondes, seulement « Plage » : les autres vont et viennent de la Poubelle."""
        ici = self.place.relative_to(self.c.donnees).as_posix() + "/"
        return {k: v for k, v in self.c.photo().items() if k.startswith((JEU, ici + "sauvegardes-de-partie/", ici + "parametres/video/")) or k == LISEZ
                or k.endswith(("/temps.json", "/inventaire-repris.json", "/objets-inconnus.json")) and k.startswith(ici + "mondes/Plage/")}

    def pareil(self, quand):
        vus = {k: v for k, v in changes(self.avant, self.nouveau()).items() if v}
        self.boite.verifie(not vus, f"{quand} : les {len(self.avant)} fichiers nouveaux sont pareils à l'octet {vus or ''}".strip())
        heure = (self.c.donnees / LISEZ).stat().st_mtime_ns
        self.boite.verifie(heure == self.heure, f"{quand} : LISEZ-MOI.txt n'a pas été récrit")

    def notes(self):
        return {lire(f)["nom"]: lire(f) for f in (self.c.donnees / BAC).glob("*/.poubelle.json")}

    def jetes(self):
        return sorted(self.notes())

    def mondes(self, voulus, quand):
        vus = sorted(mondes_du_disque(self.place / "mondes"))
        self.boite.verifie(vus == sorted(voulus), f"{quand} : ses mondes {vus}")

    def rien_de_nouveau(self, mots, quand):
        texte = json.dumps(mots, ensure_ascii=False)
        vus = [n for n in (*NOMS_JETES, "contenu-du-jeu", "sauvegardes-de-partie", "qualites", "temps.json", "inventaire-repris", "objets-inconnus", "Soir") if n in texte]
        self.boite.verifie(not vus, f"{quand} : rien de la 0.1.4 à l'écran {vus or ''}".strip())

    def poubelle(self, bureau, voulus, quand):
        """Ce que sa page montre."""
        dit = vu(bureau, "poubelle")
        self.boite.verifie(sorted(map(tuple, dit["lignes"])) == sorted(("monde", n) for n in voulus), f"{quand} : la Poubelle montre {dit['lignes']}")
        self.rien_de_nouveau(dit["mots"], f"{quand}, la Poubelle")

    def plus_tard(self, jours):
        self.c.env["ESSAI_JOURS"] = str(jours)


@essai("bureau-ignore", [ICI], court="ni")
def bureau_ignore(version, boite):
    """Le vrai OrbMeka Bureau 0.3, partout où il regarde ou efface."""
    with chez(boite) as c:
        j = Joueur(c, ("Autre", "Encore"))
        bureau = c.ouvrir_bureau()
        vu(bureau, "menage")
        j.pareil("bureau 0.3 ouvert, son ménage fait")
        j.poubelle(bureau, ["Autre", "Encore"], "bureau 0.3")
        dit = vu(bureau, "stockage")
        j.rien_de_nouveau(dit["listes"], "Stockage")
        boite.note(f"Stockage 0.3, Poubelle : {dit['tailles']['trash']} octets, sans « contenu-du-jeu » ({sum(f.stat().st_size for f in long(c.donnees / JEU).rglob('*') if f.is_file())} octets, comptés dans le total)")
        dit = vu(bureau, "cache")
        j.pareil(f"Stockage ouvert, son cache vidé (« {dit['dit']} »)")
        dit = vu(bureau, "reparer")
        boite.verifie(dit["lignes"] == [], f"« Réparer » ne trouve rien à dire {dit['lignes'] or ''}".strip())
        j.rien_de_nouveau(dit["mots"], "« Réparer »")
        # Un vrai problème à côté : il le répare sans toucher au reste.
        fiche = j.monde / "statistiques.json"
        entier = fiche.read_bytes()
        fiche.with_name("statistiques.json.tmp").write_bytes(entier)
        fiche.write_bytes(b"\0" * len(entier))
        vieux = time.time() - 3600
        os.utime(fiche.with_name("statistiques.json.tmp"), (vieux, vieux))
        dit = vu(bureau, "reparer")
        boite.verifie(len(dit["lignes"]) == 1 and dit["lignes"][0][3], f"un fichier abîmé exprès : trouvé, et lui seul {[l[1] for l in dit['lignes']]}")
        vu(bureau, "reparer_tout")
        boite.verifie(fiche.read_bytes() == entier, "« Tout réparer » : il est revenu")
        j.pareil("« Réparer », fait")
        la = boite.place / "zips"
        sur(la).mkdir()
        fait = vu(bureau, "zip", la=la.as_posix())["zip"]
        with zipfile.ZipFile(fait) as z:
            noms_ = z.namelist()
        j.pareil("« Tout sauvegarder », fait")
        dedans_ = {quoi: sum(quoi in n for n in noms_) for quoi in ("contenu-du-jeu/", "sauvegardes-de-partie/", "qualites/", "Plage/temps.json", "Plage/inventaire-repris.json", "Plage/objets-inconnus.json")}
        boite.verifie(all(dedans_.values()), f"et le zip les a tous : {dedans_}")
        bureau.demande("reprendre", nom="Encore")
        j.mondes(["Encore", "Plage"], "« Encore » remis à sa place")
        j.pareil("« Encore » remis")
        bureau.croix("le bureau 0.3")
        c.lire_journaux("le bureau 0.3")
        j.plus_tard(61)
        bureau = c.ouvrir_bureau("61 jours plus tard")
        jours = vu(bureau, "menage")["jours"]
        boite.verifie(jours == 61 and j.notes().get("Autre", {}).get("annonce"), f"{jours} jours plus tard : « Autre », un monde ordinaire, est annoncé")
        j.pareil("61 jours plus tard, bureau 0.3")
        j.poubelle(bureau, ["Autre"], "61 jours plus tard")
        bureau.croix("le bureau, 61 jours plus tard")
        j.plus_tard(63)
        bureau = c.ouvrir_bureau("63 jours plus tard")
        vu(bureau, "menage")
        boite.verifie(j.jetes() == [], f"63 jours plus tard : « Autre » est effacé pour de bon {j.jetes() or ''}".strip())
        j.pareil("63 jours plus tard, bureau 0.3")
        j.poubelle(bureau, [], "63 jours plus tard")
        bureau.croix("le bureau, 63 jours plus tard")
        j.mondes(["Encore", "Plage"], "à la fin")
        boite.verifie((c.instances / "Nouvelle" / "mondes" / "Encore" / "temps.json").exists(), "« Encore », revenu de la Poubelle, a toujours son heure (temps.json)")
        # Pourquoi un dossier à part : la même sauvegarde dans « contenu », même un dossier plus bas, serait un monde à remettre, en double.
        sauvegarde = next(f.parent for f in (c.donnees / JEU).glob("*/.poubelle.json") if lire(f)["genre"] == "sauvegarde")
        shutil.copytree(sauvegarde, sur(c.donnees / BAC / "77" / "OrbMeka Bureau 0.3 ou plus"), ignore=shutil.ignore_patterns(".poubelle.json"))
        shutil.copyfile(sauvegarde / ".poubelle.json", sur(c.donnees / BAC / "77" / ".poubelle.json"))
        bureau = c.ouvrir_bureau("la sauvegarde dans « contenu »")
        lignes = vu(bureau, "poubelle")["lignes"]
        boite.verifie(any(genre == "monde" for genre, _ in lignes), f"mise exprès dans « contenu », le bureau 0.3 prend la sauvegarde pour un monde {lignes} : d'où « contenu-du-jeu », à côté")
        bureau.croix("le bureau, à la fin")
        c.erreurs("à la fin")


@essai("menage-ignore", [ICI], court="nm")
def menage_ignore(version, boite):
    """La vraie 0.1.3.11, à son accueil, des mois plus tard ; la Poubelle vidée par le bureau 0.3 ; puis la 0.1.4 de nouveau."""
    with chez(boite) as c:
        j = Joueur(c)
        j.plus_tard(61)
        bureau = c.ouvrir_bureau()
        c.poser_jeu(j.place, PUBLIEE)
        jeu, questions = c.passer(bureau, j.place, PUBLIEE, f"en {PUBLIEE}")
        vu(jeu, "menage")
        boite.verifie(lire(j.place / "instance.json")["version"] == PUBLIEE, f"l'instance est passée en {PUBLIEE} {questions}")
        boite.verifie(j.notes().get("Autre", {}).get("annonce"), "61 jours plus tard : « Autre » est annoncé")
        j.pareil(f"à l'accueil de la {PUBLIEE}, 61 jours plus tard")
        etat = jeu.demande("mondes")
        boite.verifie([l["nom"] for l in etat["lignes"]] == ["Plage"], f"« Mes mondes » de la {PUBLIEE} : {[l['nom'] for l in etat['lignes']]}, aucune sauvegarde prise pour un monde")
        jeu.croix(f"la {PUBLIEE}")
        c.retour_au_bureau(f"après la {PUBLIEE}").croix("le bureau revenu")
        c.lire_journaux(f"la {PUBLIEE}")
        j.plus_tard(63)
        jeu = c.ouvrir_jeu(j.place, PUBLIEE, "63 jours plus tard")
        vu(jeu, "menage")
        boite.verifie(j.jetes() == [], f"63 jours plus tard, la {PUBLIEE} a effacé « Autre » {j.jetes() or ''}".strip())
        j.pareil(f"à l'accueil de la {PUBLIEE}, 63 jours plus tard")
        # Un monde jeté par la 0.1.3.11, puis toute la Poubelle vidée par le bureau.
        jeu.demande("creer", nom="Jeté", graine=5)
        jeu.demande("quitter_monde")
        jeu.demande("attendre_repos")
        jeu.demande("jeter", nom="Jeté")
        jeu.croix(f"la {PUBLIEE}, 63 jours plus tard")
        bureau = c.retour_au_bureau("63 jours plus tard")
        j.poubelle(bureau, ["Jeté"], f"après la {PUBLIEE}")
        dit = vu(bureau, "vider")
        boite.verifie(dit["lignes"] == 0 and j.jetes() == [], "« Tout vider » : « Jeté » est effacé")
        j.pareil("« Tout vider », par le bureau 0.3")
        # De retour en 0.1.4 : elle seule s'en occupe.
        jeu, questions = c.passer(bureau, j.place, ICI, f"de retour en {ICI}")
        vu(jeu, "menage")
        etats = {lire(f)["genre"]: bool(lire(f).get("annonce")) for f in (c.donnees / JEU).glob("*/.poubelle.json")}
        boite.verifie(etats == {"sauvegarde": True, "pinceau": False, "qualite": False}, f"de retour en {ICI}, 63 jours plus tard : seule la sauvegarde de partie est annoncée {etats}")
        jeu.croix(f"la {ICI}")
        c.retour_au_bureau(f"après la {ICI}").croix("le bureau revenu")
        j.plus_tard(65)
        jeu = c.ouvrir_jeu(j.place, ICI, "65 jours plus tard")
        vu(jeu, "menage")
        restent = sorted(lire(f)["genre"] for f in (c.donnees / JEU).glob("*/.poubelle.json"))
        boite.verifie(restent == ["pinceau", "qualite"], f"65 jours plus tard, la {ICI} l'a effacée ; le reste attend un bureau qui sait le montrer {restent}")
        j.mondes(["Plage"], "à la fin")
        jeu.croix(f"la {ICI}, à la fin")
        c.retour_au_bureau("à la fin").croix("le bureau, à la fin")
        c.erreurs("à la fin")
