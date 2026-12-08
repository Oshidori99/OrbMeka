# OrbMeka 0.0.8.83 (demande de l'utilisateur : une première arme, de la préhistoire ; tout original). Modèles à exporter
# dans assets/items/ :
# - epieu.glb : l'épieu : une longue branche droite, la pointe taillée à l'éclat (facettes de bois clair) ;
# - epieu_durci.glb : le même, la pointe durcie au feu (bois brun sombre, noirci vers la pointe) ;
# - gourdin.glb : le gourdin : une branche épaisse, la poignée écorcée (bois clair), la tête renflée avec ses nœuds.
# Dans le repère du bâton du jeu (ground_items.gd : cylindre de rayon 0,5 et de hauteur 1, le bout à +0,5) : le jeu les
# met à la taille de chaque objet (épaisseur, longueur) et la matière « Arme_ecorce » prend l'écorce de son essence.
# Copies à leur vraie taille pour les images des menus (../menus/modeles).
# Lancer dans Blender : exec(open(r"<dossier du jeu>/sources_blender/armes/generer_armes.py").read())
# Travaille dans sa propre scène (OrbMeka_Armes) ; ne touche à rien d'autre.
import bpy, bmesh, math, os, random
from mathutils import Vector, noise

GAME = os.environ.get("ORBMEKA_GAME", r"C:\Users\Dev\Desktop\Godot\orb-meka")
OUT = os.path.join(GAME, "assets", "items")
MODELS = os.path.join(GAME, "sources_blender", "menus", "modeles")
SCENE = "OrbMeka_Armes"
# Tailles de référence (celles du catalogue du jeu, inventory.gd CATALOG_MODELS).
SPEAR_LENGTH = 1.6
SPEAR_THICK = 0.03
CLUB_LENGTH = 0.6
CLUB_THICK = 0.08
# Pointe : part de la longueur taillée.
TIP_SHARE = 0.12


def lin(hex_color):
    c = [int(hex_color[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def material(name, hex_color, roughness=0.9):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*lin(hex_color), 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def new_object(name, bm, materials, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = smooth and poly.material_index == 0
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def ring(bm, center, radius, sides, phase=0.0, squash=1.0):
    return [bm.verts.new(center + Vector((math.cos(phase + k * math.tau / sides) * radius,
                                         math.sin(phase + k * math.tau / sides) * radius * squash, 0.0))) for k in range(sides)]


def bridge(bm, a, b, mat):
    n = len(a)
    for k in range(n):
        f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
        f.material_index = mat


def cap(bm, r, mat, flip):
    f = bm.faces.new(list(reversed(r)) if flip else r)
    f.material_index = mat


def knot(bm, at, size, rng, mat):
    made = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    seed = Vector((rng.random() * 40, rng.random() * 40, rng.random() * 40))
    for v in made["verts"]:
        d = v.co.normalized()
        v.co = Vector((d.x * size.x, d.y * size.y, d.z * size.z)) * (1.0 + 0.2 * noise.noise(d * 2.0 + seed)) + at
    for f in {face for vert in made["verts"] for face in vert.link_faces}:
        f.material_index = mat


def to_stick_space(obj, length, thick):
    """Du repère réel (le long de z, de 0 à length) au repère du bâton du jeu (rayon 0,5, hauteur 1, centré)."""
    for v in obj.data.vertices:
        v.co = Vector((v.co.x / thick, v.co.y / thick, (v.co.z - length * 0.5) / length))


def spear(name, hardened, real=False):
    """Épieu : la hampe (écorce) un peu irrégulière, puis la pointe taillée en 6 facettes jusqu'au bout."""
    rng = random.Random(83)
    bm = bmesh.new()
    sides = 10
    radius = SPEAR_THICK * 0.5
    tip_from = SPEAR_LENGTH * (1.0 - TIP_SHARE)
    rings = []
    steps = 12
    for i in range(steps + 1):
        z = tip_from * i / steps
        wobble = Vector((0.004 * noise.noise(Vector((z * 3.0, 0.0, 0.0))), 0.004 * noise.noise(Vector((0.0, z * 3.0, 1.0))), z))
        r = radius * (1.0 - 0.12 * i / steps) * (1.0 + 0.04 * noise.noise(Vector((z * 7.0, 2.0, 0.0))))
        rings.append(ring(bm, wobble, r, sides))
    for i in range(steps):
        bridge(bm, rings[i], rings[i + 1], 0)
    cap(bm, rings[0], 2, True)
    # Pointe : 6 facettes planes (taillées), du rayon de la hampe à un point fin ; un anneau d'écorce coupée net.
    base = rings[-1]
    top = base[0].co.copy()
    center = Vector((sum((v.co.x for v in base), 0.0) / sides, sum((v.co.y for v in base), 0.0) / sides, tip_from))
    cut = ring(bm, center, radius * 0.86, 6, 0.3)
    # Anneau d'écorce → coupe (matière bois clair) : faces de la couronne.
    for k in range(sides):
        a = base[k]
        b = base[(k + 1) % sides]
        ca = cut[round(k * 6 / sides) % 6]
        cb = cut[round((k + 1) * 6 / sides) % 6]
        if ca == cb:
            f = bm.faces.new((a, b, ca))
        else:
            f = bm.faces.new((a, b, cb, ca))
        f.material_index = 1
    point = bm.verts.new(center + Vector((0.0015, -0.001, SPEAR_LENGTH * TIP_SHARE)))
    mid = ring(bm, center + Vector((0.0005, 0.0, SPEAR_LENGTH * TIP_SHARE * 0.55)), radius * 0.42, 6, 0.3 + 0.12)
    bridge(bm, cut, mid, 1)
    for k in range(6):
        f = bm.faces.new((mid[k], mid[(k + 1) % 6], point))
        f.material_index = 1
    # Deux petits nœuds sur la hampe.
    for z in (0.45, 0.95):
        knot(bm, Vector((radius * 0.85, 0.0, z)), Vector((0.004, 0.004, 0.007)), rng, 0)
    tip = material("Epieu_pointe_durcie", "4a3222", 0.75) if hardened else material("Epieu_pointe", "d9c296", 0.85)
    obj = new_object(name, bm, [material("Arme_ecorce", "7a5a3c", 0.95), tip, material("Arme_coupe", "cdb488", 0.9)])
    # Durci : la pointe noircie vers le bout (couleurs de sommets non : deux tons par la hauteur, matière unique suffit).
    if not real:
        to_stick_space(obj, SPEAR_LENGTH, SPEAR_THICK)
    return obj


def club(name, real=False):
    """Gourdin : poignée fine écorcée (bois clair), puis le bois qui s'épaissit en une tête ronde, bosselée, avec des
    nœuds ; le bout coupé."""
    rng = random.Random(84)
    bm = bmesh.new()
    sides = 12
    steps = 16
    rings = []
    mats = []
    for i in range(steps + 1):
        t = i / steps
        z = CLUB_LENGTH * t
        # Rayon : poignée 2,2 cm, puis renflement jusqu'à 4 cm (la tête), arrondi au bout.
        swell = 0.022 + 0.018 * (0.5 - 0.5 * math.cos(math.pi * min(max((t - 0.42) / 0.45, 0.0), 1.0)))
        if t > 0.93:
            swell *= 0.75 + 0.25 * math.cos((t - 0.93) / 0.07 * math.pi * 0.5)
        bump = 1.0 + (0.08 if t > 0.5 else 0.03) * noise.noise(Vector((t * 9.0, 1.0, 3.0)))
        rings.append([bm.verts.new(Vector((math.cos(k * math.tau / sides) * swell * bump * (1.0 + 0.07 * noise.noise(Vector((t * 6.0, k * 0.9, 0.0)))),
                                           math.sin(k * math.tau / sides) * swell * bump * (1.0 + 0.07 * noise.noise(Vector((k * 0.9, t * 6.0, 0.0)))),
                                           z))) for k in range(sides)])
        mats.append(1 if t < 0.36 else 0)
    for i in range(steps):
        bridge(bm, rings[i], rings[i + 1], mats[i])
    cap(bm, rings[0], 2, True)
    cap(bm, rings[-1], 2, False)
    # Nœuds sur la tête (des moignons de petites branches).
    for z, angle in ((0.42, 0.4), (0.5, 2.5), (0.47, 4.3), (0.55, 1.4)):
        r = 0.036
        knot(bm, Vector((math.cos(angle) * r, math.sin(angle) * r, z)), Vector((0.008, 0.008, 0.011)), rng, 0)
    obj = new_object(name, bm, [material("Arme_ecorce", "7a5a3c", 0.95), material("Gourdin_prise", "a2814f", 0.85), material("Arme_coupe", "cdb488", 0.9)])
    if not real:
        to_stick_space(obj, CLUB_LENGTH, CLUB_THICK)
    return obj


def export(obj, path):
    for other in bpy.context.scene.objects:
        other.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, use_active_scene=True, export_format="GLB",
                              export_apply=True, export_yup=True, export_materials="EXPORT")


def run():
    scene = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    bpy.context.window.scene = scene
    for obj in list(scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in [m for m in bpy.data.meshes if m.users == 0 and m.name.split(".")[0] in ("Epieu", "Epieu_durci", "Gourdin", "Epieu_reel", "Epieu_durci_reel", "Gourdin_reel")]:
        bpy.data.meshes.remove(mesh)
    os.makedirs(OUT, exist_ok=True)
    made = {"epieu.glb": spear("Epieu", False), "epieu_durci.glb": spear("Epieu_durci", True), "gourdin.glb": club("Gourdin")}
    real = {"epieu.glb": spear("Epieu_reel", False, True), "epieu_durci.glb": spear("Epieu_durci_reel", True, True), "gourdin.glb": club("Gourdin_reel", True)}
    for file, obj in made.items():
        export(obj, os.path.join(OUT, file))
        print("ARMES :", file, len(obj.data.polygons), "faces")
    for file, obj in real.items():
        export(obj, os.path.join(MODELS, file))
        print("ARMES (images des menus) :", file)
    x = 0.0
    for obj in list(made.values()) + list(real.values()):
        obj.location.x = x
        x += 0.4


run()
