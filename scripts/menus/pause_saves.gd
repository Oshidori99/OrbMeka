extends Node
# Le menu Échap (0.1.4, #196, demande de l'utilisateur) : « Sauvegarder », « Sauvegarder et quitter », « Quitter sans sauvegarder », et depuis quand le monde est
# enregistré. Quitter ramène à l'accueil. Les sauvegardes elles-mêmes : scripts/world/session_saves.gd ; fermer le monde : app.gd (_leave_world).
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Saves = preload("res://scripts/world/session_saves.gd")
const TrashBin = preload("res://scripts/launcher/trash_bin.gd")
const PAGE := "quit_unsaved"
# « il y a 4 min » : relu de temps en temps, seulement tant que le menu est ouvert ; rien à chaque image.
const AGAIN := 15.0
const SPOILED := "Une sauvegarde abîmée a été enlevée. "
const SPOILED_MANY := "%d sauvegardes abîmées ont été enlevées. "
const NOT_SAVED := "Pas enregistré. %s"

var app: Control
var group: VBoxContainer
var save_button: Button
var save_leave_button: Button
var leave_button: Button
var last_label: RichTextLabel
var message: RichTextLabel
var back_to: RichTextLabel
var rows: VBoxContainer
var note: RichTextLabel
var confirm_button: Button
var cancel_button: Button
var bar: ProgressBar
# Le monde est fermé et revient en arrière : rien d'autre ne se fait (app.gd : _cancel_page).
var working: RefCounted
# Pourquoi le monde n'est pas revenu en arrière ; "" : il l'est. Le jeu qui se ferme pendant ce temps le dit d'abord (leaving.gd).
var went_wrong := ""
var _world_id := ""
var _gone := 0
# La sauvegarde où le monde reviendra ; {} : celle qui est sur le disque (pas de sauvegardes de la partie ici).
var chosen := {}
var _spoiled := ""
# Ses sauvegardes se relisent, dans le fil : la page est déjà là.
var _looking := false
var _timer: Timer

# --- Le menu Échap ---

func build(page: Node) -> void:
	# Serrés : le menu tient en entier dans une fenêtre de 1280 × 720, même en Créatif.
	group = VBoxContainer.new()
	app._sep(group, 8)
	page.add_child(group)
	save_button = _line("Sauvegarder", "pause_sauvegarder", group, save)
	save_leave_button = _line("Sauvegarder et quitter", "pause_sauvegarder_quitter", group, save_and_leave)
	leave_button = _line("Quitter sans sauvegarder", "pause_quitter_sans", group, open_page)
	last_label = app._text_label()
	last_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last_label.theme_type_variation = "OrbNote"
	group.add_child(last_label)
	_timer = Timer.new()
	_timer.wait_time = AGAIN
	_timer.timeout.connect(_say_last)
	add_child(_timer)

func _line(words: String, image: String, parent: Node, action: Callable) -> Button:
	var button: Button = app._button(words, parent, action)
	app._put_icon(button, MenuImages.texture(image))
	return button

# Le menu Échap s'ouvre. Dans le monde de test, rien ne s'enregistre : un seul bouton, pour en sortir (app.gd : pause_leave_button).
func opened() -> void:
	var kept: bool = not app.in_test_world()
	group.visible = kept
	app.pause_leave_button.visible = not kept
	_say_last()
	_timer.start()

func _say_last(failed := false) -> void:
	var world: Node = app.active_world if is_instance_valid(app.active_world) else null
	if world == null or app.page != "pause":
		_timer.stop()
		return
	if failed or not world.save_error.is_empty():
		last_label.text = NOT_SAVED % world.save_error
	elif world.saved_instant <= 0.0:
		last_label.text = "Pas encore sauvegardé dans cette partie"
	else:
		last_label.text = "Dernière sauvegarde : " + Saves.ago(world.saved_instant)

func save() -> void:
	_save(Saves.ASKED)

func _save(kind: String) -> bool:
	# Ses règles d'abord (monde.json) : la sauvegarde les prend aussi.
	var ruled: bool = app.store_rules()
	var saved: bool = app.active_world.save_now(kind) and ruled
	_say_last(not saved)
	return saved

# Pas enregistré : on reste ici, et c'est dit. Rien ne se perd sans que le joueur le choisisse.
func save_and_leave() -> void:
	if _save(""):
		app._leave_world(false)
		app.show_page("home")

# --- « Quitter sans sauvegarder » ---

func build_page(stack: Node) -> void:
	var page: Control = app._page(stack, "Quitter sans sauvegarder")
	app.pages[PAGE] = app._page_root(page)
	message = _text(page)
	back_to = _text(page)
	back_to.text = "Revenir à :"
	rows = VBoxContainer.new()
	app._sep(rows, 6)
	page.add_child(rows)
	note = _text(page)
	note.theme_type_variation = "OrbNote"
	confirm_button = _line("Quitter sans sauvegarder", "pause_quitter_sans", page, leave)
	cancel_button = app._button("Annuler", page, func() -> void: app.show_page("pause"))
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	page.add_child(bar)
	set_process(false)

func _text(parent: Node) -> RichTextLabel:
	var label: RichTextLabel = app._text_label()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func open_page() -> void:
	var world: Node = app.active_world
	_spoiled = ""
	if world.saves != null:
		world.saves.settle()
		# La dernière n'a pas pu se copier (un antivirus) : essayée une fois de plus.
		if world.saves.failed:
			world.saves.again()
			world.saves.settle()
		world.saves.look()
		_looking = true
		set_process(true)
	_show_saves()

# Elles sont relues : les abîmées s'en vont, et c'est dit. Vrai : la liste a changé.
func _looked() -> bool:
	_looking = false
	set_process(false)
	var lost: int = app.active_world.saves.drop_spoiled()
	if lost > 0:
		_spoiled = SPOILED if lost == 1 else SPOILED_MANY % lost
		_show_saves()
	return lost > 0

func _show_saves() -> void:
	var world: Node = app.active_world
	chosen = {}
	var kept := []
	if world.saves != null and not world.saves.failed:
		kept = world.saves.saves.duplicate()
	for each in rows.get_children():
		rows.remove_child(each)
		each.queue_free()
	kept.reverse()
	var one := ButtonGroup.new()
	for save: Dictionary in kept:
		var button: Button = app._button(_words(save, kept), rows, _choose.bind(save))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = one
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Une seule : rien à choisir.
	rows.visible = kept.size() > 1
	back_to.visible = kept.size() > 1
	if not kept.is_empty():
		_choose(world.saves.before_menu())
	else:
		message.text = _spoiled + _lost(world.played - world.saved_played, "la dernière sauvegarde" if world.saved_instant > 0.0 else "")
		note.text = "Le monde revient à cette sauvegarde." if world.saved_instant > 0.0 else "Le monde revient comme à son ouverture."
	confirm_button.show()
	cancel_button.show()
	bar.hide()
	app.show_page(PAGE)
	cancel_button.grab_focus()

# Ce qui part, en temps de jeu (sans celui passé dans les menus). since vide : tout, depuis l'ouverture du monde.
static func _lost(seconds: float, since: String) -> String:
	var minutes := floori(seconds / 60.0)
	var time := "moins d'une minute de jeu"
	if minutes >= 60:
		time = "%d h %02d de jeu" % [minutes / 60, minutes % 60]
	elif minutes >= 1:
		time = "%d min de jeu" % minutes
	return "Tu perds toute cette partie : %s." % time if since.is_empty() else "Tu perds %s, depuis %s." % [time, since]

func _words(save: Dictionary, kept: Array) -> String:
	var words := "%s · %s" % [Saves.hour(save), Saves.ago(float(save.instant))]
	if save.genre == Saves.OPENING:
		return words + " · au début de la partie"
	if app.active_world.saves.by_menu(save):
		return words + (" · en ouvrant ce menu" if save.genre == Saves.PASSING else " · pendant ce menu")
	return words + " · la dernière" if save == kept[0] else words

# Revenir à celle-là : les plus récentes ont une corbeille.
func _choose(save: Dictionary) -> void:
	chosen = save
	var saves: RefCounted = app.active_world.saves
	var gone: int = saves.newer_than(save).size()
	_gone = gone
	for index in range(rows.get_child_count()):
		var button: Button = rows.get_child(index)
		button.set_pressed_no_signal(index == gone)
		app._put_icon(button, MenuImages.texture("launcher_corbeille" if index < gone else "reglage_sauvegarde"))
		button.modulate.a = 0.6 if index < gone else 1.0
	var seconds: float = app.active_world.played - float(save.jeu)
	message.text = _spoiled + "Tu ne perds rien de ce que tu as joué." if saves.menu > 0 and int(save.menu) == saves.menu and seconds < 1.0 else _spoiled + _lost(seconds, "" if save.genre == Saves.OPENING else Saves.hour(save))
	note.visible = gone > 0
	if gone == 0:
		return
	var many := gone > 1
	note.text = "%d sauvegardes supprimées" % gone if many else "1 sauvegarde supprimée"
	if not TrashBin.takes(saves.data):
		note.text += ", pour de bon."
	elif saves.thrown(save).is_empty():
		note.text += ", pareilles à celle-ci." if many else ", pareille à celle-ci."
	else:
		note.text += ". " + TrashBin.question(TrashBin.SAVE, gone)

# Le monde se ferme d'abord, sans rien écrire ; ensuite seulement ses fichiers reviennent en arrière.
func leave() -> void:
	var saves: RefCounted = app.active_world.saves
	# La liste a changé depuis (rien ne devrait) : la montrer de nouveau, plutôt que revenir ailleurs que promis.
	if saves != null and not chosen.is_empty():
		if _looking and _looked():
			return
		saves.settle()
		if not chosen in saves.saves or saves.newer_than(chosen).size() != _gone:
			open_page()
			return
		# Bougé ou échangé dans l'explorateur pendant la partie : dit tant que le monde est ouvert, donc rien n'est perdu.
		saves.folder = app.active_world.save_folder
		var why: String = saves.doubt(app.worlds_index(), chosen)
		if not why.is_empty():
			message.text = why
			return
	_world_id = app.current_world_id
	went_wrong = ""
	app._leave_world(false)
	if saves == null or chosen.is_empty():
		_left("")
	elif not saves.start_back(app.worlds_index(), chosen):
		_left(saves.last_error)
	else:
		working = saves
		message.text = "Un instant…"
		for each: Control in [back_to, rows, note, confirm_button, cancel_button]:
			each.hide()
		bar.value = 0.0
		bar.show()
		app.show_page(PAGE)
		set_process(true)

func _process(_delta: float) -> void:
	if _looking:
		if app.page != PAGE or not is_instance_valid(app.active_world):
			_looking = false
		elif app.active_world.saves.back_ready():
			_looked()
		return
	if working == null:
		set_process(false)
		return
	bar.value = working.back_progress()
	if not working.back_ready():
		return
	set_process(false)
	var saves := working
	working = null
	saves.end_back()
	_left(saves.last_error)

func _left(words: String) -> void:
	went_wrong = words
	app.read_worlds_again()
	# Ouvert par un raccourci (#451) : c'est dit dans l'instance d'où l'on venait.
	if not words.is_empty() and app.leaves_visit(words):
		return
	if words.is_empty():
		app.show_page("home")
	else:
		app._show_worlds(_world_id, words)
