extends SceneTree
# 0.1.3.6 (demande de l'utilisateur) : les fichiers rangés par une version future, puis cette version-ci rouverte. Elle ne change plus une fois publiée : ce
# qu'elle ne connaît pas doit rester, et « Mon jeu » ne doit jamais être remplacée par une neuve, vide. Tout dans un dossier d'essai.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Library = preload("res://scripts/launcher/launcher_library.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const Brush = preload("res://scripts/player/brush.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")

var checks := 0
var failures := 0
var trial := ""
var trial_name := "vf%d" % OS.get_process_id()
var usual_root := Launcher.root

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func put(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

func json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(text(path))
	return data if data is Dictionary else {}

# {fichier: empreinte}, sans passer par un lien, ni les petits fichiers « ouverte-… » du programme ouvert.
func files(place: String, inside := "") -> Dictionary:
	var result := {}
	for name: String in Folders.names_in(place.path_join(inside), true):
		if not name.begins_with(Folders.OPEN_FILE + "-"):
			result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
	for name: String in Folders.names_in(place.path_join(inside)):
		if not Instances._is_link(place.path_join(inside).path_join(name)):
			result.merge(files(place, inside.path_join(name)))
	return result

func forget() -> void:
	Instances._stay_in("")
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances._stuck = {}
	Instances._brought = false
	Instances.last_error = ""
	Instances.alone = false
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""

func open_program(base: String) -> void:
	forget()
	OS.set_environment("APPDATA", base.get_base_dir().get_base_dir().replace("/", "\\"))
	Instances.begin()

func _run() -> void:
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	# Seul OrbMeka ouvert : celui-ci, même si le joueur joue pendant les tests.
	Repair.running = func() -> Dictionary: return {}
	Repair.young = -1.0
	_check_settings()
	_check_brushes()
	if Launcher.supported():
		_check_friendly()
		_check_closed()
		_check_mine_newer()
		_check_copied_mine()
		_check_thrown_away()
		_check_moved_away()
		_check_bin()
	else:
		print("(instances: Windows only)")
	forget()
	# Laissée là, cette fonction plante le moteur quand il se ferme.
	Repair.running = Callable()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d version future checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Un joueur de la 0.1.3.6, avec un monde dans « Mon jeu », puis ce qu'une version future y a ajouté.
func player(name: String, layout: Dictionary, desk: Dictionary) -> String:
	forget()
	var base := trial.path_join(name).path_join(Instances.TAIL).get_base_dir()
	put(base.path_join("OrbMeka/worlds.json"), JSON.stringify({"version": 1, "worlds": []}))
	open_program(base)
	var mine := Instances.here
	check(mine.get_file() == "Mon jeu", "« Mon jeu » is made")
	forget()
	put(mine.path_join("mondes/Lac/monde.json"), JSON.stringify({"id": "a1", "nom": "Lac", "graine": 5, "nouveau": "gardé"}))
	put(mine.path_join("mods/Arbres/mod.json"), "un mod")
	put(mine.path_join("mondes/dossier.json"), JSON.stringify({"format": 1, "couleur": "vert"}))
	put(mine.path_join(Instances.NOTE), JSON.stringify(json(mine.path_join(Instances.NOTE)).merged({"joueur": "un pseudo", Instances.OLD_WORLDS_KEY: "copies"}).merged(layout, true)))
	put(base.path_join("OrbMeka-bureau/applications/joueurs/liste.json"), "des joueurs")
	put(base.path_join("OrbMeka-bureau/LISEZ-MOI.txt"), "Plus de dossiers. (texte n° 9)")
	put(base.path_join("OrbMeka-bureau/organisation.json"), JSON.stringify(json(base.path_join("OrbMeka-bureau/organisation.json")).merged({"autre": "gardé"}).merged(desk, true)))
	return base

# Les numéros ont monté, mais la version future a noté que celle-ci n'y abîme rien : tout marche, et rien de nouveau ne se perd.
func _check_friendly() -> void:
	var story := [{"date": "2026-12-26 10:00:00", "jeu": "0.1.3.6", "organisation": 1}, {"date": "2027-05-01 10:00:00", "jeu": "0.2.0", "organisation": 5}]
	var base := player("a", {"rangement": 4, Instances.READABLE: 1}, {"organisation": 5, Instances.READABLE: 1, "historique": story})
	var desk := base.path_join("OrbMeka-bureau")
	var before := files(desk)
	open_program(base)
	var mine := Instances.here
	check(mine.get_file() == "Mon jeu" and Instances.news.is_empty() and Folders.names_in(Instances.root) == ["Mon jeu"], "opened as usual: " + Instances.news)
	var after := files(desk)
	var changed := before.keys().filter(func(name: String) -> bool: return after.get(name) != before[name] and name.get_file() != Instances.CHOICE)
	check(changed.is_empty(), "nothing it had written changed: %s" % [changed])
	Instances._note(mine, {"version": Launcher.current_version()})
	var note := json(mine.path_join(Instances.NOTE))
	check(note.joueur == "un pseudo" and note.rangement == 4.0 and note[Instances.READABLE] == 1.0, "its card is written again with what this version does not know")
	Folders.set_property(mine, "", {"protege": true})
	check(json(mine.path_join("mondes/dossier.json")).get("couleur") == "vert", "a folder of worlds too")
	put(Launcher.notes_folder().path_join(Library.FILE), JSON.stringify({"jouees": ["0.1.3.6"], "enregistrees": {}, "dossiers": [], "favoris": ["0.2.0"]}))
	var library := Library.new()
	library.add_folder("À moi")
	check(json(Library.path()).get("favoris") == ["0.2.0"] and json(Library.path()).dossiers == ["À moi"], "its library too")
	# La Poubelle marche, et emporte les nouveaux dossiers.
	var other := Instances.create("", "À jeter", Launcher.current_version())
	put(other.path_join("mods/a.txt"), "un mod")
	check(Bin.put_instance(other) and Bin.items().size() == 1, "the Poubelle works: " + Bin.last_error)
	check(not Bin.restore(Bin.items()[0].id).is_empty() and text(other.path_join("mods/a.txt")) == "un mod", "and gives back the new folders too: " + Bin.last_error)
	check(json(desk.path_join("organisation.json")).historique.size() == 2, "the story of the folders stays the same")
	# « Réparer » ne prend pas une nouveauté pour un dégât ; « Tout sauvegarder » l'emporte.
	put(mine.path_join("parametres/mods.json"), "{\"nouveau\": 1}")
	put(mine.path_join("mondes/Lac/villages.json"), "{\"nouveau\": 1}")
	put(mine.path_join("mondes/Lac/zones/zone_0_0_0.v9"), "nouveau")
	var worlds := files(desk)
	var found := Repair.look()
	var said := found.map(func(problem: Dictionary) -> String: return str(problem.get("text", problem)))
	Repair.fix(found)
	var fixed := files(desk)
	var touched := worlds.keys().filter(func(name: String) -> bool: return fixed.get(name) != worlds[name])
	check(touched.is_empty(), "« Réparer » leaves everything new as it is: %s (%s)" % [touched, said])
	var copy := Backup.make()
	check(not copy.is_empty(), "everything is saved: " + Backup.last_error)
	if not copy.is_empty():
		var kept := files(copy).keys()
		check(["mods/Arbres/mod.json", "mondes/Lac/villages.json", "parametres/mods.json", "applications/joueurs/liste.json"].all(func(name: String) -> bool: return kept.any(func(each: String) -> bool: return each.ends_with(name))), "with the new folders too: %s" % [kept.size()])

# Rangé autrement, sans cette note : tout reste tel quel, et c'est dit.
func _check_closed() -> void:
	var base := player("b", {"rangement": 2}, {"organisation": 2})
	var before := files(base)
	for time in range(2):
		open_program(base)
		check(Instances.here.is_empty() and Instances.after == "instances" and Instances.news.contains("version plus récente") and Instances.news.contains("Tes mondes y sont toujours"), "said on the page: " + Instances.news)
		check(Folders.names_in(Instances.root) == ["Mon jeu"], "never a new one, empty, in its place: %s" % [Folders.names_in(Instances.root)])
	check(Backup.make().is_empty() and Backup.last_error == Instances.BUREAU_TOO_NEW, "a backup that could miss something is refused: " + Backup.last_error)
	check(not Bin.put_instance(Instances.root.path_join("Mon jeu")), "nothing goes to the Poubelle")
	var found := Repair.look()
	Repair.fix(found)
	var after := files(base)
	var changed := before.keys().filter(func(name: String) -> bool: return after.get(name) != before[name] and name.get_file() != Instances.CHOICE)
	check(changed.is_empty(), "every file is the same, « Réparer » included: %s" % [changed])

# Seulement « Mon jeu ».
func _check_mine_newer() -> void:
	var base := player("c", {"rangement": 2}, {})
	var mine := base.path_join("OrbMeka-bureau/instances/Mon jeu")
	var before := files(mine)
	open_program(base)
	check(Instances.here.is_empty() and Instances.news.contains("« Mon jeu » a été rangée par une version plus récente") and Folders.names_in(Instances.root) == ["Mon jeu"], "said, and not replaced: " + Instances.news)
	check(Instances.make_default().is_empty() and files(mine) == before, "asked again by a button: the same, untouched")
	# Ni renommée, ni rangée ailleurs, même avec son dossier : cette version plus récente a pu noter son adresse.
	var shelf := Instances.create_folder("", "Rangées")
	var refused := func(done: String, there: String, label: String) -> void: check(done.is_empty() and Instances.last_error.contains("version plus récente") and files(there) == before, "%s: %s" % [label, Instances.last_error])
	refused.call(Instances.rename(mine, "Autre"), mine, "renamed: refused")
	refused.call(Instances.move_to(mine, shelf), mine, "put in a folder: refused")
	DirAccess.rename_absolute(mine, shelf.path_join("Mon jeu"))
	refused.call(Instances.rename(shelf, "Ailleurs"), shelf.path_join("Mon jeu"), "its folder renamed: refused")
	DirAccess.rename_absolute(shelf.path_join("Mon jeu"), mine)
	check(Instances.rename(shelf, "Vides").get_file() == "Vides", "an empty folder may: " + Instances.last_error)
	# Sa fiche coupée dit encore les deux numéros.
	put(mine.path_join(Instances.NOTE), '{"rangement": 2, "lisible_des": 1, "%s": true, "version": "%s", "crea' % [Instances.MINE_KEY, Launcher.current_version()])
	check(not Instances.too_new(mine) and Instances._is_marked(mine), "its card cut by a power failure still tells both numbers")

# Pareil, et le joueur avait copié « Mon jeu » dans l'explorateur : la copie, plus vieille, ne s'ouvre pas à sa place.
func _check_copied_mine() -> void:
	var base := player("f", {}, {})
	var mine := base.path_join("OrbMeka-bureau/instances/Mon jeu")
	var copy := mine + " - Copie"
	for name: String in files(mine):
		put(copy.path_join(name), text(mine.path_join(name)))
	put(mine.path_join(Instances.NOTE), JSON.stringify(json(mine.path_join(Instances.NOTE)).merged({"rangement": 2}, true)))
	var before := [files(mine), files(copy)]
	for time in range(2):
		open_program(base)
		check(Instances.here.is_empty() and Instances.after == "instances" and Instances.news.contains("« Mon jeu » a été rangée par une version plus récente") and Folders.names_in(Instances.root).size() == 2, "its copy is not opened in its place, and it is said: " + Instances.news)
	check(json(base.path_join(Instances.FOLDER).path_join(Instances.CHOICE)).mon_jeu == "Mon jeu" and [files(mine), files(copy)] == before, "« Mon jeu » is still the same one, both untouched")
	forget()
	put(mine.path_join(Instances.NOTE), JSON.stringify(json(mine.path_join(Instances.NOTE)).merged({"rangement": 1}, true)))
	open_program(base)
	check(Instances.here == mine, "readable again: it opens as usual")

# La Poubelle est d'une version future : une instance qui ne peut pas y aller garde ses versions du jeu.
func _check_thrown_away() -> void:
	var base := player("g", {}, {})
	open_program(base)
	var other := Instances.create("", "À jeter", Launcher.current_version())
	put(other.path_join(Instances.VERSIONS).path_join(Launcher.current_version()).path_join("OrbMeka.exe"), "programme")
	put(base.path_join("OrbMeka-bureau/organisation.json"), JSON.stringify({"organisation": 2}))
	var before := files(other)
	check(not Instances.trash(other) and Instances.last_error == Instances.BUREAU_TOO_NEW and files(other) == before, "refused before anything is erased, its versions of the game included: " + Instances.last_error)

# Les instances ne sont même plus là.
func _check_moved_away() -> void:
	var base := player("d", {}, {"organisation": 2})
	DirAccess.rename_absolute(base.path_join("OrbMeka-bureau/instances"), base.path_join("OrbMeka-bureau/joueurs"))
	open_program(base)
	check(Instances.here.is_empty() and Instances.news.contains("retrouver tes mondes") and Folders.names_in(base.path_join("OrbMeka-bureau/instances")).is_empty(), "its instances are elsewhere: said, no empty « Mon jeu »: " + Instances.news)
	check(text(base.path_join("OrbMeka-bureau/joueurs/Mon jeu/mondes/Lac/monde.json")).contains("Lac"), "and they are all there")

# Une chose mise à la Poubelle par une version future ne s'y efface pas toute seule.
func _check_bin() -> void:
	var base := player("e", {}, {})
	open_program(base)
	Bin.set_days(7)
	for name: String in ["Ancienne", "Nouvelle"]:
		check(Bin.put_instance(Instances.create("", name, Launcher.current_version())), "« %s » is thrown away" % name)
	for item: Dictionary in Bin.items():
		var file := Bin.place_of(item.id).path_join(Bin.NOTE)
		var note := json(file)
		if note.nom == "Nouvelle":
			put(file, JSON.stringify(note.merged({"format": 2}, true)))
	for day: int in [30, 32, 34]:
		Bin.clock = day * 86400
		Bin._announced = {}
		Bin.tidy()
	Bin.clock = 0
	var left := Bin.items().map(func(item: Dictionary) -> String: return item.name)
	check(left == ["Nouvelle"], "the one of a newer version stays, the other is gone in time: %s" % [left])

# Les pinceaux enregistrés : un réglage de plus, et une forme qui n'existe pas encore ici.
func _check_brushes() -> void:
	var place := trial.path_join("pinceaux")
	var saved := place.path_join(Brush.Files.SAVED)
	var mine := Brush.fresh()
	mine.merge({"nom": "Mur", "auto": false, "petits_angles": 2.5}, true)
	mine.tours.roulis = 3
	put(saved.path_join("Mur.json"), JSON.stringify(mine))
	put(saved.path_join("Plus tard/Anneau.json"), JSON.stringify({"nom": "Anneau", "forme": "anneau", "rayon": 4}))
	put(saved.path_join("Abîmé.json"), JSON.stringify({"nom": "Abîmé", "forme": Brush.BOX, "tout": {Brush.BOX: 5}, "tours": 7, "cases": {"casser": "x"}}))
	var before := text(saved.path_join("Plus tard/Anneau.json"))
	var brush := Brush.new()
	brush.open(place.path_join(Brush.Files.TIDY))
	var names := brush.saved.map(func(each: Dictionary) -> String: return each.nom)
	names.sort()
	check(names == ["Abîmé", "Mur"], "the shape it does not know is not shown: %s" % [names])
	var broken: Dictionary = brush.saved.filter(func(each: Dictionary) -> bool: return each.nom == "Abîmé")[0]
	check(broken.tout.is_empty() and broken.tours is Dictionary, "a wrong value still goes back to the usual one")
	for index in brush.saved.size():
		if brush.saved[index].nom == "Mur":
			brush.rename(index, "Grand mur")
			break
	brush.keep_as("Anneau", "")
	check(brush.save(), "saved")
	var wall := json(saved.path_join("Grand mur.json"))
	check(wall.get("petits_angles") == 2.5 and wall.tours.get("roulis") == 3.0, "its new settings stay: %s" % [wall])
	check(text(saved.path_join("Plus tard/Anneau.json")) == before, "the other one is untouched")
	brush.open(place.path_join(Brush.Files.TIDY))
	brush.save()
	check(text(saved.path_join("Plus tard/Anneau.json")) == before and brush.saved.size() == 3, "and again after another start")

# Les réglages d'une version future restent quand celle-ci en change un.
func _check_settings() -> void:
	var path := Essais.dossier(trial_name).path_join("reglages.json")
	var settings := UserSettings.new(path)
	settings.save_values()
	settings.set_quality_hint_done()
	settings.set_control_option(settings.Controls.OPTIONS.keys()[0], settings.Controls.OPTIONS.values()[0].options.keys()[0])
	var all := settings.FILES.keys().map(settings.file_path) + [settings.menus_path(), settings.controls_path()]
	for file: String in all:
		check(not json(file).is_empty(), "written: " + file.get_file())
		put(file, JSON.stringify(json(file).merged({"nouveau_reglage": "gardé"})))
	put(settings.file_path("video"), JSON.stringify(json(settings.file_path("video")).merged({"far_distance": 500.0})))
	put(settings.controls_path(), JSON.stringify(json(settings.controls_path()).merged({"version": 99}, true)))
	settings = UserSettings.new(path)
	settings.save_values()
	settings.set_quality_hint_done()
	settings.set_control_option(settings.Controls.OPTIONS.keys()[0], settings.Controls.OPTIONS.values()[0].options.keys()[-1])
	for file: String in all:
		check(json(file).get("nouveau_reglage") == "gardé", "kept: " + file.get_file())
	check(json(settings.controls_path()).version == 99.0, "its keys are not converted twice")
	# Un numéro abîmé : les touches choisies restent.
	settings.set_control("jump", {"options": [{"steps": [[{"key": KEY_K}]]}]})
	var chosen: Dictionary = settings.controls.jump
	for value: Variant in [null, [], {}, "abc", -3]:
		put(settings.controls_path(), JSON.stringify(json(settings.controls_path()).merged({"version": value}, true)))
		var again := UserSettings.new(path)
		check(again.controls.jump == chosen and "jump" in again.chosen_controls, "version %s in the file of the keys: the chosen ones stay" % [value])
	check(not json(settings.file_path("video")).has("far_distance"), "a setting this version has replaced does not come back")
	for file: String in all:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
