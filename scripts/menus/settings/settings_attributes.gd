extends "res://scripts/menus/settings/settings_character.gd"
# Paramètres → Attributs : vitesses, saut, portées… propres à chaque monde. Un sous-menu par catégorie (0.1.2.1, #424).

# 0.1.4 (#129), 0.1.4.1 (#528, choix de l'utilisateur) : la distance de modification, à part en Survie et en Créatif, réglable dans tous les mondes. La phrase
# de chacune dit laquelle sert dans le monde ouvert.
const REACH_SURVIVAL := "Distance en Survie"
const REACH_CREATIVE := "Distance en Créatif"
const REACH_NOTES := {
	"base": "Jusqu'où tu casses, creuses, poses et ramasses.",
	"used": "Jusqu'où tu casses, creuses, poses et ramasses : ce monde utilise celle-ci.",
	"waiting": "Elle servira si ce monde change de mode de jeu.",
}
# La phrase de chaque mode de jeu.
var reach_notes := {}

# Un sous-menu par catégorie, dans cet ordre.
const ATTRIBUTE_CATEGORIES := {
	"Saut": {"keys": ["jump_height", "jump_speed", "fall_gravity"], "help": ["", "Hauteur, vitesse de montée et retombée du saut.", "Hauteur : sommet visé (1 m = 1 bloc).
Vitesse : départ plus vif ou plus doux ; hauteur conservée.
Gravité de descente : retombée plus ou moins rapide."]},
	"Blocs": {"keys": ["break_reach_survival", "place_reach_survival", "break_reach", "place_reach", "place_ms", "break_ms"], "groups": {REACH_SURVIVAL: ["break_reach_survival", "place_reach_survival"], REACH_CREATIVE: ["break_reach", "place_reach"], "Rythme": ["place_ms", "break_ms"]}, "help": ["", "Distance et rythme de la casse et de la pose.", "Temps entre deux actions au maintien du clic, et distance maximale pour casser et pour poser (1 bloc = 1 m), une pour chaque mode de jeu.
Première action immédiate ; un délai plus court accélère la répétition."]},
	"Marche": {"keys": ["walk_forward", "walk_side", "walk_back"], "help": ["", "Vitesse au sol par direction.", "Vitesse au sol dans chaque direction (1 bloc = 1 m)."]},
	"Courir": {"keys": ["run_forward", "run_side", "run_back"], "help": ["", "Vitesse quand on court.", "En courant (touche de Contrôles maintenue, Ctrl par défaut) : vitesse au sol dans chaque direction (1 bloc = 1 m). Se baisser l'emporte sur courir."]},
	"Se baisser": {"keys": ["crouch_forward", "crouch_side", "crouch_back", "crouch_gravity"], "help": ["", "Vitesses et chute quand on se baisse.", "En se baissant (touche de Contrôles) : vitesse dans chaque direction, et gravité de chute, plus forte pour tomber plus vite."]},
	"Voler": {"keys": ["fly_forward", "fly_side", "fly_back", "fly_run_forward", "fly_run_side", "fly_run_back", "fly_up", "fly_down"], "groups": {"Normal": ["fly_forward", "fly_side", "fly_back"], "Rapide": ["fly_run_forward", "fly_run_side", "fly_run_back"], "Monter et descendre": ["fly_up", "fly_down"]}, "help": ["", "Vitesses en vol, et en volant vite.", "En vol (touche de Contrôles, Espace deux fois par défaut) : vitesse dans chaque direction, en volant vite (touche Courir, Ctrl par défaut (Maj sur le Web), avec son mode), et pour monter (touche Sauter) ou descendre (touche Se baisser). Pas de gravité en vol."]},
	"Changer de vitesse": {"keys": ["speed_up_rate", "speed_down_rate"], "help": ["", "↑ ↓ + touche : les barres de Marche, Courir, Se baisser, Voler et Blocs bougent ; ⌫ : par défaut.", "↑ ou ↓ maintenue avec A (ou seule) : toutes les barres de déplacement (marche, course, baissé, vol) ; avec W : Marche et Se baisser ; avec Ctrl : Courir et voler vite ; avec clic gauche ou droit : les intervalles de casse ou de pose (mode développeur seulement). Les barres bougent en direct et restent comme ça. Chacune s'arrête au bord du rouge dans un monde par défaut, au bout en mode développeur. ⌫ + la même touche : ces barres par défaut ; ⌫ deux fois : toutes. Rapidités : % de la valeur par défaut gagnés ou perdus par seconde."]},
	"Vue": {"keys": ["eye_height"], "help": ["", "Hauteur de la vue, en blocs.", "Hauteur des yeux au-dessus des pieds, en blocs : 1 = vue à un bloc du sol, 2 = à deux blocs. Deux décimales possibles (ex. 1,9 ou 2,15)."]},
	# 0.1.4.1 (#528)
	"Entités": {"keys": ["animal_touch", "animal_come", "animal_attack"], "help": ["", "Distances avec les animaux, dans ce monde.", "Distances avec les animaux, dans ce monde.
100 % : la distance normale de chaque espèce."]},
}
const ATTRIBUTE_IMAGES := {"Saut": "reglage_saut", "Blocs": "reglage_blocs", "Marche": "reglage_marche", "Courir": "reglage_courir", "Se baisser": "reglage_baisser",
	"Voler": "reglage_voler", "Changer de vitesse": "reglage_vitesses", "Vue": "reglage_vue", "Entités": "reglage_entites"}
# Sous chaque réglage des animaux : ce qu'il change, avec une image.
const ENTITY_NOTES := {
	"animal_touch": ["frapper", "Frapper, caresser, nourrir : jusqu'à cette distance."],
	"animal_come": ["balle_fibres", "Quand tu tiens leur nourriture, une balle ou une pelote."],
	"animal_attack": ["res://assets/ui/animaux/rat_demon.png", "D'où les animaux hostiles te voient. En Paix, aucun n'attaque."],
}

func _build_attributes_section(parent: Node) -> void:
	# En pause dans un monde par défaut (0.0.3.9) : au-dessus des barres, une proposition de passer le monde en mode
	# développeur, avec avertissement (mention « utilisé » irréversible, 0.0.4.10).
	attributes_gate = VBoxContainer.new()
	_sep(attributes_gate, 10)
	parent.add_child(attributes_gate)
	attributes_gate_text = _text_label()
	attributes_gate_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	attributes_gate.add_child(attributes_gate_text)
	attributes_gate_button = _button("Passer ce monde en mode développeur…", attributes_gate, request_game_developer_mode)
	attributes_gate_confirm = _button("Confirmer : mode développeur", attributes_gate, confirm_game_developer_mode)
	attributes_gate_cancel = _button("Annuler", attributes_gate, func(): _show_attributes_gate(false))
	# 0.0.4.10 : monde en mode développeur, en partie : bouton pour repasser en mode par défaut.
	attributes_default_button = _button("Repasser ce monde en mode par défaut", parent, return_game_default_mode)
	attributes_default_button.visible = false
	var all_row := HBoxContainer.new()
	all_row.alignment = BoxContainer.ALIGNMENT_END
	parent.add_child(all_row)
	settings_reset_all_button = _button("↻ Tout réinitialiser", all_row, reset_all_settings)
	settings_reset_all_button.tooltip_text = "Rétablir les défauts de tous les attributs"
	for category in ATTRIBUTE_CATEGORIES:
		_add_setting_category(_settings_page("attributes", category, ATTRIBUTE_IMAGES[category]), category, ATTRIBUTE_CATEGORIES[category])
	# Au-dessus des deux barres de chaque mode : vue sans descendre.
	reach_notes = {Catalog.GAME_SURVIVAL: _setting_note("break_reach_survival", REACH_NOTES.base, "reglage_survie"), Catalog.GAME_CREATIVE: _setting_note("break_reach", REACH_NOTES.base, "reglage_blocs")}
	for mode: String in reach_notes:
		reach_notes[mode].get_parent().move_child(reach_notes[mode], 0)
	for key: String in ENTITY_NOTES:
		_setting_note(key, ENTITY_NOTES[key][1], ENTITY_NOTES[key][0])
	# 0.0.8.101 : chaque monde a ses attributs.
	_explanation(parent, ["", "Propres au monde ouvert.", "En partie : propres à ce monde (rouge : mode développeur seulement). Hors partie : repris par les anciens mondes en mode développeur. Champ vide : défaut."])
	parent.get_child(-1).theme_type_variation = "OrbNote"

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

# Barres et champs des attributs selon le mode du monde ouvert (grisés : pas réglables en mode par défaut).
func _refresh_attribute_limits() -> void:
	var developer := _attribute_developer()
	for key in UserSettings.ATTRIBUTE_KEYS:
		if not setting_sliders.has(key):
			continue
		var free: bool = key in UserSettings.FREE_KEYS
		var locked: bool = not developer and not key in UserSettings.NORMAL_KEYS and not free
		setting_sliders[key].editable = not locked
		setting_fields[key].editable = not locked
		if setting_resets.has(key):
			setting_resets[key].disabled = locked
		setting_sliders[key].set_meta("no_red", free or is_instance_valid(active_world) and active_world.developer_mode)
		_redraw_attribute_track(setting_sliders[key])
	for mode: String in reach_notes:
		reach_notes[mode].get_child(-1).text = REACH_NOTES[("used" if active_world.game_mode == mode else "waiting") if is_instance_valid(active_world) else "base"]

func _game_mode_changed() -> void:
	_apply_to_game()
	_show_attributes_gate(false)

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

# free : les points aussi dans le rouge, même en mode par défaut.
func _set_attribute_bars(bars: Dictionary, values: Dictionary, developer: bool, free := developer) -> void:
	for key in bars:
		var value := UserSettings.clamp_attribute(key, float(values.get(key, UserSettings.default_of(key))), free)
		bars[key].set_value_no_signal(value)
		bars[key].get_parent().get_child(-1).text = "%s %s" % [UserSettings.field_text(key, value), UserSettings.SPECS[key].unit]
		# 0.1.3.4 : en mode développeur, plus de rouge, comme en partie (#384).
		bars[key].set_meta("no_red", developer)
		_redraw_attribute_track(bars[key])

# Valeurs des barres qui ne sont pas au défaut.
static func _bar_attributes(bars: Dictionary) -> Dictionary:
	var result := {}
	for key in bars:
		if not is_equal_approx(float(bars[key].value), UserSettings.default_of(key)):
			result[key] = float(bars[key].value)
	return result

# Attributs verrouillés : en pause, dans un monde en mode par défaut.
func _attributes_locked() -> bool:
	return is_instance_valid(active_world) and not active_world.developer_mode

# 0.0.8.101 : en mode par défaut, les barres restent visibles (un peu réglables, jamais dans le rouge), avec au-dessus la
# proposition de passer en mode développeur pour tout régler.
func _show_attributes_gate(confirming: bool) -> void:
	var locked := _attributes_locked()
	attributes_gate.visible = locked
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
		attributes_gate_text.text = "Mode par défaut : marcher, courir, se baisser et la hauteur des yeux se règlent un peu (jamais dans le rouge) ; les distances (Blocs, Entités), librement.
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

func reset_all_settings() -> void:
	# Bouton de l'écran Attributs : seuls les attributs reprennent leur défaut.
	for key in UserSettings.ATTRIBUTE_KEYS:
		_set_default(key)
	settings_message.text = "Tous les attributs par défaut."
	_autosave()
