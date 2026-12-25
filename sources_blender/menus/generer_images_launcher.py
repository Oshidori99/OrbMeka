# OrbMeka 0.1.3.1 (#251) : images de l'écran de départ (Jouer, Launcher, Rapport de plantage) et des boutons du launcher
# (tout original). Même studio, mêmes formes et mêmes couleurs que generer_images_reglages.py, lu tel quel.
# Résultat : assets/ui/menus/launcher_<nom>.png (192 × 192), et les trois du départ en 384 × 384 (affichées en grand).
# Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_launcher.py
# Seulement certaines images : ajouter  -- signet info
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_reglages = open(os.path.join(_dossier, "generer_images_reglages.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _reglages, "generer_images_reglages.py doit garder sa liste « ORDRE = [ »"
exec(compile(_reglages[:_reglages.index("\nORDRE = [")], "generer_images_reglages.py", "exec"))

TRIANGLE = [(-0.62, -0.95), (0.98, 0.0), (-0.62, 0.95)]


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


def img_depart_launcher():
    # Trois versions empilées ; celle du dessus descend sur l'ordinateur.
    frame = facing(0.3, 0.05)
    for k, (y, color) in enumerate([(-0.86, "violet"), (-0.42, "lavande"), (0.02, "turquoise")]):
        plate("Version%d" % k, frame, box(0.0, y, 1.9, 0.34), -0.1, 0.62, color, 0.08)
        ball("Point%d" % k, frame, -0.68, y, 0.52, 0.09, "jaune")
    plate("Fleche", frame, [(x, 1.32 - y) for x, y in arrow_up(0.0, 0.1, 1.02, 0.17, 0.44, 0.46)], 0.05, 0.3, "jaune", 0.05)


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
    # Un dossier ouvert, et la flèche qui en sort : l'explorateur de l'ordinateur.
    frame = facing()
    plate("Dos", frame, [(-1.05, -0.95), (1.05, -0.95), (1.05, 0.4), (0.0, 0.4), (-0.2, 0.66), (-1.05, 0.66)], 0.0, 0.1, "or")
    plate("Devant", frame, [(-1.05, -0.95), (0.85, -0.95), (1.2, 0.08), (-0.68, 0.08)], 0.3, 0.14, "jaune", 0.05)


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


ORDRE = ["depart_jouer", "depart_launcher", "depart_plantage", "jouer", "info", "signet", "signet_plein", "chevron", "chevron_ouvert", "sur_pc",
         "ouvrir_dossier", "dossier", "telecharger"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    SIZE = 384 if _name.startswith("depart_") else 192  # lu par finish (generer_images_menus.py)
    globals()["img_" + _name]()
    shoot(_studio, "launcher_" + _name)
