extends SceneTree
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const PATH := "res://.godot/essais/tests/world_management/world-management-test.json"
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
	if OS.get_cmdline_user_args().has("--verify-restart"):
		var reopened := Catalog.new(PATH)
		check(reopened.worlds.size() == 1 and reopened.worlds[0].name == "Mon monde renommé", "new process restores rename and confirmed deletion")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		print("RESULT: %d restart checks, %d failures" % [checks, failures])
		quit(failures)
		return
	# Seulement au premier lancement : le deuxième programme relit ces fichiers.
	Essais.du_test("world_management")
	var catalog := Catalog.new(PATH)
	var first: Dictionary = catalog.create_world("Mon monde")
	var second: Dictionary = catalog.create_world("À supprimer")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	# Réglages par défaut isolés : jamais ceux du joueur (user://settings.json).
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/world_management/test-default-settings.json")
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	app.show_page("worlds")
	check(not app.rename_button.disabled and not app.delete_button.disabled, "selected world enables rename and delete")
	app.rename_button.pressed.emit()
	check(app.page == "rename" and app.rename_field.text == first.name, "rename pre-fills selected world's name")
	app.rename_field.text = " "
	app.confirm_rename()
	check(app.page == "rename" and not app.rename_error.text.is_empty(), "rename rejects blank name")
	app.rename_field.text = second.name
	app.confirm_rename()
	check(app.page == "rename", "rename rejects another world's name")
	app.rename_field.text = " Mon monde renommé "
	app.confirm_rename()
	check(app.page == "worlds" and app.world_list.get_item_text(0) == "Mon monde renommé", "rename refreshes list with trimmed name")
	check(catalog.find_world(first.id).seed == first.seed and catalog.find_world(first.id).id == first.id, "rename preserves identity and seed")
	check(Catalog.new(PATH).find_world(first.id).name == "Mon monde renommé", "rename is written to disk")
	# 0.0.6 : monde d'une ancienne génération : « ! » jaune et avertissement avant d'entrer.
	var Generation = load("res://scripts/terrain/world_generation.gd")
	var old_options: Dictionary = Generation.defaults()
	old_options.version = Generation.VERSION - 1
	var old: Dictionary = catalog.create_world("Ancien monde", "7", Catalog.MODE_DEFAULT, false, old_options)
	check(app.is_old_world(old) and not app.is_old_world(catalog.find_world(first.id)) and app.is_old_world({"id": "x", "generation": {}}), "older generations (and worlds without one) are marked, current ones are not")
	app.refresh_world_list(old.id)
	app.open_selected_world()
	app.finish_loading()
	check(app.page == "old_world_confirm" and app.old_world_message.text.contains("Ancien monde") and app.old_world_message.text.contains("version %d" % (Generation.VERSION - 1)) and not is_instance_valid(app.active_world), "an old world asks before opening")
	check(app.old_world_cancel_button.has_focus(), "old world warning defaults to cancel")
	app.old_world_cancel_button.pressed.emit()
	check(app.page == "worlds" and not is_instance_valid(app.active_world), "cancel returns to the world list")
	# 0.1.3.6 : trois choix : avec une copie, sans, annuler.
	var Copies = load("res://scripts/world/world_copies.gd")
	var old_folder: String = app.place_of(old.id).folder
	for step: Array in [["Ouvrir sans faire de sauvegarde", 0], ["Ouvrir en faisant une sauvegarde", 1]]:
		app.refresh_world_list(old.id)
		app.open_selected_world()
		var choices: Array = app.pages.old_world_confirm.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.visible)
		check(choices.map(func(each: Button) -> String: return each.text) == ["Ouvrir en faisant une sauvegarde", "Ouvrir sans faire de sauvegarde", "Annuler"], "three choices, the safest first")
		choices.filter(func(each: Button) -> bool: return each.text == step[0])[0].pressed.emit()
		check(app.loading_id == old.id and Copies.count(old_folder) == step[1], "« %s »: %d copy, then it opens" % step)
		app.finish_loading()
		app.return_to_worlds()
		await process_frame
	check(catalog.delete_world(old.id), "old world fixture removed")
	app.refresh_world_list(second.id)
	app.delete_button.pressed.emit()
	check(app.page == "delete" and app.delete_message.text.contains(second.name), "delete confirmation names chosen world")
	check(app.cancel_delete_button.has_focus(), "confirmation defaults to cancel")
	app.cancel_delete_button.pressed.emit()
	check(catalog.worlds.size() == 2 and Catalog.new(PATH).worlds.size() == 2, "cancel leaves all metadata intact in memory and on disk")
	app.refresh_world_list(second.id)
	app.delete_button.pressed.emit()
	# A later selection change must never change the ID captured for confirmation.
	app.world_list.select(0)
	app.confirm_delete()
	check(catalog.find_world(second.id).is_empty() and not catalog.find_world(first.id).is_empty(), "confirm deletes only the originally chosen world")
	check(app.page == "worlds" and app.world_list.item_count == 1, "confirmed deletion refreshes list")
	check(Catalog.new(PATH).find_world(second.id).is_empty(), "confirmed deletion persists")
	check(not catalog.delete_world("missing"), "unknown world cannot delete any other entry")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "management never captures pointer")
	# Last-world deletion disables actions; restore the survivor for process restart.
	var restored: Dictionary = catalog.find_world(first.id)
	app.refresh_world_list(first.id)
	app.request_delete()
	app.confirm_delete()
	check(app.world_list.item_count == 0 and app.rename_button.disabled and app.delete_button.disabled, "empty list disables rename and delete")
	catalog.worlds.append(restored)
	check(catalog._save_worlds(), "restart fixture retains the renamed survivor")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/world_management_test.gd", "--", "--verify-restart"], output, true)
	check(code == 0, "separate process restores rename and confirmed deletion")
	if code != 0:
		print("".join(output))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("RESULT: %d management checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
