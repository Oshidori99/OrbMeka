extends VBoxContainer
# « OrbMeka Bureau » à l'accueil du jeu, sur Windows (0.1.3.9, #237, demande de l'utilisateur). Il est sur ce PC : le bouton l'ouvre. Il n'y est pas : une carte le
# propose, toute seule une fois par PC, puis seulement si on clique sur le bouton. Rien ne se télécharge, et rien n'est demandé à GitHub, sans un clic.
# Pendant le téléchargement, on peut aller sur les autres pages, et même jouer.
const GameDoor = preload("res://scripts/launcher/game_door.gd")
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const NAME := "OrbMeka Bureau"
const OFFER := "Tes instances, tes versions du jeu et la Poubelle, dans un programme à part."
# Sa vraie taille n'est connue qu'une fois GitHub interrogé, donc après le clic.
const ABOUT := "environ 40 Mo"
const READY := NAME + " est prêt."
const NOT_YET := NAME + " n'est pas encore sur GitHub. Réessaie un autre jour."
const TOO_NEW := "Sur ce PC, un " + NAME + " plus récent a rangé les dossiers autrement : ouvre-le depuis Windows, ou reprends-le sur la page d'OrbMeka."
# Ce que dit la petite ligne sous le bouton s'en va tout seul.
const NOTE_MS := 12000
const OPENING := NAME + " s'ouvre…"

var app: Control
var card: PanelContainer
var words: RichTextLabel
var bar: ProgressBar
var yes: Button
var no: Button
var button: Button
var note: RichTextLabel
# "" (le bouton seul), "offer", "work", "failed" ou "done".
var state := ""
# Les essais mettent le leur, sans Internet.
var versions: RefCounted
var thread: Thread
var _worked := false
# « Arrêter » : gardé ici, car refresh et install effacent chacun leur « cancelled » en commençant.
var _stop := false
var _said_at := 0
var _speed := 0.0
var _measured := 0
var _measured_at := 0

func build() -> void:
	name = "DeskOffer"
	app._sep(self, 8)
	card = PanelContainer.new()
	card.theme_type_variation = "OrbInsetDeep"
	add_child(card)
	var column := VBoxContainer.new()
	app._sep(column, 10)
	card.add_child(column)
	var top := HBoxContainer.new()
	app._sep(top, 14)
	column.add_child(top)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture("launcher_bureau")
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	app._min_size(picture, Vector2(76, 76))
	top.add_child(picture)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	app._sep(beside, 4)
	top.add_child(beside)
	var title: RichTextLabel = app._text_label()
	title.text = NAME
	title.theme_type_variation = "OrbSection"
	beside.add_child(title)
	words = app._text_label()
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	beside.add_child(words)
	bar = ProgressBar.new()
	bar.show_percentage = false
	app._min_size(bar, Vector2(0, 18))
	column.add_child(bar)
	var row := HBoxContainer.new()
	app._sep(row, 10)
	column.add_child(row)
	yes = app._button("", row, _say_yes)
	no = app._button("", row, _say_no)
	for each: Button in [yes, no]:
		each.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button = app._button(NAME, self, ask_desk)
	note = app._text_label()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.theme_type_variation = "OrbNote"
	add_child(note)
	_show("")

# L'accueil vient de s'afficher.
func arrive() -> void:
	say("")
	bar.theme = bars()
	if state.is_empty() and GameDoor.offers():
		_show("offer")
		GameDoor.note_offer()

# Le bouton « OrbMeka Bureau ».
func ask_desk() -> void:
	say("")
	if not GameDoor.desk().is_empty():
		_open()
	elif GameDoor.can_install():
		_show("offer")
		yes.grab_focus()
	else:
		say(TOO_NEW)

# Une barre qui avance se voit : la couleur sable des barres de réglage, au lieu du gris du moteur.
func bars() -> Theme:
	var colors := UiTheme.palette(app.settings.values.theme_mode)
	var made := Theme.new()
	made.set_stylebox("background", "ProgressBar", UiTheme._box(colors.field, 6, Color(colors.accent, 0.3), 1, Vector2.ZERO))
	made.set_stylebox("fill", "ProgressBar", UiTheme._box(Color(colors.accent, 0.8), 6, Color.TRANSPARENT, 0, Vector2.ZERO))
	return made

func say(text: String) -> void:
	_said_at = Time.get_ticks_msec()
	note.text = text
	note.visible = not text.is_empty()

func _open() -> void:
	say(OPENING if GameDoor.open_desk() else GameDoor.last_error)

func _show(next: String) -> void:
	state = next
	card.visible = not state.is_empty()
	button.visible = state.is_empty()
	bar.visible = state == "work"
	yes.visible = state != "work"
	no.disabled = false
	match state:
		"offer":
			words.text = OFFER
			_name(yes, "Télécharger (%s)" % _size())
			_name(no, "Plus tard")
		"work":
			_name(no, "Arrêter")
			_show_work()
		"failed":
			words.text = versions.last_error
			_name(yes, "Réessayer")
			_name(no, "Plus tard")
		"done":
			words.text = READY
			_name(yes, "Ouvrir")
			_name(no, "Plus tard")
	app._queue_fit()

func _name(which: Button, text: String) -> void:
	which.text = text
	which.accessibility_name = text

func _size() -> String:
	var known: Array = [] if versions == null else versions.versions.filter(func(item: Dictionary) -> bool: return item.version == versions.latest() and item.size > 0)
	return ABOUT if known.is_empty() else LauncherPage.size_text(known[0].size)

func _say_yes() -> void:
	if state == "done":
		_show("")
		button.grab_focus()
		_open()
	else:
		download()

func _say_no() -> void:
	if state == "work":
		stop()
		return
	_show("")
	button.grab_focus()

# --- Télécharger, dans un fil ---

func busy() -> bool:
	return thread != null

func download() -> void:
	if busy():
		return
	# Installé entre-temps, par exemple à la main.
	if not GameDoor.desk().is_empty():
		_show("done")
		return
	if versions == null:
		versions = Versions.new()
	# Pas le reste du téléchargement d'avant.
	versions.got = 0
	versions.total = 0
	_speed = 0.0
	_measured = 0
	_measured_at = Time.get_ticks_msec()
	_worked = false
	_stop = false
	var again := state == "failed"
	thread = Thread.new()
	thread.start(_work.bind(again))
	_show("work")
	no.grab_focus()

func _work(again: bool) -> void:
	if not versions.refresh(again) or _stop:
		return
	if versions.latest().is_empty():
		versions.last_error = NOT_YET
		return
	_worked = versions.install(versions.latest())

func _process(_delta: float) -> void:
	if note.visible and Time.get_ticks_msec() - _said_at > NOTE_MS:
		say("")
	if not busy():
		return
	if thread.is_alive():
		if _stop:
			versions.cancel()
		_show_work()
		return
	thread.wait_to_finish()
	thread = null
	if _worked:
		GameDoor.note_offer("telecharge")
	_show("done" if _worked else ("offer" if _stop else "failed"))
	if is_visible_in_tree():
		yes.grab_focus()

func _show_work() -> void:
	var now := Time.get_ticks_msec()
	var got: int = versions.got
	if got < _measured:
		_speed = 0.0
		_measured = got
		_measured_at = now
	elif now - _measured_at >= 500:
		var latest := (got - _measured) * 1000.0 / (now - _measured_at)
		_speed = latest if _speed <= 0.0 else lerpf(_speed, latest, 0.25)
		_measured = got
		_measured_at = now
	bar.indeterminate = versions.total <= 0
	bar.max_value = maxf(1.0, versions.total)
	bar.value = got
	words.text = "Je m'arrête…" if _stop else ("Décompression…" if versions.step == "unpack" else LauncherPage.progress_text(got, versions.total, _speed))

# Le jeu se ferme, ou ses menus sont refaits : rien d'à moitié téléchargé ne reste.
func stop() -> void:
	if busy():
		_stop = true
		no.disabled = true
		versions.cancel()

func _exit_tree() -> void:
	if busy():
		_stop = true
		while thread.is_alive():
			versions.cancel()
			OS.delay_msec(10)
		thread.wait_to_finish()
		thread = null
