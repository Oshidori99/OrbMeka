extends "res://scripts/world/world_catalog.gd"
# 0.1.1.3 (#289) : le catalogue du monde de test (scripts/terrain/test_terrain.gd) : un seul monde, seulement en mémoire. Il
# remplace la liste des mondes le temps de la partie (app.gd open_test_world) : les réglages du monde changés en jeu marchent
# comme d'habitude, mais rien n'est écrit, ni worlds.json ni aucun dossier ; il n'est donc jamais dans « Mes mondes », et
# repart à neuf à chaque entrée.
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
const ID := "monde_test"
const NAME := "Monde de test"

func _init() -> void:
	# Aucun fichier à lire.
	super("", "")
	var item := {"id": ID, "name": NAME, "seed": TestTerrain.SEED, "mode": MODE_DEFAULT, "developer_used": false, "created": "", "generation": TestTerrain.options(),
		"game_mode": GAME_CREATIVE, "death_items": DEATH_DROP, "attributes": {}, "animals": AnimalSpecies.current_versions()}
	for key in TIME_OPTIONS:
		item[key] = TIME_OPTIONS[key].default
	worlds.append(item)

# Pas de dossier : le monde n'enregistre rien (world_base.gd save_folder vide).
func world_folder(_id: String) -> String:
	return ""

func _save_worlds() -> bool:
	return true

func _write_base(_item: Dictionary) -> bool:
	return true
