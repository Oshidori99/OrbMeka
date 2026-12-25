# OrbMeka 0.1.3.4 (#441) : images des dossiers de mondes, page « Mes mondes » d'une instance (tout original). Même studio, mêmes
# formes et mêmes couleurs que generer_images_launcher.py, lu tel quel sans refaire ses images : son dossier, et un gros signe devant.
# Affichées à environ 28 pixels : chaque signe a son propre contour sombre, sinon il se perd sur le jaune du dossier.
# Résultat : assets/ui/menus/mondes_dossier_<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_mondes.py
# Seulement certaines images : ajouter  -- versions reglages
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_launcher = open(os.path.join(_dossier, "generer_images_launcher.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _launcher, "generer_images_launcher.py doit garder sa liste « ORDRE = [ »"
exec(compile(_launcher[:_launcher.index("\nORDRE = [")], "generer_images_launcher.py", "exec"))

RIM = 0.04  # largeur du contour sombre d'un signe
FRONT = 0.5  # juste devant le dossier


# --- Signes ---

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


def clock(frame, x, y):
    r = 0.65
    sign("Horloge", frame, oval(x, y, r, r), FRONT, 0.14, "violet", 0.04)
    plate("Cadran", frame, oval(x, y, r * 0.76, r * 0.76), FRONT + 0.14, 0.03, "blanc", 0.0)
    plate("Heures", frame, pill(x, y, x + 0.25, y - 0.12, 0.075), FRONT + 0.17, 0.03, "encre", 0.0)
    plate("Minutes", frame, pill(x, y, x, y + 0.33, 0.075), FRONT + 0.17, 0.03, "encre", 0.0)


def gold_star(frame, x, y):
    points = [(x + math.cos(math.radians(90 + k * 36)) * r, y + math.sin(math.radians(90 + k * 36)) * r) for k, r in enumerate([0.5, 0.27] * 5)]
    sign("Etoile", frame, points, FRONT + 0.2, 0.12, "jaune", 0.03)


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


def img_dossier_reglages():
    # « Propriétés du dossier ».
    img_dossier()
    gear(facing(), *RIGHT)


ORDRE = ["versions", "principal", "protege", "versions_protege", "principal_protege", "reglages"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_dossier_" + _name]()
    shoot(_studio, "mondes_dossier_" + _name)
