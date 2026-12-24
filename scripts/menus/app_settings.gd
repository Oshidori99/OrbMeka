extends "res://scripts/menus/app_launcher.gd"
# Menus du jeu, partie 4 sur 6 : Paramètres (réglages, Personnage, Attributs, enregistrement automatique).

# 0.0.9.31 (#384) : ↑ ↓ (+ touche) et ⌫ ont changé des barres d'Attributs (dans tous les modes) : leurs valeurs, champs et
# curseurs suivent en direct, puis s'enregistrent avec le monde.
func _on_player_speeds() -> void:
	if not is_instance_valid(active_world):
		return
	var speeds: Dictionary = active_world.player.speed_values()
	for key in speeds:
		var value := snappedf(float(speeds[key]), 0.001)
		if is_equal_approx(value, float(settings.values.get(key, value))):
			continue
		settings.values[key] = value
		if setting_fields.has(key):
			setting_fields[key].text = UserSettings.number_text(value)
			_sync_slider(key)
	if speed_save_timer == null:
		speed_save_timer = Timer.new()
		speed_save_timer.one_shot = true
		speed_save_timer.timeout.connect(_store_world_attributes)
		add_child(speed_save_timer)
	speed_save_timer.start(SPEED_SAVE_DELAY)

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
			var clamped := UserSettings.clamp_attribute(key, value, active_world.developer_mode)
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

func _set_choice(key: String, option: String) -> void:
	choice_values[key] = option
	if choice_switches.has(key):
		choice_switches[key].set_pressed_no_signal(option == "on")
	for each in choice_buttons[key]:
		choice_buttons[key][each].set_pressed_no_signal(each == option)
	if key in ["character", "skin"]:
		_refresh_character_cards()

func _set_default(key: String) -> void:
	if UserSettings.CHOICES.has(key):
		_set_choice(key, UserSettings.choice_default(key))
	else:
		setting_fields[key].text = UserSettings.field_text(key, UserSettings.default_of(key))
		_sync_slider(key)
		# 0.0.9.3 : une barre à deux poignées : son début aussi.
		if UserSettings.RANGES.has(key):
			_set_default(UserSettings.RANGES[key].start)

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

# Barres et champs des attributs selon le mode du monde ouvert (grisés : pas réglables en mode par défaut).
func _refresh_attribute_limits() -> void:
	var developer := _attribute_developer()
	for key in UserSettings.ATTRIBUTE_KEYS:
		if not setting_sliders.has(key):
			continue
		var locked: bool = not developer and not key in UserSettings.NORMAL_KEYS
		setting_sliders[key].editable = not locked
		setting_fields[key].editable = not locked
		if setting_resets.has(key):
			setting_resets[key].disabled = locked
		setting_sliders[key].set_meta("no_red", is_instance_valid(active_world) and active_world.developer_mode)
		_redraw_attribute_track(setting_sliders[key])

# En partie : les attributs vont avec le monde (jamais dans attributs.json).
func _store_world_attributes() -> void:
	if is_instance_valid(active_world) and settings.world_attributes_active and not current_world_id.is_empty():
		catalog.set_attributes(current_world_id, settings.world_attributes())

# Attributs enregistrés d'un monde ; monde d'avant 0.0.8.101 en mode développeur : ceux d'attributs.json, comme avant.
func stored_attributes(item: Dictionary) -> Dictionary:
	if item.has("attributes"):
		return item.attributes.duplicate()
	if item.get("mode", Catalog.MODE_DEFAULT) != Catalog.MODE_DEVELOPER:
		return {}
	return base_attributes()

static func _redraw_attribute_track(slider: HSlider) -> void:
	var track := slider.get_node_or_null("AttributeTrack") as Control
	if track != null:
		track.queue_redraw()

# 0.0.8.102 (option A de l'utilisateur) : les attributs des Paramètres de base (hors partie, attributs.json), ceux qui ne
# sont pas au défaut : les valeurs de départ d'un nouveau monde (tels quels en mode développeur, ramenés au bord du blanc
# le plus proche en mode par défaut).
func base_attributes() -> Dictionary:
	var global: Dictionary = settings.global_attributes if settings.world_attributes_active else settings.values
	var result := {}
	for key in UserSettings.ATTRIBUTE_KEYS:
		if not is_equal_approx(float(global[key]), UserSettings.default_of(key)):
			result[key] = float(global[key])
	return result

# Attributs d'un monde ramenés dans la plage de son mode (après un changement de mode depuis le menu des mondes).
func clamp_stored_attributes(id: String) -> void:
	var item: Dictionary = catalog.find_world(id)
	if item.is_empty():
		return
	var developer: bool = item.get("mode", Catalog.MODE_DEFAULT) == Catalog.MODE_DEVELOPER
	var result := {}
	var stored := stored_attributes(item)
	for key in stored:
		if not UserSettings.SPECS.has(key) or not key in UserSettings.ATTRIBUTE_KEYS:
			continue
		var value := UserSettings.clamp_attribute(key, float(stored[key]), developer)
		if not is_equal_approx(value, UserSettings.default_of(key)):
			result[key] = value
	catalog.set_attributes(id, result)

# Menu des mondes (création, Paramètres du monde) : les attributs réglables en mode par défaut, avec les mêmes barres.
func _build_attribute_bars(parent: Node, bars: Dictionary, developer: Callable, changed: Callable) -> void:
	var title := _text_label()
	title.text = "Attributs"
	title.theme_type_variation = "OrbSubsection"
	parent.add_child(title)
	for key in UserSettings.NORMAL_KEYS:
		var spec: Dictionary = UserSettings.SPECS[key]
		var row := HBoxContainer.new()
		_sep(row, 10)
		parent.add_child(row)
		var label := _text_label()
		label.text = spec.label
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = spec.min
		slider.max_value = spec.max
		slider.step = _slider_step(spec)
		_min_size(slider, Vector2(SLIDER_WIDTH, 0))
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.tooltip_text = "%s : défaut %s %s, au centre" % [spec.label, UserSettings.field_text(key, UserSettings.default_of(key)), spec.unit]
		row.add_child(slider)
		var shown := _text_label()
		_min_size(shown, Vector2(90, 0))
		row.add_child(shown)
		# Au défaut (le centre) dès le début.
		slider.set_value_no_signal(UserSettings.default_of(key))
		shown.text = "%s %s" % [UserSettings.field_text(key, UserSettings.default_of(key)), spec.unit]
		_style_attribute_slider(slider, key)
		slider.value_changed.connect(func(value: float):
			var clamped := UserSettings.clamp_attribute(key, value, developer.call())
			if not is_equal_approx(clamped, value):
				slider.set_value_no_signal(clamped)
			shown.text = "%s %s" % [UserSettings.field_text(key, clamped), spec.unit]
			changed.call(key, clamped))
		bars[key] = slider

func _set_attribute_bars(bars: Dictionary, values: Dictionary, developer: bool) -> void:
	for key in bars:
		var value := UserSettings.clamp_attribute(key, float(values.get(key, UserSettings.default_of(key))), developer)
		bars[key].set_value_no_signal(value)
		bars[key].get_parent().get_child(-1).text = "%s %s" % [UserSettings.field_text(key, value), UserSettings.SPECS[key].unit]
		_redraw_attribute_track(bars[key])

# Valeurs des barres qui ne sont pas au défaut.
static func _bar_attributes(bars: Dictionary) -> Dictionary:
	var result := {}
	for key in bars:
		if not is_equal_approx(float(bars[key].value), UserSettings.default_of(key)):
			result[key] = float(bars[key].value)
	return result

# Onglet Personnage (0.0.3.16), entre Contrôles et Attributs : quatre personnages simples,
# un aperçu et un bouton chacun. Le choix est enregistré aussitôt et vaut pour la partie.
var animal_warning: RichTextLabel

func _build_character_section(parent: Node) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sep(box, 10)
	parent.add_child(box)
	settings_sections.character = box
	var top := HBoxContainer.new()
	_sep(top, 10)
	box.add_child(top)
	_explanation(top, ["", "Choisissez votre personnage et sa peau.", "Choisissez votre personnage : peau claire en haut, brune au milieu, foncée en bas, animaux tout en bas. Vous le serez dans la partie, même si on ne peut pas encore se voir."])
	top.get_child(-1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var reset := _button("↻", top, reset_character)
	_min_size(reset, Vector2(42, 0))
	reset.tooltip_text = "Rétablir le défaut : " + UserSettings.CHOICES.character.options[UserSettings.CHOICES.character.default] + ", " + UserSettings.CHOICES.skin.options[UserSettings.CHOICES.skin.default].to_lower()
	setting_resets["character"] = reset
	setting_resets["skin"] = reset
	# 0.0.8.54 (lot C1, demande de l'utilisateur) : un animal choisi : avertissement en rouge (pas encore de squelette :
	# pas d'animations avec les sacs, beaucoup d'autres manquent).
	animal_warning = _text_label()
	# 0.0.8.60 (lot X3) : ses pattes, ses mains et sa queue bougent maintenant ; il ne tient rien et ne fait pas les gestes.
	animal_warning.text = "Attention : avec un animal, pas d'animations avec les sacs ni d'objet tenu, et des animations manquent encore (gestes des mains, se baisser, enjamber)."
	animal_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	animal_warning.add_theme_color_override("default_color", Color("#ff6b6b"))
	animal_warning.visible = false
	box.add_child(animal_warning)
	# 0.0.3.22 : une rangée par ton de peau (claire, brune, foncée), puis les animaux tout en bas (0.0.3.23 : six par rangée).
	# Carte « boy9:light » : personnage et ton choisis ensemble ; un animal garde le ton enregistré.
	var cards := GridContainer.new()
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 8)
	box.add_child(cards)
	var group := ButtonGroup.new()
	choice_buttons["character"] = {}
	choice_buttons["skin"] = {}
	var rows: Array = []
	for skin in CharacterPreview.SKINS:
		rows.append([CharacterPreview.SKINS[skin].name, skin, CharacterPreview.CHARACTERS.keys().filter(func(id): return CharacterPreview.is_human(id))])
	rows.append(["Animaux", "", CharacterPreview.CHARACTERS.keys().filter(func(id): return not CharacterPreview.is_human(id))])
	var per_row := 0
	for row in rows:
		per_row = maxi(per_row, row[2].size())
	cards.columns = per_row + 1
	for row in rows:
		var heading := _text_label()
		heading.text = row[0]
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cards.add_child(heading)
		for column_index in range(per_row):
			if column_index >= row[2].size():
				cards.add_child(Control.new())
				continue
			var id: String = row[2][column_index]
			var skin: String = row[1]
			var card_id := id + (":" + skin if not skin.is_empty() else "")
			var data: Dictionary = CharacterPreview.CHARACTERS[id]
			var card := PanelContainer.new()
			card.theme_type_variation = "OrbInsetDeep"
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cards.add_child(card)
			var column := VBoxContainer.new()
			_sep(column, 4)
			card.add_child(column)
			var preview := CharacterPreview.new()
			preview.character = id
			if not skin.is_empty():
				preview.skin = skin
			_min_size(preview, Vector2(60, 96))
			column.add_child(preview)
			character_previews[card_id] = preview
			var button := _button(data.name, column, func(): _choose_character(id, skin))
			button.theme_type_variation = "OrbTab"
			button.toggle_mode = true
			button.button_group = group
			button.tooltip_text = "%s (%s)" % [data.name, data.age] if skin.is_empty() else "%s, %s (%s)" % [data.name, CharacterPreview.SKINS[skin].name.to_lower(), data.age]
			character_buttons[card_id] = button
			# 0.0.3.27 : un clic sur l'aperçu (ou le cadre) choisit aussi le personnage.
			preview.mouse_filter = Control.MOUSE_FILTER_PASS
			column.mouse_filter = Control.MOUSE_FILTER_PASS
			card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			card.tooltip_text = button.tooltip_text
			card.gui_input.connect(func(event: InputEvent): _click_character_card(event, button, id, skin))

# Clic gauche sur une carte : comme son bouton, qui prend aussi le focus (clavier).
func _click_character_card(event: InputEvent, button: Button, id: String, skin: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		button.grab_focus()
		_choose_character(id, skin)
		get_viewport().set_input_as_handled()

# ↻ du menu Personnage : Garçon 14 ans, peau claire.
func reset_character() -> void:
	_set_default("skin")
	reset_setting("character")

func _choose_character(id: String, skin: String) -> void:
	choice_values["character"] = id
	if not skin.is_empty():
		choice_values["skin"] = skin
	_refresh_character_cards()
	_autosave()
	# 0.0.4.12 : le personnage choisi parle (humain) ou pousse son cri (animal).
	_voices().speak(id, CharacterPreview.CHARACTERS.get(id, {}).get("age", "adulte"))

func _refresh_character_cards() -> void:
	var id: String = choice_values.get("character", UserSettings.CHOICES.character.default)
	var skin: String = choice_values.get("skin", UserSettings.CHOICES.skin.default)
	var selected := id + ":" + skin if CharacterPreview.is_human(id) else id
	for card_id in character_buttons:
		character_buttons[card_id].set_pressed_no_signal(card_id == selected)
	if is_instance_valid(animal_warning):
		animal_warning.visible = CharacterPreview.CHARACTERS.has(id) and not CharacterPreview.is_human(id)

func _add_setting_category(parent: Node, category: String, data: Dictionary) -> void:
	# Espace avant chaque catégorie : titres et ↻ de catégorie bien détachés des champs.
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
	# 0.0.4.14 : un clic sur le titre réduit ou développe la catégorie (aide et champs).
	var body := _fold_body(parent)
	_make_foldable(header.get_child(0), body, "cat:" + category)
	_explanation(body, data.help)
	# 0.0.4.16 : sous-catégories (ex. Voler : Normal, Rapide, Monter et descendre), repliables aussi.
	if data.has("groups"):
		for group in data.groups:
			var sub_gap := Control.new()
			_min_size(sub_gap, Vector2(0, 10))
			body.add_child(sub_gap)
			_explanation(body, group)
			var subtitle: Node = body.get_child(-1)
			subtitle.theme_type_variation = "OrbSubsection"
			var group_body := _fold_body(body)
			_make_foldable(subtitle, group_body, "sub:%s/%s" % [category, group])
			for key in data.groups[group]:
				_add_setting_row(group_body, key)
		return
	for key in data.keys:
		_add_setting_row(body, key)

func _fill_settings() -> void:
	for key in setting_fields:
		setting_fields[key].text = UserSettings.field_text(key, settings.values[key])
		_sync_slider(key)
	for key in choice_buttons:
		_set_choice(key, settings.values[key])
	_refresh_range_rows()
	settings_message.text = settings.load_notice

func reset_setting(key: String) -> void:
	_set_default(key)
	settings_message.text = "Défaut rétabli pour ce champ."
	_autosave()

func _category_keys(category: String) -> Array:
	if ATTRIBUTE_CATEGORIES.has(category):
		return ATTRIBUTE_CATEGORIES[category].keys
	for section in GENERAL_CATEGORIES:
		if GENERAL_CATEGORIES[section].has(category):
			return GENERAL_CATEGORIES[section][category].keys
	return []

func reset_category(category: String) -> void:
	for key in _category_keys(category):
		_set_default(key)
	settings_message.text = "Défauts rétablis : %s." % category
	_autosave()

func reset_all_settings() -> void:
	# Bouton de l'écran Attributs : seuls les attributs reprennent leur défaut.
	for key in UserSettings.ATTRIBUTE_KEYS:
		_set_default(key)
	settings_message.text = "Tous les attributs par défaut."
	_autosave()

# Attributs verrouillés : en pause, dans un monde en mode par défaut.
func _attributes_locked() -> bool:
	return is_instance_valid(active_world) and not active_world.developer_mode

# 0.0.8.101 : en mode par défaut, les barres restent visibles (un peu réglables, jamais dans le rouge), avec au-dessus la
# proposition de passer en mode développeur pour tout régler.
func _show_attributes_gate(confirming: bool) -> void:
	var locked := _attributes_locked()
	attributes_gate.visible = locked
	attributes_scroll.visible = true
	attributes_gate_button.visible = locked and not confirming
	attributes_gate_confirm.visible = confirming
	attributes_gate_cancel.visible = confirming
	attributes_default_button.visible = is_instance_valid(active_world) and active_world.developer_mode
	_refresh_range_rows()
	if confirming:
		attributes_gate_text.text = "Ce monde passera en mode développeur. Le retour au mode par défaut reste possible,
mais la mention « mode développeur utilisé » est irréversible (Informations du monde)."
		attributes_gate_cancel.grab_focus()
	else:
		attributes_gate_text.text = "Mode par défaut : marcher, courir, se baisser et la hauteur des yeux se règlent un peu (jamais dans le rouge).
Pour tout régler, passez ce monde en mode développeur."
	_refresh_attribute_limits()

func request_game_developer_mode() -> void:
	_show_attributes_gate(true)

func confirm_game_developer_mode() -> void:
	if not _attributes_locked():
		return
	if not catalog.enable_developer_mode(current_world_id):
		attributes_gate_text.text = catalog.last_error
		return
	active_world.developer_used = true
	active_world.developer_mode = true
	active_world.world_mode_text = Catalog.MODE_NAMES[Catalog.MODE_DEVELOPER]
	_store_world_attributes()
	_apply_to_game()
	_show_attributes_gate(false)
	settings_message.text = "Monde passé en mode développeur : attributs modifiables."

# 0.0.4.10 : en partie, retour au mode par défaut (la mention « utilisé » reste).
func return_game_default_mode() -> void:
	if not is_instance_valid(active_world) or not active_world.developer_mode:
		return
	if not catalog.disable_developer_mode(current_world_id):
		settings_message.text = catalog.last_error
		return
	active_world.developer_mode = false
	active_world.world_mode_text = Catalog.MODE_NAMES[Catalog.MODE_DEFAULT]
	# 0.0.8.101 : une valeur dans le rouge revient au bord de la partie normale (les autres attributs : défaut).
	settings.clamp_world_attributes(false)
	_store_world_attributes()
	_fill_settings()
	_apply_to_game()
	_show_attributes_gate(false)
	settings_message.text = "Monde repassé en mode par défaut : attributs ramenés hors du rouge."

# En partie, les réglages s'appliquent tout de suite au joueur et aux textes du jeu.
func _apply_to_game() -> void:
	if not is_instance_valid(active_world):
		return
	active_world.player.apply_settings(settings.world_values(active_world.developer_mode))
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
	active_world.update_terrain_view(true)
	active_world.update_zones(active_world.player_coordinates())
	active_world.player.crouch_toggle = settings.control_options.crouch_mode == "toggle"
	active_world.player.run_mode = settings.control_options.run_mode
	active_world.player.fly_stop_on_ground = settings.control_options.get("fly_mode", "ground") == "ground"

# 0.0.7 : section Monde (en partie seulement) : mode de jeu du monde ouvert, Survie à gauche, Créatif à droite.
# Enregistré aussitôt avec le monde (worlds.json et monde.json) ; pour l'instant, ne change rien d'autre.
var game_mode_buttons: Dictionary = {}

func _build_world_section(parent: Node) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sep(box, 10)
	parent.add_child(box)
	settings_sections.world = box
	var row := HBoxContainer.new()
	_sep(row, 10)
	box.add_child(row)
	var label := _text_label()
	label.text = "Mode de jeu"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var group := ButtonGroup.new()
	for game_mode in [Catalog.GAME_SURVIVAL, Catalog.GAME_CREATIVE]:
		var button := _button(Catalog.GAME_MODES[game_mode], row, func(): set_world_game_mode(game_mode))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = group
		_min_size(button, Vector2(52, 0))
		game_mode_buttons[game_mode] = button
	# 0.0.8.1 (#205, demande de l'utilisateur) : objets à la mort (Survie), propre à ce monde.
	var death_row := HBoxContainer.new()
	_sep(death_row, 10)
	box.add_child(death_row)
	var death_label := _text_label()
	death_label.text = "Objets à la mort"
	death_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	death_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	death_row.add_child(death_label)
	var death_group := ButtonGroup.new()
	for choice in Catalog.DEATH_ITEMS:
		var button := _button(Catalog.DEATH_ITEMS[choice], death_row, func(): set_world_death_items(choice))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = death_group
		_min_size(button, Vector2(52, 0))
		death_items_buttons[choice] = button
	# 0.0.8.43 (demandes de l'utilisateur) : le jour et la nuit de ce monde (Catalog.TIME_OPTIONS).
	for key in Catalog.TIME_OPTIONS:
		var spec: Dictionary = Catalog.TIME_OPTIONS[key]
		var time_row := HBoxContainer.new()
		_sep(time_row, 10)
		box.add_child(time_row)
		var time_label := _text_label()
		time_label.text = spec.label
		time_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		time_row.add_child(time_label)
		var time_group := ButtonGroup.new()
		time_buttons[key] = {}
		for choice in spec.options:
			var button := _button(spec.options[choice], time_row, func(): set_world_time_option(key, choice))
			button.theme_type_variation = "OrbTab"
			button.toggle_mode = true
			button.button_group = time_group
			_min_size(button, Vector2(52, 0))
			time_buttons[key][choice] = button
	_explanation(box, ["", "Propre à ce monde.", "Propre à ce monde, enregistré avec lui. Jour et nuit : la durée d'une journée et la pleine lune (0.0.8.43). Objets à la mort (Survie) : ils tombent sur place, à récupérer (ils restent au sol), ou on les garde. Rattraper le temps (0.0.9.2) : au retour dans un endroit quitté, les animaux ont continué leur vie (Oui) ou sont retrouvés tels quels (Non). Difficulté (0.0.9.12) : Céleste et Paix, personne ne vous attaque (Céleste : aucun dégât, un coup sur un céleste devient une caresse, ils vous font toujours confiance ; Paix : dégâts ×0,5) ; Facile, Moyen, Difficile : dégâts reçus ×0,5, ×1, ×1,5, 2, 3 ou 4 animaux qui mordent en même temps, éclair de Nekoshi céleste 50, 70 ou fatal."])
	box.get_child(-1).theme_type_variation = "OrbNote"

var death_items_buttons: Dictionary = {}
var time_buttons: Dictionary = {}

func _refresh_world_section() -> void:
	var item: Dictionary = catalog.find_world(current_world_id)
	var current: String = item.get("game_mode", Catalog.GAME_CREATIVE)
	for game_mode in game_mode_buttons:
		game_mode_buttons[game_mode].set_pressed_no_signal(game_mode == current)
	var death: String = item.get("death_items", Catalog.DEATH_DROP)
	for key in time_buttons:
		var chosen: String = item.get(key, Catalog.TIME_OPTIONS[key].default)
		for choice in time_buttons[key]:
			time_buttons[key][choice].set_pressed_no_signal(choice == chosen)
	for choice in death_items_buttons:
		death_items_buttons[choice].set_pressed_no_signal(choice == death)

func set_world_time_option(key: String, choice: String) -> void:
	if current_world_id.is_empty():
		return
	if catalog.set_time_option(current_world_id, key, choice):
		settings_message.text = "%s : %s." % [Catalog.TIME_OPTIONS[key].label, Catalog.TIME_OPTIONS[key].options[choice].to_lower()]
		if is_instance_valid(active_world):
			var item: Dictionary = catalog.find_world(current_world_id)
			active_world.set_world_time_options(item.get("day_cycle", "cycle"), int(item.get("day_length", "24")), int(item.get("moon_cycle", "28")))
			active_world.set_world_catch_up(item.get("catch_up", "yes") == "yes")
			active_world.set_world_difficulty(str(item.get("difficulty", "moyen")))
	else:
		settings_message.text = catalog.last_error
	_refresh_world_section()

func set_world_death_items(choice: String) -> void:
	if current_world_id.is_empty():
		return
	if catalog.set_death_items(current_world_id, choice):
		settings_message.text = "Objets à la mort : %s." % Catalog.DEATH_ITEMS[choice].to_lower()
		if is_instance_valid(active_world):
			active_world.death_items = choice
	else:
		settings_message.text = catalog.last_error
	_refresh_world_section()

func set_world_game_mode(game_mode: String) -> void:
	if current_world_id.is_empty():
		return
	if catalog.set_game_mode(current_world_id, game_mode):
		settings_message.text = "Mode de jeu : %s." % Catalog.GAME_MODES[game_mode]
		# 0.0.7.2 : l'inventaire du mode choisi, tout de suite. 0.0.8.25 : le même inventaire, rangé selon ce mode.
		if is_instance_valid(active_world):
			active_world.set_game_mode(game_mode, true)
	else:
		settings_message.text = catalog.last_error
	_refresh_world_section()

func open_pause_settings() -> void:
	if page != "pause" or not is_instance_valid(active_world):
		return
	show_page("settings")

# Retour de Paramètres : vers la pause en partie, sinon vers l'accueil.
func leave_settings() -> void:
	# 0.1.1.2 (#285) : un sujet d'Aide et info ouvert : d'abord ses cases.
	if settings_section == "help" and not help_topic.is_empty():
		var topic := help_topic
		open_help_topic("")
		help_buttons[topic].grab_focus()
		return
	var from_home := help_alone
	show_page("pause" if is_instance_valid(active_world) else "home")
	if from_home:
		information_button.grab_focus()

# 0.1.1.3 (#423) : bouton « Aide et info » de l'accueil : les cases seules, sans les autres réglages ; Retour revient à l'accueil.
func open_help() -> void:
	show_page("settings")
	_show_help_alone(true)
	show_settings_section("help")
	help_cards.get_child(0).grab_focus()

func _show_help_alone(on: bool) -> void:
	help_alone = on
	settings_nav.visible = not on
	settings_fold_row.visible = not on
	pages.settings.get_child(0).text = SETTINGS_SECTIONS.help if on else "Paramètres"

# 0.1.1.2 (#285) : Aide et info : la page d'un sujet (HELP_TOPICS), ou les cases (« »).
func open_help_topic(topic: String) -> void:
	help_topic = topic
	help_cards.visible = topic.is_empty()
	for key in help_pages:
		help_pages[key].visible = key == topic
	menu_scroll.scroll_vertical = 0
	_queue_fit()

func show_settings_section(section: String) -> void:
	# Changer de section ne change rien : chaque réglage est déjà enregistré (0.0.3.8).
	settings_section = section
	for key in settings_sections:
		settings_sections[key].visible = key == section
		settings_tabs[key].set_pressed_no_signal(key == section)
	open_help_topic("")

# Enregistrement automatique (0.0.3.8) : chaque changement est validé, enregistré et appliqué
# aussitôt, sans bouton Appliquer. Valeur invalide : message, rien n'est enregistré.
# Les champs ne sont pas réécrits ici, pour ne pas gêner la saisie en cours.
func _autosave() -> bool:
	var texts := {}
	for key in setting_fields:
		texts[key] = setting_fields[key].text
	texts.merge(choice_values, true)
	texts.quality_chosen = quality_chosen
	if not settings.apply_texts(texts):
		settings_message.text = settings.last_error
		return false
	# 0.0.8.101 : en partie, attributs ramenés dans la plage du mode du monde (le champ en cours de saisie n'est pas réécrit :
	# Entrée montre la valeur gardée), puis enregistrés avec le monde.
	if is_instance_valid(active_world) and settings.world_attributes_active:
		settings.clamp_world_attributes(active_world.developer_mode)
		_store_world_attributes()
	_show_quality()
	apply_appearance()
	_apply_to_game()
	if layout_pending():
		layout_apply_button.disabled = false
		settings_message.text = "Enregistré. Taille des menus appliquée en quittant Paramètres ou avec « Appliquer la taille des menus »."
	else:
		settings_message.text = "Enregistré."
	return true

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
	quality_chosen = key == "quality"
	_autosave()
	quality_chosen = false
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

# Entrée dans un champ : enregistre, applique tout (taille des menus comprise) et affiche
# les valeurs telles qu'enregistrées.
func apply_user_settings() -> void:
	if _autosave():
		apply_layout()
		_fill_settings()
		settings_message.text = "Enregistré."
