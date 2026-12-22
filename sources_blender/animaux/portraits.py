# OrbMeka 0.0.9.3 (#324 suite, demande de l'utilisateur) : portraits des animaux, pour l'onglet Animaux du Créatif (et
# plus tard le carnet) : l'animal éclairé avec soin, de trois quarts, dans un cadre rond façon orbe (disque sombre qui
# s'éclaire vers le bas, anneau turquoise lumineux, reflet de verre en haut à gauche). Tout original.
# Modèle : le personnage détaillé du menu (assets/characters/<modèle>.glb, jamais modifié ici), dans sa pose de repos.
# Résultat : assets/ui/animaux/<espèce>.png (256 × 256, fond transparent hors du cadre).
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\portraits.py
# Variables : ORBMEKA_GAME=<dossier du jeu> (sinon trouvé d'après la place du script), ORBMEKA_PORTRAITS=ecureuil (seulement
# ces espèces). Fait pour Blender 5.2.
import bpy, math, os
import numpy as np
from mathutils import Vector


def _dossier_du_jeu():
    if os.environ.get("ORBMEKA_GAME"):
        return os.environ["ORBMEKA_GAME"]
    here = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else os.getcwd()
    return os.path.dirname(os.path.dirname(here))


GAME = _dossier_du_jeu()
OUT = os.path.join(GAME, "assets", "ui", "animaux")
SIZE = 256
RENDER = SIZE * 3

# Par espèce : modèle, angle de vue (degrés : autour, au-dessus), part du disque occupée par l'animal.
ANIMAUX = {
    # « cacher » : pièces du personnage qui ne vont pas dans le portrait (la grande sphère de 2 m autour de lui).
    "ecureuil": {"modele": os.path.join(GAME, "assets", "characters", "squirrel.glb"), "azimut": 32.0, "hauteur": 10.0, "remplir": 0.74, "cacher": ["Icosphere"]},
    # 0.0.9.5 : le renard du monde (neutre, un peu moins mignon que le personnage), assis comme dans sa pose « repos » ;
    # ses couleurs sont dans les sommets du modèle. La sphère est faite ici (dessinée par le code dans le jeu).
    "renard": {"modele": os.path.join(GAME, "assets", "animals", "renard.glb"), "azimut": 38.0, "hauteur": 10.0, "remplir": 0.74, "animation": "repos", "couleurs_des_sommets": True, "cacher": ["Icosphere"]},
    "sphere": {"construire": "sphere", "azimut": 30.0, "hauteur": 18.0, "remplir": 0.62},
    # 0.0.9.6 (#326) : les premiers hostiles, leurs modèles du monde (couleurs dans les sommets). Le rat démon debout
    # (pose « repos »), vu un peu plus de face (sa longue queue part derrière lui) ; le piranha presque de profil.
    "rat_demon": {"modele": os.path.join(GAME, "assets", "animals", "rat_demon.glb"), "azimut": 30.0, "hauteur": 14.0, "remplir": 1.22, "animation": "repos", "couleurs_des_sommets": True, "cacher": ["Icosphere"]},
    "piranha": {"modele": os.path.join(GAME, "assets", "animals", "piranha.glb"), "azimut": 62.0, "hauteur": 10.0, "remplir": 0.84, "couleurs_des_sommets": True},
    # 0.0.9.8 (#60) : Nekoshi du monde (couleurs dans les sommets), assis aux aguets ; 0.0.9.35 (#388) : le nouveau, avec sa
    # couronne, qu'il porte toujours (pas ses poils : trop fins à cette taille).
    "brioche": {"modele": os.path.join(GAME, "assets", "animals", "brioche.glb"), "azimut": 28.0, "hauteur": 9.0, "remplir": 0.84, "animation": "assis", "couleurs_des_sommets": True, "cacher": ["Icosphere", "Baton", "Poils"]},
    # 0.0.9.11 (#189) : le pic (couleurs dans les sommets), tel qu'il se tient sur un tronc, vu un peu de face.
    "pic": {"modele": os.path.join(GAME, "assets", "animals", "pic.glb"), "azimut": 34.0, "hauteur": 8.0, "remplir": 0.8, "couleurs_des_sommets": True},
}

# Cadre (en part du rayon de l'image) et couleurs d'écran (0 à 1).
DISQUE = 0.9
ANNEAU = 0.075
FOND_HAUT = (0.07, 0.06, 0.13)
FOND_BAS = (0.13, 0.33, 0.36)
LUEUR = (0.36, 0.85, 0.8)
ANNEAU_COULEUR = (0.3, 0.86, 0.8)
ANNEAU_BORD = (0.05, 0.16, 0.18)
# 0.0.9.27 (choix de l'utilisateur, 21.12) : les « œufs » des animaux célestes sont un peu dorés : anneau doré, lueur
# dorée derrière l'animal (même fond, même reflet). Les espèces célestes de animal_species.gd.
CELESTES = {"ecureuil", "pic", "brioche"}
ANNEAU_DORE = (0.96, 0.76, 0.3)
ANNEAU_DORE_BORD = (0.24, 0.15, 0.04)
LUEUR_DOREE = (0.98, 0.8, 0.42)

# Lumières : [nom, force, flou (degrés), couleur, sens où va la lumière (repère de la caméra : x droite, y haut, z vers
# l'arrière)].
LUMIERES = [
    ("Principale", 4.2, 8.0, (1.0, 0.95, 0.86), (0.55, -0.6, -0.6)),
    ("Appoint", 1.2, 25.0, (0.8, 0.88, 1.0), (-0.9, -0.15, -0.4)),
    ("ContreJour", 3.4, 5.0, (0.75, 1.0, 0.96), (-0.35, -0.45, 0.82)),
]


def vider():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def studio(scene):
    render = scene.render
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            render.engine = engine
            break
        except TypeError:
            continue
    render.resolution_x = RENDER
    render.resolution_y = RENDER
    render.resolution_percentage = 100
    render.film_transparent = True
    render.image_settings.file_format = "PNG"
    render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    eevee = scene.eevee
    for name, value in [("taa_render_samples", 64), ("use_shadows", True), ("use_gtao", True), ("gtao_distance", 0.08),
                        ("use_raytracing", True), ("shadow_ray_count", 3), ("shadow_step_count", 12)]:
        if hasattr(eevee, name):
            try:
                setattr(eevee, name, value)
            except (TypeError, AttributeError):
                pass
    world = bpy.data.worlds.new("Portrait")
    world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    background.inputs[0].default_value = (0.18, 0.2, 0.24, 1.0)
    background.inputs[1].default_value = 0.6
    scene.world = world


def importer(chemin):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=chemin)
    objets = [o for o in bpy.data.objects if o not in before]
    # Pose de repos : aucune animation jouée.
    for o in objets:
        if o.animation_data is not None:
            o.animation_data.action = None
        if o.type == "ARMATURE":
            for bone in o.pose.bones:
                bone.location = (0, 0, 0)
                bone.rotation_quaternion = (1, 0, 0, 0)
                bone.rotation_euler = (0, 0, 0)
                bone.scale = (1, 1, 1)
    bpy.context.view_layer.update()
    return objets


def boite(objets):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    low = Vector((1e9, 1e9, 1e9))
    high = Vector((-1e9, -1e9, -1e9))
    for o in objets:
        if o.type != "MESH":
            continue
        evaluated = o.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        for v in mesh.vertices:
            p = evaluated.matrix_world @ v.co
            low = Vector(map(min, low, p))
            high = Vector(map(max, high, p))
        evaluated.to_mesh_clear()
    return low, high


def camera_et_lumieres(scene, low, high, spec):
    centre = (low + high) / 2.0
    rayon = (high - low).length / 2.0
    az = math.radians(spec["azimut"])
    el = math.radians(spec["hauteur"])
    # Le visage regarde -Y : la caméra devant, un peu à la droite de l'animal et un peu au-dessus.
    sens = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    data = bpy.data.cameras.new("Portrait")
    data.type = "ORTHO"
    data.ortho_scale = rayon * 2.0 / spec["remplir"] * DISQUE
    camera = bpy.data.objects.new("Portrait", data)
    scene.collection.objects.link(camera)
    camera.location = centre + sens * rayon * 6.0
    camera.rotation_euler = (-sens).to_track_quat("-Z", "Y").to_euler()
    data.clip_end = rayon * 20.0
    scene.camera = camera
    bpy.context.view_layer.update()
    repere = camera.matrix_world.to_3x3()
    for nom, force, flou, couleur, direction in LUMIERES:
        light = bpy.data.lights.new(nom, "SUN")
        light.energy = force
        light.angle = math.radians(flou)
        light.color = couleur
        objet = bpy.data.objects.new(nom, light)
        scene.collection.objects.link(objet)
        va = (repere @ Vector(direction)).normalized()
        objet.rotation_euler = va.to_track_quat("-Z", "Y").to_euler()


def cadre(animal, celeste=False):
    """animal : image RGBA (couleurs d'écran, 0 à 1), RENDER × RENDER, rangées du bas vers le haut (Blender)."""
    anneau_couleur, anneau_bord, lueur_couleur = (ANNEAU_DORE, ANNEAU_DORE_BORD, LUEUR_DOREE) if celeste else (ANNEAU_COULEUR, ANNEAU_BORD, LUEUR)
    n = RENDER
    ys, xs = np.mgrid[0:n, 0:n].astype(np.float32)
    # Repère : centre 0, rayon de l'image 1, y vers le haut (rangées de Blender : du bas vers le haut).
    u = (xs + 0.5) / n * 2.0 - 1.0
    v = (ys + 0.5) / n * 2.0 - 1.0
    r = np.sqrt(u * u + v * v)
    px = 2.0 / n
    out = np.zeros((n, n, 4), np.float32)
    # Disque : sombre en haut, turquoise vers le bas, lueur douce derrière l'animal.
    t = np.clip((1.0 - v) / 2.0, 0.0, 1.0)[..., None]
    fond = np.array(FOND_HAUT) * (1.0 - t) + np.array(FOND_BAS) * t
    lueur = np.exp(-((u / 0.55) ** 2 + ((v + 0.25) / 0.45) ** 2))[..., None]
    fond = fond + np.array(lueur_couleur) * lueur * (0.36 if celeste else 0.28)
    # Bord intérieur un peu assombri (profondeur de l'orbe).
    fond = fond * (1.0 - 0.35 * np.clip((r - DISQUE * 0.7) / (DISQUE * 0.3), 0.0, 1.0) ** 2)[..., None]
    interieur = np.clip((DISQUE - r) / px + 0.5, 0.0, 1.0)
    out[..., :3] = fond
    out[..., 3] = interieur
    # L'animal, avec une petite ombre sous lui (décalée vers le bas à droite, floue).
    alpha = animal[..., 3]
    ombre = alpha.copy()
    for _ in range(3):
        ombre = (ombre + np.roll(ombre, 4, 0) + np.roll(ombre, -4, 0) + np.roll(ombre, 4, 1) + np.roll(ombre, -4, 1)) / 5.0
    ombre = np.roll(np.roll(ombre, -int(n * 0.012), 0), int(n * 0.012), 1) * 0.45 * interieur
    out[..., :3] *= (1.0 - ombre)[..., None]
    a = alpha[..., None]
    out[..., :3] = animal[..., :3] * a + out[..., :3] * (1.0 - a)
    out[..., 3] = np.maximum(out[..., 3], alpha)
    # Anneau turquoise : bord sombre fin, puis la couleur, plus claire en haut à gauche (la lumière vient de là).
    milieu = DISQUE + ANNEAU * 0.5
    dans_anneau = np.clip((ANNEAU * 0.5 - np.abs(r - milieu)) / px + 0.5, 0.0, 1.0)
    angle = np.arctan2(v, u)
    clair = 0.75 + 0.35 * np.cos(angle - math.radians(135.0))
    profil = 1.0 - np.abs(r - milieu) / (ANNEAU * 0.5)
    couleur = np.array(anneau_couleur)[None, None, :] * (clair * (0.55 + 0.45 * np.clip(profil, 0.0, 1.0)))[..., None]
    bord = np.clip(1.0 - np.abs(np.abs(r - milieu) - ANNEAU * 0.5) / (px * 2.5), 0.0, 1.0)
    couleur = couleur * (1.0 - bord[..., None]) + np.array(anneau_bord) * bord[..., None]
    da = dans_anneau[..., None]
    out[..., :3] = couleur * da + out[..., :3] * (1.0 - da)
    out[..., 3] = np.maximum(out[..., 3], dans_anneau)
    # Reflet de verre : un croissant clair en haut à gauche, sur le disque.
    reflet = np.exp(-(((u + 0.38) / 0.36) ** 2 + ((v - 0.52) / 0.16) ** 2)) * interieur
    rotation = np.clip(1.0 - np.abs(r - DISQUE * 0.82) / (DISQUE * 0.12), 0.0, 1.0)
    reflet = reflet * rotation * 0.22
    out[..., :3] = out[..., :3] + (1.0 - out[..., :3]) * reflet[..., None]
    # Halo turquoise très léger juste à l'extérieur de l'anneau.
    halo = np.clip(1.0 - (r - (DISQUE + ANNEAU)) / 0.04, 0.0, 1.0) * (r > DISQUE + ANNEAU) * 0.35
    vide = out[..., 3] < 0.999
    out[..., :3] = np.where(vide[..., None] & (halo[..., None] > out[..., 3:4]), np.array(anneau_couleur), out[..., :3])
    out[..., 3] = np.maximum(out[..., 3], halo)
    return out


def reduire(image, taille):
    n = image.shape[0]
    f = n // taille
    # Couleurs prémultipliées pour réduire sans liseré.
    pre = image.copy()
    pre[..., :3] *= pre[..., 3:4]
    petit = pre.reshape(taille, f, taille, f, 4).mean(axis=(1, 3))
    a = petit[..., 3:4]
    petit[..., :3] = np.where(a > 0.0001, petit[..., :3] / np.maximum(a, 0.0001), 0.0)
    return petit


def enregistrer(image, chemin):
    taille = image.shape[0]
    img = bpy.data.images.new("portrait", taille, taille, alpha=True)
    img.colorspace_settings.name = "sRGB"
    # Les pixels d'une image « sRGB » de Blender sont lus tels quels (couleurs d'écran) à l'enregistrement.
    img.pixels.foreach_set(np.clip(image, 0.0, 1.0).astype(np.float32).ravel())
    img.filepath_raw = chemin
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def couleurs_des_sommets(objets):
    """Modèles du monde : leurs couleurs sont dans les sommets (COLOR_0) ; la matière lit cette couleur."""
    for o in objets:
        if o.type != "MESH" or not o.data.color_attributes:
            continue
        name = o.data.color_attributes[0].name
        for slot in o.material_slots:
            mat = slot.material
            if mat is None:
                continue
            mat.use_nodes = True
            nodes = mat.node_tree.nodes
            bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf is None:
                continue
            attr = nodes.new("ShaderNodeVertexColor")
            attr.layer_name = name
            mat.node_tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
            bsdf.inputs["Roughness"].default_value = 0.6


def jouer(objets, nom, instant=0.0):
    """Pose l'animal comme à `instant` (en secondes) de son animation `nom`."""
    action = next((a for a in bpy.data.actions if a.name == nom or a.name.startswith(nom)), None)
    if action is None:
        raise RuntimeError("animation « %s » introuvable : %s" % (nom, [a.name for a in bpy.data.actions]))
    for o in objets:
        if o.type == "ARMATURE":
            if o.animation_data is None:
                o.animation_data_create()
            o.animation_data.action = action
            if hasattr(o.animation_data, "action_slot") and len(action.slots):
                o.animation_data.action_slot = action.slots[0]
    scene = bpy.context.scene
    scene.frame_set(int(round(instant * scene.render.fps)))
    bpy.context.view_layer.update()


def sphere(scene):
    """La sphère des prairies (#59) comme le jeu la dessine : une boule claire qui luit doucement, teinte lavande (une des
    teintes que la graine peut donner), et son anneau doré."""
    def matiere(nom, couleur, lueur):
        mat = bpy.data.materials.new(nom)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = couleur + (1.0,)
        bsdf.inputs["Roughness"].default_value = 0.14
        bsdf.inputs["Metallic"].default_value = 0.15
        bsdf.inputs["Emission Color"].default_value = couleur + (1.0,)
        bsdf.inputs["Emission Strength"].default_value = lueur
        return mat
    bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=18, radius=0.25, location=(0.0, 0.0, 0.25))
    ball = bpy.context.object
    bpy.ops.object.shade_smooth()
    ball.data.materials.append(matiere("Boule", (0.72, 0.62, 1.0), 0.35))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.26, minor_radius=0.015, major_segments=48, minor_segments=8,
                                     location=(0.0, 0.0, 0.25), rotation=(math.radians(14.0), math.radians(-8.0), 0.0))
    ring = bpy.context.object
    bpy.ops.object.shade_smooth()
    ring.data.materials.append(matiere("Anneau", (0.96, 0.78, 0.36), 0.25))
    return [ball, ring]


def portrait(espece, spec):
    vider()
    scene = bpy.context.scene
    studio(scene)
    if spec.get("construire") == "sphere":
        objets = sphere(scene)
    else:
        objets = importer(spec["modele"])
        if spec.get("couleurs_des_sommets"):
            couleurs_des_sommets(objets)
        if spec.get("animation"):
            jouer(objets, spec["animation"])
        # 0.0.9.27 (#389) : le gland de l'écureuil : fruit vert (plus turquoise), la cupule reste brune.
        for o in objets:
            for slot in getattr(o, "material_slots", []):
                m = slot.material
                if m and m.name.split(".")[0] == "Ec_Gland" and m.use_nodes:
                    for node in m.node_tree.nodes:
                        if node.type == "BSDF_PRINCIPLED":
                            node.inputs["Base Color"].default_value = (0.17, 0.32, 0.05, 1.0)
                            if "Emission Strength" in node.inputs:
                                node.inputs["Emission Strength"].default_value = 0.0
    for o in list(objets):
        if o.name in spec.get("cacher", []):
            objets.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
    low, high = boite(objets)
    camera_et_lumieres(scene, low, high, spec)
    temp = os.path.join(os.environ.get("TEMP", GAME), "orbmeka_portrait_%s.png" % espece)
    scene.render.filepath = temp
    bpy.ops.render.render(write_still=True)
    rendu = bpy.data.images.load(temp)
    pixels = np.array(rendu.pixels[:], np.float32).reshape(RENDER, RENDER, 4)
    bpy.data.images.remove(rendu)
    os.remove(temp)
    # Image 8 bits relue telle quelle : déjà en couleurs d'écran (comme le PNG enregistré ensuite).
    image = reduire(cadre(pixels, espece in CELESTES), SIZE)
    os.makedirs(OUT, exist_ok=True)
    chemin = os.path.join(OUT, espece + ".png")
    enregistrer(image, chemin)
    print("PORTRAIT: %s (%d × %d)" % (chemin, SIZE, SIZE))


choisies = [e for e in os.environ.get("ORBMEKA_PORTRAITS", "").split(",") if e]
for espece, spec in ANIMAUX.items():
    if not choisies or espece in choisies:
        portrait(espece, spec)
