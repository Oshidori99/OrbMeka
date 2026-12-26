# OrbMeka 0.1.3.4 (#441) : images des dossiers de mondes, page « Mes mondes » d'une instance (tout original). Même studio, mêmes
# formes et mêmes couleurs que generer_images_launcher.py, lu tel quel sans refaire ses images : son dossier, et un gros signe devant.
# Affichées à environ 28 pixels : chaque signe a son propre contour sombre, sinon il se perd sur le jaune du dossier.
# Résultat : assets/ui/menus/mondes_<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_mondes.py
# Seulement certaines images : ajouter  -- dossier_versions reprendre
# 0.1.3.6 (#448, #449) : l'exception d'un sous-dossier (cadenas ouvert), et « Reprendre tes anciens mondes ».
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_launcher = open(os.path.join(_dossier, "generer_images_launcher.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _launcher, "generer_images_launcher.py doit garder sa liste « ORDRE = [ »"
exec(compile(_launcher[:_launcher.index("\nORDRE = [")], "generer_images_launcher.py", "exec"))


# --- Signes ---

def clock(frame, x, y):
    r = 0.65
    sign("Horloge", frame, oval(x, y, r, r), FRONT, 0.14, "violet", 0.04)
    plate("Cadran", frame, oval(x, y, r * 0.76, r * 0.76), FRONT + 0.14, 0.03, "blanc", 0.0)
    plate("Heures", frame, pill(x, y, x + 0.25, y - 0.12, 0.075), FRONT + 0.17, 0.03, "encre", 0.0)
    plate("Minutes", frame, pill(x, y, x, y + 0.33, 0.075), FRONT + 0.17, 0.03, "encre", 0.0)


def padlock(frame, x, y):
    # L'anse d'abord : le corps passe devant ses deux pieds, le cadenas est donc fermé.
    hoop = [(x + 0.35, y - 0.1)] + arc(x, y + 0.23, 0.35, 0, 180, 20) + [(x - 0.35, y - 0.1), (x - 0.18, y - 0.1)] + arc(x, y + 0.23, 0.18, 180, 0, 20) + [(x + 0.18, y - 0.1)]
    sign("Anse", frame, hoop, FRONT, 0.12, "acier", 0.03)
    sign("Corps", frame, soft_box(x, y - 0.27, 1.04, 0.72, 0.1), FRONT + 0.06, 0.18, "turquoise", 0.06)
    plate("Trou", frame, oval(x, y - 0.2, 0.11, 0.11), FRONT + 0.24, 0.02, "encre", 0.0)
    plate("Fente", frame, box(x, y - 0.36, 0.11, 0.24), FRONT + 0.24, 0.02, "encre", 0.0)


def gear(frame, x, y):
    teeth, low, high = 8, 0.49, 0.7
    points = [(x + math.cos((t + part) / teeth * math.tau) * r, y + math.sin((t + part) / teeth * math.tau) * r)
              for t in range(teeth) for part, r in [(0.0, low), (0.16, low), (0.27, high), (0.73, high), (0.84, low)]]
    sign("Engrenage", frame, points, FRONT, 0.16, "acier", 0.03)
    plate("Trou", frame, oval(x, y, 0.23, 0.23), FRONT + 0.16, 0.02, "encre", 0.0)


# --- Dossiers ---

RIGHT = (0.55, -0.55)
LEFT = (-0.62, -0.5)


def img_dossier_versions():
    # « Versions sécurisées ».
    img_dossier()
    clock(facing(), *RIGHT)


def img_dossier_principal():
    # « Versions sécurisées principale » : l'horloge et son étoile, un seul dossier.
    img_dossier()
    clock(facing(), 0.46, -0.62)
    gold_star(facing(), 0.86, 0.03)


def img_dossier_protege():
    img_dossier()
    padlock(facing(), *RIGHT)


def img_dossier_versions_protege():
    img_dossier_versions()
    padlock(facing(), *LEFT)


def img_dossier_principal_protege():
    img_dossier_principal()
    padlock(facing(), *LEFT)


def open_padlock(frame, x, y):
    # Une exception : l'anse levée, un pied hors du corps ; orange, pour se distinguer du cadenas fermé même en petit.
    swing = frame @ Matrix.Translation((x + 0.265, y - 0.02, 0.0)) @ Matrix.Rotation(math.radians(-24.0), 4, "Z")
    hoop = [(0.085, -0.2)] + arc(-0.265, 0.3, 0.35, 0, 180, 20) + [(-0.615, 0.12), (-0.445, 0.12)] + arc(-0.265, 0.3, 0.18, 180, 0, 20) + [(-0.085, -0.2)]
    sign("Anse", swing, hoop, FRONT, 0.12, "acier", 0.03)
    sign("Corps", frame, soft_box(x, y - 0.27, 1.04, 0.72, 0.1), FRONT + 0.06, 0.18, "orange", 0.06)
    plate("Trou", frame, oval(x, y - 0.2, 0.11, 0.11), FRONT + 0.24, 0.02, "encre", 0.0)
    plate("Fente", frame, box(x, y - 0.36, 0.11, 0.24), FRONT + 0.24, 0.02, "encre", 0.0)


def img_dossier_exception():
    img_dossier()
    open_padlock(facing(), *RIGHT)


def img_dossier_versions_exception():
    img_dossier_versions()
    open_padlock(facing(), *LEFT)


def img_reprendre():
    # Une grande planète, et la flèche qui revient en arrière.
    frame = facing()
    globe(frame, 0.0, 0.0, 0.0, 1.0)
    x, y, neck, tail = 0.62, -0.62, 0.1, -0.12
    back = [(neck - 0.62, y + 0.36), (neck, y - 0.12), (neck, y + 0.2)] + arc(x, y, 0.2, 90, -90, 14) + [(tail, y - 0.2), (tail, y - 0.52)]
    back += arc(x, y, 0.52, -90, 90, 24) + [(neck, y + 0.52), (neck, y + 0.84)]
    sign("Retour", frame, back, 1.05, 0.16, "vert", 0.04)


def img_dossier_reglages():
    # « Propriétés du dossier ».
    img_dossier()
    gear(facing(), *RIGHT)


ORDRE = ["dossier_versions", "dossier_principal", "dossier_protege", "dossier_versions_protege", "dossier_principal_protege", "dossier_exception",
         "dossier_versions_exception", "dossier_reglages", "reprendre"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_" + _name]()
    shoot(_studio, "mondes_" + _name)
