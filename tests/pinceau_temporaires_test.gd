extends "res://tests/pinceau_defaut_test.gd"
# 0.1.3.11 (#504, demandes de l'utilisateur) : les pinceaux temporaires (Alt + B) : tout pinceau réglé sans être gardé, sans rien perdre d'un à
# l'autre ; leur nom trouvé tout seul ; « Garder » en un clic ; l'engrenage (durée, « Tout supprimer ») ; jamais écrits. Les règles et le fichier, puis le panneau.

func _run() -> void:
	_made()
	_named()
	_kept()
	_time()
	_many()
	_written()
	_held()
	_from_before()
	await _open()
	await _strip()
	await _gear()
	await _in_game()
	check(parts == 12, "every part ran to its end (%d)" % parts)
	print("RESULT: %d checks of the temporary brushes, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

const FIXED_TILES := ["nouveau", "temporaire", "favori", "renommer", "ranger", "garder", "nouveau_dossier", "supprimer", "reglages"]

func place() -> String:
	return "res://.godot/essais/pinceau-temporaires-test/"

func names(brush: Brush) -> Array:
	return brush.temps.map(func(each: Dictionary) -> String: return each.name)

func _made() -> void:
	var brush := Brush.new()
	brush.set_shape(Shapes.STAIRS_UP)
	brush.set_size("marches", 6)
	check(brush.is_plain() and brush.temps.is_empty(), "a shape chosen in Auto: still Auto, as before")
	brush.toggle("frapper")
	check(brush.temp == 0 and names(brush) == ["Escalier 6 marches"] and brush.title() == "Escalier 6 marches", "anything else: a temporary brush, by itself")
	brush.set_size("marches", 9)
	check(names(brush) == ["Escalier 9 marches"], "its name follows its settings")
	var first: Dictionary = brush.current.duplicate(true)
	brush.choose(-1)
	check(brush.is_plain() and brush.temp == -1 and brush.temps.size() == 1 and brush.sizes().marches == 6, "Auto comes back with the shape it had, not the other's")
	brush.set_shape(Shapes.CUBE)
	check(brush.add_temp() and brush.temp == 1 and not brush.is_auto() and brush.title() == "Sous-cellule", "« Temporaire »: one of one's own, from Auto")
	brush.set_size("cote", 2)
	brush.choose(Brush.temp_id(0))
	check(brush.current == first and is_same(brush.right.current, brush.current.droit), "from one to the other: nothing lost")
	brush.set_size("largeur", 4)
	brush.choose(Brush.temp_id(1))
	check(brush.form() == Shapes.CUBE and brush.volume() == 8 and brush.temps[0].brush.tailles.escalier_monte.largeur == 4, "both keep what was changed")
	brush.add_temp()
	brush.set_size("cote", 5)
	check(names(brush) == ["Escalier 9 marches", "Cube 2", "Cube 5"] and brush.temps[1].brush.tailles.cube.cote == 2, "a copy of a temporary one: the first stays as it was")
	brush.choose(Brush.SINGLE)
	check(brush.temps.size() == 3 and brush.temp == -1 and is_one(brush), "they wait behind the default brush")
	brush.add_temp()
	brush.set_size("largeur", 3)
	check(not brush.is_fixed() and brush.title() == "Pavé 3 × 1 × 1", "and one starts from it")
	var round := []
	for step in 6:
		round.append(brush.step_favorite(1))
	check(round == ["Par défaut", "Auto", "Escalier 9 marches", "Cube 2", "Cube 5", "Pavé 3 × 1 × 1"], "Alt + wheel goes through them (%s)" % str(round))
	brush.remove_temp(1)
	check(brush.temp == 2 and brush.title() == "Pavé 3 × 1 × 1" and brush.temps.size() == 3, "another one taken away: the same in hand")
	brush.remove_temp(2)
	check(brush.is_plain() and brush.temps.size() == 2, "the one in hand: back to Auto")
	# Une case touchée puis remise, au clic droit : c'est encore Auto.
	brush.right.set_mixes(true)
	check(brush.title() == "Matières différentes" and brush.temps.size() == 3, "the right click alone makes one too")
	brush.right.set_mixes(false)
	check(brush.is_plain() and brush.temps.size() == 2, "put back: Auto again, nothing left behind")
	parts += 1

func _named() -> void:
	for each: Array in [
		[func(b: Brush) -> void: b.set_box(Vector3i(4, 2, 1)), "Pavé 4 × 2 × 1"],
		[func(b: Brush) -> void: b.set_box(Vector3i(16, 16, 16)), "Pavé 16 × 16 × 16"],
		[func(b: Brush) -> void: b.set_shape(Shapes.STAIRS_DOWN), "Descente 1 marche"],
		[func(b: Brush) -> void: b.toggle("frapper"), "Sans frapper"],
		[func(b: Brush) -> void:
			b.toggle("frapper")
			b.toggle("objets"), "Sans objets ni frapper"],
		[func(b: Brush) -> void:
			b.toggle("frapper")
			b.toggle("transformations"), "Sans transformations"],
		[func(b: Brush) -> void: b.toggle("casser"), "Sans casser"],
		[func(b: Brush) -> void:
			for action: String in ["creuser", "objets", "frapper"]:
				b.toggle(action), "Sans creuser…"],
		[func(b: Brush) -> void: b.set_keep(false), "Jeter"],
		[func(b: Brush) -> void: b.set_offset("avant", 2, false), "Sous-cellule"],
		[func(b: Brush) -> void: b.right.set_shape(Shapes.CUBE), "Sous-cellule"],
	]:
		var brush := Brush.new()
		brush.set_keep(true)
		each[0].call(brush)
		brush.changed.emit()
		check(brush.title() == each[1] and brush.title().length() <= Brush.NAME_MAX, "« %s » (%s)" % [each[1], brush.title()])
	# Deux formes : la dernière réglée, même après un autre pinceau.
	var both := Brush.new()
	both.set_keep(true)
	both.set_shape(Shapes.CUBE)
	both.set_size("cote", 3)
	both.right.set_shape(Shapes.STAIRS_UP)
	both.right.set_size("marches", 4)
	check(both.title() == "Escalier 4 marches", "two shapes: the last one set")
	both.toggle("frapper")
	both.choose(-1)
	both.choose(Brush.temp_id(0))
	both.toggle("objets")
	check(both.title() == "Escalier 4 marches", "an action does not change it, nor another brush")
	both.set_size("cote", 4)
	check(both.title() == "Cube 4", "the left one again")
	# Deux pareils.
	both.add_temp()
	check(both.title() == "Cube 4 (2)", "never twice the same name (%s)" % both.title())
	both.toggle("frapper")
	check(both.title() == "Cube 4 (2)", "its number stays")
	both.keep()
	both.add_temp()
	check(both.title() == "Cube 4 (3)" and both.saved[0].nom == "Cube 4 (2)", "nor like a kept one (%s)" % both.title())
	both.rename(0, "Pavé 16 × 16 × 16")
	both.set_shape(Brush.BOX)
	both.set_box(Vector3i(16, 16, 16))
	both.changed.emit()
	check(both.title() == "Pavé 16 × 16 × 16 (2)" and both.title().length() <= Brush.NAME_MAX, "still short enough (%s)" % both.title())
	parts += 1

func _kept() -> void:
	var brush := Brush.new()
	brush.add_folder("Mine")
	brush.right.set_shape(Shapes.CUBE)
	brush.right.set_size("cote", 3)
	brush.toggle("frapper")
	var mine: Dictionary = brush.current.duplicate(true)
	check(brush.keep("Mine") == 0 and brush.temps.is_empty() and brush.temp == -1 and brush.chosen == 0, "« Garder »: it becomes one of the player's brushes")
	check(brush.saved[0].nom == "Cube 3" and brush.saved[0].dossier == "Mine" and brush.saved[0].droit == mine.droit and brush.saved[0].cases == mine.cases, "the same, with its name, in the open folder")
	brush.right.set_size("cote", 6)
	check(brush.title() == "Cube 3" and brush.is_modified() and brush.temps.is_empty(), "its name no longer moves")
	brush.add_temp()
	check(brush.title() == "Cube 6" and brush.current.nom.is_empty() and brush.saved[0].droit.tailles.cube.cote == 3 and brush.current.dossier.is_empty(), "« Temporaire » from a kept one: the kept one stays as it was")
	brush.choose(-1)
	brush.keep()
	check(brush.chosen == 1 and brush.saved[1].nom == "Sous-cellule" and brush.temps.size() == 1 and not brush.is_auto(), "« Garder » from Auto")
	brush.choose(Brush.SINGLE)
	brush.keep()
	check(brush.saved[2].nom == "Sous-cellule (2)" and not brush.saved[2].has("fixe") and not brush.is_fixed(), "and from the default brush")
	brush.remove(2)
	check(brush.temp == 1 and brush.temps.size() == 2, "a kept one deleted: it stays as a temporary one, until the world is left")
	while brush.saved.size() < Brush.BRUSHES_MAX:
		brush.keep_as("Plein")
	brush.choose(Brush.temp_id(0))
	var before: Dictionary = brush.current.duplicate(true)
	check(brush.keep() == -1 and brush.temp == 0 and brush.current == before, "the list is full: it stays temporary")
	parts += 1

func _time() -> void:
	var brush := Brush.new()
	brush.toggle("frapper")
	brush.add_temp()
	brush.set_shape(Shapes.CUBE)
	brush.set_size("cote", 2)
	brush.spend(100000.0)
	check(brush.temps.size() == 2 and brush.minutes == 0, "« Jamais », at first: time does nothing")
	brush.set_minutes(5)
	brush.spend(299.0)
	check(brush.temps.size() == 2, "5 minutes count from the choice")
	brush.spend(2.0)
	check(names(brush) == ["Cube 2"] and brush.temp == 0 and brush.title() == "Cube 2", "then the unused one goes, never the one in hand")
	brush.choose(-1)
	brush.spend(200.0)
	brush.choose(Brush.temp_id(0))
	brush.choose(-1)
	brush.spend(200.0)
	check(brush.temps.size() == 1, "used again: it starts over")
	brush.choose(Brush.SINGLE)
	brush.spend(101.0)
	check(brush.temps.is_empty() and brush.is_fixed(), "behind the default brush too")
	parts += 1

func _many() -> void:
	var brush := Brush.new()
	brush.set_keep(true)
	for index in Brush.TEMPS_MAX - 1:
		check(brush.add_temp(), "one more")
	check(brush.temps.size() == Brush.TEMPS_MAX and not brush.add_temp(), "twenty at most")
	brush.choose(Brush.temp_id(3))
	brush.set_size("largeur", 7)
	brush.choose(-1)
	brush.spend(5.0)
	brush.choose(Brush.temp_id(0))
	brush.choose(-1)
	brush.toggle("objets")
	check(brush.temps.size() == Brush.TEMPS_MAX and brush.temp == Brush.TEMPS_MAX - 1 and brush.title() == "Sans objets", "a setting changed in Auto still works: the oldest one leaves")
	check(names(brush).has("Pavé 7 × 1 × 1") and names(brush).size() == Brush.TEMPS_MAX, "the others stay")
	brush.remove_temps()
	check(brush.temps.is_empty() and brush.is_plain(), "« Tout supprimer »: back to Auto")
	parts += 1

func _written() -> void:
	for file: String in files():
		var brush := Brush.new()
		brush.open(file)
		brush.set_shape(Shapes.STAIRS_UP)
		brush.set_keep(true)
		brush.keep_as("Tour")
		brush.choose(-1)
		brush.save()
		var before := FileAccess.get_file_as_string(file)
		check(not before.contains("temporaires"), "« Jamais » is not written")
		brush.toggle("frapper")
		brush.set_size("marches", 30)
		brush.add_temp()
		brush.save()
		check(FileAccess.get_file_as_string(file) == before, "a temporary brush is never written, even in hand")
		brush.choose(0)
		brush.set_size("largeur", 6)
		brush.set_minutes(12)
		brush.save()
		var again := Brush.new()
		again.open(file)
		check(again.temps.is_empty() and again.minutes == 12 and again.chosen == 0 and again.is_modified() and again.size().x == 6 and not again.current.has("temporaires"), "read again: gone, with their time; a changed kept brush stays")
		# Relu plus tard : celui en main reste en main.
		var late := Brush.new()
		late.path = file
		late.unread = true
		late.toggle("objets")
		late.add_temp()
		late.set_shape(Shapes.CUBE)
		late.set_size("cote", 3)
		check(late.catch_up() and late.temp == 1 and late.title() == "Cube 3" and late.temps.size() == 2 and late.saved.size() == 1 and late.minutes == 12 and late.chosen == -1, "read later: still in hand, with the others")
		late.set_size("cote", 4)
		check(late.temps.size() == 2 and late.temps[1].brush.tailles.cube.cote == 4, "and still the same one")
		BrushFiles.write(file, {"version": 1, "choisi": -1, "en_cours": {"temporaires": 7}, "dossiers": [], "pinceaux": []}, {})
		again.open(file)
		check(again.minutes == 0 and again.is_plain(), "a strange time: « Jamais »")
		_clean()
	parts += 1

# Le fichier est dans « Par défaut », ou a un pinceau en main : celui qu'on vient de faire ne se perd pas.
func _held() -> void:
	var file: String = files()[0]
	for fixed: bool in [false, true]:
		var brush := Brush.new()
		brush.open(file)
		brush.set_keep(true)
		brush.keep_as("Vieux")
		if fixed:
			brush.choose(Brush.SINGLE)
		brush.save()
		var late := Brush.new()
		late.path = file
		late.unread = true
		late.toggle("casser")
		check(late.catch_up() and late.temp == 0 and late.title() == "Sans casser" and not late.is_fixed(), "read later, the file in the default brush %s" % fixed)
		late = Brush.new()
		late.path = file
		late.unread = true
		late.toggle("casser")
		late.choose(-1)
		check(late.catch_up() and names(late) == ["Sans casser"] and late.temp == -1 and late.is_fixed() == fixed, "one that waits too")
		_clean()
	parts += 1

# Un pinceau « Sans nom », laissé par une version d'avant : il s'ouvre comme temporaire.
func _from_before() -> void:
	for fixed: bool in [false, true]:
		var file: String = files()[1]
		DirAccess.make_dir_recursive_absolute(file.get_base_dir())
		var now := {"auto": false, "forme": "cube", "tailles": {"cube": {"cote": 4}}}
		if fixed:
			now.defaut = {"choisi": true}
		BrushFiles.write(file, {"version": 1, "choisi": -1, "en_cours": now, "dossiers": [], "pinceaux": []}, {})
		var brush := Brush.new()
		brush.open(file)
		check(names(brush) == ["Cube 4"] and brush.temp == (-1 if fixed else 0) and brush.is_fixed() == fixed, "the brush without a name of an older version is there (default brush %s)" % fixed)
		_clean()
	parts += 1

# --- Le panneau ---

func _strip() -> void:
	player.forget_corners()
	left.remove_temps()
	left.current = Brush.fresh()
	left.set_auto()
	await panel()
	var menu: Control = world.brush_menu
	await tile("frapper")
	check(menu.tiles.temp_0.button_pressed and menu.tiles.temp_0.caption == "Sans frapper" and menu.tiles.temp_0.pictured, "a tile changed in Auto: a temporary brush, chosen")
	var keep: Control = menu.tiles.nouveau
	var temporary: Control = menu.tiles.temporaire
	var card: Rect2 = menu.tiles.auto.get_global_rect()
	var both := keep.get_global_rect().merge(temporary.get_global_rect())
	check(temporary.pictured and keep.global_position.x == temporary.global_position.x and keep.get_global_rect().end.y <= temporary.global_position.y and both.size.y <= card.size.y + 1.0, "« Garder » above « Temporaire », as high as one tile (%s, %s)" % [both.size, card.size])
	var grey: Rect2 = menu._tools_box.get_global_rect()
	var gear: Rect2 = menu.tiles.reglages.get_global_rect()
	check(menu.tiles.reglages.pictured and menu.tiles.reglages.caption.is_empty() and menu.tiles.reglages.get_theme_stylebox("normal") is StyleBoxEmpty and menu._top.get_global_rect().end.x - gear.end.x <= 5.0, "the gear: at the far right, no words, no background")
	check(grey.end.x <= gear.position.x and grey.position.x >= both.end.x and grey.size.y <= card.size.y + 1.0, "the grey frame, just on its left, apart")
	check(FIXED_TILES.all(func(id: String) -> bool: return not menu._strip.is_ancestor_of(menu.tiles[id])) and menu.tiles.favori.disabled and menu.tiles.ranger.disabled and menu.tiles.garder.disabled and not menu.tiles.renommer.disabled and not menu.tiles.supprimer.disabled, "a temporary brush: a new name, or away")
	await tile("temporaire")
	await tile("cube")
	left.set_shape(Brush.BOX)
	left.set_box(Vector3i(4, 2, 1))
	left.changed.emit()
	await frames(2)
	check(menu.tiles.temp_1.caption == "Pavé 4\u00a0×\u00a02\u00a0×\u00a01" and left.title() == "Pavé 4 × 2 × 1", "its numbers stay together")
	left.set_shape(Shapes.CUBE)
	left.set_size("cote", 2)
	await frames(2)
	check(menu.tiles.temp_1.caption == "Cube 2" and menu.tiles.temp_1.button_pressed and not menu.tiles.temp_0.button_pressed, "another one, its name follows")
	await tile("temp_0")
	check(left.temp == 0 and left.volume() == 1 and menu.tiles.temp_0.button_pressed, "a click goes back to the first")
	await tile("temp_1")
	await tile("nouveau")
	check(left.saved.size() == 1 and left.saved[0].nom == "Cube 2" and menu.naming.is_empty() and menu.tiles["0"].button_pressed and not menu.tiles.has("temp_1") and not menu.tiles.favori.disabled and not menu.tiles.ranger.disabled, "« Garder »: one click, nothing to write")
	await tile("temp_0")
	await tile("supprimer")
	check(left.temps.is_empty() and left.is_plain() and menu.tiles.auto.button_pressed and menu.is_open(), "the cross takes it away")
	check(["favori", "renommer", "ranger", "garder", "supprimer"].all(func(id: String) -> bool: return menu.tiles[id].disabled) and not menu.tiles.nouveau_dossier.disabled, "Auto: nothing to rename or to take away")
	await tile("temporaire")
	check(left.temp == 0 and menu.tiles.temp_0.button_pressed, "« Temporaire » from Auto")
	# Son nom à soi : il ne suit plus les réglages, et reste en le gardant.
	await tile("renommer")
	check(menu.naming == "renommer" and menu.name_field.text == "Sous-cellule" and menu._strip.is_ancestor_of(menu.name_field), "its name, in its place")
	menu.name_field.text = " cube 2 "
	menu.commit_name()
	await frames(2)
	check(menu.tiles.temp_0.caption == "cube 2 (2)" and left.temp == 0 and left.temps.size() == 1, "renamed, still temporary, never like another")
	left.set_size("largeur", 5)
	await frames(2)
	check(left.title() == "cube 2 (2)", "its name no longer moves")
	await tile("renommer")
	await tile("temporaire")
	check(menu.naming.is_empty() and left.temp == 1 and left.title() == "Pavé 5 × 1 × 1", "another button forgets the name being written; a copy has its own")
	await tile("supprimer")
	await tile("temp_0")
	await tile("nouveau")
	check(left.saved[1].nom == "cube 2 (2)", "kept with it")
	await tile("supprimer")
	check(menu.sure == "supprimer" and left.saved.size() == 2 and menu.tiles.supprimer.has_theme_stylebox_override("normal"), "a kept one: red, it asks first")
	await tile("supprimer")
	check(left.saved.size() == 1 and menu.sure.is_empty() and not menu.tiles.supprimer.has_theme_stylebox_override("normal"), "then away")
	left.remove_temps()
	await frames(2)
	# Beaucoup de pinceaux : seuls eux défilent, et celui en main se voit.
	var fixed_at: Array = FIXED_TILES.map(func(id: String) -> Vector2: return menu.tiles[id].global_position)
	for index in 15:
		left.add_temp()
	await frames(4)
	var shown: Rect2 = menu._strip_scroll.get_global_rect()
	check(menu._strip.size.x > shown.size.x and shown.grow(1.0).encloses(menu.tiles.temp_14.get_global_rect()) and menu._strip_scroll.get_h_scroll_bar().visible, "too many: a bar, and the one in hand in sight")
	check(range(FIXED_TILES.size()).all(func(index: int) -> bool: return is_equal_approx(menu.tiles[FIXED_TILES[index]].global_position.x, fixed_at[index].x)) and not shown.intersects(menu.tiles.nouveau.get_global_rect()), "the others have not moved")
	left.remove_temps()
	await tile("temporaire")
	await tile("nouveau_dossier")
	check(menu.naming == "nouveau_dossier" and menu.name_field.has_focus(), "a new folder")
	await press_view_escape()
	check(menu.is_open() and menu.naming.is_empty(), "given up")
	parts += 1

func _gear() -> void:
	var menu: Control = world.brush_menu
	await tile("temporaire")
	await tile("reglages")
	check(menu.setting and menu.tiles.reglages.button_pressed and not menu.tiles.has("auto") and not menu.tiles.has("temp_0"), "the gear: its settings instead of the brushes")
	check(menu.tiles.duree_0.button_pressed and menu.tiles.duree_0.caption == "Jamais" and menu.tiles.duree_12.caption == "12 min" and menu.tiles.duree_12.pictured and menu.tiles.duree_0.pictured, "« Jamais » at first")
	await tile("duree_12")
	check(left.minutes == 12 and menu.tiles.duree_12.button_pressed and not menu.tiles.duree_0.button_pressed and menu.setting, "12 minutes")
	check(menu.tiles.supprimer_temporaires.badge == "2", "how many there are")
	await tile("supprimer_temporaires")
	check(left.temps.size() == 2 and menu.sure == "supprimer_temporaires", "the first click only asks")
	await tile("supprimer_temporaires")
	check(left.temps.is_empty() and left.saved.size() == 1 and left.is_plain() and menu.tiles.supprimer_temporaires.disabled, "the second one takes them all away, not the kept ones")
	await press_view_escape()
	check(menu.is_open() and not menu.setting and menu.tiles.auto.button_pressed, "Escape goes back to the brushes")
	await tile("reglages")
	await tile("reglages")
	check(not menu.setting and menu.tiles.has("auto") and not menu.tiles.nouveau.disabled, "a second click too")
	await tile("reglages")
	world.close_brush_menu()
	await panel()
	check(not menu.setting and menu.tiles.has("auto"), "opened again: the brushes")
	world.close_brush_menu()
	left.set_minutes(0)
	parts += 1

func press_view_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	world.brush_menu._input(event)
	await frames(2)

func _in_game() -> void:
	left.toggle("objets")
	check(left.title() == "Sans objets", "in the game too")
	left.choose(-1)
	var timers := player.get_children().filter(func(each: Node) -> bool: return each is Timer and each.wait_time == player.TEMPS_EVERY)
	check(timers.size() == 1 and not timers[0].is_stopped() and timers[0].process_mode == Node.PROCESS_MODE_INHERIT, "the time passes by itself")
	left.set_minutes(5)
	for step in 60:
		timers[0].timeout.emit()
	check(left.temps.is_empty(), "after five minutes, it is gone")
	# Une zone montrée à la souris, puis annulée : rien ne reste derrière.
	player.start_corners()
	left.set_corners(Vector3i.ZERO, Vector3i(3, 3, 3), Vector3i.FORWARD, false)
	check(left.temps.size() == 1, "shown with the mouse: a temporary brush")
	player.cancel_corners()
	check(left.temps.is_empty() and left.is_plain(), "given up: nothing stays")
	left.set_minutes(0)
	parts += 1
