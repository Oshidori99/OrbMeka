# OrbMeka 0.1.4.1 (#529) : images de « Trier » et « Filtrer » dans « Mes mondes » (tout original). Même studio, mêmes formes et mêmes couleurs que
# generer_images_pinceau.py, lu tel quel sans refaire ses images.
# Règles : lisible à 28 points sur fond sombre et clair ; un seul gros objet, un signe au plus par-dessus. Le « + » vert : quand le monde a été créé ; le triangle
# bleu : quand on y a joué.
# Résultat : assets/ui/menus/<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_tri.py
# Seulement certaines images : ajouter  -- trier tri_creation
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_pinceau = open(os.path.join(_dossier, "generer_images_pinceau.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _pinceau, "generer_images_pinceau.py doit garder sa liste « ORDRE = [ »"
exec(compile(_pinceau[:_pinceau.index("\nORDRE = [")], "generer_images_pinceau.py", "exec"))


# --- Formes de ces images ---

def calendrier(frame):
    """Une feuille de calendrier : son bandeau, ses deux anneaux, ses jours."""
    plate("Feuille", frame, box(-0.08, -0.02, 2.0, 1.9), 0.0, 0.2, "blanc", 0.06)
    plate("Bandeau", frame, box(-0.08, 0.68, 2.0, 0.5), 0.16, 0.1, "rouge", 0.04)
    for x in (-0.6, 0.44):
        plate("Anneau", frame, pill(x, 0.78, x, 1.14, 0.1), 0.22, 0.12, "encre", 0.03)
    for row in range(2):
        for column in range(3):
            plate("Jour", frame, box(-0.66 + column * 0.58, 0.12 - row * 0.52, 0.34, 0.3), 0.2, 0.04, "lavande", 0.0)


def badge_jouer(frame, x, y, z):
    """Une pastille bleue et son triangle : jouer."""
    plate("Bord", frame, oval(x, y, 0.62, 0.62), z, 0.12, "blanc", 0.04)
    plate("Fond", frame, oval(x, y, 0.49, 0.49), z + 0.1, 0.08, "bleu", 0.02)
    plate("Triangle", frame, [(x - 0.17, y - 0.27), (x + 0.3, y), (x - 0.17, y + 0.27)], z + 0.18, 0.05, "blanc", 0.0)


def croix(frame, x, y, z):
    """La croix rouge de « supprimer », en petit : enlever tout le tri, ou tout le filtre."""
    for angle in (45, -45):
        there = frame @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(angle), 4, "Z")
        plate("Bord", there, box(0.0, 0.0, 1.5, 0.56), 0.0, 0.1, "blanc", 0.03)
    for angle in (45, -45):
        there = frame @ Matrix.Translation((x, y, z + 0.1)) @ Matrix.Rotation(math.radians(angle), 4, "Z")
        plate("Croix", there, box(0.0, 0.0, 1.32, 0.36), 0.0, 0.14, "rouge", 0.04)


# --- Les deux boutons ---

def img_trier():
    # Des lignes de la plus longue à la plus courte, et le sens.
    frame = facing()
    lignes(frame)
    plate("Fleche", frame @ Matrix.Translation((0.68, 0.0, 0.1)) @ Matrix.Rotation(math.pi, 4, "Z"), arrow_up(0.0, -0.72, 1.02, 0.17, 0.46, 0.55), 0.0, 0.22, "orange", 0.04)


def lignes(frame):
    for y, width, color in [(0.78, 1.5, "bleu"), (0.26, 1.16, "turquoise"), (-0.26, 0.82, "vert"), (-0.78, 0.48, "jaune")]:
        plate("Ligne", frame, box(-1.1 + width / 2, y, width, 0.34), 0.0, 0.2, color, 0.06)


def img_trier_enlever():
    frame = facing()
    lignes(frame)
    croix(frame, 0.5, -0.45, 0.3)


def img_filtrer():
    entonnoir(facing())


def img_filtrer_enlever():
    frame = facing()
    entonnoir(frame)
    croix(frame, 0.5, -0.45, 0.4)


def entonnoir(frame):
    plate("Cone", frame, [(-1.0, 0.62), (1.0, 0.62), (0.26, -0.26), (0.26, -1.12), (-0.26, -0.82), (-0.26, -0.26)], 0.0, 0.3, "turquoise", 0.07)
    plate("Bord", frame, box(0.0, 0.8, 2.3, 0.42), -0.04, 0.38, "bleu", 0.08)


# --- Le sens d'un niveau ---

def img_tri_montant():
    plate("Fleche", facing(), arrow_up(0.0, -1.05, 1.1, 0.3, 0.86, 0.92), 0.0, 0.32, "vert", 0.06)


def img_tri_descendant():
    plate("Fleche", facing() @ Matrix.Rotation(math.pi, 4, "Z"), arrow_up(0.0, -1.05, 1.1, 0.3, 0.86, 0.92), 0.0, 0.32, "orange", 0.06)


def img_tri_avant():
    # Ce niveau passe avant celui d'à côté.
    plate("Fleche", facing() @ Matrix.Rotation(math.pi / 2, 4, "Z"), arrow_up(0.0, -0.9, 1.0, 0.26, 0.74, 0.86), 0.0, 0.3, "violet", 0.06)


# --- Ce qu'on compare ---

def img_tri_nom():
    # A, puis Z.
    frame = facing()
    a = [(-1.24, -0.85), (-0.9, -0.85), (-0.79, -0.42), (-0.33, -0.42), (-0.22, -0.85), (0.12, -0.85), (-0.38, 0.95), (-0.74, 0.95)]
    carve(plate("A", frame, a, 0.0, 0.26, "bleu", 0.04), plate("Creux", frame, [(-0.7, -0.1), (-0.42, -0.1), (-0.56, 0.45)], -0.2, 0.8, "bleu", 0.0), "bleu")
    z = [(0.24, -0.85), (1.2, -0.85), (1.2, -0.5), (0.68, -0.5), (1.2, 0.6), (1.2, 0.95), (0.28, 0.95), (0.28, 0.6), (0.78, 0.6), (0.24, -0.5)]
    plate("Z", frame, z, 0.0, 0.26, "orange", 0.04)


def img_tri_creation():
    frame = facing()
    calendrier(frame)
    badge_plus(frame, 0.6, -0.6, 0.3)


def img_tri_partie():
    frame = facing()
    calendrier(frame)
    badge_jouer(frame, 0.6, -0.6, 0.3)


def img_tri_version():
    # La boîte du jeu, neuve.
    frame = facing()
    plate("Boite", frame, box(-0.1, 0.05, 1.9, 1.9), -1.1, 1.3, "violet", 0.06)
    plate("Ruban", frame, box(-0.1, 0.56, 0.46, 0.8), 0.2, 0.04, "creme", 0.0)
    plate("RubanDessus", frame, box(-0.1, 1.0, 0.46, 0.06), -1.1, 1.3, "creme", 0.0)
    badge_plus(frame, 0.56, -0.58, 0.3)


# --- Tous les dossiers ---

def img_tri_partout():
    frame = facing()
    for x, y, z in [(-0.32, 0.34, 0.0), (0.0, 0.0, 0.5), (0.32, -0.34, 1.0)]:
        folder(frame @ Matrix.Translation((x, y, z)) @ Matrix.Scale(0.76, 4))


ORDRE = ["trier", "trier_enlever", "filtrer", "filtrer_enlever", "tri_montant", "tri_descendant", "tri_avant", "tri_nom", "tri_creation", "tri_partie", "tri_version", "tri_partout"]

_studio = studio()
_studio.eevee.taa_render_samples = 24  # assez pour une image réduite quatre fois
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_" + _name]()
    shoot(_studio, _name)
