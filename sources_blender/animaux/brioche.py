# OrbMeka 0.0.9.8 (#60 « Brioche », 1re partie, demande de l'utilisateur) : Brioche du monde, chat céleste unique.
# 0.0.9.10 (#60, 2e partie) : trois caresses, jouer à la pelote, Brioche céleste (et son bâton céleste).
# 0.0.9.17 et 0.0.9.18 (#355) : la queue derrière, refaite (voir QUEUE_BASE).
# Le personnage « Brioche » du menu (assets/characters/brioche.glb, chat « mochi » couché : 16 200 triangles, 13 matières ;
# jamais modifié ici) reçoit un squelette et ses animations. Un seul Brioche par monde : il garde tout son détail.
# - assets/animals/brioche.glb : trois pièces à squelette, couleurs des matières mises dans les sommets (COLOR_0,
#   linéaires), une seule matière « Animal » (comme les autres animaux) :
#   « Brioche » (le chat, avec deux petits crocs blancs ajoutés sous le nez, cachés sauf quand il feule) et
#   « Couronne » (sa couronne d'or, refaite en 0.0.9.19 : couronne_neuve), « Coussin » (son velours rouge) et « Baton » (son
#   bâton céleste, 0.0.9.10 : manche de bois, anneau doré, orbe bleu ciel ; tenu par la patte avant droite, PatteAv.D ;
#   caché lui aussi, sauf pour Brioche céleste).
#   Chaque morceau du personnage (pièce détachée du maillage) suit un seul os, choisi d'après sa matière et sa place.
#   Os (tous verticaux, axes alignés sur ceux du modèle) : Racine (au sol) → Corps → Tete → Oeil.G/D → Reflets.G/D,
#   Oreille.G/D, Crocs ; Corps → Queue1 → … → Queue9 (une boule de la queue chacun, 0.0.9.18) ; Racine → PatteAv.G/D, PatteAr.G/D (pattes posées
#   au sol, indépendantes du corps). G : gauche de l'animal, à +X ; le visage regarde -Y dans Blender (+Z dans Godot).
#   Origine : au sol, entre les quatre pattes ; taille du personnage gardée (0,60 m jusqu'au bout des oreilles : le jeu
#   met à l'échelle).
#   Animations (30 images/s, sur place, en boucle) : couche (6 s, son repos), assis (4 s, aux aguets), marche (0,5 s),
#   trot (0,45 s, petits bonds de « mochi »), mange (2,5 s, la Ronronnelle), dort (5 s, yeux fermés), frotte (2 s, il
#   se frotte, yeux fermés : il accepte), sursaut (0,8 s, un coup), feule (1,5 s, deux coups : dos rond, oreilles
#   plaquées, crocs, il tremble de colère).
#   0.0.9.10 : caresse_1 (1,6 s, il se dandine), caresse_2 (3 s, il s'étire et bâille), caresse_3 (3 s, il se roule sur
#   le côté), joue (2 s, tapi, il bondit et donne deux coups de patte : la pelote), celeste (2,5 s, debout, il lève son
#   bâton et frappe le sol à 1,25 s : Brioche céleste, scripts/brioche_celeste.gd).
# - assets/animals/brioche_loin.glb : deux pièces figées, allégées (« Assis » : couché ; « Court » : en plein bond), pour
#   le dessin en série au-delà des animaux animés.
# - ..\Blender\brioche.blend (hors du dépôt) : la scène, pour l'ouvrir.
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\brioche.py
# Variables : ORBMEKA_GAME=<dossier du jeu>, ORBMEKA_SANS_EXPORT=1 (rien écrire), ORBMEKA_APERCUS=<dossier> (planches
# d'aperçu : une par animation ; ORBMEKA_PLANCHES=a,b : seulement celles-ci), ORBMEKA_BLEND_BRIOCHE=<fichier>. Fait pour Blender 5.2.
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector

import ecureuil as E
from ecureuil import T, rx, ry, rz, doux, paliers

SOURCE = os.path.join(E.GAME, "assets", "characters", "brioche.glb")
BLEND = os.environ.get("ORBMEKA_BLEND_BRIOCHE", os.path.join(os.path.dirname(E.GAME), "Blender", "brioche.blend"))
FPS = 30
# Le personnage est décalé dans son fichier : ce point (milieu, entre les pattes, au sol) devient l'origine.
CENTRE = Vector((1.2, 0.08, -0.255))
COURONNE = {"B_Couronne", "B_CouronneBande", "B_Orbes"}
CROCS_COULEUR = (0.97, 0.96, 0.93)

# Os : nom → (tête, parent). Parents avant enfants.
OS = [
    ("Racine", (0.0, 0.0, 0.0), None),
    ("Corps", (0.0, 0.15, 0.2), "Racine"),
    ("Tete", (0.0, -0.02, 0.18), "Corps"),
    ("Oeil.G", (0.1, -0.372, 0.24), "Tete"),
    ("Reflets.G", (0.1, -0.372, 0.24), "Oeil.G"),
    ("Oeil.D", (-0.1, -0.372, 0.24), "Tete"),
    ("Reflets.D", (-0.1, -0.372, 0.24), "Oeil.D"),
    ("Oreille.G", (0.19, -0.06, 0.40), "Tete"),
    ("Oreille.D", (-0.19, -0.06, 0.40), "Tete"),
    ("Crocs", (0.0, -0.385, 0.18), "Tete"),
    ("PatteAv.G", (0.17, -0.26, 0.06), "Racine"),
    ("PatteAv.D", (-0.17, -0.26, 0.06), "Racine"),
    ("PatteAr.G", (0.28, 0.25, 0.08), "Racine"),
    ("PatteAr.D", (-0.28, 0.25, 0.08), "Racine"),
]

# 0.0.9.18 (#355, demande de l'utilisateur : « quand elle bouge, elle va sur le côté, comme un vrai chat elle doit aller
# un peu en l'air ») : la queue est refaite. Celle du personnage est une chaîne de 9 boules reliées par 8 tubes,
# enroulée sur son flanc gauche (0.0.9.17 ne faisait que la tourner d'un bloc : le bout revenait sur le côté). Chaque
# boule est reposée sur une ligne droite, au milieu, derrière le chat (QUEUE_BASE : à mi-hauteur du bas du dos, un peu
# dans le corps ; QUEUE_REPOS degrés au-dessus de l'horizontale ; QUEUE_PAS entre deux boules), chaque tube entre ses
# deux boules (allongé ou raccourci) ; un os par boule (Queue1 à Queue9 : la boule et le tube qui la suit), têtes au
# centre des boules : en se pliant, la queue reste une chaîne continue, ses joints cachés dans les boules.
# Les poses (queue()) donnent l'angle de chaque morceau, compté dans le monde : elle se lève et se courbe vers le haut,
# ne suit ni le roulis ni le lacet du corps, et ne va presque pas de côté (verifier_queue() le contrôle à chaque image).
# Le personnage du menu (assets/characters/brioche.glb) ne change pas.
QUEUE_BOULES = 9
QUEUE_OS = ["Queue%d" % (index + 1) for index in range(QUEUE_BOULES)]
QUEUE_BASE = Vector((0.0, 0.505, 0.18))
QUEUE_REPOS = 10.0
QUEUE_PAS = 0.06
QUEUE_DIR = Vector((0.0, math.cos(math.radians(QUEUE_REPOS)), math.sin(math.radians(QUEUE_REPOS))))
# Axe du balancement de côté (au repos : perpendiculaire à la queue et à l'axe gauche-droite).
QUEUE_COTE = QUEUE_DIR.cross(Vector((1.0, 0.0, 0.0))).normalized()
QUEUE_POINTS = [QUEUE_BASE + QUEUE_DIR * (QUEUE_PAS * index) for index in range(QUEUE_BOULES)]
# Rayon de chaque boule (mesuré sur le personnage : la queue s'épaissit vers le bout).
QUEUE_RAYONS = (0.043, 0.044, 0.046, 0.047, 0.049, 0.050, 0.052, 0.053, 0.055)
# Ce que verifier_queue() accepte : écart de côté (par rapport à la base), enfoncement dans le sol.
QUEUE_COTE_MAX = 0.04
QUEUE_SOL_MIN = -0.004
# Le corps (ellipsoïde, dans les axes du corps au repos) : les boules 3 à 9 restent dehors.
CORPS_CENTRE = Vector((0.03, 0.22, 0.235))
CORPS_DEMI = Vector((0.32, 0.34, 0.16))
for _index in range(QUEUE_BOULES):
    OS.append((QUEUE_OS[_index], tuple(QUEUE_POINTS[_index]), QUEUE_OS[_index - 1] if _index else "Corps"))
NOMS = [name for name, _, _ in OS]
TETES = {name: Vector(head) for name, head, _ in OS}
PARENTS = {name: parent for name, _, parent in OS}


# --- Lecture du personnage et classement de ses morceaux ------------------------------------------------------------

def morceaux(mesh):
    """Les pièces détachées du maillage : [(indices des sommets, matières, centre, taille)], coordonnées recentrées."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    seen = np.zeros(len(bm.verts), dtype=bool)
    found = []
    for start in bm.verts:
        if seen[start.index]:
            continue
        stack = [start]
        seen[start.index] = True
        group = []
        mats = set()
        while stack:
            v = stack.pop()
            group.append(v.index)
            for face in v.link_faces:
                mats.add(mesh.materials[face.material_index].name)
            for edge in v.link_edges:
                other = edge.other_vert(v)
                if not seen[other.index]:
                    seen[other.index] = True
                    stack.append(other)
        points = np.array([tuple(bm.verts[i].co) for i in group])
        low, high = points.min(axis=0), points.max(axis=0)
        found.append((group, mats, Vector((low + high) / 2.0), Vector(high - low)))
    bm.free()
    return found


def os_du_morceau(mats, c, s, count):
    """L'os que suit un morceau (c : centre, s : taille, déjà recentrés ; x > 0 : la gauche de l'animal)."""
    side = "G" if c.x > 0.0 else "D"
    if mats & COURONNE:
        return "Tete"
    if "B_Yeux" in mats:
        return "Oeil." + side if s.x > 0.05 else "Tete"
    if "B_Reflet" in mats:
        return "Reflets." + side
    if mats & {"B_Nez", "B_Langue", "B_Joues", "B_TraitsJoues"}:
        return "Tete"
    if "B_OreilleInt" in mats:
        return "Oreille." + side
    if "B_Fourrure" in mats:
        if count > 600:
            return "Tete"
        if c.z > 0.38:
            return "Oreille." + side
        if c.y < -0.15:
            return "PatteAv." + side
        return "PatteAr." + side
    # B_Dos, B_Ombre : le corps et sa tache d'ombre, les cuisses, les traits entre les doigts, les anneaux et les
    # touffes de la queue.
    if c.z > 0.3 or (count > 150 and s.x > 0.3):
        return "Corps"
    if c.y < -0.2:
        return "PatteAv." + side
    if count >= 150 and s.x > 0.15:
        return "PatteAr." + side
    return "queue"


def repere(tangente):
    """Rotation qui mène l'axe Y sur `tangente`, en gardant le haut (Z) au plus près."""
    along = tangente.normalized()
    side = along.cross(Vector((0.0, 0.0, 1.0)))
    if side.length < 1e-6:
        side = Vector((1.0, 0.0, 0.0))
    side.normalize()
    up = side.cross(along).normalized()
    return Matrix((side, along, up)).transposed()


def ranger_queue(mesh, pieces):
    """0.0.9.18 (#355) : la queue refaite (voir QUEUE_BASE). pieces : [(indices, nombre de sommets, centre)] des morceaux
    de la queue : 9 boules (chacune en deux ou trois coques superposées, de 100 sommets) et 8 tubes (24 sommets) qui vont
    du centre d'une boule au centre de la suivante. Chaque boule est déplacée en bloc à sa place sur la nouvelle ligne ;
    chaque tube aussi, allongé ou raccourci pour aller d'une boule à l'autre. Rend {os : indices des sommets}."""
    balls = []
    tubes = []
    for indices, count, centre in pieces:
        if count == 24:
            tubes.append(indices)
            continue
        for ball in balls:
            if (ball[0] - centre).length < 1e-3:
                ball[1].append(indices)
                break
        else:
            balls.append((centre.copy(), [indices]))
    balls.sort(key=lambda ball: ball[0].y)
    if len(balls) != QUEUE_BOULES or len(tubes) != QUEUE_BOULES - 1:
        raise SystemExit("brioche.py : la queue n'a pas %d boules et %d tubes (%d, %d)" % (QUEUE_BOULES, QUEUE_BOULES - 1, len(balls), len(tubes)))
    old = [ball[0] for ball in balls]
    count = len(old)
    points = mesh.vertices
    new_frame = repere(QUEUE_DIR)
    groups = {name: [] for name in QUEUE_OS}
    for index, (centre, parts) in enumerate(balls):
        turn = new_frame @ repere(old[min(index + 1, count - 1)] - old[max(index - 1, 0)]).transposed()
        for indices in parts:
            for vertex in indices:
                points[vertex].co = QUEUE_POINTS[index] + turn @ (points[vertex].co - centre)
            groups[QUEUE_OS[index]].extend(indices)
    used = set()
    for indices in tubes:
        centre = sum((points[vertex].co for vertex in indices), Vector()) / len(indices)
        index = min(range(count - 1), key=lambda k: ((old[k] + old[k + 1]) / 2.0 - centre).length)
        if index in used:
            raise SystemExit("brioche.py : deux tubes de la queue au même endroit")
        used.add(index)
        axis = old[index + 1] - old[index]
        frame = repere(axis)
        stretch = frame @ Matrix.Diagonal((1.0, QUEUE_PAS / axis.length, 1.0)) @ frame.transposed()
        turn = new_frame @ frame.transposed()
        middle = (old[index] + old[index + 1]) / 2.0
        target = (QUEUE_POINTS[index] + QUEUE_POINTS[index + 1]) / 2.0
        for vertex in indices:
            points[vertex].co = target + turn @ (stretch @ (points[vertex].co - middle))
        groups[QUEUE_OS[index]].extend(indices)
    return groups


def lire_personnage(scene):
    bpy.ops.import_scene.gltf(filepath=SOURCE)
    source = next(o for o in scene.objects if o.type == "MESH")
    source.data.transform(source.matrix_world)
    source.matrix_world = Matrix.Identity(4)
    source.data.transform(T(-CENTRE))
    return source


# --- Pièces du monde : couleurs dans les sommets, couronne à part, crocs --------------------------------------------

def couleurs(mesh):
    """Couleur de chaque coin de face : celle de sa matière (déjà linéaire dans Blender)."""
    base = []
    for mat in mesh.materials:
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        base.append(tuple(bsdf.inputs["Base Color"].default_value)[:3])
    layer = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "CORNER")
    flat = np.zeros(len(mesh.loops) * 4)
    for poly in mesh.polygons:
        color = base[poly.material_index]
        for loop in range(poly.loop_start, poly.loop_start + poly.loop_total):
            flat[loop * 4:loop * 4 + 4] = (*color, 1.0)
    layer.data.foreach_set("color", flat)
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = 0


def garder_faces(obj, keep):
    """Ne garde que les faces dont la matière est dans `keep` (ou hors de `keep` si négatif)."""
    names = [m.name for m in obj.data.materials]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    gone = [f for f in bm.faces if not keep(names[f.material_index])]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def ajouter_crocs(obj):
    """Deux petits crocs blancs sous le nez (cônes pointe en bas), dans le groupe de l'os « Crocs »."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    start = len(bm.verts)
    for side in (-1.0, 1.0):
        made = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=10, radius1=0.0, radius2=0.012, depth=0.034,
                                     matrix=T((side * 0.028, -0.392, 0.158)))
        for v in made["verts"]:
            v.co.y -= 0.0
    bm.verts.ensure_lookup_table()
    added = [v.index for v in bm.verts if v.index >= start]
    bm.to_mesh(obj.data)
    bm.free()
    mesh = obj.data
    layer = mesh.color_attributes["Couleur"]
    color = tuple(E.lineaire(CROCS_COULEUR))
    added_set = set(added)
    for poly in mesh.polygons:
        if poly.vertices[0] in added_set:
            for loop in range(poly.loop_start, poly.loop_start + poly.loop_total):
                layer.data[loop].color = (*color, 1.0)
            poly.use_smooth = True
    return added


# --- 0.0.9.19 : la couronne refaite (demande de l'utilisateur : « elle fait trop lune ») ----------------------------
# Une vraie couronne ronde, droite, posée au milieu du haut de la tête : un bandeau d'or (bords roulés, huit pierres :
# turquoise et rouges), huit fleurons (quatre grands, quatre petits) surmontés de perles, deux arceaux d'or croisés
# au-dessus d'un coussin de velours rouge, et un petit globe d'or avec sa croix au sommet. Plus grosse et plus haute que
# celle du personnage (0,24 m de large, 0,18 m de haut ; l'ancienne : 0,19 et 0,18 m de travers, sur le côté).
# « Couronne » : l'or et les pierres (le jeu la dessine en or poli) ; « Coussin » : le velours (matière normale).
COURONNE_BASE = Vector((0.0, -0.05, 0.486))
COURONNE_R = 0.112
COURONNE_HAUT = 0.050
OR = (1.0, 0.80, 0.30)
OR_SOMBRE = (0.86, 0.60, 0.16)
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
    """La couronne (or et pierres) et son coussin de velours : deux objets, à la place de la couronne du personnage."""
    base = COURONNE_BASE
    r0, r1, h = COURONNE_R, COURONNE_R * 1.07, COURONNE_HAUT
    gold = bmesh.new()
    colors = {}
    _peindre(gold, _bandeau(gold, base, r0, r1, h), OR, colors)
    # Bords roulés, en bas et en haut.
    for z, r, thick in ((0.002, r0 + 0.002, 0.0055), (h, r1 + 0.001, 0.0048)):
        ring = [base + Vector((math.cos(a) * r, math.sin(a) * r, z)) for a in (2.0 * math.pi * k / 48 for k in range(48))]
        _peindre(gold, _tube(gold, ring, thick, 8, True), OR_SOMBRE, colors)
    # Huit pierres sur le bandeau, à mi-hauteur : turquoise devant et derrière, rubis entre.
    for k in range(8):
        a = math.pi * 0.5 + 2.0 * math.pi * k / 8.0
        rr = (r0 + r1) * 0.5 + 0.004
        at = base + Vector((math.cos(a) * rr, math.sin(a) * rr, h * 0.5))
        rot = Matrix.Rotation(a, 3, "Z")
        big = k % 2 == 0
        _peindre(gold, _sphere(gold, at, 0.0118 if big else 0.0095, (0.45, 1.0, 1.25 if big else 1.0), rot, 12, 8),
                 TURQUOISE if big else RUBIS, colors)
    # Huit fleurons : les grands au-dessus des turquoises, les petits entre ; une perle au bout de chacun.
    for k in range(8):
        a = math.pi * 0.5 + 2.0 * math.pi * k / 8.0
        big = k % 2 == 0
        height = 0.058 if big else 0.036
        foot = base + Vector((math.cos(a) * r1, math.sin(a) * r1, h - 0.003))
        _peindre(gold, _fleuron(gold, foot, a, height, 0.020 if big else 0.015), OR, colors)
        _peindre(gold, _sphere(gold, foot + Vector((math.cos(a) * 0.004, math.sin(a) * 0.004, height + 0.006)), 0.0085 if big else 0.007, u=10, v=6), PERLE, colors)
    # Deux arceaux croisés, des grands fleurons (devant-derrière, gauche-droite) jusqu'au sommet, un peu creusés au milieu.
    top = base.z + 0.138
    for a in (math.pi * 0.5, 0.0):
        points = []
        for i in range(25):
            t = -1.0 + 2.0 * i / 24.0
            reach = r1 * 0.98 * math.sin(t * math.pi * 0.5)
            lift = math.cos(t * math.pi * 0.5)
            z = base.z + h + 0.012 + (top - base.z - h - 0.012) * (lift ** 0.6) - 0.010 * (lift ** 8)
            points.append(Vector((base.x + math.cos(a) * reach, base.y + math.sin(a) * reach, z)))
        _peindre(gold, _tube(gold, points, 0.0055, 8), OR, colors)
        # Perles le long de l'arceau.
        for i in (4, 8, 16, 20):
            _peindre(gold, _sphere(gold, points[i], 0.0052, u=8, v=5), PERLE, colors)
    # Le globe et sa croix au sommet.
    orb = Vector((base.x, base.y, top + 0.012))
    _peindre(gold, _sphere(gold, orb, 0.018, u=16, v=10), OR, colors)
    _peindre(gold, _tube(gold, [orb + Vector((0, 0, 0.012)), orb + Vector((0, 0, 0.040))], 0.0042, 8), OR, colors)
    _peindre(gold, _tube(gold, [orb + Vector((-0.011, 0, 0.029)), orb + Vector((0.011, 0, 0.029))], 0.0042, 8), OR, colors)
    crown = _objet_couleurs("Couronne", gold, colors, scene)
    gold.free()
    # Le coussin de velours rouge : un dôme dans le bandeau, qui monte entre les arceaux.
    soft = bmesh.new()
    cushion_colors = {}
    dome = _sphere(soft, base + Vector((0.0, 0.0, 0.012)), 1.0, (r0 * 0.97, r0 * 0.97, 0.112), None, 24, 14)
    # Seulement la moitié du haut.
    under = [f for f in soft.faces if f.calc_center_median().z < base.z + 0.010]
    bmesh.ops.delete(soft, geom=under, context="FACES")
    loose = [v for v in soft.verts if not v.link_faces]
    bmesh.ops.delete(soft, geom=loose, context="VERTS")
    _peindre(soft, list(soft.faces), VELOURS, cushion_colors)
    cushion = _objet_couleurs("Coussin", soft, cushion_colors, scene)
    soft.free()
    return crown, cushion


# --- Squelette -------------------------------------------------------------------------------------------------------

def squelette(scene):
    data = bpy.data.armatures.new("Brioche_os")
    rig = bpy.data.objects.new("Brioche_squelette", data)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, parent in OS:
        bone = data.edit_bones.new(name)
        bone.head = Vector(head)
        bone.tail = Vector(head) + Vector((0.0, 0.0, 0.05))
        bone.align_roll(Vector((0.0, -1.0, 0.0)))
        if parent:
            bone.parent = data.edit_bones[parent]
            bone.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def lier(obj, rig, groups):
    """Poids : chaque sommet suit un seul os (groups : os → indices des sommets)."""
    for name in NOMS:
        group = obj.vertex_groups.new(name=name)
        if groups.get(name):
            group.add(groups[name], 1.0, "REPLACE")
    obj.parent = rig
    modifier = obj.modifiers.new("Squelette", "ARMATURE")
    modifier.object = rig


# --- Poses -----------------------------------------------------------------------------------------------------------
# Une pose : os → (déplacement, rotation, échelle), dans les axes du modèle, autour de la tête de l'os, par rapport à son
# parent (déjà posé). Rien : la pose de repos (couché, comme le personnage).

UN = Vector((1.0, 1.0, 1.0))


class Pose:
    def __init__(self):
        self.os = {}

    def mettre(self, name, t=(0.0, 0.0, 0.0), q=None, s=None):
        old = self.os.get(name, (Vector(), Quaternion(), UN.copy()))
        self.os[name] = (old[0] + Vector(t), (q if q is not None else Quaternion()) @ old[1], Vector(s) if s is not None else old[2])

    def monde(self):
        """Matrice de chaque os : ce qu'elle fait à un point du modèle au repos."""
        made = {}
        for name in NOMS:
            t, q, s = self.os.get(name, (Vector(), Quaternion(), UN))
            head = TETES[name]
            local = T(head + t) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1.0)) @ T(-head)
            made[name] = (made[PARENTS[name]] @ local) if PARENTS[name] else local
        return made


def yeux(pose, ouverts):
    """Yeux ouverts (1), mi-clos (0,5), fermés (0,1 : un trait, sans reflet), grands ouverts (1,15)."""
    for side in ("G", "D"):
        pose.mettre("Oeil." + side, s=(1.0 if ouverts <= 1.0 else ouverts, 1.0, ouverts))
        if ouverts < 0.3:
            pose.mettre("Reflets." + side, s=(0.01, 0.01, 0.01))


def oreilles(pose, arriere=0.0, dehors=0.0, bas=0.0):
    """Oreilles : penchées en arrière (degrés), vers l'extérieur (degrés), un peu descendues (m)."""
    pose.mettre("Oreille.G", t=(0.0, 0.0, -bas), q=ry(dehors) @ rx(-arriere))
    pose.mettre("Oreille.D", t=(0.0, 0.0, -bas), q=ry(-dehors) @ rx(-arriere))


def queue(pose, t, base, bout, forme=1.0, crochet=0.0, ondule=0.0, cote=0.0, vitesse=1.0, gonflee=1.0):
    """0.0.9.18 (#355) : la queue, comme un vrai chat. Angles en degrés au-dessus de l'horizontale, vers l'arrière, comptés
    dans le monde (le roulis, le lacet et le tangage du corps sont annulés à la base) : 0 couchée derrière, 90 dressée,
    plus de 90 : le bout revient vers la tête. Du premier morceau (base) au dernier (bout), l'angle change vite au début
    si forme > 1 (elle descend vers le sol puis s'y pose), régulièrement si forme = 1 ; crochet : le bout se recourbe
    encore (en point d'interrogation). ondule : vague de haut en bas qui part de la base (degrés, plus forte vers le
    bout) ; cote : petit balancement de côté, seulement des trois derniers morceaux ; vitesse : tours par seconde (un
    nombre entier de tours par animation) ; gonflee : plus épaisse (pas plus longue)."""
    segments = QUEUE_BOULES - 1
    corps = pose.monde()["Corps"].to_3x3().normalized().to_quaternion()
    previous = QUEUE_REPOS
    wave = t * vitesse * math.tau
    for index, name in enumerate(QUEUE_OS):
        u = index / (segments - 1)
        if index < segments:
            angle = base + (bout - base) * (1.0 - (1.0 - u) ** forme)
            angle += crochet * max(0.0, (u - 0.5) / 0.5) ** 2
            angle += ondule * math.sin(wave - index * 0.7) * (0.3 + 0.7 * u)
            pitch = angle - previous
            previous = angle
        else:
            pitch = 0.0
        sway = cote * math.sin(wave - index * 0.8) if segments - 3 <= index < segments else 0.0
        turn = rx(pitch) @ Quaternion(QUEUE_COTE, math.radians(sway))
        if index == 0:
            pose.mettre(name, q=corps.inverted() @ turn, s=(gonflee, gonflee, gonflee))
        else:
            # Gonflée : la base grossit tout ; chaque os revient d'autant vers le précédent (la queue ne s'allonge pas).
            shift = (QUEUE_POINTS[index] - QUEUE_POINTS[index - 1]) * (1.0 / gonflee - 1.0)
            pose.mettre(name, t=tuple(shift), q=turn)


def sans_crocs(pose):
    pose.mettre("Crocs", s=(0.01, 0.01, 0.01))


def respire(pose, t, periode, force=1.0):
    breath = math.sin(t / periode * math.tau) * force
    pose.mettre("Corps", s=(1.0 + 0.012 * breath, 1.0, 1.0 + 0.02 * breath))


def pose_couche(t, _):
    """Couché en boule (« pain » de chat), il respire, une oreille frémit, il cligne des yeux, la queue bat doucement."""
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Corps", t=(0.0, 0.0, -0.012))
    respire(pose, t, 3.0)
    pose.mettre("Tete", t=(0.0, 0.0, -0.008), q=rz(4.0 * math.sin(t / 6.0 * math.tau)) @ ry(2.5 * math.sin(t / 3.0 * math.tau)))
    twitch = paliers(t, [(0.0, 0.0), (2.1, 0.0), (2.18, 1.0), (2.3, 0.0), (2.38, 0.7), (2.5, 0.0)], 6.0)
    oreilles(pose, arriere=4.0, dehors=3.0)
    pose.mettre("Oreille.G", q=rx(-18.0 * twitch) @ ry(10.0 * twitch))
    blink = paliers(t, [(0.0, 1.0), (4.4, 1.0), (4.52, 0.1), (4.7, 0.1), (4.85, 1.0)], 6.0)
    yeux(pose, blink)
    queue(pose, t, base=-55.0, bout=30.0, forme=2.2, ondule=4.0, cote=2.0, vitesse=1.0 / 3.0)
    return pose


def pose_assis(t, _):
    """Assis aux aguets : l'avant se lève, il regarde autour de lui, oreilles dressées."""
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Corps", t=(0.0, 0.0, 0.03), q=rx(-10.0))
    respire(pose, t, 2.0, 0.7)
    look = paliers(t, [(0.0, 0.0), (0.4, 0.0), (0.8, 22.0), (1.8, 22.0), (2.3, -18.0), (3.2, -18.0), (3.7, 0.0)], 4.0)
    tilt = paliers(t, [(0.0, 0.0), (1.0, 0.0), (1.3, 8.0), (1.7, 8.0), (2.0, 0.0)], 4.0)
    pose.mettre("Tete", t=(0.0, -0.01, 0.04), q=rz(look) @ ry(tilt) @ rx(6.0))
    oreilles(pose, arriere=-8.0, dehors=-4.0)
    blink = paliers(t, [(0.0, 1.0), (2.9, 1.0), (3.0, 0.1), (3.08, 0.1), (3.2, 1.0)], 4.0)
    yeux(pose, blink)
    queue(pose, t, base=-50.0, bout=40.0, forme=2.0, ondule=5.0, cote=2.0, vitesse=0.5)
    return pose


def patte(u, longueur, levee, appui=0.6):
    """Une patte au cours d'un pas (u : 0 à 1) : (avance, hauteur) ; en appui elle recule sous le corps, puis se lève et
    revient devant."""
    u %= 1.0
    if u < appui:
        return (-0.5 + u / appui) * longueur, 0.0
    v = (u - appui) / (1.0 - appui)
    return (0.5 - doux(v)) * longueur, math.sin(v * math.pi) * levee


def pose_marche(t, _):
    """Il marche à petits pas pressés de « mochi » : pattes en diagonale, le corps se balance et dodeline."""
    period = 0.5
    u = t / period
    pose = Pose()
    sans_crocs(pose)
    bob = abs(math.sin(u * math.tau)) * 0.012
    pose.mettre("Corps", t=(0.0, 0.0, 0.018 + bob), q=ry(3.0 * math.sin(u * math.tau)))
    pose.mettre("Tete", t=(0.0, 0.0, 0.01), q=ry(-2.5 * math.sin(u * math.tau)) @ rz(2.0 * math.sin(u * math.tau)))
    for name, phase in (("PatteAv.G", 0.0), ("PatteAr.D", 0.0), ("PatteAv.D", 0.5), ("PatteAr.G", 0.5)):
        step, lift = patte(u + phase, 0.16, 0.045)
        pose.mettre(name, t=(0.0, step, lift))
    oreilles(pose, arriere=-4.0)
    yeux(pose, 1.0)
    queue(pose, t, base=30.0, bout=75.0, crochet=12.0, ondule=4.0, cote=1.5, vitesse=2.0)
    return pose


def pose_trot(t, _):
    """En petits bonds : tout le chat saute, s'écrase un peu en touchant le sol, rebondit."""
    period = 0.45
    u = (t / period) % 1.0
    pose = Pose()
    sans_crocs(pose)
    # 0 à 0,25 : au sol (écrasé) ; 0,25 à 1 : en l'air.
    if u < 0.25:
        squash = math.sin(u / 0.25 * math.pi)
        height = 0.0
    else:
        squash = 0.0
        height = math.sin((u - 0.25) / 0.75 * math.pi) * 0.09
    pose.mettre("Racine", t=(0.0, 0.0, height), s=(1.0 + 0.06 * squash, 1.0 + 0.03 * squash, 1.0 - 0.1 * squash))
    pose.mettre("Corps", t=(0.0, 0.0, 0.015), q=rx(6.0 * math.sin(u * math.tau)))
    pose.mettre("Tete", q=rx(-4.0 * math.sin(u * math.tau)))
    stretch = math.sin(max(u - 0.25, 0.0) / 0.75 * math.pi)
    for side in ("G", "D"):
        pose.mettre("PatteAv." + side, t=(0.0, -0.04 * stretch, 0.0))
        pose.mettre("PatteAr." + side, t=(0.0, 0.05 * stretch, 0.0))
    oreilles(pose, arriere=12.0 * stretch)
    yeux(pose, 1.0)
    queue(pose, t, base=20.0, bout=60.0, crochet=8.0, ondule=6.0, cote=1.0, vitesse=1.0 / period)
    return pose


def pose_mange(t, _):
    """Il grignote la Ronronnelle : tête baissée, petits coups de mâchoire, yeux mi-clos de plaisir."""
    pose = Pose()
    sans_crocs(pose)
    respire(pose, t, 2.5, 0.6)
    chew = math.sin(t * 5.0 * math.tau)
    dip = paliers(t, [(0.0, 1.0), (1.6, 1.0), (1.9, 0.6), (2.2, 1.0)], 2.5)
    pose.mettre("Tete", t=(0.0, -0.025 * dip, -0.03 * dip), q=rx(14.0 * dip + 3.0 * chew))
    oreilles(pose, arriere=6.0, dehors=8.0)
    yeux(pose, 0.45)
    queue(pose, t, base=-55.0, bout=30.0, forme=2.2, ondule=4.0, cote=2.0, vitesse=0.8)
    return pose


def pose_dort(t, _):
    """Il dort : plus bas, yeux fermés, tête un peu penchée, grande respiration lente, queue immobile."""
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Corps", t=(0.0, 0.0, -0.025))
    respire(pose, t, 2.5, 1.6)
    pose.mettre("Tete", t=(0.0, 0.0, -0.02), q=ry(9.0) @ rx(4.0 + 1.5 * math.sin(t / 2.5 * math.tau)))
    oreilles(pose, arriere=10.0, dehors=14.0, bas=0.01)
    yeux(pose, 0.1)
    queue(pose, t, base=-52.0, bout=5.0, forme=3.0)
    return pose


def pose_frotte(t, _):
    """Il accepte : il se frotte contre le joueur, la tête se tourne et glisse d'un côté à l'autre, yeux fermés."""
    period = 2.0
    u = t / period
    side = math.sin(u * math.tau)
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Corps", t=(0.025 * side, -0.01, 0.015), q=ry(9.0 * side) @ rz(6.0 * side))
    pose.mettre("Tete", t=(0.0, -0.01, 0.01), q=rz(16.0 * side) @ ry(12.0 * side) @ rx(-4.0))
    oreilles(pose, arriere=14.0, dehors=10.0)
    yeux(pose, 0.1)
    queue(pose, t, base=65.0, bout=95.0, crochet=8.0, ondule=3.0, cote=1.5, vitesse=1.0)
    return pose


def pose_sursaut(t, _):
    """Un coup : il sursaute (bond sur place, grands yeux, oreilles en arrière, queue gonflée), puis fixe le joueur."""
    u = (t / 0.8) % 1.0
    jump = math.sin(min(u / 0.5, 1.0) * math.pi) if u < 0.5 else 0.0
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Racine", t=(0.0, 0.03 * jump, 0.11 * jump), s=(1.0 - 0.04 * jump, 1.0, 1.0 + 0.1 * jump))
    pose.mettre("Corps", t=(0.0, 0.0, 0.02), q=rx(-8.0 * jump))
    pose.mettre("Tete", t=(0.0, 0.0, 0.02))
    oreilles(pose, arriere=35.0, dehors=20.0)
    yeux(pose, 1.15)
    queue(pose, t, base=55.0, bout=85.0, ondule=3.0, vitesse=2.5, gonflee=1.25)
    return pose


def pose_feule(t, _):
    """Deux coups : il se fâche pour de bon : dos rond et gonflé, tête basse en avant, oreilles plaquées, crocs, yeux
    plissés, queue gonflée ; il tremble de colère."""
    pose = Pose()
    shake = math.sin(t * 14.0 * math.tau) * 0.004
    pulse = 0.5 + 0.5 * math.sin(t / 1.5 * math.tau)
    pose.mettre("Racine", t=(shake, 0.0, 0.0))
    pose.mettre("Corps", t=(0.0, 0.01, 0.06), q=rx(4.0), s=(1.04, 1.0, 1.12 + 0.03 * pulse))
    pose.mettre("Tete", t=(0.0, -0.035, -0.045), q=rx(10.0 + 3.0 * pulse), s=(1.0 / 1.04, 1.0, 1.0 / (1.12 + 0.03 * pulse)))
    oreilles(pose, arriere=32.0, dehors=42.0)
    yeux(pose, 0.55)
    pose.mettre("Crocs", s=(1.0, 1.0, 1.0 + 0.15 * pulse))
    queue(pose, t, base=72.0, bout=95.0, ondule=2.0, vitesse=2.0, gonflee=1.25)
    return pose


# --- 0.0.9.10 (#60, 2e partie) : caresses, jeu à la pelote, Brioche céleste -----------------------------------------

def content(pose):
    """Yeux fermés de plaisir, oreilles détendues, sans crocs."""
    sans_crocs(pose)
    yeux(pose, 0.1)
    oreilles(pose, arriere=8.0, dehors=12.0)


def pose_caresse_1(t, _):
    """Caresse « dandine » : il se balance de plaisir d'une patte sur l'autre, la tête penchée qui suit, yeux fermés,
    la queue dressée qui ondule."""
    u = t / 1.6
    side = math.sin(u * math.tau)
    hop = abs(math.sin(u * math.tau))
    pose = Pose()
    content(pose)
    pose.mettre("Racine", t=(0.012 * side, 0.0, 0.0), q=ry(7.0 * side))
    pose.mettre("Corps", t=(0.0, 0.0, 0.012 + 0.01 * hop), q=rx(-4.0))
    respire(pose, t, 1.6, 0.8)
    pose.mettre("Tete", t=(0.0, 0.0, 0.012), q=ry(-11.0 * side) @ rz(6.0 * side) @ rx(-5.0))
    for name, phase in (("PatteAv.G", 0.0), ("PatteAv.D", 0.5)):
        lift = max(0.0, math.sin((u + phase) * math.tau)) * 0.018
        pose.mettre(name, t=(0.0, 0.0, lift))
    queue(pose, t, base=55.0, bout=95.0, crochet=10.0, ondule=5.0, cote=2.0, vitesse=1.0 / 0.8)
    return pose


def pose_caresse_2(t, _):
    """Caresse « étire » : il s'étire de tout son long, pattes de devant loin devant, l'arrière levé, la tête tendue,
    puis revient en boule, content."""
    reach = paliers(t, [(0.0, 0.0), (0.2, 0.0), (0.8, 1.0), (1.9, 1.0), (2.5, 0.0)], 3.0)
    pose = Pose()
    content(pose)
    pose.mettre("Corps", t=(0.0, -0.03 * reach, 0.01 - 0.025 * reach), q=rx(10.0 * reach), s=(1.0, 1.0 + 0.1 * reach, 1.0 - 0.04 * reach))
    pose.mettre("Tete", t=(0.0, -0.03 * reach, 0.0), q=rx(-16.0 * reach), s=(1.0, 1.0 / (1.0 + 0.1 * reach), 1.0 / (1.0 - 0.04 * reach)))
    for side in ("G", "D"):
        pose.mettre("PatteAv." + side, t=(0.0, -0.11 * reach, 0.0))
        pose.mettre("PatteAr." + side, t=(0.0, 0.03 * reach, 0.0))
    yawn = paliers(t, [(0.0, 0.0), (0.9, 0.0), (1.1, 1.0), (1.6, 1.0), (1.8, 0.0)], 3.0)
    pose.mettre("Crocs", s=(1.0, 1.0, 0.01 + 0.99 * yawn))
    queue(pose, t, base=-40.0 + 95.0 * reach, bout=35.0 + 60.0 * reach, forme=1.6 - 0.6 * reach, ondule=3.0, cote=1.0, vitesse=2.0 / 3.0)
    return pose


def pose_caresse_3(t, _):
    """Caresse « se roule » : il se laisse tomber sur le côté, le ventre offert, pattes en l'air qui pédalent un peu,
    puis se remet en boule."""
    roll = paliers(t, [(0.0, 0.0), (0.25, 0.0), (0.85, 1.0), (2.2, 1.0), (2.8, 0.0)], 3.0)
    angle = 72.0 * roll
    a = math.radians(angle)
    pose = Pose()
    content(pose)
    pose.mettre("Racine", t=(-0.19 * math.sin(a), 0.0, 0.28 * math.sin(a)), q=ry(angle))
    respire(pose, t, 1.5, 1.2)
    pose.mettre("Tete", q=ry(10.0 * roll) @ rz(8.0 * math.sin(t / 1.5 * math.tau) * roll))
    for name, phase in (("PatteAv.G", 0.0), ("PatteAv.D", 0.3), ("PatteAr.G", 0.55), ("PatteAr.D", 0.8)):
        kick = math.sin((t / 0.7 + phase) * math.tau) * roll
        pose.mettre(name, t=(0.0, 0.02 * kick, 0.03 * roll + 0.012 * kick))
    # Sur le côté, la base de la queue est plus haute : elle retombe vers le sol.
    queue(pose, t, base=-40.0 - 30.0 * roll, bout=20.0 - 20.0 * roll, forme=2.0 - 0.5 * roll, ondule=4.0, cote=1.5, vitesse=1.0)
    return pose


def pose_joue(t, _):
    """Il joue à la pelote : tapi, l'arrière qui frétille, il bondit, puis tape la pelote de la patte droite, deux fois,
    grands yeux de chasseur, oreilles en avant, la queue qui fouette."""
    crouch = paliers(t, [(0.0, 1.0), (0.75, 1.0), (0.85, 0.0), (1.9, 0.0), (2.0, 1.0)], 2.0)
    leap = paliers(t, [(0.0, 0.0), (0.75, 0.0), (0.88, 1.0), (1.0, 0.0)], 2.0)
    wiggle = math.sin(t * 9.0 * math.tau) * (1.0 if t < 0.75 else 0.0)
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Racine", t=(0.0, -0.07 * leap, 0.07 * leap))
    pose.mettre("Corps", t=(0.0, 0.0, -0.03 * crouch + 0.01), q=rx(9.0 * crouch) @ rz(5.0 * wiggle))
    pose.mettre("Tete", t=(0.0, -0.01, -0.02 * crouch), q=rx(-6.0 * crouch))
    swipe = 0.0
    for start in (1.05, 1.45):
        if start <= t < start + 0.35:
            swipe = math.sin((t - start) / 0.35 * math.pi)
    pose.mettre("PatteAv.D", t=(0.04 * swipe, -0.09 * swipe, 0.16 * swipe), q=rx(-35.0 * swipe))
    oreilles(pose, arriere=-12.0, dehors=-6.0)
    yeux(pose, 1.15)
    queue(pose, t, base=-45.0, bout=15.0, forme=1.8, ondule=6.0, cote=2.0, vitesse=3.0)
    return pose


def pose_celeste(t, _):
    """Brioche céleste : dressé, solennel, la couronne sur la tête, le bâton céleste dans la patte droite : il le lève
    haut, puis frappe le sol d'un coup sec (le jeu fait l'aura et l'éclair), et le tient droit."""
    raise_ = paliers(t, [(0.0, 0.0), (0.5, 0.0), (1.0, 1.0), (1.15, 1.0), (1.25, -0.6), (1.6, -0.6), (2.1, 0.0)], 2.5)
    pose = Pose()
    sans_crocs(pose)
    pose.mettre("Corps", t=(0.0, 0.01, 0.05), q=rx(-16.0))
    respire(pose, t, 2.5, 0.6)
    pose.mettre("Tete", t=(0.0, 0.0, 0.05), q=rx(8.0 - 6.0 * max(raise_, 0.0)))
    # La patte qui tient le bâton : levée de 0,12 m au repos (le bâton touche presque le sol), plus haut pour frapper.
    pose.mettre("PatteAv.D", t=(0.0, -0.02, 0.12 + 0.16 * raise_))
    oreilles(pose, arriere=-10.0, dehors=-6.0)
    yeux(pose, 0.8)
    queue(pose, t, base=55.0, bout=85.0, crochet=5.0, ondule=3.0, cote=1.0, vitesse=0.4)
    return pose


ANIMATIONS = [("couche", 6.0, pose_couche), ("assis", 4.0, pose_assis), ("marche", 0.5, pose_marche),
              ("trot", 0.45, pose_trot), ("mange", 2.5, pose_mange), ("dort", 5.0, pose_dort),
              ("frotte", 2.0, pose_frotte), ("sursaut", 0.8, pose_sursaut), ("feule", 1.5, pose_feule),
              ("caresse_1", 1.6, pose_caresse_1), ("caresse_2", 3.0, pose_caresse_2), ("caresse_3", 3.0, pose_caresse_3),
              ("joue", 2.0, pose_joue), ("celeste", 2.5, pose_celeste)]

# Le bâton céleste (0.0.9.10) : une pièce à part, tenue par la patte avant droite, cachée par le jeu sauf pour Brioche
# céleste. Droit, à côté de la patte (le pied du bâton à 0,12 m sous la patte levée de la pose « celeste ») ; un manche
# clair, une bague dorée et un orbe bleu ciel en haut.
BATON_PIED = Vector((-0.215, -0.31, -0.02))
BATON_HAUT = 0.64
BATON_COULEURS = {"manche": (0.95, 0.88, 0.70), "bague": (0.95, 0.72, 0.25), "orbe": (0.62, 0.90, 1.0)}


def baton(scene):
    mesh = bpy.data.meshes.new("Baton")
    bm = bmesh.new()
    parts = []
    start = len(bm.verts)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.011, radius2=0.013, depth=BATON_HAUT,
                          matrix=T(BATON_PIED + Vector((0.0, 0.0, BATON_HAUT / 2.0))))
    parts.append(("manche", start, len(bm.verts)))
    start = len(bm.verts)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.022, radius2=0.016, depth=0.03,
                          matrix=T(BATON_PIED + Vector((0.0, 0.0, BATON_HAUT + 0.005))))
    parts.append(("bague", start, len(bm.verts)))
    start = len(bm.verts)
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.042, matrix=T(BATON_PIED + Vector((0.0, 0.0, BATON_HAUT + 0.055))))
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


def canaux(rig, pose):
    """Pose → canaux Blender de chaque os (déplacement, rotation, échelle dans l'espace de l'os)."""
    monde = pose.monde()
    made = {}
    for name in NOMS:
        rest = rig.data.bones[name].matrix_local
        parent = PARENTS[name]
        relative = (monde[parent].inverted() @ monde[name]) if parent else monde[name]
        local = rest.inverted() @ relative @ rest
        loc, rot, scale = local.decompose()
        made[name] = (loc, rot, scale)
    return made


def creer_actions(rig):
    rig.animation_data_create()
    actions = {}
    for name, seconds, func in ANIMATIONS:
        count = int(round(seconds * FPS))
        frames = [canaux(rig, func(index / FPS, None)) for index in range(count)]
        frames.append(frames[0])
        action = bpy.data.actions.new(name)
        slot = action.slots.new(id_type="OBJECT", name=rig.name)
        bag = action.layers.new("Couche").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
        for bone in NOMS:
            turns = []
            previous = None
            for frame in frames:
                turn = frame[bone][1].copy()
                if previous is not None and turn.dot(previous) < 0.0:
                    turn.negate()
                turns.append(turn)
                previous = turn
            turns[-1] = turns[0].copy()
            for path, size, values in (("location", 3, [f[bone][0] for f in frames]), ("rotation_quaternion", 4, turns),
                                       ("scale", 3, [f[bone][2] for f in frames])):
                for index in range(size):
                    curve = bag.fcurves.new('pose.bones["%s"].%s' % (bone, path), index=index, group_name=bone)
                    curve.keyframe_points.add(len(frames))
                    flat = []
                    for at, value in enumerate(values):
                        flat.extend((float(at), float(value[index])))
                    curve.keyframe_points.foreach_set("co", flat)
                    for point in curve.keyframe_points:
                        point.interpolation = "LINEAR"
                    curve.update()
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        actions[name] = action
    return actions


def jouer(rig, action):
    data = rig.animation_data
    for track in data.nla_tracks:
        track.mute = True
    data.action = action
    if action is not None:
        data.action_slot = action.slots[0]
    else:
        for pb in rig.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)


def verifier(rig, body, rest_points, groups_of):
    """Blender pose-t-il comme le calcul ? Quelques images de chaque animation, sommets comparés."""
    scene = bpy.context.scene
    worst = 0.0
    for name, seconds, func in ANIMATIONS:
        jouer(rig, bpy.data.actions[name])
        for frame in (0, int(seconds * FPS) // 3):
            scene.frame_set(frame)
            evaluated = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
            mesh = evaluated.to_mesh()
            got = np.empty(len(mesh.vertices) * 3)
            mesh.vertices.foreach_get("co", got)
            evaluated.to_mesh_clear()
            got = got.reshape(-1, 3)
            monde = func(frame / FPS, None).monde()
            for bone, indices in groups_of.items():
                if not indices:
                    continue
                m = np.array(monde[bone])
                pts = rest_points[indices]
                expected = pts @ m[:3, :3].T + m[:3, 3]
                worst = max(worst, float(np.abs(got[indices] - expected).max()))
    jouer(rig, None)
    print("VERIF poses : écart le plus grand entre Blender et le calcul : %.6f m" % worst)
    if worst > 1e-3:
        raise SystemExit("brioche.py : les poses de Blender ne suivent pas le calcul")


def verifier_queue():
    """0.0.9.18 (#355) : à chaque image de chaque animation, la queue : écart de côté de chaque boule par rapport à la
    base (QUEUE_COTE_MAX au plus), boules au-dessus du sol (QUEUE_SOL_MIN), boules 3 à 9 hors du corps. Arrête tout sinon."""
    problems = []
    for name, seconds, func in ANIMATIONS:
        side = 0.0
        ground = 1.0
        inside = 1e9
        top = 0.0
        for frame in range(int(round(seconds * FPS))):
            monde = func(frame / FPS, None).monde()
            body = monde["Corps"].inverted()
            base = monde[QUEUE_OS[0]] @ QUEUE_POINTS[0]
            for index, bone in enumerate(QUEUE_OS):
                matrix = monde[bone]
                at = matrix @ QUEUE_POINTS[index]
                radius = QUEUE_RAYONS[index] * matrix.to_3x3().col[1].length
                side = max(side, abs(at.x - base.x))
                ground = min(ground, at.z - radius)
                top = max(top, at.z + radius)
                if index >= 2:
                    local = body @ at - CORPS_CENTRE
                    inside = min(inside, sum((local[k] / CORPS_DEMI[k]) ** 2 for k in range(3)))
        print("QUEUE %-9s côté %.1f cm, sol %+.1f cm, corps %.2f, haut %.2f m" % (name, side * 100.0, ground * 100.0, inside, top))
        if side > QUEUE_COTE_MAX or ground < QUEUE_SOL_MIN or inside < 1.0:
            problems.append(name)
    if problems:
        raise SystemExit("brioche.py : la queue va de côté, dans le sol ou dans le corps : %s" % ", ".join(problems))


# --- Modèle lointain : deux poses figées, allégées -------------------------------------------------------------------

def pose_figee(name, rig, body, action, frame, collection, ratio):
    jouer(rig, action)
    bpy.context.scene.frame_set(frame)
    evaluated = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = bpy.data.meshes.new_from_object(evaluated)
    jouer(rig, None)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.vertex_groups.clear()
    decimate = obj.modifiers.new("Alleger", "DECIMATE")
    decimate.ratio = ratio
    bpy.context.view_layer.objects.active = obj
    for other in bpy.context.scene.objects:
        other.select_set(other == obj)
    bpy.ops.object.modifier_apply(modifier=decimate.name)
    return obj


# --- Aperçus ---------------------------------------------------------------------------------------------------------

def apercus(rig, objects, folder):
    os.makedirs(folder, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "VERTEX"
    scene.render.resolution_x = scene.render.resolution_y = 220
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("Fond")
    scene.world = world
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    # 0.0.9.19 : ORBMEKA_ZOOM=1 : de plus près, sur la tête et la couronne.
    zoom = os.environ.get("ORBMEKA_ZOOM") == "1"
    camera.data.ortho_scale = 0.75 if zoom else 1.75
    target = Vector((0.0, -0.05, 0.5)) if zoom else Vector((0.03, 0.22, 0.34))
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj not in objects:
            obj.hide_render = True
    for name, seconds, _ in ANIMATIONS:
        if E.PLANCHES and name not in E.PLANCHES:
            continue
        for obj in objects[1:]:
            obj.hide_render = name != "celeste"
        action = bpy.data.actions[name]
        jouer(rig, action)
        tiles = []
        # 0.0.9.18 (#355) : aussi vu de derrière et de dessus (la queue ne doit pas aller de côté).
        for view, (azimut, hauteur) in enumerate(((30.0, 14.0), (95.0, 6.0), (180.0, 8.0), (180.0, 70.0))):
            a, e = math.radians(azimut), math.radians(hauteur)
            direction = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
            camera.location = target + direction * 3.0
            camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
            row = []
            for k in range(6):
                frame = int(round(seconds * FPS * k / 6.0))
                scene.frame_set(frame)
                path = os.path.join(folder, "_tmp.png")
                scene.render.filepath = path
                bpy.ops.render.render(write_still=True)
                image = bpy.data.images.load(path)
                pixels = np.array(image.pixels[:]).reshape(image.size[1], image.size[0], 4)[::-1, :, :3]
                bpy.data.images.remove(image)
                row.append(pixels)
            tiles.append(np.concatenate(row, axis=1))
        sheet = np.concatenate(tiles, axis=0)
        E.ecrire_png(os.path.join(folder, "brioche_%s.png" % name), (np.clip(sheet, 0.0, 1.0) * 255).astype(np.uint8))
    os.remove(os.path.join(folder, "_tmp.png"))
    jouer(rig, None)


# --- Tout ------------------------------------------------------------------------------------------------------------

def executer():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    body = lire_personnage(scene)
    body.name = "Brioche"
    body.data.name = "Brioche"
    couleurs(body.data)
    # La couronne : une pièce à part (même os que la tête). 0.0.9.19 : refaite (couronne_neuve), avec son coussin ; celle
    # du personnage est retirée du chat.
    crown, cushion = couronne_neuve(scene)
    garder_faces(body, lambda m: m not in COURONNE)
    fangs = ajouter_crocs(body)
    staff = baton(scene)
    # Os de chaque sommet, d'après son morceau ; la queue à part (refaite, 0.0.9.18).
    groups = {name: [] for name in NOMS}
    tail = []
    for indices, mats, centre, size in morceaux(body.data):
        if set(indices) <= set(fangs):
            groups["Crocs"].extend(indices)
            continue
        bone = os_du_morceau(mats, centre, size, len(indices))
        if os.environ.get("ORBMEKA_DETAIL"):
            print("PIECE %-10s %4d %s c=(%.3f %.3f %.3f) s=(%.3f %.3f %.3f)" % (bone, len(indices), sorted(mats), *centre, *size))
        if bone == "queue":
            tail.append((indices, len(indices), centre))
            continue
        groups[bone].extend(indices)
    for bone, indices in ranger_queue(body.data, tail).items():
        groups[bone].extend(indices)
    counted = sum(len(v) for v in groups.values())
    print("MORCEAUX : %d sommets répartis sur %d (%s)" % (counted, len(body.data.vertices),
                                                       ", ".join("%s %d" % (k, len(v)) for k, v in groups.items() if v)))
    if counted != len(body.data.vertices):
        raise SystemExit("brioche.py : des sommets sans os")
    # Une seule matière : la couleur des sommets.
    mat = E.matiere()
    for obj in (body, crown, cushion, staff):
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    rig = squelette(scene)
    lier(body, rig, groups)
    lier(crown, rig, {"Tete": list(range(len(crown.data.vertices)))})
    lier(cushion, rig, {"Tete": list(range(len(cushion.data.vertices)))})
    lier(staff, rig, {"PatteAv.D": list(range(len(staff.data.vertices)))})
    actions = creer_actions(rig)
    rest = np.empty(len(body.data.vertices) * 3)
    body.data.vertices.foreach_get("co", rest)
    verifier(rig, body, rest.reshape(-1, 3), groups)
    verifier_queue()
    triangles = sum(len(p.vertices) - 2 for p in body.data.polygons)
    print("MODELE : Brioche %d triangles, couronne %d triangles, %d os, %d animations"
          % (triangles, sum(len(p.vertices) - 2 for p in crown.data.polygons), len(NOMS), len(actions)))
    far = bpy.data.collections.new("Loin")
    scene.collection.children.link(far)
    sitting = pose_figee("Assis", rig, body, actions["couche"], 0, far, 0.18)
    running = pose_figee("Court", rig, body, actions["trot"], int(0.45 * FPS * 0.62), far, 0.18)
    for obj in (sitting, running):
        print("LOIN : %s %d triangles" % (obj.name, sum(len(p.vertices) - 2 for p in obj.data.polygons)))
    if E.APERCUS:
        apercus(rig, [body, crown, cushion, staff], E.APERCUS)
    if E.EXPORTER:
        out = os.path.join(E.GAME, "assets", "animals")
        jouer(rig, None)
        for track in rig.animation_data.nla_tracks:
            track.mute = False
        scene.frame_set(0)
        E.exporter(os.path.join(out, "brioche.glb"), [rig, body, crown, cushion, staff], True)
        E.exporter(os.path.join(out, "brioche_loin.glb"), [sitting, running], False)
        E.relire(os.path.join(out, "brioche.glb"))
        E.relire(os.path.join(out, "brioche_loin.glb"))
        os.makedirs(os.path.dirname(BLEND), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)


executer()
