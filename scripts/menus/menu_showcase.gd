extends Node3D
# Fond 3D de l'accueil, avec une caméra qui tourne lentement la tête. 0.1.2.4 (demande de l'utilisateur) : le monde de test
# (scripts/terrain/test_terrain.gd), sans ouvrir de vraie partie : ses arbres, rochers, cailloux, plantes et matières sont lus
# dans son terrain, jamais recopiés ici : ce qu'on y ajoute se voit aussi à l'accueil. Ses animaux et ses branches n'y sont pas.
# Règle : n'y montrer que ce qui existe déjà dans le jeu. Les idées pas encore dans le jeu sont gardées en image dans docs/idees/.
#
# ===== VITRINE DE LA VERSION (à modifier à chaque mise à jour) =====
# 1. NEWS_VERSION et NEWS_TEXT : le bandeau « Nouveau » affiché sous la version, à l'accueil.
# 2. _build_news() : la construction 3D qui met en scène la nouveauté, au centre du petit monde.
#    _animate_news(delta) l'anime (vide si rien ne bouge).
# Règle (0.0.3.22, demandée par l'utilisateur) : les personnages du menu Personnage sont mis en scène.
# Depuis 0.0.3.23 (30 personnages avec les peaux, trop pour la vitrine), on n'en montre que
# 2 ou 3, choisis parmi les nouveautés : liste NEWS_RUNNERS ([id, peau], peau vide pour un animal).
# Chacun prend son modèle Blender, sinon une forme simple (character_model.gd, partagé avec le jeu).
# Le reste du fichier (monde de test, ciel, caméra) ne change pas d'une version à l'autre.
const NEWS_VERSION := "0.1.4.1"
const NEWS_TEXT := "Entrer plus vite dans ton monde
« Qui joue ? » : à chacun ses réglages"

# 0.0.3.25 : les nouveautés en aller-retour sous le panneau des menus, chacune sur sa rangée.
# 0.0.7.20 : au sol (avant : elles volaient, 0.0.4.5) ; le renard court, le lapin marche. Pas encore d'animation :
# le modèle glisse, tourné vers où il va.
# 0.0.9.2 : l'écureuil (les écureuils du monde, eux, mesurent 35 cm : scripts/animals/animals.gd) et une enfant.
# 0.0.9.3 : les mêmes (l'écureuil qu'on apprivoise avec des noisettes). 0.0.9.4 : les mêmes.
# 0.0.9.5 : le renard (il revient dans le monde, neutre) et l'écureuil.
# 0.0.9.6 : le renard (plus lent) et un rat démon (modèle du monde : un chemin « res:// » au lieu d'un personnage,
# agrandi à RAT_SHOWN m, qui joue son animation « course »).
# 0.0.9.8 : Brioche (modèle du monde, sa couronne cachée comme dans le monde), au trot, et le renard. 0.0.9.9 : les mêmes. 0.0.9.10 : les mêmes (son bâton céleste caché aussi). 0.0.9.11 : les mêmes. 0.0.9.12 : les mêmes. 0.0.9.13 : les mêmes (le renard du monde plus grand). 0.0.9.14 : les mêmes. 0.0.9.15 : les mêmes. 0.0.9.16 : les mêmes. 0.0.9.17 : les mêmes. 0.0.9.18 : les mêmes.
# 0.0.9.27 : l'écureuil (son gland vert et brun, #389) et Nekoshi (Brioche renommé, #388). 0.0.9.28 : les mêmes. 0.0.9.29 : les mêmes. 0.0.9.30 : les mêmes. 0.0.9.31 : les mêmes. 0.0.9.32 : les mêmes. 0.0.9.33 : les mêmes.
# 0.0.9.34 : les mêmes (ils jouent tous les deux avec la balle). 0.0.9.35 : les mêmes (Nekoshi refait, #388).
# 0.0.9.36 : les mêmes (Nekoshi et le renard se laissent caresser, #364).
# 0.0.9.37 : les mêmes (les écureuils au trou, #371). 0.0.9.38 : les mêmes. 0.0.9.39 : les mêmes. 0.0.9.40 : les mêmes. 0.0.9.41 : les mêmes. 0.0.9.42 : les mêmes. 0.0.9.43 : les mêmes. 0.0.9.44 : les mêmes. 0.0.9.45 : les mêmes. 0.0.9.46 : les mêmes. 0.0.9.47 : les mêmes. 0.0.9.48 : les mêmes. 0.0.9.49 : les mêmes. 0.0.9.50 : les mêmes. 0.0.9.51 : les mêmes. 0.0.9.52 : les mêmes. 0.0.9.53 : les mêmes. 0.0.9.54 : les mêmes.
const NEWS_RUNNERS := [["squirrel", ""], ["res://assets/animals/brioche.glb", ""]]
const RAT_SHOWN := 0.75
# 0.0.9.8 : hauteur montrée de chaque animal du monde (RAT_SHOWN sinon), et son animation de course (la première trouvée).
const ANIMAL_SHOWN := {"res://assets/animals/brioche.glb": 1.2}
const ANIMAL_RUNS := ["course", "trot", "marche"]
# 0.0.9.13 : la couronne de Brioche se voit (toujours sur sa tête, comme dans le monde).
const ANIMAL_HIDDEN := ["Baton"]
# 0.1.1.1 (#417) : de gauche à droite de l'écran, juste sous le panneau du menu. En mètres : RUN_AHEAD devant la caméra,
# de RUN_FROM à RUN_TO vers sa droite (0.1.2.4 : entre l'étang et le bout des carrés de matière).
const RUN_AHEAD := [12.4, 11.9]
const RUN_FROM := -5.0
const RUN_TO := 8.0
const RUN_SPEEDS := [3.0, 1.6]
# 0.0.4.2 et suivantes : le renard (première rangée) accélère peu à peu jusqu'à FOX_TOP puis ralentit,
# comme ↑ puis ↓ maintenus ; cycle de FOX_CYCLE secondes.
const FOX_TOP := 7.5
const FOX_CYCLE := 6.0
var travelled_by := [3.1, 6.2]
const NEWS_HEIGHT := 1
const Trees = preload("res://scripts/nature/trees.gd")
const CharacterModel = preload("res://scripts/player/character_model.gd")
const AnimalFur = preload("res://scripts/animals/animal_fur.gd")
var runners: Array[Node3D] = []
var runner_ids: Array[String] = []
# Hauteur du sol le long de chaque rangée (RUN_STEPS + 1 points, lus une fois).
const RUN_STEPS := 12
var runner_ground: Array[PackedFloat32Array] = []
# 0.0.8.54 (#225) : un personnage humain qui court balance les bras et les jambes (character_rig.gd) ; les animaux : plus tard.
var runner_rigs: Array = []

func _build_news() -> void:
	for index in range(NEWS_RUNNERS.size()):
		var id: String = NEWS_RUNNERS[index][0]
		var skin: String = NEWS_RUNNERS[index][1]
		var runner: Node3D = _animal_runner(id) if id.begins_with("res://") else CharacterModel.build(id, skin)
		runner.name = "Runner_%s_%s" % [id, skin] if not skin.is_empty() else "Runner_" + id
		add_child(runner)
		runners.append(runner)
		runner_ids.append(id)
		var ground := PackedFloat32Array()
		for step in range(RUN_STEPS + 1):
			var at := _lane(index, lerpf(RUN_FROM, RUN_TO, float(step) / RUN_STEPS))
			ground.append(terrain.height_at(at.x, at.y))
		runner_ground.append(ground)
		if id.begins_with("res://"):
			runner_rigs.append(null)
			continue
		var rig: RefCounted = load("res://scripts/player/character_rig.gd").new()
		runner_rigs.append(rig if rig.setup(runner) else null)
	_animate_news(0.0)

# 0.0.9.6 : un animal du monde (son modèle Blender), à RAT_SHOWN m de haut, qui court en boucle ; une boîte s'il manque.
func _animal_runner(path: String) -> Node3D:
	var holder := Node3D.new()
	if not ResourceLoader.exists(path):
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.scale = Vector3(0.3, 0.3, 0.6)
		box.position.y = 0.15
		holder.add_child(box)
		return holder
	var model: Node3D = (load(path) as PackedScene).instantiate()
	holder.add_child(model)
	var top := 0.0
	for found: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if found.name in ANIMAL_HIDDEN:
			found.visible = false
			continue
		# 0.0.9.19 : la couronne de Nekoshi ne change pas sa taille dans la vitrine ; 0.0.9.35 : sa fourrure non plus.
		if found.name == AnimalFur.CROWN:
			found.material_override = AnimalFur.gold()
			continue
		if found.name == AnimalFur.PIECE:
			AnimalFur.dress(found, 0.0)
			continue
		if found.name == "Coussin":
			found.material_override = AnimalFur.skin()
			continue
		var box: AABB = found.mesh.get_aabb()
		top = maxf(top, box.position.y + box.size.y)
	model.scale = Vector3.ONE * (float(ANIMAL_SHOWN.get(path, RAT_SHOWN)) / maxf(top, 0.01))
	var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	for run in ANIMAL_RUNS:
		if player != null and player.has_animation(run):
			player.get_animation(run).loop_mode = Animation.LOOP_LINEAR
			player.play(run)
			break
	return holder

# Point (x, z) de la rangée d'un animal, à tant de mètres vers la droite de la caméra.
func _lane(index: int, side: float) -> Vector2:
	return EYE + AHEAD * float(RUN_AHEAD[index]) + RIGHT * side

func _animate_news(delta: float) -> void:
	# Aller-retour décalé ; demi-tour net au bout.
	var length := RUN_TO - RUN_FROM
	for index in range(runners.size()):
		var speed: float = RUN_SPEEDS[index]
		if index == 0:
			speed = lerpf(speed, FOX_TOP, pingpong(elapsed * 2.0 / FOX_CYCLE, 1.0))
		travelled_by[index] += delta * speed
		var travelled: float = travelled_by[index]
		var along := pingpong(travelled, length)
		var at := _lane(index, RUN_FROM + along)
		var step := along / length * RUN_STEPS
		var ground: PackedFloat32Array = runner_ground[index]
		var height := lerpf(ground[mini(int(step), RUN_STEPS)], ground[mini(int(step) + 1, RUN_STEPS)], fmod(step, 1.0))
		var forward := fmod(travelled, 2.0 * length) < length
		runners[index].position = Vector3(at.x, height, at.y)
		runners[index].rotation.y = atan2(RIGHT.x, RIGHT.y) + (0.0 if forward else PI)
		if index < runner_rigs.size() and runner_rigs[index] != null:
			runner_rigs[index].update(delta, speed, false)

# 0.1.1.1 (#417, choix de l'utilisateur) : la série en cours, en fond discret dans le petit monde : un grand « 0.1 » en pierre,
# et deux lignes pâles dessous. 0.1.2.4 (choix de l'utilisateur) : plus de frise d'images, personne ne savait ce qu'elle disait.
# SÉRIE SUIVANTE : changer seulement SERIES_NAME (0.1.4 : trop long pour l'écran, il s'écrit plus petit).
const SERIES_NAME := "Paramètres 6 : Sauvegarde et chargement"
const SERIES_NUMBER := "0.1"
const SERIES_TITLE := "Enfin un jeu (presque)"
# Places sur le sol, en mètres depuis la caméra : (vers la droite, devant).
# 0.1.2.4 : le nombre assez près de la caméra pour que les rochers du monde de test se voient au-dessus de lui, pas derrière.
const NUMBER_AT := Vector2(-14.5, 16.6)
const NUMBER_HEIGHT := 3.6
const TITLE_AT := Vector2(-12.8, 12.7)
# La plus grande largeur d'une ligne, en mètres : entière aux deux bouts du tour de tête (tests/accueil_serie_test.gd).
const LINE_WIDTH := 8.0
const PALE := Color(1.0, 0.96, 0.88, 0.8)

func _series_spot(at: Vector2, lift := 0.0) -> Vector3:
	var spot := EYE + RIGHT * at.x + AHEAD * at.y
	return Vector3(spot.x, terrain.height_at(spot.x, spot.y) + lift, spot.y)

# Les signes en pierre taillée, faits par le code (la police du jeu, trop fine, se casse en l'épaississant) : contour vu de
# face, hauteur 1, dans le sens inverse d'une montre ; un second contour est un trou (autant de points que le premier).
const STONE_SIGNS := {
	"0": [[Vector2(0.2, 0.0), Vector2(0.52, 0.0), Vector2(0.72, 0.2), Vector2(0.72, 0.8), Vector2(0.52, 1.0), Vector2(0.2, 1.0), Vector2(0.0, 0.8), Vector2(0.0, 0.2)],
		[Vector2(0.3, 0.23), Vector2(0.42, 0.23), Vector2(0.48, 0.3), Vector2(0.48, 0.7), Vector2(0.42, 0.77), Vector2(0.3, 0.77), Vector2(0.24, 0.7), Vector2(0.24, 0.3)]],
	"1": [[Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.62, 0.18), Vector2(0.44, 0.18), Vector2(0.44, 1.0), Vector2(0.24, 1.0), Vector2(0.0, 0.8), Vector2(0.0, 0.6), Vector2(0.2, 0.7), Vector2(0.2, 0.18), Vector2(0.0, 0.18)]],
	"2": [[Vector2(0.0, 0.0), Vector2(0.64, 0.0), Vector2(0.64, 0.19), Vector2(0.3, 0.19), Vector2(0.64, 0.55), Vector2(0.64, 0.82), Vector2(0.46, 1.0), Vector2(0.18, 1.0), Vector2(0.0, 0.82), Vector2(0.0, 0.66), Vector2(0.22, 0.66), Vector2(0.24, 0.8), Vector2(0.4, 0.8), Vector2(0.42, 0.62), Vector2(0.0, 0.2)]],
	".": [[Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.22, 0.22), Vector2(0.0, 0.22)]],
}
const STONE_GAP := 0.14
const STONE_DEPTH := 0.24
const STONE_BEVEL := 0.03

var series_number: MeshInstance3D
var series_texts: Array[Label3D] = []

func _build_series_number() -> void:
	var number := MeshInstance3D.new()
	number.name = "SerieNombre"
	number.mesh = _stone_mesh(SERIES_NUMBER)
	number.material_override = _stone()
	add_child(number)
	series_number = number
	_place_series()
	get_viewport().size_changed.connect(_place_series)

func _enter_tree() -> void:
	_place_series()

# Le décor suit la forme de la fenêtre (le panneau du menu est aussi large que 44 % de l'écran) : plus au
# bord sur un écran large, plus près et plus petits sur un écran étroit.
func _place_series() -> void:
	if series_number == null or not is_inside_tree():
		return
	var screen := get_viewport().get_visible_rect().size
	var wide := clampf(screen.x / maxf(screen.y, 1.0) / (16.0 / 9.0), 0.6, 1.4)
	var near := _nearer(NUMBER_AT, wide)
	var at := Vector2(near.x, near.y)
	var size := near.z
	# Posé sur le point le plus bas du sol sous lui (rien en l'air), à peine enfoncé.
	var spot := _series_spot(at)
	var low := spot.y
	for side in [-0.5, -0.25, 0.25, 0.5]:
		low = minf(low, _series_spot(at + Vector2(series_number.mesh.get_aabb().size.x * size * side, 0.0)).y)
	# Un peu tourné vers la caméra : le nombre reste droit, même sur le côté de l'écran.
	series_number.basis = Basis(Vector3.UP, HOME_YAW - atan2(at.x, at.y) * 0.35).scaled(Vector3.ONE * size)
	series_number.position = Vector3(spot.x, low - 0.12, spot.z)
	var facing := _series_facing()
	near = _nearer(Vector2(TITLE_AT.x * minf(1.0, 0.5 + wide * 0.5), TITLE_AT.y), wide)
	size = near.z
	var line := _series_spot(Vector2(near.x, near.y), 0.5)
	for index in range(series_texts.size()):
		series_texts[index].transform = Transform3D(facing.scaled(Vector3.ONE * size), line + facing.y * (0.95 * size if index == 0 else 0.0))

# Place d'une chose du décor pour cette forme d'écran : (vers la droite, devant, taille).
func _nearer(at: Vector2, wide: float) -> Vector3:
	return Vector3(at.x * wide, at.y, minf(wide, 1.0))

# Textes parallèles à l'écran quand la caméra regarde au milieu : jamais déformés.
func _series_facing() -> Basis:
	return Basis(Vector3.UP, HOME_YAW) * Basis(Vector3.RIGHT, -LOOK_DOWN)

# Tout le nombre en un seul maillage, centré, posé à y = 0, haut de NUMBER_HEIGHT.
func _stone_mesh(text: String) -> ArrayMesh:
	var width := -STONE_GAP
	for sign in text:
		width += _sign_width(sign) + STONE_GAP
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var at := -width * 0.5
	for sign in text:
		var loops: Array = STONE_SIGNS[sign]
		var faces: Array[PackedVector2Array] = []
		for index in range(loops.size()):
			var edge := PackedVector2Array(loops[index])
			var face := _inset(edge, STONE_BEVEL if index == 0 else -STONE_BEVEL)
			faces.append(face)
			# Du dos à la face : le côté, puis le bord cassé. Le trou se parcourt à l'envers.
			for point in range(edge.size()):
				var next := (point + 1) % edge.size()
				var a := point if index == 0 else next
				var b := next if index == 0 else point
				_stone_quad(tool, at, [edge[a], edge[b], edge[b], edge[a]], [-0.5, -0.5, 0.5, 0.5])
				_stone_quad(tool, at, [edge[a], edge[b], face[b], face[a]], [0.5, 0.5, 0.62, 0.62])
		if faces.size() > 1:
			for point in range(faces[0].size()):
				var next := (point + 1) % faces[0].size()
				_stone_quad(tool, at, [faces[0][point], faces[0][next], faces[1][next], faces[1][point]], [0.62, 0.62, 0.62, 0.62])
		else:
			var order := Geometry2D.triangulate_polygon(faces[0])
			for corner in range(0, order.size(), 3):
				var three := [faces[0][order[corner]], faces[0][order[corner + 1]], faces[0][order[corner + 2]]]
				if (three[1] - three[0]).cross(three[2] - three[0]) < 0.0:
					three.reverse()
				for point in [three[0], three[2], three[1]]:
					tool.add_vertex(_stone_point(at, point, 0.62))
		at += _sign_width(sign) + STONE_GAP
	tool.generate_normals()
	return tool.commit()

func _sign_width(sign: String) -> float:
	var width := 0.0
	for point: Vector2 in STONE_SIGNS[sign][0]:
		width = maxf(width, point.x)
	return width

func _stone_point(at: float, point: Vector2, depth: float) -> Vector3:
	return Vector3(at + point.x, point.y, depth * STONE_DEPTH) * NUMBER_HEIGHT

func _stone_quad(tool: SurfaceTool, at: float, points: Array, depths: Array) -> void:
	for corner in [0, 2, 1, 0, 3, 2]:
		tool.add_vertex(_stone_point(at, points[corner], depths[corner]))

# Le même contour, rétréci de `by` (chaque point suit ses deux côtés).
func _inset(loop: PackedVector2Array, by: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for index in range(loop.size()):
		var before := (loop[index] - loop[index - 1]).normalized().orthogonal()
		var after := (loop[(index + 1) % loop.size()] - loop[index]).normalized().orthogonal()
		var middle := (before + after).normalized()
		result.append(loop[index] - middle * by / maxf(middle.dot(before), 0.3))
	return result

# Pierre claire : une seule matière, un petit grain fait par le code.
func _stone() -> StandardMaterial3D:
	var material := _material(Color("#98928a") if WEB else Color("#e9e2d5"), 0.95)
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.62, 0.6, 0.58))
	ramp.set_color(1, Color.WHITE)
	var grain := NoiseTexture2D.new()
	grain.width = 128
	grain.height = 128
	grain.seamless = true
	grain.noise = noise
	grain.color_ramp = ramp
	material.albedo_texture = grain
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.45
	return material

func _build_series_texts() -> void:
	for line in [[SERIES_TITLE, 0.56], [SERIES_NAME, 0.45]]:
		var label := Label3D.new()
		label.name = "SerieTexte"
		label.text = line[0]
		label.font_size = 64
		label.pixel_size = minf(float(line[1]) / 64.0, LINE_WIDTH / ThemeDB.fallback_font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
		label.modulate = PALE
		# Rien ne passe devant ces textes : pas coupés par les brins d'herbe.
		label.no_depth_test = true
		# 0.1.2.4 : ni voilés par l'eau de l'étang.
		label.render_priority = 10
		label.outline_render_priority = 9
		label.outline_size = 14
		label.outline_modulate = Color(0.08, 0.06, 0.14, 0.45)
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		add_child(label, true)
		series_texts.append(label)
	_place_series()

# ===== FIN DE LA VITRINE =====

const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
# 0.0.9.20 (#327, D1) : plus de world.gd ici (lu en arrière-plan après la première image, app.gd) : la lumière vient de
# world_basics.gd ; l'eau des lacs attend que le code du monde soit lu.
const WorldBasics = preload("res://scripts/world/world_basics.gd")
const WORLD_SCENE_PATH := "res://scenes/world.tscn"
# 0.1.2.4 : la caméra, au bord sud du monde de test, à 15 m de haut : le bois et les rochers à gauche du menu, les pins à
# droite, les carrés de matière devant. Vue de dessus (x, z) : sa place, son angle au milieu de son tour de tête, devant
# elle et à sa droite.
const EYE := Vector2(-12.0, 32.0)
const EYE_HEIGHT := 15.62
const HOME_YAW := -PI / 6.0
static var AHEAD := Vector2(-sin(HOME_YAW), -cos(HOME_YAW))
static var RIGHT := Vector2(cos(HOME_YAW), -sin(HOME_YAW))
# 0.1.1.1 : tour de tête étroit, pour que le décor de la série ne passe jamais derrière le panneau ni hors de l'écran.
const PAN_RANGE := 0.05
const PAN_SPEED := 0.12
const LOOK_DOWN := 0.42

var camera: Camera3D
var orb: MeshInstance3D
var elapsed := 0.0

func _ready() -> void:
	_setup_environment()
	_build_orb()
	camera = Camera3D.new()
	camera.fov = 60
	add_child(camera)
	_place_camera()
	# 0.0.7.20 : tout le reste après la première image : l'accueil s'affiche d'abord (ciel, orbe, menus), le petit monde
	# apparaît ensuite, en petites étapes.
	build_queue.append(_plan_ground)

func _process(delta: float) -> void:
	elapsed += delta
	frame_usec = lerpf(frame_usec, delta * 1_000_000.0, 0.1)
	_place_camera()
	orb.position.y = NEWS_HEIGHT + 1.6 + sin(elapsed * 1.3) * 0.25
	_animate_news(delta)
	if not build_paused:
		_continue_building()

func _place_camera() -> void:
	camera.position = Vector3(EYE.x, EYE_HEIGHT, EYE.y)
	camera.basis = Basis(Vector3.UP, HOME_YAW + sin(elapsed * PAN_SPEED) * PAN_RANGE) * Basis(Vector3.RIGHT, -LOOK_DOWN)

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _setup_environment() -> void:
	# Ciel de fin de journée, légèrement violet pour s'accorder aux menus.
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#4f63c4")
	sky_material.sky_horizon_color = Color("#e7c3d6")
	sky_material.ground_horizon_color = Color("#e7c3d6")
	sky_material.ground_bottom_color = Color("#e7c3d6")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e6dcff")
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# 0.0.5.18 : brume (comme la distance d'affichage en partie).
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#e7c3d6")
	environment.fog_depth_begin = FOG.x
	environment.fog_depth_end = FOG.y
	environment.fog_sky_affect = 0.0
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	# 0.0.4.17 : version Web (rendu Compatibility) : lumière baissée, comme en partie.
	WorldBasics.apply_compat_light(environment, sun)
	add_child(sun)

# Rendu Compatibility (Web, vieux PC) : seulement des arbres simplifiés.
static var WEB := RenderingServer.get_current_rendering_method() == "gl_compatibility"
# La brume, du début à la fin, en mètres : rien à voir au-delà du monde de test, elle finit tôt.
const FOG := Vector2(60.0, 150.0)

# 0.1.2.4 : le terrain du monde de test, plat aux mêmes endroits qu'en partie (world_terrain.gd flat_spots).
# Son code et celui des rochers : lus après la première image (70 ms), pas avant.
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const TEST_TERRAIN_PATH := "res://scripts/terrain/test_terrain.gd"
const ROCKS_PATH := "res://scripts/nature/rocks.gd"
const Plants = preload("res://scripts/nature/plants.gd")
const FLAT_SPOTS := [[Vector2(0.5, 0.5), 9.0], [WorldBasics.SAND_CENTER, WorldBasics.SAND_RADIUS + 2.0]]
# Arbres détaillés jusqu'à cette distance de la caméra, simplifiés au-delà (comme en partie).
const TREE_DETAIL := 40.0
var terrain: SmoothTerrain
var terrain_seed := 0

# 0.0.5.37 : construit petit à petit, les morceaux les plus proches d'abord : le menu s'affiche tout de suite et
# reste fluide (surtout sur le Web, qui n'a qu'un seul fil de calcul).
const BUILD_BUDGET_USEC := 6000
var frame_usec := 16_000.0
# 0.0.7.20 : durée d'une petite étape (graine, surface d'une zone).
const STEP_USEC := 3000
const SurfaceJob = preload("res://scripts/terrain/surface_job.gd")
var build_queue: Array[Callable] = []
# 0.0.9.57 (#409) : le joueur fait quelque chose dans les menus : la construction attend (app.gd quiet).
var build_paused := false
var ground_material: ShaderMaterial
var water_material: ShaderMaterial

func _plan_ground() -> void:
	var test_terrain: GDScript = load(TEST_TERRAIN_PATH)
	terrain = test_terrain.new()
	terrain_seed = test_terrain.SEED
	terrain.setup(terrain_seed, FLAT_SPOTS, test_terrain.options(), false)
	ground_material = TerrainMaterials.surface(true)
	# 0.0.6.17 : le sol lit les minerais et la litière (CUSTOM0) ; pas les rochers ni les cailloux (rendu Web).
	ground_material.set_shader_parameter("terrain_layers", true)
	ground_material.set_shader_parameter("compat_look", WEB)
	ground_material.set_shader_parameter("sand_center", WorldBasics.SAND_CENTER)
	ground_material.set_shader_parameter("sand_radius", WorldBasics.SAND_RADIUS)
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://shaders/water.gdshader")
	water_material.set_shader_parameter("tone", 0.85 if WEB else 1.0)
	TerrainMaterials.density = "low"
	var columns := _columns()
	for column in columns:
		build_queue.append(_plan_column.bind(column))
	build_queue.append(_build_meadow)
	build_queue.append(_build_news)
	build_queue.append(_build_series_number)
	build_queue.append(_build_series_texts)
	build_queue.append(_build_rocks)
	build_queue.append(_build_pebbles)
	for column in columns:
		for tree: Dictionary in terrain.trees_in_zone(column):
			build_queue.append(_build_tree.bind(tree))
	# 0.0.5.5 : gazon réaliste ; seulement les carrés assez proches pour être vus.
	for column in columns:
		if (Vector2(column) + Vector2(0.5, 0.5)).distance_to(EYE / 8.0) * 8.0 < TerrainMaterials.GRASS_RANGE:
			build_queue.append(_build_grass.bind(column))
	build_queue.append(_build_plants)
	build_queue.append(_build_water)

# Les colonnes de 8 m du monde de test, les plus proches de la caméra d'abord.
func _columns() -> Array[Vector2i]:
	var columns: Array[Vector2i] = []
	for x in range(-terrain.half_zones, terrain.half_zones):
		for z in range(-terrain.half_zones, terrain.half_zones):
			columns.append(Vector2i(x, z))
	columns.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_to(EYE / 8.0) < Vector2(b).distance_to(EYE / 8.0))
	return columns

func _plan_column(column: Vector2i) -> void:
	for zone: Vector3i in terrain.surface_zones(column, column):
		build_queue.push_front(_build_zone.bind(zone))

func _continue_building() -> void:
	# 0.0.7.23 : sous 30 images par seconde (Web, PC bon marché), un quart de la durée de l'image (30 ms au plus) : à 8 images
	# par seconde, le petit monde mettait 60 à 75 s à se construire.
	var budget := BUILD_BUDGET_USEC if frame_usec < 33_000.0 else clampi(int(frame_usec * 0.25), BUILD_BUDGET_USEC, 30_000)
	var deadline := Time.get_ticks_usec() + budget
	while not build_queue.is_empty() and Time.get_ticks_usec() < deadline:
		var step: Callable = build_queue.pop_front()
		var at := Time.get_ticks_usec()
		step.call()
		# L'eau attend le code du monde : la suite à la prochaine image.
		if build_queue.size() == 1 and build_queue[0] == step:
			break
		# 0.0.7.20 : étapes trop longues notées (mesures : tools/mesure_perf.gd).
		var ms := (Time.get_ticks_usec() - at) / 1000.0
		if ms > 30.0 and slow_steps.size() < 20:
			slow_steps.append("%s %.0f ms" % [step.get_method(), ms])

var slow_steps: Array[String] = []

# Tout d'un coup (tests, captures).
func finish_building() -> void:
	while not build_queue.is_empty():
		build_queue.pop_front().call()

func _build_zone(zone: Vector3i, job: RefCounted = null) -> void:
	# 0.0.7.20 : surface calculée en petites étapes (surface_job.gd), comme dans la partie.
	if job == null:
		job = SurfaceJob.new(terrain, zone)
	if not job.step(STEP_USEC):
		build_queue.push_front(_build_zone.bind(zone, job))
		return
	# 0.0.6.18 : sommets partagés, triangles par indices (comme dans la partie).
	var surface: Array = job.result
	if surface[6].is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = surface[0]
	arrays[Mesh.ARRAY_NORMAL] = surface[1]
	arrays[Mesh.ARRAY_COLOR] = surface[2]
	arrays[Mesh.ARRAY_TEX_UV] = surface[3]
	arrays[Mesh.ARRAY_TEX_UV2] = surface[4]
	arrays[Mesh.ARRAY_CUSTOM0] = surface[5]
	arrays[Mesh.ARRAY_INDEX] = surface[6]
	var mesh := ArrayMesh.new()
	var format := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	# 0.0.8.52 : coins et creux assombris (CUSTOM1), comme dans la partie.
	if surface.size() > 7 and (surface[7] as PackedFloat32Array).size() == (surface[0] as PackedVector3Array).size():
		arrays[Mesh.ARRAY_CUSTOM1] = surface[7]
		format |= Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = ground_material
	# 0.1.2.4 : seule la colline porte une ombre (un sol presque plat n'en fait pas : 190 dessins de moins).
	if zone.y < 1:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)

func _build_grass(tile: Vector2i) -> void:
	var checks := terrain.grass_checks(tile)
	var node := TerrainMaterials.lawn_tile(tile, {}, terrain_seed, WorldBasics.SAND_CENTER, WorldBasics.SAND_RADIUS, func(at: Vector3): return terrain.grass_blocked(Vector2i(roundi(at.x * 2.0), roundi(at.z * 2.0)), Vector2(at.x, at.z), checks), terrain.height_at)
	if node != null:
		add_child(node)

# 0.1.2.4 : un arbre par étape (un modèle à lire, deux de près), posé comme en partie (world_trees.gd _make_column_tree).
func _build_tree(tree: Dictionary) -> void:
	var near := not WEB and Vector2(tree.x, tree.z).distance_to(EYE) < TREE_DETAIL
	var kind := int(tree.espece)
	var node := MeshInstance3D.new()
	node.name = "Arbre"
	node.mesh = Trees.mesh(kind, int(tree.classe), not near, int(tree.forme))
	node.position = Vector3(tree.x, terrain.height_at(tree.x, tree.z) - 0.05, tree.z)
	node.rotation.y = deg_to_rad(float(tree.rotation))
	node.scale = Vector3.ONE * float(tree.taille)
	if near:
		# Comme en partie : l'ombre vient du modèle simplifié, et les fruits sont à part.
		var shade := MeshInstance3D.new()
		shade.mesh = Trees.mesh(kind, int(tree.classe), true, int(tree.forme))
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(shade)
		if kind in [Trees.APPLE, Trees.HAZEL]:
			node.add_child(Trees.fruit_node(kind, int(tree.classe), int(tree.forme)))
	add_child(node, true)

func _build_rocks() -> void:
	var rocks: GDScript = load(ROCKS_PATH)
	var stone := TerrainMaterials.surface(true)
	var limestone := TerrainMaterials.surface(true)
	limestone.set_shader_parameter("rock_kind", 1)
	for column in _columns():
		for rock: Dictionary in terrain.rocks_in_zone(column):
			var node := MeshInstance3D.new()
			node.name = "Rocher"
			node.mesh = rocks.rock_mesh(rock.taille, rock.forme)
			node.material_override = limestone if rock.calcaire else stone
			node.position = Vector3(rock.x, terrain.height_at(rock.x, rock.z) + rocks.bottom_offset(rock.taille, rock.forme), rock.z)
			node.rotation.y = deg_to_rad(float(rock.rotation))
			add_child(node, true)

# Les cailloux, en série : un dessin par forme ; leur pierre est dans la donnée de chacun (0 pierre, 1 calcaire, 2 silex).
func _build_pebbles() -> void:
	var rocks: GDScript = load(ROCKS_PATH)
	var by_shape := {}
	for column in _columns():
		for pebble: Dictionary in terrain.pebbles_in_zone(column):
			if not by_shape.has(int(pebble.forme)):
				by_shape[int(pebble.forme)] = []
			by_shape[int(pebble.forme)].append(pebble)
	var look := TerrainMaterials.surface(true)
	look.set_shader_parameter("kind_per_instance", true)
	for shape: int in by_shape:
		var pebbles: Array = by_shape[shape]
		var series := MultiMesh.new()
		series.transform_format = MultiMesh.TRANSFORM_3D
		# La couleur, blanche, en plus de la donnée : sans elle, le rendu Compatibility lit la donnée comme couleur.
		series.use_colors = true
		series.use_custom_data = true
		series.mesh = rocks.pebble_mesh(shape)
		series.instance_count = pebbles.size()
		for index in range(pebbles.size()):
			var pebble: Dictionary = pebbles[index]
			var basis := Basis(Vector3.UP, deg_to_rad(float(pebble.rotation))).scaled(Vector3.ONE * rocks.PEBBLE_SIZES[int(pebble.taille) - 1])
			series.set_instance_transform(index, Transform3D(basis, Vector3(pebble.x, terrain.height_at(pebble.x, pebble.z) + rocks.pebble_lift(pebble.taille, shape), pebble.z)))
			series.set_instance_color(index, Color.WHITE)
			series.set_instance_custom_data(index, Color(2.0 if pebble.get("silex", false) else float(pebble.get("calcaire", false)), 0.0, 0.0, 0.0))
		var node := MultiMeshInstance3D.new()
		node.name = "Cailloux"
		node.multimesh = series
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node, true)

func _build_plants() -> void:
	for column in _columns():
		for node: MultiMeshInstance3D in Plants.column_nodes(terrain.plants_in_zone(column), terrain.height_at):
			# Visibles aussi de loin : la caméra ne s'approche jamais.
			node.visibility_range_end = 0.0
			add_child(node, true)

# 0.1.2.4 : on ne voit pas le bord du monde de test : la même herbe continue autour, jusque dans la brume. Quatre grands
# carrés plats, tournés autour de lui ; le vrai sol, un peu plus haut (5 cm et plus), les recouvre au bord.
func _build_meadow() -> void:
	var from: float = terrain.half_zones * 8.0 - 1.0
	var to := from + FOG.y
	var plain := PlaneMesh.new()
	plain.size = Vector2(to - from, to + from)
	var look := TerrainMaterials.surface(true)
	look.set_shader_parameter("compat_look", WEB)
	for side in range(4):
		var piece := MeshInstance3D.new()
		piece.name = "Prairie"
		piece.mesh = plain
		piece.material_override = look
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.basis = Basis(Vector3.UP, side * PI * 0.5)
		piece.position = piece.basis * Vector3((from + to) * 0.5, 0.0, (to - from) * 0.5)
		add_child(piece, true)

func _build_water() -> void:
	if ResourceLoader.load_threaded_get_status(WORLD_SCENE_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		build_queue.append(_build_water)
		return
	var rules: GDScript = load("res://scripts/world/world.gd")
	for column in _columns():
		for lake: Dictionary in terrain.lakes_in_zone(column):
			var water := MeshInstance3D.new()
			water.name = "Eau"
			water.mesh = rules.lake_water_mesh(terrain, lake)
			water.material_override = water_material
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			water.position = Vector3(lake.center.x, lake.level, lake.center.y)
			add_child(water, true)

func _build_orb() -> void:
	# L'orbe de OrbMeka : une sphère lumineuse qui flotte au-dessus de la vitrine.
	orb = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.6
	sphere.height = 1.2
	orb.mesh = sphere
	var material := _material(Color("#b48cff"), 0.3)
	material.emission_enabled = true
	material.emission = Color("#9a6cff")
	material.emission_energy_multiplier = 1.6
	orb.material_override = material
	orb.position = Vector3(0.5, NEWS_HEIGHT + 1.6, -0.5)
	add_child(orb)
