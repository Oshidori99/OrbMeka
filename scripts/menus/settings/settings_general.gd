extends "res://scripts/menus/settings/settings_world.gd"
# Paramètres → Paramètres généraux : communs à tous les mondes. Un sous-menu par catégorie (0.1.2.1, #424).

const SOUND_EFFECTS := "Sous l'eau et en grotte"
const GENERAL_PAGES := {
	"Son": ["reglage_son", {
		"Son": {"keys": ["master_volume", "music_volume", "ambience_volume", "effects_volume", "animals_volume", "character_volume", "menu_volume"], "help": ["", "Haut-parleur : couper ou remettre.", "Haut-parleur : couper un type de son, puis le remettre à son volume. Un exemple s'entend quand on lâche une barre. Général : tous les sons. Ambiance : nature, eau, feu, grottes. Actions : pas, terrain creusé ou posé, coups, fabrication. Personnages : voix (synthèse vocale de l'ordinateur, rien n'est enregistré) ou cri quand on les choisit. Menus : boutons, inventaire et carnet."]},
		SOUND_EFFECTS: {"keys": ["water_muffle", "cave_echo"], "help": ["", "", "Sous l'eau, les sons du jeu sont étouffés ; dans une grotte, ils résonnent."]},
	}],
	"Textes": ["reglage_textes", {
		"Textes": {"keys": ["text_detail"], "help": ["", "Détail des explications.", "Quantité de détails dans les explications : − l'essentiel, + tout."]},
	}],
	# 0.0.8.1 (#205) : choix proposé à la création d'un monde ; chaque monde garde le sien (Paramètres → Monde).
	"Survie": ["reglage_survie", {
		"Survie": {"keys": ["death_items"], "help": ["", "Objets à la mort, pour les nouveaux mondes.", "En Survie, quand la vie tombe à 0 : les objets portés tombent sur place (à récupérer, ils restent au sol) ou on les garde. Ce choix est proposé à la création d'un monde ; chaque monde garde ensuite le sien, modifiable dans Paramètres → Monde en partie."]},
	}],
	"Mondes": ["reglage_mondes", {
		"Mondes": {"keys": ["hide_old_worlds", "world_shelves", "auto_secure_old"], "help": ["", "Liste des mondes : anciens mondes, dossiers sécurisés.", "Ancien monde : son terrain ou ses animaux sont d'une version plus ancienne que ceux du jeu. Cacher : ils n'apparaissent plus dans « Par défaut », sauf ceux que vous y ramenez. Dossiers sécurisés : trois listes dans Mes mondes (Par défaut, Sécurisés, Versions sécurisées) et des sous-dossiers ; les mondes mis en sécurité sont rangés à part, hors de portée des anciennes versions du jeu. Ranger : avec les dossiers, les anciens mondes vont tout seuls dans « Versions sécurisées », sauf ceux ramenés dans « Par défaut » (exceptions)."]},
	}],
}

func _build_general_section(parent: Node) -> void:
	_build_category_pages("general", GENERAL_PAGES)
	for type: String in SOUND_EXAMPLES:
		_build_sound_button(type)
		# Bouger la barre d'un son coupé le remet.
		setting_sliders[type + "_volume"].drag_started.connect(func():
			if settings.values[type + "_on"] == "off":
				_choose(type + "_on", "on"))
		setting_sliders[type + "_volume"].drag_ended.connect(func(_changed: bool): play_sound_example(type))
	_build_sound_output()
	# Dans un navigateur : pas d'effets (game_sounds.gd), donc pas d'interrupteurs ; reset → titre → boîte → encadré.
	category_resets[SOUND_EFFECTS].get_parent().get_parent().get_parent().visible = GameSounds.has_effects()
	_common_note(parent)

# --- 0.1.2.2 (#290) : couper ou remettre un type de son, et l'entendre en réglant sa barre ---
# Type → son d'exemple et son bus ; les autres ont leur propre exemple (play_sound_example).
const SOUND_EXAMPLES := {"master": ["assembler", "Master"], "music": [], "ambience": ["oiseau_chant", "Ambiance"],
	"effects": ["coup_hache", "Effets"], "animals": ["ecureuil_content", "Animaux"], "character": [], "menu": []}
const MUSIC_EXAMPLE_SECONDS := 2.5
const SOUND_CUT := Color(0.86, 0.22, 0.2)
var sound_buttons: Dictionary = {}

# Le haut-parleur, juste avant la barre : un interrupteur comme les autres (<type>_on), barré quand le son est coupé.
func _build_sound_button(type: String) -> void:
	var key := type + "_on"
	var slider: HSlider = setting_sliders[type + "_volume"]
	var button := _button("", slider.get_parent(), _choose_sound.bind(type))
	button.theme_type_variation = "OrbTab"
	button.toggle_mode = true
	button.icon = MenuImages.texture("reglage_son")
	button.add_theme_constant_override("icon_max_width", 24)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.draw.connect(func():
		if not button.button_pressed:
			var middle := button.size / 2.0
			button.draw_line(middle + Vector2(-11.0, 11.0), middle + Vector2(11.0, -11.0), SOUND_CUT, 3.0, true))
	slider.get_parent().move_child(button, slider.get_index())
	sound_buttons[type] = button
	choice_switches[key] = button
	choice_buttons[key] = {}
	# Le ↻ de la ligne remet aussi le son (_set_default).
	setting_resets[key] = setting_resets[type + "_volume"]

func _choose_sound(type: String) -> void:
	_choose(type + "_on", "on" if sound_buttons[type].button_pressed else "off")

func _set_choice(key: String, option: String) -> void:
	super(key, option)
	var type := key.trim_suffix("_on")
	if key.ends_with("_on") and sound_buttons.has(type):
		var on := option == "on"
		sound_buttons[type].tooltip_text = "%s : %s" % [UserSettings.CHOICES[key].label, "couper" if on else "remettre"]
		setting_sliders[type + "_volume"].modulate.a = 1.0 if on else 0.45

func _set_default(key: String) -> void:
	super(key)
	if key.ends_with("_volume"):
		super(key.trim_suffix("_volume") + "_on")

# --- 0.1.2.2 (demande de l'utilisateur) : l'appareil qui joue le son, en haut de la page ---
var sound_output_list: OptionButton

func _build_sound_output() -> void:
	var first: Control = setting_sliders.master_volume.get_parent()
	var box := first.get_parent()
	var row := HBoxContainer.new()
	_sep(row, 10)
	var label := _text_label()
	label.text = "Appareil"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	sound_output_list = OptionButton.new()
	sound_output_list.tooltip_text = "Où le jeu joue le son : casque, haut-parleurs, écran…"
	sound_output_list.clip_text = true
	sound_output_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_output_list.size_flags_stretch_ratio = 2.0
	_min_size(sound_output_list, Vector2(0, 46))
	_sounds().attach(sound_output_list)
	row.add_child(sound_output_list)
	box.add_child(row)
	box.move_child(row, first.get_index())
	_row_line(box)
	box.move_child(box.get_child(-1), first.get_index())
	row.visible = not OS.has_feature("web")
	# Un casque branché pendant le jeu : la liste est relue en l'ouvrant.
	sound_output_list.visibility_changed.connect(func():
		if sound_output_list.is_visible_in_tree():
			_fill_sound_outputs(AudioServer.get_output_device_list()))
	sound_output_list.button_down.connect(func(): _fill_sound_outputs(AudioServer.get_output_device_list()))
	sound_output_list.item_selected.connect(func(index: int): choose_sound_output(str(sound_output_list.get_item_metadata(index))))

func _fill_sound_outputs(devices: PackedStringArray) -> void:
	sound_output_list.clear()
	_add_sound_output("Celui de l'ordinateur", "")
	for device in devices:
		if device != COMPUTER_OUTPUT:
			_add_sound_output(device, device)
	if not settings.sound_output.is_empty() and not settings.sound_output in devices:
		_add_sound_output("%s (débranché)" % settings.sound_output, settings.sound_output)

func _add_sound_output(text: String, device: String) -> void:
	sound_output_list.add_item(text)
	var index := sound_output_list.item_count - 1
	sound_output_list.set_item_metadata(index, device)
	if device == settings.sound_output:
		sound_output_list.select(index)

func choose_sound_output(device: String) -> void:
	settings.set_sound_output(device)
	_apply_sound_output()
	play_sound_example("master")

# Le ↻ de la page rend aussi le son à l'appareil de l'ordinateur.
func reset_category(category: String) -> void:
	super(category)
	if category == "Son" and not settings.sound_output.is_empty():
		settings.set_sound_output("")
		_apply_sound_output()
		_fill_sound_outputs(AudioServer.get_output_device_list())

# Un son du type réglé, une fois, quand on lâche sa barre ; rien s'il est coupé ou à 0.
func play_sound_example(type: String) -> void:
	if settings.heard_volume(type) <= 0.0 or settings.heard_volume("master") <= 0.0:
		return
	match type:
		"menu":
			_sounds().play("click")
		"character":
			var id: String = settings.values.character
			_voices().speak(id, CharacterPreview.CHARACTERS.get(id, {}).get("age", "adulte"))
		"music":
			# Une musique joue déjà : on l'entend changer, pas de deuxième par-dessus.
			if GameMusic.of(self).playing.is_empty():
				_sounds().play_example(load(GameMusic.FOLDER + "accueil.ogg"), "Musique", MUSIC_EXAMPLE_SECONDS)
		_:
			# La dernière variante : pour l'oiseau, un chant court.
			_sounds().play_example(GameSounds.variants(SOUND_EXAMPLES[type][0])[-1], SOUND_EXAMPLES[type][1])

# Sous les réglages communs à tous les mondes (Paramètres généraux, Vidéo).
func _common_note(parent: Node) -> void:
	_explanation(parent, ["", "Commun à tous les mondes.", "Commun à tous les mondes. Champ vide : défaut."])
	parent.get_child(-1).theme_type_variation = "OrbNote"
