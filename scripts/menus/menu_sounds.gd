extends Node
# Sons des menus (0.0.4.11, #96) : « hover » : petit toc léger au survol d'un bouton ; « click » : coup sec sur du bois ;
# « back » : le même, plus grave (Retour, Annuler, Fermer). 0.1.2.2 (#293) : de vrais enregistrements CC0
# (assets/sounds/effets/menus/, CREDITS.txt), avant : des bips fabriqués. Volume : Paramètres généraux → Son → Menus (0 = muet).
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const SOUNDS := {"hover": "menu_survol", "click": "menu_clic", "back": "menu_retour"}
# Exemples de Paramètres → Son (0.1.2.2, #290) : un peu moins fort que tout près de soi.
const EXAMPLE_DB := -4.0
const EXAMPLE_FADE := 0.6
var players: Dictionary = {}
var volume := 60.0
# Derniers sons joués (pour les tests) : nom, du plus ancien au plus récent.
var played: Array = []
# Bus des derniers exemples joués (pour les tests).
var examples: Array = []
var _example: AudioStreamPlayer
var _example_end: Tween

func _ready() -> void:
	for sound in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.name = "Sound_" + sound
		player.stream = GameSounds.variants(SOUNDS[sound])[0]
		add_child(player)
		players[sound] = player
	_example = AudioStreamPlayer.new()
	_example.name = "Example"
	add_child(_example)
	set_volume(volume)

func set_volume(percent: float) -> void:
	volume = clampf(percent, 0.0, 100.0)
	for sound in players:
		players[sound].volume_db = linear_to_db(maxf(volume, 0.01) / 100.0)

func play(sound: String) -> void:
	if volume <= 0.0 or not players.has(sound):
		return
	_note(played, sound)
	players[sound].play()

# Un exemple sur le bus de son type ; un seul à la fois. seconds : un extrait (musique), qui s'éteint en douceur.
func play_example(stream: AudioStream, bus: String, seconds := 0.0) -> void:
	_note(examples, bus)
	if _example_end != null:
		_example_end.kill()
	_example.stream = stream
	_example.bus = bus
	_example.volume_db = EXAMPLE_DB
	_example.play()
	if seconds > 0.0:
		_example_end = create_tween()
		_example_end.tween_interval(seconds)
		_example_end.tween_property(_example, "volume_db", -60.0, EXAMPLE_FADE)
		_example_end.tween_callback(_example.stop)

func _note(list: Array, sound: String) -> void:
	list.append(sound)
	if list.size() > 20:
		list.pop_front()

# Branche un bouton : survol (s'il est actif) et appui ; Retour, Annuler et Fermer font le son « back ».
func attach(button: BaseButton) -> void:
	button.mouse_entered.connect(func(): if not button.disabled: play("hover"))
	var text: String = button.text if button is Button else ""
	var sound: String = "back" if ["Retour", "← Retour", "Annuler", "Fermer"].any(func(start: String) -> bool: return text.begins_with(start)) else "click"
	button.pressed.connect(func(): play(sound))
