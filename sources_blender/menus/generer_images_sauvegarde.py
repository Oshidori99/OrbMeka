# OrbMeka 0.1.4 (#196, #197, #156, #260, #488) : images du menu pause, de la sauvegarde automatique, du terrain, de la mise à jour d'un monde et des
# qualités vidéo (tout original). Même studio, mêmes formes et mêmes couleurs que generer_images_pinceau.py, lu tel quel sans refaire ses images.
# Règles : lisible à 28 points sur fond sombre et clair ; un seul gros objet, un signe au plus par-dessus ; jamais un cube de terre et d'herbe.
# Résultat : assets/ui/menus/<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_sauvegarde.py
# Seulement certaines images : ajouter  -- pause_sauvegarder qualite_nouvelle
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_pinceau = open(os.path.join(_dossier, "generer_images_pinceau.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _pinceau, "generer_images_pinceau.py doit garder sa liste « ORDRE = [ »"
exec(compile(_pinceau[:_pinceau.index("\nORDRE = [")], "generer_images_pinceau.py", "exec"))


# --- Formes de ces images ---

def coffret(frame, x=0.0, y=0.0, size=1.0, body="turquoise", label="blanc", world=True):
    """Le petit boîtier où un monde se garde : un coin coupé, un volet en haut, une étiquette avec le monde dessus."""
    def at(points):
        return [(x + px * size, y + py * size) for px, py in points]
    plate("Boitier", frame, at([(-0.98, -0.98), (0.98, -0.98), (0.98, 0.66), (0.66, 0.98), (-0.98, 0.98)]), 0.0, 0.24 * size, body, 0.05 * size)
    plate("Volet", frame, at(box(-0.08, 0.68, 1.0, 0.56)), 0.24 * size, 0.05, "acier", 0.02)
    plate("Fente", frame, at(box(0.16, 0.68, 0.22, 0.4)), 0.24 * size + 0.05, 0.02, "encre", 0.0)
    plate("Etiquette", frame, at(box(0.0, -0.4, 1.5, 1.02)), 0.24 * size, 0.05, label, 0.02)
    if world:
        plate("Mer", frame, [(x + px, y + py) for px, py in oval(0.0, -0.4 * size, 0.4 * size, 0.4 * size)], 0.24 * size + 0.05, 0.05, "bleu", 0.0)
        for dx, dy, w, h, angle in [(-0.12, -0.27, 0.2, 0.13, 25), (0.14, -0.5, 0.16, 0.12, -20)]:
            plate("Terres", frame, [(x + px, y + py) for px, py in oval(dx * size, dy * size, w * size, h * size, angle)], 0.24 * size + 0.1, 0.03, "vert", 0.0)


def sortir(frame, color):
    """La grosse flèche qui s'en va, à droite."""
    turn = frame @ Matrix.Translation((0.5, -0.52, 0.42)) @ Matrix.Rotation(math.radians(-90.0), 4, "Z")
    plate("Bord", turn, arrow_up(0.0, -0.74, 0.86, 0.32, 0.66, 0.72), 0.0, 0.1, "blanc", 0.03)
    plate("Fleche", turn, arrow_up(0.0, -0.62, 0.68, 0.2, 0.46, 0.52), 0.08, 0.12, color, 0.03)


def etoile(frame, x=0.0, y=0.0, size=1.0, color="jaune"):
    points = []
    for k in range(10):
        a, r = math.radians(90 + k * 36), size * (0.5 if k % 2 else 1.05)
        points.append((x + math.cos(a) * r, y + math.sin(a) * r))
    plate("Etoile", frame, points, 0.0, 0.32, color, 0.08 * size)


# --- Menu pause (#196) ---

def img_pause_sauvegarder():
    coffret(facing())


def img_pause_sauvegarder_quitter():
    frame = facing()
    coffret(frame, -0.18, 0.14, 0.9)
    sortir(frame, "vert")


def img_pause_quitter_sans():
    # Le boîtier gris et barré : rien n'est gardé.
    frame = facing()
    coffret(frame, -0.18, 0.14, 0.9, "acier", "lavande", False)
    bar = frame @ Matrix.Translation((-0.18, 0.14, 0.32)) @ Matrix.Rotation(math.radians(45.0), 4, "Z")
    plate("Barre", bar, box(0.0, 0.0, 2.3, 0.26), 0.0, 0.1, "rouge", 0.03)
    sortir(frame, "rouge")


# --- Réglages (#197, #156) ---

def img_reglage_sauvegarde():
    # Le boîtier et l'horloge : tout seul, de temps en temps.
    frame = facing()
    coffret(frame, -0.16, 0.16, 0.9)
    clock(0.52, -0.52, 0.62, "orange")


def img_reglage_terrain():
    # Un tas de sable, et du sable qui descend.
    frame = facing(0.15, 0.0)
    plate("Tas", frame, bend((-1.15, -0.95), (-0.45, -0.75), (0.0, 0.05), 14) + bend((0.0, 0.05), (0.45, -0.75), (1.15, -0.95), 14), -0.1, 0.42, "sable", 0.08)
    for x, y, r in [(-0.62, 0.62, 0.2), (0.66, 0.72, 0.17), (0.5, 0.22, 0.12)]:
        ball("Grain", frame, x, y, 0.1, r, "sable")
    plate("Fleche", frame, arrow_up(0.0, 1.15, 0.12, 0.19, 0.46, 0.5), 0.32, 0.16, "orange", 0.04)


# --- Mettre à jour un monde (#260) ---

def img_monde_mettre_a_jour():
    # Le monde, et une flèche qui en fait le tour.
    frame = facing()
    globe(frame, 0.0, 0.0, 0.0, 0.62)
    for start in (100, 280):
        plate("Tour", frame, ribbon_arrow(arc(0.0, 0.0, 0.92, start, start - 118, 26), 0.13, 0.31, 0.36), 0.12, 0.18, "jaune", 0.03)


def img_monde_constructions():
    # Un petit mur avec sa porte, et un trou creusé devant.
    ground = block("Sol", (-1.25, -1.15, -0.55), (1.25, 0.75, 0.0), "terre")
    carve(ground, block("Trou", (-0.95, -0.95, -0.3), (0.35, -0.2, 0.2), "jaune", 0.0))
    for index, (left, right, low, high, color) in enumerate([(-1.05, -0.4, 0.0, 0.5, "pierre"), (0.4, 1.05, 0.0, 0.5, "acier"), (-1.05, -0.4, 0.52, 1.02, "acier"),
                                                             (0.4, 1.05, 0.52, 1.02, "pierre"), (-1.05, 0.0, 1.04, 1.5, "pierre"), (0.02, 1.05, 1.04, 1.5, "acier")]):
        block("Pierre%d" % index, (left, 0.12, low), (right, 0.6, high), color, 0.06)


# --- Qualités vidéo du joueur (#488) ---

def img_qualite_nouvelle():
    frame = facing()
    etoile(frame, -0.1, 0.1)
    badge_plus(frame, 0.55, -0.55, 0.3)


def img_qualite_enregistrer():
    frame = facing()
    etoile(frame, -0.14, 0.16)
    coffret(frame @ Matrix.Translation((0.0, 0.0, 0.34)), 0.5, -0.5, 0.58, "turquoise", "blanc", False)


def img_qualite_perso():
    # Une étoile d'une autre couleur : celle du joueur.
    etoile(facing(), color="turquoise")


def img_qualite_dossier():
    frame = facing()
    folder(frame)
    etoile(frame @ Matrix.Translation((0.0, 0.0, 0.46)), 0.0, -0.36, 0.5, "blanc")


def img_qualite_dossier_sortir():
    frame = facing()
    folder(frame)
    etoile(frame @ Matrix.Translation((0.0, 0.0, 0.46)), -0.48, -0.42, 0.42, "blanc")
    plate("Fleche", frame, arrow_up(0.5, -0.5, 1.1, 0.19, 0.48, 0.52), 0.46, 0.18, "bleu", 0.04)


ORDRE = ["pause_sauvegarder", "pause_sauvegarder_quitter", "pause_quitter_sans", "reglage_sauvegarde", "reglage_terrain", "monde_mettre_a_jour",
         "monde_constructions", "qualite_nouvelle", "qualite_enregistrer", "qualite_perso", "qualite_dossier", "qualite_dossier_sortir"]

_studio = studio()
_studio.eevee.taa_render_samples = 24  # assez pour une image réduite quatre fois
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_" + _name]()
    shoot(_studio, _name)
