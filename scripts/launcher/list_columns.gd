extends Container
# Une liste en colonnes (OrbMeka Bureau 0.4, #500, demande de l'utilisateur) : deux d'habitude ; trois seulement si tout y tient vraiment ; une ligne entière pour ce qui
# a un nom trop long ou trop de choses à dire. Une fenêtre trop étroite : une seule colonne. L'ordre se lit de gauche à droite, puis en dessous.
# Chaque enfant dit ce qu'il lui faut (set_meta) :
# - « needs » : un Callable qui rend la largeur où tout se lit, sans rien couper ; absent : toujours une ligne entière ;
# - « indent » : décalé vers la droite, pour ce qui est dans un dossier. Une autre ligne commence quand il change.
const MOST := 3
const GAP := 8.0
var row_gap := 6.0
# Combien de colonnes en ce moment.
var columns := 1
var _tall := 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_place()
	elif what == NOTIFICATION_THEME_CHANGED:
		queue_sort()

func _get_minimum_size() -> Vector2:
	return Vector2(0.0, _tall)

static func needs_of(node: Control) -> float:
	return node.get_meta("needs").call() if node.has_meta("needs") else INF

func _shown() -> Array:
	return get_children().filter(func(node: Node) -> bool: return node is Control and node.visible and not node.is_set_as_top_level())

static func width_in(whole: float, indent: float, count: int) -> float:
	return (whole - indent - GAP * (count - 1)) / count

# Trois : tout ce qui n'a pas de ligne à lui y tient. Deux : au moins deux choses y tiennent, sinon la liste n'aurait qu'un trou à côté de chacune.
func _count_for(nodes: Array, needs: Array) -> int:
	var some := range(nodes.size()).filter(func(index: int) -> bool: return needs[index] < INF)
	var fits := func(count: int) -> int: return some.filter(func(index: int) -> bool: return needs[index] <= width_in(size.x, nodes[index].get_meta("indent", 0.0), count)).size()
	if some.size() >= MOST and fits.call(MOST) == some.size():
		return MOST
	return 2 if fits.call(2) >= 2 else 1

func _place() -> void:
	var nodes := _shown()
	var needs := nodes.map(needs_of)
	columns = _count_for(nodes, needs)
	# Par lignes : [[enfants], décalage, largeur].
	var lines := []
	for index in range(nodes.size()):
		var indent: float = nodes[index].get_meta("indent", 0.0)
		var wide := width_in(size.x, indent, columns)
		if columns == 1 or needs[index] > wide:
			lines.append([[nodes[index]], indent, size.x - indent, true])
		elif lines.is_empty() or lines[-1][3] or lines[-1][0].size() == columns or lines[-1][1] != indent:
			lines.append([[nodes[index]], indent, wide, false])
		else:
			lines[-1][0].append(nodes[index])
	var at := 0.0
	for line: Array in lines:
		var tall := 0.0
		for node: Control in line[0]:
			# Un texte sur plusieurs lignes ne connaît sa hauteur qu'une fois sa largeur donnée.
			if not is_equal_approx(node.size.x, line[2]):
				node.size.x = line[2]
			tall = maxf(tall, node.get_combined_minimum_size().y)
		for index in range(line[0].size()):
			fit_child_in_rect(line[0][index], Rect2(line[1] + index * (line[2] + GAP), at, line[2], tall))
		at += tall + row_gap
	at = maxf(0.0, at - row_gap)
	if not is_equal_approx(at, _tall):
		_tall = at
		update_minimum_size()

# La largeur d'un texte d'une ligne, en entier.
static func text_width(label: Label) -> float:
	return 0.0 if not label.visible else label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
