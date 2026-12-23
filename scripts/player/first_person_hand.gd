extends Node3D
# 0.0.8.54 (lot C1, #224, #225) : chaque geste (creuser, poser, ramasser, manger) est aussi joué par le corps du
# personnage (vu de dos, de face, son ombre : character_rig.gd).
signal gestured(name: String)
# 0.0.7.6 (demande de l'utilisateur, issue #201) : main droite vue à la première personne, en bas à droite, petite pour
# laisser voir le jeu. Elle tient l'objet choisi dans la barre : petit tas de la matière (terre, sable…), caillou, éclat,
# pomme ou noisette ; main vide : la main seule. La pioche garde son propre dessin (player.gd), la main est alors cachée.
# Modèle : assets/hands/main_droite.glb, fait dans Blender (sources_blender/main/generer_main.py), couleur de peau du
# personnage choisi. Elle descend un peu quand on creuse ou qu'on pose (nudge). Sans ombre ; enfant de la caméra.
const Inventory = preload("res://scripts/items/inventory.gd")
const Rocks = preload("res://scripts/nature/rocks.gd")
const Trees = preload("res://scripts/nature/trees.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")
const AnimalDetector = preload("res://scripts/animals/animal_detector.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const ToolModels = preload("res://scripts/items/tool_models.gd")
const Meat = preload("res://scripts/items/meat.gd")
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
const MODEL := "res://assets/hands/main_droite.glb"
# Place du poignet (repère de la caméra), taille ; doigts vers l'avant et un peu vers le centre, paume tournée vers soi.
const REST := Vector3(0.41, -0.29, -0.47)
const SCALE := 0.8
# Objet tenu : au creux de la paume (repère de la main), jamais plus grand que MAX_ITEM (pour ne pas cacher le jeu).
const PALM := Vector3(0.0, 0.014, -0.045)
# 0.0.8.7 (#245, demande de l'utilisateur : tout paraissait trop petit en main) : 15 cm (avant 7 cm).
const MAX_ITEM := 0.15
# 0.0.8.77 : un caillou s'enfonce un peu dans le creux de la main (part de sa hauteur) : les doigts se referment dessus.
const PALM_SINK := 0.18
# 0.0.9.8 (#337) : largeur du feu de camp porté, vu à la première personne (m).
# 0.0.9.13 (#343, signalé par l'utilisateur : il cachait la moitié de l'écran) : bien plus petit (avant 30 cm).
# 0.0.9.60 (signalé par l'utilisateur : on le voyait sous la main) : droit, posé sur les paumes (FIRE_ON_PALM, repère de la
# caméra, m) ; à deux mains, elles se rapprochent (FIRE_APART) pour le porter.
const FIRE_IN_HAND := 0.18
const FIRE_ON_PALM := Vector3(0.0, 0.015, 0.045)
const FIRE_APART := 0.72
# 0.0.9.60 : une torche est tenue debout, la main vers le bas du bâton (part de sa longueur), un peu raccourcie : on voit
# sa tête et sa flamme (avant : couchée en travers de la paume, la flamme hors de l'écran).
const TORCH_GRIP := 0.2
const TORCH_SHOWN := 0.75
const Plants = preload("res://scripts/nature/plants.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")

var hand: Node3D
# 0.0.7.10 : main gauche : la main droite en miroir gauche-droite (pouce toujours en haut), à gauche de l'écran.
var left := false
var rest := REST
var held: Node3D
var skin_material: StandardMaterial3D
# Matière des pierres du monde selon l'aspect (0 pierre, 1 calcaire, 2 silex) ; vide : couleur unie.
var stone_material := Callable()
var _materials := {}
var _tween: Tween

func setup(skin_id: String, stone: Callable = Callable(), left_hand: bool = false) -> void:
	left = left_hand
	name = "MainGauche" if left else "Main"
	stone_material = stone
	var fingers := Vector3(-0.3, 0.32, -1.0).normalized()
	var palm := Vector3(0.0, 1.0, 0.75).normalized()
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	# Dans Godot (export glTF), le modèle a les doigts vers -Z, la paume vers +Y et le pouce vers +X.
	basis = Basis(fingers.cross(palm), palm, -fingers).scaled(Vector3.ONE * SCALE)
	rest = REST
	if left:
		# Miroir par le plan vertical de la caméra (gauche ↔ droite) : le haut reste en haut.
		var mirror := Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
		basis = mirror * basis
		rest = _rest_for(false)
	position = rest
	_rest_basis = basis
	clock.impact.connect(func(clip: String) -> void: impact.emit(clip))
	var scene: PackedScene = load(MODEL) if ResourceLoader.exists(MODEL) else null
	if scene != null:
		hand = scene.instantiate()
		add_child(hand)
		# 0.0.8.17 (#224) : le modèle porte ses poses (formes de mélange, sources_blender/main/generer_main.py).
		var shapes: Array = hand.find_children("*", "MeshInstance3D", true, false)
		if not shapes.is_empty():
			pose_mesh = shapes[0]
	held = Node3D.new()
	held.name = "Tenu"
	held.position = PALM
	add_child(held)
	set_skin(skin_id)

# 0.0.8.21 (signalé par l'utilisateur : mains trop blanches sur le Web) : en rendu Compatibility (Web), la lumière est plus
# forte (world.gd, COMPAT_AMBIENT) : la peau claire saturait en blanc (mesuré sur captures : #dcc1a0 au PC, #ffffff au
# Web). La couleur des mains et des objets tenus y est assombrie (comme les feuilles des arbres, trees.gd).
# Le Web enlève aussi un peu de couleur (saturation 0,68) : elle est un peu renforcée ici.
const WEB_TONE := 0.52
const WEB_SATURATION := 1.4
static var _web := RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func web_tone(color: Color) -> Color:
	if not _web:
		return color
	var toned := Color.from_hsv(color.h, minf(color.s * WEB_SATURATION, 1.0), color.v * WEB_TONE, color.a)
	return toned

func set_skin(skin_id: String) -> void:
	if skin_material == null:
		skin_material = StandardMaterial3D.new()
		skin_material.roughness = 0.7
	skin_material.albedo_color = web_tone(CharacterPreview.tone_color(skin_id))
	if hand != null:
		for node in hand.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = skin_material
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# 0.0.9.40 (#391) : la boussole en main : penchée vers les yeux (radians), sa place par rapport à la paume (vue de la
# caméra, m) et ses aiguilles (0 devant, positif à droite, comme à l'écran) : la grande pour l'espèce choisie, une petite
# pointe pour chacune des autres (main "" : tous, seulement des petites).
const COMPASS_TILT := 0.75
const COMPASS_AT := Vector3(0.0, 0.012, 0.0)
var needle: MeshInstance3D
var needle_points: Array = []

func turn_needles(angles: Dictionary, main: String) -> void:
	if not is_instance_valid(needle):
		return
	needle.visible = angles.has(main)
	if needle.visible:
		needle.rotation.y = -float(angles[main])
	var others: Array = angles.keys().filter(func(kind: String) -> bool: return kind != main)
	while needle_points.size() < others.size():
		var point := MeshInstance3D.new()
		point.name = "Pointe"
		point.mesh = AnimalDetector.mesh("", "Pointe")
		point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		needle.get_parent().add_child(point)
		needle_points.append(point)
	for index in range(needle_points.size()):
		needle_points[index].visible = index < others.size()
		if index < others.size():
			needle_points[index].rotation.y = -float(angles[others[index]])

# L'objet en main (case choisie de la barre) ; {} : main vide.
func show_item(value: Dictionary) -> void:
	var grip := Vector3.ZERO
	needle = null
	needle_points = []
	_tool = false
	for child in held.get_children():
		child.queue_free()
	visible = value.get("objet", "") != "pioche"
	# 0.0.9.4 : un animal du Créatif (son portrait dans la case) : la main reste vide.
	if value.is_empty() or not Inventory.ITEMS.has(value.get("objet", "")) or not Inventory.animal_of(value).is_empty():
		hold_pose = ["", 0.0]
		_go_pose("", 0.0)
		return
	var id: String = value.objet
	var spec: Dictionary = Inventory.ITEMS[id]
	var shown: Dictionary = value.pile[-1] if value.has("pile") and not value.pile.is_empty() else value
	var made := MeshInstance3D.new()
	made.name = "Objet"
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size := 0.06
	if spec.has("matiere"):
		# Petit tas de la matière, posé dans la paume.
		var dome := SphereMesh.new()
		dome.radius = 0.5
		dome.height = 0.5
		dome.is_hemisphere = true
		made.mesh = dome
		made.material_override = _pile_material(id, spec.couleur)
		size = 0.065
		made.scale = Vector3(size, size * 0.9, size)
	else:
		match spec.get("forme", ""):
			"caillou", "eclat":
				made.mesh = Rocks.pebble_mesh(clampi(int(shown.get("forme", 1)), 1, 7))
				# 0.0.8.21 (demande de l'utilisateur : on le voyait mal) : éclat en main plus grand (avant 5 cm).
				size = minf(Rocks.PEBBLE_SIZES[clampi(int(shown.get("taille", 2)), 1, 7) - 1], _max_item()) if spec.forme == "caillou" else 0.08
				made.material_override = _stone(spec)
				# 0.0.8.77 (demande de l'utilisateur : les mains « pas parfaitement faites ») : un caillou allongé ne dépasse
				# plus la taille maximale dans sa plus grande longueur, et il repose DANS la paume (avant : centré sur elle, sa
				# moitié traversait la main et la cachait).
				var box: AABB = made.mesh.get_aabb()
				var flat := 1.0 if spec.forme == "caillou" else 0.6
				size = minf(size, _max_item() / maxf(maxf(box.size.x, box.size.z), box.size.y * flat))
				made.scale = Vector3(size, size * flat, size)
				made.position.y = -box.position.y * size * flat - box.size.y * size * flat * PALM_SINK
			"fruit":
				made.mesh = Trees._fruit_mesh(Trees.APPLE if id.begins_with("pomme") else Trees.HAZEL, id == "pomme" and int(shown.get("couleur", 1)) == 4)
				# 0.0.9.4 : noisette dessinée plus grande (Inventory.HAZELNUT_LOOK).
				size = minf(float(shown.get("diametre", Inventory.APPLE_SIZES[1] if id.begins_with("pomme") else 0.025)) * (Inventory.HAZELNUT_LOOK if id.begins_with("noisette") else 1.0), _max_item())
				if id == "pomme" and int(shown.get("couleur", 1)) != 4:
					made.material_override = _plain(Inventory.APPLE_COLORS[clampi(int(shown.get("couleur", 1)), 0, 4)])
				# 0.0.8.65 : pomme épluchée, noisette décortiquée : leur couleur claire.
				elif id in ["pomme_epluchee", "noisette_decortiquee"]:
					made.material_override = _plain(spec.couleur)
				made.scale = Vector3.ONE * size * 0.5
				made.position.y = size * 0.45
			# 0.0.9.6 (#326) : une viande dans la paume, à sa taille (au plus la taille des objets tenus).
			"viande":
				made.mesh = Meat.mesh(id)
				made.material_override = Meat.material()
				size = minf(Meat.size_of(id), _max_item() * 1.3)
				made.scale = Vector3.ONE * size
				made.position.y = Meat.lift(id) * size / Meat.size_of(id)
			# 0.0.8.4 (#213) : fibres (petite botte) et liane (rouleau) dans la paume.
			"fibre", "liane", "ficelle":
				made.mesh = Fibers.bundle_mesh() if spec.forme == "fibre" else (Fibers.coil_mesh() if spec.forme == "liane" else Fibers.cord_mesh())
				made.material_override = null if spec.forme == "liane" else _plain(spec.couleur)
				size = 0.6 if spec.forme == "fibre" else (0.3 if spec.forme == "liane" else 0.8)
				made.scale = Vector3.ONE * size
				made.position.y = 0.01
			# 0.0.8.6 (#211) : outil (à ficeler ou ficelé) en travers de la paume, raccourci pour ne pas cacher le jeu.
			"outil_brut", "outil_pierre":
				made.mesh = ToolModels.mesh(shown)
				# 0.0.8.9 (bug signalé par l'utilisateur : la pioche était de travers) : tenu comme un vrai outil, en repère de
				# la caméra : le manche dressé vers l'avant et un peu vers le centre, la tête en haut, la main sur le bas du manche.
				# 0.0.8.7 (#245) : 70 % de sa vraie taille.
				var want := Basis(Vector3.BACK, 0.35 * (-1.0 if left else 1.0)) * Basis(Vector3.RIGHT, -0.75)
				want = want.scaled(Vector3.ONE * 0.7)
				# 0.0.8.67 : selon la pose de repos de la main (pas celle d'un coup en cours).
				made.basis = _rest_basis.inverse() * want
				grip = _rest_basis.inverse() * (want * Vector3(0.0, -0.12, 0.0))
				_tool_want = want
				_tool = true
			# 0.0.8.5 (#211) : tête taillée dans la paume.
			"tete":
				made.mesh = StoneHeads.mesh("hache" if id == "tete_hache" else "pioche", 1.0)
				made.material_override = StoneHeads.material(int(shown.get("pierre", 1)))
				size = StoneHeads.scale_for("hache" if id == "tete_hache" else "pioche", int(shown.get("taille", 4)))
				made.scale = Vector3.ONE * size
				made.position.y = size * 0.2
			# 0.0.9.8 (#337, signalé par l'utilisateur : on ne le voyait pas à la première personne) : le feu de camp (son
			# modèle du sol, éteint ou en braises), porté réduit sur la paume (30 cm de large) pour ne pas cacher le jeu.
			"feu":
				made.mesh = load("res://scripts/items/fire.gd").campfire_mesh(int(shown.get("allume", 0)) == 1, Inventory.spent_fire(value))
				var fire_box: AABB = made.mesh.get_aabb()
				size = FIRE_IN_HAND / maxf(maxf(fire_box.size.x, fire_box.size.z), 0.01)
				made.basis = _rest_basis.inverse() * Basis.from_scale(Vector3.ONE * size)
				grip = _rest_basis.inverse() * (FIRE_ON_PALM + Vector3.UP * -fire_box.position.y * size)
			# 0.0.9.10 (#329) : la pelote de fibres : le bâton tenu vers l'avant et un peu vers le haut (sa vraie taille, 60 cm),
			# la ficelle et la pelote qui pendent du bout et se balancent quand on bouge (pelote.gd Dangle).
			"pelote":
				var Pelote: GDScript = load("res://scripts/animals/pelote.gd")
				made.mesh = Pelote.stick_mesh()
				made.material_override = Pelote.material()
				var side_p := -1.0 if left else 1.0
				var want_p := Basis(Vector3.UP, 0.15 * side_p) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.55)
				var turn_p := _rest_basis.inverse() * want_p
				made.basis = turn_p
				grip = -(turn_p * Vector3(0.0, 0.08, 0.0)) + Vector3(0.0, 0.0001, 0.0)
				var dangle: Node3D = Pelote.Dangle.new()
				dangle.anchor = made
				held.add_child(dangle)
			# 0.0.9.34 (#380) : la balle de fibres, dans la paume (sa vraie taille, 11 cm).
			"balle":
				var toy: GDScript = load("res://scripts/animals/pelote.gd")
				made.mesh = toy.toy_mesh()
				made.material_override = toy.material()
				made.position.y = toy.TOY * 0.8
			# 0.0.8.2 (#231) : orbe de retour, posée dans la paume.
			"orbe":
				made.mesh = ReturnOrb.mesh()
				size = minf(ReturnOrb.SIZE, _max_item())
				made.scale = Vector3.ONE * size
				made.position.y = size * 0.5
			# 0.0.9.40 (#391) : une boussole des animaux : le cadran penché vers les yeux, l'aiguille à part (elle tourne vers
			# l'animal, turn_needles).
			"boussole":
				var species := AnimalDetector.species_of(value)
				made.mesh = AnimalDetector.mesh(species, "Boitier")
				var turn_c := _rest_basis.inverse() * Basis(Vector3.RIGHT, COMPASS_TILT)
				made.basis = turn_c
				grip = _rest_basis.inverse() * COMPASS_AT
				needle = MeshInstance3D.new()
				needle.name = "Aiguille"
				needle.mesh = AnimalDetector.mesh(species, "Aiguille")
				needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				made.add_child(needle)
			# 0.0.7.8 : bâton ou tronc en travers de la paume (raccourci pour ne pas cacher le jeu).
			# 0.0.8.83 (demande de l'utilisateur : les premières armes) : l'épieu tenu pointe devant (vers le milieu de l'écran,
			# un peu vers le haut), la main au premier tiers ; le gourdin dressé comme un outil, la main sur la poignée. Leur
			# vraie taille (un épieu de 1,6 m dépasse loin devant) ; l'autre main vient sur le manche pendant un coup.
			"bois" when Inventory.is_weapon(id):
				made.mesh = load("res://scripts/items/fire.gd").wood_model(Inventory.flat(id, shown))
				var thick_w := float(shown.get("epaisseur", 3.0)) / 100.0
				var long_w := float(shown.get("longueur", 1.0))
				var side_w := -1.0 if left else 1.0
				var want_w: Basis
				var grip_share: float
				if id == "epieu":
					want_w = Basis(Vector3.UP, 0.1 * side_w) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.12)
					grip_share = 0.3
				else:
					# Comme la hache : raccourci (75 %) pour ne pas cacher le jeu pendant le coup.
					want_w = (Basis(Vector3.BACK, 0.35 * side_w) * Basis(Vector3.RIGHT, -0.7)).scaled(Vector3.ONE * 0.75)
					grip_share = 0.15
				var turn_w := _rest_basis.inverse() * want_w
				made.basis = turn_w * Basis.from_scale(Vector3(thick_w, long_w, thick_w))
				grip = -(turn_w * Vector3(0.0, (grip_share - 0.5) * long_w, 0.0)) + Vector3(0.0, 0.0001, 0.0)
				_tool_want = want_w
				_tool = true
			"bois" when id in ["torche", "torche_forte"]:
				var Fire: GDScript = load("res://scripts/items/fire.gd")
				made.mesh = Fire.wood_model(Inventory.flat(id, shown))
				if made.mesh == null:
					made.mesh = CylinderMesh.new()
					made.material_override = Trees.material(clampi(int(shown.get("essence", 0)), 0, 3), "bark")
				var thick_t := float(shown.get("epaisseur", 3.0)) / 100.0
				var long_t := float(shown.get("longueur", 0.55))
				var side_t := -1.0 if left else 1.0
				var want_t := (Basis(Vector3.BACK, 0.12 * side_t) * Basis(Vector3.RIGHT, -0.5)).scaled(Vector3.ONE * TORCH_SHOWN)
				var turn_t := _rest_basis.inverse() * want_t
				made.basis = turn_t * Basis.from_scale(Vector3(thick_t, long_t, thick_t))
				grip = turn_t * Vector3(0.0, (0.5 - TORCH_GRIP) * long_t, 0.0)
				# 0.0.8.44 : allumée : une flamme au bout (à sa vraie taille malgré l'échelle du bâton).
				if int(shown.get("allume", 0)) == 1:
					var flame := MeshInstance3D.new()
					flame.name = "Flamme"
					flame.mesh = Fire.torch_flame_mesh()
					flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var tall := 0.65 if id == "torche_forte" else 0.5
					flame.scale = Vector3(tall / thick_t, tall / long_t, tall / thick_t)
					flame.position = Vector3(0.0, 0.54, 0.0)
					made.add_child(flame)
			"bois":
				var stick := CylinderMesh.new()
				stick.top_radius = 0.42
				stick.bottom_radius = 0.5
				stick.height = 1.0
				stick.radial_segments = 8
				made.mesh = stick
				# 0.0.8.7 (demande de l'utilisateur : le bois paraissait plus petit qu'en vrai) : jusqu'à 10 cm (20 cm à deux mains)
				# d'épaisseur et 50 cm de long (avant 5 cm, 12 cm et 30 cm).
				var thick := minf(float(shown.get("epaisseur", 3.0)) / 100.0, 0.1 if not both else 0.2)
				# 0.0.8.53 : archet : son modèle (Blender), avec ses matières.
				var special: Mesh = load("res://scripts/items/fire.gd").wood_model({"objet": id, "essence": int(shown.get("essence", 1))})
				if special != null:
					made.mesh = special
				else:
					made.material_override = Trees.material(clampi(int(shown.get("essence", 0)), 0, 3), "bark")
				made.scale = Vector3(thick, minf(float(shown.get("longueur", 1.0)), 0.5), thick)
				made.rotation.z = -PI * 0.5 if special != null else PI * 0.5
				made.position.y = thick * 0.5
			# 0.0.8.15 (#239) : plante arrachée (debout, petite) et motte de gazon, dans la paume.
			"plante":
				made.mesh = Plants.mesh(Plants.kind_of(spec.get("plante", 0)))
				size = 0.22 / Plants.SIZES[Plants.kind_of(spec.get("plante", 0))]
				made.scale = Vector3.ONE * size
			"gazon":
				made.mesh = GroundItems.turf_mesh()
				made.scale = Vector3.ONE * 0.55
				made.position.y = 0.012
			# 0.0.8.23 : feuilles : le petit tas du sol (son arbre), réduit pour tenir dans la paume.
			"feuilles":
				var essence := clampi(int(shown.get("essence", 0)), 0, 3)
				made.mesh = GroundItems.leaf_pile_mesh(essence, 1)
				made.material_override = Trees.material(essence, "leaves")
				made.scale = Vector3.ONE * (0.16 / maxf(Trees.leaf_plate(essence), 0.1))
	# 0.0.8.17 (#224) : la main serre ce qu'elle tient (selon l'objet).
	hold_pose = _hold_pose_for(spec)
	_go_pose(hold_pose[0], hold_pose[1])
	# La paume regarde vers +Y (repère de la main) : l'objet repose dessus.
	made.position = grip if grip != Vector3.ZERO else Vector3(0.0, made.position.y, 0.0)
	held.add_child(made)

func _stone(spec: Dictionary) -> Material:
	var look: int = int(spec.get("aspect", -1))
	if look >= 0 and stone_material.is_valid():
		return stone_material.call(look)
	return _plain(spec.couleur)

func _plain(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = web_tone(color)
		made.roughness = 0.6
		# 0.0.8.4 : brins de fibres plats : visibles des deux côtés.
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = made
	return _materials[key]

# Tas de matière : couleur de la matière, avec du grain (bruit fait une fois par matière).
func _pile_material(id: String, color: Color) -> StandardMaterial3D:
	var key := "tas/" + id
	if not _materials.has(key):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.35 if id in ["sable", "gravier"] else 0.12
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR if id == "gravier" else FastNoiseLite.TYPE_SIMPLEX
		var grain := NoiseTexture2D.new()
		grain.width = 64
		grain.height = 64
		grain.seamless = true
		grain.noise = noise
		var made := StandardMaterial3D.new()
		made.albedo_texture = grain
		made.albedo_color = web_tone(Color(minf(color.r * 1.5, 1.0), minf(color.g * 1.5, 1.0), minf(color.b * 1.5, 1.0)))
		made.roughness = 0.95 if id != "boue" else 0.35
		made.uv1_scale = Vector3(2.0, 2.0, 2.0)
		_materials[key] = made
	return _materials[key]

# Petit mouvement quand on creuse ou qu'on pose.
func nudge() -> void:
	if not is_inside_tree():
		return
	if _tween != null:
		_tween.kill()
	position = rest
	_tween = create_tween()
	_tween.tween_property(self, "position", rest + Vector3(0.01 if left else -0.01, -0.03, 0.02), 0.08).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", rest, 0.14).set_ease(Tween.EASE_IN_OUT)

# 0.0.7.10 (demande de l'utilisateur) : objet lourd porté à deux mains : les deux mains glissent vers le centre de
# l'écran (l'objet tenu entre elles), puis reviennent à leur place quand on le lâche.
const TWO_HANDS_REST := Vector3(0.15, -0.25, -0.5)
var both := false
# 0.0.8.57 : la main qui prend l'objet choisi (la gauche) : c'est elle qui tient l'objet lourd, entre les deux mains.
var active := false

# 0.0.9.60 : l'écart des deux mains (1 : TWO_HANDS_REST ; le feu de camp : FIRE_APART).
var apart := 1.0

func set_both(value: bool, spread: float = 1.0) -> void:
	if value == both and is_equal_approx(spread, apart):
		return
	both = value
	apart = spread
	rest = _rest_for(both)
	_center_held()
	if not is_inside_tree():
		position = rest
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "position", rest, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

# L'objet glisse au milieu, entre les deux mains (repère de la caméra ramené à celui de la main).
func _center_held() -> void:
	if is_instance_valid(held) and active:
		held.position = PALM + (_rest_basis.inverse() * Vector3(-_rest_for(true).x, 0.03, 0.0) if both else Vector3.ZERO)

# Objet tenu : petit dans une main ; plus grand (jusqu'à 16 cm) porté à deux mains, entre elles.
func _max_item() -> float:
	return 0.16 if both else MAX_ITEM

# 0.0.8.4 (demande de l'utilisateur) : récolter (R maintenu) : la main s'avance vers la plante, la saisit et tire par
# petits coups pendant que l'anneau se remplit ; share : 0 à 1 (0 : elle revient à sa place).
const PULL_REACH := Vector3(-0.08, -0.14, -0.2)
var pulling := false

func pull(share: float, time: float) -> void:
	if share <= 0.0:
		if pulling:
			pulling = false
			_go_pose(hold_pose[0], hold_pose[1])
			if is_inside_tree():
				if _tween != null:
					_tween.kill()
				_tween = create_tween()
				_tween.tween_property(self, "position", rest + Vector3(0.0, 0.04, 0.03), 0.1).set_ease(Tween.EASE_OUT)
				_tween.tween_property(self, "position", rest, 0.18).set_ease(Tween.EASE_IN_OUT)
			else:
				position = rest
		return
	if not pulling and _tween != null:
		_tween.kill()
	if not pulling:
		_go_pose("prise", 1.0)
	pulling = true
	var reach := minf(share * 3.0, 1.0)
	var tug := sin(time * 16.0) * 0.012 * reach
	var toward := Vector3(-PULL_REACH.x if left else PULL_REACH.x, PULL_REACH.y, PULL_REACH.z)
	position = rest + toward * reach + Vector3(0.0, tug, -tug * 0.6)

# 0.0.8.7 (demande de l'utilisateur : à 60° de champ de vision, les bras sortaient de l'écran) : la place des mains suit le
# champ de vision (réglée pour 75°) : plus il est étroit, plus elles se rapprochent du centre.
var view_scale := 1.0

static func scale_for_fov(fov: float) -> float:
	return tan(deg_to_rad(clampf(fov, 30.0, 120.0)) * 0.5) / tan(deg_to_rad(75.0) * 0.5)

func _rest_for(two: bool) -> Vector3:
	var base := TWO_HANDS_REST if two else REST
	return Vector3(base.x * (apart if two else 1.0) * (-1.0 if left else 1.0) * view_scale, base.y * view_scale, base.z)

func set_view_scale(value: float) -> void:
	view_scale = value
	rest = _rest_for(both)
	_center_held()
	if not pulling:
		position = rest

# --- 0.0.8.17 (#224, demande de l'utilisateur) : animations des bras et des mains à la première personne ---
# La main a des poses (formes de mélange du modèle) : prise (serrer), griffe (creuser), ouverte (poser), pince (pouce et
# index). Elle passe de l'une à l'autre en douceur (POSE_SPEED). Au repos, elle serre ce qu'elle tient (hold_pose) ;
# gestes : creuser (griffe qui gratte vers soi), poser (main ouverte qui pousse), ramasser (elle s'avance ouverte, se
# ferme, revient), récolter et arracher (elle serre et tire), manger (le fruit monte vers la bouche).
const POSES := ["prise", "griffe", "ouverte", "pince"]
const POSE_SPEED := 14.0
const DIG_REACH := Vector3(-0.03, -0.09, -0.12)
const GRAB_REACH := Vector3(-0.06, -0.16, -0.22)
const PLACE_REACH := Vector3(-0.02, -0.06, -0.14)
# 0.0.8.54 (#250) : prendre dans une poche (en bas, sur le côté) ou dans le sac (en bas, en arrière, à la hanche).
# 0.0.8.57 : « main » : prendre l'objet dans l'autre main (la main gauche va vers la droite, au milieu de l'écran).
const FETCH_REACH := {"poche": Vector3(0.08, -0.42, 0.12), "sac": Vector3(0.16, -0.38, 0.3), "main": Vector3(-0.3, -0.03, -0.02)}
const MOUTH := Vector3(-0.3, 0.12, 0.05)
var pose_mesh: MeshInstance3D
var hold_pose := ["", 0.0]
var _pose_goal := {}
var _pose_now := {}
var _gesture_left := 0.0

static func _hold_pose_for(spec: Dictionary) -> Array:
	if spec.has("matiere"):
		return ["prise", 0.25]
	match spec.get("forme", ""):
		"caillou", "eclat", "fruit", "tete", "orbe", "viande":
			return ["prise", 0.55]
		"boussole":
			return ["prise", 0.4]
		"fibre", "ficelle", "plante":
			return ["pince", 0.7]
		"liane", "gazon", "feuilles", "feu":
			return ["prise", 0.35]
		"outil_brut", "outil_pierre", "bois":
			return ["prise", 0.9]
	return ["", 0.0]

# Pose voulue (une seule à la fois ; "" : la main de base).
func _go_pose(name: String, amount: float) -> void:
	for each in POSES:
		_pose_goal[each] = amount if each == name else 0.0

func pose_value(name: String) -> float:
	return float(_pose_now.get(name, 0.0))

func _process(delta: float) -> void:
	clock.tick(delta)
	_apply_strike()
	_follow()
	_apply_reach()
	if _fetch_left > 0.0:
		_fetch_left -= delta
		if _fetch_left <= 0.0:
			impact.emit("prendre")
	if _gesture_left > 0.0:
		_gesture_left -= delta
		if _gesture_left <= 0.0 and not pulling:
			_go_pose(hold_pose[0], hold_pose[1])
	if pose_mesh == null or pose_mesh.mesh == null:
		return
	var step := minf(1.0, delta * POSE_SPEED)
	for name: String in _pose_goal:
		var now := lerpf(float(_pose_now.get(name, 0.0)), float(_pose_goal[name]), step)
		if absf(now - float(_pose_now.get(name, 0.0))) < 0.0005 and absf(now - float(_pose_goal[name])) < 0.001:
			now = float(_pose_goal[name])
		_pose_now[name] = now
		var index := pose_mesh.find_blend_shape_by_name(name)
		if index >= 0:
			pose_mesh.set_blend_shape_value(index, now)

func _side(offset: Vector3) -> Vector3:
	return Vector3(-offset.x if left else offset.x, offset.y, offset.z)

func _gesture(pose: String, amount: float, reach: Vector3, out_seconds: float, back_seconds: float, turn: float = 0.0) -> void:
	_go_pose(pose, amount)
	_gesture_left = out_seconds + back_seconds
	if not is_inside_tree() or pulling:
		return
	if _tween != null:
		_tween.kill()
	position = rest
	rotation.x = 0.0
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position", rest + _side(reach), out_seconds).set_ease(Tween.EASE_OUT)
	if turn != 0.0:
		_tween.tween_property(self, "rotation:x", turn, out_seconds).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_property(self, "position", rest, back_seconds).set_ease(Tween.EASE_IN_OUT)
	if turn != 0.0:
		_tween.tween_property(self, "rotation:x", 0.0, back_seconds).set_ease(Tween.EASE_IN_OUT)

# Creuser, casser à la main : les doigts en griffe plongent devant soi, puis grattent vers soi (0.0.8.67 : un coup).
func dig() -> void:
	strike("creuser_main")

# --- 0.0.8.67 (demandes de l'utilisateur) : les coups (hache, pioche, creuser, casser) ---
# Un coup a un élan, une frappe, un impact et un retour (gesture_clock.gd) ; la main suit ses images vues à la première
# personne (character_animations.gd, PREMIERE, faites dans Blender : mêmes durées et même impact que le corps). Elle
# envoie « impact » au moment exact du choc (le son s'y calera). L'autre main l'aide quand elle est libre (leader) :
# elle vient serrer le manche (hache, pioche : coup à deux mains, seulement pendant le coup) ou fait le même geste en
# miroir (casser du bois). « extra » : un objet qui suit le même mouvement (la pioche de fer du Créatif, player.gd).
signal impact(clip: String)
const GestureClock = preload("res://scripts/player/gesture_clock.gd")
const Animations = preload("res://scripts/player/character_animations.gd")
# L'autre main serre le manche à cette distance de son bout (m, à la taille du modèle de l'outil), au-dessus de la main
# qui porte l'outil (elle le tient à 12 cm du bout).
const OTHER_GRIP := 0.28
var clock := GestureClock.new()
var strike_offset := Vector3.ZERO
var strike_turn := Basis.IDENTITY
var other_weight := 0.0
var other_mode := ""
# Faux : l'autre main ne vient pas aider (la pioche de fer du Créatif n'est pas tenue par ce modèle de main).
var other_allowed := true
var leader: Node3D
# Vrai : cette main est libre (elle ne porte rien) et peut aider l'autre.
var free_hand := true
var extra: Node3D
var extra_rest := Transform3D.IDENTITY
var _rest_basis := Basis.IDENTITY
var _tool := false
var _tool_want := Basis.IDENTITY
var _striking := false
var _following := false

# Un coup déclenché par un clic ; interval : le temps jusqu'au suivant si le clic reste maintenu (0 : un seul coup).
func strike(clip: String, interval: float = 0.0) -> void:
	clock.strike(clip, interval)

# L'image d'un coup à l'instant u : [x, y, z, rx, ry, rz, prise, griffe, ouverte, pince, pose, autre].
static func view_sample(part: String, at: float) -> Array:
	var data: Dictionary = Animations.PREMIERE.get(part, {})
	if data.is_empty():
		return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var images: Array = data.images
	var place := clampf(at, 0.0, 1.0) * (images.size() - 1)
	var first := mini(int(floor(place)), images.size() - 1)
	var second := mini(first + 1, images.size() - 1)
	var t := place - first
	var a: Array = images[first]
	var b: Array = images[second]
	var made := []
	made.resize(a.size())
	for index in range(a.size()):
		made[index] = lerpf(float(a[index]), float(b[index]), t)
	return made

func _apply_strike() -> void:
	if clock.weight <= 0.0 or clock.part == "":
		if _striking:
			_striking = false
			strike_offset = Vector3.ZERO
			strike_turn = Basis.IDENTITY
			other_weight = 0.0
			if not pulling and not eating:
				position = rest
			basis = _rest_basis
			_go_pose(hold_pose[0], hold_pose[1])
			_move_extra()
		return
	_striking = true
	if _tween != null:
		_tween.kill()
		_tween = null
	var now := view_sample(clock.part, clock.u)
	if clock.blend < 1.0 and clock.from_part != "":
		var before := view_sample(clock.from_part, clock.from_u)
		var t := smoothstep(0.0, 1.0, clock.blend)
		for index in range(now.size()):
			now[index] = lerpf(float(before[index]), float(now[index]), t)
	var weight: float = clock.weight
	# Décrit pour la main gauche : retourné pour la droite.
	var side := 1.0 if left else -1.0
	strike_offset = Vector3(float(now[0]) * side * view_scale, float(now[1]) * view_scale, float(now[2])) * weight
	strike_turn = Basis.from_euler(Vector3(deg_to_rad(float(now[3])), deg_to_rad(float(now[4])) * side, deg_to_rad(float(now[5])) * side) * weight)
	position = rest + strike_offset
	basis = strike_turn * _rest_basis
	var pose_weight := float(now[10]) * weight
	for index in range(POSES.size()):
		var kept: float = float(hold_pose[1]) if hold_pose[0] == POSES[index] else 0.0
		_pose_goal[POSES[index]] = lerpf(kept, float(now[6 + index]), pose_weight)
	other_weight = float(now[11]) * weight if other_allowed else 0.0
	other_mode = str(Animations.PREMIERE.get(clock.clip, {}).get("autre", ""))
	_move_extra()

func _move_extra() -> void:
	if extra != null and is_instance_valid(extra):
		extra.transform = Transform3D(strike_turn * extra_rest.basis, extra_rest.origin + strike_offset)

# Un point du manche de l'outil tenu (repère de la caméra), à « along » m de son bout.
func handle_point(along: float) -> Vector3:
	return position + strike_turn * (_rest_basis * PALM + _tool_want * Vector3(0.0, -0.12 + along, 0.0))

# Cette main aide l'autre (leader) pendant son coup, si elle est libre.
func _follow() -> void:
	var weight := 0.0
	if leader != null and is_instance_valid(leader) and free_hand and not pulling and not eating:
		weight = leader.other_weight if leader.other_mode == "miroir" or (leader.other_mode == "manche" and leader._tool) else 0.0
	if weight <= 0.001:
		if _following:
			_following = false
			position = rest
			basis = _rest_basis
			_go_pose(hold_pose[0], hold_pose[1])
		return
	_following = true
	if _tween != null:
		_tween.kill()
		_tween = null
	if leader.other_mode == "miroir":
		var offset: Vector3 = leader.strike_offset
		var turn: Vector3 = leader.strike_turn.get_euler()
		position = rest + Vector3(-offset.x, offset.y, offset.z)
		basis = Basis.from_euler(Vector3(turn.x, -turn.y, -turn.z)) * _rest_basis
		for name: String in POSES:
			_pose_goal[name] = float(leader._pose_goal.get(name, 0.0))
		return
	# Sur le manche : la paume vient sur lui, la main tourne avec l'outil.
	var turned := Basis.IDENTITY.slerp(leader.strike_turn.orthonormalized(), weight)
	var grip: Vector3 = leader.handle_point(OTHER_GRIP) - (leader.strike_turn * _rest_basis) * PALM
	position = rest.lerp(grip, weight)
	basis = turned * _rest_basis
	_go_pose("prise", 0.9 * weight)

# --- 0.0.9.36 (#364, demande de l'utilisateur : la main suit vraiment le dos) : la main va à un point du monde ---
# animal_gesture.gd donne à chaque image le point touché, la direction des doigts et celle de la paume (monde), et le
# poids (0 : la place de repos). La main prend sa vraie taille, tourne toujours du même côté (le pouce passe par le
# dedans) ; un vrai bras (assets/hands/bras.glb : avant-bras et bras, sans ombre) la relie à l'épaule, le poignet se plie
# (forme « poignet »). L'autre main descend, hors du chemin.
const ARM_MODEL := "res://assets/hands/bras.glb"
const CONTACT := Vector3(0.0, 0.012, -0.055)
const FOREARM := 0.25
const UPPER_ARM := 0.28
const WRIST_BEND := deg_to_rad(40.0)
const ELBOW_SIDE := Vector3(-0.62, -0.72, 0.3)
const LOWERED := Vector3(0.05, -0.2, 0.06)
const ARM_STRETCH := 1.6
var reach_weight := 0.0
var reach_point := Vector3.ZERO
var reach_fingers := Vector3.FORWARD
var reach_palm := Vector3.DOWN
var reach_open := -1.0
var reach_shoulder := Vector3.ZERO
var arm: Node3D
var forearm: MeshInstance3D
var upper_arm: MeshInstance3D
var _reaching := false

# open : doigts détendus (0 à 1) ; -1 : la main garde ce qu'elle tient.
func reach(weight: float, point: Vector3, fingers: Vector3, palm: Vector3, open: float, shoulder: Vector3) -> void:
	reach_weight = weight
	reach_point = point
	reach_fingers = fingers
	reach_palm = palm
	reach_open = open
	reach_shoulder = shoulder

func _make_arm() -> void:
	arm = (load(ARM_MODEL) as PackedScene).instantiate()
	arm.name = "Bras"
	get_parent().add_child(arm)
	forearm = arm.find_child("AvantBras", true, false)
	upper_arm = arm.find_child("Bras", true, false)
	for part: MeshInstance3D in [forearm, upper_arm]:
		part.material_override = skin_material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _apply_reach() -> void:
	# L'autre main (libre ou non) s'écarte pendant le geste.
	if leader != null and is_instance_valid(leader) and not _following:
		if leader.reach_weight > 0.0 or _reaching:
			_reaching = leader.reach_weight > 0.0
			position = rest + _side(LOWERED) * leader.reach_weight
		return
	if reach_weight <= 0.0:
		if _reaching:
			_reaching = false
			held.visible = true
			if not _striking:
				position = rest
				basis = _rest_basis
			_go_pose(hold_pose[0], hold_pose[1])
			_bend_wrist(0.0)
			if arm != null:
				arm.visible = false
		return
	_reaching = true
	if _tween != null:
		_tween.kill()
		_tween = null
	var camera: Node3D = get_parent()
	var into := camera.global_transform.affine_inverse()
	var w := reach_weight
	var f0 := -_rest_basis.z.normalized()
	var p0 := _rest_basis.y.normalized()
	var f1 := (into.basis * reach_fingers).normalized()
	var p1 := (into.basis * reach_palm).normalized()
	var f := f0.slerp(f1, w).normalized()
	p0 = (p0 - f * p0.dot(f)).normalized()
	p1 = (p1 - f * p1.dot(f)).normalized()
	# La paume se retourne toujours du même côté (pas de saut quand elle est presque à l'opposé).
	var roll := p0.signed_angle_to(p1, f) * (1.0 if left else -1.0)
	if roll < -PI * 0.5:
		roll += TAU
	var p := p0.rotated(f, roll * w * (1.0 if left else -1.0))
	var size := lerpf(SCALE, 1.0, w)
	var x := f.cross(p) * (-1.0 if left else 1.0)
	basis = Basis(x * size, p * size, -f * size)
	var goal := into * reach_point - basis * CONTACT
	position = rest.lerp(goal, w)
	if reach_open >= 0.0:
		_go_pose("ouverte", reach_open * w)
		held.visible = false
	else:
		held.visible = true
	_place_arm(into, f, p, size, w)

# L'avant-bras part du poignet, le coude vers le dehors et le bas ; trop loin, le bras s'allonge un peu (ARM_STRETCH au
# plus, il reste droit : ça ne se voit pas), puis l'épaule suit.
func _place_arm(into: Transform3D, f: Vector3, p: Vector3, size: float, w: float) -> void:
	if arm == null:
		if not ResourceLoader.exists(ARM_MODEL):
			return
		_make_arm()
	arm.visible = visible and w > 0.02
	var shoulder := into * reach_shoulder
	var wrist := position
	var line := wrist - shoulder
	var longer := clampf(line.length() / ((UPPER_ARM + FOREARM) * size * 0.985), 1.0, ARM_STRETCH)
	var a := UPPER_ARM * size * longer
	var b := FOREARM * size * longer
	var most := (a + b) * 0.985
	if line.length() > most:
		shoulder = wrist - line.normalized() * most
		line = wrist - shoulder
	var gap := maxf(line.length(), absf(a - b) + 0.02)
	var along := line.normalized()
	var side := into.basis * (camera_turn() * Vector3(ELBOW_SIDE.x if left else -ELBOW_SIDE.x, ELBOW_SIDE.y, ELBOW_SIDE.z))
	side = (side - along * side.dot(along)).normalized()
	var reach_a := (a * a - b * b + gap * gap) / (2.0 * gap)
	var elbow := shoulder + along * reach_a + side * sqrt(maxf(a * a - reach_a * reach_a, 0.0))
	var back := (elbow - wrist).normalized()
	forearm.transform = Transform3D(_along(back, p, size, longer), wrist)
	upper_arm.transform = Transform3D(_along((shoulder - elbow).normalized(), p, size, longer), elbow)
	_bend_wrist(atan2(back.dot(-p), maxf(back.dot(-f), 0.05)) / WRIST_BEND * w)

func camera_turn() -> Basis:
	var camera: Node3D = get_parent()
	var ahead := -camera.global_transform.basis.z
	return Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))

static func _along(back: Vector3, up: Vector3, size: float, longer: float) -> Basis:
	var y := up - back * up.dot(back)
	y = y.normalized() if y.length() > 0.01 else back.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(back) * size, y * size, back * size * longer)

func _bend_wrist(amount: float) -> void:
	if pose_mesh == null or pose_mesh.mesh == null:
		return
	var index := pose_mesh.find_blend_shape_by_name("poignet")
	if index >= 0:
		pose_mesh.set_blend_shape_value(index, clampf(amount, -1.0, 1.5))

# Poser : la main s'ouvre et pousse vers l'avant.
# 0.0.8.74 : un vrai geste (élan, la main touche, retour : clip « poser »), que le corps suit au même instant ;
# interval : le temps jusqu'à la pose suivante si le clic reste maintenu.
func place(interval: float = 0.0) -> void:
	strike("poser", interval)

# 0.0.8.54 (#250) : prendre un objet dans une poche ou dans le sac : la main y descend (hors de la vue), le prend et le
# ramène devant soi.
# 0.0.8.75 : le moment où la main arrive à la poche ou au sac est annoncé (impact « prendre » : le son s'y calera).
const FETCH_OUT := 0.14
var _fetch_left := 0.0

func fetch(place: String) -> void:
	gestured.emit("fetch")
	_fetch_left = FETCH_OUT
	_gesture("prise", 0.7, FETCH_REACH.get(place, FETCH_REACH.poche), FETCH_OUT, 0.22)

# Ramasser : la main s'avance ouverte vers le sol, se ferme sur l'objet, revient.
# 0.0.8.74 : un vrai geste (clip « ramasser » : la main ouverte plonge, se ferme en touchant, revient).
func grab() -> void:
	strike("ramasser")

# Manger (share : 0 à 1 ; 0 : la main revient) : le fruit monte vers la bouche, en bas au milieu de l'écran.
var eating := false
var bites := -1

func eat(share: float) -> void:
	if share <= 0.0:
		bites = -1
		if eating:
			eating = false
			_go_pose(hold_pose[0], hold_pose[1])
			position = rest
			rotation.x = 0.0
		return
	if not eating and _tween != null:
		_tween.kill()
	eating = true
	_go_pose("prise", 0.8)
	var reach := smoothstep(0.0, 0.35, share)
	var chew := sin(share * 40.0) * 0.008 * reach
	# 0.0.8.74 : chaque bouchée (le fruit touche la bouche) est annoncée (« impact » : le son s'y calera).
	var bite := floori((share * 40.0 + PI * 0.5) / TAU) if reach >= 1.0 else -1
	if bite > bites:
		impact.emit("manger")
	bites = bite
	position = rest + _side(MOUTH) * reach + Vector3(0.0, chew, 0.0)
	rotation.x = 0.5 * reach
