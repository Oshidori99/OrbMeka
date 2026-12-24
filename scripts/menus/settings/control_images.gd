extends Control
# 0.1.2.6 (#275, demande de l'utilisateur) : la petite image à gauche de chaque action, dans la liste de Paramètres → Contrôles
# (app_controls.gd), avec une pastille quand plusieurs actions ont la même image. Sans action : une place vide (« Avancer (2) »).

const MenuImages = preload("res://scripts/menus/menu_images.gd")

# Action, ou touche réservée (Controls.MENU_KEYS) → [image de assets/ui/menus, pastille]. Images touche_* :
# sources_blender/menus/generer_images_touches.py. Une action de plus : une ligne ici (tests/touches_images_test.gd le vérifie).
const IMAGES := {
	"move_forward": ["touche_avancer"], "move_back": ["touche_reculer"], "move_left": ["touche_gauche"], "move_right": ["touche_droite"],
	"jump": ["reglage_saut"], "crouch": ["reglage_baisser"], "sprint": ["reglage_courir"], "fly": ["reglage_voler"],
	"crouch_lower": ["reglage_baisser", "down"], "crouch_higher": ["reglage_baisser", "up"],
	"break_block": ["creuser"], "place_block": ["poser"], "brush_next": ["touche_pinceau"],
	"brush_favorite_next": ["touche_pinceau", "next"], "brush_favorite_previous": ["touche_pinceau", "previous"],
	"size_up": ["touche_geste", "plus"], "size_down": ["touche_geste", "minus"],
	"inventory": ["reglage_inventaire"], "crafting": ["tailler"], "detector": ["touche_detecteur"], "animal_card": ["touche_fiche"],
	"compass_next": ["boussole_cadran", "next"], "notebook": ["touche_carnet"], "map": ["reglage_carte"], "waypoint": ["reglage_partie"],
	"open_bag": ["sac_filet"], "block_previous": ["touche_barre", "previous"], "block_next": ["touche_barre", "next"],
	"pick_up": ["main"], "choose_destination": ["touche_destination"], "choose_bar_container": ["touche_sac_barre"],
	"pick_aimed": ["touche_viser"], "gather": ["recuperer_materiaux"], "throw": ["touche_jeter"],
	"delete_item": ["touche_supprimer"], "show_details": ["touche_details"],
	"speed_up": ["reglage_mouvements", "up"], "speed_down": ["reglage_mouvements", "down"], "walk_up": ["reglage_marche", "up"], "walk_down": ["reglage_marche", "down"],
	"run_up": ["reglage_courir", "up"], "run_down": ["reglage_courir", "down"], "break_up": ["creuser", "up"], "break_down": ["creuser", "down"],
	"place_up": ["poser", "up"], "place_down": ["poser", "down"],
	"move_reset": ["reglage_mouvements", "reset"], "walk_reset": ["reglage_marche", "reset"], "run_reset": ["reglage_courir", "reset"],
	"break_reset": ["creuser", "reset"], "place_reset": ["poser", "reset"], "speed_reset_all": ["reglage_vitesses", "reset"],
	"commands": ["reglage_vitesses"], "worlds_menu": ["reglage_mondes"], "world_info_page": ["infos_jeu"],
	"change_view": ["reglage_vue"], "go_home": ["touche_depart"],
	"Pause": ["touche_pause"],
}
const BADGES := {"up": Color("#23814a"), "plus": Color("#23814a"), "down": Color("#b4500f"), "minus": Color("#b4500f"),
	"reset": Color("#3a5fb0"), "previous": Color("#3a5fb0"), "next": Color("#3a5fb0")}

var image := ""
var badge := ""

func _init(action := "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var spec: Array = IMAGES.get(action, [""])
	image = spec[0]
	badge = spec[1] if spec.size() > 1 else ""

func _notification(what: int) -> void:
	# La main prend la couleur du personnage joué.
	if what == NOTIFICATION_VISIBILITY_CHANGED and image in MenuImages.WITH_HAND:
		queue_redraw()

# En haut de sa ligne, comme le nom ; sa largeur est son côté.
func _draw() -> void:
	var picture := MenuImages.texture(image) if not image.is_empty() else null
	if picture == null:
		return
	var side := size.x
	draw_texture_rect(picture, Rect2(0, 0, side, side), false)
	if not badge.is_empty():
		_draw_badge(Vector2.ONE * side * 0.75, side * 0.21)

func _draw_badge(center: Vector2, radius: float) -> void:
	draw_circle(center, radius * 1.2, Color.WHITE, true, -1.0, true)
	draw_circle(center, radius, BADGES[badge], true, -1.0, true)
	var arm := radius * 0.62
	match badge:
		"up", "down":
			_draw_triangle(center, Vector2(0, -arm if badge == "up" else arm))
		"previous", "next":
			_draw_triangle(center, Vector2(-arm if badge == "previous" else arm, 0))
		"plus", "minus":
			draw_line(center - Vector2(arm, 0), center + Vector2(arm, 0), Color.WHITE, radius * 0.34)
			if badge == "plus":
				draw_line(center - Vector2(0, arm), center + Vector2(0, arm), Color.WHITE, radius * 0.34)
		"reset":
			draw_arc(center, arm, -PI * 0.1, PI * 1.45, 16, Color.WHITE, radius * 0.26, true)
			_draw_triangle(center + Vector2(arm, 0), Vector2(0, -radius * 0.42))

# Triangle blanc pointé vers « way ».
func _draw_triangle(center: Vector2, way: Vector2) -> void:
	var side := way.orthogonal()
	var points := PackedVector2Array([center + way, center - way * 0.7 + side, center - way * 0.7 - side])
	draw_colored_polygon(points, Color.WHITE)
	# Bords lissés : la pastille est toute petite.
	points.append(points[0])
	draw_polyline(points, Color.WHITE, 1.0, true)
