extends "res://tests/reparer_test.gd"
# La suite de reparer_test.gd (0.1.3.6, #450), à part pour rester courte : plusieurs pannes à la fois, tirées au sort (toujours les mêmes), réparées, puis
# ouvertes par le vrai code du jeu. Après chaque réparation :
# - ce qui existait existe encore, ou est dans les copies ; rien d'autre n'a changé, pas même une date ;
# - une deuxième réparation ne trouve plus rien et ne change rien ;
# - chaque monde est là, une seule fois, avec son nom, sa graine et son mode ; ses fichiers qui étaient bons sont les mêmes, octet par octet. Seule exception : ce
#   qu'il faudrait deviner peut être seulement dit, si rien n'a bougé.
# Un seul tirage : … --script res://tests/reparer_pannes_test.gd -- _mixed 1927 ; tous ceux de 2000 à 2100 : -- _mixed 2000 2100.

# Les tirages de chaque fois : leur graine, de FIRST à FIRST + TURNS - 1.
const FIRST := 1920
const TURNS := 12
const BASE := "monde.json"

var dice := RandomNumberGenerator.new()
# Chaque monde sans panne, puis ce que chacun doit redevenir : {endroit: {nom: {
# - "folder": son dossier dans l'endroit, "files": {fichier: contenu}, "name", "seed", "what": génération et modes, "old_what": ceux de sa copie ;
# - "any_name", "any_id", "any_what": son nom, son numéro, ses modes peuvent changer ; "twin": son double est montré aussi ; "cut": une de ses reprises est coupée ;
# - "lost": sa graine n'est plus écrite nulle part ; "sure": Réparer sait tout de lui sans rien deviner ; "said": seulement dit, et rien n'a bougé}}}.
var sound := {}
var hopes := {}
# Les fichiers abîmés du tirage : {adresse: façon}, et ce que la réparation a le droit de changer (débuts d'adresse).
var hurt := {}
var may_change := []

func _initialize() -> void:
	trial_name = "reparer-pannes-%d" % OS.get_process_id()
	super()

func _parts() -> Array:
	return [_mixed, _chosen, _used_again, _beside, _left_alone, _never_tried]

# Après les copies de sécurité, chaque monde a encore changé : un fichier venu d'une copie se reconnaît. Et tous n'ont pas les mêmes modes.
func _build() -> void:
	super()
	# La protection est dans reparer_test.gd (_in_trial) : ici, rien ne passe à côté de ses outils.
	var text := FileAccess.get_file_as_string(get_script().resource_path)
	check(["rename", "remove", "copy", "make_dir", "make_dir_recursive"].all(func(word: String) -> bool: return not text.contains("DirAccess.%s_absolute" % word)) and not text.contains("FileAccess." + "WRITE"),
		"the disk is only changed by the protected tools")
	var at := Copies.find(Instances.index_of(tidy), ids[tidy]["Deux"])
	check(not Copies.make(at.folder, at.item, "essai").is_empty(), "D Deux, in a sub-folder, has a safety copy")
	for path: String in letters:
		for each: RefCounted in _catalogs(path):
			for name: String in ids[path]:
				if each.find_world(ids[path][name]).is_empty():
					continue
				if name in ["Un", "Trois", "Quatre"]:
					each.set_game_mode(ids[path][name], "survival")
				if name in ["Deux", "Quatre"]:
					each.enable_developer_mode(ids[path][name])
				if name in ["Un", "Six"]:
					each.set_death_items(ids[path][name], "keep")
				var folder: String = each.world_folder(ids[path][name])
				if not _in_trial(folder):
					continue
				var number: int = each.find_world(ids[path][name]).seed
				Store.write_json(folder.path_join("joueur.json"), {"position": [number, 8, 7], "aujourd_hui": name})
				Zones.write_zone(folder.path_join("zones/zone_3_0_0.bin"), Zones.zone_data(Vector3i(3, 0, 0), [[1, 1, 1, number]], []))
			each.set("siblings", [])
	healthy = _files()
	known = _read_all()
	var opened := _opened()
	check(_files() == healthy, "opening healthy data changes nothing")
	for path: String in opened:
		sound[path] = {}
		for world: Dictionary in opened[path]:
			var folder := _data_of(path).path_join(world.folder)
			world.merge({"files": {}, "old_what": world.what, "any_name": false, "twin": false, "lost": false, "sure": true, "said": false})
			for file: String in healthy:
				var inside := (base + "/" + file).trim_prefix(folder + "/")
				if inside != base + "/" + file and not inside.is_empty() and not inside.ends_with("/") and not inside.begins_with("copies/"):
					world.files[inside] = healthy[file]
			for copy: String in _copies(path, world):
				world.old_what = _what(Store.item_of(_json(copy.path_join(BASE))))
			sound[path][world.name.substr(2)] = world
	check(sound.values().map(func(worlds: Dictionary) -> int: return worlds.size()) == [6, 6, 6, 5], "every trial world is known by heart")
	_reset()

# --- Ce que le vrai code du jeu ouvre ---

func _index(path: String) -> String:
	return common.path_join("worlds.json") if path.is_empty() else Instances.index_of(path)

func _catalogs(path: String) -> Array:
	Folders.forget_copies(Instances.data_of(path, true))
	var catalog: RefCounted = Shelves.open(_index(path))
	return [catalog] if catalog.get("places") is Dictionary else Shelves.of(catalog).catalogs.values()

func _what(item: Dictionary) -> String:
	var entry: Dictionary = Catalog._entry(item)
	return JSON.stringify([entry.generation, entry.mode, entry.game_mode, entry.death_items, Catalog.creative_used(entry), entry.developer_used])

# {endroit: [{"name", "seed", "what", "folder": son dossier dans l'endroit}]} : tous, même un monde montré deux fois.
func _opened() -> Dictionary:
	var result := {}
	for path: String in letters:
		result[path] = []
		for each: RefCounted in _catalogs(path):
			for item: Dictionary in each.worlds:
				result[path].append({"name": item.name, "seed": int(item.seed), "what": _what(item), "folder": each.world_folder(item.id).trim_prefix(_index(path).get_base_dir() + "/")})
			each.set("siblings", [])
	return result

# --- Les pannes d'un tirage : chacune abîme le disque, note ce que le monde doit redevenir, et rend son nom ("" : impossible ici) ---

func _pick(list: Array) -> Variant:
	return list[dice.randi() % list.size()]

func _hurt(file: String, how := "") -> String:
	if how.is_empty():
		how = _pick(["half", "zeros", "empty", "dirt", "tmp", "zeros + tmp", "half + tmp", "cut tmp", "missing", "good + cut tmp"])
	_break(file, how)
	hurt[file] = how
	may_change.append(file)
	return "%s (%s)" % [file.trim_prefix(base + "/").trim_prefix("OrbMeka-bureau/instances/"), how]

func _folder(path: String, name: String) -> String:
	return _data_of(path).path_join(hopes[path][name].folder)

func _is_real(path: String) -> bool:
	return path == tidy

# La liste où est la ligne d'un monde ; "" : de vrais dossiers.
func _list(path: String, name: String) -> String:
	if _is_real(path):
		return ""
	var root: String = hopes[path][name].folder.get_slice("/", 0)
	return _data_of(path).path_join(Instances.LISTS.find_key(root))

func _lists_of(path: String) -> Array:
	return Instances.LISTS.keys().map(func(file: String) -> String: return _data_of(path).path_join(file))

# Ses copies, la plus récente d'abord.
func _copies(path: String, world: Dictionary) -> Array:
	var root := _data_of(path).path_join(world.folder).path_join("copies")
	if _is_real(path):
		root = path.path_join("copie-des-mondes").path_join(world.folder.get_file())
	var names := Folders.names_in(root).filter(func(name: String) -> bool: return not name.begins_with("."))
	names.sort()
	names.reverse()
	return names.map(func(name: String) -> String: return root.path_join(name))

func _hurt_base(path: String, name: String) -> String:
	return _hurt(_folder(path, name).path_join(BASE))

func _hurt_file(path: String, name: String) -> String:
	var folder := _folder(path, name)
	var files: Array = hopes[path][name].files.keys().filter(func(file: String) -> bool: return file != BASE and FileAccess.file_exists(folder.path_join(file)) and not hurt.has(folder.path_join(file)))
	return _hurt(folder.path_join(_pick(files))) if not files.is_empty() else ""

func _hurt_copy(path: String, name: String) -> String:
	var copies := _copies(path, hopes[path][name])
	if copies.is_empty():
		return ""
	var file: String = copies[0].path_join(_pick([BASE, "copie.json", "joueur.json", "zones/zone_0_0_0.bin"]))
	return _hurt(file, _pick(["half", "zeros", "missing"])) if FileAccess.file_exists(file) and not hurt.has(file) else ""

func _hurt_copies_note(path: String, name: String) -> String:
	var copies := _copies(path, hopes[path][name])
	return _hurt(copies[0].get_base_dir().path_join("copies.json"), _pick(["half", "zeros", "missing"])) if _is_real(path) and not copies.is_empty() else ""

func _change_lines(path: String, name: String, change: Callable) -> bool:
	var list := _list(path, name)
	if list.is_empty() or hurt.has(list):
		return false
	var lines: Array = _lines_at(list)
	var index := lines.find_custom(func(line: Dictionary) -> bool: return int(line.get("seed", -1)) == hopes[path][name].seed)
	if index == -1 or not change.call(lines, index):
		return false
	_write(list, Catalog._list_text(Copies._whole(lines)))
	may_change.append_array(_lists_of(path))
	return true

func _lose_line(path: String, name: String) -> String:
	return name + ": its line is gone" if _change_lines(path, name, func(lines: Array, index: int) -> bool:
		lines.remove_at(index)
		hopes[path][name].line_gone = true
		return true) else ""

func _cut_line(path: String, name: String) -> String:
	return name + ": its line has no seed" if _change_lines(path, name, func(lines: Array, index: int) -> bool: return lines[index].erase("seed")) else ""

# Le monde d'après, dans la même liste, prend son nom ou son identifiant.
func _same_as(path: String, name: String, key: String) -> String:
	return "%s: the next one has the same %s" % [name, key] if _change_lines(path, name, func(lines: Array, index: int) -> bool:
		if index + 1 >= lines.size():
			return false
		lines[index + 1][key] = lines[index][key]
		hopes[path][name]["same_" + key] = true
		for each: Dictionary in hopes[path].values():
			if each.seed == int(lines[index + 1].get("seed", -1)):
				each.any_name = each.any_name or key == "name"
				# Son nouveau numéro va aussi dans sa fiche.
				if key == "id":
					each.any_id = true
		return true) else ""

func _same_name(path: String, name: String) -> String:
	return _same_as(path, name, "name")

func _same_id(path: String, name: String) -> String:
	return _same_as(path, name, "id")

func _rename_folder(path: String, name: String) -> String:
	if _is_real(path):
		return ""
	var folder := _folder(path, name)
	_rename(folder, folder + " bis")
	hopes[path][name].folder += " bis"
	hopes[path][name].renamed = true
	may_change.append_array(_lists_of(path))
	return name + ": its folder is renamed"

# Passé dans une autre liste, avec ou sans sa ligne.
func _change_list(path: String, name: String) -> String:
	var world: Dictionary = hopes[path][name]
	if path != old and not path.is_empty() or not world.folder.begins_with("mondes/"):
		return ""
	var from := _folder(path, name)
	world.folder = "mondes-versions/" + world.folder.get_file()
	_rename(from, _folder(path, name))
	world.renamed = true
	# Dans le dossier OrbMeka, l'ancienne ligne reste (c'est dit) : une ancienne version y recommence un monde vide.
	world.twin = path.is_empty()
	may_change.append_array(_lists_of(path))
	return name + ": its folder is in another list"

func _copy_in_explorer(path: String, name: String) -> String:
	var folder := _folder(path, name)
	_copy_folder(folder, folder + " - Copie")
	hopes[path][name].twin = true
	hopes[path][name].same_id = true
	may_change.append_array(_lists_of(path) + [folder + " - Copie/" + BASE])
	return name + ": its folder is copied"

# Une reprise de copie coupée, comme Copies._put_back les range : pendant que l'ancien s'en va, ou pendant que la copie arrive.
func _cut_restore(path: String, name: String) -> String:
	return _cut_restore_as(path, name, dice.randi() % 2 == 0, dice.randi())

# coming : la copie arrive déjà ; count : combien de ses fichiers et dossiers ont déjà bougé.
func _cut_restore_as(path: String, name: String, coming: bool, count: int) -> String:
	var world: Dictionary = hopes[path][name]
	var folder := _folder(path, name)
	var copies := _copies(path, world)
	if copies.is_empty() or world.get("cut", false):
		return ""
	world.cut = true
	var root: String = copies[0].get_base_dir()
	var entries := Copies._entries(folder)
	may_change.append_array([folder + "/", root.path_join(".")])
	_move_some(folder, root.path_join(".avant"), entries, entries.size() if coming else 1 + count % entries.size())
	if not coming:
		return name + ": a restore is cut while the world leaves"
	_copy_folder(copies[0], root.path_join(".neuf"))
	_erase(root.path_join(".neuf/copie.json"))
	_becomes(world, folder, copies[0])
	entries = Copies._entries(root.path_join(".neuf"))
	_move_some(root.path_join(".neuf"), folder, entries, count % (entries.size() + 1))
	return name + ": a restore is cut while the copy comes"

# Il redevient cette copie.
func _becomes(world: Dictionary, folder: String, copy: String) -> void:
	world.files = {}
	# Dans une liste, sa ligne garde les réglages d'aujourd'hui.
	world.any_what = true
	for file: String in _files(false, copy):
		var inside := (base + "/" + file).trim_prefix(copy + "/")
		if not file.ends_with("/") and inside != "copie.json":
			world.files[inside] = FileAccess.get_file_as_bytes(base.path_join(file))
	for file: String in hurt.keys():
		if file.begins_with(folder + "/") and not file.begins_with(folder + "/copies/"):
			hurt.erase(file)

# Tous ses fichiers partis, il ne reste que ses copies : il revient de la plus récente.
func _empty_world(path: String, name: String) -> void:
	var folder := _folder(path, name)
	_becomes(hopes[path][name], folder, _copies(path, hopes[path][name])[0])
	# Dans de vrais dossiers, plus rien ne le distingue d'un monde supprimé dont les copies restent : le dire suffit.
	hopes[path][name].sure = not _is_real(path)
	may_change.append(folder + "/")
	_only_copies(folder)

func _move_some(from: String, to: String, entries: Array, count: int) -> void:
	for entry: String in entries.slice(0, count):
		_make(to)
		_rename(from.path_join(entry), to.path_join(entry))

# Des restes sans importance.
func _leftovers(path: String, name: String) -> String:
	var folder := _folder(path, name)
	_write(folder.path_join("joueur.json.illisible-1"), "{")
	_write(folder.path_join("zones/zone_9_9_9.bin.illisible-2"), "")
	return name + ": leftovers"

func _hurt_list(path: String, name: String) -> String:
	var list := _list(path, name)
	if list.is_empty():
		list = path.path_join(_pick(["worlds.json", "mondes-versions.json"]))
	if hurt.has(list):
		return ""
	may_change.append_array(_lists_of(path))
	return _hurt(list)

func _hurt_other_list(path: String, _name: String) -> String:
	var others := _lists_of(path).filter(func(list: String) -> bool: return FileAccess.file_exists(list) and not hurt.has(list))
	may_change.append_array(_lists_of(path))
	return _hurt(_pick(others)) if not others.is_empty() else ""

func _hurt_sub_folders(path: String, _name: String) -> String:
	var file := _data_of(path).path_join("mondes-dossiers.json")
	return _hurt(file) if not _is_real(path) and not hurt.has(file) else ""

func _hurt_note(path: String, _name: String) -> String:
	return _hurt(path.path_join("instance.json")) if not path.is_empty() and not hurt.has(path.path_join("instance.json")) else ""

func _hurt_folder(path: String, _name: String) -> String:
	var file := path.path_join("mondes/En famille/dossier.json")
	return _hurt(file, _pick(["half", "zeros", "tmp", "zeros + tmp"])) if path in [tidy, stay] and not hurt.has(file) else ""

func _hurt_top(path: String, _name: String) -> String:
	var file := path.path_join("mondes/dossier.json")
	return _hurt(file) if path in [tidy, stay] and not hurt.has(file) else ""

func _hurt_settings(path: String, _name: String) -> String:
	var file := _settings_file(path, _data_of(path), _pick(Instances.SettingsFiles.PLACES.keys()))
	return _hurt(file) if not hurt.has(file) else ""

func _hurt_library(path: String, _name: String) -> String:
	var file := _data_of(path).path_join("launcher/bibliotheque.json")
	return _hurt(file) if not hurt.has(file) else ""

# --- 1. Des pannes ensemble ---

# Dans cet ordre : un dossier qui bouge, une reprise, les lignes, les fichiers, les listes, l'instance.
const ORDER := ["_rename_folder", "_change_list", "_copy_in_explorer", "_same_name", "_same_id", "_cut_line", "_lose_line", "_hurt_file", "_hurt_base", "_cut_restore", "_hurt_copy",
	"_hurt_copies_note", "_leftovers", "_hurt_list", "_hurt_other_list", "_hurt_sub_folders", "_hurt_folder", "_hurt_top", "_hurt_settings", "_hurt_library", "_hurt_note"]
const ON_A_WORLD := ["_rename_folder", "_copy_in_explorer", "_cut_line", "_lose_line", "_hurt_file", "_hurt_file", "_hurt_base", "_hurt_base", "_cut_restore", "_hurt_copy", "_hurt_copies_note", "_leftovers",
	"_hurt_list"]
const ON_A_LIST := ["_rename_folder", "_change_list", "_copy_in_explorer", "_same_name", "_same_id", "_cut_line", "_lose_line", "_hurt_base", "_hurt_list", "_hurt_list", "_hurt_other_list", "_hurt_sub_folders"]

func _mixed() -> void:
	var asked := Array(OS.get_cmdline_user_args()).filter(func(each: String) -> bool: return each.is_valid_int())
	var first := int(asked[0]) if not asked.is_empty() else FIRST
	var last := int(asked[-1]) if not asked.is_empty() else FIRST + TURNS - 1
	for turn in range(first, last + 1):
		_draw(turn)

func _draw(turn: int) -> void:
	dice.seed = turn
	_forget_draw()
	var places := letters.keys()
	var path: String = _pick(places)
	var wanted := []
	match turn % 3:
		0:
			var name: String = _pick(hopes[path].keys())
			for time in range(2 + dice.randi() % 2):
				wanted.append([_pick(ON_A_WORLD), path, name])
		1:
			path = _pick(["", old, stay])
			for time in range(2 + dice.randi() % 2):
				wanted.append([_pick(ON_A_LIST), path, _pick(hopes[path].keys())])
		2:
			places.erase(path)
			for each: String in [path, _pick(places)]:
				wanted.append([_pick(ORDER), each, _pick(hopes[each].keys())])
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return ORDER.find(a[0]) < ORDER.find(b[0]))
	var told := []
	for each: Array in wanted:
		var said: String = call(each[0], each[1], each[2])
		if not said.is_empty():
			told.append("%s %s" % [letters[each[1]], said])
	_repair("draw %d (%s)" % [turn, "; ".join(told)])

func _forget_draw() -> void:
	hopes = sound.duplicate(true)
	hurt = {}
	may_change = []

# --- Réparer, et tout vérifier ---

# Ce que chaque fichier abîmé doit redevenir : celui d'à côté, sinon celui de sa copie la plus récente où il se lit, sinon rien.
func _settle_hopes() -> void:
	for path: String in hopes:
		for name: String in hopes[path]:
			var world: Dictionary = hopes[path][name]
			var folder := _data_of(path).path_join(world.folder)
			for file: String in world.files.keys():
				var how: String = hurt.get(folder.path_join(file), "")
				if how.is_empty() or _is_beside(how):
					continue
				if _is_fine(how):
					world.files[file] = FileAccess.get_file_as_bytes(folder.path_join(file)) if FileAccess.file_exists(folder.path_join(file)) else world.files[file]
					continue
				world.files.erase(file)
				if file == BASE or how in ["missing", "cut tmp"]:
					continue
				for copy: String in _copies(path, world):
					if FileAccess.file_exists(copy.path_join(file)) and not hurt.has(copy.path_join(file)) and file != STATS and not world.files.has(file):
						world.files[file] = FileAccess.get_file_as_bytes(copy.path_join(file))
			_ask_disk(path, world, folder)
			# Un autre porte son nom ou son numéro : sans sa ligne, c'est peut-être lui qui en change.
			var alone: bool = world.get("line_gone", false) or world.get("renamed", false) or hurt.has(_list(path, name))
			world.any_name = world.any_name or (world.get("same_name", false) and alone)
			world.any_id = world.get("any_id", false) or (world.get("same_id", false) and alone)
			if world.any_id:
				may_change.append(folder.path_join(BASE))
			# Son double, intact, garde alors le nom et la ligne.
			world.any_name = world.any_name or (world.twin and (hurt.has(folder.path_join(BASE)) or world.get("renamed", false)))

# La graine du monde est-elle encore écrite quelque part ? Lu ici simplement, sans rien du code de Réparer.
func _ask_disk(path: String, world: Dictionary, folder: String) -> void:
	var says := func(file: String) -> bool:
		for each: String in [file, file + ".tmp"]:
			var text := FileAccess.get_file_as_string(each) if FileAccess.file_exists(each) else ""
			if ["\": %d,", "\": %d\n", "\": %d}"].any(func(end: String) -> bool: return text.contains(end % world.seed)) and JSON.new().parse(text) == OK:
				return true
		return false
	if world.get("cut", false):
		# Dans de vrais dossiers, seule la note de ses copies dit où il est.
		world.sure = not _is_real(path) or not hurt.has(path.path_join("copie-des-mondes").path_join(world.folder.get_file()).path_join("copies.json"))
		return
	if says.call(folder.path_join(BASE)) or (not world.get("renamed", false) and _lists_of(path).any(says)):
		return
	world.sure = false
	world.any_what = true
	world.lost = not says.call(_data_of(path).path_join("launcher/retour.json")) and not _copies(path, world).any(func(copy: String) -> bool: return says.call(copy.path_join(BASE)) or says.call(copy.path_join("copie.json")))

# said : ce qui reste seulement dit ; then : à vérifier une fois réparé, avant que le jeu n'ouvre ; stay_open : les données restent réparées.
func _repair(label: String, said: Variant = null, then := Callable(), stay_open := false) -> void:
	_settle_hopes()
	var before := _files(true)
	var fixed := Repair.fix(Repair.look())
	var missed := fixed.filter(func(each: Dictionary) -> bool: return not each.done)
	check(missed.is_empty(), label + ": repaired" + ("" if missed.is_empty() else " — left: " + _told(missed)))
	var now := _files(true)
	_check_changes(label, before, now)
	var again := Repair.look()
	var left := again.filter(func(each: Dictionary) -> bool: return each.can)
	check(left.is_empty(), label + ": a second look finds nothing to repair" + ("" if left.is_empty() else " — found: " + _told(left)))
	if said != null:
		check(_kinds(again) == _sorted(said), "%s: only this is still said: %s%s" % [label, ", ".join(_sorted(said)), "" if _kinds(again) == _sorted(said) else " — found: " + _told(again)])
	Repair.fix(again)
	check(_files(true) == now, label + ": a second repair changes nothing")
	for each: Dictionary in again:
		for world: Dictionary in hopes.get(each.path, {}).values():
			var is_named := [world.name, world.folder.get_file()].any(func(name: String) -> bool: return each.words.contains("« %s »" % name))
			world.said = world.said or (not each.can and is_named and _is_untouched(each.path, world, before, now))
	if then.is_valid():
		then.call()
	_check_opened(label)
	if not stay_open:
		_reset()

# Ni son dossier ni ses copies de sécurité n'ont changé : dans le doute, Réparer a le droit de seulement le dire.
func _is_untouched(path: String, world: Dictionary, before: Dictionary, now: Dictionary) -> bool:
	var places := [world.folder, "copie-des-mondes/" + world.folder.get_file()].map(func(folder: String) -> String: return _data_of(path).path_join(folder).trim_prefix(base + "/") + "/")
	return not (before.keys() + now.keys()).any(func(file: String) -> bool: return before.get(file) != now.get(file) and places.any(func(place: String) -> bool: return file.begins_with(place)))

# Ce qui existait existe encore, ou est dans les copies ; et seul ce qui n'allait pas a changé, même les dates.
func _check_changes(label: String, before: Dictionary, now: Dictionary) -> void:
	var saved := {}
	for path: String in now:
		if path.begins_with(Instances.ASIDE + "/"):
			saved[now[path][0]] = true
	var lost := []
	var touched := []
	for path: String in before:
		if path.ends_with("/") or now.get(path) == before[path]:
			continue
		if (not now.has(path) or now[path][0] != before[path][0]) and not saved.has(before[path][0]):
			lost.append(path)
		if not may_change.any(func(start: String) -> bool: return (base + "/" + path).begins_with(start)):
			touched.append(path)
	for path: String in now:
		if not before.has(path) and not path.ends_with("/") and not path.begins_with(Instances.ASIDE + "/") and not may_change.any(func(start: String) -> bool: return (base + "/" + path).begins_with(start)):
			touched.append("new: " + path)
	check(lost.is_empty(), "%s: everything is still there, or kept%s" % [label, "" if lost.is_empty() else " — lost: " + ", ".join(lost)])
	check(touched.is_empty(), "%s: nothing else changes%s" % [label, "" if touched.is_empty() else " — changed: " + ", ".join(touched)])

# moved : rangés autrement depuis, ils ne sont plus forcément dans le même dossier.
func _check_opened(label: String, moved := false) -> void:
	var opened := _opened()
	var wrong := []
	var seeds := hopes.values().map(func(worlds: Dictionary) -> Array: return worlds.values().map(func(world: Dictionary) -> int: return world.seed))
	for path: String in hopes:
		# Ni un monde inventé, ni un monde supprimé qui revient (« Parti », dont les copies restent).
		for each: Dictionary in opened[path]:
			if not moved and not seeds.any(func(some: Array) -> bool: return each.seed in some):
				wrong.append("%s should not be there: %s, seed %d" % [each.name, each.folder, each.seed])
		for name: String in hopes[path]:
			var world: Dictionary = hopes[path][name]
			var called := "%s %s" % [letters[path], name]
			# Sa graine perdue ou pas, son dossier ne s'ouvre jamais avec le terrain d'un autre monde.
			for each: Dictionary in opened[path]:
				if each.folder == world.folder and each.seed != world.seed and not moved:
					wrong.append("%s is opened with the seed of another world: %d, not %d" % [called, each.seed, world.seed])
			if world.lost or (world.said and not world.sure):
				# Une reprise coupée, seulement dite : le jeu, en ouvrant, n'en met pas non plus la moitié dans un autre dossier.
				for each: Dictionary in opened[path]:
					if world.get("cut", false) and each.seed == world.seed and each.folder != world.folder and not moved:
						wrong.append("%s is only said, then the game itself puts one half of it in %s" % [called, each.folder])
				continue
			var same: Array = opened[path].filter(func(each: Dictionary) -> bool: return each.seed == world.seed)
			if same.is_empty() or same.size() > (2 if world.twin else 1):
				wrong.append("%s is there %d times" % [called, same.size()])
			var here := same.filter(func(each: Dictionary) -> bool: return moved or each.folder == world.folder)
			if here.is_empty() or (here.size() > 1 and not moved):
				wrong.append("%s is not in %s, but in %s" % [called, world.folder, same.map(func(each: Dictionary) -> String: return each.folder)])
				continue
			here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name == world.name and b.name != world.name)
			if here[0].name != world.name and not world.any_name:
				wrong.append("%s is called %s" % [called, here[0].name])
			if here[0].what != world.what and not (world.get("any_what", false) and here[0].what == world.old_what):
				wrong.append("%s has another mode: %s, not %s" % [called, here[0].what.right(60), world.what.right(60)])
			for file: String in world.files:
				var at: String = _data_of(path).path_join(here[0].folder).path_join(file)
				# Vrais dossiers : une fiche encore dans son .tmp, écrit à l'instant, y est lue ; le jeu attend quelques secondes avant de la remettre à sa place.
				if file == BASE and _is_real(path) and not FileAccess.file_exists(at) and FileAccess.file_exists(at + ".tmp"):
					at += ".tmp"
				if file == BASE and world.get("any_id", false) and _same_but_id(FileAccess.get_file_as_bytes(at), world.files[file]):
					continue
				if not FileAccess.file_exists(at) or FileAccess.get_file_as_bytes(at) != world.files[file]:
					wrong.append("%s: %s is %s" % [called, file, "not the same" if FileAccess.file_exists(at) else "gone"])
		if not path.is_empty() and (not Instances.is_instance(path) or (not moved and Folders.knows(Instances.version_of(path)) != _is_real(path))):
			wrong.append("%s is no more the same instance" % path.get_file())
	check(wrong.is_empty(), "%s: the game opens every world once, with its name, its seed, its mode and its files%s" % [label, "" if wrong.is_empty() else " — " + " | ".join(wrong)])

func _same_but_id(a: PackedByteArray, b: PackedByteArray) -> bool:
	var both := [a, b].map(func(bytes: PackedByteArray) -> Variant: return JSON.parse_string(bytes.get_string_from_utf8()))
	return both.all(func(data: Variant) -> bool: return data is Dictionary and data.erase("id")) and both[0] == both[1]

# --- Des pannes ensemble, choisies : celles que le hasard ne donne presque jamais. Celles qui ne se touchent pas sont faites en même temps ---

func _chosen() -> void:
	# Le même monde dans deux endroits, sa fiche abîmée dans les deux : ce qui se répare l'est du premier coup.
	_forget_draw()
	var twin := tidy.path_join("mondes/En famille/P Deux")
	_copy_folder(_folder("", "Deux"), twin)
	for file: String in [_folder("", "Deux").path_join(BASE), twin.path_join(BASE)]:
		_hurt(file, "zeros")
	_repair("the same world, damaged in two places")
	for how: String in ["zeros", "missing"]:
		var path: String = "" if how == "zeros" else old
		# Dans un sous-dossier, la note de ses copies abîmée avec sa fiche : plus rien de sûr ne dit qui il est, le dire suffit.
		_forget_draw()
		var note: String = _copies(tidy, hopes[tidy]["Deux"])[0].get_base_dir().path_join("copies.json")
		_hurt(note, how)
		_hurt_as(tidy, "Deux", BASE, "zeros")
		# Son dossier renommé dans l'explorateur, et sa fiche coupée avant son numéro : pareil. Mais jamais en double.
		_rename_folder(path, "Un")
		_hurt_as(path, "Un", BASE, "half")
		# Il ne reste que ses copies, et il est toujours dans sa liste : le jeu le recommencerait vide.
		_empty_world(stay if how == "zeros" else tidy, "Quatre")
		_repair("D Deux, monde.json and copies.json (%s); %s Un, renamed and monde.json cut; %s Quatre, only its copies are left" % [how, letters[path], "R" if how == "zeros" else "D"])
		# La même note abîmée, et une reprise coupée : jamais une moitié du monde dans un autre dossier. Et une autre, coupée pendant que son dossier est vide, sa ligne
		# perdue : il ne ressemble plus à un monde.
		_forget_draw()
		_hurt(note, how)
		_cut_restore_as(tidy, "Deux", false, 2)
		_lose_line(stay, "Quatre")
		_cut_restore_as(stay, "Quatre", true, 0 if how == "zeros" else 1)
		_repair("D Deux, a restore cut and copies.json (%s); R Quatre, a restore cut and its line gone" % how)

# Sa fiche coupée juste après son numéro : elle dit encore qui il est, donc quelles copies sont les siennes.
func _cut_after_id(path: String, name: String) -> void:
	var file := _folder(path, name).path_join(BASE)
	var text := FileAccess.get_file_as_string(file)
	_spoil(file, text.left(text.find(",", text.find("\"id\"")) + 1))

func _hurt_as(path: String, name: String, file: String, how: String) -> String:
	return _hurt(_folder(path, name).path_join(file), how)

# --- 2. De bout en bout : tout casser, réparer, puis jouer ---

func _used_again() -> void:
	_forget_draw()
	# Le dossier OrbMeka, et des listes : une ligne, une fiche, une liste, un joueur, un dossier renommé, une reprise coupée, l'instance elle-même.
	_lose_line("", "Un")
	_hurt_as("", "Trois", BASE, "zeros")
	_hurt_as("", "Six", "joueur.json", "zeros + tmp")
	_hurt(common.path_join("mondes-securises.json"), "half")
	_rename_folder(old, "Deux")
	_cut_line(old, "Trois")
	_cut_restore_as(old, "Quatre", false, 3)
	_hurt(old.path_join("mondes-versions.json"), "zeros")
	_hurt(old.path_join("instance.json"), "zeros")
	# De vrais dossiers : la fiche d'un monde dans un sous-dossier, une copie qui arrive, la protection, l'instance.
	_cut_after_id(tidy, "Deux")
	_cut_restore_as(tidy, "Quatre", true, 2)
	_hurt(tidy.path_join("worlds.json"), "half")
	_hurt(tidy.path_join("mondes/En famille/dossier.json"), "zeros + tmp")
	_hurt(tidy.path_join("instance.json"), "half")
	_hurt(stay.path_join("worlds.json"), "half")
	_hurt_as(stay, "Un", BASE, "half")
	_hurt_as(stay, "Six", "zones/zone_0_0_0.bin", "zeros")
	_repair("seventeen failures at once", [], Callable(), true)
	# Et après : le jeu s'en sert comme si rien ne s'était passé.
	var said := []
	for path: String in letters:
		# Renommé ou rangé autrement, un monde a une autre fiche : son nom, sa graine et son mode sont comparés, plus le fichier.
		for world: Dictionary in hopes[path].values():
			world.files.erase(BASE)
		for each: RefCounted in _catalogs(path):
			var worlds: Array = each.worlds.duplicate()
			for item: Dictionary in worlds:
				var name: String = hopes[path].keys().filter(func(key: String) -> bool: return hopes[path][key].seed == int(item.seed))[0]
				var world: Dictionary = hopes[path][name]
				match name:
					"Un":
						world.name = letters[path] + " Un, rebaptisé"
						said.append(each.rename_world(item.id, world.name))
					"Trois":
						world.twin = true
						said.append(not each.duplicate_world(item.id).is_empty())
					"Six":
						hopes[path].erase(name)
						said.append(each.delete_world(item.id))
			each.set("siblings", [])
		var first: RefCounted = _catalogs(path)[0]
		said.append(not first.create_world(letters[path] + " Neuf", "4242").is_empty())
	check(said.size() == 16 and not false in said, "repaired worlds can be renamed, copied, deleted, and a new one made: %s" % [said])
	_check_opened("played after a repair", true)
	var there := _opened()
	check(letters.keys().all(func(path: String) -> bool: return there[path].filter(func(each: Dictionary) -> bool: return each.seed == 4242).size() == 1 and not there[path].any(func(each: Dictionary) -> bool: return each.name == letters[path] + " Six")),
		"the new worlds are there, the deleted ones are not")
	# Rangés pour une autre version du jeu, et retour.
	for move: Array in [[old, Launcher.current_version()], [stay, Launcher.current_version()], [tidy, "0.1.3.3"], [tidy, Launcher.current_version()], [old, "0.1.2.6"]]:
		check(Instances.arrange_worlds(move[0], move[1]) and Instances._note(move[0], {"version": move[1]}), "%s is arranged for %s after a repair %s" % [_short(move[0]), move[1], Instances.last_error])
		# Dans un dossier protégé (« En famille », « Sécurisés »), un monde attend là le retour de sa version : pareil sans aucune panne.
		for guarded: Array in [[tidy, "Deux"], [old, "Quatre"]]:
			if move[0] == guarded[0]:
				hopes[guarded[0]][guarded[1]].lost = not Folders.knows(move[1])
		_check_opened("%s, arranged for %s" % [_short(move[0]), move[1]], true)
	var found := Repair.look().filter(func(each: Dictionary) -> bool: return each.can)
	check(found.is_empty(), "nothing to repair after all this" + ("" if found.is_empty() else " — found: " + _told(found)))
	_reset()

# --- 4. Ce qui va bien à côté ---

# Les dossiers aussi : un fichier posé puis enlevé change la date du sien.
func _dates(folder: String, result := {}) -> Dictionary:
	if not _in_trial(folder):
		return result
	result[folder] = FileAccess.get_modified_time(folder)
	for name: String in Folders.names_in(folder, true):
		result[folder.path_join(name)] = [FileAccess.get_modified_time(folder.path_join(name)), FileAccess.get_file_as_bytes(folder.path_join(name))]
	var dir := DirAccess.open(folder)
	for name: String in Folders.names_in(folder):
		if not dir.is_link(name):
			_dates(folder.path_join(name), result)
	return result

func _beside() -> void:
	_forget_draw()
	# Leur voisin de liste ou de dossier, et une instance entière.
	var fine := [_folder("", "Un"), _folder("", "Quatre"), _folder(old, "Un"), _folder(tidy, "Un"), _folder(tidy, "Trois"), tidy.path_join("copie-des-mondes/D Un"), stay, Instances.default_instance(),
		Instances.root.path_join("Souvenirs")]
	# Une date ne compte que les secondes.
	OS.delay_msec(1100)
	var before := fine.map(_dates)
	check(before.all(func(each: Dictionary) -> bool: return each.values().all(func(value: Variant) -> bool: return (value if value is int else value[0]) > 0)), "folders have dates too")
	_hurt_as("", "Trois", BASE, "zeros")
	_hurt_as("", "Six", "joueur.json", "tmp")
	_hurt(common.path_join("worlds.json"), "half")
	_hurt(common.path_join("mondes-dossiers.json"), "zeros")
	_rename_folder(old, "Deux")
	_cut_restore_as(old, "Quatre", true, 1)
	_hurt(old.path_join("instance.json"), "missing")
	_cut_after_id(tidy, "Deux")
	_hurt_as(tidy, "Quatre", "objets.json", "zeros")
	_cut_restore_as(tidy, "Quatre", false, 1)
	_hurt_settings(tidy, "")
	# P Trois n'a plus de graine nulle part : ni dans sa fiche, ni dans la moitié de liste qui reste, et il n'a pas de copie.
	_repair("healthy worlds beside damaged ones", ["-seed"], func() -> void:
		var after := fine.map(_dates)
		for index in range(fine.size()):
			var moved: Array = (before[index].keys() + after[index].keys()).filter(func(path: String) -> bool: return before[index].get(path) != after[index].get(path))
			check(moved.is_empty(), "%s was fine: not touched, not even a date%s" % [fine[index].trim_prefix(base + "/"), "" if moved.is_empty() else " — " + ", ".join(moved)]))

# --- 5. Les pannes de la table que reparer_test.gd n'essaie pas ---

func _spoil(file: String, text: String) -> void:
	_write(file, text)
	hurt[file] = "dirt"
	may_change.append(file)

# Ce que le jeu ou le launcher répare lui-même, ou qui est normal : rien n'est dit, rien ne change ; puis il le fait.
func _left_alone() -> void:
	_forget_draw()
	var top := tidy.path_join("mondes")
	# De bons fichiers, avec un reste entier et plus vieux à côté.
	for folder: String in [_folder("", "Un"), _folder(old, "Un"), _folder(tidy, "Deux")]:
		_write(folder.path_join(BASE + ".tmp"), JSON.stringify(_json(folder.path_join(BASE)).merged({"nom": "Vieux nom"}, true), "\t"))
		_write(folder.path_join("joueur.json.tmp"), "{\"position\": [1, 2, 3]}")
		_write_bytes(folder.path_join("zones/zone_3_0_0.bin.tmp"), FileAccess.get_file_as_bytes(folder.path_join("zones/zone_0_0_0.bin")))
	for list: String in [common.path_join("worlds.json"), old.path_join("mondes-securises.json")]:
		_write(list + ".tmp", Catalog._list_text([]))
	_write(old.path_join("instance.json.tmp"), "{\"version\": \"0.1.2.5\", \"rangement\": 1}")
	_write(top.path_join("En famille/dossier.json.tmp"), "{\"format\": 1}")
	# Les dossiers de passage d'une copie de sécurité ; des copies qui ne se lisent plus, ou qui ont perdu leur note.
	for root: String in [_folder("", "Un").path_join("copies"), tidy.path_join("copie-des-mondes/D Un")]:
		for name: String in [".vieux", ".en-cours", ".reprise"]:
			_write(root.path_join(name).path_join("joueur.json"), "{}")
	_break(_copies("", hopes[""]["Un"])[0].path_join("joueur.json"), "zeros")
	_break(_copies("", hopes[""]["Quatre"])[0].path_join("copie.json"), "missing")
	_break(_copies(old, hopes[old]["Un"])[0].path_join(BASE), "half")
	_break(tidy.path_join("copie-des-mondes/D Un/copies.json"), "missing")
	_break(tidy.path_join("copie-des-mondes/D Quatre/copies.json"), "zeros")
	# Deux dossiers « principale », une exception recopiée ailleurs, un dossier sans sa fiche, une suppression coupée.
	for name: String in ["Vieux A", "Vieux B"]:
		_write(top.path_join(name).path_join("dossier.json"), JSON.stringify({"format": 1, Folders.OLD: Folders.MAIN}))
	_write_bytes(top.path_join("Ailleurs/dossier.json"), FileAccess.get_file_as_bytes(top.path_join("En famille/Été/dossier.json")))
	_break(top.path_join("En famille/Été/dossier.json"), "missing")
	_copy_folder(_folder(tidy, "Six"), top.path_join(".supprime-77"))
	# La dernière instance ouverte, une copie de mondes coupée, un brouillon de « Mon jeu », la Poubelle, les notes d'une partie, des réglages pas encore rangés.
	_break(Instances.root.path_join(Instances.CHOICE), "half")
	_write(tidy.path_join("instance.json"), JSON.stringify(_json(tidy.path_join("instance.json")).merged({Instances.COPYING_KEY: true}, true), "\t"))
	_write(Instances.root.path_join(Instances.DRAFT + "9/instance.json"), "{\"version\": \"0.1")
	_write(Instances.common.get_base_dir().path_join("OrbMeka-bureau/applications/poubelle/contenu/1/D Jeté/monde.json"), "{")
	for name: String in Repair.NOTES:
		_write(old.path_join("launcher").path_join(name), "{\"version\": \"0.0")
	var theme := _settings_file(tidy, tidy, "video.json")
	_rename(theme, tidy.path_join("parametres/video.json"))
	# Pas une panne : seulement à mettre à jour (0.1.3.7).
	_look("what the game or the launcher does itself, and what is normal", ["update"])
	_check_opened("what the game does itself")
	var mains := ["Vieux A", "Vieux B"].filter(func(name: String) -> bool: return _json(top.path_join(name).path_join("dossier.json")).get(Folders.OLD) == Folders.MAIN)
	check(mains.size() == 1 and not DirAccess.dir_exists_absolute(top.path_join(".supprime-77")), "the game keeps one main folder, and ends what the player deleted")
	check(Instances.default_instance().get_file() == Instances.MINE, "« Mon jeu » is found by its mark")
	check(Instances.SettingsFiles.arrange(tidy.path_join("parametres"), true) and FileAccess.get_file_as_bytes(theme) == _was(theme), "the settings go to their place, the same")
	_reset()
	# Un monde nommé « zones », fondu par Windows avec le terrain de celui où il a été glissé : le jeu le montre bloqué, avec le remède.
	for file: String in [BASE, "joueur.json", STATS]:
		_write_bytes(_folder(tidy, "Un").path_join("zones").path_join(file), FileAccess.get_file_as_bytes(_folder(tidy, "Six").path_join(file)))
	var found := Repair.look()
	check(found.size() == 1 and not found[0].can and ["zones", "D Un", "D Six"].any(func(name: String) -> bool: return found[0].words.contains("« %s »" % name)), "a world mixed with the ground of another is said — found: " + _told(found))
	var mixed := _files(true)
	check(Repair.fix(found).is_empty() and _files(true) == mixed, "a mixed world is not touched")
	check(_catalogs(tidy)[0].blocked.any(func(each: Dictionary) -> bool: return each.folder.ends_with("D Un/zones") and each.why == "damaged"), "the game shows it blocked")
	_reset()
	if OS.has_feature("windows"):
		_links()

# À la place d'un lien, un vrai dossier où une ancienne version a fait un monde ; et un lien vers une instance partie ailleurs.
func _links() -> void:
	var links := common.path_join("launcher").path_join(Instances.LINKS)
	var link := links.path_join(old.md5_text().left(8)).path_join(Instances.TAIL)
	var is_link := func(path: String) -> bool:
		var dir := DirAccess.open(path.get_base_dir()) if DirAccess.dir_exists_absolute(path.get_base_dir()) else null
		return dir != null and dir.is_link(path.get_file())
	check(is_link.call(link), "Vieille is read by its link")
	_erase(link)
	_write(link.path_join("mondes/Égaré/monde.json"), "{\"nom\": \"Égaré\"}")
	var left := links.path_join("00000000").path_join(Instances.TAIL)
	var gone := Instances.root.path_join("Partie")
	_write(gone.path_join("instance.json"), "{\"version\": \"0.1.2.6\", \"rangement\": 1}")
	_make(left.get_base_dir())
	if _in_trial(left) and _in_trial(gone):
		Instances._link(left, gone)
	check(is_link.call(left), "a link to an instance that will leave")
	_delete_folder(gone)
	_look("a real folder instead of a link, and a link that leads nowhere", [])
	check(Instances.address(old) == link and is_link.call(link), "the launcher makes the link again")
	check(_files().keys().any(func(path: String) -> bool: return path.contains(Instances.ASIDE) and path.ends_with("mondes/Égaré/monde.json")), "what was in its place is kept aside")
	Instances._sweep()
	check(not is_link.call(left) and is_link.call(link), "the link that leads nowhere is removed, not the other")
	_check_opened("links repaired by the launcher")
	_reset()

func _never_tried() -> void:
	_forget_draw()
	var noted: Dictionary = _catalogs(tidy)[0].find_world(ids[tidy]["Trois"]).duplicate(true)
	# Des listes entières, mais pas comme il faut : chaque monde y revient, d'après son dossier.
	_spoil(common.path_join("worlds.json"), "{\"version\": 1, \"worlds\": {}}")
	_spoil(common.path_join("mondes-securises.json"), "[]")
	_spoil(old.path_join("worlds.json"), "{\"version\": 1, \"worlds\": 6}")
	# Le terrain comme au tout début de la 0.0.5 : il ne reste que celui d'à côté ; ou plein de zéros, et une copie l'a.
	var ground := "zones/modifications.json"
	var bytes := "{\"format\": 1, \"blocs\": [[1, 2, 3, 4]]}".to_utf8_buffer()
	for each: Array in [["", "Six", "tmp"], [old, "Quatre", "zeros"]]:
		for folder: String in [_folder(each[0], each[1])] + _copies(each[0], hopes[each[0]][each[1]]):
			_write_bytes(folder.path_join(ground), bytes)
		hopes[each[0]][each[1]].files[ground] = bytes
		_hurt_as(each[0], each[1], ground, each[2])
	# La copie la plus récente est abîmée elle aussi : celle d'avant sert.
	var last: String = _copies(tidy, hopes[tidy]["Un"])[0]
	var before := last.get_base_dir().path_join("2026-12-24 10h00 - version 0.1.3.6")
	_copy_folder(last, before)
	_write(before.path_join("joueur.json"), "{\"position\": [4, 4, 4]}")
	_hurt(last.path_join("joueur.json"), "zeros")
	_hurt_as(tidy, "Un", "joueur.json", "zeros")
	# La fiche d'un monde dans un sous-dossier : seule la note de sa copie dit encore sa graine ; pour l'autre, seulement la dernière partie dans une autre version.
	_hurt_as(tidy, "Deux", BASE, "zeros")
	_hurt(_copies(tidy, hopes[tidy]["Deux"])[0].path_join(BASE), "zeros")
	_hurt_as(tidy, "Trois", BASE, "zeros")
	_write(tidy.path_join("launcher/retour.json"), JSON.stringify({"version": "0.1.2.6", "mondes": {}, "lignes": {noted.id: noted}, "choix": []}, "\t"))
	# Les notes d'une partie, il ne reste que celles d'à côté ; un réglage pas encore rangé, et coupé.
	var notes := {old.path_join("launcher/retour-en-cours.json"): "{\"version\": \"0.0.5.10\", \"programme\": 0}", stay.path_join("launcher/partie-en-cours.json"): "{\"version\": \"0.1.3.3\", \"programme\": 0}"}
	for file: String in notes:
		_write(file + ".tmp", notes[file])
		may_change.append(file)
	var flat := tidy.path_join("parametres/video.json")
	_rename(_settings_file(tidy, tidy, "video.json"), flat)
	_hurt(flat, "half")
	may_change.append_array([_settings_file(tidy, tidy, "video.json"), Instances.own_settings("repair")])
	_repair("failures never tried before", null, func() -> void:
		for file: String in notes:
			check(FileAccess.get_file_as_string(file) == notes[file], "%s is back" % file.trim_prefix(base + "/"))
		var there: Variant = _json(_settings_file(tidy, tidy, "video.json"))
		check(not FileAccess.file_exists(flat) and there is Dictionary and there.get("a_premier") == 1.0, "a setting not arranged yet: repaired, then arranged, what is readable stays"))
	# Une instance sans aucune de ses deux fiches : ses sous-dossiers et leurs mondes sont toujours là.
	_forget_draw()
	for file: String in ["instance.json", "mondes/dossier.json"]:
		_hurt(tidy.path_join(file), "missing")
	_repair("an instance without its two notes", null)
