extends Node
# La toute première scène du jeu sur PC (0.1.4, #507) : la fenêtre se met à sa place, puis l'écran de départ s'ouvre. Lire les scripts du jeu prend près d'une seconde, fenêtre
# déjà à l'écran : placée après, on la verrait sauter. Le Web et OrbMeka Bureau ont leur propre première scène (project.godot).
const Place = preload("res://scripts/menus/window_place.gd")
const START := "res://scenes/start.tscn"

func _ready() -> void:
	# Comme full_screen.gd : jamais sans vraie fenêtre, ni dans l'onglet de l'éditeur.
	if OS.has_feature("windows") and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor():
		Place.early(get_window(), Place.settings_folder(), Place.screens())
	# Pas tout de suite : le moteur est encore en train de poser cette scène-ci.
	get_tree().change_scene_to_file.call_deferred(START)
