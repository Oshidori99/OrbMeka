extends RefCounted

# 0.0.8.91 (chantier d'optimisation, idée S1, #302) : les points d'un modèle, gardés du côté du processeur.
# Mesuré (docs/idees/optimisation.md) : relire un modèle dans la carte graphique (surface_get_arrays,
# create_convex_shape, get_faces) fait attendre que l'image en cours soit finie : 1 ms sur une carte rapide, une image
# entière (25 à 60 ms) sur un PC bon marché. Le jeu relisait le même modèle à chaque coupe d'arbre, à chaque morceau posé,
# à chaque rocher d'une nouvelle forme.
# Règle : un modèle fabriqué par le jeu garde ses tableaux dès sa fabrication (keep) ; un modèle venu d'un fichier est lu
# une seule fois (of), puis gardé. Les tableaux sont rangés sur le modèle lui-même : ils partent avec lui.
#
# À respecter : les tableaux rendus par of() sont partagés. On peut remplacer un tableau de la liste
# (arrays[Mesh.ARRAY_VERTEX] = autre), jamais écrire dedans (points[i] = …) sans l'avoir copié (duplicate()) : on
# abîmerait le modèle d'origine pour tout le monde.
# Les points, les triangles, les images (UV) et les couleurs sont exactement ceux du modèle. Les normales ne repassent
# plus par la carte graphique, qui les arrondissait un peu à chaque relecture (au plus 0,0001) : elles restent celles
# du modèle d'origine.

const KEPT := "tableaux_gardes"

# À appeler juste après add_surface_from_arrays(…, arrays) : les tableaux de la dernière surface ajoutée.
static func keep(made: Mesh, arrays: Array) -> void:
	var kept: Array = made.get_meta(KEPT, [])
	kept.resize(made.get_surface_count())
	kept[made.get_surface_count() - 1] = arrays.duplicate()
	made.set_meta(KEPT, kept)

# Les tableaux d'une surface (liste neuve, tableaux partagés) ; lus dans la carte graphique la première fois seulement.
static func of(made: Mesh, surface: int) -> Array:
	var kept: Array = made.get_meta(KEPT, [])
	if surface < kept.size() and kept[surface] != null:
		return (kept[surface] as Array).duplicate()
	var arrays := made.surface_get_arrays(surface)
	if kept.size() < made.get_surface_count():
		kept.resize(made.get_surface_count())
	if surface < kept.size():
		kept[surface] = arrays
		made.set_meta(KEPT, kept)
	return arrays.duplicate()

static func has(made: Mesh, surface: int) -> bool:
	var kept: Array = made.get_meta(KEPT, [])
	return surface < kept.size() and kept[surface] != null

# Octets gardés pour un modèle (mesures).
static func size_of(made: Mesh) -> int:
	var total := 0
	for arrays in made.get_meta(KEPT, []):
		if arrays == null:
			continue
		for values in arrays:
			if values is PackedVector3Array:
				total += values.size() * 12
			elif values is PackedVector2Array:
				total += values.size() * 8
			elif values is PackedFloat32Array or values is PackedInt32Array:
				total += values.size() * 4
			elif values is PackedColorArray:
				total += values.size() * 16
			elif values is PackedByteArray:
				total += values.size()
	return total

# Un modèle qui ne vit que du côté du processeur : le moteur y lit ses points sans rien demander à la carte graphique
# (forme de collision d'un rocher : Mesh.create_convex_shape, même calcul, même résultat).
class Points extends Mesh:
	var arrays: Array = []

	func _init(given: Array = []) -> void:
		arrays = given

	func _get_surface_count() -> int:
		return 1

	func _surface_get_arrays(_index: int) -> Array:
		return arrays

	func _surface_get_array_len(_index: int) -> int:
		return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()

	func _surface_get_primitive_type(_index: int) -> int:
		return Mesh.PRIMITIVE_TRIANGLES
