extends Node
# 0.0.8.71 (demande de l'utilisateur) : la musique du jeu, calme et acoustique : « accueil » (les menus), « jour »,
# « nuit » et « grotte » (en partie). Fichiers assets/sounds/musique/<nom>.ogg (tous en CC0 : assets/sounds/CREDITS.txt),
# chargés seulement quand ils jouent (léger, aussi sur le Web) ; bus « Musique » (Paramètres → Son → Volume de la musique).
# - À l'accueil : en boucle.
# - En partie (choix de l'utilisateur) : un morceau joue, puis 1 à 2 minutes sans musique (on entend le monde), puis il
#   reprend. Quand le moment change (le jour tombe, on entre dans une grotte), le morceau en cours s'éteint en douceur et
#   celui du moment arrive peu après ; jamais de coupure nette.
# Un seul lecteur pour toute l'application (of) : les menus et la partie se le partagent.
const FOLDER := "res://assets/sounds/musique/"
const TRACKS := ["accueil", "jour", "nuit", "grotte"]
# Fondus (s) : pour s'éteindre, pour arriver.
const FADE_OUT := 3.0
const FADE_IN := 1.5
# En partie : silence après un morceau (s, au hasard entre les deux), avant le premier morceau, et entre le morceau
# qui s'éteint et celui du nouveau moment.
const PAUSE := Vector2(60.0, 120.0)
const FIRST_WAIT := 8.0
const CHANGE_WAIT := 4.0
# 0.0.8.112 (#318, demande de l'utilisateur) : la musique selon le lieu, le jour (pinède, feuillus, près de l'eau ; la
# grotte et la nuit passent avant, world_survival.gd music_moment). Entre ces moments calmes du jour, pas de coupure : le morceau
# en cours va jusqu'au bout, le nouveau lieu choisit seulement le prochain (après le silence). Un lieu sans morceau
# (fichier absent) joue la musique du jour : le code peut arriver avant les morceaux.
const PLACES := ["jour", "pinede", "feuillus", "eau"]
const PLACE_FALLBACK := "jour"

var wanted := ""
var looping := false
var playing := ""
# Derniers morceaux lancés (pour les tests).
var started: Array = []
var _players: Array = []
var _active := 0
var _pause := 0.0
var _streams := {}

# Le lecteur de musique de l'application : celui d'un parent (les menus), sinon créé ici.
static func of(node: Node) -> Node:
	var at := node
	while at != null:
		var found := at.get_node_or_null("Musique")
		if found != null:
			return found
		at = at.get_parent()
	var made: Node = load("res://scripts/sounds/game_music.gd").new()
	made.name = "Musique"
	node.add_child(made)
	return made

# 0.0.9.52 (optimisation) : la réponse est gardée : la partie la demande à chaque image (ask), et chaque recherche de
# fichier coûtait à elle seule plus que tout le reste de la musique ; les fichiers du jeu ne changent pas en jouant.
static var _known := {}

static func has(track: String) -> bool:
	if not _known.has(track):
		_known[track] = ResourceLoader.exists(FOLDER + track + ".ogg")
	return _known[track]

func _ready() -> void:
	# La musique continue pendant la pause (menu Échap).
	process_mode = Node.PROCESS_MODE_ALWAYS
	load("res://scripts/sounds/game_sounds.gd").setup_buses()
	for index in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = "Musique"
		player.volume_db = -60.0
		player.set_meta("gain", 0.0)
		player.set_meta("wanted", 0.0)
		add_child(player)
		_players.append(player)

# Demande ce morceau (« » : plus de musique). loop : en boucle (l'accueil) ; sinon un morceau, puis un silence.
func ask(track: String, loop: bool = false) -> void:
	if track in PLACES and not has(track):
		track = PLACE_FALLBACK
	if track != "" and not has(track):
		track = ""
	if track == wanted and loop == looping:
		return
	var was_looping := looping
	var calm := gentle(wanted, track) and not loop
	wanted = track
	looping = loop
	if loop:
		_pause = 0.0
	elif was_looping or (playing == "" and not calm):
		# En entrant en partie, ou pendant un silence : le morceau du moment arrive bientôt (un autre lieu du jour :
		# le silence va jusqu'au bout).
		_pause = minf(_pause, FIRST_WAIT) if not was_looping else FIRST_WAIT

func _stream(track: String) -> AudioStream:
	if not _streams.has(track):
		_streams[track] = load(FOLDER + track + ".ogg")
	return _streams[track]

# 0.0.8.73 (demande de l'utilisateur) : un moment peut avoir plusieurs morceaux (<nom>.ogg, <nom>_2.ogg, <nom>_3.ogg…) :
# ils se relaient, l'un après l'autre, à chaque fois que la musique de ce moment reprend.
var last_file := ""
var _turns := {}

# Passer de l'un à l'autre sans couper (deux lieux du jour).
static func gentle(from: String, to: String) -> bool:
	return from in PLACES and to in PLACES

static func pieces(track: String) -> Array:
	var made := []
	if has(track):
		made.append(track)
	for index in range(2, 10):
		if not has("%s_%d" % [track, index]):
			break
		made.append("%s_%d" % [track, index])
	return made

func _next_piece(track: String) -> String:
	var list := pieces(track)
	if list.is_empty():
		return track
	var turn := int(_turns.get(track, -1)) + 1
	_turns[track] = turn
	return list[turn % list.size()]

func _start(track: String) -> void:
	last_file = _next_piece(track)
	var stream := _stream(last_file)
	if stream == null:
		wanted = ""
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = looping
	_active = 1 - _active
	var player: AudioStreamPlayer = _players[_active]
	player.stream = stream
	player.set_meta("gain", 0.0)
	player.set_meta("wanted", 1.0)
	player.volume_db = -60.0
	player.play()
	playing = track
	started.append(track)
	if started.size() > 20:
		started.pop_front()

func _process(delta: float) -> void:
	for player: AudioStreamPlayer in _players:
		var goal := float(player.get_meta("wanted", 0.0))
		var gain := float(player.get_meta("gain", 0.0))
		gain = move_toward(gain, goal, delta / (FADE_IN if goal > gain else FADE_OUT))
		player.set_meta("gain", gain)
		player.volume_db = linear_to_db(maxf(gain, 0.001))
		if gain <= 0.0 and goal <= 0.0 and player.playing:
			player.stop()
	var current: AudioStreamPlayer = _players[_active]
	if playing != "" and (playing == wanted or (not looping and gentle(playing, wanted))):
		# Le morceau du moment joue (ou celui d'un autre lieu du jour : il va jusqu'au bout). Fini (pas en boucle) : un
		# silence avant de reprendre, avec le morceau du moment.
		current.set_meta("wanted", 1.0)
		if not looping and not current.playing:
			playing = ""
			_pause = randf_range(PAUSE.x, PAUSE.y)
		return
	if playing != "":
		# Un autre morceau joue encore : il s'éteint en douceur, puis celui du moment arrive.
		current.set_meta("wanted", 0.0)
		if float(current.get_meta("gain", 0.0)) <= 0.0 or not current.playing:
			playing = ""
			_pause = 0.0 if looping else CHANGE_WAIT
		return
	if wanted == "":
		return
	_pause -= delta
	if _pause <= 0.0:
		_start(wanted)
