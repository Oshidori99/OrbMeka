extends SceneTree
# 0.1.3.2 (#440) : « Mes mondes » : la version de chaque monde, le monde venu d'une version plus récente (montré dans « Versions
# sécurisées », ouvert seulement après une copie), les copies à la main, la page « Copies », le monde supprimé dont on garde les copies.
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
var checks := 0
var failures := 0
var app: Control
var opened := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func set_version(catalog: Catalog, id: String, version: String) -> void:
	var stats := Catalog.WorldMetadata.read_stats(catalog.world_folder(id))
	stats.merge({"version_creation": "0.0.9.61", "version_monde": version, "version_ouverture": version, "derniere_ouverture": "2026-12-24T18:05:00"}, true)
	Catalog.WorldMetadata.write_stats(catalog.world_folder(id), stats)

func change(id: String) -> void:
	var place: String = app.place_of(id).folder
	var stats := Catalog.WorldMetadata.read_stats(place)
	stats.ouvertures = int(stats.get("ouvertures", 0)) + 1
	Catalog.WorldMetadata.write_stats(place, stats)

# Le bouton d'une question qui porte ces mots.
func answer(words: String) -> void:
	for button: Button in app.question_choices.get_children():
		if button.text.contains(words):
			button.pressed.emit()
			return
	check(false, "answer « %s » offered" % words)

func select(id: String) -> void:
	app.show_page("worlds")
	app.refresh_world_list(id)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var trial := Essais.dossier("menu-copies-test")
	var here := Catalog.WorldMetadata.game_version()
	var catalog := Catalog.new(trial.path_join("mondes.json"))
	var lake: String = catalog.create_world("Lac", "1").id
	var hill: String = catalog.create_world("Colline", "2").id
	var later: String = catalog.create_world("Futur", "3").id
	set_version(catalog, hill, "0.0.9.61")
	set_version(catalog, later, "99.0.0.1")
	# Un terrain que ce jeu ne connaît pas encore.
	var beyond: String = catalog.create_world("Ailleurs", "4").id
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(catalog.storage_path))
	for item: Dictionary in raw.worlds:
		if item.id == beyond:
			item.generation.version = Catalog.Generation.VERSION + 1
	var file := FileAccess.open(catalog.storage_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	app.catalog = Catalog.new(trial.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	await process_frame
	# La liste : une version par monde.
	select(lake)
	var marks: Array = app.world_marks.map(func(mark: Dictionary) -> Array: return [mark.text, mark.state])
	check(app.world_list.item_count == 2 and marks == [[here, "same"], ["0.0.9.61", "older"]], "each world shows its version, older ones in another colour (%s)" % str(marks))
	# 0.1.3.3 : la version de création, puis la plus récente ; jamais notée : « inconnue ».
	check(app.versions_text("0.1.3.2", "0.0.9.32", "older") == "0.0.9.32 → 0.1.3.2" and app.versions_text("0.1.3.2", "", "older") == "inconnue → 0.1.3.2" and app.versions_text("", "", "unknown") == "version inconnue" and app.versions_text("99.0", "0.1", "newer") == "0.1 → ▲ 99.0", "made with one version, played in another: both, in that order")
	check(app.world_line.visible and app.world_line.text.contains(here) and app.world_line.text.contains("aucune copie"), "the chosen world says its versions and its copies")
	check(app.list_message.text.contains("plus récente") and app.list_tabs.versions.text.contains("(2)"), "newer worlds are announced and counted in the third list")
	# Plus récent que ce jeu : dans « Versions sécurisées », sans bouger.
	var before: String = app.place_of(later).folder
	app.show_world_list("versions")
	check([app.world_list.get_item_text(0), app.world_list.get_item_text(1)] == ["Futur", "Ailleurs"] and app.world_marks[0].text.contains("99.0.0.1") and app.world_marks[0].state == "newer", "newer worlds are shown in the third list")
	check(app.shelves.list_of(later) == "default" and app.place_of(later).folder == before and app.catalog == app.shelves.catalogs.default, "their files did not move")
	check(not app.open_button.disabled and not app.copy_button.disabled and app.rename_button.disabled and app.duplicate_button.disabled and app.world_settings_button.disabled and app.move_button.disabled, "a newer world: open and copy only")
	app.world_list.select(1)
	app._update_world_actions()
	check(app.open_button.disabled and app.delete_button.disabled and not app.copies_button.disabled and app.world_line.text.contains("ne peut pas s'ouvrir"), "a world with an unknown terrain never opens, and it is said")
	app.open_selected_world()
	check(app.page == "worlds", "even with a double click")
	# Avertissement, annuler, puis copie et ouverture.
	app.world_list.select(0)
	app._update_world_actions()
	app.open_selected_world()
	check(app.page == "copies_question" and app.question_message.text.contains("99.0.0.1") and app.question_message.text.contains(here) and app.question_cancel.has_focus(), "opening it warns first, « Annuler » by default")
	app.question_cancel.pressed.emit()
	check(app.page == "worlds" and Copies.count(before) == 0 and app.loading_id.is_empty(), "cancelled: nothing done")
	app.open_checked_world(later)
	answer("ouvrir quand même")
	check(app.loading_id == later and Copies.count(before) == 1, "a copy is made, then it opens")
	app.finish_loading()
	check(is_instance_valid(app.active_world), "the world is open")
	app.return_to_worlds()
	await process_frame
	check(Copies.WorldMetadata.world_version(Copies.WorldMetadata.read_stats(before)) == "99.0.0.1" and app.is_newer_world(later), "played here, it still belongs to the newer version")
	# Copies à la main.
	app.show_world_list("default")
	select(lake)
	app.copy_button.pressed.emit()
	var home: String = app.place_of(lake).folder
	check(app.page == "worlds" and Copies.count(home) == 1 and app.list_message.text.contains("faite") and app._selected_world_id() == lake, "« Faire une copie » from the list")
	app.copy_button.pressed.emit()
	check(Copies.count(home) == 1 and app.list_message.text.contains("pas changé"), "nothing changed: no useless copy, and it is said")
	for index in range(2):
		change(lake)
		app.copy_button.pressed.emit()
	check(Copies.count(home) == 3 and app.page == "worlds", "three copies without a question")
	change(lake)
	app.copy_button.pressed.emit()
	check(app.page == "copies_question" and app.question_message.text.contains("3 copies") and Copies.count(home) == 3, "the fourth one asks first")
	app.question_cancel.pressed.emit()
	check(app.page == "worlds" and Copies.count(home) == 3, "cancelled: no copy, none removed")
	app.copy_button.pressed.emit()
	answer("Tout garder")
	check(Copies.count(home) == 4 and app.page == "worlds", "all kept")
	change(lake)
	app.copy_button.pressed.emit()
	answer("3 dernières")
	check(app.page == "copies_question" and app.question_message.text.contains("pour toujours") and Copies.count(home) == 4, "removing older ones asks again")
	answer("Confirmer")
	check(Copies.count(home) == 3 and not Copies.same(home).is_empty(), "the three latest stay, the new one included")
	# La page « Copies ».
	select(lake)
	app.copies_button.pressed.emit()
	check(app.page == "copies" and app.copies_list.get_child_count() == 3 and app.copies_title.text.contains("3 copies"), "the page lists them")
	var list := Copies.list(home)
	app.ask_remove_copy(list[2])
	answer("Confirmer")
	check(app.page == "copies" and app.copies_list.get_child_count() == 2 and not app.catalog.find_world(lake).is_empty(), "one removed, the world itself stays")
	var opens := int(Copies.WorldMetadata.read_stats(home).ouvertures)
	app.ask_restore(list[1])
	answer("Reprendre")
	check(app.page == "worlds" and int(Copies.WorldMetadata.read_stats(home).ouvertures) == opens - 1 and app._selected_world_id() == lake and app.list_message.text.contains("revenu"), "going back to a copy (%s)" % app.list_message.text)
	check(Copies.count(home) == 2, "today's world was already in a copy: none added")
	# Supprimer en gardant les copies, puis reprendre.
	app.request_delete()
	check(app.delete_keep_button.visible and app.delete_confirm_button.text.contains("2 copies"), "deleting a world with copies offers to keep them")
	app.delete_keep_button.pressed.emit()
	check(app.catalog.find_world(lake).is_empty() and Copies.count(home) == 2 and not FileAccess.file_exists(home.path_join("monde.json")), "the world is gone, its copies stay")
	var last: int = app.world_list.item_count - 1
	check(app.world_list.get_item_text(last) == "Lac" and app.world_marks[last].text.contains("supprimé"), "a grey line remains")
	app.world_list.select(last)
	app._update_world_actions()
	check(app.copy_button.disabled and app.rename_button.disabled and not app.delete_button.disabled and app.open_button.text.contains("copies"), "that line only leads to its copies")
	app.open_selected_world()
	check(app.page == "copies" and not app.copies_make.visible, "its page")
	app.ask_restore(Copies.list(home)[0])
	answer("Reprendre")
	check(app.catalog.find_world(lake).get("name") == "Lac" and FileAccess.file_exists(home.path_join("monde.json")) and app.shelves.removed_in("default").is_empty(), "taken back: the world is in its list again")
	app.request_delete()
	app.delete_keep_button.pressed.emit()
	app.world_list.select(app.world_list.item_count - 1)
	app._update_world_actions()
	app.request_delete()
	check(app.page == "copies_question" and app.question_message.text.contains("n'en restera rien"), "removing the last trace is said clearly")
	answer("Confirmer")
	check(app.page == "worlds" and not DirAccess.dir_exists_absolute(home), "nothing left of it")
	select(hill)
	app.request_delete()
	check(not app.delete_keep_button.visible and app.delete_confirm_button.text == "🗑️ Confirmer la suppression", "a world without copies: the usual question")
	app.cancel_world_action()
	# Liste relue : un monde créé ailleurs (une autre version du jeu) apparaît et reste.
	var other := Catalog.new(trial.path_join("mondes.json"))
	var elsewhere: String = other.create_world("Venu d'ailleurs", "9").id
	app.reload_worlds()
	app.catalog.rename_world(hill, "Coteau")
	check(not Catalog.new(trial.path_join("mondes.json")).find_world(elsewhere).is_empty(), "a world made by another version survives this game's next save")
	# Changer de thème après une page refaite : aucune erreur de bouton effacé.
	app.settings.values.theme_mode = "light"
	select(hill)
	check(app.version_color("newer") == app.VERSION_COLORS.newer[1], "light theme: darker colours")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(app)
	app.free()
	await process_frame
	Essais.effacer("menu-copies-test")
	print("RESULT: %d world copies menu checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
