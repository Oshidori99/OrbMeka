# La couronne et le bâton de Nekoshi (0.0.9.19 et 0.0.9.10, faits pour l'ancien modèle ; 0.0.9.35, #388 : à la taille de sa
# nouvelle tête, posée entre les oreilles, et plus d'or, demande de l'utilisateur : bandeau plus haut, bords, arceaux et
# fleurons plus larges). La vraie couronne en or viendra avec #368.
import math
import bpy, bmesh
from mathutils import Matrix, Vector
import ecureuil as E
from ecureuil import T

COURONNE_BASE = Vector((0.0, -0.170, 0.520))
COURONNE_R = 0.089
COURONNE_HAUT = 0.050
OR = (1.0, 0.80, 0.30)
OR_SOMBRE = (0.90, 0.64, 0.18)
PERLE = (0.96, 0.94, 0.88)
TURQUOISE = (0.22, 0.86, 0.84)
RUBIS = (0.86, 0.08, 0.14)
VELOURS = (0.66, 0.04, 0.10)


def _peindre(bm, faces, color, couleurs_faces):
    for f in faces:
        couleurs_faces[f] = color


def _tube(bm, points, radius, sides=8, closed=False):
    """Un tube le long de `points` (Vector) ; ses faces."""
    rings = []
    count = len(points)
    for i, p in enumerate(points):
        a = points[(i - 1) % count] if (closed or i > 0) else p
        b = points[(i + 1) % count] if (closed or i < count - 1) else p
        along = (b - a).normalized()
        side = along.cross(Vector((0.0, 0.0, 1.0)))
        if side.length < 1e-4:
            side = along.cross(Vector((1.0, 0.0, 0.0)))
        side.normalize()
        up = side.cross(along).normalized()
        rings.append([bm.verts.new(p + (side * math.cos(t) + up * math.sin(t)) * radius)
                      for t in (2.0 * math.pi * k / sides for k in range(sides))])
    faces = []
    last = count if closed else count - 1
    for i in range(last):
        r0, r1 = rings[i], rings[(i + 1) % count]
        for k in range(sides):
            faces.append(bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k])))
    return faces


def _bandeau(bm, base, r0, r1, height, segments=48):
    """Le bandeau : un tronc de cône ouvert (un peu évasé vers le haut), faces vers l'extérieur."""
    low = [bm.verts.new(base + Vector((math.cos(a) * r0, math.sin(a) * r0, 0.0)))
           for a in (2.0 * math.pi * k / segments for k in range(segments))]
    high = [bm.verts.new(base + Vector((math.cos(a) * r1, math.sin(a) * r1, height)))
            for a in (2.0 * math.pi * k / segments for k in range(segments))]
    faces = []
    for k in range(segments):
        faces.append(bm.faces.new((low[k], low[(k + 1) % segments], high[(k + 1) % segments], high[k])))
    return faces


def _sphere(bm, center, radius, scale=(1.0, 1.0, 1.0), rot=None, u=12, v=8):
    matrix = T(center) @ (rot.to_4x4() if rot is not None else Matrix.Identity(4)) @ Matrix.Diagonal((*scale, 1.0))
    made = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=radius, matrix=matrix)
    return list({f for vert in made["verts"] for f in vert.link_faces})


def _fleuron(bm, base, angle, height, width):
    """Une pointe (pyramide aplatie, tournée vers l'extérieur) posée sur le bandeau."""
    rot = Matrix.Rotation(angle - math.pi * 0.5, 4, "Z")
    matrix = T(base) @ rot @ Matrix.Diagonal((1.0, 0.35, 1.0, 1.0)) @ T((0.0, 0.0, height * 0.5)) @ Matrix.Rotation(math.pi * 0.25, 4, "Z")
    made = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=4, radius1=width, radius2=0.0, depth=height, matrix=matrix)
    return list({f for vert in made["verts"] for f in vert.link_faces})


def _objet_couleurs(name, bm, couleurs_faces, scene):
    for f in bm.faces:
        f.smooth = True
    bm.normal_update()
    order = list(bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    layer = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "CORNER")
    for poly, face in zip(mesh.polygons, order):
        color = (*E.lineaire(couleurs_faces.get(face, OR)), 1.0)
        for loop in range(poly.loop_start, poly.loop_start + poly.loop_total):
            layer.data[loop].color = color
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = 0
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    return obj


def couronne_neuve(scene):
    """La couronne (or et pierres, « Couronne ») et son coussin de velours (« Coussin »)."""
    base = COURONNE_BASE
    r0, r1, h = COURONNE_R, COURONNE_R * 1.09, COURONNE_HAUT
    gold = bmesh.new()
    colors = {}
    _peindre(gold, _bandeau(gold, base, r0, r1, h, 40), OR, colors)
    # Bords roulés, en bas et en haut.
    for z, r, thick in ((0.002, r0 + 0.002, 0.0062), (h, r1 + 0.001, 0.0056)):
        ring = [base + Vector((math.cos(a) * r, math.sin(a) * r, z)) for a in (2.0 * math.pi * k / 40 for k in range(40))]
        _peindre(gold, _tube(gold, ring, thick, 8, True), OR_SOMBRE, colors)
    # Huit pierres sur le bandeau : turquoise devant et derrière, rubis entre.
    for k in range(8):
        a = math.pi * 0.5 + 2.0 * math.pi * k / 8.0
        rr = (r0 + r1) * 0.5 + 0.003
        at = base + Vector((math.cos(a) * rr, math.sin(a) * rr, h * 0.5))
        rot = Matrix.Rotation(a, 3, "Z")
        big = k % 2 == 0
        _peindre(gold, _sphere(gold, at, 0.0090 if big else 0.0070, (0.45, 1.0, 1.25 if big else 1.0), rot, 12, 8),
                 TURQUOISE if big else RUBIS, colors)
    # Huit fleurons : les grands au-dessus des turquoises, les petits entre ; une perle au bout de chacun.
    for k in range(8):
        a = math.pi * 0.5 + 2.0 * math.pi * k / 8.0
        big = k % 2 == 0
        height = 0.044 if big else 0.028
        foot = base + Vector((math.cos(a) * r1, math.sin(a) * r1, h - 0.003))
        _peindre(gold, _fleuron(gold, foot, a, height, 0.0195 if big else 0.0145), OR, colors)
        _peindre(gold, _sphere(gold, foot + Vector((math.cos(a) * 0.003, math.sin(a) * 0.003, height + 0.004)), 0.0066 if big else 0.0054, u=10, v=6), PERLE, colors)
    # Deux arceaux croisés jusqu'au sommet, un peu creusés au milieu.
    top = base.z + 0.118
    for a in (math.pi * 0.5, 0.0):
        points = []
        for i in range(25):
            t = -1.0 + 2.0 * i / 24.0
            reach = r1 * 0.98 * math.sin(t * math.pi * 0.5)
            lift = math.cos(t * math.pi * 0.5)
            z = base.z + h + 0.009 + (top - base.z - h - 0.009) * (lift ** 0.6) - 0.007 * (lift ** 8)
            points.append(Vector((base.x + math.cos(a) * reach, base.y + math.sin(a) * reach, z)))
        _peindre(gold, _tube(gold, points, 0.0056, 8), OR, colors)
        for i in (4, 8, 16, 20):
            _peindre(gold, _sphere(gold, points[i], 0.0060, u=8, v=5), PERLE, colors)
    # Le globe et sa croix au sommet.
    orb = Vector((base.x, base.y, top + 0.010))
    _peindre(gold, _sphere(gold, orb, 0.0145, u=16, v=10), OR, colors)
    _peindre(gold, _tube(gold, [orb + Vector((0, 0, 0.010)), orb + Vector((0, 0, 0.032))], 0.0037, 8), OR, colors)
    _peindre(gold, _tube(gold, [orb + Vector((-0.009, 0, 0.023)), orb + Vector((0.009, 0, 0.023))], 0.0037, 8), OR, colors)
    crown = _objet_couleurs("Couronne", gold, colors, scene)
    gold.free()
    # Le coussin de velours rouge : un dôme dans le bandeau, qui monte entre les arceaux.
    soft = bmesh.new()
    cushion_colors = {}
    _sphere(soft, base + Vector((0.0, 0.0, 0.010)), 1.0, (r0 * 0.97, r0 * 0.97, 0.092), None, 24, 14)
    under = [f for f in soft.faces if f.calc_center_median().z < base.z + 0.008]
    bmesh.ops.delete(soft, geom=under, context="FACES")
    loose = [v for v in soft.verts if not v.link_faces]
    bmesh.ops.delete(soft, geom=loose, context="VERTS")
    _peindre(soft, list(soft.faces), VELOURS, cushion_colors)
    cushion = _objet_couleurs("Coussin", soft, cushion_colors, scene)
    soft.free()
    return crown, cushion


# Le bâton céleste : tenu par la patte avant droite (os AvPatte.D), caché par le jeu sauf pour Nekoshi céleste. Au repos, il
# descend sous le sol : la pose « celeste » lève la patte de BATON_PRISE (le pied du bâton touche alors le sol).
BATON_PRISE = 0.205
BATON_HAUT = 0.56
BATON_PIED = Vector((-0.068, -0.119, 0.038 - BATON_PRISE))
BATON_COULEURS = {"manche": (0.95, 0.88, 0.70), "bague": (0.95, 0.72, 0.25), "orbe": (0.62, 0.90, 1.0)}


def baton(scene):
    mesh = bpy.data.meshes.new("Baton")
    bm = bmesh.new()
    parts = []
    start = len(bm.verts)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.0085, radius2=0.0100, depth=BATON_HAUT,
                          matrix=T(BATON_PIED + Vector((0.0, 0.0, BATON_HAUT / 2.0))))
    parts.append(("manche", start, len(bm.verts)))
    start = len(bm.verts)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.019, radius2=0.014, depth=0.026,
                          matrix=T(BATON_PIED + Vector((0.0, 0.0, BATON_HAUT + 0.005))))
    parts.append(("bague", start, len(bm.verts)))
    start = len(bm.verts)
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.036, matrix=T(BATON_PIED + Vector((0.0, 0.0, BATON_HAUT + 0.048))))
    parts.append(("orbe", start, len(bm.verts)))
    bm.to_mesh(mesh)
    bm.free()
    layer = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "CORNER")
    for poly in mesh.polygons:
        first = poly.vertices[0]
        kind = next(name for name, low, high in parts if low <= first < high)
        color = tuple(E.lineaire(BATON_COULEURS[kind]))
        for loop in range(poly.loop_start, poly.loop_start + poly.loop_total):
            layer.data[loop].color = (*color, 1.0)
        poly.use_smooth = kind == "orbe"
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = 0
    obj = bpy.data.objects.new("Baton", mesh)
    scene.collection.objects.link(obj)
    return obj
