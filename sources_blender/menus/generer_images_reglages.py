# OrbMeka 0.1.2.1 (#424) : images de la colonne de gauche des Paramètres (tout original), une par dossier et par section.
# Même studio, même lumière, même contour que les images des menus et d'« Aide et info » : le code de generer_images_menus.py
# et les formes de generer_images_aide.py sont lus tels quels, sans refaire leurs images. Affichées à environ 28 pixels : un
# seul gros objet par image, couleurs franches, pas de détail fin. Aucun fichier .blend n'est ouvert ni écrit.
# Résultat : assets/ui/menus/reglage_<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_reglages.py
# Seulement certaines images : ajouter  -- son video
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_aide = open(os.path.join(_dossier, "generer_images_aide.py"), encoding="utf-8").read()
assert "\n_studio = studio()" in _aide, "generer_images_aide.py doit garder sa ligne « _studio = studio() »"
exec(compile(_aide[:_aide.index("\n_studio = studio()")], "generer_images_aide.py", "exec"))

# --- Couleurs (linéaires) ---
TONS = {
    "creme": (0.86, 0.76, 0.55), "blanc": (0.93, 0.9, 0.82), "encre": (0.05, 0.03, 0.09), "or": (0.85, 0.5, 0.06),
    "jaune": (0.95, 0.62, 0.08), "orange": (0.85, 0.24, 0.03), "rouge": (0.68, 0.05, 0.05), "vert": (0.12, 0.48, 0.08),
    "feuille": (0.05, 0.3, 0.07), "turquoise": (0.05, 0.42, 0.5), "bleu": (0.08, 0.22, 0.68), "ciel": (0.3, 0.6, 0.85),
    "violet": (0.33, 0.17, 0.68), "lavande": (0.55, 0.48, 0.85), "acier": (0.36, 0.38, 0.5), "pierre": (0.36, 0.36, 0.42),
    "terre": (0.32, 0.15, 0.06), "cuir": (0.5, 0.2, 0.06), "sable": (0.72, 0.52, 0.26), "peau": (0.8, 0.45, 0.27),
}


def ton(name):
    return principled("Reglage_" + name, TONS[name], roughness=0.6)


# --- Formes, dans un repère où x va à droite, y en haut et z vers la caméra ---

def plate(name, frame, points, z, depth, color, bevel=0.03):
    """Une forme plate et épaisse, de contour quelconque."""
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, level)) for x, y in points] for level in (z, z + depth)]
    bm.faces.new(rings[0])
    bm.faces.new(rings[1])
    for k in range(len(points)):
        n = (k + 1) % len(points)
        bm.faces.new((rings[0][k], rings[0][n], rings[1][n], rings[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    made = assign(mesh_object(name, bm, smooth=False), ton(color))
    if bevel:
        edges = made.modifiers.new("Arrondi", "BEVEL")
        edges.width = bevel
        edges.segments = 3
    made.matrix_world = frame
    return made


def arc(x, y, radius, start, end, count=24, squash=1.0):
    """Points d'un arc (degrés)."""
    return [(x + math.cos(math.radians(start + (end - start) * k / count)) * radius,
             y + math.sin(math.radians(start + (end - start) * k / count)) * radius * squash) for k in range(count + 1)]


def band(x, y, inner, outer, start, end):
    """Contour d'un morceau d'anneau."""
    return arc(x, y, outer, start, end) + arc(x, y, inner, end, start)


def pill(ax, ay, bx, by, radius):
    """Contour d'une barre à bouts ronds."""
    angle = math.degrees(math.atan2(by - ay, bx - ax))
    return arc(bx, by, radius, angle - 90, angle + 90, 12) + arc(ax, ay, radius, angle + 90, angle + 270, 12)


def oval(x, y, width, height, angle=0.0, count=40):
    """Contour ovale, tourné de « angle » degrés."""
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    flat = [(math.cos(math.tau * k / count) * width, math.sin(math.tau * k / count) * height) for k in range(count)]
    return [(x + px * c - py * s, y + px * s + py * c) for px, py in flat]


def box(x, y, width, height):
    return [(x - width / 2, y - height / 2), (x + width / 2, y - height / 2), (x + width / 2, y + height / 2), (x - width / 2, y + height / 2)]


def ball(name, frame, x, y, z, size, color):
    """Une boule, ou un œuf si « size » a trois tailles."""
    size = (size, size, size) if isinstance(size, (int, float)) else size
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1.0)
    for vert in bm.verts:
        vert.co = Vector((x + vert.co.x * size[0], y + vert.co.y * size[1], z + vert.co.z * size[2]))
    made = assign(mesh_object(name, bm), ton(color))
    made.matrix_world = frame
    return made


def turned(name, frame, x, z, profile, color, sides=40, smooth=True):
    """Une forme tournée autour de y : profil [(rayon, hauteur)] de bas en haut."""
    bm = bmesh.new()
    rings = [[bm.verts.new((x + math.cos(math.tau * k / sides) * r, y, z + math.sin(math.tau * k / sides) * r)) for k in range(sides)]
             for r, y in profile]
    for low, high in zip(rings, rings[1:]):
        for k in range(sides):
            n = (k + 1) % sides
            bm.faces.new((low[k], low[n], high[n], high[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    made = assign(mesh_object(name, bm, smooth=smooth), ton(color))
    made.matrix_world = frame
    return made


def arrow_up(x, bottom, top, shaft, head, head_height):
    """Contour d'une flèche vers le haut (« top » plus bas que « bottom » : vers le bas)."""
    way = 1.0 if top > bottom else -1.0
    neck = top - way * head_height
    return [(x - shaft, bottom), (x + shaft, bottom), (x + shaft, neck), (x + head, neck), (x, top), (x - head, neck), (x - shaft, neck)]


STANDING = Matrix.Rotation(math.radians(90.0), 4, "X")  # y du repère vers le haut du monde : objets vus un peu d'en haut


# --- Dossiers ---

def img_monde():
    # Un îlot rond (jamais un cube de terre et d'herbe) avec un arbre.
    frame = facing(0.1, -0.3)
    turned("Terre", frame, 0.0, 0.0, [(0.14, -1.0), (0.45, -0.78), (0.82, -0.42), (1.0, -0.08)], "cuir", 12, False)
    turned("Herbe", frame, 0.0, 0.0, [(1.0, -0.12), (1.08, -0.02), (1.02, 0.1), (0.8, 0.16)], "vert")
    turned("Tronc", frame, 0.0, 0.0, [(0.17, 0.1), (0.13, 0.7)], "terre", 16)
    for index, (x, y, z, r) in enumerate([(0.0, 1.05, 0.0, 0.5), (-0.36, 0.82, 0.1, 0.36), (0.38, 0.82, 0.05, 0.36)]):
        ball("Feuillage%d" % index, frame, x, y, z, r, "feuille")


def img_generaux():
    frame = facing()
    teeth, low, high, hole = 8, 0.74, 1.0, 0.34
    profile = [(0.0, low), (0.18, low), (0.28, high), (0.72, high), (0.82, low)]
    outer = [((t + part) / teeth * math.tau, radius) for t in range(teeth) for part, radius in profile]
    bm = bmesh.new()
    rings = [[bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)) for a, r in points]
             for points, z in [(outer, 0.0), (outer, 0.32), ([(a, hole) for a, _ in outer], 0.32), ([(a, hole) for a, _ in outer], 0.0)]]
    for index in range(4):
        first, second = rings[index], rings[(index + 1) % 4]
        for k in range(len(outer)):
            n = (k + 1) % len(outer)
            bm.faces.new((first[k], first[n], second[n], second[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    made = assign(mesh_object("Engrenage", bm, smooth=False), ton("acier"))
    edges = made.modifiers.new("Arrondi", "BEVEL")
    edges.width = 0.035
    edges.segments = 3
    made.matrix_world = frame


def img_video():
    frame = facing()
    plate("Pied", frame, box(0.0, -0.72, 0.3, 0.4), 0.0, 0.12, "acier")
    plate("Socle", frame, box(0.0, -0.92, 1.0, 0.16), -0.05, 0.3, "acier")
    plate("Cadre", frame, box(0.0, 0.14, 2.1, 1.44), 0.0, 0.16, "creme", 0.06)
    plate("Ecran", frame, box(0.0, 0.14, 1.78, 1.12), 0.16, 0.02, "bleu", 0.0)
    plate("Colline", frame, arc(-0.25, -0.42, 0.62, 180, 0, 24, 0.8), 0.18, 0.02, "vert", 0.0)
    plate("Soleil", frame, oval(0.5, 0.36, 0.2, 0.2), 0.18, 0.02, "jaune", 0.0)


def img_controles():
    # Quatre grosses touches en T inversé, sans lettre (le jeu n'accepte pas de manette) ; celle du haut en couleur.
    frame = facing(0.25, 0.35)
    for index, (x, y, side, top) in enumerate([(0.0, 0.38, "orange", "jaune"), (-0.76, -0.38, "violet", "blanc"),
                                               (0.0, -0.38, "violet", "blanc"), (0.76, -0.38, "violet", "blanc")]):
        plate("Touche%d" % index, frame, box(x, y, 0.7, 0.7), 0.0, 0.3, side, 0.07)
        plate("Dessus%d" % index, frame, box(x, y + 0.03, 0.5, 0.48), 0.28, 0.08, top, 0.04)


def img_personnage():
    frame = facing()
    plate("Epaules", frame, arc(0.0, -0.95, 0.92, 0, 180, 32, 0.85), -0.25, 0.55, "turquoise", 0.16)
    ball("Tete", frame, 0.0, 0.32, 0.05, (0.5, 0.54, 0.5), "peau")
    ball("Cheveux", frame, -0.03, 0.6, 0.0, (0.56, 0.4, 0.57), "terre")


def img_attributs():
    frame = facing()
    for row, (knob, color) in enumerate([(0.5, "rouge"), (-0.45, "jaune"), (0.15, "turquoise")]):
        y = 0.68 - row * 0.68
        plate("Barre%d" % row, frame, pill(-0.88, y, 0.88, y, 0.12), 0.0, 0.14, "lavande")
        plate("Bouton%d" % row, frame, oval(knob, y, 0.29, 0.29), 0.0, 0.3, color, 0.06)


def img_aide():
    frame = facing()
    path = arc(0.0, 0.42, 0.45, 170, -60, 20) + [(0.06, -0.12), (0.0, -0.34)]
    made = assign(tube("Crochet", [(x, y, 0.0) for x, y in path], 0.19, sides=20), ton("jaune"))
    made.matrix_world = frame
    for x, y in (path[0], path[-1]):
        ball("Bout", frame, x, y, 0.0, 0.19, "jaune")
    ball("Point", frame, 0.0, -0.84, 0.0, 0.23, "jaune")


# --- Monde ---

def img_partie():
    frame = facing()
    ball("Butte", frame, 0.0, -0.95, 0.0, (0.95, 0.42, 0.6), "vert")
    plate("Mat", frame, pill(-0.42, -0.7, -0.42, 0.95, 0.08), -0.08, 0.16, "blanc")
    cloth = [(-0.36, 0.95), (0.95, 0.52), (-0.36, 0.02)]
    plate("Drapeau", frame, cloth, -0.05, 0.1, "rouge")


def img_jour_nuit():
    frame = facing()
    for k in range(5):
        a = 108 + k * 36
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        ray = [(c * 0.72 - s * 0.17, s * 0.72 + c * 0.17), (c * 1.12, s * 1.12), (c * 0.72 + s * 0.17, s * 0.72 - c * 0.17)]
        plate("Rayon%d" % k, frame, ray, 0.03, 0.12, "orange", 0.02)
    plate("Soleil", frame, arc(0.0, 0.0, 0.7, 90, 270, 32), 0.0, 0.24, "jaune", 0.04)
    plate("Lune", frame, arc(0.0, 0.0, 0.92, -90, 90, 32), 0.0, 0.24, "bleu", 0.04)
    for x, y, r in [(0.36, 0.36, 0.17), (0.5, -0.2, 0.21), (0.17, -0.55, 0.11)]:
        plate("Cratere", frame, oval(x, y, r, r), 0.24, 0.02, "ciel", 0.0)


# --- Généraux ---

def img_son():
    frame = facing()
    plate("Aimant", frame, box(-0.78, 0.0, 0.42, 0.66), 0.0, 0.34, "turquoise", 0.05)
    plate("Cornet", frame, [(-0.6, -0.3), (-0.02, -0.82), (-0.02, 0.82), (-0.6, 0.3)], 0.0, 0.34, "turquoise", 0.05)
    plate("Onde1", frame, band(-0.05, 0.0, 0.3, 0.47, -50, 50), 0.05, 0.2, "orange")
    plate("Onde2", frame, band(-0.05, 0.0, 0.68, 0.86, -50, 50), 0.05, 0.2, "orange")


def img_textes():
    frame = facing()
    plate("Feuille", frame, [(-0.75, -1.0), (0.75, -1.0), (0.75, 0.55), (0.3, 1.0), (-0.75, 1.0)], 0.0, 0.1, "blanc")
    plate("Pli", frame, [(0.3, 1.0), (0.3, 0.55), (0.75, 0.55)], 0.1, 0.05, "ciel", 0.0)
    for row, (left, width) in enumerate([(-0.55, 0.7), (-0.55, 1.1), (-0.55, 1.1), (-0.55, 0.75)]):
        plate("Ligne%d" % row, frame, box(left + width / 2, 0.55 - row * 0.4, width, 0.17), 0.1, 0.03, "bleu", 0.0)


def img_survie():
    frame = facing()
    points = []
    for k in range(64):
        t = math.tau * k / 64
        points.append((math.sin(t) ** 3, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16.0 + 0.1))
    plate("Coeur", frame, points, 0.0, 0.42, "rouge", 0.14)


def img_mondes():
    frame = facing()
    plate("Dos", frame, [(-1.0, -0.75), (1.0, -0.75), (1.0, 0.6), (0.0, 0.6), (-0.2, 0.85), (-1.0, 0.85)], 0.0, 0.1, "or")
    plate("Devant", frame, box(0.0, -0.17, 2.0, 1.16), 0.12, 0.12, "jaune", 0.04)
    globe(frame, 0.42, -0.3, 0.45, 0.6)


def globe(frame, x, y, z, r):
    """Un petit monde rond : mer bleue et terres vertes."""
    ball("Mer", frame, x, y, z, r, "bleu")
    for dx, dy, dz, size in [(-0.45, 0.4, 0.62, 0.42), (0.42, -0.2, 0.72, 0.42), (-0.3, -0.62, 0.55, 0.28)]:
        ball("Terres", frame, x + dx * r, y + dy * r, z + dz * r, size * r, "vert")


# --- Vidéo ---

def moniteur(frame, cadre, fond):
    plate("Pied", frame, box(0.0, -0.72, 0.3, 0.4), 0.0, 0.12, "acier")
    plate("Socle", frame, box(0.0, -0.92, 1.0, 0.16), -0.05, 0.3, "acier")
    plate("Cadre", frame, box(0.0, 0.14, 2.1, 1.44), 0.0, 0.16, cadre, 0.06)
    plate("Ecran", frame, box(0.0, 0.14, 1.78, 1.12), 0.16, 0.02, fond, 0.0)


def img_ecran():
    # Un écran tout simple, éteint : celui de Vidéo montre un paysage.
    frame = facing()
    moniteur(frame, "violet", "turquoise")
    plate("Reflet", frame, [(-0.6, -0.42), (-0.3, -0.42), (0.26, 0.7), (-0.04, 0.7)], 0.18, 0.01, "ciel", 0.0)


def img_fenetre():
    # Une petite fenêtre au milieu de l'écran.
    frame = facing()
    moniteur(frame, "violet", "turquoise")
    plate("Fenetre", frame, box(0.0, 0.08, 1.0, 0.66), 0.18, 0.06, "bleu", 0.02)
    plate("Colline", frame, arc(-0.1, -0.25, 0.32, 180, 0, 24, 0.8), 0.24, 0.02, "vert", 0.0)
    plate("Titre", frame, box(0.0, 0.41, 1.0, 0.2), 0.18, 0.1, "blanc", 0.02)


def img_plein_ecran():
    # Le même jeu, d'un bord à l'autre.
    frame = facing()
    moniteur(frame, "violet", "bleu")
    plate("Colline", frame, arc(-0.2, -0.42, 0.62, 180, 0, 24, 0.8), 0.18, 0.02, "vert", 0.0)
    for k in range(4):
        sx, sy = (1 if k in (0, 3) else -1), (1 if k < 2 else -1)
        corner = [(sx * 0.8, 0.14 + sy * 0.47), (sx * 0.8, 0.14 + sy * 0.12), (sx * 0.45, 0.14 + sy * 0.47)]
        plate("Coin%d" % k, frame, corner if sx * sy < 0 else corner[::-1], 0.2, 0.05, "jaune", 0.0)


def img_basculer():
    # Deux flèches opposées sur l'écran.
    frame = facing()
    moniteur(frame, "violet", "turquoise")
    for index, (y, angle, color) in enumerate([(0.41, -90, "jaune"), (-0.13, 90, "blanc")]):
        turn = frame @ Matrix.Translation((0.0, y, 0.18)) @ Matrix.Rotation(math.radians(angle), 4, "Z")
        plate("Fleche%d" % index, turn, arrow_up(0.0, -0.68, 0.68, 0.1, 0.25, 0.36), 0.0, 0.08, color, 0.02)


def img_qualite():
    frame = facing()
    points = [(math.cos(math.radians(90 + k * 36)) * (0.5 if k % 2 else 1.05), math.sin(math.radians(90 + k * 36)) * (0.5 if k % 2 else 1.05)) for k in range(10)]
    plate("Etoile", frame, points, 0.0, 0.34, "jaune", 0.09)


def img_distances():
    frame = facing(0.2, 0.05)
    for name, x, half, top, z, color in [("Loin", 0.52, 0.68, 0.62, 0.0, "ciel"), ("Pres", -0.32, 0.88, 0.95, 0.25, "violet")]:
        plate(name, frame, [(x - half, -0.75), (x + half, -0.75), (x, top)], z, 0.2, color, 0.03)
        cap = (top + 0.75) * 0.36
        width = half * 0.36
        plate(name + "Neige", frame, [(x, top + 0.02), (x - width, top - cap), (x - width * 0.35, top - cap * 0.72), (x, top - cap * 1.1),
                                      (x + width * 0.35, top - cap * 0.72), (x + width, top - cap)], z + 0.19, 0.04, "blanc", 0.0)


def img_herbe_ombres():
    ground = [(1.05, -0.2), (1.1, -0.1), (1.05, 0.0)]
    turned("Sol", STANDING, 0.0, 0.0, ground, "sable")
    shade = plate("Ombre", Matrix.Translation((0.0, 0.0, 0.005)), oval(0.36, 0.12, 0.62, 0.34, 20), 0.0, 0.01, "encre", 0.0)
    shade["cadre"] = False
    frame = facing()
    for index, (base, tip, height, z) in enumerate([(-0.3, -0.85, 0.85, 0.0), (0.12, 0.62, 0.95, 0.0), (-0.12, -0.3, 1.3, 0.08), (0.02, 0.25, 1.4, 0.04)]):
        left, right = [], []
        for k in range(9):
            t = k / 8
            x = base + (tip - base) * t * t
            half = 0.15 * (1.0 - t) ** 0.7 + 0.004
            left.append((x - half, height * t - 0.1))
            right.append((x + half, height * t - 0.1))
        plate("Brin%d" % index, frame, right + list(reversed(left)), z, 0.07, "vert" if index % 2 else "feuille", 0.015)


def img_images_seconde():
    frame = facing()
    plate("Cadran", frame, arc(0.0, -0.45, 1.05, -12, 192, 40), 0.0, 0.16, "blanc", 0.04)
    for start, end, color in [(180, 122, "rouge"), (118, 62, "jaune"), (58, 0, "vert")]:
        plate("Zone" + color, frame, band(0.0, -0.45, 0.62, 0.92, start, end), 0.16, 0.03, color, 0.0)
    c, s = math.cos(math.radians(48)), math.sin(math.radians(48))
    plate("Aiguille", frame, [(-s * 0.11, -0.45 + c * 0.11), (s * 0.11, -0.45 - c * 0.11), (c * 0.82, -0.45 + s * 0.82)], 0.21, 0.06, "encre", 0.0)
    plate("Axe", frame, oval(0.0, -0.45, 0.18, 0.18), 0.21, 0.1, "encre")


def img_animaux():
    frame = facing()
    pad = [(math.cos(t) * 0.62, -0.42 + math.sin(t) * (0.5 if math.sin(t) > 0 else 0.4)) for t in [math.tau * k / 48 for k in range(48)]]
    plate("Coussin", frame, pad, 0.0, 0.3, "orange", 0.12)
    for x, y, angle in [(-0.8, 0.16, 25), (-0.3, 0.62, 8), (0.3, 0.62, -8), (0.8, 0.16, -25)]:
        plate("Doigt", frame, oval(x, y, 0.22, 0.31, angle), 0.0, 0.28, "orange", 0.1)


def img_lumiere():
    frame = facing()
    turned("Verre", frame, 0.0, 0.0, [(0.3, -0.5), (0.36, -0.36), (0.55, -0.1), (0.68, 0.12), (0.74, 0.36), (0.7, 0.62), (0.56, 0.84),
                                      (0.34, 0.99), (0.12, 1.05)], "jaune")
    turned("Culot", frame, 0.0, 0.0, [(0.16, -1.05), (0.28, -0.96), (0.33, -0.9), (0.33, -0.5), (0.28, -0.46)], "acier")
    turned("Bague", frame, 0.0, 0.0, [(0.33, -0.78), (0.39, -0.74), (0.39, -0.66), (0.33, -0.62)], "acier")


def img_carte():
    frame = facing(0.2, 0.1)
    for index, color in enumerate(["creme", "vert", "creme"]):
        # Trois volets pliés : le bord monte et descend.
        x0, x1 = -1.05 + index * 0.7, -0.35 + index * 0.7
        d0, d1 = (0.0, -0.22) if index % 2 == 0 else (-0.22, 0.0)
        plate("Volet%d" % index, frame, [(x0, -0.7 + d0), (x1, -0.7 + d1), (x1, 0.8 + d1), (x0, 0.8 + d0)], 0.0, 0.08, color, 0.0)
    for angle in (45, -45):
        plate("Croix", frame @ Matrix.Translation((0.68, 0.18, 0.08)) @ Matrix.Rotation(math.radians(angle), 4, "Z"), box(0, 0, 0.58, 0.16), 0.0, 0.05, "rouge", 0.0)
    for x, y in [(-0.82, -0.4), (-0.5, -0.18), (-0.12, -0.34), (0.22, -0.12)]:
        plate("Trace", frame, oval(x, y, 0.1, 0.1), 0.08, 0.04, "rouge", 0.0)


def img_menus():
    frame = facing()
    plate("Fenetre", frame, box(0.0, 0.0, 1.9, 1.9), 0.0, 0.12, "lavande", 0.05)
    plate("Titre", frame, box(0.0, 0.74, 1.9, 0.42), 0.02, 0.14, "violet", 0.04)
    plate("Fermer", frame, oval(0.68, 0.74, 0.12, 0.12), 0.16, 0.05, "rouge", 0.0)
    for row, color in enumerate(["jaune", "blanc", "blanc"]):
        plate("Bouton%d" % row, frame, box(0.0, 0.26 - row * 0.46, 1.4, 0.3), 0.12, 0.09, color)


# --- Contrôles ---

def img_souris():
    frame = facing(0.2, 0.2)
    plate("Corps", frame, arc(0.0, -0.3, 0.72, 180, 360, 32) + [(0.72, 0.08), (-0.72, 0.08)], 0.0, 0.4, "blanc", 0.12)
    for side in (-1, 1):
        corner = [(0.05 * side, 0.16), (0.72 * side, 0.16)] + [(side * (0.05 + x), y) for x, y in arc(0.0, 0.33, 0.67, 0, 90, 16)]
        plate("Bouton%d" % side, frame, corner, 0.0, 0.4, "turquoise", 0.08)
    plate("Molette", frame, pill(0.0, 0.42, 0.0, 0.68, 0.15), 0.1, 0.42, "rouge", 0.05)


def img_touches():
    frame = facing(0.25, 0.45)
    plate("Boitier", frame, box(0.0, 0.0, 2.3, 1.7), 0.0, 0.18, "violet", 0.07)
    for row, widths in enumerate([[1, 1, 1], [1, 1, 1], [0.7, 1.6, 0.7]]):
        x = -1.03
        for index, width in enumerate(widths):
            size = 2.06 * width / sum(widths)
            plate("Touche%d_%d" % (row, index), frame, box(x + size / 2, 0.5 - row * 0.5, size - 0.12, 0.38), 0.18, 0.2, "blanc", 0.05)
            x += size


def img_mouvements():
    frame = facing()
    for k in range(4):
        turn = frame @ Matrix.Rotation(math.radians(90.0 * k), 4, "Z")
        plate("Fleche%d" % k, turn, arrow_up(0.0, 0.2, 1.05, 0.15, 0.38, 0.45), 0.0, 0.24, "turquoise", 0.04)


def img_blocs():
    # Trois blocs nus, sans herbe : deux de pierre, un de terre par-dessus.
    for name, x, z, color in [("PierreG", -0.53, 0.0, "acier"), ("PierreD", 0.53, 0.0, "acier"), ("Terre", 0.0, 1.03, "cuir")]:
        rounded_box(name, (1.0, 1.0, 1.0), 0.1, ton(color)).location = (x, 0.0, z)


def img_inventaire():
    frame = facing()
    plate("Anse", frame, band(0.0, 0.62, 0.24, 0.4, 0, 180), 0.12, 0.16, "terre")
    plate("Corps", frame, [(-0.85, -0.7), (-0.7, -0.9), (0.7, -0.9), (0.85, -0.7), (0.72, 0.5), (0.5, 0.72), (-0.5, 0.72), (-0.72, 0.5)], 0.0, 0.5, "cuir", 0.12)
    plate("Rabat", frame, [(-0.76, 0.1), (-0.5, -0.1), (0.5, -0.1), (0.76, 0.1), (0.72, 0.52), (0.5, 0.74), (-0.5, 0.74), (-0.72, 0.52)], 0.46, 0.12, "orange", 0.05)
    plate("Boucle", frame, box(0.0, -0.12, 0.34, 0.4), 0.56, 0.08, "jaune")


def img_vitesses():
    frame = facing()
    for x, color in [(-0.52, "jaune"), (0.32, "orange")]:
        plate("Chevron" + color, frame, [(x - 0.4, 0.85), (x + 0.02, 0.85), (x + 0.68, 0.0), (x + 0.02, -0.85), (x - 0.4, -0.85), (x + 0.24, 0.0)], 0.0, 0.26, color, 0.05)


def img_raccourcis():
    frame = facing()
    plate("Eclair", frame, [(0.12, 1.05), (-0.62, -0.12), (-0.08, -0.12), (-0.28, -1.05), (0.62, 0.24), (0.08, 0.24), (0.5, 1.05)], 0.0, 0.28, "jaune", 0.05)


def img_modes():
    frame = facing()
    plate("Rail", frame, pill(-0.5, 0.0, 0.5, 0.0, 0.56), 0.0, 0.2, "vert", 0.07)
    plate("Bouton", frame, oval(0.5, 0.0, 0.45, 0.45), 0.2, 0.2, "blanc", 0.06)


# --- Attributs ---

def img_saut():
    frame = facing()
    plate("Sol", frame, box(0.0, -0.93, 1.7, 0.22), 0.0, 0.4, "cuir", 0.04)
    plate("Fleche", frame, arrow_up(0.0, -0.58, 1.05, 0.28, 0.74, 0.75), 0.08, 0.26, "vert", 0.05)


def img_marche():
    frame = facing()
    for side, y in [(-1, -0.3), (1, 0.3)]:
        x = side * 0.42
        plate("Semelle%d" % side, frame, oval(x, y + 0.24, 0.31, 0.42, -6 * side), 0.0, 0.16, "violet", 0.05)
        plate("Talon%d" % side, frame, oval(x - side * 0.02, y - 0.46, 0.23, 0.2), 0.0, 0.16, "violet", 0.05)


def img_courir():
    frame = facing()
    shoe = [(-0.45, 0.72), (0.05, 0.72), (0.16, 0.3), (0.5, 0.06), (0.92, -0.06), (1.08, -0.26), (1.08, -0.42), (-0.5, -0.42)]
    plate("Chaussure", frame, shoe, 0.0, 0.42, "rouge", 0.1)
    plate("Semelle", frame, pill(-0.42, -0.5, 1.0, -0.5, 0.13), -0.03, 0.48, "blanc", 0.04)
    for y, left in [(0.5, -1.05), (0.08, -1.3), (-0.34, -1.05)]:
        plate("Trait", frame, pill(left, y, -0.72, y, 0.08), 0.12, 0.14, "jaune")


def img_baisser():
    frame = facing()
    plate("Sol", frame, box(0.0, -0.78, 2.1, 0.26), 0.0, 0.4, "cuir", 0.04)
    plate("Fleche", frame, arrow_up(0.0, 0.62, -0.6, 0.36, 0.85, 0.68), 0.08, 0.26, "orange", 0.05)


def bend(start, control, end, count=10):
    """Points d'une courbe douce, sans le dernier."""
    return [tuple((1 - t) ** 2 * p + 2 * t * (1 - t) * q + t * t * r for p, q, r in zip(start, control, end)) for t in [k / count for k in range(count)]]


def img_voler():
    # Une aile ouverte : le bord du haut arrondi, le bas en plumes pointues ; les petites plumes blanches par-dessus.
    frame = facing()
    wing = bend((-0.95, -0.45), (-1.0, 0.62), (-0.2, 0.66)) + bend((-0.2, 0.66), (0.5, 0.68), (1.05, 1.0))
    tips = [(1.05, 1.0), (0.98, 0.3), (0.74, -0.28), (0.34, -0.72), (-0.2, -0.95)]
    notches = [(0.55, 0.28), (0.34, -0.08), (0.02, -0.36), (-0.38, -0.5)]
    for k, notch in enumerate(notches):
        x, y = tips[k]
        wing += bend((x, y), (x - 0.06, (y + notch[1]) / 2 - 0.1), notch, 6)
        wing += bend(notch, ((notch[0] + tips[k + 1][0]) / 2 + 0.06, notch[1] + 0.02), tips[k + 1], 6)
    wing += bend(tips[-1], (-0.75, -0.95), (-0.95, -0.45), 8)
    plate("Aile", frame, wing, 0.0, 0.16, "ciel", 0.04)
    plate("Duvet", frame, [(-0.93 + (x + 0.95) * 0.62, -0.02 + (y - 0.05) * 0.6) for x, y in wing], 0.12, 0.18, "blanc", 0.04)


def img_vue():
    frame = facing()
    lens = arc(0.0, -0.62, 1.22, 149.5, 30.5, 24) + arc(0.0, 0.62, 1.22, -30.5, -149.5, 24)[0:]
    plate("Oeil", frame, lens, 0.0, 0.2, "blanc", 0.05)
    plate("Iris", frame, oval(0.0, 0.0, 0.46, 0.46), 0.2, 0.05, "turquoise", 0.0)
    plate("Pupille", frame, oval(0.0, 0.0, 0.23, 0.23), 0.25, 0.03, "encre", 0.0)
    plate("Reflet", frame, oval(-0.17, 0.18, 0.1, 0.1), 0.28, 0.02, "blanc", 0.0)


def img_entites():
    # Une tête d'animal, de face : deux oreilles, deux yeux, un museau.
    frame = facing()
    for side in (-1, 1):
        plate("Oreille%d" % side, frame, [(side * 0.86, 1.08), (side * 0.16, 0.6), (side * 0.9, 0.02)], -0.05, 0.3, "orange", 0.08)
        plate("Dedans%d" % side, frame, [(side * 0.74, 0.86), (side * 0.36, 0.58), (side * 0.74, 0.3)], 0.25, 0.05, "encre", 0.0)
    plate("Tete", frame, oval(0.0, -0.12, 0.98, 0.84), 0.0, 0.42, "orange", 0.16)
    plate("Museau", frame, oval(0.0, -0.46, 0.5, 0.38), 0.38, 0.14, "blanc", 0.05)
    plate("Nez", frame, oval(0.0, -0.3, 0.17, 0.12), 0.52, 0.08, "encre", 0.02)
    for side in (-1, 1):
        plate("Oeil%d" % side, frame, oval(side * 0.42, 0.06, 0.13, 0.17), 0.42, 0.06, "encre", 0.0)


ORDRE = ["monde", "generaux", "video", "controles", "personnage", "attributs", "aide",
         "partie", "jour_nuit",
         "son", "textes", "survie", "mondes",
         "ecran", "fenetre", "plein_ecran", "basculer", "qualite", "distances", "herbe_ombres", "images_seconde", "animaux", "lumiere", "carte", "menus",
         "souris", "touches", "mouvements", "blocs", "inventaire", "vitesses", "raccourcis", "modes",
         "saut", "marche", "courir", "baisser", "voler", "vue", "entites"]

_studio = studio()
_studio.eevee.taa_render_samples = 24  # assez pour une image réduite quatre fois
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_" + _name]()
    shoot(_studio, "reglage_" + _name)
