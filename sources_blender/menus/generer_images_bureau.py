# OrbMeka Bureau 0.3 : l'application « Joueurs », une version du jeu présente à plusieurs endroits ou seulement ici, les corbeilles
# rouges (supprimer l'original), le raccourci vers un monde, et le choix sombre, clair ou automatique (tout original). Même studio, mêmes formes et mêmes couleurs que
# generer_images_launcher.py et generer_images_mondes.py (le cadenas), lus tels quels sans refaire leurs images. Les deux « version_ » se lisent à 28 pixels : gros objets, rien de fin.
# Résultat : assets/ui/menus/launcher_<nom>.png et reglage_apparence.png (384 × 384). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_bureau.py
# Seulement certaines images : ajouter  -- launcher_joueurs reglage_apparence
# Toutes refaites : les scènes vont aussi dans ..\Blender\images_bureau.blend (hors du dépôt), une collection par image.
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_mondes = open(os.path.join(_dossier, "generer_images_mondes.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _mondes, "generer_images_mondes.py doit garder sa liste « ORDRE = [ »"
exec(compile(_mondes[:_mondes.index("\nORDRE = [")], "generer_images_mondes.py", "exec"))

BLEND = os.path.join(os.path.dirname(GAME), "Blender", "images_bureau.blend")
TONS["gris_clair"] = (0.68, 0.7, 0.78)
SIZE = 384  # lu par finish (generer_images_menus.py)


def dark(made):
    """La matière du contour des signes, pour une forme déjà faite."""
    return assign(made, principled("Contour", (0.006, 0.0045, 0.01), roughness=1.0, specular=0.0))


# --- « Joueurs » ---

def bust(frame, x, y, z, s, shirt, skin, outline=False):
    # Un buste tout simple, sans visage ni cheveux : n'importe quel joueur.
    shoulders = arc(x, y - 0.95 * s, 0.86 * s, 0, 180, 32, 0.98)
    if outline:
        # Son contour sombre le détache de celui de derrière.
        dark(plate("EpaulesContour", frame, grown(shoulders, 0.05), z + 0.12 * s, 0.1, "encre", 0.0))
        dark(plate("TeteContour", frame, oval(x, y + 0.4 * s, 0.5 * s + 0.05, 0.5 * s + 0.05), z - 0.05, 0.1, "encre", 0.0))
    plate("Epaules", frame, shoulders, z - 0.25 * s, 0.55 * s, shirt, 0.15 * s)
    ball("Tete", frame, x, y + 0.4 * s, z + 0.05, 0.5 * s, skin)


def img_launcher_joueurs():
    frame = facing(0.2, 0.05)
    bust(frame, 0.72, 0.24, -0.8, 1.0, "orange", "cuir")
    bust(frame, -0.4, -0.12, 0.2, 1.08, "turquoise", "peau", True)


def img_launcher_joueur():
    # Un seul, posé dans un rond de n'importe quelle couleur : le corps gris clair se voit sur toutes.
    bust(facing(0.2, 0.05), 0.0, 0.0, 0.0, 1.0, "gris_clair", "peau")


def img_launcher_code():
    # Le cadenas fermé des dossiers protégés, seul.
    padlock(facing(0.2, 0.05), 0.0, 0.0)


# --- Où est une version du jeu ---

def game_box(frame, x, y, side, color):
    # Une boîte fermée : une version du jeu (une instance, elle, est une boîte ouverte avec son monde).
    # Vue un peu d'en haut : son dessus se voit, avec le ruban adhésif qui la ferme (le même que « anciennes »).
    plate("Boite", frame, box(x, y, side, side), -side * 0.7, side * 0.7, color, 0.05)
    plate("Ruban", frame, box(x, y + side * 0.28, side * 0.24, side * 0.42), 0.0, 0.03, "creme", 0.0)
    plate("RubanDessus", frame, box(x, y + side / 2, side * 0.24, 0.05), -side * 0.66, side * 0.64, "creme", 0.0)


def img_launcher_version_partagee():
    # La même boîte à deux endroits, tenues par un maillon.
    frame = facing(0.22, -0.3)
    game_box(frame, -0.66, 0.6, 1.16, "turquoise")
    game_box(frame, 0.66, -0.6, 1.16, "turquoise")
    link = frame @ Matrix.Rotation(math.radians(-45.0), 4, "Z")
    long, out, into = 0.4, 0.38, 0.17
    ring = lambda by: pill(-long, 0.0, long, 0.0, out + by) + [pill(-long, 0.0, long, 0.0, out + by)[0]]
    hole = lambda by: [pill(-long, 0.0, long, 0.0, into - by)[0]] + pill(-long, 0.0, long, 0.0, into - by)[::-1]
    dark(plate("MaillonContour", link, ring(0.07) + hole(0.07), 0.23, 0.14, "encre", 0.0))
    plate("Maillon", link, ring(0.0) + hole(0.0), 0.2, 0.2, "jaune", 0.0)


def img_launcher_version_ici():
    # Une seule boîte, et le repère d'une carte : elle n'est qu'ici.
    frame = facing(0.22, -0.3)
    game_box(frame, -0.2, -0.2, 1.8, "violet")
    x, y, r = 0.42, 0.66, 0.62
    drop = arc(x, y, r, -32, 212, 36) + [(x, y - 1.3)]
    dark(plate("RepereContour", frame, grown(drop, 0.08), 0.23, 0.14, "encre", 0.0))
    plate("Repere", frame, drop, 0.2, 0.22, "rouge", 0.05)
    plate("Rond", frame, oval(x, y, 0.27, 0.27), 0.42, 0.03, "blanc", 0.0)


# --- Supprimer l'original ---

def red_bin(frame, top, lid_y, angle):
    # La corbeille de « corbeille », toute rouge.
    plate("Bac", frame, [(-0.8, top), (0.8, top), (0.62, -1.1), (-0.62, -1.1)], 0.0, 0.8, "rouge", 0.07)
    for x in (-0.32, 0.0, 0.32):
        plate("Rainure", frame, pill(x * 1.1, top - 0.28, x * 0.9, -0.8, 0.075), 0.8, 0.04, "encre", 0.0)
    lid = frame @ Matrix.Translation((-0.1, lid_y, 0.1)) @ Matrix.Rotation(math.radians(angle), 4, "Z")
    plate("Couvercle", lid, box(0.0, 0.0, 1.8, 0.26), 0.04, 0.5, "rouge", 0.07)
    plate("Poignee", lid, box(0.0, 0.24, 0.56, 0.24), 0.12, 0.34, "rouge", 0.06)


def img_launcher_corbeille_original():
    # Le monde lui-même dedans : « corbeille » n'enlève qu'ici, celle-ci supprime le vrai. Seulement pour un monde.
    frame = facing()
    globe(frame, 0.0, 0.5, 0.1, 0.62)
    red_bin(frame, 0.3, 1.24, 16.0)


def img_launcher_corbeille_rouge():
    # Pareil, sans monde : une version du jeu, une instance ou une copie.
    red_bin(facing(), 0.42, 0.78, 9.0)


# --- Raccourci vers un monde ---

def img_launcher_monde_raccourci():
    frame = facing(0.12, 0.04)
    globe(frame, 0.14, 0.14, 0.0, 1.0)
    x, y, z = -0.56, -0.56, 1.0
    sign("Bord", frame, oval(x, y, 0.56, 0.56), z, 0.12, "blanc", 0.03)
    plate("Fond", frame, oval(x, y, 0.45, 0.45), z + 0.12, 0.03, "bleu", 0.0)
    # Une flèche courbe : elle part d'en bas à gauche et finit vers la droite.
    top = bend((-0.3, -0.27), (-0.3, 0.17), (0.05, 0.17), 12) + [(0.05, 0.17), (0.05, 0.33), (0.34, 0.06), (0.05, -0.21), (0.05, -0.05)]
    under = bend((0.05, -0.05), (-0.12, -0.05), (-0.15, -0.27), 12)[1:] + [(-0.15, -0.27)]
    plate("Fleche", frame, [(x + a, y + b) for a, b in top + under], z + 0.15, 0.04, "blanc", 0.0)


# --- Sombre, clair ou automatique ---

def img_reglage_apparence():
    # Une fenêtre à moitié claire, à moitié sombre (« jour_nuit », la durée du jour, n'a pas de fenêtre).
    frame = facing(0.16, 0.04)
    side, r = 1.0, 0.24
    plate("Cadre", frame, soft_box(0.0, 0.0, 2.3, 2.3, 0.36), 0.0, 0.3, "acier", 0.07)
    plate("Clair", frame, [(0.0, side)] + arc(-side + r, side - r, r, 90, 180, 8) + arc(-side + r, -side + r, r, 180, 270, 8) + [(0.0, -side)], 0.3, 0.04, "ciel", 0.0)
    plate("Sombre", frame, [(0.0, -side)] + arc(side - r, -side + r, r, -90, 0, 8) + arc(side - r, side - r, r, 0, 90, 8) + [(0.0, side)], 0.3, 0.04, "encre", 0.0)
    for angle in (108, 144, 180, 216, 252):
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        plate("Rayon", frame, pill(c * 0.74, s * 0.74, c * 0.86, s * 0.86, 0.075), 0.34, 0.06, "orange", 0.0)
    plate("Soleil", frame, arc(0.0, 0.0, 0.56, 90, 270, 32), 0.34, 0.12, "jaune", 0.03)
    # Un croissant : l'autre moitié du même rond, creusée.
    plate("Lune", frame, arc(0.0, 0.0, 0.62, -90, 90, 32) + arc(-0.4, 0.0, 0.738, 57.2, -57.2, 32)[1:-1], 0.34, 0.12, "creme", 0.0)


ORDRE = ["launcher_joueurs", "launcher_joueur", "launcher_code", "launcher_version_partagee", "launcher_version_ici", "launcher_corbeille_original", "launcher_corbeille_rouge", "launcher_monde_raccourci", "reglage_apparence"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    globals()["img_" + _name]()
    shoot(_studio, _name)
    # Gardée pour le .blend, cachée : clear_subject l'effacerait.
    _kept = bpy.data.collections.new(_name)
    _studio.collection.children.link(_kept)
    for _made in [made for made in _studio.objects if made.get("sujet")]:
        for _place in list(_made.users_collection):
            _place.objects.unlink(_made)
        _kept.objects.link(_made)
        del _made["sujet"]
    _kept.hide_render = _kept.hide_viewport = True
if not _only:
    _kept.hide_render = _kept.hide_viewport = False
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, check_existing=False, compress=True)
