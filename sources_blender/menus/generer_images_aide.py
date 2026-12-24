# OrbMeka 0.1.1.2 (#285) : images des cases de Paramètres → Aide et info (tout original) :
# licences (une feuille écrite, son sceau doré et son ruban) ; 0.1.1.3 (#286, #287) : clavier (une touche rouge) et
# clavier_verifie (une pastille verte cochée), clavier_jouer (une flèche « lecture ») et infos_jeu (un « i »). Même studio, même lumière, même contour que les images des
# menus : le code de generer_images_menus.py est lu tel quel, sans refaire ses images. Aucun fichier .blend n'est ouvert ni écrit.
# Résultat : assets/ui/menus/<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_aide.py
# Seulement certaines images : ajouter  -- clavier_jouer infos_jeu
import os
import sys

GAME_FOLDER = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ["ORBMEKA_GAME"] = GAME_FOLDER
_code = open(os.path.join(GAME_FOLDER, "sources_blender", "menus", "generer_images_menus.py"), encoding="utf-8").read().rstrip()
assert _code.endswith("\nrun()"), "la dernière ligne de generer_images_menus.py doit être run()"
exec(compile(_code[:-len("run()")], "generer_images_menus.py", "exec"))


def facing(turn=0.3, tilt=0.1):
    """Repère presque face à la caméra : x à droite, y en haut, z vers elle."""
    right, up, forward = view_axes()
    face = (-forward + right * turn + up * tilt).normalized()
    side = up.cross(face).normalized()
    return Matrix((side, face.cross(side), face)).transposed().to_4x4()


def slab(name, frame, x, y, z, width, height, depth, material, bevel=0.0):
    """Une plaque posée dans le repère (x, y : son milieu ; z : son dos)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for vert in bm.verts:
        vert.co = Vector((x + vert.co.x * width, y + vert.co.y * height, z + (vert.co.z + 0.5) * depth))
    made = assign(mesh_object(name, bm, smooth=False), material)
    if bevel:
        round_edges = made.modifiers.new("Arrondi", "BEVEL")
        round_edges.width = bevel
        round_edges.segments = 3
    made.matrix_world = frame
    return made


def disc(name, frame, x, y, z, radius, depth, material, teeth=0):
    """Un disque, à bord cranté si « teeth »."""
    bm = bmesh.new()
    count = teeth * 2 if teeth else 40
    rings = [[bm.verts.new((x + math.cos(math.tau * k / count) * radius * (0.88 if teeth and k % 2 else 1.0),
                            y + math.sin(math.tau * k / count) * radius * (0.88 if teeth and k % 2 else 1.0), level))
              for k in range(count)] for level in (z, z + depth)]
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    for k in range(count):
        n = (k + 1) % count
        bm.faces.new((rings[0][k], rings[0][n], rings[1][n], rings[1][k]))
    made = assign(mesh_object(name, bm, smooth=False), material)
    made.matrix_world = frame
    return made


def img_licences():
    frame = facing()
    paper = principled("Papier", (0.86, 0.76, 0.55), roughness=0.8)
    ink = principled("Encre", (0.16, 0.1, 0.07), roughness=0.9)
    gold = principled("Dore", (0.78, 0.48, 0.13), roughness=0.38, metallic=0.35)
    ribbon = principled("Ruban", (0.42, 0.05, 0.06), roughness=0.7)
    slab("Feuille", frame, 0.0, 0.0, 0.0, 1.5, 1.95, 0.07, paper, 0.03)
    slab("Titre", frame, 0.0, 0.7, 0.07, 0.8, 0.13, 0.02, ink)
    for row, width in enumerate([1.14, 1.14, 1.0, 1.14]):
        slab("Ligne%d" % row, frame, (width - 1.14) * 0.5, 0.4 - row * 0.21, 0.07, width, 0.07, 0.02, ink)
    for side in (-1, 1):
        slab("Ruban%d" % side, frame @ Matrix.Translation((0.42, -0.62, 0.0)) @ Matrix.Rotation(math.radians(14.0 * side), 4, "Z"),
             0.0, -0.3, 0.08, 0.17, 0.5, 0.03, ribbon)
    disc("Sceau", frame, 0.42, -0.58, 0.1, 0.33, 0.08, gold, 14)
    disc("Coeur", frame, 0.42, -0.58, 0.18, 0.19, 0.03, gold)


def keyboard(frame, odd):
    """Un petit clavier de quatre rangées ; odd : (rangée, touche) à mettre en rouge."""
    case = principled("Boitier", (0.09, 0.05, 0.16), roughness=0.6)
    cap = principled("Touche", (0.86, 0.76, 0.55), roughness=0.7)
    red = principled("ToucheRouge", (0.62, 0.06, 0.05), roughness=0.6)
    slab("Boitier", frame, 0.0, 0.0, 0.0, 2.3, 1.62, 0.16, case, 0.06)
    for row, widths in enumerate([[1, 1, 1, 1, 1], [1, 1, 1, 1, 1], [1.5, 1, 1, 1.5], [1, 3, 1]]):
        x = -1.05
        for index, width in enumerate(widths):
            size = 2.1 * width / sum(widths)
            pressed = (row, index) == odd
            slab("Touche%d_%d" % (row, index), frame, x + size / 2, 0.555 - row * 0.37, 0.16, size - 0.07, 0.3, 0.1 if pressed else 0.17, red if pressed else cap, 0.04)
            x += size


def img_clavier():
    keyboard(facing(0.25, 0.45), (1, 2))


def img_clavier_verifie():
    frame = facing(0.25, 0.45)
    keyboard(frame, None)
    green = principled("Vert", (0.07, 0.42, 0.14), roughness=0.5)
    white = principled("Coche", (0.93, 0.9, 0.82), roughness=0.6)
    disc("Pastille", frame, 0.72, -0.5, 0.36, 0.52, 0.1, green)
    # La coche : deux barres qui se rejoignent en bas.
    for name, x, y, length, angle in [("Court", 0.58, -0.56, 0.3, -45.0), ("Long", 0.79, -0.47, 0.56, 50.0)]:
        slab(name, frame @ Matrix.Translation((x, y, 0.46)) @ Matrix.Rotation(math.radians(angle), 4, "Z"), 0.0, 0.0, 0.0, length, 0.12, 0.05, white)


def img_clavier_jouer():
    frame = facing(0.25, 0.45)
    keyboard(frame, None)
    disc("Pastille", frame, 0.72, -0.5, 0.36, 0.52, 0.1, principled("Vert", (0.07, 0.42, 0.14), roughness=0.5))
    # La flèche « lecture » : un triangle épais.
    bm = bmesh.new()
    corners = [(0.56, -0.76), (1.0, -0.5), (0.56, -0.24)]
    rings = [[bm.verts.new((x, y, level)) for x, y in corners] for level in (0.46, 0.52)]
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    for k in range(3):
        n = (k + 1) % 3
        bm.faces.new((rings[0][k], rings[0][n], rings[1][n], rings[1][k]))
    made = assign(mesh_object("Lecture", bm, smooth=False), principled("Fleche", (0.93, 0.9, 0.82), roughness=0.6))
    made.matrix_world = frame


def img_infos_jeu():
    frame = facing(0.25, 0.1)
    white = principled("Lettre", (0.93, 0.9, 0.82), roughness=0.6)
    disc("Bord", frame, 0.0, 0.0, 0.0, 1.0, 0.16, principled("Bord", (0.78, 0.48, 0.13), roughness=0.38, metallic=0.35))
    disc("Fond", frame, 0.0, 0.0, 0.16, 0.84, 0.06, principled("Fond", (0.05, 0.25, 0.33), roughness=0.6))
    disc("Point", frame, 0.0, 0.42, 0.22, 0.14, 0.08, white)
    slab("Barre", frame, 0.0, -0.17, 0.22, 0.24, 0.74, 0.08, white, 0.03)


_studio = studio()
_only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for _name, _build in [("licences", img_licences), ("clavier", img_clavier), ("clavier_verifie", img_clavier_verifie),
                      ("clavier_jouer", img_clavier_jouer), ("infos_jeu", img_infos_jeu)]:
    if _only and _name not in _only:
        continue
    clear_subject(_studio)
    _build()
    shoot(_studio, _name)
