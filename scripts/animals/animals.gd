extends Node3D
# 0.0.9.2 (#324 animaux : la base) : les animaux du monde. Espèces et familles : scripts/animals/animal_species.gd (tirées de la
# graine) ; dessin : scripts/animals/animal_view.gd ; ici, leur vie : niveaux de simulation, déplacement, sauvegarde.
#
# Monde vivant (#159) : trois niveaux, selon la distance du joueur au territoire de la famille (near_zones, far_extra) :
#   proche     0 à 12 zones (PC), 0 à 6 (Web) : chaque image ; les animaux marchent sur le sol réel ;
#   lointaine  jusqu'à +10 zones (PC), +4 (Web) : une famille après l'autre, chacune une fois par seconde, sans chemin
#              ni collision (personne ne les voit : ils changent de place d'un coup, sur leur territoire) ;
#   loin       rien ne tourne. Au retour, rattrapage du temps passé (réglage du monde « Rattraper le temps », Oui par
#              défaut) : la famille se retrouve là où sa vie l'a menée entretemps (_catch_up) ; sur Non, elle est
#              retrouvée telle qu'on l'a quittée. Le moment où chaque famille a été simulée pour la dernière fois est
#              enregistré avec elle : le rattrapage vaut aussi d'une partie à l'autre.
#
# Mises à jour étalées : un animal ne « réfléchit » (fuir ? sol toujours là ? que faire ensuite ?) que toutes les 0,2 à
# 0,4 s, 4 animaux au plus par image, un seul choix de chemin par image ; au loin il n'avance qu'une image sur 2 ou 4 ;
# une seule famille lointaine naît par passage (deux fois par seconde). Un animal immobile ne coûte qu'un décompte
# par image. Tout tient sur le fil principal : mesuré (tests/animaux_test.gd, lignes « MESURE »), la simulation
# lointaine prend quelques microsecondes par seconde ; l'envoyer aux fils de calcul du terrain (terrain_workers.gd)
# coûterait plus qu'elle (verrou, copie) et retarderait le sol sous les pieds du joueur.
#
# Sol réel : près du joueur (là où le terrain a ses collisions), un rayon vers le bas trouve l'appui sous l'animal
# (terrain sculpté, rocher bas, caillou, bloc) et les troncs lui barrent le passage ; plus loin, le haut du terrain
# calculé (creusé ou posé compris). Rien ne reste en l'air : le sol creusé sous un animal le fait tomber dessus ; de la
# terre posée sur lui le fait remonter dessus. Il évite l'eau (wade), les pentes raides (slope), les marches trop hautes
# (step_up), les chutes (drop), les grottes ouvertes, les crevasses et les rochers.
#
# Sauvegarde : animaux.bin dans le dossier du monde (compressé, format numéroté), seulement les familles déjà
# simulées : pour chacune son numéro, le moment de sa dernière simulation et, par membre, 6 octets (place au
# centimètre par rapport au centre du territoire, cap, taille). Les autres familles se retrouvent par la graine.
#
# 0.0.9.3 (#324 suite) :
# - Caractère : chaque animal a sa confiance (0 à 1, lente ; la première rencontre compte beaucoup : approché
#   calmement, accroupi ou avec ce qu'il aime en main, elle monte ; en courant sur lui, elle baisse), son humeur (elle
#   change au fil du jour, tirée de sa graine : rien à enregistrer) et ce que son espèce aime (Species, likes). Avec tout
#   cela, et ce que le joueur tient en main, il décide s'il le laisse approcher (accepts) : au lieu de fuir, il reste,
#   le regarde, et s'il voit ce qu'il aime, il vient tout près et attend. Clic droit avec ce qu'il aime : il le prend et
#   le mange (feed), sa confiance monte. Pas de petits cœurs : seulement sa façon de faire.
# - Niveaux et apparition réglables (Paramètres → Vidéo : set_ranges) ; une famille jamais vue n'apparaît qu'entre
#   spawn_from et spawn_to zones du joueur (jamais sous son nez), sauf à l'ouverture et après un saut (orbe) : personne
#   ne la voit alors apparaître.
# - Créatif : poser un animal (place_animal, familles « posées », enregistrées à part) et en retirer (remove_animal).
# - Rencontres (meetings, joueur.json « animaux ») : par espèce, le jour de la première, les animaux vus, approchés,
#   nourris ; touchés et caressés : prêts pour plus tard.
# - Sauvegarde, format 2 : par membre, 2 octets de plus (confiance ; rencontré, vu). Le format 1 se relit encore.
#
# 0.0.9.5 (combat et animaux neutres) :
# - Combat (strike) : un céleste ne se frappe pas (rien ne se passe) ; un neutre perd des vies, se fâche (anger) et
#   riposte (attack : « roule », la sphère fonce et nous roule dessus, signal attacked ; « mord » : prêt pour les
#   hostiles de la 0.0.9.6) ; en Créatif la riposte ne fait rien (world_survival.gd hurt). Ses vies remontent petit à petit
#   (REGEN_EVERY), aussi au loin. À 0 : mort douce (il se couche, s'éteint : DEFEAT_TIME, signal defeated), sa famille
#   le retrouve un jour de jeu plus tard, un par jour (posés en Créatif : non).
# - Renard (#330) : céleste farouche, actif la nuit (active « nuit ») : le jour il dort en boule devant son terrier
#   (dessiné, animal_view.gd ; le terrain ne change pas), sauf quelques éveillés, plus calmes.
# - Célestes rassurés (demande de l'utilisateur) : un céleste nourri par le joueur rassure ceux qui le voient à moins de
#   REASSURE_REACH : effet entier pour sa famille, moitié pour sa propre espèce, quart pour les autres célestes ; un des
#   leurs tranquille près du joueur aide aussi (COMPANY_WEIGHT).
# - Écureuils (#150) : en fuite, ils grimpent au tronc le plus proche, attendent là-haut, puis redescendent ; l'arbre
#   abattu ou tombé : ils sautent.
# - Sauvegarde, format 3 : par famille, battus en attente de retour et jour du dernier retour ; par membre, ses vies.
#   Reconnu au bit 0x80 du nombre de membres. Les formats 1 et 2 se relisent encore.
#
# 0.0.9.6 (#326, premiers hostiles) :
# - Rats démons : ils voient le joueur (aggro, moins loin accroupi, 3 m en dormant) et toute la famille se fâche (_rouse,
#   signal roused) ; ils le poursuivent (chase) et mordent ; en Créatif ils l'ignorent tant qu'on ne les frappe pas.
# - Mordeurs : max_biters (3) au plus en même temps, toutes espèces comprises (_biters) ; les autres tournent autour, à un
#   pas, et prennent la première place libre. Prêt pour la difficulté (#333 : 2 / 3 / 4).
# - Piranhas (swims) : en banc dans leur lac, en trois dimensions (_fish_step) ; ils mordent le joueur qui nage dans
#   leur lac. Pas de chemin ni de sol : l'eau assez profonde (Species.FISH_DEPTH) suffit. La profondeur n'est pas
#   enregistrée (rien ne change dans le format 3) : à mi-eau à la réouverture.
# - Coup reçu (demande de l'utilisateur) : un éclat (flash, KNOCK_FLASH s, dessiné par animal_view.gd) et un recul
#   (petit bond en arrière, KNOCK_DISTANCE m, sans passer à travers ce qui l'entoure), pour toutes les espèces.
# - Viande : battu, il laisse « meat » (world.gd, à la fin de la mort douce ; le filet du piranha flotte).
const Species = preload("res://scripts/animals/animal_species.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const AnimalView = preload("res://scripts/animals/animal_view.gd")
const Trees = preload("res://scripts/nature/trees.gd")

const NEAR := 0
const FAR := 1
const AWAY := 2
const LEVEL_NAMES := ["proche", "lointaine", "loin"]
const NEAR_ZONES := 12
const NEAR_ZONES_WEB := 6
const FAR_EXTRA := 10
const FAR_EXTRA_WEB := 4
const ZONE := 8.0
# Niveaux revus deux fois par seconde ; une famille ne change de niveau qu'au-delà de LEVEL_MARGIN mètres de plus.
const LEVEL_EVERY := 0.5
const LEVEL_MARGIN := 8.0
const FAR_EVERY := 1.0
# Naissances étalées : familles de la simulation lointaine tirées de la graine par passage (les proches : tout de suite).
const BIRTHS_PER_PASS := 1
# Rattrapage du temps : en dessous de cette absence (secondes), rien à rattraper.
const CATCH_UP_FROM := 1.0
const THINKS_PER_FRAME := 4
const PICKS_PER_FRAME := 1
const THINK_NEAR := 0.2
const THINK_FAR := 0.4
# Distance au joueur : au-delà, un animal avance une image sur 2, puis une sur 4.
const STRIDE_2 := 30.0
const STRIDE_4 := 60.0
# Rayons (sol réel, troncs) : seulement à cette distance du joueur (le terrain n'a de collisions qu'autour de lui).
const RAY_REACH := 22.0
const RAY_UP := 0.5
const RAY_DOWN := 1.6
const GRAVITY := 9.8
const TURN := 12.0
const PATH_STEP := 0.75
# Grand bond pour se dégager (trou creusé sous lui, butte, enclos) : portée, hauteur franchie, vitesse.
const LEAP_REACH := 2.6
const LEAP_HEIGHT := 2.3
const LEAP_DROP := 3.0
const LEAP_SPEED := 4.0
# Directions essayées (radians, par rapport au but) : d'abord droit vers lui, puis de plus en plus de côté, enfin à l'opposé.
const LEAP_SIDES := [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]
# Sans issue depuis longtemps et hors de la vue (plus loin que la distance de dessin, ou que ceci sans dessin) : replacé
# sur son territoire, comme le fait la simulation lointaine.
const UNSTICK_DISTANCE := 75.0
# Le haut du terrain se cherche depuis cette hauteur au-dessus du sol de la graine (matière posée par le joueur).
const TOP_ABOVE := 6.0
const FILE := "animaux.bin"
const FORMAT := 3
# 0.0.9.5 : combat. Les vies remontent d'une toutes les REGEN_EVERY s, REGEN_AFTER s après le dernier coup ; un coup fait
# perdre HIT_TRUST de confiance ; mort douce en DEFEAT_TIME s.
const REGEN_EVERY := 20.0
const REGEN_AFTER := 8.0
const HIT_TRUST := 0.12
const DEFEAT_TIME := 1.6
# 0.0.9.6 : coup reçu : éclat (s), recul (m, durée du petit bond en s) ; mordeurs en même temps (#333 : réglable).
const KNOCK_FLASH := 0.32
const KNOCK_DISTANCE := 0.9
const KNOCK_TIME := 0.2
const MAX_BITERS := 3
# Piranhas : écart au fond et à la surface (m).
const FISH_FLOOR := 0.2
const FISH_TOP := 0.18
# Fâché : il oublie le joueur au-delà de ANGER_REACH m.
const ANGER_REACH := 30.0
# Célestes rassurés : portée, confiance gagnée (effet entier), temps où ils ont moins peur, poids dans trust_score ;
# un des leurs tranquille à moins de COMPANY_DISTANCE du joueur.
const REASSURE_REACH := 12.0
const REASSURE_TRUST := 0.05
const REASSURE_TIME := 90.0
const CALM_WEIGHT := 0.2
const COMPANY_WEIGHT := 0.12
const COMPANY_DISTANCE := 3.0
# Grimper (écureuils) : rayon où chercher un tronc, vitesse, hauteur (m, au plus la moitié de l'arbre), attente là-haut.
const CLIMB_SEARCH := 5.0
const CLIMB_SPEED := 1.4
const CLIMB_HEIGHT := Vector2(1.6, 3.2)
const CLIMB_WAIT := Vector2(5.0, 10.0)
# 0.0.9.19 (#351) : un tour de lui-même sur un tronc (sans danger) : part des choix, durée là-haut.
const CLIMB_CALM_SHARE := 0.12
const CLIMB_WAIT_CALM := Vector2(8.0, 20.0)
# 0.0.9.19 (#351) : à moins de CLIMB_REACH de l'écorce, il bondit contre le tronc et grimpe.
const CLIMB_REACH := 0.9
# 0.0.9.3 : caractère. Il accepte le joueur au-delà de ACCEPT (confiance + humeur + ce qu'il voit) ; ce qui fait monter ou
# baisser la confiance ; distance où il remarque le joueur (première rencontre) ou le voit (« vu ») ; approché : à moins
# de APPROACH_DISTANCE, compté une fois par APPROACH_EVERY secondes de vie au plus.
const ACCEPT := 0.6
const MOOD_WEIGHT := 0.15
const FOOD_WEIGHT := 0.35
const QUIET_WEIGHT := 0.1
const RUSH_WEIGHT := 0.15
const RUSH_SPEED := 6.0
const FEED_TRUST := 0.08
const FIRST_FEED_TRUST := 0.15
const GOOD_IMPRESSION := 0.15
const BAD_IMPRESSION := 0.1
const SCARE_TRUST := 0.02
const SEE_DISTANCE := 20.0
const APPROACH_DISTANCE := 2.0
const APPROACH_EVERY := 120.0
# Il vient attendre à cette distance devant le joueur qui tient ce qu'il aime ; il le voit venir de flee_at × BEG_REACH
# (0.0.9.39, #394 : ou de « beg_at » de son espèce : Nekoshi, 7 m).
const BEG_DISTANCE := 0.6
const BEG_REACH := 1.6
# Créatif : animaux posés (une famille d'un seul, territoire de PLACED_RADIUS m), PLACED_MAX au plus par monde.
const PLACED_RADIUS := 6.0
const PLACED_MAX := 200
# Distance d'apparition (zones) et saut du joueur (m d'une image à l'autre) au-delà duquel tout peut apparaître.
const SPAWN_FROM := 3
const SPAWN_TO := 20
const SPAWN_TO_WEB := 10
const JUMP := 32.0
# Plus vite que ça (m/s) : le joueur a été déplacé d'un coup, il ne court pas.
const TELEPORT_SPEED := 40.0
# 0.0.9.8 (#60) : Brioche. Coups : rancune d'un sursaut, d'un feulement, au plus ; toute la rancune oubliée en
# GRUDGE_FORGET s (moins d'une journée de jeu de 24 min) ; coups oubliés après HITS_FORGET s (deux coups plus espacés :
# deux sursauts). Sursaut (s) ; feulement (s), prolongé tant que le joueur reste à moins de HISS_REACH m, un grognement
# toutes les GROWL_EVERY s. Humeur du jour (poids : un jour généreux, il accepte même sans rien). Caresse : confiance
# gagnée (une fois par PET_EVERY s au plus) ; il se frotte RUB_TIME s, à RUB_DISTANCE m du joueur, de lui-même toutes
# les RUB_EVERY s environ. Très grande confiance : il suit le joueur (à FOLLOW_KEEP m), sans s'éloigner de plus de
# FOLLOW_REACH m de son coin.
const GRUDGE_STARTLE := 0.15
const GRUDGE_HISS := 0.35
const GRUDGE_MAX := 0.6
const GRUDGE_FORGET := 900.0
const HITS_FORGET := 300.0
const STARTLE_TIME := 0.8
const HISS_TIME := 6.0
const HISS_REACH := 3.0
const GROWL_EVERY := 2.2
const DAY_MOOD_WEIGHT := 0.3
const PET_TRUST := 0.03
const PET_EVERY := 60.0
const RUB_TIME := 2.5
const RUB_DISTANCE := 0.45
const RUB_EVERY := Vector2(12.0, 25.0)
const FOLLOW_TRUST := 0.85
const FOLLOW_REACH := 40.0
const FOLLOW_KEEP := 1.6

# Animal.tick : rien à faire pour lui à cette image.
const NOTHING := -1.0

class Animal:
	var rank := 0
	var young := false
	var size := 1.0
	var position := Vector3.ZERO
	# Cap (radians) : 0 vers +Z, π/2 vers +X.
	var heading := 0.0
	var state := 0
	var time_left := 0.0
	var think := 0.0
	var target := Vector2.ZERO
	var speed := 0.0
	# État pris à l'arrivée, et sa durée.
	var then := 0
	var then_time := 0.0
	var fleeing := false
	var fall := 0.0
	var airborne := false
	var close := false
	# Pris dans un tronc (arrivé là de loin, sans collisions) : les troncs ne l'arrêtent plus tant qu'il n'en est pas sorti.
	var inside := false
	var distance := 1000.0
	var stride := 1
	var wait := 0.0
	# Arrêté par un obstacle : un pas de côté avant de réessayer. tries : essais pour rejoindre le nid cette nuit.
	var detour := false
	# 0.0.9.58 : fâché, un tronc l'a arrêté : il le contourne (around : son côté, 1 ou -1, gardé ; skirting : en train).
	var around := 0.0
	var skirting := false
	var rounds := 0
	var tries := 0
	# Déplacements voulus restés sans chemin (au troisième : un grand bond pour se dégager) ; startled : il vient de
	# tomber de haut, il cherche à repartir tout de suite.
	var hemmed := 0
	var startled := false
	var fell_from := 0.0
	# Grand bond en cours : départ, arrivée, avancement (0 à 1), durée.
	var leaping := false
	var leap_from := Vector3.ZERO
	var leap_to := Vector3.ZERO
	var leap_at := 0.0
	var leap_time := 0.5
	# Dessin (animal_view.gd) : modèle animé attribué (-1 : en série ou pas dessiné), avance du bond.
	var slot := -1
	var hop := 0.0
	# 0.0.9.3 : caractère (confiance 0 à 1 ; déjà rencontré ; déjà vu par le joueur ; il accepte le joueur en ce moment ;
	# dernière fois qu'il s'est laissé approcher, en secondes de vie).
	var trust := 0.0
	var met := false
	var seen := false
	var accepted := false
	var approached_at := -1000.0
	# Déjà nourri une fois par le joueur (la première fois compte plus).
	var fed := false
	# 0.0.9.4 : ce qu'il aime, posé par terre, vers lequel il va (INF : rien) ; son objet.
	var food := Vector3.INF
	var food_item := ""
	# 0.0.9.5 : vies (-1 : l'espèce n'en a pas), dernier coup (temps de vie), colère (s), attente avant la riposte
	# suivante, une riposte en cours (sphère lancée : elle touche une fois), mort douce en cours (s), éclat d'un coup reçu.
	var health := -1.0
	var hurt_at := -1000.0
	var angry := 0.0
	var bite_wait := 0.0
	# 0.0.9.46 (#397) : jusqu'à quand (clock) il souffle, sans avancer ni mordre (« breather » : rat démon).
	var rests_until := -1.0
	var charging := false
	var hit_ready := false
	# 0.0.9.33 : une sphère trop près du joueur a reculé pour prendre son élan (une fois par charge).
	var backing := false
	# Morsures qu'il donnera encore avant de s'éloigner (le renard : une ou deux).
	var bites_left := 0
	var dying := 0.0
	var flash := 0.0
	# Rassuré (célestes) : temps restant et force (0 à 1).
	var calm_left := 0.0
	var calm_power := 0.0
	# Sphère : son tour sur elle-même (elle roule).
	var spin := Basis.IDENTITY
	# Grimper : l'arbre, le centre du tronc (x, z), sa hauteur au pied, la hauteur visée, la phase (1 : monte, 0 : attend,
	# -1 : descend), le temps d'attente là-haut.
	var tree: Node3D
	var trunk := Vector2.ZERO
	var climb_base := 0.0
	var climb_top := 0.0
	var climb_phase := 0
	var climb_wait := 0.0
	# 0.0.9.37 (#371, squirrel_life.gd) : l'écureuil et son trou : où il en est (0 : rien), pourquoi il y va, le trou (animals.gd,
	# squirrel_home), avancement, attente, côté du tronc, taille ; se cache-t-il ; la tête en bas (0 à 1) ; sa noisette, dans
	# la gueule ou non ; la poursuite : bonds qui restent, avec qui, est-ce lui qui poursuit.
	var den := 0
	var den_why := ""
	var den_home: Dictionary = {}
	var den_t := 0.0
	var den_wait := 0.0
	var den_angle := 0.0
	var den_from := Vector3.ZERO
	var den_size := 1.0
	var den_hide := false
	var flip := 0.0
	var nut := 0
	var carry := false
	var chase_left := 0
	var chase_rank := -1
	var chaser := false
	# 0.0.9.6 : hauteur de l'arc d'un bond (-1 : celle du grand bond) ; piranha : but en trois dimensions, tangage.
	var leap_lift := -1.0
	var target3 := Vector3.ZERO
	var pitch := 0.0
	# 0.0.9.8 (#60, Brioche) : rancune (retirée de son envie d'accepter, oubliée petit à petit ; pas enregistrée : une
	# partie rouverte, tout est pardonné), coups reçus depuis peu et le dernier, attente avant le grognement suivant,
	# dernière caresse comptée, prochain moment où il viendra se frotter de lui-même.
	# 0.0.9.36 (#364) : called : jusqu'à cette heure (« clock »), un geste du joueur le garde (animal_gesture.gd) : il vient à
	# sa main ou s'y laisse faire, il ne décide rien d'autre ; appear : il vient d'être posé (Créatif) : il grandit (s).
	var called := 0.0
	var appear := 0.0
	var grudge := 0.0
	var hits := 0
	var hit_at := -1000.0
	var growl_wait := 0.0
	var petted_at := -1000.0
	var rub_at := 0.0
	# 0.0.9.10 (#60, 2e partie) : variante de la caresse jouée (Brioche en a trois) ; Brioche parti en Brioche céleste
	# (secondes : il n'est ni dessiné, ni simulé ; pas enregistré) ; dernier jeu à la pelote compté.
	var variant := 0
	var away := 0.0
	var played_at := -1000.0
	# 0.0.9.34 (#380) : la balle de fibres : ce qu'il en fait (TOY_CHASE, TOY_HOLD, TOY_BRING ; 0 : rien), coups de patte qu'il
	# lui donnera encore, essais de chemin manqués.
	var toy := 0
	var toy_left := 0
	var toy_tries := 0
	# 0.0.9.23 (#381) : il mange ce qu'on lui a donné jusqu'à cette heure (horloge « clock ») : pas de 2e bouchée avant.
	var fed_until := -1000.0
	# 0.0.9.11 (#189) : le pic : l'arbre où il est accroché (son id ; vide : nulle part, au sol), son vol (départ, arrivée,
	# avancement de 0 à 1, durée, direction à l'arrivée : face au tronc).
	var perch_id := ""
	var fly_from := Vector3.ZERO
	var fly_to := Vector3.ZERO
	var fly_t := 0.0
	var fly_time := 1.0
	var fly_heading := 0.0
	# 0.0.9.19 (#354) : sa fiche : ce que le joueur a fait avec lui (« caresses », « coups », « jeux » : nombres ; « repas » :
	# objet → nombre ; « confiance » : cause → ce qu'elle a changé). Vide tant que rien ne s'est passé (rien à enregistrer).
	var notes: Dictionary = {}

	# 0.0.9.51 (optimisation) : le temps qui passe pour lui (l'appel à chaque image ; turn : à qui le tour, most : ses vies
	# pleines). Écrit ici, dans l'objet : Godot y lit et écrit ses champs plusieurs fois plus vite que de l'extérieur. Rend le
	# temps à vivre s'il a autre chose à faire que laisser passer le temps (penser, avancer, tomber, guérir… : _step), ou
	# toujours (always : pics et piranhas) ; NOTHING : il est posé (le cas de presque tous).
	func tick(delta: float, turn: int, most: float, always: bool) -> float:
		# Au loin : une image sur 2 ou 4, chacun à son tour, avec le temps passé depuis.
		if stride > 1:
			wait += delta
			if (turn + rank) % stride != 0:
				return NOTHING
			delta = wait
			wait = 0.0
		# 0.0.9.10 (#60) : Brioche est parti en Brioche céleste : il ne bouge pas d'ici le temps de l'éclair.
		if away > 0.0:
			away = maxf(away - delta, 0.0)
			return NOTHING
		time_left -= delta
		think -= delta
		if flash > 0.0:
			flash = maxf(flash - delta, 0.0)
		if appear > 0.0:
			appear = maxf(appear - delta, 0.0)
		if dying > 0.0:
			return delta
		if bite_wait > 0.0:
			bite_wait = maxf(bite_wait - delta, 0.0)
		if calm_left > 0.0:
			calm_left = maxf(calm_left - delta, 0.0)
		if growl_wait > 0.0:
			growl_wait = maxf(growl_wait - delta, 0.0)
		if angry > 0.0:
			angry = maxf(angry - delta, 0.0)
		if always or think <= 0.0 or state == Species.WALK or state == Species.BOUND or state == Species.CLIMB or airborne or flip > 0.0 or grudge > 0.0 or (health >= 0.0 and health < most):
			return delta
		return NOTHING

class Family:
	var id := 0
	var species := ""
	# 0.0.9.51 (optimisation) : ce qui est lu à chaque image, sorti une fois de sa fiche (espèce) : nage, vit sur les troncs,
	# vies pleines.
	var info: Dictionary = {}:
		set(value):
			info = value
			swims = Species.swims(value)
			perches = bool(value.get("perches", false))
			most_health = float(value.get("health", 0.0))
	var swims := false
	var perches := false
	var most_health := 0.0
	# 0.0.9.51 (optimisation) : sa naissance préparée d'avance (_prepare_part) : zones d'arbres déjà lues, membres tirés.
	var prepared := false
	var zones_read := 0
	var ready: Array = []
	var home := Vector2.ZERO
	var radius := 10.0
	var seed := 0
	var count := 0
	var source: Dictionary = {}
	var members: Array[Animal] = []
	var level := 2
	var born := false
	var touched := false
	var far_time := 0.0
	var left_at := -1.0
	# Enregistrement relu (famille pas encore née dans cette partie) : gardé tel quel à la sauvegarde suivante.
	var saved := PackedByteArray()
	# 0.0.9.3 : posée en Créatif (pas tirée de la graine).
	var placed := false
	# 0.0.9.5 : membres battus qui reviendront (un par jour de jeu) ; jour du dernier retour.
	var beaten := 0
	var return_day := -1
	# 0.0.9.11 (#189) : arbres de son territoire (relus de temps en temps : arbres coupés) ; travaux : l'arbre de la loge
	# (pic) ou du nid (écureuil), depuis quand (minutes de jeu ; < 0 : pas commencé), cachettes déjà prises (rang → vrai).
	var trees: Array = []
	var trees_at := -1000.0
	var work_tree := ""
	var work_from := -1.0e9
	var caches_taken: Dictionary = {}
	# 0.0.9.45 (#395) : posé avec un œuf : la famille voisine dont il partage le nid ou la loge (home_owner), relue comme les arbres.
	var host: Family = null
	var host_at := -1000.0
	# 0.0.9.37 (#371) : quand l'un d'eux a prévenu les autres pour la dernière fois (« clock »).
	var warned_at := -1000.0

const SquirrelLife = preload("res://scripts/animals/squirrel_life.gd")
var squirrels := SquirrelLife.new()
var world: Node3D
var terrain: SmoothTerrain
var world_seed := 0
var versions: Dictionary = {}
var families: Array[Family] = []
var by_species: Dictionary = {}
var by_zone: Dictionary = {}
var near: Array[Family] = []
var far: Array[Family] = []
var near_zones := NEAR_ZONES
var far_extra := FAR_EXTRA
# 0.0.9.3 (Paramètres → Vidéo) : début de la simulation proche, début de la lointaine (après la fin de la proche) ;
# distance d'apparition (zones). Les débuts au-dessus de 0 : mode développeur seulement (world.gd).
var near_from := 0
var far_from := 0
var spawn_from := SPAWN_FROM
var spawn_to := SPAWN_TO
# Ouverture du monde, ou joueur qui vient de sauter loin : tout peut apparaître au prochain passage.
var _opening := true
var _last_observer := Vector3.INF
# Ce que le joueur tient en main (objet), où il regarde (zéro : inconnu), sa vitesse (m/s).
var observer_holds := ""
var observer_look := Vector3.ZERO
var observer_speed := 0.0
# 0.0.9.59 : sa vitesse avec sa direction (à plat, m/s), pour les sphères qui visent là où il va.
var observer_motion := Vector2.ZERO
# 0.1.4.1 (#528) : Paramètres, Attributs, Entités (world_animals.gd set_animal_options) : part de la distance de chaque espèce, 1 : la sienne. come_share : d'où
# il vient vers la nourriture en main, une balle, la pelote ; attack_share : d'où un hostile voit le joueur.
var come_share := 1.0
var attack_share := 1.0
# Rencontres (joueur.json « animaux ») : espèce → compteurs (meeting_entry).
var meetings: Dictionary = {}
var view: Node3D
# Temps de vie des animaux de ce monde (secondes simulées, d'une partie à l'autre : enregistré avec eux).
var clock := 0.0
# Réglage du monde « Rattraper le temps » (#159).
var catch_up := true
var dirty := false
# Le joueur (ou, sans monde : fixé par les tests) : place, accroupi, présent.
var observer := Vector3.ZERO
var observer_quiet := false
var observer_active := true
# Heure du jour (minutes) sans monde (tests).
var day_time := DayNight.START
var rng := RandomNumberGenerator.new()
# Mesures (tests, informations) : réflexions et choix de chemin de la dernière image, plus grand nombre vu.
var thinks := 0
var picks := 0
var most_thinks := 0
var most_picks := 0
var setup_ms := 0.0
# Familles tirées de la graine, et familles rattrapées (temps passé au loin), depuis l'ouverture du monde.
var births := 0
var caught_up := 0
var _level_wait := 0.0
var _think_limit := THINKS_PER_FRAME
var _frame := 0
var _far_credit := 0.0
var _far_at := 0
var _tops: Dictionary = {}
var _space: PhysicsDirectSpaceState3D
var _query: PhysicsRayQueryParameters3D
var _exclude: Array[RID] = []
var _tree_hit := false
var _rays := true

# world_node : le monde (peut manquer dans un test : alors ni rayons ni eau qui coule) ; land : le terrain de la
# graine ; apparition : versions d'apparition du monde (monde.json), déjà complétées.
func setup(world_node: Node3D, land: SmoothTerrain, seed_value: int, apparition: Dictionary, web: bool, with_view := true, drawn: Dictionary = {}) -> void:
	var started := Time.get_ticks_usec()
	name = "Animaux"
	world = world_node
	squirrels.animals = self
	terrain = land
	world_seed = seed_value
	versions = apparition.duplicate()
	near_zones = NEAR_ZONES_WEB if web else NEAR_ZONES
	far_extra = FAR_EXTRA_WEB if web else FAR_EXTRA
	spawn_to = SPAWN_TO_WEB if web else SPAWN_TO
	rng.seed = hash([seed_value, "vie des animaux"])
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = 1
	_query.hit_from_inside = true
	families.clear()
	by_species.clear()
	by_zone.clear()
	for species: String in versions:
		if not Species.SPECIES.has(species):
			continue
		var list: Array[Family] = []
		# 0.0.9.21 : familles déjà tirées pendant l'écran de chargement (drawn), sinon maintenant.
		var entries: Array = drawn[species] if drawn.has(species) else Species.families(terrain, world_seed, species, int(versions[species]))
		for entry: Dictionary in entries:
			var family := Family.new()
			family.id = int(entry.id)
			family.species = species
			family.info = Species.SPECIES[species]
			family.home = entry.home
			family.radius = float(entry.radius)
			family.seed = int(entry.seed)
			family.count = int(entry.count)
			family.source = entry
			list.append(family)
			families.append(family)
			var zone := Vector2i(floori(family.home.x / ZONE), floori(family.home.y / ZONE))
			if not by_zone.has(zone):
				by_zone[zone] = []
			by_zone[zone].append(family)
		by_species[species] = list
	if with_view:
		view = AnimalView.new()
		view.setup(self, web)
		add_child(view)
	setup_ms = (Time.get_ticks_usec() - started) / 1000.0

# 0.0.9.3 (Paramètres → Vidéo) : niveaux de simulation et distance d'apparition, en zones de 8 m. near : début et fin
# de la simulation proche ; far : début et fin de la lointaine, comptés après la fin de la proche ; spawn : apparition.
# Un début plus grand que sa fin compte comme la fin.
func set_ranges(near_min: int, near_max: int, far_min: int, far_max: int, spawn_min: int, spawn_max: int) -> void:
	near_zones = maxi(near_max, 0)
	near_from = clampi(near_min, 0, near_zones)
	far_extra = maxi(far_max, 0)
	far_from = clampi(far_min, 0, far_extra)
	spawn_to = maxi(spawn_max, 0)
	spawn_from = clampi(spawn_min, 0, spawn_to)
	_level_wait = 0.0

# --- Chaque image ---

func update(delta: float) -> void:
	if families.is_empty() or delta <= 0.0:
		return
	delta = minf(delta, 0.1)
	clock += delta
	_frame += 1
	_read_observer()
	# 0.0.9.3 : la vitesse du joueur (il court vers l'animal ?) ; un saut (orbe, téléportation) : tout peut apparaître.
	if _last_observer != Vector3.INF:
		var moved := Vector2(observer.x - _last_observer.x, observer.z - _last_observer.z).length()
		if moved > JUMP:
			_opening = true
			_level_wait = 0.0
			observer_speed = 0.0
			observer_motion = Vector2.ZERO
		elif moved / delta > TELEPORT_SPEED:
			# Impossible en courant : déplacé d'un coup (réapparition, essai), pas une course vers l'animal.
			observer_speed = 0.0
			observer_motion = Vector2.ZERO
		else:
			observer_motion = observer_motion.lerp(Vector2(observer.x - _last_observer.x, observer.z - _last_observer.z) / delta, minf(delta * 8.0, 1.0))
			observer_speed = lerpf(observer_speed, moved / delta, minf(delta * 8.0, 1.0))
	_last_observer = observer
	_level_wait -= delta
	if _level_wait <= 0.0:
		_level_wait = LEVEL_EVERY
		_update_levels()
	else:
		_prepare_next()
	# 0.0.9.4 : ce qu'ils aiment, posé par terre (une fois toutes les 2 s).
	_food_wait -= delta
	if _food_wait <= 0.0:
		_food_wait = FOOD_SCAN
		_scan_food()
	thinks = 0
	picks = 0
	# Réflexions par image : THINKS_PER_FRAME, davantage seulement si l'image est longue (240 par seconde au plus).
	_think_limit = maxi(THINKS_PER_FRAME, ceili(delta * 240.0))
	var night := is_night()
	_night_now = night
	# La première famille servie change à chaque image (aucune n'attend toujours derrière les autres).
	var count := near.size()
	for index in range(count):
		var family: Family = near[(index + _frame) % count]
		var turn := _frame + family.id
		var most := family.most_health
		var always := family.swims or family.perches
		for animal: Animal in family.members:
			var passed := animal.tick(delta, turn, most, always)
			if passed != NOTHING:
				_step(animal, family, passed, night)
				# 0.1.1.3 (#289) : monde de test : jamais au-delà du mur invisible.
				if terrain.walls < INF:
					animal.position.x = clampf(animal.position.x, -terrain.walls, terrain.walls)
					animal.position.z = clampf(animal.position.z, -terrain.walls, terrain.walls)
	most_thinks = maxi(most_thinks, thinks)
	most_picks = maxi(most_picks, picks)
	_keep_out()
	_update_ball(delta)
	if not _biters.is_empty():
		_update_biters()
	# 0.0.9.5 : mort douce finie : retirés après le passage (pas pendant).
	for gone: Array in _defeated:
		_remove_defeated(gone[0], gone[1])
	_defeated.clear()
	if not near.is_empty():
		dirty = true
	_update_far(delta, night)
	if view != null:
		view.update(delta)

# 0.1.4.1 (#373) : derrière la barre (world.gd, _settle_in) : ceux d'autour sont là, chacun où il était, sans que le temps passe ; avant, tous d'un coup à
# la première image.
func place() -> void:
	if families.is_empty():
		return
	_read_observer()
	_update_levels()
	if view != null:
		view.update(0.0)

# 0.0.9.32 (#383) : une grosse sphère (« keep_out ») ne se traverse plus : le joueur qui entre dedans est repoussé à son
# bord (move_and_collide : jamais dans un mur), à KEEP_OUT_GAP de sa surface (le corps du joueur). Pas pendant sa charge
# (elle nous roule dessus : c'est son attaque), ni mourante ou rentrée.
const KEEP_OUT_GAP := 0.35
const KEEP_OUT_TALL := 1.7

func _keep_out() -> void:
	if world == null or not observer_active:
		return
	var player: Variant = world.get("player")
	if not (player is CharacterBody3D) or not (player as Node).is_inside_tree():
		return
	var here := Vector2(observer.x, observer.z)
	for family: Family in near:
		if not bool(family.info.get("keep_out", false)) or here.distance_to(family.home) > family.radius + 24.0:
			continue
		for animal: Animal in family.members:
			if animal.dying > 0.0 or animal.charging or inside(animal, family):
				continue
			var radius: float = float(family.info.height) * animal.size * 0.5
			if observer.y > animal.position.y + radius * 2.0 or observer.y + KEEP_OUT_TALL < animal.position.y:
				continue
			var flat := Vector2(observer.x - animal.position.x, observer.z - animal.position.z)
			var room := radius + KEEP_OUT_GAP
			var distance := flat.length()
			if distance >= room:
				continue
			var away := flat / distance if distance > 0.01 else Vector2.from_angle(animal.heading)
			var push := away * (room - distance)
			var body := player as CharacterBody3D
			var hit := body.move_and_collide(Vector3(push.x, 0.0, push.y))
			# Contre une pente ou un mur : il glisse le long (comme en marchant).
			if hit != null:
				body.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
			observer = (player as Node3D).global_position
			here = Vector2(observer.x, observer.z)

func _read_observer() -> void:
	if world == null:
		_space = null
		return
	var player: Node3D = world.get("player")
	if is_instance_valid(player):
		observer = player.global_position
		observer_quiet = bool(player.get("crouching"))
		observer_active = true
		var camera: Camera3D = player.get("camera")
		observer_look = -camera.global_transform.basis.z if camera != null and camera.is_inside_tree() else Vector3.ZERO
		if _exclude.is_empty() and player is CollisionObject3D:
			_exclude = [(player as CollisionObject3D).get_rid()]
	# 0.0.9.5 : en Créatif, un animal fâché ne riposte pas.
	observer_vulnerable = (not world.has_method("survival") or world.survival()) and not peaceful
	var inventory: Variant = world.get("inventory")
	observer_holds = str(inventory.held().get("objet", "")) if inventory is Object and inventory.has_method("held") else ""
	_space = world.get_world_3d().direct_space_state if _rays and world.is_inside_tree() else null

# 0.0.9.7 (signalé par l'utilisateur : aucun rat vu de toute une nuit) : la nuit, un animal qui vit la nuit (night_roam)
# s'éloigne bien plus de son nid (les rats démons : jusqu'à 3,5 fois leur territoire, 30 à 50 m), sans changer les familles.
var _night_now := false

func territory(family: Family) -> float:
	return family.radius * (float(family.info.get("night_roam", 1.0)) if _night_now else 1.0)
func is_night() -> bool:
	# 0.0.9.6.3 : l'heure du soleil (premier jour plus long d'un nouveau monde).
	var minutes: float = (float(world.call("sun_time")) if world.has_method("sun_time") else float(world.get("day_time"))) if world != null else day_time
	return DayNight.daylight(minutes) < 0.3

# --- Niveaux de simulation ---

func _update_levels() -> void:
	var here := Vector2(observer.x, observer.z)
	var near_limit := near_zones * ZONE
	var far_limit := (near_zones + far_extra) * ZONE
	# 0.0.9.3 : débuts des niveaux (mode développeur) : plus près, rien ne tourne.
	var near_start := near_from * ZONE
	var far_start := (near_zones + far_from) * ZONE
	near.clear()
	far.clear()
	# 0.0.9.51 : celles qui naîtront bientôt : d'abord celles qui attendent leur tour, puis celles qui approchent.
	_ahead.clear()
	var soon: Array[Family] = []
	var births_left := BIRTHS_PER_PASS
	for family: Family in families:
		var distance := here.distance_to(family.home)
		if not family.prepared and not family.born and distance <= far_limit + AHEAD_ZONE:
			soon.append(family)
		# 0.0.9.51 (optimisation) : loin et déjà « loin », comme presque toutes : rien ne peut changer pour elle à ce passage.
		if distance > far_limit and family.level == AWAY and family.beaten == 0:
			continue
		var level := AWAY
		# 0.0.9.47 : une famille qui poursuit le joueur loin de chez elle reste simulée de près (et se laisse viser).
		if (distance <= near_limit or (family.level == NEAR and (distance <= near_limit + LEVEL_MARGIN or _hunting(family)))) and distance >= near_start:
			level = NEAR
		elif (distance <= far_limit or (family.level != AWAY and distance <= far_limit + LEVEL_MARGIN)) and (distance >= far_start or family.level == FAR):
			level = FAR
		var unborn := not family.born and family.saved.is_empty()
		# 0.0.9.3 : une famille jamais vue n'apparaît qu'à distance d'apparition (sauf à l'ouverture, ou après un saut).
		if level != AWAY and unborn and not _opening and (distance < spawn_from * ZONE or distance > spawn_to * ZONE):
			level = AWAY
		# Naissances étalées : une famille lointaine jamais vue attend son tour (au passage suivant).
		if level == FAR and unborn:
			if births_left <= 0:
				level = AWAY
				if not family.prepared:
					_ahead.append(family)
			else:
				births_left -= 1
		if level != family.level:
			_change_level(family, level)
		if level == NEAR:
			near.append(family)
		elif level == FAR:
			far.append(family)
		# 0.0.9.5 : un battu revient (un par jour de jeu), jamais sous les yeux du joueur.
		if family.beaten > 0 and family.born and (level != NEAR or distance > RETURN_UNSEEN):
			_return_one(family)
	_opening = false
	_ahead.append_array(soon)
	_update_company()

# --- 0.0.9.51 (optimisation) : naissances préparées d'avance ---
# Une famille d'écureuils ou de pics a besoin de tous les arbres de son territoire (9 à 25 zones de 8 m, jamais lues si loin
# du joueur : jusqu'à 0,9 ms chacune) : à sa naissance, tout se lisait dans la même image (pointes de 4 à 9 ms en marchant).
# Maintenant : lu un peu à chaque image, avant. Tout vient de la graine seule, et rien n'est tiré du hasard commun (rng) :
# les mêmes familles naissent au même passage, avec les mêmes membres. Pas prête à temps : elle naît comme avant.
const AHEAD_ZONE := 24.0
const AHEAD_USEC := 500
var _ahead: Array[Family] = []

func _prepare_next() -> void:
	if _ahead.is_empty():
		return
	var until := Time.get_ticks_usec() + AHEAD_USEC
	while not _ahead.is_empty() and Time.get_ticks_usec() < until:
		var family: Family = _ahead[0]
		if family.born or family.prepared or not _prepare_part(family):
			_ahead.remove_at(0)

# Une zone d'arbres, puis les membres ; faux : plus rien à préparer.
func _prepare_part(family: Family) -> bool:
	if bool(family.info.get("nest", false)) or family.perches:
		var reach := family.radius + 2.0
		var low := Vector2i(floori((family.home.x - reach) / ZONE), floori((family.home.y - reach) / ZONE))
		var wide := Vector2i(floori((family.home.x + reach) / ZONE), floori((family.home.y + reach) / ZONE)) - low + Vector2i.ONE
		if family.zones_read < wide.x * wide.y:
			var trees := _trees_of_zone(low + Vector2i(family.zones_read / wide.y, family.zones_read % wide.y))
			family.zones_read += 1
			for tree: Dictionary in trees:
				if (tree.at as Vector2).distance_to(family.home) <= reach:
					terrain.height_at(tree.at.x, tree.at.y)
			return true
	if family.saved.is_empty() and not family.source.is_empty():
		family.ready = Species.members(terrain, family.source)
	family.prepared = true
	return false

func _hunting(family: Family) -> bool:
	return int(family.info.kind) == Species.HOSTILE and family.members.any(func(animal: Animal) -> bool: return animal.angry > 0.0 and animal.dying <= 0.0)

func _change_level(family: Family, level: int) -> void:
	var before := family.level
	family.level = level
	if level != NEAR and before == NEAR:
		# Plus de simulation proche : plus de marche ni de chute, chacun posé là où il est.
		for animal: Animal in family.members:
			# 0.0.9.11 (#189) : un pic en vol se pose tout de suite sur un arbre.
			if bool(family.info.get("perches", false)):
				_place_pic(family, animal, is_night())
				continue
			if animal.state == Species.WALK or animal.state == Species.BOUND or animal.state == Species.CLIMB or animal.state == Species.BITE:
				animal.state = Species.REST
				animal.time_left = rng.randf_range(1.0, 5.0)
			animal.tree = null
			animal.climb_phase = 0
			animal.angry = 0.0
			animal.charging = false
			if animal.dying > 0.0:
				_defeated.append([animal, family])
				animal.dying = 0.0
			animal.fleeing = false
			animal.leaping = false
			animal.airborne = false
			animal.fall = 0.0
			animal.speed = 0.0
			animal.position.y = _rest_height(family, Vector2(animal.position.x, animal.position.z))
			animal.leap_lift = -1.0
			_biters.erase(animal)
	if level == AWAY:
		family.left_at = clock
		return
	if not family.born:
		_born(family)
	family.touched = true
	dirty = true
	if before == AWAY:
		# De retour : le temps passé au loin est rattrapé (réglage du monde) ; sinon chacun est tel qu'on l'a quitté.
		if catch_up and family.left_at >= 0.0:
			_catch_up(family, clock - family.left_at, is_night())
		family.left_at = -1.0
		family.far_time = clock
	if level == NEAR:
		for animal: Animal in family.members:
			animal.think = rng.randf() * THINK_FAR
			animal.stride = 4
			animal.wait = 0.0

# Rattrapage du temps (#159) : ce que la famille a fait pendant « elapsed » secondes sans simulation. Aujourd'hui : chacun
# a fini ce qu'il faisait, puis se retrouve là où il a pu aller entretemps (sur son territoire ; endormi au nid la
# nuit, réveillé le jour). Ce qui s'ajoutera à la vie des animaux (faim, croissance, nids) se rattrape ici.
func _catch_up(family: Family, elapsed: float, night: bool) -> void:
	if elapsed < CATCH_UP_FROM or family.members.is_empty():
		return
	caught_up += 1
	# Ce qu'il a pu parcourir : au pas, un tiers du temps.
	var reach := float(family.info.walk) * elapsed * 0.33 + 0.5
	for animal: Animal in family.members:
		animal.time_left -= elapsed
		_heal(animal, family, elapsed)
		_forgive(animal, elapsed)
		if animal.time_left > 0.0 and (animal.state == Species.SLEEP) == _sleeps(animal, family, night):
			continue
		_place_far(family, animal, night, true, reach)

# Membres d'une famille : relus de la sauvegarde, sinon tirés de sa graine.
func _born(family: Family) -> void:
	family.born = true
	family.members.clear()
	# 0.0.9.3 : un enregistrement valide peut être vide (tous retirés en Créatif) : la famille reste vide.
	var decoded: Variant = _decode(family) if not family.saved.is_empty() else null
	var from_seed := decoded == null
	var read: Array = decoded if decoded != null else []
	if from_seed:
		read = family.ready if not family.ready.is_empty() else (Species.members(terrain, family.source) if not family.source.is_empty() else [])
		family.left_at = -1.0
		births += 1
	family.ready = []
	family.saved = PackedByteArray()
	for index in range(read.size()):
		var entry: Dictionary = read[index]
		var animal := Animal.new()
		animal.rank = index
		animal.young = bool(entry.young)
		animal.size = float(entry.size)
		var at: Vector2 = entry.at
		animal.position = Vector3(at.x, _rest_height(family, at), at.y)
		animal.heading = float(entry.heading)
		animal.state = Species.REST
		animal.time_left = rng.randf_range(0.5, 5.0)
		# Caractère : relu (format 2), sinon la confiance de départ de l'espèce, un peu différente pour chacun.
		animal.trust = float(entry.trust) if entry.has("trust") else first_trust(family, index)
		animal.met = bool(entry.get("met", false))
		animal.seen = bool(entry.get("seen", false))
		animal.fed = bool(entry.get("fed", false))
		# 0.0.9.5 : vies relues (format 3), sinon pleines.
		if family.info.has("health"):
			animal.health = float(family.info.health) * float(entry.get("health", 1.0))
		# 0.0.9.19 (#354) : sa fiche relue (animaux.bin, « fiches »).
		var key := note_key(family, index)
		if _saved_notes.has(key):
			animal.notes = _saved_notes[key]
			_saved_notes.erase(key)
		family.members.append(animal)
	# À sa première apparition, une famille se tient comme il convient à l'heure (endormie la nuit).
	# 0.0.9.5 : le renard, de jour : endormi devant son terrier.
	if from_seed and Species.sleeps_now(family.info, is_night()):
		_scatter(family, is_night())
	# 0.0.9.11 (#189) : les pics, accrochés à leurs arbres (leur hauteur n'est pas enregistrée) ; les travaux commencent.
	if bool(family.info.get("perches", false)):
		for animal: Animal in family.members:
			_place_pic(family, animal, is_night())
	if not family.placed and (bool(family.info.get("loge", false)) or bool(family.info.get("nest", false))):
		_work_tree(family)

func _nest(family: Family, animal: Animal) -> Vector2:
	# 0.0.9.11 (#189) : un écureuil dont le nid (ou la loge d'un pic) est prêt y dort : il va au pied de son arbre (puis
	# il n'est plus dessiné : dans son nid, inside).
	if bool(family.info.get("nest", false)):
		var den := squirrel_home(family)
		if home_ready(den):
			var foot: Vector3 = den.tree.foot
			var out := Vector2(den.at.x - foot.x, den.at.z - foot.z)
			out = out.normalized() if out.length() > 0.01 else Vector2.RIGHT
			return Vector2(foot.x, foot.z) + out.rotated((animal.rank - 1) * 0.5) * (float(den.tree.radius) + 0.35)
	# 0.0.9.5 (#330) : devant le terrier, en boule les uns à côté des autres (le trou est au centre du territoire).
	if bool(family.info.get("den", false)):
		var front := Vector2.from_angle(den_facing(family))
		var spread := float(family.info.get("nest_spread", 0.45))
		var offset := float(animal.rank) - (maxf(family.count, 1.0) - 1.0) * 0.5
		return family.home + front * (0.7 + 0.3 * (animal.rank % 2)) + front.orthogonal() * offset * spread
	return family.home + Vector2.from_angle(TAU * animal.rank / maxf(family.count, 1.0) + float(family.seed % 628) * 0.01) * float(family.info.get("nest_spread", 0.45))

# 0.0.9.5 (#330) : la direction où s'ouvre le terrier (radians, angle dans le plan x, z), tirée de la famille.
static func den_facing(family: Family) -> float:
	return float(posmod(family.seed, 628)) * 0.01

# 0.0.9.5 : dort-il maintenant ? Selon son espèce (jour, nuit, toujours éveillé) ; un renard sur quatre environ reste
# éveillé le jour, d'une heure à l'autre (tiré de sa graine : rien à enregistrer).
func _sleeps(animal: Animal, family: Family, night: bool) -> bool:
	if not Species.sleeps_now(family.info, night):
		return false
	var awake := float(family.info.get("awake_by_day", 0.0))
	if awake > 0.0:
		var minutes: float = float(world.get("day_time")) if world != null else day_time
		var day: int = int(world.get("day_count")) if world != null else day_number
		return posmod(hash([family.seed, animal.rank, day, int(minutes / 60.0), "eveille"]), 1000) >= roundi(awake * 1000.0)
	return true

# Éveillé à l'heure où les siens dorment (un renard le jour) : il bouge peu.
func _lazy(family: Family, night: bool) -> bool:
	return float(family.info.get("awake_by_day", 0.0)) > 0.0 and Species.sleeps_now(family.info, night)

func _scatter(family: Family, night: bool) -> void:
	for animal: Animal in family.members:
		_place_far(family, animal, night, true)

# Simulation lointaine et rattrapage : nouvelle place sur le territoire (d'un coup : personne ne voit), ou endormi au
# nid la nuit. reach : pas plus loin que cela de sa place (ce qu'il a pu parcourir entretemps).
func _place_far(family: Family, animal: Animal, night: bool, always: bool, reach: float = INF) -> void:
	var info := family.info
	animal.fleeing = false
	animal.leaping = false
	animal.airborne = false
	animal.fall = 0.0
	animal.speed = 0.0
	animal.hemmed = 0
	animal.tries = 0
	animal.detour = false
	animal.startled = false
	animal.tree = null
	animal.climb_phase = 0
	squirrels.forget(animal)
	animal.angry = 0.0
	animal.charging = false
	# 0.0.9.6 : un piranha : une autre place dans l'eau de son lac.
	if Species.swims(info):
		_place_fish(family, animal)
		return
	# 0.0.9.11 (#189) : un pic : sur un autre arbre (la nuit : à sa loge).
	if bool(info.get("perches", false)):
		_place_pic(family, animal, night)
		return
	if _sleeps(animal, family, night):
		var nest := _nest(family, animal)
		animal.position = Vector3(nest.x, _floor(nest.x, nest.y), nest.y)
		animal.state = Species.SLEEP
		animal.time_left = rng.randf_range(20.0, 40.0)
		return
	animal.state = Species.EAT if rng.randf() < 0.3 else Species.REST
	animal.time_left = rng.randf_range(4.0, 14.0)
	# Une fois sur deux il reste où il est, sauf hors de son territoire (resté là après une fuite).
	var here := Vector2(animal.position.x, animal.position.z)
	var inside_territory := here.distance_to(family.home) <= territory(family)
	if not always and inside_territory and rng.randf() < 0.5:
		return
	var spread := territory(family) * 0.8
	for attempt in range(4 if always else 2):
		var at := family.home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
		if reach < spread * 2.0 and inside_territory:
			# Peu de temps a passé : autour de sa place, sans sortir du territoire.
			at = here + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
			at = family.home + (at - family.home).limit_length(spread)
		if Species.spot_ok(terrain, at, info):
			animal.position = Vector3(at.x, _floor(at.x, at.y), at.y)
			animal.heading = rng.randf() * TAU
			return

func _update_far(delta: float, night: bool) -> void:
	if far.is_empty():
		return
	_far_credit += far.size() * delta / FAR_EVERY
	while _far_credit >= 1.0:
		_far_credit -= 1.0
		_far_at = (_far_at + 1) % far.size()
		var family: Family = far[_far_at]
		var passed := clock - family.far_time
		family.far_time = clock
		dirty = true
		for animal: Animal in family.members:
			animal.time_left -= passed
			_heal(animal, family, passed)
			_forgive(animal, passed)
			if animal.time_left <= 0.0:
				_place_far(family, animal, night, false)

# --- Simulation proche ---

# Ce qu'il a à faire à cette image (ses comptes à rebours sont déjà passés : Animal.tick).
func _step(animal: Animal, family: Family, delta: float, night: bool) -> void:
	# 0.0.9.5 : mort douce en cours : il ne fait plus rien ; fini, il est retiré après ce passage.
	if animal.dying > 0.0:
		animal.dying -= delta
		if animal.dying <= 0.0:
			animal.dying = 0.0001
			if not _defeated.any(func(gone: Array) -> bool: return gone[0] == animal):
				_defeated.append([animal, family])
		return
	_heal(animal, family, delta)
	_forgive(animal, delta)
	# 0.0.9.6 : un piranha nage (ni sol, ni chemin).
	if family.swims:
		_fish_step(animal, family, delta)
		return
	# 0.0.9.11 (#189) : un pic vit sur les troncs (ni sol, ni chemin).
	if family.perches:
		_pic_step(animal, family, delta, night)
		return
	if animal.think <= 0.0 and thinks < _think_limit:
		thinks += 1
		_think(animal, family, night)
	if animal.flip > 0.0 and animal.state != Species.CLIMB:
		animal.flip = maxf(animal.flip - delta / 0.3, 0.0)
	if animal.den >= SquirrelLife.MONTE:
		if animal.state == Species.CLIMB:
			squirrels.step(animal, family, delta)
	elif animal.state == Species.CLIMB:
		_climb_step(animal, family, delta)
	elif animal.state == Species.WALK or animal.state == Species.BOUND:
		_move(animal, family, delta)
	elif animal.airborne:
		_fall_to(animal, _ground(animal.position.x, animal.position.z, animal.position.y, animal.close), delta)

func _think(animal: Animal, family: Family, night: bool) -> void:
	var info := family.info
	var away := Vector2(animal.position.x - observer.x, animal.position.z - observer.z)
	var distance := away.length()
	animal.distance = distance
	animal.think = (THINK_NEAR if distance < 24.0 else THINK_FAR) * rng.randf_range(0.85, 1.15)
	animal.stride = 1 if distance < STRIDE_2 else (2 if distance < STRIDE_4 else 4)
	animal.close = _space != null and distance < RAY_REACH
	# 0.0.9.37 (#371) : un écureuil dans son arbre (il monte à son trou, y dort, en sort).
	if bool(info.get("tricks", false)) and squirrels.think(animal, family, distance, night):
		return
	# 0.0.9.5 (#150) : accroché à un tronc : il y reste (rien d'autre), redescend, ou saute si l'arbre n'est plus là.
	if animal.state == Species.CLIMB:
		_climb_think(animal, family, distance)
		return
	# 0.0.9.5 : une sphère lancée sur le joueur : elle va jusqu'au bout (elle le touche en passant, _move).
	if animal.charging and animal.state == Species.BOUND:
		return
	# 0.0.9.8 (#60) : Brioche sursaute, feule, se frotte : il va au bout de ce qu'il fait.
	if _brioche_busy(animal, family, distance):
		return
	# 0.0.9.36 (#364) : la main du joueur l'appelle ou le touche : il ne pense à rien d'autre.
	if animal.called > clock and animal.angry <= 0.0 and not animal.airborne:
		animal.accepted = true
		if animal.state == Species.WALK or animal.state == Species.BOUND:
			if animal.close and not animal.inside and _obstacle_ahead(animal, family):
				_idle(animal, Species.WATCH, 1.0)
		elif animal.time_left <= 0.0:
			_idle(animal, Species.REST, 1.0)
		return
	animal.charging = false
	# Immobile : d'abord le sol sous lui (creusé : il tombe ; terre posée sur lui : il remonte dessus ; eau : il sort).
	if animal.state != Species.WALK and animal.state != Species.BOUND and not animal.airborne:
		_settle(animal, family)
	var moving := animal.state == Species.WALK or animal.state == Species.BOUND
	# 0.0.9.6 (#326) : un hostile voit le joueur (en Survie) : toute sa famille se fâche et l'attaque.
	if int(info.kind) == Species.HOSTILE and observer_active and absf(animal.position.y - observer.y) < 3.0:
		_notice(animal, family, distance)
		if animal.angry <= 0.0 and observer_vulnerable and distance < sight_of(animal, family):
			_rouse(animal, family)
	# 0.0.9.5 : fâché (frappé) : il riposte, ou attend de pouvoir le faire, au lieu de fuir.
	if animal.angry > 0.0 and observer_active and absf(animal.position.y - observer.y) < 6.0 and not animal.airborne and not animal.leaping:
		if distance > float(info.get("chase", ANGER_REACH)):
			animal.angry = 0.0
			_biters.erase(animal)
		elif _attack(animal, family, away, distance):
			return
	if animal.state == Species.BITE and animal.time_left > 0.0:
		return
	# 0.0.9.59 : un feu de camp s'allume près de lui : il s'en écarte, même endormi.
	if info.has("fears_fire") and not fires.is_empty() and not animal.airborne and not animal.leaping and _leave_fire(animal, info):
		return
	# Le joueur trop près (moins près s'il est accroupi ; un dormeur se laisse approcher un peu plus) : fuir.
	# 0.0.9.3 : sauf s'il accepte le joueur (caractère) : il reste, le regarde, et vient tout près s'il tient ce qu'il aime.
	animal.accepted = false
	if observer_active and absf(animal.position.y - observer.y) < 6.0:
		# 0.1.4.1 (#528) : ce qu'il aime, vu de plus loin que d'habitude : il ose de là.
		var calm_at := float(info.calm_at)
		if come_share > 1.0 and likes(family, observer_holds):
			calm_at = maxf(calm_at, food_reach(info))
		animal.accepted = distance < calm_at and accepts(animal, family)
		_notice(animal, family, distance)
		var limit: float = float(info.flee_crouched) if observer_quiet else float(info.flee_at)
		# 0.0.9.12 (#333) : Céleste : les célestes ne fuient jamais le joueur.
		if trusts_always(family):
			limit = 0.0
		if animal.state == Species.SLEEP:
			limit *= 0.6
		# 0.0.9.5 : rassuré (il a vu un des siens nourri) : il laisse approcher plus près.
		limit *= 1.0 - 0.4 * _calm(animal)
		# 0.0.9.34 (#380) : il joue avec la balle : rien ne l'en détourne, sauf le joueur trop près s'il ne l'accepte pas.
		if animal.toy > TOY_NONE and (animal.accepted or distance >= limit or _friend(animal, family)):
			pass
		elif animal.accepted:
			var calm_now: bool = not moving and not animal.airborne and not animal.leaping and animal.state != Species.SLEEP and animal.state != Species.EAT
			if calm_now and likes(family, observer_holds) and distance < food_reach(info) and distance > BEG_DISTANCE + 0.4:
				if _greet(animal, family, distance):
					return
			# 0.0.9.8 (#60) : Brioche vient de lui-même se frotter au joueur qui reste tranquille près de lui.
			if calm_now and bool(info.get("purrs", false)) and animal.time_left <= 0.0 and _come_rub(animal, family, distance):
				return
			# 0.0.9.4 : ce qu'il aime, posé par terre devant lui : il va le manger.
			if calm_now and animal.time_left <= 0.0 and not ground_food.is_empty() and distance < float(info.calm_at) and _go_to_food(animal, family):
				return
			if calm_now and distance < limit and animal.time_left <= 0.0:
				_idle(animal, Species.REST, rng.randf_range(2.0, 4.0))
				animal.heading = atan2(observer.x - animal.position.x, observer.z - animal.position.z)
				return
		elif distance < limit and not (animal.fleeing and moving) and not animal.leaping:
			# Le joueur lui fonce dessus : un peu moins de confiance.
			if observer_speed > RUSH_SPEED and not animal.fleeing:
				_trust_by(animal, family, "peur", -SCARE_TRUST)
				dirty = true
			_flee(animal, family, away, distance)
			return
		# 0.0.9.37 (#371) : quelqu'un approche : l'un d'eux prévient les siens.
		elif bool(info.get("tricks", false)) and not moving and squirrels.warn(animal, family, distance, limit):
			return
	if animal.chase_left > 0 and squirrels.follow(animal, family):
		return
	if animal.toy > TOY_NONE and _ball_think(animal, family, distance):
		return
	if moving:
		if animal.close and not animal.inside and not animal.leaping and _obstacle_ahead(animal, family):
			_blocked(animal, family)
		return
	if animal.airborne:
		return
	if animal.time_left <= 0.0:
		_choose(animal, family, night)

# Animal immobile : le sol a-t-il changé sous lui ? Creusé : il tombe ; terre posée : il remonte dessus ; eau : il sort.
func _settle(animal: Animal, family: Family) -> void:
	var ground := _ground(animal.position.x, animal.position.z, animal.position.y, animal.close)
	animal.inside = _tree_hit
	var gap := animal.position.y - ground
	if gap > 0.04:
		animal.airborne = true
		animal.fall = 0.0
		animal.fell_from = animal.position.y
	elif gap < -0.005:
		animal.position.y = ground
	if _water_depth(animal.position.x, animal.position.z, ground) > float(family.info.wade) + 0.05:
		_leave_water(animal, family)

func _leave_water(animal: Animal, family: Family) -> void:
	var from := Vector2(animal.position.x, animal.position.z)
	var toward := (family.home - from).angle() if from.distance_to(family.home) > 0.5 else rng.randf() * TAU
	for attempt in range(8):
		var at := from + Vector2.from_angle(toward + TAU * attempt / 8.0) * (1.5 + 0.5 * attempt)
		var ground := _floor(at.x, at.y)
		if _water_depth(at.x, at.y, ground) <= float(family.info.wade):
			_go(animal, at, Species.BOUND, float(family.info.run), Species.WATCH, rng.randf_range(1.0, 2.5))
			return

func _choose(animal: Animal, family: Family, night: bool) -> void:
	var info := family.info
	var here := Vector2(animal.position.x, animal.position.z)
	var from_home := here.distance_to(family.home)
	var calm: bool = not observer_active or animal.distance > float(info.calm_at)
	# Un seul choix de chemin par image : celui-ci attend son tour (il garde son état un instant de plus).
	if picks >= PICKS_PER_FRAME:
		animal.time_left = rng.randf_range(0.05, 0.3)
		return
	# Un obstacle l'a arrêté (un tronc sur son chemin) : un pas de côté, puis il reprendra sa route.
	if animal.detour:
		animal.detour = false
		if not _pick(animal, family, here, 0.8, 2.5, false):
			_idle(animal, Species.WATCH, rng.randf_range(0.3, 0.9))
		return
	# La nuit, un animal de jour rentre dormir au nid, serré contre les siens (0.0.9.5 : le renard, le jour, devant son
	# terrier).
	if _sleeps(animal, family, night):
		animal.chase_left = 0
		# 0.0.9.37 (#371) : l'écureuil monte dormir dans son trou.
		if bool(info.get("tricks", false)) and squirrels.go(animal, family, "dort"):
			return
		var nest := _nest(family, animal)
		var to_nest := here.distance_to(nest)
		if to_nest < 0.3 or (animal.tries >= 6 and from_home <= family.radius):
			# Arrivé ; ou, après six essais, il dort là où il est, sur son territoire.
			animal.tries = 0
			_idle(animal, Species.SLEEP, rng.randf_range(20.0, 40.0))
		elif not calm:
			_idle(animal, Species.WATCH, rng.randf_range(1.0, 3.0))
		elif _try_path(animal, nest, info):
			var hurry := to_nest > 3.0
			animal.tries += 1
			animal.hemmed = 0
			_go(animal, nest, Species.BOUND if hurry else Species.WALK, float(info.run) if hurry else float(info.walk), Species.SLEEP, rng.randf_range(20.0, 40.0))
		else:
			animal.tries += 1
			_hemmed(animal, family, nest, night)
		return
	animal.tries = 0
	# 0.0.9.8 (#60) : Brioche, en très grande confiance, suit le joueur (sans trop s'éloigner de son coin).
	if bool(info.get("pet", false)) and not info.has("pet_from") and _follow(animal, family):
		return
	# Trop loin des siens (après une fuite), ou tombé de haut : il revient, dès que le joueur s'est éloigné.
	if from_home > territory(family) or animal.startled:
		if not calm and not animal.startled:
			_idle(animal, Species.WATCH, rng.randf_range(1.5, 3.5))
		elif _pick(animal, family, family.home, 0.0, territory(family) * 0.5, true):
			animal.hemmed = 0
			animal.startled = false
		else:
			_hemmed(animal, family, family.home, night)
		return
	# 0.0.9.4 (demande de l'utilisateur) : ce qu'il aime, posé par terre près de son territoire : il va le manger, s'il
	# fait assez confiance au joueur (comme pour le prendre dans sa main).
	if not ground_food.is_empty() and _go_to_food(animal, family):
		return
	# 0.0.9.37 (#371) : un écureuil finit ce qu'il a commencé (une noisette, une poursuite).
	if bool(info.get("tricks", false)) and squirrels.carry_on(animal, family):
		return
	var roll := rng.randf()
	# 0.0.9.5 (#330) : un renard éveillé le jour, quand les siens dorment : il reste surtout assis ou couché.
	if _lazy(family, night) and roll < 0.6:
		_idle(animal, Species.REST if roll < 0.4 else Species.WATCH, rng.randf_range(6.0, 14.0))
		return
	# Un jeune reste près d'un parent.
	if animal.young and roll < 0.3 and family.members.size() > 1:
		var parent: Animal = family.members[rng.randi() % 2]
		var beside := Vector2(parent.position.x, parent.position.z)
		var apart := here.distance_to(beside)
		if apart > 2.0 and _pick(animal, family, beside, 0.5, 1.4, apart > 4.0):
			return
	# 0.0.9.37 (#371) : les autres gestes des écureuils (toilette, noisettes, poursuites…).
	if bool(info.get("tricks", false)) and squirrels.fancy(animal, family):
		return
	# 0.0.9.19 (#351, l'utilisateur ne les voyait jamais grimper) : de jour, un écureuil va parfois de lui-même faire un
	# tour sur un tronc tout proche (seulement près du joueur : là où sont les collisions des arbres).
	if bool(info.get("climbs", false)) and animal.close and roll > 1.0 - CLIMB_CALM_SHARE:
		if not _go_climb(animal, family, Vector2(animal.position.x - observer.x, animal.position.z - observer.z), true):
			_idle(animal, Species.WATCH, rng.randf_range(1.0, 2.5))
		return
	if roll < 0.3:
		_idle(animal, Species.REST, rng.randf_range(2.0, 6.0))
	elif roll < 0.42:
		_idle(animal, Species.WATCH, rng.randf_range(2.0, 4.0))
		animal.heading += rng.randf_range(-1.2, 1.2)
	elif roll < 0.62:
		# 0.0.9.8 (#60) : Brioche ne mange que la Ronronnelle : il va à sa touffe.
		if bool(info.get("unique", false)) and _go_to_tuft(animal, family):
			return
		_idle(animal, Species.EAT, rng.randf_range(4.0, 9.0))
		ate.emit(animal, family, false)
	elif roll < 0.86:
		# Quelques pas autour de lui (sans effet sur « hemmed » : seuls les grands déplacements comptent).
		if not _pick(animal, family, here, 1.0, 4.0, false):
			_idle(animal, Species.REST, rng.randf_range(0.5, 1.5))
	elif _pick(animal, family, family.home, 0.0, territory(family) * 0.9, true):
		animal.hemmed = 0
	else:
		_hemmed(animal, family, family.home, night)

# Un déplacement voulu (rentrer, traverser le territoire, rejoindre le nid) est resté sans chemin. Au troisième de
# suite : un grand bond pour se dégager (trou creusé sous lui, butte, enclos). Toujours sans issue, le joueur loin :
# replacé sur son territoire, comme le fait la simulation lointaine.
func _hemmed(animal: Animal, family: Family, goal: Vector2, night: bool) -> void:
	animal.hemmed += 1
	var tumbled := animal.startled
	animal.startled = false
	if (animal.hemmed >= 3 or tumbled) and _escape(animal, family, goal):
		animal.hemmed = 0
		return
	var unseen: float = float(view.draw_distance) + 5.0 if view != null else UNSTICK_DISTANCE
	if animal.hemmed >= 9 and animal.distance > unseen:
		_place_far(family, animal, night, true)
		return
	_idle(animal, Species.WATCH, rng.randf_range(0.5, 2.0))

# Grand bond vers un endroit praticable d'où l'on peut continuer vers « goal » : d'abord droit vers lui, puis de plus
# en plus de côté, enfin à l'opposé ; à pleine portée, puis plus court. Vingt essais au plus (rare : animal sans issue).
func _escape(animal: Animal, family: Family, goal: Vector2) -> bool:
	var info := family.info
	var from := Vector2(animal.position.x, animal.position.z)
	var toward := (goal - from).angle() if from.distance_to(goal) > 0.3 else rng.randf() * TAU
	for attempt in range(LEAP_SIDES.size() * 2):
		var side: float = LEAP_SIDES[attempt % LEAP_SIDES.size()]
		var at := from + Vector2.from_angle(toward + side) * (LEAP_REACH if attempt < LEAP_SIDES.size() else LEAP_REACH * 0.7)
		var top := _floor(at.x, at.y)
		var rise := top - animal.position.y
		if rise > LEAP_HEIGHT or rise < -LEAP_DROP or _water_depth(at.x, at.y, top) > float(info.wade):
			continue
		if terrain.cave_open(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))) or terrain.in_crevasse(at) or terrain._under_rock(at, 0.2):
			continue
		# Près du joueur : l'appui réel à l'arrivée (un bloc, un caillou), et pas dans un tronc.
		if animal.close and _space != null:
			_tree_hit = false
			var real := _ray_ground(at.x, top + 0.4, at.y)
			if _tree_hit:
				continue
			if not is_nan(real):
				top = real
		# De là, la route continue (3 m vers le but, ou jusqu'à lui).
		var landing := Vector3(at.x, top, at.y)
		var onward := at + (goal - at).limit_length(3.0)
		if not _path_ok(landing, onward, info):
			continue
		animal.leaping = true
		animal.leap_lift = -1.0
		animal.leap_from = animal.position
		animal.leap_to = landing
		animal.leap_at = 0.0
		animal.leap_time = maxf(from.distance_to(at) / LEAP_SPEED, 0.35)
		animal.target = at
		animal.state = Species.BOUND
		animal.speed = float(info.run)
		animal.then = Species.WATCH
		animal.then_time = rng.randf_range(0.5, 1.5)
		animal.time_left = animal.leap_time
		animal.fleeing = false
		animal.airborne = false
		animal.fall = 0.0
		animal.heading = atan2(at.x - from.x, at.y - from.y)
		return true
	return false

func _idle(animal: Animal, state: int, seconds: float) -> void:
	animal.state = state
	animal.time_left = seconds
	animal.speed = 0.0
	animal.fleeing = false
	if animal.den == SquirrelLife.VA:
		animal.den = SquirrelLife.RIEN

# Part vers « to », pour prendre l'état « then » à l'arrivée.
func _go(animal: Animal, to: Vector2, state: int, speed: float, then: int, then_time: float) -> void:
	animal.target = to
	animal.state = state
	animal.speed = speed
	animal.then = then
	animal.then_time = then_time
	animal.fleeing = false
	if animal.den == SquirrelLife.VA:
		animal.den = SquirrelLife.RIEN
	animal.time_left = Vector2(animal.position.x, animal.position.z).distance_to(to) / maxf(speed, 0.05)

# Part vers un but praticable autour de « center » (entre low et high mètres), chemin compris, par bonds (hurry) ou
# au pas ; faux s'il n'y en a pas. Au plus un choix par image (les suivants attendent) et trois essais.
func _pick(animal: Animal, family: Family, center: Vector2, low: float, high: float, hurry: bool) -> bool:
	if picks >= PICKS_PER_FRAME:
		return false
	picks += 1
	for attempt in range(3):
		var at := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(low, high)
		if _path_ok(animal.position, at, family.info):
			_go(animal, at, Species.BOUND if hurry else Species.WALK, float(family.info.run) if hurry else float(family.info.walk), Species.REST, rng.randf_range(1.0, 3.0))
			return true
	return false

func _try_path(animal: Animal, to: Vector2, info: Dictionary) -> bool:
	if picks >= PICKS_PER_FRAME:
		return false
	picks += 1
	return _path_ok(animal.position, to, info)

# Chemin droit praticable : tous les PATH_STEP mètres, pente douce, pas d'eau, ni grotte ouverte, ni crevasse, ni rocher.
func _path_ok(from: Vector3, to: Vector2, info: Dictionary) -> bool:
	var start := Vector2(from.x, from.z)
	var length := start.distance_to(to)
	# 0.1.2.2 (#427) : poussé plus près du bord, il peut longer le bord ou revenir (avant, contre le mur du monde de test, presque
	# tous ses chemins étaient refusés : il pouvait rester bloqué là).
	var limit: float = minf(maxf(terrain.half_zones * ZONE - 8.0, maxf(absf(from.x), absf(from.z))), terrain.walls)
	if absf(to.x) > limit or absf(to.y) > limit:
		return false
	# 0.0.9.59 : jamais vers un feu de camp allumé, ni droit sur une torche posée.
	if info.has("fears_fire") and (_flame_on_way(from, to, fires, FIRE_FEAR) != Vector2.INF or _flame_on_way(from, to, torches, TORCH_GAP) != Vector2.INF):
		return false
	var steps := maxi(ceili(length / PATH_STEP), 1)
	var spacing := length / steps
	var allowed := maxf(float(info.slope) * spacing, 0.1)
	var last := from.y
	for index in range(1, steps + 1):
		var at := start.lerp(to, float(index) / steps)
		var ground := _floor(at.x, at.y)
		if absf(ground - last) > allowed:
			return false
		last = ground
		if _water_depth(at.x, at.y, ground) > float(info.wade):
			return false
		if terrain.cave_open(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))) or terrain.in_crevasse(at) or terrain._under_rock(at, 0.2):
			return false
	return true

func _flee(animal: Animal, family: Family, away: Vector2, distance: float) -> void:
	var info := family.info
	animal.food = Vector3.INF
	animal.toy = TOY_NONE
	# 0.0.9.5 (#150) : un écureuil file vers le tronc le plus proche et y grimpe.
	# 0.0.9.37 (#371) : à son trou, s'il est tout près.
	animal.chase_left = 0
	if bool(info.get("climbs", false)) and (squirrels.flee_home(animal, family, away) or _go_climb(animal, family, away)):
		_alert_family(animal, family)
		return
	var direction := away / distance if distance > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	var from := Vector2(animal.position.x, animal.position.z)
	# Droit devant d'abord, puis de plus en plus de côté (jusqu'à passer à côté du joueur) ; loin, puis plus près.
	var to := Vector2.INF
	for attempt in range(6):
		var side := 0.5 * (attempt + 1)
		var tried := from + direction.rotated(rng.randf_range(-side, side)) * (rng.randf_range(6.0, 9.0) if attempt < 3 else rng.randf_range(3.0, 5.0))
		if _path_ok(animal.position, tried, info):
			to = tried
			break
	if to != Vector2.INF:
		_go(animal, to, Species.BOUND, float(info.flee), Species.WATCH, rng.randf_range(2.0, 4.0))
		animal.fleeing = true
	elif not _escape(animal, family, from + direction * 8.0):
		# Acculé (un trou, une butte, de l'eau tout autour) et nulle part où bondir : il reste aux aguets, face au
		# joueur, et réessaie un peu plus tard.
		_idle(animal, Species.WATCH, rng.randf_range(0.8, 1.6))
		animal.heading = atan2(-direction.x, -direction.y)
		animal.think = 0.6
		# 0.0.9.5 (#330) : le renard coincé, le joueur tout près : il mord une fois pour se dégager.
		if bool(info.get("corner_bite", false)) and distance < 1.4 and observer_vulnerable and animal.bite_wait <= 0.0 and animal.state != Species.SLEEP:
			animal.angry = 3.0
			animal.bites_left = 1
			animal.think = 0.0
	_alert_family(animal, family)

# Les siens se dressent et regardent d'où vient le danger.
func _alert_family(animal: Animal, family: Family) -> void:
	for other: Animal in family.members:
		# 0.0.9.36 (#364) : pas celui que le joueur caresse ou nourrit : la main le rassure.
		if other != animal and other.called <= clock and other.den < SquirrelLife.MONTE and other.state != Species.WALK and other.state != Species.BOUND and other.state != Species.CLIMB and not other.airborne and other.dying <= 0.0:
			other.state = Species.WATCH
			other.time_left = rng.randf_range(1.0, 2.5)
			other.heading = atan2(observer.x - other.position.x, observer.z - other.position.z)

func _arrive(animal: Animal, family: Family) -> void:
	# 0.0.9.37 (#371) : au pied de son arbre : il monte à son trou.
	if animal.den == SquirrelLife.VA and squirrels.at_trunk(animal, Vector2(animal.position.x, animal.position.z)):
		squirrels.start_climb(animal)
		return
	var was_fleeing := animal.fleeing
	animal.charging = false
	_idle(animal, animal.then, animal.then_time)
	# 0.0.9.5 (#150) : arrivé au pied de son arbre : il grimpe (arrêté ailleurs en chemin : il oublie l'arbre).
	if animal.tree != null and animal.climb_phase == 1:
		var at_foot := is_instance_valid(animal.tree) and Vector2(animal.position.x, animal.position.z).distance_to(animal.trunk) < _trunk_radius(animal.tree) + CLIMB_REACH + 0.15
		if at_foot and _tree_standing(animal.tree):
			animal.state = Species.CLIMB
			# 0.0.9.19 (#351) : un petit bond contre l'écorce (les tiges et branches basses l'arrêtaient avant le pied).
			var side := Vector2(animal.position.x, animal.position.z) - animal.trunk
			side = side.normalized() if side.length() > 0.01 else Vector2.from_angle(rng.randf() * TAU)
			var foot := animal.trunk + side * (_trunk_radius(animal.tree) + 0.08)
			animal.position.x = foot.x
			animal.position.z = foot.y
			# 0.0.9.21 : posé au sol du pied du tronc (sur une pente, la hauteur d'avant le bond le faisait redescendre jusqu'à
			# 21 cm au-dessus du sol, tests GitHub).
			animal.position.y = _floor(foot.x, foot.y)
			animal.climb_base = animal.position.y
			animal.heading = atan2(animal.trunk.x - animal.position.x, animal.trunk.y - animal.position.z)
			animal.time_left = 30.0
			return
		animal.tree = null
		animal.climb_phase = 0
	# 0.0.9.4 : arrivé à ce qu'il aime, posé par terre : il le mange (sinon : il a disparu, il regarde autour).
	if animal.food != Vector3.INF:
		if not _eat_ground_food(animal, family):
			_idle(animal, Species.WATCH, rng.randf_range(0.8, 1.6))
	if animal.state == Species.SLEEP:
		animal.tries = 0
	if was_fleeing or animal.accepted or (animal.state == Species.WATCH and observer_active and animal.distance < 20.0):
		animal.heading = atan2(observer.x - animal.position.x, observer.z - animal.position.z)

func _blocked(animal: Animal, _family: Family) -> void:
	_idle(animal, Species.WATCH, rng.randf_range(0.3, 1.0))
	animal.detour = true

# Grand bond : une courbe du départ à l'arrivée, sans toucher le sol entre les deux.
func _leap_step(animal: Animal, family: Family, delta: float) -> void:
	animal.leap_at = minf(animal.leap_at + delta / animal.leap_time, 1.0)
	var t := animal.leap_at
	var lift := maxf(absf(animal.leap_to.y - animal.leap_from.y) * 0.3, 0.0) + (animal.leap_lift if animal.leap_lift >= 0.0 else 0.35)
	animal.position = animal.leap_from.lerp(animal.leap_to, t) + Vector3.UP * (4.0 * lift * t * (1.0 - t))
	animal.hop += delta * animal.speed
	if t >= 1.0:
		animal.leaping = false
		animal.leap_lift = -1.0
		animal.position = animal.leap_to
		_arrive(animal, family)

func _move(animal: Animal, family: Family, delta: float) -> void:
	if animal.leaping:
		_leap_step(animal, family, delta)
		return
	var dx := animal.target.x - animal.position.x
	var dz := animal.target.y - animal.position.z
	var distance := sqrt(dx * dx + dz * dz)
	# Arrivé ; ou jamais arrivé (un obstacle qu'il ne voit pas) : il s'arrête là.
	if distance < 0.05 or animal.time_left < -3.0:
		_arrive(animal, family)
		return
	var info := family.info
	var step := minf(animal.speed * delta, distance)
	var nx := animal.position.x + dx / distance * step
	var nz := animal.position.z + dz / distance * step
	animal.heading = lerp_angle(animal.heading, atan2(dx, dz), minf(delta * TURN, 1.0))
	# 0.0.9.19 (#351) : au pied de son arbre (le tronc touché) : il y grimpe tout de suite.
	if animal.tree != null and animal.climb_phase == 1 and is_instance_valid(animal.tree) and Vector2(nx, nz).distance_to(animal.trunk) < _trunk_radius(animal.tree) + CLIMB_REACH:
		_arrive(animal, family)
		return
	if animal.den == SquirrelLife.VA and squirrels.at_trunk(animal, Vector2(nx, nz)):
		squirrels.start_climb(animal)
		return
	var ground := _ground(nx, nz, animal.position.y, animal.close)
	var rise := ground - animal.position.y
	if not _tree_hit:
		animal.inside = false
	# Un tronc, une marche trop haute, une chute trop grande (en fuite, il ose le double) : il s'arrête.
	if not animal.airborne and ((_tree_hit and not animal.inside) or rise > float(info.step_up) or rise < -float(info.drop) * (2.0 if animal.fleeing else 1.0)):
		_blocked(animal, family)
		return
	animal.position.x = nx
	animal.position.z = nz
	animal.hop += step
	# 0.0.9.5 (#59) : une sphère roule sur elle-même ; lancée sur le joueur, elle le touche en passant (une fois).
	if str(info.get("drawn", "")) == "sphere":
		var radius: float = float(info.height) * animal.size * 0.5
		animal.spin = (Basis(Vector3.UP.cross(Vector3(dx, 0.0, dz) / distance).normalized(), step / radius) * animal.spin).orthonormalized()
	if animal.charging and animal.hit_ready and observer_active:
		var reach: float = float(info.get("reach", 0.7)) + float(info.height) * animal.size * 0.5
		if Vector2(observer.x - nx, observer.z - nz).length() < reach and absf(observer.y - animal.position.y) < 1.6:
			animal.hit_ready = false
			attacked.emit(animal, family, int(info.get("bite", 1)), Vector3(dx, 0.0, dz) / distance)
	if animal.airborne:
		_fall_to(animal, ground, delta)
	elif rise < -0.12:
		animal.airborne = true
		animal.fall = 0.0
		animal.fell_from = animal.position.y
	else:
		animal.position.y = ground

func _fall_to(animal: Animal, ground: float, delta: float) -> void:
	animal.fall -= GRAVITY * delta
	animal.position.y += animal.fall * delta
	if animal.position.y <= ground:
		animal.position.y = ground
		animal.fall = 0.0
		animal.airborne = false
		# Tombé de haut (le sol creusé sous lui) : sitôt posé, il cherche à repartir.
		if animal.fell_from - ground > 0.4 and animal.state != Species.WALK and animal.state != Species.BOUND:
			animal.startled = true
			_idle(animal, Species.WATCH, rng.randf_range(0.6, 1.4))

# --- 0.0.9.5 : combat ---
# Un battu ne revient pas sous les yeux du joueur : sa famille doit être plus loin que ceci (m).
const RETURN_UNSEEN := 90.0
# Animaux dont la mort douce est finie, retirés après le passage de l'image.
var _defeated: Array = []
# Le joueur peut-il être blessé (Survie) ? Sinon (Créatif) un animal fâché le reste, mais ne riposte pas.
var observer_vulnerable := true
# Frappé (« celeste » : rien ne se passe ; « touche » ; « abattu » : mort douce), il riposte (attacked : dégâts, direction
# du coup), il s'éteint (defeated, à la fin de la mort douce).
signal attacked(animal: Animal, family: Family, damage: int, push: Vector3)
signal defeated(animal: Animal, family: Family)

static func can_be_struck(family: Family) -> bool:
	return int(family.info.kind) != Species.CELESTIAL and family.info.has("health")

# Le joueur frappe cet animal (mains, arme, épieu lancé) : « celeste » (on ne frappe pas un céleste : rien ne se passe),
# « abattu » (ses vies tombent à 0 : mort douce), « touche » (il se fâche et riposte), « " » (déjà en train de partir).
func strike(animal: Animal, family: Family, damage: int, from: Vector3) -> String:
	# 0.0.9.8 (#60) : Brioche n'est jamais blessé : il sursaute, puis il feule.
	if bool(family.info.get("unique", false)) and family.members.has(animal):
		return _brioche_struck(animal, family, from)
	if not can_be_struck(family):
		return _celestial_tapped(animal, family, from) if int(family.info.kind) == Species.CELESTIAL and family.members.has(animal) else "celeste"
	if animal.dying > 0.0 or not family.members.has(animal):
		return ""
	animal.health -= float(damage)
	animal.hurt_at = clock
	animal.flash = KNOCK_FLASH
	_trust_by(animal, family, "coups", -HIT_TRUST)
	_count(animal, family, "coups")
	animal.accepted = false
	animal.food = Vector3.INF
	animal.met = true
	family.touched = true
	dirty = true
	var entry := meeting_entry(family.species)
	entry.combattus = int(entry.get("combattus", 0)) + 1
	if animal.health <= 0.0 and bool(family.info.get("immortal", false)):
		# Le renard ne meurt jamais : à bout de forces, il s'enfuit dormir à son terrier.
		animal.health = 1.0
		animal.angry = 0.0
		animal.charging = false
		animal.bites_left = 0
		var nest := _nest(family, animal)
		if _path_ok(animal.position, nest, family.info):
			_go(animal, nest, Species.BOUND, float(family.info.flee), Species.SLEEP, rng.randf_range(40.0, 70.0))
			animal.fleeing = true
		else:
			var away := Vector2(animal.position.x - from.x, animal.position.z - from.z)
			_flee(animal, family, away, maxf(away.length(), 0.01))
		return "fuit"
	if animal.health <= 0.0:
		animal.health = 0.0
		animal.dying = DEFEAT_TIME
		animal.state = Species.SLEEP
		animal.speed = 0.0
		animal.angry = 0.0
		animal.charging = false
		animal.tree = null
		animal.leaping = false
		animal.leap_lift = -1.0
		_biters.erase(animal)
		entry.battus = int(entry.get("battus", 0)) + 1
		return "abattu"
	# 0.0.9.12 (#333) : Paix et Céleste : il ne se fâche pas (personne n'attaque le joueur).
	if animal.angry <= 0.0:
		animal.backing = false
	animal.angry = 0.0 if peaceful else float(family.info.get("anger", 12.0))
	animal.bite_wait = 0.5
	animal.rests_until = clock + KNOCK_TIME + float(family.info.breather) if family.info.has("breather") else -1.0
	animal.think = 0.0
	var bites: Array = family.info.get("bites", [99, 99])
	animal.bites_left = rng.randi_range(int(bites[0]), int(bites[1]))
	# 0.0.9.6 : un hostile frappé (même en Créatif, où il ne mord pas) : toute sa famille se fâche.
	if int(family.info.kind) == Species.HOSTILE and not peaceful:
		_rouse(animal, family, false)
	knock_back(animal, family, from)
	return "touche"

# 0.0.9.6 (demande de l'utilisateur : qu'on voie le coup) : le coup le repousse d'un petit bond en arrière, vite, sans
# passer à travers ce qui l'entoure (ni dans l'eau pour un animal du sol) ; un piranha recule dans l'eau.
func knock_back(animal: Animal, family: Family, from: Vector3) -> void:
	if Species.swims(family.info):
		var push := animal.position - from
		push = push.normalized() if push.length() > 0.01 else Vector3.FORWARD
		var aim := animal.position + push * KNOCK_DISTANCE * 0.7
		animal.target3 = _in_water(aim)
		animal.state = Species.BOUND
		animal.speed = float(family.info.flee) * 1.6
		animal.time_left = 0.5
		return
	var back := Vector2(animal.position.x - from.x, animal.position.z - from.z)
	if back.length() < 0.01 or animal.airborne or animal.state == Species.CLIMB:
		return
	var here := Vector2(animal.position.x, animal.position.z)
	for length: float in [KNOCK_DISTANCE, KNOCK_DISTANCE * 0.5]:
		var to := here + back.normalized() * length
		if not _path_ok(animal.position, to, family.info):
			continue
		var ground := _ground(to.x, to.y, animal.position.y, animal.close)
		if _tree_hit:
			continue
		animal.leaping = true
		animal.leap_from = animal.position
		animal.leap_to = Vector3(to.x, ground, to.y)
		animal.leap_at = 0.0
		animal.leap_time = KNOCK_TIME
		animal.leap_lift = 0.05 + float(family.info.height) * animal.size * 0.3
		animal.target = to
		animal.state = Species.BOUND
		animal.speed = length / KNOCK_TIME
		animal.then = Species.WATCH
		animal.then_time = 0.25
		animal.time_left = KNOCK_TIME
		animal.fleeing = false
		animal.airborne = false
		animal.fall = 0.0
		# Il garde la tête tournée vers celui qui l'a frappé.
		animal.heading = atan2(-back.x, -back.y)
		return

# 0.0.9.33 (demande de l'utilisateur) : l'élan d'une sphère : à moins de « run_up » mètres du joueur, elle roule d'abord en
# arrière (droit, ou un peu de côté), marque un temps, puis charge. Faux : assez loin, ou pas de place derrière elle.
const CHARGE_PAST := 3.0
const RUN_UP_PAUSE := 0.6

func _back_up(animal: Animal, info: Dictionary, back: Vector2, distance: float) -> bool:
	var missing := float(info.get("run_up", 0.0)) - distance
	if missing < 1.5:
		return false
	var from := Vector2(animal.position.x, animal.position.z)
	for side: float in [0.0, 0.5, -0.5]:
		var to := from + back.rotated(side) * missing
		if _path_ok(animal.position, to, info):
			_go(animal, to, Species.BOUND, float(info.run), Species.WATCH, RUN_UP_PAUSE)
			animal.backing = true
			animal.bite_wait = missing / float(info.run) + RUN_UP_PAUSE
			return true
	return false

# 0.0.9.58 (test du jeu : un rat poussait sans fin contre le tronc qui le séparait du joueur) : quelques pas de côté, là où
# le tronc ne le touche pas (de plus en plus en arrière), puis il repart droit sur le joueur ; encore arrêté : encore, du
# même côté ; après GO_AROUND_TRIES essais, de l'autre. Faux : pas de place, des deux côtés.
const GO_AROUND_TURNS := [60.0, 90.0, 125.0, 160.0]
const GO_AROUND := [1.3, 0.7]
const GO_AROUND_TRIES := 6
const GO_AROUND_STEP := 0.2

func _go_around(animal: Animal, info: Dictionary, toward: Vector2) -> bool:
	if animal.around == 0.0:
		animal.around = 1.0 if animal.rank % 2 == 0 else -1.0
	animal.rounds += 1
	if animal.rounds > GO_AROUND_TRIES:
		animal.rounds = 0
		animal.around = -animal.around
	var from := Vector2(animal.position.x, animal.position.z)
	for side: float in [animal.around, -animal.around]:
		for turn: float in GO_AROUND_TURNS:
			for far: float in GO_AROUND:
				var to := from + toward.rotated(side * deg_to_rad(turn)) * far
				if _path_ok(animal.position, to, info) and not _trunk_between(animal, to):
					animal.around = side
					animal.skirting = true
					_go(animal, to, Species.BOUND, float(info.run) * 1.1, Species.WATCH, 0.0)
					return true
	return false

# Un tronc touché sur ce petit trajet (par ses collisions, dès le premier pas, puis tous les GO_AROUND_STEP m).
func _trunk_between(animal: Animal, to: Vector2) -> bool:
	if not animal.close or _space == null:
		return false
	var from := Vector2(animal.position.x, animal.position.z)
	var length := from.distance_to(to)
	var steps := ceili(length / GO_AROUND_STEP)
	for index in range(steps + 1):
		var at := from.lerp(to, float(index) / steps if index > 0 else 0.03 / length)
		_tree_hit = false
		_ray_ground(at.x, animal.position.y, at.y)
		if _tree_hit:
			return true
	return false

# --- 0.0.9.59 (demandes de l'utilisateur) : le feu et les rats démons ---
# Un feu de camp allumé les tient à FIRE_FEAR m : le joueur près du feu, ils attendent autour (assez loin de lui pour ne pas
# être frappés sans risque) et reviennent dès qu'il en sort ou que le feu s'éteint ; le feu entre eux et lui : ils en font le
# tour. Une torche (tenue ou posée) ne les éloigne pas ; posée, ils la contournent au lieu de foncer dessus.
# Feux de camp et torches allumés posés (world_survival.gd, chaque seconde).
var fires: Array = []
var torches: Array = []
const FIRE_FEAR := 4.0
const FIRE_WAIT := 0.5
const FIRE_SPACE := 3.2
const TORCH_GAP := 0.8
# Plus haut ou plus bas que cela, un feu ne compte pas (une grotte) ; assez pour une pente raide.
const FLAME_HEIGHT := 5.0

# La première flamme de « spots » dont ce trajet s'approche à moins de « gap » m (s'en éloigner est permis) ; INF : aucune.
func _flame_on_way(from: Vector3, to: Vector2, spots: Array, gap: float) -> Vector2:
	var start := Vector2(from.x, from.z)
	var found := Vector2.INF
	var nearest := INF
	for spot: Vector3 in spots:
		if absf(spot.y - from.y) > FLAME_HEIGHT:
			continue
		var at := Vector2(spot.x, spot.z)
		var begin := start.distance_to(at)
		var least := at.distance_to(Geometry2D.get_closest_point_to_segment(at, start, to))
		if least < gap and least < begin - 0.05 and begin < nearest:
			nearest = begin
			found = at
	return found

# Le feu dont ce point est trop près ; INF : aucun.
func _fire_over(at: Vector2, height: float) -> Vector2:
	for spot: Vector3 in fires:
		if absf(spot.y - height) <= FLAME_HEIGHT and at.distance_to(Vector2(spot.x, spot.z)) < FIRE_FEAR:
			return Vector2(spot.x, spot.z)
	return Vector2.INF

# Fâché : vrai si un feu ou une torche change ce qu'il fait (il attend, ou fait le tour).
func _minds_flames(animal: Animal, info: Dictionary, here: Vector2, away: Vector2, distance: float, reach: float) -> bool:
	var from := Vector2(animal.position.x, animal.position.z)
	var fire := _fire_over(here, observer.y)
	if fire != Vector2.INF:
		_wait_by_fire(animal, info, here, fire)
		return true
	var gap := FIRE_FEAR
	fire = _flame_on_way(animal.position, here, fires, gap)
	if fire == Vector2.INF:
		if distance <= reach + 0.15:
			return false
		gap = TORCH_GAP
		fire = _flame_on_way(animal.position, here + away / maxf(distance, 0.01) * reach, torches, gap)
		# Le joueur contre la torche : elle ne le protège pas.
		if fire == Vector2.INF or here.distance_to(fire) < gap + reach:
			return false
	var out := from - fire
	out = out.normalized() if out.length() > 0.05 else -toward_player(from, here)
	var turn := out.angle_to(here - fire)
	# Presque en face : toujours du même côté.
	if absf(turn) > 2.4:
		if animal.around == 0.0:
			animal.around = 1.0 if animal.rank % 2 == 0 else -1.0
		turn = absf(turn) * animal.around
	_biters.erase(animal)
	_go(animal, fire + out.rotated(clampf(turn, -0.7, 0.7)) * (gap * 1.08 + 0.15), Species.BOUND, float(info.run) * 1.1, Species.WATCH, 0.0)
	return true

func toward_player(from: Vector2, here: Vector2) -> Vector2:
	return (here - from).normalized() if from.distance_to(here) > 0.05 else Vector2.RIGHT

# Le joueur est près du feu : attendre au bord de la lumière, face à lui, en faisant parfois quelques pas.
func _wait_by_fire(animal: Animal, info: Dictionary, here: Vector2, fire: Vector2) -> void:
	_biters.erase(animal)
	var from := Vector2(animal.position.x, animal.position.z)
	var out := from - fire
	var gap := FIRE_FEAR + FIRE_WAIT + float(animal.rank % 3) * 0.4
	var calm := out.length() >= FIRE_FEAR and out.length() <= gap + 1.5 and from.distance_to(here) >= FIRE_SPACE
	if animal.time_left > 0.0:
		if calm and animal.state in [Species.WALK, Species.WATCH]:
			return
		if animal.state == Species.BOUND and animal.target.distance_to(fire) >= FIRE_FEAR and animal.target.distance_to(here) >= FIRE_SPACE:
			return
	if calm and rng.randf() < 0.5:
		_wait_facing(animal, here, rng.randf_range(1.0, 2.5))
		return
	out = out.normalized() if out.length() > 0.05 else -toward_player(from, here)
	var side := 0.4 if rng.randf() < 0.5 else -0.4
	for turn: float in ([side, -side] if calm else [0.0, 0.5, -0.5, 1.0, -1.0]):
		var to := fire + out.rotated(turn) * gap
		if to.distance_to(here) < FIRE_SPACE:
			to = here + toward_player(here, to) * (FIRE_SPACE + 0.3)
		if _path_ok(animal.position, to, info):
			_go(animal, to, Species.WALK if calm else Species.BOUND, float(info.walk) if calm else float(info.run) * 1.1, Species.WATCH, rng.randf_range(1.0, 2.5))
			return
	_wait_facing(animal, here, 0.6)

func _wait_facing(animal: Animal, here: Vector2, seconds: float) -> void:
	_idle(animal, Species.WATCH, seconds)
	animal.heading = atan2(here.x - animal.position.x, here.y - animal.position.z)

# Pas fâché, mais un feu brûle trop près : il s'en éloigne tout droit (ou de côté). Faux : pas de feu, ou pas de place.
func _leave_fire(animal: Animal, info: Dictionary) -> bool:
	var from := Vector2(animal.position.x, animal.position.z)
	var fire := _fire_over(from, animal.position.y)
	if fire == Vector2.INF:
		return false
	if animal.state == Species.BOUND and animal.time_left > 0.0 and animal.target.distance_to(fire) >= FIRE_FEAR:
		return true
	var out := (from - fire).normalized() if from.distance_to(fire) > 0.05 else Vector2.from_angle(rng.randf() * TAU)
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var to := fire + out.rotated(turn) * (FIRE_FEAR + 1.0)
		if _path_ok(animal.position, to, info):
			_go(animal, to, Species.BOUND, float(info.run) * 1.1, Species.WATCH, rng.randf_range(1.0, 3.0))
			return true
	return false

# 0.0.9.59 : là où sera le joueur quand la sphère l'atteindra, s'il continue tout droit (LEAD_MOST m d'avance au plus) : un
# changement de direction suffit à l'éviter.
const LEAD_MOST := 5.0

func _lead(from: Vector2, here: Vector2, speed: float) -> Vector2:
	if observer_motion.length() < 0.5:
		return here
	var aim := here
	for turn in range(2):
		aim = here + (observer_motion * from.distance_to(aim) / speed).limit_length(LEAD_MOST)
	return aim

# Riposte d'un animal fâché. Vrai : il s'en occupe (rien d'autre à décider maintenant).
func _attack(animal: Animal, family: Family, away: Vector2, distance: float) -> bool:
	var info := family.info
	var toward := -away / distance if distance > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	var here := Vector2(observer.x, observer.z)
	if animal.detour:
		animal.detour = false
		animal.skirting = false
		if _go_around(animal, info, toward):
			return true
	if animal.skirting:
		if animal.state == Species.BOUND and animal.time_left > 0.0:
			return true
		animal.skirting = false
	if str(info.get("attack", "")) == "roule":
		# La sphère prend son élan puis fonce droit sur le joueur, le dépasse de quelques mètres, revient.
		# 0.0.9.33 : elle recule pour prendre son élan : jusqu'au bout.
		if animal.backing and animal.state == Species.BOUND:
			return true
		if animal.bite_wait > 0.0:
			_idle(animal, Species.WATCH, animal.bite_wait)
			animal.heading = atan2(toward.x, toward.y)
			return true
		if not animal.backing and _back_up(animal, info, -toward, distance):
			return true
		animal.backing = false
		# 0.0.9.59 : elle vise là où il va (s'il a la place d'y aller).
		if info.has("leads"):
			var from := Vector2(animal.position.x, animal.position.z)
			var aim := _lead(from, here, float(info.charge))
			if aim.distance_to(from) > 0.5 and _path_ok(animal.position, aim, info):
				here = aim
				toward = (aim - from).normalized()
		# Elle le dépasse de « past » mètres, moins si le terrain ne s'y prête pas (eau, trou, rocher, pente).
		var past := float(info.get("past", CHARGE_PAST))
		while past > CHARGE_PAST and not _path_ok(animal.position, here + toward * past, info):
			past = maxf(past - 2.0, CHARGE_PAST)
		var to := here + toward * past
		_go(animal, to, Species.BOUND, float(info.get("charge", info.run)), Species.WATCH, 0.6)
		animal.charging = true
		animal.hit_ready = observer_vulnerable
		animal.bite_wait = float(info.get("bite_every", 1.5))
		return true
	# « mord » : il vient tout près, mord, recommence (0.0.9.6 : les hostiles) ; le renard, ses une ou deux morsures
	# données, s'éloigne (il reste fâché, mais fuit le joueur).
	if animal.bites_left <= 0:
		animal.angry = 0.0
		_biters.erase(animal)
		return false
	# 0.0.9.46 (#397) : il vient de mordre ou d'être frappé : il souffle, face au joueur.
	if animal.rests_until > clock:
		if animal.state == Species.BITE and animal.time_left > 0.0:
			return true
		_idle(animal, Species.WATCH, animal.rests_until - clock)
		animal.heading = atan2(toward.x, toward.y)
		return true
	var reach := float(info.get("reach", 0.8))
	# 0.0.9.59 : un feu de camp le tient à distance, une torche posée se contourne.
	if info.has("fears_fire") and not (fires.is_empty() and torches.is_empty()) and _minds_flames(animal, info, here, away, distance, reach):
		return true
	# 0.0.9.6 (#326) : max_biters mordent déjà : il tourne autour du joueur, à un pas, et prendra la première place
	# libre (celui qu'on bat, ou qui s'éloigne, la laisse).
	if not _biters.has(animal) and _biters.size() >= max_biters and distance < reach + 3.0:
		if animal.state in [Species.WALK, Species.WATCH] and animal.time_left > 0.0:
			return true
		var ring := here + (away / maxf(distance, 0.01)).rotated(rng.randf_range(-1.0, 1.0)) * (reach + rng.randf_range(0.7, 1.3))
		if _path_ok(animal.position, ring, info):
			# 0.0.9.7 (signalé : ils tournent trop vite autour de nous) : au pas, et ils attendent un moment sur place.
			_go(animal, ring, Species.WALK, float(info.walk), Species.WATCH, rng.randf_range(1.5, 3.0))
		else:
			_idle(animal, Species.WATCH, rng.randf_range(1.5, 3.0))
			animal.heading = atan2(toward.x, toward.y)
		return true
	if distance > reach + 0.15:
		# Chacun de son côté (pas tous au même endroit) : un petit écart selon son rang.
		var side := (float(animal.rank % 5) - 2.0) * 0.35
		var spot := here + (away / maxf(distance, 0.01)).rotated(side) * reach
		_go(animal, spot, Species.BOUND, float(info.run) * 1.1, Species.WATCH, 0.3)
		return true
	animal.heading = atan2(toward.x, toward.y)
	if animal.bite_wait <= 0.0 and observer_vulnerable:
		_biters[animal] = family
		_idle(animal, Species.BITE, 0.5)
		animal.bite_wait = float(info.get("bite_every", 1.5))
		if info.has("breather"):
			animal.rests_until = clock + 0.5 + float(info.breather)
		animal.bites_left -= 1
		attacked.emit(animal, family, Species.bite_damage(info, rng), Vector3(toward.x, 0.0, toward.y))
		return true
	_idle(animal, Species.WATCH, maxf(animal.bite_wait, 0.3))
	return true

# --- 0.0.9.6 (#326) : hostiles ---
# Mordeurs en ce moment (animal → famille), max_biters au plus (#333 : 2, 3 ou 4 selon la difficulté).
var _biters: Dictionary = {}
var max_biters := MAX_BITERS
# 0.0.9.12 (#333, difficulté du monde, world.gd) : Paix et Céleste : personne n'attaque le joueur (les hostiles ne le
# voient plus comme une proie, un neutre frappé ne se fâche pas) ; Céleste : en plus, les célestes acceptent toujours le
# joueur (confiance au plus haut : ni fuite, ni refus de caresse).
var peaceful := false
var celestial_mode := false

func trusts_always(family: Family) -> bool:
	return celestial_mode and int(family.info.kind) == Species.CELESTIAL
# Un hostile a vu le joueur : sa famille se fâche (son cri : world.gd).
signal roused(animal: Animal, family: Family)

# Distance où ce hostile voit le joueur : debout, accroupi, en dormant.
func sight_of(animal: Animal, family: Family) -> float:
	var info := family.info
	var sight := float(info.get("aggro", 8.0))
	if animal.state == Species.SLEEP:
		sight = float(info.get("aggro_asleep", sight * 0.4))
	elif observer_quiet:
		sight = float(info.get("aggro_crouched", sight * 0.65))
	return _seen_from(info, sight)

# 0.1.4.1 (#528) : « Ils t'attaquent ». Toujours sous la distance où il abandonne (chase) : sinon, il se fâcherait et se calmerait sans arrêt.
func _seen_from(info: Dictionary, sight: float) -> float:
	return minf(sight * attack_share, maxf(float(info.get("chase", ANGER_REACH)) - 1.0, sight))

# Toute la famille se fâche (ceux qui dormaient se réveillent), chacun avec un petit décalage (pas tous ensemble).
func _rouse(seen_by: Animal, family: Family, call := true) -> void:
	var bites: Array = family.info.get("bites", [99, 99])
	for other: Animal in family.members:
		if other.dying > 0.0:
			continue
		if other.angry <= 0.0:
			other.bites_left = rng.randi_range(int(bites[0]), int(bites[1]))
			other.bite_wait = maxf(other.bite_wait, rng.randf_range(0.2, 0.9))
			other.think = rng.randf_range(0.0, 0.35) if other != seen_by else 0.0
		other.angry = float(family.info.get("anger", 12.0))
		other.accepted = false
		if other.state == Species.SLEEP or other.state == Species.EAT or other.state == Species.REST:
			other.state = Species.WATCH
			other.time_left = 0.0
	if call:
		roused.emit(seen_by, family)

# Les mordeurs partis (battus, calmés, éloignés, plus simulés de près) laissent leur place.
func _update_biters() -> void:
	for biter: Animal in _biters.keys():
		var family: Family = _biters[biter]
		var reach := float(family.info.get("reach", 0.8)) + 1.2
		if biter.dying > 0.0 or biter.angry <= 0.0 or family.level != NEAR or not family.members.has(biter) or biter.distance > reach:
			_biters.erase(biter)

# --- 0.0.9.6 (#326) : piranhas ---
func _surface(x: float, z: float) -> float:
	return world.water_surface(Vector2(x, z)) if world != null else terrain.water_level_at(Vector2(x, z))

# Ce point, ramené dans l'eau (entre le fond et la surface) ; sans eau assez profonde : là où il est.
func _in_water(at: Vector3) -> Vector3:
	var bottom := _floor(at.x, at.z) + FISH_FLOOR
	var top := _surface(at.x, at.z) - FISH_TOP
	return Vector3(at.x, clampf(at.y, bottom, maxf(top, bottom)), at.z)

func _water_ok(at: Vector2) -> bool:
	return _surface(at.x, at.y) - _floor(at.x, at.y) >= Species.FISH_DEPTH

# Hauteur de repos : au sol, ou à mi-eau pour un poisson.
func _rest_height(family: Family, at: Vector2) -> float:
	var ground := _floor(at.x, at.y)
	if not Species.swims(family.info):
		return ground
	var top := _surface(at.x, at.y)
	return lerpf(ground + FISH_FLOOR, maxf(top - FISH_TOP, ground + FISH_FLOOR), 0.35 + 0.3 * rng.randf())

# Le joueur nage-t-il dans les eaux de cette famille (son lac, son territoire) ?
func _in_its_water(family: Family) -> bool:
	if not observer_active or Vector2(observer.x, observer.z).distance_to(family.home) > territory(family) + 3.0:
		return false
	return observer.y < _surface(observer.x, observer.z) - 0.25

func _fish_step(animal: Animal, family: Family, delta: float) -> void:
	if animal.think <= 0.0 and thinks < _think_limit:
		thinks += 1
		_fish_think(animal, family)
	_swim(animal, family, delta)

func _fish_think(animal: Animal, family: Family) -> void:
	var info := family.info
	var chest := observer + Vector3.UP * 0.7
	var offset := chest - animal.position
	var distance := offset.length()
	animal.distance = distance
	animal.think = (THINK_NEAR if distance < 24.0 else THINK_FAR) * rng.randf_range(0.85, 1.15)
	animal.stride = 1 if distance < STRIDE_2 else (2 if distance < STRIDE_4 else 4)
	if animal.state == Species.BOUND and animal.time_left > 0.0 and animal.angry <= 0.0:
		return
	var in_water := _in_its_water(family)
	if in_water:
		_notice(animal, family, distance)
		if animal.angry <= 0.0 and observer_vulnerable and distance < _seen_from(info, float(info.get("aggro", 9.0))):
			_rouse(animal, family)
	if animal.angry > 0.0:
		if distance > float(info.get("chase", ANGER_REACH)):
			animal.angry = 0.0
			_biters.erase(animal)
		elif in_water:
			_fish_attack(animal, family, offset, distance)
			return
	_fish_wander(animal, family)

# Mordre le joueur qui nage : approcher, mordre (bite_every), max_biters au plus ; les autres tournent autour.
func _fish_attack(animal: Animal, family: Family, offset: Vector3, distance: float) -> void:
	var info := family.info
	var reach := float(info.get("reach", 0.42))
	var chest := observer + Vector3.UP * 0.7
	var toward := offset / maxf(distance, 0.01)
	if not _biters.has(animal) and _biters.size() >= max_biters:
		if animal.state == Species.WALK and animal.time_left > 0.0:
			return
		var around := Vector3(toward.x, 0.0, toward.z).rotated(Vector3.UP, rng.randf_range(1.2, 2.4) * (1.0 if rng.randf() < 0.5 else -1.0))
		animal.target3 = _in_water(chest - around.normalized() * (reach + rng.randf_range(0.6, 1.2)) + Vector3.UP * rng.randf_range(-0.4, 0.2))
		animal.state = Species.WALK
		animal.speed = float(info.run) * 0.7
		animal.time_left = 1.0
		return
	if distance > reach + 0.1:
		var side := Vector3(-toward.z, 0.0, toward.x) * (float(animal.rank % 3) - 1.0) * 0.25
		animal.target3 = _in_water(chest - toward * reach * 0.8 + side)
		animal.state = Species.BOUND
		animal.speed = float(info.run)
		animal.time_left = 0.6
		return
	if animal.bite_wait <= 0.0 and observer_vulnerable:
		_biters[animal] = family
		animal.state = Species.BITE
		animal.speed = 0.0
		animal.time_left = 0.3
		animal.bite_wait = float(info.get("bite_every", 1.0))
		attacked.emit(animal, family, Species.bite_damage(info, rng), Vector3(toward.x, 0.0, toward.z))

# Promenade en banc : le premier du banc va d'un endroit du lac à un autre, les autres le suivent de près.
func _fish_wander(animal: Animal, family: Family) -> void:
	if (animal.state == Species.WALK or animal.state == Species.BOUND) and animal.time_left > 0.0:
		return
	if animal.state == Species.REST and animal.time_left > 0.0:
		return
	var info := family.info
	var leader: Animal = family.members[0] if not family.members.is_empty() else animal
	var goal := Vector2.INF
	for attempt in range(4):
		var tried: Vector2
		if leader == animal:
			tried = family.home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * territory(family)
		else:
			tried = Vector2(leader.position.x, leader.position.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.4, 1.6)
		if _water_ok(tried):
			goal = tried
			break
	if goal == Vector2.INF:
		animal.state = Species.REST
		animal.time_left = rng.randf_range(0.5, 1.5)
		return
	var depth := lerpf(_floor(goal.x, goal.y) + FISH_FLOOR, _surface(goal.x, goal.y) - FISH_TOP, rng.randf_range(0.25, 0.8))
	animal.target3 = Vector3(goal.x, depth, goal.y)
	var burst := rng.randf() < 0.15
	animal.state = Species.BOUND if burst else Species.WALK
	animal.speed = float(info.run) * 0.6 if burst else float(info.walk) * rng.randf_range(0.8, 1.3)
	animal.time_left = animal.position.distance_to(animal.target3) / maxf(animal.speed, 0.05) + 0.5

# Nage vers son but, toujours dans l'eau ; arrivé (ou arrêté par le bord), il flotte un moment.
func _swim(animal: Animal, family: Family, delta: float) -> void:
	if animal.state == Species.WALK or animal.state == Species.BOUND:
		var offset := animal.target3 - animal.position
		var distance := offset.length()
		if distance < 0.06 or animal.time_left < -2.0:
			animal.state = Species.REST
			animal.speed = 0.0
			animal.time_left = rng.randf_range(0.6, 2.5) if animal.angry <= 0.0 else 0.1
		else:
			var step := minf(animal.speed * delta, distance)
			var next := animal.position + offset / distance * step
			# 0.0.9.51 (optimisation) : le fond et la surface lus une seule fois (comme _water_ok, puis _in_water).
			var ground := _floor(next.x, next.z)
			var level := _surface(next.x, next.z)
			if level - ground < Species.FISH_DEPTH:
				animal.state = Species.REST
				animal.speed = 0.0
				animal.time_left = 0.3
				animal.think = 0.0
			else:
				var bottom := ground + FISH_FLOOR
				animal.position = Vector3(next.x, clampf(next.y, bottom, maxf(level - FISH_TOP, bottom)), next.z)
				var flat := Vector2(offset.x, offset.z).length()
				if flat > 0.02:
					animal.heading = lerp_angle(animal.heading, atan2(offset.x, offset.z), minf(delta * TURN * 0.6, 1.0))
				animal.pitch = lerpf(animal.pitch, clampf(-atan2(offset.y, maxf(flat, 0.01)), -0.5, 0.5), minf(delta * 4.0, 1.0))
	else:
		animal.pitch = lerpf(animal.pitch, 0.0, minf(delta * 2.0, 1.0))
		# Le niveau de l'eau a pu changer : toujours dedans.
		animal.position = _in_water(animal.position)
	# Battement de la queue (dessin) : plus vif en nageant vite.
	animal.hop += delta * (1.0 + animal.speed * 3.0)

# Simulation lointaine, rattrapage, retour : une place dans l'eau du territoire, à mi-profondeur.
func _place_fish(family: Family, animal: Animal) -> void:
	animal.state = Species.REST
	animal.time_left = rng.randf_range(2.0, 8.0)
	for attempt in range(4):
		var at := family.home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * territory(family) * 0.7
		if Species.fish_spot_ok(terrain, at):
			animal.position = Vector3(at.x, _rest_height(family, at), at.y)
			animal.heading = rng.randf() * TAU
			return
	animal.position = _in_water(animal.position)

# Les vies remontent petit à petit (pas tout de suite après un coup).
func _heal(animal: Animal, family: Family, seconds: float) -> void:
	if animal.health < 0.0 or animal.dying > 0.0:
		return
	var most := float(family.info.get("health", 0.0))
	if animal.health >= most or clock - animal.hurt_at < REGEN_AFTER:
		return
	animal.health = minf(animal.health + seconds / REGEN_EVERY, most)

# La mort douce est finie : il quitte sa famille ; elle le retrouvera (un par jour de jeu), sauf s'il avait été posé en
# Créatif.
func _remove_defeated(animal: Animal, family: Family) -> void:
	if not family.members.has(animal):
		return
	defeated.emit(animal, family)
	remove_animal(animal, family)
	if not family.placed and bool(family.info.get("returns", true)):
		family.beaten += 1
		family.return_day = origin_day()

# 0.0.9.58 : avant d'enregistrer : ceux qui s'éteignent encore partent tout de suite (avant : quitter à ce moment-là les
# ressuscitait, et leur viande était perdue).
func fading() -> bool:
	return near.any(func(family: Family) -> bool: return family.members.any(func(animal: Animal) -> bool: return animal.dying > 0.0))

func finish_defeated() -> void:
	for family: Family in families:
		for animal: Animal in family.members.duplicate():
			if animal.dying > 0.0:
				_remove_defeated(animal, family)
	_defeated.clear()

# Un battu revient : un adulte, sur son territoire, au plus un par jour de jeu.
func _return_one(family: Family) -> void:
	var day := origin_day()
	if day <= family.return_day:
		return
	if family.return_day < 0:
		# Battu aujourd'hui : il reviendra demain au plus tôt.
		family.return_day = day
		dirty = true
		return
	var info := family.info
	var at := family.home
	for attempt in range(6):
		var tried := family.home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * territory(family) * 0.6
		if Species.fish_spot_ok(terrain, tried) if Species.swims(info) else Species.spot_ok(terrain, tried, info):
			at = tried
			break
	var animal := Animal.new()
	animal.rank = family.members.size()
	var sizes: Array = info.adult_size
	animal.size = rng.randf_range(float(sizes[0]), float(sizes[1]))
	animal.position = Vector3(at.x, _rest_height(family, at), at.y)
	animal.heading = rng.randf() * TAU
	animal.state = Species.REST
	animal.time_left = rng.randf_range(1.0, 4.0)
	animal.trust = first_trust(family, animal.rank)
	if info.has("health"):
		animal.health = float(info.health)
	family.members.append(animal)
	family.beaten -= 1
	family.return_day = day
	family.touched = true
	dirty = true

# --- 0.0.9.5 : célestes rassurés ---
# Un des leurs tranquille près du joueur : sa famille (effet entier), son espèce (moitié), un autre céleste (quart).
var _company_families: Dictionary = {}
var _company_species: Dictionary = {}
var _company_any := false

func _update_company() -> void:
	_company_families.clear()
	_company_species.clear()
	_company_any = false
	if not observer_active:
		return
	for family: Family in near:
		if int(family.info.kind) != Species.CELESTIAL:
			continue
		for animal: Animal in family.members:
			if animal.accepted and animal.position.distance_to(observer) < COMPANY_DISTANCE:
				_company_families[family] = true
				_company_species[family.species] = true
				_company_any = true
				break

func _company(family: Family) -> float:
	if not _company_any or int(family.info.kind) != Species.CELESTIAL:
		return 0.0
	if _company_families.has(family):
		return 1.0
	return 0.5 if _company_species.has(family.species) else 0.25

# Rassuré en ce moment : de sa force à rien, sur REASSURE_TIME secondes.
static func _calm(animal: Animal) -> float:
	return animal.calm_power * clampf(animal.calm_left / REASSURE_TIME, 0.0, 1.0) if animal.calm_left > 0.0 else 0.0

# Un céleste vient de manger ce que le joueur lui a donné : ceux qui le voient (éveillés, à moins de REASSURE_REACH) ont
# moins peur pendant un moment et un peu plus confiance.
func _reassure(fed: Animal, fed_family: Family) -> void:
	if int(fed_family.info.kind) != Species.CELESTIAL:
		return
	for family: Family in near:
		if int(family.info.kind) != Species.CELESTIAL:
			continue
		var power := 1.0 if family == fed_family else (0.5 if family.species == fed_family.species else 0.25)
		for other: Animal in family.members:
			if other == fed or other.state == Species.SLEEP or other.dying > 0.0 or other.position.distance_to(fed.position) > REASSURE_REACH:
				continue
			_trust_by(other, family, "rassure", REASSURE_TRUST * power)
			if power >= _calm(other):
				other.calm_power = power
				other.calm_left = REASSURE_TIME
			dirty = true

# --- 0.0.9.5 (#150) : grimper aux arbres ---

# « tree » sans type : l'arbre a pu être déchargé (0.0.9.37 : l'écureuil accroché restait bloqué, avec une erreur).
func _tree_standing(tree: Variant) -> bool:
	if not is_instance_valid(tree) or not tree.is_inside_tree():
		return false
	return not (world != null and world.has_method("_tree_is_lying") and world._tree_is_lying(tree))

# Un tronc debout à moins de CLIMB_SEARCH, pas du côté du joueur : il y court (puis y grimpe, _arrive). Faux sinon.
# 0.0.9.19 (#351) : « calm » : sans danger, il va de lui-même faire un tour sur un tronc (au trot), et y reste plus longtemps.
func _go_climb(animal: Animal, family: Family, away: Vector2, calm := false) -> bool:
	if _space == null or not animal.close or animal.airborne or animal.leaping or picks >= PICKS_PER_FRAME:
		return false
	picks += 1
	var shape := SphereShape3D.new()
	shape.radius = CLIMB_SEARCH
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, animal.position + Vector3.UP)
	query.collision_mask = 1
	query.exclude = _exclude
	var from := Vector2(animal.position.x, animal.position.z)
	var me := Vector2(observer.x, observer.z)
	var best: Node3D = null
	var best_distance := INF
	for found: Dictionary in _space.intersect_shape(query, 24):
		var body: Variant = found.get("collider")
		if not body is Node3D or not (body as Node).is_in_group("trees") or not _tree_standing(body):
			continue
		var at := Vector2((body as Node3D).global_position.x, (body as Node3D).global_position.z)
		var distance := from.distance_to(at)
		# Pas un arbre où il faudrait passer près du joueur.
		if at.distance_to(me) < 1.5 or (at - from).dot(-away) > 0.0 and at.distance_to(me) < from.distance_to(me):
			continue
		if distance < best_distance:
			best_distance = distance
			best = body
	if best == null:
		return false
	var trunk := Vector2(best.global_position.x, best.global_position.z)
	var radius := _trunk_radius(best)
	var side := (from - trunk).normalized() if from.distance_to(trunk) > 0.05 else Vector2.from_angle(rng.randf() * TAU)
	var foot := trunk + side * (radius + 0.08)
	# Il faut pouvoir y aller (perché, acculé : pas d'arbre).
	if not _path_ok(animal.position, foot, family.info):
		return false
	animal.tree = best
	animal.trunk = trunk
	animal.climb_phase = 1
	# Pas plus haut que la moitié de l'arbre environ (3 m pour un petit noisetier, 9,6 m pour un grand pommier).
	animal.climb_top = minf(rng.randf_range(CLIMB_HEIGHT.x, CLIMB_HEIGHT.y), 0.45 * (2.4 + 1.3 * int(best.get_meta("size", 3))))
	animal.climb_wait = rng.randf_range(CLIMB_WAIT_CALM.x, CLIMB_WAIT_CALM.y) if calm else rng.randf_range(CLIMB_WAIT.x, CLIMB_WAIT.y)
	_go(animal, foot, Species.BOUND, float(family.info.run) if calm else float(family.info.flee), Species.WATCH, 0.2)
	animal.fleeing = not calm
	return true

# Rayon du tronc (sa forme de collision : un cylindre ou une capsule), 0,2 m sinon.
static func _trunk_radius(tree: Node3D) -> float:
	# 0.0.9.19 (#351) : près du joueur, un arbre a aussi ses tiges et ses branches basses (« Tige ») : le tronc vient de
	# son espèce et de sa taille, pas de la première forme trouvée.
	if tree.has_meta("kind"):
		return Trees.trunk(int(tree.get_meta("kind")), int(tree.get_meta("size", 3))).x * absf(tree.scale.x)
	for child in tree.get_children():
		if child is CollisionShape3D:
			var shape: Shape3D = (child as CollisionShape3D).shape
			if shape is CylinderShape3D:
				return (shape as CylinderShape3D).radius
			if shape is CapsuleShape3D:
				return (shape as CapsuleShape3D).radius
	return 0.2

# Accroché au tronc : monter (phase 1), attendre (0) que le joueur s'éloigne, redescendre (-1). L'arbre n'est plus
# debout : il saute.
func _climb_think(animal: Animal, family: Family, distance: float) -> void:
	if not _tree_standing(animal.tree):
		_jump_off(animal)
		return
	if animal.climb_phase == 0:
		var calm := not observer_active or distance > float(family.info.calm_at) * 0.7
		if calm and animal.climb_wait <= 0.0:
			animal.climb_phase = -1

func _climb_step(animal: Animal, family: Family, delta: float) -> void:
	match animal.climb_phase:
		1:
			animal.position.y = minf(animal.position.y + CLIMB_SPEED * delta, animal.climb_base + animal.climb_top)
			animal.hop += CLIMB_SPEED * delta
			if animal.position.y >= animal.climb_base + animal.climb_top - 0.001:
				animal.climb_phase = 0
		0:
			animal.climb_wait -= delta
		-1:
			animal.position.y -= CLIMB_SPEED * delta
			animal.hop += CLIMB_SPEED * delta
			# 0.0.9.37 (#371) : il se retourne et descend la tête en bas.
			animal.flip = minf(animal.flip + delta / SquirrelLife.FLIP_TIME, 1.0)
			if animal.position.y <= animal.climb_base:
				animal.position.y = animal.climb_base
				animal.tree = null
				animal.climb_phase = 0
				animal.heading += PI
				_idle(animal, Species.WATCH, rng.randf_range(1.0, 2.0))
				animal.startled = true

# L'arbre est tombé (abattu) : il saute et retombe au sol, un peu à l'écart du tronc.
func _jump_off(animal: Animal) -> void:
	var out := Vector2(animal.position.x, animal.position.z) - animal.trunk
	out = out.normalized() if out.length() > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	animal.position.x += out.x * 0.4
	animal.position.z += out.y * 0.4
	animal.tree = null
	animal.climb_phase = 0
	_idle(animal, Species.WATCH, 0.5)
	animal.airborne = true
	animal.fall = 1.5
	animal.fell_from = animal.position.y
	animal.startled = true

# --- 0.0.9.3 : caractère ---

# Jour et heure sans monde (tests).
var day_number := 0

# Confiance de départ d'un animal (avant toute rencontre) : celle de l'espèce, plus ou moins « shy » selon sa graine.
static func first_trust(family: Family, rank: int) -> float:
	var info := family.info
	var spread: float = float(info.get("shy", 0.0))
	var roll := float(posmod(hash([family.seed, rank, "confiance"]), 1001)) / 1000.0
	return clampf(float(info.get("trust", 0.1)) + (roll * 2.0 - 1.0) * spread, 0.0, 1.0)

static func likes(family: Family, item: String) -> bool:
	return not item.is_empty() and item in family.info.get("likes", [])

# Humeur (-1 à 1) : elle change au fil du jour, et d'un jour à l'autre, différente pour chacun (tirée de sa graine).
func mood_of(animal: Animal, family: Family) -> float:
	var minutes := origin_time()
	var day := origin_day()
	var personal := float(posmod(hash([family.seed, animal.rank, "humeur"]), 1000)) / 1000.0
	var daily := float(posmod(hash([family.seed, animal.rank, day]), 1000)) / 1000.0 * 2.0 - 1.0
	return clampf(0.6 * sin(TAU * (minutes / DayNight.DAY + personal)) + 0.4 * daily, -1.0, 1.0)

# Envie de laisser le joueur approcher : confiance, humeur, ce qu'il tient (« item » : ce qu'il aime ?), sa façon de venir.
func trust_score(animal: Animal, family: Family, item: String) -> float:
	var score := animal.trust + MOOD_WEIGHT * mood_of(animal, family)
	if likes(family, item):
		score += FOOD_WEIGHT
	if observer_quiet:
		score += QUIET_WEIGHT
	if observer_speed > RUSH_SPEED:
		score -= RUSH_WEIGHT
	# 0.0.9.5 : rassuré (il a vu un des siens nourri), un des leurs tranquille près du joueur.
	score += CALM_WEIGHT * _calm(animal) + COMPANY_WEIGHT * _company(family)
	# 0.0.9.8 (#60) : Brioche : l'humeur du jour et la rancune des coups.
	if bool(family.info.get("unique", false)):
		score += DAY_MOOD_WEIGHT * day_mood(family)
	return score - animal.grudge

func accepts(animal: Animal, family: Family) -> bool:
	if trusts_always(family):
		return true
	return trust_score(animal, family, observer_holds) >= ACCEPT

# Le joueur près de lui : première rencontre (la première impression compte), « vu », « approché ».
func _notice(animal: Animal, family: Family, distance: float) -> void:
	if not animal.met and distance < float(family.info.calm_at):
		animal.met = true
		dirty = true
		# 0.0.9.8 (#60) : pour Brioche, la première impression compte double.
		var weight := float(family.info.get("first_impression", 1.0))
		if observer_speed > RUSH_SPEED:
			_trust_by(animal, family, "rencontre", -BAD_IMPRESSION * weight)
		elif observer_quiet or likes(family, observer_holds):
			_trust_by(animal, family, "rencontre", GOOD_IMPRESSION * weight)
	if not animal.seen and distance < SEE_DISTANCE:
		var toward := animal.position + Vector3.UP * float(family.info.height) * 0.5 - observer
		if observer_look == Vector3.ZERO or toward.normalized().dot(observer_look) > 0.5:
			animal.seen = true
			dirty = true
			var entry := meeting_entry(family.species)
			entry.vus = int(entry.vus) + 1
	if animal.accepted and distance < APPROACH_DISTANCE and clock - animal.approached_at > APPROACH_EVERY:
		animal.approached_at = clock
		var entry := meeting_entry(family.species)
		entry.approches = int(entry.approches) + 1

# D'où il voit ce qu'il aime dans la main du joueur (0.1.4.1, #528 : « Ils viennent vers toi »).
func food_reach(info: Dictionary) -> float:
	return float(info.get("beg_at", float(info.flee_at) * BEG_REACH)) * come_share

# Il a vu ce qu'il aime : il vient attendre tout près, devant le joueur. Faux s'il n'y a pas de chemin.
func _greet(animal: Animal, family: Family, distance: float) -> bool:
	var me := Vector2(observer.x, observer.z)
	var from := Vector2(animal.position.x, animal.position.z)
	var to := me + (from - me).normalized() * BEG_DISTANCE if distance > 0.01 else from
	if picks >= PICKS_PER_FRAME:
		return false
	picks += 1
	if not _path_ok(animal.position, to, family.info):
		return false
	# 0.0.9.13 (demande de l'utilisateur) : Brioche vient plus vite vers qui tient sa Ronronnelle (follow_speed).
	var fast := float(family.info.get("follow_speed", 1.0))
	_go(animal, to, Species.BOUND if fast > 1.0 and distance > 3.0 else Species.WALK, float(family.info.walk) * 1.6 * fast, Species.REST, rng.randf_range(3.0, 5.0))
	return true

# 0.0.9.36 (#364) : la main tendue : il vient à « to » (x, z), au trot s'il est loin ; faux : pas de chemin, ou pas libre.
func call_over(animal: Animal, family: Family, to: Vector2, seconds: float) -> bool:
	if animal.airborne or animal.leaping or animal.tree != null or animal.angry > 0.0 or animal.state in [Species.HISS, Species.STARTLE, Species.CLIMB, Species.BITE]:
		return false
	if not _path_ok(animal.position, to, family.info):
		return false
	var gap := Vector2(animal.position.x, animal.position.z).distance_to(to)
	animal.toy = TOY_NONE
	animal.food = Vector3.INF
	animal.called = clock + 0.5
	animal.accepted = true
	var hurry := gap > 1.4
	_go(animal, to, Species.BOUND if hurry else Species.WALK, maxf(float(family.info.run) if hurry else float(family.info.walk) * 2.2, gap / maxf(seconds - 1.0, 0.5)), Species.REST, 2.0)
	return true

# Va-t-il accepter ce qu'on lui tend ? (le geste le montre avant l'effet)
func feed_ok(animal: Animal, family: Family, item: String) -> bool:
	return likes(family, item) and animal.state != Species.SLEEP and animal.den < SquirrelLife.MONTE and not animal.airborne and not animal.leaping and trust_score(animal, family, item) >= ACCEPT - 0.1

# Clic droit avec « item » en main : il le prend et le mange (vrai), ou il refuse et s'en va (faux).
func feed(animal: Animal, family: Family, item: String) -> bool:
	if not likes(family, item) or animal.state == Species.SLEEP or animal.den >= SquirrelLife.MONTE or animal.airborne or animal.leaping:
		return false
	var away := Vector2(animal.position.x - observer.x, animal.position.z - observer.z)
	# Ce qu'on lui tend vraiment : un peu plus facile que de le voir de loin.
	if trust_score(animal, family, item) < ACCEPT - 0.1:
		_flee(animal, family, away, away.length())
		return false
	animal.toy = TOY_NONE
	_fed_by_player(animal, family, item)
	animal.heading = atan2(-away.x, -away.y)
	return true

# 0.0.9.23 (#381, demande de l'utilisateur) : le temps qu'il mange ce qu'on lui donne (secondes ; « eat_time » de
# l'espèce, sinon EAT_TIME) ; pendant ce temps, on ne peut pas lui redonner (still_eating, world_animals.gd feed_aimed_animal).
const EAT_TIME := [3.5, 5.0]

func still_eating(animal: Animal) -> bool:
	return animal.state == Species.EAT and animal.time_left > 0.0 and clock < animal.fed_until

# Il mange ce que le joueur lui a donné (dans la main ou posé par terre) : sa confiance monte (la première fois, plus).
func _fed_by_player(animal: Animal, family: Family, item := "") -> void:
	_trust_by(animal, family, "repas", FEED_TRUST if animal.fed else FIRST_FEED_TRUST)
	_count(animal, family, "repas", item)
	animal.fed = true
	animal.met = true
	animal.accepted = true
	animal.food = Vector3.INF
	var eat_time: Array = family.info.get("eat_time", EAT_TIME)
	var meal := rng.randf_range(float(eat_time[0]), float(eat_time[1]))
	_idle(animal, Species.EAT, meal)
	animal.fed_until = clock + meal
	animal.think = 0.5
	var entry := meeting_entry(family.species)
	entry.nourris = int(entry.nourris) + 1
	if not item.is_empty():
		var meals: Dictionary = entry.get_or_add("repas", {})
		meals[item] = int(meals.get(item, 0)) + 1
	dirty = true
	ate.emit(animal, family, true)
	# 0.0.9.5 (demande de l'utilisateur) : les célestes qui voient la scène sont rassurés.
	_reassure(animal, family)

# --- 0.0.9.4 : ce qu'ils aiment, posé par terre par le joueur ---
# Une fois toutes les FOOD_SCAN secondes, et seulement s'il y a des familles proches : les objets posés par le joueur
# (pas ceux de la graine) qu'une espèce aime, près d'un territoire proche (FOOD_MAX au plus) : [position, objet].
const FOOD_SCAN := 2.0
const FOOD_REACH := 4.0
const FOOD_MAX := 32
const FOOD_TAKE := 0.6
var ground_food: Array = []
var _food_wait := 0.0
# Un animal se met à manger (« given » : ce que le joueur lui a donné) : world.gd joue le grignotement et le petit cri.
signal ate(animal: Animal, family: Family, given: bool)

static func _all_likes() -> Dictionary:
	var all := {}
	for species: String in Species.SPECIES:
		for item: Variant in Species.SPECIES[species].get("likes", []):
			all[str(item)] = true
	return all

func _scan_food() -> void:
	ground_food.clear()
	var ground: Variant = world.get("ground") if world != null else null
	if near.is_empty() or not is_instance_valid(ground):
		return
	var liked := _all_likes()
	for entry: Dictionary in ground.entries:
		var item: Dictionary = entry.item
		if item.has("graine") or not liked.has(str(item.get("objet", ""))):
			continue
		var at: Vector3 = entry.position
		for family: Family in near:
			if Vector2(at.x, at.z).distance_to(family.home) <= family.radius + FOOD_REACH:
				ground_food.append([at, str(item.objet)])
				break
		if ground_food.size() >= FOOD_MAX:
			return

# Le plus proche de ce qu'il aime, sur son territoire, que personne de sa famille ne vise déjà ; il y va s'il fait assez
# confiance (le joueur loin : sa confiance et son humeur seules). Faux s'il n'y va pas.
func _go_to_food(animal: Animal, family: Family) -> bool:
	var here := Vector2(animal.position.x, animal.position.z)
	var best: Array = []
	for spot: Array in ground_food:
		var at: Vector3 = spot[0]
		var flat := Vector2(at.x, at.z)
		if not likes(family, spot[1]) or flat.distance_to(family.home) > family.radius + FOOD_REACH or absf(at.y - animal.position.y) > 3.0:
			continue
		if family.members.any(func(other: Animal) -> bool: return other != animal and other.food.distance_to(at) < 0.3):
			continue
		if best.is_empty() or flat.distance_to(here) < Vector2(best[0].x, best[0].z).distance_to(here):
			best = spot
	if best.is_empty() or trust_score(animal, family, best[1]) < ACCEPT:
		return false
	var goal := Vector2(best[0].x, best[0].z)
	var from_goal := here - goal
	var stop := goal + (from_goal.normalized() * 0.15 if from_goal.length() > 0.2 else Vector2.ZERO)
	if not _try_path(animal, stop, family.info):
		return false
	_go(animal, stop, Species.WALK, float(family.info.walk) * 1.6, Species.EAT, rng.randf_range(3.5, 5.0))
	animal.food = best[0]
	animal.food_item = best[1]
	return true

# Arrivé : l'objet est-il toujours là ? Il le prend (retiré du sol) et le mange. Faux s'il a disparu.
func _eat_ground_food(animal: Animal, family: Family) -> bool:
	var at := animal.food
	animal.food = Vector3.INF
	var ground: Variant = world.get("ground") if world != null else null
	if not is_instance_valid(ground):
		return false
	var entries: Array = ground.entries
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var item: Dictionary = entry.item
		if item.has("graine") or str(item.get("objet", "")) != animal.food_item or (entry.position as Vector3).distance_to(at) > 0.4:
			continue
		if Vector2(animal.position.x, animal.position.z).distance_to(Vector2(entry.position.x, entry.position.z)) > FOOD_TAKE:
			return false
		ground.remove(index)
		for spot: Array in ground_food:
			if (spot[0] as Vector3).distance_to(at) < 0.01:
				ground_food.erase(spot)
				break
		_fed_by_player(animal, family, animal.food_item)
		animal.heading = atan2(entry.position.x - animal.position.x, entry.position.z - animal.position.z)
		return true
	return false

# --- 0.0.9.8 (#60) : Brioche ---
# Brioche crie (son cri joué par world.gd) : « sursaut » (un coup), « feule » (deux coups, puis tant qu'on reste près).
signal voiced(animal: Animal, family: Family, sound: String)

# Rancune oubliée petit à petit (toute en GRUDGE_FORGET s), aussi au loin.
func _forgive(animal: Animal, seconds: float) -> void:
	if animal.grudge > 0.0:
		animal.grudge = maxf(animal.grudge - seconds * GRUDGE_MAX / GRUDGE_FORGET, 0.0)

# Humeur du jour de Brioche (tirée de sa graine et du jour) : 1 un jour généreux (un sur trois : il accepte même sans
# rien), -1 un jour grognon (un sur quatre), 0 sinon.
func day_mood(family: Family) -> float:
	var day := origin_day()
	var roll := posmod(hash([family.seed, day, "jour de Brioche"]), 12)
	if roll < 4:
		return 1.0
	if roll < 7:
		return -1.0
	return 0.0

# Frappé : 1 coup (ou des coups espacés) : il sursaute, un peu de rancune ; 2 coups de suite : il feule (et fait peur),
# beaucoup de rancune. Jamais blessé. Rend « sursaut » ou « feule ».
func _brioche_struck(animal: Animal, family: Family, from: Vector3) -> String:
	animal.met = true
	_count(animal, family, "coups")
	animal.accepted = false
	animal.food = Vector3.INF
	family.touched = true
	dirty = true
	var entry := meeting_entry(family.species)
	entry.combattus = int(entry.get("combattus", 0)) + 1
	if clock - animal.hit_at > HITS_FORGET:
		animal.hits = 0
	animal.hits += 1
	animal.hit_at = clock
	animal.leaping = false
	animal.airborne = false
	animal.fall = 0.0
	animal.heading = atan2(from.x - animal.position.x, from.z - animal.position.z)
	if animal.hits >= 2:
		animal.grudge = minf(animal.grudge + GRUDGE_HISS, GRUDGE_MAX)
		_idle(animal, Species.HISS, HISS_TIME)
		animal.growl_wait = GROWL_EVERY
		voiced.emit(animal, family, "feule")
		return "feule"
	animal.grudge = minf(animal.grudge + GRUDGE_STARTLE, GRUDGE_MAX)
	_idle(animal, Species.STARTLE, STARTLE_TIME)
	voiced.emit(animal, family, "sursaut")
	return "sursaut"

# Il sursaute, feule ou se frotte : rien d'autre à décider (vrai). Le feulement dure tant que le joueur reste tout près
# (un grognement de temps en temps) ; il arrête de se frotter si le joueur s'éloigne ou court.
func _brioche_busy(animal: Animal, family: Family, distance: float) -> bool:
	match animal.state:
		Species.STARTLE:
			return animal.time_left > 0.0
		Species.HISS:
			if animal.time_left <= 0.0:
				return false
			animal.heading = atan2(observer.x - animal.position.x, observer.z - animal.position.z)
			if observer_active and distance < HISS_REACH:
				animal.time_left = maxf(animal.time_left, 2.5)
				if animal.growl_wait <= 0.0:
					animal.growl_wait = GROWL_EVERY
					voiced.emit(animal, family, "feule")
			return true
		Species.RUB:
			if animal.time_left <= 0.0:
				return false
			if not observer_active or distance > RUB_DISTANCE + 1.0 or observer_speed > 1.5:
				_idle(animal, Species.WATCH, rng.randf_range(0.8, 1.6))
			return true
		# 0.0.9.10 : caressé, il joue : jusqu'au bout, sauf si le joueur s'en va ou court.
		Species.CARESS, Species.PLAY:
			# 0.0.9.34 (#380) : la balle entre les pattes : _ball_think décide (le joueur peut être loin).
			if animal.time_left <= 0.0 or animal.toy > TOY_NONE:
				return false
			if not observer_active or distance > 3.5 or observer_speed > 2.5:
				_idle(animal, Species.WATCH, rng.randf_range(0.8, 1.6))
			return true
	return false

# Il accepte le joueur, tranquille tout près : il vient se frotter à lui (pas plus d'une fois par RUB_EVERY s).
func _come_rub(animal: Animal, family: Family, distance: float) -> bool:
	if clock < animal.rub_at or distance > 2.5 or observer_speed > 0.6 or picks >= PICKS_PER_FRAME:
		return false
	animal.rub_at = clock + rng.randf_range(RUB_EVERY.x, RUB_EVERY.y)
	var me := Vector2(observer.x, observer.z)
	var from := Vector2(animal.position.x, animal.position.z)
	var to := me + (from - me).normalized() * RUB_DISTANCE if from.distance_to(me) > 0.01 else from
	picks += 1
	if not _path_ok(animal.position, to, family.info):
		return false
	_go(animal, to, Species.WALK, float(family.info.walk) * 1.6, Species.RUB, RUB_TIME)
	return true

# Très grande confiance : il suit le joueur (au pas, ou par bonds s'il est loin), sans quitter les environs de son coin.
func _follow(animal: Animal, family: Family) -> bool:
	if animal.trust < FOLLOW_TRUST or not observer_active or not accepts(animal, family):
		return false
	var me := Vector2(observer.x, observer.z)
	if me.distance_to(family.home) > FOLLOW_REACH or absf(observer.y - animal.position.y) > 4.0:
		return false
	var here := Vector2(animal.position.x, animal.position.z)
	var gap := here.distance_to(me)
	if gap < 3.0 or gap > 25.0:
		return false
	var to := me + (here - me).normalized() * FOLLOW_KEEP
	if not _try_path(animal, to, family.info):
		return false
	var hurry := gap > 6.0
	var fast := float(family.info.get("follow_speed", 1.0))
	_go(animal, to, Species.BOUND if hurry else Species.WALK, (float(family.info.run) if hurry else float(family.info.walk) * 1.6) * fast, Species.WATCH, rng.randf_range(1.0, 2.5))
	return true

# Il a faim : il va à sa touffe de Ronronnelle (faux : il y est déjà, il mange là). Sans touffe (posé en Créatif dans un
# monde sans Ronronnelle) ou sans chemin : il se repose (il ne mange rien d'autre).
func _go_to_tuft(animal: Animal, family: Family) -> bool:
	if not family.source.has("tuft"):
		_idle(animal, Species.REST, rng.randf_range(3.0, 8.0))
		return true
	var tuft: Vector2 = family.source.tuft
	var here := Vector2(animal.position.x, animal.position.z)
	if here.distance_to(tuft) < 0.9:
		animal.heading = atan2(tuft.x - here.x, tuft.y - here.y)
		return false
	var stop := tuft + (here - tuft).normalized() * 0.55
	if not _try_path(animal, stop, family.info):
		_idle(animal, Species.REST, rng.randf_range(2.0, 5.0))
		return true
	_go(animal, stop, Species.WALK, float(family.info.walk), Species.EAT, rng.randf_range(4.0, 8.0))
	return true

# Clic droit, main vide : une caresse. Il accepte : il se frotte, ferme les yeux et ronronne ; sa confiance monte un peu
# (une fois par PET_EVERY s au plus). Sinon il s'éloigne (faux). Il feule ou sursaute : rien (faux).
# 0.0.9.36 (#364, choix de l'utilisateur) : le renard aussi, mais seulement en très grande confiance (« pet_from ») ; turn :
# faux quand la main le touche déjà de profil (animal_gesture.gd le tourne).
func pet_ok(animal: Animal, family: Family) -> bool:
	if animal.airborne or animal.leaping or animal.angry > 0.0 or animal.state in [Species.HISS, Species.STARTLE, Species.BITE, Species.CLIMB]:
		return false
	if animal.trust < float(family.info.get("pet_from", 0.0)):
		return false
	return trusts_always(family) or trust_score(animal, family, "") >= ACCEPT - 0.1

func pet(animal: Animal, family: Family, turn := true) -> bool:
	if not bool(family.info.get("pet", false)) or animal.airborne or animal.leaping or animal.state == Species.HISS or animal.state == Species.STARTLE:
		return false
	var away := Vector2(animal.position.x - observer.x, animal.position.z - observer.z)
	animal.met = true
	dirty = true
	if not pet_ok(animal, family):
		animal.accepted = false
		animal.called = 0.0
		if animal.angry <= 0.0 and animal.state != Species.CLIMB:
			_flee(animal, family, away, maxf(away.length(), 0.01))
		return false
	animal.accepted = true
	# 0.0.9.10 (#60, 2e partie) : une caresse « trop choupi » : Brioche se dandine, s'étire ou se roule (une autre que la
	# dernière), l'écureuil penche la tête contre la main ; il ronronne ou piaule de plaisir (son : world.gd).
	var kinds := int(family.info.get("caresses", 1))
	if kinds > 1:
		animal.variant = posmod(animal.variant + rng.randi_range(1, kinds - 1), kinds)
	animal.toy = TOY_NONE
	_idle(animal, Species.CARESS, CARESS_TIMES[animal.variant] if kinds > 1 else float(family.info.get("caress_time", CARESS_TIME)))
	if turn:
		animal.heading = atan2(-away.x, -away.y)
	if clock - animal.petted_at >= PET_EVERY:
		animal.petted_at = clock
		_trust_by(animal, family, "caresses", PET_TRUST)
		var entry := meeting_entry(family.species)
		entry.caresses = int(entry.get("caresses", 0)) + 1
	_count(animal, family, "caresses")
	voiced.emit(animal, family, "caresse")
	return true

# Durée d'une caresse (s) : Brioche (caresse_1 à 3 : un balancement et demi, un étirement, une roulade), l'écureuil.
const CARESS_TIMES := [3.2, 3.0, 3.0]
const CARESS_TIME := 4.0

# --- 0.0.9.10 (#60, 2e partie) : petites tapes sur les célestes, Brioche céleste ---
# Clic gauche sur un céleste : une petite tape. Il n'a jamais mal. L'écureuil râle (il tape du pied), un peu moins de
# confiance ; Brioche sursaute, puis feule (_brioche_struck). Rend « tape ». Le compte des tapes (pour Brioche céleste) :
# world_animals.gd (celestial_tap).
const TAP_TRUST := 0.05
const GRUMBLE_TIME := 1.2

func _celestial_tapped(animal: Animal, family: Family, from: Vector3) -> String:
	if animal.dying > 0.0 or animal.airborne or animal.leaping or animal.state == Species.CLIMB:
		return "tape"
	# 0.0.9.11 (#189) : un pic tapé s'envole sur un arbre plus loin (il râle en partant).
	if bool(family.info.get("perches", false)):
		if animal.state != Species.FLY:
			_trust_by(animal, family, "coups", -TAP_TRUST)
			_count(animal, family, "coups")
			animal.met = true
			family.touched = true
			dirty = true
			var entry := meeting_entry(family.species)
			entry.combattus = int(entry.get("combattus", 0)) + 1
			_pic_leave(animal, family, Vector2(animal.position.x - from.x, animal.position.z - from.z))
			voiced.emit(animal, family, "rale")
		return "tape"
	animal.met = true
	animal.accepted = false
	animal.food = Vector3.INF
	_trust_by(animal, family, "coups", -TAP_TRUST)
	_count(animal, family, "coups")
	family.touched = true
	dirty = true
	var entry := meeting_entry(family.species)
	entry.combattus = int(entry.get("combattus", 0)) + 1
	animal.heading = atan2(from.x - animal.position.x, from.z - animal.position.z)
	_idle(animal, Species.STARTLE, GRUMBLE_TIME)
	voiced.emit(animal, family, "rale")
	return "tape"

# Brioche du monde (où qu'il soit) : [animal, famille], ou [] s'il n'y en a pas.
func brioche_any() -> Array:
	for family: Family in by_species.get("brioche", []):
		if bool(family.info.get("unique", false)) and not family.members.is_empty():
			return [family.members[0], family]
	return []

# Sa confiance (0 s'il n'y a pas de Brioche dans ce monde).
func brioche_trust() -> float:
	var found := brioche_any()
	return float(found[0].trust) if not found.is_empty() else 0.0

# Brioche céleste part (seconds s) : le vrai Brioche n'est plus dessiné ni simulé ; sa confiance baisse (« lost »).
func brioche_leaves(seconds: float, lost: float) -> void:
	var found := brioche_any()
	if found.is_empty():
		return
	var animal: Animal = found[0]
	animal.away = seconds
	_trust_by(animal, found[1], "celeste", -lost)
	animal.grudge = minf(animal.grudge + GRUDGE_STARTLE, GRUDGE_MAX)
	animal.hits = 0
	animal.accepted = false
	if animal.state in [Species.HISS, Species.STARTLE, Species.CARESS, Species.PLAY, Species.RUB]:
		_idle(animal, Species.WATCH, 1.0)
	dirty = true

# --- 0.0.9.10 (#329) : la pelote de fibres ---
# On agite la pelote (au bout de son bâton) devant Brioche : s'il en a envie (sa confiance et son humeur du jour), il
# joue : tapi, il bondit et la tape (2 s, prolongé tant qu'on continue) ; sa confiance monte (une fois par PLAY_EVERY s).
# Faux : il n'a pas envie (il s'en va), ou il est fâché.
# 0.0.9.34 (#380, choix de l'utilisateur) : les écureuils et les renards aussi (« plays »), chacun à sa façon.
const PLAY_TRUST := 0.04
const PLAY_EVERY := 60.0
const PLAY_TIME := 2.0
const PLAY_REACH := 3.0

func play(animal: Animal, family: Family, toy: Vector3) -> bool:
	if not family.info.has("plays") or animal.airborne or animal.leaping or animal.away > 0.0 or animal.dying > 0.0 or animal.angry > 0.0 or animal.toy > TOY_NONE or animal.tree != null or animal.state in [Species.HISS, Species.STARTLE, Species.SLEEP, Species.BITE, Species.CLIMB]:
		return false
	animal.met = true
	dirty = true
	if trust_score(animal, family, "") < ACCEPT - 0.2:
		if animal.state != Species.WALK:
			var away := Vector2(animal.position.x - observer.x, animal.position.z - observer.z)
			_flee(animal, family, away, maxf(away.length(), 0.01))
		return false
	var was := animal.state == Species.PLAY and animal.time_left > 0.0
	animal.accepted = true
	if not was:
		_idle(animal, Species.PLAY, maxf(PLAY_TIME, float(family.info.plays.time)))
	else:
		animal.time_left = maxf(animal.time_left, PLAY_TIME * 0.5)
	animal.heading = atan2(toy.x - animal.position.x, toy.z - animal.position.z)
	_played(animal, family)
	if not was:
		_count(animal, family, "jeux")
		var entry := meeting_entry(family.species)
		entry.pelote = int(entry.pelote) + 1
		voiced.emit(animal, family, "joue")
	return true

# 0.1.4.1 (#528) : il voit la pelote de plus loin que PLAY_REACH : s'il accepte le joueur, il vient d'abord devant lui. Vrai : il vient.
func lure(animal: Animal, family: Family) -> bool:
	if animal.airborne or animal.leaping or animal.away > 0.0 or animal.dying > 0.0 or animal.angry > 0.0 or animal.toy > TOY_NONE or animal.tree != null or still_eating(animal) or not animal.state in [Species.REST, Species.WATCH, Species.WALK, Species.BOUND, Species.EAT, Species.RUB] or not accepts(animal, family):
		return false
	var me := Vector2(observer.x, observer.z)
	if animal.state in [Species.WALK, Species.BOUND] and animal.target.distance_to(me) < BEG_DISTANCE + 1.0:
		return true
	return _greet(animal, family, Vector2(animal.position.x, animal.position.z).distance_to(me))

# Celui qui joue (« plays ») le plus près de « at », à moins de « reach » m : [animal, famille] ou [].
func player_near(at: Vector3, reach: float) -> Array:
	var best := []
	var best_gap := reach * reach
	for family: Family in near:
		if not family.info.has("plays"):
			continue
		for animal: Animal in family.members:
			var gap := animal.position.distance_squared_to(at)
			if gap < best_gap and animal.dying <= 0.0 and animal.away <= 0.0 and animal.state != Species.SLEEP and animal.state != Species.CLIMB:
				best = [animal, family]
				best_gap = gap
	return best

# --- 0.0.9.34 (#380, choix de l'utilisateur) : la balle de fibres ---
# Une balle lancée (world_animals.gd throw_ball) : ceux qui jouent (« plays » : Nekoshi, les écureuils, les renards) et qui sont
# assez près courent après, BALL_FANS au plus. Le premier arrivé l'attrape et joue avec (état PLAY, chacun son animation),
# la pousse et recourt après, ou la rapporte au joueur s'il l'aime bien (fetch) ; les autres le regardent. Un animal qui
# n'accepte pas le joueur n'ose venir que si la balle est loin de lui. Le monde fait voler et dessine la balle : il donne
# sa place (ball_at), la fait prendre (ball_take) et relâcher (ball_drop). Chacun y joue une fois par lancer ; tout
# s'arrête après BALL_GAME s. Rien n'est enregistré (la balle, elle, l'est toujours : world.gd).
const TOY_NONE := 0
const TOY_CHASE := 1
const TOY_HOLD := 2
const TOY_BRING := 3
const BALL_GAME := 50.0
const BALL_FANS := 3
const BALL_EVERY := 0.3
# Il hésite ou part un instant après le lancer (s) ; essais de chemin avant d'abandonner ; distance où il rapporte encore.
const BALL_REACTION := 0.35
const BALL_TRIES := 8
const BRING_REACH := 40.0
signal ball_brought(animal: Animal, family: Family)
var ball_at := Vector3.INF
var ball_moving := false
var ball_until := -1.0
var ball_holder: Animal
var ball_take: Callable
var ball_drop: Callable
var _ball_family: Family
var _ball_wait := 0.0
var _ball_done: Dictionary = {}
# 0.1.1.1 (#325) : espèces qui ont déjà couru après cette balle (un lancer compte une fois par espèce).
var _ball_species: Dictionary = {}

# Le joueur vient de lancer une balle : une nouvelle partie (celui qui tenait l'ancienne la lâche).
func ball_thrown(at: Vector3) -> void:
	if ball_holder != null:
		_let_go(ball_holder, _ball_family, Vector3.ZERO)
	for family: Family in near:
		for animal: Animal in family.members:
			animal.toy = TOY_NONE
	_ball_done.clear()
	_ball_species.clear()
	ball_at = at
	ball_moving = true
	ball_until = clock + BALL_GAME
	_ball_wait = BALL_REACTION

# La balle n'est plus là (ramassée par le joueur, disparue) : ceux qui couraient s'arrêtent et le regardent.
func ball_lost() -> void:
	ball_at = Vector3.INF
	ball_moving = false
	for family: Family in near:
		for animal: Animal in family.members:
			if animal.toy == TOY_CHASE:
				_toy_end(animal)
				if animal.state in [Species.WALK, Species.BOUND] and not animal.airborne and not animal.leaping:
					_idle(animal, Species.WATCH, rng.randf_range(1.0, 2.5))
					animal.heading = atan2(observer.x - animal.position.x, observer.z - animal.position.z)

# Où il tient la balle quand il joue : devant lui, entre ses pattes.
func paws_of(animal: Animal, family: Family) -> Vector3:
	var ahead := float(family.info.get("plays", {}).get("touch", 0.25)) * animal.size
	return animal.position + Vector3(sin(animal.heading), 0.0, cos(animal.heading)) * ahead

func _toy_end(animal: Animal) -> void:
	animal.toy = TOY_NONE
	animal.toy_tries = 0
	_ball_done[animal] = true

# Il lâche la balle : posée devant lui (push nul), ou poussée d'un coup de patte.
func _let_go(animal: Animal, family: Family, push: Vector3) -> void:
	ball_holder = null
	_ball_family = null
	ball_at = paws_of(animal, family) + Vector3.UP * 0.06
	ball_moving = push != Vector3.ZERO and ball_drop.is_valid()
	if ball_drop.is_valid():
		ball_drop.call(animal, family, ball_at, push)

func _update_ball(delta: float) -> void:
	if ball_holder != null:
		# Il a eu peur, il s'endort, il est parti ou retiré : la balle reste là.
		var holder := ball_holder
		if holder.toy < TOY_HOLD or holder.dying > 0.0 or holder.away > 0.0 or holder.angry > 0.0 or holder.state in [Species.HISS, Species.STARTLE, Species.SLEEP, Species.BITE, Species.CLIMB] or not near.has(_ball_family) or not _ball_family.members.has(holder):
			holder.toy = TOY_NONE
			_ball_done[holder] = true
			_let_go(holder, _ball_family, Vector3.ZERO)
		return
	if ball_at == Vector3.INF:
		return
	if clock > ball_until:
		ball_lost()
		return
	_ball_wait -= delta
	if _ball_wait > 0.0:
		return
	_ball_wait = BALL_EVERY
	var fans := 0
	var willing := []
	for family: Family in near:
		if not family.info.has("plays"):
			continue
		for animal: Animal in family.members:
			if animal.toy == TOY_CHASE:
				fans += 1
			elif animal.toy == TOY_NONE and _wants_ball(animal, family):
				willing.append([animal.position.distance_squared_to(ball_at), animal, family])
	if fans >= BALL_FANS or willing.is_empty():
		return
	willing.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in willing.slice(0, BALL_FANS - fans):
		var animal: Animal = entry[1]
		var plays: Dictionary = entry[2].info.plays
		# Pas envie cette fois (une seule fois par lancer).
		if rng.randf() > float(plays.get("share", 1.0)):
			_ball_done[animal] = true
			continue
		animal.toy = TOY_CHASE
		var species: String = entry[2].species
		if not _ball_species.has(species):
			_ball_species[species] = true
			var met := meeting_entry(species)
			met.balles = int(met.balles) + 1
			dirty = true
		animal.toy_tries = 0
		animal.toy_left = int(plays.get("pushes", 1))
		animal.food = Vector3.INF
		animal.detour = false
		_idle(animal, Species.WATCH, 0.3)
		animal.heading = atan2(ball_at.x - animal.position.x, ball_at.z - animal.position.z)
		animal.think = rng.randf_range(0.05, 0.25)

# Envie de courir après la balle ? Réveillé, tranquille, assez près ; s'il n'accepte pas le joueur : la balle et lui assez
# loin du joueur, et pas trop fâché ou méfiant (« shy » : ce que sa curiosité ajoute à sa confiance).
func _wants_ball(animal: Animal, family: Family) -> bool:
	if _ball_done.has(animal) or animal.dying > 0.0 or animal.away > 0.0 or animal.airborne or animal.leaping or animal.fleeing or animal.angry > 0.0 or animal.tree != null or still_eating(animal):
		return false
	if not animal.state in [Species.REST, Species.WATCH, Species.WALK, Species.EAT, Species.RUB]:
		return false
	var plays: Dictionary = family.info.plays
	if absf(ball_at.y - animal.position.y) > 3.0 or Vector2(ball_at.x - animal.position.x, ball_at.z - animal.position.z).length() > float(plays.reach) * come_share:
		return false
	if _friend(animal, family):
		return true
	if trust_score(animal, family, "") < ACCEPT - float(plays.shy):
		return false
	var limit := float(family.info.flee_crouched) if observer_quiet else float(family.info.flee_at)
	return not observer_active or (Vector2(ball_at.x - observer.x, ball_at.z - observer.z).length() > limit + 0.5 and Vector2(animal.position.x - observer.x, animal.position.z - observer.z).length() > limit)

# Il accepte le joueur (un peu plus facilement pendant qu'ils jouent).
func _friend(animal: Animal, family: Family) -> bool:
	return trusts_always(family) or trust_score(animal, family, observer_holds) >= ACCEPT - 0.1

# Ce qu'il fait avec la balle (vrai : rien d'autre à décider pour l'instant). Appelé seulement si « toy » > 0.
func _ball_think(animal: Animal, family: Family, distance: float) -> bool:
	if animal.airborne or animal.leaping:
		return false
	match animal.toy:
		TOY_CHASE:
			return _ball_chase(animal, family)
		TOY_HOLD:
			return _ball_hold(animal, family, distance)
		TOY_BRING:
			return _ball_bring(animal, family, distance)
	return false

func _ball_chase(animal: Animal, family: Family) -> bool:
	var plays: Dictionary = family.info.plays
	if ball_at == Vector3.INF or clock > ball_until:
		_toy_end(animal)
		return false
	var here := Vector2(animal.position.x, animal.position.z)
	var goal := Vector2(ball_at.x, ball_at.z)
	var gap := here.distance_to(goal)
	var moving := animal.state == Species.WALK or animal.state == Species.BOUND
	if absf(ball_at.y - animal.position.y) > 3.0 or gap > float(plays.reach) * come_share + 10.0:
		_toy_end(animal)
		return false
	# Un autre l'a prise : il s'arrête à côté et le regarde jouer ; il repart si la balle file de nouveau.
	if ball_holder != null:
		if gap < 1.6 or not moving:
			if moving:
				_idle(animal, Species.WATCH, 1.0)
			animal.time_left = maxf(animal.time_left, 0.5)
			animal.heading = atan2(goal.x - here.x, goal.y - here.y)
			if gap > 5.0:
				_toy_end(animal)
			return true
		return false
	var touch := float(plays.touch) * animal.size
	if gap <= touch + 0.14 and absf(ball_at.y - animal.position.y) < 0.6:
		animal.heading = atan2(goal.x - here.x, goal.y - here.y)
		_catch_ball(animal, family)
		return true
	# Un obstacle l'a arrêté : un pas de côté, puis il repart.
	if animal.detour:
		animal.detour = false
		animal.toy_tries += 2
		if animal.toy_tries <= BALL_TRIES and _pick(animal, family, here, 0.7, 1.8, true):
			return true
	var stop := goal + (here - goal).normalized() * touch if gap > 0.01 else goal
	if moving and animal.target.distance_to(stop) < 0.35:
		return false
	if picks >= PICKS_PER_FRAME:
		return true
	if _try_path(animal, stop, family.info):
		animal.toy_tries = maxi(animal.toy_tries - 1, 0) if ball_moving else animal.toy_tries
		_go(animal, stop, Species.BOUND, float(plays.speed), Species.WATCH, 0.3)
		return true
	animal.toy_tries += 1
	if animal.toy_tries > BALL_TRIES:
		_toy_end(animal)
	if not moving or animal.toy == TOY_NONE:
		_idle(animal, Species.WATCH, rng.randf_range(0.4, 0.8))
		animal.heading = atan2(goal.x - here.x, goal.y - here.y)
	return true

func _catch_ball(animal: Animal, family: Family) -> void:
	if ball_take.is_valid() and not ball_take.call(animal, family):
		ball_lost()
		return
	ball_holder = animal
	_ball_family = family
	ball_moving = false
	animal.toy = TOY_HOLD
	animal.toy_tries = 0
	_idle(animal, Species.PLAY, float(family.info.plays.time))
	_played(animal, family)
	_count(animal, family, "jeux")
	voiced.emit(animal, family, "joue")

func _ball_hold(animal: Animal, family: Family, distance: float) -> bool:
	if animal.state == Species.PLAY and animal.time_left > 0.0:
		return true
	var plays: Dictionary = family.info.plays
	# Un coup de patte : elle roule devant lui, il recourt après.
	if animal.toy_left > 0 and rng.randf() < float(plays.get("push", 0.5)):
		animal.toy_left -= 1
		var way := animal.heading + rng.randf_range(-0.8, 0.8)
		_let_go(animal, family, Vector3(sin(way), 0.55, cos(way)) * rng.randf_range(1.6, 2.6))
		animal.toy = TOY_CHASE
		_idle(animal, Species.WATCH, 0.3)
		return true
	if rng.randf() < float(plays.get("fetch", 0.0)) and observer_active and distance > float(plays.keep) + 0.6 and distance < BRING_REACH and _friend(animal, family):
		animal.toy = TOY_BRING
		return _ball_bring(animal, family, distance)
	_let_go(animal, family, Vector3.ZERO)
	_toy_end(animal)
	_idle(animal, Species.WATCH, rng.randf_range(1.0, 2.0))
	return true

func _ball_bring(animal: Animal, family: Family, distance: float) -> bool:
	var plays: Dictionary = family.info.plays
	var keep := float(plays.keep)
	var me := Vector2(observer.x, observer.z)
	var here := Vector2(animal.position.x, animal.position.z)
	var moving := animal.state == Species.WALK or animal.state == Species.BOUND
	if not observer_active or distance > BRING_REACH or not _friend(animal, family) or animal.toy_tries > BALL_TRIES:
		_let_go(animal, family, Vector3.ZERO)
		_toy_end(animal)
		_idle(animal, Species.WATCH, rng.randf_range(1.0, 2.0))
		return true
	# Arrivé devant le joueur : il la pose à ses pieds et le regarde (la partie est finie : à relancer).
	if distance <= keep + 0.35:
		animal.heading = atan2(me.x - here.x, me.y - here.y)
		_let_go(animal, family, Vector3.ZERO)
		_toy_end(animal)
		ball_until = clock
		_idle(animal, Species.WATCH, rng.randf_range(3.0, 5.0))
		voiced.emit(animal, family, "rapporte")
		ball_brought.emit(animal, family)
		return true
	if animal.detour:
		animal.detour = false
		animal.toy_tries += 2
		if _pick(animal, family, here, 0.7, 1.8, true):
			return true
	var to := me + (here - me).normalized() * keep
	if moving and animal.target.distance_to(to) < 0.9:
		return false
	if picks >= PICKS_PER_FRAME:
		return true
	if _try_path(animal, to, family.info):
		_go(animal, to, Species.BOUND if distance > 2.5 else Species.WALK, float(plays.speed) * 0.85 if distance > 2.5 else float(family.info.walk) * 2.0, Species.WATCH, 0.3)
		return true
	animal.toy_tries += 1
	if not moving:
		_idle(animal, Species.WATCH, rng.randf_range(0.3, 0.6))
	return true

# Il a joué avec le joueur (pelote ou balle) : sa confiance monte, une fois par PLAY_EVERY s.
func _played(animal: Animal, family: Family) -> void:
	animal.met = true
	dirty = true
	if clock - animal.played_at >= PLAY_EVERY:
		animal.played_at = clock
		_trust_by(animal, family, "jeux", PLAY_TRUST)
		var entry := meeting_entry(family.species)
		entry.jeux = int(entry.get("jeux", 0)) + 1

# Un animal unique (Brioche) tiré de la graine : où il est (sinon son coin) ; INF s'il n'y en a pas dans ce monde.
func unique_at(species: String) -> Vector3:
	for family: Family in by_species.get(species, []):
		if not family.members.is_empty():
			return family.members[0].position
		return Vector3(family.home.x, _floor(family.home.x, family.home.y), family.home.y)
	return Vector3.INF

# 0.0.9.39 (#394) : le joueur va y être emmené : la famille apparaît tout de suite (ou rattrape le temps passé au loin),
# pour connaître sa vraie place : sans cela, il pouvait se retrouver plus près que prévu une fois le joueur arrivé.
func wake_unique(species: String) -> Vector3:
	for family: Family in by_species.get(species, []):
		if family.level != NEAR:
			_change_level(family, NEAR)
			far.erase(family)
			near.append(family)
		break
	return unique_at(species)

# Où Brioche ronronne en ce moment (il se frotte) : au plus un endroit, pour le son en boucle (world.gd).
# 0.0.9.14 (#358, demande de l'utilisateur : on ne l'entendait presque jamais) : aussi en mangeant sa Ronronnelle, et au
# repos près du joueur quand il a très confiance (PURR_REST_TRUST, à moins de PURR_REST_REACH).
const PURR_REST_TRUST := 0.75
const PURR_REST_REACH := 4.0

func purr_spots() -> Array:
	var result := []
	for family: Family in near:
		if bool(family.info.get("purrs", false)):
			for animal: Animal in family.members:
				if animal.away > 0.0:
					continue
				var purring := animal.state in [Species.RUB, Species.CARESS, Species.EAT]
				if not purring and animal.state == Species.REST and observer_active:
					var trust := 1.0 if trusts_always(family) else animal.trust
					var gap := Vector2(animal.position.x - observer.x, animal.position.z - observer.z).length()
					purring = trust >= PURR_REST_TRUST and gap <= PURR_REST_REACH and absf(animal.position.y - observer.y) < 4.0
				if purring:
					result.append(animal.position + Vector3.UP * float(family.info.height) * animal.size * 0.5)
	return result

# 0.0.9.14 (#358) : Brioche qui mange, où il est ([] : il ne mange pas) ; world.gd le fait grignoter de près.
func brioche_eating() -> Array:
	var found := brioche_near()
	if found.is_empty() or found[0].state != Species.EAT or found[0].away > 0.0:
		return []
	return [found[0].position]

# 0.0.9.23 (#371, l'utilisateur : « on ne les entend pas manger ») : les animaux proches qui mangent en ce moment, à moins
# de « reach » m de « ear » : [[animal, famille], …], les plus proches d'abord, « most » au plus. world.gd les fait
# grignoter par petites rafales tant qu'ils mangent.
func eating_near(ear: Vector3, reach: float, most: int) -> Array:
	var found := []
	for family: Family in near:
		for animal: Animal in family.members:
			if animal.state == Species.EAT and animal.away <= 0.0 and float(animal.dying) <= 0.0 and animal.position.distance_squared_to(ear) <= reach * reach:
				found.append([animal, family])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0].position.distance_squared_to(ear) < b[0].position.distance_squared_to(ear))
	return found.slice(0, most)

# Le Brioche tiré de la graine (pas posé en Créatif) : ni retiré, ni déplacé.
static func from_seed(family: Family) -> bool:
	return bool(family.info.get("unique", false)) and not family.placed

# Brioche du monde, s'il est près d'ici (sinon null) : [animal, famille] du premier membre.
func brioche_near() -> Array:
	for family: Family in near:
		if bool(family.info.get("unique", false)) and not family.members.is_empty():
			return [family.members[0], family]
	return []

# --- 0.0.9.3 : rencontres (joueur.json « animaux ») ---
# Par espèce : premier_jour, premiere_heure (la première fois qu'on en a vu un), vus (animaux différents), approches,
# nourris ; touches et caresses : prêts pour plus tard (à 0).
# 0.0.9.5 : combattus (coups donnés), battus (animaux battus).
# 0.0.9.10 (#329) : jeux (parties de pelote).
# 0.1.1.1 (#325, demande de l'utilisateur) : souvenirs de la page Animaux du carnet : balles (lancées, et il a couru après),
# pelote (parties) ; et, seulement s'il y en a, repas (objet → combien), confiance_min et confiance_max (0 à 1).
const MEETING_COUNTS := ["vus", "approches", "nourris", "touches", "caresses", "combattus", "battus", "jeux", "balles", "pelote"]

# La plus basse et la plus haute confiance qu'un animal de cette espèce a eue après une chose faite par le joueur.
func _note_trust(species: String, trust: float) -> void:
	var entry := meeting_entry(species)
	entry.confiance_min = snappedf(minf(float(entry.get("confiance_min", 1.0)), trust), 0.001)
	entry.confiance_max = snappedf(maxf(float(entry.get("confiance_max", 0.0)), trust), 0.001)

func meeting_entry(species: String) -> Dictionary:
	if not meetings.has(species):
		var day := origin_day()
		var minutes := origin_time()
		meetings[species] = {"premier_jour": day, "premiere_heure": snappedf(minutes, 1.0)}
		for key: String in MEETING_COUNTS:
			meetings[species][key] = 0
	return meetings[species]

func meetings_to_data() -> Dictionary:
	return meetings.duplicate(true)

# Relu de joueur.json : seulement des espèces connues et des nombres (le reste est ignoré).
func meetings_from(data: Variant) -> void:
	meetings.clear()
	if not data is Dictionary:
		return
	for species: Variant in data:
		var entry: Variant = data[species]
		if not species is String or not Species.SPECIES.has(species) or not entry is Dictionary:
			continue
		var clean := {}
		for key: String in ["premier_jour", "premiere_heure"] + MEETING_COUNTS:
			var value: Variant = entry.get(key, 0)
			clean[key] = maxi(int(value), 0) if (value is int or value is float) and is_finite(float(value)) else 0
		var trusts := [entry.get("confiance_min"), entry.get("confiance_max")]
		if trusts.all(func(value: Variant) -> bool: return (value is int or value is float) and is_finite(float(value))):
			clean.confiance_min = clampf(minf(float(trusts[0]), float(trusts[1])), 0.0, 1.0)
			clean.confiance_max = clampf(maxf(float(trusts[0]), float(trusts[1])), 0.0, 1.0)
		if entry.get("repas") is Dictionary:
			var meals := {}
			for item: Variant in entry.repas:
				var given: Variant = entry.repas[item]
				if item is String and (given is int or given is float) and is_finite(float(given)) and int(given) > 0:
					meals[item] = int(given)
			if not meals.is_empty():
				clean.repas = meals
		# 0.1.4 (#260) : rencontré d'abord dans un autre monde (« Mettre à jour ce monde ») : son nom, pour la page Animaux.
		if entry.get("monde") is String and not entry.monde.is_empty():
			clean.monde = entry.monde.left(48)
		meetings[species] = clean

# --- 0.0.9.3 : Créatif ---

func placed_count() -> int:
	var total := 0
	for family: Family in families:
		if family.placed:
			total += 1
	return total

# Pose un animal adulte de cette espèce ici (au sol) : une nouvelle famille d'un seul, son territoire autour. Faux si
# l'espèce est inconnue, l'endroit impraticable (eau, pente…) ou s'il y en a déjà PLACED_MAX.
# 0.0.9.36 (#364) : posé, il sort des mains : il grandit en ce temps (s).
const APPEAR := 0.4

func place_animal(species: String, at: Vector3) -> bool:
	if not Species.SPECIES.has(species) or placed_count() >= PLACED_MAX:
		return false
	var info: Dictionary = Species.SPECIES[species]
	var spot := Vector2(at.x, at.z)
	var limit: float = terrain.half_zones * ZONE - 8.0
	if absf(spot.x) > limit or absf(spot.y) > limit or _water_depth(spot.x, spot.y, at.y) > float(info.wade):
		return false
	# 0.0.9.6 : un piranha se pose dans une eau assez profonde (visée : le fond), à mi-eau.
	var fish := Species.swims(info)
	if fish and not _water_ok(spot):
		return false
	# 0.0.9.8 (#60) : un seul Brioche par monde. Celui de la graine ne se pose pas ailleurs (world.gd dit où il vit) ;
	# dans un monde sans lui, un seul posé : le reposer le déplace.
	if bool(info.get("unique", false)):
		if not by_species.get(species, []).is_empty():
			return false
		for placed: Family in families:
			if placed.placed and placed.species == species and not placed.members.is_empty():
				var moved: Animal = placed.members[0]
				if view != null:
					view.release(moved)
				placed.home = spot
				moved.position = at
				moved.heading = atan2(observer.x - at.x, observer.z - at.z)
				_idle(moved, Species.WATCH, rng.randf_range(1.0, 2.0))
				placed.touched = true
				dirty = true
				_update_levels()
				return true
	var family := Family.new()
	family.species = species
	family.info = info
	family.home = spot
	family.radius = PLACED_RADIUS
	family.seed = int(rng.randi())
	family.count = 1
	family.placed = true
	family.born = true
	family.touched = true
	family.far_time = clock
	family.id = by_species.get(species, []).size() + placed_count()
	var animal := Animal.new()
	var sizes: Array = info.adult_size
	animal.size = rng.randf_range(float(sizes[0]), float(sizes[1]))
	animal.position = Vector3(at.x, _rest_height(family, spot), at.z) if fish else at
	animal.appear = APPEAR
	animal.heading = atan2(observer.x - at.x, observer.z - at.z)
	animal.state = Species.REST if fish else Species.WATCH
	animal.time_left = rng.randf_range(1.0, 2.0)
	animal.trust = first_trust(family, 0)
	if info.has("health"):
		animal.health = float(info.health)
	family.members.append(animal)
	families.append(family)
	dirty = true
	_update_levels()
	return true

# Retire cet animal du monde (Créatif) ; une famille vide le reste (enregistrée vide : elle ne revient pas).
func remove_animal(animal: Animal, family: Family) -> void:
	if not family.members.has(animal):
		return
	if view != null:
		view.release(animal)
	family.members.erase(animal)
	_biters.erase(animal)
	for index in range(family.members.size()):
		family.members[index].rank = index
	family.touched = true
	dirty = true
	if family.placed and family.members.is_empty():
		for other: Family in families:
			if other.host == family:
				other.host = null
				other.host_at = -1000.0
		families.erase(family)
		near.erase(family)
		far.erase(family)

# --- 0.0.9.11 (#189) : le pic, et les animaux qui modifient le monde ---
# Le pic vit accroché aux troncs des arbres de son territoire (ceux de la graine, sauf ceux qu'on a coupés ou abattus) :
# posé, il frappe l'écorce par rafales (PECK, son « tambour ») ou regarde autour de lui (REST), puis s'envole vers un
# autre arbre (FLY : un arc). Le jour, une fois sur deux vers l'arbre de sa loge : il la creuse ; la nuit, il y dort
# (dès qu'elle se voit : dedans, plus dessiné). Le joueur tout près, ou une petite tape : il s'envole plus loin. Simulation
# légère : ni sol, ni chemin, ni collisions ; au loin et au retour (rattrapage), il est posé d'un coup sur un arbre.
const PIC_TREES_EVERY := 20.0
const PIC_LOW := 1.1
const PIC_HIGH := 3.4
const PIC_STAY := Vector2(5.0, 16.0)
const PIC_ARC := 0.8
const PIC_BARK := 0.035
const PIC_SPEED := 3.2
const PIC_DRUM_REACH := 32.0
# Travaux (#189) : une loge de pic se creuse en LOGE_DAYS jours de jeu, un nid d'écureuil se fait en NEST_DAYS jours ; les
# écureuils font une cachette de noisettes par jour de jeu (CACHE_KEEP au plus : les plus vieilles, ils les mangent
# eux-mêmes) ; une cachette sur trois dans le tronc, s'ils vivent dans une loge. Tout se compte en minutes de jeu depuis
# le début du travail (work_from, enregistré) : loin du joueur, le travail avance aussi (rattrapage). L'arbre coupé ou
# abattu : le travail recommence sur un autre arbre.
const LOGE_DAYS := 3.0
const NEST_DAYS := 2.0
# 0.0.9.45 (#395) : dès que le trou ou le nid se voit (cette part du travail), on y dort ; le reste l'agrandit. À la
# première rencontre, il est déjà commencé (HEAD_START : assez pour y dormir, pas assez pour une cachette de plus) ;
# l'arbre coupé, il se refait depuis le début.
const HOME_SEEN := 0.08
const HEAD_START := 0.24
const CACHE_KEEP := 6
const CACHE_NUTS := Vector2i(2, 5)
const LOGE_SHARE := 3.0
# Arbres d'une zone (graine seule : ils ne changent jamais) gardés ; ZONE_TREES_KEEP zones au plus (0.0.9.51 : 400 avant,
# moins que les territoires autour du joueur : tout était jeté puis relu).
const ZONE_TREES_KEEP := 2000
var _zone_trees: Dictionary = {}
# Essais (sans monde) : arbres retirés (id → vrai).
var gone_trees: Dictionary = {}

# 0.1.2.3 (#199) : le jour et l'heure d'origine du monde (world_base.gd), que régler le temps ne change pas : retours,
# souvenirs et humeurs. Dormir (is_night, _sleeps) suit l'heure affichée, celle du ciel. Sans monde : ceux des essais.
func origin_day() -> int:
	if world == null:
		return day_number
	return int(world.call("origin_day")) if world.has_method("origin_day") else int(world.get("day_count"))

func origin_time() -> float:
	if world == null:
		return day_time
	return float(world.call("origin_time")) if world.has_method("origin_time") else float(world.get("day_time"))

# Minutes de jeu (jour × 1 440 + heure) : celles du monde (temps d'origine), sinon celles des essais.
func minutes_now() -> float:
	if world != null and world.has_method("game_minutes"):
		return float(world.game_minutes())
	return float(day_number) * DayNight.DAY + day_time

func _tree_gone(id: String) -> bool:
	if gone_trees.has(id):
		return true
	if world == null:
		return false
	var cut: Variant = world.get("cut_trees")
	if cut is Dictionary and (cut as Dictionary).has(id):
		return true
	var fallen: Variant = world.get("fallen_trees")
	if fallen is Dictionary and (fallen as Dictionary).has(id):
		return true
	var cuts: Variant = world.get("tree_cuts")
	if cuts is Dictionary and (cuts as Dictionary).get(id) is Dictionary:
		var made: Variant = (cuts[id] as Dictionary).get("coupes", [])
		return made is Array and not (made as Array).is_empty()
	return false

func _trees_of_zone(zone: Vector2i) -> Array:
	if _zone_trees.has(zone):
		return _zone_trees[zone]
	if _zone_trees.size() >= ZONE_TREES_KEEP:
		_zone_trees.clear()
	var list: Array = []
	for tree: Dictionary in terrain.trees_seen(zone):
		var kind := int(tree.espece)
		var size := int(tree.get("classe", 3))
		if size < 2:
			continue
		var shape: Vector2 = Trees.trunk(kind, size) * float(tree.get("taille", 1.0))
		var at := Vector2(float(tree.x), float(tree.z))
		list.append({"id": str(tree.id), "kind": kind, "size": size, "at": at, "radius": shape.x, "trunk": shape.y})
	_zone_trees[zone] = list
	return list

# Arbres debout du territoire d'une famille : [{"id", "kind", "size", "foot" (Vector3), "radius", "trunk" (hauteur du
# tronc)}], relus toutes les PIC_TREES_EVERY s. Le pic : pas les noisetiers (des touffes) ; l'écureuil : tous.
func territory_trees(family: Family) -> Array:
	if family.trees_at > -1000.0 and clock - family.trees_at < PIC_TREES_EVERY:
		return family.trees
	family.trees_at = clock
	family.trees = []
	if terrain == null:
		return family.trees
	var reach := family.radius + 2.0
	var hazels := bool(family.info.get("nest", false))
	for zx in range(floori((family.home.x - reach) / ZONE), floori((family.home.x + reach) / ZONE) + 1):
		for zz in range(floori((family.home.y - reach) / ZONE), floori((family.home.y + reach) / ZONE) + 1):
			for tree: Dictionary in _trees_of_zone(Vector2i(zx, zz)):
				if (int(tree.kind) == Trees.HAZEL and not hazels) or (tree.at as Vector2).distance_to(family.home) > reach or _tree_gone(str(tree.id)):
					continue
				var foot := Vector3(tree.at.x, terrain.height_at(tree.at.x, tree.at.y) - 0.05, tree.at.y)
				family.trees.append({"id": tree.id, "kind": tree.kind, "size": tree.size, "foot": foot, "radius": tree.radius, "trunk": tree.trunk})
	return family.trees

static func _tree_point(tree: Dictionary, angle: float, height: float, out: float) -> Vector3:
	return (tree.foot as Vector3) + Vector3(cos(angle), 0.0, sin(angle)) * (float(tree.radius) + out) + Vector3.UP * height

# Direction (heading) face au tronc, pour un point à « angle » autour de lui.
static func _facing(angle: float) -> float:
	return atan2(-cos(angle), -sin(angle))

func _tree_by_id(family: Family, id: String) -> Dictionary:
	if id.is_empty():
		return {}
	for tree: Dictionary in territory_trees(family):
		if tree.id == id:
			return tree
	return {}

# Arbre des travaux de la famille (loge, nid) : celui qu'elle a déjà, sinon un nouveau (le travail commence). {} : aucun.
# Pic : le plus gros arbre du territoire ; écureuil : le plus proche du centre.
func _work_tree(family: Family) -> Dictionary:
	var kept := _tree_by_id(family, family.work_tree)
	if not kept.is_empty():
		if not work_started(family):
			family.work_from = _first_work(family)
			dirty = true
		return kept
	var trees := territory_trees(family)
	if trees.is_empty():
		return {}
	var best: Dictionary = {}
	var best_score := -INF
	for tree: Dictionary in trees:
		var score: float
		if bool(family.info.get("loge", false)):
			score = float(tree.size) * 10.0 + float(tree.radius) - (2.0 if int(tree.kind) == Trees.PINE else 0.0)
		else:
			score = -Vector2(tree.foot.x, tree.foot.z).distance_to(family.home)
		score += posmod(hash([family.seed, tree.id]), 100) * 0.0001
		if score > best_score:
			best_score = score
			best = tree
	family.work_tree = str(best.id)
	family.work_from = minutes_now() if work_started(family) else _first_work(family)
	family.caches_taken.clear()
	family.touched = true
	dirty = true
	return best

func _first_work(family: Family) -> float:
	return minutes_now() - HEAD_START * (LOGE_DAYS if bool(family.info.get("loge", false)) else NEST_DAYS) * DayNight.DAY

# Assez avancé pour y dormir (loge, nid) ; {} : non.
static func home_ready(home: Dictionary) -> bool:
	return not home.is_empty() and float(home.progress) > HOME_SEEN

# 0.0.9.45 (#395) : la famille dont le nid ou la loge sert à celle-ci : elle-même, ou, pour un animal posé avec un œuf qui n'a
# pas encore le sien, une famille de son espèce déjà installée dans un arbre de son territoire (dix œufs posés au même
# endroit : un seul nid).
func home_owner(family: Family) -> Family:
	if not family.placed or work_started(family):
		return family
	if family.host_at <= -1000.0 or clock - family.host_at >= PIC_TREES_EVERY:
		family.host_at = clock
		family.host = null
		for other: Family in families:
			if other != family and other.species == family.species and work_started(other) and other.home.distance_to(family.home) < family.radius + other.radius + 4.0 and not _tree_by_id(family, other.work_tree).is_empty():
				family.host = other
				break
	return family.host if family.host != null else family

# Travail commencé ? (work_from : minutes de jeu, négatives seulement dans les essais ; -1e9 : pas commencé.)
static func work_started(family: Family) -> bool:
	return family.work_from > -1.0e8

func work_progress(family: Family, days: float) -> float:
	if not work_started(family):
		return 0.0
	return clampf((minutes_now() - family.work_from) / (days * DayNight.DAY), 0.0, 1.0)

# La loge d'un couple de pics : {"tree", "angle", "height", "at" (le trou, sur l'écorce), "progress" (0 à 1)} ; {}.
func pic_loge(family: Family) -> Dictionary:
	if not bool(family.info.get("loge", false)):
		return {}
	family = home_owner(family)
	var tree := _work_tree(family)
	if tree.is_empty():
		return {}
	var angle := posmod(hash([family.seed, tree.id, "loge"]), 628) * 0.01
	var top := float(tree.trunk) - 0.25
	var height := clampf(1.5 + posmod(hash([family.seed, "hauteur de la loge"]), 100) * 0.01, minf(1.0, top), maxf(top, 1.0))
	return {"tree": tree, "angle": angle, "height": height, "at": _tree_point(tree, angle, height, 0.0), "progress": work_progress(family, LOGE_DAYS)}

# Où vit une famille d'écureuils : dans la loge finie d'un pic toute proche (« loge »), sinon dans son nid de feuilles
# (« nid », dans la couronne de son arbre) : {"kind", "tree", "at", "progress"} ; {}.
func squirrel_home(family: Family) -> Dictionary:
	if not bool(family.info.get("nest", false)):
		return {}
	family = home_owner(family)
	for pics: Family in by_species.get("pic", []):
		if pics.home.distance_to(family.home) > pics.radius + family.radius + 4.0:
			continue
		var loge := pic_loge(pics)
		if not loge.is_empty() and float(loge.progress) >= 1.0 and Vector2(loge.at.x, loge.at.z).distance_to(family.home) <= family.radius + 3.0:
			return {"kind": "loge", "tree": loge.tree, "at": loge.at, "angle": loge.angle, "progress": 1.0}
	var tree := _work_tree(family)
	if tree.is_empty():
		return {}
	var angle := posmod(hash([family.seed, tree.id, "nid"]), 628) * 0.01
	var hazel := int(tree.kind) == Trees.HAZEL
	var height := float(tree.trunk) * (0.85 if hazel else 1.0) + (0.0 if hazel else 0.25)
	return {"kind": "nid", "tree": tree, "at": _tree_point(tree, angle, height, 0.15 if hazel else 0.1), "angle": angle, "progress": work_progress(family, NEST_DAYS)}

# Dans sa loge ou son nid (endormi) : pas dessiné, pas visé.
func inside(animal: Animal, family: Family) -> bool:
	if animal.den == SquirrelLife.DEDANS:
		return true
	if animal.state != Species.SLEEP:
		return false
	if bool(family.info.get("perches", false)):
		var owner := home_owner(family)
		return animal.perch_id == owner.work_tree and not owner.work_tree.is_empty() and work_progress(owner, LOGE_DAYS) > HOME_SEEN
	if bool(family.info.get("nest", false)):
		var den := squirrel_home(family)
		return home_ready(den) and Vector2(animal.position.x, animal.position.z).distance_to(Vector2(den.tree.foot.x, den.tree.foot.z)) < float(den.tree.radius) + 1.2
	return false

# Cachettes de noisettes d'une famille d'écureuils, encore là : [{"family", "index", "at" (Vector3), "nuts", "trunk"}].
func squirrel_caches(family: Family) -> Array:
	var found: Array = []
	if not bool(family.info.get("caches", false)) or family.placed or not work_started(family):
		return found
	var made := floori((minutes_now() - family.work_from) / DayNight.DAY + 0.5)
	if made <= 0:
		return found
	var den := squirrel_home(family)
	for index in range(maxi(made - CACHE_KEEP, 0), made):
		if family.caches_taken.has(index):
			continue
		var nuts := CACHE_NUTS.x + posmod(hash([family.seed, index, "noisettes"]), CACHE_NUTS.y - CACHE_NUTS.x + 1)
		if not den.is_empty() and den.kind == "loge" and index % int(LOGE_SHARE) == int(LOGE_SHARE) - 1:
			found.append({"family": family, "index": index, "at": den.at, "nuts": nuts, "trunk": true})
			continue
		for attempt in range(4):
			var pick := hash([family.seed, index, attempt, "cachette"])
			var angle := posmod(pick, 628) * 0.01
			var distance := sqrt(posmod(pick >> 10, 1000) / 1000.0) * family.radius * 0.6 + 0.6
			var at := family.home + Vector2.from_angle(angle) * distance
			if Species.spot_ok(terrain, at, family.info):
				found.append({"family": family, "index": index, "at": Vector3(at.x, _floor(at.x, at.y), at.y), "nuts": nuts, "trunk": false})
				break
	return found

# Cachettes visées (rayon, comme pour un animal) : la plus proche ; {}.
const CACHE_AIM := 0.2

func cache_on_ray(from: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var best := {}
	var best_along := reach
	for family: Family in near:
		if not bool(family.info.get("caches", false)) or Vector2(from.x, from.z).distance_to(family.home) > family.radius + reach + 4.0:
			continue
		for cache: Dictionary in squirrel_caches(family):
			var offset: Vector3 = (cache.at as Vector3) + Vector3.UP * (0.0 if cache.trunk else 0.04) - from
			var along := offset.dot(direction)
			if along < 0.0 or along > best_along:
				continue
			if (offset - direction * along).length() <= CACHE_AIM:
				best_along = along
				best = cache.duplicate()
				best.distance = along
	return best

# Le joueur prend une cachette : ses noisettes (le monde les met dans l'inventaire) ; 0 si elle n'est plus là.
func take_cache(cache: Dictionary) -> int:
	var family: Family = cache.get("family")
	if family == null or family.caches_taken.has(int(cache.index)):
		return 0
	family.caches_taken[int(cache.index)] = true
	# Les vieilles cachettes (mangées par les écureuils) : plus besoin de les noter.
	var made := floori((minutes_now() - family.work_from) / DayNight.DAY + 0.5)
	for index: int in family.caches_taken.keys():
		if index < made - CACHE_KEEP:
			family.caches_taken.erase(index)
	family.touched = true
	dirty = true
	return int(cache.nuts)

# Un pic posé d'un coup (au loin, rattrapage, naissance) : la nuit à sa loge, sinon sur un arbre de son territoire.
func _place_pic(family: Family, animal: Animal, night: bool) -> void:
	animal.fleeing = false
	animal.airborne = false
	animal.speed = 0.0
	var trees := territory_trees(family)
	if trees.is_empty():
		animal.perch_id = ""
		animal.position.y = _floor(animal.position.x, animal.position.z)
		animal.state = Species.REST
		animal.time_left = rng.randf_range(PIC_STAY.x, PIC_STAY.y)
		return
	var loge := pic_loge(family)
	if _sleeps(animal, family, night) and not loge.is_empty():
		var spot := _loge_seat(loge, animal, true)
		animal.position = spot[0]
		animal.heading = spot[1]
		animal.perch_id = str(loge.tree.id)
		animal.state = Species.SLEEP
		animal.time_left = rng.randf_range(20.0, 40.0)
		return
	var tree: Dictionary = trees[rng.randi() % trees.size()]
	var angle := rng.randf() * TAU
	animal.position = _tree_point(tree, angle, _perch_height(tree), PIC_BARK)
	animal.heading = _facing(angle)
	animal.perch_id = str(tree.id)
	animal.state = Species.SLEEP if _sleeps(animal, family, night) else (Species.PECK if rng.randf() < 0.5 else Species.REST)
	animal.time_left = rng.randf_range(PIC_STAY.x, PIC_STAY.y)

func _perch_height(tree: Dictionary) -> float:
	var top := minf(PIC_HIGH, float(tree.trunk) * 0.95)
	return rng.randf_range(minf(PIC_LOW, top * 0.8), maxf(top, PIC_LOW))

# Place à la loge : [point, heading]. Le premier du couple au trou (inside : dans le trou), l'autre juste à côté.
func _loge_seat(loge: Dictionary, animal: Animal, sleeping: bool) -> Array:
	var angle: float = float(loge.angle) + (0.0 if animal.rank == 0 or sleeping else 0.6)
	var height: float = float(loge.height) - (0.12 if animal.rank == 0 or sleeping else 0.0)
	return [_tree_point(loge.tree, angle, height, PIC_BARK), _facing(angle)]

func _pic_fly(animal: Animal, to: Vector3, heading: float, tree_id: String, then: int, then_time: float) -> void:
	animal.perch_id = tree_id
	animal.fly_from = animal.position
	animal.fly_to = to
	animal.fly_t = 0.0
	animal.fly_time = clampf(animal.position.distance_to(to) / PIC_SPEED, 0.4, 6.0)
	animal.fly_heading = heading
	var flat := Vector2(to.x - animal.position.x, to.z - animal.position.z)
	if flat.length() > 0.05:
		animal.heading = atan2(flat.x, flat.y)
	animal.state = Species.FLY
	animal.then = then
	animal.then_time = then_time
	animal.time_left = animal.fly_time + then_time

# S'envoler loin de « away » (le joueur) : l'arbre du territoire le plus dans cette direction (pas le sien).
func _pic_leave(animal: Animal, family: Family, away: Vector2) -> void:
	var trees := territory_trees(family)
	var best: Dictionary = {}
	var best_score := -INF
	var flat := Vector2(animal.position.x, animal.position.z)
	var direction := away.normalized() if away.length() > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	for tree: Dictionary in trees:
		if tree.id == animal.perch_id:
			continue
		var offset := Vector2(tree.foot.x, tree.foot.z) - flat
		var score := offset.normalized().dot(direction) * 4.0 + minf(offset.length(), 8.0) * 0.3
		if score > best_score:
			best_score = score
			best = tree
	if best.is_empty():
		return
	var angle := Vector2(flat - Vector2(best.foot.x, best.foot.z)).angle() + rng.randf_range(-0.8, 0.8)
	_pic_fly(animal, _tree_point(best, angle, _perch_height(best), PIC_BARK), _facing(angle), str(best.id), Species.REST, rng.randf_range(4.0, 8.0))

func _pic_step(animal: Animal, family: Family, delta: float, night: bool) -> void:
	if animal.state == Species.FLY:
		animal.fly_t = minf(animal.fly_t + delta / maxf(animal.fly_time, 0.05), 1.0)
		var lift := sin(animal.fly_t * PI) * minf(PIC_ARC, animal.fly_from.distance_to(animal.fly_to) * 0.3)
		animal.position = animal.fly_from.lerp(animal.fly_to, animal.fly_t) + Vector3.UP * lift
		if animal.fly_t >= 1.0:
			animal.position = animal.fly_to
			animal.heading = animal.fly_heading
			_idle(animal, animal.then, animal.then_time)
		return
	if animal.think <= 0.0:
		var away := Vector2(animal.position.x - observer.x, animal.position.z - observer.z)
		animal.distance = away.length()
		animal.think = (THINK_NEAR if animal.distance < 24.0 else THINK_FAR) * rng.randf_range(0.85, 1.15)
		animal.stride = 1 if animal.distance < STRIDE_4 else 2
		# Son arbre coupé ou abattu : il s'envole.
		if not animal.perch_id.is_empty() and _tree_gone(animal.perch_id):
			_pic_leave(animal, family, away)
			return
		# Le joueur tout près (en Survie comme en Créatif) : il s'envole un peu plus loin (pas endormi dans sa loge).
		var limit: float = 0.0 if trusts_always(family) else (float(family.info.flee_crouched) if observer_quiet else float(family.info.flee_at))
		if observer_active and animal.distance < limit and absf(animal.position.y - observer.y) < 3.0 and not inside(animal, family):
			_pic_leave(animal, family, away)
			return
		# Il frappe : une rafale de temps en temps, qu'on entend de loin.
		if animal.state == Species.PECK and animal.distance < PIC_DRUM_REACH and rng.randf() < 0.12:
			voiced.emit(animal, family, "tambour")
	if animal.time_left <= 0.0:
		_pic_choose(animal, family, night)

func _pic_choose(animal: Animal, family: Family, night: bool) -> void:
	var trees := territory_trees(family)
	var loge := pic_loge(family)
	if _sleeps(animal, family, night):
		if not loge.is_empty():
			var seat := _loge_seat(loge, animal, true)
			if animal.state == Species.SLEEP or animal.position.distance_to(seat[0]) < 0.05:
				_idle(animal, Species.SLEEP, rng.randf_range(20.0, 40.0))
				animal.position = seat[0]
				animal.heading = seat[1]
				return
			_pic_fly(animal, seat[0], seat[1], str(loge.tree.id), Species.SLEEP, rng.randf_range(20.0, 40.0))
			return
		_idle(animal, Species.SLEEP, rng.randf_range(20.0, 40.0))
		return
	var stay := rng.randf_range(PIC_STAY.x, PIC_STAY.y)
	if trees.is_empty():
		_idle(animal, Species.PECK if animal.state != Species.PECK and rng.randf() < 0.5 else Species.REST, stay)
		return
	var here := _tree_by_id(family, animal.perch_id)
	if not here.is_empty() and animal.state != Species.SLEEP and rng.randf() < 0.4:
		_idle(animal, Species.REST if animal.state == Species.PECK else Species.PECK, stay)
		return
	# Le jour, une fois sur deux : à la loge, il creuse (le second du couple, juste à côté).
	if not loge.is_empty() and float(loge.progress) < 1.0 and rng.randf() < 0.5:
		var seat := _loge_seat(loge, animal, false)
		_pic_fly(animal, seat[0], seat[1], str(loge.tree.id), Species.PECK, stay)
		return
	var tree: Dictionary = trees[rng.randi() % trees.size()]
	if tree.id == animal.perch_id and trees.size() > 1:
		tree = trees[(trees.find(tree) + 1) % trees.size()]
	var angle := rng.randf() * TAU
	_pic_fly(animal, _tree_point(tree, angle, _perch_height(tree), PIC_BARK), _facing(angle), str(tree.id), Species.PECK if rng.randf() < 0.6 else Species.REST, stay)

# --- Le sol ---

# Sol réel sous ce point, près de la hauteur y : avec les collisions (close), le premier appui sous l'animal ; sinon,
# ou sans appui à portée (trou profond, collisions pas encore faites), le haut du terrain calculé.
func _ground(x: float, z: float, y: float, close: bool) -> float:
	_tree_hit = false
	if close and _space != null:
		var found := _ray_ground(x, y, z)
		if not is_nan(found):
			return found
	return _floor(x, z)

func _ray_ground(x: float, y: float, z: float) -> float:
	_query.from = Vector3(x, y + RAY_UP, z)
	_query.to = Vector3(x, y - RAY_DOWN, z)
	_query.exclude = _exclude
	for attempt in range(4):
		var hit := _space.intersect_ray(_query)
		if hit.is_empty():
			return NAN
		var body: Object = hit.collider
		if body is Node:
			if body.is_in_group("ground") or body.is_in_group("rocks") or body.is_in_group("pebbles") or body.is_in_group("blocks"):
				return hit.position.y
			if body.is_in_group("trees"):
				_tree_hit = true
		var skipped: Array[RID] = _query.exclude.duplicate()
		skipped.append(hit.rid)
		_query.exclude = skipped
	return NAN

# Un tronc, un mur ou un rocher trop haut juste devant (rayon à mi-corps, aussi loin qu'il ira d'ici la prochaine réflexion).
func _obstacle_ahead(animal: Animal, family: Family) -> bool:
	var forward := Vector3(sin(animal.heading), 0.0, cos(animal.heading))
	var height: float = float(family.info.height) * animal.size * 0.5
	_query.from = animal.position + Vector3.UP * height
	_query.to = _query.from + forward * (animal.speed * THINK_NEAR + 0.25)
	_query.exclude = _exclude
	var hit := _space.intersect_ray(_query)
	if hit.is_empty():
		return false
	var body: Object = hit.collider
	# 0.0.9.19 (#351) : le tronc où il court grimper n'est pas un obstacle (il s'arrêtait devant, sans jamais monter).
	if body == animal.tree and animal.climb_phase == 1:
		return false
	if body is Node and body.is_in_group("trees"):
		return true
	# Pente du sol ou petit rocher qu'il monte d'un bond : pas un obstacle.
	var normal: Vector3 = hit.normal
	if normal.y > 0.55:
		return false
	_tree_hit = false
	var top := _ray_ground(hit.position.x + forward.x * 0.08, animal.position.y + float(family.info.step_up), hit.position.z + forward.z * 0.08)
	return _tree_hit or is_nan(top) or top - animal.position.y > float(family.info.step_up)

# Haut du terrain plein à cet endroit : le sol de la graine, ou, dans une colonne changée, le premier point plein en
# descendant (creusé ou posé), entre les quatre colonnes de 50 cm autour.
func _floor(x: float, z: float) -> float:
	var cx := floori(x / SmoothTerrain.STEP)
	var cz := floori(z / SmoothTerrain.STEP)
	var changed: Dictionary = terrain.columns
	if changed.is_empty() or not (changed.has(Vector2i(cx, cz)) or changed.has(Vector2i(cx + 1, cz)) or changed.has(Vector2i(cx, cz + 1)) or changed.has(Vector2i(cx + 1, cz + 1))):
		return terrain.height_at(x, z)
	var fx := x / SmoothTerrain.STEP - cx
	var fz := z / SmoothTerrain.STEP - cz
	var low := lerpf(_top(Vector2i(cx, cz)), _top(Vector2i(cx + 1, cz)), fx)
	var high := lerpf(_top(Vector2i(cx, cz + 1)), _top(Vector2i(cx + 1, cz + 1)), fx)
	return lerpf(low, high, fz)

func _top(column: Vector2i) -> float:
	if not terrain.columns.has(column):
		return terrain.ground_height(column)
	if _tops.has(column):
		return _tops[column]
	var start := ceili((terrain.ground_height(column) + TOP_ABOVE) / SmoothTerrain.STEP)
	var result: float = terrain.mother_rock_top * SmoothTerrain.STEP
	for y in range(start, terrain.mother_rock_top, -1):
		var below: float = terrain.density(Vector3i(column.x, y, column.y))
		if below > 0.0:
			var above: float = terrain.density(Vector3i(column.x, y + 1, column.y))
			result = (y + below / maxf(below - above, 0.0001)) * SmoothTerrain.STEP
			break
	_tops[column] = result
	return result

# Le terrain a changé à ces points (world.gd, _refresh_terrain) : le haut de ces colonnes est à relire.
func terrain_changed(points: Array) -> void:
	if _tops.is_empty():
		return
	for point: Vector3i in points:
		_tops.erase(Vector2i(point.x, point.z))

func _water_depth(x: float, z: float, ground: float) -> float:
	var level: float = world.water_surface(Vector2(x, z)) if world != null else terrain.water_level_at(Vector2(x, z))
	return level - ground

# --- Sauvegarde ---

# Par famille : numéro (2 octets), contrôle du centre (2), moment de sa dernière simulation (4 : secondes du temps de
# vie des animaux), nombre de membres (1) ; par membre : écart au centre en centimètres (2 + 2), cap (1), taille et
# jeune (1) ; 0.0.9.3 (format 2) : confiance (1, 0 à 255), rencontré, vu, nourri (1 : bits 1, 2, 4). Une famille peut
# n'avoir plus aucun membre (tous retirés en Créatif).
# 0.0.9.5 (format 3) : le nombre de membres porte le bit 0x80 ; suivent les battus en attente de retour (1) et le jour
# du dernier retour (4, -1 : aucun) ; par membre, un octet de plus : ses vies (0 à 254 : part de ses vies pleines ; 255 :
# pleines, ou espèce sans vies).
const RECORD_HEAD := 9
const RECORD_HEAD_3 := 14
const RECORD_MEMBER := 8
const RECORD_MEMBER_1 := 6
const RECORD_MEMBER_3 := 9
const RECORD_FORMAT_3 := 0x80

func _encode(family: Family) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u16(family.id)
	buffer.put_u16(_home_check(family))
	# Famille « loin » : le moment où on l'a quittée ; simulée en ce moment : maintenant.
	buffer.put_u32(clampi(roundi(family.left_at if family.level == AWAY and family.left_at >= 0.0 else clock), 0, 0xFFFFFFFF))
	buffer.put_u8(family.members.size() | RECORD_FORMAT_3)
	buffer.put_u8(clampi(family.beaten, 0, 255))
	buffer.put_32(family.return_day)
	var most := float(family.info.get("health", 0.0))
	for animal: Animal in family.members:
		buffer.put_16(clampi(roundi((animal.position.x - family.home.x) * 100.0), -32000, 32000))
		buffer.put_16(clampi(roundi((animal.position.z - family.home.y) * 100.0), -32000, 32000))
		buffer.put_u8(int(fposmod(animal.heading, TAU) / TAU * 255.0))
		buffer.put_u8(clampi(roundi((animal.size - 0.5) * 200.0), 0, 127) | (128 if animal.young else 0))
		buffer.put_u8(clampi(roundi(animal.trust * 255.0), 0, 255))
		buffer.put_u8((1 if animal.met else 0) | (2 if animal.seen else 0) | (4 if animal.fed else 0))
		buffer.put_u8(255 if most <= 0.0 or animal.health < 0.0 or animal.health >= most else clampi(floori(animal.health / most * 254.0), 0, 254))
	return buffer.data_array

static func _home_check(family: Family) -> int:
	return (roundi(family.home.x * 10.0) * 31 + roundi(family.home.y * 10.0)) & 0xFFFF

# Membres relus ; null si l'enregistrement ne va pas avec cette famille (alors : tirés de la graine). Format 1 (6
# octets par membre, sans caractère) ou 2 (8 octets), reconnu à la taille.
func _decode(family: Family) -> Variant:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = family.saved
	if buffer.get_size() < RECORD_HEAD:
		return null
	buffer.get_u16()
	if buffer.get_u16() != _home_check(family):
		return null
	buffer.get_u32()
	var count := buffer.get_u8()
	var member := RECORD_MEMBER
	if count & RECORD_FORMAT_3:
		count &= 0x7F
		if count > 16 or buffer.get_size() != RECORD_HEAD_3 + count * RECORD_MEMBER_3:
			return null
		member = RECORD_MEMBER_3
		family.beaten = buffer.get_u8()
		family.return_day = buffer.get_32()
	elif count > 16:
		return null
	elif buffer.get_size() != RECORD_HEAD + count * RECORD_MEMBER:
		if count < 1 or buffer.get_size() != RECORD_HEAD + count * RECORD_MEMBER_1:
			return null
		member = RECORD_MEMBER_1
	var result := []
	for index in range(count):
		var x := family.home.x + buffer.get_16() / 100.0
		var z := family.home.y + buffer.get_16() / 100.0
		var heading := buffer.get_u8() / 255.0 * TAU
		var packed := buffer.get_u8()
		var entry := {"young": packed >= 128, "size": 0.5 + (packed & 127) / 200.0, "at": Vector2(x, z), "heading": heading}
		if member != RECORD_MEMBER_1:
			entry.trust = buffer.get_u8() / 255.0
			var flags := buffer.get_u8()
			entry.met = (flags & 1) != 0
			entry.seen = (flags & 2) != 0
			entry.fed = (flags & 4) != 0
		if member == RECORD_MEMBER_3:
			var health := buffer.get_u8()
			entry.health = 1.0 if health == 255 else health / 254.0
		result.append(entry)
	return result

# « temps » : le temps de vie des animaux (clock), repris à la réouverture (le rattrapage du temps en dépend).
func to_data() -> Dictionary:
	var species_data := {}
	for species: String in by_species:
		var records: Array = []
		for family: Family in by_species[species]:
			if family.born and family.touched:
				records.append(_encode(family))
			elif not family.saved.is_empty():
				records.append(family.saved)
		species_data[species] = {"apparition": int(versions.get(species, 0)), "familles": records}
	# 0.0.9.3 : animaux posés en Créatif : espèce, centre, graine et l'enregistrement de la famille.
	var placed_data: Array = []
	for family: Family in families:
		if family.placed:
			placed_data.append({"espece": family.species, "centre": [family.home.x, family.home.y], "graine": family.seed, "famille": _encode(family) if family.born else family.saved})
			# 0.0.9.45 (#395) : son nid ou sa loge [arbre, depuis] : une clé de plus (les versions d'avant ne la lisent pas).
			if work_started(family):
				placed_data[-1]["travaux"] = [family.work_tree, family.work_from]
	# 0.0.9.11 (#189) : travaux des familles de la graine (loges, nids, cachettes prises) : [espèce, rang, arbre, depuis,
	# cachettes prises]. Une clé de plus, dans le même format (les versions d'avant ne la lisent pas).
	var works: Array = []
	for family: Family in families:
		if not family.placed and work_started(family):
			works.append([family.species, family.id, family.work_tree, family.work_from, family.caches_taken.keys()])
	return {"format": FORMAT, "temps": clock, "especes": species_data, "posees": placed_data, "travaux": works, "fiches": notes_to_data()}

static func valid_data(data: Variant) -> bool:
	return data is Dictionary and data.get("format") is int and int(data.format) >= 1 and data.get("especes") is Dictionary

# Ce qui a été enregistré : gardé par famille, appliqué quand elle naît. Une espèce dont la version d'apparition a
# changé n'est pas relue (ses familles ne sont plus les mêmes).
func from_data(data: Dictionary) -> void:
	if not valid_data(data) or int(data.format) > FORMAT:
		return
	var saved_clock: Variant = data.get("temps")
	if saved_clock is float or saved_clock is int:
		clock = maxf(clock, float(saved_clock))
	for species: String in by_species:
		var entry: Variant = data.especes.get(species)
		if not entry is Dictionary or int(entry.get("apparition", 0)) != int(versions.get(species, 0)) or not entry.get("familles") is Array:
			continue
		var list: Array = by_species[species]
		for record: Variant in entry.familles:
			if not record is PackedByteArray or record.size() < RECORD_HEAD:
				continue
			var id: int = record.decode_u16(0)
			if id < list.size() and not list[id].born and record.decode_u16(2) == _home_check(list[id]):
				list[id].saved = record
				list[id].touched = true
				# Depuis ce moment, plus de simulation : à rattraper quand la famille reviendra.
				list[id].left_at = minf(float(record.decode_u32(4)), clock)
	# 0.0.9.19 (#354) : fiches des animaux (clé absente avant : rien à relire).
	notes_from(data.get("fiches"), data.especes)
	# 0.0.9.11 (#189) : travaux (seulement pour une espèce relue : même version d'apparition).
	var works: Variant = data.get("travaux", [])
	if works is Array:
		for work: Variant in works:
			if not work is Array or (work as Array).size() < 5 or not by_species.has(str(work[0])):
				continue
			var entry: Variant = data.especes.get(str(work[0]))
			if not entry is Dictionary or int(entry.get("apparition", 0)) != int(versions.get(str(work[0]), 0)):
				continue
			var list: Array = by_species[str(work[0])]
			var id := int(work[1])
			if id < 0 or id >= list.size() or not (work[3] is float or work[3] is int):
				continue
			var family: Family = list[id]
			family.work_tree = str(work[2])
			family.work_from = float(work[3])
			if work[4] is Array:
				for taken: Variant in work[4]:
					if taken is int or taken is float:
						family.caches_taken[int(taken)] = true
	# 0.0.9.3 : animaux posés en Créatif (une espèce inconnue de cette version : laissée de côté).
	var placed_data: Variant = data.get("posees", [])
	if not placed_data is Array:
		return
	for entry: Variant in placed_data:
		if not entry is Dictionary or not Species.SPECIES.has(str(entry.get("espece", ""))) or not entry.get("centre") is Array or (entry.centre as Array).size() != 2 or not entry.get("famille") is PackedByteArray:
			continue
		var record: PackedByteArray = entry.famille
		if record.size() < RECORD_HEAD or placed_count() >= PLACED_MAX:
			continue
		var family := Family.new()
		family.species = str(entry.espece)
		family.info = Species.SPECIES[family.species]
		family.home = Vector2(float(entry.centre[0]), float(entry.centre[1]))
		family.radius = PLACED_RADIUS
		family.seed = int(entry.get("graine", 0))
		family.id = record.decode_u16(0)
		family.count = record.decode_u8(8) & 0x7F
		family.placed = true
		family.touched = true
		family.saved = record
		family.left_at = minf(float(record.decode_u32(4)), clock)
		var made: Variant = entry.get("travaux")
		if made is Array and (made as Array).size() >= 2 and made[0] is String and (made[1] is float or made[1] is int):
			family.work_tree = made[0]
			family.work_from = float(made[1])
		families.append(family)

# Vrai : un autre programme tient animaux.bin (0.1.3.6 ; world_base.gd : held_file).
var file_held := false

func load_from(folder: String) -> String:
	if folder.is_empty():
		return ""
	var path := folder.path_join(FILE)
	var opened := Files.open_own(path, true)
	file_held = opened.has("held")
	if not opened.has("file"):
		return ""
	var data: Variant = null
	if opened.file != null:
		data = opened.file.get_var()
		opened.file.close()
	if valid_data(data):
		from_data(data)
		return ""
	# Illisible : mis de côté, jamais écrasé (comme les zones).
	var kept := Files.set_aside(path)
	file_held = kept.is_empty()
	return "" if file_held else "Animaux illisibles mis de côté : %s" % kept

# Seulement si quelque chose a bougé depuis le dernier enregistrement ; écriture sûre (fichier temporaire, puis remplacement).
func save(folder: String) -> bool:
	if folder.is_empty() or not dirty:
		return true
	var path := folder.path_join(FILE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var temporary := path + ".tmp"
	var file := FileAccess.open_compressed(temporary, FileAccess.WRITE, FileAccess.COMPRESSION_DEFLATE)
	if file == null:
		return false
	file.store_var(to_data())
	var error := file.get_error()
	file.close()
	if error != OK or not Files.ends_well(temporary):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return false
	if not Files.replace(temporary, path):
		return false
	dirty = false
	return true

# --- 0.0.9.19 (#354) : fiche d'un animal ---
# Ce que le joueur a fait avec chaque animal (caresses, repas et quoi, coups, jeux) et ce que chaque chose a changé à sa
# confiance, gardé sur l'animal (notes) et enregistré dans animaux.bin (clé « fiches » : {"version", "liste" : clé de
# l'animal → notes}) : seulement les animaux avec qui il s'est passé quelque chose (sauvegarde légère). Une clé de plus
# dans le même format 3 : les versions d'avant ne la lisent pas, les anciennes sauvegardes s'ouvrent comme avant.
const NOTES_VERSION := 1
# Causes, dans l'ordre de la fiche.
const NOTE_CAUSES := ["rencontre", "caresses", "repas", "jeux", "rassure", "coups", "peur", "celeste"]
const NOTE_COUNTS := ["caresses", "coups", "jeux"]
# Fiches lues, pas encore données à leur animal (sa famille n'est pas encore née dans cette partie).
var _saved_notes: Dictionary = {}

# Clé d'un animal : espèce, famille, rang (posé en Créatif : la graine de sa famille).
static func note_key(family: Family, rank: int) -> String:
	return ("posee/%d/%d" % [family.seed, rank]) if family.placed else ("%s/%d/%d" % [family.species, family.id, rank])

# Sa confiance change (bornée de 0 à 1) ; ce qui a vraiment changé est noté sous sa cause.
func _trust_by(animal: Animal, family: Family, cause: String, change: float) -> void:
	var before := animal.trust
	animal.trust = clampf(animal.trust + change, 0.0, 1.0)
	var done := animal.trust - before
	dirty = true
	# 0.1.1.1 (#325) : un animal rassuré de loin, jamais rencontré, ne compte pas.
	if cause != "rassure" or animal.met:
		_note_trust(family.species, animal.trust)
	if absf(done) < 0.00001:
		return
	var given: Dictionary = animal.notes.get_or_add("confiance", {})
	given[cause] = float(given.get(cause, 0.0)) + done
	family.touched = true

# Une caresse, un coup, un jeu, un repas (et quoi) de plus.
func _count(animal: Animal, family: Family, what: String, item := "") -> void:
	if what == "repas":
		var meals: Dictionary = animal.notes.get_or_add("repas", {})
		var key := item if not item.is_empty() else "?"
		meals[key] = int(meals.get(key, 0)) + 1
	else:
		animal.notes[what] = int(animal.notes.get(what, 0)) + 1
	family.touched = true
	dirty = true

# Notes relues : seulement des nombres connus (un fichier abîmé ou d'une version plus récente ne casse rien).
static func clean_notes(data: Variant) -> Dictionary:
	var notes := {}
	if not data is Dictionary:
		return notes
	for what: String in NOTE_COUNTS:
		var value: Variant = data.get(what)
		if (value is int or value is float) and int(value) > 0:
			notes[what] = int(value)
	var meals: Variant = data.get("repas")
	if meals is Dictionary:
		var kept := {}
		for item: Variant in meals:
			if item is String and (meals[item] is int or meals[item] is float) and int(meals[item]) > 0:
				kept[item] = int(meals[item])
		if not kept.is_empty():
			notes.repas = kept
	var given: Variant = data.get("confiance")
	if given is Dictionary:
		var kept := {}
		for cause: Variant in given:
			if cause is String and NOTE_CAUSES.has(cause) and (given[cause] is float or given[cause] is int) and is_finite(float(given[cause])):
				kept[cause] = clampf(float(given[cause]), -1.0, 1.0)
		if not kept.is_empty():
			notes.confiance = kept
	return notes

func notes_to_data() -> Dictionary:
	var notes := _saved_notes.duplicate(true)
	for family: Family in families:
		if not family.born:
			continue
		for animal: Animal in family.members:
			if not animal.notes.is_empty():
				notes[note_key(family, animal.rank)] = animal.notes.duplicate(true)
	return {"version": NOTES_VERSION, "liste": notes}

func notes_from(data: Variant, species_data: Dictionary) -> void:
	if not data is Dictionary or not (data.get("version") is int or data.get("version") is float) or int(data.version) < 1 or not data.get("liste") is Dictionary:
		return
	for key: Variant in data.liste:
		if not key is String:
			continue
		var parts: PackedStringArray = (key as String).split("/")
		if parts.size() != 3:
			continue
		# Une espèce dont la version d'apparition a changé : ses familles ne sont plus les mêmes.
		if parts[0] != "posee":
			var entry: Variant = species_data.get(parts[0])
			if not by_species.has(parts[0]) or not entry is Dictionary or int(entry.get("apparition", 0)) != int(versions.get(parts[0], 0)):
				continue
		var notes := clean_notes(data.liste[key])
		if not notes.is_empty():
			_saved_notes[key] = notes

# Tout ce que montre la fiche (O + A) : espèce, famille, âge, vie, confiance et pourquoi, ce qu'il aime, où il vit.
func card_of(animal: Animal, family: Family) -> Dictionary:
	var info := family.info
	var start := first_trust(family, animal.rank)
	var given: Dictionary = animal.notes.get("confiance", {})
	var explained := 0.0
	for cause: String in given:
		explained += float(given[cause])
	var home := {}
	if bool(info.get("loge", false)):
		var loge := pic_loge(family)
		if not loge.is_empty():
			home = {"kind": "loge", "at": loge.at, "progress": float(loge.progress)}
	elif bool(info.get("nest", false)):
		var den := squirrel_home(family)
		if not den.is_empty():
			home = {"kind": str(den.kind), "at": den.at, "progress": float(den.progress)}
	elif bool(info.get("den", false)):
		home = {"kind": "terrier", "at": Vector3(family.home.x, terrain.height_at(family.home.x, family.home.y) if terrain != null else animal.position.y, family.home.y), "progress": 1.0}
	if home.is_empty():
		home = {"kind": "lac" if Species.swims(info) else "territoire", "at": Vector3(family.home.x, animal.position.y, family.home.y), "progress": 1.0}
	var most := float(info.get("health", 0.0))
	return {
		"species": family.species, "name": str(info.young_name if animal.young else info.name), "kind": int(info.kind),
		"young": animal.young, "placed": family.placed, "portrait": str(info.get("portrait", "")),
		"health": animal.health, "health_max": most,
		"trust": animal.trust, "start_trust": start, "trust_other": animal.trust - start - explained,
		"always": trusts_always(family), "likes": (info.get("likes", []) as Array).duplicate(),
		"caresses": int(animal.notes.get("caresses", 0)), "coups": int(animal.notes.get("coups", 0)), "jeux": int(animal.notes.get("jeux", 0)),
		"repas": (animal.notes.get("repas", {}) as Dictionary).duplicate(), "confiance": given.duplicate(),
		"home": home, "members": family.members.size(), "active": str(info.get("active", "jour")),
	}

# --- Informations ---

func animal_count(species: String = "") -> int:
	var total := 0
	for family: Family in families:
		if species.is_empty() or family.species == species:
			total += family.count
	return total

func nearest_family(at: Vector2, species: String = "") -> Family:
	var best: Family = null
	var best_distance := INF
	for family: Family in families:
		var distance := at.distance_squared_to(family.home)
		if distance < best_distance and (species.is_empty() or family.species == species):
			best_distance = distance
			best = family
	return best

static func direction_name(offset: Vector2) -> String:
	# Le nord de la carte : vers −Z ; l'est : vers +X.
	var names := ["à l'est", "au sud-est", "au sud", "au sud-ouest", "à l'ouest", "au nord-ouest", "au nord", "au nord-est"]
	return names[posmod(roundi(offset.angle() / (TAU / 8.0)), 8)]

# Ligne des informations du monde (F3).
func info_text() -> String:
	if families.is_empty():
		return "Animaux : aucun dans ce monde."
	var parts: Array = []
	for species: String in by_species:
		var list: Array = by_species[species]
		if not list.is_empty():
			parts.append("%d familles (%s, %d animaux)" % [list.size(), str(Species.SPECIES[species].name).to_lower(), animal_count(species)])
	# 0.0.9.3 : posés en Créatif.
	var placed := placed_count()
	if placed > 0:
		parts.append("%d posés" % placed)
	# 0.0.9.5 : fâchés autour du joueur, battus qui reviendront.
	var angry := 0
	for family: Family in near:
		for animal: Animal in family.members:
			if animal.angry > 0.0:
				angry += 1
	var beaten := 0
	for family: Family in families:
		beaten += family.beaten
	if angry > 0:
		parts.append("%d fâché%s" % [angry, "s" if angry > 1 else ""])
	if beaten > 0:
		parts.append("%d battu%s qui reviendr%s" % [beaten, "s" if beaten > 1 else "", "ont" if beaten > 1 else "a"])
	var here := Vector2(observer.x, observer.z)
	var closest := nearest_family(here)
	var where := ""
	if closest != null:
		var offset := closest.home - here
		where = " La plus proche : %s à %d m %s." % [str(closest.info.name).to_lower(), roundi(offset.length()), direction_name(offset)] if offset.length() > 12.0 else " Une famille vit ici."
	var drawn := "" if view == null else " ; %d animés, %d en série" % [view.animated_count(), view.series_count()]
	return "Animaux : %s. Simulation proche : %d familles, lointaine : %d%s.%s" % [", ".join(parts), near.size(), far.size(), drawn, where]

# Animal visé : le premier dont la boule (centre à mi-corps) coupe ce rayon avant « reach » mètres ; {} sinon.
const AIM_ROOM := 2.5

func animal_on_ray(from: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var best := {}
	var best_along := reach
	for family: Family in near:
		for animal: Animal in family.members:
			# 0.0.9.47 (signalé par l'utilisateur : impossible de frapper les rats) : la distance de l'animal lui-même, plus celle
			# du centre de sa famille : des rats qui nous ont poursuivis à plus de 30 m de chez eux n'étaient plus visés du tout.
			if animal.dying > 0.0 or animal.position.distance_squared_to(from) > (reach + AIM_ROOM) * (reach + AIM_ROOM) or inside(animal, family):
				continue
			var radius: float = float(family.info.height) * animal.size * 0.5
			var offset := animal.position + Vector3.UP * radius - from
			# 0.0.9.6 : boule visée propre à l'espèce (rat démon : plus long que haut ; piranha : centré sur lui).
			if family.info.has("hit_radius"):
				offset = animal.position + Vector3.UP * (0.0 if Species.swims(family.info) else radius) - from
				radius = float(family.info.hit_radius) * animal.size
			# Rat démon : plusieurs boules le long du corps (hit_along : mètres devant son centre, selon sa taille).
			var forward := Vector3(sin(animal.heading), 0.0, cos(animal.heading)) * animal.size
			for ahead: float in family.info.get("hit_along", [0.0]):
				var ball := offset + forward * ahead
				var along := ball.dot(direction)
				if along < 0.0 or along > best_along:
					continue
				if (ball - direction * along).length() <= radius:
					best_along = along
					best = {"animal": animal, "family": family, "distance": along, "name": str(family.info.young_name if animal.young else family.info.name)}
	return best

# 0.0.9.5 : l'animal touché par un objet qui file de « from » à « to » (l'épieu lancé), le premier sur le chemin ; {}.
func animal_on_segment(from: Vector3, to: Vector3) -> Dictionary:
	var length := from.distance_to(to)
	if length < 0.0001:
		return {}
	return animal_on_ray(from, (to - from) / length, length)
