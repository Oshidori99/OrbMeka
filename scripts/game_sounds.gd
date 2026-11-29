extends Node
# 0.0.8.69 (demande de l'utilisateur : des sons pour tout le jeu, premier lot) : les sons du jeu.
# - Trois bus de son, chacun avec son volume (Paramètres → Son) : « Musique », « Effets » (pas, terrain, coups) et
#   « Ambiance » (eau, feu, grottes). Les sons des menus et des personnages gardent leur propre volume.
# - Chaque son a plusieurs variantes, tirées au hasard, jouées à une hauteur un peu différente à chaque fois : deux pas
#   ne sonnent jamais pareil. Peu de voix à la fois (VOICES) : léger, aussi sur le Web.
# - D'où viennent les sons : des fichiers assets/sounds/effets/<nom>_<n>.ogg (mono ; licences dans
#   assets/sounds/CREDITS.txt) quand ils existent ; sinon le son est fabriqué ici (bruit filtré, petit choc sourd,
#   grains), sans aucun fichier : rien d'un autre jeu.
# Les pas : selon le sol (herbe, terre, sable, pierre, neige, gravier, aiguilles, eau). Les coups de hache et de pioche :
# joués au moment exact de l'impact du geste (world.gd _on_strike, gesture_clock.gd).
const FOLDER := "res://assets/sounds/effets/"
const BUSES := ["Musique", "Effets", "Ambiance"]
const RATE := 22050
const VARIANTS := 4
const VOICES := 10
# Sons fabriqués : durée (s), montée (s), chute (plus grand : plus court), bruit gardé entre « grave » et « aigu » (Hz),
# choc sourd [Hz, force], résonance [Hz, force], grains (petits craquements), force.
const MADE := {
	"pas_herbe": {"s": 0.17, "montee": 0.012, "chute": 22.0, "grave": 500.0, "aigu": 2600.0, "choc": [85.0, 0.25], "force": 0.5},
	"pas_terre": {"s": 0.14, "montee": 0.004, "chute": 30.0, "grave": 140.0, "aigu": 1300.0, "choc": [75.0, 0.55], "force": 0.6},
	"pas_sable": {"s": 0.22, "montee": 0.03, "chute": 16.0, "grave": 1600.0, "aigu": 5200.0, "force": 0.45},
	"pas_pierre": {"s": 0.08, "montee": 0.001, "chute": 55.0, "grave": 500.0, "aigu": 3600.0, "choc": [170.0, 0.6], "force": 0.6},
	"pas_neige": {"s": 0.24, "montee": 0.02, "chute": 14.0, "grave": 700.0, "aigu": 3000.0, "grains": 16, "force": 0.5},
	"pas_gravier": {"s": 0.2, "montee": 0.006, "chute": 18.0, "grave": 1300.0, "aigu": 6500.0, "grains": 26, "force": 0.55},
	"pas_aiguilles": {"s": 0.17, "montee": 0.008, "chute": 22.0, "grave": 900.0, "aigu": 4600.0, "grains": 9, "force": 0.4},
	"pas_eau": {"s": 0.32, "montee": 0.01, "chute": 11.0, "grave": 300.0, "aigu": 2400.0, "bulles": 3, "force": 0.6},
	"saut": {"s": 0.13, "montee": 0.05, "chute": 26.0, "grave": 300.0, "aigu": 1700.0, "force": 0.3},
	"atterrir": {"s": 0.2, "montee": 0.002, "chute": 24.0, "grave": 100.0, "aigu": 900.0, "choc": [65.0, 0.9], "force": 0.7},
	"plouf": {"s": 0.55, "montee": 0.008, "chute": 7.0, "grave": 200.0, "aigu": 3200.0, "bulles": 6, "force": 0.7},
	"creuser_terre": {"s": 0.26, "montee": 0.02, "chute": 15.0, "grave": 200.0, "aigu": 1900.0, "grains": 8, "choc": [70.0, 0.3], "force": 0.6},
	"creuser_sable": {"s": 0.3, "montee": 0.05, "chute": 12.0, "grave": 1500.0, "aigu": 6000.0, "force": 0.5},
	"creuser_gravier": {"s": 0.28, "montee": 0.015, "chute": 13.0, "grave": 1200.0, "aigu": 6500.0, "grains": 34, "force": 0.6},
	"creuser_neige": {"s": 0.28, "montee": 0.03, "chute": 13.0, "grave": 700.0, "aigu": 3200.0, "grains": 20, "force": 0.5},
	"casser_pierre": {"s": 0.3, "montee": 0.001, "chute": 16.0, "grave": 900.0, "aigu": 7000.0, "choc": [210.0, 0.6], "grains": 14, "force": 0.7},
	"poser_terre": {"s": 0.13, "montee": 0.003, "chute": 34.0, "grave": 120.0, "aigu": 1000.0, "choc": [95.0, 0.6], "force": 0.6},
	"poser_sable": {"s": 0.17, "montee": 0.02, "chute": 22.0, "grave": 1100.0, "aigu": 4200.0, "force": 0.45},
	"poser_pierre": {"s": 0.07, "montee": 0.001, "chute": 60.0, "grave": 1200.0, "aigu": 6000.0, "choc": [420.0, 0.7], "force": 0.6},
	"coup_hache": {"s": 0.2, "montee": 0.001, "chute": 28.0, "grave": 500.0, "aigu": 3600.0, "choc": [170.0, 0.8], "note": [520.0, 0.3], "force": 0.8},
	"casser_bois": {"s": 0.22, "montee": 0.001, "chute": 22.0, "grave": 800.0, "aigu": 4200.0, "grains": 6, "note": [390.0, 0.25], "force": 0.7},
	"coup_pioche": {"s": 0.16, "montee": 0.001, "chute": 34.0, "grave": 900.0, "aigu": 7000.0, "choc": [190.0, 0.5], "note": [1300.0, 0.25], "force": 0.75},
	"frapper_pierre": {"s": 0.09, "montee": 0.001, "chute": 50.0, "grave": 700.0, "aigu": 4000.0, "choc": [240.0, 0.7], "force": 0.55},
	"gratter_terre": {"s": 0.2, "montee": 0.015, "chute": 20.0, "grave": 250.0, "aigu": 2200.0, "grains": 7, "force": 0.5},
}
static var _streams := {}

var _voices: Array = []
var _next := 0
# Derniers sons joués (pour les tests), du plus ancien au plus récent.
var played: Array = []

# Les trois bus (créés une fois, sous le bus principal).
static func setup_buses() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, "Master")

# Volumes en pour cent (0 : muet).
static func set_volumes(music: float, effects: float, ambience: float) -> void:
	setup_buses()
	var levels := [music, effects, ambience]
	for index in range(BUSES.size()):
		var bus := AudioServer.get_bus_index(BUSES[index])
		AudioServer.set_bus_mute(bus, float(levels[index]) <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(float(levels[index]), 1.0, 100.0) / 100.0))

static func volume_of(bus_name: String) -> float:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0 or AudioServer.is_bus_mute(bus):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100.0

static func has(sound: String) -> bool:
	return MADE.has(sound) or ResourceLoader.exists(FOLDER + sound + "_1.ogg")

# Vrai : ce son vient de fichiers (sinon il est fabriqué ici).
static func from_files(sound: String) -> bool:
	return ResourceLoader.exists(FOLDER + sound + "_1.ogg")

# Les variantes d'un son : ses fichiers (<nom>_1.ogg, <nom>_2.ogg…) s'ils existent, sinon fabriquées.
static func variants(sound: String) -> Array:
	if _streams.has(sound):
		return _streams[sound]
	var made := []
	for index in range(1, 9):
		var path := "%s%s_%d.ogg" % [FOLDER, sound, index]
		if not ResourceLoader.exists(path):
			break
		made.append(load(path))
	if made.is_empty() and MADE.has(sound):
		for index in range(VARIANTS):
			made.append(make(MADE[sound], hash(sound) + index * 7919))
	_streams[sound] = made
	return made

# Un son fabriqué : du bruit gardé entre deux hauteurs, qui monte vite et retombe ; un choc sourd, une résonance, des
# grains (craquements) ou des bulles (eau) selon la matière.
static func make(spec: Dictionary, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var seconds: float = float(spec.s) * rng.randf_range(0.9, 1.12)
	var length := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(length * 2)
	var rise: float = maxf(float(spec.get("montee", 0.002)), 0.0005)
	var fall: float = float(spec.get("chute", 20.0)) * rng.randf_range(0.9, 1.1)
	var keep_low := 1.0 - exp(-TAU * float(spec.get("aigu", 4000.0)) * rng.randf_range(0.9, 1.1) / RATE)
	var cut_low := 1.0 - exp(-TAU * float(spec.get("grave", 200.0)) / RATE)
	var thump: Array = spec.get("choc", [0.0, 0.0])
	var ring: Array = spec.get("note", [0.0, 0.0])
	var thump_hz: float = float(thump[0]) * rng.randf_range(0.92, 1.08)
	var ring_hz: float = float(ring[0]) * rng.randf_range(0.94, 1.06)
	var grains := []
	for index in range(int(spec.get("grains", 0))):
		grains.append([rng.randf_range(0.0, seconds * 0.8), rng.randf_range(0.3, 1.0), rng.randf_range(250.0, 700.0)])
	var bubbles := []
	for index in range(int(spec.get("bulles", 0))):
		bubbles.append([rng.randf_range(0.0, seconds * 0.6), rng.randf_range(300.0, 800.0), rng.randf_range(0.2, 0.5)])
	var smooth := 0.0
	var slow := 0.0
	for index in range(length):
		var t := float(index) / RATE
		var shape := minf(t / rise, 1.0) * exp(-maxf(t - rise, 0.0) * fall)
		var noise := rng.randf_range(-1.0, 1.0)
		smooth += keep_low * (noise - smooth)
		slow += cut_low * (smooth - slow)
		var sample := (smooth - slow) * shape * 1.6
		if thump_hz > 0.0:
			sample += sin(TAU * thump_hz * t * (1.0 - t * 1.5)) * float(thump[1]) * exp(-t * 34.0)
		if ring_hz > 0.0:
			sample += sin(TAU * ring_hz * t) * float(ring[1]) * exp(-t * 55.0)
		for grain: Array in grains:
			var since: float = t - float(grain[0])
			if since >= 0.0 and since < 0.02:
				sample += rng.randf_range(-1.0, 1.0) * float(grain[1]) * exp(-since * float(grain[2])) * 0.7
		for bubble: Array in bubbles:
			var since: float = t - float(bubble[0])
			if since >= 0.0 and since < 0.09:
				sample += sin(TAU * float(bubble[1]) * since * (1.0 + since * 9.0)) * float(bubble[2]) * sin(PI * since / 0.09)
		data.encode_s16(index * 2, int(clampf(sample * float(spec.get("force", 0.6)), -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

func _ready() -> void:
	name = "Sons"
	setup_buses()
	for index in range(VOICES):
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "Effets"
		voice.unit_size = 5.0
		voice.max_distance = 45.0
		add_child(voice)
		_voices.append(voice)

# Joue un son là (at), un peu plus fort ou plus faible (volume_db), tout de suite ou après un délai (s) : un coup déclenché
# par un clic s'entend au moment où l'outil touche.
func play(sound: String, at: Vector3, volume_db: float = 0.0, delay: float = 0.0) -> void:
	if not has(sound):
		return
	played.append(sound)
	if played.size() > 60:
		played.pop_front()
	if delay > 0.0 and is_inside_tree():
		get_tree().create_timer(delay).timeout.connect(_play_now.bind(sound, at, volume_db))
	else:
		_play_now(sound, at, volume_db)

func _play_now(sound: String, at: Vector3, volume_db: float) -> void:
	var list := variants(sound)
	if list.is_empty() or _voices.is_empty() or not is_inside_tree():
		return
	# Une voix libre, sinon la plus ancienne.
	var voice: AudioStreamPlayer3D = null
	for step in range(_voices.size()):
		var candidate: AudioStreamPlayer3D = _voices[(_next + step) % _voices.size()]
		if not candidate.playing:
			voice = candidate
			_next = (_next + step + 1) % _voices.size()
			break
	if voice == null:
		voice = _voices[_next]
		_next = (_next + 1) % _voices.size()
	voice.stream = list[randi() % list.size()]
	voice.pitch_scale = randf_range(0.93, 1.08)
	voice.volume_db = volume_db
	voice.global_position = at
	voice.play()
