# OrbMeka 0.1.2.6 (#275) : images des actions de Paramètres → Contrôles, vue « Images » (tout original) : seulement celles
# qui manquaient ; les autres actions prennent les images des menus et des réglages (scripts/menus/settings/control_cards.gd).
# Même studio, mêmes formes et mêmes couleurs que generer_images_reglages.py, lu tel quel sans refaire ses images.
# Résultat : assets/ui/menus/touche_<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_touches.py
# Seulement certaines images : ajouter  -- pinceau carnet
import os

_dossier = os.path.dirname(os.path.abspath(__file__))
_reglages = open(os.path.join(_dossier, "generer_images_reglages.py"), encoding="utf-8").read()
assert "\nORDRE = [" in _reglages, "generer_images_reglages.py doit garder sa liste « ORDRE = [ »"
exec(compile(_reglages[:_reglages.index("\nORDRE = [")], "generer_images_reglages.py", "exec"))


# --- Mouvements : les quatre flèches de « Mouvements », celle de l'action en couleur ---

def way(chosen):
    frame = facing()
    for k in range(4):
        turn = frame @ Matrix.Rotation(math.radians(90.0 * k), 4, "Z")
        if k == chosen:
            plate("Fleche%d" % k, turn, arrow_up(0.0, 0.16, 1.2, 0.2, 0.5, 0.55), 0.0, 0.34, "orange", 0.05)
        else:
            plate("Fleche%d" % k, turn, arrow_up(0.0, 0.3, 0.9, 0.12, 0.28, 0.32), 0.0, 0.16, "lavande", 0.03)


def img_avancer():
    way(0)


def img_gauche():
    way(1)


def img_reculer():
    way(2)


def img_droite():
    way(3)


# --- Blocs ---

def img_pinceau():
    frame = facing() @ Matrix.Rotation(math.radians(-38.0), 4, "Z")
    plate("Manche", frame, pill(0.0, 0.25, 0.0, 1.15, 0.15), 0.0, 0.26, "orange", 0.06)
    plate("Virole", frame, box(0.0, 0.05, 0.52, 0.42), -0.03, 0.32, "acier", 0.05)
    plate("Poils", frame, [(-0.27, -0.14), (0.27, -0.14), (0.36, -0.5), (0.2, -0.86), (0.0, -1.1), (-0.2, -0.86), (-0.36, -0.5)], 0.0, 0.28, "creme", 0.07)
    plate("Couleur", frame, [(0.32, -0.62), (0.2, -0.88), (0.0, -1.13), (-0.2, -0.88), (-0.32, -0.62), (-0.12, -0.7), (0.1, -0.58)], 0.03, 0.29, "turquoise", 0.04)


def img_geste():
    # La taille du geste : le même bloc, petit puis grand.
    for name, x, size, color in [("Petit", -0.95, 0.55, "jaune"), ("Grand", 0.35, 1.15, "cuir")]:
        rounded_box(name, (size, size, size), 0.09, ton(color)).location = (x, x * 0.45, size / 2)


# --- Inventaire ---

def img_detecteur():
    # Un écran rond avec des ondes et un objet trouvé.
    frame = facing()
    plate("Cadre", frame, oval(0.0, 0.0, 1.05, 1.05), 0.0, 0.2, "acier", 0.06)
    plate("Ecran", frame, oval(0.0, 0.0, 0.86, 0.86), 0.2, 0.03, "feuille", 0.0)
    for radius in (0.3, 0.58):
        plate("Onde", frame, arc(0.0, 0.0, radius + 0.05, 0, 360, 40) + arc(0.0, 0.0, radius - 0.02, 360, 0, 40), 0.23, 0.02, "vert", 0.0)
    plate("Balayage", frame, [(0.0, 0.0)] + arc(0.0, 0.0, 0.84, 62, 100, 12), 0.25, 0.02, "vert", 0.0)
    ball("Trouve", frame, 0.36, 0.34, 0.3, 0.17, "jaune")
    ball("Centre", frame, 0.0, 0.0, 0.27, 0.1, "blanc")


def img_fiche():
    # La fiche d'un animal : une carte avec sa patte.
    frame = facing()
    plate("Carte", frame, box(0.0, 0.0, 1.6, 2.1), 0.0, 0.12, "blanc", 0.05)
    plate("Photo", frame, box(0.0, 0.34, 1.28, 1.1), 0.12, 0.03, "ciel", 0.0)
    plate("Coussin", frame, oval(0.0, 0.14, 0.28, 0.21), 0.15, 0.1, "orange", 0.03)
    for x, y in [(-0.36, 0.38), (-0.13, 0.59), (0.13, 0.59), (0.36, 0.38)]:
        plate("Doigt", frame, oval(x, y, 0.1, 0.14), 0.15, 0.1, "orange", 0.03)
    for y, width in [(-0.47, 1.2), (-0.77, 0.8)]:
        plate("Ligne", frame, box(width / 2 - 0.62, y, width, 0.15), 0.12, 0.03, "bleu", 0.0)


def img_carnet():
    frame = facing(0.4, 0.15)
    plate("Pages", frame, box(0.06, -0.03, 1.5, 1.92), 0.0, 0.26, "blanc", 0.03)
    plate("Couverture", frame, box(0.0, 0.0, 1.6, 2.05), 0.26, 0.1, "cuir", 0.06)
    plate("Dos", frame, box(-0.72, 0.0, 0.3, 2.07), 0.0, 0.38, "terre", 0.06)
    plate("Etiquette", frame, box(0.14, 0.34, 0.86, 0.56), 0.36, 0.04, "creme", 0.03)
    plate("Signet", frame, [(0.42, -0.45), (0.66, -0.45), (0.66, -1.28), (0.54, -1.14), (0.42, -1.28)], 0.2, 0.2, "rouge", 0.0)


def slots(frame, chosen, y=0.0):
    """La barre d'objets : trois cases, celle choisie en couleur."""
    for k in range(3):
        x = (k - 1) * 0.8
        plate("Case%d" % k, frame, box(x, y, 0.72, 0.72), 0.0, 0.16, "jaune" if k == chosen else "violet", 0.06)
        plate("Fond%d" % k, frame, box(x, y, 0.5, 0.5), 0.16, 0.03, "blanc" if k == chosen else "lavande", 0.0)


def img_barre():
    slots(facing(), 1)


def img_destination():
    frame = facing()
    slots(frame, 1, -0.6)
    plate("Fleche", frame, arrow_up(0.0, 1.05, -0.12, 0.2, 0.5, 0.5), 0.2, 0.24, "orange", 0.05)


def img_sac_barre():
    frame = facing()
    slots(frame, 1, -0.75)
    plate("Anse", frame, band(0.0, 0.78, 0.18, 0.32, 0, 180), 0.1, 0.14, "terre")
    plate("Sac", frame, [(-0.56, -0.22), (0.56, -0.22), (0.66, 0.3), (0.46, 0.84), (-0.46, 0.84), (-0.66, 0.3)], 0.1, 0.4, "cuir", 0.1)
    plate("Rabat", frame, [(-0.5, 0.4), (0.0, 0.24), (0.5, 0.4), (0.46, 0.86), (-0.46, 0.86)], 0.47, 0.1, "orange", 0.04)


def img_viser():
    # Un caillou visé : quatre coins autour.
    frame = facing()
    ball("Caillou", frame, 0.0, -0.05, 0.1, (0.5, 0.42, 0.42), "pierre")
    for k in range(4):
        turn = frame @ Matrix.Rotation(math.radians(90.0 * k), 4, "Z")
        corner = [(0.5, 1.0), (1.0, 1.0), (1.0, 0.5), (0.78, 0.5), (0.78, 0.78), (0.5, 0.78)]
        plate("Coin%d" % k, turn, corner, 0.0, 0.2, "jaune", 0.04)


def img_jeter():
    frame = facing()
    plate("Sol", frame, box(0.0, -0.95, 2.1, 0.24), 0.0, 0.4, "vert", 0.04)
    ball("Caillou", frame, 0.62, -0.5, 0.2, (0.4, 0.33, 0.35), "pierre")
    path = arc(-0.35, -0.42, 1.0, 165, 48, 20)
    plate("Trajet", frame, [(x, y) for x, y in path] + [(x * 0.82 - 0.06, y * 0.82 - 0.08) for x, y in reversed(path)], 0.1, 0.16, "orange", 0.03)
    plate("Pointe", frame @ Matrix.Translation((0.3, 0.27, 0.0)) @ Matrix.Rotation(math.radians(-140.0), 4, "Z"), [(-0.36, 0.0), (0.36, 0.0), (0.0, 0.52)], 0.08, 0.2, "orange", 0.03)


def img_supprimer():
    frame = facing()
    for angle in (45, -45):
        plate("Croix%d" % angle, frame @ Matrix.Rotation(math.radians(angle), 4, "Z"), pill(-0.85, 0.0, 0.85, 0.0, 0.25), 0.0, 0.3, "rouge", 0.07)


def img_details():
    frame = facing()
    turn = frame @ Matrix.Rotation(math.radians(42.0), 4, "Z")
    plate("Manche", turn, pill(0.0, -1.35, 0.0, -0.72, 0.17), 0.0, 0.26, "orange", 0.06)
    plate("Verre", turn, oval(0.0, 0.0, 0.62, 0.62), 0.06, 0.06, "ciel", 0.0)
    plate("Cercle", turn, arc(0.0, 0.0, 0.76, 0, 360, 48) + arc(0.0, 0.0, 0.55, 360, 0, 48), 0.0, 0.26, "acier", 0.03)
    plate("Reflet", turn, band(0.0, 0.0, 0.3, 0.42, 70, 130), 0.13, 0.02, "blanc", 0.0)


# --- Raccourcis ---

def img_depart():
    # Le point de départ : une petite maison ronde de bois.
    frame = facing(0.3, 0.05)
    plate("Murs", frame, box(0.0, -0.42, 1.4, 1.1), 0.0, 0.5, "creme", 0.05)
    plate("Toit", frame, [(-1.05, 0.05), (1.05, 0.05), (0.0, 1.05)], -0.08, 0.68, "rouge", 0.08)
    plate("Porte", frame, box(0.0, -0.72, 0.44, 0.5)[:2] + arc(0.0, -0.4, 0.22, 0, 180, 16), 0.5, 0.05, "terre", 0.0)


def img_pause():
    frame = facing()
    for x in (-0.42, 0.42):
        plate("Barre", frame, box(x, 0.0, 0.5, 1.7), 0.0, 0.3, "turquoise", 0.08)


ORDRE = ["avancer", "reculer", "gauche", "droite", "pinceau", "geste", "detecteur", "fiche", "carnet", "barre", "destination",
         "sac_barre", "viser", "jeter", "supprimer", "details", "depart", "pause"]

_studio = studio()
_studio.eevee.taa_render_samples = 24
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name in ORDRE:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    globals()["img_" + _name]()
    shoot(_studio, "touche_" + _name)
