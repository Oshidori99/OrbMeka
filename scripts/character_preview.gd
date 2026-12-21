extends Control
# Aperçu simple d'un personnage (0.0.3.16), dessiné en code, sans image externe.
# Style propre à OrbMeka : tête ronde (une « orbe »), corps aux angles arrondis.
# Couleurs volontairement éloignées des personnages d'autres jeux de blocs.

const CHARACTERS := {
	# 0.0.3.23 : enfants de 9 et 14 ans, modélisés dans Blender (assets/characters, voir MODELS) ;
	# ils remplacent « boy » et « girl » (≈ 14 ans). Couleurs reprises par la vitrine.
	"boy9": {"name": "Garçon 9 ans", "age": "9 ans", "height": 0.68, "former_skin": "light", "hair": Color("#5a3a24"), "long_hair": false, "top": Color("#f08a5d"), "bottom": Color("#4d6fb3"), "dress": false},
	"girl9": {"name": "Fille 9 ans", "age": "9 ans", "height": 0.66, "former_skin": "brown", "hair": Color("#2a1d1d"), "long_hair": false, "top": Color("#b48cff"), "bottom": Color("#b48cff"), "dress": true},
	"boy14": {"name": "Garçon 14 ans", "age": "14 ans", "height": 0.86, "former_skin": "light", "hair": Color("#3b2a1e"), "long_hair": false, "top": Color("#e0644b"), "bottom": Color("#4a5a78"), "dress": false},
	"girl14": {"name": "Fille 14 ans", "age": "14 ans", "height": 0.84, "former_skin": "brown", "hair": Color("#1e1a1a"), "long_hair": true, "top": Color("#9b6fd1"), "bottom": Color("#2f3e57"), "dress": false},
	"man": {"name": "Homme", "age": "adulte", "height": 1.0, "former_skin": "dark", "hair": Color("#151212"), "long_hair": false, "top": Color("#d9a441"), "bottom": Color("#3a3a3a"), "dress": false},
	"woman": {"name": "Femme", "age": "adulte", "height": 0.97, "former_skin": "light", "hair": Color("#a8572c"), "long_hair": true, "top": Color("#3f9e8a"), "bottom": Color("#3f9e8a"), "dress": true},
	# 0.0.3.19 : chat original façon peluche (création OrbMeka, ne copie aucune peluche existante) :
	# grosse tête ronde, petit corps assis, joues roses, foulard violet de l'Orbe.
	"cat": {"name": "Chat", "age": "peluche", "height": 0.62, "fur": Color("#f3d9b1"), "belly": Color("#fbeedb"), "stripes": Color("#d9a46a"), "pink": Color("#f4a6b8"), "eyes": Color("#2b1d2e"), "scarf": Color("#9b6fd1"), "plush": true},
	# 0.0.3.20 : Brioche, chat « mochi » blanc couché, création originale d'OrbMeka :
	# yeux noirs brillants, joues pêche sous les yeux, bouche en « ㅅ », oreilles lavande,
	# couronne dorée à trois pointes surmontées d'orbes turquoise.
	"brioche": {"name": "Nekoshi", "age": "peluche", "height": 0.5, "fur": Color("#fbf8f2"), "shade": Color("#e7e1ee"), "inner": Color("#c9b3e6"), "cheeks": Color("#ffc9a8"), "eyes": Color("#241a2c"), "crown": Color("#f1c75b"), "crown_dark": Color("#c99a2e"), "orbs": Color("#7fd6c8"), "back": Color("#ebe7f0"), "outline": Color("#c9c1d6"), "lying": true},
	# 0.0.3.23 : animaux originaux d'OrbMeka, modélisés dans Blender, chacun avec sa touche de l'Orbe :
	# écureuil au gland-orbe turquoise, renard au foulard turquoise, tortue à carapace lavande et orbe dorée,
	# lapin bleu aux oreilles tombantes et médaillon doré. « height » : taille dans la vitrine.
	"squirrel": {"name": "Écureuil", "age": "peluche", "height": 0.82},
	"fox": {"name": "Renard", "age": "peluche", "height": 0.82},
	"turtle": {"name": "Tortue", "age": "peluche", "height": 0.51},
	"rabbit": {"name": "Lapin bleu", "age": "peluche", "height": 0.73},
}
# Personnages modélisés dans Blender (personnages.blend, rangé hors du dépôt dans ../Archives OrbMeka/Blender) : aperçu en 3D.
# La matière « Skin » prend la couleur de peau choisie.
# 0.0.7.20 : chemins seulement, chaque modèle lu à sa première demande (model_scene) : l'accueil ne lit que ceux de la
# vitrine ; les autres un par image à l'ouverture des Paramètres (load_next_model), celui du joueur d'abord.
const MODELS := {
	"boy9": "res://assets/characters/boy9.glb",
	"girl9": "res://assets/characters/girl9.glb",
	"boy14": "res://assets/characters/boy14.glb",
	"girl14": "res://assets/characters/girl14.glb",
	# 0.0.8.87 (signalé par l'utilisateur : l'arme en main ne se voyait pas avec l'Homme) : l'Homme et la Femme, faits dans
	# Blender (sources_blender/personnages/adultes.py, à partir des 14 ans) avec leur squelette, comme les enfants ; avant,
	# des volumes simples faits par le jeu, sans squelette (rien en main, bras immobiles).
	"man": "res://assets/characters/man.glb",
	"woman": "res://assets/characters/woman.glb",
	"squirrel": "res://assets/characters/squirrel.glb",
	"fox": "res://assets/characters/fox.glb",
	"turtle": "res://assets/characters/turtle.glb",
	"rabbit": "res://assets/characters/rabbit.glb",
}
static var _scenes: Dictionary = {}
# Une seule lecture ou mise en place de modèle par image, pour tous les aperçus (pas d'à-coup en ouvrant la page).
static var _busy_frame := -1

static func model_scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		_scenes[id] = load(MODELS[id])
	return _scenes[id]

# 0.0.9.27 (#389) : le gland de l'écureuil n'est plus turquoise : fruit vert dessous, cupule brune dessus (matière
# « Ec_Gland » du modèle, une seule matière partagée, faite une fois).
const ACORN_GREEN := Color(0.45, 0.6, 0.25)
static var _acorn_material: StandardMaterial3D

static func fix_acorn(scene: Node) -> void:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.mesh.surface_get_material(surface)
			if material and material.resource_name.get_slice(".", 0) == "Ec_Gland":
				if _acorn_material == null:
					_acorn_material = StandardMaterial3D.new()
					_acorn_material.albedo_color = ACORN_GREEN
					_acorn_material.roughness = 0.55
				mesh_instance.set_surface_override_material(surface, _acorn_material)

static func model_loaded(id: String) -> bool:
	return _scenes.has(id)

# 0.0.8.58 : le corps vu à la première personne (sans tête ni bras, avec un ombrage doux), fait dans Blender
# (sources_blender/personnages/corps_premiere_personne.py) : <nom>_1p.glb ; null s'il n'existe pas (animaux).
static func first_person_scene(id: String) -> PackedScene:
	if not MODELS.has(id):
		return null
	var path: String = MODELS[id].replace(".glb", "_1p.glb")
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]

static func _take_frame() -> bool:
	var frame := Engine.get_process_frames()
	if _busy_frame == frame:
		return false
	_busy_frame = frame
	return true

# Lit le prochain modèle pas encore lu (first d'abord), si l'image n'a encore rien lu ; faux quand tous le sont.
static func load_next_model(first := "") -> bool:
	for id in [first] + MODELS.keys():
		if MODELS.has(id) and not _scenes.has(id):
			if _take_frame():
				model_scene(id)
			return true
	return false

# Hauteur vue par l'aperçu 3D d'un humain, en mètres : enfants et adultes à la même échelle. 0.0.8.87 : 1,95 m (avant
# 1,85) : l'Homme (1,80 m, modèle Blender) y tient en entier, avec un peu de place au-dessus de la tête.
const HUMAN_VIEW := 1.95
# 0.0.3.22 : trois tons de peau pour les quatre humains (pas pour les chats), dans l'ordre du menu.
# former_skin : ton de chaque personnage avant 0.0.3.22, repris pour un ancien personnage.json.
const SKINS := {
	"light": {"name": "Peau claire", "color": Color("#efc6a0")},
	"brown": {"name": "Peau brune", "color": Color("#bf8659")},
	"dark": {"name": "Peau foncée", "color": Color("#6f452e")},
}

static func is_human(id: String) -> bool:
	return CHARACTERS.has(id) and CHARACTERS[id].has("former_skin")

static func tone_color(skin_id: String) -> Color:
	return SKINS.get(skin_id, SKINS.light).color

var character := "boy14":
	set(value):
		character = value
		_model_wanted = true
		_sync_when_seen()
		queue_redraw()
var skin := "light":
	set(value):
		skin = value
		skin_material.albedo_color = tone_color(skin)
		_frame_model()
		queue_redraw()
var viewport: SubViewport
var camera: Camera3D
var model: Node3D
# Une seule matière de peau par aperçu : changer de peau ne recrée pas le modèle.
var skin_material := StandardMaterial3D.new()

# 0.0.7.20 : le modèle n'est monté qu'une fois l'aperçu visible et son fichier lu (avant : les 16 aperçus et leurs
# modèles montés dès le démarrage de l'accueil) ; en attendant, la carte reste vide.
var _model_wanted := false

func _sync_when_seen() -> void:
	# Vérifié à l'image suivante : les pages, construites visibles, sont cachées juste après.
	set_process(_model_wanted and is_inside_tree() and is_visible_in_tree())

func _process(_delta: float) -> void:
	if not _model_wanted or not is_visible_in_tree():
		set_process(false)
		return
	if MODELS.has(character):
		if not _take_frame():
			return
		model_scene(character)
	set_process(false)
	_model_wanted = false
	_sync_model()

# Modèle 3D (0.0.3.23) : petite scène à part (own_world_3d), rendue une fois puis à chaque changement.
func _sync_model() -> void:
	if model:
		model.get_parent().remove_child(model)
		model.queue_free()
		model = null
	if not MODELS.has(character):
		if viewport:
			viewport.get_parent().queue_free()
			viewport = null
		return
	if viewport == null:
		var holder := SubViewportContainer.new()
		holder.stretch = true
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(holder)
		viewport = SubViewport.new()
		viewport.own_world_3d = true
		viewport.transparent_bg = true
		viewport.msaa_3d = Viewport.MSAA_4X
		holder.add_child(viewport)
		var environment := Environment.new()
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("#e6dcff")
		environment.ambient_light_energy = 1.0
		var world_environment := WorldEnvironment.new()
		world_environment.environment = environment
		viewport.add_child(world_environment)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, -30, 0)
		sun.light_energy = 1.35
		viewport.add_child(sun)
		camera = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		viewport.add_child(camera)
	model = model_scene(character).instantiate()
	fix_acorn(model)
	# Légèrement de trois quarts, comme les prototypes.
	model.rotation.y = -0.4
	viewport.add_child(model)
	if is_human(character):
		skin_material.albedo_color = tone_color(skin)
		skin_material.roughness = 0.6
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.mesh.surface_get_material(surface)
				if material and material.resource_name.get_slice(".", 0) == "Skin":
					mesh_instance.set_surface_override_material(surface, skin_material)
	_frame_model()

# Cadrage : humains pieds en bas à échelle commune ; animaux agrandis pour remplir la carte.
func _frame_model() -> void:
	if viewport == null or model == null:
		return
	# Boîte du modèle tourné, vue de face (la caméra regarde vers -Z).
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (node as MeshInstance3D).get_aabb()
		# Transformations cumulées jusqu'au modèle (sans dépendre de l'arbre de scène).
		var placed := Transform3D()
		var step: Node = node
		while step != model:
			placed = (step as Node3D).transform * placed
			step = step.get_parent()
		placed = model.transform * placed
		for corner in range(8):
			var point: Vector3 = placed * box.get_endpoint(corner)
			low = Vector2(minf(low.x, point.x), minf(low.y, point.y))
			high = Vector2(maxf(high.x, point.x), maxf(high.y, point.y))
	var aspect := size.x / maxf(size.y, 1.0)
	var view := HUMAN_VIEW if is_human(character) else maxf(high.y - low.y, (high.x - low.x) / maxf(aspect, 0.1)) * 1.12
	camera.size = view
	var bottom := low.y - (0.03 if is_human(character) else (view - (high.y - low.y)) * 0.5)
	camera.position = Vector3((low.x + high.x) * 0.5, bottom + view * 0.5, 5)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_frame_model()
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_sync_when_seen()

func _rounded(rect: Rect2, color: Color, radius: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(radius))
	draw_style_box(box, rect)

func _ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(32):
		var angle := TAU * index / 32.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)

# Chat peluche (0.0.3.19), assis, vu de face ; tout est proportionnel à « u ».
func _draw_cat(data: Dictionary) -> void:
	var u: float = minf(size.x * 1.25, size.y) * 0.95 * data.height / 0.62
	var cx := size.x * 0.5
	var ground := size.y * 0.97
	var outline := Color(data.stripes, 0.9)
	# Queue : grosse courbe douce qui remonte sur la droite, bout plus foncé.
	var tail := PackedVector2Array()
	for index in range(14):
		var t := index / 13.0
		tail.append(Vector2(cx + u * (0.2 + 0.2 * sin(t * PI * 0.75)), ground - u * (0.04 + 0.28 * t)))
	draw_polyline(tail, data.fur, u * 0.09, true)
	_ellipse(tail[tail.size() - 1], Vector2(u * 0.046, u * 0.046), data.stripes)
	# Corps assis, ventre plus clair, pattes avant avec coussinets roses.
	var body_center := Vector2(cx, ground - u * 0.17)
	_ellipse(body_center, Vector2(u * 0.24, u * 0.19), data.fur)
	_ellipse(body_center + Vector2(0, u * 0.03), Vector2(u * 0.14, u * 0.13), data.belly)
	for side in [-1.0, 1.0]:
		var paw := Vector2(cx + side * u * 0.1, ground - u * 0.04)
		_ellipse(paw, Vector2(u * 0.075, u * 0.05), data.fur)
		_ellipse(paw + Vector2(0, u * 0.01), Vector2(u * 0.025, u * 0.018), data.pink)
	# Foulard violet, la touche OrbMeka.
	_rounded(Rect2(cx - u * 0.2, ground - u * 0.36, u * 0.4, u * 0.07), data.scarf, u * 0.035)
	_ellipse(Vector2(cx + u * 0.12, ground - u * 0.29), Vector2(u * 0.045, u * 0.06), data.scarf)
	# Oreilles : triangles doux, posés sur la tête, intérieur rose bien visible.
	var head := Vector2(cx, ground - u * 0.58)
	var head_radius := u * 0.27
	var ears: Array = []
	for side in [-1.0, 1.0]:
		var tip := head + Vector2(side * head_radius * 0.78, -head_radius * 1.12)
		var outer := head + Vector2(side * head_radius * 1.0, -head_radius * 0.35)
		var inner_base := head + Vector2(side * head_radius * 0.3, -head_radius * 0.85)
		ears.append([inner_base, tip, outer])
		draw_colored_polygon(PackedVector2Array([inner_base, tip, outer]), data.fur)
	# Tête ronde (l'orbe), un peu plus large que haute, trois rayures douces sur le front.
	_ellipse(head, Vector2(head_radius * 1.08, head_radius), data.fur)
	for ear in ears:
		var centre: Vector2 = (ear[0] + ear[1] + ear[2]) / 3.0
		draw_colored_polygon(PackedVector2Array([ear[0].lerp(centre, 0.45), ear[1].lerp(centre, 0.3), ear[2].lerp(centre, 0.45)]), data.pink)
	for offset in [-0.22, 0.0, 0.22]:
		_rounded(Rect2(head.x + head_radius * offset - head_radius * 0.05, head.y - head_radius * 0.95, head_radius * 0.1, head_radius * 0.3), data.stripes, head_radius * 0.05)
	# Grands yeux brillants, deux reflets chacun.
	for side in [-1.0, 1.0]:
		var eye := head + Vector2(side * head_radius * 0.42, head_radius * 0.05)
		_ellipse(eye, Vector2(head_radius * 0.17, head_radius * 0.22), data.eyes)
		draw_circle(eye + Vector2(-head_radius * 0.05, -head_radius * 0.08), head_radius * 0.065, Color.WHITE)
		draw_circle(eye + Vector2(head_radius * 0.06, head_radius * 0.07), head_radius * 0.03, Color(1, 1, 1, 0.85))
		# Joues roses et moustaches.
		_ellipse(head + Vector2(side * head_radius * 0.66, head_radius * 0.38), Vector2(head_radius * 0.15, head_radius * 0.09), Color(data.pink, 0.75))
		for whisker in [-0.06, 0.06]:
			var start := head + Vector2(side * head_radius * 0.8, head_radius * (0.3 + whisker))
			draw_line(start, start + Vector2(side * head_radius * 0.38, head_radius * whisker * 2.0), outline, maxf(1.0, head_radius * 0.025), true)
	# Petit nez rose et bouche en « w ».
	var nose := head + Vector2(0, head_radius * 0.28)
	draw_colored_polygon(PackedVector2Array([nose + Vector2(-head_radius * 0.07, -head_radius * 0.04), nose + Vector2(head_radius * 0.07, -head_radius * 0.04), nose + Vector2(0, head_radius * 0.05)]), data.pink)
	var width := maxf(1.0, head_radius * 0.035)
	draw_arc(nose + Vector2(-head_radius * 0.06, head_radius * 0.07), head_radius * 0.06, 0.0, PI, 10, data.eyes, width, true)
	draw_arc(nose + Vector2(head_radius * 0.06, head_radius * 0.07), head_radius * 0.06, 0.0, PI, 10, data.eyes, width, true)

# Oreille arrondie : courbe de la base intérieure à la base extérieure en passant près du sommet ;
# grow > 1 l'agrandit autour de son centre (contour).
func _round_ear(inner_base: Vector2, top: Vector2, outer_base: Vector2, grow: float) -> PackedVector2Array:
	var centre := (inner_base + top + outer_base) / 3.0
	var a := centre + (inner_base - centre) * grow
	var b := centre + (top - centre) * grow
	var c := centre + (outer_base - centre) * grow
	var points := PackedVector2Array()
	for index in range(17):
		var t := index / 16.0
		points.append(a * (1.0 - t) * (1.0 - t) + b * 2.0 * (1.0 - t) * t + c * t * t)
	return points

# Brioche (0.0.3.20) : chat blanc couché vu de face, corps qui part vers l'arrière, couronne.
func _draw_brioche(data: Dictionary) -> void:
	var u: float = minf(size.x * 1.15, size.y * 1.6) * 0.95
	var cx := size.x * 0.5
	var ground := size.y * 0.95
	var head := Vector2(cx, ground - u * 0.21)
	var radii := Vector2(u * 0.38, u * 0.21)
	# Contour gris clair : la forme de Brioche se lit bien, même sur fond clair (0.0.3.21).
	var outline: Color = data.outline
	# Dos rond derrière la tête, un peu plus gris pour bien voir sa forme.
	var back := head + Vector2(u * 0.06, -radii.y * 1.0)
	var back_radii := Vector2(u * 0.27, u * 0.15)
	_ellipse(back, back_radii + Vector2(u * 0.012, u * 0.012), outline)
	_ellipse(back, back_radii, data.back)
	_ellipse(back + Vector2(-u * 0.06, -u * 0.05), Vector2(u * 0.1, u * 0.03), Color(1, 1, 1, 0.7))
	# Petite queue qui dépasse sur le côté droit, bout arrondi, contour gris.
	var tail := PackedVector2Array()
	for index in range(12):
		var t := index / 11.0
		tail.append(head + Vector2(radii.x * 0.8 + u * 0.16 * t, -radii.y * 0.1 - u * 0.11 * sin(t * PI * 0.6)))
	draw_polyline(tail, outline, u * 0.074, true)
	draw_circle(tail[tail.size() - 1], u * 0.031, outline)
	draw_polyline(tail, data.back, u * 0.05, true)
	draw_circle(tail[tail.size() - 1], u * 0.025, data.back)
	# Oreilles de chat arrondies (courbe douce, plus de pointe), intérieur lavande.
	var ears: Array = []
	for side in [-1.0, 1.0]:
		var inner_base := head + Vector2(side * radii.x * 0.25, -radii.y * 0.88)
		var outer_base := head + Vector2(side * radii.x * 0.95, -radii.y * 0.4)
		var top := head + Vector2(side * radii.x * 0.78, -radii.y * 1.75)
		ears.append([inner_base, top, outer_base])
		draw_colored_polygon(_round_ear(inner_base, top, outer_base, 1.12), outline)
		draw_colored_polygon(_round_ear(inner_base, top, outer_base, 1.0), data.fur)
	# Tête « mochi » : large, douce, contour gris clair, reflet clair dessus.
	_ellipse(head + Vector2(0, u * 0.022), radii + Vector2(u * 0.012, u * 0.012), outline)
	_ellipse(head, radii, data.fur)
	for ear in ears:
		var centre: Vector2 = (ear[0] + ear[1] + ear[2]) / 3.0
		draw_colored_polygon(_round_ear(ear[0].lerp(centre, 0.45), ear[1].lerp(centre, 0.4), ear[2].lerp(centre, 0.45), 1.0), data.inner)
	_ellipse(head + Vector2(-radii.x * 0.35, -radii.y * 0.55), Vector2(u * 0.09, u * 0.03), Color(1, 1, 1, 0.9))
	# Petites pattes avant.
	for side in [-1.0, 1.0]:
		var paw := head + Vector2(side * radii.x * 0.42, radii.y * 0.9)
		_ellipse(paw, Vector2(u * 0.065, u * 0.035), data.fur)
		draw_line(paw + Vector2(-u * 0.012, -u * 0.01), paw + Vector2(-u * 0.012, u * 0.015), data.shade, maxf(1.0, u * 0.006))
		draw_line(paw + Vector2(u * 0.012, -u * 0.01), paw + Vector2(u * 0.012, u * 0.015), data.shade, maxf(1.0, u * 0.006))
	# Visage bas et rapproché (proportions de bébé) : grands yeux brillants.
	var face := head + Vector2(0, radii.y * 0.18)
	for side in [-1.0, 1.0]:
		var eye := face + Vector2(side * u * 0.1, 0)
		_ellipse(eye, Vector2(u * 0.042, u * 0.055), data.eyes)
		draw_circle(eye + Vector2(-u * 0.013, -u * 0.02), u * 0.017, Color.WHITE)
		draw_circle(eye + Vector2(u * 0.014, u * 0.02), u * 0.008, Color(1, 1, 1, 0.9))
		# Joues pêche avec trois petits traits.
		var cheek := eye + Vector2(side * u * 0.075, u * 0.06)
		_ellipse(cheek, Vector2(u * 0.045, u * 0.024), Color(data.cheeks, 0.9))
		for stroke in [-1.0, 0.0, 1.0]:
			var start := cheek + Vector2(stroke * u * 0.016 - u * 0.004, -u * 0.009)
			draw_line(start, start + Vector2(u * 0.008, u * 0.016), Color("#f08f78"), maxf(1.0, u * 0.005), true)
	# Petit nez rose en cœur et sourire avec langue.
	var nose := face + Vector2(0, u * 0.045)
	draw_circle(nose + Vector2(-u * 0.008, 0), u * 0.009, Color("#f4a3b5"))
	draw_circle(nose + Vector2(u * 0.008, 0), u * 0.009, Color("#f4a3b5"))
	draw_colored_polygon(PackedVector2Array([nose + Vector2(-u * 0.016, u * 0.002), nose + Vector2(u * 0.016, u * 0.002), nose + Vector2(0, u * 0.018)]), Color("#f4a3b5"))
	var smile := nose + Vector2(0, u * 0.03)
	_ellipse(smile + Vector2(0, u * 0.006), Vector2(u * 0.012, u * 0.01), Color("#f27d8f"))
	draw_arc(smile, u * 0.018, PI * 0.1, PI * 0.9, 12, data.eyes, maxf(1.0, u * 0.007), true)
	# Couronne dorée inclinée sur le haut de la tête : pointes, orbes turquoise, bandeau.
	var crown := head + Vector2(-radii.x * 0.18, -radii.y * 0.78)
	var w := u * 0.17
	var h := u * 0.085
	var tilt := -0.22
	var shape := [Vector2(-0.5, 0), Vector2(-0.5, -1), Vector2(-0.25, -0.55), Vector2(0, -1.2), Vector2(0.25, -0.55), Vector2(0.5, -1), Vector2(0.5, 0)]
	var points := PackedVector2Array()
	for p in shape:
		points.append(crown + Vector2(p.x * w, p.y * h).rotated(tilt))
	draw_colored_polygon(points, data.crown)
	var band := PackedVector2Array()
	for p in [Vector2(-0.56, 0.12), Vector2(-0.56, -0.25), Vector2(0.56, -0.25), Vector2(0.56, 0.12)]:
		band.append(crown + Vector2(p.x * w, p.y * h).rotated(tilt))
	draw_colored_polygon(band, data.crown_dark)
	for index in [1, 3, 5]:
		draw_circle(points[index], u * 0.016, data.orbs)
	draw_circle(crown + Vector2(0, -h * 0.07).rotated(tilt), u * 0.014, data.orbs)
	# Petites étincelles autour.
	for spark in [Vector2(-0.48, -0.55), Vector2(0.5, -0.35), Vector2(0.44, 0.45)]:
		var at := head + Vector2(spark.x * u, spark.y * u * 0.5)
		var r := u * 0.022
		draw_line(at + Vector2(-r, 0), at + Vector2(r, 0), data.orbs, maxf(1.0, u * 0.006), true)
		draw_line(at + Vector2(0, -r), at + Vector2(0, r), data.orbs, maxf(1.0, u * 0.006), true)

func _draw() -> void:
	if MODELS.has(character):
		return
	var data: Dictionary = CHARACTERS[character]
	if data.get("lying", false):
		_draw_brioche(data)
		return
	if data.get("plush", false):
		_draw_cat(data)
		return
	# Hauteur relative : les enfants sont un peu plus petits ; pieds en bas de la zone.
	var unit: float = size.y * 0.9 * data.height
	var skin_color := tone_color(skin)
	var center_x := size.x * 0.5
	var feet := size.y * 0.97
	var head_radius := unit * 0.13
	var head_y := feet - unit + head_radius
	var body_top := head_y + head_radius * 1.05
	var body_height := unit * 0.36
	var body_width := unit * 0.32
	var legs_top := body_top + body_height
	# Cheveux longs derrière la tête et les épaules.
	if data.long_hair:
		_rounded(Rect2(center_x - head_radius * 1.1, head_y - head_radius * 0.2, head_radius * 2.2, head_radius * 2.6), data.hair, head_radius)
	# Bras.
	_rounded(Rect2(center_x - body_width * 0.5 - unit * 0.07, body_top + unit * 0.02, unit * 0.07, body_height * 0.85), skin_color, unit * 0.03)
	_rounded(Rect2(center_x + body_width * 0.5, body_top + unit * 0.02, unit * 0.07, body_height * 0.85), skin_color, unit * 0.03)
	# Jambes (ou robe).
	if data.dress:
		_rounded(Rect2(center_x - body_width * 0.62, legs_top - unit * 0.02, body_width * 1.24, unit * 0.22), data.bottom, unit * 0.04)
		_rounded(Rect2(center_x - body_width * 0.3, legs_top + unit * 0.2, unit * 0.07, feet - legs_top - unit * 0.2), skin_color, unit * 0.03)
		_rounded(Rect2(center_x + body_width * 0.3 - unit * 0.07, legs_top + unit * 0.2, unit * 0.07, feet - legs_top - unit * 0.2), skin_color, unit * 0.03)
	else:
		_rounded(Rect2(center_x - body_width * 0.45, legs_top, body_width * 0.42, feet - legs_top), data.bottom, unit * 0.03)
		_rounded(Rect2(center_x + body_width * 0.03, legs_top, body_width * 0.42, feet - legs_top), data.bottom, unit * 0.03)
	# Corps.
	_rounded(Rect2(center_x - body_width * 0.5, body_top, body_width, body_height), data.top, unit * 0.06)
	# Tête ronde, cheveux courts sur le dessus, yeux.
	draw_circle(Vector2(center_x, head_y), head_radius, skin_color)
	if not data.long_hair:
		draw_arc(Vector2(center_x, head_y), head_radius * 0.92, PI * 1.08, PI * 1.92, 16, data.hair, head_radius * 0.45)
	else:
		draw_arc(Vector2(center_x, head_y), head_radius * 0.95, PI * 1.02, PI * 1.98, 16, data.hair, head_radius * 0.35)
	var eye := head_radius * 0.13
	draw_circle(Vector2(center_x - head_radius * 0.35, head_y + head_radius * 0.05), eye, Color("#1d1430"))
	draw_circle(Vector2(center_x + head_radius * 0.35, head_y + head_radius * 0.05), eye, Color("#1d1430"))
	draw_arc(Vector2(center_x, head_y + head_radius * 0.3), head_radius * 0.3, PI * 0.2, PI * 0.8, 10, Color("#7a3b2e"), maxf(1.0, head_radius * 0.08))
