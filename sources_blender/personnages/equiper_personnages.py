# OrbMeka 0.0.8.54 (lot C1, #224, #225, #230 : demandes de l'utilisateur) : un squelette pour les personnages humains
# (assets/characters/boy9, girl9, boy14, girl14), pour animer leurs bras (et plus tard leurs jambes) dans le jeu et leur
# mettre un objet en main. Le script lit chaque modèle .glb du jeu (fait dans personnages.blend, rangé hors du dépôt).
# Chaque personnage est fait de pièces séparées (tête, cheveux, haut, manches, avant-bras, mains, jambes, chaussures) :
# chaque pièce suit son os, les articulations sont aux jonctions des pièces (bas de la manche : coude ; haut de la main :
# poignet ; haut d'une jambe : hanche ; haut de la chaussure : cheville), les pièces longues (jambes, tronc) plient en
# douceur (passage d'un os à l'autre sur quelques centimètres). Puis le .glb est réexporté avec son squelette (mêmes
# matières, même place, même taille ; relancer le script sur un modèle déjà équipé refait la même chose).
# Os (noms lus par le jeu, character_rig.gd) : Bassin, Dos, Poitrine, Cou, Tete ; Epaule.G/D, Bras.G/D, AvantBras.G/D,
# Main.G/D ; Cuisse.G/D, Jambe.G/D, Pied.G/D (G : gauche du personnage, à +X dans Blender comme dans le jeu).
# Lancer dans Blender : exec(open(r"<dossier du jeu>/sources_blender/personnages/equiper_personnages.py").read())
# Variables : ORBMEKA_PERSOS=boy14 (seulement ceux-là), ORBMEKA_SANS_EXPORT=1 (ne rien écrire). Scène : OrbMeka_Perso.
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

GAME = os.environ.get("ORBMEKA_GAME", r"C:\Users\Dev\Desktop\Godot\orb-meka")
FOLDER = os.path.join(GAME, "assets", "characters")
SCENE = "OrbMeka_Perso"
# 0.0.8.87 : l'Homme et la Femme aussi (faits par adultes.py, à lancer avant).
HUMANS = ["boy9", "girl9", "boy14", "girl14", "man", "woman"]


def import_character(name):
    scene = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    bpy.context.window.scene = scene
    for obj in list(scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(FOLDER, name + ".glb"))
    made = [o for o in bpy.data.objects if o not in before]
    # La pièce principale (certains fichiers ont une petite forme en plus, cachée) : celle qui a le plus de sommets.
    mesh = max((o for o in made if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    # Le modèle tel quel (sommets dans le repère du monde de Blender : z vers le haut, le visage vers -y), sans squelette.
    world = mesh.matrix_world.copy()
    mesh.parent = None
    mesh.data.transform(world)
    mesh.matrix_world = Matrix.Identity(4)
    for obj in made:
        if obj != mesh:
            bpy.data.objects.remove(obj, do_unlink=True)
    mesh.name = name
    for group in list(mesh.vertex_groups):
        mesh.vertex_groups.remove(group)
    for modifier in list(mesh.modifiers):
        mesh.modifiers.remove(modifier)
    return mesh


def islands(mesh, name):
    """Pièces du modèle (sommets reliés) : sommets, boîte, centre, matières (sans le préfixe du personnage)."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.verts.ensure_lookup_table()
    mats = mesh.data.materials
    seen = set()
    parts = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        comp = []
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.link_edges:
                o = e.other_vert(cur)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        kinds = set()
        for c in comp:
            for f in c.link_faces:
                kinds.add(mats[f.material_index].name.split(".")[0].replace(name + "_", ""))
        cos = [c.co.copy() for c in comp]
        low = Vector((min(p.x for p in cos), min(p.y for p in cos), min(p.z for p in cos)))
        high = Vector((max(p.x for p in cos), max(p.y for p in cos), max(p.z for p in cos)))
        parts.append({"verts": [c.index for c in comp], "low": low, "high": high, "center": (low + high) * 0.5, "kinds": kinds})
    bm.free()
    return parts


def classify(parts):
    """Rôle de chaque pièce : tete, tronc, bassin, manche, avantbras, main, jambe, pied ; son côté (1 gauche, -1 droit)."""
    shoes = [p for p in parts if "Chaussures" in p["kinds"] or "Semelle" in p["kinds"]]
    cx = (min(p["low"].x for p in shoes) + max(p["high"].x for p in shoes)) * 0.5
    top = max(p["high"].z for p in parts)
    head = max((p for p in parts if p["kinds"] == {"Skin"}), key=lambda p: p["high"].z)
    neck = head["low"].z
    for p in parts:
        off = p["center"].x - cx
        width = p["high"].x - p["low"].x
        p["side"] = 1 if off >= 0.0 else -1
        k = p["kinds"]
        if "Chaussures" in k or "Semelle" in k:
            p["role"] = "pied"
        elif "Jupe" in k:
            # 0.0.8.99 (#309) : la jupe d'une robe (adultes.py add_dress).
            p["role"] = "jupe"
        elif p["low"].z >= neck - 0.02 or "Cheveux" in k or any(n.startswith("O_") for n in k):
            p["role"] = "tete"
        elif "Orbe" in k:
            p["role"] = "tronc"
        elif "Haut" in k and abs(off) > 0.09 and width < 0.2:
            p["role"] = "manche"
        elif "Haut" in k:
            p["role"] = "tronc"
        elif "Bas" in k and abs(off) > 0.05 and width < 0.2:
            p["role"] = "jambe"
        elif "Bas" in k:
            p["role"] = "bassin"
        elif k == {"Skin"} and p["low"].z < top * 0.15:
            # Jambes nues (short, robe) : la peau qui descend jusqu'aux chaussures.
            p["role"] = "jambe"
        elif k == {"Skin"} and abs(off) > 0.1:
            p["role"] = "brasnu"
        else:
            p["role"] = "tronc"
    # Bras nus : la pièce du bas (la main) et celle au-dessus (l'avant-bras), de chaque côté.
    for side in (1, -1):
        bare = sorted((p for p in parts if p["role"] == "brasnu" and p["side"] == side), key=lambda p: p["low"].z)
        for index, p in enumerate(bare):
            p["role"] = "main" if index == 0 else "avantbras"
    return cx, top, neck


def landmarks(parts, cx, top, neck):
    def side_parts(role, side):
        return [p for p in parts if p["role"] == role and p["side"] == side]
    marks = {"cx": cx, "top": top, "neck": neck, "arms": {}, "legs": {}}
    trunk = [p for p in parts if p["role"] == "tronc"]
    marks["shoulder_z"] = max(p["high"].z for p in trunk)
    for side in (1, -1):
        sleeves = side_parts("manche", side)
        fore = side_parts("avantbras", side)
        hands = side_parts("main", side)
        hand = hands[0] if hands else None
        shoulder_top = max(p["high"].z for p in sleeves) if sleeves else marks["shoulder_z"]
        upper_low = min(p["low"].z for p in sleeves) if sleeves else (shoulder_top + (hand["high"].z if hand else 0.0)) * 0.5
        x_sleeve = sum(p["center"].x for p in sleeves) / len(sleeves) if sleeves else cx + side * 0.2
        x_fore = sum(p["center"].x for p in fore) / len(fore) if fore else x_sleeve
        x_hand = hand["center"].x if hand else x_fore
        y_hand = hand["center"].y if hand else 0.0
        wrist_z = hand["high"].z - 0.008 if hand else upper_low - 0.15
        marks["arms"][side] = {
            "shoulder": Vector((x_sleeve, 0.0, shoulder_top - 0.045)),
            "elbow": Vector((x_fore, 0.0, upper_low + 0.025)),
            "wrist": Vector((x_hand, y_hand, wrist_z)),
            "tip": Vector((x_hand, y_hand, hand["low"].z if hand else wrist_z - 0.08)),
        }
        legs = side_parts("jambe", side)
        feet = side_parts("pied", side)
        hip_top = max(p["high"].z for p in legs) if legs else 0.45
        x_leg = sum((p["low"].x + p["high"].x) * 0.5 for p in legs) / len(legs) if legs else cx + side * 0.075
        ankle_z = max(p["high"].z for p in feet) + 0.03 if feet else 0.06
        toe_y = min(p["low"].y for p in feet) if feet else -0.1
        foot_low = min(p["low"].z for p in feet) if feet else 0.0
        marks["legs"][side] = {
            "hip": Vector((x_leg, 0.0, hip_top - 0.04)),
            "ankle": Vector((x_leg, 0.0, ankle_z)),
            "toe": Vector((x_leg, toe_y + 0.02, foot_low + 0.02)),
        }
    marks["hips"] = (marks["legs"][1]["hip"].z + marks["legs"][-1]["hip"].z) * 0.5 + 0.03
    return marks


def make_armature(name, marks):
    arm_data = bpy.data.armatures.new(name + "_os")
    rig = bpy.data.objects.new(name + "_squelette", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bones = {}

    def bone(bname, head, tail, parent=None, connect=False):
        b = arm_data.edit_bones.new(bname)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = 0.0
        if parent:
            b.parent = bones[parent]
            b.use_connect = connect
        bones[bname] = b

    cx = marks["cx"]
    hips = marks["hips"]
    chest = marks["shoulder_z"]
    bone("Bassin", (cx, 0, hips), (cx, 0, hips + (chest - hips) * 0.25))
    bone("Dos", (cx, 0, hips + (chest - hips) * 0.25), (cx, 0, hips + (chest - hips) * 0.6), "Bassin", True)
    bone("Poitrine", (cx, 0, hips + (chest - hips) * 0.6), (cx, 0, marks["neck"]), "Dos", True)
    bone("Cou", (cx, 0, marks["neck"]), (cx, 0, marks["neck"] + 0.05), "Poitrine", True)
    bone("Tete", (cx, 0, marks["neck"] + 0.05), (cx, 0, marks["top"]), "Cou", True)
    for side, tag in ((1, "G"), (-1, "D")):
        a = marks["arms"][side]
        bone("Epaule." + tag, (cx + side * 0.04, 0, a["shoulder"].z), a["shoulder"], "Poitrine")
        bone("Bras." + tag, a["shoulder"], a["elbow"], "Epaule." + tag, True)
        bone("AvantBras." + tag, a["elbow"], a["wrist"], "Bras." + tag, True)
        bone("Main." + tag, a["wrist"], a["tip"], "AvantBras." + tag, True)
        l = marks["legs"][side]
        knee = (l["hip"] + l["ankle"]) * 0.5 + Vector((0.0, -0.01, 0.0))
        bone("Cuisse." + tag, l["hip"], knee, "Bassin")
        bone("Jambe." + tag, knee, l["ankle"], "Cuisse." + tag, True)
        bone("Pied." + tag, l["ankle"], l["toe"], "Jambe." + tag, True)
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def weights(mesh, rig, parts, marks):
    groups = {b.name: mesh.vertex_groups.new(name=b.name) for b in rig.data.bones}
    verts = mesh.data.vertices
    hips = marks["hips"]
    chest = marks["shoulder_z"]

    def blend(index, z, low_bone, high_bone, middle, half):
        """Entre deux os selon la hauteur : tout à low_bone sous middle - half, tout à high_bone au-dessus de middle + half."""
        t = max(0.0, min(1.0, (z - (middle - half)) / (2.0 * half)))
        if t < 1.0:
            groups[low_bone].add([index], 1.0 - t, "REPLACE")
        if t > 0.0:
            groups[high_bone].add([index], t, "REPLACE")

    for p in parts:
        tag = "G" if p["side"] == 1 else "D"
        role = p["role"]
        for index in p["verts"]:
            z = verts[index].co.z
            if role == "tete":
                groups["Tete"].add([index], 1.0, "REPLACE")
            elif role == "pied":
                groups["Pied." + tag].add([index], 1.0, "REPLACE")
            elif role == "main":
                groups["Main." + tag].add([index], 1.0, "REPLACE")
            elif role == "avantbras":
                groups["AvantBras." + tag].add([index], 1.0, "REPLACE")
            elif role == "manche":
                blend(index, z, "Bras." + tag, "Epaule." + tag, marks["arms"][p["side"]]["shoulder"].z + 0.01, 0.025)
            elif role == "jambe":
                l = marks["legs"][p["side"]]
                knee = (l["hip"].z + l["ankle"].z) * 0.5
                if z > l["hip"].z + 0.02:
                    blend(index, z, "Cuisse." + tag, "Bassin", l["hip"].z + 0.04, 0.02)
                else:
                    blend(index, z, "Jambe." + tag, "Cuisse." + tag, knee, 0.035)
            elif role == "bassin":
                groups["Bassin"].add([index], 1.0, "REPLACE")
            elif role == "jupe":
                # 0.0.8.99 (#309) : la jupe suit le bassin en haut ; vers l'ourlet, en partie les cuisses (chacune de son
                # côté, les deux devant et derrière) : elle accompagne les jambes au lieu d'être traversée.
                co = verts[index].co
                drop = min(max((p["high"].z - z) / max(p["high"].z - p["low"].z, 0.01), 0.0), 1.0)
                follow = 0.75 * drop ** 1.2
                left = min(max(0.5 + (co.x - marks["cx"]) / 0.16, 0.0), 1.0)
                groups["Bassin"].add([index], 1.0 - follow, "REPLACE")
                if follow * left > 0.0:
                    groups["Cuisse.G"].add([index], follow * left, "REPLACE")
                if follow * (1.0 - left) > 0.0:
                    groups["Cuisse.D"].add([index], follow * (1.0 - left), "REPLACE")
            else:
                # Tronc : bassin, dos, poitrine selon la hauteur.
                if z < hips + (chest - hips) * 0.25:
                    blend(index, z, "Bassin", "Dos", hips + (chest - hips) * 0.25, 0.03)
                else:
                    blend(index, z, "Dos", "Poitrine", hips + (chest - hips) * 0.6, 0.04)


def rig_character(name):
    mesh = import_character(name)
    parts = islands(mesh, name)
    cx, top, neck = classify(parts)
    marks = landmarks(parts, cx, top, neck)
    rig = make_armature(name, marks)
    weights(mesh, rig, parts, marks)
    mesh.parent = rig
    modifier = mesh.modifiers.new("Squelette", "ARMATURE")
    modifier.object = rig
    roles = {}
    for p in parts:
        roles[p["role"]] = roles.get(p["role"], 0) + 1
    print("PERSO", name, "pièces", roles, "épaules", round(marks["shoulder_z"], 3), "bassin", round(marks["hips"], 3), "cou", round(neck, 3))
    return mesh, rig


def export(name, mesh, rig):
    for obj in bpy.context.scene.objects:
        obj.select_set(False)
    mesh.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=os.path.join(FOLDER, name + ".glb"), use_selection=True, use_active_scene=True,
                              export_format="GLB", export_apply=False, export_yup=True, export_materials="EXPORT",
                              export_skins=True, export_animations=False)


# --- 0.0.8.56 (lot C2, demande de l'utilisateur : les pattes des animaux) : squelette des animaux ---
# Chaque animal est fait de pièces (tête, corps, pattes, queue en plusieurs morceaux, oreilles, yeux…), différentes d'un
# animal à l'autre : la tête (la grande pièce la plus haute) et ce qui est dessus ; le corps (la plus grande pièce qui
# reste) et ce qui est dedans ; les pattes (pièces qui touchent le sol : avant ou arrière, gauche ou droite) ; les bras
# (pièces sur les côtés du corps, au-dessus du sol : animaux assis comme des peluches) ; la queue (pièces derrière le
# corps). Os : Corps, Tete, Queue (si elle existe) ; pattes et bras suivent le corps (des peluches assises ou debout,
# aux pattes minuscules : en marchant, le jeu les fait se dandiner, sautiller, hocher la tête, remuer la queue). Le visage
# regarde -y.
ANIMALS = ["fox", "rabbit", "squirrel", "turtle", "cat"]
# 0.0.8.56 : animaux d'une seule pièce pour le jeu. 0.0.8.60 (lot X3) : plus aucun (la tortue a sa tête : elle pivote à la
# base du cou, dans la carapace) ; la queue a ses os (en chaîne, ses tranches ne se séparent plus).
WHOLE_ANIMALS = []


# --- 0.0.8.60 (lot X3, demande de l'utilisateur : les pattes et la queue des animaux) ---
# Le classement automatique (classify_animal) trouve bien la tête et le corps, mais se trompe sur le reste (la queue du
# renard prise pour des bras, la boule de queue du lapin pour une patte, la tortue toute en queue…) : pour chaque animal,
# ses pièces sont rangées ici par règles sur leur centre (repère de Blender : X vers sa gauche, -Y devant, Z vers le haut)
# et leur forme. Rôles : « queue » (ses tranches), « patte » (la cuisse et le pied d'un côté, un seul os : peluches
# assises), « patte_avant » et « patte_arriere » (le chat assis, la tortue), « bras » (les mains devant le ventre),
# « cou » (la tortue : il suit la tête). La première règle qui convient l'emporte ; sinon, le rôle de classify_animal.
def _size(p):
    return max(p["high"] - p["low"])


def _iso(p, ratio=1.18):
    """Pièce à peu près ronde (une tranche de queue), pas allongée (une cuisse, un pied)."""
    s = p["high"] - p["low"]
    return max(s) / max(min(s), 1e-4) < ratio


ANIMAL_LAYOUT = {
    "fox": {"centre": -0.12, "regles": [
        ("queue", lambda p, c, k: c.x > -0.03 and c.z < 0.15 and _iso(p) and _size(p) > 0.1),
        ("patte", lambda p, c, k: c.z < 0.02 and c.y < -0.1 and not _iso(p)),
        ("bras", lambda p, c, k: _size(p) < 0.08 and 0.1 < c.z < 0.2 and c.y < -0.25)]},
    "rabbit": {"centre": 0.0, "regles": [
        ("queue", lambda p, c, k: c.y > -0.08 and c.z < 0.12),
        ("patte", lambda p, c, k: c.z < 0.0 and c.y < -0.1),
        ("bras", lambda p, c, k: _size(p) < 0.08 and 0.05 < c.z < 0.2 and c.y < -0.3)]},
    "squirrel": {"centre": 0.0, "regles": [
        ("queue", lambda p, c, k: c.y > -0.12 and _iso(p) and _size(p) > 0.15),
        ("patte", lambda p, c, k: c.z < 0.05 and c.y < -0.1 and not _iso(p)),
        ("bras", lambda p, c, k: _size(p) < 0.08 and 0.1 < c.z < 0.25 and c.y < -0.3)]},
    "cat": {"centre": 0.0, "regles": [
        ("queue", lambda p, c, k: c.y > 0.1),
        ("patte_arriere", lambda p, c, k: c.z < -0.05 and abs(c.x) > 0.13 and c.y < 0.05),
        ("patte_avant", lambda p, c, k: c.z < -0.05 and 0.05 < abs(c.x) <= 0.13 and c.y < 0.05),
        ("bras", lambda p, c, k: k == {"C_Fourrure"} and 0.05 < c.z < 0.15 and abs(c.x) > 0.05 and c.y < -0.08 and _size(p) <= 0.11)]},
    # La tortue : son corps est la carapace (classify_animal prenait le cou, la grande pièce sous la tête).
    "turtle": {"centre": 0.17, "corps": lambda p, c, k: "To_Carapace" in k, "regles": [
        ("queue", lambda p, c, k: c.y > 0.38 and c.z < 0.1),
        ("cou", lambda p, c, k: k == {"To_Peau"} and -0.2 < c.y < 0.05 and c.z < 0.15 and _size(p) > 0.2),
        ("patte_avant", lambda p, c, k: k == {"To_Peau"} and c.z < 0.05 and c.y < 0.15 and _size(p) < 0.2),
        ("patte_arriere", lambda p, c, k: k == {"To_Peau"} and c.z < 0.05 and 0.15 <= c.y < 0.38 and _size(p) < 0.2)]},
}


def layout_animal(name, parts, info):
    layout = ANIMAL_LAYOUT.get(name)
    info["centre"] = layout["centre"] if layout else info["cx"]
    if not layout:
        return
    chooser = layout.get("corps")
    if chooser:
        candidates = [p for p in parts if chooser(p, p["center"], p["kinds"])]
        if candidates:
            info["body"] = max(candidates, key=lambda p: len(p["verts"]))
            info["body"]["role"] = "corps"
            info["body"]["side"] = 1
    for p in parts:
        if p is info["head"] or p is info["body"]:
            continue
        found = "tete" if p["role"] == "tete" else "corps"
        for role, rule in layout["regles"]:
            if rule(p, p["center"], p["kinds"]):
                found = role
                break
        p["role"] = found
        p["side"] = 1 if p["center"].x >= info["centre"] else -1


def inside(p, box_low, box_high, margin):
    c = p["center"]
    return all(box_low[i] - margin <= c[i] <= box_high[i] + margin for i in range(3))


def classify_animal(parts):
    ground = min(p["low"].z for p in parts)
    top = max(p["high"].z for p in parts)
    height = top - ground
    cx = (min(p["low"].x for p in parts) + max(p["high"].x for p in parts)) * 0.5
    biggest = max(len(p["verts"]) for p in parts)
    large = [p for p in parts if len(p["verts"]) >= biggest * 0.3]
    # La tête : la grande pièce où sont les yeux (une queue peut monter plus haut que la tête).
    eyes = [p for p in parts if any(("Yeux" in k) or ("Iris" in k) or k.startswith("O_") for k in p["kinds"])]
    head = None
    if eyes:
        eye = sum((p["center"] for p in eyes), Vector()) / len(eyes)
        holders = [p for p in parts if p not in eyes and len(p["verts"]) >= biggest * 0.1 and all(p["low"][i] - 0.03 <= eye[i] <= p["high"][i] + 0.03 for i in range(3))]
        if holders:
            head = max(holders, key=lambda p: len(p["verts"]))
    if head is None:
        head = max(large, key=lambda p: p["center"].z)
    head["role"] = "tete"
    rest = [p for p in parts if p is not head]
    # Le corps : la grande pièce juste sous la tête (pas une pièce de la queue, derrière).
    under = [p for p in rest if p in large and p["center"].z < head["center"].z] or rest
    body = min(under, key=lambda p: abs(p["center"].y - head["center"].y) + abs(p["center"].x - head["center"].x) - len(p["verts"]) * 1e-5)
    body["role"] = "corps"
    for p in parts:
        if "role" in p:
            continue
        off = p["center"].x - cx
        p["side"] = 1 if off >= 0.0 else -1
        if inside(p, head["low"], head["high"], 0.05) and p["center"].z > head["low"].z - 0.02:
            p["role"] = "tete"
        elif p["low"].z <= ground + height * 0.06 and (p["high"].x - p["low"].x) < (body["high"].x - body["low"].x) * 0.7:
            p["role"] = "patte_avant" if p["center"].y < body["center"].y else "patte_arriere"
        elif p["center"].y > body["high"].y - (body["high"].y - body["low"].y) * 0.15 and p["low"].z > ground + height * 0.04 and not inside(p, body["low"], body["high"], 0.0):
            p["role"] = "queue"
        elif abs(off) > (body["high"].x - body["low"].x) * 0.35 and p["low"].z > ground + height * 0.06 and p["high"].z < head["low"].z + 0.05:
            p["role"] = "bras"
        else:
            p["role"] = "corps"
    for p in (head, body):
        p["side"] = 1
    return {"cx": cx, "ground": ground, "top": top, "head": head, "body": body}


def make_animal_armature(name, parts, info):
    """0.0.8.60 (lot X3) : Corps, Tete ; un os par patte (cuisse et pied d'un côté : Patte.G/D ; chat assis et tortue :
    PatteAvant et PatteArriere), par main (Bras.G/D), et la queue en chaîne (Queue1 → Queue3, le long de ses tranches)."""
    arm_data = bpy.data.armatures.new(name + "_os")
    rig = bpy.data.objects.new(name + "_squelette", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}

    def bone(bname, head, tail, parent=None):
        b = arm_data.edit_bones.new(bname)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if (b.tail - b.head).length < 0.01:
            b.tail = b.head + Vector((0.0, 0.0, 0.02))
        if parent:
            b.parent = made[parent]
        made[bname] = b

    body = info["body"]
    head = info["head"]
    center = body["center"]
    cx = info["centre"]
    bone("Corps", (cx, center.y, body["low"].z), (cx, center.y, body["high"].z))
    if name not in WHOLE_ANIMALS:
        neck = [p for p in parts if p["role"] == "cou"]
        if neck:
            # La tortue : la tête pivote à la base du cou, dans la carapace.
            base = Vector((cx, max(p["high"].y for p in neck), sum(p["center"].z for p in neck) / len(neck)))
            bone("Tete", base, (cx, head["center"].y, head["center"].z), "Corps")
        else:
            bone("Tete", (cx, head["center"].y, head["low"].z), (cx, head["center"].y, head["high"].z), "Corps")
    for role, prefix in (("patte", "Patte."), ("patte_avant", "PatteAvant."), ("patte_arriere", "PatteArriere."), ("bras", "Bras.")):
        for side, tag in ((1, "G"), (-1, "D")):
            group = [p for p in parts if p["role"] == role and p["side"] == side]
            if not group:
                continue
            low = Vector((min(p["low"].x for p in group), min(p["low"].y for p in group), min(p["low"].z for p in group)))
            high = Vector((max(p["high"].x for p in group), max(p["high"].y for p in group), max(p["high"].z for p in group)))
            x = (low.x + high.x) * 0.5
            if role == "patte":
                # Cuisse et pied : pivot en haut, à l'arrière de la cuisse ; l'os va jusqu'au bout du pied.
                bone(prefix + tag, (x, high.y - 0.02, high.z - 0.01), (x, low.y + 0.02, low.z + 0.02), "Corps")
            elif role == "bras":
                # La main devant le ventre : l'épaule un peu au-dessus et en arrière, dans le corps.
                bone(prefix + tag, (x, high.y + 0.04, high.z + 0.05), ((low + high) * 0.5).to_tuple(), "Corps")
            else:
                bone(prefix + tag, (x, (low.y + high.y) * 0.5, high.z), (x, (low.y + high.y) * 0.5, low.z), "Corps")
    path = info.get("chemin_queue", [])
    if len(path) >= 2:
        points = tail_points(path, 3 if len(path) > 3 else 1)
        for index in range(len(points) - 1):
            bone("Queue%d" % (index + 1), points[index], points[index + 1], "Corps" if index == 0 else "Queue%d" % index)
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def tail_path(name, parts, info):
    """Chemin de la queue : les centres de ses tranches, de la base (la plus proche du corps) au bout ; une seule pièce :
    de son bord contre le corps à son autre bout."""
    tail = [p for p in parts if p["role"] == "queue"]
    if not tail:
        return []
    body_center = info["body"]["center"]
    if len(tail) == 1:
        p = tail[0]
        towards = p["center"] - body_center
        towards.z = 0.0
        towards = towards.normalized() if towards.length > 1e-4 else Vector((0.0, 1.0, 0.0))
        half = max(p["high"] - p["low"]) * 0.5
        return [p["center"] - towards * half, p["center"] + towards * half]
    # Tranches en double (deux couches au même endroit) : un seul point.
    unique = []
    for p in tail:
        if all((p["center"] - u).length > 0.005 for u in unique):
            unique.append(p["center"].copy())
    if len(unique) == 1:
        return [unique[0], unique[0] + Vector((0.0, 0.05, 0.0))]
    # Les deux bouts de la chaîne : leurs deux plus proches voisines sont du même côté (au milieu : de part et d'autre).
    def end_score(c):
        others = sorted((o for o in unique if o is not c), key=lambda o: (o - c).length)[:2]
        return sum(((o - c).normalized() for o in others), Vector()).length
    ends = sorted(unique, key=end_score, reverse=True)[:2]
    # La base : le bout le plus proche du corps.
    current = min(ends, key=lambda c: (c - body_center).length)
    path = [current]
    unique.remove(current)
    while unique:
        current = min(unique, key=lambda c: (c - path[-1]).length)
        path.append(current)
        unique.remove(current)
    return path


def _along(path):
    lengths = [0.0]
    for index in range(1, len(path)):
        lengths.append(lengths[-1] + (path[index] - path[index - 1]).length)
    return lengths


def tail_points(path, bones):
    """Points du chemin aux parts 0, 1/n, …, 1 de sa longueur (têtes et bouts des os de la queue)."""
    lengths = _along(path)
    total = max(lengths[-1], 1e-4)
    points = []
    for k in range(bones + 1):
        target = total * k / bones
        for index in range(1, len(path)):
            if lengths[index] >= target - 1e-6:
                t = (target - lengths[index - 1]) / max(lengths[index] - lengths[index - 1], 1e-6)
                points.append(path[index - 1].lerp(path[index], t).to_tuple())
                break
    return points


def tail_share(path, point):
    """Part (0 à 1) de la longueur de la queue au point du chemin le plus proche de « point »."""
    lengths = _along(path)
    total = max(lengths[-1], 1e-4)
    best = (1e9, 0.0)
    for index in range(1, len(path)):
        a = path[index - 1]
        b = path[index]
        ab = b - a
        t = max(0.0, min(1.0, (point - a).dot(ab) / max(ab.length_squared, 1e-8)))
        distance = (a + ab * t - point).length
        if distance < best[0]:
            best = (distance, (lengths[index - 1] + ab.length * t) / total)
    return best[1]


def rig_animal(name):
    mesh = import_character(name)
    parts = islands(mesh, name)
    info = classify_animal(parts)
    layout_animal(name, parts, info)
    info["chemin_queue"] = tail_path(name, parts, info)
    rig = make_animal_armature(name, parts, info)
    names = {b.name for b in rig.data.bones}
    groups = {n: mesh.vertex_groups.new(name=n) for n in names}
    tail_bones = sorted(n for n in names if n.startswith("Queue"))
    for p in parts:
        tag = "G" if p.get("side", 1) == 1 else "D"
        role = p["role"]
        if role == "queue" and tail_bones:
            # Chaque sommet selon sa place le long de la queue : les tranches voisines bougent ensemble (sans se séparer).
            count = len(tail_bones)
            for index in p["verts"]:
                share = tail_share(info["chemin_queue"], mesh.data.vertices[index].co) * count - 0.5
                low = max(0, min(count - 1, int(math.floor(share))))
                high = min(count - 1, low + 1)
                t = max(0.0, min(1.0, share - low))
                if high == low or t <= 0.0:
                    groups[tail_bones[low]].add([index], 1.0, "REPLACE")
                else:
                    groups[tail_bones[low]].add([index], 1.0 - t, "REPLACE")
                    groups[tail_bones[high]].add([index], t, "REPLACE")
            continue
        target = {"tete": "Tete", "cou": "Tete", "corps": "Corps"}.get(role)
        if target is None:
            target = {"patte": "Patte.", "patte_avant": "PatteAvant.", "patte_arriere": "PatteArriere.", "bras": "Bras."}.get(role, "Corps.") + tag
        if target not in names:
            target = "Tete" if role in ("tete", "cou") and "Tete" in names else "Corps"
        groups[target].add(p["verts"], 1.0, "REPLACE")
    mesh.parent = rig
    modifier = mesh.modifiers.new("Squelette", "ARMATURE")
    modifier.object = rig
    roles = {}
    for p in parts:
        roles[p["role"]] = roles.get(p["role"], 0) + 1
    print("ANIMAL", name, "pièces", roles, "os", sorted(names))
    return mesh, rig


def run(export_files=True):
    only = [n for n in os.environ.get("ORBMEKA_PERSOS", "").split(",") if n] or HUMANS + ANIMALS
    results = {}
    for name in only:
        mesh, rig = rig_animal(name) if name in ANIMALS else rig_character(name)
        if export_files:
            export(name, mesh, rig)
        results[name] = (mesh, rig)
    return results


if os.environ.get("ORBMEKA_SANS_EXPORT") != "1":
    run()
