extends RefCounted
# 0.0.9.29 (#377), refait en 0.0.9.40 (#391, choix de l'utilisateur, 22.12) : les boussoles des animaux, « bois et ambre »
# (boîtier de bois ficelé, verre ambre, cercle et aiguille en laiton ; modèle et images faits dans Blender :
# sources_blender/boussole/generer_boussole.py). Onglet Animaux du Créatif (une seule case, les autres dans son « + ») ;
# aussi en Survie si l'une est dans l'inventaire. À l'écran : scripts/animals/animal_compass.gd.
# - La boussole des animaux (ID, l'ancien détecteur : les mondes gardent le leur) : une patte au centre ; elle montre
#   toutes les espèces en même temps, une aiguille chacune (la plus proche de chaque espèce). Tab : « tous » (la patte), puis
#   chaque espèce, pris en compte aussitôt : les autres restent visibles, celle qu'on a choisie passe devant quand deux
#   aiguilles sont au même endroit (choix de l'utilisateur). Clic droit : la liste reste ouverte (molette ou Tab, comme B + T).
# - Une boussole par espèce (PREFIX + espèce) : elle ne pointe que vers cette espèce, son image au centre.
# Léger : la recherche se fait REFRESH fois par seconde (pas à chaque image) ; seule l'aiguille tourne à chaque image. Un
# seul modèle 3D pour les huit : seule l'image du centre change.
# Animaux connus du monde entier : les membres des familles déjà simulées (leur vraie place), sinon le centre du
# territoire de la famille (tiré de la graine).
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
const ID := "detecteur_animaux"
const PREFIX := "boussole_"
const COLOR := Color("#f2a93b")
const REFRESH := 0.25
const MODEL := "res://assets/items/boussole_animaux.glb"
const PAW := "res://assets/ui/animaux/patte.png"

# --- L'objet ---

# L'espèce d'une boussole (« boussole_renard » : « renard ») ; "" : tout autre objet, et la boussole de tous les animaux.
static func species_of(value: Dictionary) -> String:
	var id := str(value.get("objet", ""))
	return id.trim_prefix(PREFIX) if id.begins_with(PREFIX) else ""

static func is_detector(value: Dictionary) -> bool:
	return value.get("objet", "") == ID or not species_of(value).is_empty()

# Les huit boussoles, celle de tous les animaux d'abord.
static func ids() -> Array:
	return [ID] + AnimalSpecies.names().map(func(species: String) -> String: return PREFIX + species)

# L'image au centre : la patte ("") ou le portrait de l'espèce.
static func centre(species: String) -> Texture2D:
	var path := PAW if species.is_empty() else str(AnimalSpecies.SPECIES.get(species, {}).get("portrait", ""))
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null

# --- Le modèle 3D (vraie taille : 9 cm, base à y = 0, l'aiguille vers l'avant) ---

static var _meshes := {}
static var _materials := {}

# part : « Complet » (au sol), « Boitier », « Aiguille » et « Pointe » (en main : elles tournent). Chaque espèce a sa copie,
# lue du fichier (jamais relue dans la carte graphique), faite la première fois qu'on la voit.
static func mesh(species: String = "", part: String = "Complet") -> Mesh:
	var key := part + "/" + (species if part in ["Complet", "Boitier"] else "")
	if _meshes.has(key):
		return _meshes[key]
	var found: Mesh = null
	if ResourceLoader.exists(MODEL):
		var scene := ResourceLoader.load(MODEL, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if scene != null:
			var root := scene.instantiate()
			for node in root.find_children(part, "MeshInstance3D", true, false):
				found = (node as MeshInstance3D).mesh
			root.free()
	if found == null:
		var plain := CylinderMesh.new()
		plain.top_radius = 0.045
		plain.bottom_radius = 0.045
		plain.height = 0.018
		found = plain
	for surface in range(found.get_surface_count()):
		var original := found.surface_get_material(surface)
		found.surface_set_material(surface, _material(original.resource_name if original != null else "Bois", species))
	_meshes[key] = found
	return found

# Les matières du modèle (mêmes noms que dans Blender) ; seule « Centre » dépend de l'espèce.
static func _material(kind: String, species: String) -> StandardMaterial3D:
	var key := kind + ("/" + species if kind == "Centre" else "")
	if _materials.has(key):
		return _materials[key]
	var made := StandardMaterial3D.new()
	made.resource_name = kind
	match kind:
		"Ambre":
			# Un verre poli, qui garde un peu de lumière (on le retrouve dans l'herbe et la nuit).
			made.albedo_color = Color("#ea9526")
			made.roughness = 0.12
			made.metallic_specular = 0.7
			made.clearcoat_enabled = true
			made.emission_enabled = true
			made.emission = COLOR
			made.emission_energy_multiplier = 0.18
		"Laiton":
			made.vertex_color_use_as_albedo = true
			made.metallic = 0.55
			made.roughness = 0.32
		"Centre":
			made.albedo_texture = centre(species)
			made.roughness = 0.6
			made.metallic_specular = 0.2
			made.emission_enabled = true
			made.emission_texture = made.albedo_texture
			made.emission_energy_multiplier = 0.25
			made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_:
			made.vertex_color_use_as_albedo = true
			made.roughness = 0.82
	_materials[key] = made
	return made

# --- La recherche ---

# Espèces présentes, de la plus proche à la plus lointaine : [[distance, espèce, place (Vector3)]].
static func ranking(manager: Object, from: Vector3) -> Array:
	var best := {}
	if manager == null:
		return []
	for family in manager.families:
		var place := Vector3(family.home.x, from.y, family.home.y)
		var distance := Vector2(from.x, from.z).distance_to(family.home)
		if family.born and not family.members.is_empty():
			distance = INF
			for animal in family.members:
				var here: float = animal.position.distance_to(from)
				if here < distance:
					distance = here
					place = animal.position
		if not best.has(family.species) or distance < float(best[family.species][0]):
			best[family.species] = [distance, family.species, place]
	var result: Array = best.values()
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else str(a[1]) < str(b[1]))
	return result

# La liste de la boussole des animaux, toujours dans le même ordre : "" (la patte : tous), puis les espèces.
static func choices() -> Array:
	return [""] + AnimalSpecies.names()

# Le choix d'après (step 1) ou d'avant (-1) ; les espèces absentes de ce monde sont passées.
static func next_choice(ranked: Array, current: String, step: int = 1) -> String:
	var present := ranked.map(func(entry: Array) -> String: return str(entry[1]))
	var list := choices()
	var index := maxi(list.find(current), 0)
	for tries in range(list.size()):
		index = wrapi(index + step, 0, list.size())
		if str(list[index]).is_empty() or present.has(list[index]):
			return str(list[index])
	return ""

# Ce dont la boussole donne la distance : l'espèce voulue, sinon ("" : tous) la plus proche ; [] : il n'y en a pas.
static func shown(ranked: Array, wanted: String) -> Array:
	if wanted.is_empty():
		return ranked[0] if not ranked.is_empty() else []
	for entry: Array in ranked:
		if str(entry[1]) == wanted:
			return entry
	return []
