extends SceneTree
# Les fichiers qu'OrbMeka Bureau emporte (0.1.3.9, #237) : son icône, ceux de ses scènes, puis tout ce que leurs scripts nomment, de proche en proche. Godot ne voit pas les
# « load » écrits en texte : la liste est donc écrite en entier dans export_presets.cfg, et tests/bureau_export_test.gd vérifie qu'elle est à jour.
# La récrire : <Godot> --headless --path . --script res://tools/bureau_fichiers.gd -- --ecrire
const FIRST := ["res://scenes/desk.tscn", "res://scenes/start.tscn", "res://icon_bureau.svg"]
# Le jeu : nommé par l'écran de départ, jamais ouvert par le bureau.
const NOT_HERE := ["res://scenes/main.tscn", "res://scenes/world.tscn"]
# Les modèles et les images des animaux : la liste des espèces ne sert ici qu'à reconnaître un ancien monde.
const NOT_NEEDED := ["res://assets/animals/", "res://assets/ui/animaux/"]
const READ := ["gd", "tscn", "tres", "gdshader"]
# Ceux-là viennent des extensions d'export (addons/history_export).
const TEXTS := ["txt", "md"]
const IMAGES := "res://assets/ui/menus/"
const PRESETS := "res://export_presets.cfg"
const PRESET := "Bureau"

static func wanted() -> PackedStringArray:
	var paths := RegEx.create_from_string("res://[\\w\\-./]+\\.\\w+")
	var strings := RegEx.create_from_string("\"([a-z0-9_]+)\"")
	var images := Array(DirAccess.get_files_at(IMAGES)).filter(func(file: String) -> bool: return file.ends_with(".png"))
	var seen := {}
	var todo := FIRST.duplicate()
	while not todo.is_empty():
		var path: String = todo.pop_back()
		if seen.has(path) or path in NOT_HERE or path.get_extension() in TEXTS or NOT_NEEDED.any(path.begins_with) or not FileAccess.file_exists(path):
			continue
		seen[path] = true
		if not path.get_extension() in READ:
			continue
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for found: RegExMatch in paths.search_all(line):
				todo.append(found.get_string())
			# Les images des menus sont demandées par leur nom (menu_images.gd).
			for found: RegExMatch in strings.search_all(line):
				var name := found.get_string(1)
				todo.append(IMAGES + name + ".png")
				# Un début de nom, complété en route : « launcher_panneau_ » et sa couleur.
				if name.ends_with("_") and name.count("_") > 1:
					todo.append_array(images.filter(func(file: String) -> bool: return file.begins_with(name)).map(func(file: String) -> String: return IMAGES + file))
	var result := PackedStringArray(seen.keys())
	result.sort()
	return result

# La section de ce préréglage ; "" : absent.
static func section(config: ConfigFile) -> String:
	for name: String in config.get_sections():
		if config.get_value(name, "name", "") == PRESET:
			return name
	return ""

static func listed() -> PackedStringArray:
	var config := ConfigFile.new()
	return config.get_value(section(config), "export_files", PackedStringArray()) if config.load(PRESETS) == OK and not section(config).is_empty() else PackedStringArray()

func _initialize() -> void:
	var files := wanted()
	if not "--ecrire" in OS.get_cmdline_user_args():
		print("\n".join(files))
	else:
		# Une seule ligne change : le reste du fichier garde sa mise en forme.
		var text := FileAccess.get_file_as_string(PRESETS)
		var line := RegEx.create_from_string("(?m)^export_files=.*$")
		var file := FileAccess.open(PRESETS, FileAccess.WRITE)
		file.store_string(line.sub(text, "export_files=" + var_to_str(files).replace("\n", "")))
		file.close()
		print("%d fichiers." % files.size())
	quit()
