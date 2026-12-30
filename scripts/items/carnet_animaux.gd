extends HBoxContainer
# 0.1.1.1 (#272, #325, demande de l'utilisateur) : page « Animaux » du Carnet de route. À gauche, une carte par espèce (son
# portrait, le bord à la couleur de sa famille : céleste, neutre, hostile) ; en Survie, une espèce jamais rencontrée reste
# une ombre avec « ? » ; en Créatif, toutes se voient. À droite, l'espèce choisie : où elle vit et quand, ce qu'elle aime,
# puis les souvenirs de ce monde (et de celui d'où il vient, #260), toute l'espèce ensemble : ce qu'on lui a donné (quoi, combien), caresses, balles
# lancées, parties de pelote, coups, la pire et la meilleure confiance. Images d'abord, le nom au survol.
# Les nombres : animals.gd meetings (joueur.json « animaux »). La fiche O + A garde le détail d'un seul animal.
const Species = preload("res://scripts/animals/animal_species.gd")
const Card = preload("res://scripts/animals/animal_card.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")

signal turned

const TILE := 132.0
const SOFT := Color(0.6, 0.85, 0.82)
const HOMES := {"noisetiers": "forêts à noisetiers", "feuillus": "forêts de feuillus", "lisieres": "lisières des forêts", "pres": "prairies", "pinedes": "pinèdes, abords des grottes", "lacs": "certains lacs", "brioche": "au bord d'une forêt de feuillus"}
const WHEN := {"jour": "le jour", "nuit": "surtout la nuit", "toujours": "jour et nuit"}
# Souvenirs : [compteur, image, nom au survol].
const MEMORIES := [
	["vus", "patte", "Rencontrés"], ["caresses", "menu:main", "Caresses"], ["balles", "objet:balle_fibres", "Balles lancées (il a couru après)"],
	["pelote", "objet:pelote", "Parties avec la pelote"], ["combattus", "menu:frapper", "Coups donnés"], ["battus", "menu:gourdin", "Battus"],
]

var text_scale := 1.0
var meetings := {}
var creative := false
var chosen := ""
var tiles := {}
var details: VBoxContainer
var memories: HFlowContainer

func setup(scale: float) -> void:
	text_scale = scale
	name = "PageAnimaux"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(14 * text_scale))
	var left := ScrollContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(left)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", roundi(14 * text_scale))
	grid.add_theme_constant_override("v_separation", roundi(14 * text_scale))
	grid.theme = UiTheme.game_theme(roundf(6 * text_scale), roundi(14 * text_scale))
	left.add_child(grid)
	for species: String in Species.SPECIES:
		var info: Dictionary = Species.SPECIES[species]
		var tile := Button.new()
		tile.name = "Animal_" + species
		tile.toggle_mode = true
		tile.focus_mode = Control.FOCUS_NONE
		tile.custom_minimum_size = Vector2.ONE * roundf(TILE * text_scale)
		tile.pressed.connect(func() -> void:
			if species != chosen:
				turned.emit()
			choose(species))
		var picture := TextureRect.new()
		picture.name = "Portrait"
		picture.texture = load(str(info.portrait))
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(10 * text_scale))
		tile.add_child(picture)
		var unknown := _label("?", 44, Color(0.8, 0.78, 0.95))
		unknown.name = "Inconnu"
		unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unknown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		unknown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.add_child(unknown)
		grid.add_child(tile)
		tiles[species] = tile
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.17, 0.14, 0.32, 0.9), Color.TRANSPARENT, 0, 16))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", roundi(10 * text_scale))
	scroll.add_child(details)

func _box(color: Color, border: Color, width: int, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(roundi(14 * text_scale))
	style.set_content_margin_all(roundf(padding * text_scale))
	return style

func _label(text: String, size: int, color := Color(0.95, 0.95, 0.92)) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", roundi(size * text_scale))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func met(species: String) -> bool:
	return meetings.has(species)

# Peut-on voir cette espèce (Créatif : toutes ; Survie : seulement celles qu'on a rencontrées) ?
func known(species: String) -> bool:
	return creative or met(species)

func refresh(the_meetings: Dictionary, in_creative: bool) -> void:
	meetings = the_meetings
	creative = in_creative
	if chosen.is_empty() or not known(chosen):
		chosen = ""
		for species: String in tiles:
			if met(species) or (creative and chosen.is_empty()):
				chosen = species
				if met(species):
					break
	choose(chosen)

func choose(species: String) -> void:
	chosen = species
	for id: String in tiles:
		var tile: Button = tiles[id]
		var shown := known(id)
		# 0.1.2.3 (#375) : la règle commune des boutons, le bord à la couleur de la famille ; choisie : fond ocre, bord sable.
		tile.set_pressed_no_signal(id == chosen)
		for state in ["normal", "hover"]:
			if shown:
				tile.add_theme_stylebox_override(state, UiTheme.game_box(state, roundf(6 * text_scale), roundi(14 * text_scale), Card.KIND_COLORS[clampi(int(Species.SPECIES[id].kind), 0, 2)]))
			else:
				tile.remove_theme_stylebox_override(state)
		tile.get_node("Portrait").modulate = Color.WHITE if shown else Color(0.1, 0.08, 0.18, 0.9)
		tile.get_node("Inconnu").visible = not shown
		tile.tooltip_text = str(Species.SPECIES[id].name) if shown else "Pas encore rencontré"
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	memories = null
	if species.is_empty():
		details.add_child(_label("Aucun animal rencontré.", 16))
	elif not known(species):
		details.add_child(_label("?", 40, Color(0.8, 0.78, 0.95)))
		details.add_child(_label("Pas encore rencontré.", 16))
	else:
		_build(species)

func _build(species: String) -> void:
	var info: Dictionary = Species.SPECIES[species]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", roundi(12 * text_scale))
	details.add_child(top)
	top.add_child(_picture(load(str(info.portrait)), 96, str(info.name)))
	var names := VBoxContainer.new()
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(names)
	names.add_child(_label(str(info.name), 24, Color(1.0, 0.86, 0.55)))
	var kind := clampi(int(info.kind), 0, 2)
	names.add_child(_label(Card.KIND_NAMES[kind], 15, Card.KIND_COLORS[kind]))
	var homes := [HOMES.get(str(info.habitat), str(info.habitat))]
	if info.has("habitat_1"):
		homes.append(HOMES.get(str(info.habitat_1), str(info.habitat_1)))
	_line("Vit", _wrapped("%s · %s" % [", ".join(homes), WHEN.get(str(info.get("active", "jour")), "")]))
	var likes: Array = info.get("likes", [])
	if not likes.is_empty():
		var loves := HBoxContainer.new()
		for item: Variant in likes:
			loves.add_child(_picture(Card.ItemIcons.texture(str(item)), 38, Inventory.item_name({"objet": str(item)})))
		_line("Aime", loves)
	details.add_child(HSeparator.new())
	if not met(species):
		details.add_child(_label("Pas encore rencontré.", 15))
		return
	var entry: Dictionary = meetings[species]
	var minutes := int(entry.get("premiere_heure", 0))
	details.add_child(_label("Souvenirs", 18, Color(1.0, 0.86, 0.55)))
	# 0.1.4 (#260) : rencontré d'abord dans l'ancien monde (« Mettre à jour ce monde ») : son jour est un jour de là-bas.
	var first := "Première rencontre : jour %d, %02dh%02d" % [int(entry.get("premier_jour", 0)) + 1, minutes / 60, minutes % 60]
	var world: Variant = entry.get("monde")
	var line := _label(first if not world is String or world.is_empty() else "%s, dans « %s »" % [first, world], 14)
	line.name = "Premiere"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(line)
	memories = HFlowContainer.new()
	memories.add_theme_constant_override("h_separation", roundi(16 * text_scale))
	memories.add_theme_constant_override("v_separation", roundi(10 * text_scale))
	details.add_child(memories)
	# Repas : chaque chose donnée ; ceux d'avant la 0.1.1.1 (on ne sait plus quoi) à part.
	var meals: Dictionary = entry.get("repas", {})
	var older := int(entry.get("nourris", 0))
	for item: String in meals:
		older -= int(meals[item])
		_memory("objet:" + item, int(meals[item]), "Donné : %s" % Inventory.item_name({"objet": item}))
	if older > 0:
		_memory("menu:manger", older, "Autres repas donnés")
	elif meals.is_empty() and not likes.is_empty():
		_memory("objet:" + str(likes[0]), 0, "Donné : %s" % Inventory.item_name({"objet": str(likes[0])}))
	for memory: Array in MEMORIES:
		var count := int(entry.get(memory[0], 0))
		if count > 0 or memory[0] == "vus" or (memory[0] == "caresses" and kind == Species.CELESTIAL) or (memory[0] in ["balles", "pelote"] and info.has("plays")):
			_memory(memory[1], count, memory[2])
	if entry.has("confiance_max"):
		var worst := float(entry.confiance_min)
		var best := float(entry.confiance_max)
		var trust := VBoxContainer.new()
		trust.name = "Confiance"
		trust.add_theme_constant_override("separation", roundi(4 * text_scale))
		trust.add_child(_label("Confiance", 14, SOFT))
		trust.add_child(_trust_bar(worst, best))
		trust.add_child(_label("la pire : %d %%   ·   la meilleure : %d %%" % [roundi(worst * 100.0), roundi(best * 100.0)], 14))
		details.add_child(trust)

func _line(title: String, content: Control) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", roundi(10 * text_scale))
	line.add_child(_label(title, 15, SOFT))
	line.add_child(content)
	details.add_child(line)

func _wrapped(text: String) -> Label:
	var label := _label(text, 15)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _picture(texture: Texture2D, side: float, tip: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.custom_minimum_size = Vector2.ONE * roundf(side * text_scale)
	picture.tooltip_text = tip
	return picture

# Un souvenir : son image et combien de fois (pâle tant qu'il n'y en a pas) ; son nom au survol.
func _memory(image: String, count: int, tip: String) -> void:
	var chip := HBoxContainer.new()
	chip.tooltip_text = "%s : %d" % [tip, count]
	chip.add_theme_constant_override("separation", roundi(5 * text_scale))
	var texture: Texture2D = load("res://assets/ui/animaux/patte.png") if image == "patte" else Card.image_of(image)
	chip.add_child(_picture(texture, 42, chip.tooltip_text))
	chip.add_child(_label("×%d" % count, 17))
	chip.modulate.a = 1.0 if count > 0 else 0.4
	memories.add_child(chip)

# De la pire (repère rouge) à la meilleure (repère vert), sur toute la largeur de la barre.
func _trust_bar(worst: float, best: float) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, roundf(18 * text_scale))
	bar.draw.connect(func() -> void:
		var high := bar.size.y
		var middle := Rect2(0.0, high * 0.25, bar.size.x, high * 0.5)
		bar.draw_rect(middle, Color(0, 0, 0, 0.45))
		bar.draw_rect(Rect2(bar.size.x * worst, middle.position.y, bar.size.x * (best - worst), middle.size.y), Color(0.45, 0.8, 0.55, 0.55))
		var thick := roundf(5 * text_scale)
		bar.draw_rect(Rect2(clampf(bar.size.x * worst - thick * 0.5, 0.0, bar.size.x - thick), 0.0, thick, high), Color(1.0, 0.45, 0.45))
		bar.draw_rect(Rect2(clampf(bar.size.x * best - thick * 0.5, 0.0, bar.size.x - thick), 0.0, thick, high), Color(0.55, 0.95, 0.55)))
	return bar
