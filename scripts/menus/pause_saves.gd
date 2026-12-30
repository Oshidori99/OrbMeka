extends Node
# Le menu Échap (0.1.4, #196, demande de l'utilisateur) : « Sauvegarder », « Sauvegarder et quitter », « Quitter sans sauvegarder », et depuis quand le monde est
# enregistré. Quitter ramène à l'accueil. Les sauvegardes elles-mêmes : scripts/world/session_saves.gd ; fermer le monde : app.gd (_leave_world).
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Saves = preload("res://scripts/world/session_saves.gd")
const TrashBin = preload("res://scripts/launcher/trash_bin.gd")
const PAGE := "quit_unsaved"
# « il y a 4 min » : relu de temps en temps, seulement tant que le menu est ouvert ; rien à chaque image.
const AGAIN := 15.0
const NOT_SAVED := "Pas enregistré. %s"
const GONE_FOR_GOOD := "%s pour de bon."

var app: Control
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
var _world_id := ""
var _gone := 0
# La sauvegarde où le monde reviendra ; {} : celle qui est sur le disque (pas de sauvegardes de la partie ici).
var chosen := {}
var _timer: Timer

# --- Le menu Échap ---

func build(page: Node) -> void:
	save_button = _line("Sauvegarder", "pause_sauvegarder", page, save)
	save_leave_button = _line("Sauvegarder et quitter", "pause_sauvegarder_quitter", page, save_and_leave)
	leave_button = _line("Quitter sans sauvegarder", "pause_quitter_sans", page, open_page)
	last_label = app._text_label()
	last_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last_label.theme_type_variation = "OrbNote"
	page.add_child(last_label)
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
	for each: Control in [save_button, save_leave_button, leave_button, last_label]:
		each.visible = kept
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
	chosen = {}
	var kept := []
	if world.saves != null:
		world.saves.settle()
		# La dernière n'a pas pu se copier (un antivirus) : essayée une fois de plus ; le monde n'a pas changé depuis.
		if world.saves.failed:
			world.saves.point(Saves.PASSING)
			world.saves.settle()
		if not world.saves.failed:
			kept = world.saves.saves.duplicate()
	for each in rows.get_children():
		rows.remove_child(each)
		each.queue_free()
	kept.reverse()
	var group := ButtonGroup.new()
	for save: Dictionary in kept:
		var button: Button = app._button(_words(save, kept), rows, _choose.bind(save))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Une seule : rien à choisir.
	rows.visible = kept.size() > 1
	back_to.visible = kept.size() > 1
	if not kept.is_empty():
		_choose(kept[0])
	else:
		message.text = _lost(world.saved_instant)
		note.text = "Le monde revient à cette sauvegarde." if world.saved_instant > 0.0 else "Le monde revient comme à son ouverture."
	confirm_button.show()
	cancel_button.show()
	bar.hide()
	app.show_page(PAGE)
	cancel_button.grab_focus()

static func _lost(since: float) -> String:
	return "Ce que tu as fait depuis la dernière sauvegarde (%s) est perdu." % Saves.ago(since) if since > 0.0 else "Ce que tu as fait depuis l'ouverture du monde est perdu."

static func _words(save: Dictionary, kept: Array) -> String:
	var words := "%s · %s" % [Saves.hour(save), Saves.ago(float(save.instant))]
	if save.genre == Saves.OPENING:
		return words + " · à l'ouverture"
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
	if save.genre == Saves.OPENING:
		message.text = "Tout ce que tu as fait depuis l'ouverture du monde (%s) est perdu." % Saves.ago(float(save.instant))
	else:
		message.text = "Ce que tu as fait depuis %s (%s) est perdu." % [Saves.hour(save), Saves.ago(float(save.instant))]
	note.visible = gone > 0
	if gone > 0:
		note.text = ("1 sauvegarde supprimée. " if gone == 1 else "%d sauvegardes supprimées. " % gone) + (TrashBin.question(TrashBin.SAVE, gone) if TrashBin.takes(saves.data) else GONE_FOR_GOOD % ("Elle l'est" if gone == 1 else "Elles le sont"))

# Le monde se ferme d'abord, sans rien écrire ; ensuite seulement ses fichiers reviennent en arrière.
func leave() -> void:
	var saves: RefCounted = app.active_world.saves
	# La liste a changé depuis (rien ne devrait) : la montrer de nouveau, plutôt que revenir ailleurs que promis.
	if saves != null and not chosen.is_empty():
		saves.settle()
		if not chosen in saves.saves or saves.newer_than(chosen).size() != _gone:
			open_page()
			return
	_world_id = app.current_world_id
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
	app.read_worlds_again()
	# Ouvert par un raccourci (#451) : c'est dit dans l'instance d'où l'on venait.
	if not words.is_empty() and app.leaves_visit(words):
		return
	if words.is_empty():
		app.show_page("home")
	else:
		app._show_worlds(_world_id, words)
