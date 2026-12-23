# OrbMeka 0.1.1.1 (#417) : les trois images de la frise des séries, à l'accueil (tout original) :
# parametres (engrenage), gameplay (hache de pierre, formes épaissies pour rester lisibles en petit), monde (montagne enneigée).
# Même studio, même lumière, même contour que les images des menus : le code de ../menus/generer_images_menus.py est lu
# tel quel, sans refaire ses images. Aucun fichier .blend n'est ouvert ni écrit.
# Résultat : assets/ui/series/<nom>.png (192 × 192). Lancer sans fenêtre, depuis le dossier du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\series\generer_images_series.py
import os

GAME_FOLDER = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ["ORBMEKA_GAME"] = GAME_FOLDER
_code = open(os.path.join(GAME_FOLDER, "sources_blender", "menus", "generer_images_menus.py"), encoding="utf-8").read().rstrip()
assert _code.endswith("\nrun()"), "la dernière ligne de generer_images_menus.py doit être run()"
exec(compile(_code[:-len("run()")], "generer_images_menus.py", "exec"))
OUT = os.path.join(GAME_FOLDER, "assets", "ui", "series")
TEMP = os.path.join(os.environ.get("TEMP", GAME_FOLDER), "orbmeka_images_series")


def img_parametres():
    """Engrenage de pierre claire et de métal doré, face à la caméra."""
    teeth, inner, outer, hole, thick = 8, 0.74, 1.0, 0.3, 0.36
    outline = []
    for tooth in range(teeth):
        middle = math.tau * tooth / teeth
        half = math.tau / teeth
        for offset, radius in [(-0.5, inner), (-0.29, inner), (-0.2, outer), (0.2, outer), (0.29, inner)]:
            outline.append((middle + half * offset, radius))
    bm = bmesh.new()
    rings = []
    for z in (-thick * 0.5, thick * 0.5):
        rings.append([[bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)) for a, r in outline],
                      [bm.verts.new((math.cos(a) * hole, math.sin(a) * hole, z)) for a, r in outline]])
    count = len(outline)
    for k in range(count):
        n = (k + 1) % count
        for level in (0, 1):
            bm.faces.new((rings[level][0][k], rings[level][0][n], rings[level][1][n], rings[level][1][k]))
        for edge in (0, 1):
            bm.faces.new((rings[0][edge][k], rings[0][edge][n], rings[1][edge][n], rings[1][edge][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    gear = assign(mesh_object("Engrenage", bm, smooth=False), principled("Dore", (0.78, 0.48, 0.13), roughness=0.38, metallic=0.35))
    bevel = gear.modifiers.new("Arrondi", "BEVEL")
    bevel.width = 0.045
    bevel.segments = 3
    right, up, forward = view_axes()
    # Tourné un peu de côté : on voit son épaisseur.
    face = (-forward + right * 0.42 + up * 0.12).normalized()
    side = up.cross(face).normalized()
    gear.matrix_world = Matrix((side, face.cross(side), face)).transposed().to_4x4()


def img_gameplay():
    """Une hache de pierre : manche en bois, tête de pierre, lien."""
    matrix = stick_frame(62.0, 90.0)
    stick("Manche", matrix @ Vector((0, 0, 0)), matrix @ Vector((0, 0, 0.3)), 0.021, 0.019)
    # Bois clair : l'image reste visible quand elle est pâle sur l'herbe.
    assign(bpy.data.objects["Manche"], mat_wood())
    axis = matrix.to_3x3() @ Vector((0.0, 0.0, 1.0))
    right, up, forward = view_axes()
    across = axis.cross(forward).normalized()
    facing = (forward - axis * forward.dot(axis)).normalized()
    turn = Matrix.Rotation(math.radians(24.0), 3, axis) @ Matrix((across, -facing, axis)).transposed()
    # Tête taillée : talon épais dans le manche, lame qui s'élargit et s'amincit jusqu'au tranchant ([côté, haut, épaisseur]).
    profile = [(-0.055, -0.024, 0.03), (-0.055, 0.024, 0.03), (0.03, 0.03, 0.034), (0.085, 0.052, 0.018), (0.128, 0.075, 0.003),
               (0.146, 0.03, 0.003), (0.15, -0.02, 0.003), (0.138, -0.07, 0.003), (0.085, -0.045, 0.018), (0.03, -0.03, 0.034)]
    bm = bmesh.new()
    faces = [[bm.verts.new((x, side * depth, z)) for x, z, depth in profile] for side in (-1, 1)]
    count = len(profile)
    for k in range(count):
        n = (k + 1) % count
        bm.faces.new((faces[0][k], faces[0][n], faces[1][n], faces[1][k]))
    for a, b, c, d in [(0, 1, 2, 9), (9, 2, 3, 8), (8, 3, 4, 7), (7, 4, 5, 6)]:
        for face in faces:
            bm.faces.new((face[a], face[b], face[c], face[d]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    head = assign(mesh_object("Tete", bm, smooth=False), noisy("Pierre_claire", (0.36, 0.36, 0.38), (0.68, 0.67, 0.66), scale=9.0, bump=0.2))
    head.matrix_world = Matrix.Translation(matrix @ Vector((0, 0, 0.235))) @ turn.to_4x4()
    for k in range(4):
        middle = matrix @ Vector((0, 0, 0.158 + 0.012 * k))
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.026, radius2=0.026, depth=0.009)
        ring = assign(mesh_object("Lien%d" % k, bm), principled("Lien", (0.7, 0.62, 0.42), roughness=0.8))
        ring.matrix_world = Matrix.Translation(middle) @ matrix.to_3x3().to_4x4()


def img_monde():
    """Deux montagnes enneigées sur un peu d'herbe."""
    rng = random.Random(7)
    snow = principled("Neige", (0.9, 0.93, 1.0), roughness=0.6)
    for index, (x, y, radius, height) in enumerate([(-0.22, 0.0, 0.78, 1.5), (0.5, -0.14, 0.46, 0.86)]):
        sides, rows = 11, 7
        lean = [rng.uniform(0.84, 1.16) for _ in range(sides)]
        bm = bmesh.new()
        levels = []
        for row in range(rows):
            t = row / rows
            levels.append([bm.verts.new((math.cos(math.tau * s / sides) * radius * (1 - t) ** 0.9 * lean[s] * rng.uniform(0.94, 1.06),
                                         math.sin(math.tau * s / sides) * radius * (1 - t) ** 0.9 * lean[s] * rng.uniform(0.94, 1.06),
                                         height * t)) for s in range(sides)])
        top = bm.verts.new((0.0, 0.0, height))
        for row in range(rows - 1):
            for s in range(sides):
                n = (s + 1) % sides
                bm.faces.new((levels[row][s], levels[row][n], levels[row + 1][n], levels[row + 1][s]))
        for s in range(sides):
            bm.faces.new((levels[-1][s], levels[-1][(s + 1) % sides], top))
        bm.faces.new(list(reversed(levels[0])))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        peak = mesh_object("Mont%d" % index, bm, smooth=False)
        peak.data.materials.append(mat_stone())
        peak.data.materials.append(snow)
        for poly in peak.data.polygons:
            if poly.center.z > height * (0.6 + rng.uniform(-0.07, 0.05)):
                poly.material_index = 1
        place(peak, (x, y, 0.0))
    base = heap("Herbe", 1.12, 0.22, 4)
    assign(base, principled("Herbe_claire", (0.2, 0.36, 0.07), roughness=0.9))


_studio = studio()
for _name, _build in [("parametres", img_parametres), ("gameplay", img_gameplay), ("monde", img_monde)]:
    clear_subject(_studio)
    _build()
    shoot(_studio, _name)
