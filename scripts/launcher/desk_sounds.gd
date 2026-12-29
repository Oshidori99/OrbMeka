extends Node
# Les sons des boutons d'OrbMeka Bureau (0.1.3.10, #447) : survol, clic et retour, les mêmes que dans les menus du jeu (menu_sounds.gd), avec leur volume à eux
# (Paramètres d'OrbMeka Bureau). Posé par start_screen.gd avant ses boutons : tous ceux de cet écran et de ses pages sont branchés tout seuls. Il ne lit rien
# du jeu (game_sounds.gd fabrique et prépare bien plus de sons) : seulement trois petits fichiers, une fois l'écran affiché.
const SOUNDS := {
	"hover": "res://assets/sounds/effets/menus/menu_survol_1.ogg",
	"click": "res://assets/sounds/effets/menus/menu_clic_1.ogg",
	"back": "res://assets/sounds/effets/menus/menu_retour_1.ogg",
}
const BACK := ["Retour", "Annuler", "Fermer"]
const DESK_OPTIONS := "res://scripts/launcher/desk_options.gd"
# Les premières images de l'écran d'abord.
const AFTER_FRAMES := 2
const MOST_MS := 400
# Survolé en passant, ou en défilant : rien (#501, demande de l'utilisateur). La souris doit rester ce temps-là sur le même bouton.
const HOVER_S := 0.15

var players := {}
var volume := 0.0
# Les derniers sons joués, pour les essais.
var played := []
var _frames := 0
var _clicked := -1
var _hovered := Vector2.INF
# Le bouton sous la souris, qui n'a pas encore sonné.
var _over: BaseButton
var _wait := Timer.new()

func _init() -> void:
	name = "DeskSounds"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_wait.one_shot = true
	_wait.wait_time = HOVER_S
	_wait.timeout.connect(_stayed)
	add_child(_wait)

func _enter_tree() -> void:
	get_tree().node_added.connect(_added)

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_added)
	_forget()

func _process(_delta: float) -> void:
	_frames += 1
	if _frames <= AFTER_FRAMES:
		return
	set_process(false)
	var options: GDScript = load(DESK_OPTIONS)
	for sound: String in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = load(SOUNDS[sound])
		add_child(player)
		players[sound] = player
	set_volume(options.volume())

# En pour cent ; 0 : muet.
func set_volume(percent: float) -> void:
	volume = clampf(percent, 0.0, 100.0)
	for player: AudioStreamPlayer in players.values():
		player.volume_db = linear_to_db(maxf(volume, 0.01) / 100.0)

func play(sound: String) -> void:
	if volume <= 0.0 or not players.has(sound):
		return
	played.append(sound)
	if played.size() > 20:
		played.pop_front()
	players[sound].play()

func sounding() -> bool:
	return players.values().any(func(player: AudioStreamPlayer) -> bool: return player.playing)

# Avant de fermer le programme : un son coupé en route par le moteur laisse des erreurs dans son journal. Ils durent un dixième de seconde.
func finish() -> void:
	var start := Time.get_ticks_msec()
	while sounding() and Time.get_ticks_msec() - start < MOST_MS:
		await get_tree().process_frame
	# Le moteur ne les lâche qu'un peu après.
	await get_tree().create_timer(0.1).timeout

func _added(node: Node) -> void:
	if node is BaseButton and get_parent().is_ancestor_of(node):
		attach(node)

# Une seule fois par bouton : il peut quitter l'écran et y revenir, ou une page le demander aussi (attach_sound).
func attach(button: BaseButton) -> void:
	if button.pressed.is_connected(press):
		return
	button.mouse_entered.connect(_entered.bind(button))
	button.mouse_exited.connect(_forget)
	button.pressed.connect(press.bind(button))

# Une liste refaite, ou qui défile, sous une souris qui ne bouge pas : rien.
func _entered(button: BaseButton) -> void:
	var at := get_viewport().get_mouse_position()
	if not button.disabled and at != _hovered:
		_hovered = at
		_over = button
		_wait.start()

func _forget() -> void:
	_over = null
	_wait.stop()

func _stayed() -> void:
	if is_instance_valid(_over) and _over.is_visible_in_tree() and not _over.disabled:
		play("hover")
	_over = null

# Aussi demandé par la croix du bureau, avant de fermer. Un clic qui en déclenche un autre dans la même image n'a qu'un son.
func press(button: BaseButton) -> void:
	var now := Engine.get_process_frames()
	_forget()
	if now != _clicked:
		_clicked = now
		play("back" if goes_back(button) else "click")

# « ← » et la croix : leur nom est au survol.
static func goes_back(button: BaseButton) -> bool:
	var words: String = button.text if button is Button and button.text.length() > 1 else button.tooltip_text
	return BACK.any(func(start: String) -> bool: return words.begins_with(start))
