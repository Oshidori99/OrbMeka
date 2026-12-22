extends CanvasLayer
# 0.0.7.2 : affichage de l'inventaire (inventory.gd).
# En jeu : la barre d'objets en bas au centre (case en main encadrée).
# Écran d'inventaire (O + I, modifiable ; Échap ou O + I pour fermer) : un panneau un peu transparent au centre,
# le monde reste visible autour.
# - Créatif : onglets en images en haut (0.0.7.4 : cinq petits tas pour Matériaux naturels, la pioche pour Outils),
#   la grille de 5 × 10 et, plus bas (0.0.9.14), les mêmes mains, poches et sacs qu'en Survie.
# - Survie (0.0.7.4) : une ligne pour les mains (image de main, les deux cases, « 100,0 g / 1,000 kg » à droite) et,
#   dessous, une ligne pour les poches (image de poche, les quatre cases, leur poids à droite).
# Sous chaque case : le nom de l'objet, puis, juste dessous, son poids (Survie ; rien sous une case vide).
# Clic gauche : prendre ou poser (s'empile sur un objet identique, sinon échange) ; clic droit : vider la case (Créatif) ;
# clic droit sur un objet d'une catégorie : dans la première case libre.
# Icônes : item_icons.gd (petits tas où l'on voit la texture), faites une seule fois.
const Inventory = preload("res://scripts/items/inventory.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const Controls = preload("res://scripts/menus/controls.gd")
# 0.0.8.7 (demandes de l'utilisateur) : cases plus grandes (barre 46 → 52, inventaire 48 → 58), un peu plus espacées
# (#244), noms un peu plus petits.
const HUD_SLOT := 52.0
const PANEL_SLOT := 58.0
const GAP := 10
# 0.0.8.88 (#298) : entre deux lignes de la grille du Créatif (sous le nom d'une ligne) : 19 px de vide en tout (avant 51).
const GRID_ROW_GAP := 4
# 0.0.9.14 (#356) : taille des cases de la grille du Créatif (par rapport aux autres).
const GRID_SCALE := 0.85
# 0.0.8.8 : fond des cases (gris moyen un peu bleuté : objets sombres et clairs bien visibles).
const SLOT_BACK := Color(0.4, 0.44, 0.52, 0.92)

# Une case dessinée (barre, grille, catégorie ou objet tenu par la souris) ; sous la case : nom puis poids.
class Slot extends Control:
	signal clicked(button: int)
	# 0.0.8.37 : double clic (rassembler les objets pareils).
	signal double_clicked
	# 0.0.8.37 : case du catalogue (Créatif) : pas de nombre affiché (« 99 » seulement une fois pris).
	var in_catalog := false
	var item := {}
	var locked := false
	var chosen := false
	# 0.0.8.62 : case choisie pour ce qu'on récupère.
	const TARGET_COLOR := Color(0.25, 0.9, 1.0)
	# 0.0.8.65 : barre de l'écorce qui reste sur un bois.
	const BARK_BAR_COLOR := Color(0.55, 0.36, 0.2)
	var target := false:
		set(value):
			if value != target:
				target = value
				queue_redraw()
	var plain := false
	var side := 46.0
	# 0.0.7.10 : largeur (une case double pour un objet porté à deux mains : les deux mains réunies).
	var width := 46.0
	var title := ""
	var note := ""
	var font_px := 11
	var with_text := false
	# 0.0.8.3 (demande de l'utilisateur) : barre en jeu : plus de nom sous la case (seulement le poids) ; le nom
	# s'affiche au milieu, au-dessus de la barre, quand on prend l'objet en main (world.gd, held_name).
	var show_title := true
	# 0.0.7.7 : silhouette grise d'une case vide (équipement à venir).
	var picture: Texture2D
	# 0.0.7.29 : bouton « + » en haut à droite (sous-possibilités) ; case d'une sous-possibilité (fond vert sombre).
	signal more_clicked
	var more := false
	var variant := false
	# 0.0.7.30 : sous-possibilités ouvertes : le « + » devient un « − » blanc gras sur fond rouge (pour refermer).
	var opened := false
	# 0.0.7.31 : case choisie en glissant (cadre jaune) et ce qu'elle recevra (« +3 »).
	var drag_mark := ""
	var dragged := false

	func more_rect() -> Rect2:
		# 0.0.8.7 (demande de l'utilisateur) : « + » plus petit (avant 30 % de la case), pour mieux voir l'objet.
		var badge := maxf(roundf(side * 0.22), 11.0)
		return Rect2(Vector2(width - badge - 2.0, 2.0), Vector2(badge, badge))

	func _init(box_side: float, text_lines: bool = false, text_px: int = 11) -> void:
		side = box_side
		width = box_side
		font_px = text_px
		with_text = text_lines
		# 0.0.8.7 (#244) : le nom peut aller sur deux lignes (puis le poids).
		custom_minimum_size = Vector2(side, side + (3.0 * (font_px + 3.0) + 2.0 if with_text else 0.0))
		size = custom_minimum_size

	# 0.0.8.88 (#298, demande de l'utilisateur : les 5 lignes de l'inventaire du Créatif bien trop espacées) : le nom
	# sur une seule ligne (raccourci, tout au survol) et pas de poids : l'écart entre les lignes divisé par 2,7.
	var one_line := false
	func set_one_line() -> void:
		one_line = true
		custom_minimum_size.y = side + font_px + 5.0
		size.y = custom_minimum_size.y
		queue_redraw()

	func set_width(new_width: float) -> void:
		width = new_width
		custom_minimum_size.x = width
		size.x = width
		queue_redraw()

	func show_item(value: Dictionary, is_locked: bool = false, is_chosen: bool = false, weight_note: String = "") -> void:
		item = value
		locked = is_locked
		chosen = is_chosen
		note = weight_note
		title = Inventory.item_name(value) if with_text and show_title else ""
		# 0.0.7.18 : bois : sous la case, l'arbre seulement (le nom complet coupé ne se lisait pas) ; tout au survol.
		if with_text and show_title and value.get("objet", "") in ["tronc", "branche", "rameau"] and value.has("essence"):
			title = Inventory.ESSENCE_NAMES[clampi(int(value.essence), 0, 3)].capitalize()
		var name := Inventory.item_name(value)
		if not value.is_empty() and not Inventory.unlimited(value):
			name += " × %d (%s)" % [Inventory.count(value), Inventory.format_weight(Inventory.stack_weight(value))]
		# 0.0.7.26 (#212) : bâton : ses qualités et sa note de manche au survol.
		var wood := Inventory.wood_details(value)
		if not wood.is_empty():
			name += "\n" + wood.left(1).to_upper() + wood.substr(1)
		tooltip_text = name
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if more and not item.is_empty() and event.button_index == MOUSE_BUTTON_LEFT and more_rect().grow(2.0).has_point(event.position):
				more_clicked.emit()
				accept_event()
				return
			if event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
				double_clicked.emit()
				accept_event()
				return
			clicked.emit(event.button_index)
			accept_event()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, Vector2(width, side))
		var square := Rect2(Vector2((width - side) * 0.5, 0.0), Vector2(side, side))
		if not plain:
			# 0.0.8.8 (demande de l'utilisateur : les objets sombres ne se voyaient pas) : fond gris moyen un peu bleuté.
			draw_rect(rect, Color(0.32, 0.32, 0.34, 0.5) if locked else (Color(0.1, 0.22, 0.13, 0.92) if variant else SLOT_BACK))
		if not item.is_empty():
			var icon: Texture2D = ItemIcons.for_value(item)
			if icon != null:
				draw_texture_rect(icon, square.grow(-side * 0.08), false)
			# 0.0.8.10 (demande de l'utilisateur) : usure d'un outil : une barre en haut de la case, verte quand il est neuf
			# (pleine), puis jaune, orange, rouge ; il casse à la fin.
			# 0.0.8.24 : pas d'usure en Créatif (ni barre).
			if Inventory.is_stone_tool(item) and Inventory.current_mode != Inventory.CREATIVE:
				var units := Inventory.units(item)
				var shown: Dictionary = units[-1] if not units.is_empty() else item
				var share := clampf(float(Inventory.tool_left(shown)) / maxf(Inventory.tool_durability(shown), 1.0), 0.0, 1.0)
				var bar := Rect2(Vector2(3.0, 3.0), Vector2(width - 6.0 - (more_rect().size.x + 3.0 if more else 0.0), maxf(3.0, side * 0.07)))
				draw_rect(bar, Color(0, 0, 0, 0.55))
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), wear_color(share))
			# 0.0.8.79 (#283) : navette et éclats tranchants, même barre (seulement une fois entamés).
			elif Inventory.wears_out(item) and Inventory.current_mode != Inventory.CREATIVE and item.has("pile") and item.pile.any(func(unit): return unit.has("usure")):
				# Le plus usé de la pile.
				var share := 1.0
				for unit: Dictionary in Inventory.units(item):
					share = minf(share, clampf(float(Inventory.helper_left(unit)) / maxf(Inventory.helper_uses(item), 1.0), 0.0, 1.0))
				var bar := Rect2(Vector2(3.0, 3.0), Vector2(width - 6.0 - (more_rect().size.x + 3.0 if more else 0.0), maxf(3.0, side * 0.07)))
				draw_rect(bar, Color(0, 0, 0, 0.55))
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), wear_color(share))
			# 0.0.8.48 (#262) : usure d'un sac porté, même barre.
			elif Inventory.is_bag(item) and item.has("solidite") and Inventory.current_mode != Inventory.CREATIVE:
				var share := clampf(Inventory.bag_solidity(item) / 100.0, 0.0, 1.0)
				var bar := Rect2(Vector2(3.0, 3.0), Vector2(width - 6.0, maxf(3.0, side * 0.07)))
				draw_rect(bar, Color(0, 0, 0, 0.55))
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), wear_color(share))
			# 0.0.8.65 (demande de l'utilisateur) : bois qu'on a commencé à écorcer : une barre brune, l'écorce qui reste
			# (vide : tout écorcé).
			elif Inventory.is_wood(item) and item.has("pile") and not item.pile.is_empty():
				var shown_wood := Inventory.flat(item.objet, item.pile[-1])
				var bark_share := Inventory.bark_left_share(shown_wood)
				if bark_share >= 0.0 and Inventory.bark_removed(shown_wood) > 0:
					var bar := Rect2(Vector2(3.0, 3.0), Vector2(width - 6.0 - (more_rect().size.x + 3.0 if more else 0.0), maxf(3.0, side * 0.07)))
					draw_rect(bar, Color(0, 0, 0, 0.55))
					draw_rect(Rect2(bar.position, Vector2(bar.size.x * bark_share, bar.size.y)), BARK_BAR_COLOR)
			# 0.0.8.24 : objet du catalogue (Créatif) : 99.
			var amount := Inventory.shown_count(item)
			if amount > 1 and not in_catalog:
				var font := ThemeDB.fallback_font
				var text := str(amount)
				var px := maxi(11, roundi(side * 0.28))
				var at := Vector2(width - 4.0 - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, side - 5.0)
				draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0, 0, 0, 0.85))
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		if item.is_empty() and picture != null:
			draw_texture_rect(picture, square.grow(-side * 0.12), false, Color(1, 1, 1, 0.45))
		if locked:
			draw_rect(rect, Color(0.55, 0.55, 0.57, 0.4))
		if not plain:
			if chosen:
				draw_rect(rect.grow(-1.5), Color(1.0, 0.9, 0.5), false, 3.0)
			else:
				draw_rect(rect.grow(-0.5), Color(1, 1, 1, 0.2), false, 1.0)
			# 0.0.8.62 : la case où vont les objets récupérés (S + E) : cadre turquoise, à l'intérieur du jaune de la case en main.
			if target:
				draw_rect(rect.grow(-5.0), TARGET_COLOR, false, 2.5)
		# 0.0.7.29 : « + » blanc un peu gras sur fond vert, en haut à droite ; 0.0.7.30 : ouvert, « − » blanc gras sur rouge.
		if more and not item.is_empty():
			var badge := more_rect()
			draw_rect(badge, Color("#d23c3c") if opened else Color("#2f9e4f"))
			draw_rect(badge, Color(1, 1, 1, 0.35), false, 1.0)
			var center := badge.get_center()
			var arm := badge.size.x * 0.3
			var thick := maxf(2.5, badge.size.x * 0.17)
			draw_line(center - Vector2(arm, 0.0), center + Vector2(arm, 0.0), Color.WHITE, thick + (1.0 if opened else 0.0))
			if not opened:
				draw_line(center - Vector2(0.0, arm), center + Vector2(0.0, arm), Color.WHITE, thick)
		if dragged:
			draw_rect(rect.grow(-1.5), Color(1.0, 0.85, 0.3), false, 3.0)
			if not drag_mark.is_empty():
				var mark_font := ThemeDB.fallback_font
				var mark_px := maxi(11, roundi(side * 0.26))
				var mark_at := Vector2(4.0, mark_px + 2.0)
				draw_string_outline(mark_font, mark_at, drag_mark, HORIZONTAL_ALIGNMENT_LEFT, -1, mark_px, 3, Color(0, 0, 0, 0.9))
				draw_string(mark_font, mark_at, drag_mark, HORIZONTAL_ALIGNMENT_LEFT, -1, mark_px, Color(1.0, 0.88, 0.4))
		if with_text and one_line:
			_text_line(title, side + font_px + 2.0, Color(0.97, 0.97, 0.93))
		elif with_text:
			var title_lines := _wrap(title)
			for line in range(title_lines.size()):
				_text_line(title_lines[line], side + font_px + 2.0 + line * (font_px + 3.0), Color(0.97, 0.97, 0.93))
			_text_line(note, side + font_px + 2.0 + _wrap(title).size() * (font_px + 3.0) if show_title and not title.is_empty() else side + font_px + 2.0, Color(0.85, 0.88, 0.8))


	# Vert (neuf) → jaune (à moitié) → orange → rouge (presque cassé).
	static func wear_color(share: float) -> Color:
		var green := Color(0.3, 0.85, 0.35)
		var yellow := Color(0.95, 0.85, 0.25)
		var orange := Color(0.98, 0.55, 0.15)
		var red := Color(0.9, 0.18, 0.15)
		if share > 0.5:
			return yellow.lerp(green, (share - 0.5) / 0.5)
		if share > 0.25:
			return orange.lerp(yellow, (share - 0.25) / 0.25)
		return red.lerp(orange, share / 0.25)
	# 0.0.8.7 (#244, demande de l'utilisateur : noms coupés) : le nom sur deux lignes au plus, coupé entre les mots ; la
	# seconde ligne raccourcie (…) seulement s'il le faut encore.
	func _wrap(text: String) -> Array:
		if text.is_empty():
			return []
		var font := ThemeDB.fallback_font
		var room := width + 10.0
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x <= room:
			return [text]
		var words := text.split(" ")
		var first := ""
		var index := 0
		while index < words.size():
			var next := words[index] if first.is_empty() else first + " " + words[index]
			if not first.is_empty() and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > room:
				break
			first = next
			index += 1
		var rest := " ".join(words.slice(index))
		return [first] if rest.is_empty() else [first, rest]

	# Texte centré sous la case, raccourci (…) s'il dépasse un peu la largeur de la case.
	func _text_line(text: String, baseline: float, color: Color) -> void:
		if text.is_empty():
			return
		var font := ThemeDB.fallback_font
		# Sur une ligne (grille du Créatif) : pas plus large que la case (la 1re colonne n'est pas coupée à gauche).
		var room := width if one_line else width + 10.0
		var shown := text
		while shown.length() > 2 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > room:
			shown = shown.left(shown.length() - 2) + "…"
		var text_width := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
		var at := Vector2((width - text_width) * 0.5, baseline)
		draw_string_outline(font, at, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, 3, Color(0, 0, 0, 0.8))
		draw_string(font, at, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, color)

# 0.0.7.29 (demande de l'utilisateur) : zone « Jeter » avec une croix, sous la barre à droite : cliquer dessus avec l'objet
# tenu le jette (Créatif : il disparaît ; Survie : il tombe au sol devant soi). Lâcher l'objet hors de la fenêtre aussi.
# 0.0.8.82 (demande de l'utilisateur) : pendant le choix de la case des objets récupérés (S + E puis la molette), une case
# de plus tout à gauche de la barre, avec une croix : « automatique » (oublier le choix : une place libre, n'importe où).
# Entourée en turquoise quand c'est le choix.
class AutoCell extends Control:
	var side := 52.0
	var active := false:
		set(value):
			active = value
			queue_redraw()

	func _init(size_px: float, font_px: int) -> void:
		side = size_px
		custom_minimum_size = Vector2(side, side + font_px + 5.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		tooltip_text = "Automatique : les objets récupérés vont dans une place libre"

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, Vector2(side, side))
		draw_rect(rect, Color(SLOT_BACK, 0.6))
		draw_rect(rect.grow(-0.5), Color(1, 1, 1, 0.2), false, 1.0)
		var arm := side * 0.22
		var center := rect.get_center()
		var color := Color(1, 1, 1, 0.9)
		draw_line(center - Vector2(arm, arm), center + Vector2(arm, arm), color, maxf(3.0, side * 0.07))
		draw_line(center + Vector2(-arm, arm), center + Vector2(arm, -arm), color, maxf(3.0, side * 0.07))
		if active:
			draw_rect(rect.grow(-5.0), Slot.TARGET_COLOR, false, 2.5)

class ThrowZone extends Control:
	signal clicked
	var font_px := 13
	# 0.0.8.37 : « Supprimer » (Créatif) : même zone, autre mot et autres couleurs.
	var word := "Jeter"

	func _init(height: float, px: int, text: String = "Jeter") -> void:
		word = text
		font_px = px
		custom_minimum_size = Vector2(roundf(height * 2.6), roundf(height * 0.78))
		tooltip_text = "Jeter l'objet tenu (ou le lâcher hors de la fenêtre)" if word == "Jeter" else "Supprimer l'objet tenu (Créatif : il disparaît)"
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		# 0.0.8.39 (demande de l'utilisateur) : « Jeter » en bleu, avec une image simple (un objet qui tombe vers le sol,
		# dessinée ici : rien d'extérieur) ; « Supprimer » garde le rouge et la croix.
		var throw := word == "Jeter"
		box.bg_color = Color(0.09, 0.2, 0.36, 0.88) if throw else Color(0.32, 0.1, 0.09, 0.85)
		box.border_color = Color(0.45, 0.7, 1.0, 0.85) if throw else Color(0.95, 0.45, 0.4, 0.8)
		box.set_border_width_all(1)
		box.set_corner_radius_all(8)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var mark := size.y * 0.5
		var center := Vector2(size.y * 0.55, size.y * 0.5)
		var arm := mark * 0.42
		if throw:
			var sky := Color("#9fd0ff")
			# Un petit caillou rond, une flèche vers le bas, la ligne du sol.
			draw_circle(center + Vector2(0.0, -arm * 0.95), arm * 0.38, sky)
			draw_line(center + Vector2(0.0, -arm * 0.35), center + Vector2(0.0, arm * 0.55), sky, 2.5)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-arm * 0.45, arm * 0.3), center + Vector2(arm * 0.45, arm * 0.3), center + Vector2(0.0, arm * 0.8)]), sky)
			draw_line(center + Vector2(-arm * 1.05, arm * 1.05), center + Vector2(arm * 1.05, arm * 1.05), sky, 2.0)
		else:
			var color := Color("#ff8a7a")
			draw_line(center + Vector2(-arm, -arm), center + Vector2(arm, arm), color, 3.0)
			draw_line(center + Vector2(-arm, arm), center + Vector2(arm, -arm), color, 3.0)
		var font := ThemeDB.fallback_font
		var at := Vector2(size.y * 1.05, (size.y + font_px * 0.72) * 0.5)
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color.WHITE)

var inventory: RefCounted
var text_scale := 1.0
var hud_bar: HBoxContainer
var hud_slots: Array = []
var hud_gap: Control
var hud_auto: AutoCell
# 0.0.8.21 (#207) : espace entre les poches et les cases du sac (7 à 10) ; lignes du sac (en jeu et dans l'inventaire),
# cases du deuxième sac (zone « sac »).
var hud_bag_gap: Control
var hud_rows := {}
var survival_rows := {}
# 0.0.8.64 : image de chaque ligne de l'inventaire de Survie (« Poches », « Sac 2 » : échangées par S + H).
var row_pictures := {}
const BAR_CONTAINER_COLOR := Color(1.0, 0.55, 0.15)
var sac_slots := {}
var bag_weights := {}
var weights_label: VBoxContainer
# 0.0.7.19 : barres et textes des mains et des poches : en jeu {"mains": [barre, texte], …}.
var hud_carried := {}
var screen: Control
var panel: PanelContainer
var mode_label: Label
var creative_box: VBoxContainer
var grid_box: GridContainer
var survival_throw: Control
var weight_boxes := {}
var survival_box: VBoxContainer
var hands_weight: Label
var pockets_weight: Label
var tab_buttons: Array = []
var catalog: GridContainer
var catalog_slots: Array = []
var grid_slots: Array = []
var bar_slots: Array = []
var panel_gap: Control
var message: Label
var cursor: Slot
var cursor_item := {}
var cursor_from: Array = []
var category := 0
# 0.0.7.5 : onglet Inventaire (après les catégories) ; objets des onglets sur 2 lignes au plus.
# 0.0.7.18 : après les onglets d'objets (Bois compris), toujours le dernier.
# 0.0.8.15 (demande de l'utilisateur : l'onglet Plantes montrait la grille) : la grille vient après tous les onglets
# d'objets (avant : 5 écrit à la main, devenu faux quand l'onglet Plantes est arrivé en 0.0.8.4).
# 0.0.9.3 (#324) : onglet Animaux (après les onglets d'objets, avant Inventaire) : les portraits des animaux ; un clic sur
# l'un d'eux le choisit (animal_chosen), puis clic droit sur le sol pour le poser (world.gd). 0.0.9.19 (#360) : comme un objet
# du catalogue (_on_animal_portrait) ; animal_chosen n'est plus envoyé par les portraits.
static var ANIMALS_TAB: int = Inventory.CATEGORIES.size()
const CATALOG_ROWS := 2
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
const AnimalDetector = preload("res://scripts/animals/animal_detector.gd")
signal animal_chosen(species: String)
var animal_row: HBoxContainer
var animal_buttons: Dictionary = {}
var compass_slot: Slot

# Une case du haut (ce qui existe : catalogue, boussoles), pas une case de ce qu'on a.
func _is_top(slot: Slot) -> bool:
	return slot in catalog_slots or slot == compass_slot

static func animal_portrait(species: String) -> Texture2D:
	var path := str(AnimalSpecies.SPECIES.get(species, {}).get("portrait", ""))
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null

# 0.0.8.14 : images de la main (barre du bas à droite, Survie), à la couleur de peau du personnage.
var hand_pictures: Array[TextureRect] = []

func setup(owner_inventory: RefCounted, scale: float) -> void:
	inventory = owner_inventory
	text_scale = scale
	name = "Inventory"
	_build_hud()
	_build_screen()
	inventory.changed.connect(refresh)
	refresh()

# 0.0.8.82 : la case « automatique » (croix) à gauche de la barre, seulement pendant le choix S + E.
func show_destination_choice(on: bool) -> void:
	if hud_auto != null:
		hud_auto.visible = on
		hud_auto.active = inventory.destination().is_empty()

func is_open() -> bool:
	return is_instance_valid(screen) and screen.visible

func _text_px() -> int:
	return roundi(10 * text_scale)

func _build_hud() -> void:
	hud_bar = HBoxContainer.new()
	hud_bar.name = "HotBar"
	hud_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_bar.add_theme_constant_override("separation", GAP + 4)
	hud_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	hud_bar.anchor_left = 0.5
	hud_bar.anchor_right = 0.5
	hud_bar.anchor_top = 1.0
	hud_bar.anchor_bottom = 1.0
	hud_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud_bar.offset_bottom = -6
	add_child(hud_bar)
	hud_auto = AutoCell.new(roundf(HUD_SLOT * text_scale), _text_px())
	hud_auto.name = "AutoCell"
	hud_auto.visible = false
	hud_bar.add_child(hud_auto)
	for index in range(Inventory.BAR_SIZE):
		var slot := Slot.new(roundf(HUD_SLOT * text_scale), true, _text_px())
		slot.show_title = false
		# Barre : le poids seulement (une ligne sous la case).
		slot.custom_minimum_size.y = slot.side + slot.font_px + 5.0
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_bar.add_child(slot)
		hud_slots.append(slot)
		if index == Inventory.HANDS[-1]:
			# Survie : un peu d'espace entre les mains et les poches.
			hud_gap = Control.new()
			hud_gap.custom_minimum_size = Vector2(14, 0)
			hud_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud_bar.add_child(hud_gap)
		if index == Inventory.POCKETS[-1]:
			hud_bag_gap = Control.new()
			hud_bag_gap.name = "BagGap"
			hud_bag_gap.custom_minimum_size = Vector2(14, 0)
			hud_bag_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud_bar.add_child(hud_bag_gap)
	# Poids portés, en bas à droite (Survie). 0.0.7.19 (demande de l'utilisateur) : pour les mains et les poches, une petite
	# image (au lieu des mots), une barre (la limite la plus proche : poids ou volume) et le texte un peu plus petit.
	weights_label = VBoxContainer.new()
	weights_label.name = "CarriedWeight"
	weights_label.add_theme_constant_override("separation", 4)
	weights_label.anchor_left = 1.0
	weights_label.anchor_right = 1.0
	weights_label.anchor_top = 1.0
	weights_label.anchor_bottom = 1.0
	weights_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	weights_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	weights_label.offset_right = -18
	weights_label.offset_bottom = -12
	weights_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(weights_label)
	for what in ["mains", "poches", "sac"]:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		weights_label.add_child(row)
		hud_rows[what] = row
		var icon := TextureRect.new()
		icon.texture = ItemIcons.hand() if what == "mains" else (ItemIcons.pocket() if what == "poches" else ItemIcons.texture(Inventory.BAG_ID))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if what == "mains":
			hand_pictures.append(icon)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * roundf(24 * text_scale)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var bar := FillBar.new(roundf(70 * text_scale), roundf(17 * text_scale), "kg")
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var text := _label("", 15)
		text.add_theme_color_override("font_shadow_color", Color.BLACK)
		text.add_theme_constant_override("shadow_outline_size", 4)
		row.add_child(text)
		hud_carried[what] = [bar, text]

# Hauteur occupée par la barre en bas (pour placer les messages au-dessus).
func hud_height() -> float:
	return roundf(HUD_SLOT * text_scale) + 2.0 * (_text_px() + 3.0) + 12.0

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", roundi(font_size * text_scale))
	label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.93))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _row(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	return grid

func _tab_style(alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, alpha)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(5)
	return style

func _picture(texture: Texture2D, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	# 0.0.8.14 : images réduites proprement (mipmaps : main et poche faites dans Blender, 192 points).
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(side, side)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

func _build_screen() -> void:
	# Plein écran mais transparent : il arrête les clics (le monde ne reprend pas la souris), on voit le monde autour.
	screen = Control.new()
	screen.name = "InventoryScreen"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.visible = false
	screen.gui_input.connect(_on_background)
	add_child(screen)
	panel = PanelContainer.new()
	panel.name = "InventoryPanel"
	var style := StyleBoxFlat.new()
	# 0.0.8.9 (demande de l'utilisateur) : bleu-violet, un peu futuriste (avant presque noir), comme les menus du jeu.
	style.bg_color = Color(0.13, 0.1, 0.25, 0.84)
	style.border_color = Color(0.62, 0.55, 1.0, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	screen.add_child(panel)
	var side := roundf(PANEL_SLOT * minf(text_scale, 1.2))
	var column := VBoxContainer.new()
	# 0.0.8.42 (demande de l'utilisateur) : lignes un peu plus serrées en hauteur (avant GAP + 2).
	column.add_theme_constant_override("separation", GAP - 3)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := _label("Inventaire", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	mode_label = _label("", 16)
	mode_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8, 0.85))
	header.add_child(mode_label)
	# Créatif : onglets en images (le nom en bulle d'aide), puis les objets de l'onglet choisi.
	creative_box = VBoxContainer.new()
	creative_box.add_theme_constant_override("separation", GAP)
	column.add_child(creative_box)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", GAP)
	creative_box.add_child(tabs)
	var group := ButtonGroup.new()
	var tab_px := roundi(side * 0.72)
	# 0.0.7.5 : onglets Matériaux naturels, Cailloux, Fruits, Outils, puis, tout à droite, Inventaire (la grille).
	# 0.0.9.3 : puis Animaux (le portrait de l'écureuil), avant Inventaire.
	# 0.0.9.14 (#356) : plus d'onglet Inventaire : la grille est toujours là, au-dessus des mains et des poches.
	for index in range(ANIMALS_TAB + 1):
		var tab := Button.new()
		if index == ANIMALS_TAB:
			# Le portrait (256 points) réduit à la taille des autres onglets par le bouton lui-même.
			tab.icon = animal_portrait(AnimalSpecies.names()[0])
			tab.expand_icon = true
			tab.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			tab.custom_minimum_size = Vector2.ONE * (tab_px + 10)
			tab.tooltip_text = "Animaux"
		else:
			var id: String = Inventory.CATEGORIES[index].id if index < Inventory.CATEGORIES.size() else "inventory"
			tab.icon = ItemIcons.tab(id, tab_px)
			tab.tooltip_text = Inventory.CATEGORIES[index].nom if index < Inventory.CATEGORIES.size() else "Inventaire"
		tab.toggle_mode = true
		tab.button_group = group
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_stylebox_override("normal", _tab_style(0.08))
		tab.add_theme_stylebox_override("hover", _tab_style(0.16))
		tab.add_theme_stylebox_override("pressed", _tab_style(0.3))
		tab.add_theme_stylebox_override("hover_pressed", _tab_style(0.34))
		tab.pressed.connect(show_category.bind(index))
		tabs.add_child(tab)
		tab_buttons.append(tab)
	# 0.0.7.29 : objets de l'onglet et grille dans une zone qui défile (barre bien visible), les sous-possibilités pouvant
	# ajouter beaucoup de lignes.
	creative_scroll = ScrollContainer.new()
	creative_scroll.name = "CreativeScroll"
	creative_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scroll(creative_scroll)
	creative_box.add_child(creative_scroll)
	scroll_body = VBoxContainer.new()
	scroll_body.add_theme_constant_override("separation", GAP + 2)
	creative_scroll.add_child(scroll_body)
	# Objets de l'onglet choisi, sur plusieurs lignes s'il y en a beaucoup.
	catalog = _row(Inventory.COLUMNS)
	scroll_body.add_child(catalog)
	for index in range(Inventory.COLUMNS * CATALOG_ROWS):
		# 0.0.7.9 : le nom sous chaque objet (demande de l'utilisateur).
		var slot := Slot.new(side, true, _text_px())
		slot.clicked.connect(_on_catalog.bind(index))
		slot.in_catalog = true
		slot.more_clicked.connect(_toggle_more.bind(slot))
		catalog.add_child(slot)
		catalog_slots.append(slot)
	# 0.0.9.3 : les portraits des animaux (onglet Animaux) : l'image, le nom au survol.
	animal_row = HBoxContainer.new()
	animal_row.name = "Animaux"
	animal_row.add_theme_constant_override("separation", GAP + 4)
	scroll_body.add_child(animal_row)
	for species: String in AnimalSpecies.names():
		var button := TextureButton.new()
		button.name = species
		button.texture_normal = animal_portrait(species)
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.custom_minimum_size = Vector2.ONE * roundi(side * 1.5)
		button.tooltip_text = str(AnimalSpecies.SPECIES[species].name)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_entered.connect(func(): button.modulate = Color(1.15, 1.15, 1.15))
		button.mouse_exited.connect(func(): button.modulate = Color.WHITE)
		# 0.0.9.19 (#360, demande de l'utilisateur) : comme un objet du catalogue : clic gauche, l'animal à la souris (chaque
		# clic en ajoute un : 1, 2, 3…) ; clic droit, un de plus dans l'inventaire ; l'inventaire reste ouvert.
		button.pressed.connect(_on_animal_portrait.bind(MOUSE_BUTTON_LEFT, species))
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_on_animal_portrait(MOUSE_BUTTON_RIGHT, species))
		animal_row.add_child(button)
		animal_buttons[species] = button
	# 0.0.9.29 (#377, choix de l'utilisateur) : le détecteur d'animaux, au bout des œufs. 0.0.9.40 (#391) : la boussole des
	# animaux : une seule case, comme celles du catalogue ; dans son « + », une boussole par espèce.
	compass_slot = Slot.new(roundf(side * 1.5))
	compass_slot.name = AnimalDetector.ID
	compass_slot.plain = true
	compass_slot.in_catalog = true
	compass_slot.show_item(Inventory.catalog_item(AnimalDetector.ID))
	compass_slot.mouse_entered.connect(func(): compass_slot.modulate = Color(1.15, 1.15, 1.15))
	compass_slot.mouse_exited.connect(func(): compass_slot.modulate = Color.WHITE)
	compass_slot.clicked.connect(func(button: int) -> void: _take_new(button, Inventory.catalog_item(AnimalDetector.ID)))
	compass_slot.more_clicked.connect(_toggle_more.bind(compass_slot))
	animal_row.add_child(compass_slot)
	animal_buttons[AnimalDetector.ID] = compass_slot
	animal_row.visible = false
	var separator := HSeparator.new()
	separator.add_theme_constant_override("separation", 6)
	creative_box.add_child(separator)
	# Grille de 5 lignes × 10 colonnes (Créatif). 0.0.9.14 (#356, choix de l'utilisateur) : toujours visible, juste
	# au-dessus des mains et des poches (avant : dans l'onglet Inventaire, la barre de 10 cases dessous).
	grid_box = _row(Inventory.COLUMNS)
	grid_box.name = "GrilleCreatif"
	grid_box.add_theme_constant_override("v_separation", GRID_ROW_GAP)
	column.add_child(grid_box)
	for index in range(Inventory.GRID_SIZE):
		# 0.0.7.9 : le nom sous chaque objet (demande de l'utilisateur). 0.0.9.14 (#356) : la grille toujours là, avec les
		# mains et les poches dessous : cases un peu plus petites, le nom au survol (le nombre reste sur l'image).
		var slot := Slot.new(roundf(side * GRID_SCALE))
		slot.clicked.connect(_on_slot_click.bind("grid", index))
		slot.double_clicked.connect(_on_double.bind("grid", index))
		slot.more_clicked.connect(_toggle_more.bind(slot))
		grid_box.add_child(slot)
		grid_slots.append(slot)
	panel_gap = Control.new()
	panel_gap.custom_minimum_size = Vector2(0, 10)
	column.add_child(panel_gap)
	bar_slots.resize(Inventory.BAR_SIZE)
	# 0.0.8.37 (demande de l'utilisateur) : sous « Jeter » (au sol), « Supprimer » (il disparaît) : Créatif seulement.
	# 0.0.9.14 : placés sous les lignes des mains, poches et sacs (ajoutés plus bas).
	var throw_column := HBoxContainer.new()
	throw_column.add_theme_constant_override("separation", 24)
	creative_throw = throw_column
	_throw_row(throw_column)
	var delete_row := _throw_row(throw_column, "Supprimer")
	delete_row.name = "DeleteRow"
	# 0.0.8.41 (#210) : le sac en filet posé au sol qu'on a ouvert (O + V) : ses 4 cases, en haut (Survie et Créatif).
	ground_bag_row = HBoxContainer.new()
	ground_bag_row.name = "SacAuSol"
	ground_bag_row.add_theme_constant_override("separation", GAP)
	column.add_child(ground_bag_row)
	var bag_picture := _picture(ItemIcons.texture(Inventory.BAG_ID), side)
	bag_picture.tooltip_text = "Sac au sol"
	ground_bag_row.add_child(bag_picture)
	for index in range(Inventory.BAG_SLOTS):
		var slot := Slot.new(side, true, _text_px())
		slot.clicked.connect(_on_slot_click.bind("sol", index))
		slot.double_clicked.connect(_on_double.bind("sol", index))
		slot.more_clicked.connect(_toggle_more.bind(slot))
		ground_bag_row.add_child(slot)
		ground_bag_slots[index] = slot
	ground_bag_label = _label("Sac au sol", 14)
	ground_bag_row.add_child(ground_bag_label)
	ground_bag_row.visible = false
	# 0.0.8.42 (demande de l'utilisateur) : sous le sac au sol, plus d'espace et une ligne blanche avant le reste.
	ground_bag_line = VBoxContainer.new()
	ground_bag_line.name = "SacAuSolLigne"
	ground_bag_line.add_theme_constant_override("separation", 0)
	column.add_child(ground_bag_line)
	for part in ["haut", "ligne", "bas"]:
		var piece := ColorRect.new()
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.color = Color(1, 1, 1, 0.85) if part == "ligne" else Color(0, 0, 0, 0)
		piece.custom_minimum_size = Vector2(0, 2 if part == "ligne" else 10)
		ground_bag_line.add_child(piece)
	ground_bag_line.visible = false
	# Survie : ligne des mains, puis ligne des poches ; à droite (0.0.7.7), l'équipement à venir.
	survival_area = HBoxContainer.new()
	survival_area.add_theme_constant_override("separation", 24)
	column.add_child(survival_area)
	survival_box = VBoxContainer.new()
	# 0.0.8.64 : lignes plus serrées (avant : GAP - 1).
	survival_box.add_theme_constant_override("separation", 3)
	survival_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	survival_area.add_child(survival_box)
	_build_equipment(survival_area, side)
	var survival_slots := {}
	# 0.0.8.21 (#207, demande de l'utilisateur) : le deuxième sac au-dessus (dessin du sac à gauche, ses 4 cases à
	# droite), puis les mains, les poches et le sac porté (cases 7 à 10 de la barre).
	bag_weights["Sac 2"] = _survival_row(ItemIcons.texture(Inventory.BAG_ID), range(Inventory.BAG_SLOTS), side, sac_slots, "Sac 2", "sac")
	# 0.0.8.64 (demande de l'utilisateur : un inventaire moins haut) : les poches sur la même ligne que les mains, à droite
	# (la fenêtre un peu plus large) ; le sac porté reste dessous.
	var hands_and_pockets := HBoxContainer.new()
	hands_and_pockets.name = "Mains et poches"
	hands_and_pockets.add_theme_constant_override("separation", 28)
	survival_box.add_child(hands_and_pockets)
	hands_weight = _survival_row(ItemIcons.hand(), Inventory.HANDS, side, survival_slots, "Mains", "bar", hands_and_pockets)
	pockets_weight = _survival_row(ItemIcons.pocket(), Inventory.POCKETS, side, survival_slots, "Poches", "bar", hands_and_pockets)
	bag_weights["Sac"] = _survival_row(ItemIcons.texture(Inventory.BAG_ID), Inventory.BAG, side, survival_slots, "Sac")
	survival_throw = _throw_row(survival_box)
	_survival_bar_slots = survival_slots
	# 0.0.9.14 (#356) : Créatif : la grille juste au-dessus de ces lignes (mains, poches, sacs : les mêmes qu'en Survie),
	# « Jeter » et « Supprimer » dessous.
	for moved: Control in [grid_box, panel_gap]:
		column.remove_child(moved)
		column.add_child(moved)
		column.move_child(moved, survival_area.get_index())
	column.add_child(creative_throw)
	message = _label("", 14)
	message.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85, 0.85))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size = Vector2(minf(side * 10 + GAP * 9, 560), roundf(20 * text_scale))
	column.add_child(message)
	cursor = Slot.new(side * 0.9)
	cursor.plain = true
	cursor.top_level = true
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.visible = false
	screen.add_child(cursor)
	show_category(0)

# 0.0.7.7 (demande de l'utilisateur) : à droite de l'écran de Survie, ce qu'on pourra porter plus tard, deux cases de
# chaque, grisées et vides : sacs, paniers (bientôt), travois (deux bâtons qu'on traîne, plus tard), chariots (à roues,
# bien plus tard). Quand on en portera, leurs cases apparaîtront en bas à gauche (rien pour l'instant).
const EQUIPMENT := [["sac", "Sac (bientôt)"], ["panier", "Panier (bientôt)"], ["travois", "Travois : deux bâtons qu'on traîne (plus tard)"], ["chariot", "Chariot à roues (bien plus tard)"]]
var survival_area: HBoxContainer
var ground_bag_row: HBoxContainer
var ground_bag_line: VBoxContainer
var ground_bag_slots := {}
var ground_bag_label: Label
var equipment_slots: Array = []

func _build_equipment(parent: Node, side: float) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", GAP)
	parent.add_child(box)
	box.add_child(_label("Équipement", 14))
	var grid := _row(2)
	box.add_child(grid)
	var small := roundf(side * 0.85)
	for kind in EQUIPMENT:
		for index in range(2):
			var slot := Slot.new(small)
			slot.locked = kind[0] != "sac"
			slot.picture = ItemIcons.equipment(kind[0])
			slot.tooltip_text = kind[1]
			slot.name = "Equipement_%s_%d" % [kind[0], index]
			grid.add_child(slot)
			equipment_slots.append(slot)
			# 0.0.8.21 (#207) : les deux places de sac : un sac tenu par la souris s'y met ; clic sur un sac porté (vide) :
			# on l'enlève (il vient sous la souris).
			if kind[0] == "sac":
				slot.clicked.connect(_on_equipment.bind(index))
				bag_equipment.append(slot)

var bag_equipment: Array = []

func _on_equipment(_button: int, which: int) -> void:
	if not cursor_item.is_empty():
		if not Inventory.is_bag(cursor_item):
			_say("Ici, seulement un sac.")
			return
		if inventory.bag_worn(which):
			_say("Il y a déjà un sac à cette place.")
			return
		var placed: int = inventory.wear_bag(cursor_item, which)
		if placed < 0:
			_say("Un seul sac à la fois sous la souris.")
			return
		cursor_item = {}
		cursor_from = []
		_show_cursor()
		_say("Sac en filet sur l'épaule : %s." % ("cases 7 à 10 de la barre" if placed == 0 else "ses cases sont ici, au-dessus des mains"))
		return
	if not inventory.bag_worn(which):
		_say("Prenez un sac en filet avec la souris et posez-le ici pour le porter.")
		return
	var taken: Dictionary = inventory.take_off_bag(which)
	if taken.is_empty():
		_say("Videz d'abord le sac pour l'enlever.")
		return
	cursor_item = Inventory.single(taken)
	cursor_catalog = false
	cursor_from = []
	_show_cursor()
	_say("Sac enlevé%s : posez-le dans une main, ou au sol (J). Au sol, O + V l'ouvre." % (" avec ses objets" if taken.has("sac_id") else ""))

var _survival_bar_slots := {}

# Une ligne de Survie : image (non cliquable), les cases un peu décalées à droite, et le poids tout à droite.
func _survival_row(picture: Texture2D, indexes: Array, side: float, slots: Dictionary, what: String, area: String = "bar", parent: Container = null) -> Label:
	var row := HBoxContainer.new()
	row.name = "Ligne " + what
	row.add_theme_constant_override("separation", GAP)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(parent if parent != null else survival_box).add_child(row)
	survival_rows[what] = row
	var image := _picture(picture, side)
	image.tooltip_text = what
	if what == "Mains":
		hand_pictures.append(image)
	row.add_child(image)
	row_pictures[what] = image
	# 0.0.8.64 (demande de l'utilisateur) : les contenants qui sont dans la barre du bas (cases 3 à 6 et 7 à 10) : un cadre
	# orange sur leur image, toujours (dans l'inventaire seulement).
	if what in ["Poches", "Sac"]:
		var frame := ReferenceRect.new()
		frame.name = "DansLaBarre"
		frame.editor_only = false
		frame.border_color = BAR_CONTAINER_COLOR
		frame.border_width = 2.5
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.add_child(frame)
	var shift := Control.new()
	shift.custom_minimum_size = Vector2(8, 0)
	row.add_child(shift)
	for index in indexes:
		var slot := Slot.new(side, true, _text_px())
		slot.clicked.connect(_on_slot_click.bind(area, index))
		slot.double_clicked.connect(_on_double.bind(area, index))
		slot.more_clicked.connect(_toggle_more.bind(slot))
		row.add_child(slot)
		slots[index] = slot
	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.custom_minimum_size = Vector2(24, 0)
	row.add_child(filler)
	# 0.0.7.19 (demande de l'utilisateur) : le texte (poids et volume, un peu plus petit), puis dessous, centrées, deux
	# petites barres côte à côte : poids à gauche, volume à droite.
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(0, side)
	box.add_theme_constant_override("separation", 3)
	row.add_child(box)
	weight_boxes[what] = box
	var weight := _label("", 13)
	weight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(weight)
	var bars := HBoxContainer.new()
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	bars.add_theme_constant_override("separation", 8)
	box.add_child(bars)
	var heavy := FillBar.new(roundf(62 * text_scale), roundf(16 * text_scale), "kg")
	heavy.tooltip_text = "Poids"
	var bulky := FillBar.new(roundf(62 * text_scale), roundf(16 * text_scale), "L")
	bulky.tooltip_text = "Volume"
	bars.add_child(heavy)
	bars.add_child(bulky)
	panel_bars[what] = [heavy, bulky]
	return weight

# 0.0.7.19 : petite barre comme la batterie d'un téléphone, le pourcentage dedans : vert, jaune dès 60 %, orange dès
# 80 %, rouge à 100 %. « unit » (kg ou L) écrit après le pourcentage.
class FillBar extends Control:
	var share := 0.0
	var unit := ""
	var bar_size := Vector2(60, 16)

	func _init(width: float, height: float, what: String) -> void:
		bar_size = Vector2(width, height)
		unit = what
		custom_minimum_size = bar_size
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_share(value: float, what: String = "") -> void:
		share = maxf(value, 0.0)
		if not what.is_empty():
			unit = what
		queue_redraw()

	static func color_for(value: float) -> Color:
		if value >= 0.999:
			return Color("#d64545")
		if value >= 0.8:
			return Color("#e88a2e")
		if value >= 0.6:
			return Color("#e8c93a")
		return Color("#5cb85c")

	func _draw() -> void:
		var cap := maxf(2.0, bar_size.x * 0.05)
		var body := Rect2(Vector2.ZERO, Vector2(bar_size.x - cap, bar_size.y))
		draw_rect(body, Color(0.05, 0.05, 0.06, 0.75))
		var inner := body.grow(-2.0)
		inner.size.x *= clampf(share, 0.0, 1.0)
		if inner.size.x > 0.5:
			draw_rect(inner, color_for(share))
		draw_rect(body, Color(0.9, 0.9, 0.9, 0.9), false, 1.5)
		draw_rect(Rect2(Vector2(body.end.x, bar_size.y * 0.3), Vector2(cap, bar_size.y * 0.4)), Color(0.9, 0.9, 0.9, 0.9))
		var font := get_theme_default_font()
		var size := maxi(int(bar_size.y * 0.68), 8)
		var text := "%d %%%s" % [roundi(share * 100.0), (" " + unit) if not unit.is_empty() else ""]
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2((body.size.x - width) * 0.5, (bar_size.y + size * 0.72) * 0.5)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, 0.8))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)

var panel_bars := {}

func _hint() -> String:
	# 0.0.8.16 (#208, demande de l'utilisateur) : l'aide complète est dans le Carnet de route (case « Ouvrir l'inventaire »).
	return "Toute l'aide : Carnet de route (O + C) → Ouvrir l'inventaire · Échap : fermer"

func _full_hint() -> String:
	if inventory.mode == Inventory.CREATIVE:
		return "Clic gauche : prendre ou poser (glisser : partager le tas entre les cases) · clic droit avec un objet tenu : en poser un (glisser : un par case) ; sur un objet du haut : dans la première case libre · « + » : détails (ce qu'on a) ou variantes (en haut) · D + T : détails de l'objet en main · Jeter (au sol) : la croix, hors de la fenêtre ou J (Ctrl + J : tout le tas) · D + E : supprimer le tas · Échap : fermer"
	return "Clic gauche : prendre ou poser (glisser : partager le tas entre les cases ; mains : 2,5 kg et 1,5 L par case, 5 kg et 3 L à deux ; poches : 1 kg et 0,5 L) · clic droit avec un objet tenu : en poser un (glisser : un par case) · « + » : les détails · D + T : détails de l'objet en main · Jeter (au sol) : la croix, hors de la fenêtre ou J (Ctrl + J : tout le tas) · Échap : fermer"

# Poids écrit sous une case (Survie seulement ; rien sous une case vide).
func _note(index: int) -> String:
	if inventory.mode == Inventory.CREATIVE:
		return ""
	var value: Dictionary = inventory.item("bar", index)
	return "" if value.is_empty() else Inventory.format_weight(Inventory.stack_weight(value))

func _carried(weight: float, limit: float) -> String:
	return "%s / %s" % [Inventory.format_weight(weight), Inventory.format_weight(limit)]

func refresh() -> void:
	if inventory == null:
		return
	# 0.0.8.14 : la main de l'inventaire dans la couleur de peau du personnage (elle peut changer en jeu).
	for picture: TextureRect in hand_pictures:
		picture.texture = ItemIcons.hand()
	var creative: bool = inventory.mode == Inventory.CREATIVE
	var shown: Array = inventory.bar_slots()
	bar_slots.clear()
	for index in range(Inventory.BAR_SIZE):
		var chosen: bool = index == inventory.selected()
		var value: Dictionary = inventory.item("bar", index)
		hud_slots[index].visible = index in shown
		# 0.0.7.8 : objet porté à deux mains : l'autre main grisée.
		var heavy: int = inventory.two_handed()
		var busy: bool = heavy >= 0 and index in Inventory.HANDS and index != heavy
		# 0.0.7.10 : les deux mains réunies en une case double ; l'autre main disparaît de la barre.
		chosen = chosen or (heavy == index and inventory.selected() in Inventory.HANDS)
		hud_slots[index].show_item(value, busy, chosen, _note(index))
		_set_double(hud_slots[index], index == heavy)
		var panel_slot: Slot = _survival_bar_slots[index]
		bar_slots.append(panel_slot)
		for slot in [_survival_bar_slots.get(index)]:
			if slot != null:
				slot.show_item(value, busy, chosen, _note(index))
				_set_double(slot, index == heavy)
				slot.visible = not busy
	# 0.0.8.41 : le sac ouvert au sol.
	var ground_open: bool = not inventory.ground_bag.is_empty()
	ground_bag_row.visible = ground_open
	ground_bag_line.visible = ground_open
	if ground_open:
		var load := 0.0
		for index in range(Inventory.BAG_SLOTS):
			ground_bag_slots[index].show_item(inventory.item("sol", index))
			load += Inventory.stack_weight(inventory.item("sol", index))
		ground_bag_label.text = "Sac au sol : %s sur %s" % [Inventory.format_weight(load), Inventory.format_weight(Inventory.bag_capacity(inventory.ground_bag))]
	for index in range(Inventory.GRID_SIZE):
		grid_slots[index].show_item(inventory.item("grid", index))
	# 0.0.8.62 : la case où vont les objets récupérés (S + E).
	var target: Array = inventory.destination()
	if hud_auto != null:
		hud_auto.active = target.is_empty()
	for index in range(Inventory.BAR_SIZE):
		for slot in [hud_slots[index], _survival_bar_slots.get(index)]:
			if slot != null:
				slot.target = target == ["bar", index]
	for index in range(Inventory.GRID_SIZE):
		grid_slots[index].target = target == ["grid", index]
	for index in sac_slots:
		sac_slots[index].target = target == ["sac", index]
	# 0.0.8.21 (#207) : sacs portés : leurs lignes, leurs cases, leurs places dans l'équipement. 0.0.9.14 (#356) : Créatif
	# aussi (les mêmes lignes qu'en Survie, sans poids ni volume).
	var worn := [inventory.bag_worn(0), inventory.bag_worn(1)]
	for index in sac_slots:
		var value: Dictionary = inventory.item("sac", index)
		sac_slots[index].show_item(value, false, false, "" if value.is_empty() or creative else Inventory.format_weight(Inventory.stack_weight(value)))
	if survival_rows.has("Sac"):
		survival_rows["Sac"].visible = worn[0]
		survival_rows["Sac 2"].visible = worn[1]
	hud_rows["sac"].visible = worn[0] and not creative
	hud_bag_gap.visible = worn[0]
	for which in range(bag_equipment.size()):
		var place: Slot = bag_equipment[which]
		place.show_item(inventory.bag(which) if worn[which] else {})
		place.tooltip_text = ("Sac en filet porté (clic : l'enlever, s'il est vide)\n" + "\n".join(Inventory.bag_lines(inventory.bag(which)))) if worn[which] else "Sac : prenez un sac en filet avec la souris et posez-le ici"
	for pair in [["Sac", 0, "sac"], ["Sac 2", 1, "sac2"]]:
		if not worn[pair[1]]:
			continue
		var share: Dictionary = inventory.fill(pair[2])
		bag_weights[pair[0]].text = "%s · %s / %s" % [_carried(inventory.bag_weight(pair[1]), inventory.bag_limit(pair[1])), Inventory.format_volume(inventory.bag_volume(pair[1])), Inventory.format_volume(Inventory.BAG_VOLUME)]
		var bars: Array = panel_bars.get(pair[0], [])
		if bars.size() == 2:
			bars[0].set_share(share.poids)
			bars[1].set_share(share.volume)
		if pair[1] == 0:
			var in_game: Array = hud_carried.get("sac", [])
			var heavier: bool = share.poids >= share.volume
			in_game[0].set_share(share.poids if heavier else share.volume, "kg" if heavier else "L")
			in_game[1].text = bag_weights[pair[0]].text
	hud_gap.visible = true
	# 0.0.9.14 (#356) : en Créatif, les objets de l'onglet (ou les animaux), la grille de 5 × 10, puis les mains, les
	# poches et les sacs comme en Survie, sans poids ni volume (pas de limite en Créatif).
	grid_box.visible = creative
	catalog.visible = category < ANIMALS_TAB
	animal_row.visible = creative and category == ANIMALS_TAB
	panel_gap.visible = false
	creative_box.visible = creative
	survival_box.visible = true
	survival_area.visible = true
	survival_throw.visible = not creative
	# Équipement : en Créatif, seulement les deux places des sacs (le reste, à venir, prend de la place pour rien).
	for slot: Slot in equipment_slots:
		slot.visible = not creative or slot in bag_equipment
	for what in weight_boxes:
		weight_boxes[what].visible = not creative
	weights_label.visible = not creative
	# 0.0.7.19 : poids et volume, barres (inventaire : les deux ; jeu : la limite la plus proche).
	for what in ["mains", "poches"]:
		var hands: bool = what == "mains"
		var text := "%s · %s" % [_carried(inventory.hands_weight() if hands else inventory.pockets_weight(), Inventory.HANDS_LIMIT if hands else Inventory.POCKETS_LIMIT), "%s / %s" % [Inventory.format_volume(inventory.hands_volume() if hands else inventory.pockets_volume()), Inventory.format_volume(Inventory.HANDS_VOLUME if hands else Inventory.POCKETS_VOLUME)]]
		var full: Dictionary = inventory.fill(what)
		(hands_weight if hands else pockets_weight).text = text
		var pair: Array = panel_bars.get("Mains" if hands else "Poches", [])
		if pair.size() == 2:
			pair[0].set_share(full.poids)
			pair[1].set_share(full.volume)
		var carried: Array = hud_carried.get(what, [])
		if carried.size() == 2:
			var heavier: bool = full.poids >= full.volume
			carried[0].set_share(full.poids if heavier else full.volume, "kg" if heavier else "L")
			carried[1].text = text
	# 0.0.8.64 (S + H) : le 2e sac dans la barre, à la place des poches : la ligne des cases 3 à 6 montre le sac, celle du
	# 2e sac montre les poches (images, poids, barres), et la barre du jeu le sac.
	var swapped: bool = not creative and inventory.bag2_in_bar()
	if row_pictures.has("Poches") and row_pictures.has("Sac 2"):
		row_pictures["Poches"].texture = ItemIcons.texture(Inventory.BAG_ID) if swapped else ItemIcons.pocket()
		row_pictures["Poches"].tooltip_text = "2e sac (dans la barre, S + H)" if swapped else "Poches"
		row_pictures["Sac 2"].texture = ItemIcons.pocket() if swapped else ItemIcons.texture(Inventory.BAG_ID)
		row_pictures["Sac 2"].tooltip_text = "Poches (S + H : les remettre dans la barre)" if swapped else "2e sac (S + H : le mettre dans la barre)"
	if swapped and bag_weights.has("Sac 2"):
		var pocket_text := pockets_weight.text
		pockets_weight.text = bag_weights["Sac 2"].text
		bag_weights["Sac 2"].text = pocket_text
		var top: Array = panel_bars.get("Poches", [])
		var low: Array = panel_bars.get("Sac 2", [])
		if top.size() == 2 and low.size() == 2:
			for at in range(2):
				var share: float = top[at].share
				top[at].set_share(low[at].share)
				low[at].set_share(share)
		var bag_fill: Dictionary = inventory.fill("sac2")
		var carried: Array = hud_carried.get("poches", [])
		if carried.size() == 2:
			var heavier: bool = bag_fill.poids >= bag_fill.volume
			carried[0].set_share(bag_fill.poids if heavier else bag_fill.volume, "kg" if heavier else "L")
			carried[1].text = pockets_weight.text
	if hud_rows.has("poches"):
		var hud_icon: TextureRect = hud_rows["poches"].get_child(0)
		hud_icon.texture = ItemIcons.texture(Inventory.BAG_ID) if swapped else ItemIcons.pocket()
	mode_label.text = "Créatif" if creative else "Survie"
	if not message.has_meta("said"):
		message.text = _hint()
	creative_throw.visible = creative
	# 0.0.7.29 : « + » sur les cases de l'inventaire qui ont des sous-possibilités (jamais sur la barre du jeu).
	for slot in _panel_slots():
		slot.more = _has_more(slot.item, _is_top(slot))
		slot.queue_redraw()
	# Survie : détails ouverts refaits (ce qu'on porte a changé) ; 0.0.7.30 : Créatif, si l'objet de la case a changé.
	# 0.0.7.31 : pas les détails de l'objet tenu par la souris (D + T).
	if more_slot != null and is_instance_valid(more_slot) and more_value.is_empty() and (not creative or more_slot.item != more_item):
		_open_more(more_slot, more_sticky)
	_fit_scroll.call_deferred()

# index : un onglet d'objets (0 à CATEGORIES.size() - 1) ou ANIMALS_TAB (les portraits des animaux, tout à droite).
func show_category(index: int) -> void:
	_close_more()
	category = clampi(index, 0, ANIMALS_TAB)
	tab_buttons[category].set_pressed_no_signal(true)
	var objects: Array = Inventory.CATEGORIES[category].objets if category < ANIMALS_TAB else []
	for slot_index in range(catalog_slots.size()):
		var slot: Slot = catalog_slots[slot_index]
		slot.visible = slot_index < objects.size()
		slot.show_item(Inventory.catalog_item(objects[slot_index]) if slot_index < objects.size() else {})
	if inventory != null:
		refresh()

func open() -> void:
	message.remove_meta("said")
	message.text = _hint()
	inventory.make_real()
	refresh()
	screen.visible = true
	hud_bar.visible = false
	sounded.emit("inventaire_ouvrir")

# 0.0.8.11 (rapport Web : 104 ms à la première ouverture) : dessiné une fois derrière l'écran de chargement, presque
# transparent (world._step_ui_prewarm) : images des objets et textes prêts à la première ouverture.
func prewarm(on: bool) -> void:
	if on:
		refresh()
	screen.modulate = Color(1.0, 1.0, 1.0, 0.004) if on else Color.WHITE
	screen.visible = on

func close() -> void:
	if screen.visible:
		sounded.emit("inventaire_fermer")
	close_tool_card()
	_close_more()
	drag_button = 0
	drag_places = []
	_mark_drag()
	_drop_cursor()
	screen.visible = false
	hud_bar.visible = true

func _say(text: String) -> void:
	message.text = text
	message.set_meta("said", true)

# 0.0.7.31 (demandes de l'utilisateur) : clic droit sur une case : ne vide plus la case (Créatif) ; avec un objet tenu, il
# en pose un seul ; bouton droit maintenu en glissant : un dans chaque case. Bouton gauche maintenu en glissant avec un
# objet tenu : à la fin, le tas est réparti à parts égales entre les cases choisies (le reste reste en main). Le glisser
# ne commence qu'avec un vrai bouton tenu (real) ; sinon (tests, clic simple), un clic gauche pose tout de suite.
# 0.0.8.26 : une pile prise dans le catalogue (Créatif, vraie pile de 99) : ce qui en reste en main disparaît quand on la
# lâche hors des cases (comme avant) ; un objet pris dans une case, lui, retourne à sa place.
var cursor_catalog := false

func _on_slot(button: int, area: String, index: int) -> void:
	var before: String = cursor_item.get("objet", "")
	_slot_click(button, area, index)
	if cursor_item.is_empty() or cursor_item.get("objet", "") != before:
		cursor_catalog = false

func _slot_click(button: int, area: String, index: int) -> void:
	if not inventory.usable(area, index):
		# 0.0.8.66 (demande de l'utilisateur) : dire pourquoi rien ne se passe.
		if not cursor_item.is_empty() or not inventory.item(area, index).is_empty():
			_say(_locked_text(area, index))
			sounded.emit("refus")
		return
	var real: bool = Input.is_mouse_button_pressed(button)
	if button == MOUSE_BUTTON_RIGHT:
		# 0.0.8.37 (demande de l'utilisateur) : la main vide, clic droit sur une pile : on en prend la moitié.
		if cursor_item.is_empty():
			if not inventory.item(area, index).is_empty():
				cursor_item = inventory.take_half(area, index)
				sounded.emit("objet_prendre")
				cursor_from = [area, index]
				_show_cursor()
			return
		_put_one([area, index])
		if real:
			_start_drag(MOUSE_BUTTON_RIGHT, [[area, index]])
		return
	if cursor_item.is_empty():
		if inventory.item(area, index).is_empty():
			return
		cursor_item = inventory.take(area, index)
		sounded.emit("objet_prendre")
		cursor_from = [area, index]
		if real:
			# Pris en appuyant : glisser vers d'autres cases les choisit (pas la case de départ tant qu'on ne l'a pas quittée).
			_start_drag(MOUSE_BUTTON_LEFT, [], [area, index])
		_show_cursor()
		return
	if real:
		_start_drag(MOUSE_BUTTON_LEFT, [[area, index]])
		return
	_put_cursor(area, index)

# 0.0.8.37 (demande de l'utilisateur) : double clic : l'objet pris au premier clic revient dans sa case, puis les objets
# pareils de l'inventaire s'y rassemblent (jusqu'à 99).
var _last_put: Array = []
var _last_put_at := 0

# 0.0.9.13 : un clic sur une case ; retient une pose (l'objet tenu posé dans cette case) pour le double clic qui suit.
func _on_slot_click(button: int, area: String, index: int) -> void:
	var had := not cursor_item.is_empty()
	_on_slot(button, area, index)
	if had and cursor_item.is_empty() and button == MOUSE_BUTTON_LEFT:
		_last_put = [area, index]
		_last_put_at = Time.get_ticks_msec()

func _on_double(area: String, index: int) -> void:
	if not inventory.usable(area, index):
		return
	# 0.0.9.13 (signalé par l'utilisateur : un clic gauche pour prendre un objet ne le prenait pas, parfois) : poser un
	# objet puis recliquer vite sur la même case faisait un double clic (« rassembler ») : rien n'était pris. Juste après
	# une pose dans cette case, le double clic la reprend, comme un clic.
	if cursor_item.is_empty() and _last_put == [area, index] and Time.get_ticks_msec() - _last_put_at < 800:
		_last_put = []
		_on_slot(MOUSE_BUTTON_LEFT, area, index)
		return
	if not cursor_item.is_empty() and not cursor_catalog and (inventory.item(area, index).is_empty() or Inventory.same_kind(inventory.item(area, index), cursor_item)):
		_put_cursor(area, index)
	if not cursor_item.is_empty():
		return
	var came: int = inventory.gather(area, index)
	if came > 0:
		sounded.emit("objet_poser")
		_say("%d %s rassemblés ici." % [came, Inventory.item_name(inventory.item(area, index)).to_lower()])

# Pose l'objet tenu dans une case (s'empile, sinon échange), comme avant 0.0.7.31.
func _put_cursor(area: String, index: int) -> void:
	var before: Dictionary = cursor_item
	var rest: Dictionary = inventory.put(area, index, cursor_item)
	if rest == before:
		_say_refusal(before)
		sounded.emit("refus")
		return
	# 0.0.8.66 (demande de l'utilisateur) : une partie seulement est passée : dire combien restent en main, et pourquoi.
	if not rest.is_empty() and Inventory.same_kind(rest, before) and Inventory.count(rest) < Inventory.count(before):
		_say("%d restent sous la souris : %s" % [Inventory.count(rest), _refusal_text(rest)])
	sounded.emit("objet_poser")
	cursor_item = rest
	if rest.is_empty():
		cursor_from = []
	elif not Inventory.same_kind(rest, before):
		cursor_from = [area, index]
		# Échangé : ce qu'on tient vient maintenant de cette case, plus du catalogue.
		cursor_catalog = false
	_show_cursor()

# 0.0.7.19 : dit pourquoi (poids, volume ou nombre). 0.0.8.66 : le texte seul (aussi pour une partie refusée).
func _say_refusal(value: Dictionary) -> void:
	_say(_refusal_text(value))

func _refusal_text(value: Dictionary) -> String:
	match inventory.last_refusal:
		# 0.0.9.8 (#337) : le feu de camp, seulement dans les mains.
		"mains":
			return "%s : seulement dans les mains (les deux premières cases)." % Inventory.item_name(value)
		# 0.0.9.8 (#338) : Créatif, un sac, un outil… : un par case.
		# 0.0.8.21 (#207) : terre, sable… et fibres passent entre les mailles du sac.
		"mailles":
			return "%s passe entre les mailles du sac : gardez-le en main ou en poche." % Inventory.item_name(value)
		"encombrant":
			return "Trop encombrant ici : 1,5 L par main, 3 L à deux mains, 0,5 L dans les poches."
		"nombre":
			return Inventory.count_rule(value)
		"lourd":
			# 0.0.8.78 (demande de l'utilisateur) : de combien, et ce que porte cet endroit.
			var precise: String = inventory.heavy_text(value)
			return precise if not precise.is_empty() else "Trop lourd ici : 2,5 kg par case de main, 5 kg à deux (plus lourd : à couper), 1 kg dans les poches."
	return "Pas de place pour %s dans cette case." % Inventory.item_name(value).to_lower()

# 0.0.8.66 : pourquoi une case ne sert pas (Survie).
func _locked_text(area: String, index: int) -> String:
	if area == "sac" or (area == "bar" and index in Inventory.POCKETS and inventory.bag2_in_bar()):
		return "Ces cases sont celles du 2e sac : portez un 2e sac en filet pour les utiliser."
	if area == "bar" and index in Inventory.BAG:
		return "Ces cases sont celles du sac : portez un sac en filet (Équipement) pour les utiliser."
	if area == "sol":
		return "Ouvrez un sac posé au sol (O + V) pour utiliser ces cases."
	return "Cette case n'est pas disponible ici."

# --- 0.0.7.31 : glisser l'objet tenu sur plusieurs cases ---
var drag_button := 0
var drag_places: Array = []
var drag_skip: Array = []

func _start_drag(button: int, places: Array, skip: Array = []) -> void:
	drag_button = button
	drag_places = places
	drag_skip = skip
	_mark_drag()

# La souris passe sur une case (bouton tenu) : elle est choisie si l'objet tenu peut y aller ; bouton droit : un objet posé.
func _drag_over(place: Array) -> void:
	if drag_button == 0 or cursor_item.is_empty():
		return
	if place != drag_skip:
		drag_skip = []
	if place.is_empty() or place == drag_skip or place in drag_places or not _can_drop(place):
		return
	drag_places.append(place)
	if drag_button == MOUSE_BUTTON_RIGHT:
		_put_one(place)
	_mark_drag()

# Bouton relâché : bouton gauche, une case : posé comme un clic ; plusieurs : réparti à parts égales.
func _end_drag() -> void:
	var button := drag_button
	var places := drag_places
	drag_button = 0
	drag_places = []
	drag_skip = []
	_mark_drag()
	if button != MOUSE_BUTTON_LEFT or cursor_item.is_empty():
		return
	if places.size() == 1:
		_put_cursor(places[0][0], places[0][1])
	elif places.size() > 1:
		_share(places)

# Une case vide ou du même genre (un objet illimité : seulement une case vide).
func _can_drop(place: Array) -> bool:
	if not inventory.usable(place[0], place[1]):
		return false
	var there: Dictionary = inventory.item(place[0], place[1])
	if there.is_empty():
		return true
	return not Inventory.unlimited(cursor_item) and not Inventory.unlimited(there) and Inventory.same_kind(there, cursor_item)

# Parts égales : le tas divisé par le nombre de cases (au moins 1 par case tant qu'il en reste) ; ce qui ne rentre pas
# (poids, volume, nombre) et le reste de la division restent en main. Un objet illimité : une copie dans chaque case.
func _share(places: Array) -> void:
	if Inventory.unlimited(cursor_item):
		for place in places:
			if inventory.item(place[0], place[1]).is_empty():
				inventory.put(place[0], place[1], cursor_item.duplicate(true))
		return
	inventory.last_refusal = ""
	var each := maxi(Inventory.count(cursor_item) / places.size(), 1)
	for place in places:
		if cursor_item.is_empty():
			break
		var parts: Array = Inventory._split(cursor_item, mini(each, Inventory.count(cursor_item)))
		var rest: Dictionary = inventory.put(place[0], place[1], parts[0])
		cursor_item = _join(parts[1], rest)
	sounded.emit("objet_poser")
	if cursor_item.is_empty():
		cursor_from = []
	elif not inventory.last_refusal.is_empty():
		_say("%d restent sous la souris : %s" % [Inventory.count(cursor_item), _refusal_text(cursor_item)])
	_show_cursor()

# Un seul objet de ce qu'on tient (le dernier pris) dans la case ; un objet illimité : une copie dans une case vide.
func _put_one(place: Array) -> void:
	if cursor_item.is_empty() or not _can_drop(place):
		return
	if Inventory.unlimited(cursor_item):
		inventory.put(place[0], place[1], cursor_item.duplicate(true))
		return
	var parts: Array = Inventory._split(cursor_item, Inventory.count(cursor_item) - 1)
	var rest: Dictionary = inventory.put(place[0], place[1], parts[1])
	if rest == parts[1]:
		_say_refusal(parts[1])
		sounded.emit("refus")
	else:
		sounded.emit("objet_poser")
	# 0.0.9.38 : pris dans le catalogue, le tas ne s'épuise pas : un clic gauche en pose toujours 99 ensuite.
	if not _endless():
		cursor_item = _join(parts[0], rest)
	if cursor_item.is_empty():
		cursor_from = []
	_show_cursor()

# 0.0.9.38 : on tient un tas entier du catalogue (Créatif) : sans fin, et sans nombre affiché.
func _endless() -> bool:
	return cursor_catalog and Inventory.count(cursor_item) >= Inventory.CREATIVE_STACK

# Deux tas du même genre réunis (ce qui reste en main).
static func _join(a: Dictionary, b: Dictionary) -> Dictionary:
	if a.is_empty():
		return b
	if b.is_empty():
		return a
	var joined := a.duplicate(true)
	if joined.has("pile"):
		joined.pile.append_array(b.get("pile", []))
	else:
		joined.nombre = Inventory.count(a) + Inventory.count(b)
	return joined

# Cadres jaunes des cases choisies ; bouton gauche : la part de chacune (« +3 »).
func _mark_drag() -> void:
	for slot in _panel_slots():
		if slot.dragged:
			slot.dragged = false
			slot.drag_mark = ""
			slot.queue_redraw()
	if drag_places.is_empty():
		return
	var mark := ""
	if drag_button == MOUSE_BUTTON_LEFT and not Inventory.unlimited(cursor_item):
		mark = "+%d" % maxi(Inventory.count(cursor_item) / drag_places.size(), 1)
	for place in drag_places:
		var slot := _slot_for(place)
		if slot != null:
			slot.dragged = true
			slot.drag_mark = mark
			slot.queue_redraw()

# Case de l'écran d'inventaire pour [zone, numéro].
func _slot_for(place: Array) -> Slot:
	if place[0] == "grid":
		return grid_slots[place[1]] if place[1] < grid_slots.size() else null
	if place[0] == "sol":
		return ground_bag_slots.get(place[1])
	if place[0] == "sac":
		return sac_slots.get(place[1])
	var slots: Dictionary = _survival_bar_slots
	return slots.get(place[1])

func _on_catalog(button: int, index: int) -> void:
	if category >= ANIMALS_TAB:
		return
	var objects: Array = Inventory.CATEGORIES[category].objets
	if index >= objects.size():
		return
	# 0.0.8.26 (demande de l'utilisateur) : une vraie pile de 99 (un outil : 1), qui se partage en glissant et se pose une à
	# une au clic droit.
	_take_new(button, Inventory.catalog_item(objects[index]))

# Un objet du catalogue ou une de ses sortes (« + ») : clic gauche, on le tient ; clic droit, un de plus dans l'inventaire.
func _take_new(button: int, from_catalog: Dictionary) -> void:
	var value := Inventory.real_stack(from_catalog)
	cursor_catalog = button != MOUSE_BUTTON_RIGHT
	# 0.0.8.85 (signalé par l'utilisateur : chaque clic droit remettait 99 branches) : le clic droit en ajoute UN à
	# l'inventaire (sur une pile pareille, sinon dans une case libre).
	if button == MOUSE_BUTTON_RIGHT:
		var one: Dictionary = Inventory._split(value, Inventory.count(value) - 1)[1] if Inventory.count(value) > 1 else value
		if inventory.add(one) <= 0:
			_say("Plus de case libre.")
			sounded.emit("refus")
		else:
			sounded.emit("objet_poser")
		return
	# 0.0.9.13 (#338, demande de l'utilisateur) : un objet pris un par un (sac, outil, arme, torche…) : chaque clic en
	# ajoute un à ceux qu'on tient (1, 2, 3…), neufs, empilés.
	if cursor_catalog and not cursor_item.is_empty() and cursor_from.is_empty() and Inventory.one_at_a_time(str(value.get("objet", ""))) and Inventory.same_kind(cursor_item, value):
		var more: Dictionary = cursor_item.duplicate(true)
		more.pile.append_array(value.pile)
		value = more
	cursor_item = value
	sounded.emit("objet_prendre")
	cursor_from = []
	_show_cursor()

# 0.0.9.19 (#360) : un portrait de l'onglet Animaux (Créatif), comme un objet du catalogue (_on_catalog).
func _on_animal_portrait(button: int, species: String) -> void:
	var value := Inventory.animal_item(species)
	if value.is_empty():
		return
	if button == MOUSE_BUTTON_RIGHT:
		if inventory.add(value) <= 0:
			_say("Plus de case libre.")
			sounded.emit("refus")
		else:
			sounded.emit("objet_poser")
		return
	cursor_catalog = true
	if not cursor_item.is_empty() and cursor_from.is_empty() and Inventory.same_kind(cursor_item, value):
		var more: Dictionary = cursor_item.duplicate(true)
		more.pile.append_array(value.pile)
		value = more
	cursor_item = value
	sounded.emit("objet_prendre")
	cursor_from = []
	_show_cursor()

# Clic hors des cases : l'objet tenu retourne d'où il vient (pris dans une catégorie : il disparaît).
# 0.0.7.29 : clic gauche hors de la fenêtre avec un objet tenu : il est jeté (demande de l'utilisateur).
func _on_background(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not cursor_item.is_empty():
			throw_cursor()
		else:
			_drop_cursor()

signal overflow(value: Dictionary)
# 0.0.8.72 : un son de l'inventaire à jouer (ouvrir, fermer, prendre, poser, jeter, refus) : world.gd le joue au volume
# des menus (game_sounds.gd, play_ui).
signal sounded(sound: String)

func _drop_cursor() -> void:
	if cursor_item.is_empty():
		return
	if cursor_catalog:
		cursor_catalog = false
		cursor_item = {}
		cursor_from = []
		_show_cursor()
		return
	if not Inventory.unlimited(cursor_item):
		if not cursor_from.is_empty():
			cursor_item = inventory.put(cursor_from[0], cursor_from[1], cursor_item)
		if not cursor_item.is_empty():
			var added: int = inventory.add(cursor_item)
			cursor_item = cursor_item.duplicate()
			cursor_item.nombre = Inventory.count(cursor_item) - added
			if cursor_item.nombre <= 0:
				cursor_item = {}
		# Ce qui ne tient plus nulle part est posé au sol (world.drop_items), jamais perdu.
		if not cursor_item.is_empty():
			_say("Plus de place : %d %s posé%s au sol." % [Inventory.count(cursor_item), Inventory.item_name(cursor_item).to_lower(), "s" if Inventory.count(cursor_item) > 1 else ""])
			overflow.emit(cursor_item)
	elif not cursor_from.is_empty() and inventory.item(cursor_from[0], cursor_from[1]).is_empty():
		inventory.put(cursor_from[0], cursor_from[1], cursor_item)
	cursor_item = {}
	cursor_from = []
	_show_cursor()

func _show_cursor() -> void:
	# 0.0.9.38 (demande de l'utilisateur) : un objet du catalogue sous la souris : pas de « 99 ».
	cursor.in_catalog = _endless()
	cursor.show_item(cursor_item)
	cursor.visible = not cursor_item.is_empty()
	_follow_mouse()

func _follow_mouse() -> void:
	if cursor.visible:
		cursor.global_position = screen.get_global_mouse_position() - cursor.size * 0.5

func _process(_delta: float) -> void:
	if is_open():
		_follow_mouse()
		_watch_more()

# 0.0.7.10 : case simple ou double (deux cases et l'écart entre elles).
func _set_double(slot: Slot, double: bool) -> void:
	var gap := 0.0
	if slot.get_parent() is BoxContainer or slot.get_parent() is GridContainer:
		gap = float(slot.get_parent().get_theme_constant("separation" if slot.get_parent() is BoxContainer else "h_separation"))
	slot.set_width(slot.side * 2.0 + gap if double else slot.side)

# --- 0.0.7.29 (demande de l'utilisateur) : jeter, sous-possibilités, défilement ---
var creative_scroll: ScrollContainer
var scroll_body: VBoxContainer
var creative_throw: Control
var more_slot: Slot = null
var more_nodes: Array = []
var more_sticky := false
var more_frame := 0

# Barre de défilement large et bien visible.
func _style_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 14
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(6)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.95, 0.85, 0.45, 0.9)
	grabber.set_corner_radius_all(6)
	var grabber_hover := grabber.duplicate()
	grabber_hover.bg_color = Color(1.0, 0.92, 0.6, 1.0)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grabber)
	bar.add_theme_stylebox_override("grabber_highlight", grabber_hover)
	bar.add_theme_stylebox_override("grabber_pressed", grabber_hover)

# Zone qui défile : la hauteur de son contenu, au plus la moitié de l'écran.
func _fit_scroll() -> void:
	if creative_scroll == null or scroll_body == null or not is_inside_tree():
		return
	var body := scroll_body.get_combined_minimum_size()
	var screen_height := get_viewport().get_visible_rect().size.y
	# 0.0.9.14 (#356) : la grille du Créatif et les lignes des mains et des poches sous la zone : elle prend seulement ce
	# qui reste de la hauteur de l'écran (au moins une ligne d'objets).
	var others := panel.get_combined_minimum_size().y - creative_scroll.custom_minimum_size.y if panel != null else 0.0
	var limit := maxf(minf(screen_height * 0.5, screen_height * 0.95 - others), 100.0)
	creative_scroll.custom_minimum_size = Vector2(body.x + 18.0, minf(body.y, limit))

# Ligne « Jeter » : la zone à droite, sous la barre.
func _throw_row(parent: Node, text: String = "Jeter") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "ThrowRow"
	parent.add_child(row)
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(push)
	var zone := ThrowZone.new(roundf(PANEL_SLOT * minf(text_scale, 1.2)), roundi(14 * text_scale), text)
	zone.name = "Throw" if text == "Jeter" else "Delete"
	zone.clicked.connect(throw_cursor if text == "Jeter" else delete_cursor)
	row.add_child(zone)
	return row

# Jette l'objet tenu par la souris : il tombe au sol devant soi (world.drop_items). 0.0.7.30 (demande de l'utilisateur) :
# en Créatif aussi (un objet illimité : une copie tombe) ; supprimer : D + E (Créatif).
func throw_cursor() -> void:
	if cursor_item.is_empty():
		_say("Prenez d'abord un objet, puis cliquez sur Jeter (ou lâchez-le hors de la fenêtre).")
		return
	# 0.0.9.38 : un tas du catalogue : un seul tombe (avant : les 99), le reste disparaît.
	var thrown: Dictionary = Inventory._split(cursor_item, Inventory.count(cursor_item) - 1)[1] if _endless() else cursor_item
	cursor_item = {}
	cursor_from = []
	cursor_catalog = false
	_discard(thrown)
	_show_cursor()

# 0.0.8.37 : zone « Supprimer » (Créatif) : l'objet tenu disparaît.
func delete_cursor() -> void:
	if inventory.mode != Inventory.CREATIVE:
		return
	if cursor_item.is_empty():
		_say("Prenez d'abord un objet, puis cliquez sur Supprimer.")
		return
	var gone := cursor_item
	cursor_item = {}
	cursor_from = []
	cursor_catalog = false
	_discard(gone, true)
	_show_cursor()

# Au sol devant soi, ou supprimé (delete : Créatif, D + E).
func _discard(thrown: Dictionary, delete: bool = false) -> void:
	sounded.emit("objet_jeter")
	var amount := Inventory.count(thrown)
	var label := Inventory.item_name(thrown) + (" × %d" % amount if amount > 1 else "")
	if delete:
		_say("%s supprimé." % label)
	else:
		overflow.emit(thrown)
		_say("%s jeté au sol." % label)

# 0.0.7.30 (demandes de l'utilisateur) : touches Jeter (J, au sol, Survie et Créatif) et Supprimer (D + E, Créatif) dans
# l'inventaire : l'objet tenu par la souris s'il y en a un, sinon celui de la case sous la souris ; rien sinon. Un seul
# objet (le dernier pris), ou tout le tas (all : Ctrl ; D + E : toujours tout). Jeter un objet illimité : une copie tombe, il reste.
func throw_key(all: bool = false, delete: bool = false) -> bool:
	if delete and inventory.mode != Inventory.CREATIVE:
		_say("En Survie, on ne supprime rien : J pour jeter au sol.")
		return false
	if not cursor_item.is_empty():
		# 0.0.8.26 : une pile du catalogue (Créatif) : comme un objet illimité (J : un tombe, elle reste ; D + E : lâchée).
		if Inventory.unlimited(cursor_item) or cursor_catalog:
			if delete:
				_discard(cursor_item, true)
				cursor_item = {}
				cursor_catalog = false
				cursor_from = []
				_show_cursor()
			else:
				_discard(Inventory._split(cursor_item, Inventory.count(cursor_item) - 1)[1] if cursor_catalog else cursor_item.duplicate(true))
			return true
		var thrown: Dictionary
		if all or Inventory.count(cursor_item) <= 1:
			thrown = cursor_item
			cursor_item = {}
			cursor_from = []
		else:
			var parts: Array = Inventory._split(cursor_item, Inventory.count(cursor_item) - 1)
			cursor_item = parts[0]
			thrown = parts[1]
		_discard(thrown, delete)
		_show_cursor()
		return true
	var place := _place_under_mouse()
	if place.is_empty():
		return false
	var there: Dictionary = inventory.item(place[0], place[1])
	if Inventory.unlimited(there) and not delete:
		_discard(there.duplicate(true))
		return true
	var removed: Dictionary = inventory.remove(place[0], place[1], all)
	if removed.is_empty():
		return false
	_discard(removed, delete)
	return true

# Case de l'inventaire (pas un objet du haut ni une variante) sous la souris, avec un objet (any : vide aussi) :
# [zone, numéro] ou [].
func _place_under_mouse(any: bool = false) -> Array:
	var mouse := screen.get_global_mouse_position()
	var places := []
	for index in range(grid_slots.size()):
		places.append([grid_slots[index], "grid", index])
	for slots in [_survival_bar_slots]:
		for index in slots:
			places.append([slots[index], "bar", index])
	for index in sac_slots:
		places.append([sac_slots[index], "sac", index])
	for place in places:
		var slot: Slot = place[0]
		if slot.is_visible_in_tree() and (any or not slot.item.is_empty()) and slot.get_global_rect().has_point(mouse):
			return [place[1], place[2]]
	return []

# Cases de l'écran d'inventaire (pas celles de la barre du jeu).
func _panel_slots() -> Array:
	var slots: Array = catalog_slots + [compass_slot] + grid_slots
	slots.append_array(_survival_bar_slots.values())
	slots.append_array(sac_slots.values())
	return slots

# « + » : Survie, sur tout objet porté (ses détails). 0.0.7.31 (demande de l'utilisateur : distinguer ce qu'on a de ce qui
# existe) : Créatif, objets du haut (top) : seulement s'ils ont des variantes ; objets qu'on a : toujours (leurs détails).
func _has_more(value: Dictionary, top: bool = false) -> bool:
	if value.is_empty() or inventory == null:
		return false
	if top and inventory.mode == Inventory.CREATIVE:
		return not Inventory.variants(value).is_empty()
	return true

func _toggle_more(slot: Slot, sticky := false) -> void:
	if more_slot == slot:
		_close_more()
	else:
		_open_more(slot, sticky)

func _close_more() -> void:
	if compass_slot != null and more_slot == compass_slot:
		_show_eggs(true)
	for node in more_nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	more_nodes = []
	more_cards = []
	more_value = {}
	if is_instance_valid(more_slot):
		more_slot.opened = false
		more_slot.queue_redraw()
	more_slot = null
	more_sticky = false
	_fit_scroll.call_deferred()

# Ouvre les sous-possibilités sous la ligne de la case : une ligne complète (même pas remplie), le reste descend.
# sticky (D + T) : reste ouvert jusqu'à D + T ou Échap ; sinon, fermé dès que la souris quitte la case et ses lignes.
# value (0.0.7.31, D + T) : les détails de cet objet (tenu par la souris), montrés sous la case en main.
func _open_more(slot: Slot, sticky := false, value: Dictionary = {}) -> void:
	_close_more()
	if not is_instance_valid(slot):
		return
	if slot == compass_slot and value.is_empty():
		_open_compasses(sticky)
		return
	var creative: bool = inventory.mode == Inventory.CREATIVE
	var top: bool = _is_top(slot)
	if value.is_empty() and not _has_more(slot.item, top):
		return
	var subject: Dictionary = value if not value.is_empty() else slot.item
	# 0.0.7.30 : cartes de détails, Créatif aussi. 0.0.7.31 (demande de l'utilisateur) : Créatif, objets du haut : seulement
	# leurs variantes ; objets qu'on a : seulement leurs cartes.
	var cards := [] if creative and top else _detail_cards(subject, not value.is_empty())
	var entries := _more_entries(subject) if creative and top else []
	if cards.is_empty() and entries.is_empty():
		return
	more_slot = slot
	more_item = slot.item
	more_value = value
	slot.opened = true
	slot.queue_redraw()
	more_sticky = sticky
	more_frame = Engine.get_process_frames()
	var flow := _cards_flow(cards)
	var parent := slot.get_parent()
	if creative and parent is GridContainer:
		var columns: int = parent.columns
		var shown: Array = parent.get_children().filter(func(child): return child.visible)
		var at := shown.find(slot)
		var row_end := mini((at / columns + 1) * columns, shown.size())
		var insert_at: int = shown[row_end - 1].get_index() + 1
		var cells := []
		# Ligne de la case pas pleine (dernière ligne) : complétée par des vides, la suite commence à la ligne suivante.
		for missing in range((at / columns + 1) * columns - row_end):
			cells.append(_spacer(slot))
		# Une ligne de vides, de la hauteur des cartes, montrées par-dessus (une grille ne peut pas avoir de ligne entière).
		if not cards.is_empty():
			var card_row := []
			for column in range(columns):
				var spacer := _spacer(slot)
				spacer.custom_minimum_size.y = 0.0
				card_row.append(spacer)
			card_row[0].add_child(flow)
			more_cards = [flow, card_row]
			cells.append_array(card_row)
		else:
			flow.free()
		cells.append_array(entries)
		while cells.size() % columns != 0:
			cells.append(_spacer(slot))
		for index in range(cells.size()):
			parent.add_child(cells[index])
			parent.move_child(cells[index], insert_at + index)
		more_nodes = cells
		_sync_cards()
	else:
		var holder: Control = flow
		if not entries.is_empty():
			# Variantes hors d'une grille : dans leur propre zone qui défile (environ 3 lignes), sous les cartes s'il y en a.
			var grid := GridContainer.new()
			grid.columns = Inventory.COLUMNS
			grid.add_theme_constant_override("h_separation", GAP)
			grid.add_theme_constant_override("v_separation", GAP)
			for entry in entries:
				grid.add_child(entry)
			var scroll := ScrollContainer.new()
			scroll.name = "MoreScroll"
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			_style_scroll(scroll)
			scroll.add_child(grid)
			var rows := ceili(entries.size() / float(Inventory.COLUMNS))
			var line: float = slot.custom_minimum_size.y + GAP
			scroll.custom_minimum_size = Vector2(Inventory.COLUMNS * (slot.custom_minimum_size.x + GAP) + 18.0, minf(rows, 3.3) * line)
			if cards.is_empty():
				flow.free()
				holder = scroll
			else:
				holder = VBoxContainer.new()
				holder.add_theme_constant_override("separation", GAP)
				holder.add_child(flow)
				holder.add_child(scroll)
		holder.name = "MoreRow"
		var row := parent
		# 0.0.8.64 : les mains et les poches partagent une ligne : les détails sous cette ligne entière.
		if row.get_parent() != null and row.get_parent().name == "Mains et poches":
			row = row.get_parent()
		var container := row.get_parent()
		container.add_child(holder)
		container.move_child(holder, row.get_index() + 1)
		more_nodes = [holder]
	_fit_scroll.call_deferred()

# 0.0.9.40 (#391) : le « + » de la boussole des animaux : les boussoles de chaque espèce prennent la place des œufs, à la
# même taille (sous la ligne, elles étaient coupées : la zone du haut n'a qu'une ligne) ; refermé, les œufs reviennent.
func _open_compasses(sticky: bool) -> void:
	more_slot = compass_slot
	more_item = compass_slot.item
	more_value = {}
	more_sticky = sticky
	more_frame = Engine.get_process_frames()
	compass_slot.opened = true
	compass_slot.queue_redraw()
	_show_eggs(false)
	for variant in Inventory.variants(compass_slot.item):
		var slot := Slot.new(compass_slot.side)
		slot.plain = true
		slot.variant = true
		slot.in_catalog = true
		slot.show_item(variant)
		slot.mouse_entered.connect(func(): slot.modulate = Color(1.15, 1.15, 1.15))
		slot.mouse_exited.connect(func(): slot.modulate = Color.WHITE)
		slot.clicked.connect(_on_variant.bind(variant))
		animal_row.add_child(slot)
		animal_row.move_child(slot, compass_slot.get_index())
		more_nodes.append(slot)
	_fit_scroll.call_deferred()

func _show_eggs(on: bool) -> void:
	for species: String in animal_buttons:
		if animal_buttons[species] != compass_slot:
			animal_buttons[species].visible = on

# 0.0.7.30 : cartes côte à côte, à la ligne quand la place manque.
func _cards_flow(cards: Array) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = "Cards"
	flow.add_theme_constant_override("h_separation", GAP)
	flow.add_theme_constant_override("v_separation", GAP)
	for card in cards:
		flow.add_child(card)
	return flow

# Cartes montrées par-dessus une ligne de vides de la grille : la largeur de la grille, la hauteur des cartes.
var more_cards: Array = []
var more_item := {}
var more_value := {}

func _sync_cards() -> void:
	if more_cards.size() != 2 or not is_instance_valid(more_cards[0]):
		return
	var flow: Control = more_cards[0]
	var row: Array = more_cards[1]
	var grid: Control = row[0].get_parent()
	if grid == null:
		return
	if absf(flow.size.x - grid.size.x) > 0.5:
		flow.size.x = grid.size.x
	var height: float = flow.get_combined_minimum_size().y
	if absf(flow.size.y - height) > 0.5:
		flow.size.y = height
	if absf(row[0].custom_minimum_size.y - height) > 0.5:
		for spacer in row:
			spacer.custom_minimum_size.y = height
		_fit_scroll.call_deferred()

static func _spacer(slot: Control) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = slot.custom_minimum_size
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer

# Créatif : une case par variante (prendre comme un objet du haut).
func _more_entries(value: Dictionary) -> Array:
	var side := roundf(PANEL_SLOT * minf(text_scale, 1.2))
	var result := []
	for variant in Inventory.variants(value):
		var slot := Slot.new(side, true, _text_px())
		slot.variant = true
		slot.show_item(variant)
		var label: Array = Inventory.variant_label(variant)
		slot.title = label[0]
		slot.note = label[1]
		slot.tooltip_text = "\n".join(Inventory.detail_lines(variant))
		slot.clicked.connect(_on_variant.bind(variant))
		result.append(slot)
	return result

# Cartes de détails. Survie : une carte par objet porté du même genre (mains et poches). 0.0.7.30 (demande de
# l'utilisateur) : Créatif : les objets de la case (un tas : une carte par objet, au plus CARDS_SHOWN, puis « … et N
# autres »), ou l'objet du haut lui-même.
const CARDS_SHOWN := 12

# only (0.0.7.31, objet tenu par la souris) : seulement cet objet, en Survie aussi.
func _detail_cards(value: Dictionary, only: bool = false) -> Array:
	var side := roundf(PANEL_SLOT * minf(text_scale, 1.2))
	var result := []
	var stacks := []
	if only or inventory.mode == Inventory.CREATIVE:
		stacks = [value]
	else:
		var kind := _kind_of(value)
		for place in inventory.carried_places():
			var there: Dictionary = inventory.item(place[0], place[1])
			if not there.is_empty() and _kind_of(there) == kind:
				stacks.append(there)
	var hidden := 0
	for there in stacks:
		# 0.0.8.26 : une pile d'objets tous pareils (Créatif : 99) : une seule fiche, avec leur nombre.
		if there.has("pile") and there.pile.size() > 1 and there.pile.all(func(instance): return instance == there.pile[0]):
			result.append(_detail_card(Inventory.flat(there.objet, there.pile[0]), there.pile.size(), side))
		elif there.has("pile"):
			for instance in there.pile:
				if inventory.mode == Inventory.CREATIVE and result.size() >= CARDS_SHOWN:
					hidden += 1
				else:
					result.append(_detail_card(Inventory.flat(there.objet, instance), 1, side))
		elif Inventory.unlimited(there):
			result.append(_detail_card(there, 1, side))
		else:
			result.append(_detail_card({"objet": there.objet}, Inventory.count(there), side))
	if hidden > 0:
		var more := _label("… et %d autres" % hidden, 12)
		more.name = "MoreCards"
		result.append(more)
	return result

# Genre pour les détails de Survie : tous les bois ensemble, tous les cailloux… sinon l'objet lui-même.
static func _kind_of(value: Dictionary) -> String:
	var form: String = Inventory.ITEMS.get(value.get("objet", ""), {}).get("forme", "")
	return form if not form.is_empty() else str(value.get("objet", ""))

func _detail_card(value: Dictionary, amount: int, side: float) -> Control:
	var card := PanelContainer.new()
	card.name = "DetailCard"
	# 0.0.7.30 (demande de l'utilisateur) : plus compactes : marges et image plus petites, le nom en haut, puis deux
	# détails par ligne (le poids toujours en dernier) ; tous les détails, un par ligne, au survol de la carte.
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.22, 0.13, 0.92)
	style.border_color = Color(0.45, 0.8, 0.5, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(4)
	style.content_margin_left = 5
	style.content_margin_right = 7
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(_picture(ItemIcons.for_value(value), roundf(side * 0.6)))
	var lines: Array = Inventory.detail_lines(value)
	if amount > 1:
		lines.insert(1, "Nombre : %d" % amount)
	card.tooltip_text = "\n".join(lines)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var title := _label(lines[0], 12)
	title.name = "Title"
	title.add_theme_color_override("font_color", Color(0.75, 0.95, 0.75))
	column.add_child(title)
	var details := GridContainer.new()
	details.name = "Details"
	details.columns = 2
	details.add_theme_constant_override("h_separation", 10)
	details.add_theme_constant_override("v_separation", 0)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(details)
	for line in lines.slice(1):
		details.add_child(_label(line, 11))
	# 0.0.8.18 (#246) : outil ou tête taillée : sa fiche de fabrication (notes et conseils).
	if Inventory.has_tool_report(value):
		var open_card := Button.new()
		open_card.name = "FicheButton"
		open_card.text = "Fiche de fabrication"
		open_card.focus_mode = Control.FOCUS_NONE
		open_card.add_theme_font_size_override("font_size", 11)
		open_card.pressed.connect(open_tool_card.bind(value))
		column.add_child(open_card)
	return card

# --- 0.0.8.18 (#246, demande de l'utilisateur) : fiche de fabrication d'un outil ---
# Chaque étape avec sa note (bien, moyen, à améliorer, en couleur) et son effet, puis les conseils pour un meilleur outil
# (Inventory.tool_report). Ouverte par le bouton « Fiche de fabrication » des détails (« + » ou D + T) ; Fermer ou Échap.
const RATING_COLORS := {"bien": Color(0.55, 0.9, 0.5), "moyen": Color(1.0, 0.85, 0.4), "à améliorer": Color(1.0, 0.6, 0.4)}
var tool_card: PanelContainer
var tool_card_value: Dictionary = {}

func open_tool_card(value: Dictionary) -> void:
	close_tool_card()
	tool_card_value = value.duplicate(true)
	var report := Inventory.tool_report(value)
	tool_card = PanelContainer.new()
	tool_card.name = "FicheOutil"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.1, 0.23, 0.98)
	style.border_color = Color(0.62, 0.55, 1.0, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(roundf(16 * text_scale))
	tool_card.add_theme_stylebox_override("panel", style)
	tool_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	tool_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tool_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	tool_card.custom_minimum_size = Vector2(roundf(620 * text_scale), 0)
	add_child(tool_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(8 * text_scale))
	tool_card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	top.add_child(_picture(ItemIcons.for_value(value), roundf(48 * text_scale)))
	var title := _label("Fiche : " + Inventory.item_name(value), 18)
	title.name = "Title"
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	top.add_child(title)
	var summary := _label(report.resume, 13)
	summary.name = "Summary"
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(summary)
	var grid := GridContainer.new()
	grid.name = "Steps"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", roundi(14 * text_scale))
	grid.add_theme_constant_override("v_separation", roundi(4 * text_scale))
	column.add_child(grid)
	for heading in ["Étape", "Ici", "Note", "Effet"]:
		var head := _label(heading, 12)
		head.add_theme_color_override("font_color", Color(0.6, 0.85, 0.82))
		grid.add_child(head)
	for step: Array in report.etapes:
		grid.add_child(_label(step[0], 13))
		grid.add_child(_label(step[1], 13))
		var rating := _label(step[2], 13)
		rating.add_theme_color_override("font_color", RATING_COLORS.get(step[2], Color.WHITE))
		grid.add_child(rating)
		var effect := _label(step[3], 12)
		effect.add_theme_color_override("font_color", Color(0.85, 0.84, 0.92))
		grid.add_child(effect)
	var tips_title := _label("Pour un meilleur outil :", 14)
	tips_title.add_theme_color_override("font_color", Color(0.6, 0.85, 0.82))
	column.add_child(tips_title)
	var tips := VBoxContainer.new()
	tips.name = "Tips"
	column.add_child(tips)
	for tip: String in report.conseils:
		var line := _label("• " + tip, 13)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tips.add_child(line)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(close_tool_card)
	column.add_child(close)

func close_tool_card() -> void:
	if is_instance_valid(tool_card):
		tool_card.queue_free()
	tool_card = null
	tool_card_value = {}

# 0.0.9.38 (signalé par l'utilisateur) : comme un objet du catalogue. Avant, un objet « illimité » : le clic droit en posait
# 99 dans la case au lieu d'un seul (la vraie pile de 0.0.8.26 n'avait été faite que pour le catalogue).
func _on_variant(button: int, value: Dictionary) -> void:
	_take_new(button, value)

# Sous-possibilités ouvertes au « + » : fermées dès que la souris quitte la case et ses lignes.
func _watch_more() -> void:
	if more_slot == null:
		return
	if not is_instance_valid(more_slot) or not more_slot.is_visible_in_tree() or (more_slot.item.is_empty() and more_value.is_empty()):
		_close_more()
		return
	_sync_cards()
	if more_sticky or Engine.get_process_frames() - more_frame < 3:
		return
	var area := more_slot.get_global_rect()
	for node in more_nodes:
		if is_instance_valid(node) and node is Control and node.is_visible_in_tree():
			area = area.merge(node.get_global_rect())
	if not area.grow(6.0).has_point(screen.get_global_mouse_position()):
		_close_more()

func _slot_under_mouse() -> Slot:
	var mouse := screen.get_global_mouse_position()
	for slot in _panel_slots():
		if slot.is_visible_in_tree() and not slot.item.is_empty() and slot.get_global_rect().has_point(mouse):
			return slot
	return null

# Détails (D + T, 0.0.7.30 ; D seul avant) : ouvre (ou ferme) les sous-possibilités de la case sous la souris ; Échap
# ferme d'abord ces sous-possibilités. Les combinaisons de deux touches arrivent comme des actions (key_combos.gd).
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	# 0.0.7.31 : glisser l'objet tenu (bouton tenu) : les cases survolées sont choisies ; relâché : posé ou réparti.
	if drag_button != 0:
		if event is InputEventMouseMotion:
			_drag_over(_place_under_mouse(true))
		elif event is InputEventMouseButton and not event.pressed and event.button_index == drag_button:
			_drag_over(_place_under_mouse(true))
			_end_drag()
	if not (event is InputEventKey or event is InputEventAction) or not event.is_pressed() or event.is_echo():
		return
	# 0.0.7.30 (demandes de l'utilisateur) : Jeter (J) dans l'inventaire, en Survie et en Créatif ; Supprimer (D + E,
	# Créatif ; 0.0.7.31 : tout le tas).
	if event.is_action_pressed("throw"):
		throw_key(Controls.throw_all(event))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("delete_item"):
		throw_key(true, true)
		get_viewport().set_input_as_handled()
	# 0.0.8.62 (demande de l'utilisateur) : S + E dans l'inventaire : la case sous la souris reçoit les objets récupérés
	# (de nouveau sur la même case : automatique).
	elif event.is_action_pressed("choose_destination"):
		choose_destination_here()
		get_viewport().set_input_as_handled()
	# 0.0.8.64 (demande de l'utilisateur) : S + H, la souris sur le 2e sac : il va dans la barre du bas (à la place des poches).
	elif event.is_action_pressed("choose_bar_container"):
		choose_bar_container_here()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode == KEY_ESCAPE and is_instance_valid(tool_card):
		close_tool_card()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode == KEY_ESCAPE and more_slot != null:
		_close_more()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("show_details"):
		show_held_details()
		get_viewport().set_input_as_handled()

func choose_bar_container_here() -> void:
	if inventory.mode != Inventory.SURVIVAL:
		_say("En Créatif, toute la barre est libre.")
		return
	var mouse := screen.get_global_mouse_position()
	var over := ""
	for what in ["Poches", "Sac", "Sac 2"]:
		var row: Control = survival_rows.get(what)
		if row != null and row.is_visible_in_tree() and row.get_global_rect().has_point(mouse):
			over = what
	if over == "Sac 2":
		inventory.swap_bag2_bar()
		_say("Dans la barre du bas : le 1er et le 2e sac." if inventory.bag2_in_bar() else "Dans la barre du bas : les poches et le 1er sac.")
	elif over in ["Poches", "Sac"]:
		_say("Déjà dans la barre du bas (cadre orange). Mettez la souris sur l'autre ligne, puis S + H.")
	elif not inventory.bag_worn(1):
		_say("Portez un 2e sac (Équipement) pour le mettre dans la barre du bas, à la place des poches.")
	else:
		_say("Mettez la souris sur la ligne du 2e sac (ou des poches), puis S + H.")

func choose_destination_here() -> void:
	var place := _place_under_mouse(true)
	if place.size() < 2:
		_say("Mettez la souris sur une case, puis S + E : les objets récupérés iront dans cette case.")
		return
	var area: String = place[0]
	var index: int = place[1]
	if inventory.destination() == [area, index]:
		inventory.clear_destination()
	elif inventory.usable(area, index):
		inventory.set_destination(area, index)
	_say("Objets récupérés : %s." % inventory.destination_name())

# 0.0.7.31 (demande de l'utilisateur) : Détails (D + T) : toujours l'objet en main : celui tenu par la souris s'il y en a
# un, sinon celui de la case en main ; D + T de nouveau (ou Échap) referme.
func show_held_details() -> void:
	if more_slot != null:
		_close_more()
		return
	var hand := _hand_slot()
	if hand == null:
		return
	if not cursor_item.is_empty():
		_open_more(hand, true, cursor_item)
	elif hand.item.is_empty():
		_say("Rien en main.")
	else:
		_open_more(hand, true)

# Case de l'écran d'inventaire de l'objet en main (objet lourd à deux mains : sa case).
func _hand_slot() -> Slot:
	var index: int = inventory.selected()
	var heavy: int = inventory.two_handed()
	if heavy >= 0 and index in Inventory.HANDS:
		index = heavy
	return _slot_for(["bar", index])
