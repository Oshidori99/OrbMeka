# OrbMeka 0.1.2.6 (#370) : images du panneau du pinceau (Alt + B), tout original. Même studio, mêmes formes et mêmes couleurs que
# generer_images_touches.py, lu tel quel sans refaire ses images ; caillou : le modèle du jeu (modeles/caillou_3.glb).
# Règles : lisible à 48 points sur fond sombre et clair ; jamais de main (elle devrait suivre la couleur de peau) ; jamais un cube de
# terre couvert d'herbe (la terre est nue) ; l'intérieur creusé est jaune, la terre brune.
# Résultat : assets/ui/menus/pinceau_<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_pinceau.py
# Seulement certaines images : ajouter  -- cube pave
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_touches = open(os.path.join(_dossier, "generer_images_touches.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _touches, "generer_images_touches.py doit garder sa liste « ORDRE = [ »"
exec(compile(_touches[:_touches.index("\nORDRE = [")], "generer_images_touches.py", "exec"))


# --- Formes de ces images ---

FORM = "creme"  # la forme du pinceau, quand on règle sa place


def block(name, low, high, color, bevel=0.05):
    """Un bloc droit, d'un coin à l'autre (repère du monde : x à droite, y au fond, z en haut)."""
    return plate(name, STANDING, [(low[0], low[2]), (high[0], low[2]), (high[0], high[2]), (low[0], high[2])], -high[1], high[1] - low[1], color, bevel)


def carve(solid, cutter, inside="jaune"):
    """Creuse « solid » avec « cutter » ; les faces creusées prennent la couleur « inside »."""
    bevel = solid.modifiers[0].width
    solid.modifiers.clear()
    solid.data.materials.append(ton(inside))
    cutter.modifiers.clear()
    assign(cutter, ton(inside))
    cut = solid.modifiers.new("Creuse", "BOOLEAN")
    cut.operation = "DIFFERENCE"
    cut.object = cutter
    if hasattr(cut, "material_mode"):
        cut.material_mode = "TRANSFER"
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(solid.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    solid.modifiers.clear()
    solid.data = mesh
    bpy.data.objects.remove(cutter, do_unlink=True)
    edges = solid.modifiers.new("Arrondi", "BEVEL")
    edges.width = bevel * 0.7
    edges.segments = 2
    return solid


def double_arrow(half, shaft=0.13, head=0.34, length=0.36):
    """Contour d'une flèche à deux pointes, couchée, de -half à half."""
    right = [(half - length, -shaft), (half - length, -head), (half, 0.0), (half - length, head), (half - length, shaft)]
    return right + [(-x, -y) for x, y in right]


def spark(name, frame, x, y, size, z, color):
    """Une étincelle à quatre branches."""
    points = []
    for k in range(8):
        a, r = math.radians(90 + k * 45), size * (0.3 if k % 2 else 1.0)
        points.append((x + math.cos(a) * r, y + math.sin(a) * r))
    plate(name, frame, points, z, 0.14, color, 0.02)


def flower(frame, x, bottom, top, size):
    """Une fleur de lin : tige, deux feuilles, cinq pétales bleus."""
    stem = assign(tube("Tige", [(x, bottom, 0.0), (x + 0.04, (bottom + top) / 2, 0.0), (x, top, 0.0)], 0.085 * size, sides=14), ton("vert"))
    stem.matrix_world = frame
    middle = bottom + (top - bottom) * 0.32
    for side in (-1, 1):
        plate("Feuille%d" % side, frame, oval(x + side * 0.36 * size, middle + (0.16 + 0.1 * side) * size, 0.4 * size, 0.15 * size, side * 38), -0.05, 0.12, "vert", 0.04)
    for k in range(5):
        a = 90 + k * 72
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        plate("Petale%d" % k, frame, oval(x + c * 0.33 * size, top + s * 0.33 * size, 0.3 * size, 0.23 * size, a), 0.02 + 0.01 * k, 0.12, "ciel", 0.04)
    ball("Coeur", frame, x, top, 0.16, 0.16 * size, "jaune")


# --- Quoi faire ---

def img_auto():
    # Une baguette : le pinceau choisit tout seul.
    frame = facing()
    plate("Baguette", frame, pill(-0.85, -0.95, 0.12, 0.1, 0.13), 0.0, 0.24, "blanc", 0.05)
    plate("Manche", frame, pill(-0.85, -0.95, -0.48, -0.55, 0.16), -0.02, 0.3, "turquoise", 0.05)
    points = [(0.3 + math.cos(math.radians(80 + k * 36)) * (0.32 if k % 2 else 0.72), 0.3 + math.sin(math.radians(80 + k * 36)) * (0.32 if k % 2 else 0.72)) for k in range(10)]
    plate("Etoile", frame, points, 0.05, 0.3, "jaune", 0.06)
    spark("Etincelle1", frame, -0.66, 0.68, 0.36, 0.05, "orange")
    spark("Etincelle2", frame, 0.78, -0.62, 0.32, 0.05, "orange")


def img_materiaux():
    mound = assign(heap("Tas", 1.05, 1.2, 7), ton("cuir"))
    for vert in mound.data.vertices:
        # Plus pointu que le tas des menus : on reconnaît la terre versée.
        near = min(1.0, math.hypot(vert.co.x, vert.co.y) / 1.05)
        vert.co.z *= max(1.0 - near, 0.0) ** 0.35
    mound.location = (-0.35, 0.1, 0.0)
    stone = blob("Pierre", 0.62, 12, squash=(1.0, 0.85, 0.95), rough=0.35, subdiv=1)
    for poly in stone.data.polygons:
        poly.use_smooth = False
    assign(stone, ton("acier")).location = (0.7, -0.6, 0.48)
    for index, (x, y, size) in enumerate([(-0.75, -1.05, 0.17), (-0.2, -1.2, 0.13)]):
        crumb = assign(blob("Miette%d" % index, size, 40 + index), ton("cuir"))
        crumb.location = (x, y, size * 0.8)


def img_objets():
    plate("Sol", Matrix.Identity(4), oval(0.0, 0.0, 1.3, 1.15), -0.16, 0.16, "vert", 0.05)
    stone = pebble("Caillou", 3, 1.05, ton("acier"))
    stone.data.transform(Matrix.Rotation(math.radians(90.0), 4, "X"))
    stone.location = (0.5, -0.4, 0.34)
    assign(tube("Baton", [(-1.25, -0.6, 0.17), (-0.3, 0.2, 0.19), (0.6, 0.95, 0.17)], 0.17, 0.13, sides=14), ton("cuir"))
    assign(tube("Rameau", [(-0.55, 0.0, 0.18), (-0.62, 0.4, 0.4), (-0.6, 0.62, 0.78)], 0.11, 0.07, sides=12), ton("cuir"))


def img_transformations():
    frame = facing()
    flower(frame, -0.62, -0.95, 0.55, 1.05)
    # Les fibres : une petite botte claire, nouée au milieu.
    for k in range(5):
        lean = (k - 2) * 0.17
        strand = assign(tube("Fibre%d" % k, curve_points((0.62 + lean * 1.35, -1.05, 0.0), (0.62 + lean * 1.2, 0.12, 0.0), (-lean * 0.8, 0.0, 0.0), 14), 0.085, sides=12), ton("creme"))
        strand.matrix_world = frame
    plate("Noeud", frame, box(0.62, -0.46, 0.5, 0.17), -0.12, 0.26, "terre", 0.04)
    path = arc(0.12, 0.28, 0.62, 118, 25, 16)
    plate("Trajet", frame, path + [(0.12 + (x - 0.12) * 0.68, 0.28 + (y - 0.28) * 0.68) for x, y in reversed(path)], 0.1, 0.18, "orange", 0.03)
    plate("Pointe", frame @ Matrix.Translation((0.64, 0.5, 0.0)) @ Matrix.Rotation(math.radians(-165.0), 4, "Z"), [(-0.27, 0.0), (0.27, 0.0), (0.0, 0.36)], 0.1, 0.2, "orange", 0.03)


def img_originaux():
    frame = facing()
    flower(frame, 0.0, -0.35, 0.72, 1.45)
    ball("Motte", frame, 0.0, -0.5, 0.0, (0.4, 0.24, 0.32), "cuir")
    for k, (x, y) in enumerate([(-0.62, -1.0), (-0.25, -1.2), (0.2, -1.22), (0.6, -0.98)]):
        root = assign(tube("Racine%d" % k, curve_points((x * 0.35, -0.6, 0.12), (x, y, 0.1), (x * 0.2, 0.05, 0.0), 10), 0.085, 0.035, sides=12), ton("creme"))
        root.matrix_world = frame


# --- Récupérer ou jeter : le même caillou ---

def img_recuperer():
    frame = facing()
    stone = pebble("Caillou", 3, 0.95, ton("acier"))
    stone.matrix_world = frame @ Matrix.Translation((0.0, 0.62, 0.05))
    plate("Dos", frame, box(0.0, 0.3, 1.66, 0.3), -0.2, 0.1, "bleu", 0.03)
    plate("Poche", frame, [(-0.85, 0.36), (0.85, 0.36), (0.82, -0.65), (0.0, -1.2), (-0.82, -0.65)], 0.3, 0.2, "bleu", 0.06)
    plate("Ourlet", frame, box(0.0, 0.26, 1.74, 0.24), 0.46, 0.1, "ciel", 0.03)
    plate("Fleche", frame, arrow_up(0.0, 0.02, -0.92, 0.17, 0.44, 0.46), 0.5, 0.14, "jaune", 0.03)


def img_jeter():
    frame = facing()
    plate("Sol", frame, box(0.0, -0.95, 2.1, 0.26), -0.2, 0.7, "vert", 0.05)
    stone = pebble("Caillou", 3, 0.95, ton("acier"))
    stone.matrix_world = frame @ Matrix.Translation((0.0, -0.44, 0.2))
    plate("Fleche", frame, arrow_up(0.0, 1.05, 0.12, 0.19, 0.48, 0.48), 0.1, 0.24, "orange", 0.05)


# --- Formes : un bloc de terre nue, coupé ; l'intérieur creusé en jaune ---

def img_cube():
    # Le cube creusé, sorti de son trou : trois côtés égaux.
    earth = block("Terre", (-1.0, -0.8, 0.0), (1.0, 0.6, 0.7), "cuir")
    carve(earth, block("Trou", (-0.55, -1.0, 0.12), (0.55, 0.3, 1.4), "terre"), "terre")
    block("Cube", (-0.55, -0.8, 0.98), (0.55, 0.3, 2.08), "jaune", 0.07)


def img_defaut():
    # « Par défaut » : une seule sous-cellule, un petit cube posé, rien d'autre.
    plate("Sol", STANDING, [(-1.0, 0.0), (1.0, 0.0), (1.0, 0.16), (-1.0, 0.16)], -0.75, 1.5, "cuir", 0.06)
    block("Cube", (-0.5, -0.5, 0.16), (0.5, 0.5, 1.16), "jaune", 0.07)


def img_survie():
    # Le cœur de la Survie (generer_images_reglages.py), devant la forme du pinceau.
    block("Cube", (-0.95, -0.2, 0.0), (0.55, 1.0, 1.5), "jaune", 0.07)
    frame = facing() @ Matrix.Translation((0.42, -0.42, 0.75))
    points = []
    for k in range(64):
        t = math.tau * k / 64
        points.append((0.72 * math.sin(t) ** 3, 0.72 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16.0))
    plate("Coeur", frame, points, 0.0, 0.34, "rouge", 0.1)


def img_pave():
    # Le pavé, sorti de son trou : long, plat, trois côtés différents.
    earth = block("Terre", (-1.5, -0.8, 0.0), (1.5, 0.6, 0.62), "cuir")
    carve(earth, block("Trou", (-1.15, -1.0, 0.16), (1.15, 0.05, 1.4), "terre"), "terre")
    block("Pave", (-1.15, -0.8, 0.98), (1.15, 0.05, 1.44), "jaune", 0.07)


def stairs(up, color):
    """Le bloc coupé par le milieu : trois marches qui montent ou qui descendent vers la droite, le mur du fond derrière."""
    wide, high, count = 1.2, 1.9, 3
    earth = block("Terre", (-wide, -0.6, 0.0), (wide, 0.7, high), "cuir")
    run = 2.0 * wide / count if up else (2.0 * wide - 0.2) / count
    points = []
    for k in range(count):
        level = 0.22 + (k if up else count - 1 - k) * 0.48
        left = -wide - 0.2 if k == 0 else -wide + k * run
        right = wide + 0.2 if up and k == count - 1 else -wide + (k + 1) * run
        points += [(left, level), (right, level)]
    points += [(points[-1][0], high + 0.3), (points[0][0], high + 0.3)]
    carve(earth, plate("Vide", STANDING, points, -0.35, 1.2, "jaune"))
    for poly in earth.data.polygons:
        # Le mur du fond reste brun : la flèche s'y voit mieux.
        if poly.normal.z > 0.9:
            poly.material_index = 0
    side = 1 if up else -1
    slope = STANDING @ Matrix.Translation((-0.3 * side, 1.3, -0.25)) @ Matrix.Rotation(math.radians(-55.0 * side - (0 if up else 180)), 4, "Z")
    plate("Fleche", slope, arrow_up(0.0, -0.72, 0.82, 0.19, 0.5, 0.52), 0.0, 0.2, color, 0.04)


def img_escalier_monte():
    stairs(True, "vert")


def img_escalier_descend():
    stairs(False, "turquoise")


# --- Dimensions : le même bloc, une double flèche sur la dimension ---

# Tourné pour montrer autant la face que le côté.
TURNED = Matrix.Rotation(math.radians(-17.0), 4, "Z")
SIDE = Matrix.Rotation(math.radians(90.0), 4, "Z") @ STANDING  # la face de droite : x du repère vers le fond


def measure(face, half, color, across=0.0, height=0.75, upright=False):
    """La double flèche, posée sur une face (à « across » du milieu du bloc)."""
    frame = face @ Matrix.Translation((0.0, height, across)) @ Matrix.Rotation(math.radians(90.0 if upright else 0.0), 4, "Z")
    arrow_shape = plate("Fleche", frame, double_arrow(half, 0.2, 0.54, 0.46), 0.0, 0.12, color, 0.04)
    if face is SIDE:
        assign(arrow_shape, mat_glow("Vif_" + color, TONS[color]))  # ce côté est à l'ombre


def img_largeur():
    block("Bloc", (-0.8, -0.8, 0.0), (0.8, 0.8, 1.5), "cuir", 0.07)
    measure(STANDING, 0.76, "turquoise", 0.8)
    turn_all()


def img_hauteur():
    block("Bloc", (-0.8, -0.8, 0.0), (0.8, 0.8, 1.5), "cuir", 0.07)
    measure(STANDING, 0.72, "vert", 0.8, upright=True)
    turn_all()


def img_profondeur():
    block("Bloc", (-0.8, -0.8, 0.0), (0.8, 0.8, 1.5), "cuir", 0.07)
    measure(SIDE, 0.76, "jaune", 0.8)
    turn_all()


def img_cote():
    # Le réglage du cube : les trois dimensions à la fois, aux couleurs des trois autres.
    block("Bloc", (-0.8, -0.8, 0.0), (0.8, 0.8, 1.6), "cuir", 0.07)
    corner = Vector((0.84, -0.84, 1.64))
    for way, color in [((-1, 0, 0), "turquoise"), ((0, 1, 0), "jaune"), ((0, 0, -1), "vert")]:
        straight(corner, corner + Vector(way) * 1.68, 0.21, color)
    place(ball("Coin", Matrix.Identity(4), 0.0, 0.0, 0.0, 0.19, "blanc"), corner)
    turn_all()


def img_reste():
    # Tout ce qui reste : une flèche jusqu'au mur, et la rangée remplie jusqu'à lui. Affichée très petite (38 points).
    frame = facing(0.12, 0.12)
    plate("Mur", frame, box(0.96, 0.0, 0.36, 2.1), -0.1, 0.5, "blanc", 0.06)
    turn = frame @ Matrix.Translation((0.0, 0.5, 0.0)) @ Matrix.Rotation(math.radians(-90.0), 4, "Z")
    plate("Fleche", turn, arrow_up(0.0, -1.1, 0.72, 0.21, 0.54, 0.62), 0.0, 0.26, "orange", 0.05)
    for k in range(3):
        plate("Cube%d" % k, frame, box(-0.83 + k * 0.62, -0.7, 0.54, 0.6), -0.05, 0.4, "jaune", 0.07)


def straight(start, end, width, color):
    """Une flèche ronde et droite, de start à end."""
    return assign(arrow("Fleche", start, end, width), ton(color))


def turn_all():
    bpy.context.view_layer.update()
    for each in bpy.context.scene.objects:
        if each.get("sujet"):
            each.matrix_world = TURNED @ each.matrix_world


# --- Place de la forme : claire ; le bloc visé : brun ---

def shifted(way):
    """La forme glissée d'un cran depuis le bloc visé."""
    step = Vector(way) * 1.7
    for name, at, color in [("Vise", Vector((0.0, 0.0, 0.0)), "cuir"), ("Forme", step, FORM)]:
        rounded_box(name, (1.0, 1.0, 1.0), 0.09, ton(color)).location = at


def slide(face, across, color, upright=False):
    frame = face @ Matrix.Translation((0.0, 0.0, across)) @ Matrix.Rotation(math.radians(0.0 if upright else -90.0), 4, "Z")
    made = plate("Fleche", frame, arrow_up(0.0, -0.15, 1.75, 0.19, 0.48, 0.55), 0.0, 0.16, color, 0.04)
    if face is SIDE:
        assign(made, mat_glow("Vif_" + color, TONS[color]))


def img_decaler_cote():
    shifted((1, 0, 0))
    slide(STANDING, 0.5, "turquoise")
    turn_all()


def img_decaler_hauteur():
    shifted((0, 0, 0.82))
    slide(STANDING, 0.5, "vert", upright=True)
    turn_all()


def img_decaler_avant():
    shifted((0, 1, 0))
    slide(SIDE, 0.5, "jaune")
    turn_all()


def ribbon_arrow(path, shaft, head, length):
    """Contour d'une flèche qui suit « path »."""
    sides = ([], [])
    for k, (x, y) in enumerate(path):
        ax, ay = path[max(k - 1, 0)]
        bx, by = path[min(k + 1, len(path) - 1)]
        size = math.hypot(bx - ax, by - ay)
        dx, dy = (bx - ax) / size, (by - ay) / size
        sides[0].append((x + dy * shaft, y - dx * shaft))
        sides[1].append((x - dy * shaft, y + dx * shaft))
    point = [(x + dy * head, y - dx * head), (x + dx * length, y + dy * length), (x - dy * head, y + dx * head)]
    return sides[0] + point + sides[1][::-1]


def quarter(turned, tilt, color, flip):
    """Un quart de tour : la forme, et la flèche qui part devant elle puis tourne ; « turned » et « flip » : de quel côté."""
    path = [(0.0, -0.75), (0.0, 0.1)] + arc(-0.55, 0.1, 0.55, 0, 90, 16)[1:]
    place_of = (lambda x, y: (y, x * flip)) if turned else (lambda x, y: (x * flip, y))
    frame = facing(0.15, tilt)
    points = [place_of(x, y) for x, y in ribbon_arrow(path, 0.21, 0.52, 0.68)]
    plate("Fleche", frame, points, 0.0, 0.24, color, 0.05)
    x, y = place_of(0.0, -0.8)
    rounded_box("Forme", (0.72, 0.72, 0.72), 0.07, ton(FORM)).location = frame @ Vector((x, y, 0.12))


def img_tourner_gauche():
    quarter(False, 0.55, "orange", 1)


def img_tourner_droite():
    quarter(False, 0.55, "orange", -1)


def img_tourner_haut():
    quarter(True, 0.0, "bleu", -1)


def img_tourner_bas():
    quarter(True, 0.0, "bleu", 1)


def img_pieds():
    # Une botte et la forme, sur le même sol ; le trait jaune est au niveau des pieds.
    block("Sol", (-1.35, -0.6, -0.45), (1.35, 0.6, 0.0), "cuir")
    block("Niveau", (-1.42, -0.68, -0.1), (1.42, -0.56, 0.06), "jaune", 0.02)
    boot = [(-1.1, 0.0), (0.12, 0.0), (0.14, 0.24), (-0.05, 0.42), (-0.42, 0.55), (-0.48, 1.2), (-1.08, 1.2)]
    plate("Botte", STANDING, boot, -0.25, 0.5, "rouge", 0.09)
    plate("Semelle", STANDING, box(-0.48, 0.09, 1.28, 0.18), -0.3, 0.6, "encre", 0.03)
    block("Forme", (0.36, -0.42, 0.02), (1.24, 0.42, 0.9), FORM, 0.07)


def eye(frame):
    lens = arc(0.0, -0.62, 1.22, 149.5, 30.5, 24) + arc(0.0, 0.62, 1.22, -30.5, -149.5, 24)
    plate("Oeil", frame, lens, 0.0, 0.2, "blanc", 0.05)
    plate("Iris", frame, oval(0.0, 0.0, 0.46, 0.46), 0.2, 0.05, "turquoise", 0.0)
    plate("Pupille", frame, oval(0.0, 0.0, 0.23, 0.23), 0.25, 0.03, "encre", 0.0)


def img_regard():
    frame = facing(0.1, 0.05)
    eye(frame @ Matrix.Translation((-0.45, 0.62, 0.0)) @ Matrix.Scale(0.85, 4))
    plate("Fleche", frame @ Matrix.Translation((-0.35, 0.1, 0.1)) @ Matrix.Rotation(math.radians(-135.0), 4, "Z"), arrow_up(0.0, 0.0, 0.85, 0.16, 0.42, 0.44), 0.0, 0.2, "orange", 0.04)
    rounded_box("Forme", (0.95, 0.95, 0.95), 0.08, ton(FORM)).location = frame @ Vector((0.72, -0.85, 0.0))


def img_remettre():
    frame = facing(0.1, 0.05)
    plate("Fleche", frame, ribbon_arrow(arc(0.0, 0.0, 0.92, 125, 400, 48), 0.19, 0.46, 0.55), 0.0, 0.24, "orange", 0.05)
    rounded_box("Forme", (0.72, 0.72, 0.72), 0.07, ton(FORM)).location = frame @ Vector((0.0, 0.0, 0.1))


def img_figer():
    # La forme sous cadenas : elle ne bouge plus.
    frame = facing(0.1, 0.05)
    rounded_box("Forme", (1.35, 1.35, 1.35), 0.1, ton(FORM)).location = frame @ Vector((-0.3, 0.3, -0.4))
    lock = frame @ Matrix.Translation((0.5, -0.62, 0.75))
    plate("Anse", lock, [(0.47, 0.1)] + arc(0.0, 0.42, 0.47, 0, 180, 24) + [(-0.47, 0.1), (-0.25, 0.1)] + arc(0.0, 0.42, 0.25, 180, 0, 24) + [(0.25, 0.1)], 0.06, 0.18, "acier", 0.04)
    plate("Cadenas", lock, box(0.0, -0.2, 1.24, 0.92), 0.0, 0.32, "orange", 0.09)
    plate("Trou", lock, oval(0.0, -0.12, 0.13, 0.13), 0.32, 0.03, "encre", 0.0)
    plate("Fente", lock, box(0.0, -0.32, 0.12, 0.3), 0.32, 0.03, "encre", 0.0)


def img_inverser():
    # Deux flèches qui s'échangent : le départ et l'arrivée.
    frame = facing(0.1, 0.05)
    for name, way, color in [("Aller", 1, "orange"), ("Retour", -1, "turquoise")]:
        path = [(-1.0 * way, 0.12 * way), (-1.0 * way, 0.3 * way)] + arc(-0.7 * way, 0.3 * way, 0.3, 180 if way > 0 else 0, 90 if way > 0 else -90, 10)[1:] + [(0.42 * way, 0.6 * way)]
        plate(name, frame, ribbon_arrow(path, 0.2, 0.48, 0.62), 0.0, 0.24, color, 0.05)


def img_souris_coins():
    # Clic gauche tenu (seul bouton en couleur), glissé d'un coin jusqu'au coin d'en face.
    img_souris()
    plain = facing(0.2, 0.2)
    frame = facing(0.1, 0.1)
    small = frame @ Matrix.Translation((0.68, -0.62, 0.45)) @ Matrix.Scale(0.62, 4) @ plain.inverted()
    for each in bpy.context.scene.objects:
        if each.get("sujet"):
            each.matrix_world = small @ each.matrix_world
            for name, color in [("Bouton1", "blanc"), ("Molette", "encre")]:
                if each.name.startswith(name):
                    assign(each, ton(color))
    plate("Forme", frame, box(-0.2, 0.3, 1.9, 1.35), 0.0, 0.2, FORM, 0.05)
    for x, y in [(-1.15, -0.37), (0.75, 0.97)]:
        ball("Coin", frame, x, y, 0.15, 0.27, "turquoise")
    slope = frame @ Matrix.Translation((-1.15, -0.37, 0.2)) @ Matrix.Rotation(math.atan2(1.34, 1.9) - math.pi / 2, 4, "Z")
    plate("Glisse", slope, arrow_up(0.0, 0.34, 2.02, 0.13, 0.38, 0.46), 0.0, 0.14, "orange", 0.03)


def img_souris_placer():
    # Clic gauche tenu : la forme entière glisse d'une place (en creux, sombre) à une autre.
    img_souris()
    small = facing(0.1, 0.1) @ Matrix.Translation((0.8, -0.86, 0.45)) @ Matrix.Scale(0.62, 4) @ facing(0.2, 0.2).inverted()
    for each in bpy.context.scene.objects:
        if each.get("sujet"):
            each.matrix_world = small @ each.matrix_world
            for name, color in [("Bouton1", "blanc"), ("Molette", "encre")]:
                if each.name.startswith(name):
                    assign(each, ton(color))
    frame = facing(0.1, 0.1)
    for x, y, half in [(-0.98, -0.62, 0.36)]:
        for sx, sy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            for long, tall in [(0.3, 0.1), (0.1, 0.3)]:
                plate("Avant", frame, box(x + sx * (half - long / 2 + 0.05), y + sy * (half - tall / 2 + 0.05), long, tall), 0.0, 0.12, "turquoise", 0.02)
    rounded_box("Forme", (1.0, 1.0, 1.0), 0.08, ton(FORM)).location = frame @ Vector((0.62, 0.72, 0.0))
    slope = frame @ Matrix.Translation((-0.92, -0.58, 0.3)) @ Matrix.Rotation(math.atan2(1.0, 1.15) - math.pi / 2, 4, "Z")
    plate("Glisse", slope, arrow_up(0.0, 0.0, 1.25, 0.14, 0.4, 0.46), 0.0, 0.16, "orange", 0.03)


def img_souris_sens():
    # Clic gauche tenu, glissé vers là où la forme doit partir : elle pivote sur son bout (même souris que « souris_coins »).
    img_souris()
    small = facing(0.1, 0.1) @ Matrix.Translation((0.8, -0.86, 0.45)) @ Matrix.Scale(0.62, 4) @ facing(0.2, 0.2).inverted()
    for each in bpy.context.scene.objects:
        if each.get("sujet"):
            each.matrix_world = small @ each.matrix_world
            for name, color in [("Bouton1", "blanc"), ("Molette", "encre")]:
                if each.name.startswith(name):
                    assign(each, ton(color))
    pivot = facing(0.1, 0.1) @ Matrix.Translation((-0.6, -1.0, 0.0))
    plate("Forme", pivot @ Matrix.Rotation(math.radians(30.0), 4, "Z"), box(0.0, 0.78, 0.62, 2.0), 0.0, 0.5, FORM, 0.07)
    ball("Pivot", pivot, 0.0, 0.0, 0.5, 0.17, "encre")
    plate("Fleche", pivot, ribbon_arrow(arc(0.0, 0.0, 1.9, 104, 56, 24), 0.2, 0.5, 0.6), 0.1, 0.24, "turquoise", 0.05)


# --- Même matière, ou tout ---

def two_matters(*taken):
    """Un bloc de terre et un bloc de pierre ; une coche verte sur chaque matière prise."""
    for color, x, z in [("cuir", -0.52, 1.0), ("acier", 0.52, 0.0)]:
        rounded_box("Bloc" + color, (1.15, 1.15, 1.15), 0.1, ton(color)).location = (x, 0.0, z)
        if color not in taken:
            continue
        badge = Matrix.Translation((x, 0.0, z)) @ facing(0.0, 0.0) @ Matrix.Translation((-0.42, -0.3, 1.0))
        plate("Pastille", badge, oval(0.0, 0.0, 0.46, 0.46), 0.0, 0.12, "vert", 0.04)
        plate("Coche", badge, [(-0.27, 0.0), (-0.16, 0.11), (-0.06, 0.01), (0.18, 0.25), (0.29, 0.14), (-0.06, -0.22)], 0.12, 0.05, "blanc", 0.0)


def img_meme_matiere():
    two_matters("cuir")


def img_tout():
    two_matters("cuir", "acier")


# --- Les pinceaux du joueur ---

def badge_plus(frame, x, y, z):
    plate("Pastille", frame, oval(x, y, 0.56, 0.56), z, 0.16, "vert", 0.05)
    for width, height in [(0.72, 0.22), (0.22, 0.72)]:
        plate("Plus", frame, box(x, y, width, height), z + 0.16, 0.06, "blanc", 0.0)


def img_garder(color="orange"):
    frame = facing()
    plate("Signet", frame, [(-0.72, 1.05), (0.52, 1.05), (0.52, -1.05), (-0.1, -0.5), (-0.72, -1.05)], 0.0, 0.2, color, 0.06)
    badge_plus(frame, 0.5, -0.42, 0.16)


def img_garder_temporaire():
    # Le même signet, en gris.
    img_garder("acier")


def img_temporaire():
    # Le pinceau du joueur, avec une horloge à la place de l'étiquette.
    img_pinceau()
    clock(0.42, -0.5, 0.62)


def clock(x, y, r, color="acier"):
    frame = facing()
    plate("Horloge", frame, oval(x, y, r, r), 0.3, 0.16, color, 0.04)
    plate("Cadran", frame, oval(x, y, r * 0.76, r * 0.76), 0.46, 0.03, "blanc", 0.0)
    for points in ([(0.0, 0.0), (0.0, r * 0.5)], [(0.0, 0.0), (r * 0.38, -r * 0.18)]):
        (ax, ay), (bx, by) = points
        length = math.hypot(bx - ax, by - ay)
        nx, ny = -(by - ay) / length * r * 0.075, (bx - ax) / length * r * 0.075
        plate("Aiguille", frame, [(x + ax + nx, y + ay + ny), (x + bx + nx, y + by + ny), (x + bx - nx, y + by - ny), (x + ax - nx, y + ay - ny)], 0.49, 0.04, "encre", 0.0)


def img_duree():
    clock(0.0, 0.0, 1.05, "ciel")


def img_duree_jamais():
    # Pas de durée : l'horloge barrée.
    clock(0.0, 0.0, 1.05)
    plate("Barre", facing() @ Matrix.Rotation(math.radians(45.0), 4, "Z"), box(0.0, 0.0, 2.5, 0.26), 0.56, 0.12, "rouge", 0.04)


def img_reglages():
    # L'engrenage.
    teeth, low, high = 8, 0.76, 1.1
    points = [(math.cos((t + part) / teeth * math.tau) * r, math.sin((t + part) / teeth * math.tau) * r)
              for t in range(teeth) for part, r in [(0.0, low), (0.16, low), (0.27, high), (0.73, high), (0.84, low)]]
    plate("Engrenage", facing(), points, 0.0, 0.3, "acier", 0.05)
    plate("Trou", facing(), oval(0.0, 0.0, 0.36, 0.36), 0.3, 0.03, "encre", 0.0)


def img_perso():
    img_pinceau()
    frame = facing()
    tag = frame @ Matrix.Translation((0.55, -0.55, 0.3)) @ Matrix.Rotation(math.radians(-14.0), 4, "Z")
    plate("Etiquette", tag, [(-0.45, -0.62), (0.45, -0.62), (0.45, 0.28), (0.2, 0.56), (-0.2, 0.56), (-0.45, 0.28)], 0.0, 0.12, "blanc", 0.04)
    plate("Trou", tag, oval(0.0, 0.32, 0.1, 0.1), 0.12, 0.02, "encre", 0.0)
    for y, width in [(-0.02, 0.6), (-0.32, 0.6)]:
        plate("Ligne", tag, box(0.0, y, width, 0.15), 0.12, 0.03, "rouge", 0.0)


def img_renommer():
    # Un gros crayon qui écrit sur une étiquette couchée et bleue (celle de « perso » est debout et blanche).
    frame = facing()
    plate("Etiquette", frame, [(-1.2, -0.62), (-0.88, -1.08), (1.05, -1.08), (1.05, -0.16), (-0.88, -0.16)], 0.0, 0.14, "ciel", 0.05)
    plate("Trou", frame, oval(-0.86, -0.62, 0.1, 0.1), 0.14, 0.02, "encre", 0.0)
    wave = assign(tube("Trait", [(-0.55 + 0.75 * k / 24, -0.64 + 0.13 * math.sin(k / 24 * math.tau * 1.5), 0.17) for k in range(25)], 0.055, sides=10), ton("encre"))
    wave.matrix_world = frame
    pencil = frame @ Matrix.Translation((0.22, -0.7, 0.2)) @ Matrix.Rotation(math.radians(-27.0), 4, "Z")
    plate("Bois", pencil, [(0.0, 0.0), (0.25, 0.52), (-0.25, 0.52)], 0.0, 0.3, "creme", 0.02)
    plate("Mine", pencil, [(0.0, -0.03), (0.1, 0.19), (-0.1, 0.19)], -0.01, 0.33, "encre", 0.0)
    plate("Corps", pencil, box(0.0, 1.03, 0.52, 1.04), 0.0, 0.32, "jaune", 0.05)
    plate("Bague", pencil, box(0.0, 1.6, 0.54, 0.16), -0.01, 0.34, "acier", 0.02)
    plate("Gomme", pencil, box(0.0, 1.8, 0.5, 0.28), 0.0, 0.32, "rouge", 0.08)


def folder(frame):
    plate("Dos", frame, [(-1.05, -0.95), (1.05, -0.95), (1.05, 0.4), (0.0, 0.4), (-0.2, 0.66), (-1.05, 0.66)], 0.0, 0.1, "or")
    plate("Devant", frame, box(0.0, -0.36, 2.1, 1.18), 0.3, 0.14, "jaune", 0.05)


def brush_up(frame, x, y, angle):
    """Un pinceau, poils en haut, dont le manche descend dans le dossier."""
    there = frame @ Matrix.Translation((x, y, 0.12)) @ Matrix.Rotation(math.radians(angle), 4, "Z")
    plate("Manche", there, pill(0.0, -0.6, 0.0, 0.1, 0.12), 0.0, 0.16, "orange", 0.04)
    plate("Virole", there, box(0.0, 0.22, 0.42, 0.34), -0.02, 0.2, "acier", 0.04)
    plate("Poils", there, [(-0.21, 0.38), (0.21, 0.38), (0.3, 0.68), (0.18, 0.96), (0.0, 1.16), (-0.18, 0.96), (-0.3, 0.68)], 0.0, 0.16, "creme", 0.05)
    plate("Couleur", there, [(0.27, 0.78), (0.17, 0.98), (0.0, 1.19), (-0.17, 0.98), (-0.27, 0.78), (-0.1, 0.84), (0.09, 0.74)], 0.02, 0.17, "turquoise", 0.03)


def img_dossier():
    frame = facing()
    folder(frame)
    brush_up(frame, 0.15, 0.38, -14.0)


def img_dossier_plus():
    frame = facing()
    folder(frame)
    badge_plus(frame, 0.62, -0.62, 0.46)


def img_dossier_sortir():
    frame = facing()
    folder(frame)
    brush_up(frame, -0.45, 0.38, 8.0)
    plate("Fleche", frame, arrow_up(0.5, -0.5, 1.1, 0.19, 0.48, 0.52), 0.46, 0.18, "bleu", 0.04)


# --- Escaliers : leurs deux réglages à eux ---

def img_marches():
    # Le nombre de marches : trois marches bien séparées, au dessus jaune, et une de plus qui arrive.
    frame = facing(-0.3, -0.45)
    for x, low, high, color in [(-0.98, -1.0, -0.62, "cuir"), (-0.32, -1.0, -0.12, "cuir"), (0.34, -1.0, 0.38, "cuir"), (1.14, 0.5, 1.0, FORM)]:
        plate("Marche", frame, box(x, (low + high) / 2, 0.63, high - low), 0.0, 1.0, color, 0.03)
        plate("Dessus", frame, box(x, high, 0.66, 0.16), -0.02, 1.06, "jaune", 0.04)
    badge_plus(facing(0.0, 0.0) @ Matrix.Translation((-0.52, 0.78, 1.0)) @ Matrix.Scale(0.85, 4), 0.0, 0.0, 0.0)


def one_step(way, color):
    """Une seule marche, au dessus jaune, entre celle d'avant et celle d'après, avec la double flèche de ce qui se règle."""
    frame = facing(-0.2, -0.3)
    earth = [(-1.2, -1.05), (1.2, -1.05), (1.2, 0.55), (0.62, 0.55), (0.62, 0.05), (-0.62, 0.05), (-0.62, -0.75), (-1.2, -0.75)]
    if way == "hauteur":
        earth = [(-1.15, -1.05), (1.15, -1.05), (1.15, 0.6), (0.0, 0.6), (0.0, -0.7), (-1.15, -0.7)]
    plate("Terre", frame, earth, 0.0, 0.9, "cuir", 0.04)
    if way == "hauteur":
        plate("Dessus", frame, box(0.58, 0.62, 1.2, 0.16), -0.02, 0.95, "jaune", 0.04)
        plate("Fleche", frame @ Matrix.Translation((-0.52, -0.02, 0.45)) @ Matrix.Rotation(math.radians(90.0), 4, "Z"), double_arrow(0.68, 0.18, 0.46, 0.44), 0.0, 0.26, color, 0.04)
    else:
        plate("Dessus", frame, box(0.0, 0.07, 1.28, 0.16), -0.02, 0.95, "jaune", 0.04)
        plate("Fleche", frame @ Matrix.Translation((0.0, 0.62, 0.45)), double_arrow(0.66, 0.18, 0.46, 0.44), 0.0, 0.26, color, 0.04)


def img_marche_hauteur():
    one_step("hauteur", "vert")


def img_marche_longueur():
    one_step("longueur", "or")


def img_hauteur_passage():
    # La place dans l'escalier : une personne sur une marche, la double flèche de la marche au plafond.
    frame = facing(-0.2, -0.3)
    earth = plate("Terre", frame, box(0.0, 0.0, 2.3, 2.4), 0.0, 0.9, "cuir", 0.05)
    void = [(-1.4, -0.95), (0.0, -0.95), (0.0, -0.6), (1.4, -0.6), (1.4, 0.98), (0.0, 0.98), (0.0, 0.68), (-1.4, 0.68)]
    carve(earth, plate("Vide", frame, void, 0.2, 1.2, "jaune"))
    for poly in earth.data.polygons:
        # Le mur du fond reste brun, comme pour les deux escaliers.
        if poly.normal.z > 0.9:
            poly.material_index = 0
    plate("Corps", frame, [(-0.86, -0.95), (-0.3, -0.95), (-0.26, -0.3)] + arc(-0.58, -0.28, 0.32, 0, 180, 16) + [(-0.9, -0.3)], 0.4, 0.36, "lavande", 0.08)
    ball("Tete", frame, -0.58, 0.28, 0.58, 0.28, "lavande")
    plate("Fleche", frame @ Matrix.Translation((0.56, 0.19, 0.4)) @ Matrix.Rotation(math.radians(90.0), 4, "Z"), double_arrow(0.76, 0.18, 0.46, 0.46), 0.0, 0.24, "vert", 0.04)


ORDRE = ["defaut", "survie", "auto", "materiaux", "objets", "transformations", "originaux", "recuperer", "jeter",
         "cube", "pave", "escalier_monte", "escalier_descend", "cote", "largeur", "hauteur", "profondeur", "reste",
         "pieds", "regard", "decaler_cote", "decaler_hauteur", "decaler_avant",
         "tourner_gauche", "tourner_droite", "tourner_haut", "tourner_bas", "figer", "inverser", "remettre", "souris_coins", "souris_sens", "souris_placer",
         "meme_matiere", "tout", "garder", "garder_temporaire", "perso", "temporaire", "reglages", "duree", "duree_jamais", "renommer", "dossier", "dossier_plus", "dossier_sortir",
         "marches", "marche_hauteur", "marche_longueur", "hauteur_passage"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_" + _name]()
    shoot(_studio, "pinceau_" + _name)
