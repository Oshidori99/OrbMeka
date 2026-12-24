extends RefCounted
# 0.0.9.2 (#324 animaux : la base) : les espèces d'animaux et leurs familles.
#
# Trois sortes (règle de l'utilisateur) : célestes (très mignons, impossibles à attaquer), neutres (ripostent seulement),
# hostiles (attaquent). Chaque espèce vit en familles (parents et petits) sur un petit territoire.
#
# Les familles sont tirées de la graine, pour tout le monde d'un coup, sans rien lire du terrain que sa graine : même
# graine et même version d'apparition = mêmes familles, aux mêmes endroits. La « version d'apparition » d'une espèce
# (version, ci-dessous) est gardée dans monde.json à la première ouverture du monde : si la façon de placer une espèce
# change un jour, elle prend un nouveau numéro et les mondes existants gardent leurs familles (comme la génération du
# terrain). Une espèce ajoutée plus tard apparaît aussi dans les mondes déjà créés (choix de l'utilisateur, 12.12).
#
# Coût mesuré (PC, 5 graines) : voir tests/animaux_test.gd (« MESURE »). Rien n'est gardé par animal ici : seulement
# la liste des familles (une quarantaine par espèce) ; scripts/animals/animals.gd les fait vivre.
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")

const CELESTIAL := 0
const NEUTRAL := 1
const HOSTILE := 2
const KIND_NAMES := ["céleste", "neutre", "hostile"]

# États d'un animal (scripts/animals/animals.gd) et nom de l'animation jouée (assets/animals/<espèce>.glb).
const REST := 0
const WATCH := 1
const WALK := 2
const BOUND := 3
const EAT := 4
const SLEEP := 5
# 0.0.9.5 : mordre (le renard frappé), grimper (l'écureuil en fuite, accroché à un tronc).
const BITE := 6
const CLIMB := 7
# 0.0.9.8 (#60) : Brioche se frotte (il accepte le joueur), sursaute (un coup), feule (deux coups).
const RUB := 8
const STARTLE := 9
const HISS := 10
# 0.0.9.10 (#60, 2e partie ; #329) : caressé (clic droit, main vide : Brioche en a trois, tirées au hasard, « caresses »),
# il joue à la pelote (Brioche).
const CARESS := 11
const PLAY := 12
# 0.0.9.11 (#189) : le pic frappe le tronc (il creuse sa loge, ou cherche à manger) et vole d'un arbre à l'autre.
const PECK := 13
const FLY := 14
# 0.0.9.37 (#371) : les écureuils : toilette du museau, s'étirer, gratter la terre, prévenir les siens (la queue fouette).
const GROOM := 15
const STRETCH := 16
const DIG := 17
const FLAG := 18
const STATE_CLIPS := ["repos", "guet", "marche", "saut", "mange", "dort", "mord", "grimpe", "frotte", "sursaut", "feule", "caresse", "joue", "frappe", "vol", "toilette", "etire", "gratte", "alerte"]

# Nom de l'animation d'un état pour cette espèce (« clips » : ses noms à elle, ex. le renard trotte au lieu de bondir).
# 0.0.9.10 : une caresse de Brioche : sa variante (caresse_1 à caresse_3).
static func clip_of(info: Dictionary, state: int, variant: int = 0) -> String:
	var name: String = STATE_CLIPS[state]
	if state == CARESS and int(info.get("caresses", 0)) > 1:
		return "%s_%d" % [name, posmod(variant, int(info.caresses)) + 1]
	return str(info.get("clips", {}).get(name, name))

# 0.0.9.5 : quand dort-il ? « jour » : la nuit ; « nuit » : le jour (le renard) ; « toujours » : jamais.
static func sleeps_now(info: Dictionary, night: bool) -> bool:
	match str(info.get("active", "jour")):
		"nuit":
			return not night
		"toujours":
			return false
	return night

# Par espèce. Longueurs en mètres, vitesses en m/s, durées en secondes.
#   version      : version d'apparition actuelle (gardée par monde dans monde.json)
#   height       : hauteur d'un adulte, debout au repos ; young_size : taille d'un jeune (part de l'adulte)
#   habitat      : où vivent les familles (« feuillus » : forêts de feuillus et vergers ; sans forêt : dans l'herbe)
#   family_area  : une famille pour tant de m² d'habitat ; lowest et highest : bornes du nombre de familles par monde
#                  (monde de 96 × 96 zones ; un monde plus petit en a moins, à proportion)
#   group        : membres par famille (2 parents, le reste : des jeunes)
#   territory    : rayon du territoire ; spacing : écart entre deux familles
#   walk, run, flee : vitesses ; flee_at : distance où l'animal fuit le joueur (flee_crouched : joueur accroupi)
#   0.0.9.39 (#394) : beg_at : distance où il voit venir le joueur qui tient ce qu'il aime (sinon flee_at × 1,6)
#   step_up      : marche qu'il monte d'un bond ; drop : chute qu'il accepte ; slope : pente au plus (hauteur par mètre)
#   wade         : profondeur d'eau au plus
#   0.0.9.3 (#324 suite : caractère) : likes : ce qu'il aime (objets de l'inventaire) ; avec l'un d'eux en main, il peut
#   accepter qu'on s'approche, et le prendre (clic droit) ; trust : confiance de départ (0 à 1, avant la première
#   rencontre), shy : écart d'un animal à l'autre (certains plus farouches) ; portrait : son image (Créatif, carnet),
#   faite dans Blender (sources_blender/animaux/portraits.py).
#   0.0.9.5 (combat, #330 renard, #59 sphères, #150 écureuils) :
#   active       : « jour » (dort la nuit), « nuit » (dort le jour : le renard ; awake_by_day : part d'éveillés le jour,
#                  moins actifs), « toujours »
#   health       : vies (neutres et hostiles ; un céleste ne se frappe pas) ; immortal : à bout de forces il s'enfuit au
#                  terrier au lieu de mourir (le renard) ; returns : battu, il revient (un par jour de jeu)
#   attack       : « mord » (approche et morsures : bites, bite, bite_every, reach) ou « roule » (fonce sur le joueur et
#                  lui roule dessus ; past : mètres dont elle le dépasse ; run_up : élan voulu, en mètres) ; anger : durée de la colère (s) ; corner_bite : coincé tout près, il mord une fois
#   den          : terrier dessiné devant lequel il dort ; nest_spread : écart entre les dormeurs
#   climbs       : grimpe aux arbres en fuite (écureuil) ; drawn : « sphere » (dessinée par le code, en série, roule)
#   habitat      : « feuillus », « noisetiers » (écureuils, version d'apparition 2 : près des noisetiers des forêts et
#                  vergers), « lisieres » (bord des forêts : renard), « pres » (prairies et lisières : sphères)
#   0.0.9.11 (#189, animaux qui modifient le monde) : perches : vit accroché aux troncs des arbres de son territoire et
#   vole de l'un à l'autre (le pic ; drawn « pic » : dessiné en série, il frappe et bat des ailes par la carte
#   graphique) ; loge : creuse une loge dans le plus gros arbre de son territoire (LOGE_DAYS jours de jeu) ; nest : fait
#   un nid de feuilles et de brindilles dans un arbre (NEST_DAYS jours), ou s'installe dans une loge de pic finie toute
#   proche ; caches : cache des noisettes dans le sol (une cachette par jour de jeu), et dans le tronc s'il vit dans une
#   loge (animals.gd, « Travaux des animaux »).
#   0.0.9.34 (#380) : plays : joue avec la pelote agitée et la balle lancée (animals.gd, « La balle de fibres ») : reach :
#   distance (m) où il la voit ; shy : ce que sa curiosité ajoute à sa confiance ; share : part des fois où il en a envie ;
#   touch : la balle devant lui (m) ; time : durée d'un jeu (son animation « joue ») ; pushes, push : coups de patte au plus
#   et leur chance ; fetch : chance de la rapporter ; keep : où il la pose, devant le joueur (m) ; speed : course (m/s).
#   0.0.9.28 (#378, choix de l'utilisateur : 2 à 3 fois plus d'animaux, seulement dans les nouveaux mondes) :
#   denser_from  : à partir de cette version d'apparition, DENSER fois plus de familles (surface par famille ÷ DENSER,
#                  bornes par monde × DENSER, une forêt sur deux × DENSER pour les lisières, un lac sur lake_share ÷ DENSER)
#                  et l'écart entre deux familles ÷ DENSER_SPACING ; groupes inchangés (version légère). Voir density_info().
const SPECIES := {
	"ecureuil": {
		"name": "Écureuil", "young_name": "Jeune écureuil", "kind": CELESTIAL, "version": 3, "denser_from": 3,
		"likes": ["noisette", "noisette_decortiquee"], "trust": 0.15, "shy": 0.1,
		"portrait": "res://assets/ui/animaux/ecureuil.png",
		"height": 0.35, "young_size": [0.6, 0.72], "adult_size": [0.94, 1.06],
		"habitat": "noisetiers", "habitat_1": "feuillus", "family_area": 840.0, "lowest": 28, "highest": 52,
		"group": [3, 4], "territory": [8.0, 12.0], "spacing": 16.0,
		"walk": 0.5, "run": 2.5, "flee": 3.8, "flee_at": 5.0, "flee_crouched": 3.0, "calm_at": 12.0,
		"step_up": 0.32, "drop": 1.2, "slope": 0.8, "wade": 0.06,
		"model": "res://assets/animals/ecureuil.glb", "far_model": "res://assets/animals/ecureuil_loin.glb",
		"active": "jour", "climbs": true,
		# 0.0.9.10 (#60) : il se laisse caresser (clic droit, main vide, s'il nous accepte) ; une petite tape : il râle.
		"pet": true, "clips": {"sursaut": "rale"},
		# 0.0.9.11 (#189) : son nid, ses cachettes (sans changer le tirage des familles : même version d'apparition).
		"nest": true, "caches": true,
		# 0.0.9.37 (#371) : ses autres gestes, sa vie dans son trou (scripts/animals/squirrel_life.gd).
		"tricks": true,
		# 0.0.9.36 (#364) : la main va de son front à sa nuque (sa queue est juste derrière) ; où est sa gueule.
		"pet_turn": 48.0, "mouth": ["Tete", Vector3(0.0, 0.42, 0.25)],
		"back": [["Tete", Vector3(0.0, 0.557, 0.1), 0.215], ["Tete", Vector3(0.0, 0.557, -0.03), 0.225]],
		# 0.0.9.34 (#380) : il joue (pelote agitée, balle lancée) : il la tapote et la fait rouler, ne la rapporte pas (trop grosse).
		"plays": {"reach": 12.0, "shy": 0.65, "share": 0.85, "touch": 0.17, "time": 2.0, "pushes": 3, "push": 0.8, "fetch": 0.0, "keep": 0.8, "speed": 2.9},
	},
	# 0.0.9.11 (#189) : le pic, céleste (petit, rond, calotte rouge, grands yeux), environ 15 couples par monde dans les
	# forêts de feuillus et les vergers. Il vit accroché aux troncs, frappe l'écorce par rafales et vole d'arbre en arbre ;
	# chaque couple creuse sa loge dans le plus gros arbre de son territoire (trois jours de jeu) et y dort la nuit. Trop
	# haut pour une caresse ; une petite tape : il s'envole plus loin. Modèle : sources_blender/animaux/pic.py.
	"pic": {
		"name": "Pic", "young_name": "Jeune pic", "kind": CELESTIAL, "version": 2, "denser_from": 2,
		"likes": [], "trust": 0.3, "shy": 0.0,
		"portrait": "res://assets/ui/animaux/pic.png",
		"height": 0.23, "young_size": [0.85, 0.9], "adult_size": [0.95, 1.05],
		"habitat": "feuillus", "family_area": 2400.0, "lowest": 10, "highest": 18,
		"group": [2, 2], "territory": [10.0, 14.0], "spacing": 24.0,
		"walk": 0.3, "run": 3.2, "flee": 3.2, "flee_at": 1.6, "flee_crouched": 0.9, "calm_at": 4.0,
		"step_up": 0.0, "drop": 99.0, "slope": 1.2, "wade": 0.06,
		"bird_model": "res://assets/animals/pic.glb", "drawn": "pic", "perches": true, "free": true,
		"active": "jour", "hit_radius": 0.13, "loge": true,
	},
	# #330 : le renard, neutre (choix final de l'utilisateur, 12.12 ; son modèle du monde est un peu moins mignon que le
	# personnage) et farouche. Environ 8 familles de 3, au bord des forêts ; le jour il dort en boule devant son terrier
	# (quelques-uns restent éveillés, plus calmes) ; il aime les pommes. Frappé, il se défend (une ou deux morsures, puis
	# il s'éloigne) ; coincé tout près, il mord une fois ; il ne meurt jamais : à bout de forces, il s'enfuit au terrier.
	"renard": {
		"name": "Renard", "young_name": "Renardeau", "kind": NEUTRAL, "version": 2, "denser_from": 2,
		"likes": ["pomme"], "trust": 0.05, "shy": 0.08,
		"portrait": "res://assets/ui/animaux/renard.png",
		# 0.0.9.13 (demande de l'utilisateur : un peu trop petit) : 0,42 → 0,55 m (dessin seulement, même tirage).
		"height": 0.55, "young_size": [0.62, 0.74], "adult_size": [0.94, 1.06],
		"habitat": "lisieres", "family_area": 6500.0, "lowest": 6, "highest": 10,
		"group": [2, 4], "territory": [18.0, 26.0], "spacing": 70.0,
		# 0.0.9.6 (demande de l'utilisateur : il allait trop vite) : marche 0,9 → 0,7, trot 4,2 → 3,2, fuite 6 → 4,5 m/s.
		"walk": 0.7, "run": 3.2, "flee": 4.5, "flee_at": 9.0, "flee_crouched": 6.0, "calm_at": 20.0,
		"step_up": 0.45, "drop": 1.6, "slope": 0.9, "wade": 0.15,
		"model": "res://assets/animals/renard.glb", "far_model": "res://assets/animals/renard_loin.glb",
		"clips": {"saut": "trot", "mange": "renifle"},
		"active": "nuit", "awake_by_day": 0.25, "den": true, "nest_spread": 0.75,
		"health": 20, "immortal": true, "attack": "mord", "bites": [1, 2], "bite": 2, "bite_every": 1.3, "reach": 0.8,
		"anger": 16.0, "corner_bite": true,
		# 0.0.9.34 (#380) : il joue, jamais l'air fâché : l'avant baissé, la queue qui bat, un bond sur la balle ; très en confiance,
		# il la rapporte et la pose à un pas. mouth : sa gueule (modèle debout, m) et l'os qui la porte.
		"plays": {"reach": 18.0, "shy": 0.65, "share": 0.75, "touch": 0.42, "time": 2.4, "pushes": 2, "push": 0.45, "fetch": 0.6, "keep": 1.5, "speed": 3.4},
		"mouth": ["Tete", Vector3(0.0, 0.43, 0.32)],
		# 0.0.9.36 (#364, choix de l'utilisateur) : on essaie toujours de le caresser ; il ne reste qu'en très grande confiance
		# (pet_from). back : où passe la main (os, centre au repos, rayon ; de la tête à la croupe) ; pet_turn : de combien il
		# se tourne vers nous pendant la caresse (degrés ; 0 : de profil) ; caress_time : durée (s). Assis, son dos est derrière
		# lui (4e valeur de back : le côté touché).
		"pet": true, "pet_from": 0.7, "caress_time": 4.8, "pet_turn": 38.0,
		"back": [["Tete", Vector3(0.0, 0.6, 0.08), 0.225], ["Tete", Vector3(0.0, 0.58, -0.09), 0.2], ["Corps", Vector3(0.0, 0.28, -0.03), 0.15, Vector3(0.0, 0.5, -1.0)], ["Corps", Vector3(0.0, 0.2, -0.02), 0.165, Vector3(0.0, 0.2, -1.0)]],
	},
	# #59 : les sphères, neutres : environ 40 boules lumineuses de 50 cm qui roulent dans les prairies et aux lisières ;
	# frappées, elles foncent et nous roulent dessus ; détruites, elles s'éteignent en petites lueurs (rien à ramasser) ;
	# elles reviennent, une par jour de jeu. Elles aiment les noisettes (trait drôle).
	# 0.0.9.32 (#383, choix de l'utilisateur du 20.12) : 1,5 m de haut (3 fois plus ; les petites à proportion), dans tous
	# les mondes (dessin et taille seulement, comme le renard en 0.0.9.13 : même tirage). Plus nombreuses seulement dans les
	# nouveaux mondes : version d'apparition 2 (denser_from : 2,5 fois plus de familles, plus serrées). Pour un corps 3 fois
	# plus gros : marche et chute plus hautes, fuite un peu plus tôt, portée de « roule » comptée depuis son bord (reach :
	# 0,4 m au-delà de sa surface, comme avant à peu près), et on ne la traverse plus (animals.gd, keep_out).
	# 0.0.9.33 (demande de l'utilisateur, 22.12) : chocs plus forts (6 points au lieu de 2, selon la difficulté) mais environ
	# deux fois plus rares (toutes les 3,5 s au lieu de 1,8) : elle dépasse le joueur de 7 m (au lieu de 3) et revient avec
	# plus d'élan ; trop près au départ, elle roule d'abord en arrière.
	"sphere": {
		"name": "Sphère", "young_name": "Petite sphère", "kind": NEUTRAL, "version": 2, "denser_from": 2,
		"likes": ["noisette", "noisette_decortiquee"], "trust": 0.3, "shy": 0.15,
		"portrait": "res://assets/ui/animaux/sphere.png",
		"height": 1.5, "young_size": [0.55, 0.7], "adult_size": [0.9, 1.1],
		"habitat": "pres", "family_area": 0.0, "lowest": 26, "highest": 34,
		"group": [1, 2], "territory": [10.0, 16.0], "spacing": 24.0,
		"walk": 0.8, "run": 3.0, "flee": 3.5, "flee_at": 3.8, "flee_crouched": 2.8, "calm_at": 9.0,
		"step_up": 0.55, "drop": 1.5, "slope": 0.6, "wade": 0.1,
		"drawn": "sphere", "active": "toujours", "keep_out": true,
		# 0.0.9.59 (choix de l'utilisateur : trop faciles) : 40 vies au lieu de 20 (4 coups de gourdin), un peu plus rapide (7 → 8,5 m/s),
		# et « leads » : elle vise là où le joueur va (animals.gd _lead). Ses chocs : toujours 6 points, aussi rares.
		"health": 40, "returns": true, "attack": "roule", "bite": 6, "bite_every": 3.5, "reach": 0.4, "charge": 8.5, "leads": true, "past": 7.0, "run_up": 6.0,
		"anger": 14.0,
	},
	# 0.0.9.6 (#326, décisions de l'utilisateur du 12.12) : les premiers hostiles. Le rat démon : une vraie forme de rat,
	# mais lisse et tout violet (pas réaliste), deux petites cornes ; 1,5 fois la hauteur de l'herbe (brins de 24 à 56 cm,
	# environ 35 cm vus : 0,55 m) ; groupes de 4 à 7 dans les pinèdes et aux abords des grottes, actifs surtout la nuit (le
	# jour ils dorment en tas et ne se réveillent qu'à 3 m). Ils attaquent dès qu'ils voient le joueur (aggro : 8 m, 5 m
	# accroupi), le poursuivent jusqu'à chase m ; 3 au plus mordent en même temps (animals.gd, max_biters), 1 ou 2 dégâts
	# toutes les 1,5 s, portée très courte (il doit toucher le joueur) ; 15 vies ; battus, ils laissent leur viande.
	#   aggro, aggro_crouched, aggro_asleep : distance où il voit le joueur (debout, accroupi, en dormant) ; chase :
	#   distance où il abandonne ; bite : dégâts (nombre, ou [plus petit, plus grand]) ; hit_radius : boule visée ;
	#   meat : objet laissé à sa mort ; swims : vit dans l'eau (piranha) ; free : hors de la limite des animaux animés.
	"rat_demon": {
		"name": "Rat démon", "young_name": "Jeune rat démon", "kind": HOSTILE, "version": 2, "denser_from": 2,
		"likes": [], "trust": 0.0, "shy": 0.0,
		"portrait": "res://assets/ui/animaux/rat_demon.png",
		"height": 0.35, "young_size": [0.74, 0.86], "adult_size": [0.92, 1.08],
		"habitat": "pinedes", "family_area": 5200.0, "lowest": 16, "highest": 24,
		"group": [4, 7], "territory": [9.0, 14.0], "spacing": 40.0,
		# 0.0.9.46 (#397, signalé : trop rapides, trop sautillants, durs à viser) : 2 m/s en chasse (avant : 3,1), des bonds plus
		# lents (« gait » : la vitesse, en m/s, où le galop joue à son rythme normal ; ici environ 1,6 bond par seconde, avant :
		# 2,75), et il s'arrête « breather » s après une morsure ou un coup reçu : le moment pour frapper.
		"walk": 0.6, "run": 1.85, "gait": 3.2, "breather": 1.0, "flee": 2.4, "flee_at": 0.0, "flee_crouched": 0.0, "calm_at": 6.0, "night_roam": 3.5, "push": 0.15,
		"step_up": 0.4, "drop": 1.4, "slope": 0.9, "wade": 0.08,
		"model": "res://assets/animals/rat_demon.glb", "far_model": "res://assets/animals/rat_demon_loin.glb",
		"clips": {"saut": "course"},
		"active": "nuit", "awake_by_day": 0.12, "nest_spread": 0.55,
		# 0.0.9.7 (signalé : trop gros, trop rapides, poussent trop) : 35 cm (au lieu de 55), plus lents, recul de 15 cm.
		# Modèle (Blender) mis à 35 cm aux oreilles : museau à 0,5 m du centre, arrière-train à 0,35 m : il mord à 0,9 m du
		# joueur (museau contre lui) ; on le touche sur trois boules le long du corps (hit_along, m devant le centre).
		"health": 15, "returns": true, "attack": "mord", "bites": [999, 999], "bite": [1, 2], "bite_every": 1.5, "reach": 0.9,
		"anger": 20.0, "aggro": 8.0, "aggro_crouched": 5.0, "aggro_asleep": 3.0, "chase": 25.0, "hit_radius": 0.27, "hit_along": [0.29, 0.0, -0.19],
		"meat": "viande_rat_demon",
		# 0.0.9.59 (demande de l'utilisateur) : il n'approche pas d'un feu de camp allumé, et contourne les torches posées (animals.gd).
		"fears_fire": true,
	},
	# Le piranha : ressemble au vrai ; bancs de 8 à 12 dans un lac sur quatre environ (une dizaine de bancs par monde) ;
	# il mord le joueur qui nage dans son lac : 2 dégâts par seconde, 3 au plus en même temps ; 10 vies ; battu, son filet
	# remonte et flotte. Dessinés en série, nage faite par la carte graphique (animal_view.gd) : hors de la limite des 16.
	"piranha": {
		"name": "Piranha", "young_name": "Jeune piranha", "kind": HOSTILE, "version": 2, "denser_from": 2,
		"likes": [], "trust": 0.0, "shy": 0.0,
		"portrait": "res://assets/ui/animaux/piranha.png",
		"height": 0.13, "length": 0.32, "young_size": [0.72, 0.86], "adult_size": [0.92, 1.1],
		"habitat": "lacs", "family_area": 0.0, "lowest": 6, "highest": 14, "lake_share": 4,
		"group": [8, 12], "territory": [4.0, 6.0], "spacing": 0.0,
		"walk": 0.5, "run": 2.4, "flee": 2.6, "flee_at": 0.0, "flee_crouched": 0.0, "calm_at": 4.0,
		"step_up": 0.0, "drop": 0.0, "slope": 99.0, "wade": 99.0,
		"fish_model": "res://assets/animals/piranha.glb", "drawn": "fish", "swims": true, "free": true,
		"active": "toujours",
		"health": 10, "returns": true, "attack": "mord", "bites": [999, 999], "bite": 2, "bite_every": 1.0, "reach": 0.42,
		"anger": 12.0, "aggro": 9.0, "chase": 30.0, "hit_radius": 0.16,
		"meat": "filet_piranha",
	},
	# 0.0.9.8 (#60, décisions de l'utilisateur du 11 au 13.12) : Brioche, chat céleste, Dieu du jeu : un seul par monde
	# (« unique »), dans son coin à côté de la première touffe de Ronronnelle (SmoothTerrain.brioche_home ; avant la
	# génération 35 : pas de Brioche). Il ne mange que la Ronronnelle. C'est lui qui décide si on peut approcher : sa
	# confiance (la première impression compte double), l'humeur du jour (certains jours, généreux, il accepte même sans
	# rien ; d'autres jours, non), la Ronronnelle en main. Il accepte : il se frotte au joueur, ronronne, ferme les yeux ;
	# caressé (clic droit, main vide) : sa confiance monte un peu ; très haute : il suit le joueur. Un coup : il sursaute
	# et recule ; deux : il feule et fait peur ; jamais blessé ; rancune oubliée en moins d'une journée de jeu
	# (animals.gd). Modèle : sources_blender/animaux/nekoshi.py (0.0.9.35, #388 : refait en entier).
	#   unique : un seul par monde (Créatif : le poser le déplace) ; first_impression : poids de la première rencontre ;
	#   pet : se laisse caresser ; hidden : pièces du modèle pas dessinées (sa couronne ; 0.0.9.10 : et son bâton céleste) ;
	#   caresses : nombre de variantes de « caresse » (0.0.9.10) ; purrs : ronronne quand on le caresse.
	"brioche": {
		"name": "Nekoshi", "young_name": "Nekoshi", "kind": CELESTIAL, "version": 1,
		"likes": ["ronronnelle"], "trust": 0.2, "shy": 0.0,
		"portrait": "res://assets/ui/animaux/brioche.png",
		# 0.0.9.35 (#388) : haut des oreilles, debout (avant : 0,42, couché).
		"height": 0.46, "young_size": [1.0, 1.0], "adult_size": [1.0, 1.0],
		"habitat": "brioche", "family_area": 0.0, "lowest": 1, "highest": 1,
		"group": [1, 1], "territory": [9.0, 9.0], "spacing": 0.0,
		# 0.0.9.13 (demande de l'utilisateur : plus rapide quand il nous suit, pas pour fuir) : follow_speed ×2 en suivant.
		"walk": 0.25, "run": 1.6, "flee": 1.6, "flee_at": 3.0, "flee_crouched": 2.0, "calm_at": 10.0, "follow_speed": 2.0,
		# 0.0.9.39 (#394, choix de l'utilisateur) : il voit la Ronronnelle à 7 m (avant : 4,8 m, presque là où il fuit).
		"beg_at": 7.0,
		"step_up": 0.35, "drop": 1.2, "slope": 0.8, "wade": 0.08,
		"model": "res://assets/animals/brioche.glb", "far_model": "res://assets/animals/brioche_loin.glb",
		"clips": {"repos": "couche", "guet": "assis", "saut": "trot"},
		"active": "jour", "nest_spread": 0.0, "unique": true, "first_impression": 2.0, "pet": true,
		# 0.0.9.13 (demande de l'utilisateur) : sa couronne toujours sur la tête, en or (« gold » : pièces dorées, brillantes).
		# 0.0.9.19 (demande de l'utilisateur) : la couronne refaite, ronde, avec son coussin de velours rouge (« extra » : une pièce
		# de plus, pas comptée pour sa taille).
		"hidden": ["Baton"], "gold": ["Couronne"], "extra": ["Coussin"], "fur": ["Poils"], "hit_along": [0.12, -0.1], "caresses": 3, "purrs": true,
		# 0.0.9.34 (#380) : il court après la balle, joue avec, la pousse et recourt après, ou la rapporte à qui il aime bien.
		"plays": {"reach": 16.0, "shy": 0.5, "share": 1.0, "touch": 0.25, "time": 3.2, "pushes": 2, "push": 0.45, "fetch": 0.7, "keep": 0.75, "speed": 3.0},
		"mouth": ["Tete", Vector3(0.0, 0.265, 0.375)],
		# 0.0.9.36 (#364) : la main : de la nuque (derrière la couronne) au dos, puis à la croupe.
		"back": [["Tete", Vector3(0.0, 0.36, 0.03), 0.16], ["Poitrine", Vector3(0.0, 0.19, 0.03), 0.108], ["Corps", Vector3(0.0, 0.18, -0.08), 0.108], ["Corps", Vector3(0.0, 0.175, -0.15), 0.1]],
	},
}

# 0.0.9.6 : profondeur d'eau où vit un poisson (m) ; un banc dans un lac au moins de ce rayon et de cette profondeur.
const FISH_DEPTH := 0.7
const FISH_LAKE_RADIUS := 4.5
const FISH_LAKE_DEPTH := 1.0

# Dégâts d'une morsure (« bite » : un nombre, ou [plus petit, plus grand]).
static func bite_damage(info: Dictionary, rng: RandomNumberGenerator) -> int:
	var bite: Variant = info.get("bite", 1)
	if bite is Array:
		return rng.randi_range(int(bite[0]), int(bite[1]))
	return int(bite)

static func swims(info: Dictionary) -> bool:
	return bool(info.get("swims", false))

# Couleur d'une sphère (tirée de sa famille et de son rang) : des teintes douces autour de l'orbe de l'accueil
# (violet, turquoise, rose, bleu, ambre).
const SPHERE_HUES := [0.74, 0.49, 0.92, 0.6, 0.11]

static func sphere_color(seed_value: int, rank: int) -> Color:
	var roll := posmod(hash([seed_value, rank, "teinte"]), 1000) / 1000.0
	var hue: float = SPHERE_HUES[posmod(hash([seed_value, "famille de teinte"]), SPHERE_HUES.size())] + (roll - 0.5) * 0.08
	return Color.from_hsv(fposmod(hue, 1.0), 0.5, 1.0)

static func names() -> Array:
	return SPECIES.keys()

static func current_versions() -> Dictionary:
	var result := {}
	for species: String in SPECIES:
		result[species] = int(SPECIES[species].version)
	return result

# Versions d'apparition d'un monde, complétées : une espèce déjà notée garde son numéro pour toujours, une espèce
# absente (monde d'avant elle) prend la version actuelle. Tout ce qui n'est pas « espèce connue → entier ≥ 1 » est écarté.
static func complete(saved: Variant, current: Dictionary = current_versions()) -> Dictionary:
	var result := {}
	if saved is Dictionary:
		for key in saved:
			var value: Variant = saved[key]
			if key is String and current.has(key) and (value is int or value is float) and int(value) >= 1 and float(value) == float(int(value)):
				result[key] = int(value)
	for species: String in current:
		if not result.has(species):
			result[species] = int(current[species])
	return result

# Endroit où un animal peut se tenir, d'après la graine seule : dans le monde, pas dans l'eau (au plus « wade »), ni
# dans une grotte ouverte ou une crevasse, ni sous un rocher (à « rock_margin » près), sur une pente douce.
# Mesuré (PC) : environ 100 µs pour un endroit jamais lu (hauteur du sol, rochers de la zone), 5 µs ensuite.
static func spot_ok(terrain: SmoothTerrain, at: Vector2, info: Dictionary, rock_margin := 0.2) -> bool:
	var limit: float = terrain.half_zones * SmoothTerrain.ZONE_METERS - 8.0
	if absf(at.x) > limit or absf(at.y) > limit:
		return false
	var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))
	var ground: float = terrain.ground_height(column)
	if terrain.water_level_at(at) > ground + float(info.wade):
		return false
	if terrain.cave_open(column) or terrain.in_crevasse(at):
		return false
	# Pente : hauteur gagnée par mètre, d'après les deux colonnes voisines (50 cm).
	var rise := Vector2(terrain.ground_height(column + Vector2i(1, 0)) - ground, terrain.ground_height(column + Vector2i(0, 1)) - ground) / SmoothTerrain.STEP
	if rise.length() > float(info.slope):
		return false
	return not terrain._under_rock(at, rock_margin)

# Un territoire tient ici : son centre est praticable (le nid y tient, loin d'un rocher), et à 3 m autour le sol
# reste hors de l'eau et à peu près à la même hauteur, sur trois côtés au moins.
static func home_ok(terrain: SmoothTerrain, at: Vector2, info: Dictionary) -> bool:
	if not spot_ok(terrain, at, info, 0.7):
		return false
	var ground: float = terrain.ground_height(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP)))
	var free := 0
	for index in range(4):
		var around := at + Vector2.from_angle(TAU * index / 4.0 + 0.6) * 3.0
		var there: float = terrain.ground_height(Vector2i(roundi(around.x / SmoothTerrain.STEP), roundi(around.y / SmoothTerrain.STEP)))
		if absf(there - ground) <= float(info.slope) * 3.0 and terrain.water_level_at(around) <= there + float(info.wade):
			free += 1
	return free >= 3

# 0.0.9.28 (#378) : 2,5 fois plus de familles à partir de « denser_from » (entre les 2 à 3 fois voulus), écart ÷ 1,6.
const DENSER := 2.5
const DENSER_SPACING := 1.6

# Réglages d'une espèce pour sa version d'apparition : ceux de SPECIES, plus denses dès « denser_from ».
static func density_info(species: String, version: int) -> Dictionary:
	var info: Dictionary = SPECIES[species]
	if version < int(info.get("denser_from", 1 << 30)):
		return info
	var dense := info.duplicate()
	if float(info.family_area) > 0.0:
		dense.family_area = float(info.family_area) / DENSER
	dense.lowest = roundi(int(info.lowest) * DENSER)
	dense.highest = roundi(int(info.highest) * DENSER)
	dense.spacing = float(info.spacing) / DENSER_SPACING
	dense.edge_share = 0.5 * DENSER
	dense.lake_share = maxi(roundi(int(info.get("lake_share", 4)) / DENSER), 1)
	return dense

# Familles d'une espèce dans ce monde : [{"id", "species", "home" (Vector2), "radius", "seed", "count"}], dans un ordre
# fixe (id = rang). world_seed : la graine du monde ; version : la version d'apparition de l'espèce dans ce monde.
static func families(terrain: SmoothTerrain, world_seed: int, species: String, version: int) -> Array:
	if not SPECIES.has(species) or terrain == null or terrain.generation_options.is_empty():
		return []
	var info: Dictionary = density_info(species, version)
	# 0.1.1.3 (#289) : le monde de test : une famille de chaque espèce, à une place fixe.
	if terrain.has_method("test_family"):
		return [terrain.test_family(species, info)]
	var homes: Array = []
	# 0.0.9.5 : l'habitat d'une ancienne version d'apparition (« habitat_1 » : celui de la version 1) reste le sien.
	match str(info.get("habitat_%d" % version, info.habitat)):
		"feuillus":
			homes = _forest_homes(terrain, world_seed, species, version, info)
		"noisetiers":
			homes = _hazel_homes(terrain, world_seed, species, version, info)
		"lisieres":
			homes = _edge_homes(terrain, world_seed, species, version, info)
		"pinedes":
			homes = _pine_homes(terrain, world_seed, species, version, info)
		"lacs":
			return _lake_families(terrain, world_seed, species, version, info)
		"brioche":
			return _brioche_family(terrain, world_seed, species, version, info)
	if homes.is_empty():
		homes = _meadow_homes(terrain, world_seed, species, version, info)
	var result := []
	for home: Vector2 in homes:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "famille", species, version, result.size()])
		var group: Array = info.group
		var territory: Array = info.territory
		result.append({"id": result.size(), "species": species, "home": home, "radius": rng.randf_range(territory[0], territory[1]), "seed": int(rng.randi()), "count": rng.randi_range(int(group[0]), int(group[1]))})
	return result

# Part du monde par rapport au monde de 96 × 96 zones (les nombres par monde sont donnés pour lui).
static func _world_share(terrain: SmoothTerrain) -> float:
	return pow(float(terrain.half_zones) / 48.0, 2.0)

# Forêts de feuillus et vergers : le nombre de familles suit leur surface (une pour family_area m², entre lowest et
# highest pour tout le monde), réparti entre les forêts selon leur taille ; dans chaque forêt, des centres tirés au
# hasard, à l'écart les uns des autres.
# 0.0.9.6 : pines : les pinèdes seulement (rats démons) au lieu des feuillus.
static func _forest_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary, pines := false) -> Array:
	var woods: Array = terrain.forests().filter(func(forest: Dictionary) -> bool: return (int(forest.kind) == SmoothTerrain.FOREST_PINE) == pines)
	if woods.is_empty():
		return []
	var total := 0.0
	for forest: Dictionary in woods:
		total += PI * float(forest.radius) * float(forest.radius)
	var share := _world_share(terrain)
	var wanted := clampi(roundi(total / float(info.family_area)), maxi(roundi(int(info.lowest) * share), 1), maxi(roundi(int(info.highest) * share), 1))
	# Parts entières, puis les restes les plus grands (somme exacte, toujours la même).
	var quotas: Array = []
	var given := 0
	for forest: Dictionary in woods:
		var exact: float = wanted * PI * float(forest.radius) * float(forest.radius) / total
		quotas.append([floori(exact), exact - floorf(exact), int(forest.index)])
		given += floori(exact)
	var order: Array = range(woods.size())
	order.sort_custom(func(a: int, b: int) -> bool: return quotas[a][1] > quotas[b][1] if quotas[a][1] != quotas[b][1] else quotas[a][2] < quotas[b][2])
	for index: int in order:
		if given >= wanted:
			break
		quotas[index][0] += 1
		given += 1
	var homes: Array = []
	for index in range(woods.size()):
		var forest: Dictionary = woods[index]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "animaux", species, version, int(forest.index)])
		var placed := 0
		for attempt in range(int(quotas[index][0]) * 10):
			if placed >= int(quotas[index][0]):
				break
			var at: Vector2 = forest.center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(forest.radius) * 0.92
			if terrain.forest_depth(at, forest) < 0.06 or _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			homes.append(at)
			placed += 1
	return homes

# 0.0.9.5 (#150, version d'apparition 2 des écureuils) : près des noisetiers. Les noisetiers prévus par la graine dans
# les forêts de feuillus et les vergers (terrain.forest_spot : les mêmes que ceux du monde, sauf les rares écartés au
# dernier moment) ; autant de familles qu'avant (surface des forêts), chacune à 1,5 m d'un noisetier pris dans un ordre
# tiré de la graine, à l'écart des autres familles.
static func _hazel_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var woods: Array = terrain.forests().filter(func(forest: Dictionary) -> bool: return int(forest.kind) != SmoothTerrain.FOREST_PINE)
	if woods.is_empty():
		return []
	var total := 0.0
	var hazels: Array = []
	for forest: Dictionary in woods:
		total += PI * float(forest.radius) * float(forest.radius)
		var reach: float = float(forest.radius) * 1.25
		var center: Vector2 = forest.center
		for kx in range(ceili((center.x - reach) / SmoothTerrain.FOREST_STEP), ceili((center.x + reach) / SmoothTerrain.FOREST_STEP)):
			for kz in range(ceili((center.y - reach) / SmoothTerrain.FOREST_STEP), ceili((center.y + reach) / SmoothTerrain.FOREST_STEP)):
				var spot: Dictionary = terrain.forest_spot(kx, kz)
				if not spot.is_empty() and int(spot.espece) == 1 and int(spot.foret) == int(forest.index):
					hazels.append([hash([world_seed, "noisetier", species, version, kx, kz]), Vector2(spot.x, spot.z)])
	hazels.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else (a[1].x < b[1].x if a[1].x != b[1].x else a[1].y < b[1].y))
	var share := _world_share(terrain)
	var wanted := clampi(roundi(total / float(info.family_area)), maxi(roundi(int(info.lowest) * share), 1), maxi(roundi(int(info.highest) * share), 1))
	var homes: Array = []
	for hazel: Array in hazels:
		if homes.size() >= wanted:
			break
		# Une place de forêt sur deux environ ne porte pas d'arbre (pente, trop près d'un autre) : seulement les
		# noisetiers vraiment plantés (liste des arbres de leur zone, tirée de la graine).
		var where: Vector2 = hazel[1]
		var planted := false
		for tree: Dictionary in terrain.trees_seen(Vector2i(floori(where.x / SmoothTerrain.ZONE_METERS), floori(where.y / SmoothTerrain.ZONE_METERS))):
			planted = planted or (int(tree.espece) == 1 and Vector2(tree.x, tree.z).distance_squared_to(where) < 0.0001)
		if not planted:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(hazel[0])
		for attempt in range(3):
			var at: Vector2 = hazel[1] + Vector2.from_angle(rng.randf() * TAU) * 1.5
			if _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			homes.append(at)
			break
	return homes

# 0.0.9.5 (#330) : au bord des forêts (le renard) : un terrier sur la lisière de chaque forêt tirée (plus grande forêt :
# plus de chances), juste en dedans ou en dehors de l'orée, loin des autres terriers.
static func _edge_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var woods: Array = terrain.forests()
	if woods.is_empty():
		return []
	var share := _world_share(terrain)
	var wanted := clampi(roundi(woods.size() * float(info.get("edge_share", 0.5))), maxi(roundi(int(info.lowest) * share), 1), maxi(roundi(int(info.highest) * share), 1))
	var order: Array = []
	for forest: Dictionary in woods:
		order.append([hash([world_seed, "lisiere", species, version, int(forest.index)]), int(forest.index)])
	order.sort()
	var homes: Array = []
	for round_index in range(3):
		for entry: Array in order:
			if homes.size() >= wanted:
				return homes
			var forest: Dictionary = woods[entry[1]]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([entry[0], round_index])
			for attempt in range(8):
				var at: Vector2 = forest.center + Vector2.from_angle(rng.randf() * TAU) * float(forest.radius) * rng.randf_range(0.85, 1.1)
				var depth: float = terrain.forest_depth(at, forest)
				if depth < -0.12 or depth > 0.12 or _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
					continue
				homes.append(at)
				break
	return homes

# 0.0.9.6 (#326) : les rats démons : dans les pinèdes (autant de groupes que leur surface le permet, entre lowest et
# highest), dont environ un tiers déplacés aux abords des entrées de grottes (4 à 8 m de l'entrée, sur le sol), prises
# dans un ordre tiré de la graine. Sans grotte : tous dans les pinèdes ; sans pinède : dans l'herbe (families).
static func _pine_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var homes: Array = _forest_homes(terrain, world_seed, species, version, info, true)
	if homes.is_empty():
		return homes
	var entrances: Array = []
	for at: Vector2 in terrain.cave_entrances():
		entrances.append([hash([world_seed, "grotte", species, version, roundi(at.x * 10.0), roundi(at.y * 10.0)]), at])
	entrances.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else (a[1].x < b[1].x if a[1].x != b[1].x else a[1].y < b[1].y))
	var wanted := mini(roundi(homes.size() * 0.35), entrances.size())
	if wanted <= 0:
		return homes
	var kept: Array = homes.slice(0, homes.size() - wanted)
	var by_caves: Array = []
	for entry: Array in entrances:
		if by_caves.size() >= wanted:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = int(entry[0])
		for attempt in range(6):
			var at: Vector2 = entry[1] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 8.0)
			if _too_close(at, kept, float(info.spacing)) or _too_close(at, by_caves, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			by_caves.append(at)
			break
	# Pas assez de place près des grottes : des groupes de pinède restent.
	var result: Array = kept + by_caves
	if by_caves.size() < wanted:
		result.append_array(homes.slice(homes.size() - wanted, homes.size() - by_caves.size()))
	return result

# 0.0.9.6 (#326) : les piranhas : un banc dans un lac sur lake_share environ (assez grand et profond : FISH_LAKE_RADIUS,
# FISH_LAKE_DEPTH), les lacs pris dans un ordre tiré de la graine, entre lowest et highest bancs pour tout le monde ;
# territoire : le lac (son centre, son rayon et sa longueur). Familles avec « lake » (le lac, pour les tests et
# l'information).
static func _lake_families(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var lakes: Array = []
	for lake: Dictionary in terrain.all_lakes():
		if float(lake.radius) < FISH_LAKE_RADIUS or float(lake.get("depth", 0.0)) < FISH_LAKE_DEPTH:
			continue
		var center: Vector2 = (lake.start + lake.end) / 2.0
		var column := Vector2i(roundi(center.x / SmoothTerrain.STEP), roundi(center.y / SmoothTerrain.STEP))
		if terrain.water_level_at(center) - terrain.ground_height(column) < FISH_DEPTH + 0.3:
			continue
		lakes.append([hash([world_seed, "lac", species, version, SmoothTerrain.lake_id(lake)]), lake])
	lakes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else SmoothTerrain.lake_id(a[1]) < SmoothTerrain.lake_id(b[1]))
	var share := _world_share(terrain)
	var lowest := maxi(roundi(int(info.lowest) * share), 1)
	var highest := maxi(roundi(int(info.highest) * share), 1)
	var every := maxi(int(info.get("lake_share", 4)), 1)
	var chosen: Array = []
	for entry: Array in lakes:
		if chosen.size() < highest and posmod(int(entry[0]), every) == 0:
			chosen.append(entry[1])
	for entry: Array in lakes:
		if chosen.size() >= lowest:
			break
		if not chosen.has(entry[1]):
			chosen.append(entry[1])
	var result := []
	for lake: Dictionary in chosen:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "famille", species, version, result.size()])
		var group: Array = info.group
		var center: Vector2 = (lake.start + lake.end) / 2.0
		var radius: float = float(lake.radius) * 0.8 + lake.start.distance_to(lake.end) * 0.5
		result.append({"id": result.size(), "species": species, "home": center, "radius": radius, "seed": int(rng.randi()), "count": rng.randi_range(int(group[0]), int(group[1])), "lake": lake})
	return result

# 0.0.9.8 (#60) : Brioche : une famille d'un seul, dans son coin (à côté de la première touffe de Ronronnelle, qu'il
# garde : « tuft ») ; aucune sans Ronronnelle (avant la génération 35, plantes ou forêts de feuillus absentes).
static func _brioche_family(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var home: Vector2 = terrain.brioche_home()
	if not home.is_finite():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "famille", species, version, 0])
	var territory: Array = info.territory
	return [{"id": 0, "species": species, "home": home, "radius": float(territory[0]), "seed": int(rng.randi()), "count": 1, "tuft": terrain.ronronnelle_tufts()[0].center}]

# 0.0.9.6 : assez d'eau ici pour un poisson (d'après la graine).
static func fish_spot_ok(terrain: SmoothTerrain, at: Vector2) -> bool:
	var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))
	return terrain.water_level_at(at) - terrain.ground_height(column) >= FISH_DEPTH

# Monde sans forêt de feuillus (génération d'avant les forêts, ou forêts coupées dans les réglages) : dans l'herbe,
# une famille au plus par carré de 96 m, les carrés pris dans un ordre tiré de la graine. 0.0.9.5 : aussi l'habitat
# des sphères (« pres ») : jamais au cœur d'une forêt.
const MEADOW_CELL := 12

static func _meadow_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var wanted := maxi(roundi((int(info.lowest) + int(info.highest)) * 0.5 * _world_share(terrain)), 1)
	var open_only: bool = str(info.habitat) == "pres"
	var cells: Array = []
	for x in range(-terrain.half_zones, terrain.half_zones, MEADOW_CELL):
		for z in range(-terrain.half_zones, terrain.half_zones, MEADOW_CELL):
			cells.append([hash([world_seed, "pres", species, version, x, z]), x, z])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else (a[1] < b[1] if a[1] != b[1] else a[2] < b[2]))
	var homes: Array = []
	for cell: Array in cells:
		if homes.size() >= wanted:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "animaux", species, version, int(cell[1]), int(cell[2])])
		for attempt in range(6):
			var at := Vector2(int(cell[1]) + rng.randf() * MEADOW_CELL, int(cell[2]) + rng.randf() * MEADOW_CELL) * SmoothTerrain.ZONE_METERS
			if terrain.is_desert(at) or _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			if open_only and float(terrain.forest_at(at).get("depth", 0.0)) > 0.1:
				continue
			homes.append(at)
			break
	return homes

static func _too_close(at: Vector2, homes: Array, spacing: float) -> bool:
	for home: Vector2 in homes:
		if at.distance_squared_to(home) < spacing * spacing:
			return true
	return false

# Membres d'une famille à leur première apparition (tirés de la graine de la famille, jamais du moment où le joueur
# arrive) : [{"young", "size", "at" (Vector2), "heading"}] ; deux parents d'abord, puis les jeunes, près d'eux.
static func members(terrain: SmoothTerrain, family: Dictionary) -> Array:
	var info: Dictionary = SPECIES[family.species]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(family.seed), "membres"])
	var result := []
	var home: Vector2 = family.home
	var fish := swims(info)
	for index in range(int(family.count)):
		var young := index >= 2
		var sizes: Array = info.young_size if young else info.adult_size
		var at := home
		for attempt in range(8):
			# 0.0.9.6 : un poisson, en banc près du centre du lac, là où l'eau est assez profonde.
			var tried: Vector2 = home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (2.0 if fish else float(family.radius) * 0.6)
			if fish_spot_ok(terrain, tried) if fish else spot_ok(terrain, tried, info):
				at = tried
				break
		result.append({"young": young, "size": rng.randf_range(sizes[0], sizes[1]), "at": at, "heading": rng.randf() * TAU})
	return result
