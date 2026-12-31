extends SceneTree
# Arrêt brutal (c0000374) au premier lancement sous Windows : la petite DLL d'addons/demarrage_windows est dans l'export Windows, et
# seulement là, dans le zip de la Release, et Godot l'accepte (à refaire voir à chaque changement de version de Godot). Lancé depuis Godot (F5, 0.1.4.1, #532) : le premier
# script du jeu la charge, et rien d'autre ne la voit.
const Exporter = preload("res://addons/demarrage_windows/exporter.gd")
const Essais = preload("res://tools/essais.gd")
const SOURCE := "res://addons/demarrage_windows/orbmeka_demarrage.c"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	var library := FileAccess.get_file_as_bytes(Exporter.LIBRARY)
	check(library.size() > 0 and library.size() < 20000 and library.slice(0, 2).get_string_from_ascii() == "MZ", "the DLL is there and small (%d bytes)" % library.size())
	var config := ConfigFile.new()
	check(config.parse(Exporter.extension_text()) == OK and config.get_value("libraries", "windows.x86_64") == Exporter.LIBRARY, "Godot's description points to the DLL")
	var entry := str(config.get_value("configuration", "entry_symbol", ""))
	check(not entry.is_empty() and library.hex_encode().contains(entry.to_ascii_buffer().hex_encode()) and FileAccess.get_file_as_string(SOURCE).contains(entry + "(void *get_proc_address"), "the DLL has the function Godot calls")
	check(FileAccess.get_file_as_string("res://addons/history_export/plugin.gd").contains("add_export_plugin(start_exporter)"), "added at export")
	check(not FileAccess.file_exists(Exporter.EXTENSION) and not FileAccess.file_exists(Exporter.LIST), "no description in the project: nothing to load on Linux or on the Web")
	var build := FileAccess.get_file_as_string("res://.github/workflows/build.yml")
	check(build.contains("ls LICENCES.txt %s 2>/dev/null" % Exporter.LIBRARY.get_file()) and build.contains("test -s out/windows/" + Exporter.LIBRARY.get_file()), "put in the Release zip, and checked there")
	if OS.has_feature("windows") and OS.has_feature("x86_64"):
		var path := Essais.dossier("demarrage-windows").path_join("essai.gdextension")
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(Exporter.extension_text())
		file.close()
		# Chargée en cours de route, et non au départ : Godot répond « à relancer », mais la DLL est lue et acceptée.
		var status := GDExtensionManager.load_extension(path)
		check(status in [GDExtensionManager.LOAD_STATUS_OK, GDExtensionManager.LOAD_STATUS_NEEDS_RESTART], "this Godot accepts the DLL (%d)" % status)
		Essais.effacer("demarrage-windows")
	_check_f5()
	print("RESULT: %d Windows start checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Lancé depuis Godot (F5) ---

func _check_f5() -> void:
	var first: Script = load("res://scripts/menus/first_window.gd")
	var place: String = first.PROTECTION
	check(FileAccess.get_file_as_string(place) == Exporter.extension_text(), "F5: the same description as in the export")
	check(FileAccess.file_exists(place.get_base_dir().path_join(".gdignore")) and place != Exporter.EXTENSION, "F5: in a folder Godot does not look at")
	# Le premier script du projet, avant toute autre chose.
	var code := FileAccess.get_file_as_string("res://scripts/menus/first_window.gd")
	var ready := code.substr(code.find("func _ready()"))
	check(ready.find("protect()") > 0 and ready.find("protect()") < ready.find("Place.early("), "F5: loaded first, before the window is placed")
	var here := OS.has_feature("editor") and OS.has_feature("windows") and OS.has_feature("x86_64")
	check(first.protect() == here, "F5: loaded under Windows, left alone elsewhere (%s)" % here)
	check((place in GDExtensionManager.get_loaded_extensions()) == here, "F5: Godot keeps it until the end")
	check(first.protect() == here, "F5: asked twice: no harm")
	check(not FileAccess.file_exists(Exporter.LIST), "F5: still nothing in Godot's list, so the export starts")
