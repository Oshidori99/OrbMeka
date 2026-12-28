extends "res://scripts/menus/settings/settings_sound.gd"
# Paramètres → Vidéo. Sous-menus (0.1.2.1, #424) : l'ancienne catégorie « Jeu » (14 réglages) est coupée en Qualité, Distances,
# Herbe et ombres, Images par seconde (les coordonnées vont avec la Carte) ; « Menus » regroupe la taille et les couleurs des menus.

const VIDEO_PAGES := {
	"Qualité": ["reglage_qualite", {
		"Qualité": {"keys": ["quality", "antialiasing", "resolution_3d", "resolution_mode"], "help": ["", "Qualité d'affichage, bords lisses et netteté.", "Qualité d'affichage : Ultra rapide (pour les PC les plus faibles : vue à 5 zones, aucune ombre, rendu 3D à 65 %), Performance (rapide ; arbres simplifiés dès 28 m), Équilibré, Beauté (16 zones, lointain +24) ou Magnifique (le plus joli, pour un PC rapide ; 24 zones, lointain +40, arbres détaillés jusqu'à 64 m ; déconseillé sur le Web) règle d'un coup les distances, l'herbe, les ombres et l'anticrénelage ; Personnalisé dès qu'on en change un. Anticrénelage : bords lisses ; Léger (Équilibré) presque gratuit, Moyen et Fort plus lisses mais plus lents. Résolution 3D : moins = plus rapide mais plus flou (l'interface reste nette) ; agrandie Nette : moins floue (75 % nette en Performance)."]},
	}],
	"Distances": ["reglage_distances", {
		"Distances": {"keys": ["view_distance", "far_extra", "fov"], "help": ["", "Jusqu'où on voit, et champ de vision.", "Distance d’affichage : nombre de zones de 8 m affichées autour du joueur, comptées à l'horizontale (le sol reste visible même très haut ; moins = plus rapide, surtout sur le Web). Distance lointaine : relief simplifié (sans herbe) en plus de la distance d'affichage (+16 : jusqu'à 16 zones plus loin), pour voir loin sans ralentir (+0 : rien). Champ de vision de la caméra en partie, en degrés (60° par défaut : tailles proches du réel ; plus large, tout paraît plus petit et plus loin)."]},
	}],
	"Herbe et ombres": ["reglage_herbe_ombres", {
		"Herbe et ombres": {"keys": ["grass_density", "grass_zones", "shadows", "shadow_size", "underground_shade"], "help": ["", "Quantité d'herbe, et ombres dehors et sous terre.", "Densité de l'herbe : nombre de brins (appliquée à la prochaine ouverture d'un monde). Distance d’affichage de l’herbe : en zones de 8 m, appliquée immédiatement. Ombres du soleil et de la lune : aucune, jusqu'à 32 m (Proches), 48 m (Moyennes), 64 m (Loin) ou 96 m (Très loin, Magnifique) ; la torche tenue et les feux en font aussi (la nuit et sous terre : leur lumière ne traverse plus la terre), les plus proches : 1 feu (Proches), 2 (Moyennes) ou 4 (Loin) ; Loin, sur PC : aussi les coins et le pied des objets un peu assombris (occlusion à l'écran, plus lent). Dans les grottes et là où on a creusé, les coins sont toujours assombris. Taille de la carte des ombres : plus grande = ombres plus nettes mais plus lent (1024 en Performance, 2048 en Équilibré, 4096 en Beauté ; 4096 au plus sur le Web). Ombre sous terre : dans un trou ou une grotte, Simple (noir très vite, le plus léger), Douce (un peu sombre à l'entrée, plus sombre en s'enfonçant), Ombres du terrain (en plus, les collines et les bords des trous font de l'ombre au soleil) ou Ombres douces (en plus, des bords d'ombre flous) ; sans ombres (Aucune) et sur le Web : Douce au plus."]},
	}],
	"Images par seconde": ["reglage_images_seconde", {
		"Images par seconde": {"keys": ["max_fps"], "help": ["", "Limite pour les menus et le jeu.", "Images par seconde au plus : limite pour les menus et le jeu (60 par défaut, ∞ : sans limite) ; plus haut = plus fluide, mais le PC chauffe plus et peut siffler."]},
	}],
	"Animaux": ["reglage_animaux", {
		"Animaux": {"keys": ["animals_near", "animals_far", "animal_animation", "animals_spawn_max"], "help": ["", "Jusqu'où les animaux vivent, et combien bougent vraiment.", "Simulation proche : jusqu'à cette distance (en zones de 8 m), les animaux vivent pleinement, à chaque image (12 par défaut, 6 sur le Web). Simulation lointaine : encore plus loin (+10 par défaut, +4 sur le Web), ils vivent plus simplement, une fois par seconde ; au-delà, leur vie est rattrapée quand on revient (réglage du monde « Rattraper le temps »). Moins = plus rapide. Animation des animaux : les plus proches bougent vraiment (pattes, queue, tête), les autres sont dessinés d'un bloc : Peu (8), Équilibré (16) ou Beaucoup (24) ; sur le Web 6, 12 ou 16. En mode développeur : le début des barres (plus près, les animaux se figent) et la distance d'apparition (jamais d'animal qui apparaît sous le nez du joueur)."]},
	}],
	"Lumière": ["reglage_lumiere", {
		"Lumière": {"keys": ["night_light"], "help": ["", "Luminosité la nuit et sous terre.", "0 % : réaliste, la nuit est noire (sauf à la pleine lune) et le fond des grottes aussi, il faut une torche. 100 % : on voit toujours bien, même la nuit et sous terre."]},
	}],
	"Carte": ["reglage_carte", {
		"Carte": {"keys": ["map_show", "map_size", "map_zoom", "map_north", "show_coords"], "help": ["", "Mini-carte en haut à droite, et coordonnées.", "Mini-carte : en haut à droite, les zones chargées autour de vous (l'heure et les coordonnées dessous). Taille : petite, moyenne ou grande. Zoom : Loin (plus de terrain), Moyen ou Près. Orientation : le nord en haut, ou la carte qui tourne avec le regard. La grande carte : O + M (bouton « Tout voir »). Coordonnées en blocs, en haut à droite : X largeur, Y hauteur des pieds (0 sur le sol plat), Z longueur."]},
	}],
	"Menus": ["reglage_menus", {
		"Panneaux": {"keys": ["panel_size", "nav_percent"], "help": ["", "Largeur des menus et de la colonne d'onglets.", "Largeur des menus ; le menu de gauche est la colonne d'onglets."]},
		"Zones": {"keys": ["element_scale"], "help": ["", "Boutons, champs, marges et espaces.", "Taille des boutons, des zones de saisie, des marges et des espaces des menus, sans changer le texte, qui reste toujours dans sa zone."]},
		"Texte": {"keys": ["text_px"], "help": ["", "Taille des textes.", "Taille de tous les textes, menus et jeu (13 px par défaut ; 18 px : taille d'avant 0.0.3.10)."]},
		"Apparence": {"keys": ["theme_mode", "menu_depth"], "help": ["", "Couleurs et encadrés des menus.", "Thème de couleurs des menus. Automatique : sombre ou clair, comme Windows ; dans un navigateur, il reste celui par défaut. Profondeur : contenu dans des encadrés creusés sous le titre."]},
	}],
}

func _build_video_section(parent: Node) -> void:
	_build_category_pages("video", VIDEO_PAGES)
	# 0.0.3.11 : la taille des menus ne change pas pendant qu'on règle (la barre resterait sous la souris) : elle s'applique
	# en quittant Paramètres ou avec ce bouton.
	layout_apply_button = _button("Appliquer la taille des menus", settings_pages.video.Menus.box, apply_layout)
	layout_apply_button.disabled = true
	_build_fps_trial()
	_common_note(parent)

# --- 0.1.2.2 (#426) : bouton « Tester », juste à droite de la barre des images par seconde (fps_trial.gd) ---
func _build_fps_trial() -> void:
	var slider: HSlider = setting_sliders.max_fps
	fps_trial_button = _button("Tester", slider.get_parent(), toggle_fps_trial)
	fps_trial_button.theme_type_variation = "OrbTab"
	fps_trial_button.toggle_mode = true
	fps_trial_button.icon = MenuImages.texture("reglage_images_seconde")
	fps_trial_button.add_theme_constant_override("icon_max_width", 24)
	fps_trial_button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fps_trial_button.tooltip_text = "Voir le maximum de l'ordinateur avec ces réglages : aucune limite jusqu'au prochain appui, puis le nombre réglé revient. Le PC peut chauffer ou souffler."
	slider.get_parent().move_child(fps_trial_button, slider.get_index() + 1)
	# Le navigateur suit toujours l'écran : rien à essayer sur le Web.
	fps_trial_button.visible = not OS.has_feature("web")

func toggle_fps_trial() -> void:
	if fps_trial.running:
		fps_trial.stop()
	else:
		fps_trial.start()
	apply_fps_limit()
	var on: bool = fps_trial.running
	fps_trial_button.set_pressed_no_signal(on)
	fps_trial_button.text = "Arrêter" if on else "Tester"
	# Barre, champ et ↻ grisés sur le nombre réglé, qui reviendra.
	setting_sliders.max_fps.editable = not on
	setting_fields.max_fps.editable = not on
	setting_resets.max_fps.disabled = on
	settings_message.text = "Essai en cours : ferme les Paramètres pour mesurer en jeu." if on else ""
