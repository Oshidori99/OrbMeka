extends "res://scripts/menus/app_folders.gd"
# Menus du jeu : construction des pages, accueil, mondes, partie, pause, touches du clavier.
# Constantes et variables : app_base.gd.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiTheme.use_web_fonts()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_window().min_size = MIN_WINDOW_SIZE
	if catalog == null:
		catalog = WorldShelves.open()
	real_folders = catalog.get("places") is Dictionary
	_watch_web_page()
	if settings == null:
		UserSettings.copy_old_files("user://", "user://".path_join(UserSettings.FOLDER))
		settings = UserSettings.new()
	for key in LAYOUT_KEYS:
		layout_values[key] = settings.values[key]
	# Touches choisies dans Paramètres → Contrôles, pour tout le jeu.
	_apply_controls()
	showcase = MenuShowcase.new()
	showcase.name = "MenuShowcase"
	add_child(showcase)
	_build_interface()
	_build_leaving()
	_sweep_saves.call_deferred()
	get_viewport().size_changed.connect(fit_menus_to_window)
	get_viewport().size_changed.connect(_home_window_resized)
	fit_menus_to_window()
	show_page("home")
	# Le premier affichage n'est pas une action : le petit monde se construit tout de suite.
	_last_action = -QUIET_MS
	# 0.0.8.14 : qualité Performance proposée une fois si le jeu est trop lent sur ce PC (quality_hint.gd).
	quality_hint = preload("res://scripts/menus/quality_hint.gd").new()
	quality_hint.app = self
	add_child(quality_hint)
	# 0.1.2.2 (#426) : essai des images par seconde sans limite (Paramètres → Vidéo → Images par seconde).
	fps_trial = preload("res://scripts/menus/fps_trial.gd").new()
	fps_trial.app = self
	add_child(fps_trial)
	_watch_held()
	UserSettings.Look.watch(follow_windows)
	# 0.0.8.14 : mesures du rendu depuis la console de Chrome (window.orbmeka), version Web seulement.
	if OS.has_feature("web"):
		var diagnostic: Node = preload("res://scripts/diagnostic/web_diagnostic.gd").new()
		diagnostic.name = "DiagnosticWeb"
		diagnostic.app = self
		add_child(diagnostic)

var quality_hint: CanvasLayer

# 0.1.3.10 (#484) : des réglages, des touches ou des pinceaux qu'un autre programme tenait (un antivirus) : relus toutes les 2 s, puis appliqués partout. Rien ne
# tourne quand tout est lu.
const HELD_AGAIN := 2.0
var _held_timer: Timer

func _watch_held() -> void:
	if settings.load_notice != UserSettings.WAITING and not (is_instance_valid(active_world) and active_world.player.gestures.unread):
		return
	if _held_timer == null:
		_held_timer = Timer.new()
		_held_timer.one_shot = true
		_held_timer.timeout.connect(_reread_held)
		add_child(_held_timer)
	_held_timer.start(HELD_AGAIN)

func _reread_held() -> void:
	# Un seul essai par fichier : aucune image d'attente en jeu.
	var patience: int = UserSettings.Files.patience
	UserSettings.Files.patience = 0
	var before: int = settings.unread.size()
	# Une touche en train d'être choisie : elle les relit elle-même.
	var back: bool = capturing_action.is_empty() and settings.load_notice == UserSettings.WAITING and (settings.catch_up() or settings.unread.size() < before)
	if is_instance_valid(active_world):
		active_world.player.gestures.catch_up()
	UserSettings.Files.patience = patience
	if back:
		_apply_controls()
		apply_layout()
		_store_world_attributes()
		_fill_settings()
		_refresh_controls()
		_refresh_keyboard_page()
	_watch_held()

# Les attributs de départ ne s'enregistrent pas avec un monde qui attend ceux du joueur.
func _store_world_attributes() -> void:
	if not settings.attributes_awaited:
		super()

# #485 : Windows vient de passer de sombre à clair, ou l'inverse. En jeu et pendant un chargement, rien : la prochaine page ouverte prend le thème
# (_apply_appearance_if_changed). Sinon, tout de suite, avec les couleurs posées une à une dans la page ouverte.
func follow_windows() -> void:
	if settings.values.theme_mode != UserSettings.Look.AUTO or not menu_root.visible or page == "loading":
		return
	_apply_appearance_if_changed()
	_refresh_keyboard_page()
	_refresh_check(check != null and check.running())
	if desk_offer != null:
		desk_offer.bar.theme = desk_offer.bars()
	if page == "worlds":
		refresh_world_list(_selected_entry())
	elif page == "copies":
		show_copies()
	elif page == "commands":
		var seen := [commands_panel.folder, commands_panel.showing_all]
		_drop_commands()
		_build_commands()
		commands_panel.open_folder(seen[0], seen[1])
	elif page == "settings" and help_topic == "versions":
		_fill_versions(help_pages.versions)

func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	menu_root = Control.new()
	layer.add_child(menu_root)
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.theme = _build_theme()
	# Voile derrière le panneau : léger sur le fond 3D de l'accueil, sombre et flou en pause.
	backdrop = ColorRect.new()
	backdrop.material = ShaderMaterial.new()
	backdrop.material.shader = BackdropShader
	menu_root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Fond opaque pendant le chargement d'un monde (0.0.7.24).
	launcher_screen = ColorRect.new()
	launcher_screen.color = UiTheme.LAUNCHER_SCREEN
	launcher_screen.visible = false
	menu_root.add_child(launcher_screen)
	launcher_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	menu_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	menu_panel = panel
	center.add_child(panel)
	var stack := VBoxContainer.new()
	# Défilement de tout le panneau si son contenu dépasse la hauteur de la fenêtre
	# (grand texte, petite fenêtre) : le panneau ne sort jamais de l'écran.
	menu_scroll = ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.follow_focus = true
	var frame := VBoxContainer.new()
	_sep(frame, 12)
	panel.add_child(frame)
	_build_menu_head(frame)
	frame.add_child(menu_scroll)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(stack)
	_build_desk_button()
	menu_stack = stack
	stack.minimum_size_changed.connect(_queue_fit)
	var home := _page(stack, "OrbMeka™")
	pages.home = _page_root(home)
	var version := _text_label()
	version.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0.0.3.21"))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.theme_type_variation = "OrbNote"
	home.add_child(version)
	home_version = version
	news_label = _text_label()
	news_label.text = MenuShowcase.NEWS_TEXT
	news_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	news_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home.add_child(news_label)
	_build_home_news(home)
	play_button = _button("Jouer", home, func(): show_page("worlds"))
	settings_button = _button("Paramètres", home, func(): show_page("settings"))
	# 0.1.1.3 (#423, demande de l'utilisateur) : à la place d'« Informations » : les mêmes cases que dans Paramètres.
	information_button = _button("Aide et info", home, open_help)
	history_button = _button("Historique des versions", home, open_history)
	# 0.0.4 : launcher puis Quitter, tout en bas (pas de Quitter dans un navigateur).
	# 0.1.3.1 (#251) : le launcher n'est plus une page du jeu : il a son propre écran (scripts/launcher/).
	_build_launcher_button(home)
	quit_button = _button("Quitter le jeu", home, quit_game)
	quit_button.visible = not OS.has_feature("web")
	var history_page := _page(stack, "Historique des versions")
	pages.history = _page_root(history_page)
	history_scroll = ScrollContainer.new()
	history_scroll.custom_minimum_size = Vector2(0, 350)
	menu_reserved_heights[history_scroll] = 300.0
	history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	history_scroll.focus_mode = Control.FOCUS_ALL
	history_page.add_child(history_scroll)
	history_box = VBoxContainer.new()
	history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sep(history_box, 24)
	history_scroll.add_child(history_box)
	history_text = _history_label()
	history_back_button = _button("Retour", history_page, func(): show_page("home"))
	_build_settings_page(stack)
	var list_page := _page(stack, "Mes mondes")
	pages.worlds = _page_root(list_page)
	_sep(list_page, 10)
	# 0.0.6 : les trois listes (Paramètres généraux → Mondes → Dossiers sécurisés), en onglets tout en haut.
	list_tabs_row = HBoxContainer.new()
	_sep(list_tabs_row, 8)
	list_page.add_child(list_tabs_row)
	var list_group := ButtonGroup.new()
	for list in WorldShelves.LISTS:
		var tab := _button(WorldShelves.ICONS[list] + " " + WorldShelves.NAMES[list], list_tabs_row, func(): show_world_list(list))
		tab.theme_type_variation = "OrbTab"
		tab.toggle_mode = true
		tab.button_group = list_group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.tooltip_text = WorldShelves.help(list)
		list_tabs[list] = tab
	list_help = _text_label()
	list_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list_page.add_child(list_help)
	world_list = ItemList.new()
	world_list.custom_minimum_size = Vector2(0, 144)
	menu_reserved_heights[world_list] = 445.0
	_font_size(world_list, 21)
	list_page.add_child(world_list)
	world_list.item_selected.connect(func(_index: int): _update_world_actions())
	world_list.item_activated.connect(func(_index: int): open_selected_world())
	# 0.0.6 : « ! » jaune à droite des mondes créés avec une ancienne génération.
	world_list.draw.connect(_draw_old_world_marks)
	world_list.resized.connect(fit_world_names)
	# 0.1.3.2 (#440) : le monde choisi : ses versions, sa dernière ouverture, ses copies.
	world_line = _text_label()
	world_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	world_line.theme_type_variation = "OrbNote"
	list_page.add_child(world_line)
	# Sous la liste : message à gauche, + à droite pour créer un sous-dossier (un seul niveau).
	var message_row := HBoxContainer.new()
	_sep(message_row, 8)
	list_page.add_child(message_row)
	list_message = _text_label()
	list_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_row.add_child(list_message)
	if real_folders:
		_build_old_worlds_button(message_row)
	new_folder_button = _icon_button("", "Créer un sous-dossier", message_row, request_new_folder)
	_set_picture(new_folder_button, "pinceau_dossier_plus", "Créer un sous-dossier")
	new_folder_button.add_theme_constant_override("icon_max_width", 24)
	new_folder_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	worlds_folder_button = _icon_button("📂", "Ouvrir le dossier de ces mondes sur l'ordinateur", message_row, open_worlds_folder)
	worlds_folder_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	worlds_folder_button.visible = not OS.has_feature("web")
	# Une seule rangée : Ouvrir en toutes lettres, les autres actions en icônes (nom au survol).
	var actions_row := HBoxContainer.new()
	_sep(actions_row, 8)
	list_page.add_child(actions_row)
	open_button = _button("▶ Ouvrir", actions_row, open_selected_world)
	open_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_world_button = _icon_button("➕", "Créer un monde", actions_row, func(): show_page("create"))
	rename_button = _icon_button("✏️", "Renommer", actions_row, request_rename)
	duplicate_button = _icon_button("📋", "Dupliquer (même graine)", actions_row, duplicate_selected_world)
	copy_button = _icon_button("💾", "Faire une copie de sécurité", actions_row, copy_selected_world)
	copies_button = _icon_button("🗂️", "Copies de ce monde", actions_row, open_copies)
	world_settings_button = _icon_button("⚙️", "Paramètres du monde", actions_row, open_world_settings)
	move_button = _icon_button("📦", "Déplacer (autre liste ou sous-dossier)", actions_row, request_move)
	delete_button = _icon_button("🗑️", "Supprimer", actions_row, request_delete)
	_button("Retour", list_page, leave_worlds)
	if real_folders:
		_build_folder_row(list_page)
	var form := _page(stack, "Créer un monde")
	pages.create = _page_root(form)
	# Son titre est dans l'en-tête, avec la flèche.
	pages.create.get_child(0).visible = false
	_sep(form, 10)
	var name_label := _text_label()
	name_label.text = "Nom du monde"
	form.add_child(name_label)
	_explanation(form, ["", "", "Un nom de 1 à %d caractères suffit.
Nom, graine, mode, constructions et position sauvegardés." % Catalog.MAX_NAME_LENGTH])
	name_field = LineEdit.new()
	name_field.placeholder_text = "Mon monde"
	name_field.max_length = Catalog.MAX_NAME_LENGTH
	_min_size(name_field, Vector2(0, 46))
	_font_size(name_field, 22)
	form.add_child(name_field)
	name_field.text_submitted.connect(func(_text: String): create_named_world())
	var seed_label := _text_label()
	seed_label.text = "Graine de génération (facultatif)"
	form.add_child(seed_label)
	seed_field = LineEdit.new()
	seed_field.placeholder_text = "Vide : aléatoire · Entier de 0 à 4294967295"
	seed_field.max_length = 32
	_min_size(seed_field, Vector2(0, 46))
	_font_size(seed_field, 18)
	form.add_child(seed_field)
	seed_field.text_submitted.connect(func(_text: String): create_named_world())
	world_options_title = _text_label()
	world_options_title.text = "Options du monde"
	world_options_title.theme_type_variation = "OrbSection"
	form.add_child(world_options_title)
	# 0.0.7.29 : mode de jeu (Survie par défaut, puis Créatif), modifiable ensuite dans les réglages du monde.
	var game_row := HBoxContainer.new()
	_sep(game_row, 10)
	form.add_child(game_row)
	var game_group := ButtonGroup.new()
	for game_mode in [Catalog.GAME_SURVIVAL, Catalog.GAME_CREATIVE]:
		var game_button := _button(Catalog.GAME_MODES[game_mode], game_row, func(): set_create_game_mode(game_mode))
		game_button.theme_type_variation = "OrbTab"
		game_button.toggle_mode = true
		game_button.button_group = game_group
		game_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		create_game_buttons[game_mode] = game_button
	create_game_buttons[Catalog.GAME_CREATIVE].tooltip_text = CREATIVE_NOTE
	# 0.0.8.1 (#205) : objets à la mort (Survie) : le défaut de Paramètres → Survie, modifiable ensuite dans le monde.
	var death_row := HBoxContainer.new()
	_sep(death_row, 10)
	form.add_child(death_row)
	var death_label := _text_label()
	death_label.text = "Objets à la mort"
	death_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	death_row.add_child(death_label)
	var death_group := ButtonGroup.new()
	for choice in Catalog.DEATH_ITEMS:
		var death_button := _button(Catalog.DEATH_ITEMS[choice], death_row, func(): set_create_death_items(choice))
		death_button.theme_type_variation = "OrbTab"
		death_button.toggle_mode = true
		death_button.button_group = death_group
		create_death_buttons[choice] = death_button
	# 0.0.9.2 (#159) : rattraper le temps (Oui par défaut), modifiable ensuite dans les réglages du monde.
	var catch_row := HBoxContainer.new()
	_sep(catch_row, 10)
	form.add_child(catch_row)
	var catch_label := _text_label()
	catch_label.text = Catalog.TIME_OPTIONS.catch_up.label
	catch_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catch_label.tooltip_text = "Au retour dans un endroit quitté : les animaux ont continué leur vie (Oui) ou sont retrouvés tels quels (Non)."
	catch_label.mouse_filter = Control.MOUSE_FILTER_PASS
	catch_row.add_child(catch_label)
	var catch_group := ButtonGroup.new()
	for choice in Catalog.TIME_OPTIONS.catch_up.options:
		var catch_button := _button(Catalog.TIME_OPTIONS.catch_up.options[choice], catch_row, func(): set_create_catch_up(choice))
		catch_button.theme_type_variation = "OrbTab"
		catch_button.toggle_mode = true
		catch_button.button_group = catch_group
		_min_size(catch_button, Vector2(52, 0))
		create_catch_up_buttons[choice] = catch_button
	# 0.0.9.12 (#333) : difficulté (Moyen par défaut), modifiable ensuite dans les réglages du monde.
	var level_row := HBoxContainer.new()
	_sep(level_row, 6)
	form.add_child(level_row)
	var level_label := _text_label()
	level_label.text = Catalog.TIME_OPTIONS.difficulty.label
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label.tooltip_text = DIFFICULTY_TIP
	level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	level_row.add_child(level_label)
	var level_group := ButtonGroup.new()
	for choice in Catalog.TIME_OPTIONS.difficulty.options:
		var level_button := _button(Catalog.TIME_OPTIONS.difficulty.options[choice], level_row, func(): set_create_difficulty(choice))
		level_button.theme_type_variation = "OrbTab"
		level_button.toggle_mode = true
		level_button.button_group = level_group
		level_button.tooltip_text = DIFFICULTY_TIPS.get(choice, "")
		create_difficulty_buttons[choice] = level_button
	# Deux boutons exclusifs : Par défaut à gauche, Mode développeur à droite.
	var mode_row := HBoxContainer.new()
	_sep(mode_row, 10)
	form.add_child(mode_row)
	var mode_group := ButtonGroup.new()
	create_default_button = _button(Catalog.MODE_NAMES[Catalog.MODE_DEFAULT], mode_row, func(): set_create_mode(Catalog.MODE_DEFAULT))
	create_developer_button = _button(Catalog.MODE_NAMES[Catalog.MODE_DEVELOPER], mode_row, func(): set_create_mode(Catalog.MODE_DEVELOPER))
	for button in [create_default_button, create_developer_button]:
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = mode_group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 0.1.3.4 (demande de l'utilisateur) : créer sans avoir à descendre ; les attributs et le monde personnalisé dessous, repliés.
	form_error = _text_label()
	form_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(form_error)
	create_button = _button("➕ Créer", form, create_named_world)
	create_more_button = _button("", form, toggle_create_more)
	create_more = VBoxContainer.new()
	_sep(create_more, 10)
	form.add_child(create_more)
	create_mode_note = _text_label()
	create_mode_note.theme_type_variation = "OrbNote"
	create_mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	create_more.add_child(create_mode_note)
	# 0.0.8.101 : attributs du nouveau monde (au centre, le défaut ; le rouge seulement en mode développeur).
	_build_attribute_bars(create_more, create_attribute_bars, func(): return create_mode == Catalog.MODE_DEVELOPER, func(key: String, value: float):
		create_attribute_wish[key] = value
		_show_create_note())
	custom_world_button = _button("Monde personnalisé…", create_more, open_custom_world)
	custom_status = _text_label()
	custom_status.theme_type_variation = "OrbNote"
	custom_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	create_more.add_child(custom_status)
	_build_custom_world(stack)
	_build_keyboard_test(stack)
	var world_settings_page := _page(stack, "Paramètres du monde")
	pages.world_settings = _page_root(world_settings_page)
	world_settings_text = _text_label()
	world_settings_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	world_settings_page.add_child(world_settings_text)
	# 0.0.8.101 : attributs du monde, enregistrés à chaque changement.
	_build_attribute_bars(world_settings_page, world_attribute_bars, func(): return catalog.find_world(pending_world_id).get("mode", Catalog.MODE_DEFAULT) == Catalog.MODE_DEVELOPER, save_world_bar_attributes)
	world_developer_button = _button("Passer en mode développeur…", world_settings_page, request_developer_mode)
	world_default_button = _button("Repasser en mode par défaut", world_settings_page, return_world_default_mode)
	world_settings_back_button = _button("Retour", world_settings_page, cancel_world_action)
	var developer_page := _page(stack, "Passer en mode développeur ?")
	pages.developer_confirm = _page_root(developer_page)
	developer_confirm_message = _text_label()
	developer_confirm_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	developer_page.add_child(developer_confirm_message)
	developer_confirm_button = _button("Confirmer : mode développeur", developer_page, confirm_developer_mode)
	developer_cancel_button = _button("Annuler", developer_page, open_world_settings_for_pending)
	var move_page := _page(stack, "Déplacer le monde")
	pages.move = _page_root(move_page)
	move_message = _text_label()
	move_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	move_page.add_child(move_message)
	move_choices = VBoxContainer.new()
	_sep(move_choices, 8)
	move_page.add_child(move_choices)
	move_cancel_button = _button("Annuler", move_page, cancel_world_action)
	var folder_page := _page(stack, "Nouveau sous-dossier")
	pages.new_folder = _page_root(folder_page)
	new_folder_message = _text_label()
	new_folder_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	folder_page.add_child(new_folder_message)
	folder_name_field = LineEdit.new()
	folder_name_field.max_length = WorldShelves.MAX_FOLDER_NAME
	_min_size(folder_name_field, Vector2(0, 46))
	folder_page.add_child(folder_name_field)
	folder_name_field.text_submitted.connect(func(_text: String): confirm_new_folder())
	_button("Créer le dossier", folder_page, confirm_new_folder)
	_button("Annuler", folder_page, func(): show_page("worlds"))
	# 0.0.7.23 : écran de chargement d'un monde : la graine préparée par étapes, une barre et l'étape en cours.
	var loading_page := _page(stack, "Chargement du monde")
	pages.loading = _page_root(loading_page)
	loading_text = _text_label()
	loading_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_page.add_child(loading_text)
	loading_bar = ProgressBar.new()
	loading_bar.min_value = 0.0
	loading_bar.max_value = 100.0
	loading_bar.show_percentage = true
	_min_size(loading_bar, Vector2(320, 28))
	loading_page.add_child(loading_bar)
	var old_world_page := _page(stack, "Monde d'une ancienne version")
	pages.old_world_confirm = _page_root(old_world_page)
	old_world_message = _text_label()
	old_world_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	old_world_page.add_child(old_world_message)
	# 0.1.3.6 (demande de l'utilisateur) : une copie de sécurité proposée d'abord ; pas refaite si le monde n'a pas changé depuis la dernière.
	_button("Ouvrir en faisant une sauvegarde", old_world_page, _open_old_world_copied)
	old_world_bare_button = _button("Ouvrir sans faire de sauvegarde", old_world_page, func(): open_world_loading(pending_old_world))
	old_world_cancel_button = _button("Annuler", old_world_page, func(): show_page("worlds"))
	_build_copies(stack)
	if real_folders:
		_build_folder_pages(stack)
	var rename_page := _page(stack, "Renommer le monde")
	pages.rename = _page_root(rename_page)
	_explanation(rename_page, ["", "Seul le nom change.", "Seul le nom change (1 à %d caractères).
La graine et le terrain initial sont conservés." % Catalog.MAX_NAME_LENGTH])
	rename_field = LineEdit.new()
	rename_field.max_length = Catalog.MAX_NAME_LENGTH
	_min_size(rename_field, Vector2(0, 46))
	rename_page.add_child(rename_field)
	rename_field.text_submitted.connect(func(_text: String): confirm_rename())
	rename_error = _text_label()
	rename_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rename_page.add_child(rename_error)
	_button("✏️ Renommer", rename_page, confirm_rename)
	_button("Annuler", rename_page, cancel_world_action)
	var delete_page := _page(stack, "Supprimer ce monde ?")
	pages.delete = _page_root(delete_page)
	delete_message = _text_label()
	delete_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	delete_page.add_child(delete_message)
	delete_keep_button = _button("🗑️ Supprimer le monde, garder ses copies", delete_page, func() -> void: confirm_delete(true))
	delete_confirm_button = _button("🗑️ Confirmer la suppression", delete_page, confirm_delete)
	cancel_delete_button = _button("Annuler", delete_page, cancel_world_action)
	var pause_page := _page(stack, "Pause")
	pages.pause = _page_root(pause_page)
	pause_version = _text_label()
	pause_version.text = version.text
	pause_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_version.theme_type_variation = "OrbNote"
	pause_page.add_child(pause_version)
	resume_button = _button("Reprendre", pause_page, resume_game)
	# 0.0.3.9 : Paramètres aussi en pause, juste sous Reprendre (sans Attributs dans un monde par défaut).
	pause_settings_button = _button("Paramètres", pause_page, open_pause_settings)
	# 0.0.8.16 (#208, demande de l'utilisateur) : le Carnet de route aussi depuis le menu Échap.
	notebook_button = _button("Carnet de route (C)", pause_page, open_notebook_from_pause)
	info_button = _button("Informations du monde", pause_page, open_world_info)
	# 0.0.8.1 (#188) : en Créatif seulement, revenir au point de départ (aussi : touche H par défaut).
	home_button = _button("Revenir au point de départ", pause_page, go_home_from_pause)
	# 0.1.4 (#196) : sauvegarder, quitter (pause_saves.gd), à la place de « Retour aux mondes » (F1 le fait toujours). Ce bouton-ci : le monde de test seulement.
	pause_saves = PauseSaves.new()
	pause_saves.app = self
	add_child(pause_saves)
	pause_saves.build(pause_page)
	pause_leave_button = _button("Retour à l'accueil", pause_page, return_to_worlds)
	# 0.1.1.2 (#415, demande de l'utilisateur) : le jeu continue derrière le menu, ou vraie pause.
	_add_choice_row(pause_page, "pause_continues")
	setting_resets.pause_continues.visible = false
	pause_continues_note = _text_label()
	pause_continues_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_continues_note.theme_type_variation = "OrbNote"
	pause_page.add_child(pause_continues_note)
	_refresh_pause_choice()
	pause_saves.build_page(stack)
	# 0.0.5.11 : plus de page Comment jouer (demande de l'utilisateur) : pause, Paramètres, Informations.
	var info_page := _page(stack, "Informations du monde")
	pages.world_info = _page_root(info_page)
	# 0.0.5.17 : texte défilant, avec une partie repliable « Génération du monde » (réglages de ce monde).
	var info_scroll := ScrollContainer.new()
	info_scroll.custom_minimum_size = Vector2(0, 350)
	menu_reserved_heights[info_scroll] = 300.0
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_page.add_child(info_scroll)
	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.add_child(info_box)
	info_text = _text_label()
	info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_child(info_text)
	_explanation(info_box, "Génération du monde")
	info_box.get_child(-1).theme_type_variation = "OrbSection"
	var generation_title: Node = info_box.get_child(-1)
	var generation_body := _fold_body(info_box)
	world_generation_text = _text_label()
	world_generation_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	world_generation_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	generation_body.add_child(world_generation_text)
	_make_foldable(generation_title, generation_body, "world_info:generation")
	info_back_button = _button("Retour à la pause", info_page, func(): show_page("pause"))
	# Rappels des raccourcis en jeu, en haut à droite : simple texte, sans bouton.
	shortcut_hints = Label.new()
	shortcut_hints.name = "ShortcutHints"
	shortcut_hints.text = "F1 : Retour aux mondes
F3 : Informations du monde
F2 : Changer de vue"
	layer.add_child(shortcut_hints)
	shortcut_hints.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	shortcut_hints.offset_left = -280
	shortcut_hints.offset_right = -18
	shortcut_hints.offset_top = 18
	_font_size(shortcut_hints, 15)
	shortcut_hints.add_theme_color_override("font_shadow_color", Color.BLACK)
	shortcut_hints.add_theme_constant_override("shadow_outline_size", 3)
	shortcut_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortcut_hints.visible = false
	# 0.0.7.34 (signalé par l'utilisateur : sur le Web, une personne ne pouvait appuyer sur aucune touche) : en jeu, les
	# touches ne répondent que souris capturée ; dans le navigateur, elle ne l'est qu'après un clic dans le jeu. On le dit.
	click_hint = Label.new()
	click_hint.name = "ClickHint"
	click_hint.text = "Cliquez dans le jeu pour jouer (souris et touches)"
	layer.add_child(click_hint)
	click_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	click_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	click_hint.grow_vertical = Control.GROW_DIRECTION_BOTH
	click_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	click_hint.offset_top = 40
	_font_size(click_hint, 20)
	click_hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	click_hint.add_theme_constant_override("shadow_outline_size", 5)
	click_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	click_hint.visible = false
	# 0.0.9.20 (#327, D1) : une seule fois (elle était faite deux fois de suite, environ 0,15 s chacune).
	apply_appearance()

func _update_backdrop() -> void:
	# En pause : monde visible derrière, assombri et flouté. À l'accueil : fond 3D à peine voilé.
	var paused_world := is_instance_valid(active_world)
	# 0.0.7.23 : sans flou (accueil), voile posé par transparence (même image, sans recopier l'écran à chaque image).
	# 0.1.1.2 (#415) : monde en direct derrière le menu : un voile, sans flou (il coûtait 24 ms par image sur le Web).
	var live := paused_world and live_backdrop
	var wanted: Shader = (FrozenShader if frozen_texture != null else BackdropShader) if paused_world and not live else VeilShader
	if backdrop.material.shader != wanted:
		backdrop.material.shader = wanted
	backdrop.material.set_shader_parameter("blur", 2.5 if paused_world else 0.0)
	if frozen_texture != null:
		backdrop.material.set_shader_parameter("frozen", frozen_texture)
	backdrop.material.set_shader_parameter("tint", Color(0.07, 0.04, 0.13, (0.3 if live else 0.5) if paused_world else 0.12))
	# 0.0.7.24 : pendant le chargement d'un monde : fond uni, le monde se prépare derrière.
	launcher_screen.visible = page == "loading"

func show_page(next_page: String) -> void:
	# OrbMeka Bureau 0.3 (#451) : un monde ouvert par un raccourci est quitté : le jeu revient dans l'instance d'où il venait.
	if passing or (next_page in ["home", "worlds"] and leaves_visit()):
		return
	# 0.1.3.1 (#251) : Paramètres ou Mondes ouverts depuis le launcher : on y revient.
	if next_page == "home" and _back_to_launcher():
		return
	var previous_page := page
	if next_page != page:
		note_action()
	# En entrant dans Paramètres : titres d'Informations du jeu réduits ou développés comme la dernière fois.
	if next_page == "settings" and page != "settings":
		characters_reading = true
		apply_fold_open()
	# 0.1.2.2 (#420) : Paramètres quittés : une saisie refusée restée dans un champ ne compte plus.
	if page == "settings" and next_page != "settings":
		_note_shown()
	# En quittant Paramètres, la taille des menus réglée s'applique.
	if page == "settings" and next_page != "settings" and layout_pending():
		apply_layout()
	page = next_page
	if is_instance_valid(active_world):
		active_world.saves_wait = page == PauseSaves.PAGE
	# 0.1.2.3 (#199) : le panneau de commandes a sa propre fenêtre, à la place de celle des menus.
	menu_panel.visible = page != "commands"
	if page != "commands":
		_drop_commands()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_root.visible = true
	menu_head.visible = page == "create"
	fit_menus_to_window()
	_update_backdrop()
	shortcut_hints.visible = false
	_apply_appearance_if_changed()
	for key in pages:
		pages[key].visible = key == page
	_show_desk_button()
	_fit_height()
	menu_scroll.scroll_vertical = 0
	if page == "worlds":
		refresh_world_list(line_to_show())
		if world_list.item_count > 0:
			world_list.grab_focus()
		else:
			# Open is disabled on an empty list; focus the next actionable button.
			new_world_button.grab_focus()
	elif page == "history":
		history_back_button.grab_focus()
	elif page == "settings":
		_fill_settings()
		_show_attributes_gate(false)
		# 0.0.7 : l'onglet Monde n'existe qu'en partie ; hors partie, Paramètres généraux s'ouvre en premier.
		var in_world := is_instance_valid(active_world)
		settings_tabs.world.visible = in_world
		settings_tabs.commands.visible = in_world
		if in_world:
			_refresh_world_section()
		# 0.1.1.3 : « Tester le clavier et monde de test » quitterait la partie : seulement depuis l'accueil.
		keyboard_test_button.visible = not in_world
		_show_help_alone(false)
		show_settings_section("world" if in_world else "general", false)
		settings_tabs[settings_section].grab_focus()
	elif page == "create":
		if previous_page != "custom_world":
			name_field.clear()
			seed_field.clear()
			custom_generation = {}
			# 0.0.8.102 : les barres partent des Paramètres de base (ramenés au bord du blanc en mode par défaut).
			create_attribute_wish = base_attributes()
			create_free = false
			set_create_mode(Catalog.MODE_DEFAULT)
			set_create_game_mode(Catalog.GAME_SURVIVAL)
			set_create_death_items(settings.values.get("death_items", Catalog.DEATH_DROP))
			set_create_catch_up(Catalog.TIME_OPTIONS.catch_up.default)
			set_create_difficulty(Catalog.TIME_OPTIONS.difficulty.default)
		name_field.placeholder_text = catalog.next_auto_name() + " (nom automatique)"
		_say_form_error("")
		# Revenu du monde personnalisé : la partie dépliée, d'où il s'ouvre.
		show_create_more(previous_page == "custom_world")
		if real_folders:
			show_create_place()
		custom_status.text = "Génération standard" if custom_generation.is_empty() else "Génération personnalisée enregistrée pour ce monde"
		create_button.disabled = not catalog.load_error.is_empty()
		if previous_page == "custom_world":
			custom_world_button.grab_focus()
		else:
			name_field.grab_focus()
	elif page == "custom_world":
		custom_sliders[Generation.specs_for(Generation.VERSION)[0].key].grab_focus()
	elif page == "world_settings":
		world_settings_back_button.grab_focus()
	elif page == "developer_confirm":
		developer_cancel_button.grab_focus()
	elif page == "old_world_confirm":
		old_world_cancel_button.grab_focus()
	elif page == "copies":
		copies_back.grab_focus()
	elif page == "copies_question":
		question_cancel.grab_focus()
	elif page == "move":
		move_cancel_button.grab_focus()
	elif page == "new_folder":
		folder_name_field.grab_focus()
	elif page == "arrange":
		focus_arrange()
	elif page == "folder_properties":
		folder_back.grab_focus()
	elif page == "rename":
		rename_field.grab_focus()
	elif page == "pause":
		home_button.visible = is_instance_valid(active_world) and active_world.game_mode == Catalog.GAME_CREATIVE
		if is_instance_valid(active_world):
			pause_saves.opened()
		resume_button.grab_focus()
	elif page == "world_info":
		info_back_button.grab_focus()
	elif page == "delete":
		cancel_delete_button.grab_focus()
	elif page == "commands":
		commands_panel.focus_first()
	else:
		play_button.grab_focus()
		_arrive_home(previous_page == "home")

func refresh_world_list(preferred_id: String = "") -> void:
	if real_folders:
		_show_old_worlds_button()
		refresh_folders(preferred_id)
		return
	var shelf: RefCounted = _shelves()
	var on := shelves_on()
	if not on:
		world_list_name = "default"
		world_subfolder = ""
	catalog = shelf.catalogs[world_list_name]
	shelf.forget_versions()
	var notes: Array = []
	if on and settings.values.get("auto_secure_old", "off") == "on":
		var moved: int = shelf.auto_secure()
		if moved > 0:
			notes.append("%d ancien(s) monde(s) rangé(s) dans « Versions sécurisées »." % moved)
	world_list.clear()
	world_marks = []
	world_names = []
	special_places = {}
	if on and not world_subfolder.is_empty():
		_add_list_entry("↩ %s : revenir à « %s »" % [world_subfolder, WorldShelves.NAMES[world_list_name]], UP_ENTRY)
	elif on:
		for folder in shelf.folders[world_list_name]:
			_add_list_entry("📁 %s (%d)" % [folder, shelf.worlds_in(world_list_name, folder).size()], FOLDER_ENTRY + folder)
	var hidden := 0
	for item in shelf.shown_in(world_list_name) if on else catalog.worlds:
		# 0.1.3.2 (#440) : un monde de « Par défaut » plus récent que ce jeu se montre dans « Versions sécurisées », à la racine.
		if on and (shelf.folder_of(item.id) if shelf.list_of(item.id) == world_list_name else "") != world_subfolder:
			continue
		# 0.0.9.44 (#396) : un ancien monde ramené ici par le joueur (exception) reste visible.
		if world_list_name == "default" and settings.values.get("hide_old_worlds", "off") == "on" and is_old_world(item) and not (on and item.id in shelf.exceptions):
			hidden += 1
			continue
		_add_list_entry(item.name, item.id)
		add_mark(shelf.version_of(item.id), "", shelf.made_with(item.id))
	if world_subfolder.is_empty():
		_add_special_worlds(shelf, on)
	var newer: int = catalog.worlds.size() - shelf.shown_in("default").size() if on and world_list_name == "default" else 0
	if newer > 0:
		notes.append("%d monde(s) venu(s) d'une version plus récente : dans « Versions sécurisées »." % newer)
	if hidden > 0:
		notes.append("%d ancien(s) monde(s) caché(s) (Paramètres généraux → Mondes)." % hidden)
	var secured: int = shelf.catalogs.secure.worlds.size() + shelf.catalogs.versions.worlds.size()
	if not on and secured > 0:
		notes.append("%d monde(s) en sécurité, visibles avec Paramètres généraux → Mondes → Dossiers sécurisés." % secured)
	list_tabs_row.visible = on
	list_help.visible = on
	new_folder_button.visible = on and world_subfolder.is_empty()
	for list in list_tabs:
		list_tabs[list].set_pressed_no_signal(list == world_list_name)
		list_tabs[list].text = "%s %s (%d)" % [WorldShelves.ICONS[list], WorldShelves.NAMES[list], shelf.shown_in(list).size() + (shelf.future_worlds().size() if list == "versions" else 0)]
	list_help.text = WorldShelves.help(world_list_name) + ("" if world_subfolder.is_empty() else "\nSous-dossier : " + world_subfolder)
	open_button.disabled = true
	if not catalog.load_error.is_empty():
		list_message.text = catalog.load_error
	elif world_list.item_count == 0:
		list_message.text = catalog.load_notice if not catalog.load_notice.is_empty() else "Aucun monde. Créez votre premier monde."
	else:
		list_message.text = "Choisissez un monde à ouvrir." if catalog.load_notice.is_empty() else catalog.load_notice
		world_list.select(0)
		open_button.disabled = false
		for index in range(world_list.item_count):
			if world_list.get_item_metadata(index) == preferred_id:
				world_list.select(index)
	if not catalog.repair_note.is_empty():
		list_message.text += "\n" + catalog.repair_note
	for note in notes:
		list_message.text += "\n" + note
	while world_marks.size() < world_list.item_count:
		world_marks.append({})
	sorter().take(preferred_id)
	fit_world_names()
	_update_world_actions()

func _add_list_entry(text: String, entry: String) -> void:
	# Une ligne sans version (dossier, retour) avant celle-ci : sa place reste vide.
	while world_marks.size() < world_list.item_count:
		world_marks.append({})
	world_list.add_item(text)
	world_names.append(text)
	world_list.set_item_metadata(world_list.item_count - 1, entry)

# 0.1.3.2 (#440) : en gris, à la fin : les mondes au terrain d'une version plus récente (jamais ouverts), et les mondes supprimés
# dont les copies sont gardées.
func _add_special_worlds(shelf: RefCounted, on: bool) -> void:
	var dim: Color = version_color("unknown")
	if not on or world_list_name == "versions":
		for future: Dictionary in shelf.future_worlds():
			if on or future.list == "default":
				var name := str(future.item.get("folder", future.item.id))
				var folder: String = shelf.catalogs[future.list].worlds_root.path_join(name)
				_add_list_entry(future.item.name, FUTURE_ENTRY + future.item.id)
				special_places[FUTURE_ENTRY + future.item.id] = {"list": future.list, "id": future.item.id, "folder": folder, "folder_name": name, "name": future.item.name, "future": true}
				var stats := Copies.WorldMetadata.read_stats(folder)
				var version: String = Copies.WorldMetadata.world_version(stats)
				world_marks.append({"text": versions_text(version, str(stats.get("version_creation", "")), "newer") if not version.is_empty() else "▲ plus récent", "state": "newer"})
				world_list.set_item_custom_fg_color(world_list.item_count - 1, dim)
	for removed: Dictionary in shelf.removed_in(world_list_name):
		_add_list_entry(removed.name, REMOVED_ENTRY + removed.folder)
		special_places[REMOVED_ENTRY + removed.folder] = {"list": world_list_name, "id": "", "folder": shelf.catalogs[world_list_name].worlds_root.path_join(removed.folder), "folder_name": removed.folder, "name": removed.name}
		add_mark("", "supprimé, " + copies_text(removed.count))
		world_list.set_item_custom_fg_color(world_list.item_count - 1, dim)

func _selected_entry() -> String:
	var selection := world_list.get_selected_items()
	return "" if selection.is_empty() else str(world_list.get_item_metadata(selection[0]))

# Identifiant du monde choisi ("" pour un sous-dossier ou le retour).
func _selected_world_id() -> String:
	var entry := _selected_entry()
	return "" if [FOLDER_ENTRY, UP_ENTRY, REMOVED_ENTRY, FUTURE_ENTRY, BLOCKED_ENTRY, SHORTCUT_ENTRY].any(func(start: String) -> bool: return entry.begins_with(start)) else entry

func _update_world_actions() -> void:
	if real_folders:
		_update_folder_actions()
		return
	var entry := _selected_entry()
	var folder := entry.trim_prefix(FOLDER_ENTRY) if entry.begins_with(FOLDER_ENTRY) else ""
	# 0.1.3.2 (#440) : le monde choisi est peut-être rangé dans une autre liste que celle affichée (plus récent que ce jeu).
	var id := _selected_world_id()
	var shelf := _shelves()
	catalog = shelf.catalogs[world_list_name if id.is_empty() else shelf.list_of(id)]
	var available: bool = not id.is_empty() and catalog.load_error.is_empty()
	var place := selected_place()
	world_line.text = world_line_text(place)
	world_line.visible = not place.is_empty()
	copy_button.disabled = place.is_empty() or place.id.is_empty()
	copies_button.disabled = place.is_empty()
	var newer: bool = available and shelf.is_newer(id)
	var gone := entry.begins_with(REMOVED_ENTRY)
	open_button.disabled = not available and folder.is_empty() and entry != UP_ENTRY and not gone
	open_button.text = "📂 Ouvrir le dossier" if not folder.is_empty() else ("↩ Revenir" if entry == UP_ENTRY else ("🗂️ Voir ses copies" if gone else "▶ Ouvrir"))
	# Un monde plus récent que ce jeu : le regarder, le copier, l'ouvrir après l'avertissement ; rien d'autre ne le change.
	rename_button.disabled = not available or newer
	# Un sous-dossier vide se supprime avec la corbeille ; jamais un dossier qui contient des mondes.
	delete_button.disabled = not available and not gone and (folder.is_empty() or not _shelves().worlds_in(world_list_name, folder).is_empty())
	duplicate_button.disabled = not available or newer
	world_settings_button.disabled = not available or newer
	move_button.visible = shelves_on()
	move_button.disabled = not available or newer
	show_update_action(id if available else "")

func _shelves() -> RefCounted:
	if shelves == null or not catalog in shelves.catalogs.values():
		shelves = WorldShelves.of(catalog)
		world_list_name = "default"
		world_subfolder = ""
	return shelves

func shelves_on() -> bool:
	return settings.values.get("world_shelves", "off") == "on"

func show_world_list(list: String) -> void:
	world_list_name = list
	world_subfolder = ""
	refresh_world_list()

func request_new_folder() -> void:
	if real_folders:
		ask_new_folder()
		return
	folder_name_field.text = ""
	new_folder_message.text = "Nouveau sous-dossier dans « %s » (1 à %d caractères ; pas de dossier dans un sous-dossier)." % [WorldShelves.NAMES[world_list_name], WorldShelves.MAX_FOLDER_NAME]
	show_page("new_folder")

func confirm_new_folder() -> void:
	if real_folders:
		make_new_folder()
		return
	if not _shelves().create_folder(world_list_name, folder_name_field.text):
		new_folder_message.text = shelves.last_error
		return
	show_page("worlds")
	refresh_world_list(FOLDER_ENTRY + folder_name_field.text.strip_edges())

func request_move() -> void:
	if real_folders:
		arrange_selected()
		return
	var item: Dictionary = catalog.find_world(_selected_world_id())
	if item.is_empty():
		return
	pending_world_id = item.id
	for child in move_choices.get_children():
		move_choices.remove_child(child)
		child.queue_free()
	move_message.text = "« %s » est dans « %s »%s." % [item.name, WorldShelves.NAMES[world_list_name], "" if world_subfolder.is_empty() else ", sous-dossier « %s »" % world_subfolder]
	for list in WorldShelves.LISTS:
		if list != world_list_name:
			_button("%s Vers « %s »" % [WorldShelves.ICONS[list], WorldShelves.NAMES[list]], move_choices, func(): move_pending_world(list))
	if not world_subfolder.is_empty():
		_button("↩ Hors du sous-dossier", move_choices, func(): put_pending_world_in(""))
	for folder in _shelves().folders[world_list_name]:
		if folder != world_subfolder:
			_button("📁 Dans « %s »" % folder, move_choices, func(): put_pending_world_in(folder))
	show_page("move")

func move_pending_world(list: String) -> void:
	var item: Dictionary = catalog.find_world(pending_world_id)
	if not _shelves().move_world(pending_world_id, list):
		move_message.text = shelves.last_error
		return
	pending_world_id = ""
	show_page("worlds")
	list_message.text = "« %s » déplacé dans « %s »." % [item.get("name", ""), WorldShelves.NAMES[list]]

func put_pending_world_in(folder: String) -> void:
	if not _shelves().put_in_folder(pending_world_id, folder):
		move_message.text = shelves.last_error
		return
	pending_world_id = ""
	show_page("worlds")

func duplicate_selected_world() -> void:
	var id := _selected_world_id()
	var item: Dictionary = catalog.duplicate_world(id)
	if item.is_empty():
		if not moved_away(id):
			list_message.text = catalog.last_error
		return
	refresh_world_list(item.id)
	list_message.text = "Copie créée : %s" % item.name
	world_list.grab_focus()

func set_create_game_mode(game_mode: String) -> void:
	create_game_mode = game_mode if Catalog.GAME_MODES.has(game_mode) else Catalog.GAME_SURVIVAL
	for each in create_game_buttons:
		create_game_buttons[each].set_pressed_no_signal(each == create_game_mode)

func set_create_death_items(choice: String) -> void:
	create_death_items = choice if Catalog.DEATH_ITEMS.has(choice) else Catalog.DEATH_DROP
	for each in create_death_buttons:
		create_death_buttons[each].set_pressed_no_signal(each == create_death_items)

# 0.0.9.12 (#333) : ce que fait chaque difficulté (bulle d'aide).
const DIFFICULTY_TIP := "Céleste et Paix : personne ne vous attaque. Dégâts reçus (chute, orties…) : aucun en Céleste, ×0,5 en Paix et Facile, ×1 en Moyen, ×1,5 en Difficile."
const DIFFICULTY_TIPS := {"celeste": "Personne ne vous attaque, aucun dégât (ni chute, ni orties) ; un coup sur un céleste devient une caresse ; les célestes vous font toujours confiance.",
	"paix": "Personne ne vous attaque (vous pouvez toujours attaquer) ; chutes et orties : dégâts ×0,5.",
	"facile": "Dégâts reçus ×0,5 ; 2 animaux mordent en même temps au plus.",
	"moyen": "Dégâts reçus ×1 ; 3 animaux mordent en même temps au plus.",
	"difficile": "Dégâts reçus ×1,5 ; 4 animaux mordent en même temps au plus ; l'éclair de Nekoshi céleste est fatal."}
var create_difficulty := "moyen"
var create_difficulty_buttons: Dictionary = {}

func set_create_difficulty(choice: String) -> void:
	create_difficulty = choice if Catalog.TIME_OPTIONS.difficulty.options.has(choice) else Catalog.TIME_OPTIONS.difficulty.default
	for each in create_difficulty_buttons:
		create_difficulty_buttons[each].set_pressed_no_signal(each == create_difficulty)

func set_create_catch_up(choice: String) -> void:
	create_catch_up = choice if Catalog.TIME_OPTIONS.catch_up.options.has(choice) else Catalog.TIME_OPTIONS.catch_up.default
	for each in create_catch_up_buttons:
		create_catch_up_buttons[each].set_pressed_no_signal(each == create_catch_up)

var create_attribute_bars: Dictionary = {}
var world_attribute_bars: Dictionary = {}
# 0.0.8.102 : attributs voulus pour le monde créé (Paramètres de base, puis barres déplacées), montrés au bord du blanc à l'ouverture de la page ;
# 0.1.3.4 : tels quels dès qu'on est passé en mode développeur (create_free), même revenu au mode par défaut.
var create_attribute_wish: Dictionary = {}
var create_free := false

# Attributs du monde créé : en mode développeur, tous ceux voulus ; en mode par défaut, ramenés au bord du blanc. 0.1.4 (#129, #260) : la distance de modification
# reste avec le monde, dans les deux modes de jeu (user_settings.gd : FREE_KEYS).
func create_world_attributes() -> Dictionary:
	var developer := create_mode == Catalog.MODE_DEVELOPER
	var result := {}
	for key in create_attribute_wish:
		if not key in UserSettings.ATTRIBUTE_KEYS:
			continue
		var value := UserSettings.clamp_attribute(key, float(create_attribute_wish[key]), developer)
		if not is_equal_approx(value, UserSettings.default_of(key)):
			result[key] = value
	return result

# 0.0.8.101 : Paramètres du monde : les barres changées s'ajoutent aux autres attributs du monde.
func save_world_bar_attributes(_key: String = "", _value: float = 0.0) -> void:
	var item: Dictionary = catalog.find_world(pending_world_id)
	if item.is_empty():
		return
	var result := stored_attributes(item)
	for key in world_attribute_bars:
		result.erase(key)
	result.merge(_bar_attributes(world_attribute_bars), true)
	if not catalog.set_attributes(pending_world_id, result):
		moved_away(pending_world_id)

func _say_form_error(text: String) -> void:
	form_error.text = text
	form_error.visible = not text.is_empty()

func show_create_more(open: bool) -> void:
	create_more.visible = open
	create_more_button.text = ("▾ " if open else "▸ ") + "Plus de paramètres"

# Déplié : « Créer » monte en haut de la page, avec tout le reste dessous.
func toggle_create_more() -> void:
	show_create_more(not create_more.visible)
	if create_more.visible:
		await get_tree().process_frame
		await get_tree().process_frame
		menu_scroll.scroll_vertical = int(create_button.global_position.y - menu_stack.global_position.y)

func set_create_mode(mode: String) -> void:
	create_mode = mode
	create_free = create_free or mode == Catalog.MODE_DEVELOPER
	# 0.1.3.4 (demande de l'utilisateur) : repasser au mode par défaut remet le rouge, mais laisse les points où ils sont ; les valeurs ne reviennent au
	# bord du blanc qu'à la création du monde (create_world_attributes).
	_set_attribute_bars(create_attribute_bars, create_attribute_wish, mode == Catalog.MODE_DEVELOPER, create_free)
	create_default_button.set_pressed_no_signal(mode == Catalog.MODE_DEFAULT)
	create_developer_button.set_pressed_no_signal(mode == Catalog.MODE_DEVELOPER)
	_show_create_note()

func _show_create_note() -> void:
	if create_mode == Catalog.MODE_DEVELOPER:
		create_mode_note.text = _detail(["", "Attributs modifiables d'un bout à l'autre.", "Attributs modifiables d'un bout à l'autre (les autres : Paramètres → Attributs, en partie). Retour au mode par défaut possible."])
	elif create_attribute_bars.keys().any(func(key: String) -> bool: return create_attribute_bars[key].value != UserSettings.clamp_attribute(key, create_attribute_bars[key].value, false)):
		create_mode_note.text = "Un point dans le rouge reviendra au bord du blanc en créant le monde."
	else:
		create_mode_note.text = _detail(["", "Attributs un peu réglables, jamais dans le rouge.", "Attributs un peu réglables (marcher, courir, se baisser, hauteur des yeux), jamais dans le rouge. Passage au mode développeur possible plus tard."])
	create_mode_note.visible = not create_mode_note.text.is_empty()

func open_world_settings() -> void:
	if real_folders and not _selected_folder().is_empty():
		show_folder_properties(_selected_folder())
		return
	var item: Dictionary = catalog.find_world(_selected_world_id())
	if item.is_empty():
		return
	pending_world_id = item.id
	_show_world_settings(item)

func open_world_settings_for_pending() -> void:
	var item: Dictionary = catalog.find_world(pending_world_id)
	if item.is_empty():
		cancel_world_action()
		return
	_show_world_settings(item)

func _show_world_settings(item: Dictionary) -> void:
	var developer: bool = item.get("mode", Catalog.MODE_DEFAULT) == Catalog.MODE_DEVELOPER
	var mode_name: String = Catalog.MODE_NAMES[Catalog.MODE_DEVELOPER if developer else Catalog.MODE_DEFAULT]
	var plus := "Attributs modifiables d'un bout à l'autre (les autres : Paramètres → Attributs, en partie). Retour au mode par défaut possible." if developer else "Attributs un peu réglables, jamais dans le rouge."
	# 0.0.4.10 : mention définitive quand le mode développeur a déjà servi.
	if item.get("developer_used", false):
		mode_name += " (mode développeur déjà utilisé)"
	world_settings_text.text = _detail(["« %s » · Mode : %s" % [item.name, mode_name], "Monde : %s
Mode : %s" % [item.name, mode_name], "Monde : %s
Mode : %s
%s" % [item.name, mode_name, plus]]) + "
Graine : %d · Taille : %s · %s" % [item.seed, Catalog.Store.size_text(catalog.world_size(item.id)), copies_text(Copies.count(catalog.world_folder(item.id)))] + "
" + world_details_text(item)
	world_developer_button.visible = not developer
	world_default_button.visible = developer
	_set_attribute_bars(world_attribute_bars, stored_attributes(item), developer)
	show_page("world_settings")

# 0.0.8.20 (demande de l'utilisateur : on ne voyait pas la date de création ni les autres détails) : comme la page
# Informations du monde (F3) : création (date, version), dernière ouverture, ouvertures, temps de jeu, mode de jeu,
# version de la génération. Lecture seule (monde.json, statistiques.json).
func world_details_text(item: Dictionary) -> String:
	var folder: String = catalog.world_folder(item.id)
	var stats := Catalog.WorldMetadata.read_stats(folder)
	var lines := [Catalog.WorldMetadata.stats_text(Catalog.WorldMetadata.read_creation(folder), stats, float(stats.get("temps_de_jeu", 0.0)))]
	var game: String = item.get("game_mode", Catalog.GAME_CREATIVE)
	var note := " (déjà passé en Créatif)" if game != Catalog.GAME_CREATIVE and Catalog.creative_used(item) else ""
	lines.append("Mode de jeu : %s%s · génération : version %d" % [Catalog.GAME_MODES.get(game, "Créatif"), note, int(item.get("generation", {}).get("version", Catalog.Generation.VERSION))])
	return "
".join(lines)

func request_developer_mode() -> void:
	var item: Dictionary = catalog.find_world(pending_world_id)
	if item.is_empty() or item.get("mode", Catalog.MODE_DEFAULT) == Catalog.MODE_DEVELOPER:
		return
	# Toujours « irréversible », quel que soit le niveau de détail.
	developer_confirm_message.text = _detail(["« %s » : mention irréversible." % item.name, "« %s » passera en mode développeur.
Retour possible, mais la mention « mode développeur utilisé » est irréversible." % item.name, "Le monde « %s » utilisera les attributs de Paramètres → Attributs.
Le retour au mode par défaut reste possible, mais la mention « mode développeur utilisé
au moins une fois » est irréversible (Informations du monde)." % item.name])
	show_page("developer_confirm")

# 0.0.4.10 : depuis Paramètres du monde, retour au mode par défaut.
func return_world_default_mode() -> void:
	if not catalog.disable_developer_mode(pending_world_id):
		if not moved_away(pending_world_id):
			world_settings_text.text = catalog.last_error
		return
	# 0.0.8.101 : les attributs dans le rouge reviennent au bord de la partie normale.
	clamp_stored_attributes(pending_world_id)
	open_world_settings_for_pending()

func confirm_developer_mode() -> void:
	if not catalog.enable_developer_mode(pending_world_id):
		if not moved_away(pending_world_id):
			developer_confirm_message.text = catalog.last_error
		return
	open_world_settings_for_pending()

func request_rename() -> void:
	if real_folders and not _selected_folder().is_empty():
		arrange_folder(_selected_folder())
		return
	var item: Dictionary = catalog.find_world(_selected_world_id())
	if item.is_empty():
		return
	pending_world_id = item.id
	show_page("rename")
	rename_field.text = item.name
	rename_field.select_all()
	rename_error.text = ""

func confirm_rename() -> void:
	if not catalog.rename_world(pending_world_id, rename_field.text):
		if not moved_away(pending_world_id):
			rename_error.text = catalog.last_error
		return
	cancel_world_action()

func request_delete() -> void:
	if real_folders and delete_folder_line():
		return
	var entry := _selected_entry()
	if entry.begins_with(FOLDER_ENTRY):
		if not _shelves().delete_folder(world_list_name, entry.trim_prefix(FOLDER_ENTRY)):
			list_message.text = shelves.last_error
			return
		refresh_world_list()
		list_message.text = "Sous-dossier vide supprimé."
		return
	if entry.begins_with(REMOVED_ENTRY):
		copied = selected_place()
		ask_remove_copies(0, func() -> void: show_page("worlds"))
		return
	var item: Dictionary = catalog.find_world(_selected_world_id())
	if item.is_empty():
		return
	pending_world_id = item.id
	# 0.1.3.2 (#440) : ses copies peuvent rester : une ligne grise dans la liste, pour le reprendre un jour.
	var copies := Copies.count(catalog.world_folder(item.id))
	delete_keep_button.visible = copies > 0
	var bin := _trash()
	if bin == null:
		delete_message.text = _detail(["« %s »" % item.name, "Supprimer le monde « %s » ?" % item.name, "Supprimer le monde « %s » ?
Son dossier (nom, graine, constructions) sera supprimé." % item.name])
		if on_web:
			delete_message.text += "\nIl est effacé pour toujours : la Poubelle existe seulement sur Windows."
		delete_keep_button.text = "🗑️ Supprimer le monde, garder ses copies"
		delete_confirm_button.text = "🗑️ Confirmer la suppression" if copies == 0 else "🗑️ Tout supprimer, %s" % ("sa copie comprise" if copies == 1 else "ses %d copies comprises" % copies)
	else:
		var days: int = bin.days()
		delete_message.text = "« %s » va dans la Poubelle d'OrbMeka Bureau.\n%s" % [item.name, "Il y reste jusqu'à ce qu'on l'efface." if days == 0 else "Il y reste %d jours." % days]
		# OrbMeka Bureau 0.3 (#451) : les raccourcis d'autres instances vers ce monde. La corbeille d'un vrai monde, pas celle d'un raccourci.
		var links := Shortcuts.warning(Instances.here, item.id)
		delete_message.text += "" if links.is_empty() else "\n" + links
		delete_keep_button.text = "À la Poubelle, garder ses copies ici"
		delete_confirm_button.text = "À la Poubelle" if copies == 0 else "À la Poubelle, %s" % ("avec sa copie" if copies == 1 else "avec ses %d copies" % copies)
		for button: Button in [delete_keep_button, delete_confirm_button]:
			_put_icon(button, MenuImages.texture("launcher_corbeille_original"))
	show_page("delete")

# 0.1.3.6 (#444) : la Poubelle du bureau, pour les mondes d'une instance ; null : ils sont supprimés pour de bon (Web).
func _trash() -> GDScript:
	var bin: GDScript = load("res://scripts/launcher/trash_bin.gd") if real_folders and catalog.has_method("trash_world") else null
	return bin if bin != null and bin.on() else null

func confirm_delete(keep_copies := false) -> void:
	if not (catalog.delete_world(pending_world_id, keep_copies) if _trash() == null else catalog.trash_world(pending_world_id, keep_copies)):
		if not moved_away(pending_world_id):
			delete_message.text = catalog.last_error
		return
	cancel_world_action()

func cancel_world_action() -> void:
	var previous_id := pending_world_id
	pending_world_id = ""
	show_page("worlds")
	refresh_world_list(previous_id)

func create_named_world() -> void:
	# 0.0.6 : un nouveau monde va toujours dans « Par défaut » (dans le sous-dossier ouvert, s'il y en a un).
	var folder := world_subfolder if world_list_name == "default" else ""
	catalog = _shelves().catalogs.default
	world_list_name = "default"
	world_subfolder = folder
	if real_folders:
		catalog.create_in = folder
	var item: Dictionary = catalog.create_world(name_field.text, seed_field.text, create_mode, false, Generation.defaults() if custom_generation.is_empty() else custom_generation)
	if item.is_empty():
		_say_form_error(catalog.last_error)
		if catalog.last_error.begins_with("La graine"):
			seed_field.grab_focus()
		else:
			name_field.grab_focus()
		return
	# 0.0.7.29 : le mode de jeu choisi (Survie par défaut).
	catalog.set_game_mode(item.id, create_game_mode)
	catalog.set_death_items(item.id, create_death_items)
	# 0.0.9.2 (#159) : rattraper le temps, comme choisi (Oui par défaut).
	catalog.set_time_option(item.id, "catch_up", create_catch_up)
	catalog.set_time_option(item.id, "difficulty", create_difficulty)
	# 0.0.8.101 : ses attributs (toujours enregistrés, même au défaut) ; 0.0.8.102 : partis des Paramètres de base.
	catalog.set_attributes(item.id, create_world_attributes())
	if not folder.is_empty() and shelves_on() and not real_folders:
		shelves.put_in_folder(item.id, folder)
	open_world_loading(item.id)

func open_selected_world() -> void:
	var selection := world_list.get_selected_items()
	if selection.is_empty() or (real_folders and open_folder_line()):
		return
	var id := _selected_entry()
	if id.begins_with(FOLDER_ENTRY) or id == UP_ENTRY:
		world_subfolder = id.trim_prefix(FOLDER_ENTRY) if id != UP_ENTRY else ""
		refresh_world_list()
		return
	if id.begins_with(REMOVED_ENTRY):
		open_copies()
		return
	if id.begins_with(FUTURE_ENTRY):
		return
	open_checked_world(id)

# Un monde de la liste affichée (catalog) : ouvert, ou d'abord l'avertissement d'un ancien monde.
func open_checked_world(id: String) -> void:
	var item: Dictionary = catalog.find_world(id)
	# 0.1.3.4 (#441) : protégé, et joué en dernier dans une autre version : seulement sur une copie.
	if ask_play_copy(id):
		return
	# 0.1.3.2 (#440) : venu d'une version plus récente : avertissement, puis une copie d'abord.
	if is_newer_world(id):
		warn_newer_world(id)
		return
	if not is_old_world(item):
		open_world_loading(id)
		return
	pending_old_world = id
	old_world_message.text = "« %s » est un ancien monde.\n%s\nIl reste tel qu'il a été créé : ces nouveautés n'y apparaîtront pas." % [item.name, WorldShelves.old_text(item)]
	# Dans un dossier protégé, la copie est toujours faite (ready_to_open).
	old_world_bare_button.visible = not (real_folders and catalog.guarded(id))
	show_page("old_world_confirm")

func _open_old_world_copied() -> void:
	# Protégé : ready_to_open fait la copie, sans jamais proposer d'en supprimer.
	if real_folders and catalog.guarded(pending_old_world):
		open_world_loading(pending_old_world)
		return
	ask_copy(place_of(pending_old_world), "avant de l'ouvrir dans la " + Copies.WorldMetadata.game_version(), func(): open_world_loading(pending_old_world))

# 0.0.6 : monde créé avec une génération plus ancienne que celle de cette version du jeu ; 0.0.9.44 : ou d'anciens animaux.
# Dans une ancienne version du jeu, les mondes de sa propre génération ne sont donc pas signalés.
func is_old_world(item: Dictionary) -> bool:
	return WorldShelves.is_old(item)

func _draw_old_world_marks() -> void:
	var font := world_list.get_theme_font("font")
	var font_size := world_list.get_theme_font_size("font_size")
	# 0.1.2.3 (#375) : le jaune ne se voyait presque pas en thème clair : l'ocre foncé de ce thème.
	var color: Color = UiTheme.palette("light").accent if settings.theme() == "light" else Color("#ffd23f")
	var shelf := _shelves()
	var scrolled := world_list.get_v_scroll_bar().value
	for index in range(world_list.item_count):
		var rect := world_list.get_item_rect(index)
		# Hors de la vue : rien à dessiner.
		if rect.end.y < scrolled or rect.position.y - scrolled > world_list.size.y:
			continue
		var y := rect.position.y - scrolled + (rect.size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
		# 0.1.3.2 (#440) : la version du monde, à droite, en couleur.
		if index < world_marks.size() and not world_marks[index].is_empty():
			var mark: Dictionary = world_marks[index]
			var width := font.get_string_size(mark.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			world_list.draw_string(font, Vector2(world_list.size.x - 42.0 - width, y), mark.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, version_color(mark.state))
			# Un raccourci (#451) : l'instance du vrai monde, à gauche de ses versions ; tous les noms finissent au même endroit.
			if mark.has("place"):
				var end := world_list.size.x - 42.0 - maxf(width, place_edge) - PLACE_GAP
				world_list.draw_string(font, Vector2(end - font.get_string_size(mark.place, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, y), mark.place, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, version_color("unknown"))
		if is_old_world(shelf.world_of(str(world_list.get_item_metadata(index)))):
			world_list.draw_string(font, Vector2(world_list.size.x - 30.0, y), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

# 0.1.4 (#456) : l'heure d'un monde va passer dans son propre fichier : une copie de sécurité d'abord, une seule fois. Pas faite (disque plein…) : le monde s'ouvre
# quand même, et son heure reste où elle était.
const TIME_WHY := "avant la 0.1.4 (heure du monde à part)"
func _copied_for_time(id: String, time_file: Script) -> bool:
	if not _in_folders() or in_test_world():
		return false
	var folder: String = catalog.world_folder(id)
	return not time_file.first_time(folder) or not Copies.ensure(folder, catalog.find_world(id), TIME_WHY).is_empty()

func open_world(id: String, prepared: RefCounted = null, behind_loading := false) -> void:
	var item: Dictionary = catalog.find_world(id)
	if item.is_empty() or is_instance_valid(active_world):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	# 0.0.7.24 : derrière l'écran de chargement (behind_loading), le monde se prépare encore ; il est montré par reveal_world.
	if not behind_loading:
		menu_root.hide()
		page = "playing"
	current_world_id = id
	# 0.0.9.20 (#327, D3) : l'accueil figé redevient vivant (la 3D revient pour le monde).
	unfreeze_home()
	# Le fond 3D de l'accueil laisse la place au monde (une seule caméra, un seul ciel).
	if showcase.is_inside_tree():
		remove_child(showcase)
	active_world = world_scene().instantiate()
	active_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	# En différé : le monde disparaît, avec le bouton qui vient d'être cliqué.
	active_world.death_left.connect(_leave_from_death, CONNECT_DEFERRED)
	active_world.generation_options = item.get("generation", {}).duplicate(true)
	active_world.terrain_seed = item.seed
	active_world.world_name = item.name
	active_world.save_folder = catalog.world_folder(id)
	active_world.text_scale = _text_scale()
	active_world.grass_density = settings.values.grass_density
	active_world.shadow_quality = settings.values.shadows
	active_world.underground_shade = settings.values.underground_shade
	active_world.tree_detail_end = active_world.PERFORMANCE_TREE_DETAIL if settings.values.quality in ["ultra", "performance"] else (active_world.MAGNIFICENT_TREE_DETAIL if settings.values.quality == "magnificent" else Trees.DETAIL_END)
	active_world.simple_ground = settings.values.quality in ["ultra", "performance"]
	active_world.grass_distance = float(settings.values.grass_zones) * 8.0
	active_world.load_distance = int(settings.values.view_distance)
	active_world.far_distance = int(settings.values.view_distance + settings.values.far_extra)
	# 0.1.4 (#156, #197) : distance du terrain qui tombe, sauvegarde automatique (changées en partie : app_settings.gd).
	active_world.terrain_distance = int(settings.values.terrain_distance)
	active_world.autosave_mode = settings.values.autosave
	active_world.autosave_minutes = float(settings.values.autosave_minutes)
	var developer: bool = item.get("mode", Catalog.MODE_DEFAULT) == Catalog.MODE_DEVELOPER
	active_world.developer_mode = developer
	active_world.developer_used = item.get("developer_used", developer)
	active_world.world_mode_text = Catalog.MODE_NAMES[Catalog.MODE_DEVELOPER if developer else Catalog.MODE_DEFAULT]
	# 0.0.7.2 : mode de jeu du monde (Paramètres → Monde) : inventaire de Survie ou de Créatif.
	active_world.creative_used = Catalog.creative_used(item)
	active_world.game_mode = item.get("game_mode", Catalog.GAME_CREATIVE)
	CrashSign.say("un monde en mode %s" % ("Créatif" if active_world.game_mode == Catalog.GAME_CREATIVE else "Survie"), item.name)
	# 0.1.2.4 (#199) : réglages du panneau de commandes (world_base.gd : rules_open).
	Rules.enter(item.get("rules", {}), active_world.rules_open())
	# 0.0.8.1 (#205) : objets à la mort de ce monde.
	active_world.death_items = item.get("death_items", Catalog.DEATH_DROP)
	# 0.0.8.43 : le jour et la nuit de ce monde.
	active_world.set_world_time_options(item.get("day_cycle", "cycle"), int(item.get("day_length", "24")), int(item.get("moon_cycle", "28")))
	# 0.0.9.2 (#159) : rattraper le temps passé loin d'un endroit (Oui par défaut).
	active_world.set_world_catch_up(item.get("catch_up", "yes") == "yes")
	# 0.0.9.12 (#333) : difficulté du monde (Moyen par défaut, et pour les mondes d'avant).
	active_world.set_world_difficulty(str(item.get("difficulty", "moyen")))
	# 0.0.9.2 (#324) : version d'apparition de chaque espèce d'animal : notée une fois pour toutes dans le monde (un monde
	# d'avant 0.0.9.2, ou d'avant une espèce : la version actuelle, à sa première ouverture).
	var animal_versions: Dictionary = Catalog.AnimalSpecies.complete(item.get("animals", {}))
	active_world.animal_versions = animal_versions
	active_world.prepared_terrain = prepared
	if prepared != null and prepared == _families_terrain:
		active_world.prepared_families = _families_ready
	_families_terrain = null
	_families_ready = {}
	# 0.0.8.13 : fils de calcul lancés par l'écran de chargement (seulement avec la graine préparée par lui).
	if prepared != null and loading_workers != null:
		active_world.terrain_workers = loading_workers
	elif loading_workers != null:
		loading_workers.stop()
	loading_workers = null
	active_world.behind_loading = behind_loading
	active_world.time_copied = _copied_for_time(id, active_world.TimeFile)
	# 0.1.4 (#196) : ouvert d'un coup : pas encore commencée. Finie avant que le monde ne lise et n'écrive ses fichiers.
	if loading_saves == null or loading_saves.folder != active_world.save_folder:
		_open_saves(id)
	if loading_saves != null:
		loading_saves.settle()
	active_world.saves = loading_saves
	loading_saves = null
	add_child(active_world)
	# 0.1.3.6 : un autre programme tient un de ses fichiers (world_base.gd : held_file) : retour aux mondes, sans rien enregistrer (avant : pris pour abîmé, puis
	# écrasé). Ce qui s'écrit à l'ouverture vient donc après.
	if not active_world.held_file.is_empty():
		return_to_worlds()
		_show_worlds(id, "Un autre programme (antivirus, sauvegarde…) utilise « %s » : il ne s'ouvre pas. Réessaie dans un instant." % item.name)
		return
	catalog.set_animals(id, animal_versions)
	if not behind_loading:
		pass # 0.0.8.35 : rappels F1 / F3 / F2 plus affichés en jeu (Paramètres > Contrôles)
	# 0.0.8.101 : les attributs de ce monde, dans la plage de son mode ; monde d'avant 0.0.8.101 en mode développeur :
	# ceux d'attributs.json (enregistrés alors avec lui, une fois pour toutes).
	settings.enter_world_attributes(item.get("attributes", {}), developer, developer and not item.has("attributes"))
	if not settings.attributes_awaited:
		catalog.set_attributes(id, settings.world_attributes())
	active_world.player.apply_settings(settings.world_values(developer, active_world.game_mode == Catalog.GAME_CREATIVE))
	# 0.1.2.6 (#370) : les pinceaux du joueur, les mêmes dans tous ses mondes ; enregistrés par player.gd (save_brushes).
	active_world.player.gestures.open(settings.brushes_path())
	_watch_held()
	active_world.set_coordinates_visible(settings.values.show_coords == "on")
	active_world.set_map_options(settings.values)
	active_world.set_light_options(settings.values)
	# 0.0.9.3 (#324) : simulation des animaux, apparition, animation (Paramètres → Vidéo → Animaux).
	active_world.set_animal_options(settings.values)
	active_world.player.crouch_toggle = settings.control_options.crouch_mode == "toggle"
	active_world.player.run_mode = settings.control_options.run_mode
	active_world.player.fly_stop_on_ground = settings.control_options.get("fly_mode", "ground") == "ground"
	# 0.0.4.15 : vitesses changées en jeu → leurs barres d'Attributs, en direct (0.0.9.31).
	active_world.player.speeds_changed.connect(_on_player_speeds)
	active_world.player.click_modifiers = Controls.click_modifiers(settings.controls)
	active_world.player.move_blocks = Controls.blocked_moves(settings.controls)
	active_world.player.wheel_modifiers = Controls.wheel_modifiers(settings.controls)
	# Opening from a menu is an explicit request to play immediately.
	if not behind_loading:
		active_world.player.resume_controls()

# 0.0.7.23 : ouvrir un monde depuis les menus : écran de chargement. La graine (montagnes, lacs, rivières, crevasses,
# grottes : 1 à 2 s sur PC, bien plus sur le Web, d'un coup avant) se prépare par étapes, la barre avance ; puis le monde
# s'ouvre (environ 0,2 s sur PC). open_world reste d'un coup (tests).
# 0.0.7.24 : 60 ms par image (avant 30) : rien d'autre à dessiner, le fond 3D de l'accueil est retiré pendant le chargement.
# 0.0.8.11 : 100 ms par image sur le Web aussi (avant 60) : graine préparée en moins d'images.
const LOADING_STEP_USEC := 100000
# 0.1.4.1 (#408) : sur PC, des images trois fois plus courtes (avant : 100 ms) : la barre y avance d'un point ou deux, plus de dix à la fois.
const LOADING_STEP_PC_USEC := 33000
var loading_id := ""
var loading_terrain: RefCounted
var loading_workers: RefCounted
var loading_ready := false
var loading_families: Dictionary = {}
var loading_species: Array = []
var loading_seed := 0
# 0.0.9.54 (optimisation) : plan de la graine en cours de lecture dans un fil de calcul (-1 : aucun).
var loading_plan_task := -1
# 0.1.4.1 (#408) : ce que montre la barre (loading_progress.gd), et combien d'espèces d'animaux il y avait à tirer.
const LoadingProgress = preload("res://scripts/menus/loading_progress.gd")
var loading_progress: LoadingProgress
var loading_species_most := 1
var loading_began := 0

# La barre, d'après l'étape en cours et sa part faite (-1 : au temps) ; la copie des sauvegardes de partie se fait en même temps que la graine.
func _show_loading(stage: int, share: float) -> void:
	var copying := 0.0
	if loading_saves != null and loading_saves.busy():
		var part: float = loading_saves.progress()
		if part > 0.02:
			copying = (Time.get_ticks_msec() - loading_began) * (1.0 - part) / part
	loading_bar.value = maxf(loading_bar.value, loading_progress.at(stage, share, copying))

func open_world_loading(id: String) -> void:
	var item: Dictionary = catalog.find_world(id)
	if item.is_empty() or is_instance_valid(active_world) or not loading_id.is_empty() or not ready_to_open(id):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	loading_id = id
	if FullScreen.current != null:
		FullScreen.current.world_opens()
	CrashSign.say("un monde en train de s'ouvrir", item.name)
	_open_saves(id)
	loading_ready = false
	loading_terrain = world_rules().prepare_terrain(item.seed, item.get("generation", {}).duplicate(true))
	loading_began = Time.get_ticks_msec()
	loading_progress = LoadingProgress.new(FileAccess.file_exists(loading_terrain.plan_path()), WorldBasics.is_compat())
	# 0.0.9.21 (#327, D2) : la graine déjà préparée une fois : son plan relu (0,2 s), sinon préparée par étapes.
	# 0.0.9.54 (optimisation) : relu dans un fil de calcul : l'écran de chargement s'affiche tout de suite. D'ici la fin de la
	# lecture (_plan_read), rien d'autre ne touche à loading_terrain.
	if world_rules().TerrainWorkers.available():
		loading_plan_task = WorkerThreadPool.add_task(loading_terrain.read_plan, true, "Plan de la graine relu")
	else:
		loading_terrain.read_plan()
	# 0.0.9.21 (#327) : les familles d'animaux de tout le monde tirées ici aussi, une espèce par image, après la graine
	# (avant : 160 ms d'un coup à la création du monde).
	loading_families = {}
	loading_species = []
	var versions: Dictionary = Catalog.AnimalSpecies.complete(item.get("animals", {}))
	for species: String in versions:
		loading_species.append([species, int(versions[species])])
	loading_species_most = maxi(loading_species.size(), 1)
	loading_seed = int(item.seed)
	# 0.0.8.13 : les fils de calcul du terrain préparent leur copie en même temps (autres cœurs).
	if world_rules().TerrainWorkers.available():
		loading_workers = world_rules().TerrainWorkers.new()
		loading_workers.start(int(item.seed), world_rules().flat_spots(), item.get("generation", {}).duplicate(true), world_rules().TerrainWorkers.worker_count(), _keeps_plans())
	unfreeze_home()
	if showcase.is_inside_tree():
		remove_child(showcase)
	loading_bar.value = 0.0
	loading_text.text = "« %s » : préparation…" % item.name
	show_page("loading")

# Le plan de la graine n'est plus en cours de lecture (wait : attend sa fin, au plus 0,2 s).
func _plan_read(wait := false) -> bool:
	if loading_plan_task < 0:
		return true
	if not wait and not WorkerThreadPool.is_task_completed(loading_plan_task):
		return false
	WorkerThreadPool.wait_for_task_completion(loading_plan_task)
	loading_plan_task = -1
	return true

# Le plan est gardé pour la prochaine ouverture ; jamais sans fenêtre (tests : rien d'écrit dans le dossier du joueur).
func _keeps_plans() -> bool:
	return DisplayServer.get_name() != "headless"

# 0.0.9.54 (optimisation) : écrit par le premier fil de calcul, avec sa copie de la graine (terrain_workers.gd) ; ici seulement
# s'il n'y a pas de fils (avant : toujours ici, dans une image).
func _keep_plan() -> void:
	if loading_workers == null and _keeps_plans():
		loading_terrain.write_plan()

func _process_loading() -> void:
	# 0.0.7.24 : deuxième temps : le monde ouvert derrière l'écran de chargement prépare ses colonnes autour, ses arbres et
	# ses shaders (avant : 11 et 8 s figées d'un coup à la première ouverture sur le Web) ; montré quand tout est prêt.
	if loading_opening:
		if not is_instance_valid(active_world):
			loading_opening = false
			return
		# 0.1.4.1 (#373) : le monde, arrêté (_open_behind_loading), ne fait que se construire.
		active_world.step_opening(get_process_delta_time())
		# 0.0.7.34 (demande de l'utilisateur) : sur PC, montré dès que les colonnes proches (0.1.4.1 : 5 × 5) sont prêtes ; le reste de la
		# vue se construit en jouant (le Web garde toute la vue, mesures 0.0.7.25 : saccades sinon).
		var ready: float = active_world.opening_progress(not WorldBasics.is_compat())
		var stage: Array = active_world.opening_stage(not WorldBasics.is_compat())
		_show_loading(stage[0], stage[1])
		if ready >= 1.0 or Time.get_ticks_msec() - loading_opened_at > LOADING_OPENING_MAX_MS:
			# 0.0.8.13 : préparation au moment de l'affichage (tests : 1 = tout prêt, moins = délai dépassé).
			loading_reveal_progress = ready
			loading_bar.value = loading_progress.finish()
			reveal_world()
		return
	if loading_id.is_empty():
		return
	if loading_ready:
		# 0.1.4 (#196) : la première ouverture d'un gros monde copie tous ses fichiers : elle finit ici, une image après l'autre, au lieu de figer cet écran (open_world).
		if loading_saves != null and loading_saves.busy():
			loading_saves.pump(LOADING_SAVES_USEC)
			_show_loading(LoadingProgress.WORLD, 0.0)
			return
		_open_behind_loading()
		return
	if not _plan_read():
		_show_loading(LoadingProgress.PLAN, -1.0)
		return
	var budget := LOADING_STEP_USEC if WorldBasics.is_compat() else LOADING_STEP_PC_USEC
	var started := Time.get_ticks_usec()
	var done: bool = loading_terrain.prepare_step(budget)
	_show_loading(LoadingProgress.SEED, loading_terrain.prepare_progress())
	loading_text.text = "%s…" % loading_terrain.prepare_stage_name()
	if done:
		_keep_plan()
		# 0.0.9.54 (optimisation) : plusieurs espèces par image, tant qu'elle reste sous la durée d'une étape (avant : une par
		# image, donc une image à dessiner et à attendre par espèce) ; même ordre, mêmes familles.
		while not loading_species.is_empty() and Time.get_ticks_usec() - started < budget:
			var next: Array = loading_species.pop_front()
			loading_families[next[0]] = Catalog.AnimalSpecies.families(loading_terrain, loading_seed, next[0], next[1])
		_show_loading(LoadingProgress.ANIMALS, 1.0 - loading_species.size() / float(loading_species_most))
		if not loading_species.is_empty():
			loading_text.text = "Animaux…"
			return
		# Une image encore avant l'ouverture (environ 0,2 s sans image), le texte déjà changé.
		loading_ready = true
		loading_text.text = "Ouverture du monde…"

# Web : ce qu'elle prend au plus à chaque image.
const LOADING_SAVES_USEC := 25000
# Ouverture : montrée au plus tard après ce temps, même si tout n'est pas prêt (ne jamais rester bloqué).
const LOADING_OPENING_MAX_MS := 30000
var loading_opening := false
var loading_reveal_progress := 0.0
var loading_opened_at := 0

func _open_behind_loading() -> void:
	var id := loading_id
	var prepared: RefCounted = loading_terrain
	_families_terrain = prepared
	_families_ready = loading_families
	loading_families = {}
	loading_id = ""
	loading_terrain = null
	loading_ready = false
	open_world(id, prepared, true)
	loading_opening = is_instance_valid(active_world)
	# 0.1.4.1 (#373, demande de l'utilisateur) : rien ne bouge dans le monde tant que la barre n'est pas finie.
	get_tree().paused = loading_opening
	if loading_opening:
		_show_loading(LoadingProgress.WORLD, 1.0)
	loading_opened_at = Time.get_ticks_msec()
	_update_backdrop()

# Familles tirées pendant le chargement, avec la graine qui les a tirées (données au monde ouvert avec elle).
var _families_terrain: RefCounted
var _families_ready: Dictionary = {}

# Le monde prêt : l'écran de chargement s'efface, la partie commence.
func reveal_world() -> void:
	loading_opening = false
	if not is_instance_valid(active_world):
		return
	active_world.behind_loading = false
	get_tree().paused = false
	active_world._begin_arrival()
	menu_root.hide()
	page = "playing"
	_update_backdrop()
	pass # 0.0.8.35 : rappels F1 / F3 / F2 plus affichés en jeu (Paramètres > Contrôles)
	active_world.player.resume_controls()

# Tout de suite (tests).
func finish_loading() -> void:
	if loading_opening:
		reveal_world()
		return
	if loading_id.is_empty():
		return
	_plan_read(true)
	loading_terrain.prepare_step(1 << 40)
	var id := loading_id
	_keep_plan()
	var prepared: RefCounted = loading_terrain
	loading_id = ""
	loading_terrain = null
	loading_ready = false
	open_world(id, prepared)

# Retour à « Mes mondes » (F1), ou à l'accueil depuis le monde de test : toujours enregistré, quel que soit le réglage de sauvegarde automatique.
func return_to_worlds() -> void:
	var tested := in_test_world()
	var unsaved := _leave_world()
	if not unsaved.is_empty() and leaves_visit(unsaved):
		return
	show_page("home" if tested else "worlds")
	if not unsaved.is_empty():
		list_message.text = unsaved

# La partie s'arrête, le monde se ferme. saving faux (0.1.4, #196) : plus rien ne s'y écrit. Rend ce qui n'a pas pu s'enregistrer, à dire au joueur.
func _leave_world(saving := true) -> String:
	_drop_commands()
	_unfreeze_world()
	live_backdrop = false
	get_tree().paused = false
	# OrbMeka Bureau 0.3 (#451) : pas enregistré en entier, c'est dit dans la liste, même revenu dans une autre instance.
	var unsaved := ""
	if is_instance_valid(active_world):
		active_world.player.release_controls()
		if saving and not active_world.save_now() and not in_test_world():
			unsaved = "« %s » n'est pas enregistré en entier. %s" % [active_world.world_name, active_world.save_error]
		if not saving:
			# Ce qui l'enregistrerait encore d'ici sa fin (fenêtre quittée…) n'écrit plus rien.
			active_world.save_folder = ""
		if active_world.saves != null:
			active_world.saves.settle()
		active_world.saves = null
		remove_child(active_world)
		active_world.queue_free()
		active_world = null
		CrashSign.say("les menus")
	# 0.0.8.101 : hors partie, les valeurs d'attributs.json reviennent.
	settings.leave_world_attributes()
	Rules.leave()
	# 0.1.2.2 (#420) : les champs montrent encore ceux du monde quitté : pas un choix du joueur.
	_note_shown()
	# 0.1.1.3 (#289) : fin du monde de test : la liste des mondes du joueur revient, telle quelle.
	if in_test_world():
		catalog = kept_catalog
		kept_catalog = null
	# 0.0.8.71 : de retour dans les menus : la musique de l'accueil.
	GameMusic.of(self).ask("accueil", true)
	current_world_id = ""
	if not showcase.is_inside_tree():
		add_child(showcase)
		showcase.camera.make_current()
	return unsaved

# Un monde vient de changer sur le disque sans passer par sa liste (0.1.4, #196).
func read_worlds_again() -> void:
	if _in_folders():
		_tree().reload()
	else:
		reload_worlds()

# 0.1.1.3 (#288, #289) : le monde de test (scripts/terrain/test_terrain.gd) : tout neuf à chaque entrée, jamais enregistré, absent de « Mes
# mondes ». Il a son propre catalogue en mémoire (test_catalog.gd) ; celui du joueur est mis de côté jusqu'au retour à l'accueil.
var kept_catalog: RefCounted
var pause_leave_button: Button
const PauseSaves = preload("res://scripts/menus/pause_saves.gd")
var pause_saves: Node

# 0.1.4 (#196) : les sauvegardes de la partie : celle de l'ouverture se fait pendant l'écran de chargement, avant que rien ne s'écrive dans le monde.
var loading_saves: RefCounted

# Le jeu se ferme : plus aucune copie en route, sinon il planterait en s'arrêtant (le monde, lui, est entier : elles ne font que le lire).
func stop_saves() -> void:
	for each: RefCounted in [loading_saves, active_world.saves if is_instance_valid(active_world) else null, pause_saves.working if is_instance_valid(pause_saves) else null]:
		if each != null:
			each.abandon()
	loading_saves = null

func _exit_tree() -> void:
	# Fermé pendant la barre : l'arbre ne reste pas arrêté (les essais ouvrent plusieurs jeux à la suite).
	if loading_opening:
		get_tree().paused = false
	stop_saves()
	super()

# Le jeu se ferme, le monde vient de finir de revenir en arrière : plus question de passer dans une autre instance.
func leaves_visit(words := "") -> bool:
	return not is_leaving() and super(words)

func _open_saves(id: String) -> void:
	if loading_saves != null:
		loading_saves.abandon()
	loading_saves = null
	if in_test_world():
		return
	var folder: String = catalog.world_folder(id)
	var saves: RefCounted = PauseSaves.Saves.of(folder, id, func() -> Dictionary: return catalog.find_world(id))
	# Un .tmp resté seul reprend d'abord son nom ; tenu par un autre programme : ce monde ne s'ouvrira pas.
	if saves == null or not Catalog.Store.put_back(folder).is_empty():
		return
	saves.point(PauseSaves.Saves.OPENING)
	loading_saves = saves

# Au démarrage : les sauvegardes de partie des mondes supprimés ou partis ailleurs s'en vont. Une liste mal lue, un monde introuvable ou tenu : rien n'est touché.
func _sweep_saves() -> void:
	var known := []
	for each: RefCounted in _shelves().catalogs.values():
		if not each.load_error.is_empty() or not each.unreadable_worlds.is_empty() or (each.get("held") is Array and not each.held.is_empty()) or (each.get("blocked") is Array and not each.blocked.is_empty()):
			return
		for item: Dictionary in each.worlds:
			known.append(item.id)
	var data: String = worlds_index().get_base_dir()
	if real_folders or (on_web and data == "user://"):
		PauseSaves.Saves.sweep(data, known)

func in_test_world() -> bool:
	return kept_catalog != null

func open_test_world() -> void:
	if is_instance_valid(active_world) or not loading_id.is_empty() or in_test_world():
		return
	kept_catalog = catalog
	catalog = load("res://scripts/world/test_catalog.gd").new()
	open_world_loading(catalog.ID)

# 0.1.1.2 (demande de l'utilisateur) : à bout de forces : revenir à l'accueil. Le monde est enregistré.
func _leave_from_death() -> void:
	if not is_instance_valid(active_world) or not active_world.death_open:
		return
	return_to_worlds()
	show_page("home")

# 0.1.3.3 (demande de l'utilisateur) : « Quitter le jeu » ramène au bureau, l'écran de départ ; sa croix rouge ferme OrbMeka.
# 0.1.3.9 (#237) : sur Windows, le jeu enregistre, puis se ferme pour de bon (leaving.gd).
func quit_game() -> void:
	if leaving != null:
		leaving.begin()
		return
	if is_instance_valid(active_world):
		return_to_worlds()
	leave_to_desk()

# 0.0.7.34 : en jeu, souris pas capturée (inventaire fermé) : message « Cliquez dans le jeu ». Sur le Web, Échap est pris
# par le navigateur pour libérer la souris (le jeu ne le reçoit pas) : la souris libérée ouvre la pause, comme Échap.
# 0.1.2.2 (#420) : sauf si c'est le jeu qui l'a libérée : tout écran qui le fait doit être ici (le cadeau d'un animal manquait).
func _watch_capture() -> void:
	var playing: bool = page == "playing" and is_instance_valid(active_world) and not active_world.inventory_open and not active_world.death_open and not active_world.crafting_open and not active_world.notebook_open and not active_world.brush_open and not active_world.map_open and not active_world.gift_open and not quality_hint.visible
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(click_hint):
		click_hint.visible = playing and not captured and DisplayServer.get_name() != "headless"
	if playing and was_captured and not captured and on_web:
		was_captured = false
		# 0.1.2.6 (#370) : Échap pendant le choix d'une zone (le navigateur libère la souris lui-même) : le panneau revient.
		if active_world.player.picking:
			active_world.player.cancel_corners()
		else:
			pause_game()
		return
	was_captured = playing and captured

# Navigateur : onglet caché ou fermé (pagehide) → sauvegarde, avant que la page ne s'arrête.
func _watch_web_page() -> void:
	if not OS.has_feature("web"):
		return
	web_hide_callback = JavaScriptBridge.create_callback(func(_args: Array): save_left_page())
	var page_window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	page_window.addEventListener("pagehide", web_hide_callback)
	page_window.document.addEventListener("visibilitychange", web_hide_callback)

# 0.1.2.2 (#427) : Web, page quittée. En changeant d'onglet, plusieurs événements se suivent : rien à refaire si la partie n'a
# pas avancé depuis le dernier enregistrement réussi (autosave_time : temps joué depuis).
func save_left_page() -> void:
	if is_instance_valid(active_world) and (active_world.autosave_time > 0.0 or not active_world.save_error.is_empty()):
		active_world.save_now()

# 0.0.7.24 : pause : la dernière image du jeu photographiée une fois (floutée par menu_frozen.gdshader) et la 3D plus
# dessinée tant que la pause dure (mesures Web : le flou de l'écran vivant coûtait 24 ms par image).
func _freeze_world() -> void:
	# 0.0.7.25 : floutée une fois pour toutes : réduite au sixième (comme le flou d'avant).
	# 0.0.9.20 (#327, S5) : dans la carte graphique (frozen_shot.gd) : plus de relecture de l'écran (49 à 80 ms sur la
	# Radeon 610M à chaque pause).
	FrozenShot.drop(frozen_texture)
	frozen_texture = FrozenShot.take(self, get_viewport().get_texture(), 6)
	if frozen_texture == null:
		return
	get_viewport().disable_3d = true

func _unfreeze_world() -> void:
	FrozenShot.drop(frozen_texture)
	frozen_texture = null
	get_viewport().disable_3d = false
func pause_game() -> void:
	if page != "playing" or not is_instance_valid(active_world):
		return
	active_world.close_inventory(false)
	active_world.close_crafting(false)
	active_world.player.release_controls()
	_send_combos(key_combos.release_all())
	# 0.1.1.2 (#415) : « Le jeu continue pendant la pause » : ni arrêt, ni photo ; le monde se voit en direct.
	live_backdrop = pause_continues()
	active_world.menu_open = true
	if not live_backdrop:
		_freeze_world()
		get_tree().paused = true
	_save_for_pause()
	_refresh_pause_choice()
	show_page("pause")

# 0.1.4 (#197, choix de l'utilisateur) : ouvrir le menu Échap n'enregistre que sur « Oui » (ou sur le Web, où tout s'enregistre toujours aussitôt).
func _save_for_pause() -> void:
	if active_world.get("saves") is RefCounted:
		active_world.saves.menu_opens()
	if active_world.autosave_mode == "on" or on_web:
		active_world.save_now(PauseSaves.Saves.PASSING)

# L'interrupteur changé pendant que le menu est ouvert : effet immédiat. Vers la vraie pause, pas de photo (le menu serait
# dessus) : le monde arrêté reste dessiné derrière le voile.
func _apply_pause_choice() -> void:
	if not is_instance_valid(active_world) or not active_world.menu_open:
		return
	live_backdrop = true
	_unfreeze_world()
	get_tree().paused = not pause_continues()
	_update_backdrop()

# À bout de forces derrière le menu : il se ferme et laisse la place à l'écran « À bout de forces… », souris libre.
func _watch_death() -> void:
	if not is_instance_valid(active_world) or not active_world.menu_open or not active_world.death_open or get_tree().paused:
		return
	if not capturing_action.is_empty():
		_cancel_control_capture("")
	cancel_control_steal()
	if layout_pending():
		apply_layout()
	_close_menu()
	if is_instance_valid(active_world.death_button):
		active_world.death_button.grab_focus()

# Le menu laisse la place à la partie (la souris n'est pas encore reprise).
func _close_menu() -> void:
	_unfreeze_world()
	live_backdrop = false
	active_world.player.release_controls()
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	_drop_commands()
	menu_root.hide()
	page = "playing"
	get_tree().paused = false
	active_world.menu_open = false
	if active_world.get("saves") is RefCounted:
		active_world.saves.menu_closes()

func open_history() -> void:
	if is_instance_valid(active_world):
		return
	var file := FileAccess.open(HISTORY_PATH, FileAccess.READ)
	_fill_history(file.get_as_text() if file != null else "L'historique des versions est indisponible.")
	history_scroll.scroll_vertical = 0
	show_page("history")

# 0.0.9.57 (#409) : la page s'ouvrait en 1,6 s : Godot mettait en forme les 350 versions d'un coup. Seules les plus récentes
# sont affichées à l'ouverture (HISTORY_PART lettres environ, coupées entre deux versions) ; la suite s'ajoute dessous, un
# morceau par image, quand le défilement s'en approche. Déjà lu : rien n'est refait.
const HISTORY_PART := 4000

func _history_label() -> RichTextLabel:
	var label := _text_label()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_font_size(label, 17)
	history_box.add_child(label)
	history_labels.append(label)
	return label

func _fill_history(text: String) -> void:
	if text == history_source:
		return
	history_source = text
	history_left.clear()
	var part := ""
	for block in text.split("\n\n"):
		if part.length() >= HISTORY_PART:
			history_left.append(part)
			part = ""
		part = block if part.is_empty() else part + "\n\n" + block
	history_left.append(part)
	for label: RichTextLabel in history_labels.slice(1):
		font_sizes.erase(label)
		label.queue_free()
	history_labels.resize(1)
	history_text.text = history_left.pop_front()

func _continue_history() -> void:
	if page != "history" or history_left.is_empty():
		return
	var bar := history_scroll.get_v_scroll_bar()
	if bar.value + bar.page * 3.0 >= bar.max_value:
		_history_label().text = history_left.pop_front()

var click_hint: Label
var was_captured := false
# Les tests le changent pour imiter le Web.
var on_web := OS.has_feature("web")

# 0.0.9.57 (#409, demande de l'utilisateur : « le chargement en arrière-plan se fait seulement si on ne fait rien ») : une seule
# garde pour tout ce que les menus préparent d'avance (petit monde de l'accueil, modèles d'arbres, plantes et personnages) :
# à l'arrêt dès un clic, une touche, la molette ou une page qui s'ouvre, reprise après QUIET_MS sans rien. Rien n'est perdu :
# ce qui manque est préparé au moment où on en a besoin. En jeu, le monde autour du joueur continue de se construire.
const QUIET_MS := 1000
var _last_action := -QUIET_MS

func note_action() -> void:
	_last_action = Time.get_ticks_msec()

func quiet() -> bool:
	return Time.get_ticks_msec() - _last_action >= QUIET_MS

func _process(_delta: float) -> void:
	var calm := quiet()
	showcase.build_paused = not calm
	_continue_history()
	if not is_leaving():
		_process_loading()
	# 0.0.9.20 (#327, D1) : le code du monde lu en arrière-plan, une fois les premières images affichées.
	if not _world_asked and Engine.get_process_frames() > 2:
		_world_asked = true
		read_world_ahead()
	_update_home_freeze()
	_watch_death()
	_watch_capture()
	# 0.0.7.20 : Paramètres ouverts une fois : les modèles des personnages lus en arrière-plan, un par image,
	# celui du joueur d'abord (avant : tous lus au démarrage de l'accueil).
	if calm and characters_reading and not CharacterPreview.load_next_model(choice_values.get("character", "")):
		characters_reading = false
	# 0.0.7.20 : accueil calme (petit monde fini, pas de partie) : modèles d'arbres préparés d'avance, un par image (PC ;
	# rendu Compatibility : rien, un modèle y prend 50 à 100 ms). Ouvrir un monde arrête tout de suite.
	if calm and not is_instance_valid(active_world) and showcase.is_inside_tree() and showcase.build_queue.is_empty():
		if not trees_read:
			trees_read = true
			TreeParts.read_ahead(Trees.FORMS)
		if not TreeParts.warm_next():
			_warm_plant_icons()

# 0.0.9.54 (optimisation) : à l'accueil calme, les images d'objets faites à partir de l'image d'une plante, une par image : elles
# relisent cette image dans la carte graphique (une image entière d'attente, environ 50 ms sur un PC bon marché). Avant : à la
# première ouverture du carnet et de l'onglet Plantes. Gardées toute la session (item_icons.gd). Seulement une fois le code du
# monde lu (read_world_ahead) : le premier menu n'attend rien.
var plant_icons_left := ["plante_lin", "ronronnelle", "plante_ortie", "plante_herbe"]

func _warm_plant_icons() -> void:
	if plant_icons_left.is_empty() or not world_ready():
		return
	load("res://scripts/items/item_icons.gd").texture(plant_icons_left.pop_front())

func open_world_info() -> void:
	if page != "pause" or not is_instance_valid(active_world):
		return
	info_text.text = active_world.get_world_info_text(DETAIL_LEVELS.find(settings.values.text_detail))
	world_generation_text.text = "" if in_test_world() else "Graine : %d\n" % active_world.terrain_seed + Generation.describe(active_world.generation_options)
	show_page("world_info")

func resume_game() -> void:
	if not page in ["pause", "commands"] or not is_instance_valid(active_world):
		return
	_close_menu()
	# Écran « À bout de forces… » ouvert : la souris reste libre pour son bouton.
	if not active_world.death_open:
		active_world.player.resume_controls()

# --- Panneau de commandes (0.1.2.3, #199, demande de l'utilisateur) : Alt + C, scripts/menus/commands/command_panel.gd ---
# Une page du menu comme la pause (world.menu_open : aucune touche n'arrive au jeu), mais le monde reste dessiné derrière :
# une heure changée se voit tout de suite, même arrêté. Fait à l'ouverture, effacé à la fermeture.
# Ouvert depuis le jeu (Alt + C), ou depuis Paramètres → Commandes : on revient d'où l'on vient.
var commands_panel: Control
# La page de Paramètres d'où l'on vient (settings_place) ; vide : le jeu.
var commands_origin: Dictionary = {}

func toggle_commands() -> void:
	if page == "commands":
		leave_commands()
	else:
		open_commands()

func open_commands() -> void:
	if not page in ["playing", "settings"] or not is_instance_valid(active_world):
		return
	if page == "settings":
		commands_origin = settings_place()
		# Taille des menus ou thème changés à l'instant : le panneau les prend.
		if layout_pending():
			apply_layout()
		_apply_appearance_if_changed()
	else:
		if active_world.death_open or active_world.gift_open:
			return
		commands_origin = {}
		active_world.close_inventory(false)
		active_world.close_crafting(false)
		active_world.close_notebook(false)
		active_world.close_map(false)
		active_world.player.release_controls()
		active_world.menu_open = true
	# Le monde se voit en direct (plus de photo), arrêté ou non selon l'interrupteur.
	_apply_pause_choice()
	_build_commands()
	show_page("commands")

func _build_commands() -> void:
	commands_panel = load("res://scripts/menus/commands/command_panel.gd").new()
	menu_root.add_child(commands_panel)
	commands_panel.setup(self, active_world)

# Première page quittée (flèche, Échap) ou Alt + C : le jeu, ou la même page de Paramètres.
func leave_commands() -> void:
	if page != "commands":
		return
	if commands_origin.is_empty():
		resume_game()
	else:
		return_to_settings(commands_origin)

# --- Réglages du panneau de commandes (0.1.2.4, #199, scripts/world/rules.gd) ---
const Rules = preload("res://scripts/world/rules.gd")
# 0.1.3.10 (#313) : ce qui était ouvert, pour le rapport si le jeu s'arrête d'un coup.
const CrashSign = preload("res://scripts/diagnostic/crash_sign.gd")

# « option » : un réglage du monde qui existe aussi dans Paramètres → Monde ; les autres sont dans rules.gd.
func rule_value(row: Dictionary) -> float:
	return float(catalog.find_world(current_world_id).get(row.option, row.origin)) if row.has("option") else Rules.shown(row)

func set_rule(row: Dictionary, value: float) -> void:
	if row.has("option"):
		set_world_time_option(row.option, str(roundi(value)))
	else:
		Rules.put(row.key, value)
		_rule_moved(row)

# 0.1.2.5 : réglé par le joueur (un outil peut l'être à sa valeur d'origine) ; ↻ : revenir à l'origine.
func rule_changed(row: Dictionary) -> bool:
	return not is_equal_approx(rule_value(row), row.origin) if row.has("option") else Rules.changed(row)

func reset_rule(row: Dictionary) -> void:
	if row.has("option"):
		set_rule(row, row.origin)
		return
	Rules.forget(row.key)
	_rule_moved(row)

# La barre d'usure suit tout de suite, dans la barre d'objets restée à l'écran.
func _rule_moved(row: Dictionary) -> void:
	if row.key.begins_with("usure/") and is_instance_valid(active_world) and is_instance_valid(active_world.inventory):
		active_world.inventory.changed.emit()

# Enregistrés un peu après le dernier changement (command_panel.gd), et toujours en fermant le panneau ou la partie.
func store_rules() -> bool:
	if Rules.unsaved and not current_world_id.is_empty():
		Rules.unsaved = not catalog.set_rules(current_world_id, Rules.stored)
	return not Rules.unsaved

func _drop_commands() -> void:
	# Caché d'abord : un nombre à moitié écrit s'applique en quittant son champ, puis tout s'enregistre.
	if is_instance_valid(commands_panel):
		commands_panel.hide()
		commands_panel.queue_free()
	commands_panel = null
	store_rules()

# Ouvrir › Menus : un écran du jeu (opens : la fonction du monde), ou une page du menu Échap (Paramètres, Informations).
func open_from_commands(opens: String) -> void:
	if page != "commands" or not is_instance_valid(active_world):
		return
	if opens in ["settings", "world_info"]:
		_save_for_pause()
		_refresh_pause_choice()
		show_page("pause")
		if opens == "settings":
			open_pause_settings()
		else:
			open_world_info()
		return
	resume_game()
	active_world.call(opens)

var notebook_button: Button

func open_notebook_from_pause() -> void:
	if not is_instance_valid(active_world):
		return
	resume_game()
	active_world.open_notebook()

func go_home_from_pause() -> void:
	if not is_instance_valid(active_world):
		return
	resume_game()
	active_world.go_home()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	_menu_shortcut(event)

# 0.0.5.10 : raccourcis en combinaison (touches modifiables) : ils arrivent comme des actions.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventAction and event.is_pressed():
		_menu_shortcut(event)

# F1 et F3 par défaut, modifiables depuis 0.0.5.10 (Contrôles → Raccourcis) ; Échap reste réservé.
func _menu_shortcut(event: InputEvent) -> void:
	# Paramètres ouverts depuis la pause comptent comme une page de la partie (F1, F3).
	var in_game_pages := ["playing", "pause", "world_info", "settings", "commands"] if is_instance_valid(active_world) else ["playing", "pause", "world_info"]
	# 0.1.1.1 (#369) : I ou F qui finit une combinaison (R tenu, puis I : une poignée) n'ouvre rien.
	if event is InputEventKey and Controls.YIELDS_TO_COMBOS.any(func(action: String) -> bool: return event.is_action_pressed(action)) and key_combos.in_combo(event):
		return
	# 0.0.7.2 : Inventaire (I par défaut) : ouvre ou ferme l'inventaire pendant la partie.
	if page == "playing" and is_instance_valid(active_world) and event.is_action_pressed("inventory"):
		active_world.toggle_inventory()
		get_viewport().set_input_as_handled()
	elif page == "playing" and is_instance_valid(active_world) and event.is_action_pressed("crafting"):
		active_world.toggle_crafting()
		get_viewport().set_input_as_handled()
	# 0.0.8.28 (#154) : grande carte (O + M par défaut).
	elif page == "playing" and is_instance_valid(active_world) and event.is_action_pressed("map"):
		active_world.toggle_map()
		get_viewport().set_input_as_handled()
	# 0.0.8.16 (#208) : Carnet de route (C par défaut).
	elif page == "playing" and is_instance_valid(active_world) and event.is_action_pressed("notebook"):
		active_world.toggle_notebook()
		get_viewport().set_input_as_handled()
	# 0.1.2.3 (#199) : panneau de commandes (Alt + C par défaut).
	elif page in ["playing", "commands"] and is_instance_valid(active_world) and event.is_action_pressed("commands"):
		toggle_commands()
		get_viewport().set_input_as_handled()
	elif page == "playing" and is_instance_valid(active_world) and not active_world.inventory_open and event.is_action_pressed("go_home"):
		active_world.go_home()
		get_viewport().set_input_as_handled()
	elif page in in_game_pages and event.is_action_pressed("worlds_menu"):
		return_to_worlds()
		get_viewport().set_input_as_handled()
	elif is_instance_valid(active_world) and page in in_game_pages and event.is_action_pressed("world_info_page"):
		if page == "playing":
			pause_game()
		else:
			show_page("pause")
		open_world_info()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_action_pressed("ui_cancel"):
		_cancel_page()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventKey:
		note_action()
	# Choix d'une touche (Contrôles) : le prochain appui, clavier ou souris, est pris en entier.
	if not capturing_action.is_empty():
		_capture_control(event)
		return
	# 0.1.1.3 (#286, #287, #288) : les pages du clavier montrent la touche au lieu de la jouer.
	if _keyboard_event(event):
		get_viewport().set_input_as_handled()
		return
	# 0.0.8.35 : pas de raccourci pendant qu'on écrit (nom d'un repère…). 0.1.2.3 : dans un champ du panneau de commandes, un seul
	# (Alt + C, qui le ferme) ; les autres combinaisons ne font rien.
	var writing := event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit
	if (event is InputEventKey or event is InputEventMouseButton) and not (writing and page != "commands"):
		var changes: Array = key_combos.feed(event, Time.get_ticks_msec())
		_send_combos(changes.filter(func(change: Array) -> bool: return change[0] == "commands" or not change[1]) if writing else changes)
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and wheel_scroll(event):
		get_viewport().set_input_as_handled()
	# Un champ de saisie actif garde Échap pour lui : on le reprend pour quitter la page.
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and get_viewport().gui_get_focus_owner() is LineEdit:
		_cancel_page()
		get_viewport().set_input_as_handled()

# 0.0.7.35 (demande de l'utilisateur) : vitesse de défilement (Contrôles → Souris). Molette sur une zone qui défile (menus,
# listes, inventaire) : le défilement de Godot (un huitième de la zone visible par cran) × la vitesse choisie. Sur une barre
# réglable (curseur, nombre), la molette garde son rôle. Rend true si la molette a fait défiler une zone.
func wheel_scroll(event: InputEventMouseButton) -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	var node: Node = hovered
	while node != null:
		if node is Range and not node is ScrollBar:
			return false
		if node is ScrollContainer and _scroll_by(node, event):
			return true
		node = node.get_parent()
	return false

func _scroll_by(scroll: ScrollContainer, event: InputEventMouseButton) -> bool:
	var bar := scroll.get_v_scroll_bar()
	if scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED or bar == null or bar.max_value - bar.page <= 0.5:
		return false
	var direction := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
	# Déjà en butée dans ce sens : la zone qui contient celle-ci défile à sa place.
	if (direction < 0.0 and bar.value <= 0.0) or (direction > 0.0 and bar.value >= bar.max_value - bar.page - 0.5):
		return false
	var speed := float(settings.values.get("scroll_speed", 100.0)) / 100.0 if settings != null else 1.0
	var factor: float = event.factor if event.factor > 0.0 else 1.0
	bar.value = clampf(bar.value + direction * bar.page / 8.0 * factor * speed, 0.0, bar.max_value - bar.page)
	return true

func _cancel_page() -> void:
	# 0.0.7.23 : pendant le chargement d'un monde, Échap ne fait rien.
	# 0.1.4 (#196) : pareil pendant qu'il revient en arrière.
	if page == "loading" or pause_saves.working != null:
		return
	# 0.0.8.1 (#205) : écran de mort : Échap ne fait rien (bouton « Revenir au départ »).
	if page == "playing" and is_instance_valid(active_world) and active_world.death_open:
		return
	# 0.0.8.39 (demande de l'utilisateur) : Échap ferme la grande carte (retour au jeu), sans mettre en pause.
	if page == "playing" and is_instance_valid(active_world) and active_world.map_open:
		active_world.close_map()
		return
	# 0.0.8.16 (#208) : Échap ferme le Carnet de route (retour au jeu), sans mettre en pause.
	if page == "playing" and is_instance_valid(active_world) and active_world.notebook_open:
		active_world.close_notebook()
		return
	# 0.0.8.5 (#211) : Échap ferme la fabrication (retour au jeu), sans mettre en pause.
	if page == "playing" and is_instance_valid(active_world) and active_world.crafting_open:
		active_world.close_crafting()
		return
	# 0.1.2.6 (#370) : pareil pour le panneau du pinceau.
	if page == "playing" and is_instance_valid(active_world) and active_world.brush_open:
		active_world.close_brush_menu()
		return
	if page == "playing" and is_instance_valid(active_world) and active_world.player.picking:
		active_world.player.cancel_corners()
		return
	# 0.0.7.2 : Échap ferme d'abord l'inventaire ouvert (retour au jeu), sans mettre en pause.
	if page == "playing" and is_instance_valid(active_world) and active_world.inventory_open:
		active_world.close_inventory()
	elif page == "playing":
		pause_game()
	elif page == "commands":
		# 0.1.2.5 (demande de l'utilisateur) : Échap, comme la flèche : quitte le panneau, de n'importe quel dossier (avant : un dossier à la fois).
		leave_commands()
	elif page in ["world_info", PauseSaves.PAGE]:
		show_page("pause")
	elif page == "pause":
		resume_game()
	elif page == "custom_world":
		show_page("create")
	elif page in ["rename", "delete", "world_settings"]:
		cancel_world_action()
	elif page == "developer_confirm":
		open_world_settings_for_pending()
	elif page in ["old_world_confirm", "new_folder", "copies"]:
		show_page("worlds")
	elif page == "copies_question":
		leave_question()
	elif page == "move":
		cancel_world_action()
	elif page == "settings":
		leave_settings()
	elif page == "keyboard_test":
		leave_keyboard_test()
	elif page == "history":
		show_page("home")
	elif page == "create":
		show_page("worlds")
	elif page in ["arrange", "folder_properties"]:
		leave_folder_page()
	elif page == "worlds":
		leave_worlds()
	elif page == "home" and FullScreen.current != null:
		# 0.1.3.11 (#505, demande de l'utilisateur) : à l'accueil, Échap n'a rien à fermer : il sort du plein écran.
		FullScreen.current.leave()

func _notification(what: int) -> void:
	# 0.0.8.13 : jeu fermé pendant l'écran de chargement : les fils de calcul du terrain s'arrêtent d'abord.
	# 0.0.9.54 : pareil pour la lecture du plan de la graine (le terrain qu'elle remplit reste vivant jusqu'à sa fin).
	if what == NOTIFICATION_PREDELETE:
		_plan_read(true)
		stop_saves()
	if what == NOTIFICATION_PREDELETE and loading_workers != null:
		loading_workers.stop()
		loading_workers = null
	# Fenêtre quittée : les touches tenues ne seront pas relâchées ici.
	# 0.1.1.3 : sur le Web, seulement par WM_WINDOW_FOCUS_OUT.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_send_combos(key_combos.release_all())
		_keyboard_lost()
	# 0.0.5 : partie enregistrée en quittant la fenêtre ou en la fermant (onglet du navigateur compris).
	# 0.1.3.9 (#237) : sur Windows, la croix de la fenêtre passe par leaving.gd, qui enregistre lui-même.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and leaving != null:
		leaving.begin()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(active_world) and not is_leaving():
		store_rules()
		# 0.1.4 (#197) : réglé sur « Non », changer de fenêtre n'enregistre plus rien ; fermer le jeu, si.
		if what == NOTIFICATION_WM_CLOSE_REQUEST or on_web or (active_world.autosave_mode != "off" and not active_world.saves_wait):
			active_world.save_now("" if active_world.saves_wait else PauseSaves.Saves.PASSING)
	# 0.1.2.2 (#427) : sur le Web, seul WM_WINDOW_FOCUS_OUT arrive (autre onglet, autre fenêtre).
	if on_web and what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		save_left_page()
	# Le fond 3D peut être hors de l'arbre pendant une partie : le libérer avec l'application.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(showcase) and not showcase.is_inside_tree():
		showcase.free()

func _build_custom_world(stack: Node) -> void:
	var form := _page(stack,"Monde personnalisé")
	pages.custom_world = _page_root(form)
	var category := _text_label()
	category.text = "Génération du terrain"
	category.theme_type_variation = "OrbSection"
	form.add_child(category)
	var explanation := _text_label()
	explanation.text = "Chaque réglage est une chance par zone de 8 × 8 m (le monde en compte %d : %d × %d), pas un nombre maximum.
Plus à droite : plus fréquent (1 sur 1 : dans chaque zone ; 1 sur 4000 : très rare). Les reliefs peuvent se superposer.
Sous chaque réglage : ce que ça donne à peu près dans le monde." % [Generation.world_zones(), Generation.half_zones() * 2, Generation.half_zones() * 2]
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(explanation)
	for spec in Generation.specs_for(Generation.VERSION):
		var key: String = spec.key
		var title := _text_label()
		title.text = spec.label
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_font_size(title,18)
		form.add_child(title)
		var row := HBoxContainer.new()
		_sep(row,10)
		form.add_child(row)
		var enabled := CheckButton.new()
		enabled.tooltip_text = "Personnaliser cette catégorie" if key in ["low_hills","high_hills"] else "Activer cette catégorie"
		row.add_child(enabled)
		custom_enabled[key] = enabled
		enabled.toggled.connect(func(on: bool):
			custom_draft[key] = (int(spec.default) if spec.default > 0 else Generation.MAX_CHANCE) if on else 0
			_sync_custom_option(key))
		var rare := _text_label()
		rare.text = "1/%d" % Generation.MAX_CHANCE
		row.add_child(rare)
		_size_frequency_endpoint(rare)
		rare.theme_changed.connect(func(): _size_frequency_endpoint(rare))
		var slider := HSlider.new()
		slider.min_value = 1
		slider.max_value = Generation.MAX_CHANCE
		slider.step = 1
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.x = 140
		slider.tooltip_text = spec.label + " : chance par zone de 8 m"
		row.add_child(slider)
		var frequent := _text_label()
		frequent.text = "1/1"
		row.add_child(frequent)
		_size_frequency_endpoint(frequent)
		frequent.theme_changed.connect(func(): _size_frequency_endpoint(frequent))
		var value := _text_label()
		value.theme_type_variation = "OrbNote"
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		form.add_child(value)
		custom_sliders[key] = slider
		custom_labels[key] = value
		var reset := _button("↻",row,func(): reset_custom_option(key))
		_min_size(reset,Vector2(42,0))
		reset.tooltip_text = "Rétablir la valeur par défaut : " + Generation.default_text(key)
		slider.value_changed.connect(func(amount: float):
			custom_draft[key] = Generation.MAX_CHANCE + 1 - int(amount)
			_refresh_custom_labels(key))
	custom_apply_button = _button("Appliquer",form,func():
		custom_generation = {} if custom_draft == Generation.defaults() else custom_draft.duplicate(true)
		show_page("create"))
	_button("Génération standard",form,func():
		custom_generation = {}
		show_page("create"))
	_button("Annuler",form,func(): show_page("create"))

func open_custom_world() -> void:
	custom_draft = Generation.defaults() if custom_generation.is_empty() else custom_generation.duplicate(true)
	for spec in Generation.specs_for(Generation.VERSION):
		_sync_custom_option(spec.key)
	show_page("custom_world")

func _update_custom_label(key: String) -> void:
	var n: int = custom_draft[key]
	var current := "Dans chaque zone" if n == 1 else Generation.estimate_text(key, n, int(custom_draft.get("version", Generation.VERSION)))
	if n == 0:
		current = "Jamais"
		if key in ["low_hills","high_hills"] and int(custom_draft.get("version", Generation.VERSION)) < 2:
			current = "Relief continu standard" if custom_draft.low_hills == 0 and custom_draft.high_hills == 0 else "Cette catégorie n’est pas générée"
	# 0.0.5.17 : pour les déserts, aussi la part totale du sol (les trois tailles ensemble).
	if key.ends_with("deserts"):
		current += "\nTous les déserts ensemble : environ %d %% du sol" % roundi(Generation.desert_share(custom_draft) * 100.0)
	custom_labels[key].text = current + "\nValeur par défaut : " + Generation.default_text(key)

func _size_frequency_endpoint(label: RichTextLabel) -> void:
	var font := label.get_theme_font("normal_font")
	var font_size := label.get_theme_font_size("normal_font_size")
	label.custom_minimum_size.x = ceilf(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+2.0

func _sync_custom_option(key: String) -> void:
	var n: int = custom_draft[key]
	custom_sliders[key].set_value_no_signal(Generation.MAX_CHANCE + 1 - (n if n > 0 else Generation.MAX_CHANCE))
	custom_sliders[key].editable = n > 0
	custom_enabled[key].set_pressed_no_signal(n > 0)
	_refresh_custom_labels(key)

# Texte sous un réglage ; les déserts se mettent à jour ensemble (part totale du sol).
func _refresh_custom_labels(key: String) -> void:
	var keys: Array = [key]
	if key.ends_with("deserts"):
		keys = ["small_deserts", "medium_deserts", "large_deserts"].filter(func(each): return custom_draft.has(each))
	elif key in ["low_hills", "high_hills"]:
		keys = ["low_hills", "high_hills"]
	for each in keys:
		_update_custom_label(each)

func reset_custom_option(key: String) -> void:
	for spec in Generation.specs_for(Generation.VERSION):
		if spec.key == key:
			custom_draft[key] = spec.default
			_sync_custom_option(key)
			return

# --- 0.0.9.20 (#327, idée D3 du chantier d'optimisation) : l'accueil en image figée, en qualité Performance (et Ultra
# performance) et sur le Web seulement. Le petit monde derrière les menus (553 000 triangles, quelle que soit la qualité :
# 28 images par seconde à l'accueil sur la Radeon 610M en Performance, contre 42 en jeu) est dessiné une fois, fini, dans
# une vue à part (même monde, même ciel, même caméra), puis la 3D s'arrête : seuls les menus sont redessinés. En Équilibré,
# seulement sur une carte graphique lente (_measure_home). Ailleurs, la vitrine reste vivante. Rouverte vivante si la fenêtre change de taille, refigée ensuite.
var _world_asked := false
const HOME_FREEZE_WAIT := 12
var home_frozen: TextureRect
var _home_freeze_view: SubViewport
var _home_built_frames := 0

func home_freeze_wanted() -> bool:
	if under_start or is_instance_valid(active_world) or not is_instance_valid(showcase) or not showcase.is_inside_tree():
		return false
	var quality := str(settings.values.get("quality", ""))
	return OS.has_feature("web") or quality in ["ultra", "performance"] or (quality == "balanced" and home_slow)

# 0.0.9.56 (#407) : en Équilibré aussi, mais seulement si la carte graphique peine : une fois la vitrine finie, son temps
# par image est mesuré HOME_MEASURES fois ; si la médiane dépasse HOME_SLOW_MS (moins de 50 images par seconde), l'accueil
# est figé, et le reste jusqu'à la fermeture du jeu (jamais d'aller-retour). Carte assez rapide : mesurée de nouveau
# seulement après un retour d'un monde ou une fenêtre changée de taille. C'est le temps de la carte graphique, pas le
# nombre d'images par seconde : ni la limite d'images ni un processeur occupé ne trompent la mesure.
const HOME_SLOW_MS := 20.0
const HOME_MEASURES := 30
var home_slow := false
var _home_measuring := false
var _home_judged := false
var _home_times := PackedFloat32Array()

func _measure_home() -> void:
	if is_instance_valid(active_world) or not is_instance_valid(showcase) or not showcase.is_inside_tree():
		_stop_home_measure()
		_home_judged = false
		return
	if home_slow or _home_judged or OS.has_feature("web") or str(settings.values.get("quality", "")) != "balanced" or not showcase.build_queue.is_empty():
		return
	var screen := get_viewport().get_viewport_rid()
	if not _home_measuring:
		_home_measuring = true
		_home_times.clear()
		RenderingServer.viewport_set_measure_render_time(screen, true)
		return
	var time := RenderingServer.viewport_get_measured_render_time_gpu(screen)
	# 0 : rien de dessiné (fenêtre réduite) ou pas encore de réponse de la carte graphique.
	if time > 0.0:
		_home_times.append(time)
	if _home_times.size() >= HOME_FREEZE_WAIT + HOME_MEASURES:
		_home_judged = true
		home_slow = home_too_slow(_home_times.slice(HOME_FREEZE_WAIT))

# La médiane : quelques images lentes (un shader préparé, un autre programme) ne décident de rien.
static func home_too_slow(times: PackedFloat32Array) -> bool:
	var sorted := times.duplicate()
	sorted.sort()
	return not sorted.is_empty() and sorted[sorted.size() / 2] > HOME_SLOW_MS

func _stop_home_measure() -> void:
	if _home_measuring:
		_home_measuring = false
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)

func _update_home_freeze() -> void:
	_measure_home()
	if not home_freeze_wanted():
		_home_built_frames = 0
		if is_instance_valid(home_frozen):
			unfreeze_home()
		return
	if is_instance_valid(home_frozen) or not showcase.build_queue.is_empty():
		return
	_home_built_frames += 1
	if _home_built_frames >= HOME_FREEZE_WAIT:
		freeze_home()

func freeze_home() -> void:
	if is_instance_valid(home_frozen) or showcase.camera == null:
		return
	var screen := get_viewport()
	var view := SubViewport.new()
	view.name = "AccueilFige"
	# 0.0.9.56 : la vraie taille de la fenêtre, en points de l'écran (avant : celle des menus, 1280 × 720 agrandis : image floue).
	view.size = get_window().size
	view.world_3d = screen.find_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.msaa_3d = screen.msaa_3d
	view.screen_space_aa = screen.screen_space_aa
	view.use_taa = screen.use_taa
	view.scaling_3d_mode = screen.scaling_3d_mode
	view.scaling_3d_scale = screen.scaling_3d_scale
	view.positional_shadow_atlas_size = screen.positional_shadow_atlas_size
	var eye := Camera3D.new()
	eye.fov = showcase.camera.fov
	eye.near = showcase.camera.near
	eye.far = showcase.camera.far
	eye.transform = showcase.camera.global_transform
	eye.attributes = showcase.camera.attributes
	eye.environment = showcase.camera.environment
	view.add_child(eye)
	add_child(view)
	eye.make_current()
	_home_freeze_view = view
	home_frozen = TextureRect.new()
	home_frozen.name = "AccueilImage"
	home_frozen.texture = view.get_texture()
	home_frozen.stretch_mode = TextureRect.STRETCH_SCALE
	home_frozen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_frozen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_frozen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(home_frozen)
	move_child(home_frozen, 0)
	# La vue est dessinée à l'image suivante (avant l'écran) : la 3D de l'écran s'arrête dans la même image.
	screen.disable_3d = true
	showcase.process_mode = Node.PROCESS_MODE_DISABLED

func unfreeze_home() -> void:
	if is_instance_valid(home_frozen):
		home_frozen.queue_free()
	if is_instance_valid(_home_freeze_view):
		_home_freeze_view.queue_free()
	home_frozen = null
	_home_freeze_view = null
	_home_built_frames = 0
	if is_instance_valid(showcase):
		showcase.process_mode = Node.PROCESS_MODE_INHERIT
	if not is_instance_valid(active_world) or not get_tree().paused:
		get_viewport().disable_3d = false

func _home_window_resized() -> void:
	_stop_home_measure()
	_home_judged = false
	if is_instance_valid(home_frozen):
		unfreeze_home()
