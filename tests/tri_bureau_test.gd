extends SceneTree
# OrbMeka Bureau 0.4 (#500) : trier, filtrer et les colonnes d'Instances, de Stockage et de la Poubelle. Seulement des exemples : rien n'est lu ni écrit sur le disque.
const Versions = preload("res://scripts/menus/version_ranges.gd")
const Sort = preload("res://scripts/launcher/list_sort.gd")
const Columns = preload("res://scripts/launcher/list_columns.gd")
const InstancesPage = preload("res://scripts/launcher/launcher_instances.gd")
const TrashPage = preload("res://scripts/launcher/trash_page.gd")
const StoragePage = preload("res://scripts/launcher/storage_page.gd")
const Storage = preload("res://scripts/launcher/storage.gd")
const Examples = preload("res://tools/capture_listes.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")

var checks := 0
var failures := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func frames(count := 4) -> void:
	for index in range(count):
		await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.theme = LauncherTheme.build(1.0, "dark")
	_versions()
	_order()
	_limits()
	await _columns()
	await _instances()
	await _trash()
	await _storage()
	print("RESULT: %d desk sorting checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _versions() -> void:
	# Son exemple (#538) : de la 0.0.9.7 à la 0.0.8.72, et de la 0.0.8.38 à la 0.0.8.4.
	var wanted := {"seules": ["0.1.4"], "plages": [["0.0.9.7", "0.0.8.72"], ["0.0.8.4", "0.0.8.38"]]}
	var suits := func(version: String) -> bool: return Versions.suits(version, wanted)
	check(["0.0.9.7", "0.0.8.72", "0.0.9", "0.0.8.38", "0.0.8.4", "0.0.8.10", "0.1.4"].all(suits), "ranges: both ends, either way round, and a version alone")
	check(not ["0.0.8.50", "0.0.8.3", "0.0.9.8", "0.1.4.1", ""].any(suits), "nothing between two ranges, nor an unknown version")
	check(Versions.suits("", {"seules": ["?"], "plages": []}) and Versions.suits("", Versions.nothing()), "unknown: only when asked, or without a filter")
	check(Versions.sorted(["0.1.9", "", "0.1.10", "0.1.9"]) == ["0.1.10", "0.1.9", "?"], "numbers, not letters; each once; the unknown last")

func _sorting(levels: Array) -> RefCounted:
	var sort := Sort.new()
	sort.offered = Sort.CRITERIA.keys()
	sort.levels = levels
	return sort

func _order() -> void:
	var known := [{"nom": "Été", "version": "0.1.9", "mondes": 2}, {"nom": "arbre", "version": "0.1.10", "mondes": -1}, {"nom": "Lac 10", "version": "0.1.9", "mondes": 5}, {"nom": "Lac 2", "version": "", "mondes": 5}]
	check(_sorting([]).order(known) == [0, 1, 2, 3], "no level: as read")
	check(_sorting([{"par": "nom", "sens": "montant"}]).order(known) == [1, 0, 3, 2], "names: no accents, numbers in order")
	check(_sorting([{"par": "version", "sens": "descendant"}, {"par": "nom", "sens": "descendant"}]).order(known) == [1, 2, 0, 3], "a second level for what is equal; unknown last")
	check(_sorting([{"par": "mondes", "sens": "montant"}]).order(known) == [0, 2, 3, 1], "unknown last, both ways")
	var sort := _sorting(_sorting([])._levels_from([{"par": "nom", "sens": "?"}, {"par": "nom", "sens": "montant"}, {"par": "plus tard"}, 3]))
	check(sort.levels == [{"par": "nom", "sens": "montant"}], "a strange file: only what is known, once")
	sort.add_level()
	sort.choose(1, "nom")
	check(sort.levels.size() == 2 and sort.levels[1].par == "nom", "a criterion already taken: they swap")

func _limits() -> void:
	var now := 1_800_000_000
	var sort := _sorting([])
	var suits := func(days: int) -> bool: return sort.suits({"nom": "a", "partie": now - days * 86400}, now)
	sort.set_limit("partie", 0, 10)
	check(suits.call(10) and suits.call(400) and not suits.call(9), "a minimum only")
	sort.set_limit("partie", 1, 3)
	check([3, 7, 10].all(suits) and not suits.call(2) and not suits.call(11), "both, even the wrong way round")
	check(not sort.suits({"nom": "a", "partie": 0}, now), "never played: not in a number of days")
	sort.set_limit("partie", 0, -1)
	sort.set_limit("partie", 1, 0)
	check(suits.call(0) and suits.call(-2) and not suits.call(1), "today is zero; a date to come counts as today")
	sort.set_limit("partie", 1, -1)
	check(sort.filters() == 0, "both empty: no filter left")
	sort.set_name_wanted("ete")
	check(sort.filters() == 1 and sort.suits({"nom": "Mon Été"}, now) and not sort.suits({"nom": "Hiver"}, now), "a name, without accents")

func _columns() -> void:
	var list := Columns.new()
	root.add_child(list)
	var add := func(needs: float, indent := 0.0) -> Control:
		var node := Control.new()
		node.custom_minimum_size.y = 50
		if needs > 0.0:
			node.set_meta("needs", func() -> float: return needs)
		node.set_meta("indent", indent)
		list.add_child(node)
		return node
	var nodes := [add.call(300), add.call(300), add.call(700), add.call(300), add.call(0), add.call(300), add.call(300, 46.0)]
	list.size = Vector2(1000, 10)
	await frames()
	check(list.columns == 2 and nodes[1].position == Vector2(504, 0) and nodes[0].size.x == 496.0, "two columns")
	check(nodes[2].size.x == 1000.0 and nodes[2].position.y == 56.0 and nodes[3].position.y == 112.0, "too long: a whole line, and the next one starts under it")
	check(nodes[4].size.x == 1000.0 and nodes[6].position == Vector2(46, 280), "no width said: a whole line; inside a folder: shifted, on its own line")
	check(list.get_combined_minimum_size().y == 330.0, "its height")
	nodes[2].free()
	list.size.x = 980
	await frames()
	check(list.columns == 3, "three, only when all of them fit")
	list.size.x = 500
	await frames()
	check(list.columns == 1, "too narrow: one")
	list.free()

func _names(page: Control) -> Array:
	return page.list.get_children().filter(func(node: Control) -> bool: return node.visible and not node.is_queued_for_deletion()).map(func(node: Control) -> String:
		for id: String in page.rows:
			if page.rows[id].row == node:
				return id.get_file() if not id.is_empty() else "anciennes"
		return "?")

func _instances() -> void:
	var page: Control = InstancesPage.new()
	page.examples = Examples.instances()
	root.add_child(page)
	page.open()
	await frames(8)
	var long := "Le très long nom de mon instance de souvenirs"
	check(_names(page) == ["anciennes", "Famille", "Cabanes", "Course", "Lac", "Essais", long, "Mon jeu", "Montagne", "Vieux mondes"], "no sorting: as before")
	check(page.rows["exemple/Montagne"].row.position.y == page.rows["exemple/Vieux mondes"].row.position.y and page.rows["exemple/" + long].row.size.x > 1000.0, "side by side, except a long name")
	page.sorting.sort.levels = [{"par": "version", "sens": "descendant"}, {"par": "mondes", "sens": "montant"}]
	page.sorting._sorted([0, "par"])
	check(_names(page) == ["anciennes", "Famille", "Lac", "Course", "Cabanes", "Mon jeu", "Montagne", "Essais", long, "Vieux mondes"], "sorted inside each folder")
	page.sorting.set_everywhere()
	check(_names(page) == ["anciennes", "Mon jeu", "Montagne", "Lac", "Course", "Cabanes", "Essais", long, "Vieux mondes"], "all folders together")
	check(page.rows["exemple/Famille/Lac"].row.tooltip_text.contains("Famille"), "and where each one is")
	page.sorting.set_everywhere()
	page.sorting.toggle("filtrer")
	page.sorting.open_topic("version")
	page.sorting.add_range.pressed.emit()
	page.sorting.sort.wanted.versions.plages[0] = ["0.1.3.11", "0.1.3.9"]
	page.sorting.choices["0.1.4.1"].pressed.emit()
	check(_names(page) == ["Famille", "Course", "Cabanes", "Mon jeu"], "a range and a version: only the folder that holds one stays")
	check(page.sorting.count_label.text == "3 instances sur 8", "how many are left")
	page.sorting.clear_filter()
	page.sorting.open_topic("partie")
	page.sorting.limits[0].text = "2"
	page.sorting.limits[0].text_changed.emit("2")
	page.sorting.limits[1].text = "1x0"
	page.sorting.limits[1].text_changed.emit("1x0")
	check(page.sorting.limits[0].has_focus(), "still writing there: the list changed, not the field")
	check(page.sorting.limits[1].text == "10" and _names(page) == ["Famille", "Course", "Montagne"], "a number of days, digits only")
	page.sorting.clear_filter()
	page.sorting.sort.set_limit("creation", 1, 80)
	page.sorting._filtered()
	check(_names(page) == ["Famille", "Course", "Cabanes", "Montagne", "Essais"], "created at most 80 days ago; the old versions of the game have no such date")
	check(page.rows["exemple/Montagne"].row.tooltip_text.contains("\nCréée le ") and not page.rows[""].row.tooltip_text.contains("Créée"), "the day it was created, on hover")
	page.sorting.clear_filter()
	page.sorting.sort.set_limit("partie", 0, 2)
	page.sorting._filtered()
	check(page.bar_back() and page.sorting.topic.is_empty() and page.bar_back() and page.sorting.opened.is_empty() and not page.bar_back(), "Escape: the choices, then the panel, then the page")
	page.free()

func _trash() -> void:
	var page: Control = TrashPage.new()
	page.examples = Examples.thrown()
	root.add_child(page)
	page.use_theme(root.theme, "dark")
	page.open()
	await frames(8)
	check(_names(page)[0] == "Vallée" and page.empty_button.visible, "the last thrown first")
	page.sorting.sort.levels = [{"par": "genre", "sens": "montant"}, {"par": "taille", "sens": "descendant"}]
	page.sorting._sorted([0, "par"])
	check(_names(page).slice(0, 3) == ["Essais", "Le tout premier monde que j'avais fait avec mon frère", "Vallée"], "by kind, then the biggest")
	page.sorting.sort.wanted.genres = ["monde"]
	page.sorting._filtered()
	check(_names(page).size() == 3 and not page.empty_button.visible, "a filter hides some: emptying everything is not offered")
	page.sorting.clear_filter()
	check(_names(page).size() == 7 and page.empty_button.visible, "no filter: everything is back")
	page.free()

func _storage() -> void:
	# Un monde des « Anciennes versions du jeu » : ses copies sont une adresse, pas une liste ; les copies d'un monde, elles, s'additionnent.
	check(StoragePage._facts({"name": "Ancien", "size": 12, "copies": "exemple/copies"}).taille == 12 and StoragePage._facts({"world": "Lac", "copies": [{"size": 3}, {"size": 4}]}).taille == 7, "an old world keeps its own size, copies add up")
	var page: Control = StoragePage.new()
	page.examples = Examples.stored()
	root.add_child(page)
	page.use_theme(root.theme, "dark")
	page.open()
	page.choose(Storage.WORLDS)
	await frames()
	check(not page.rows.has("worlds|exemple/Mon jeu|exemple/mondes/Plage"), "folded")
	page.sorting.sort.set_name_wanted("plage")
	page.sorting._filtered()
	check(page.rows.has("worlds|exemple/Mon jeu|exemple/mondes/Plage") and not page.rows.has("worlds|") and not page.rows.has("worlds|exemple/Mon jeu|exemple/mondes/Lac bleu"), "a filter unfolds what it found, and only that")
	page.rows["worlds|exemple/Mon jeu"].open.pressed.emit()
	check(not page.rows.has("worlds|exemple/Mon jeu|exemple/mondes/Plage"), "and it can still be folded")
	page.sorting.clear_filter()
	page.opened = {"versions|exemple/Mon jeu": true}
	page.choose(Storage.VERSIONS)
	page.sorting.sort.wanted.versions.plages = [["0.1.3.7", "0.1.3.9"]]
	page.sorting._filtered()
	check(page.rows.keys().filter(func(key: String) -> bool: return key.begins_with("versions|exemple/Mon jeu|")).size() == 3, "versions in a range")
	page.choose(Storage.BIN)
	check(page.sorting.sort.filters() == 0 and page.rows[Storage.BIN].bin.visible, "another picture: the filter is gone")
	page.sorting.sort.set_name_wanted("monde")
	page.sorting._filtered()
	check(not page.rows[Storage.BIN].bin.visible, "emptying the whole bin is not offered while some of it is hidden")
	# Une copie cachée par le filtre ne part pas avec les autres.
	page.choose(Storage.COPIES)
	var home := "copies|exemple/Mon jeu|exemple/mondes/En famille/Vallée du lac"
	page.opened = {"copies|exemple/Mon jeu": true}
	page._show_part()
	check(page.rows[home].has("bin"), "all its copies can go")
	page.sorting.sort.set_limit("taille", 0, 15)
	page.sorting._filtered()
	check(page.rows.has(home) and not page.rows[home].has("bin"), "not when one of them is hidden")
	page.free()
