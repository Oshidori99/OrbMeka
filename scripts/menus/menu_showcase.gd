extends Node3D
# Fond 3D de l'accueil : un petit monde (0.0.5.18 : collines du jeu), généré en code, avec une caméra qui tourne lentement.
# Règle : n'y montrer que ce qui existe déjà dans le jeu (collines, gazon, plage de sable, ciel,
# personnages du menu Personnage). Les idées pas encore dans le jeu sont gardées en image dans docs/idees/.
#
# ===== VITRINE DE LA VERSION (à modifier à chaque mise à jour) =====
# 1. NEWS_VERSION et NEWS_TEXT : le bandeau « Nouveau » affiché sous la version, à l'accueil.
# 2. _build_news() : la construction 3D qui met en scène la nouveauté, au centre du petit monde.
#    _animate_news(delta) l'anime (vide si rien ne bouge).
# Règle (0.0.3.22, demandée par l'utilisateur) : les personnages du menu Personnage sont mis en scène.
# Depuis 0.0.3.23 (30 personnages avec les peaux, trop pour la vitrine), on n'en montre que
# 2 ou 3, choisis parmi les nouveautés : liste NEWS_RUNNERS ([id, peau], peau vide pour un animal).
# Chacun prend son modèle Blender, sinon une forme simple (character_model.gd, partagé avec le jeu).
# Le reste du fichier (sol, gazon, plage, ciel, caméra) ne change pas d'une version à l'autre.
const NEWS_VERSION := "0.1.2.3"
const NEWS_TEXT := "Alt + C : le panneau de commandes, pour régler l'heure et le jour
Boutons bien visibles ; le carnet s'ouvre avec C"

# 0.0.3.25 : les nouveautés en aller-retour sur l'herbe libre, devant la place de sable et pierre (sous le panneau des
# menus, vers la droite), chacune sur sa rangée.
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
# 0.1.1.1 (#417) : de gauche à droite de l'écran, juste sous le panneau du menu et devant la frise (avant : ils couraient
# sous le bord de l'écran, depuis la vue en hauteur de 0.0.5.37). RUN_FROM et RUN_TO : leur x ; RUN_AHEAD : mètres devant la caméra.
const RUN_AHEAD := [12.4, 11.9]
const RUN_FROM := -0.8
const RUN_TO := 5.2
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

# 0.0.7.20 : forêt de pins en fond (pins du jeu, trees.gd), seulement du côté que regarde la caméra, sur l'herbe.
# Dessinés en série (un dessin par modèle, MultiMesh) ; détaillés jusqu'à PINE_DETAIL de la caméra, simplifiés et sans
# ombre au-delà, jusqu'à PINE_FAR (dans la brume). Quatre modèles seulement (tailles 4 et 5, deux formes), un par image.
const PINE_COUNT := 120
# 0.0.7.23 : rendu Compatibility (Web, vieux PC) : moitié moins de pins, et pas de terrain lointain au-delà de la brume.
const PINE_COUNT_WEB := 60
static var WEB := RenderingServer.get_current_rendering_method() == "gl_compatibility"
const PINE_CLEAR := 11.0
const PINE_FAR := 110.0
const PINE_DETAIL := 25.0
const PINE_GAP := 3.2
const PINE_SIZES := [4, 5]
const PINE_FORMS := [0, 1]

func _plan_pines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SCENE_SEED
	var eye := Vector2(camera.position.x, camera.position.z)
	var ahead := Vector2(-camera.basis.z.x, -camera.basis.z.z).normalized()
	var placed: Array[Vector2] = []
	var groups := {}
	for attempt in range(PINE_COUNT * 10):
		if placed.size() >= (PINE_COUNT_WEB if WEB else PINE_COUNT):
			break
		var at := BEACH_CENTER + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(PINE_CLEAR * PINE_CLEAR, PINE_FAR * PINE_FAR))
		var size: int = PINE_SIZES[rng.randi() % PINE_SIZES.size()]
		var form: int = PINE_FORMS[rng.randi() % PINE_FORMS.size()]
		var turn := rng.randf() * TAU
		var grow := rng.randf_range(0.9, 1.1)
		if (at - eye).normalized().dot(ahead) < 0.25 or at.distance_to(eye) < 9.0 or _hides_series(at) or not _grass_at(at):
			continue
		if placed.any(func(other: Vector2): return other.distance_to(at) < PINE_GAP):
			continue
		placed.append(at)
		var far := at.distance_to(eye) > PINE_DETAIL
		var key := [size, form, far]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * grow), Vector3(at.x, terrain.height_at(at.x, at.y) - 0.05, at.y)))
	for key in groups:
		build_queue.append(_build_pines.bind(key[0], key[1], key[2], groups[key]))

func _build_pines(size: int, form: int, far: bool, places: Array) -> void:
	var series := MultiMesh.new()
	series.transform_format = MultiMesh.TRANSFORM_3D
	series.mesh = Trees.mesh(Trees.PINE, size, far, form)
	series.instance_count = places.size()
	for index in range(places.size()):
		series.set_instance_transform(index, places[index])
	var node := MultiMeshInstance3D.new()
	node.name = "Pins"
	node.multimesh = series
	if far:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node, true)

func _grass_at(at: Vector2) -> bool:
	var column := Vector2i(roundi(at.x / 0.5), roundi(at.y / 0.5))
	return at.distance_to(BEACH_CENTER) > BEACH_RADIUS + 1.5 and not terrain.is_desert(at) and terrain.surface_kind(column) in [-1, Terrain.DIRT] and not terrain.muddy(column) and terrain.lake_at(at).is_empty()

# Point (x, z) de la rangée d'un animal, pour un x donné.
func _lane(index: int, x: float) -> Vector2:
	var middle := EYE + AHEAD * float(RUN_AHEAD[index])
	return middle + RIGHT * ((x - middle.x) / RIGHT.x)

func _animate_news(delta: float) -> void:
	# Aller-retour décalé ; demi-tour net au bout de la place.
	var length := (RUN_TO - RUN_FROM) / RIGHT.x
	for index in range(runners.size()):
		var speed: float = RUN_SPEEDS[index]
		if index == 0:
			speed = lerpf(speed, FOX_TOP, pingpong(elapsed * 2.0 / FOX_CYCLE, 1.0))
		travelled_by[index] += delta * speed
		var travelled: float = travelled_by[index]
		var along := pingpong(travelled, length)
		var at := _lane(index, RUN_FROM + along * RIGHT.x)
		var step := along / length * RUN_STEPS
		var ground: PackedFloat32Array = runner_ground[index]
		var height := lerpf(ground[mini(int(step), RUN_STEPS)], ground[mini(int(step) + 1, RUN_STEPS)], fmod(step, 1.0))
		var forward := fmod(travelled, 2.0 * length) < length
		runners[index].position = Vector3(at.x, height, at.y)
		runners[index].rotation.y = atan2(RIGHT.x, RIGHT.y) + (0.0 if forward else PI)
		if index < runner_rigs.size() and runner_rigs[index] != null:
			runner_rigs[index].update(delta, speed, false)

# 0.1.1.1 (#417, choix de l'utilisateur) : la série en cours, en fond discret dans le petit monde : un grand « 0.1 » en pierre,
# deux lignes pâles et une frise de 9 images (3 Paramètres, 3 Gameplay, 3 Monde).
# SÉRIE SUIVANTE : changer seulement SERIES_NAME et SERIES_RANK (rang dans la frise, de 1 à 9 ; 0.1.2 = 2, 0.1.4 = 4…).
const SERIES_NAME := "Paramètres 4 : Menus et réglages"
const SERIES_RANK := 2
const SERIES_NUMBER := "0.1"
const SERIES_TITLE := "Enfin un jeu (presque)"
# Les images de la frise, chacune pour 3 séries de suite (sources_blender/series/generer_images_series.py).
const SERIES_IMAGES := ["res://assets/ui/series/parametres.png", "res://assets/ui/series/gameplay.png", "res://assets/ui/series/monde.png"]
const SERIES_COUNT := 9
# Places sur le sol, en mètres depuis la caméra : (vers la droite, devant).
const NUMBER_AT := Vector2(-16.4, 19.6)
const NUMBER_HEIGHT := 4.0
const TITLE_AT := Vector2(-14.2, 14.8)
const FRIEZE_AT := Vector2(0.0, 12.9)
const FRIEZE_GAP := 1.75
const FRIEZE_SIZE := 1.25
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
var series_images: Array[Sprite3D] = []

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
	size = minf(wide, 1.0)
	for index in range(series_images.size()):
		# Un petit vide entre les trois groupes.
		var side := (index - (SERIES_COUNT - 1) * 0.5) * FRIEZE_GAP + (index / 3 - 1) * 0.5
		series_images[index].transform = Transform3D(facing.scaled(Vector3.ONE * size), _series_spot(FRIEZE_AT + Vector2(side * size, 0.0), 0.75 * size))

# Place d'une chose du décor pour cette forme d'écran : (vers la droite, devant, taille). Écran étroit (16:10, 4:3) : un peu plus
# bas à l'écran, sur l'herbe plate (derrière, la butte de la crevasse cacherait le pied du « 1 »), toujours aussi grand à voir.
func _nearer(at: Vector2, wide: float) -> Vector3:
	var ahead := at.y - minf(maxf(1.0 - wide, 0.0) * 26.0, 3.5)
	var depth := cos(LOOK_DOWN)
	var drop := (TOWER_HEIGHT + EYE_HEIGHT) * sin(LOOK_DOWN)
	var ratio := (ahead * depth + drop) / (at.y * depth + drop)
	return Vector3(at.x * wide * ratio, ahead, minf(wide, 1.0) * ratio)

# Textes et images parallèles à l'écran quand la caméra regarde au milieu : jamais déformés.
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
	var material := _material(Color("#cfc8bb"), 0.95)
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
	# Le soleil est derrière lui : un peu de lumière à lui, sinon sa face est presque noire.
	material.emission_enabled = true
	material.emission = Color("#cfc8bb")
	material.emission_texture = grain
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_energy_multiplier = 0.15 if WEB else 0.3
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.45
	return material

func _build_series_frieze() -> void:
	for line in [[SERIES_TITLE, 0.62], [SERIES_NAME, 0.5]]:
		var label := Label3D.new()
		label.name = "SerieTexte"
		label.text = line[0]
		label.font_size = 64
		label.pixel_size = float(line[1]) / 64.0
		label.modulate = PALE
		# Rien ne passe devant ces textes : pas coupés par les brins d'herbe.
		label.no_depth_test = true
		label.outline_size = 14
		label.outline_modulate = Color(0.08, 0.06, 0.14, 0.45)
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		add_child(label, true)
		series_texts.append(label)
	for index in range(SERIES_COUNT):
		var lit := index == SERIES_RANK - 1
		var image := Sprite3D.new()
		image.name = "Frise%d" % (index + 1)
		image.texture = load(SERIES_IMAGES[index * SERIES_IMAGES.size() / SERIES_COUNT])
		image.pixel_size = FRIEZE_SIZE * (1.25 if lit else 1.0) / image.texture.get_width()
		image.modulate = Color.WHITE if lit else Color(1.0, 1.0, 1.0, 0.4 if WEB else 0.3)
		image.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		add_child(image)
		series_images.append(image)
	_place_series()

# Un pin ici cacherait le décor de la série ou la course des animaux.
func _hides_series(at: Vector2) -> bool:
	var from := at - EYE
	var side := from.dot(RIGHT)
	var ahead := from.dot(AHEAD)
	if ahead < 1.0 or ahead > NUMBER_AT.y + 2.0:
		return false
	return (side / ahead > -1.7 and side / ahead < -0.4) or (ahead < FRIEZE_AT.y + 2.0 and absf(side) < 11.0)

# ===== FIN DE LA VITRINE =====

const CharacterPreview = preload("res://scripts/player/character_preview.gd")

const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
# 0.0.9.20 (#327, D1) : plus de world.gd ici (lu en arrière-plan après la première image, app.gd) : la lumière vient de
# world_basics.gd ; l'eau des lacs attend que le code du monde soit lu.
const WorldBasics = preload("res://scripts/world/world_basics.gd")
const WORLD_SCENE_PATH := "res://scenes/world.tscn"
# 0.0.6.5 : graine du monde d'essai de la version (T35, T36 en 0.0.6.6, T37 en 0.0.6.7, T38 en 0.0.6.8, T39 en 0.0.6.9, T40 en 0.0.6.10, T41 en 0.0.6.11, T42 en 0.0.6.12, T43 en 0.0.6.13, T44 en 0.0.6.14, T45 en 0.0.6.15, T46 en 0.0.6.16, T47 en 0.0.6.17, T48 en 0.0.6.18, T49 en 0.0.6.19, T50 en 0.0.6.20, T51 en 0.0.6.21, T52 en 0.0.6.22, T53 en 0.0.6.23, T54 en 0.0.6.24 : monde standard créé dans la liste du joueur), vue depuis une hauteur.
const SCENE_SEED := 3652994865
# Point de vue : en hauteur (0.0.5.37), pour voir la crevasse ; à hauteur d'homme, le relief la cache.
# Il tourne lentement la tête ; la vitrine reste sur le côté, hors du panneau des menus.
const TOWER_CELL := Vector2i(12, 12)
const TOWER_HEIGHT := 14
# Plage de sable de la vitrine (même matière que dans le jeu), sous les personnages.
const BEACH_CENTER := Vector2(6.5, 6.0)
const BEACH_RADIUS := 3.2
const EYE_HEIGHT := 1.62
const SIDE_TURN := 0.42
# 0.1.1.1 : moins large (avant : 0,15), pour que le décor de la série ne passe jamais derrière le panneau ni hors de l'écran.
const PAN_RANGE := 0.05
const PAN_SPEED := 0.12
const LOOK_DOWN := 0.42
# 0.1.1.1 : la caméra au milieu de son tour de tête, vue de dessus (x, z) : sa place, son angle, devant elle et à sa droite.
const EYE := Vector2(TOWER_CELL.x + 1.5, TOWER_CELL.y + 1.5)
static var HOME_YAW := atan2(EYE.x - 0.5, EYE.y + 0.5) + SIDE_TURN
static var AHEAD := Vector2(-sin(HOME_YAW), -cos(HOME_YAW))
static var RIGHT := Vector2(cos(HOME_YAW), -sin(HOME_YAW))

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
	# 0.0.7.20 : le sol (graine préparée en petites étapes), les personnages et les pins après la première
	# image : l'accueil s'affiche d'abord (ciel, orbe, menus), le petit monde apparaît ensuite.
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
	camera.position = Vector3(TOWER_CELL.x + 1.5, TOWER_HEIGHT + EYE_HEIGHT, TOWER_CELL.y + 1.5)
	camera.look_at(Vector3(0.5, camera.position.y, -0.5))
	camera.rotate_y(SIDE_TURN + sin(elapsed * PAN_SPEED) * PAN_RANGE)
	camera.rotate_object_local(Vector3.RIGHT, -LOOK_DOWN)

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
	# 0.0.5.18 : brume au bord du terrain de la vitrine (comme la distance d'affichage en partie).
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#e7c3d6")
	environment.fog_depth_begin = 60.0 if WEB else 80.0
	environment.fog_depth_end = 150.0 if WEB else 240.0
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

# 0.0.5.18 : sol de la vitrine comme en partie : terrain lisse de la génération standard (collines douces,
# parfois un désert), plat sous la caméra et la plage des personnages ; herbe posée dessus ; brume au loin.
const Terrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SHOWCASE_ZONES := Vector2i(-5, 2)
var terrain := Terrain.new()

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
	terrain.setup(SCENE_SEED, [[Vector2(TOWER_CELL) + Vector2(1.5, 1.5), 5.0], [BEACH_CENTER, BEACH_RADIUS + 4.0]], Generation.defaults(), false)
	ground_material = TerrainMaterials.surface(true)
	# 0.0.6.17 : le sol lit les minerais et la litière (CUSTOM0) ; pas les rochers ni les cailloux (rendu Web).
	ground_material.set_shader_parameter("terrain_layers", true)
	ground_material.set_shader_parameter("compat_look", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	ground_material.set_shader_parameter("sand_center", BEACH_CENTER)
	ground_material.set_shader_parameter("sand_radius", BEACH_RADIUS)
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://shaders/water.gdshader")
	water_material.set_shader_parameter("tone", 0.85 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)
	TerrainMaterials.density = "low"
	# 0.0.7.20 : montagnes, lacs, rivières, crevasses et grottes de la graine en petites étapes (avant : 1,4 s d'un coup).
	build_queue.push_front(_plan_zones)
	build_queue.push_front(_prepare_seed)

func _prepare_seed() -> void:
	if not terrain.prepare_step(STEP_USEC):
		build_queue.push_front(_prepare_seed)

func _plan_zones() -> void:
	var near_low := Vector2i(SHOWCASE_ZONES.x, SHOWCASE_ZONES.x)
	var near_high := Vector2i(SHOWCASE_ZONES.y, SHOWCASE_ZONES.y)
	var eye := Vector2(TOWER_CELL) / 8.0
	# 0.0.7.20 : colonne par colonne, les plus proches d'abord (avant : toutes d'un coup, 0,2 s) ; chaque colonne ajoute
	# ses zones à construire.
	var columns: Array[Vector2i] = []
	for x in range(near_low.x, near_high.x + 1):
		for z in range(near_low.y, near_high.y + 1):
			columns.append(Vector2i(x, z))
	columns.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_to(eye) < Vector2(b).distance_to(eye))
	for column in columns:
		build_queue.append(_plan_column.bind(column))
	build_queue.append(_build_news)
	build_queue.append(_build_series_number)
	build_queue.append(_build_series_frieze)
	build_queue.append(_plan_pines)
	var near_area := Rect2(Vector2(near_low) * 8.0, Vector2(near_high - near_low + Vector2i.ONE) * 8.0)
	var tiles: Array[Vector2i] = []
	for x in range(far_tiles.position.x, far_tiles.end.x):
		for z in range(far_tiles.position.y, far_tiles.end.y):
			tiles.append(Vector2i(x, z))
	tiles.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_to(eye / 4.0) < Vector2(b).distance_to(eye / 4.0))
	for tile in tiles:
		build_queue.append(_build_far_tile.bind(tile, near_area))
	for x in range(far_tiles.position.x * 4, far_tiles.end.x * 4):
		for z in range(far_tiles.position.y * 4, far_tiles.end.y * 4):
			build_queue.append(_build_water.bind(Vector2i(x, z)))
	# 0.0.5.5 : gazon réaliste ; seulement les carrés assez proches pour être vus (avant : 4 fois trop).
	var lawn_node := Node3D.new()
	lawn_node.name = "Lawn"
	add_child(lawn_node)
	var grass: Array[Vector2i] = []
	for x in range(-12, 12):
		for z in range(-12, 12):
			if (Vector2(x, z) + Vector2(0.5, 0.5)).distance_to(eye) * 8.0 < TerrainMaterials.GRASS_RANGE:
				grass.append(Vector2i(x, z))
	grass.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_to(eye) < Vector2(b).distance_to(eye))
	for tile in grass:
		build_queue.append(_build_grass.bind(tile, lawn_node))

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
	add_child(piece)

func _build_grass(tile: Vector2i, parent: Node3D) -> void:
	var node := TerrainMaterials.lawn_tile(tile, {}, SCENE_SEED, BEACH_CENTER, BEACH_RADIUS, func(at: Vector3): return terrain.muddy(Vector2i(roundi(at.x * 2.0), roundi(at.z * 2.0))) or terrain.is_desert(Vector2(at.x, at.z)), terrain.height_at)
	if node != null:
		parent.add_child(node)

# 0.0.5.23 : au loin, comme en partie : terrain simplifié (seulement vers où regarde la caméra) et eau des lacs.
const FarTerrain = preload("res://scripts/terrain/far_terrain.gd")
const FAR_TILES := Rect2i(-6, -4, 7, 6)
# 0.0.7.23 : Web : lointain jusqu'à environ 130 m (brume plus proche), moitié moins de carrés.
const FAR_TILES_WEB := Rect2i(-4, -3, 5, 5)
var far_tiles: Rect2i = FAR_TILES_WEB if WEB else FAR_TILES

func _build_far_tile(tile: Vector2i, near: Rect2) -> void:
	var mesh := FarTerrain.build(terrain, tile, near.grow(-2.0), FarTerrain.CELL * 2.0)
	if mesh == null:
		return
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = FarTerrain.material()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)

func _build_water(zone: Vector2i) -> void:
	if ResourceLoader.load_threaded_get_status(WORLD_SCENE_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		build_queue.append(_build_water.bind(zone))
		return
	var rules: GDScript = load("res://scripts/world/world.gd")
	for lake in terrain.lakes_in_zone(zone):
		var water := MeshInstance3D.new()
		water.mesh = rules.lake_water_mesh(terrain, lake)
		water.material_override = water_material
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.position = Vector3(lake.center.x, lake.level, lake.center.y)
		add_child(water)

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
