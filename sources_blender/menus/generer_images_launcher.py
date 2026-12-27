# OrbMeka 0.1.3.1 (#251) : images de l'écran de départ (Jouer, Launcher, Rapport de plantage) et des boutons du launcher
# (tout original). Même studio, mêmes formes et mêmes couleurs que generer_images_reglages.py, lu tel quel.
# Résultat : assets/ui/menus/launcher_<nom>.png (192 × 192), et celles du départ (depart_…) en 384 × 384 (affichées en grand).
# Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_launcher.py
# Seulement certaines images : ajouter  -- signet info
# 0.1.3.5 (#445) : la fusée (launcher d'une instance, et « Launcher » du bureau), la porte sans triangle vert, « Tout copier ».
# 0.1.3.6 (#444, #448, #450) : la Poubelle, Remettre et Tout vider ; Réparer ; « Mon jeu », « Anciennes versions du jeu » et la question sur les anciens mondes ;
# les trois panneaux d'avertissement (jaune, orange, rouge : un, deux, trois points sous le « ! ») et « Tout sauvegarder » (en 384 × 384 aussi, comme « Réparer », sur le bureau : #479).
# 0.1.3.7 (#477, #464) : « Un autre dossier » à réparer (384 × 384), et « à ranger » (quelque chose n'est pas à sa place).
# 0.1.3.10 (#443, #458) : l'application « Mods » du bureau (384 × 384) et « Stockage ».
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_reglages = open(os.path.join(_dossier, "generer_images_reglages.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _reglages, "generer_images_reglages.py doit garder sa liste « ORDRE = [ »"
exec(compile(_reglages[:_reglages.index("\nORDRE = [")], "generer_images_reglages.py", "exec"))

RIM = 0.04  # largeur du contour sombre d'un signe
FRONT = 0.5  # juste devant le dossier
TONS["carton"] = (0.55, 0.33, 0.14)
TONS["alerte_jaune"], TONS["alerte_orange"], TONS["alerte_rouge"] = (0.98, 0.66, 0.02), (0.95, 0.2, 0.005), (0.82, 0.015, 0.02)
TONS["alerte_bord"], TONS["alerte_signe"] = (0.025, 0.016, 0.045), (0.008, 0.005, 0.014)

TRIANGLE = [(-0.62, -0.95), (0.98, 0.0), (-0.62, 0.95)]


# --- Signes : une forme plate et son contour, devant un dossier ou une boîte (generer_images_mondes.py s'en sert aussi) ---

def grown(points, by):
    """Le même contour, élargi de « by » tout autour."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    way = 1.0 if area > 0 else -1.0
    made = []
    for k, (x, y) in enumerate(points):
        before, after = points[k - 1], points[(k + 1) % len(points)]
        first = Vector((y - before[1], before[0] - x)).normalized() * way
        second = Vector((after[1] - y, x - after[0])).normalized() * way
        middle = (first + second).normalized()
        reach = by / max(middle.dot(first), 0.5)
        made.append((x + middle.x * reach, y + middle.y * reach))
    return made


def sign(name, frame, points, z, depth, color, bevel=0.03):
    """Une forme plate et son contour, aussi sombre que celui de l'image (OUTLINE_COLOR), presque à sa hauteur : il est égal tout autour."""
    line = plate(name + "Contour", frame, grown(points, RIM), z - 0.03, depth - bevel + 0.03, "encre", 0.0)
    assign(line, principled("Contour", (0.006, 0.0045, 0.01), roughness=1.0, specular=0.0))
    return plate(name, frame, points, z, depth, color, bevel)


def soft_box(x, y, width, height, radius):
    """Un rectangle aux coins ronds."""
    w, h = width / 2 - radius, height / 2 - radius
    return arc(x + w, y - h, radius, -90, 0, 5) + arc(x + w, y + h, radius, 0, 90, 5) + arc(x - w, y + h, radius, 90, 180, 5) + arc(x - w, y - h, radius, 180, 270, 5)


def gold_star(frame, x, y, z=FRONT + 0.2, size=1.0):
    points = [(x + math.cos(math.radians(90 + k * 36)) * r * size, y + math.sin(math.radians(90 + k * 36)) * r * size) for k, r in enumerate([0.5, 0.27] * 5)]
    sign("Etoile", frame, points, z, 0.12, "jaune", 0.03)


# --- Écran de départ ---

def img_depart_jouer():
    # Un îlot du jeu (terre, herbe, arbre) et le triangle devant.
    frame = facing(0.3, 0.05)
    plate("Terre", frame, [(-1.05, -0.35), (1.05, -0.35), (0.62, -0.92), (0.1, -1.15), (-0.5, -0.98)], -0.25, 0.7, "terre", 0.06)
    plate("Herbe", frame, box(0.0, -0.24, 2.24, 0.3), -0.32, 0.84, "vert", 0.08)
    plate("Tronc", frame, box(-0.62, 0.2, 0.22, 0.75), -0.05, 0.22, "cuir", 0.04)
    ball("Feuilles1", frame, -0.62, 0.78, 0.05, 0.46, "feuille")
    ball("Feuilles2", frame, -0.28, 0.6, 0.08, 0.32, "vert")
    plate("Jouer", frame, [(x * 0.62 + 0.42, y * 0.62 + 0.12) for x, y in TRIANGLE], 0.62, 0.24, "jaune", 0.07)


def rocket(frame):
    # Penchée : elle remplit le carré, et reste lisible à 32 pixels.
    ship = frame @ Matrix.Rotation(math.radians(-38.0), 4, "Z")
    turned("Flamme", ship, 0.0, 0.0, [(0.02, -1.62), (0.2, -1.3), (0.3, -1.02), (0.24, -0.8)], "orange")
    turned("Coeur", ship, 0.0, 0.16, [(0.02, -1.4), (0.12, -1.2), (0.18, -1.0), (0.14, -0.8)], "jaune")
    turned("Tuyere", ship, 0.0, 0.0, [(0.36, -0.94), (0.3, -0.7)], "acier")
    for way in (-1.0, 1.0):
        plate("Aileron", ship, [(way * 0.36, 0.0), (way * 0.94, -0.6), (way * 0.94, -1.1), (way * 0.32, -0.74)], -0.08, 0.16, "violet", 0.05)
    turned("Corps", ship, 0.0, 0.0, [(0.34, -0.8), (0.46, -0.5), (0.54, -0.1), (0.54, 0.25), (0.47, 0.6)], "bleu")
    turned("Nez", ship, 0.0, 0.0, [(0.48, 0.58), (0.38, 0.86), (0.22, 1.12), (0.06, 1.28), (0.01, 1.3)], "ciel")
    front = ship @ Matrix.Rotation(math.radians(-90.0), 4, "Y")
    plate("AileronDevant", front, [(0.4, -0.2), (0.76, -0.7), (0.76, -1.06), (0.34, -0.74)], -0.07, 0.14, "violet", 0.04)
    plate("Hublot", ship, oval(0.0, 0.2, 0.31, 0.31), 0.4, 0.2, "creme", 0.05)
    plate("Vitre", ship, oval(0.0, 0.2, 0.19, 0.19), 0.6, 0.02, "encre", 0.0)


def img_depart_launcher():
    # La même fusée que sur la page Instances, en grand (choix de l'utilisateur, 25.12).
    rocket(facing())


def img_depart_plantage():
    # Une feuille de rapport, un pansement et un point d'exclamation.
    frame = facing(0.22, 0.04)
    plate("Feuille", frame, [(-0.8, -1.05), (0.8, -1.05), (0.8, 0.6), (0.36, 1.05), (-0.8, 1.05)], 0.0, 0.14, "blanc", 0.05)
    plate("Coin", frame, [(0.36, 1.05), (0.36, 0.6), (0.8, 0.6)], 0.14, 0.05, "lavande", 0.0)
    for y, end in ((0.62, 0.1), (0.3, 0.5)):
        plate("Ligne", frame, pill(-0.55, y, end, y, 0.06), 0.14, 0.04, "acier", 0.0)
    plate("Barre", frame, pill(-0.05, -0.08, -0.05, -0.42, 0.13), 0.14, 0.16, "rouge", 0.04)
    ball("Point", frame, -0.05, -0.74, 0.2, 0.14, "rouge")
    band_frame = frame @ Matrix.Translation((0.52, -0.62, 0.2)) @ Matrix.Rotation(math.radians(38.0), 4, "Z")
    plate("Pansement", band_frame, pill(-0.42, 0.0, 0.42, 0.0, 0.2), 0.0, 0.12, "peau", 0.04)
    plate("Gaze", band_frame, box(0.0, 0.0, 0.34, 0.32), 0.12, 0.03, "creme", 0.02)


def islet(frame, x, y, s):
    points = lambda shape: [(x + a * s, y + b * s) for a, b in shape]
    plate("Terre", frame, points([(-0.86, -0.3), (0.86, -0.3), (0.5, -0.74), (0.05, -0.9), (-0.42, -0.78)]), 0.16, 0.34, "terre", 0.03)
    plate("Herbe", frame, points(box(0.0, -0.2, 1.8, 0.26)), 0.12, 0.44, "vert", 0.04)


def world_box(frame, x, y, color, back):
    # Une boîte ouverte, avec son petit monde dedans.
    plate("Fond", frame, box(x, y, 1.12, 1.12), -0.12, 0.12, back, 0.0)
    for cx, cy, w, h in ((x, y + 0.56, 1.34, 0.2), (x, y - 0.56, 1.34, 0.2), (x - 0.57, y, 0.2, 1.12), (x + 0.57, y, 0.2, 1.12)):
        plate("Bord", frame, box(cx, cy, w, h), -0.14, 0.62, color, 0.05)
    islet(frame, x, y - 0.12, 0.5)


def tree(frame, x, y):
    plate("Tronc", frame, box(x, y, 0.1, 0.34), 0.24, 0.12, "cuir", 0.02)
    ball("Feuilles", frame, x, y + 0.26, 0.32, 0.2, "feuille")


def img_depart_instances():
    # 0.1.3.3 (#442) : deux boîtes séparées, chacune avec son monde : ce qui se passe dans l'une ne touche pas l'autre.
    frame = facing(0.3, 0.05)
    world_box(frame, -0.52, 0.5, "violet", "lavande")
    world_box(frame, 0.52, -0.5, "turquoise", "creme")
    tree(frame, -0.52, 0.5)
    plate("Mont", frame, [(0.22, -0.68), (0.82, -0.68), (0.62, -0.26), (0.46, -0.16)], 0.2, 0.2, "acier", 0.03)


# --- Boutons d'une ligne ---

def img_jouer():
    plate("Triangle", facing(), TRIANGLE, 0.0, 0.3, "vert", 0.09)


def img_info():
    frame = facing()
    plate("Rond", frame, oval(0.0, 0.0, 1.05, 1.05), 0.0, 0.2, "bleu", 0.06)
    plate("Barre", frame, box(0.0, -0.24, 0.32, 0.88), 0.2, 0.1, "blanc", 0.05)
    ball("Point", frame, 0.0, 0.52, 0.24, 0.2, "blanc")


BOOKMARK = [(-0.62, 1.05), (-0.62, -1.05), (0.0, -0.5), (0.62, -1.05), (0.62, 1.05)]


def img_signet():
    # Pas encore enregistrée : seulement le contour.
    inner = [(-0.36, 0.79), (-0.36, -0.48), (0.0, -0.16), (0.36, -0.48), (0.36, 0.79)]
    plate("Contour", facing(), BOOKMARK + [BOOKMARK[0], inner[0]] + inner[::-1], 0.0, 0.22, "violet", 0.0)


def img_signet_plein():
    plate("Signet", facing(), BOOKMARK, 0.0, 0.26, "orange", 0.07)


CHEVRON = [(-0.42, 0.98), (-0.72, 0.68), (-0.04, 0.0), (-0.72, -0.68), (-0.42, -0.98), (0.6, 0.0)]


def img_chevron():
    # Vers la droite : replié.
    plate("Chevron", facing(), CHEVRON, 0.0, 0.24, "violet", 0.04)


def img_chevron_ouvert():
    plate("Chevron", facing(), [(y, -x) for x, y in CHEVRON], 0.0, 0.24, "violet", 0.04)


def screen(frame):
    plate("Ecran", frame, box(0.0, 0.22, 2.1, 1.4), 0.0, 0.16, "acier", 0.07)
    plate("Verre", frame, box(0.0, 0.22, 1.8, 1.1), 0.16, 0.03, "encre", 0.0)
    plate("Pied", frame, box(0.0, -0.66, 0.36, 0.4), 0.0, 0.14, "acier", 0.02)
    plate("Socle", frame, pill(-0.5, -0.92, 0.5, -0.92, 0.11), 0.0, 0.2, "acier", 0.04)


def img_sur_pc():
    frame = facing()
    screen(frame)
    plate("Coche", frame, [(-0.5, 0.3), (-0.3, 0.5), (-0.08, 0.26), (0.42, 0.76), (0.62, 0.56), (-0.08, -0.14)], 0.2, 0.12, "vert", 0.03)


def img_ouvrir_dossier():
    # Un dossier ouvert, et une pastille ronde comme sur une vidéo (choix de l'utilisateur, 25.12) : bord blanc, fond bleu, triangle blanc.
    frame = facing()
    plate("Dos", frame, [(-1.05, -0.95), (1.05, -0.95), (1.05, 0.4), (0.0, 0.4), (-0.2, 0.66), (-1.05, 0.66)], 0.0, 0.1, "or")
    plate("Devant", frame, [(-1.05, -0.95), (0.85, -0.95), (1.2, 0.08), (-0.68, 0.08)], 0.3, 0.14, "jaune", 0.05)
    plate("Bord", frame, oval(0.6, -0.5, 0.62, 0.62), 0.5, 0.12, "blanc", 0.04)
    plate("Fond", frame, oval(0.6, -0.5, 0.49, 0.49), 0.6, 0.08, "bleu", 0.02)
    plate("Triangle", frame, [(0.6 + x * 0.3, -0.5 + y * 0.3) for x, y in TRIANGLE], 0.68, 0.08, "blanc", 0.02)


def img_dossier():
    frame = facing()
    plate("Dos", frame, [(-1.05, -0.95), (1.05, -0.95), (1.05, 0.4), (0.0, 0.4), (-0.2, 0.66), (-1.05, 0.66)], 0.0, 0.1, "or")
    plate("Devant", frame, box(0.0, -0.36, 2.1, 1.18), 0.3, 0.14, "jaune", 0.05)


def img_telecharger():
    # Une flèche qui descend dans un bac : télécharger sans jouer (#273).
    frame = facing()
    plate("Bac", frame, [(-1.1, -0.2), (-1.1, -1.05), (1.1, -1.05), (1.1, -0.2), (0.78, -0.2), (0.78, -0.73), (-0.78, -0.73), (-0.78, -0.2)],
          0.0, 0.24, "acier", 0.05)
    plate("Fleche", frame, arrow_up(0.0, 1.1, -0.54, 0.31, 0.78, 0.74), 0.0, 0.3, "turquoise", 0.06)


def img_instance():
    # Une seule boîte, avec son monde.
    big = facing(0.3, 0.05) @ Matrix.Scale(1.62, 4)
    world_box(big, 0.0, 0.0, "violet", "lavande")
    tree(big, 0.0, 0.0)


def img_plus():
    # Nouvelle instance : juste un plus vert (choix de l'utilisateur).
    plate("Plus", facing(), [(-0.3, -1.0), (0.3, -1.0), (0.3, -0.3), (1.0, -0.3), (1.0, 0.3), (0.3, 0.3), (0.3, 1.0), (-0.3, 1.0), (-0.3, 0.3),
          (-1.0, 0.3), (-1.0, -0.3), (-0.3, -0.3)], 0.0, 0.28, "vert", 0.07)


def img_corbeille():
    # Supprimer : une corbeille, son couvercle un peu ouvert (la croix rouge, elle, ferme l'application).
    frame = facing()
    plate("Bac", frame, [(-0.72, 0.42), (0.72, 0.42), (0.56, -1.1), (-0.56, -1.1)], 0.0, 0.3, "acier", 0.07)
    for x in (-0.3, 0.0, 0.3):
        plate("Rainure", frame, pill(x * 1.1, 0.14, x * 0.9, -0.8, 0.065), 0.3, 0.04, "encre", 0.0)
    lid = frame @ Matrix.Translation((0.0, 0.66, 0.0)) @ Matrix.Rotation(math.radians(9.0), 4, "Z")
    plate("Couvercle", lid, box(0.0, 0.0, 1.8, 0.26), 0.04, 0.34, "rouge", 0.07)
    plate("Poignee", lid, box(0.0, 0.24, 0.56, 0.24), 0.08, 0.24, "rouge", 0.06)


def img_entrer():
    # Entrer dans une instance : une porte entrouverte et la lumière qui en sort. Rien de vert : Jouer (triangle vert) est juste à côté.
    frame = facing()
    plate("Cadre", frame, box(0.0, 0.0, 1.8, 2.2), 0.0, 0.24, "violet", 0.07)
    plate("Lumiere", frame, box(0.0, -0.08, 1.32, 1.8), 0.24, 0.02, "jaune", 0.0)
    plate("Sol", frame, [(-0.1, -0.98), (0.66, -0.98), (1.2, -1.5), (0.06, -1.5)], 0.24, 0.04, "jaune", 0.0)
    plate("Porte", frame, [(-0.66, -0.98), (-0.06, -1.32), (-0.06, 0.98), (-0.66, 0.82)], 0.28, 0.1, "lavande", 0.03)
    ball("Poignee", frame, -0.21, -0.16, 0.42, 0.1, "or")


def img_fusee():
    # Ouvrir le launcher de cette instance.
    rocket(facing())


def cross(x, y, arm, half):
    return [(x - half, y - arm), (x + half, y - arm), (x + half, y - half), (x + arm, y - half), (x + arm, y + half), (x + half, y + half),
            (x + half, y + arm), (x - half, y + arm), (x - half, y + half), (x - arm, y + half), (x - arm, y - half), (x - half, y - half)]


def img_tout_copier():
    # Tout copier dans une nouvelle instance : tous les mondes dans une boîte violette (la couleur d'une instance), et un petit plus vert.
    frame = facing()
    plate("Dos", frame, box(0.0, -0.4, 2.0, 1.3), -0.5, 0.1, "lavande", 0.03)
    for x, y, z in ((-0.54, 0.24, -0.05), (0.54, 0.24, -0.05), (0.0, 0.86, -0.1)):
        globe(frame, x, y, z, 0.47)
    plate("Devant", frame, box(0.0, -0.55, 2.3, 0.96), 0.3, 0.16, "violet", 0.07)
    # Son propre contour sombre, comme les signes de generer_images_mondes.py : sinon il se perd sur la boîte.
    line = plate("PlusContour", frame, cross(0.8, -0.74, 0.49, 0.21), 0.57, 0.13, "encre", 0.0)
    assign(line, principled("Contour", (0.006, 0.0045, 0.01), roughness=1.0, specular=0.0))
    plate("Plus", frame, cross(0.8, -0.74, 0.44, 0.16), 0.6, 0.16, "vert", 0.04)


# --- La Poubelle (0.1.3.6) ---

def round_bin(frame, top):
    # Un bac rond et ouvert : on voit le noir du dedans, ce qui dépasse en sort.
    turned("Bac", frame, 0.0, 0.0, [(0.52, -1.12), (0.58, -1.06), (0.78, top - 0.1)], "acier")
    turned("Bord", frame, 0.0, 0.0, [(0.78, top - 0.14), (0.88, top - 0.1), (0.88, top), (0.82, top + 0.03)], "acier")
    turned("Dedans", frame, 0.0, 0.0, [(0.74, top + 0.03), (0.74, top + 0.035)], "encre", 40, False)
    middle, half = (top - 1.2) / 2, (top + 0.68) / 2
    lean = math.atan2(0.2, top + 0.96)
    radius = 0.58 + (middle + 1.06) * math.tan(lean)
    for angle in (-60, -30, 0, 30, 60):
        rib = frame @ Matrix.Rotation(math.radians(angle), 4, "Y") @ Matrix.Translation((0.0, middle, radius)) @ Matrix.Rotation(lean, 4, "X")
        plate("Rainure", rib, pill(0.0, -half, 0.0, half, 0.07), -0.03, 0.05, "encre", 0.0)


def img_depart_poubelle():
    # Son couvercle levé : un monde et une instance dedans, encore entiers.
    frame = facing(0.2, -0.28)
    round_bin(frame, 0.1)
    globe(frame, 0.38, 0.42, 0.14, 0.5)
    small = frame @ Matrix.Translation((-0.31, 0.47, 0.0)) @ Matrix.Rotation(math.radians(8.0), 4, "Z") @ Matrix.Scale(0.57, 4)
    world_box(small, 0.0, 0.0, "violet", "lavande")
    lid = frame @ Matrix.Translation((-1.04, 0.52, -0.2)) @ Matrix.Rotation(math.radians(34.0), 4, "Z") @ Matrix.Translation((0.9, 0.0, 0.0))
    turned("Couvercle", lid, 0.0, 0.0, [(0.9, 0.0), (0.92, 0.04), (0.9, 0.14), (0.7, 0.24), (0.3, 0.3)], "rouge")
    plate("Poignee", lid, box(0.0, 0.38, 0.5, 0.22), -0.12, 0.24, "rouge", 0.06)


def img_remettre():
    # Reprendre une chose de la Poubelle.
    frame = facing(0.2, -0.28)
    round_bin(frame, 0.0)
    plate("Fleche", frame, arrow_up(0.0, 0.0, 1.46, 0.27, 0.74, 0.74), -0.14, 0.28, "vert", 0.06)


def img_vider():
    # Tout vider : le bac renversé, tout en tombe.
    frame = facing(0.1, 0.0)
    tipped = frame @ Matrix.Translation((-0.45, 0.5, 0.0)) @ Matrix.Rotation(math.radians(-118.0), 4, "Z") @ Matrix.Rotation(math.radians(28.0), 4, "X")
    round_bin(tipped, 0.35)
    globe(frame, 0.3, -0.72, 0.5, 0.48)
    small = frame @ Matrix.Translation((1.12, -0.36, 0.3)) @ Matrix.Rotation(math.radians(24.0), 4, "Z") @ Matrix.Scale(0.62, 4)
    world_box(small, 0.0, 0.0, "violet", "lavande")
    ball("Boule", frame, 1.02, -1.08, 0.4, 0.24, "blanc")


# --- Réparer, « Mon jeu », anciens mondes (0.1.3.6) ---

def img_reparer():
    # Une clé devant un dossier.
    img_dossier()
    tool = facing() @ Matrix.Translation((0.32, -0.28, 0.0)) @ Matrix.Rotation(math.radians(-42.0), 4, "Z")
    jaw = arc(0.0, 0.74, 0.46, -66, 66, 14) + [(0.19, 0.72), (0.0, 0.6), (-0.19, 0.72)] + arc(0.0, 0.74, 0.46, 114, 246, 14)
    foot = arc(0.0, -0.86, 0.34, 124, 416, 26)
    sign("Cle", tool, jaw + foot, FRONT, 0.18, "acier", 0.04)
    plate("Trou", tool, oval(0.0, -0.86, 0.15, 0.15), FRONT + 0.18, 0.02, "encre", 0.0)


def my_game(frame):
    # L'instance par défaut : la même boîte que les autres, avec l'étoile du dossier principal.
    big = frame @ Matrix.Scale(1.62, 4)
    world_box(big, 0.0, 0.0, "violet", "lavande")
    tree(big, 0.0, 0.0)
    gold_star(frame, 0.72, -0.66, 0.82, 1.3)


def img_mon_jeu():
    my_game(facing(0.3, 0.05))


def carton(frame, x, y, width, height, z, depth):
    plate("Carton", frame, box(x, y, width, height), z, depth, "carton", 0.04)
    plate("Ruban", frame, box(x, y + height * 0.29, 0.22, height * 0.42), z + depth, 0.02, "creme", 0.0)
    plate("RubanDessus", frame, box(x, y + height * 0.5, 0.22, 0.04), z + 0.02, depth, "creme", 0.0)


def past_clock(frame, x, y, z):
    # L'horloge du passé : une grosse flèche en fait le tour à l'envers (un sablier faisait penser à un chargement).
    middle, half, end = 0.72, 0.13, math.radians(172.0)
    at = lambda radius, ahead=0.0: (x + math.cos(end) * radius - math.sin(end) * ahead, y + math.sin(end) * radius + math.cos(end) * ahead)
    ring = arc(x, y, middle + half, -132, 172, 40) + [at(middle + 0.36), at(middle, 0.5), at(middle - 0.36)] + arc(x, y, middle - half, 172, -132, 40)
    sign("Cadran", frame, oval(x, y, 0.5, 0.5), z, 0.12, "blanc", 0.03)
    plate("Heures", frame, pill(x, y, x + 0.2, y - 0.1, 0.065), z + 0.12, 0.03, "encre", 0.0)
    plate("Minutes", frame, pill(x, y, x, y + 0.29, 0.065), z + 0.12, 0.03, "encre", 0.0)
    sign("Retour", frame, ring, z + 0.06, 0.16, "orange", 0.04)


def img_anciennes():
    # « Anciennes versions du jeu » : des cartons rangés, et le temps qui remonte.
    frame = facing(0.3, -0.1)
    carton(frame, 0.0, -0.62, 2.1, 1.0, -0.4, 0.8)
    carton(frame, -0.28, 0.36, 1.4, 0.92, -0.35, 0.7)
    past_clock(frame, 0.62, -0.42, 0.5)


def img_copier_mondes():
    # Tous les mondes entrent dans « Mon jeu » : exactement sa boîte, avec son étoile.
    frame = facing(0.3, 0.05)
    my_game(frame @ Matrix.Translation((0.44, -0.44, 0.0)) @ Matrix.Scale(0.98, 4))
    for x, y, z in ((-1.02, 0.3, 0.1), (-0.92, 1.0, 0.0), (-0.2, 1.06, 0.1)):
        globe(frame, x, y, z, 0.42)
    way = frame @ Matrix.Translation((-0.66, 0.66, 0.0)) @ Matrix.Rotation(math.radians(-135.0), 4, "Z")
    sign("Fleche", way, arrow_up(0.0, 0.0, 1.08, 0.19, 0.48, 0.52), 0.86, 0.16, "vert", 0.04)


def img_choisir_mondes():
    # Quatre mondes, deux cochés ; les autres restent gris.
    frame = facing()
    for x, y, chosen in ((-0.62, 0.6, True), (0.62, 0.6, False), (-0.62, -0.6, False), (0.62, -0.6, True)):
        if not chosen:
            ball("Mer", frame, x, y, 0.0, 0.46, "pierre")
            for dx, dy, dz, size in [(-0.45, 0.4, 0.62, 0.42), (0.42, -0.2, 0.72, 0.42), (-0.3, -0.62, 0.55, 0.28)]:
                ball("Terres", frame, x + dx * 0.46, y + dy * 0.46, dz * 0.46, size * 0.46, "acier")
            continue
        globe(frame, x, y, 0.0, 0.52)
        tick = [(-0.22, 0.02), (-0.12, 0.12), (-0.04, 0.03), (0.15, 0.22), (0.25, 0.12), (-0.04, -0.18)]
        sign("Pastille", frame, oval(x + 0.2, y - 0.2, 0.38, 0.38), 0.55, 0.12, "vert", 0.03)
        plate("Coche", frame, [(x + 0.19 + a, y - 0.22 + b) for a, b in tick], 0.67, 0.05, "blanc", 0.0)


def img_plus_tard():
    frame = facing()
    plate("Horloge", frame, oval(0.0, 0.0, 1.05, 1.05), 0.0, 0.22, "violet", 0.06)
    plate("Cadran", frame, oval(0.0, 0.0, 0.82, 0.82), 0.22, 0.03, "blanc", 0.0)
    for x, y in ((0.0, 0.64), (0.64, 0.0), (0.0, -0.64), (-0.64, 0.0)):
        plate("Heure", frame, oval(x, y, 0.07, 0.07), 0.25, 0.02, "acier", 0.0)
    plate("Heures", frame, pill(0.0, 0.0, 0.36, -0.18, 0.09), 0.25, 0.04, "encre", 0.0)
    plate("Minutes", frame, pill(0.0, 0.0, 0.0, 0.52, 0.09), 0.25, 0.04, "encre", 0.0)


# --- Avertissements d'une version, et tout sauvegarder (0.1.3.6) ---

def rounded(corners, radius, count=8):
    """Un contour (sens inverse des aiguilles) aux coins arrondis."""
    made = []
    for k, corner in enumerate(corners):
        here = Vector(corner)
        before, after = (Vector(corners[k - 1]) - here).normalized(), (Vector(corners[(k + 1) % len(corners)]) - here).normalized()
        half = before.angle(after) / 2
        middle = here + (before + after).normalized() * (radius / math.sin(half))
        start = math.degrees(math.atan2(-(middle - here).y, -(middle - here).x))
        turn = 90.0 - math.degrees(half)
        made += arc(middle.x, middle.y, radius, start - turn, start + turn, count)
    return made


def warning(color, level):
    # Un triangle au bord foncé ; dans le bas du bord, un, deux ou trois points : on les reconnaît aussi sans les couleurs.
    frame = facing(0.12, 0.03)
    plate("Bord", frame, rounded([(-1.5, -1.25), (1.5, -1.25), (0.0, 1.45)], 0.3), 0.0, 0.24, "alerte_bord", 0.06)
    plate("Fond", frame, rounded([(-1.04, -0.62), (1.04, -0.62), (0.0, 1.22)], 0.16), 0.24, 0.1, color, 0.04)
    plate("Barre", frame, [(-0.15, -0.06), (0.15, -0.06), (0.23, 0.6), (-0.23, 0.6)], 0.34, 0.06, "alerte_signe", 0.03)
    plate("Point", frame, oval(0.0, -0.36, 0.18, 0.18), 0.34, 0.06, "alerte_signe", 0.03)
    for k in range(level):
        plate("Niveau", frame, oval((k - (level - 1) / 2) * 0.68, -0.94, 0.2, 0.2), 0.24, 0.1, color, 0.03)


def img_panneau_jaune():
    warning("alerte_jaune", 1)


def img_panneau_orange():
    warning("alerte_orange", 2)


def img_panneau_rouge():
    warning("alerte_rouge", 3)


def folder(frame, back, front):
    # Le même que « dossier », avec son propre contour sombre : plusieurs se détachent l'un de l'autre.
    sign("Dos", frame, [(-1.05, -0.95), (1.05, -0.95), (1.05, 0.4), (0.0, 0.4), (-0.2, 0.66), (-1.05, 0.66)], 0.0, 0.1, back)
    plate("Devant", frame, box(0.0, -0.36, 2.1, 1.18), 0.16, 0.12, front, 0.05)


def img_tout_sauvegarder():
    # Tous les dossiers du jeu, et une disquette devant.
    frame = facing(0.2, 0.04)
    for x, y, z, back, front in ((0.5, 0.62, -0.9, "bleu", "ciel"), (0.2, 0.3, -0.45, "violet", "lavande"), (-0.1, 0.0, 0.0, "or", "jaune")):
        folder(frame @ Matrix.Translation((x, y, z)), back, front)
    x, y, z = 0.62, -0.58, FRONT
    sign("Disquette", frame, [(x - 0.72, y - 0.72), (x + 0.72, y - 0.72), (x + 0.72, y + 0.5), (x + 0.5, y + 0.72), (x - 0.72, y + 0.72)], z, 0.2, "turquoise", 0.05)
    plate("Volet", frame, box(x - 0.06, y + 0.45, 0.76, 0.46), z + 0.2, 0.05, "acier", 0.02)
    plate("Fente", frame, box(x + 0.13, y + 0.46, 0.15, 0.3), z + 0.25, 0.01, "encre", 0.0)
    plate("Etiquette", frame, box(x, y - 0.34, 1.02, 0.66), z + 0.2, 0.03, "blanc", 0.0)
    for up in (-0.2, -0.42):
        plate("Ligne", frame, pill(x - 0.34, y + up, x + 0.34, y + up, 0.045), z + 0.23, 0.01, "acier", 0.0)


# --- « Réparer » : un autre dossier, et ce qui n'est pas à sa place (0.1.3.7) ---

def img_autre_dossier():
    # Un dossier venu d'ailleurs, et ce qu'il devient : une nouvelle instance.
    frame = facing(0.2, 0.04)
    folder(frame @ Matrix.Translation((-0.42, 0.5, -0.5)) @ Matrix.Scale(0.98, 4), "bleu", "ciel")
    box_at = frame @ Matrix.Translation((0.62, -0.6, 0.2)) @ Matrix.Scale(1.08, 4)
    world_box(box_at, 0.0, 0.0, "violet", "lavande")
    tree(box_at, 0.0, 0.0)
    way = frame @ Matrix.Translation((-0.72, 0.42, 0.0)) @ Matrix.Rotation(math.radians(-135.0), 4, "Z")
    sign("Fleche", way, arrow_up(0.0, 0.0, 1.2, 0.2, 0.5, 0.54), 1.0, 0.16, "vert", 0.04)


def img_a_ranger():
    # Une flèche qui entre dans un dossier.
    frame = facing()
    img_dossier()
    way = frame @ Matrix.Translation((0.0, 1.2, 0.0)) @ Matrix.Rotation(math.radians(180.0), 4, "Z")
    sign("Fleche", way, arrow_up(0.0, 0.0, 1.6, 0.27, 0.68, 0.7), FRONT, 0.18, "vert", 0.05)


# --- « Mods » et « Stockage » (0.1.3.10) ---

def puzzle_piece(half, knob, by=0.0):
    """Une pièce de puzzle : une bosse en haut et à droite, un creux en bas et à gauche. by : la même, plus large de tant (son contour)."""
    away, edge = knob * 0.6, half + by  # le centre d'un rond, un peu au-delà du bord : le cou est plus étroit que la tête
    out, into = knob + by, knob - by
    neck = math.degrees(math.asin((away - by) / out))
    hole = math.degrees(math.asin((away + by) / into))
    return ([(-edge, -edge)] + arc(0.0, away - half, into, 180 + hole, -hole, 20) + [(edge, -edge)]
            + arc(half + away, 0.0, out, -90 - neck, 90 + neck, 28) + [(edge, edge)]
            + arc(0.0, half + away, out, -neck, 180 + neck, 28) + [(-edge, edge)]
            + arc(away - half, 0.0, into, 90 + hole, -90 - hole, 20))


def img_depart_mods():
    # Un dossier, et une pièce de puzzle qui en dépasse : ce qu'on ajoutera au jeu. Bleu : le jaune est « Réparer ».
    frame = facing(0.2, 0.04)
    folder(frame @ Matrix.Translation((-0.12, 0.1, 0.0)) @ Matrix.Scale(1.06, 4), "bleu", "ciel")
    piece = frame @ Matrix.Translation((0.5, -0.46, 0.0)) @ Matrix.Rotation(math.radians(-14.0), 4, "Z")
    line = plate("Contour", piece, puzzle_piece(0.52, 0.25, RIM), FRONT - 0.03, 0.2, "encre", 0.0)
    assign(line, principled("Contour", (0.006, 0.0045, 0.01), roughness=1.0, specular=0.0))
    plate("Piece", piece, puzzle_piece(0.52, 0.25), FRONT, 0.22, "orange", 0.04)


def img_stockage():
    # Un disque du PC, et sa barre : chaque couleur, une sorte de fichiers.
    frame = facing(0.16, 0.04)
    plate("Boite", frame, soft_box(0.0, 0.0, 2.3, 1.7, 0.2), 0.0, 0.4, "acier", 0.07)
    plate("Plaque", frame, soft_box(0.0, 0.26, 1.9, 0.86, 0.12), 0.4, 0.05, "blanc", 0.02)
    plate("Rond", frame, oval(-0.52, 0.26, 0.31, 0.31), 0.45, 0.05, "violet", 0.02)
    plate("Milieu", frame, oval(-0.52, 0.26, 0.11, 0.11), 0.5, 0.03, "creme", 0.0)
    for y, end in ((0.42, 0.74), (0.12, 0.44)):
        plate("Ligne", frame, pill(0.02, y, end, y, 0.07), 0.45, 0.03, "acier", 0.0)
    plate("Fond", frame, soft_box(0.0, -0.48, 1.94, 0.4, 0.1), 0.4, 0.04, "encre", 0.0)
    at = -0.9
    for width, color in ((0.68, "vert"), (0.46, "turquoise"), (0.3, "orange")):
        plate("Part", frame, box(at + width / 2, -0.48, width - 0.04, 0.27), 0.44, 0.06, color, 0.02)
        at += width


ORDRE = ["depart_mods", "stockage", "autre_dossier", "a_ranger", "depart_poubelle", "remettre", "vider", "reparer", "mon_jeu", "anciennes", "copier_mondes", "choisir_mondes", "plus_tard",
         "panneau_jaune", "panneau_orange", "panneau_rouge", "tout_sauvegarder",
         "corbeille", "entrer", "fusee", "tout_copier", "instance", "plus", "depart_instances", "depart_jouer", "depart_launcher", "depart_plantage", "jouer", "info", "signet", "signet_plein", "chevron", "chevron_ouvert", "sur_pc",
         "ouvrir_dossier", "dossier", "telecharger"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    SIZE = 384 if _name.startswith("depart_") or _name in ("tout_sauvegarder", "reparer", "autre_dossier") else 192  # lu par finish (generer_images_menus.py)
    globals()["img_" + _name]()
    shoot(_studio, "launcher_" + _name)
