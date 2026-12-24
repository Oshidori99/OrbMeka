extends "res://scripts/menus/settings/settings_attributes.gd"
# Paramètres → Aide et info : une case en image par sujet (HELP_TOPICS, app_base.gd), sans sous-menus dans la colonne ; aussi
# ouverte seule depuis l'accueil.

# Définie dans app_keyboard.gd.
func _build_keyboard_topic(_topic: String, _parent: Node) -> void:
	pass

# 0.1.1.2 (#285) : dernier onglet de Paramètres, « Aide et info » : une case en image par sujet (HELP_TOPICS).
func _build_help_section(box: Node) -> void:
	help_cards = HFlowContainer.new()
	help_cards.add_theme_constant_override("h_separation", 12)
	help_cards.add_theme_constant_override("v_separation", 12)
	box.add_child(help_cards)
	for topic in HELP_TOPICS:
		var card := _button(HELP_TOPICS[topic].name, help_cards, open_help_topic.bind(topic))
		card.icon = MenuImages.texture(HELP_TOPICS[topic].image)
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_min_size(card, Vector2(150, 150))
		help_buttons[topic] = card
		if topic == "keyboard_play":
			keyboard_test_button = card
			continue
		var page_box := VBoxContainer.new()
		page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page_box.visible = false
		box.add_child(page_box)
		help_pages[topic] = page_box
		_build_help_topic(topic, page_box)

func _build_help_topic(topic: String, parent: Node) -> void:
	match topic:
		"game_info":
			_build_game_info(parent)
		"licences":
			_build_licences(parent)
		_:
			_build_keyboard_topic(topic, parent)

# 0.0.5.17 : ce que disait la page « Informations » de l'accueil ; parties repliables Génération du monde et Mises à jour.
# 0.1.1.3 (#423) : une case d'Aide et info, sous le nom « Informations du jeu ».
func _build_game_info(parent: Node) -> void:
	# 0.0.5.5 : en herbe, avec une plage de sable ; 0.0.5.14 : petites collines selon la graine.
	var sizes := [WorldBasics.base_side(), WorldBasics.base_side(), WorldBasics.MAX_BUILD_HEIGHT, WorldBasics.sand_area()]
	_explanation(parent, [
		"Base %d × %d, hauteur maximale %d. Constructions sauvegardées." % [sizes[0], sizes[1], sizes[2]],
		"Base plate en herbe : %d × %d blocs.
Hauteur maximale : %d blocs ; plage de sable d'environ %d m².
Graine aléatoire si vide. Constructions sauvegardées." % sizes,
		"Base plate en herbe : largeur %d × longueur %d blocs (%s), sol à Y 0
Construction : hauteur maximale %d blocs au-dessus du sol plat (sommet à Y %d), %s.
Relief selon la graine : collines jusqu'à 3 m, bosses, crêtes et trous rares, déserts ; plat autour de l'apparition ; une plage de sable d'environ %d m², à une dizaine de mètres de l'apparition.
%s

Graine choisie à la création, ou aléatoire si le champ est vide.
Nom, graine, mode, constructions et position sauvegardés (dossier du monde).
Seules les différences avec le terrain de la graine sont enregistrées.
F1 : revenir à la liste des mondes depuis la partie." % [sizes[0], sizes[1], WorldBasics.base_range_text(), sizes[2], sizes[2], WorldBasics.build_range_text(), sizes[3], WorldBasics.COORDINATES_NOTE],
	])
	generation_info = parent.get_child(-1)
	_explanation(parent, "Génération du monde")
	parent.get_child(-1).theme_type_variation = "OrbSection"
	var home_generation_title: Node = parent.get_child(-1)
	var home_generation_body := _fold_body(parent)
	home_generation_text = _text_label()
	home_generation_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_generation_text.text = "Un nouveau monde utilise la génération standard ci-dessous (ou ses réglages de « Monde personnalisé… »), enregistrée avec lui.\n" + Generation.describe(Generation.defaults())
	home_generation_body.add_child(home_generation_text)
	_make_foldable(home_generation_title, home_generation_body, "information:generation")
	# 0.0.6 : dernières mises à jour du jeu, de la génération et des menus (version_news.gd).
	_explanation(parent, "Mises à jour")
	parent.get_child(-1).theme_type_variation = "OrbSection"
	var news_title: Node = parent.get_child(-1)
	var news_body := _fold_body(parent)
	var news_text := _text_label()
	news_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	news_text.text = VersionNews.text(str(ProjectSettings.get_setting("application/config/version")))
	news_body.add_child(news_text)
	_make_foldable(news_title, news_body, "information:news")

# 0.0.4.17 : mentions obligatoires (Godot, licence MIT, composants, polices) et origine des sons, sur Windows comme dans un
# navigateur.
func _build_licences(parent: Node) -> void:
	licences_text = _text_label()
	licences_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	licences_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_font_size(licences_text, 15)
	licences_text.text = Licences.summary()
	parent.add_child(licences_text)

# 0.1.1.3 (#423) : bouton « Aide et info » de l'accueil : les cases seules, sans les autres réglages ; Retour revient à l'accueil.
func open_help() -> void:
	show_page("settings")
	_show_help_alone(true)
	show_settings_section("help")
	help_cards.get_child(0).grab_focus()

func _show_help_alone(on: bool) -> void:
	help_alone = on
	settings_nav.visible = not on
	pages.settings.get_child(0).text = SETTINGS_SECTIONS.help if on else "Paramètres"
	_refresh_close_button()

# 0.1.1.2 (#285) : Aide et info : la page d'un sujet (HELP_TOPICS), ou les cases (« »).
func open_help_topic(topic: String) -> void:
	help_topic = topic
	help_cards.visible = topic.is_empty()
	for key in help_pages:
		help_pages[key].visible = key == topic
	# Un long texte se lit aussi avec les flèches du clavier.
	settings_scroll.focus_mode = Control.FOCUS_NONE if topic.is_empty() else Control.FOCUS_ALL
	_refresh_close_button()
	_scroll_settings_top()
