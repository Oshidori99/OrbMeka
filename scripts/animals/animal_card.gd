extends PanelContainer
# 0.0.9.19 (#354, demande de l'utilisateur) : la fiche de l'animal visé (O + A ; encore O + A : fermée). Images d'abord,
# peu de texte : son portrait, son nom, sa famille (céleste, neutre, hostile), jeune ou adulte, sa vie ; sa confiance
# (une barre) et pourquoi : une petite case par chose faite avec lui (caresses, repas et quoi, jeux, coups…), avec
# combien de fois et ce que cela a changé (+ en vert, - en rouge) ; ce qu'il aime (images) ; où il vit et dans quelle
# direction. À droite de l'écran, sans prendre la souris ; revue deux fois par seconde ; fermée seule si l'animal n'est
# plus là ou qu'on s'en éloigne (AWAY m). Les données : animals.gd card_of.
const Species = preload("res://scripts/animals/animal_species.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Inventory = preload("res://scripts/items/inventory.gd")

const AWAY := 30.0
const EVERY := 0.5
const KIND_NAMES := ["Céleste", "Neutre", "Hostile"]
const KIND_COLORS := [Color(0.55, 0.85, 1.0), Color(1.0, 0.8, 0.4), Color(1.0, 0.45, 0.45)]
# Chaque cause de la fiche : image (« menu:… » ou « objet:… » ; vide : un mot) et nom au survol.
const CAUSES := {
	"rencontre": ["", "Première rencontre"], "caresses": ["menu:main", "Caresses"], "repas": ["menu:manger", "Repas donnés"],
	"jeux": ["menu:pelote", "Jeux"], "rassure": ["", "Rassuré (un des siens nourri)"], "coups": ["menu:gourdin", "Coups reçus"],
	"peur": ["", "Peur (couru sur lui)"], "celeste": ["", "Nekoshi céleste"],
}
const CAUSE_WORDS := {"rencontre": "1re", "rassure": "calme", "peur": "peur", "celeste": "éclair"}
const HOME_NAMES := {"nid": "Nid", "loge": "Loge", "terrier": "Terrier", "territoire": "Territoire", "lac": "Lac"}

var animals: Node
var animal: RefCounted
var family: RefCounted
var text_scale := 1.0
var column: VBoxContainer
var card := {}
var _wait := 0.0

func setup(manager: Node, the_animal: RefCounted, the_family: RefCounted, scale: float) -> void:
	animals = manager
	animal = the_animal
	family = the_family
	text_scale = scale

func _ready() -> void:
	name = "FicheAnimal"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.2, 0.9)
	style.border_color = Color(0.62, 0.55, 1.0, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(roundf(12 * text_scale))
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = Vector2(roundf(300 * text_scale), 0)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(6 * text_scale))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	refresh()

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		refresh()

# L'animal est-il toujours là (pas parti, pas battu, pas trop loin) ?
func still_there() -> bool:
	if animals == null or animal == null or family == null or not family.members.has(animal) or float(animal.dying) > 0.0:
		return false
	return (animal.position as Vector3).distance_to(animals.observer) <= AWAY

func refresh() -> void:
	if not still_there():
		queue_free()
		return
	card = animals.card_of(animal, family)
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	_build()
	_place()
	_place.call_deferred()

# À droite, au milieu de la hauteur (sous la petite carte), à sa taille (revue une image plus tard : les textes neufs
# n'ont leur taille qu'alors).
# 0.0.9.23 (#372, signalé par l'utilisateur : fiche coupée) : toujours entière dans l'écran : placée dans ses bords, et
# réduite (scale) si elle est plus grande que lui (grand texte, petite fenêtre).
func _place() -> void:
	if not is_inside_tree():
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	reset_size()
	var view: Vector2 = get_viewport_rect().size
	var margin := roundf(18 * text_scale)
	var room := view - Vector2.ONE * margin * 2.0
	var shrink := minf(1.0, minf(room.x / maxf(size.x, 1.0), room.y / maxf(size.y, 1.0)))
	scale = Vector2.ONE * shrink
	var shown := size * shrink
	# À droite ; au milieu de la hauteur, un peu plus bas (sous l'heure), sans sortir de l'écran.
	var top := clampf((view.y - shown.y) * 0.5 + roundf(40 * text_scale), margin, maxf(margin, view.y - margin - shown.y))
	position = Vector2(maxf(margin, view.x - margin - shown.x), top)

func _label(text: String, size: int, color := Color(0.92, 0.92, 0.98)) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", roundi(size * text_scale))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _picture(texture: Texture2D, side: float, tip := "") -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2.ONE * roundf(side * text_scale)
	picture.tooltip_text = tip
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

static func image_of(key: String) -> Texture2D:
	if key.begins_with("menu:"):
		return MenuImages.texture(key.substr(5))
	if key.begins_with("objet:"):
		return ItemIcons.texture(key.substr(6))
	return null

func _bar(share: float, color: Color, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = clampf(share, 0.0, 1.0) * 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, roundf(height * text_scale))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.45)
	back.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	return bar

# Ce qu'une chose a changé à sa confiance, en points sur 100 (« +12 », « -5 »).
static func points(change: float) -> String:
	var value := roundi(change * 100.0)
	return ("+%d" % value) if value > 0 else str(value)

func _build() -> void:
	# Portrait, nom, famille et âge.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", roundi(10 * text_scale))
	column.add_child(top)
	var portrait: Texture2D = load(str(card.portrait)) if ResourceLoader.exists(str(card.portrait)) else null
	top.add_child(_picture(portrait, 72, str(card.name)))
	var names := VBoxContainer.new()
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(names)
	names.add_child(_label(str(card.name), 19, Color(1.0, 0.86, 0.55)))
	var kind := clampi(int(card.kind), 0, 2)
	names.add_child(_label("%s · %s" % [KIND_NAMES[kind], "jeune" if bool(card.young) else "adulte"], 14, KIND_COLORS[kind]))
	# Vie (ceux qui en ont : un céleste ne se blesse jamais).
	if float(card.health_max) > 0.0:
		var life := HBoxContainer.new()
		life.add_child(_label("♥", 15, Color(1.0, 0.45, 0.5)))
		life.add_child(_bar(float(card.health) / float(card.health_max), Color(0.85, 0.25, 0.3), 12))
		life.add_child(_label("%d / %d" % [ceili(float(card.health)), roundi(float(card.health_max))], 13))
		column.add_child(life)
	# Confiance : la barre, puis pourquoi.
	var trust := HBoxContainer.new()
	trust.add_theme_constant_override("separation", roundi(6 * text_scale))
	trust.add_child(_label("Confiance", 14, Color(0.6, 0.85, 0.82)))
	trust.add_child(_bar(float(card.trust), Color(0.45, 0.8, 0.55), 14))
	trust.add_child(_label("%d %%" % roundi(float(card.trust) * 100.0), 14))
	column.add_child(trust)
	if bool(card.always):
		column.add_child(_label("Mode Céleste : il vous fait toujours confiance.", 12, Color(0.75, 0.75, 0.85)))
	var reasons := HFlowContainer.new()
	reasons.name = "Pourquoi"
	reasons.add_theme_constant_override("h_separation", roundi(8 * text_scale))
	reasons.add_theme_constant_override("v_separation", roundi(4 * text_scale))
	column.add_child(reasons)
	reasons.add_child(_chip(null, "départ", "", float(card.start_trust), "Confiance au départ (son espèce, son caractère)", true))
	var given: Dictionary = card.confiance
	for cause: String in CAUSES:
		var count := ""
		if cause in ["caresses", "jeux", "coups"]:
			count = "×%d" % int(card.get(cause, 0)) if int(card.get(cause, 0)) > 0 else ""
		if cause == "repas":
			# Chaque chose donnée : son image et combien de fois.
			for item: String in card.repas:
				reasons.add_child(_chip(ItemIcons.texture(item) if item != "?" else null, "?" if item == "?" else "", "×%d" % int(card.repas[item]), INF, "%s donné(e) %d fois" % [Inventory.item_name({"objet": item}) if item != "?" else "Repas", int(card.repas[item])]))
			if given.has("repas"):
				reasons.add_child(_chip(image_of(CAUSES.repas[0]), "", "", float(given.repas), CAUSES.repas[1]))
			continue
		if not given.has(cause) and count.is_empty():
			continue
		reasons.add_child(_chip(image_of(CAUSES[cause][0]), CAUSE_WORDS.get(cause, ""), count, float(given.get(cause, 0.0)) if given.has(cause) else INF, CAUSES[cause][1]))
	if absf(float(card.trust_other)) >= 0.01:
		reasons.add_child(_chip(null, "autre", "", float(card.trust_other), "D'avant cette version, ou d'autres petites choses"))
	# Ce qu'il aime.
	var likes: Array = card.likes
	var loves := HBoxContainer.new()
	loves.add_theme_constant_override("separation", roundi(6 * text_scale))
	loves.add_child(_label("Aime", 14, Color(0.6, 0.85, 0.82)))
	if likes.is_empty():
		loves.add_child(_label("—", 14))
	for item: Variant in likes:
		loves.add_child(_picture(ItemIcons.texture(str(item)), 30, Inventory.item_name({"objet": str(item)})))
	column.add_child(loves)
	# Où il vit, et par où.
	var home: Dictionary = card.home
	var at: Vector3 = home.at
	var offset := Vector2(at.x - animals.observer.x, at.z - animals.observer.z)
	var where := str(HOME_NAMES.get(str(home.kind), str(home.kind)))
	if float(home.progress) < 1.0:
		where += " (en travaux : %d %%)" % roundi(float(home.progress) * 100.0)
	var distance := offset.length()
	where += " · ici" if distance < 3.0 else " · %d m %s" % [roundi(distance), animals.direction_name(offset)]
	var lives := HBoxContainer.new()
	lives.add_theme_constant_override("separation", roundi(6 * text_scale))
	lives.add_child(_label("Vit", 14, Color(0.6, 0.85, 0.82)))
	lives.add_child(_label(where, 14))
	column.add_child(lives)
	column.add_child(_label("Actif %s · O + A : fermer" % ("la nuit" if str(card.active) == "nuit" else ("jour et nuit" if str(card.active) == "toujours" else "le jour")), 11, Color(0.7, 0.7, 0.8)))

# Une petite case : une image (ou un mot), combien de fois, et ce que cela a changé à la confiance (INF : rien à dire).
func _chip(texture: Texture2D, word: String, count: String, change: float, tip: String, plain := false) -> Control:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", roundi(3 * text_scale))
	chip.tooltip_text = tip
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if texture != null:
		chip.add_child(_picture(texture, 26, tip))
	elif not word.is_empty():
		chip.add_child(_label(word, 12, Color(0.8, 0.8, 0.9)))
	if not count.is_empty():
		chip.add_child(_label(count, 13))
	if is_finite(change):
		var text := "%d" % roundi(change * 100.0) if plain else points(change)
		chip.add_child(_label(text, 13, Color(0.85, 0.85, 0.9) if plain else (Color(0.55, 0.95, 0.55) if change >= 0.0 else Color(1.0, 0.5, 0.45))))
	return chip
