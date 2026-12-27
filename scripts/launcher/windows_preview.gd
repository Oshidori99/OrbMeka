extends PanelContainer
# Sur le Web (0.1.3.6, demande de l'utilisateur) : les vrais menus de la version Windows, à regarder : la même page que sur Windows, remplie d'exemples,
# sous un bandeau qui dit qu'elle n'existe que là, avec de quoi la télécharger. Rien ne se lit ni ne s'écrit : chaque bouton répond « Seulement sur
# Windows ». Une page qui s'y prête a « examples » (au lieu de lire le disque) et « filled » (appelé quand elle est remplie). Lu au premier clic.
const Launcher = preload("res://scripts/menus/launcher.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const STORAGE := "res://scripts/launcher/storage_page.gd"
const TITLE := "Aperçu avec des exemples : seulement sur Windows"
# À quoi sert chaque page.
const WHY := {
	"instances": "Plusieurs jeux séparés, chacun avec ses mondes, ses réglages et sa version.",
	"trash": "Un monde supprimé peut en revenir. Ici, dans le navigateur, il est effacé pour toujours.",
	"repair": "« Réparer » remet en ordre les mondes et les instances, sans rien effacer.",
	"start": "La place que prend chaque chose, et de quoi en libérer.",
	"crash": "Si le jeu s'arrête d'un coup, son rapport est ici.",
}
const DAY := 86400

# Seule porte vers le navigateur ; les tests la remplacent.
var open_address := func(address: String) -> Error: return OS.shell_open(address)
var title: Label
var why: Label
var download: Button
var _id := ""

func _ready() -> void:
	name = "WindowsPreview"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	add_child(line)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	title = _label(words)
	why = _label(words)
	download = Button.new()
	download.text = "Télécharger pour Windows"
	download.icon = MenuImages.texture("launcher_telecharger")
	download.add_theme_constant_override("icon_max_width", 26)
	download.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	download.custom_minimum_size = Vector2(250, 44)
	download.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	download.pressed.connect(_download)
	line.add_child(download)

func _label(parent: Node) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	parent.add_child(label)
	return label

func use_theme(made: Theme, mode: String, note_size: int) -> void:
	theme = made
	var colors := LauncherTheme.palette(mode)
	var box := StyleBoxFlat.new()
	box.bg_color = colors.chosen
	box.border_color = colors.chosen_edge
	box.border_width_bottom = 2
	box.set_content_margin_all(8)
	box.content_margin_left = 22
	box.content_margin_right = 22
	add_theme_stylebox_override("panel", box)
	title.add_theme_font_size_override("font_size", roundi(note_size * 1.15))
	why.add_theme_font_size_override("font_size", roundi(note_size * 0.9))

func show_for(id: String) -> void:
	_id = id
	title.text = TITLE
	why.text = WHY[id]

# L'adresse s'affiche : un navigateur peut bloquer la page sans le dire au jeu.
func _download() -> void:
	open_address.call(Launcher.DOWNLOADS)
	why.text = "Rien ne s'ouvre ? " + Launcher.DOWNLOADS

# Ces boutons ne font plus rien d'autre que le dire (et leur son) ; free : ceux qui marchent (retour, engrenage, croix).
func hold(page: Control, free: Array) -> void:
	for button: BaseButton in page.find_children("*", "BaseButton", true, false):
		if button in free or button.has_meta("held"):
			continue
		button.set_meta("held", true)
		for event: Signal in [button.pressed, button.toggled]:
			for each: Dictionary in event.get_connections():
				if each.callable.get_object() is Control:
					event.disconnect(each.callable)
		var tip: String = button.tooltip_text if not button.tooltip_text.is_empty() else (button.text if button is Button else "")
		# Une carte à lire (« Réparer »), pas un bouton.
		if tip.is_empty():
			continue
		button.pressed.connect(func() -> void:
			title.text = "« %s » : seulement sur Windows" % tip.get_slice("\n", 0)
			# Un choix (le nombre de jours) reste sur celui d'avant.
			if button.toggle_mode and page.has_method("open"):
				page.open.call_deferred())

# --- Les exemples ---

# Par page ; « _options » : les paramètres de cette application (start_screen.gd : OPTION_PAGES).
static func examples() -> Dictionary:
	return {"trash": _trash(), "instances": _instances(), "repair_options": _repair(), "start_options": load(STORAGE).example()}

static func _instances() -> Array:
	var version := Launcher.current_version()
	return [
		{"path": "", "name": "Anciennes versions du jeu", "depth": 0, "folder": false, "version": "0.1.3.5", "worlds": 5, "numbers": [1, 3, false], "here": false, "mine": false},
		{"path": "exemple/Mon jeu", "name": "Mon jeu", "depth": 0, "folder": false, "version": version, "worlds": 4, "numbers": [1, 3, false], "here": true, "mine": true},
		{"path": "exemple/Famille", "name": "Dossier d'exemple", "depth": 0, "folder": true, "count": 1},
		{"path": "exemple/Famille/Exemple", "name": "Instance d'exemple", "depth": 1, "folder": false, "version": version, "worlds": 2, "numbers": [1, 3, false], "here": false, "mine": false},
	]

# « Réparer » (repair_page.gd) : une fiche, des copies mal placées et une instance réparables, et une chose seulement dite.
static func _repair() -> Array:
	return [
		["Mon jeu", "base", "La fiche du monde « Monde d'exemple » est abîmée.", "Elle est refaite d'après la liste des mondes.", true],
		["Mon jeu", "update", "Les copies de ses mondes sont encore à leur ancienne place.", "Elles vont dans « copie-des-mondes ».", true],
		["Instance d'exemple", "note", "Le launcher ne la reconnaît plus.", "Elle revient, dans la version du jeu %s." % Launcher.current_version(), true],
		["Instance d'exemple", "lost", "Le dossier du monde « Un autre exemple » n'est plus là.", "S'il a été déplacé, remets-le à sa place.", false],
	].map(func(each: Array) -> Dictionary: return {"id": "%s|%s|" % [each[0], each[1]], "where": each[0], "kind": "update" if each[1] == "update" else "broken", "words": each[2], "why": each[3], "can": each[4]})

static func _trash() -> Array:
	var today := int(Time.get_unix_time_from_system())
	return [
		{"kind": "monde", "name": "Monde d'exemple", "from": "Mon jeu › En famille", "ago": 1, "size": 48 * 1048576},
		{"kind": "instance", "name": "Instance d'exemple", "from": "", "ago": 12, "size": 212 * 1048576},
		{"kind": "monde", "name": "Un autre exemple", "from": "Mon jeu", "ago": 41, "size": 9 * 1048576},
	].map(func(each: Dictionary) -> Dictionary: return {"id": each.name, "kind": each.kind, "name": each.name, "date": today - each.ago * DAY, "size": each.size, "from": each.from,
		"version": Launcher.current_version(), "days_left": 60 - each.ago, "announced": false, "damaged": false})
