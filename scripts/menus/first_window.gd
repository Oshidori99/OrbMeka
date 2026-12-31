extends Node
# La toute première scène du jeu sur PC (0.1.4, #507) : la fenêtre se met à sa place, puis l'écran de départ s'ouvre. Lire les scripts du jeu prend près d'une seconde, fenêtre
# déjà à l'écran : placée après, on la verrait sauter. Le Web et OrbMeka Bureau ont leur propre première scène (project.godot).
const Place = preload("res://scripts/menus/window_place.gd")
const START := "res://scenes/start.tscn"
# Dans un dossier que Godot ne regarde pas (.gdignore) : ni sa liste d'extensions, ni Linux, ni le Web, ni un export ne la voient.
const PROTECTION := "res://addons/demarrage_windows/depuis_godot/orbmeka_demarrage.gdextension"

# Lancé depuis Godot (F5) sous Windows : la DLL que le jeu publié charge déjà tout seul (addons/demarrage_windows/orbmeka_demarrage.c : arrêt brutal pendant que le moteur
# prépare ses effets), au premier script du jeu (0.1.4.1, #532). Ce que le moteur prépare avant lui, au tout premier lancement, n'est pas protégé : aucun monde n'est ouvert.
static func protect() -> bool:
	return OS.has_feature("editor") and OS.has_feature("windows") and OS.has_feature("x86_64") and GDExtensionManager.load_extension(PROTECTION) != GDExtensionManager.LOAD_STATUS_FAILED

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		protect()
	# Comme full_screen.gd : jamais sans vraie fenêtre, ni dans l'onglet de l'éditeur.
	if OS.has_feature("windows") and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor():
		Place.early(get_window(), Place.settings_folder(), Place.screens())
	# Pas tout de suite : le moteur est encore en train de poser cette scène-ci.
	get_tree().change_scene_to_file.call_deferred(START)
