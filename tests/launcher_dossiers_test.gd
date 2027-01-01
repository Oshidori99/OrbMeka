extends SceneTree
# 0.1.3.4 (#441) : le launcher et la page Instances quand les mondes d'une instance sont dans de vrais dossiers : combien de mondes, version du jeu changée
# aller et retour (réussie, ratée), jamais un lancement sur des mondes rangés pour une autre version, « Tout cocher », places gardées, copie qui rate en
# partie, note du retour, « Tout copier dans une nouvelle instance » (0.1.3.5, #445). Tout dans un dossier d'essai ; aucun programme n'est lancé, rien ne va à la Poubelle.
# Une seule partie : --script res://tests/launcher_dossiers_test.gd -- _notes
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const InstancesPage = preload("res://scripts/launcher/launcher_instances.gd")
const Questions = preload("res://scripts/launcher/launcher_worlds.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const NEW := "0.1.3.4"
const OLD := "0.1.3.3"
# Plus récente que ce programme, mais aussi avec de vrais dossiers : une instance que ce launcher lance sans l'ouvrir lui-même.
# Plus récente que toutes : jamais à refaire quand le jeu change de numéro.
const NEXT := "99.0"
# Où est chaque monde du dossier OrbMeka : [nom, liste, sous-dossier, dossier attendu dans une instance en 0.1.3.4 ou plus].
const WORLDS := [["Vallée", "default", "", ""], ["Lac", "default", "", ""], ["Château", "default", "En famille", "En famille"], ["Montagne", "versions", "", "Versions sécurisées"],
	["Forêt", "versions", "Vieux", "Versions sécurisées/Vieux"], ["Trésor", "secure", "", "Sécurisés"], ["Coffre", "secure", "Dedans", "Sécurisés/Dedans"]]
var checks := 0
var failures := 0
var trial := ""
# Court : les mondes d'une instance rangés trop profond iraient directement dans mondes/ (world_folders.gd : ROOM).
var trial_name := "ld%d" % OS.get_process_id()
var ids := {}
var screen: Node
var page: Control
var launcher: Control
var launched := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(done: Callable, most := 30000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func idle() -> void:
	await wait_for(func() -> bool: return not launcher.busy())
	await process_frame

# Ce qui est écrit sous le nom d'une instance, une fois ses mondes comptés.
func line_of(path: String) -> String:
	await wait_for(func() -> bool: return page._counts.has(path))
	# En colonnes (#500), la ligne peut être raccourcie : elle finit toujours par les mondes, comme le texte entier.
	var under: String = page.rows[path].under.text
	return under if page.rows[path].row.accessibility_name.ends_with(" · " + under.get_slice(" · ", under.get_slice_count(" · ") - 1)) else ""

func put(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func data_of(path: String) -> String:
	return Instances.index_of(path).get_base_dir()

# {identifiant: empreinte de tout le monde, sauf son nom et ses réglages}, où qu'il soit rangé.
func contents(path: String) -> Dictionary:
	var result := {}
	for each: Dictionary in Copies.entries(Instances.index_of(path), true):
		result[each.item.id] = Copies._played_print(Copies._lines(each.folder))
	return result

func places(path: String) -> Dictionary:
	var result := {}
	for each: Dictionary in Folders.scan(data_of(path)).worlds:
		result[each.base.get("nom", each.path)] = each.inside
	return result

func expected() -> Dictionary:
	var result := {}
	for each: Array in WORLDS:
		result[each[0]] = each[3]
	return result

func texts(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return not button.is_queued_for_deletion()).map(func(button: Button) -> String: return button.text)

# Le dernier qui commence ainsi : une instance est aussi parmi les réglages à copier, plus haut.
func press(node: Node, start: String) -> bool:
	var buttons := node.find_children("*", "Button", true, false)
	buttons.reverse()
	for button: Button in buttons:
		if button.text.begins_with(start) and not button.is_queued_for_deletion():
			if button.toggle_mode:
				button.button_pressed = true
			button.pressed.emit()
			return true
	return false

# Pas index_of("") : ailleurs que sous Windows (GitHub), user:// ne suit pas APPDATA et ne mène pas au dossier OrbMeka de cet essai.
func main_index() -> String:
	return Instances.common.path_join("worlds.json")

# Une instance avec tous les mondes du dossier OrbMeka.
func full(name: String, version: String) -> String:
	var path := Instances.create("", name, version, Instances.FRESH)
	for id: String in ids.values():
		if Copies.send(main_index(), id, Instances.index_of(path), version).is_empty():
			check(false, "a world to copy: " + Copies.last_error)
	return path

# Un fichier là où il faudrait un dossier : le rangement rate, sur tous les systèmes. Le dossier d'avant revient avec unblock.
func block(path: String, name: String) -> String:
	var file := data_of(path).path_join(name)
	if DirAccess.dir_exists_absolute(file):
		DirAccess.rename_absolute(file, trial.path_join("à part"))
	put(file, "")
	return file

func unblock(file: String) -> void:
	DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(trial.path_join("à part")):
		DirAccess.rename_absolute(trial.path_join("à part"), file)

# Ce que fait un launcher plus ancien : le numéro change, rien d'autre. Sans instance (un essai raté avant), rien n'est écrit : jamais dans le projet.
func renumber(path: String, version: String) -> void:
	if Instances.is_instance(path):
		var note := Folders.read(path.path_join(Instances.NOTE))
		note.version = version
		Folders.write(path.path_join(Instances.NOTE), note)

# {identifiant: nom}, comme la question les donne.
func names() -> Dictionary:
	var result := {}
	for name: String in ids:
		result[ids[name]] = name
	return result

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	# Une version du jeu à ajouter à une instance vient de cet essai, jamais d'Internet.
	Launcher.sources = Instances.sources
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	if OS.has_feature("windows") and not ProjectSettings.globalize_path("user://parametres/video.json").get_base_dir().get_base_dir().begins_with(trial):
		push_error("FAIL: not in the trial folder, nothing is written")
		quit(1)
		return
	_make_main()
	var wanted := OS.get_cmdline_user_args()
	for part: Callable in [_counts, _guards, _joined]:
		if wanted.is_empty() or part.get_method() in wanted:
			print("--- ", part.get_method())
			part.call()
	# Les données du jeu ne suivent pas APPDATA ailleurs que sous Windows : les instances n'y existent pas.
	if OS.has_feature("windows"):
		# Le launcher et la page Instances sont dans OrbMeka Bureau (0.1.3.9) ; le jeu, un autre programme : seulement _here.
		Desk.forced = true
		await _open_screen()
		for part: Callable in [_tick_all, _places, _versions, _failures, _refused, _partly, _copy_all, _found_again, _notes, _here, _many]:
			if wanted.is_empty() or part.get_method() in wanted:
				print("--- ", part.get_method())
				launched.clear()
				await part.call()
				await idle()
				page.questions.close()
				launcher.worlds.close()
				if not Instances.chosen.is_empty():
					screen.open("instances")
					page.enter("")
					await process_frame
					_take(current_scene)
		await _close()
		Instances.leave_desk()
		Desk.forced = null
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing is left behind")
	print("RESULT: %d launcher folders checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _make_main() -> void:
	var catalog := Catalog.new(Instances.common.path_join("worlds.json"))
	var shelves := Shelves.new(catalog)
	for each: Array in WORLDS:
		var world: Dictionary = catalog.create_world(each[0], "12")
		ids[each[0]] = world.id
		put(ProjectSettings.globalize_path(catalog.world_folder(world.id)).path_join("joueur.json"), "{\"a\": \"%s\"}" % each[0])
		if each[1] != "default":
			shelves.move_world(world.id, each[1])
		if not each[2].is_empty():
			shelves.create_folder(each[1], each[2])
			shelves.put_in_folder(world.id, each[2])
	_as_real(catalog)

# Le catalogue ne range dans mondes/ que les vraies données du jeu (user://) : une liste d'essai a son dossier à côté.
func _as_real(catalog: RefCounted) -> void:
	var folder := ProjectSettings.globalize_path(catalog.worlds_root)
	if folder.get_file() != "mondes":
		DirAccess.rename_absolute(folder, folder.get_base_dir().path_join("mondes"))

# --- Combien de mondes ---

func _counts() -> void:
	check(Instances.count_worlds("") == WORLDS.size(), "the main game: its three lists, as always")
	var path := full("Pleine", NEW)
	var found := Instances.worlds_in(path)
	check(places(path) == expected(), "each world keeps its place: %s" % places(path))
	check(found == {"count": 7, "inside": 5, "guarded": 2, "unsure": false}, "real folders: sub-folders and protected ones count: %s" % found)
	check(InstancesPage.its_worlds(found) == "ses 7 mondes, dont 2 protégés,", "said before the Poubelle")
	var data := data_of(path)
	var names: Array = Folders.read(data.path_join(Folders.NAMES)).worlds
	check(names.size() == 5 and names.all(func(name: Variant) -> bool: return name is String), "their names are in the old list, never counted twice")
	# À moitié rangée : l'un encore dans une ancienne liste, avec son dossier là-bas ou déjà arrivé.
	var line := {"id": ids["Montagne"], "name": "Montagne", "folder": "Montagne", "seed": 12}
	Folders.write(data.path_join(Folders.NAMES), {"version": 1, "worlds": names + [line]})
	check(Instances.count_worlds(path) == 7, "half arranged: listed and already in its folder, once")
	DirAccess.make_dir_recursive_absolute(data.path_join("mondes-versions"))
	DirAccess.rename_absolute(data.path_join("mondes/Versions sécurisées/Montagne"), data.path_join("mondes-versions/Montagne"))
	check(Instances.count_worlds(path) == 7, "listed, and still in the old folder")
	Folders.write(data.path_join(Folders.NAMES), {"version": 1, "worlds": names})
	check(Instances.count_worlds(path) == 7, "in the old folder, in no list")
	DirAccess.rename_absolute(data.path_join("mondes-versions/Montagne"), data.path_join("mondes/Versions sécurisées/Montagne"))
	DirAccess.remove_absolute(data.path_join("mondes-versions"))
	# Illisible.
	var list := FileAccess.get_file_as_string(data.path_join("worlds.json"))
	put(data.path_join("worlds.json"), "{\"worlds\": [")
	put(data.path_join(Folders.NAMES), "?")
	check(Instances.count_worlds(path) == 7, "unreadable lists: the folders say it")
	var base := data.path_join("mondes/En famille/Château/monde.json")
	var whole := FileAccess.get_file_as_string(base)
	put(base, "")
	check(Instances.count_worlds(path) == 7, "a world whose monde.json is unreadable counts too")
	put(base, whole)
	put(data.path_join("worlds.json"), list)
	Folders.write(data.path_join(Folders.NAMES), {"version": 1, "worlds": names})
	# Aucun trouvé, mais rien ne dit qu'il n'y en a pas.
	var empty := Instances.create("", "Vide", NEW, Instances.FRESH)
	check(Instances.worlds_in(empty) == {"count": 0, "inside": 0, "guarded": 0, "unsure": false} and InstancesPage.worlds_text(0) == "aucun monde", "an empty one is empty")
	put(empty.path_join("worlds.json"), "abîmé")
	found = Instances.worlds_in(empty)
	check(found.unsure and InstancesPage.worlds_text(found.count, found.unsure) == "mondes illisibles" and InstancesPage.its_worlds(found).contains("illisibles"), "an unreadable list: never said empty")
	DirAccess.remove_absolute(empty.path_join("worlds.json"))
	Folders.write(empty.path_join(Folders.NAMES), {"version": 1, "worlds": ["Souvenirs › Été"]})
	found = Instances.worlds_in(empty)
	check(found.count == 0 and found.unsure, "only names left: not counted, but said")
	DirAccess.remove_absolute(empty.path_join(Folders.NAMES))
	# Des listes seulement.
	var older := full("Ancienne", OLD)
	check(Instances.worlds_in(older) == {"count": 7, "inside": 0, "guarded": 0, "unsure": false}, "an older version of the game: its lists")
	put(older.path_join("worlds.json"), "{")
	check(Instances.count_worlds(older) == 7, "unreadable: its folders say it")
	# Au bout d'une longue adresse, le moteur voit les dossiers vides : le lien court les montre.
	var deep := ""
	while Instances.root.length() + deep.length() + 40 < Instances.MOST - 30:
		deep = deep.path_join("d".repeat(28))
	DirAccess.make_dir_recursive_absolute(Instances.root.path_join(deep))
	var left: int = Instances.MOST - Instances.root.path_join(deep).length() - 1
	var far := Instances.create(Instances.root.path_join(deep), "f".repeat(mini(left, Instances.MAX_NAME)), NEW, Instances.FRESH)
	check(not far.is_empty() and far.length() > Instances.MOST - 40, "an instance almost too deep: %d letters" % far.length())
	Copies.send(main_index(), ids["Coffre"], Instances.index_of(far), NEW)
	check(Instances.count_worlds(far) == 1 and places(far) == {"Coffre": "Sécurisés/Dedans"}, "its deep world is seen and counted")
	check(Instances.index_of(far).length() < 200 and Instances.index_of(far).length() == Instances.index_of(path).length(), "always read through the same short address: moving an instance never makes its worlds too deep")
	check(Instances.arrange_worlds(far, OLD) and Instances.set_version(far, OLD) == far and Instances.version_of(far) == OLD, "another version there too: " + Instances.last_error)
	for each: Dictionary in Instances.scan():
		if not each.folder:
			_forget(each.path)
	_forget(Instances.root.path_join(deep.get_slice("/", 0)))

# Une instance d'essai n'est plus utile (dans le dossier d'essai seulement).
func _forget(path: String) -> void:
	if path.begins_with(trial):
		DirAccess.rename_absolute(path, trial.path_join("jetée-%d" % Time.get_ticks_usec()))
	Instances._sweep()

# --- Jamais une version du jeu sur des mondes rangés pour une autre ---

func _guards() -> void:
	var path := full("Gardée", NEW)
	var before := contents(path)
	check(before.size() == 7 and Instances.worlds_settled(path, NEW) and not Instances.worlds_settled(path, OLD) and not Instances.worlds_settled(path, "0.0.2.10"), "arranged for its version, not for an older one")
	check(Instances.worlds_settled("", OLD) and Instances.arrange_worlds("", OLD) and not FileAccess.file_exists(Instances.common.path_join("mondes/dossier.json")), "the main game is never arranged")
	var file := block(path, "mondes-versions")
	check(Instances.set_version(path, OLD).is_empty() and not Instances.last_error.is_empty() and Instances.version_of(path) == NEW, "the older version is not written if the worlds cannot follow: " + Instances.last_error)
	unblock(file)
	var moved := Instances.set_version(path, OLD)
	check(moved == path and Instances.version_of(moved) == OLD and Instances.worlds_settled(moved, OLD) and contents(moved) == before, "it follows: nothing lost")
	# Le launcher de la 0.1.3.3 change le numéro sans rien ranger.
	renumber(moved, NEW)
	check(not Instances.worlds_settled(moved, NEW), "its number changed by an older launcher: seen")
	# Entrer dans une instance ne change les données du jeu que sous Windows.
	if OS.has_feature("windows"):
		Instances.choose(moved)
		file = block(moved, "mondes/Versions sécurisées")
		check(Instances.launch(NEXT) == -1 and not Instances.last_error.is_empty(), "nothing is launched while its worlds are not in their folders: " + Instances.last_error)
		unblock(file)
	check(Instances.arrange_worlds(moved, NEW) and places(moved) == expected() and contents(moved) == before, "then each world is back in its place: %s" % places(moved))
	Instances.choose("")
	_forget(moved)

# --- Deux notes, une seule ---

func _joined() -> void:
	var first := {"version": "0.1.3.3", "programme": 11.0, "lignes": {"a": {"id": "a", "rules": 1}, "b": {"id": "b"}}, "mondes": {"a": {"copie": "vieille"}}, "choix": [{"id": "a", "copie": "vieille"}]}
	var second := {"version": "0.0.9.8", "programme": 12.0, "lignes": {"a": {"id": "a"}, "c": {"id": "c"}}, "mondes": {"a": {"copie": "neuve"}, "c": {"copie": "autre"}}, "choix": [{"id": "a", "copie": "neuve"}, {"id": "c", "copie": "autre"}]}
	var note := Page.joined(first, second)
	check(note.lignes.keys() == ["a", "b", "c"] and note.lignes.a.rules == 1 and note.mondes.a.copie == "vieille" and note.mondes.c.copie == "autre", "the first one's lines and copies stay, the second one's are added")
	check(note.choix.size() == 2 and note.choix[0].copie == "vieille" and note.choix[1].id == "c", "one choice for each world")
	check(note.programme == 12.0 and note.version == "0.0.9.8", "the last program, the oldest version")
	check(first.lignes.size() == 2 and Page.joined({}, second) == second and Page.joined(first, {}) == first, "one alone does not change")

# --- L'écran de départ ---

func _take(made: Node) -> void:
	screen = made
	screen._build_instances()
	page = screen.instances_page
	launcher = screen.launcher_page
	# La question du panneau d'attention (0.1.3.6) : dans launcher_panneaux_test.gd.
	launcher._told = {NEXT: true, NEW: true}
	launcher.launcher.versions = [NEXT, NEW, OLD, "0.0.9.8"].map(func(version: String) -> Dictionary: return {"version": version, "name": ""})
	launcher.run_version = func(version: String) -> int:
		launched.append([version, Instances.chosen, Instances.worlds_settled(Instances.chosen, version)])
		return -1

func _open_screen() -> void:
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	_take(screen)
	for version: String in [NEXT, OLD, "0.0.9.8"]:
		put(Launcher.folder(version).path_join("OrbMeka.exe"), "x")

func _close() -> void:
	await idle()
	if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get("res://scenes/world.tscn")
	await process_frame
	await process_frame
	root.remove_child(screen)
	screen.free()
	await process_frame

func _tick_all() -> void:
	screen.open("instances")
	var to := Instances.create("", "Arrivée", NEW, Instances.FRESH)
	var older := Instances.create("", "Vieille arrivée", "0.0.9.8", Instances.FRESH)
	page.fill()
	page.copy_worlds("")
	var asked: Control = page.questions
	press(asked.rows, "Arrivée")
	check(asked.tick_button.is_visible_in_tree() and asked.tick_button.text == "Tout cocher", "« Tout cocher », next to the folders of worlds")
	asked.tick_button.pressed.emit()
	check(asked._ticked[""].size() == 7 and asked.tick_button.text == "Tout décocher" and asked._shown.all(func(each: Array) -> bool: return each[0].button_pressed), "all of them, and the button now does the opposite")
	press(asked._world_panel, "▲ Vallée")
	asked._shown[0][0].button_pressed = false
	check(asked._ticked[""].size() == 6 and asked.tick_button.text == "Tout cocher", "one unticked: « Tout cocher » again")
	asked.tick_button.pressed.emit()
	asked.tick_button.pressed.emit()
	check(asked._ticked[""].is_empty() and asked.tick_button.text == "Tout cocher", "« Tout décocher »")
	# Seulement ceux qu'on voit.
	press(asked._world_panel, "Sécurisés › Dedans")
	check(asked._shown.size() == 1 and asked.tick_button.text == "Tout cocher", "one folder of worlds: only what is shown")
	asked.tick_button.pressed.emit()
	check(asked._ticked[""].keys() == [ids["Coffre"]], "only this one is ticked")
	press(asked._world_panel, "Tous les dossiers")
	check(asked._shown.filter(func(each: Array) -> bool: return each[0].button_pressed).size() == 1 and asked.tick_button.text == "Tout cocher", "back to all of them: it stays ticked")
	# La place de chacun, en petit, seulement là où elle est gardée.
	var small := func() -> Array:
		return asked._world_panel.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return not label.is_queued_for_deletion() and label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text)
	var shown: Array = small.call()
	shown.sort()
	check(shown == ["En famille", "Sécurisés", "Sécurisés › Dedans", "Versions sécurisées", "Versions sécurisées › Vieux"], "where each one goes, in small: %s" % [shown])
	press(asked.rows, "Vieille arrivée")
	check(small.call().is_empty() and asked._shown.size() == 7, "not for an older version of the game: they all go to its first list")
	check(Questions.place_text("Par défaut") == "" and Questions.place_text("Mes mondes") == "" and Questions.place_text("Par défaut › A") == "A" and Questions.place_text("Souvenirs › Été") == "Souvenirs › Été", "the names of the places")
	page.questions.close()
	# Pareil pour une nouvelle instance ; le nombre à côté de l'endroit d'où ils viennent.
	launcher.ask_new_instance(NEW, "instances", page.questions)
	page.questions.tick_button.pressed.emit()
	check(texts(page.questions.rows).any(func(words: String) -> bool: return words == "Anciennes versions du jeu (7)") or page.questions._all_ticked().size() == 7, "a new instance: all the worlds of the main game")
	check(page.questions._all_ticked().all(func(each: Array) -> bool: return each.size() == 3 and not each[2].is_empty()), "with their names, to say which one did not follow")
	page.questions.close()
	_forget(to)
	_forget(older)

func _places() -> void:
	screen.open("instances")
	launcher.ask_new_instance(NEW, "instances", page.questions)
	page.questions.name_field.text = "Tous"
	page.questions.tick_button.pressed.emit()
	var steps := []
	var step := func(done: int, all: int) -> void: steps.append([done, all])
	launcher.progress.connect(step)
	var seen := []
	launcher.said.connect(func(words: String) -> void: seen.append(words))
	page.questions.buttons.get_child(0).pressed.emit()
	await idle()
	var path := Instances.root.path_join("Tous")
	check(places(path) == expected() and contents(path).size() == 7, "all copied, each one in its place")
	check(steps.has([0, 7]) and steps.has([6, 7]) and steps.back() == [0, -1] and not page.bar.visible, "the bar: one world after the other, then gone")
	check(seen.has("Copie des mondes… 3 sur 7"), "and how many, in words")
	check((await line_of(path)).ends_with("· 7 mondes") and page.status.text.contains("prête"), "said on its line")
	launcher.progress.disconnect(step)
	# D'une instance à une autre.
	var other := Instances.create("", "Autre", NEW, Instances.FRESH)
	page._copy_to(path, other, ids.values(), names())
	await idle()
	check(places(other) == expected(), "from an instance to another one: same places")
	_forget(path)
	_forget(other)

# --- Changer de version du jeu, aller et retour ---

func _versions() -> void:
	var path := full("Voyage", NEXT)
	var before := contents(path)
	screen.open("instances")
	page.fill()
	var words := Page.back_words(path, OLD)
	check(words.contains("(2)") and words.contains("Protégé") and words.contains("revient à sa place"), "an older version of the game: what happens to its worlds, in words")
	launcher.change_version(path, OLD)
	check(launcher.moving and launcher.busy() and page.bar.visible and page.bar.indeterminate, "in the background: the page still answers")
	screen.ask("home")
	check(screen.page == "instances" and screen.wanted.is_empty(), "the game waits meanwhile")
	await idle()
	var older := path
	check(Instances.version_of(older) == OLD and not launcher.moving and Instances.worlds_settled(older, OLD), "done: %s" % page.status.text)
	check(contents(older) == before, "the same seven worlds, nothing lost")
	var flat: Array = Copies.entries(Instances.index_of(older)).map(func(each: Dictionary) -> String: return each.item.name)
	flat.sort()
	check(flat == ["Château", "Forêt", "Lac", "Montagne", "Vallée"], "that version sees all but the protected ones: %s" % [flat])
	check(Copies.entries(Instances.index_of(older)).all(func(each: Dictionary) -> bool: return Copies.count(each.folder) >= 1) and DirAccess.get_directories_at(Folders.copies_root(older)).size() == 2, "each one was copied first; the copies of the protected ones stay aside")
	check((await line_of(older)).ends_with("· 7 mondes"), "still seven on its line")
	check(Page.back_words(older, NEXT).is_empty(), "back to a newer one: nothing to ask")
	launcher.change_version(older, NEXT)
	await idle()
	check(Instances.version_of(path) == NEXT and Instances.worlds_settled(path, NEXT) and places(path) == expected() and contents(path) == before, "everything is back in its place: %s" % places(path))
	# Jamais passée par la 0.1.3.4 : rien à dire.
	var plain := full("Simple", OLD)
	check(Page.back_words(plain, "0.0.9.8").is_empty() and Page.back_words(path, NEW).is_empty() and Page.back_words("", OLD).is_empty() and not Page.back_words(path, OLD).is_empty(), "the warning only when its worlds leave their folders")
	# Depuis le launcher, en y jouant : prévenu avant que rien ne bouge. (La case des anciennes versions : tests/versions_instance_test.gd.)
	Instances.allow_old(path, true)
	page.open_launcher(path)
	await idle()
	var asked: Control = launcher.worlds
	for answer: String in ["Annuler", "Jouer à la"]:
		launcher.play_version(OLD)
		await wait_for(func() -> bool: return asked.visible)
		check(asked.text.text.contains("(2)") and asked.text.text.contains("Protégé") and asked.text.text.contains("revient à sa place") and Instances.version_of(path) == NEXT and places(path) == expected(), "said before anything moves")
		if answer == "Annuler":
			asked.safe_button.pressed.emit()
			await idle()
			check(launched.is_empty() and Instances.version_of(path) == NEXT and Instances.worlds_settled(path, NEXT) and places(path) == expected() and contents(path) == before, "« Annuler »: nothing")
	press(asked.buttons, "Jouer à la")
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched == [[OLD, path, true]] and Instances.chosen == path and Instances.version_of(path) == OLD and contents(path) == before, "changed, then launched, on worlds it can see: %s" % [launched])
	_forget(plain)

func _failures() -> void:
	var path := full("Bloquée", NEXT)
	var before := contents(path)
	var file := block(path, "mondes-versions")
	screen.open("instances")
	page.fill()
	launcher.change_version(path, OLD)
	await idle()
	check(Instances.version_of(path) == NEXT and Instances.worlds_settled(path, NEXT) and places(path) == expected() and contents(path) == before, "towards an older version, stopped halfway: everything is as before")
	check(page.status.text.contains("reste dans la version du jeu " + NEXT) and not launcher.moving, "and why: " + page.status.text)
	unblock(file)
	launcher.change_version(path, OLD)
	await idle()
	check(Instances.version_of(path) == OLD, "possible again")
	block(path, "mondes/Versions sécurisées")
	launcher.change_version(path, NEXT)
	await idle()
	check(Instances.version_of(path) == NEXT and contents(path) == before and Instances.count_worlds(path) == 7, "towards a newer one: its version, all its worlds")
	check(page.status.text.contains("pas encore tous rangés") and page.status.text.contains("Rien n'est perdu"), "said simply: " + page.status.text)
	# Et tant qu'ils ne sont pas rangés, elle ne se lance pas.
	page.enter(path)
	screen.open("launcher")
	await idle()
	launcher.play_version(NEXT)
	await idle()
	check(launched.is_empty() and launcher.status.text.contains("pas encore rangés"), "not launched: " + launcher.status.text)
	unblock(data_of(path).path_join("mondes/Versions sécurisées"))
	launcher.play_version(NEXT)
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched.size() == 1 and launched[0][2] and places(path) == expected() and contents(path) == before, "possible again: arranged, then launched")

# Son numéro changé par un launcher plus ancien, qui ne connaît pas les dossiers.
func _refused() -> void:
	var path := full("Autre launcher", NEXT)
	var before := contents(path)
	renumber(path, OLD)
	check(not Instances.worlds_settled(path, OLD) and Instances.count_worlds(path) == 7, "an older number on real folders: seen, and never said empty")
	screen.open("instances")
	page.fill()
	page.enter(path)
	screen.open("launcher")
	await idle()
	launcher.play_version(OLD)
	# Faite pour une version récente : la 0.1.3.3 n'y est pas encore autorisée.
	check(launcher.worlds.visible and launched.is_empty() and press(launcher.worlds.buttons, "Non, je veux rester"), "an old version it never allowed: asked first")
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched.size() == 1 and launched[0][2] and contents(path) == before, "its worlds are put in the lists before that version starts")

# --- Une copie qui rate en partie ---

func _partly() -> void:
	screen.open("instances")
	var from := full("Départ", NEW)
	var to := Instances.create("", "But", NEW, Instances.FRESH)
	var castle := data_of(from).path_join("mondes/En famille/Château")
	put(castle.path_join("zones/tenu.bin"), "tenu")
	# Un monde qui ne peut pas être copié : un dossier porte le nom du brouillon, avec un fichier tenu ouvert dedans.
	var hidden := trial.path_join("caché")
	page.fill()
	DirAccess.rename_absolute(castle, hidden)
	page._copy_to(from, to, ids.values(), names())
	await idle()
	var asked: Control = page.questions
	check(Instances.count_worlds(to) == 6 and asked.visible and asked.title.text.contains("1 monde n'a pas été copié") and asked.text.text.contains("« Château »") and asked.text.text.contains("introuvable"), "the others are copied; the missing one is said, and why: " + asked.text.text)
	check(page.status.text.begins_with("6 mondes copiés"), "and how many are there")
	DirAccess.rename_absolute(hidden, castle)
	press(asked.buttons, "Réessayer")
	await idle()
	check(places(to) == expected() and not asked.visible and page.status.text.begins_with("1 monde copié"), "« Réessayer »: only this one, nothing twice")
	# Une deuxième fois : dit avant.
	page._copy_to(from, to, ids.values(), names())
	check(asked.visible and asked.title.text.begins_with("Ces 7 mondes sont déjà dans") and not launcher.busy() and texts(asked.buttons) == ["Tout copier quand même", "Annuler"], "again: they are already there, nothing else to copy")
	asked.safe_button.pressed.emit()
	check(Instances.count_worlds(to) == 7, "« Annuler »: nothing")
	Copies.send(main_index(), ids["Lac"], Instances.index_of(from), NEW)
	var twin: String = Copies.worlds_of(Instances.index_of(from)).filter(func(world: Dictionary) -> bool: return world.name == "Lac (2)")[0].id
	page._copy_to(from, to, [ids["Lac"], twin], names())
	check(asked.title.text == "1 monde sur 2 est déjà dans « But »" and press(asked.buttons, "Copier seulement l'autre"), "one of the two: " + asked.title.text)
	await idle()
	check(Instances.count_worlds(to) == 8, "only the other one")
	# Deux sur quatre (demande de l'utilisateur) : les deux autres arrivent, ceux qui y sont ne changent pas du tout.
	var two := Instances.create("", "Deux sur quatre", NEW, Instances.FRESH)
	for name: String in ["Lac", "Trésor"]:
		Copies.send(Instances.index_of(from), ids[name], Instances.index_of(two), NEW)
	put(Copies.find(Instances.index_of(two), ids["Lac"]).folder.path_join("joueur.json"), "{\"a\": \"joué ici\"}")
	var kept := contents(two)
	page._copy_to(from, two, [ids["Vallée"], ids["Lac"], ids["Trésor"], ids["Forêt"]], names())
	check(texts(asked.buttons) == ["Copier seulement les autres", "Tout copier quand même", "Annuler"] and asked.title.text == "2 mondes sur 4 sont déjà dans « Deux sur quatre »" and asked.text.text == "Déjà là : « Lac », « Trésor ». À copier sans eux : 2 mondes.", "two of four are there: three choices; " + asked.text.text)
	press(asked.buttons, "Copier seulement les autres")
	await idle()
	var now := contents(two)
	check(now.size() == 4 and now.has(ids["Vallée"]) and now.has(ids["Forêt"]) and kept.keys().all(func(id: String) -> bool: return now[id] == kept[id]) and places(two) == {"Lac": "", "Vallée": "", "Trésor": "Sécurisés", "Forêt": "Versions sécurisées/Vieux"}, "exactly the two others; those already there did not change")
	page._copy_to(from, two, [ids["Vallée"], ids["Lac"], ids["Château"]], names())
	press(asked.buttons, "Tout copier quand même")
	await idle()
	now = contents(two)
	check(now.size() == 7 and kept.keys().all(func(id: String) -> bool: return now[id] == kept[id]) and places(two).has("Lac (2)"), "even when copying them all: beside, never over")
	page._copy_to(from, to, [ids["Lac"]], names())
	press(asked.buttons, "Tout copier quand même")
	await idle()
	check(Instances.count_worlds(to) == 9 and places(to).has("Lac (3)"), "a second copy when really wanted")
	# Une nouvelle instance à qui il en manque un : dit sur la page Instances.
	launcher.ask_new_instance(NEW, "play", asked)
	asked.name_field.text = "Incomplète"
	press(asked.rows, "Départ")
	asked.tick_button.pressed.emit()
	DirAccess.rename_absolute(castle, hidden)
	press(asked.buttons, "Créer")
	await idle()
	DirAccess.rename_absolute(hidden, castle)
	check(screen.page == "instances" and asked.visible and asked.title.text.contains("1 monde") and asked.text.text.contains("Château") and launched.is_empty(), "a new instance without all its worlds: not launched, said: " + asked.text.text)
	press(asked.buttons, "Réessayer")
	await idle()
	check(places(Instances.root.path_join("Incomplète")).get("Château") == "En famille", "and it can still get it")

# --- « Tout copier dans une nouvelle instance » (0.1.3.5, #445) ---

# Le dossier OrbMeka, fichier par fichier : rien ne doit y changer, pas même ses listes.
func main_files() -> Dictionary:
	var result := {}
	for list: String in Instances.LISTS:
		result[list] = FileAccess.get_md5(Instances.common.path_join(list))
	for each: Dictionary in Copies.entries(main_index(), true):
		result[each.item.id] = Copies.fingerprint(each.folder)
	return result

func _copy_all() -> void:
	screen.open("instances")
	var before := main_files()
	var worlds := contents("")
	check(worlds.size() == 7 and before.size() == 10, "seven worlds in the main game")
	var asked: Control = page.questions
	# Le premier nom libre, dossiers compris.
	var first := Instances.create("", "Mes mondes", NEW, Instances.FRESH)
	var second := Instances.create_folder("", "mes mondes 2")
	var made := Instances.scan().size()
	page.fill()
	page.rows[""].copy_all.pressed.emit()
	check(asked.visible and asked.title.text == "Tout copier dans une nouvelle instance" and asked.name_field.text == "Mes mondes 3" and texts(asked.buttons) == ["Tout copier", "Annuler"], "a free name: " + asked.name_field.text)
	check(asked.text.text.contains("Tes 7 mondes") and asked.text.text.contains("des copies") and asked.text.text.contains("les originaux restent") and asked.text.text.contains("ne change pas l'autre"), "said clearly: " + asked.text.text)
	asked.name_field.text = "Mes mondes"
	press(asked.buttons, "Tout copier")
	check(asked.visible and asked.message.text.contains("existe déjà") and not launcher.busy(), "a name already taken: said, the question stays")
	asked.safe_button.pressed.emit()
	check(not launcher.busy() and Instances.scan().size() == made, "« Annuler »: nothing made")
	# Un monde qui rate : dit, on n'entre pas ; « Réessayer » ne reprend que lui.
	var castle: String = Copies.find(main_index(), ids["Château"]).folder
	var hidden := trial.path_join("caché")
	DirAccess.rename_absolute(castle, hidden)
	page.copy_all()
	asked.name_field.text = "Presque tout"
	press(asked.buttons, "Tout copier")
	check(launcher.moving and not asked.visible, "in the background")
	await idle()
	await process_frame
	var partly := Instances.root.path_join("Presque tout")
	check(asked.visible and asked.title.text == "1 monde n'a pas été copié dans « Presque tout »" and asked.text.text.contains("« Château »") and Instances.chosen.is_empty() and Instances.count_worlds(partly) == 6, "one of them fails: said, the others are there, you are still in the main game: " + asked.text.text)
	check(page.rows.has(partly) and page.status.text.contains("tous les mondes n'y sont pas"), "the instance is on the page: " + page.status.text)
	DirAccess.rename_absolute(hidden, castle)
	press(asked.buttons, "Réessayer")
	await idle()
	check(places(partly) == expected() and contents(partly) == worlds, "« Réessayer »: only this one, then they are all there")
	# Partie ailleurs pendant la copie : on n'y entre pas tout seul, c'est dit au retour.
	page.copy_all()
	asked.name_field.text = "Pendant ce temps"
	press(asked.buttons, "Tout copier")
	screen.open("start")
	await idle()
	await process_frame
	var meanwhile := Instances.root.path_join("Pendant ce temps")
	check(screen.page == "start" and Instances.chosen.is_empty() and contents(meanwhile) == worlds, "the page closed meanwhile: copied, nothing opens by itself")
	screen.open("instances")
	check(page.status.text.contains("« Pendant ce temps » est prête") and not asked.visible, "and said when the page opens again: " + page.status.text)
	# Aucun monde : dit, rien n'est créé.
	for list: String in Instances.LISTS:
		DirAccess.rename_absolute(Instances.common.path_join(list), trial.path_join(list))
	made = Instances.scan().size()
	page.copy_all()
	check(asked.visible and asked.title.text.contains("Aucun monde") and texts(asked.buttons) == ["D'accord"] and not launcher.busy() and Instances.scan().size() == made, "no world at all: said, nothing made")
	asked.close()
	for list: String in Instances.LISTS:
		DirAccess.rename_absolute(trial.path_join(list), Instances.common.path_join(list))
	# Tout, puis on y entre : choisie, le bureau reste dans ses données à lui.
	var place := Instances.create_folder("", "Ici")
	page.fill()
	page.copy_all()
	asked._place = place
	press(asked.buttons, "Tout copier")
	await wait_for(func() -> bool: return not Instances.chosen.is_empty())
	await idle()
	var path := place.path_join("Mes mondes 3")
	check(Instances.chosen == path and Instances.here.is_empty() and current_scene == screen and page.rows[path].here and Instances.version_of(path) == Launcher.current_version(), "all copied: you are in it")
	check(page.status.text.contains("Tu es dans « Mes mondes 3 »") and page.status.text.contains("originaux n'ont pas bougé"), "and it is said: " + page.status.text)
	check(places(path) == expected() and contents(path) == worlds, "the seven worlds, each one in its place: %s" % places(path))
	check(main_files() == before, "the main game: its worlds and its lists did not change at all")
	await idle()
	page.enter("")
	await process_frame
	for each: String in [first, second, partly, meanwhile, place]:
		_forget(each)

# Un vrai dossier à la place du lien d'une instance (la 0.1.3.3 pouvait y créer un monde) : la page le dit en s'ouvrant.
func _found_again() -> void:
	screen.open("start")
	var path := Instances.create("", "Au mauvais endroit", NEW, Instances.FRESH)
	var link := Instances.address(path)
	DirAccess.remove_absolute(link)
	put(link.path_join("mondes/Perdu/monde.json"), "{}")
	screen.open("instances")
	var aside := Instances.common.get_base_dir().path_join(Instances.ASIDE)
	var kept := DirAccess.get_directories_at(aside)
	check(kept.size() == 1 and FileAccess.file_exists(aside.path_join(kept[0]).path_join("mondes/Perdu/monde.json")), "a world saved in the wrong place: kept")
	check(page.status.text.contains(Instances.ASIDE) and Instances.news.is_empty(), "and said on the page: " + page.status.text)
	screen.open("start")
	screen.open("instances")
	check(not page.status.text.contains(Instances.ASIDE), "once")
	DirAccess.rename_absolute(aside, trial.path_join("retrouvé"))
	_forget(path)

# --- La note du retour, dans une instance ---

func _notes() -> void:
	var path := full("Notée", OLD)
	var folder := Instances.data_of(path).path_join("launcher")
	var playing := folder.path_join(Page.PLAYING_FILE)
	var waiting := folder.path_join(Page.RETURN_FILE)
	screen.open("instances")
	page.fill()
	page.enter(path)
	screen.open("launcher")
	await idle()
	# Lancement raté : la note s'en va avec ce qu'elle disait, sous aucun de ses deux noms.
	launcher.play_version(OLD)
	await wait_for(func() -> bool: return not launched.is_empty())
	await idle()
	check(launched.size() == 1 and Page.notes_in(folder).is_empty() and launcher.child == -1, "a launch that fails: no note left")
	# Lancé : la note a son nom de partie en cours, avec le programme.
	var open := [true]
	launcher.still_running = func(_pid: int) -> bool: return open[0]
	launcher.note_open = func(note: String) -> bool: return open[0] and int(Folders.read(note).get("programme", 0)) == 4242
	launcher.run_version = func(_version: String) -> int: return 4242
	launcher.play_version(OLD)
	await wait_for(func() -> bool: return launcher.child != -1)
	check(not FileAccess.file_exists(waiting) and int(Folders.read(playing).get("programme", 0)) == 4242 and Folders.read(playing).lignes.size() == 7, "playing: the game finds no note with its own number, the launcher keeps its own")
	check(launcher.open_elsewhere(path) and launcher.worlds_taken(), "and still knows it is open")
	# Launcher fermé pendant la partie, puis rouvert : encore ouverte, rien n'est relu.
	launcher.child = -1
	screen.open("start")
	screen.open("launcher")
	await idle()
	check(FileAccess.file_exists(playing) and not FileAccess.file_exists(waiting) and launcher.status.text.contains("encore ouverte"), "launcher opened again while playing: the note stays")
	launcher.change_version(path, NEXT)
	await idle()
	check(Instances.version_of(path) == OLD and page.status.text.contains("encore ouverte"), "nor does its version change meanwhile")
	# Fermée : la version de là-bas a oublié un réglage, et joué dans un monde.
	var index := Instances.index_of(path)
	var data := Folders.read(index)
	for line: Dictionary in data.worlds:
		line.erase("mode")
	Folders.write(index, data)
	put(Copies.find(index, ids["Lac"]).folder.path_join("joueur.json"), "{\"a\": \"joué\"}")
	var lines: Dictionary = Folders.read(playing).lignes
	check(lines[ids["Lac"]].has("mode"), "a setting is noted")
	open[0] = false
	# Vue encore ouverte à l'instant, elle n'est redemandée que 10 secondes plus tard : ici, tout de suite.
	# Le signe d'un programme qui vient de se fermer se voit parfois encore un instant : la note attend, et le réglage revient la fois suivante.
	var sign := FileAccess.open(folder.path_join("ouverte-99999.txt"), FileAccess.WRITE)
	launcher._look_again = 0
	launcher._later = true
	launcher.read_worlds_quietly()
	await idle()
	check(not OS.has_feature("windows") or (FileAccess.file_exists(playing) and Folders.read(playing).lignes == lines and not Copies.find(index, ids["Lac"]).item.has("mode")), "still seen as open: the note waits, whole")
	sign.close()
	DirAccess.remove_absolute(folder.path_join("ouverte-99999.txt"))
	# Comme l'écran de départ, qui redemande tant qu'elle attend.
	for turn in range(5):
		launcher._look_again = 0
		launcher._later = true
		launcher.read_worlds_quietly()
		await idle()
		if not FileAccess.file_exists(playing):
			break
		await create_timer(0.2).timeout
	check(not FileAccess.file_exists(playing) and Copies.find(index, ids["Lac"]).item.get("mode") == lines[ids["Lac"]].mode, "closed: read again, the setting is back")
	# Les deux notes à la fois : aucune ligne, aucun choix ne se perd.
	var copy := Copies.make(Copies.find(index, ids["Vallée"]).folder, Copies.find(index, ids["Vallée"]).item)
	var second := Copies.make(Copies.find(index, ids["Lac"]).folder, Copies.find(index, ids["Lac"]).item)
	Folders.write(playing, {"version": OLD, "programme": 4242, "mondes": {}, "lignes": {ids["Vallée"]: {"id": ids["Vallée"], "reglage_a": 1}}, "choix": [{"id": ids["Vallée"], "copie": copy, "version": OLD}]})
	Folders.write(waiting, {"version": OLD, "mondes": {}, "lignes": {ids["Lac"]: {"id": ids["Lac"], "reglage_b": 2}}, "choix": [{"id": ids["Lac"], "copie": second, "version": OLD}]})
	launcher._look_again = 0
	launcher.read_worlds_quietly()
	await idle()
	check(Copies.find(index, ids["Vallée"]).item.get("reglage_a") == 1.0 and Copies.find(index, ids["Lac"]).item.get("reglage_b") == 2.0, "both notes at once: the lines of the two")
	check(Copies.pending().map(func(choice: Dictionary) -> String: return choice.id) == [ids["Vallée"], ids["Lac"]] and not FileAccess.file_exists(playing), "and the choices of the two")
	# Elle change de version avant que sa note ne soit lue, sans y être entré.
	page.enter("")
	await idle()
	Folders.write(playing, {"version": OLD, "programme": 4242, "mondes": {}, "lignes": {ids["Montagne"]: {"id": ids["Montagne"], "reglage_c": 3}}, "choix": []})
	launcher.change_version(path, NEXT)
	await idle()
	index = Instances.index_of(path)
	check(Copies.find(index, ids["Montagne"]).item.get("reglage_c") == 3.0 and contents(path).size() == 7, "its version changed before: the line is not lost")
	check(Folders.read(path.path_join("launcher").path_join(Page.RETURN_FILE)).get("choix", []).size() == 2 and Launcher.notes.is_empty(), "nor the choices still to make; the note of the main game did not move")
	# Rangée pour une autre version par un launcher plus ancien : la note attend que ses mondes soient à leur place.
	renumber(path, OLD)
	Folders.write(path.path_join("launcher").path_join(Page.PLAYING_FILE), {"version": NEXT, "programme": 4242, "mondes": {}, "lignes": {ids["Forêt"]: {"id": ids["Forêt"], "reglage_d": 4}}, "choix": []})
	page.fill()
	page.enter(path)
	screen.open("launcher")
	await idle()
	index = Instances.index_of(path)
	check(Instances.worlds_settled(path, OLD) and Copies.find(index, ids["Forêt"]).item.get("reglage_d") == 4.0 and Copies.pending().size() == 2, "read once they are where they should be: nothing lost")
	launcher.worlds.close()
	# Rien à noter (version plus récente) : au moins le programme.
	Copies._save_return({"choix": []})
	Launcher.notes = folder
	DirAccess.remove_absolute(Copies.return_path())
	launcher._note_playing(4242, OLD)
	open[0] = true
	check(int(Folders.read(Launcher.notes.path_join(Page.PLAYING_FILE)).get("programme", 0)) == 4242 and launcher.open_elsewhere(path), "nothing to note: at least the program")
	# Écrite par le launcher qui a ouvert ce programme-ci (le jeu, jamais le bureau) : ni bloqué, ni lue à sa place.
	Desk.forced = false
	Folders.write(Launcher.notes.path_join(Page.PLAYING_FILE), {"version": OLD, "programme": OS.get_process_id(), "lignes": {"x": {"id": "x"}}, "mondes": {}, "choix": []})
	launcher.note_open = func(_note: String) -> bool: return true
	check(not launcher.worlds_taken() and not launcher.open_elsewhere(path), "about this very program: it does not block itself")
	launcher._bring_note_back()
	check(FileAccess.file_exists(Launcher.notes.path_join(Page.PLAYING_FILE)), "and leaves it to the other launcher")
	Desk.forced = true
	launcher._note_playing(77, OLD)
	check(int(Folders.read(Launcher.notes.path_join(Page.PLAYING_FILE)).programme) == 77 and Folders.read(Launcher.notes.path_join(Page.PLAYING_FILE)).lignes.has("x"), "launching another one from here: a single note, with everything")
	DirAccess.remove_absolute(Launcher.notes.path_join(Page.PLAYING_FILE))
	launcher.note_open = func(note: String) -> bool: return launcher.copies().still_open(note)
	launcher.still_running = func(_pid: int) -> bool: return false
	_take(screen)

# --- Le jeu ouvert dans une instance pas encore rangée ---

func _here() -> void:
	var current := Launcher.current_version()
	if not Folders.knows(current):
		print("(this program does not know the folders yet)")
		return
	# Dans les trois listes, mais son numéro dit de vrais dossiers.
	var path := Instances.set_version(full("Ici", NEW), OLD)
	var before := contents(path)
	renumber(path, current)
	var file := block(path, "mondes/Versions sécurisées")
	# Un autre programme que le bureau : fermé d'abord, il est rouvert à la fin.
	await _close()
	Instances.leave_desk()
	Desk.forced = false
	Instances.choose(path)
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	await wait_for(func() -> bool:
		screen = current_scene
		return screen != null and screen.launcher_page != null and screen.launcher_page.worlds.visible)
	launcher = screen.launcher_page
	check(Instances.here == path and screen.app == null, "in it: its worlds first, the game waits")
	check(launcher.worlds.title.text.contains("pas encore rangés") and launcher.worlds.text.text.contains("Rien n'est perdu") and screen.app == null and texts(launcher.worlds.buttons).size() == 3, "they cannot be: said, with a choice")
	unblock(file)
	press(launcher.worlds.buttons, "Réessayer")
	await wait_for(func() -> bool: return screen.app != null and not screen.layer.visible)
	check(places(path) == expected() and contents(path) == before and screen.app != null and screen.app.page == "home", "« Réessayer »: arranged, then the game opens")
	if screen.app != null:
		screen.app._world_asked = true
		check(screen.app.catalog.worlds.size() == 7, "with its seven worlds")
	await _close()
	Instances.choose("")
	Desk.forced = true
	await _open_screen()

# --- Beaucoup de mondes ---

func _many() -> void:
	var from := Instances.create("", "Quatre-vingt-quatre", OLD, Instances.FRESH)
	var catalog := Catalog.new(Instances.index_of(from))
	var shelves := Shelves.new(catalog)
	shelves.create_folder("default", "Souvenirs")
	for number in range(84):
		var world: Dictionary = catalog.create_world("Monde %d" % number, "12")
		for zone in range(6):
			put(catalog.world_folder(world.id).path_join("zones/zone_%d_0_0.bin" % zone), "z".repeat(4000))
		if number % 3 == 0:
			shelves.put_in_folder(world.id, "Souvenirs")
		elif number % 3 == 1:
			shelves.move_world(world.id, "versions")
	_as_real(catalog)
	screen.open("instances")
	var to := Instances.create("", "Grande arrivée", NEW, Instances.FRESH)
	var start := Time.get_ticks_msec()
	page.fill()
	var filled := Time.get_ticks_msec() - start
	start = Time.get_ticks_msec()
	page.copy_worlds(from)
	press(page.questions.rows, "Grande arrivée")
	var asked := Time.get_ticks_msec() - start
	start = Time.get_ticks_msec()
	page.questions.tick_button.pressed.emit()
	var ticked := Time.get_ticks_msec() - start
	check(page.questions._ticked[from].size() == 84, "84 worlds ticked at once")
	var steps := {}
	var step := func(done: int, all: int) -> void: steps[done] = all
	launcher.progress.connect(step)
	start = Time.get_ticks_msec()
	page.questions.pair.get_child(0).pressed.emit()
	var pressed := Time.get_ticks_msec() - start
	var longest := 0
	while launcher.busy():
		var frame := Time.get_ticks_msec()
		await process_frame
		longest = maxi(longest, Time.get_ticks_msec() - frame)
	launcher.progress.disconnect(step)
	print("MESURE 84 mondes : page %d ms, question %d ms, tout cocher %d ms, clic sur Copier %d ms, copie %d ms, plus longue image %d ms" % [filled, asked, ticked, pressed, Time.get_ticks_msec() - start, longest])
	check(Instances.count_worlds(to) == 84 and range(1, 84).all(func(number: int) -> bool: return steps.get(number) == 84), "all copied, one step for each")
	check(places(to).values().count("Souvenirs") == 28 and places(to).values().count("Versions sécurisées") == 28, "each one in its place")
	start = Time.get_ticks_msec()
	page.fill()
	filled = Time.get_ticks_msec() - start
	var words: String = await line_of(to)
	print("MESURE page avec 84 mondes dans des dossiers : %d ms, comptés après %d ms" % [filled, Time.get_ticks_msec() - start])
	check(words.ends_with("· 84 mondes"), "counted beside, the page is there at once")
	page.toggle(Instances.create_folder("", "Un dossier"))
	check((await line_of(to)).ends_with("· 84 mondes"), "folding a folder keeps the counts")
	start = Time.get_ticks_msec()
	launcher.change_version(to, OLD)
	pressed = Time.get_ticks_msec() - start
	longest = 0
	while launcher.busy():
		var frame := Time.get_ticks_msec()
		await process_frame
		longest = maxi(longest, Time.get_ticks_msec() - frame)
	print("MESURE version plus ancienne, 84 mondes : %d ms, plus longue image %d ms" % [Time.get_ticks_msec() - start, maxi(longest, pressed)])
	check(Instances.count_worlds(to) == 84, "and to an older version")
