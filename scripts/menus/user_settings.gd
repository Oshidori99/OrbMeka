extends RefCounted
const Controls = preload("res://scripts/menus/controls.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const People = preload("res://scripts/menus/people.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Look = preload("res://scripts/menus/look.gd")
const KeyboardLayout = Controls.KeyboardLayout
const ORIGINAL_JUMP_SPEED := 8.4
const ORIGINAL_GRAVITY := 14.0
# Vitesse de marche unique avant 0.0.2.14 : défaut des trois directions.
const ORIGINAL_WALK_SPEED := 5.5
const SPECS := {
	"jump_height": {"label": "Hauteur du saut", "unit": "m", "default": ORIGINAL_JUMP_SPEED * ORIGINAL_JUMP_SPEED / (2.0 * ORIGINAL_GRAVITY), "min": 1.1, "max": 8.0},
	"jump_speed": {"label": "Vitesse de montée", "unit": "m/s", "default": ORIGINAL_JUMP_SPEED, "min": 3.0, "max": 16.0},
	"fall_gravity": {"label": "Gravité de descente", "unit": "m/s²", "default": ORIGINAL_GRAVITY, "min": 4.0, "max": 40.0},
	"place_ms": {"label": "Intervalle de pose", "unit": "ms", "default": 300.0, "min": 100.0, "max": 2000.0},
	"break_ms": {"label": "Intervalle de casse", "unit": "ms", "default": 300.0, "min": 100.0, "max": 2000.0},
	# 0.0.3.13 : portées, distance maximale (1 bloc = 1 m) pour casser et pour poser. 0.1.4.1 (#528) : une pour chaque mode de jeu ; les noms d'avant : en Créatif.
	"break_reach": {"label": "Casser en Créatif", "unit": "m", "default": 20.0, "min": 1.0, "max": 20.0},
	"place_reach": {"label": "Poser en Créatif", "unit": "m", "default": 20.0, "min": 1.0, "max": 20.0},
	"break_reach_survival": {"label": "Casser en Survie", "unit": "m", "default": 5.0, "min": 1.0, "max": 20.0},
	"place_reach_survival": {"label": "Poser en Survie", "unit": "m", "default": 5.0, "min": 1.0, "max": 20.0},
	# 0.1.4.1 (#528) : les animaux. animal_touch : frapper, caresser, nourrir ; les deux autres : part de la distance de chaque espèce (100 % : la sienne).
	"animal_touch": {"label": "Toucher", "unit": "m", "default": 5.0, "min": 1.0, "max": 20.0},
	"animal_come": {"label": "Ils viennent vers toi", "unit": "%", "default": 100.0, "min": 25.0, "max": 300.0},
	"animal_attack": {"label": "Ils t'attaquent", "unit": "%", "default": 100.0, "min": 25.0, "max": 300.0},
	"walk_forward": {"label": "Avancer", "unit": "m/s", "default": ORIGINAL_WALK_SPEED, "min": 1.0, "max": 12.0},
	"walk_side": {"label": "Avancer de côté", "unit": "m/s", "default": ORIGINAL_WALK_SPEED, "min": 1.0, "max": 12.0},
	"walk_back": {"label": "Reculer", "unit": "m/s", "default": ORIGINAL_WALK_SPEED, "min": 1.0, "max": 12.0},
	# 0.0.3.15 : se baisser, plus lent dans chaque direction et plus lourd à la chute.
	"crouch_forward": {"label": "Avancer baissé", "unit": "m/s", "default": 1.5, "min": 0.5, "max": 12.0},
	"crouch_side": {"label": "De côté baissé", "unit": "m/s", "default": 1.5, "min": 0.5, "max": 12.0},
	"crouch_back": {"label": "Reculer baissé", "unit": "m/s", "default": 1.5, "min": 0.5, "max": 12.0},
	"crouch_gravity": {"label": "Gravité baissé", "unit": "m/s²", "default": 28.0, "min": 4.0, "max": 80.0},
	# 0.0.3.24 : courir (touche de Contrôles maintenue), plus rapide dans chaque direction.
	"run_forward": {"label": "Avancer en courant", "unit": "m/s", "default": 8.5, "min": 1.0, "max": 20.0},
	"run_side": {"label": "De côté en courant", "unit": "m/s", "default": 8.5, "min": 1.0, "max": 20.0},
	"run_back": {"label": "Reculer en courant", "unit": "m/s", "default": 8.5, "min": 1.0, "max": 20.0},
	# 0.0.4.3 : Plus vite / Moins vite (↑ ↓) : marche et course multipliées ensemble, en % de la
	# vitesse normale, entre un minimum et un maximum ; rapidité du changement en % par seconde.
	# (Les attributs run_max, run_accel, run_decel de 0.0.4.2 sont ignorés à la lecture.)
	# 0.0.4.5 : voler, un peu plus vite que courir (8,5 m/s) ; montée et descente à part.
	"fly_forward": {"label": "Avancer en volant", "unit": "m/s", "default": 10.0, "min": 1.0, "max": 30.0},
	"fly_side": {"label": "De côté en volant", "unit": "m/s", "default": 10.0, "min": 1.0, "max": 30.0},
	"fly_back": {"label": "Reculer en volant", "unit": "m/s", "default": 10.0, "min": 1.0, "max": 30.0},
	# 0.0.4.8 : courir en volant (touche Courir en vol), plus rapide encore.
	"fly_run_forward": {"label": "Avancer en volant vite", "unit": "m/s", "default": 15.0, "min": 1.0, "max": 40.0},
	"fly_run_side": {"label": "De côté en volant vite", "unit": "m/s", "default": 15.0, "min": 1.0, "max": 40.0},
	"fly_run_back": {"label": "Reculer en volant vite", "unit": "m/s", "default": 15.0, "min": 1.0, "max": 40.0},
	"fly_up": {"label": "Monter en volant", "unit": "m/s", "default": 7.0, "min": 1.0, "max": 30.0},
	"fly_down": {"label": "Descendre en volant", "unit": "m/s", "default": 7.0, "min": 1.0, "max": 30.0},
	"speed_up_rate": {"label": "Rapidité pour accélérer", "unit": "%/s", "default": 40.0, "min": 1.0, "max": 300.0},
	"speed_down_rate": {"label": "Rapidité pour ralentir", "unit": "%/s", "default": 40.0, "min": 1.0, "max": 300.0},
	# 0.0.4.15 à 0.0.9.30 : vitesses actuelles (current_*) et limites (speed_min, speed_max) ; 0.0.9.31 (#384) : enlevées,
	# ↑ ↓ changent les barres elles-mêmes (anciennes valeurs ignorées à la lecture).
	# 0.0.3.17 : hauteur de la vue en blocs (1 = vue à un bloc du sol), deux décimales (pas de 0,01).
	"eye_height": {"label": "Hauteur des yeux", "unit": "blocs", "default": 1.62, "min": 0.3, "max": 3.0, "step": 0.01},
	# Réglages généraux (0.0.3.1) : valables dans tous les mondes, quel que soit leur mode.
	"mouse_sensitivity": {"label": "Sensibilité de la souris", "unit": "%", "default": 100.0, "min": 10.0, "max": 300.0},
	# 0.0.7.35 (demande de l'utilisateur) : vitesse de la molette dans les menus et listes (100 % : celle de Godot).
	"scroll_speed": {"label": "Vitesse de défilement", "unit": "%", "default": 100.0, "min": 25.0, "max": 300.0},
	# 0.1.2.2 (#290) : volume général, par-dessus tous les autres.
	"master_volume": {"label": "Général", "unit": "%", "default": 100.0, "min": 0.0, "max": 100.0},
	# 0.0.4.11 : volume des sons des menus (0 = muet), réglage général.
	"menu_volume": {"label": "Menus", "unit": "%", "default": 60.0, "min": 0.0, "max": 100.0},
	# 0.0.4.12 : volume des voix et cris des personnages (0 = muet).
	"character_volume": {"label": "Personnages", "unit": "%", "default": 80.0, "min": 0.0, "max": 100.0},
	# 0.0.8.69 : volumes des sons du jeu (game_sounds.gd), 0 = muet : la musique, les actions du joueur (pas, terrain, coups),
	# l'ambiance (nature, eau, feu, grottes) et, depuis la 0.1.2.2 (#290), les animaux (avant : avec les actions).
	"music_volume": {"label": "Musique", "unit": "%", "default": 60.0, "min": 0.0, "max": 100.0},
	"effects_volume": {"label": "Actions", "unit": "%", "default": 80.0, "min": 0.0, "max": 100.0},
	"ambience_volume": {"label": "Ambiance", "unit": "%", "default": 70.0, "min": 0.0, "max": 100.0},
	"animals_volume": {"label": "Animaux", "unit": "%", "default": 80.0, "min": 0.0, "max": 100.0},
	"panel_size": {"label": "Taille des panneaux", "unit": "% de la fenêtre", "default": 72.0, "min": 50.0, "max": 95.0},
	# 0.0.3.8 : largeur du menu de gauche en % de la largeur du panneau (avant : en px, ignorée).
	"nav_percent": {"label": "Largeur du menu de gauche", "unit": "% du panneau", "default": 15.0, "min": 5.0, "max": 40.0},
	# Taille du texte en px (0.0.3.3) : taille réelle du texte courant ; 13 px par défaut depuis 0.0.3.10
	# (18 px avant). Titres, boutons et notes suivent dans la même proportion.
	"text_px": {"label": "Taille du texte", "unit": "px", "default": 13.0, "min": 7.0, "max": 27.0},
	# 0.0.3.10 : taille des zones et boutons (marges, espaces, boutons), sans le texte ;
	# remplace l'échelle totale de 0.0.3.6 (ancien réglage ui_scale ignoré). 0.0.3.6 : FOV en jeu.
	"element_scale": {"label": "Taille des zones et boutons", "unit": "%", "default": 100.0, "min": 50.0, "max": 150.0},
	# 0.0.8.7 (demande de l'utilisateur) : 60° par défaut (avant 75°).
	"fov": {"label": "Champ de vision (FOV)", "unit": "°", "default": 60.0, "min": 50.0, "max": 110.0},
	# 0.0.5.1 : zones de 8 m chargées autour du joueur (dans chaque direction).
	# 0.0.5.17 : en zones de 8 m (avant : en mètres, 0.0.5.16), ancien réglage ignoré.
	"grass_zones": {"label": "Distance d’affichage de l’herbe", "unit": "zones de 8 m", "default": 4.0, "min": 1.0, "max": 12.0, "step": 1.0},
	# 0.0.5.17 : distance d'affichage, comptée à l'horizontale (8 par défaut, 1 à 32) ; remplace load_distance (4, 1 à 8).
	"view_distance": {"label": "Distance d’affichage", "unit": "zones de 8 m", "default": 8.0, "min": 1.0, "max": 32.0, "step": 1.0},
	# 0.0.5.22 (#128) : terrain lointain simplifié jusqu'à cette distance (0 : aucun), au-delà du terrain détaillé.
	# 0.0.7.21 (demande de l'utilisateur) : en plus de la distance d'affichage (« +16 »), et non plus au total (far_distance,
	# relu une fois des anciens fichiers : far_distance − view_distance).
	"far_extra": {"label": "Distance lointaine (relief simplifié)", "unit": "zones de 8 m en plus", "default": 16.0, "min": 0.0, "max": 48.0, "step": 1.0, "plus": true},
	# 0.1.4 (#156) : autour du joueur, ce qui peut tomber tombe ; plus loin, le sable attend en l'air. Pas une affaire de qualité d'image : hors de QUALITY_KEYS.
	"terrain_distance": {"label": "Distance de mise à jour du terrain", "unit": "zones de 8 m", "default": 20.0, "min": 1.0, "max": 32.0, "step": 1.0},
	# 0.1.4 (#197) : toutes les combien de minutes le monde s'enregistre tout seul (« autosave »).
	"autosave_minutes": {"label": "Enregistrer toutes les", "unit": "minutes", "default": 1.0, "min": 1.0, "max": 60.0, "step": 1.0},
	# 0.0.6.12 : images par seconde au plus (menus et jeu). Sans limite, la carte graphique calculait jusqu'à 240 images
	# par seconde (plus de 500 sans synchronisation) et pouvait siffler ou grésiller ; 60 suffit et chauffe moins.
	# 0.0.7.24 (demande de l'utilisateur) : résolution du rendu 3D (l'interface reste nette) ; moins = plus rapide, plus flou.
	"resolution_3d": {"label": "Résolution 3D", "unit": "%", "default": 100.0, "min": 50.0, "max": 100.0, "step": 5.0},
	# 0.0.8.96 (demande de l'utilisateur) : tout au bout, « ∞ » = sans limite (UNLIMITED_FPS, Engine.max_fps = 0).
	"max_fps": {"label": "Images par seconde au plus", "unit": "images par seconde", "default": 60.0, "min": 30.0, "max": 250.0, "step": 10.0},
	# 0.0.9.3 (#324, décisions du 12.12) : animaux, en zones de 8 m. Simulation proche (chaque image) et lointaine (une fois
	# par seconde, comptée après la fin de la proche) : barres à deux poignées (RANGES) ; les poignées « début » et la
	# distance d'apparition : mode développeur seulement (ailleurs : 0 et les défauts).
	"animals_near_min": {"label": "Simulation proche, début", "unit": "zones de 8 m", "default": 0.0, "min": 0.0, "max": 24.0, "step": 1.0},
	"animals_near": {"label": "Simulation proche", "unit": "zones de 8 m", "default": 12.0, "min": 0.0, "max": 24.0, "step": 1.0},
	"animals_far_min": {"label": "Simulation lointaine, début", "unit": "zones de 8 m en plus", "default": 0.0, "min": 0.0, "max": 24.0, "step": 1.0, "plus": true},
	"animals_far": {"label": "Simulation lointaine", "unit": "zones de 8 m en plus", "default": 10.0, "min": 0.0, "max": 24.0, "step": 1.0, "plus": true},
	"animals_spawn_min": {"label": "Distance d'apparition, début", "unit": "zones de 8 m", "default": 3.0, "min": 0.0, "max": 40.0, "step": 1.0},
	"animals_spawn_max": {"label": "Distance d'apparition", "unit": "zones de 8 m", "default": 20.0, "min": 0.0, "max": 40.0, "step": 1.0},
}
# 0.0.9.3 : barres à deux poignées : la clé de la fin (celle des catégories) → la clé du début. « developer » : toute la
# barre ne se montre qu'en mode développeur ; sinon seule la poignée du début est réservée au mode développeur.
const RANGES := {
	"animals_near": {"start": "animals_near_min", "label": "Simulation proche"},
	"animals_far": {"start": "animals_far_min", "label": "Simulation lointaine"},
	"animals_spawn_max": {"start": "animals_spawn_min", "label": "Distance d'apparition", "developer": true},
}
# 0.0.5.36 (#128) : sur le Web, distances plus courtes par défaut (le joueur peut les changer dans Vidéo).
# 0.0.6.19 : encore plus courtes (le navigateur calcule 3 à 5 fois moins vite que le jeu sur PC).
# 0.0.9.3 : animaux sur le Web : simulation proche 6 zones, lointaine +4, apparition jusqu'à 10 zones.
const WEB_DEFAULTS := {"grass_zones": 2.0, "view_distance": 5.0, "far_extra": 7.0, "animals_near": 6.0, "animals_far": 4.0, "animals_spawn_max": 10.0}
static func default_of(key: String, web: bool = OS.has_feature("web")) -> float:
	return WEB_DEFAULTS[key] if web and WEB_DEFAULTS.has(key) else SPECS[key].default
# 0.0.6.20 : herbe peu dense par défaut sur le Web (le joueur peut la remettre dans Vidéo).
# 0.0.7.23 (mesures Web sur une petite carte graphique) : Performance sur le Web sans ombres, herbe très basse.
const WEB_CHOICES := {"grass_density": "minimal", "quality": "performance", "shadows": "off", "shadow_size": "1024", "antialiasing": "off", "underground_shade": "soft"}
# 0.0.8.97 : sur le Web, rendu 3D toujours à 100 % (agrandir y coûte plus qu'il ne gagne, 0.0.7.25).
const WEB_PERFORMANCE := {"grass_density": "minimal", "shadows": "off", "resolution_3d": 100.0, "resolution_mode": "smooth"}
# 0.0.7.24 (mesures Web, accord de l'utilisateur) : sur le Web, Équilibré et Beauté moins loin (Beauté 16 zones : plus de 1 800
# dessins, moins de 9 images par seconde). 0.0.7.25 : résolution 3D à 100 % aussi sur le Web (mesures : 75 % y était le plus
# lent, 60 % ne gagnait presque rien ; le rendu réduit puis agrandi coûte plus qu'il ne fait gagner sur une petite carte).
const WEB_BALANCED := {"view_distance": 6.0, "far_extra": 10.0}
const WEB_BEAUTY := {"view_distance": 8.0, "far_extra": 16.0, "shadow_size": "2048"}
static func choice_default(key: String, web: bool = OS.has_feature("web")) -> String:
	return WEB_CHOICES[key] if web and WEB_CHOICES.has(key) else CHOICES[key].default
# 0.0.7.21 : préréglages de « Qualité d'affichage ». Beauté : l'affichage d'avant 0.0.7.21, et depuis 0.0.7.22 (demande de
# l'utilisateur) 16 zones et lointain +24 ; Équilibré (défaut sur PC) :
# ombres un peu moins loin, herbe un peu moins dense (même portée) ; Performance (défaut sur le Web) : toutes les
# concessions (sur le Web, ses distances courtes, WEB_DEFAULTS). Les optimisations qui ne changent pas l'image valent pour tous.
const QUALITY_KEYS := ["grass_density", "grass_zones", "view_distance", "far_extra", "shadows", "shadow_size", "antialiasing", "resolution_3d", "resolution_mode", "underground_shade"]
const PRESETS := {
	# 0.0.8.111 (demande de l'utilisateur) : Ultra rapide, sous Performance, pour les PC les plus faibles : herbe très basse
	# sur 2 zones, vue à 5 zones (40 m) et lointain +7, aucune ombre, rendu 3D à 65 % agrandi net, ombre sous terre simple.
	"ultra": {"grass_density": "minimal", "grass_zones": 2.0, "view_distance": 5.0, "far_extra": 7.0, "shadows": "off", "shadow_size": "512", "antialiasing": "off", "resolution_3d": 65.0, "resolution_mode": "sharp", "underground_shade": "simple"},
	"performance": {"grass_density": "low", "grass_zones": 3.0, "view_distance": 6.0, "far_extra": 10.0, "shadows": "near", "shadow_size": "1024", "antialiasing": "off", "resolution_3d": 75.0, "resolution_mode": "sharp", "underground_shade": "soft"},
	"balanced": {"grass_density": "reduced", "grass_zones": 4.0, "view_distance": 8.0, "far_extra": 16.0, "shadows": "medium", "shadow_size": "2048", "antialiasing": "light", "resolution_3d": 100.0, "resolution_mode": "smooth", "underground_shade": "terrain"},
	"beauty": {"grass_density": "medium", "grass_zones": 4.0, "view_distance": 16.0, "far_extra": 24.0, "shadows": "far", "shadow_size": "4096", "antialiasing": "on", "resolution_3d": 100.0, "resolution_mode": "smooth", "underground_shade": "soft_shadows"},
	# 0.0.8.98 (#308, demande de l'utilisateur) : Magnifique, au-dessus de Beauté, pour les PC rapides : jamais allégée (aucune
	# idée « sacrifice » du chantier), herbe haute jusqu'à 48 m, vue à 24 zones (192 m) et lointain +40, ombres Loin en
	# 8192, anticrénelage Fort, arbres détaillés jusqu'à 64 m (MAGNIFICENT_TREE_DETAIL). Sur le Web : proposée, déconseillée.
	"magnificent": {"grass_density": "high", "grass_zones": 6.0, "view_distance": 24.0, "far_extra": 40.0, "shadows": "very_far", "shadow_size": "8192", "antialiasing": "strong", "resolution_3d": 100.0, "resolution_mode": "smooth", "underground_shade": "soft_shadows"},
}

# 0.0.8.97 (#308, idées G3 et G4 choisies) : préréglages d'avant : Performance à 100 %, Équilibré avec l'anticrénelage
# « Oui » (aujourd'hui « Moyen »). Un fichier d'avant qui y correspond passe au nouveau préréglage (pas à Personnalisé).
const OLD_PRESETS_0897 := {
	"performance": {"antialiasing": "off", "resolution_3d": 100.0},
	"balanced": {"antialiasing": "on", "resolution_3d": 100.0},
}

static func upgrade_0897(current: Dictionary, web: bool = OS.has_feature("web")) -> bool:
	for name in OLD_PRESETS_0897:
		var before := preset_values(name, web)
		before.merge(OLD_PRESETS_0897[name], true)
		before.erase("resolution_mode")
		before.erase("underground_shade")
		if before.keys().all(func(key: String): return current.get(key) == before[key]):
			current.merge(preset_values(name, web), true)
			return true
	return false

# 0.0.8.111 : fichiers d'avant « Ombre sous terre » (et Magnifique avec les ombres « Loin », aujourd'hui « Très loin ») :
# un fichier qui correspond à un préréglage d'avant passe au nouveau (pas à Personnalisé) ; sinon, le niveau par défaut.
static func upgrade_08111(current: Dictionary, web: bool = OS.has_feature("web")) -> bool:
	for name in PRESETS:
		if name == "ultra":
			continue
		var before := preset_values(name, web)
		before.erase("underground_shade")
		if name == "magnificent":
			before.shadows = "far"
		if before.keys().all(func(key: String): return current.get(key) == before[key]):
			current.merge(preset_values(name, web), true)
			return true
	current.underground_shade = choice_default("underground_shade", web)
	return false

static func preset_values(name: String, web: bool = OS.has_feature("web")) -> Dictionary:
	var result: Dictionary = PRESETS[name].duplicate()
	if web and name in ["performance", "ultra"]:
		var shade: String = result.underground_shade
		result.merge(WEB_DEFAULTS, true)
		result.merge(WEB_PERFORMANCE, true)
		result.underground_shade = shade
	elif web and name != "magnificent":
		result.merge(WEB_BALANCED if name == "balanced" else WEB_BEAUTY, true)
	# 0.0.8.111 : sur le Web, l'ombre sous terre s'arrête à « Douce » (ombres du terrain : pas mesurées dans un navigateur).
	if web and name != "magnificent" and result.underground_shade != "simple":
		result.underground_shade = "soft"
	return result


# 0.0.7.24 : joueurs Web restés sur l'ancienne Performance (avant 0.0.7.23 : herbe basse, ombres proches) : passés à la
# nouvelle (sans ombres, herbe très basse, sol simplifié) au lieu de Personnalisé (mesures Web du 18.11.2026).
const OLD_WEB_PERFORMANCE := {"grass_density": "low", "grass_zones": 2.0, "view_distance": 5.0, "far_extra": 7.0, "shadows": "near", "antialiasing": "off"}

static func upgrade_web(current: Dictionary, web: bool = OS.has_feature("web")) -> bool:
	# 0.0.7.25 : préréglages Web de 0.0.7.24 (Résolution 3D 60 ou 75 %) : à 100 %, comme les nouveaux.
	if web and (current.get("resolution_3d") == 60.0 or current.get("resolution_3d") == 75.0):
		for name in PRESETS:
			var before := preset_values(name, true)
			before.resolution_3d = 60.0 if name == "performance" else 75.0
			if before.keys().all(func(key: String): return current.get(key) == before[key]):
				current.resolution_3d = 100.0
				return true
	if not web or not OLD_WEB_PERFORMANCE.keys().all(func(key: String): return current.get(key) == OLD_WEB_PERFORMANCE[key]):
		return false
	current.merge(preset_values("performance", true), true)
	return true

# Préréglage dont toutes les valeurs correspondent, sinon « custom » (Personnalisé).
# 0.0.8.14 : taille de la carte des ombres du préréglage dont les autres réglages correspondent (sinon le défaut).
static func shadow_size_for(current: Dictionary, web: bool = OS.has_feature("web")) -> String:
	for name in PRESETS:
		# 0.1.3.11 : « Ultra rapide » n'existait pas encore ; sur le Web, il passait avant Performance, et un nouveau joueur commençait en « Personnalisé ».
		if name == "ultra":
			continue
		var preset := preset_values(name, web)
		if preset.keys().all(func(key: String): return key in ["shadow_size", "underground_shade"] or current.get(key) == preset[key]):
			return preset.shadow_size
	return choice_default("shadow_size", web)

static func matching_preset(current: Dictionary, web: bool = OS.has_feature("web")) -> String:
	for name in PRESETS:
		var preset := preset_values(name, web)
		if preset.keys().all(func(key: String): return current.get(key) == preset[key]):
			return name
	return "custom"
# Réglages à choix (0.0.3.4 ; profondeur 0.0.3.5), affichés en boutons ; options dans l'ordre d'affichage.
const CHOICES := {
	"text_detail": {"label": "Synthèse des textes", "options": {"minus": "−", "default": "Par défaut", "plus": "+"}, "default": "default"},
	# 0.1.3.11 (#505) : le jeu sur Windows seulement (full_screen.gd). F11 change l'écran, pas ce réglage.
	"window_mode": {"label": "Quand le jeu s'ouvre", "options": {"window": "Fenêtre", "full": "Plein écran"}, "default": "window"},
	"theme_mode": {"label": "Thème", "options": {"dark": "Sombre", "default": "Par défaut", "light": "Clair", "auto": "Automatique"}, "default": "default"},
	"menu_depth": {"label": "Profondeur des menus", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	# 0.0.3.14 : coordonnées du joueur affichées en jeu, en haut à droite.
	"show_coords": {"label": "Afficher les coordonnées", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	# 0.0.8.28 (#154, demande de l'utilisateur) : la mini-carte (en haut à droite) : la montrer, sa taille, son zoom, nord
	# en haut ou carte qui tourne avec le regard.
	"map_show": {"label": "Mini-carte", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"map_size": {"label": "Taille de la mini-carte", "options": {"small": "Petite", "medium": "Moyenne", "large": "Grande"}, "default": "medium"},
	"map_zoom": {"label": "Zoom de la mini-carte", "options": {"1": "Loin", "2": "Moyen", "4": "Près"}, "default": "2"},
	"map_north": {"label": "Orientation", "options": {"fixed": "Nord en haut", "turning": "Tourne avec le regard"}, "default": "fixed"},
	# 0.0.8.43 (demande de l'utilisateur) : luminosité la nuit et sous terre : 0 % (réaliste, nuit noire) à 100 % (on voit
	# toujours bien, même la nuit et dans les grottes).
	"night_light": {"label": "Luminosité la nuit et sous terre", "options": {"0": "0 %", "25": "25 %", "50": "50 %", "75": "75 %", "100": "100 %"}, "default": "0"},
	# 0.0.5.4 : brins par carré de 50 cm (terrain_materials.gd) ; moins = plus rapide, surtout sur le Web.
	# 0.0.7.21 : « Réduite » (140 brins), celle du réglage Équilibré, devenue le défaut.
	"grass_density": {"label": "Densité de l'herbe", "options": {"minimal": "Très basse", "low": "Basse", "reduced": "Réduite", "medium": "Moyenne", "high": "Haute"}, "default": "reduced"},
	# 0.0.7.21 (demande de l'utilisateur) : qualité d'affichage en tête de Vidéo ; règle d'un coup les réglages de
	# QUALITY_KEYS (PRESETS) ; « Personnalisé » dès qu'un d'eux ne correspond plus à un préréglage.
	"quality": {"label": "Qualité d'affichage", "options": {"ultra": "Ultra rapide", "performance": "Performance", "balanced": "Équilibré", "beauty": "Beauté", "magnificent": "Magnifique", "custom": "Personnalisé"}, "default": "balanced"},
	# 0.0.7.21 : ombres du soleil : jusqu'à 64 m (Loin, comme avant), 48 m (Moyennes) ou 32 m (Proches, un seul niveau).
	"shadows": {"label": "Ombres", "options": {"off": "Aucune", "near": "Proches", "medium": "Moyennes", "far": "Loin", "very_far": "Très loin"}, "default": "medium"},
	# 0.0.8.14 (rapport d'optimisation, demande de l'utilisateur) : taille de la carte des ombres du soleil (points de côté) ;
	# plus grande = ombres plus nettes mais plus lent (Radeon 610M : 2048 au lieu de 4096 = 12 à 23 ms de moins par image).
	"shadow_size": {"label": "Taille de la carte des ombres", "options": {"512": "512", "1024": "1024", "2048": "2048", "4096": "4096", "8192": "8192"}, "default": "2048"},
	# 0.0.7.21 : anticrénelage (MSAA 2×) : bords lisses ; sans, un peu en escalier mais plus rapide.
	# 0.0.8.97 (#308, G3) : 4 niveaux : Non, Léger (FXAA : lissage de l'image, 2 à 8 ms de moins qu'un MSAA 2× sur un PC bon
	# marché), Moyen (MSAA 2×, l'ancien « Oui », même clé « on »), Fort (MSAA 4×).
	"antialiasing": {"label": "Anticrénelage", "options": {"off": "Non", "light": "Léger", "on": "Moyen", "strong": "Fort"}, "default": "light"},
	# 0.0.8.111 (demande de l'utilisateur) : ombre dans les trous et les grottes, du plus léger au plus beau : Simple
	# (13 rayons vers le ciel, baisse raide, comme avant 0.0.8.110), Douce (21 rayons, baisse douce, 0.0.8.110), Ombres
	# du terrain (Douce, et le terrain fait de nouveau de l'ombre au soleil, enlevée en 0.0.8.11 ; mesuré sur une Radeon
	# 610M : 0,2 à 0,9 ms par image), Ombres douces (bords d'ombre flous). Sans ombres (« Aucune ») : Douce au plus.
	"underground_shade": {"label": "Ombre sous terre", "options": {"simple": "Simple", "soft": "Douce", "terrain": "Ombres du terrain", "soft_shadows": "Ombres douces"}, "default": "terrain"},
	# 0.0.8.97 (#308, G4) : rendu 3D réduit (Résolution 3D sous 100 %) agrandi lisse (comme avant) ou net (FSR).
	"resolution_mode": {"label": "Résolution 3D agrandie", "options": {"smooth": "Lisse", "sharp": "Nette"}, "default": "smooth"},
	# 0.0.9.3 (#324) : animaux animés au plus (les autres dessinés en série) : 8, 16 ou 24 sur PC, 6, 12 ou 16 sur le Web.
	"animal_animation": {"label": "Animation des animaux", "options": {"few": "Peu", "balanced": "Équilibré", "many": "Beaucoup"}, "default": "balanced"},
	# 0.0.3.16 : personnage choisi (Paramètres → Personnage), enregistré dans personnage.json.
	# 0.0.3.23 : enfants de 9 et 14 ans (à la place de « boy » et « girl »), quatre nouveaux animaux.
	"character": {"label": "Personnage", "options": {"boy9": "Garçon 9 ans", "girl9": "Fille 9 ans", "boy14": "Garçon 14 ans", "girl14": "Fille 14 ans", "man": "Homme", "woman": "Femme", "cat": "Chat", "brioche": "Nekoshi", "squirrel": "Écureuil", "fox": "Renard", "turtle": "Tortue", "rabbit": "Lapin bleu"}, "default": "boy14"},
	# 0.0.3.22 : ton de peau des humains, même fichier ; absent (ancien fichier) : ton d'avant du personnage.
	"skin": {"label": "Couleur de peau", "options": {"light": "Peau claire", "brown": "Peau brune", "dark": "Peau foncée"}, "default": "light"},
	# 0.0.6 : liste des mondes : cacher les anciennes générations, listes sécurisées (world_shelves.gd), rangement automatique.
	"hide_old_worlds": {"label": "Cacher les anciens mondes", "options": {"on": "Oui", "off": "Non"}, "default": "off"},
	"world_shelves": {"label": "Dossiers sécurisés", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"auto_secure_old": {"label": "Ranger les anciens mondes dans « Versions sécurisées »", "options": {"on": "Oui", "off": "Non"}, "default": "off"},
	# 0.0.8.1 (#205, demande de l'utilisateur) : objets à la mort, choix proposé pour les nouveaux mondes (chaque monde garde
	# ensuite le sien : création, Paramètres → Monde).
	"death_items": {"label": "Objets à la mort (nouveaux mondes)", "options": {"drop": "Tombent sur place", "keep": "Gardés"}, "default": "drop"},
	# 0.1.2.2 (#290) : chaque type de son, coupé ou non d'un clic (settings_sound.gd) ; son volume réglé ne change pas.
	"master_on": {"label": "Tous les sons", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"music_on": {"label": "Musique", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"ambience_on": {"label": "Ambiance", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"effects_on": {"label": "Actions", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"animals_on": {"label": "Animaux", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"character_on": {"label": "Personnages", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"menu_on": {"label": "Menus", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"water_muffle": {"label": "Sons étouffés sous l'eau", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	"cave_echo": {"label": "Écho dans les grottes", "options": {"on": "Oui", "off": "Non"}, "default": "on"},
	# 0.1.1.2 (#415, demande de l'utilisateur) : le monde continue derrière le menu Échap (interrupteur dans la page Pause).
	# 0.1.4 (#197, choix de l'utilisateur) : world_base.gd, autosave_mode.
	"autosave": {"label": "Sauvegarde automatique", "options": {"on": "Oui", "no_pause": "Oui, sauf dans le menu Échap", "off": "Non"}, "default": "on"},
	"pause_continues": {"label": "Le jeu continue pendant la pause", "options": {"on": "Oui", "off": "Non"}, "default": "off"},
}
# Ton de chaque humain avant 0.0.3.22 (mêmes valeurs que former_skin dans character_preview.gd).
const FORMER_SKINS := {"boy": "light", "girl": "brown", "man": "dark", "woman": "light"}
# Personnages d'avant 0.0.3.23 remplacés : l'ancien Garçon et l'ancienne Fille (≈ 14 ans) deviennent ceux de 14 ans.
const FORMER_CHARACTERS := {"boy": "boy14", "girl": "girl14"}
# Attributs du joueur : par défaut dans un monde par défaut, réglables en mode développeur.
const ATTRIBUTE_KEYS := ["jump_height", "jump_speed", "fall_gravity", "place_ms", "break_ms", "break_reach", "place_reach", "break_reach_survival", "place_reach_survival", "animal_touch", "animal_come", "animal_attack", "walk_forward", "walk_side", "walk_back", "crouch_forward", "crouch_side", "crouch_back", "crouch_gravity", "run_forward", "run_side", "run_back", "fly_forward", "fly_side", "fly_back", "fly_run_forward", "fly_run_side", "fly_run_back", "fly_up", "fly_down", "speed_up_rate", "speed_down_rate", "eye_height"]
# Un fichier par menu de Paramètres (0.0.3.6), nommé d'après le menu, dans user://parametres/ ; rangés par thème dans une instance (settings_files.gd).
# (Windows : %APPDATA%\Godot\app_userdata\OrbMeka\). L'ancien settings.json (avant 0.0.3.6)
# n'est que lu, pour reprendre les réglages, si aucun de ces fichiers n'existe encore.
const DEFAULT_PATH := "user://settings.json"
# Taille de référence du texte courant dans le thème : Taille du texte / 18 = facteur des polices.
const BASE_TEXT_PX := 18.0
const FILES := {"general": "parametres-generaux.json", "video": "video.json", "character": "personnage.json", "attributes": "attributs.json"}
const GENERAL_KEYS := ["ambience_on", "ambience_volume", "animals_on", "animals_volume", "auto_secure_old", "autosave", "autosave_minutes", "cave_echo", "character_on", "character_volume", "death_items", "effects_on", "effects_volume", "hide_old_worlds", "master_on", "master_volume", "menu_on", "menu_volume", "mouse_sensitivity", "music_on", "music_volume", "pause_continues", "scroll_speed", "text_detail", "water_muffle", "world_shelves"]
const CONTROLS_FILE := "controles.json"
# 0.0.4.14 : titres réduits. Choix à l'ouverture (last, expanded, collapsed) : sans effet depuis la 0.1.2.1, gardé pour les versions d'avant.
const MENUS_FILE := "menus.json"
const MENU_OPEN_MODES := ["last", "expanded", "collapsed"]
# 0.0.4.22 : fichiers du joueur rangés dans user://parametres/ (avant : directement dans user://).
const FOLDER := "parametres"
# Réglages lus dans les fichiers (les absents viennent d'une version précédente).
var _seen_keys: Dictionary = {}
var menu_open_mode := "last"
var menu_folded: Array = []
# 0.0.8.14 : qualité Performance déjà proposée une fois (PC trop lent : quality_hint.gd), gardé dans menus.json.
var quality_hint_done := false
# 0.1.2.2 : l'appareil qui joue le son (nom donné par l'ordinateur ; vide : celui de l'ordinateur), gardé dans menus.json.
var sound_output := ""
# 0.1.4 (#507) : la fenêtre du jeu à sa dernière fermeture (full_screen.gd) : x, y, largeur, hauteur, agrandie, ecran ; {} : jamais notée.
var window_place: Dictionary = {}
var values: Dictionary = {}
var controls: Dictionary = {}
var control_options: Dictionary = {}
# 0.1.1.3 (#139) : actions dont le joueur a choisi la touche lui-même (jamais déplacées en changeant de clavier).
var chosen_controls: Array = []
# Web : le clavier reconnu déjà dans controles.json (rien à réécrire tant qu'il ne change pas).
var kept_keyboard := ""
var storage_path: String
var last_error := ""
var load_notice := ""
# 0.1.3.10 (#484) : là, mais un autre programme le tenait (un antivirus) : relu avant d'y écrire, jamais pris pour un fichier vide. {menu, CONTROLS_FILE ou MENUS_FILE: true}.
var unread := {}
# Ce que disait chaque fichier lu ({menu: réglages, ou null s'il est abîmé}), et les valeurs qui en viennent : ce qui en diffère, le joueur l'a changé.
var _said := {}
var _start := {}
const HELD := "Un autre programme se sert de tes réglages : réessaie dans un instant."
const WAITING := "Un autre programme se sert de tes réglages : ceux de départ les remplacent pour l'instant, les tiens sont gardés."

# 0.1.3.10 (#313) : après un plantage, le jeu relancé en réglages légers : la qualité la plus légère, pour cette partie seulement.
const LIGHT := "--reglages-legers"
const LIGHTEST := "ultra"
static var light := LIGHT in OS.get_cmdline_user_args()
# Les vraies valeurs du joueur, tant qu'il n'y touche pas : ce sont elles qui s'enregistrent. _lit : celles de cette partie.
var _real := {}
var _lit := {}

# 0.1.3.11 (#489) : les derniers réglages « Personnalisé » (QUALITY_KEYS), gardés dans le fichier vidéo quand une autre qualité est choisie. {} : aucun.
const CUSTOM_KEY := "qualite_personnalisee"
var custom_quality := {}
# Pas encore dans le fichier.
var _custom_new := false
# 0.1.4 (#488) : la qualité du joueur choisie (video_qualities.gd ; ici, seulement laquelle), notée dans le fichier vidéo : {"choisie": son adresse, "" quand elle
# vient d'être supprimée ; "reglages": ce qu'elle disait}, et dans le fichier seulement : les réglages ("maintenant") et les « Personnalisé » d'alors. La choisir ne
# remplace pas les « Personnalisé » ; une version d'avant, qui ne la connaît pas, le fait : ils reviennent ici. {} : aucune.
const NAMED_KEY := "qualite_du_joueur"
var named := {}
# Les vrais réglages de qualité au dernier passage dans le fichier : seulement ce que le joueur change ensuite remplace les « Personnalisé » gardés.
var _kept_quality := {}

func _init(path: String = DEFAULT_PATH) -> void:
	storage_path = path
	if path == DEFAULT_PATH:
		_person = People.now_in(_place())
	_load()
	# 0.0.4.21 : l'ancien settings.json (avant 0.0.3.6), déjà repris dans les fichiers par menu, est effacé
	# une fois ces fichiers tous écrits (seulement les vrais fichiers du joueur, jamais ceux des tests).
	if path == DEFAULT_PATH and _person.is_empty() and FileAccess.file_exists(path) and FILES.keys().all(func(menu): return FileAccess.file_exists(file_path(menu))):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_read_controls()
	_read_menus()
	if light:
		_lighten(QUALITY_KEYS)
	if not unread.is_empty():
		load_notice = WAITING
	# 0.1.3.11 (#505) : le plein écran, dès maintenant. Le jeu seulement : OrbMeka Bureau a son propre fichier, et n'emporte pas full_screen.gd (nommé ici sans son
	# adresse entière, sinon il l'emporterait).
	if path == DEFAULT_PATH:
		load((get_script() as Script).resource_path.get_base_dir().path_join("full_screen.gd")).follow(self)

# Ce que dit un fichier : {} (absent), {"held": true} (là, mais un autre programme le tient) ou {"data": ses réglages, null s'il est abîmé}. Il ne
# bouge que s'il attendait encore d'être rangé.
static func _look(path: String) -> Dictionary:
	if not SettingsFiles.settled(path):
		return {"held": true}
	var place := Files.found(path)
	if place.is_empty():
		var whole := ProjectSettings.globalize_path(path)
		if not _late.has(whole):
			return {}
		if not _copy_old(_late[whole], whole):
			return {"held": true}
		_late.erase(whole)
		place = path
	var file := Files.open_read(place)
	if file == null:
		return {"held": true}
	var parser := JSON.new()
	return {"data": parser.data if parser.parse(file.get_as_text()) == OK and parser.data is Dictionary else null}

# Les fichiers par menu pas encore lus, puis les valeurs qu'ils donnent tous ensemble.
func _load() -> void:
	var video_read := false
	for menu in FILES:
		if _said.has(menu):
			continue
		var look := _look(file_path(menu))
		if look.has("held"):
			unread[menu] = true
		else:
			unread.erase(menu)
			if look.has("data"):
				_said[menu] = look.data
				video_read = video_read or menu == "video"
	values = default_values()
	_seen_keys = {}
	for menu in FILES:
		if _said.has(menu):
			_take(_said[menu])
	if _said.is_empty() and _person.is_empty() and not FILES.keys().any(func(menu: String) -> bool: return unread.has(menu)):
		# L'ancien fichier unique : tenu, il manque à tous les menus.
		var look := _look(storage_path)
		if look.has("held"):
			for menu in FILES:
				unread[menu] = true
		elif look.has("data"):
			_take(look.data)
	# 0.1.2.2 : fichiers d'avant le volume des animaux : celui des actions, qu'ils suivaient.
	if not _seen_keys.has("animals_volume"):
		values.animals_volume = values.effects_volume
	# 0.0.8.14 : fichiers d'avant la taille de la carte des ombres : celle de leur qualité (sinon, « Personnalisé »).
	if not _seen_keys.has("shadow_size"):
		values.shadow_size = shadow_size_for(values)
	# 0.0.7.21 : qualité d'affichage toujours d'accord avec les réglages lus (anciens fichiers : Personnalisé, ou le
	# préréglage auquel ils correspondent).
	# 0.1.3.11 : seulement un fichier d'avant 0.0.8.97, comme les suivants : sinon, un « Personnalisé » d'aujourd'hui (Équilibré à 75 %) y passerait aussi.
	if not _seen_keys.has("resolution_mode"):
		upgrade_web(values)
	# 0.0.8.97 : fichiers d'avant les 4 niveaux d'anticrénelage et l'agrandissement net.
	if not _seen_keys.has("resolution_mode"):
		upgrade_0897(values)
	# 0.0.8.111 : fichiers d'avant « Ombre sous terre ».
	if not _seen_keys.has("underground_shade"):
		upgrade_08111(values)
	values.quality = matching_preset(values)
	_start = values.duplicate()
	if video_read or _kept_quality.is_empty():
		_read_custom(_said.get("video"))

# Les « Personnalisé » que dit le fichier vidéo. Le joueur est en « Personnalisé » : ceux du moment, plus récents (une version d'avant a pu les changer). Mais
# jamais à cause d'une valeur abîmée, ou d'une qualité qui a changé avec la version.
func _read_custom(data: Variant) -> void:
	var said: Dictionary = data if data is Dictionary else {}
	custom_quality = clean_quality(said.get(CUSTOM_KEY))
	_custom_new = false
	_kept_quality = _quality_part(values)
	named = _read_named(said.get(NAMED_KEY))
	if values.quality != "custom" or not named.is_empty():
		return
	var sure: bool = str(said.get("quality", "custom")) == "custom" and QUALITY_KEYS.all(func(key: String) -> bool: return not said.has(key) or clean_quality({key: said[key]}).get(key) == said[key])
	if custom_quality.is_empty() or (sure and custom_quality != _kept_quality):
		custom_quality = _kept_quality.duplicate()
		_custom_new = true

# Une version d'avant y a changé un réglage : plus aucune n'est choisie.
func _read_named(data: Variant) -> Dictionary:
	if not data is Dictionary or not data.get("choisie") is String:
		return {}
	var said := clean_quality(data.get("reglages"))
	var last := clean_quality(data.get("maintenant"))
	var own := clean_quality(data.get("personnalisee"))
	if same_quality(last, said) and same_quality(custom_quality, said) and own != custom_quality:
		custom_quality = own
		_custom_new = true
	return {"choisie": data.choisie, "reglages": said} if same_quality(last, _kept_quality) else {}

# Tout ce que dit part est pareil dans whole ; une clé que part n'a pas (une autre version) ne compte pas.
static func same_quality(part: Dictionary, whole: Dictionary) -> bool:
	return not part.is_empty() and part.keys().all(func(key: String) -> bool: return whole.get(key) == part[key])

# La qualité du joueur à montrer choisie ; "" : aucune, ou les réglages légers d'après un plantage sont là pour cette partie.
func named_shown() -> String:
	return str(named.get("choisie", "")) if _real.is_empty() else ""

# Le préréglage à montrer enfoncé ; "" : aucun.
func preset_shown() -> String:
	return "" if not named.is_empty() and _real.is_empty() else str(values.quality)

# Les réglages de qualité du moment, tels qu'ils s'enregistrent.
func quality_now() -> Dictionary:
	return _quality_part(_to_keep(values))

# Ceux que le joueur voit : après un plantage, les légers.
func quality_seen() -> Dictionary:
	return _quality_part(values)

func is_light() -> bool:
	return not _real.is_empty()

# Choisir une qualité du joueur : ses réglages, tous à la fois. Ce qu'elle ne dit pas ne change pas.
func choose_named(path: String, said: Dictionary) -> bool:
	last_error = ""
	_catch_up_values()
	var candidate := _to_keep(values)
	candidate.merge(clean_quality(said), true)
	candidate.quality = matching_preset(candidate)
	if not _save(candidate, true, {"choisie": path, "reglages": _quality_part(candidate)}):
		return false
	values = candidate
	return true

# La même, sans rien changer aux réglages : faite, enregistrée, renommée ou rangée à l'instant.
func note_named(path: String, said: Dictionary) -> bool:
	last_error = ""
	_catch_up_values()
	return _save(values, false, {"choisie": path, "reglages": said})

# Supprimée : les réglages restent, et les « Personnalisé » aussi.
func forget_named() -> bool:
	last_error = ""
	_catch_up_values()
	return _save(values, false, {} if custom_quality.is_empty() else {"choisie": "", "reglages": quality_now()})

static func _quality_part(from: Dictionary) -> Dictionary:
	var result := {}
	for key: String in QUALITY_KEYS:
		result[key] = from[key]
	return result

# Seulement ce qui se comprend : un nombre est ramené dans sa plage ; le reste (abîmé, d'une autre version) est laissé de côté.
static func clean_quality(data: Variant) -> Dictionary:
	var result := {}
	if not data is Dictionary:
		return result
	for key: String in QUALITY_KEYS:
		var value: Variant = data.get(key)
		if SPECS.has(key):
			if (value is float or value is int) and is_finite(float(value)):
				result[key] = clampf(float(value), SPECS[key].min, SPECS[key].max)
		elif value is String and CHOICES[key].options.has(value):
			result[key] = value
	return result

# « Personnalisé » a quelque chose à remettre.
func has_custom() -> bool:
	return not custom_quality.is_empty()

# Les « Personnalisé » à garder une fois ces réglages enregistrés.
func _custom_after(kept: Dictionary) -> Dictionary:
	var now := _quality_part(kept)
	if matching_preset(kept) == "custom" and ((custom_quality.is_empty() and named.is_empty()) or now != _kept_quality):
		return now
	return custom_quality

# Relus, s'ils étaient tenus ; ce que le joueur a changé depuis reste.
func _catch_up_values() -> void:
	if not FILES.keys().any(func(menu: String) -> bool: return unread.has(menu)):
		return
	var shown := values
	var mine := _to_keep(values)
	if world_attributes_active:
		mine.merge(global_attributes, true)
	var before := _start
	_load()
	for key in mine:
		if mine[key] != before[key]:
			values[key] = mine[key]
	values.quality = matching_preset(values)
	if world_attributes_active:
		var arrived: bool = attributes_awaited and not unread.has("attributes")
		for key in ATTRIBUTE_KEYS:
			global_attributes[key] = values[key]
			values[key] = clamp_attribute(key, values[key], true) if arrived and is_equal_approx(shown[key], before[key]) else shown[key]
		attributes_awaited = attributes_awaited and not arrived
	if not _real.is_empty():
		_lighten(_real.keys())

# Tout ce qui était tenu, relu maintenant. Vrai : plus rien ne manque.
func catch_up() -> bool:
	_catch_up_values()
	_controls_known()
	_menus_known()
	if not unread.is_empty():
		load_notice = WAITING
	elif load_notice == WAITING:
		load_notice = ""
	return unread.is_empty()

# Jamais plus lourd que ce que le joueur a déjà.
func _lighten(keys: Array) -> void:
	var lightest := preset_values(LIGHTEST)
	for key in keys:
		var own: Variant = values[key]
		_real[key] = own
		# Agrandir net ou lisse ne coûte pas plus ; les autres choix vont du plus léger au plus lourd.
		var lighter: bool = key != "resolution_mode" and (own < lightest[key] if SPECS.has(key) else CHOICES[key].options.keys().find(own) < CHOICES[key].options.keys().find(lightest[key]))
		_lit[key] = own if lighter else lightest[key]
		values[key] = _lit[key]
	values.quality = _quality_of(values)

# En réglages légers, tant que le joueur n'y touche pas : « Ultra rapide », même avec une valeur encore plus légère (le sol et les arbres simples en dépendent).
func _quality_of(from: Dictionary) -> String:
	if _real.size() == QUALITY_KEYS.size() and QUALITY_KEYS.all(func(key: String) -> bool: return from[key] == _lit[key]):
		return LIGHTEST
	return matching_preset(from)

# Ce qui s'enregistre : en réglages légers, les vraies valeurs, sauf celles que le joueur vient de changer.
func _to_keep(from: Dictionary) -> Dictionary:
	var result := from.duplicate()
	if not _real.is_empty():
		for key in _real:
			if from[key] == _lit[key]:
				result[key] = _real[key]
		result.quality = matching_preset(result)
	return result

# Volume entendu d'un type de son (« music », « master »…) : 0 s'il est coupé.
func heard_volume(type: String) -> float:
	return float(values[type + "_volume"]) if values[type + "_on"] == "on" else 0.0

# Dossier des fichiers du joueur (user://parametres) ; les tests gardent leurs fichiers à part.
# 0.1.4.1 (#460) : dans une instance, celui de la personne qui joue (people.gd).
func folder() -> String:
	return People.folder_of(_place(), _person)

func _place() -> String:
	return storage_path.get_base_dir().path_join(FOLDER)

# De qui sont ces réglages ("" : la première personne), demandé une seule fois, en les ouvrant : ce qui est lu chez l'un ne s'écrit jamais chez un autre.
var _person := ""

# Au démarrage du jeu : fichiers d'avant 0.0.4.22 (directement dans user://) copiés dans le dossier,
# sauf s'il y en a déjà un du même nom. Les originaux restent pour les anciennes versions du launcher.
# Renvoie les noms copiés. Un fichier tenu par un autre programme se copie plus tard (_late : {sa place: l'ancienne}), et rien ne s'écrit d'ici là à sa place.
static var _late := {}

static func _copy_old(old_path: String, new_path: String) -> bool:
	return not Files.busy(old_path) and DirAccess.copy_absolute(old_path, new_path) == OK

static func copy_old_files(from_dir: String, to_dir: String) -> Array:
	var copied := []
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to_dir))
	for name in FILES.values() + [CONTROLS_FILE, MENUS_FILE]:
		var old_path := ProjectSettings.globalize_path(from_dir.path_join(name))
		var new_path := ProjectSettings.globalize_path(SettingsFiles.path_in(to_dir, name))
		DirAccess.make_dir_recursive_absolute(new_path.get_base_dir())
		if not FileAccess.file_exists(old_path) or not SettingsFiles.settled(new_path) or not Files.found(new_path).is_empty():
			continue
		if _copy_old(old_path, new_path):
			copied.append(name)
		else:
			_late[new_path] = old_path
	return copied

# Menus (0.0.4.14) : menus.json, à côté des autres fichiers.
func menus_path() -> String:
	if storage_path == DEFAULT_PATH:
		return SettingsFiles.path_in(folder(), MENUS_FILE)
	return storage_path.get_basename() + "-" + MENUS_FILE

func _read_menus() -> void:
	var look := _look(menus_path())
	_note_unread(MENUS_FILE, look)
	var data: Variant = look.get("data")
	if not data is Dictionary:
		return
	if data.get("open_mode") in MENU_OPEN_MODES:
		menu_open_mode = data.open_mode
	if data.get("folded") is Array:
		# Relu après coup : avec ceux repliés depuis.
		var folded: Array = data.folded.filter(func(key): return key is String)
		menu_folded = folded + menu_folded.filter(func(key): return not key in folded)
	quality_hint_done = quality_hint_done or data.get("qualite_conseillee", false) == true
	if data.get("sortie_son") is String and not _sound_chosen:
		sound_output = data.sortie_son
	if data.get("fenetre") is Dictionary and not _window_noted:
		window_place = data.fenetre

# L'appareil vient du joueur, pas du fichier.
var _sound_chosen := false
var _window_noted := false

func _note_unread(name: String, look: Dictionary) -> void:
	if look.has("held"):
		unread[name] = true
	else:
		unread.erase(name)

func _menus_known() -> bool:
	if unread.has(MENUS_FILE):
		_read_menus()
	last_error = HELD if unread.has(MENUS_FILE) else ""
	return last_error.is_empty()

func _write_menus() -> bool:
	return _menus_known() and _write_over(menus_path(), {"open_mode": menu_open_mode, "folded": menu_folded, "qualite_conseillee": quality_hint_done, "sortie_son": sound_output, "fenetre": window_place}, [])

# 0.1.3.6 : ce qu'une version plus récente a ajouté à ce fichier reste. Revenir à celle-ci un moment n'efface pas ses réglages. known : ce que cette version
# connaît, et a choisi de ne pas y mettre. {} : un autre programme tient ce fichier, rien ne doit s'écrire par-dessus.
func _with_unknown(path: String, data: Dictionary, known: Array) -> Dictionary:
	var look := _look(path)
	if look.has("held"):
		last_error = HELD
		return {}
	if look.get("data") is Dictionary:
		for key: String in look.data:
			if not data.has(key) and not known.any(func(list: Variant) -> bool: return key in list):
				data[key] = look.data[key]
	return data

func _write_over(path: String, data: Dictionary, known: Array) -> bool:
	var whole := _with_unknown(path, data, known)
	return not whole.is_empty() and _write(path, whole)

func set_quality_hint_done() -> bool:
	quality_hint_done = true
	return _write_menus()

func set_sound_output(device: String) -> bool:
	sound_output = device
	_sound_chosen = true
	return _write_menus()

func set_window_place(place: Dictionary) -> bool:
	window_place = place
	_window_noted = true
	return _write_menus()

func set_menu_folded(keys: Array) -> bool:
	menu_folded = keys.duplicate()
	return _write_menus()

# Contrôles (0.0.3.12) : leur propre fichier, controles.json, écrit seulement par set_control.
func controls_path() -> String:
	if storage_path == DEFAULT_PATH:
		return SettingsFiles.path_in(folder(), CONTROLS_FILE)
	return storage_path.get_basename() + "-" + CONTROLS_FILE

# Les qualités vidéo du joueur (0.1.4, #488) : un dossier, lu et écrit par video_qualities.gd.
func qualities_path() -> String:
	if storage_path == DEFAULT_PATH:
		return folder().path_join(SettingsFiles.QUALITIES)
	return storage_path.get_basename() + "-qualites"

# Les pinceaux (0.1.2.6), écrits par scripts/player/brush.gd.
func brushes_path() -> String:
	if storage_path == DEFAULT_PATH:
		return SettingsFiles.path_in(folder(), SettingsFiles.BRUSHES)
	return storage_path.get_basename() + "-" + SettingsFiles.BRUSHES

# Celle du fichier lu.
var controls_version := 0

func _read_controls() -> void:
	control_options = Controls.default_options()
	var look := _look(controls_path())
	_note_unread(CONTROLS_FILE, look)
	var data: Variant = look.get("data", {})
	# 0.1.1.3 (#139) : le clavier d'abord : les touches par défaut en dépendent.
	KeyboardLayout.choice = KeyboardLayout.AUTO
	if data is Dictionary:
		if KeyboardLayout.NAMES.has(data.get(Controls.KEYBOARD_KEY)):
			KeyboardLayout.choice = data[Controls.KEYBOARD_KEY]
		kept_keyboard = str(data.get(Controls.KEYBOARD_SEEN_KEY, ""))
		if KeyboardLayout.on_web and KeyboardLayout.recognised.is_empty() and KeyboardLayout.NAMES.has(data.get(Controls.KEYBOARD_SEEN_KEY)):
			KeyboardLayout.recognised = data[Controls.KEYBOARD_SEEN_KEY]
	controls = Controls.defaults()
	if not data is Dictionary:
		load_notice = "Contrôles illisibles : touches par défaut chargées."
		return
	if data.is_empty():
		return
	# Abîmée (null, liste…) : comme un fichier sans version. Une erreur ici remettait toutes les touches par défaut.
	var version: Variant = data.get(Controls.FILE_VERSION_KEY)
	controls_version = int(version) if version is float or version is int else 0
	for action in Controls.ACTIONS:
		if not data.has(action):
			continue
		if Controls.is_valid(data[action]):
			controls[action] = Controls.clean(data[action])
			# 0.0.9.7 (bug signalé par l'utilisateur : Courir remis sur Ctrl à chaque ouverture) : la conversion des anciens
			# défauts ne se fait qu'une fois, pour un fichier d'avant 0.0.9.7 (sans « version ») ; ensuite le choix du joueur reste,
			# même s'il est égal à un ancien défaut (Courir sur R).
			if not data.has(Controls.FILE_VERSION_KEY) and Controls.FORMER_DEFAULTS.has(action) and Controls.normalize(Controls.FORMER_DEFAULTS[action]) == controls[action]:
				controls[action] = Controls.default_for(action)
		else:
			load_notice = "Certains contrôles invalides ont repris leur touche par défaut."
	# 0.0.9.61 (#416) : l'ancien défaut F4 devient F2, sauf si le joueur a déjà donné F2 à une autre action.
	if controls_version < 3:
		for action: String in Controls.FORMER_DEFAULTS_3:
			var wanted: Dictionary = Controls.default_for(action)
			if controls.get(action) == Controls.normalize(Controls.FORMER_DEFAULTS_3[action]) and not JSON.stringify(controls.values()).contains(str(wanted.options[0].steps[0][0].key)):
				controls[action] = wanted
	# 0.1.1.1 (#369) : O + I, O + F et B + T deviennent I, F et Alt + B, sauf si le joueur a donné cette touche à une autre action.
	if controls_version < 4:
		for action: String in Controls.FORMER_DEFAULTS_4:
			var wanted: Dictionary = Controls.default_for(action)
			if controls.get(action) == Controls.former_default(action, Controls.FORMER_DEFAULTS_4[action]) and not controls.keys().any(func(other: String) -> bool: return other != action and Controls.same(controls[other], wanted)):
				controls[action] = wanted
	# 0.1.2.3 (#199) : le carnet : O + C devient C, sauf si le joueur a choisi O + C lui-même, ou donné C à une autre action.
	if controls_version < 6:
		var picked: Array = data[Controls.CHOSEN_KEY] if data.get(Controls.CHOSEN_KEY) is Array else []
		for action: String in Controls.FORMER_DEFAULTS_6:
			var wanted: Dictionary = Controls.default_for(action)
			if not action in picked and controls.get(action) == Controls.former_default(action, Controls.FORMER_DEFAULTS_6[action]) and not controls.keys().any(func(other: String) -> bool: return other != action and Controls.same(controls[other], wanted)):
				controls[action] = wanted
	# 0.0.9.7 : Ramasser sans aucune touche (R retiré en le donnant à Courir, avant 0.0.9.7) : R revient.
	if Controls.options(controls.get("pick_up", {"options": []})).is_empty():
		controls["pick_up"] = Controls.default_for("pick_up")
	# 0.1.1.3 (#139) : les touches choisies par le joueur ; s'il n'en a choisi aucune, elles suivent le clavier.
	if data.get(Controls.CHOSEN_KEY) is Array:
		chosen_controls = data[Controls.CHOSEN_KEY].filter(func(action: Variant) -> bool: return Controls.ACTIONS.has(action))
	else:
		chosen_controls = _guess_chosen()
	follow_keyboard()
	for option in Controls.OPTIONS:
		if not data.has(option):
			continue
		if Controls.OPTIONS[option].options.has(data[option]):
			control_options[option] = data[option]
		else:
			load_notice = "Certains contrôles invalides ont repris leur touche par défaut."

# À demander avant de changer une touche : tenu à l'ouverture, le fichier est relu, avec les touches du joueur.
func _controls_known() -> bool:
	if unread.has(CONTROLS_FILE):
		_read_controls()
	last_error = HELD if unread.has(CONTROLS_FILE) else ""
	return last_error.is_empty()

func _write_controls(bindings: Dictionary, options: Dictionary, chosen: Array) -> bool:
	var data := bindings.duplicate(true)
	data.merge(options, true)
	# D'une version plus récente : son numéro reste, elle ne convertit pas ses touches une deuxième fois.
	data[Controls.FILE_VERSION_KEY] = maxi(Controls.FILE_VERSION, controls_version)
	data[Controls.CHOSEN_KEY] = chosen
	data[Controls.KEYBOARD_KEY] = KeyboardLayout.choice
	if not KeyboardLayout.recognised.is_empty():
		data[Controls.KEYBOARD_SEEN_KEY] = KeyboardLayout.recognised
	if not _write_over(controls_path(), data, [Controls.ACTIONS, Controls.OPTIONS, [Controls.KEYBOARD_SEEN_KEY]]):
		return false
	kept_keyboard = KeyboardLayout.recognised
	return true

# --- Clavier (0.1.1.3, #139) ---

# Fichier d'avant 0.1.1.3 : les touches « par lettre » que le joueur n'a pas choisies sont toutes à la place d'un même
# clavier : celui qui en explique le plus. Les autres, il les a choisies.
func _guess_chosen() -> Array:
	var best: Array = Controls.ACTIONS.keys()
	for layout: String in [KeyboardLayout.used()] + KeyboardLayout.MOVED.keys():
		var others := Controls.ACTIONS.keys().filter(func(action: String) -> bool: return controls[action] != Controls.default_for(action, layout))
		if others.size() < best.size():
			best = others
	return best

# Le clavier a changé : si le joueur n'a choisi aucune touche, elles vont toutes à leur place. Vrai si l'une a bougé.
func follow_keyboard() -> bool:
	var wanted := Controls.defaults()
	if not chosen_controls.is_empty() or controls == wanted:
		return false
	controls = wanted
	return true

# Touches « par lettre » jamais choisies par le joueur, restées à la place d'un autre clavier : {action: sa place}. Une place
# prise par une autre action est laissée.
func misplaced_controls() -> Dictionary:
	var result := {}
	for action: String in Controls.ACTIONS:
		if not Controls.ACTIONS[action].get("by_letter", false) or action in chosen_controls:
			continue
		var wanted := Controls.default_for(action)
		var taken := func(other: String) -> bool:
			return other != action and Controls.options(controls[other]).any(func(combo: Dictionary) -> bool: return Controls.options(wanted).any(func(mine: Dictionary) -> bool: return Controls.same_combo(mine, combo)))
		if controls[action] != wanted and not controls.keys().any(taken):
			result[action] = wanted
	return result

# Clavier choisi à la main (AUTO : celui de l'ordinateur).
func set_keyboard(layout: String) -> bool:
	if not _controls_known():
		return false
	var before := KeyboardLayout.choice
	KeyboardLayout.choice = layout
	if save_keyboard():
		return true
	KeyboardLayout.choice = before
	return false

func save_keyboard() -> bool:
	return _controls_known() and _write_controls(controls, control_options, chosen_controls)

# Nouvelle liaison d'une action (toutes ses options, 0.0.4.20 ; ancienne écriture acceptée) ; une même
# combinaison est retirée de l'action qui l'avait (renvoie le nom de cette action, ou "" s'il n'y en avait pas).
# by_player (0.1.1.3) : faux pour ↻ et « Adapter mes touches » : l'action ne compte plus comme choisie par le joueur.
func set_control(action: String, raw: Dictionary, by_player := true) -> String:
	return set_controls({action: raw}, {}, by_player)

# Plusieurs actions d'un coup (0.0.4.22 : ↻ d'une partie, Tout réinitialiser) : un seul fichier écrit ;
# options = choix des Contrôles à changer aussi. Renvoie le nom de la dernière action qui a perdu une combinaison.
func set_controls(changes: Dictionary, options: Dictionary = {}, by_player := true) -> String:
	if not _controls_known():
		return ""
	var picked := chosen_controls.filter(func(action: String) -> bool: return not changes.has(action))
	if by_player:
		picked.append_array(changes.keys())
	var bindings := {}
	for action in changes:
		bindings[action] = Controls.normalize(changes[action])
	var candidate := controls.duplicate(true)
	var freed := ""
	for other in candidate:
		if bindings.has(other):
			continue
		# 0.0.9.7 (demande de l'utilisateur) : Courir et Ramasser peuvent garder la même touche (R pour les deux, comme avant
		# 0.0.9.1) : R ramasse toujours.
		if bindings.keys().any(func(mine: String) -> bool: return Controls.SHARED_KEYS.has([mine, other]) or Controls.SHARED_KEYS.has([other, mine])):
			continue
		var kept := []
		for combo in Controls.options(candidate[other]):
			if bindings.values().any(func(binding): return binding.options.any(func(mine): return Controls.same_combo(mine, combo))):
				freed = Controls.ACTIONS[other].label
				if not other in picked:
					picked.append(other)
			else:
				kept.append(combo)
		candidate[other] = {"options": kept}
	candidate.merge(bindings, true)
	var chosen := control_options.duplicate()
	chosen.merge(options, true)
	if not _write_controls(candidate, chosen, picked):
		return ""
	controls = candidate
	chosen_controls = picked
	control_options = chosen
	return freed

# Choix des Contrôles (0.0.3.18), ex. mode pour se baisser ; même fichier controles.json.
func set_control_option(option: String, choice: String) -> bool:
	if not _controls_known():
		return false
	if not Controls.OPTIONS.has(option) or not Controls.OPTIONS[option].options.has(choice):
		last_error = "Choix inconnu."
		return false
	var candidate := control_options.duplicate()
	candidate[option] = choice
	if not _write_controls(controls, candidate, chosen_controls):
		return false
	control_options = candidate
	return true

# Fichier d'un menu. Chemin par défaut : user://video.json… ; autre chemin (tests) :
# même dossier, préfixé du nom de ce chemin, pour ne jamais toucher aux fichiers du joueur.
func file_path(menu: String) -> String:
	if storage_path == DEFAULT_PATH:
		return SettingsFiles.path_in(folder(), FILES[menu])
	return storage_path.get_basename() + "-" + FILES[menu]

static func menu_of(key: String) -> String:
	if key in ATTRIBUTE_KEYS:
		return "attributes"
	if key in ["character", "skin"]:
		return "character"
	return "general" if key in GENERAL_KEYS else "video"

# Ceux d'un autre dossier (start_screen.gd), par-dessus ceux-ci.
func _read(path: String) -> void:
	_take(_look(path).get("data"))

func _take(data: Variant) -> void:
	if not data is Dictionary:
		load_notice = "Réglages illisibles : valeurs par défaut chargées."
		return
	for key in data:
		_seen_keys[key] = true
	for key in SPECS:
		# Réglage absent (fichier d'une version précédente) : défaut, sans avertissement.
		if not data.has(key):
			continue
		var value: Variant = data.get(key)
		if (value is int or value is float) and is_finite(float(value)) and value >= SPECS[key].min and value <= SPECS[key].max:
			values[key] = float(value)
		else:
			load_notice = "Certains réglages invalides ont repris leur valeur par défaut."
	for key in REACH_KEYS:
		var chosen: Variant = data.get(REACH_CHOSEN)
		if data.has(key) and values[key] == OLD_REACH and not (chosen is Array and key in chosen):
			values[key] = default_of(key)
	for key in CHOICES:
		if not data.has(key):
			continue
		if CHOICES[key].options.has(data.get(key)):
			values[key] = data.get(key)
		elif key == "character" and FORMER_CHARACTERS.has(data.get(key)):
			values[key] = FORMER_CHARACTERS[data.get(key)]
		else:
			load_notice = "Certains réglages invalides ont repris leur valeur par défaut."
	# #485 : « Automatique », écrit à côté du thème que les versions d'avant connaissent.
	if Look.read(data, "") == Look.AUTO:
		values.theme_mode = Look.AUTO
	# 0.0.7.21 : ancienne distance lointaine (au total) : ce qu'elle ajoutait à la distance d'affichage.
	if data.has("far_distance") and not data.has("far_extra") and (data.far_distance is int or data.far_distance is float):
		values.far_extra = clampf(float(data.far_distance) - float(values.view_distance), SPECS.far_extra.min, SPECS.far_extra.max)
	# personnage.json d'avant 0.0.3.22 (sans « skin ») : le personnage garde son ton d'avant.
	if data.has("character") and not data.has("skin"):
		values.skin = FORMER_SKINS.get(str(data.get("character")), CHOICES.skin.default)

# #485 : le thème à montrer : jamais « auto », mais ce que Windows en dit. À lire partout au lieu de values.theme_mode.
func theme() -> String:
	return Look.resolve(values.theme_mode)

# Valeurs d'un monde en mode par défaut, quels que soient les réglages enregistrés.
static func default_values() -> Dictionary:
	var result := {}
	for key in SPECS:
		result[key] = default_of(key)
	for key in CHOICES:
		result[key] = choice_default(key)
	return result

# --- 0.0.8.101 (demande de l'utilisateur) : attributs par monde, réglables aussi en mode par défaut ---
# Chaque monde garde ses attributs (worlds.json et monde.json, « attributes » : seulement ceux qui ne sont pas au défaut).
# En mode par défaut, seuls ceux de NORMAL_KEYS se règlent, à NORMAL_SPAN (±10 %) autour du défaut (le centre de la barre) ;
# les autres restent au défaut. En mode développeur : toute la barre (jusqu'au bout du rouge, min et max des SPECS).
# Une valeur hors de la plage permise est ramenée à son bord (repasser en mode par défaut : pile à la limite acceptable).
const NORMAL_KEYS := ["walk_forward", "walk_side", "walk_back", "run_forward", "run_side", "run_back", "crouch_forward", "crouch_side", "crouch_back", "eye_height"]
const NORMAL_SPAN := 0.1
# 0.1.4 (#129), 0.1.4.1 (#528, choix de l'utilisateur) : la distance de modification, à part en Survie et en Créatif, et les animaux : toute la barre, dans tous
# les mondes. Celle qui sert dans le mode du monde est dans world_values, sous le nom d'avant (REACH_KEYS).
const REACH_KEYS := ["break_reach", "place_reach"]
const FREE_KEYS := ["break_reach", "place_reach", "break_reach_survival", "place_reach_survival", "animal_touch", "animal_come", "animal_attack"]
# Jusqu'à la 0.1.4, attributs.json disait 5 m sans que le joueur l'ait choisi : lu comme jamais réglé. Un vrai 5 m se note dans REACH_CHOSEN ; la distance de
# départ ne s'écrit pas : une version d'avant y retrouve ses 5 m.
const OLD_REACH := 5.0
const REACH_CHOSEN := "portees_choisies"
# En partie : attributs du monde ouvert dans values ; attributs.json n'est alors jamais écrit (global_attributes : ses
# valeurs, remises en sortant du monde).
var world_attributes_active := false
var global_attributes: Dictionary = {}
# 0.1.3.10 (#484) : ce monde attend ceux d'attributs.json, qu'un autre programme tient : ceux de départ ne s'enregistrent pas avec lui.
var attributes_awaited := false

# Arrondie vers l'intérieur au pas de la barre (0,1, ou le pas de l'attribut) : marcher 5,0 à 6,0 m/s.
static func normal_range(key: String) -> Vector2:
	var middle := default_of(key)
	var step: float = SPECS[key].get("step", 0.1)
	var low := ceilf(snappedf(middle * (1.0 - NORMAL_SPAN) / step, 0.0001)) * step
	var high := floorf(snappedf(middle * (1.0 + NORMAL_SPAN) / step, 0.0001)) * step
	return Vector2(maxf(low, SPECS[key].min), minf(high, SPECS[key].max))

# Plage permise d'un attribut : tout (développeur, FREE_KEYS), ±10 % (mode par défaut, NORMAL_KEYS), sinon le défaut seul.
static func allowed_range(key: String, developer: bool) -> Vector2:
	if developer or key in FREE_KEYS:
		return Vector2(SPECS[key].min, SPECS[key].max)
	if key in NORMAL_KEYS:
		return normal_range(key)
	return Vector2(default_of(key), default_of(key))

static func clamp_attribute(key: String, value: float, developer: bool) -> float:
	var allowed := allowed_range(key, developer)
	var result := clampf(value, allowed.x, allowed.y)
	if SPECS[key].has("step"):
		result = clampf(snappedf(result, SPECS[key].step), allowed.x, allowed.y)
	return result

# Entrée dans un monde : ses attributs (stored), ramenés dans la plage de son mode. legacy (monde d'avant 0.0.8.101 sans
# attributs enregistrés) : les valeurs d'attributs.json, comme avant.
func enter_world_attributes(stored: Dictionary, developer: bool, legacy: bool) -> void:
	if legacy and not world_attributes_active:
		_catch_up_values()
	if not world_attributes_active:
		global_attributes = {}
		for key in ATTRIBUTE_KEYS:
			global_attributes[key] = values[key]
	world_attributes_active = true
	attributes_awaited = legacy and unread.has("attributes")
	for key in ATTRIBUTE_KEYS:
		var value: float = global_attributes[key] if legacy else default_of(key)
		var saved: Variant = stored.get(key)
		if not legacy and (saved is float or saved is int) and is_finite(float(saved)):
			value = float(saved)
		values[key] = clamp_attribute(key, value, developer)

# Sortie du monde : les valeurs d'attributs.json reviennent.
func leave_world_attributes() -> void:
	if not world_attributes_active:
		return
	for key in global_attributes:
		values[key] = global_attributes[key]
	world_attributes_active = false
	attributes_awaited = false

# Attributs ramenés dans la plage du mode (changement de mode, saisie hors plage) ; vrai si l'un a changé.
func clamp_world_attributes(developer: bool) -> bool:
	var changed := false
	for key in ATTRIBUTE_KEYS:
		var value := clamp_attribute(key, float(values[key]), developer)
		if not is_equal_approx(value, float(values[key])):
			values[key] = value
			changed = true
	return changed

# Ce qui s'enregistre avec le monde : seulement les attributs qui ne sont pas au défaut (monde léger).
func world_attributes() -> Dictionary:
	var result := {}
	for key in ATTRIBUTE_KEYS:
		if not is_equal_approx(float(values[key]), default_of(key)):
			result[key] = values[key]
	return result

# Valeurs pour une partie : réglages généraux (souris…) et attributs, ramenés dans la plage du mode du monde ; REACH_KEYS : la distance de son mode de jeu.
func world_values(developer: bool, creative := false) -> Dictionary:
	var result := values.duplicate()
	for key in ATTRIBUTE_KEYS:
		result[key] = clamp_attribute(key, float(values[key]), developer)
	if not creative:
		for key in REACH_KEYS:
			result[key] = result[key + "_survival"]
	return result

static func number_text(value: float) -> String:
	return str(snappedf(value, 0.001)).replace(".", ",")

const UNLIMITED_FPS := 250.0

# Texte d'un champ remis en nombre : « ∞ » ou « sans limite » (images par seconde) = UNLIMITED_FPS.
static func field_number_text(key: String, text: String) -> String:
	var clean := text.strip_edges().replace(",", ".").trim_prefix("+")
	if key == "max_fps" and clean.to_lower() in ["∞", "sans limite", "illimité"]:
		return str(UNLIMITED_FPS)
	return clean

# Images par seconde au plus pour le moteur (0 : sans limite).
static func engine_max_fps(value: float) -> int:
	return 0 if value >= UNLIMITED_FPS else int(value)

# 0.0.7.21 : texte d'un champ ; « + » devant ce qui s'ajoute à un autre réglage (distance lointaine : « +16 »).
static func field_text(key: String, value: float) -> String:
	if key == "max_fps" and value >= UNLIMITED_FPS:
		return "∞"
	if SPECS.get(key, {}).get("plus", false):
		return "+" + (str(int(value)) if is_equal_approx(value, roundf(value)) else number_text(value))
	return number_text(value)

func apply_texts(texts: Dictionary) -> bool:
	last_error = ""
	var candidate := {}
	for key in SPECS:
		var text: String = field_number_text(key, str(texts.get(key, "")))
		var value: float = default_of(key)
		if not text.is_empty():
			if text.to_lower().contains("e") or not text.is_valid_float():
				last_error = "%s : saisissez un nombre." % SPECS[key].label
				return false
			value = text.to_float()
		if not is_finite(value) or value < SPECS[key].min or value > SPECS[key].max:
			last_error = "%s : valeur entre %s et %s %s." % [SPECS[key].label, number_text(SPECS[key].min), number_text(SPECS[key].max), SPECS[key].unit]
			return false
		# Pas fixé (ex. 0,01 pour la hauteur des yeux) : valeur arrondie à ce pas.
		candidate[key] = snappedf(value, SPECS[key].step) if SPECS[key].has("step") else value
	for key in CHOICES:
		# Choix absent : défaut ; choix inconnu : refusé.
		var choice: String = str(texts.get(key, choice_default(key)))
		if not CHOICES[key].options.has(choice):
			last_error = "%s : choix inconnu." % CHOICES[key].label
			return false
		candidate[key] = choice
	# Relus à l'instant : ce que le joueur n'a pas changé devient ce que disent ses fichiers.
	var before := values
	_catch_up_values()
	for key in candidate:
		if candidate[key] == before[key]:
			candidate[key] = values[key]
	# 0.0.7.21 : un préréglage choisi s'applique à ses réglages ; sinon, la qualité suit les réglages (Personnalisé dès
	# que l'un d'eux ne correspond plus).
	# 0.1.3.11 (#489) : « Personnalisé » choisi remet les siens.
	var chosen: String = str(texts.get("quality", "")) if texts.get("quality_chosen", false) else ""
	var back := chosen == "custom" and has_custom()
	var preset := back or PRESETS.has(chosen)
	if back:
		for key: String in QUALITY_KEYS:
			# Une valeur abîmée ne remplace rien : la vraie valeur du joueur reste, jamais celle des réglages légers.
			candidate[key] = custom_quality.get(key, _real.get(key, candidate[key]))
	elif preset:
		candidate.merge(preset_values(chosen), true)
	candidate.quality = matching_preset(candidate) if preset else _quality_of(candidate)
	if not _save(candidate, preset, {} if preset else null):
		return false
	values = candidate
	load_notice = "" if unread.is_empty() else WAITING
	return true

# 0.0.4.15 : enregistre les valeurs actuelles telles quelles (vitesses changées en jeu), menu par menu.
func save_values() -> bool:
	last_error = ""
	_catch_up_values()
	return _save(values)

# Chaque menu dans son fichier, écrit d'abord à côté (.tmp) puis remplacé d'un coup ; tous relus avant d'en écrire un seul. preset : une qualité choisie à l'instant.
# mine : ce que devient named ; null : comme avant.
func _save(from: Dictionary, preset := false, mine: Variant = null) -> bool:
	var kept := from if preset else _to_keep(from)
	var now := _quality_part(kept)
	# Une qualité du joueur, choisie ou notée à l'instant : ce n'est pas un réglage changé à la main.
	var custom: Dictionary = custom_quality if mine is Dictionary and mine.has("choisie") else _custom_after(kept)
	var next: Dictionary = named if mine == null else mine
	# Supprimée, puis un réglage changé à la main (ou un préréglage retrouvé) : c'est redevenu « Personnalisé ».
	if next.get("choisie") == "" and (custom == now or matching_preset(kept) != "custom"):
		next = {}
	var ready := {}
	for menu in FILES:
		# 0.0.8.101 : en partie, les attributs sont ceux du monde (enregistrés avec lui), pas dans attributs.json.
		if menu == "attributes" and world_attributes_active:
			continue
		var part := {}
		for key in kept:
			if menu_of(key) == menu:
				part[key] = kept[key]
		if unread.has(menu):
			# Rien de changé là : ce fichier reste comme il est. Une qualité choisie compte, même si c'est celle de départ.
			if not ((preset or mine != null) and menu == "video") and part.keys().all(func(key: String) -> bool: return part[key] == _start[key]):
				continue
			last_error = HELD
			return false
		if part.has("theme_mode"):
			part.merge(Look.stored(part.theme_mode), true)
		if menu == "attributes":
			for key in REACH_KEYS:
				if part[key] == default_of(key):
					part.erase(key)
				elif part[key] == OLD_REACH:
					part.get_or_add(REACH_CHOSEN, []).append(key)
		if menu == "video" and (_custom_new or custom != custom_quality):
			part[CUSTOM_KEY] = custom
		if menu == "video" and not next.is_empty():
			part[NAMED_KEY] = {"choisie": next.choisie, "reglages": next.reglages, "maintenant": now, "personnalisee": custom}
		ready[menu] = _with_unknown(file_path(menu), part, KNOWN_SETTINGS)
		if ready[menu].is_empty():
			return false
		if menu == "video" and not custom.is_empty() and not ready[menu].has(CUSTOM_KEY):
			ready[menu][CUSTOM_KEY] = custom
	for menu in ready:
		if not _write(file_path(menu), ready[menu]):
			return false
	if ready.has("video"):
		custom_quality = custom
		_custom_new = false
		_kept_quality = now
		named = next
	for key in _real.keys():
		if preset or from[key] != _lit[key]:
			_real.erase(key)
	return true

# « far_distance » : remplacé en 0.0.7.21.
const KNOWN_SETTINGS := [SPECS, CHOICES, ["far_distance", Look.KEY, NAMED_KEY, REACH_CHOSEN]]

func _write(path: String, data: Dictionary) -> bool:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path.get_base_dir())):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if not Files.can_replace(path):
		last_error = HELD
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		last_error = "Impossible d'enregistrer les paramètres."
		return false
	file.store_string(JSON.stringify(data, "	"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or not Files.replace(path + ".tmp", path):
		last_error = "Échec de l'enregistrement des paramètres."
		return false
	return true
