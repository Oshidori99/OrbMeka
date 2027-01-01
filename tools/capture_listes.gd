extends SceneTree
# OrbMeka Bureau 0.4 (#500) : trier, filtrer et les colonnes, dans Instances, Stockage et Poubelle ; en sombre puis en clair. Fenêtre hors écran, sans clavier ni
# souris ; seulement des exemples, rien n'est lu ni écrit :
#   & '<Godot>' --path . --audio-driver Dummy --position 20000,20000 --resolution 1280x720 --script res://tools/capture_listes.gd -- <dossier> [taille du texte] [largeur] [dark ou light seulement]
const Essais = preload("res://tools/essais.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const InstancesPage = preload("res://scripts/launcher/launcher_instances.gd")
const TrashPage = preload("res://scripts/launcher/trash_page.gd")
const StoragePage = preload("res://scripts/launcher/storage_page.gd")
const Storage = preload("res://scripts/launcher/storage.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const DAY := 86400
const MEGA := 1048576

var folder := ""
var mode := "dark"

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	call_deferred("_run")

func shot(name: String) -> void:
	for index in range(12):
		await process_frame
	var place := folder.path_join("sombre" if mode == "dark" else "clair")
	DirAccess.make_dir_recursive_absolute(place)
	root.get_texture().get_image().save_png(place.path_join(name + ".png"))
	print("CAPTURE ", mode, " ", name)

static func instances() -> Array:
	var now := int(Time.get_unix_time_from_system())
	var made := [{"path": "", "name": Instances.MAIN, "depth": 0, "folder": false, "version": "0.1.3.5", "worlds": 31, "numbers": [1, 3, false], "here": false, "mine": false}]
	var folder_of := func(name: String, count: int) -> Dictionary: return {"path": "exemple/" + name, "name": name, "depth": 0, "folder": true, "count": count, "version": ""}
	var one := func(inside: String, name: String, version: String, worlds: int, days: int) -> Dictionary:
		return {"path": "exemple/" + inside + name, "name": name, "depth": 0 if inside.is_empty() else 1, "folder": false, "version": version, "worlds": worlds, "numbers": [1, 3, false], "here": name == "Mon jeu", "mine": name == "Mon jeu", "last": now - days * DAY, "made": now - (days + worlds * 11) * DAY}
	made += [folder_of.call("Famille", 3), one.call("Famille/", "Cabanes", "0.1.3.9", 6, 12), one.call("Famille/", "Course", "0.1.3.11", 2, 3), one.call("Famille/", "Lac", "0.1.4", 9, 1)]
	return made + [one.call("", "Essais", "0.1.3.8", 1, 40), one.call("", "Le très long nom de mon instance de souvenirs", "0.1.3.6", 14, 95), one.call("", "Mon jeu", "0.1.4.1", 23, 0), one.call("", "Montagne", "0.1.4", 4, 7), one.call("", "Vieux mondes", "0.1.3.6", 18, 200)]

static func thrown() -> Array:
	var now := int(Time.get_unix_time_from_system())
	return [["monde", "Vallée", "Mon jeu › En famille", 1, 48], ["pinceau", "Escalier", "Mon jeu", 2, 0], ["instance", "Essais", "", 12, 212], ["monde", "Le tout premier monde que j'avais fait avec mon frère", "Mon jeu", 20, 75], ["qualite", "Film", "Mon jeu", 25, 0],
		["sauvegarde", "Lac bleu", "Cabanes", 30, 16], ["monde", "Île ronde", "Course", 41, 9]].map(func(each: Array) -> Dictionary:
			return {"id": each[1], "kind": each[0], "name": each[1], "from": each[2], "date": now - each[3] * DAY, "size": maxi(3000, each[4] * MEGA), "version": "0.1.4", "days_left": 60 - each[3], "announced": false, "damaged": false})

static func stored() -> Dictionary:
	var data: Dictionary = StoragePage.example()
	var mine: Dictionary = data.places[1]
	for each: Array in [["Grande falaise", 31], ["Lac bleu", 22], ["Le tout premier monde que j'avais fait avec mon frère", 75], ["Île ronde", 9], ["Plage", 5]]:
		mine["items"].worlds.append({"id": each[0], "name": each[0], "inside": each[0], "folder": "exemple/mondes/" + each[0], "size": each[1] * MEGA, "why": ""})
	for each: String in ["0.1.3.10", "0.1.3.8", "0.1.3.7", "0.1.3.6"]:
		mine["items"].versions.append({"version": each, "size": 140 * MEGA, "frees": 140 * MEGA, "all": 140 * MEGA, "shared": false, "also": [], "mine": false})
	return data

func _put(page: Control, top := 0.0) -> ColorRect:
	var back := ColorRect.new()
	back.color = LauncherTheme.palette(mode).screen
	root.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top = top
	return back

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	var text_px := float(args[1]) if args.size() > 1 else 20.0
	root.size = Vector2i(int(args[2]) if args.size() > 2 else 1280, 720)
	for each: String in ["dark", "light"] if args.size() < 4 else [args[3]]:
		mode = each
		root.theme = LauncherTheme.build(text_px / 20.0, mode)
		await _instances()
		await _trash()
		await _storage()
	quit()

func _instances() -> void:
	var page: Control = InstancesPage.new()
	page.examples = instances()
	var back := _put(page)
	page.open()
	await shot("1_instances")
	page.sorting.toggle("trier")
	for par: String in ["version", "nom"]:
		page.sorting.sort.levels.append({"par": par, "sens": page.sorting.Sort.CRITERIA[par].first})
	page.sorting._sorted([0, "par"])
	await shot("2_instances_trier")
	page.sorting.toggle("filtrer")
	page.sorting.sort.wanted.versions = {"seules": ["0.1.4.1"], "plages": [["0.1.3.6", "0.1.3.8"], ["0.1.3.11", "0.1.4"]]}
	page.sorting.open_topic("version")
	page.sorting._filtered()
	await shot("3_instances_filtrer_versions")
	page.sorting.clear_filter()
	page.sorting.sort.set_limit("partie", 0, 2)
	page.sorting.sort.set_limit("partie", 1, 50)
	page.sorting.open_topic("partie")
	page.sorting._filtered()
	await shot("4_instances_filtrer_jours")
	page.sorting.clear_filter()
	page.sorting.sort.set_limit("creation", 0, 30)
	page.sorting.sort.set_limit("creation", 1, 120)
	page.sorting.open_topic("creation")
	page.sorting._filtered()
	await shot("5_instances_filtrer_creation")
	page.sorting.clear_filter()
	page.sorting.toggle("trier")
	page.sorting.sort.levels = [{"par": "creation", "sens": "descendant"}, {"par": "nom", "sens": "montant"}]
	page.sorting._sorted([0, "par"])
	await shot("5_instances_trier_creation")
	page.sorting.clear_filter()
	page.sorting.toggle("filtrer")
	page.sorting.set_everywhere()
	await shot("5_instances_tous_les_dossiers")
	back.free()

func _trash() -> void:
	var page: Control = TrashPage.new()
	page.examples = thrown()
	var back := _put(page)
	page.use_theme(root.theme, mode)
	page.open()
	await shot("6_poubelle")
	page.sorting.toggle("filtrer")
	page.sorting.sort.wanted.genres = ["monde"]
	page.sorting.open_topic("genre")
	page.sorting._filtered()
	await shot("7_poubelle_filtrer")
	back.free()

func _storage() -> void:
	var page: Control = StoragePage.new()
	page.examples = stored()
	var back := _put(page, 66.0)
	page.use_theme(root.theme, mode)
	page.open()
	page.opened = {"worlds|exemple/Mon jeu": true, "versions|exemple/Mon jeu": true}
	page.choose(Storage.VERSIONS)
	await shot("8_stockage_versions")
	page.choose(Storage.WORLDS)
	await shot("9_stockage_mondes")
	page.sorting.toggle("trier")
	page.sorting.sort.levels = [{"par": "nom", "sens": "montant"}]
	page.sorting._sorted([0, "par"])
	page.scroll.scroll_vertical = 300
	await shot("10_stockage_trier")
	back.free()
