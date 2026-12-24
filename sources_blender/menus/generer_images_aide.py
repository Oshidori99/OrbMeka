# OrbMeka 0.1.1.2 (#285) : images des cases de Paramètres → Aide et info (tout original) :
# licences (une feuille écrite, son sceau doré et son ruban). Même studio, même lumière, même contour que les images des
# menus : le code de generer_images_menus.py est lu tel quel, sans refaire ses images. Aucun fichier .blend n'est ouvert ni écrit.
# Résultat : assets/ui/menus/<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\menus\generer_images_aide.py
import os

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


_studio = studio()
for _name, _build in [("licences", img_licences)]:
    clear_subject(_studio)
    _build()
    shoot(_studio, _name)
