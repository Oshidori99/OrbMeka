extends "res://scripts/menus/app_launcher.gd"
# Paramètres : les lignes de réglages (barres, choix, ↻), les catégories et l'enregistrement automatique, communs à tous les
# dossiers. Colonne de gauche : settings/settings_column.gd ; contenu : un fichier par dossier dans settings/.

const FullScreen = preload("res://scripts/menus/full_screen.gd")

# Définies plus loin (settings/settings_attributes.gd, settings/settings_character.gd).
func _store_world_attributes() -> void:
	pass

func _refresh_character_cards() -> void:
	pass

func _refresh_autosave() -> void:
	pass

# settings_qualities.gd
func _refresh_named() -> void:
	pass

func _add_setting_row(parent: Node, key: String) -> void:
	# 0.0.9.3 : barre à deux poignées (début et fin), ses deux réglages ensemble.
	if UserSettings.RANGES.has(key):
		_add_range_row(parent, key)
		return
	_row_line(parent)
	if UserSettings.CHOICES.has(key):
		_add_choice_row(parent, key)
		return
	var spec: Dictionary = UserSettings.SPECS[key]
	var row := HBoxContainer.new()
	_sep(row, 10)
	parent.add_child(row)
	var label := _text_label()
	var default_text := UserSettings.field_text(key, UserSettings.default_of(key))
	# Minimum et maximum toujours affichés, quel que soit le niveau de détail (0.0.3.12).
	detail_labels[label] = ["%s · %s à %s %s" % [spec.label, UserSettings.field_text(key, spec.min), UserSettings.field_text(key, spec.max), spec.unit], "%s (%s) · défaut %s · %s à %s" % [spec.label, spec.unit, default_text, UserSettings.field_text(key, spec.min), UserSettings.field_text(key, spec.max)], "%s (%s)
Défaut : %s · %s à %s" % [spec.label, spec.unit, default_text, UserSettings.field_text(key, spec.min), UserSettings.field_text(key, spec.max)]]
	label.text = _detail(detail_labels[label])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	# Barre (0.0.3.7) : la glisser remplit le champ ; saisir dans le champ déplace la barre.
	var slider := HSlider.new()
	slider.min_value = spec.min
	slider.max_value = spec.max
	slider.step = _slider_step(spec)
	_min_size(slider, Vector2(SLIDER_WIDTH, 0))
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = "%s — %s à %s %s" % [spec.label, UserSettings.field_text(key, spec.min), UserSettings.field_text(key, spec.max), spec.unit]
	row.add_child(slider)
	setting_sliders[key] = slider
	# 0.0.8.101 : rouge aux deux bouts des barres d'attributs (0.0.8.102 : piste rouge | blanc | rouge, sans remplissage).
	var attribute: bool = key in UserSettings.ATTRIBUTE_KEYS
	if attribute:
		_style_attribute_slider(slider, key)
	var field := LineEdit.new()
	_min_size(field, Vector2(85, 46))
	field.max_length = 24
	field.placeholder_text = UserSettings.field_text(key, UserSettings.default_of(key))
	field.tooltip_text = slider.tooltip_text
	row.add_child(field)
	field.text_submitted.connect(func(_text: String): apply_user_settings())
	field.text_changed.connect(func(_text: String):
		_sync_slider(key)
		_autosave())
	slider.value_changed.connect(func(value: float):
		# 0.0.8.101 : en mode par défaut, le curseur s'arrête au bord du rouge.
		if attribute and is_instance_valid(active_world):
			var clamped := UserSettings.clamp_attribute(key, value, active_world.developer_mode, _in_creative())
			if not is_equal_approx(clamped, value):
				slider.set_value_no_signal(clamped)
				value = clamped
		field.text = UserSettings.field_text(key, value)
		_autosave())
	setting_fields[key] = field
	var reset := _button("↻", row, func(): reset_setting(key))
	_min_size(reset, Vector2(42, 0))
	reset.tooltip_text = "Rétablir le défaut de ce champ : " + UserSettings.field_text(key, UserSettings.default_of(key))
	setting_resets[key] = reset

# --- 0.0.9.3 (#324) : barres à deux poignées (Vidéo → Animaux) ---
# Une ligne : le nom, la barre à deux poignées (range_bar.gd), le champ du début, celui de la fin, ↻. Chaque réglage
# garde sa barre ordinaire (cachée, juste avant son champ) : la barre à deux poignées les règle, et tout le reste
# (enregistrer, rétablir, relire) marche comme pour les autres réglages. Le début (et toute la ligne de la distance
# d'apparition) : seulement en mode développeur (_refresh_range_rows).
const RangeBar = preload("res://scripts/items/range_bar.gd")
var range_rows: Dictionary = {}

func _add_range_row(parent: Node, key: String) -> void:
	var range_spec: Dictionary = UserSettings.RANGES[key]
	var start_key: String = range_spec.start
	var holder := VBoxContainer.new()
	_sep(holder, ROW_GAP)
	parent.add_child(holder)
	if parent.get_children().any(func(child): return child is BoxContainer and child != holder):
		var line := HSeparator.new()
		line.theme_type_variation = "OrbRowLine"
		holder.add_child(line)
	var row := HBoxContainer.new()
	_sep(row, 10)
	holder.add_child(row)
	var spec: Dictionary = UserSettings.SPECS[key]
	var label := _text_label()
	var low := UserSettings.field_text(start_key, UserSettings.default_of(start_key))
	var high := UserSettings.field_text(key, UserSettings.default_of(key))
	detail_labels[label] = ["%s · %s" % [range_spec.label, spec.unit], "%s (%s) · défaut %s à %s" % [range_spec.label, spec.unit, low, high], "%s (%s)
Défaut : %s à %s · %s à %s" % [range_spec.label, spec.unit, low, high, UserSettings.field_text(key, spec.min), UserSettings.field_text(key, spec.max)]]
	label.text = _detail(detail_labels[label])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	var bar := RangeBar.new()
	bar.name = "DeuxPoignees"
	_min_size(bar, Vector2(SLIDER_WIDTH * 1.4, 0))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.tooltip_text = "%s — %s à %s %s" % [range_spec.label, UserSettings.field_text(key, spec.min), UserSettings.field_text(key, spec.max), spec.unit]
	row.add_child(bar)
	var start_parts := _range_field(row, start_key)
	var end_parts := _range_field(row, key)
	bar.setup(start_parts[0], end_parts[0])
	var reset := _button("↻", row, func(): reset_setting(key))
	_min_size(reset, Vector2(42, 0))
	reset.tooltip_text = "Rétablir le défaut : %s à %s" % [low, high]
	setting_resets[key] = reset
	# Le même ↻ rétablit aussi le début (un bouton par réglage, comme partout).
	setting_resets[start_key] = reset
	range_rows[key] = {"holder": holder, "bar": bar, "start_field": start_parts[1], "developer": bool(range_spec.get("developer", false))}
	_refresh_range_rows()

# Barre ordinaire cachée et champ d'un des deux réglages d'une barre à deux poignées : [barre, champ].
func _range_field(row: HBoxContainer, key: String) -> Array:
	var spec: Dictionary = UserSettings.SPECS[key]
	var slider := HSlider.new()
	slider.min_value = spec.min
	slider.max_value = spec.max
	slider.step = _slider_step(spec)
	slider.visible = false
	row.add_child(slider)
	setting_sliders[key] = slider
	var field := LineEdit.new()
	_min_size(field, Vector2(64, 46))
	field.max_length = 8
	field.placeholder_text = UserSettings.field_text(key, UserSettings.default_of(key))
	field.tooltip_text = "%s (%s)" % [spec.label, spec.unit]
	row.add_child(field)
	field.text_submitted.connect(func(_text: String): apply_user_settings())
	field.text_changed.connect(func(_text: String):
		_sync_slider(key)
		_autosave())
	slider.value_changed.connect(func(value: float):
		field.text = UserSettings.field_text(key, value)
		_autosave())
	setting_fields[key] = field
	return [slider, field]

# Poignées du début et distance d'apparition : seulement dans un monde ouvert en mode développeur.
func _range_developer() -> bool:
	return is_instance_valid(active_world) and active_world.developer_mode

func _refresh_range_rows() -> void:
	var developer := _range_developer()
	for key in range_rows:
		var parts: Dictionary = range_rows[key]
		parts.holder.visible = developer or not parts.developer
		parts.start_field.visible = developer
		parts.bar.set_start_enabled(developer)

# Choix en boutons exclusifs (synthèse, thème, profondeur), avec ↻ comme les champs.
func _add_choice_row(parent: Node, key: String) -> void:
	var spec: Dictionary = UserSettings.CHOICES[key]
	var row := HBoxContainer.new()
	_sep(row, 10)
	parent.add_child(row)
	var label := _text_label()
	label.text = spec.label
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if spec.options.keys() == ["on", "off"]:
		# Oui / Non : interrupteur on/off (0.0.3.7) plutôt que deux boutons.
		var switch := CheckButton.new()
		switch.tooltip_text = spec.label
		switch.toggled.connect(func(on: bool): _choose(key, "on" if on else "off"))
		_sounds().attach(switch)
		row.add_child(switch)
		choice_switches[key] = switch
	var group := ButtonGroup.new()
	choice_buttons[key] = {}
	# 0.0.8.101 : quatre choix et plus (Qualité, avec Magnifique depuis 0.0.8.98) : les boutons passent à la ligne au lieu
	# d'élargir le panneau au-delà de la fenêtre (texte grand, petite fenêtre).
	var holder: Control = row
	if spec.options.size() >= 4 and not choice_switches.has(key):
		holder = HFlowContainer.new()
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.alignment = FlowContainer.ALIGNMENT_END
		row.add_child(holder)
	for option in spec.options:
		if choice_switches.has(key):
			break
		var button := _button(spec.options[option], holder, func(): _choose(key, option))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = group
		_min_size(button, Vector2(52, 0))
		choice_buttons[key][option] = button
		# 0.0.8.98 (#308) : Magnifique, proposée partout, déconseillée sur le Web (bien trop lente dans un navigateur).
		if key == "quality" and option == "magnificent":
			button.tooltip_text = "Magnifique : le plus beau, pour un PC rapide" + (" (déconseillé sur le Web : très lent)" if OS.has_feature("web") else "")
	var reset := _button("↻", row, func(): reset_setting(key))
	_min_size(reset, Vector2(42, 0))
	reset.tooltip_text = "Rétablir le défaut : " + spec.options[spec.default]
	setting_resets[key] = reset
	if key == "quality":
		_refresh_custom()

# 0.1.3.11 (#489) : « Personnalisé » grisé tant qu'aucun réglage n'a été changé à la main.
const NO_CUSTOM := "Aucun pour l'instant : change un réglage de Vidéo à la main, il sera gardé ici."
const CUSTOM_BACK := "Tes derniers réglages changés à la main"

func _refresh_custom() -> void:
	var button: Button = choice_buttons.quality.custom
	button.disabled = not settings.has_custom()
	button.tooltip_text = NO_CUSTOM if button.disabled else CUSTOM_BACK

func _set_choice(key: String, option: String) -> void:
	choice_values[key] = option
	if choice_switches.has(key):
		choice_switches[key].set_pressed_no_signal(option == "on")
	for each in choice_buttons[key]:
		choice_buttons[key][each].set_pressed_no_signal(each == option)
	if key in ["character", "skin"]:
		_refresh_character_cards()
	elif key == "autosave":
		_refresh_autosave()
	elif key == "quality":
		_refresh_named()

func _set_default(key: String) -> void:
	# 0.1.4 (#129) : grisée en Survie, la portée gardée pour le Créatif aussi (« Tout réinitialiser »).
	if key in UserSettings.REACH_KEYS and is_instance_valid(active_world) and settings.world_attributes_active and _shown_value(key) != settings.values[key]:
		settings.values[key] = UserSettings.default_of(key)
	if UserSettings.CHOICES.has(key):
		_set_choice(key, UserSettings.choice_default(key))
	else:
		setting_fields[key].text = UserSettings.field_text(key, UserSettings.default_of(key))
		_sync_slider(key)
		# 0.0.9.3 : une barre à deux poignées : son début aussi.
		if UserSettings.RANGES.has(key):
			_set_default(UserSettings.RANGES[key].start)

# 0.1.4 : une phrase juste sous la ligne d'un réglage, avec une image. text : comme _explanation.
func _setting_note(key: String, text: Variant, image := "") -> HBoxContainer:
	var line: Control = setting_resets[key].get_parent()
	var note := HBoxContainer.new()
	_sep(note, 10)
	line.get_parent().add_child(note)
	line.get_parent().move_child(note, line.get_index() + 1)
	if not image.is_empty():
		var picture := TextureRect.new()
		picture.texture = MenuImages.texture(image)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_min_size(picture, Vector2(40, 34))
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		note.add_child(picture)
	_explanation(note, text)
	var label: Control = note.get_child(-1)
	label.theme_type_variation = "OrbNote"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return note

# Pas de la barre : fin pour les petites plages (mètres), plus large pour les millisecondes.
static func _slider_step(spec: Dictionary) -> float:
	if spec.has("step"):
		return spec.step
	var span: float = spec.max - spec.min
	if span <= 50.0:
		return 0.1
	return 1.0 if span <= 300.0 else 10.0

func _sync_slider(key: String) -> void:
	# Champ vide : défaut ; saisie invalide : la barre ne bouge pas (le message signale l'erreur).
	var text: String = UserSettings.field_number_text(key, setting_fields[key].text)
	var value: float = UserSettings.default_of(key)
	if not text.is_empty():
		if not text.is_valid_float():
			return
		value = text.to_float()
	setting_sliders[key].set_value_no_signal(value)

# --- 0.0.8.101 (demande de l'utilisateur) : attributs pour tous les mondes ---
# Chaque barre d'attribut a du rouge aux deux bouts : au-delà de ±10 % du défaut, qui est le centre de la partie normale.
# Mode par défaut : le curseur ne va jamais dans le rouge ; les attributs hors UserSettings.NORMAL_KEYS restent au défaut
# (barre grisée). Mode développeur : toute la barre. Hors partie : barres libres (reprises par les mondes d'avant 0.0.8.101).
# Chaque monde garde ses attributs (catalogue : set_attributes) ; un nouveau monde part des Paramètres de base (0.0.8.102).
const ATTRIBUTE_RED := Color(0.86, 0.22, 0.2)
# 0.0.8.102 : la partie normale, blanche (demande de l'utilisateur : « un peu blanc, comme avant »).
const ATTRIBUTE_WHITE := Color(0.93, 0.92, 0.96)
const ATTRIBUTE_TRACK_HEIGHT := 8.0

func _attribute_developer() -> bool:
	return not is_instance_valid(active_world) or active_world.developer_mode

# 0.1.4 (#129) : la distance de modification se règle dans un monde en Créatif.
func _in_creative() -> bool:
	return is_instance_valid(active_world) and active_world.game_mode == Catalog.GAME_CREATIVE

# Ce que montre un champ : le réglage ; en Survie, les portées qui servent vraiment (5 m), pas celles gardées pour le Créatif.
func _shown_value(key: String) -> float:
	if key in UserSettings.REACH_KEYS and is_instance_valid(active_world):
		return UserSettings.clamp_attribute(key, settings.values[key], active_world.developer_mode, _in_creative())
	return settings.values[key]

# 0.0.8.102 (l'utilisateur : « sur les côtés c'est rouge, à l'intérieur couleur normale ») : la barre d'un attribut n'a
# plus sa piste ni son remplissage habituels (orange à gauche du curseur) ; une piste dessinée derrière elle
# (show_behind_parent : le curseur reste devant) est rouge aux deux bouts et blanche au centre, à pleine épaisseur.
static func _style_attribute_slider(slider: HSlider, key: String) -> void:
	var empty := StyleBoxEmpty.new()
	# Hauteur gardée : la barre ne change pas de taille.
	empty.content_margin_top = ATTRIBUTE_TRACK_HEIGHT / 2.0
	empty.content_margin_bottom = ATTRIBUTE_TRACK_HEIGHT / 2.0
	for each in ["slider", "grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(each, empty)
	var track := Control.new()
	track.name = "AttributeTrack"
	track.show_behind_parent = true
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.draw.connect(func(): _draw_attribute_track(track, slider, key))
	slider.add_child(track)

# Bornes de la partie normale sur la barre, en pixels (au point près où le curseur s'y trouve).
static func attribute_track_marks(slider: HSlider, key: String) -> Vector2:
	var spec: Dictionary = UserSettings.SPECS[key]
	var span: float = spec.max - spec.min
	var grabber: Texture2D = slider.get_theme_icon("grabber")
	var half: float = grabber.get_width() / 2.0 if grabber != null else 8.0
	var width := maxf(slider.size.x - half * 2.0, 1.0)
	var normal := UserSettings.normal_range(key) if key in UserSettings.NORMAL_KEYS else Vector2(UserSettings.default_of(key), UserSettings.default_of(key))
	if span <= 0.0:
		return Vector2(half, half)
	return Vector2(half + width * (normal.x - spec.min) / span, half + width * (normal.y - spec.min) / span)

static func _draw_attribute_track(track: Control, slider: HSlider, key: String) -> void:
	if slider.size.x <= 0.0:
		return
	var marks := attribute_track_marks(slider, key)
	var y := (slider.size.y - ATTRIBUTE_TRACK_HEIGHT) / 2.0
	var dim := 1.0 if slider.editable else 0.45
	var white := Color(ATTRIBUTE_WHITE, dim)
	# 0.0.9.30 (#384, demande de l'utilisateur) : en partie, en mode développeur, plus de rouge (toute la barre est permise).
	if slider.get_meta("no_red", false):
		track.draw_rect(Rect2(0.0, y, slider.size.x, ATTRIBUTE_TRACK_HEIGHT), white)
		return
	var red := Color(ATTRIBUTE_RED, dim)
	track.draw_rect(Rect2(0.0, y, marks.x, ATTRIBUTE_TRACK_HEIGHT), red)
	track.draw_rect(Rect2(marks.y, y, slider.size.x - marks.y, ATTRIBUTE_TRACK_HEIGHT), red)
	# Partie normale : au moins 2 pixels (un attribut fixe en mode par défaut n'a que son défaut).
	track.draw_rect(Rect2(marks.x, y, maxf(marks.y - marks.x, 2.0), ATTRIBUTE_TRACK_HEIGHT), white)

static func _redraw_attribute_track(slider: HSlider) -> void:
	var track := slider.get_node_or_null("AttributeTrack") as Control
	if track != null:
		track.queue_redraw()

# Catégorie → ses réglages (pour son ↻), notés en la construisant.
var setting_categories: Dictionary = {}

func _add_setting_category(parent: Node, category: String, data: Dictionary) -> void:
	# Espace entre deux catégories : titres et ↻ de catégorie bien détachés des champs.
	if parent.get_child_count() > 0:
		var gap := Control.new()
		_min_size(gap, Vector2(0, CATEGORY_GAP))
		parent.add_child(gap)
	# Profondeur : chaque catégorie dans un encadré plus creusé que la page.
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInsetDeep"
	parent.add_child(inset)
	parent = VBoxContainer.new()
	_sep(parent, 10)
	inset.add_child(parent)
	var header := HBoxContainer.new()
	parent.add_child(header)
	_explanation(header, category)
	header.get_child(-1).theme_type_variation = "OrbSection"
	header.get_child(-1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var reset := _button("↻", header, func(): reset_category(category))
	_min_size(reset, Vector2(48, 0))
	reset.theme_type_variation = "OrbCategoryReset"
	reset.tooltip_text = "Rétablir les défauts de la catégorie " + category
	category_resets[category] = reset
	setting_categories[category] = data.keys
	var body := _fold_body(parent)
	_explanation(body, data.help)
	# 0.0.4.16 : sous-catégories (ex. Voler : Normal, Rapide, Monter et descendre).
	if data.has("groups"):
		for group in data.groups:
			var sub_gap := Control.new()
			_min_size(sub_gap, Vector2(0, 10))
			body.add_child(sub_gap)
			_explanation(body, group)
			var subtitle: Node = body.get_child(-1)
			subtitle.theme_type_variation = "OrbSubsection"
			var group_body := _fold_body(body)
			for key in data.groups[group]:
				_add_setting_row(group_body, key)
		return
	for key in data.keys:
		_add_setting_row(body, key)

func _fill_settings() -> void:
	for key in setting_fields:
		setting_fields[key].text = UserSettings.field_text(key, _shown_value(key))
		_sync_slider(key)
	for key in choice_buttons:
		_set_choice(key, settings.values[key])
	_refresh_custom()
	_note_shown()
	_refresh_range_rows()
	settings_message.text = settings.load_notice

func reset_setting(key: String) -> void:
	_set_default(key)
	settings_message.text = "Défaut rétabli pour ce champ."
	_autosave_quality(key == "quality")
	_apply_full_screen([key])

func reset_category(category: String) -> void:
	for key in setting_categories[category]:
		_set_default(key)
	settings_message.text = "Défauts rétablis : %s." % category
	_autosave_quality("quality" in setting_categories[category])
	_apply_full_screen(setting_categories[category])

# 0.1.3.11 (#505) : « Fenêtre » ou « Plein écran » choisi, même déjà choisi : l'écran le suit, s'il avait été basculé.
func _apply_full_screen(keys: Array) -> void:
	if FullScreen.KEY in keys and FullScreen.current != null:
		FullScreen.current.apply()

# preset : la qualité vient d'être choisie : ses réglages suivent, aussi ceux des autres sous-menus de Vidéo.
func _autosave_quality(preset: bool) -> void:
	quality_chosen = preset
	_autosave()
	quality_chosen = false

# En changeant de page : une saisie refusée (« abc ») ne reste pas cachée, elle bloquerait l'enregistrement de tout le reste.
func _restore_fields() -> void:
	for key in setting_fields:
		setting_fields[key].text = UserSettings.field_text(key, _shown_value(key))
		shown_texts[key] = setting_fields[key].text
		_sync_slider(key)
	if settings_message.text == settings.last_error:
		settings_message.text = ""

# En partie, les réglages s'appliquent tout de suite au joueur et aux textes du jeu.
func _apply_to_game() -> void:
	if not is_instance_valid(active_world):
		return
	active_world.player.apply_settings(settings.world_values(active_world.developer_mode, _in_creative()))
	active_world.apply_text_scale(_text_scale())
	active_world.set_coordinates_visible(settings.values.show_coords == "on")
	active_world.set_map_options(settings.values)
	active_world.set_light_options(settings.values)
	# 0.0.9.3 (#324) : simulation des animaux, apparition, animation.
	active_world.set_animal_options(settings.values)
	# Distance d'affichage changée en pause : zones (et terrain, 0.0.5.17) mises à jour peu à peu.
	active_world.set_grass_distance(float(settings.values.grass_zones) * 8.0)
	active_world.load_distance = int(settings.values.view_distance)
	active_world.far_distance = int(settings.values.view_distance + settings.values.far_extra)
	active_world.set_shadows(settings.values.shadows)
	active_world.set_underground_shade(settings.values.underground_shade)
	active_world.set_simple_ground(settings.values.quality in ["ultra", "performance"])
	active_world.set_grass_density(settings.values.grass_density)
	# 0.1.4 (#156) : seulement si elle a changé : ce qui attendait en l'air peut se remettre à tomber.
	if active_world.terrain_distance != int(settings.values.terrain_distance):
		active_world.set_terrain_distance(int(settings.values.terrain_distance))
	# 0.1.4 (#197)
	active_world.autosave_mode = settings.values.autosave
	active_world.autosave_minutes = float(settings.values.autosave_minutes)
	active_world.update_terrain_view(true)
	active_world.update_zones(active_world.player_coordinates())
	active_world.player.crouch_toggle = settings.control_options.crouch_mode == "toggle"
	active_world.player.run_mode = settings.control_options.run_mode
	active_world.player.fly_stop_on_ground = settings.control_options.get("fly_mode", "ground") == "ground"

# 0.1.2.2 (#420) : ce que chaque champ et chaque choix montrait la dernière fois qu'ils étaient d'accord avec les réglages.
var shown_texts: Dictionary = {}

func _note_shown() -> void:
	for key in setting_fields:
		shown_texts[key] = setting_fields[key].text
	shown_texts.merge(choice_values, true)

# Ce qui s'enregistre : les réglages actuels, et par-dessus seulement ce que le joueur vient de changer. Un champ jamais rempli
# (Paramètres pas encore ouverts) ou resté sur un autre monde ne compte pas (avant : il remettait son réglage par défaut).
func _texts_to_save() -> Dictionary:
	var texts: Dictionary = settings.values.duplicate()
	for key in setting_fields:
		if setting_fields[key].text != shown_texts.get(key, ""):
			texts[key] = setting_fields[key].text
	for key in choice_values:
		if choice_values[key] != shown_texts.get(key, ""):
			texts[key] = choice_values[key]
	return texts

# Enregistrement automatique (0.0.3.8) : chaque changement est validé, enregistré et appliqué
# aussitôt, sans bouton Appliquer. Valeur invalide : message, rien n'est enregistré.
# Les champs ne sont pas réécrits ici, pour ne pas gêner la saisie en cours.
func _autosave() -> bool:
	var texts := _texts_to_save()
	texts.quality_chosen = quality_chosen
	if not settings.apply_texts(texts):
		settings_message.text = settings.last_error
		return false
	# 0.0.8.101 : en partie, attributs ramenés dans la plage du mode du monde (le champ en cours de saisie n'est pas réécrit :
	# Entrée montre la valeur gardée), puis enregistrés avec le monde.
	if is_instance_valid(active_world) and settings.world_attributes_active:
		settings.clamp_world_attributes(active_world.developer_mode)
		_store_world_attributes()
	_settings_changed()
	return true

# Des réglages viennent de changer, et sont enregistrés : l'écran et la partie ouverte les suivent.
func _settings_changed() -> void:
	_show_quality()
	_note_shown()
	_apply_sound_and_screen()
	_apply_appearance_if_changed()
	_apply_to_game()
	# 0.1.3.11 (#505) : fenêtre ou plein écran, tout de suite, si ce réglage a changé.
	FullScreen.follow(settings)
	if layout_pending():
		layout_apply_button.disabled = false
		settings_message.text = "Enregistré. Taille des menus appliquée en quittant Paramètres ou avec « Appliquer la taille des menus »."
	else:
		settings_message.text = "Enregistré."

func layout_pending() -> bool:
	for key in LAYOUT_KEYS:
		if layout_values.get(key) != settings.values[key]:
			return true
	return false

# Applique les réglages de taille des menus enregistrés (bouton, Entrée, sortie de Paramètres).
func apply_layout() -> void:
	for key in LAYOUT_KEYS:
		layout_values[key] = settings.values[key]
	if not is_instance_valid(menu_root):
		return
	apply_appearance()
	_apply_to_game()
	fit_menus_to_window()
	# Mise en page refaite tout de suite, puis encore une fois une fois les textes repliés.
	menu_panel.reset_size()
	fit_menus_to_window.call_deferred()
	layout_apply_button.disabled = true

func _choose(key: String, option: String) -> void:
	# 0.1.1.2 (#415) : réglé dans la page Pause, pas dans Paramètres (dont les champs ne sont peut-être pas remplis).
	if key == "pause_continues":
		set_pause_continues(option == "on")
		return
	_set_choice(key, option)
	# 0.0.7.21 : un préréglage de qualité choisi règle ses réglages (Performance, Équilibré, Beauté).
	_autosave_quality(key == "quality")
	_apply_full_screen([key])
	if key == "quality" and option == "magnificent" and OS.has_feature("web"):
		settings_message.text = "Magnifique est déconseillé sur le Web : très lent dans un navigateur."

func set_pause_continues(on: bool) -> void:
	settings.values.pause_continues = "on" if on else "off"
	settings.save_values()
	_refresh_pause_choice()
	_apply_pause_choice()

func pause_continues() -> bool:
	return settings.values.get("pause_continues", "off") == "on"

func _refresh_pause_choice() -> void:
	_set_choice("pause_continues", settings.values.pause_continues)
	pause_continues_note.text = "Le monde continue derrière ce menu : en Survie, on peut être blessé." if pause_continues() else "Vraie pause : le monde est arrêté, aucun dégât."

# Définie dans app.gd : la partie ouverte suit aussitôt.
func _apply_pause_choice() -> void:
	pass

var quality_chosen := false

# 0.0.7.21 : réglages de la qualité d'affichage remis à jour à l'écran après chaque enregistrement.
func _show_quality() -> void:
	for key in UserSettings.QUALITY_KEYS + ["quality"]:
		if setting_fields.has(key):
			setting_fields[key].text = UserSettings.field_text(key, settings.values[key])
			_sync_slider(key)
		elif choice_buttons.has(key):
			_set_choice(key, settings.values[key])
	_refresh_custom()

# Entrée dans un champ : enregistre, applique tout (taille des menus comprise) et affiche
# les valeurs telles qu'enregistrées.
func apply_user_settings() -> void:
	if _autosave():
		apply_layout()
		_fill_settings()
		settings_message.text = "Enregistré."
