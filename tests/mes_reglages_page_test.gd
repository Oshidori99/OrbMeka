extends "res://tests/mes_reglages_test.gd"
# 0.1.4.1 (#460) : la page « Qui joue ? » (scripts/menus/people_page.gd) : au clavier et à la souris, très grand texte, petite fenêtre, sombre et clair. Elle ne change jamais de personne
# elle-même : elle le demande. Ce qui s'écrit : tests/mes_reglages_test.gd.
const PeoplePage = preload("res://scripts/menus/people_page.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
var page: Control
var asked := []
var gone := [0]

func _parts() -> Array:
	return []

func _run() -> void:
	var real_root: String = Launcher.root
	for part: Callable in [_check_alone, _check_keys, _check_remove, _check_newer, _check_characters, _check_room, _check_colors]:
		_fresh()
		_bench()
		print("--- ", part.get_method())
		_show_page()
		await part.call()
		root.remove_child(page)
		page.free()
	Launcher.root = real_root
	await super()

func settle() -> void:
	for index in range(4):
		await process_frame

func _show_page(scale := 1.0, mode := "dark", size := Vector2i(1280, 720)) -> void:
	root.size = size
	page = PeoplePage.new()
	page.settings = settings
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.size = size
	page.use_theme(LauncherTheme.build(scale, mode), mode)
	asked = []
	gone = [0]
	page.picked.connect(func(id: String, leaving: String) -> void: asked.append([id, leaving]))
	page.left.connect(func() -> void: gone[0] += 1)
	page.open()
	page.focus_first()

func key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)
	await settle()

func press(words: String) -> void:
	for button: Button in page.questions.buttons.get_children():
		if button.text == words:
			button.pressed.emit()
			return
	check(false, "a button « %s »" % words)

func write(words: String, button: String) -> void:
	page.questions.name_field.text = words
	press(button)

func names_shown() -> Array:
	return page.tiles.values().map(func(row: Dictionary) -> String: return row.tile.tooltip_text)

func now_shown() -> Array:
	return page.tiles.keys().filter(func(id: String) -> bool: return page.tiles[id].tile.button_pressed)

func _check_alone() -> void:
	await settle()
	check(names_shown() == [People.FIRST_NAME] and now_shown() == [""] and page.add_button != null and page.tiles[""].has("rename") and not page.tiles[""].has("remove"), "alone: one tile, her name, « + », and she cannot be removed")
	check(page.tiles[""].tile.has_focus() and page.title.text == "Qui joue ?" and page.note.text == PeoplePage.EACH_HAS, "the keyboard starts on her")
	page.add_button.pressed.emit()
	check(page.questions.visible and page.questions.name_field.max_length == 20 and page.questions.text.text.contains(People.FIRST_NAME), "« + »: her name, and what she gets: " + page.questions.text.text)
	write("  ", "Ajouter")
	check(page.questions.visible and page.questions.message.text == People.last_error, "nothing written: said, the question stays")
	write(People.FIRST_NAME.to_lower(), "Ajouter")
	check(page.questions.visible and page.questions.message.text.contains("déjà pris"), "taken: said")
	write("Léa [b]", "Ajouter")
	await settle()
	var id: String = page.tiles.keys().back()
	check(not page.questions.visible and names_shown() == [People.FIRST_NAME, "Léa [b]"] and now_shown() == [""] and page.tiles[id].tile.has_focus() and asked.is_empty(), "she is there, the keyboard on her, nobody changed")
	page.tiles[id].rename.pressed.emit()
	check(page.questions.name_field.text == "Léa [b]", "renaming starts from her name")
	write("Léa", "Enregistrer")
	await settle()
	check(names_shown() == [People.FIRST_NAME, "Léa"] and page.tiles[id].tile.has_focus(), "renamed")
	page.tiles[""].rename.pressed.emit()
	write("Camille", "Enregistrer")
	check(names_shown() == ["Camille", "Léa"] and _mine() == before, "the first one too: her files do not change")

func _check_keys() -> void:
	var id := _add_one("Léa")
	page.open()
	page.focus_first()
	await settle()
	await key(KEY_RIGHT)
	check(page.tiles[id].tile.has_focus(), "right: the next one")
	await key(KEY_RIGHT)
	check(page.add_button.has_focus(), "right: « + »")
	await key(KEY_LEFT)
	await key(KEY_DOWN)
	check(page.tiles[id].rename.has_focus() or page.tiles[id].remove.has_focus(), "down: her small pictures")
	await key(KEY_UP)
	check(page.tiles[id].tile.has_focus(), "up: back on her")
	await key(KEY_ENTER)
	check(asked == [[id, ""]] and gone[0] == 0 and now_shown() == [""] and People.now_in(settings).is_empty(), "Enter: asked for her, and only asked: " + str(asked))
	page.add_button.pressed.emit()
	await key(KEY_ESCAPE)
	check(not page.questions.visible and gone[0] == 0, "Escape: the question first")
	await key(KEY_ESCAPE)
	check(gone[0] == 1, "then the page")
	page.tiles[""].tile.pressed.emit()
	check(gone[0] == 2 and asked.size() == 1, "who is already playing: the page goes, nothing to change")
	page.back_button.pressed.emit()
	check(gone[0] == 3, "the arrow too")
	page.why_wait = func() -> String: return "Un instant."
	page.tiles[id].tile.pressed.emit()
	page.add_button.pressed.emit()
	page.tiles[id].remove.pressed.emit()
	check(asked.size() == 1 and page.note.text == "Un instant." and not page.questions.visible, "something is going on: said, nothing starts")

func _check_remove() -> void:
	var id := _add_one("Léa")
	var tom := _add_one("Tom")
	page.open()
	page.tiles[tom].remove.pressed.emit()
	await settle()
	check(page.questions.title.text.contains("« Tom »") and page.questions.text.text.contains("Les mondes ne changent pas") and page.questions.text.text.contains("Poubelle") and page.questions.safe_button.has_focus(),
		"the question, the keyboard on « Annuler »: " + page.questions.text.text.c_escape())
	press("Annuler")
	check(People.there(settings, tom), "« Annuler »: still there")
	page.tiles[tom].remove.pressed.emit()
	press("Supprimer")
	await settle()
	check(not People.there(settings, tom) and names_shown() == [People.FIRST_NAME, "Léa"] and _item("Tom").get("kind") == Bin.PERSON and page.tiles[""].tile.has_focus(), "« Supprimer »: in the bin, the keyboard is not lost")
	# Celle qui joue s'en va d'abord.
	People.choose(settings, id)
	page.open()
	page.tiles[id].remove.pressed.emit()
	check(page.questions.text.text.contains("« %s » prendra sa place." % People.FIRST_NAME), "who is playing: who comes next is said")
	press("Supprimer")
	check(asked == [["", id]] and People.there(settings, id) and People.now_in(settings) == id, "asked, not done here: she would still write in her folder")
	# Partie entre-temps (deux fenêtres).
	People.choose(settings, "")
	page.open()
	People.remove(settings, id)
	page.tiles[id].tile.pressed.emit()
	check(page.note.text == People.NOBODY and names_shown() == [People.FIRST_NAME] and asked.size() == 1, "gone meanwhile: said, the list is right")

func _check_newer() -> void:
	var id := _add_one("Léa")
	var list := settings.path_join(People.HOME).path_join(People.LIST)
	_write(list, JSON.stringify({"version": 2, "derniere": id}))
	var bytes := FileAccess.get_file_as_bytes(list)
	page.open()
	check(names_shown().size() == 2 and now_shown() == [id] and page.add_button == null and not page.tiles[id].has("rename") and not page.tiles[id].has("remove") and page.note.text == People.TOO_NEW, "a later version's list: seen, nothing to change")
	page.tiles[""].tile.pressed.emit()
	check(asked.is_empty() and FileAccess.get_file_as_bytes(list) == bytes, "nor anybody to change to")

func _check_characters() -> void:
	var id := _add_one("Léa")
	var odd := _add_one("Tom")
	_keep_in("personnage/apparence-du-personnage.json", {"character": "fox", "skin": "dark"})
	_keep_in("personnage/apparence-du-personnage.json", {"character": "woman", "skin": "brown"}, id)
	_keep_in("personnage/apparence-du-personnage.json", {"character": ["?"], "skin": 5.0}, odd)
	page.open()
	await settle()
	var shown := []
	for each: String in ["", id, odd]:
		var preview: Control = page.tiles[each].tile.find_children("*", "Control", true, false).filter(func(one: Control) -> bool: return one is PeoplePage.CharacterPreview)[0]
		shown.append([preview.character, preview.skin])
	check(shown == [["fox", "dark"], ["woman", "brown"], ["boy14", "light"]], "each with her character; an unreadable one: the usual one: " + str(shown))

func _check_room() -> void:
	for name: String in ["Léa", "Papa", "Maman", "WWWWWWWWWWWWWWWWWWWW", "Papi", "Cousin", "Cousine"]:
		_add_one(name)
	# Le jeu garde au moins 1280 × 720 points, quelle que soit la fenêtre (project.godot : stretch) : une fenêtre haute, puis une très large, en ont plus.
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 960), Vector2i(1720, 720)]:
		for scale: float in [1.0, 2.0]:
			root.remove_child(page)
			page.free()
			_show_page(scale, "dark", size)
			await settle()
			var inside := page.get_global_rect()
			var said := "%s, text × %d" % [size, scale]
			check(inside.encloses(page.title.get_global_rect()) and inside.encloses(page.note.get_global_rect()) and inside.encloses(page.back_button.get_global_rect()), said + ": the title, the words and the arrow are on the screen")
			check(not page.back_button.get_global_rect().intersects(page.title.get_global_rect()) or page.title.get_minimum_size().x < size.x - 2.0 * page.back_button.get_global_rect().end.x, said + ": the arrow is not on the title")
			check(page.scroll.size.y > PeoplePage.TILE.y, said + ": room for the tiles (%d)" % page.scroll.size.y)
			page.add_button.grab_focus()
			await settle()
			check(page.scroll.get_global_rect().encloses(page.add_button.get_global_rect()), said + ": the keyboard reaches the last one")
			var label: Label = page.add_button.find_children("*", "Label", true, false)[0]
			check(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x, said + ": « %s » is not cut" % label.text)
			page.ask_new()
			await settle()
			check(inside.encloses(page.questions.box.get_global_rect()), said + ": the question fits")
			page.questions.close()

func _check_colors() -> void:
	_add_one("Léa")
	page.open()
	await settle()
	var colors := func() -> Array:
		return page.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return not label.is_queued_for_deletion()).map(func(label: Label) -> Color: return label.get_theme_color("font_color"))
	var dark: Array = colors.call() + [page.ground.color]
	page.use_theme(LauncherTheme.build(1.0, "light"), "light")
	await settle()
	var light: Array = colors.call() + [page.ground.color]
	check(range(dark.size()).all(func(at: int) -> bool: return dark[at] != light[at]), "dark to light: every word and the ground follow")
	var UiTheme: GDScript = load("res://scripts/menus/ui_theme.gd")
	for said: Array in [dark, light]:
		check(said.slice(0, -1).all(func(color: Color) -> bool: return UiTheme.contrast(color, said.back()) >= 4.5), "readable on its ground")
